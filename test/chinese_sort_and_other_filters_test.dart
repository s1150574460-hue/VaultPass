import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/import_export/backup_service.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/utils/chinese_sort.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/widgets/item_list_pane.dart';
import 'package:vaultpass/ui/widgets/sidebar_nav.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(loaded: true);
}

class _TestSessionNotifier extends VaultSessionNotifier {
  _TestSessionNotifier(this._initial);

  final VaultSessionState _initial;

  @override
  VaultSessionState build() => _initial;

  @override
  void recordUserActivity() {}

  @override
  void setFilter(BrowseFilter filter) {
    state = state.copyWith(filter: filter);
  }

  @override
  void setSortOrder(ItemSortOrder order) {
    state = state.copyWith(sortOrder: order);
  }

  @override
  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }
}

VaultItem _makeItem({
  required String id,
  required String title,
  String subtitle = '',
  ItemCategory category = ItemCategory.login,
  List<ItemField> fields = const [],
  List<String> tags = const [],
  List<VaultAttachment> attachments = const [],
  bool isFavorite = false,
  bool isArchived = false,
  DateTime? deletedAt,
}) {
  final now = DateTime.utc(2026, 12, 1, 10, 0);
  return VaultItem(
    id: id,
    vaultId: 'v1',
    category: category,
    title: title,
    subtitle: subtitle,
    fields: fields,
    tags: tags,
    attachments: attachments,
    isFavorite: isFavorite,
    isArchived: isArchived,
    deletedAt: deletedAt,
    createdAt: now,
    updatedAt: now,
  );
}

VaultSessionState _makeSession(
  List<VaultItem> items, {
  BrowseFilter filter = const BrowseFilter(),
  ItemSortOrder sortOrder = ItemSortOrder.title,
}) {
  final now = DateTime.utc(2026, 12, 1);
  final summary = VaultSummary(
    id: 'v1',
    name: '主保险库',
    filePath: 'v1.db',
    storageEngine: 'sqlcipher',
    createdAt: now,
  );
  final header = VaultHeader(
    vaultId: 'v1',
    vaultName: '主保险库',
    kdfParams: const KdfParams(saltBase64: 'AAAAAAAAAAAAAAAAAAAAAA=='),
    wrappedDek: const EncryptedBlob(
      nonceBase64: 'AA==',
      ciphertextBase64: 'AA==',
      macBase64: 'AA==',
    ),
    updatedAt: now,
  );
  final unlocked = UnlockedVault(
    summary: summary,
    header: header,
    data: VaultData(vaultId: 'v1', items: items, updatedAt: now),
    dek: Uint8List(32),
  );
  return VaultSessionState(
    phase: VaultScreenPhase.unlocked,
    vaults: [summary],
    unlockedVaults: {'v1': unlocked},
    selectedVaultId: 'v1',
    filter: filter,
    sortOrder: sortOrder,
  );
}

