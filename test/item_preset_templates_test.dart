import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/item_preset_templates.dart';
import 'package:vaultpass/core/models/login_templates.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/home_shell.dart';
import 'package:vaultpass/ui/screens/item_editor_screen.dart';
import 'package:vaultpass/ui/widgets/category_icon.dart';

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

class _FakeSessionNotifier extends VaultSessionNotifier {
  _FakeSessionNotifier(this._initial);
  final VaultSessionState _initial;
  int _seq = 1;

  @override
  VaultSessionState build() => _initial;

  @override
  void recordUserActivity() {}

  @override
  String createNewItemId() => 'preset-item-${_seq++}';

  @override
  void selectItem(String? itemId) {
    state = itemId == null
        ? state.copyWith(clearSelectedItemId: true)
        : state.copyWith(selectedItemId: itemId);
  }

  @override
  Future<bool> saveItem(VaultItem item) async {
    final vault = state.unlockedVaults[item.vaultId];
    if (vault == null) return false;
    final items = List<VaultItem>.from(vault.data.items)..insert(0, item);
    final nextVault = vault.copyWith(
      data: vault.data.copyWith(items: items, updatedAt: DateTime.now().toUtc()),
    );
    state = state.copyWith(
      unlockedVaults: Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[item.vaultId] = nextVault,
    );
    return true;
  }
}

UnlockedVault _buildTestVault() {
  final now = DateTime.utc(2026, 12, 1);
  return UnlockedVault(
    summary: VaultSummary(
      id: 'v1',
      name: '主保险库',
      filePath: 'v1.db',
      createdAt: now,
    ),
    header: VaultHeader(
      vaultId: 'v1',
      vaultName: '主保险库',
      kdfParams: VaultCrypto.createDefaultKdfParams(),
      wrappedDek: const EncryptedBlob(
        nonceBase64: '',
        ciphertextBase64: '',
        macBase64: '',
      ),
      updatedAt: now,
    ),
    data: VaultData(
      vaultId: 'v1',
      schemaVersion: 2,
      items: const [],
      updatedAt: now,
    ),
    dek: VaultCrypto.generateRandomBytes(32),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ItemPresetTemplates catalog', () {
    test('contains 39 unique presets across 5 categories without ID collisions',
        () {
      expect(ItemPresetTemplates.all.length, 39);
      expect(
        ItemPresetTemplates.forCategory(ItemCategory.bankAccount).length,
        7,
      );
      expect(ItemPresetTemplates.forCategory(ItemCategory.license).length, 4);
      expect(ItemPresetTemplates.forCategory(ItemCategory.passport).length, 6);
      expect(ItemPresetTemplates.forCategory(ItemCategory.computer).length, 9);
      expect(ItemPresetTemplates.forCategory(ItemCategory.misc).length, 13);

      final ids = <String>{};
      final loginIds = LoginTemplates.all.map((t) => t.id).toSet();
      for (final preset in ItemPresetTemplates.all) {
        expect(ids.add(preset.id), isTrue, reason: 'Duplicate: ${preset.id}');
        expect(loginIds.contains(preset.id), isFalse);
        expect(preset.name.trim(), isNotEmpty);
        expect(preset.englishName.trim(), isNotEmpty);
        expect(preset.fields, isNotEmpty);
      }
    });

    test('supports searching presets in Chinese, English, and keywords', () {
      expect(
        ItemPresetTemplates.search('加密钱包').map((e) => e.id),
        contains('preset_finance_crypto_wallet'),
      );
      expect(
        ItemPresetTemplates.search('Wireless Router').map((e) => e.id),
        contains('preset_computer_router'),
      );
      expect(
        ItemPresetTemplates.search('huzhao').map((e) => e.id),
        contains('preset_travel_passport'),
      );
      expect(
        ItemPresetTemplates.search('会员卡').map((e) => e.id),
        contains('preset_misc_membership'),
      );
    });
  });

  testWidgets(
      'Desktop Add Item dialog shows all 5 reference categories presets and opens editor with preset fields',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final v1 = _buildTestVault();
    final notifier = _FakeSessionNotifier(
      VaultSessionState(
        phase: VaultScreenPhase.unlocked,
        vaults: [v1.summary],
        unlockedVaults: {'v1': v1},
        selectedVaultId: 'v1',
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => _TestSettingsNotifier()),
          vaultSessionProvider.overrideWith(() => notifier),
          appWindowVisibleProvider
              .overrideWith(() => _TestVisibilityNotifier()),
        ],
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('新项目'));
    await tester.pumpAndSettle();

    // 1. 财务
    await tester.tap(find.descendant(
      of: find.byType(Dialog),
      matching: find.text('财务'),
    ));
    await tester.pumpAndSettle();
    for (final name in [
      '保险单',
      '共同基金',
      '加密钱包',
      '股票投资',
      '贷款/按揭',
      '银行账户',
      '其他财政',
    ]) {
      expect(find.text(name), findsOneWidget);
    }

    // 2. 许可证
    await tester.tap(find.descendant(
      of: find.byType(Dialog),
      matching: find.text('许可证'),
    ));
    await tester.pumpAndSettle();
    for (final name in ['户外许可证', '软件许可证', '驾驶证', '其他许可证']) {
      expect(find.text(name), findsOneWidget);
    }

    // 3. 旅游 / 护照
    await tester.tap(find.descendant(
      of: find.byType(Dialog),
      matching: find.text('旅游 / 护照'),
    ));
    await tester.pumpAndSettle();
    for (final name in ['常旅客', '护照', '旅行签证', '航班详情', '酒店预订', '其他旅游']) {
      expect(find.text(name), findsOneWidget);
    }

    // 4. 电脑
    await tester.tap(find.descendant(
      of: find.byType(Dialog),
      matching: find.text('电脑'),
    ));
    await tester.pumpAndSettle();
    for (final name in [
      'FTP 账户',
      '互联网供应商',
      '即时通讯',
      '数据库',
      '无线路由器',
      '服务器',
      '电邮账户',
      '网站托管',
      '其他电脑',
    ]) {
      expect(find.text(name), findsOneWidget);
    }

    // 5. 杂项
    await tester.tap(find.descendant(
      of: find.byType(Dialog),
      matching: find.text('杂项'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Aadhar 卡 (印度 UID)'), findsOneWidget);
    expect(find.text('会员卡'), findsOneWidget);
    expect(find.text('手机信息'), findsOneWidget);

    // Search across categories for "加密钱包" and select it
    await tester.enterText(
      find.widgetWithText(TextField, '在所有类别中搜索...'),
      '加密钱包',
    );
    await tester.pumpAndSettle();
    final cryptoTile = find.descendant(
      of: find.byType(GridView),
      matching: find.text('加密钱包'),
    );
    expect(cryptoTile, findsOneWidget);

    await tester.tap(cryptoTile);
    await tester.pumpAndSettle();

    expect(find.byType(ItemEditorScreen), findsOneWidget);
    expect(find.byType(PresetTemplateAvatar), findsWidgets);
    expect(find.text('助记词 / 恢复短语'), findsOneWidget);
    expect(find.text('钱包地址'), findsOneWidget);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final saved = notifier.state.allUnlockedItems.single;
    expect(saved.category, ItemCategory.bankAccount);
    expect(saved.iconName, 'preset_finance_crypto_wallet');
    expect(saved.title, '加密钱包');
  });
}
