import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/item_editor_screen.dart';
import 'package:vaultpass/ui/widgets/floating_assistant_view.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(loaded: true);
}

class _TestSessionNotifier extends VaultSessionNotifier {
  _TestSessionNotifier(this._initial);

  final VaultSessionState _initial;
  final List<String> copiedValues = [];
  bool dismissed = false;
  bool expanded = false;
  bool locked = false;

  @override
  VaultSessionState build() => _initial;

  @override
  void recordUserActivity() {}

  @override
  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  @override
  Future<void> copySensitive(String value) async {
    copiedValues.add(value);
  }

  @override
  Future<void> dismissAssistant() async {
    dismissed = true;
    state = state.copyWith(assistantMode: false);
  }

  @override
  Future<void> expandFromAssistant() async {
    expanded = true;
    state = state.copyWith(assistantMode: false);
  }

  @override
  Future<void> lockAll() async {
    locked = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 2D Windows tray, hotkey & floating assistant', () {
    test('PlatformBridge sends tray/hotkey/assistant calls and dispatches callbacks',
        skip: !Platform.isWindows ? 'Windows-only PlatformBridge test' : null,
        () async {
      const channel = MethodChannel('com.vaultpass.app/windows_native');
      final recordedCalls = <(String, Object?)>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        recordedCalls.add((call.method, call.arguments));
        if (call.method == 'setAssistantHotkey') {
          return true;
        }
        return null;
      });

      bool? assistantActive;
      var trayLockTriggered = 0;
      var systemLockTriggered = 0;

      PlatformBridge.setWindowsAssistantModeListener((active) {
        assistantActive = active;
      });
      PlatformBridge.setWindowsTrayLockListener(() {
        trayLockTriggered++;
      });
      PlatformBridge.setWindowsSystemLockListener(() {
        systemLockTriggered++;
      });

      try {
        await PlatformBridge.setWindowsTrayBehavior(true);
        final hotkeyOk = await PlatformBridge.setWindowsAssistantHotkey(true);
        expect(hotkeyOk, isTrue);
        await PlatformBridge.setWindowsAssistantMode(true);
        await PlatformBridge.showWindowsMainWindow();
        await PlatformBridge.hideWindowsToTray();

        expect(
          recordedCalls.map((e) => e.$1).toList(),
          [
            'setTrayBehavior',
            'setAssistantHotkey',
            'setAssistantMode',
            'showMainWindow',
            'hideToTray',
          ],
        );

        const codec = StandardMethodCodec();
        Future<void> dispatchNative(String method, [Object? args]) async {
          await TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .handlePlatformMessage(
            channel.name,
            codec.encodeMethodCall(MethodCall(method, args)),
            (_) {},
          );
        }

        await dispatchNative('onAssistantModeChanged', true);
        expect(assistantActive, isTrue);
        await dispatchNative('onTrayLockRequested');
        expect(trayLockTriggered, 1);
        await dispatchNative('onSystemSessionLocked');
        expect(systemLockTriggered, 1);
      } finally {
        PlatformBridge.setWindowsAssistantModeListener(null);
        PlatformBridge.setWindowsTrayLockListener(null);
        PlatformBridge.setWindowsSystemLockListener(null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      }
    });

