import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/security/password_audit.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/l10n/l10n.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/audit_screen.dart';
import 'package:vaultpass/ui/widgets/dashboard_pane.dart';

class _TestSessionNotifier extends VaultSessionNotifier {
  _TestSessionNotifier(this._initial);
  final VaultSessionState _initial;

  @override
  VaultSessionState build() => _initial;

  @override
  void recordUserActivity() {}

  void emit(VaultSessionState next) {
    state = next;
  }
}

UnlockedVault _makeVault({
  required String id,
  required String name,
  required List<VaultItem> items,
}) {
  final now = DateTime.utc(2026, 12, 3);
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
      kdfParams: const KdfParams(saltBase64: 'AAAAAAAAAAAAAAAAAAAAAA=='),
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

VaultItem _makeLoginItem({
  required String id,
  required String vaultId,
  required String title,
  required String password,
  DateTime? createdAt,
  List<String> tags = const [],
  String totp = '',
  bool archived = false,
}) {
  final ts = createdAt ?? DateTime.utc(2026, 12, 1);
  return VaultItem(
    id: id,
    vaultId: vaultId,
    category: ItemCategory.login,
    title: title,
    fields: [
      const ItemField(
        id: 'username',
        label: '用户名 / 账号',
        value: 'user@example.com',
        type: FieldType.text,
      ),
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
    tags: tags,
    isArchived: archived,
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  group('VaultSessionState cross-copyWith memoization', () {
    test('preserves derived cache identity on unrelated copyWith updates and invalidates selectively',
        () {
      final items = [
        _makeLoginItem(
          id: 'it-1',
          vaultId: 'v1',
          title: 'GitHub',
          password: 'G9!vQ2#xL8@pK4\$z',
          tags: const ['dev'],
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        _makeLoginItem(
          id: 'it-2',
          vaultId: 'v1',
          title: 'Email',
          password: 'R7^mT3&wN9*bC5!q',
          tags: const ['mail'],
        ),
      ];
      final v1 = _makeVault(id: 'v1', name: '主保险库', items: items);
      final s0 = VaultSessionState(
        phase: VaultScreenPhase.unlocked,
        vaults: [v1.summary],
        unlockedVaults: {'v1': v1},
        selectedVaultId: 'v1',
      );

      // Warm up all derived getters on s0.
      final all0 = s0.allUnlockedItems;
      final active0 = s0.activeItems;
      final tags0 = s0.allTags;
      final audit0 = s0.auditReport;
      final filtered0 = s0.filteredItems;
      final totp0 = s0.totpItems;
      expect(s0.itemById('it-1')?.title, 'GitHub');
      expect(s0.itemById('missing'), isNull);

      // 1. Unrelated updates (clipboardCountdown, selectedItemId, lastSyncMessage)
      final sTick = s0.copyWith(
        clipboardCountdown: 29,
        selectedItemId: 'it-1',
        lastSyncMessage: '已同步',
      );
      expect(identical(sTick.allUnlockedItems, all0), isTrue);
      expect(identical(sTick.activeItems, active0), isTrue);
      expect(identical(sTick.allTags, tags0), isTrue);
      expect(identical(sTick.auditReport, audit0), isTrue);
      expect(identical(sTick.filteredItems, filtered0), isTrue);
      expect(identical(sTick.totpItems, totp0), isTrue);
      expect(sTick.itemById('it-2')?.title, 'Email');

      // 2. Search/filter/sort updates preserve auditReport, allTags, totpItems
      final sSearch = sTick.copyWith(searchQuery: 'git');
      expect(identical(sSearch.allUnlockedItems, all0), isTrue);
      expect(identical(sSearch.activeItems, active0), isTrue);
      expect(identical(sSearch.allTags, tags0), isTrue);
      expect(identical(sSearch.auditReport, audit0), isTrue);
      expect(identical(sSearch.totpItems, totp0), isTrue);
      expect(sSearch.filteredItems.map((e) => e.id).toList(), ['it-1']);

      // 3. breachCountsByItemId invalidates auditReport & breachedItems, keeps allUnlockedItems/allTags
      final sBreach = sSearch.copyWith(
        breachCountsByItemId: const {'it-2': 12},
      );
      expect(identical(sBreach.allUnlockedItems, all0), isTrue);
      expect(identical(sBreach.activeItems, active0), isTrue);
      expect(identical(sBreach.allTags, tags0), isTrue);
      expect(identical(sBreach.auditReport, audit0), isFalse);
      expect(sBreach.breachedItems.map((e) => e.id).toList(), ['it-2']);

      // 4. unlockedVaults change invalidates all caches
      final v1Updated = v1.copyWith(
        data: v1.data.copyWith(
          items: [
            ...items,
            _makeLoginItem(
              id: 'it-3',
              vaultId: 'v1',
              title: 'Cloud',
              password: 'W4#zX8!cV2@bN6\$m',
              tags: const ['ops'],
            ),
          ],
        ),
      );
      final sNewVault = sBreach.copyWith(unlockedVaults: {'v1': v1Updated});
      expect(identical(sNewVault.allUnlockedItems, all0), isFalse);
      expect(sNewVault.allUnlockedItems.length, 3);
      expect(sNewVault.allTags, ['dev', 'mail', 'ops']);
      expect(sNewVault.itemById('it-3')?.title, 'Cloud');
    });
  });

  group('PasswordAuditService accuracy & performance', () {
    test('detects base-similar, distance<=2, boundary distance=3, reused, weak, old, missing 2FA, and expiring cards',
        () {
      final now = DateTime.utc(2026, 12, 3);
      final oldDate = now.subtract(const Duration(days: 220));
      final items = [
        // Base-similar pair
        _makeLoginItem(
          id: 'base-a',
          vaultId: 'v1',
          title: 'Base A',
          password: 'MySecret123',
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        _makeLoginItem(
          id: 'base-b',
          vaultId: 'v1',
          title: 'Base B',
          password: 'MySecret456',
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        // Edit distance 1 pair (substitution at index 9)
        _makeLoginItem(
          id: 'ed1-a',
          vaultId: 'v1',
          title: 'ED1 A',
          password: 'AlphaBeta99!',
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        _makeLoginItem(
          id: 'ed1-b',
          vaultId: 'v1',
          title: 'ED1 B',
          password: 'AlphaBeta98!',
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        // Edit distance 2 pair
        _makeLoginItem(
          id: 'ed2-a',
          vaultId: 'v1',
          title: 'ED2 A',
          password: 'DeltaGamma#10',
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        _makeLoginItem(
          id: 'ed2-b',
          vaultId: 'v1',
          title: 'ED2 B',
          password: 'DeltaGxxma#10',
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        // Distinct item with edit distance 3 from DeltaGamma#10 -> NOT similar
        _makeLoginItem(
          id: 'ed3-distinct',
          vaultId: 'v1',
          title: 'ED3 Distinct',
          password: 'DexxxGamma#10',
          totp: 'JBSWY3DPEHPK3PXP',
        ),
        // Reused + Weak + Old + Missing 2FA
        _makeLoginItem(
          id: 'reused-1',
          vaultId: 'v1',
          title: 'Weak Reused 1',
          password: '123456',
          createdAt: oldDate,
        ),
        _makeLoginItem(
          id: 'reused-2',
          vaultId: 'v1',
          title: 'Weak Reused 2',
          password: '123456',
          createdAt: oldDate,
        ),
        // Expiring credit card
        VaultItem(
          id: 'card-exp',
          vaultId: 'v1',
          category: ItemCategory.creditCard,
          title: 'Visa',
          fields: const [
            ItemField(
              id: 'expiry',
              label: '有效期 (MM/YY)',
              value: '12/26',
              type: FieldType.date,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final report = PasswordAuditService.analyze(items, now: now);
      final similarIds = report.similarItems.map((e) => e.id).toSet();
      expect(similarIds, containsAll(['base-a', 'base-b', 'ed1-a', 'ed1-b', 'ed2-a', 'ed2-b', 'reused-1', 'reused-2']));
      expect(similarIds.contains('ed3-distinct'), isFalse);
      expect(report.reusedCount, 2);
      expect(report.weakItems.map((e) => e.id).toSet(), {'reused-1', 'reused-2'});
      expect(report.oldItems.map((e) => e.id).toSet(), {'reused-1', 'reused-2'});
      expect(report.missing2faItems.map((e) => e.id).toSet(), {'reused-1', 'reused-2'});
      expect(report.expiringCards.map((e) => e.id).toSet(), {'card-exp'});
    });

    test('250-item password audit completes quickly', () {
      final now = DateTime.utc(2026, 12, 3);
      final items = List.generate(250, (i) {
        final p = 'K9!m${(i * 7919).toRadixString(36)}#P${(i + 17) * 31}qZ\$';
        return _makeLoginItem(
          id: 'bench-$i',
          vaultId: 'v1',
          title: 'Service $i',
          password: p,
          totp: i.isEven ? 'JBSWY3DPEHPK3PXP' : '',
        );
      });

      final sw = Stopwatch()..start();
      final report = PasswordAuditService.analyze(items, now: now);
      sw.stop();

      expect(report.totalChecked, 250);
      expect(sw.elapsedMilliseconds, lessThan(1500));
    });
  });

  group('UI narrowed watches skip unrelated rebuilds', () {
    testWidgets('DashboardPane and AuditScreen do not rebuild on clipboardCountdown ticks',
        (tester) async {
      final v1 = _makeVault(
        id: 'v1',
        name: '主保险库',
        items: [
          _makeLoginItem(
            id: 'it-1',
            vaultId: 'v1',
            title: 'GitHub',
            password: 'Strong#Pass!2026',
          ),
        ],
      );
      final initialState = VaultSessionState(
        phase: VaultScreenPhase.unlocked,
        vaults: [v1.summary],
        unlockedVaults: {'v1': v1},
        selectedVaultId: 'v1',
        clipboardCountdown: 30,
      );
      final notifier = _TestSessionNotifier(initialState);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vaultSessionProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            home: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: DashboardPane(
                      onSelectAuditFilter: (_) {},
                      onOpenTotp: () {},
                    ),
                  ),
                  const Expanded(
                    child: AuditScreen(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dashEl = tester.element(find.byType(DashboardPane));
      final auditEl = tester.element(find.byType(AuditScreen));
      var dashDirty = false;
      var auditDirty = false;

      // Tick clipboardCountdown 3 times -> neither DashboardPane nor AuditScreen becomes dirty.
      for (var sec = 29; sec >= 27; sec--) {
        notifier.emit(notifier.state.copyWith(clipboardCountdown: sec));
        dashDirty = dashDirty || dashEl.dirty;
        auditDirty = auditDirty || auditEl.dirty;
        await tester.pump();
      }
      expect(dashDirty, isFalse);
      expect(auditDirty, isFalse);

      // Update breachCountsByItemId -> DashboardPane becomes dirty while AuditScreen stays clean until weak/old/reused/2FA changes.
      notifier.emit(
        notifier.state.copyWith(
          breachCountsByItemId: const {'it-1': 5},
        ),
      );
      expect(dashEl.dirty, isTrue);
      await tester.pumpAndSettle();
    });
  });
}
