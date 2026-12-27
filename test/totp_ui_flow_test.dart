import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/totp/totp_service.dart';
import 'package:vaultpass/l10n/l10n.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/item_editor_screen.dart';
import 'package:vaultpass/ui/screens/totp_screen.dart';
import 'package:vaultpass/ui/widgets/item_detail_pane.dart';
import 'package:vaultpass/ui/widgets/totp_code_preview.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(
        loaded: true,
        requireMasterPasswordOnAppStart: false,
      );
}

class _TestVisibilityNotifier extends AppWindowVisibilityNotifier {
  @override
  bool build() => true;
}

class _TestSessionNotifier extends VaultSessionNotifier {
  _TestSessionNotifier(this._initial);

  final VaultSessionState _initial;
  final List<String> copiedValues = [];

  @override
  VaultSessionState build() => _initial;

  @override
  void recordUserActivity() {}

  @override
  Future<void> copySensitive(String value) async {
    copiedValues.add(value);
  }

  void setSessionState(VaultSessionState next) {
    state = next;
  }
}

VaultSessionState _buildSessionWithItems(List<VaultItem> items) {
  final now = DateTime.utc(2026, 12, 6);
  final summary = VaultSummary(
    id: 'v1',
    name: '主保险库',
    filePath: 'v1.db',
    createdAt: now,
  );
  final header = VaultHeader(
    vaultId: 'v1',
    vaultName: '主保险库',
    kdfParams: VaultCrypto.createDefaultKdfParams(),
    wrappedDek: const EncryptedBlob(
      nonceBase64: '',
      ciphertextBase64: '',
      macBase64: '',
    ),
    updatedAt: now,
  );
  final unlocked = UnlockedVault(
    summary: summary,
    header: header,
    data: VaultData(
      vaultId: 'v1',
      schemaVersion: 2,
      items: items,
      updatedAt: now,
    ),
    dek: Uint8List(32),
  );
  return VaultSessionState(
    phase: VaultScreenPhase.unlocked,
    vaults: [summary],
    unlockedVaults: {'v1': unlocked},
    selectedVaultId: 'v1',
  );
}

