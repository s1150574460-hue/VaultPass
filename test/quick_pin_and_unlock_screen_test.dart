import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/totp_screen.dart';
import 'package:vaultpass/ui/screens/unlock_screen.dart';

class _InMemoryKeyStore extends BiometricKeyStore {
  final Map<String, PinKeyEnvelope> pinEnvelopes = {};

  @override
  Future<void> savePinEnvelope(
    String vaultId,
    PinKeyEnvelope envelope,
  ) async {
    pinEnvelopes[vaultId] = envelope;
  }

  @override
  Future<PinKeyEnvelope?> readPinEnvelope(String vaultId) async =>
      pinEnvelopes[vaultId];

  @override
  Future<void> deletePinEnvelope(String vaultId) async {
    pinEnvelopes.remove(vaultId);
  }

  @override
  Future<void> deleteDek(String vaultId) async {}

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}
}

class _TestSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(
        loaded: true,
        requireMasterPasswordOnAppStart: false,
      );
}

class _TestVisibilityNotifier extends AppWindowVisibilityNotifier {
  _TestVisibilityNotifier(this._initialVisible);
  final bool _initialVisible;

  @override
  bool build() => _initialVisible;
}

class _RecordingSessionNotifier extends VaultSessionNotifier {
  _RecordingSessionNotifier(this._initial);

  final VaultSessionState _initial;
  int biometricUnlockCalls = 0;
  final List<String> pinAttempts = [];
  final List<String> passwordAttempts = [];

  @override
  VaultSessionState build() => _initial;

  @override
  void recordUserActivity() {}

  @override
  Future<bool> unlockWithBiometric(VaultSummary summary) async {
    biometricUnlockCalls++;
    return false;
  }

  @override
  Future<bool> unlockWithPin(VaultSummary summary, String pin) async {
    pinAttempts.add(pin);
    return true;
  }

  @override
  Future<bool> unlockWithPassword(
    VaultSummary summary,
    String masterPassword,
  ) async {
    passwordAttempts.add(masterPassword);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Quick PIN repository encryption & lockout', () {
    test('setQuickPin, unlockWithPin, attempt limit auto-disable, and disableQuickPin',
        () async {
      final tmpDir =
          await Directory.systemTemp.createTemp('vaultpass_quick_pin_test_');
      final ks = _InMemoryKeyStore();
      final repo = VaultRepository(
        keyStore: ks,
        rootDirProvider: () async => tmpDir,
      );
      try {
        final created = await repo.createVault(
          name: '主保险库',
          masterPassword: 'Master#Password2026',
        );

        await expectLater(
          () => repo.setQuickPin(created, '123'),
          throwsA(isA<VaultDecryptionException>()),
        );
        await expectLater(
          () => repo.setQuickPin(created, '    '),
          throwsA(isA<VaultDecryptionException>()),
        );

        await repo.setQuickPin(created, '246810');
        var list = await repo.listVaults();
        expect(list.single.pinEnabled, isTrue);
        expect(ks.pinEnvelopes[created.summary.id], isNotNull);

        final unlocked = await repo.unlockWithPin(list.single, '246810');
        expect(unlocked.summary.id, created.summary.id);
        VaultCrypto.zeroize(unlocked.dek);

        for (var attempt = 1; attempt <= 4; attempt++) {
          await expectLater(
            () => repo.unlockWithPin(list.single, '000000'),
            throwsA(
              isA<VaultDecryptionException>().having(
                (e) => e.message,
                'message',
                contains('还可尝试 ${5 - attempt} 次'),
              ),
            ),
          );
          expect(ks.pinEnvelopes[created.summary.id]?.failedAttempts, attempt);
        }

        // 5th consecutive failure disables PIN and wipes stored envelope
        await expectLater(
          () => repo.unlockWithPin(list.single, '000000'),
          throwsA(
            isA<VaultDecryptionException>().having(
              (e) => e.message,
              'message',
              contains('已停用快捷 PIN'),
            ),
          ),
        );
        list = await repo.listVaults();
        expect(list.single.pinEnabled, isFalse);
        expect(ks.pinEnvelopes[created.summary.id], isNull);

        // Re-enable and verify pre-locked envelope (>= 5 failures) disables PIN without unlocking
        await repo.setQuickPin(created, '1357');
        final preLockedEnv = ks.pinEnvelopes[created.summary.id]!;
        ks.pinEnvelopes[created.summary.id] =
            preLockedEnv.copyWith(failedAttempts: VaultRepository.maxPinFailedAttempts);
        list = await repo.listVaults();
        await expectLater(
          () => repo.unlockWithPin(list.single, '1357'),
          throwsA(
            isA<VaultDecryptionException>().having(
              (e) => e.message,
              'message',
              contains('已停用快捷 PIN'),
            ),
          ),
        );
        list = await repo.listVaults();
        expect(list.single.pinEnabled, isFalse);
        expect(ks.pinEnvelopes[created.summary.id], isNull);

        // Re-enable and explicitly disable
        await repo.setQuickPin(created, '1357');
        list = await repo.listVaults();
        expect(list.single.pinEnabled, isTrue);
        await repo.disableQuickPin(list.single);
        list = await repo.listVaults();
        expect(list.single.pinEnabled, isFalse);
        expect(ks.pinEnvelopes[created.summary.id], isNull);

        // Re-enable and verify deleteVault cleans up PIN envelope
        await repo.setQuickPin(created, '9876');
        expect(ks.pinEnvelopes[created.summary.id], isNotNull);
        await repo.deleteVault(created.summary.id);
        expect(ks.pinEnvelopes[created.summary.id], isNull);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });
  });

