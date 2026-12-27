import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/home_shell.dart';
import 'package:vaultpass/ui/screens/totp_screen.dart';
import 'package:vaultpass/ui/theme/app_theme.dart';
import 'package:vaultpass/ui/widgets/dashboard_pane.dart';
import 'package:vaultpass/ui/widgets/desktop_menu_bar.dart';
import 'package:vaultpass/ui/widgets/item_list_pane.dart';
import 'package:vaultpass/ui/widgets/sidebar_nav.dart';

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
  void setSearchQuery(String query) {
    if (query == state.searchQuery) return;
    state = state.copyWith(searchQuery: query);
  }

  @override
  void setSortOrder(ItemSortOrder order) {
    if (order == state.sortOrder) return;
    state = state.copyWith(sortOrder: order);
  }

  @override
  Future<void> checkBreachesOnline() async {}
}

UnlockedVault _makeVault(List<VaultItem> items) {
  final now = DateTime.utc(2026, 12, 1);
  const id = 'v1';
  const name = '个人保险库';
  return UnlockedVault(
    summary: VaultSummary(
      id: id,
      name: name,
      filePath: '$id.db',
      createdAt: now,
    ),
    header: VaultHeader(
      vaultId: id,
      vaultName: name,
      kdfParams: VaultCrypto.createDefaultKdfParams(),
      wrappedDek: const EncryptedBlob(
        nonceBase64: '',
        ciphertextBase64: '',
        macBase64: '',
      ),
      updatedAt: now,
    ),
    data: VaultData(
      vaultId: id,
      schemaVersion: 2,
      items: items,
      updatedAt: now,
    ),
    dek: VaultCrypto.generateRandomBytes(32),
  );
}