    testWidgets('FloatingAssistantView filters items, copies password, and handles expand/dismiss',
        (tester) async {
      final now = DateTime.utc(2026, 12, 1);
      final vaultId = 'assistant-v1';
      final items = [
        VaultItem(
          id: 'gh-1',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'GitHub',
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名',
              value: 'octocat',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'GhSecret#2026',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        VaultItem(
          id: 'gl-2',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'GitLab',
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名',
              value: 'fox',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'GlSecret#2026',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final dummySummary = VaultSummary(
        id: vaultId,
        name: 'Work',
        filePath: 'work.db',
        createdAt: now,
      );
      final dummyHeader = VaultHeader(
        vaultId: vaultId,
        vaultName: 'Work',
        kdfParams: const KdfParams(saltBase64: 'AAAAAAAAAAAAAAAAAAAAAA=='),
        wrappedDek: const EncryptedBlob(
          nonceBase64: 'AA==',
          ciphertextBase64: 'AA==',
          macBase64: 'AA==',
        ),
        updatedAt: now,
      );
      final unlocked = UnlockedVault(
        summary: dummySummary,
        header: dummyHeader,
        data: VaultData(vaultId: vaultId, items: items, updatedAt: now),
        dek: Uint8List(32),
      );

      final fakeSession = _TestSessionNotifier(
        VaultSessionState(
          phase: VaultScreenPhase.unlocked,
          vaults: [dummySummary],
          unlockedVaults: {vaultId: unlocked},
          selectedVaultId: vaultId,
          assistantMode: true,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(() => fakeSession),
          ],
          child: const MaterialApp(home: FloatingAssistantView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('GitLab'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'gitlab');
      await tester.pumpAndSettle();
      expect(find.text('GitHub'), findsNothing);
      expect(find.text('GitLab'), findsOneWidget);

      await tester.tap(find.byTooltip('复制密码 (Enter)'));
      await tester.pump();
      expect(fakeSession.copiedValues, ['GlSecret#2026']);

      await tester.tap(find.byTooltip('展开主窗口'));
      await tester.pump();
      expect(fakeSession.expanded, isTrue);

      await tester.tap(find.byTooltip('隐藏到托盘 (Esc)'));
      await tester.pump();
      expect(fakeSession.dismissed, isTrue);
    });

    testWidgets('FloatingAssistantView supports ArrowDown/ArrowUp + Enter and ItemEditorScreen obscures password on edit + shows phone field',
        (tester) async {
      final now = DateTime.utc(2026, 12, 1);
      final vaultId = 'editor-v1';
      final items = [
        VaultItem(
          id: 'al-1',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'Alpha',
          fields: const [
            ItemField(id: 'username', label: '用户名', value: 'octocat', type: FieldType.text),
            ItemField(id: 'password', label: '密码', value: 'FirstPwd#1', type: FieldType.password, isSensitive: true),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        VaultItem(
          id: 'be-2',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'Beta',
          fields: const [
            ItemField(id: 'username', label: '用户名', value: 'tim', type: FieldType.text),
            ItemField(id: 'password', label: '密码', value: 'SecondPwd#2', type: FieldType.password, isSensitive: true),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];
      final summary = VaultSummary(
        id: vaultId,
        name: 'Work',
        filePath: 'work.db',
        createdAt: now,
      );
      final header = VaultHeader(
        vaultId: vaultId,
        vaultName: 'Work',
        kdfParams: const KdfParams(saltBase64: 'AAAAAAAAAAAAAAAAAAAAAA=='),
        wrappedDek: const EncryptedBlob(nonceBase64: 'AA==', ciphertextBase64: 'AA==', macBase64: 'AA=='),
        updatedAt: now,
      );
      final unlocked = UnlockedVault(
        summary: summary,
        header: header,
        data: VaultData(vaultId: vaultId, items: items, updatedAt: now),
        dek: Uint8List(32),
      );
      final fakeSession = _TestSessionNotifier(
        VaultSessionState(
          phase: VaultScreenPhase.unlocked,
          vaults: [summary],
          unlockedVaults: {vaultId: unlocked},
          selectedVaultId: vaultId,
          assistantMode: true,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(() => fakeSession),
          ],
          child: const MaterialApp(home: FloatingAssistantView()),
        ),
      );
      await tester.pumpAndSettle();

      // Search field has autofocus; ArrowDown + Enter must copy SecondPwd#2, ArrowUp + Enter copies FirstPwd#1
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(fakeSession.copiedValues, ['SecondPwd#2', 'FirstPwd#1']);

      // Verify ItemEditorScreen hides existing password by default + shows injected 手机号 field
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(() => fakeSession),
          ],
          child: MaterialApp(home: ItemEditorScreen(existingItem: items.first)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('手机号'), findsOneWidget);
      final pwdField = tester.widget<TextField>(
        find.widgetWithText(TextField, '密码'),
      );
      expect(pwdField.obscureText, isTrue);

      await tester.tap(find.byTooltip('显示内容').first);
      await tester.pump();
      final revealedField = tester.widget<TextField>(
        find.widgetWithText(TextField, '密码'),
      );
      expect(revealedField.obscureText, isFalse);
    });
  });
}