  group('VaultSessionState Quick PIN policy', () {
    test('canUsePinQuickUnlock enforces OS boot and requireOnAppStart policy', () {
      final vault = VaultSummary(
        id: 'v1',
        name: '主保险库',
        filePath: 'v1.db',
        pinEnabled: true,
        createdAt: DateTime.utc(2026, 12, 1),
      );

      const postReboot = VaultSessionState(
        masterUnlockedVaultIdsThisOsBoot: {},
        masterUnlockedVaultIdsThisAppRun: {},
      );
      expect(
        postReboot.canUsePinQuickUnlock(vault, requireOnAppStart: false),
        isFalse,
      );
      expect(
        postReboot.pinBlockReason(vault, requireOnAppStart: false),
        contains('系统已重启'),
      );

      const coldStart = VaultSessionState(
        masterUnlockedVaultIdsThisOsBoot: {'v1'},
        masterUnlockedVaultIdsThisAppRun: {},
      );
      expect(
        coldStart.canUsePinQuickUnlock(vault, requireOnAppStart: true),
        isFalse,
      );
      expect(
        coldStart.canUsePinQuickUnlock(vault, requireOnAppStart: false),
        isTrue,
      );

      const activeRun = VaultSessionState(
        masterUnlockedVaultIdsThisOsBoot: {'v1'},
        masterUnlockedVaultIdsThisAppRun: {'v1'},
      );
      expect(
        activeRun.canUsePinQuickUnlock(vault, requireOnAppStart: true),
        isTrue,
      );
    });
  });

