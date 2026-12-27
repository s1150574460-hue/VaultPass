import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/home_shell.dart';
import 'package:vaultpass/ui/screens/item_editor_screen.dart';
import 'package:vaultpass/ui/screens/settings_screen.dart';
import 'package:vaultpass/ui/widgets/item_detail_pane.dart';
import 'package:vaultpass/ui/widgets/item_list_pane.dart';
import 'package:vaultpass/ui/widgets/sidebar_nav.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(
        loaded: true,
        clipboardClearSeconds: 30,
        requireMasterPasswordOnAppStart: false,
      );

  @override
  Future<void> setMinimizeToTrayOnClose(bool enabled) async {
    state = state.copyWith(minimizeToTrayOnClose: enabled);
  }

  @override
  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
  }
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
  String createNewItemId() => 'created-item-${_seq++}';

  @override
  Future<String> getVaultBiometricBacking(String vaultId) async => 'tpm_cng';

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
    final items = List<VaultItem>.from(vault.data.items);
    final idx = items.indexWhere((i) => i.id == item.id);
    if (idx >= 0) {
      items[idx] = item;
    } else {
      items.insert(0, item);
    }
    final nextVault = vault.copyWith(
      data: vault.data.copyWith(items: items, updatedAt: DateTime.now().toUtc()),
    );
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[item.vaultId] = nextVault;
    state = state.copyWith(unlockedVaults: nextMap);
    return true;
  }
}

UnlockedVault _buildVault() {
  final now = DateTime.utc(2026, 12, 1);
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
  final existing = VaultItem(
    id: 'existing-1',
    vaultId: 'v1',
    category: ItemCategory.login,
    title: 'Existing Account',
    fields: const [
      ItemField(
        id: 'username',
        label: '用户名 / 账号',
        value: 'tester',
        type: FieldType.text,
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );
  return UnlockedVault(
    summary: summary,
    header: header,
    data: VaultData(
      vaultId: 'v1',
      schemaVersion: 2,
      items: [existing],
      updatedAt: now,
    ),
    dek: VaultCrypto.generateRandomBytes(32),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<_FakeSessionNotifier> pumpDesktopHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final v1 = _buildVault();
    final notifier = _FakeSessionNotifier(
      VaultSessionState(
        phase: VaultScreenPhase.unlocked,
        vaults: [v1.summary],
        unlockedVaults: {'v1': v1},
        selectedVaultId: 'v1',
        selectedItemId: 'existing-1',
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
    return notifier;
  }

  testWidgets(
      'New item picker matches reference dialog and opens embedded editor in desktop right pane',
      (tester) async {
    final notifier = await pumpDesktopHome(tester);

    // Open "新项目" picker
    await tester.tap(find.text('新项目'));
    await tester.pumpAndSettle();

    expect(find.text('添加项目'), findsOneWidget);
    expect(find.text('在所有类别中搜索...'), findsOneWidget);
    expect(find.text('默认'), findsOneWidget);
    expect(find.text('从剪贴板添加项目'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('谷歌 (Google)'), findsOneWidget);

    // Switch left category to 信用卡
    await tester.tap(find.descendant(
      of: find.byType(Dialog),
      matching: find.text('信用卡'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('默认'), findsOneWidget);
    expect(find.text('谷歌 (Google)'), findsNothing);

    // Global search across all categories finds GitHub
    await tester.enterText(
      find.widgetWithText(TextField, '在所有类别中搜索...'),
      'GitHub',
    );
    await tester.pumpAndSettle();
    final githubTile = find.descendant(
      of: find.byType(GridView),
      matching: find.text('GitHub'),
    );
    expect(githubTile, findsOneWidget);

    // Selecting template closes dialog and opens embedded editor in right pane
    await tester.tap(githubTile);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(SidebarNav), findsOneWidget);
    expect(find.byType(ItemListPane), findsOneWidget);
    final editor =
        tester.widget<ItemEditorScreen>(find.byType(ItemEditorScreen));
    expect(editor.embedded, isTrue);
    expect(find.text('新建登录'), findsOneWidget);

    // Save embedded item -> transitions right pane to ItemDetailPane
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.byType(ItemEditorScreen), findsNothing);
    expect(find.byType(ItemDetailPane), findsOneWidget);
    expect(notifier.state.selectedItemId, 'created-item-1');
    expect(
      notifier.state.allUnlockedItems.any((i) => i.id == 'created-item-1'),
      isTrue,
    );
  });

  testWidgets(
      'Desktop settings button opens two-column secondary modal dialog with project sections',
      (tester) async {
    await pumpDesktopHome(tester);

    await tester.tap(find.byTooltip('设置与同步'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    final settingsWidget = tester.widget<SettingsScreen>(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(SettingsScreen),
      ),
    );
    expect(settingsWidget.isDialog, isTrue);

    // Left sidebar navigation items and header
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('VaultPass'), findsOneWidget);
    expect(find.text('安全与自动填充'), findsNWidgets(2)); // sidebar + section header
    expect(find.text('保险库管理'), findsOneWidget);
    expect(find.text('备份与迁移'), findsOneWidget);
    expect(find.text('外观与关于'), findsOneWidget);

    // Switch labels ('开启' / '关闭') present in dialog cards
    if (Platform.isWindows) {
      expect(find.text('开启'), findsWidgets);
    }
    expect(find.text('关闭'), findsWidgets);

    // Switch to 保险库管理
    await tester.tap(find.text('保险库管理'));
    await tester.pumpAndSettle();
    expect(find.text('修改主密码'), findsOneWidget);
    expect(find.text('WebDAV 云同步配置'), findsOneWidget);

    // Switch to 备份与迁移
    await tester.tap(find.text('备份与迁移'));
    await tester.pumpAndSettle();
    expect(find.text('导入密码文件（CSV / JSON / TXT）'), findsOneWidget);
    expect(find.text('导出密码（选择文件格式）'), findsOneWidget);

    // Switch to 外观与关于
    await tester.tap(find.text('外观与关于'));
    await tester.pumpAndSettle();
    expect(find.text('界面主题'), findsOneWidget);
    expect(find.text('强密码生成器'), findsOneWidget);
    expect(find.text('VaultPass 跨平台密码管理器'), findsOneWidget);

    // Close dialog via square close button
    await tester.tap(find.byTooltip('关闭设置'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(SidebarNav), findsOneWidget);
  });
}