void main() {
  group('ChineseSort Pinyin sorting and grouping', () {
    test('sorts Image 2 dataset in Pinyin order with subtitle tie-breaking', () {
      final items = [
        _makeItem(id: 'seq', title: '序号', category: ItemCategory.license),
        _makeItem(
          id: 'cc',
          title: '信用卡',
          subtitle: '邵培立',
          category: ItemCategory.creditCard,
        ),
        _makeItem(id: 'xrk', title: '向日葵', subtitle: '15735647063'),
        _makeItem(id: 'ms', title: '微软', subtitle: 'longbrawny@hotmail.com'),
        _makeItem(id: 'wy', title: '网易', subtitle: 'longbrawny@163.com'),
        _makeItem(id: 'ssb', title: '随申办', subtitle: '15735647063'),
        _makeItem(id: 'rmb', title: '数字RMB', subtitle: '15735647063'),
        _makeItem(
          id: 'misc-cn',
          title: '其他杂项',
          subtitle: '中国',
          category: ItemCategory.misc,
        ),
        _makeItem(
          id: 'misc-eve',
          title: '其他杂项',
          subtitle: 'EVE',
          category: ItemCategory.misc,
        ),
        _makeItem(
          id: 'misc-razer',
          title: '其他杂项',
          subtitle: '雷蛇备用码',
          category: ItemCategory.misc,
        ),
      ];

      final sorted = List<VaultItem>.from(items)
        ..sort(
          (a, b) => ChineseSort.compareTitlesChineseFirst(
            a.title,
            b.title,
            aSubtitle: a.derivedSubtitle,
            bSubtitle: b.derivedSubtitle,
          ),
        );

      expect(
        sorted.map((e) => '${e.title}:${e.derivedSubtitle}').toList(),
        [
          '其他杂项:EVE',
          '其他杂项:雷蛇备用码',
          '其他杂项:中国',
          '数字RMB:15735647063',
          '随申办:15735647063',
          '网易:longbrawny@163.com',
          '微软:longbrawny@hotmail.com',
          '向日葵:15735647063',
          '信用卡:邵培立',
          '序号:许可证',
        ],
      );

      final headers = sorted
          .map(
            (e) => ChineseSort.groupHeaderForTitle(
              e.title,
              byChineseFirstChar: true,
            ),
          )
          .toList();
      expect(headers, ['其', '其', '其', '数', '随', '网', '微', '向', '信', '序']);
    });

    test('orders CJK < ASCII letters < digits < symbols and keeps headers contiguous', () {
      final titles = [
        '@note',
        'WEMIX',
        '12306',
        'Apple',
        '新浪',
        '信用卡',
        '阿尔法',
        '中行',
        '招商',
      ];

      titles.sort(
        (a, b) => ChineseSort.compareTitlesChineseFirst(a, b),
      );

      expect(titles, [
        '阿尔法',
        '新浪',
        '信用卡',
        '招商',
        '中行',
        'Apple',
        'WEMIX',
        '12306',
        '@note',
      ]);

      final headers = titles
          .map((t) => ChineseSort.groupHeaderForTitle(t, byChineseFirstChar: true))
          .toList();
      expect(headers, ['阿', '新', '信', '招', '中', 'A', 'W', '1', '#']);
    });

    test('assigns rank 0 to 吖, puts unassigned 鿌/鿐/鿿 after normal CJK, and handles Ext-B surrogates', () {
      expect(ChineseSort.cjkPinyinRank(0x5416), 0);
      expect(ChineseSort.cjkPinyinRank(0x963F), 1);
      expect(ChineseSort.cjkPinyinRank(0x9FCC), greaterThanOrEqualTo(20943));
      expect(ChineseSort.cjkPinyinRank(0x9FD0), greaterThanOrEqualTo(20943));
      expect(ChineseSort.cjkPinyinRank(0x9FFF), greaterThanOrEqualTo(20943));

      final extB = '\u{20000}测试';
      expect(
        ChineseSort.groupHeaderForTitle(extB, byChineseFirstChar: true),
        '\u{20000}',
      );

      final list = ['\u9FFF测试', '\u9FCC测试', '作', '吖', '阿', extB];
      list.sort((a, b) => ChineseSort.compareTitlesChineseFirst(a, b));
      expect(list, ['吖', '阿', '作', '\u9FCC测试', '\u9FFF测试', extB]);
    });

    test('ChineseSort.keyFor/compareKeys matches compareTitlesChineseFirst', () {
      final pairs = [
        ('其他杂项', '中国'),
        ('其他杂项', 'EVE'),
        ('数字RMB', '15735647063'),
        ('  apple', 'sub'),
        ('Banana', 'sub'),
        ('12306', 'sub'),
        ('#tag', 'sub'),
      ];
      final byDirect = List.of(pairs)
        ..sort(
          (a, b) => ChineseSort.compareTitlesChineseFirst(
            a.$1,
            b.$1,
            aSubtitle: a.$2,
            bSubtitle: b.$2,
          ),
        );
      final keyed = pairs
          .map((p) => (p: p, key: ChineseSort.keyFor(p.$1, p.$2)))
          .toList()
        ..sort((a, b) => ChineseSort.compareKeys(a.key, b.key));
      expect(keyed.map((e) => e.p).toList(), byDirect);
    });
  });

  group('Passkey category & Other sidebar filters', () {
    test('ItemCategory.passkey, FieldType.passkey, and backup parser support passkeys', () {
      expect(ItemCategory.passkey.id, 'passkey');
      expect(ItemCategory.passkey.label, '密钥');
      expect(FieldType.passkey.id, 'passkey');

      final passkeyFields = ItemTemplates.defaultFieldsFor(ItemCategory.passkey);
      expect(passkeyFields.any((f) => f.type == FieldType.passkey), isTrue);

      final itemWithCategory = _makeItem(
        id: 'pk1',
        title: 'GitHub Passkey',
        category: ItemCategory.passkey,
      );
      expect(itemWithCategory.hasPasskey, isTrue);

      final itemWithField = _makeItem(
        id: 'pk2',
        title: 'Google Login',
        category: ItemCategory.login,
        fields: const [
          ItemField(
            id: 'pk',
            label: 'Passkey',
            value: 'cred-id-123',
            type: FieldType.passkey,
            isSensitive: true,
          ),
        ],
      );
      expect(itemWithField.hasPasskey, isTrue);

      final exported = VaultImportExportService.exportToJson([itemWithCategory]);
      final imported = VaultImportExportService.importFromJson(
        exported,
        vaultId: 'v1',
      );
      expect(imported.items.single.category, ItemCategory.passkey);
    });

    test('VaultSessionState filters passkey, totp, attachments, archived, trash and excludes archived from active views', () {
      final now = DateTime.utc(2026, 12, 1);
      final attachment = VaultAttachment(
        id: 'att-1',
        fileName: 'recovery.png',
        mimeType: 'image/png',
        sizeBytes: 128,
        sha256Hex: 'deadbeef',
        chunkCount: 1,
        createdAt: now,
      );

      final items = [
        _makeItem(
          id: 'active-login',
          title: 'WEMIX',
          category: ItemCategory.login,
          attachments: [attachment],
          tags: const ['常用'],
          isFavorite: true,
        ),
        _makeItem(
          id: 'active-passkey',
          title: 'Apple ID 密钥',
          category: ItemCategory.passkey,
        ),
        _makeItem(
          id: 'active-totp',
          title: 'Cloudflare',
          fields: const [
            ItemField(
              id: 'totp',
              label: 'TOTP',
              value: 'JBSWY3DPEHPK3PXP',
              type: FieldType.totp,
              isSensitive: true,
            ),
          ],
        ),
        _makeItem(
          id: 'archived-item',
          title: 'Old Account',
          category: ItemCategory.passkey,
          attachments: [attachment],
          tags: const ['已停用'],
          isFavorite: true,
          isArchived: true,
          fields: const [
            ItemField(
              id: 'totp',
              label: 'TOTP',
              value: 'JBSWY3DPEHPK3PXP',
              type: FieldType.totp,
              isSensitive: true,
            ),
          ],
        ),
        _makeItem(
          id: 'trashed-item',
          title: 'Deleted Account',
          deletedAt: now,
        ),
      ];

      final base = _makeSession(items);
      expect(base.activeItems.map((i) => i.id), [
        'active-login',
        'active-passkey',
        'active-totp',
      ]);
      expect(base.passkeyItems.map((i) => i.id), ['active-passkey']);
      expect(base.totpItems.map((i) => i.id), ['active-totp']);
      expect(base.attachmentItems.map((i) => i.id), ['active-login']);
      expect(base.archivedCount, 1);
      expect(base.trashCount, 1);
      expect(base.favoritesCount, 1);
      expect(base.allTags, ['常用']);

      expect(
        base
            .copyWith(filter: const BrowseFilter(kind: BrowseFilterKind.passkey))
            .filteredItems
            .map((i) => i.id),
        ['active-passkey'],
      );
      expect(
        base
            .copyWith(filter: const BrowseFilter(kind: BrowseFilterKind.totp))
            .filteredItems
            .map((i) => i.id),
        ['active-totp'],
      );
      expect(
        base
            .copyWith(
              filter: const BrowseFilter(kind: BrowseFilterKind.attachments),
            )
            .filteredItems
            .map((i) => i.id),
        ['active-login'],
      );
      expect(
        base
            .copyWith(
              filter: const BrowseFilter(kind: BrowseFilterKind.archived),
            )
            .filteredItems
            .map((i) => i.id),
        ['archived-item'],
      );
      expect(
        base
            .copyWith(filter: const BrowseFilter(kind: BrowseFilterKind.trash))
            .filteredItems
            .map((i) => i.id),
        ['trashed-item'],
      );
      expect(base.countForCategory(ItemCategory.login), 2);
      expect(base.countForCategory(ItemCategory.passkey), 1);
    });

    test('ItemSortOrder.title trims leading whitespace when sorting', () {
      final session = _makeSession([
        _makeItem(id: 'b', title: 'Beta'),
        _makeItem(id: 'a2', title: '  Apple'),
        _makeItem(id: 'a1', title: 'Alpha'),
      ], sortOrder: ItemSortOrder.title);
      expect(session.filteredItems.map((i) => i.id).toList(), ['a1', 'a2', 'b']);
    });

    test('TXT export/import round-trip preserves isArchived and FieldType.passkey', () {
      final item = _makeItem(
        id: 'arch-pk',
        title: 'GitHub',
        category: ItemCategory.login,
        isArchived: true,
        fields: const [
          ItemField(
            id: 'username',
            label: '用户名 / 账号',
            value: 'octocat',
            type: FieldType.text,
          ),
          ItemField(
            id: 'pk',
            label: '通行密钥 / 公钥',
            value: 'pk-credential-xyz',
            type: FieldType.passkey,
            isSensitive: true,
            isCustom: true,
          ),
        ],
      );

      final txt = VaultImportExportService.exportToTxt([item]);
      expect(txt, contains('归档: 是'));

      final imported = VaultImportExportService.importAuto(
        txt,
        vaultId: 'v1',
        fileExtension: 'txt',
      );
      expect(imported.items, hasLength(1));
      final restored = imported.items.single;
      expect(restored.isArchived, isTrue);
      expect(restored.hasPasskey, isTrue);
      final pkField = restored.fields.firstWhere((f) => f.value == 'pk-credential-xyz');
      expect(pkField.type, FieldType.passkey);
      expect(pkField.isSensitive, isTrue);
    });
  });

  group('Widget tests for SidebarNav & ItemListPane', () {
    testWidgets('SidebarNav displays 其他 section with all 5 items and counts',
        (tester) async {
      final now = DateTime.utc(2026, 12, 1);
      final attachment = VaultAttachment(
        id: 'att-1',
        fileName: 'pic.png',
        mimeType: 'image/png',
        sizeBytes: 64,
        sha256Hex: 'abcd',
        chunkCount: 1,
        createdAt: now,
      );
      final session = _makeSession([
        _makeItem(id: '1', title: 'WEMIX', attachments: [attachment]),
        _makeItem(
          id: '2',
          title: 'Passkey',
          category: ItemCategory.passkey,
        ),
        _makeItem(id: '3', title: 'Archived', isArchived: true),
        _makeItem(id: '4', title: 'Trashed', deletedAt: now),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_TestSettingsNotifier.new),
            vaultSessionProvider.overrideWith(() => _TestSessionNotifier(session)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 240,
                height: 900,
                child: SidebarNav(
                  isHomeSelected: true,
                  onSelectHome: () {},
                  onSelectFilter: (_) {},
                  onOpenTotp: () {},
                ),
              ),
            ),
          ),
        ),
      );

      // Scroll down to ensure the bottom "其他" section is built in the ListView.
      final listFinder = find.byType(ListView);
      await tester.drag(listFinder, const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(find.text('其他'), findsOneWidget);
      expect(find.text('密钥'), findsOneWidget);
      expect(find.text('一次性代码'), findsOneWidget);
      expect(find.text('附件'), findsOneWidget);
      expect(find.text('已归档'), findsOneWidget);
      expect(find.text('已丢弃'), findsOneWidget);
    });

    testWidgets(
        'ItemListPane groups by Chinese first char and shows attachment count in attachments view',
        (tester) async {
      final now = DateTime.utc(2026, 12, 1);
      final attachment = VaultAttachment(
        id: 'att-1',
        fileName: '微信图片.png',
        mimeType: 'image/png',
        sizeBytes: 256,
        sha256Hex: 'abcd',
        chunkCount: 1,
        createdAt: now,
      );
      final items = [
        _makeItem(id: '1', title: '序号', category: ItemCategory.license),
        _makeItem(id: '2', title: '信用卡', subtitle: '邵培立'),
        _makeItem(id: '3', title: '数字RMB', subtitle: '15735647063'),
        _makeItem(id: '4', title: '其他杂项', subtitle: 'EVE'),
        _makeItem(
          id: '5',
          title: 'WEMIX',
          subtitle: 'wemixbigwhite',
          attachments: [attachment],
        ),
      ];

      final session = _makeSession(
        items,
        sortOrder: ItemSortOrder.chineseFirstChar,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_TestSettingsNotifier.new),
            vaultSessionProvider.overrideWith(() => _TestSessionNotifier(session)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 800,
                child: ItemListPane(onItemTap: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('中文首字'), findsOneWidget);
      expect(find.text('其'), findsOneWidget);
      expect(find.text('数'), findsOneWidget);
      expect(find.text('信'), findsOneWidget);
      expect(find.text('序'), findsOneWidget);
      expect(find.text('W'), findsOneWidget);

      // Switch to attachments filter and verify subtitle renders "1 个附件".
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ItemListPane)),
      );
      container.read(vaultSessionProvider.notifier).setFilter(
            const BrowseFilter(kind: BrowseFilterKind.attachments),
          );
      await tester.pumpAndSettle();

      expect(find.text('WEMIX'), findsOneWidget);
      expect(find.text('1 个附件'), findsOneWidget);
    });

    testWidgets(
        'ItemListPane hides autofill button for archived items',
        (tester) async {
      final session = _makeSession(
        [
          _makeItem(
            id: 'active',
            title: 'Active Login',
            fields: const [
              ItemField(
                id: 'password',
                label: '密码',
                value: 'Secret123!',
                type: FieldType.password,
                isSensitive: true,
              ),
            ],
          ),
          _makeItem(
            id: 'arch',
            title: 'Archived Login',
            isArchived: true,
            fields: const [
              ItemField(
                id: 'password',
                label: '密码',
                value: 'OldSecret123!',
                type: FieldType.password,
                isSensitive: true,
              ),
            ],
          ),
        ],
        filter: const BrowseFilter(kind: BrowseFilterKind.archived),
      ).copyWith(
        pendingAutofill: const PendingAutofillRequest(
          webDomain: 'example.com',
          packageName: '',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_TestSettingsNotifier.new),
            vaultSessionProvider.overrideWith(() => _TestSessionNotifier(session)),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 600,
                child: ItemListPane(onItemTap: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Archived Login'), findsOneWidget);
      expect(find.text('填充'), findsNothing);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ItemListPane)),
      );
      container.read(vaultSessionProvider.notifier).setFilter(
            const BrowseFilter(kind: BrowseFilterKind.all),
          );
      await tester.pumpAndSettle();

      expect(find.text('Active Login'), findsOneWidget);
      expect(find.text('填充'), findsOneWidget);
    });
  });
}