  group('UnlockScreen UI & no background popup behavior', () {
    VaultSessionState buildLockedState({
      bool pinEnabled = true,
      bool biometricEnabled = true,
    }) {
      final summary = VaultSummary(
        id: 'v1',
        name: '主保险库',
        filePath: 'v1.db',
        pinEnabled: pinEnabled,
        biometricEnabled: biometricEnabled,
        createdAt: DateTime.utc(2026, 12, 1),
      );
      return VaultSessionState(
        phase: VaultScreenPhase.locked,
        vaults: [summary],
        selectedVaultId: 'v1',
        masterUnlockedVaultIdsThisOsBoot: const {'v1'},
        masterUnlockedVaultIdsThisAppRun: const {'v1'},
      );
    }

    testWidgets(
        'does NOT auto-prompt biometric when mounted after auto-lock and supports PIN / Master Password switching',
        (tester) async {
      final notifier = _RecordingSessionNotifier(buildLockedState());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(() => notifier),
            appWindowVisibleProvider
                .overrideWith(() => _TestVisibilityNotifier(true)),
          ],
          child: const MaterialApp(home: UnlockScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Must NOT auto-trigger Windows Hello / biometric popup!
      expect(notifier.biometricUnlockCalls, 0);

      // Defaults to PIN mode
      expect(find.text('PIN 码'), findsOneWidget);
      expect(find.text('使用主密码解锁'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '246810');
      await tester.tap(find.byIcon(LucideIcons.arrowRight));
      await tester.pump();
      expect(notifier.pinAttempts, ['246810']);

      // Switch to Master Password mode
      await tester.tap(find.byIcon(LucideIcons.keyRound));
      await tester.pumpAndSettle();

      expect(find.text('主密码'), findsOneWidget);
      expect(find.text('使用 PIN 码解锁'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Master#123');
      await tester.tap(find.byIcon(LucideIcons.arrowRight));
      await tester.pump();
      expect(notifier.passwordAttempts, ['Master#123']);

      // Explicit tap on biometric icon triggers biometric once
      await tester.tap(find.byIcon(LucideIcons.fingerprint));
      await tester.pump();
      expect(notifier.biometricUnlockCalls, 1);
    });

    testWidgets(
        'does not steal focus while window is hidden, then focuses input when window becomes visible',
        (tester) async {
      final notifier = _RecordingSessionNotifier(
        buildLockedState(pinEnabled: true, biometricEnabled: false),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(() => notifier),
            appWindowVisibleProvider
                .overrideWith(() => _TestVisibilityNotifier(false)),
          ],
          child: const MaterialApp(home: UnlockScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isFalse);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(UnlockScreen)),
      );
      container.read(appWindowVisibleProvider.notifier).setVisible(true);
      await tester.pumpAndSettle();

      expect(editable.focusNode.hasFocus, isTrue);

      await tester.enterText(find.byType(TextField), '2468');
      expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
          '2468');

      // Hiding window clears entered text and unfocuses field
      container.read(appWindowVisibleProvider.notifier).setVisible(false);
      await tester.pumpAndSettle();

      expect(editable.focusNode.hasFocus, isFalse);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
    });

    testWidgets(
        'centers lock content vertically across window heights and scrolls on short viewports',
        (tester) async {
      Future<void> pumpWithSize(Size size) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notifier = _RecordingSessionNotifier(
          buildLockedState(pinEnabled: false, biometricEnabled: false),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              settingsProvider.overrideWith(() => _TestSettingsNotifier()),
              vaultSessionProvider.overrideWith(() => notifier),
              appWindowVisibleProvider
                  .overrideWith(() => _TestVisibilityNotifier(true)),
            ],
            child: const MaterialApp(home: UnlockScreen()),
          ),
        );
        await tester.pumpAndSettle();
      }

      // 600px height: content group midpoint equals viewport center (300)
      await pumpWithSize(const Size(1000, 600));
      var badgeRect =
          tester.getRect(find.byKey(const ValueKey('unlock_badge')));
      var webdavRect =
          tester.getRect(find.byKey(const ValueKey('unlock_webdav_button')));
      var groupCenterY = (badgeRect.top + webdavRect.bottom) / 2;
      expect(groupCenterY, closeTo(300.0, 2.0));
      final badgeYAt600 = badgeRect.top;

      // 1000px height: content group moves down synchronously and stays centered (500)
      await pumpWithSize(const Size(1000, 1000));
      badgeRect = tester.getRect(find.byKey(const ValueKey('unlock_badge')));
      webdavRect =
          tester.getRect(find.byKey(const ValueKey('unlock_webdav_button')));
      groupCenterY = (badgeRect.top + webdavRect.bottom) / 2;
      expect(groupCenterY, closeTo(500.0, 2.0));
      expect(badgeRect.top - badgeYAt600, closeTo(200.0, 2.0));

      // 320px short viewport: does not overflow
      await pumpWithSize(const Size(1000, 320));
      expect(tester.takeException(), isNull);
    });
  });

  group('TotpScreen archived item filtering', () {
    testWidgets('excludes archived and deleted items from displayed 2FA list',
        (tester) async {
      final now = DateTime.utc(2026, 12, 1);
      final summary = VaultSummary(
        id: 'v1',
        name: '主保险库',
        filePath: 'v1.db',
        createdAt: now,
      );
      final activeItem = VaultItem(
        id: 'i1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'GitHub',
        fields: const [
          ItemField(
            id: 'totp-1',
            label: 'TOTP',
            value: 'JBSWY3DPEHPK3PXP',
            type: FieldType.totp,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final archivedItem = VaultItem(
        id: 'i2',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'Archived TOTP',
        isArchived: true,
        fields: const [
          ItemField(
            id: 'totp-2',
            label: 'TOTP',
            value: 'JBSWY3DPEHPK3PXP',
            type: FieldType.totp,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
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
          items: [activeItem, archivedItem],
          updatedAt: now,
        ),
        dek: VaultCrypto.generateRandomBytes(32),
      );

      final notifier = _RecordingSessionNotifier(
        VaultSessionState(
          phase: VaultScreenPhase.unlocked,
          vaults: [summary],
          unlockedVaults: {'v1': unlocked},
          selectedVaultId: 'v1',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(() => notifier),
            appWindowVisibleProvider
                .overrideWith(() => _TestVisibilityNotifier(true)),
          ],
          child: const MaterialApp(home: TotpScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('Archived TOTP'), findsNothing);
    });
  });
}
