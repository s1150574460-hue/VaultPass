import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/app_info.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/security/boot_session_service.dart';
import 'package:vaultpass/state/app_providers.dart';

void main() {
  group('AppInfo & BootSessionService security policy', () {
    test('AppInfo version matches 2.6.1 release', () {
      expect(AppInfo.version, '2.6.1');
      expect(AppInfo.buildNumber, 24);
      expect(AppInfo.fullVersion, '2.6.1+24');
    });

    test(
        'isSameBoot enforces Windows/Darwin tolerance and strict Android equality',
        () {
      expect(
        BootSessionService.isSameBoot('win:1700000000', 'win:1700000050'),
        isTrue,
      );
      expect(
        BootSessionService.isSameBoot('win:1700000000', 'win:1700000500'),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot('darwin:1700000000', 'darwin:1700000090'),
        isTrue,
      );
      expect(
        BootSessionService.isSameBoot('darwin:1700000000', 'darwin:1700000500'),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot('darwin:1700000000', 'win:1700000000'),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot('android:5', 'android:5'),
        isTrue,
      );
      expect(
        BootSessionService.isSameBoot('android:5', 'android:6'),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot(
          'android-uuid:abc-123',
          'android-uuid:abc-123',
        ),
        isTrue,
      );
      expect(
        BootSessionService.isSameBoot(
          'android-uuid:abc-123',
          'android-uuid:def-456',
        ),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot(
          'android-time:1700000000',
          'android-time:1700000120',
        ),
        isTrue,
      );
      expect(
        BootSessionService.isSameBoot(
          'android-time:1700000000',
          'android-time:1700000121',
        ),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot(
          'android:5',
          'android-time:1700000000',
        ),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot(
          'android:5',
          'android-uuid:abc-123',
        ),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot(
          'android-uuid:abc-123',
          'android-time:1700000000',
        ),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot('android-time:0', 'android-time:0'),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot('win:0', 'win:10'),
        isFalse,
      );
      expect(
        BootSessionService.isSameBoot('darwin:-1', 'darwin:-1'),
        isFalse,
      );
      expect(BootSessionService.isSameBoot(null, 'win:1700000000'), isFalse);
      expect(BootSessionService.isSameBoot('win:1700000000', null), isFalse);
    });

    test('requires master password per vault and again after OS reboot',
        () async {
      SharedPreferences.setMockInitialValues({});
      var currentBootId = 'win:1700000000';
      final service = BootSessionService(
        bootIdProvider: () async => currentBootId,
      );

      expect(await service.hasUnlockedWithMasterInCurrentBoot('v1'), isFalse);
      expect(await service.hasUnlockedWithMasterInCurrentBoot('v2'), isFalse);

      await service.markMasterPasswordUnlocked('v1');
      expect(await service.hasUnlockedWithMasterInCurrentBoot('v1'), isTrue);
      expect(await service.hasUnlockedWithMasterInCurrentBoot('v2'), isFalse);

      final bootIds = await service.getUnlockedVaultIdsInCurrentBoot(['v1', 'v2']);
      expect(bootIds, {'v1'});

      // Simulate reboot (boot timestamp moves forward > 120s)
      currentBootId = 'win:1700003600';
      expect(await service.hasUnlockedWithMasterInCurrentBoot('v1'), isFalse);
    });

    test('VaultSessionState enforces per-vault boot/app-start and settingsLoaded policy',
        () {
      final vaultA = VaultSummary(
        id: 'v1',
        name: '主保险库',
        filePath: '/tmp/v1.vpx',
        biometricEnabled: true,
        createdAt: DateTime.utc(2026, 11, 27),
      );
      final vaultB = VaultSummary(
        id: 'v2',
        name: '工作保险库',
        filePath: '/tmp/v2.vpx',
        biometricEnabled: true,
        createdAt: DateTime.utc(2026, 11, 27),
      );

      // After OS reboot: blocked regardless of requireOnAppStart
      const postReboot = VaultSessionState(
        masterUnlockedVaultIdsThisOsBoot: {},
        masterUnlockedVaultIdsThisAppRun: {},
      );
      expect(
        postReboot.canUseBiometricQuickUnlock(vaultA, requireOnAppStart: false),
        isFalse,
      );
      expect(
        postReboot.biometricBlockReason(vaultA, requireOnAppStart: false),
        contains('系统已重启'),
      );

      // Same boot for vaultA only, cold app start
      const coldStartVaultA = VaultSessionState(
        masterUnlockedVaultIdsThisOsBoot: {'v1'},
        masterUnlockedVaultIdsThisAppRun: {},
      );
      expect(
        coldStartVaultA.canUseBiometricQuickUnlock(
          vaultA,
          requireOnAppStart: true,
        ),
        isFalse,
      );
      expect(
        coldStartVaultA.biometricBlockReason(vaultA, requireOnAppStart: true),
        contains('应用重新启动'),
      );
      expect(
        coldStartVaultA.canUseBiometricQuickUnlock(
          vaultA,
          requireOnAppStart: false,
        ),
        isTrue,
      );
      // Vault B is still blocked even when requireOnAppStart is false!
      expect(
        coldStartVaultA.canUseBiometricQuickUnlock(
          vaultB,
          requireOnAppStart: false,
        ),
        isFalse,
      );

      // Settings not yet loaded: always blocked to avoid cold-start race
      const unlockedBoth = VaultSessionState(
        masterUnlockedVaultIdsThisOsBoot: {'v1'},
        masterUnlockedVaultIdsThisAppRun: {'v1'},
      );
      expect(
        unlockedBoth.canUseBiometricQuickUnlock(
          vaultA,
          requireOnAppStart: true,
          settingsLoaded: false,
        ),
        isFalse,
      );
      expect(
        unlockedBoth.canUseBiometricQuickUnlock(
          vaultA,
          requireOnAppStart: true,
          settingsLoaded: true,
        ),
        isTrue,
      );
      expect(
        unlockedBoth.canUseBiometricQuickUnlock(
          vaultB,
          requireOnAppStart: true,
          settingsLoaded: true,
        ),
        isFalse,
      );
      expect(
        unlockedBoth.biometricBlockReason(vaultA, requireOnAppStart: true),
        isNull,
      );
    });
  });
}