Widget _wrapWithApp(
  Widget child, {
  required _TestSessionNotifier sessionNotifier,
}) {
  return ProviderScope(
    overrides: [
      settingsProvider.overrideWith(() => _TestSettingsNotifier()),
      vaultSessionProvider.overrideWith(() => sessionNotifier),
      appWindowVisibleProvider.overrideWith(() => _TestVisibilityNotifier()),
    ],
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

List<int> _encodeVarint(int value) {
  final out = <int>[];
  var v = value;
  while (true) {
    if ((v & ~0x7F) == 0) {
      out.add(v);
      break;
    }
    out.add((v & 0x7F) | 0x80);
    v >>= 7;
  }
  return out;
}

List<int> _pbBytes(int fieldNumber, List<int> data) => [
      ..._encodeVarint((fieldNumber << 3) | 2),
      ..._encodeVarint(data.length),
      ...data,
    ];

List<int> _pbVarint(int fieldNumber, int value) => [
      ..._encodeVarint((fieldNumber << 3) | 0),
      ..._encodeVarint(value),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const secretA = 'JBSWY3DPEHPK3PXP';
  const secretB = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';
  const uriA = 'otpauth://totp/GitHub:alice%40example.com?secret=$secretA&issuer=GitHub';
  const uriB = 'otpauth://totp/GitLab:bob%40example.com?secret=$secretB&issuer=GitLab';

  group('TOTP live code UI flows', () {
    testWidgets('TotpCodePreview renders live formatted code, updates on change, and shows hints',
        (tester) async {
      final session = _TestSessionNotifier(_buildSessionWithItems(const []));
      final expectedA = TotpService.formatCode(
        await TotpService.generateCode(TotpConfig.parse(uriA)!),
      );
      final expectedB = TotpService.formatCode(
        await TotpService.generateCode(TotpConfig.parse(uriB)!),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          const TotpCodePreview(rawValue: uriA),
          sessionNotifier: session,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(expectedA), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.byIcon(LucideIcons.copy));
      await tester.pump();
      expect(session.copiedValues, [expectedA.replaceAll(' ', '')]);

      // Updating rawValue switches displayed code immediately
      await tester.pumpWidget(
        _wrapWithApp(
          const TotpCodePreview(rawValue: uriB),
          sessionNotifier: session,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(expectedB), findsOneWidget);

      // Invalid input shows localized diagnostic hint
      await tester.pumpWidget(
        _wrapWithApp(
          const TotpCodePreview(rawValue: 'not-a-valid-totp-secret-1!'),
          sessionNotifier: session,
        ),
      );
      await tester.pump();
      expect(find.text('无法解析为有效的 TOTP 配置，请检查密钥或重新扫码'), findsOneWidget);

      // Multi-account migration URI shows migration guidance hint
      final secretBytes = TotpService.decodeBase32(secretA);
      final otp = [
        ..._pbBytes(1, secretBytes),
        ..._pbBytes(2, utf8.encode('GitHub:alice@example.com')),
        ..._pbVarint(6, 2),
      ];
      final multiUri =
          'otpauth-migration://offline?data=${Uri.encodeQueryComponent(base64Encode([..._pbBytes(1, otp), ..._pbBytes(1, otp)]))}';
      await tester.pumpWidget(
        _wrapWithApp(
          TotpCodePreview(rawValue: multiUri),
          sessionNotifier: session,
        ),
      );
      await tester.pump();
      expect(
        find.textContaining('检测到多账号迁移二维码'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('ItemEditorScreen shows live TOTP code preview when URI or Base32 is entered',
        (tester) async {
      final session = _TestSessionNotifier(_buildSessionWithItems(const []));
      final expectedA = TotpService.formatCode(
        await TotpService.generateCode(TotpConfig.parse(uriA)!),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          const ItemEditorScreen(initialCategory: ItemCategory.login),
          sessionNotifier: session,
        ),
      );
      await tester.pump();

      final totpFieldFinder = find.widgetWithText(TextField, '动态验证码 (TOTP)');
      expect(totpFieldFinder, findsOneWidget);

      await tester.enterText(totpFieldFinder, uriA);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(expectedA), findsOneWidget);
      expect(find.textContaining('当前动态验证码'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('ItemDetailPane renders primary and secondary TOTP codes and reacts to item updates',
        (tester) async {
      final now = DateTime.utc(2026, 12, 6);
      final item1 = VaultItem(
        id: 'item-1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'GitHub',
        fields: const [
          ItemField(
            id: 'totp',
            label: '动态验证码 (TOTP)',
            value: uriA,
            type: FieldType.totp,
            isSensitive: true,
          ),
          ItemField(
            id: 'totp_backup',
            label: '备用验证器',
            value: uriB,
            type: FieldType.totp,
            isSensitive: true,
            isCustom: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final session = _TestSessionNotifier(_buildSessionWithItems([item1]));
      final expectedA = TotpService.formatCode(
        await TotpService.generateCode(TotpConfig.parse(uriA)!),
      );
      final expectedB = TotpService.formatCode(
        await TotpService.generateCode(TotpConfig.parse(uriB)!),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          const ItemDetailPane(itemId: 'item-1', embedded: true),
          sessionNotifier: session,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(expectedA), findsOneWidget);
      expect(find.text(expectedB), findsOneWidget);
      // View mode hides raw TOTP secret/URI configuration rows
      expect(find.text('TOTP 密钥配置'), findsNothing);
      expect(find.text(uriA), findsNothing);
      expect(find.text(uriB), findsNothing);
      expect(find.byIcon(LucideIcons.eye), findsNothing);

      // Update primary TOTP field -> detail pane refreshes live code immediately
      final updatedItem = item1.copyWith(
        fields: const [
          ItemField(
            id: 'totp',
            label: '动态验证码 (TOTP)',
            value: uriB,
            type: FieldType.totp,
            isSensitive: true,
          ),
        ],
      );
      session.setSessionState(_buildSessionWithItems([updatedItem]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(expectedB), findsOneWidget);
      expect(find.text(expectedA), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('TotpScreen renders live codes and updates when a new TOTP item is added',
        (tester) async {
      final now = DateTime.utc(2026, 12, 6);
      final item1 = VaultItem(
        id: 'item-1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'GitHub',
        fields: const [
          ItemField(
            id: 'totp',
            label: '动态验证码 (TOTP)',
            value: uriA,
            type: FieldType.totp,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final item2 = VaultItem(
        id: 'item-2',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'GitLab',
        fields: const [
          ItemField(
            id: 'totp',
            label: '动态验证码 (TOTP)',
            value: uriB,
            type: FieldType.totp,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final session = _TestSessionNotifier(_buildSessionWithItems([item1]));
      final expectedA = TotpService.formatCode(
        await TotpService.generateCode(TotpConfig.parse(uriA)!),
      );
      final expectedB = TotpService.formatCode(
        await TotpService.generateCode(TotpConfig.parse(uriB)!),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          const TotpScreen(),
          sessionNotifier: session,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text(expectedA), findsOneWidget);

      // Add second TOTP item to session -> TotpScreen computes & renders it immediately
      session.setSessionState(_buildSessionWithItems([item1, item2]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('GitLab'), findsOneWidget);
      expect(find.text(expectedB), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
