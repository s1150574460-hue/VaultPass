import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/home_shell.dart';
import 'package:vaultpass/ui/theme/app_theme.dart';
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

class _FakeSessionNotifier extends VaultSessionNotifier {
  _FakeSessionNotifier(this._initial);
  final VaultSessionState _initial;

  int lockAllCalls = 0;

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
  void setFilter(BrowseFilter filter) {
    if (filter == state.filter) return;
    state = state.copyWith(filter: filter);
  }

  @override
  Future<void> lockAll() async {
    lockAllCalls++;
  }
}

UnlockedVault _makeVault(List<VaultItem> items) {
  final now = DateTime.utc(2026, 12, 1);
  return UnlockedVault(
    summary: VaultSummary(
      id: 'v1',
      name: '主保险库',
      filePath: 'v1.vpvault',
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
      items: items,
      updatedAt: now,
    ),
    dek: VaultCrypto.generateRandomBytes(32),
  );
}

VaultItem _makeLoginItem(String id, String title) {
  final now = DateTime.utc(2026, 12, 1);
  return VaultItem(
    id: id,
    vaultId: 'v1',
    category: ItemCategory.login,
    title: title,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const allMenuLabels = ['文件', '查看', '项目', '工具', '帮助'];

  Future<_FakeSessionNotifier> pumpDesktopHome(
    WidgetTester tester, {
    String? selectedItemId = 'item-1',
  }) async {
    SharedPreferences.setMockInitialValues(const {});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vault = _makeVault([_makeLoginItem('item-1', 'Alpha')]);
    final notifier = _FakeSessionNotifier(
      VaultSessionState(
        phase: VaultScreenPhase.unlocked,
        vaults: [vault.summary],
        unlockedVaults: {'v1': vault},
        selectedVaultId: 'v1',
        selectedItemId: selectedItemId,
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
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return notifier;
  }

  Finder topMenuTextFinder(String label) {
    final topBarRow = find
        .ancestor(of: find.text('文件'), matching: find.byType(Row))
        .first;
    return find.descendant(of: topBarRow, matching: find.text(label));
  }

  void expectMenuButtonSelected(WidgetTester tester, String label, bool selected) {
    final textFinder = topMenuTextFinder(label);
    final semanticsFinder = find.ancestor(
      of: textFinder,
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.button == true,
      ),
    );
    final semantics = tester.widget<Semantics>(semanticsFinder.first);
    expect(semantics.properties.selected, selected,
        reason: '$label semantics.selected');
    expect(semantics.properties.expanded, selected,
        reason: '$label semantics.expanded');

    final containerFinder = find.ancestor(
      of: textFinder,
      matching: find.byType(AnimatedContainer),
    );
    final container = tester.widget<AnimatedContainer>(containerFinder.first);
    final decoration = container.decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    final text = tester.widget<Text>(textFinder);
    final primary = AppTheme.light().colorScheme.primary;

    if (selected) {
      expect(decoration.color, isNot(Colors.transparent),
          reason: '$label active background');
      expect(border.top.color, isNot(Colors.transparent),
          reason: '$label active border');
      expect(text.style?.color, primary, reason: '$label active text color');
    } else {
      expect(border.top.color, Colors.transparent,
          reason: '$label inactive border');
      expect(text.style?.color, isNot(primary),
          reason: '$label inactive text color');
    }
  }

  void expectOnlyMenuSelected(WidgetTester tester, String? activeLabel) {
    for (final label in allMenuLabels) {
      expectMenuButtonSelected(tester, label, label == activeLabel);
    }
  }

  group('Desktop top menu bar active state & hover switching', () {
    testWidgets(
        'highlights active menu button when opened and clears others',
        (tester) async {
      await pumpDesktopHome(tester);
      expectOnlyMenuSelected(tester, null);

      await tester.tap(topMenuTextFinder('查看'));
      await tester.pumpAndSettle();

      expectOnlyMenuSelected(tester, '查看');
      expect(find.text('显示项目计数'), findsOneWidget);
    });

    testWidgets(
        'hovering over other menu buttons switches open menu and highlight',
        (tester) async {
      await pumpDesktopHome(tester);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      await tester.tap(topMenuTextFinder('查看'));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '查看');
      expect(find.text('显示项目计数'), findsOneWidget);

      await gesture.moveTo(tester.getCenter(topMenuTextFinder('项目')));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '项目');
      expect(find.text('显示项目计数'), findsNothing);
      expect(find.text('复制用户名'), findsOneWidget);

      await gesture.moveTo(tester.getCenter(topMenuTextFinder('工具')));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '工具');
      expect(find.text('复制用户名'), findsNothing);
      expect(find.text('联网泄露检测 (k-匿名)'), findsOneWidget);

      await gesture.moveTo(tester.getCenter(topMenuTextFinder('帮助')));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '帮助');
      expect(find.text('联网泄露检测 (k-匿名)'), findsNothing);
      expect(find.text('关于 VaultPass'), findsOneWidget);

      await gesture.moveTo(tester.getCenter(topMenuTextFinder('文件')));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '文件');
      expect(find.text('关于 VaultPass'), findsNothing);
      expect(find.text('立即锁定'), findsOneWidget);
    });

    testWidgets(
        'hovering over menu buttons when closed does not open or select them',
        (tester) async {
      await pumpDesktopHome(tester);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      for (final label in allMenuLabels) {
        await gesture.moveTo(tester.getCenter(topMenuTextFinder(label)));
        await tester.pumpAndSettle();
        expectOnlyMenuSelected(tester, null);
        expect(find.byType(DesktopMenuItemWidget<String>), findsNothing);
      }
      expect(find.text('显示项目计数'), findsNothing);
      expect(find.text('立即锁定'), findsNothing);
    });

    testWidgets(
        'supports toggle close, outside tap close, Escape, ArrowLeft/ArrowRight, enabled & disabled item clicks',
        (tester) async {
      final notifier = await pumpDesktopHome(tester);

      // Toggle close by clicking the open menu button again.
      await tester.tap(topMenuTextFinder('查看'));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '查看');
      await tester.tap(topMenuTextFinder('查看'));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, null);
      expect(find.text('显示项目计数'), findsNothing);

      // Outside tap closes menu and clears selection.
      await tester.tap(topMenuTextFinder('查看'));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '查看');
      await tester.tapAt(const Offset(900, 500));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, null);
      expect(find.text('显示项目计数'), findsNothing);

      // Escape closes menu and clears selection.
      await tester.tap(topMenuTextFinder('查看'));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '查看');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, null);
      expect(find.text('显示项目计数'), findsNothing);

      // ArrowRight and ArrowLeft switch menus and move selection highlight.
      await tester.tap(topMenuTextFinder('查看'));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '查看');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '项目');
      expect(find.text('复制用户名'), findsOneWidget);

      // Clicking a disabled item in 项目 keeps the menu open.
      await tester.tap(find.text('复制电子邮件'));
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '项目');
      expect(find.text('复制用户名'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '查看');
      expect(find.text('显示项目计数'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expectOnlyMenuSelected(tester, '文件');
      expect(find.text('立即锁定'), findsOneWidget);

      // Selecting an enabled item runs its action and closes the menu.
      await tester.tap(find.text('立即锁定'));
      await tester.pumpAndSettle();
      expect(notifier.lockAllCalls, 1);
      expectOnlyMenuSelected(tester, null);
      expect(find.text('立即锁定'), findsNothing);
    });
  });
}