VaultItem _makeLoginItem(
  String id,
  String title, {
  String password = '',
  String totp = '',
  List<String> tags = const [],
}) {
  final now = DateTime.utc(2026, 12, 1);
  return VaultItem(
    id: id,
    vaultId: 'v1',
    category: ItemCategory.login,
    title: title,
    tags: tags,
    fields: [
      const ItemField(
        id: 'username',
        label: '用户名 / 账号',
        value: 'user@example.com',
        type: FieldType.text,
      ),
      if (password.isNotEmpty)
        ItemField(
          id: 'password',
          label: '密码',
          value: password,
          type: FieldType.password,
          isSensitive: true,
        ),
      if (totp.isNotEmpty)
        ItemField(
          id: 'totp',
          label: '动态验证码 (TOTP)',
          value: totp,
          type: FieldType.totp,
          isSensitive: true,
        ),
    ],
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<_FakeSessionNotifier> pumpDesktopHome(
    WidgetTester tester, {
    required List<VaultItem> items,
    String? selectedItemId,
  }) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final v1 = _makeVault(items);
    final notifier = _FakeSessionNotifier(
      VaultSessionState(
        phase: VaultScreenPhase.unlocked,
        vaults: [v1.summary],
        unlockedVaults: {'v1': v1},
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

  group('Top bar typography consistency', () {
    testWidgets(
        'all top bar menu labels and action buttons resolve to 13.5px w500',
        (tester) async {
      if (PlatformBridge.isWindows) {
        expect(
          AppTheme.light().textTheme.bodyMedium?.fontFamily,
          'Microsoft YaHei UI',
        );
        expect(
          AppTheme.dark().textTheme.bodyMedium?.fontFamily,
          'Microsoft YaHei UI',
        );
      }

      await pumpDesktopHome(
        tester,
        items: [_makeLoginItem('1', 'Alpha')],
      );

      final topBarRow = find
          .ancestor(of: find.text('文件'), matching: find.byType(Row))
          .first;
      for (final label in ['文件', '查看', '项目', '工具', '帮助', '新项目', '生成密码']) {
        final textFinder = find.descendant(
          of: topBarRow,
          matching: find.text(label),
        );
        expect(textFinder, findsOneWidget);
        final ctx = tester.element(textFinder);
        final defaultStyle = DefaultTextStyle.of(ctx).style;
        final widgetStyle = tester.widget<Text>(textFinder).style;
        final resolved = defaultStyle.merge(widgetStyle);
        expect(resolved.fontSize, 13.5, reason: 'fontSize for $label');
        expect(resolved.fontWeight, FontWeight.w500,
            reason: 'fontWeight for $label');
      }
    });
  });

  group('Desktop View (查看) menu', () {
    Finder menuItemText(String label) => find.descendant(
          of: find.byWidgetPredicate((w) => w is DesktopMenuItemWidget),
          matching: find.text(label),
        );

    testWidgets('displays all 9 reference items in exact order with shortcuts',
        (tester) async {
      await pumpDesktopHome(
        tester,
        items: [_makeLoginItem('1', 'Alpha', tags: const ['work'])],
      );

      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();

      const expectedLabels = [
        '显示项目计数',
        '隐藏敏感',
        '类别',
        '标签',
        '在侧栏审计',
        '显示旧密码',
        '其他',
        '上一组',
        '下一组',
      ];
      for (final label in expectedLabels) {
        expect(find.text(label), findsAtLeastNWidgets(1));
      }
      expect(find.text('Ctrl+up'), findsOneWidget);
      expect(find.text('Ctrl+down'), findsOneWidget);

      // Verify vertical ordering inside the open dropdown menu.
      var prevDy = -1.0;
      for (final label in expectedLabels) {
        final dy = tester.getTopLeft(menuItemText(label)).dy;
        expect(dy, greaterThan(prevDy), reason: '$label ordering');
        prevDy = dy;
      }

      // Old theme/sort items are no longer inside 查看.
      expect(find.text('浅色模式'), findsNothing);
      expect(find.text('按头衔排序'), findsNothing);
    });

    testWidgets(
        'toggles item counts, sidebar sections, dashboard old card, and sensitive field reveal',
        (tester) async {
      await pumpDesktopHome(
        tester,
        items: [
          _makeLoginItem(
            '1',
            'Alpha',
            password: 'TopSecretPassword1!',
            tags: const ['dev'],
          ),
        ],
        selectedItemId: '1',
      );

      final sidebarFinder = find.byType(SidebarNav);

      // 1. 显示项目计数 toggle hides/restores count labels in SidebarNav.
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('1')),
        findsWidgets,
      );
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('显示项目计数'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('1')),
        findsNothing,
      );

      // 2. 隐藏敏感 toggle reveals/masks password in ItemDetailPane and syncs 项目 menu.
      expect(find.text('TopSecretPassword1!'), findsNothing);
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('隐藏敏感'));
      await tester.pumpAndSettle();
      expect(find.text('TopSecretPassword1!'), findsOneWidget);

      await tester.tap(find.text('项目'));
      await tester.pumpAndSettle();
      expect(find.text('隐藏密码'), findsOneWidget);
      // Dismiss menu
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('隐藏敏感'));
      await tester.pumpAndSettle();
      expect(find.text('TopSecretPassword1!'), findsNothing);

      // 3. 类别 / 标签 / 在侧栏审计 / 显示旧密码 / 其他 toggles.
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('类别')),
        findsOneWidget,
      );
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(menuItemText('类别'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('类别')),
        findsNothing,
      );

      expect(
        find.descendant(of: sidebarFinder, matching: find.text('标签')),
        findsOneWidget,
      );
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(menuItemText('标签'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('标签')),
        findsNothing,
      );

      expect(
        find.descendant(of: sidebarFinder, matching: find.text('长期未换')),
        findsOneWidget,
      );
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('显示旧密码'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('长期未换')),
        findsNothing,
      );

      // Switch to Dashboard to confirm 长期未换 card is also hidden when 显示旧密码 is off.
      await tester.tap(find.descendant(
        of: sidebarFinder,
        matching: find.text('主页'),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(DashboardPane), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DashboardPane),
          matching: find.text('长期未换'),
        ),
        findsNothing,
      );

      // Toggle 在侧栏审计 and 其他 off.
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('在侧栏审计'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('安全审计')),
        findsNothing,
      );

      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(menuItemText('其他'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('其他')),
        findsNothing,
      );
    });

    testWidgets(
        '上一组 / 下一组 menu actions and Ctrl+Up / Ctrl+Down step visible groups',
        (tester) async {
      final notifier = await pumpDesktopHome(
        tester,
        items: [
          _makeLoginItem(
            '1',
            'Alpha',
            totp: 'JBSWY3DPEHPK3PXP',
          ),
        ],
      );

      // Start on 主页 (BrowseFilterKind.all), no item selected.
      expect(notifier.state.filter.kind, BrowseFilterKind.all);

      // Click 下一组 -> moves to 收藏夹
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下一组'));
      await tester.pumpAndSettle();
      expect(notifier.state.filter.kind, BrowseFilterKind.favorites);

      // Click 上一组 -> moves back to 主页
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('上一组'));
      await tester.pumpAndSettle();
      expect(notifier.state.filter.kind, BrowseFilterKind.all);

      // Hide 类别, 标签, 在侧栏审计 so visible groups are: 主页, 收藏夹, 密钥, 一次性代码, ...
      for (final label in ['类别', '标签', '在侧栏审计']) {
        await tester.tap(find.text('查看'));
        await tester.pumpAndSettle();
        await tester.tap(menuItemText(label));
        await tester.pumpAndSettle();
      }

      // Ctrl+ArrowDown steps through visible groups only, skipping hidden sections,
      // and opens TotpScreen when landing on 一次性代码.
      Future<void> sendCtrlArrow(LogicalKeyboardKey key) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
      }

      await sendCtrlArrow(LogicalKeyboardKey.arrowDown);
      expect(notifier.state.filter.kind, BrowseFilterKind.favorites);

      await sendCtrlArrow(LogicalKeyboardKey.arrowDown);
      expect(notifier.state.filter.kind, BrowseFilterKind.passkey);

      await sendCtrlArrow(LogicalKeyboardKey.arrowDown);
      expect(notifier.state.filter.kind, BrowseFilterKind.totp);
      expect(find.byType(TotpScreen), findsOneWidget);

      await sendCtrlArrow(LogicalKeyboardKey.arrowUp);
      expect(notifier.state.filter.kind, BrowseFilterKind.passkey);
      expect(find.byType(TotpScreen), findsNothing);
    });
  });

  group('Middle list keyboard letter/digit direct jump', () {
    test('ItemListPane.jumpCharForKey maps letters, digits, numpad, and ignores shifted digits',
        () {
      expect(
        ItemListPane.jumpCharForKey(LogicalKeyboardKey.keyA,
            shiftPressed: false),
        'A',
      );
      expect(
        ItemListPane.jumpCharForKey(LogicalKeyboardKey.keyZ,
            shiftPressed: true),
        'Z',
      );
      expect(
        ItemListPane.jumpCharForKey(LogicalKeyboardKey.digit5,
            shiftPressed: false),
        '5',
      );
      expect(
        ItemListPane.jumpCharForKey(LogicalKeyboardKey.numpad7,
            shiftPressed: false),
        '7',
      );
      expect(
        ItemListPane.jumpCharForKey(LogicalKeyboardKey.digit1,
            shiftPressed: true),
        isNull,
      );
      expect(
        ItemListPane.jumpCharForKey(LogicalKeyboardKey.space,
            shiftPressed: false),
        isNull,
      );
    });

    testWidgets(
        'jumps directly to matching letter/digit section, cycles within section, and respects text focus / editor state',
        (tester) async {
      final items = <VaultItem>[
        _makeLoginItem('n1', '12306'),
        _makeLoginItem('n5', '51网'),
        _makeLoginItem('a1', 'AI-openai'),
        _makeLoginItem('a2', 'Apple ID'),
        _makeLoginItem('a3', 'AS苑'),
        for (var i = 0; i < 12; i++)
          _makeLoginItem('b$i', 'B-${i.toString().padLeft(2, '0')}'),
        _makeLoginItem('z1', 'Zebra'),
      ];

      final notifier = await pumpDesktopHome(tester, items: items);

      // Press Z -> selects Zebra and scrolls the list down.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(notifier.state.selectedItemId, 'z1');
      expect(
        find.descendant(
          of: find.byType(ItemListPane),
          matching: find.text('Zebra'),
        ),
        findsOneWidget,
      );

      // Press 5 -> jumps back up to 51网 and shows header '5' at the top of viewport.
      await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
      await tester.pumpAndSettle();
      expect(notifier.state.selectedItemId, 'n5');
      final listTop = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(ItemListPane),
              matching: find.byType(ListView),
            ),
          )
          .dy;
      final header5RowTop = tester
          .getTopLeft(
            find
                .ancestor(
                  of: find.descendant(
                    of: find.byType(ItemListPane),
                    matching: find.text('5'),
                  ),
                  matching: find.byType(SizedBox),
                )
                .first,
          )
          .dy;
      expect((header5RowTop - listTop).abs(), lessThanOrEqualTo(0.1));

      // Press A repeatedly -> cycles through a1 -> a2 -> a3 -> a1.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      expect(notifier.state.selectedItemId, 'a1');

      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      expect(notifier.state.selectedItemId, 'a2');

      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      expect(notifier.state.selectedItemId, 'a3');

      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      expect(notifier.state.selectedItemId, 'a1');

      // Focusing search TextField prevents jumping on B; Escape unfocuses so B jumps.
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(notifier.state.selectedItemId, 'a1');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.pumpAndSettle();
      expect(notifier.state.selectedItemId, 'b0');

      // Opening desktop editor disables middle-list keyboard jump.
      await tester.tap(find.byIcon(LucideIcons.pencil));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.pump();
      expect(notifier.state.selectedItemId, 'b0');
    });
  });
}
