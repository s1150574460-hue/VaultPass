import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/home_shell.dart';
import 'package:vaultpass/ui/widgets/desktop_menu_bar.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(
        loaded: true,
        clipboardClearSeconds: 30,
        requireMasterPasswordOnAppStart: false,
      );
}

class _TestVisibilityNotifier extends AppWindowVisibilityNotifier {
  @override
  bool build() => true;
}

class _FakeHomeSessionNotifier extends VaultSessionNotifier {
  _FakeHomeSessionNotifier(this._initial);
  final VaultSessionState _initial;

  final List<String> copiedSensitiveValues = [];
  int duplicateCalls = 0;
  int archiveCalls = 0;
  int trashCalls = 0;
  int copyToVaultCalls = 0;

  @override
  VaultSessionState build() => _initial;

  @override
  void recordUserActivity() {}

  @override
  void selectItem(String? itemId) {
    state = itemId == null
        ? state.copyWith(clearSelectedItemId: true)
        : state.copyWith(selectedItemId: itemId);
  }

  @override
  Future<void> copySensitive(String value) async {
    copiedSensitiveValues.add(value);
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

  @override
  Future<VaultItem?> duplicateItem(VaultItem source) async {
    duplicateCalls++;
    final cloned = source.copyWith(
      id: '${source.id}-copy-$duplicateCalls',
      title: '${source.title} (副本)',
      isFavorite: false,
      isArchived: false,
      clearDeletedAt: true,
    );
    await saveItem(cloned);
    selectItem(cloned.id);
    return cloned;
  }

  @override
  Future<VaultItem?> copyItemToVault(
    VaultItem source,
    String targetVaultId,
  ) async {
    copyToVaultCalls++;
    final cloned = source.copyWith(
      id: '${source.id}-moved-$copyToVaultCalls',
      vaultId: targetVaultId,
      isArchived: false,
      clearDeletedAt: true,
    );
    await saveItem(cloned);
    return cloned;
  }

  @override
  Future<void> archiveItem(VaultItem item) async {
    archiveCalls++;
    await saveItem(item.copyWith(isArchived: true));
  }

  @override
  Future<void> unarchiveItem(VaultItem item) async {
    await saveItem(item.copyWith(isArchived: false));
  }

  @override
  Future<void> moveToTrash(VaultItem item) async {
    trashCalls++;
    await saveItem(item.copyWith(deletedAt: DateTime.now().toUtc()));
  }
}

UnlockedVault _makeUnlockedVault({
  required String id,
  required String name,
  required List<VaultItem> items,
}) {
  final now = DateTime.utc(2026, 12, 1);
  final summary = VaultSummary(
    id: id,
    name: name,
    filePath: '$id.db',
    createdAt: now,
  );
  final header = VaultHeader(
    vaultId: id,
    vaultName: name,
    kdfParams: VaultCrypto.createDefaultKdfParams(),
    wrappedDek: const EncryptedBlob(
      nonceBase64: '',
      ciphertextBase64: '',
      macBase64: '',
    ),
    updatedAt: now,
  );
  return UnlockedVault(
    summary: summary,
    header: header,
    data: VaultData(
      vaultId: id,
      schemaVersion: 2,
      items: items,
      updatedAt: now,
    ),
    dek: VaultCrypto.generateRandomBytes(32),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Model & URL helpers', () {
    test('VaultItem.copyableUsername distinguishes username from email', () {
      final now = DateTime.utc(2026, 12, 1);
      final withBoth = VaultItem(
        id: '1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'GitHub',
        fields: const [
          ItemField(
            id: 'username',
            label: '用户名 / 账号',
            value: 'octocat',
            type: FieldType.text,
          ),
          ItemField(
            id: 'email',
            label: '邮箱',
            value: 'octo@example.com',
            type: FieldType.email,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      expect(withBoth.copyableUsername, 'octocat');
      expect(withBoth.primaryEmail, 'octo@example.com');

      final emailOnly = VaultItem(
        id: '2',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'MailOnly',
        fields: const [
          ItemField(
            id: 'email',
            label: '邮箱',
            value: 'only@example.com',
            type: FieldType.email,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      expect(emailOnly.copyableUsername, isNull);
      expect(emailOnly.primaryEmail, 'only@example.com');
    });

    test('PlatformBridge.normalizeHttpUri validates http/https and rejects unsafe schemes',
        () {
      expect(
        PlatformBridge.normalizeHttpUri('example.com/login')?.toString(),
        'https://example.com/login',
      );
      expect(
        PlatformBridge.normalizeHttpUri('http://localhost:8080/auth')
            ?.toString(),
        'http://localhost:8080/auth',
      );
      expect(PlatformBridge.normalizeHttpUri('javascript:alert(1)'), isNull);
      expect(PlatformBridge.normalizeHttpUri('javascript:123'), isNull);
      expect(PlatformBridge.normalizeHttpUri('file:80/foo'), isNull);
      expect(PlatformBridge.normalizeHttpUri('file:///etc/passwd'), isNull);
      expect(PlatformBridge.normalizeHttpUri('data:123'), isNull);
      expect(
        PlatformBridge.normalizeHttpUri('https://example.com/\nfoo'),
        isNull,
      );
      expect(
        PlatformBridge.normalizeHttpUri('https://example.com/a b'),
        isNull,
      );
      expect(
        PlatformBridge.normalizeHttpUri('https://example.com/${'a' * 4100}'),
        isNull,
      );
      expect(PlatformBridge.normalizeHttpUri('   '), isNull);
    });
  });

  group('Desktop top 项目 menu & shortcuts', () {
    Future<_FakeHomeSessionNotifier> pumpDesktopHome(
      WidgetTester tester, {
      required VaultItem item,
      bool includeSecondVault = false,
    }) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final v1 = _makeUnlockedVault(id: 'v1', name: '主保险库', items: [item]);
      final v2 = _makeUnlockedVault(id: 'v2', name: '工作保险库', items: const []);
      final vaults = includeSecondVault ? [v1.summary, v2.summary] : [v1.summary];
      final unlockedMap = includeSecondVault
          ? {'v1': v1, 'v2': v2}
          : {'v1': v1};

      final notifier = _FakeHomeSessionNotifier(
        VaultSessionState(
          phase: VaultScreenPhase.unlocked,
          vaults: vaults,
          unlockedVaults: unlockedMap,
          selectedVaultId: 'v1',
          selectedItemId: item.id,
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

    VaultItem makePartialItem() {
      final now = DateTime.utc(2026, 12, 1);
      return VaultItem(
        id: 'item-1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'Test Account',
        fields: const [
          ItemField(
            id: 'username',
            label: '用户名 / 账号',
            value: 'alice',
            type: FieldType.text,
          ),
          ItemField(
            id: 'password',
            label: '密码',
            value: 'S3cret!Pass',
            type: FieldType.password,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
    }

    testWidgets(
        'renders reference menu items in order with dynamic enabled states',
        (tester) async {
      await pumpDesktopHome(
        tester,
        item: makePartialItem(),
        includeSecondVault: false,
      );

      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();

      const expectedLabels = [
        '复制',
        '归档',
        '移到垃圾桶',
        '复制用户名',
        '复制电子邮件',
        '复制密码',
        '显示密码',
        '复制 URL',
        '复制 OTP',
        '启动 URL',
        '更改类别',
        '添加到保险库',
      ];
      for (final label in expectedLabels) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Ctrl+D'), findsOneWidget);
      expect(find.text('Shift+Backspace'), findsOneWidget);
      expect(find.text('Backspace'), findsOneWidget);
      expect(find.text('Shift+Ctrl+U'), findsOneWidget);
      expect(find.text('Shift+Ctrl+E'), findsOneWidget);
      expect(find.text('Shift+Ctrl+P'), findsOneWidget);
      expect(find.text('Shift+Ctrl+H'), findsOneWidget);
      expect(find.text('Shift+Ctrl+R'), findsOneWidget);
      expect(find.text('Shift+Ctrl+T'), findsOneWidget);
      expect(find.text('Shift+Ctrl+L'), findsOneWidget);

      bool isMenuItemEnabled(String label) {
        final itemFinder = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (w) => w is DesktopMenuItemWidget,
          ),
        );
        return tester.widget<DesktopMenuItemWidget>(itemFinder).enabled;
      }

      expect(isMenuItemEnabled('复制'), isTrue);
      expect(isMenuItemEnabled('归档'), isTrue);
      expect(isMenuItemEnabled('移到垃圾桶'), isTrue);
      expect(isMenuItemEnabled('复制用户名'), isTrue);
      expect(isMenuItemEnabled('复制电子邮件'), isFalse);
      expect(isMenuItemEnabled('复制密码'), isTrue);
      expect(isMenuItemEnabled('显示密码'), isTrue);
      expect(isMenuItemEnabled('复制 URL'), isFalse);
      expect(isMenuItemEnabled('复制 OTP'), isFalse);
      expect(isMenuItemEnabled('启动 URL'), isFalse);
      expect(isMenuItemEnabled('更改类别'), isTrue);
      expect(isMenuItemEnabled('添加到保险库'), isFalse);
    });

    testWidgets(
        'supports duplicate, toggle password reveal, change category, add to vault, archive, and trash',
        (tester) async {
      final notifier = await pumpDesktopHome(
        tester,
        item: makePartialItem(),
        includeSecondVault: true,
      );

      // 1. 显示密码 -> reveals password in ItemDetailPane and flips label to 隐藏密码
      expect(find.text('S3cret!Pass'), findsNothing);
      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('显示密码'));
      await tester.pumpAndSettle();
      expect(find.text('S3cret!Pass'), findsOneWidget);

      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();
      expect(find.text('隐藏密码'), findsOneWidget);
      await tester.tap(find.text('隐藏密码'));
      await tester.pumpAndSettle();
      expect(find.text('S3cret!Pass'), findsNothing);

      // 2. 复制 -> duplicates item
      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('复制'));
      await tester.pumpAndSettle();
      expect(notifier.duplicateCalls, 1);
      expect(notifier.state.selectedItemId, 'item-1-copy-1');

      // 3. 更改类别 -> opens dialog and updates category
      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('更改类别'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('信用卡').last);
      await tester.pumpAndSettle();
      final updated = notifier.state.allUnlockedItems
          .firstWhere((i) => i.id == 'item-1-copy-1');
      expect(updated.category, ItemCategory.creditCard);

      // 4. 添加到保险库 -> copies to 工作保险库
      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加到保险库'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('工作保险库').last);
      await tester.pumpAndSettle();
      expect(notifier.copyToVaultCalls, 1);
      expect(notifier.state.unlockedVaults['v2']!.data.items.length, 1);

      // 5. 归档 -> archives selected item
      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('归档'));
      await tester.pumpAndSettle();
      expect(notifier.archiveCalls, 1);
      expect(notifier.state.selectedItemId, isNull);
    });

    testWidgets('Backspace does not delete item while typing in search field',
        (tester) async {
      final notifier = await pumpDesktopHome(
        tester,
        item: makePartialItem(),
      );

      final searchField = find.byType(TextField);
      await tester.tap(searchField);
      await tester.enterText(searchField, 'abc');
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(notifier.trashCalls, 0);
      expect(notifier.state.selectedItemId, 'item-1');

      // Unfocus search field -> Backspace moves selected item to trash
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(notifier.trashCalls, 1);
      expect(notifier.state.selectedItemId, isNull);
    });
  });
}
