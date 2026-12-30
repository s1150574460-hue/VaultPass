import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';

class _TestHardwareKeyStore extends BiometricKeyStore {
  final Map<String, Uint8List> legacyDeks = {};
  final Map<String, HardwareKeyEnvelope> hwEnvelopes = {};

  @override
  Future<void> saveDek(String vaultId, Uint8List dek) async {
    legacyDeks[vaultId] = Uint8List.fromList(dek);
  }

  @override
  Future<Uint8List?> readDek(String vaultId) async => legacyDeks[vaultId];

  @override
  Future<bool> hasLegacyDek(String vaultId) async =>
      legacyDeks.containsKey(vaultId);

  @override
  Future<void> deleteLegacyDek(String vaultId) async {
    legacyDeks.remove(vaultId);
  }

  @override
  Future<void> saveHardwareEnvelope(
    String vaultId,
    HardwareKeyEnvelope envelope,
  ) async {
    hwEnvelopes[vaultId] = envelope;
  }

  @override
  Future<HardwareKeyEnvelope?> readHardwareEnvelope(String vaultId) async =>
      hwEnvelopes[vaultId];

  @override
  Future<void> deleteHardwareEnvelope(String vaultId) async {
    hwEnvelopes.remove(vaultId);
  }

  @override
  Future<void> deleteDek(String vaultId) async {
    legacyDeks.remove(vaultId);
    hwEnvelopes.remove(vaultId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 2B hardware keystore abstraction', () {
    test('HardwareKeyEnvelope serializes and parses cleanly and rejects invalid JSON',
        () {
      const env = HardwareKeyEnvelope(
        version: 1,
        platform: 'android',
        backing: 'strongbox',
        wrappedBase64: 'YWJj',
        ivBase64: 'MTIzNDU2Nzg5MDEy',
      );
      final encoded = jsonEncode(env.toJson());
      final parsed = HardwareKeyEnvelope.fromJsonString(encoded);
      expect(parsed, isNotNull);
      expect(parsed!.platform, 'android');
      expect(parsed.backing, 'strongbox');
      expect(parsed.wrappedBase64, 'YWJj');
      expect(parsed.ivBase64, 'MTIzNDU2Nzg5MDEy');

      expect(HardwareKeyEnvelope.fromJsonString('not-json'), isNull);
      expect(HardwareKeyEnvelope.fromJsonString('{"backing":"tee"}'), isNull);
    });

    test('VaultRepository saves hardware envelope, clears legacy DEK, and unlocks with resolved DEK',
        () async {
      final tmpDir =
          await Directory.systemTemp.createTemp('vaultpass_hw_repo_test_');
      final ks = _TestHardwareKeyStore();
      final repo = VaultRepository(
        keyStore: ks,
        rootDirProvider: () async => tmpDir,
      );
      try {
        final created = await repo.createVault(
          name: 'HW Vault',
          masterPassword: 'HwMaster#2026',
          enableBiometric: true,
        );
        expect(await ks.hasLegacyDek(created.summary.id), isTrue);
        expect(await repo.getBiometricBackingMode(created.summary.id), 'legacy');

        await repo.saveHardwareBiometricDek(
          created.summary,
          const HardwareKeyEnvelope(
            platform: 'windows',
            backing: 'tpm_cng',
            wrappedBase64: 'c2VhbGVkLWRlaw==',
          ),
        );
        expect(await ks.hasLegacyDek(created.summary.id), isFalse);
        expect(await repo.getBiometricBackingMode(created.summary.id), 'tpm_cng');

        final dekCopy = Uint8List.fromList(created.dek);
        final unlocked = await repo.unlockWithResolvedDek(created.summary, dekCopy);
        expect(unlocked.summary.id, created.summary.id);
        expect(unlocked.dek, equals(created.dek));

        // Wrong resolved DEK fails and zeroizes the provided buffer
        final badDek = Uint8List.fromList(List<int>.filled(32, 0xAA));
        await expectLater(
          () => repo.unlockWithResolvedDek(created.summary, badDek),
          throwsA(isA<VaultDecryptionException>()),
        );
        expect(badDek, everyElement(0));

        await repo.disableBiometricForSummary(created.summary);
        expect(await repo.getBiometricBackingMode(created.summary.id), 'none');

        VaultCrypto.zeroize(created.dek);
        VaultCrypto.zeroize(unlocked.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test('PlatformBridge hardware keystore handles seal, unseal, and KEY_INVALIDATED',
        skip: !(Platform.isWindows || Platform.isAndroid)
            ? 'Requires Windows or Android PlatformBridge channel'
            : null,
        () async {
      final channelName = Platform.isAndroid
          ? 'com.vaultpass.app/native'
          : 'com.vaultpass.app/windows_native';
      final channel = MethodChannel(channelName);
      var invalidated = false;
      var deletedVaultId = '';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'hardwareKeyCapability':
            return <String, dynamic>{
              'supported': true,
              'backing': 'tpm_cng',
            };
          case 'sealDekHardware':
            final args = call.arguments as Map<Object?, Object?>;
            return <String, dynamic>{
              'wrappedBase64': 'sealed_${args['dekBase64']}',
              'ivBase64': 'iv_12bytes',
              'backing': 'tpm_cng',
            };
          case 'unsealDekHardware':
            if (invalidated) {
              throw PlatformException(
                code: 'KEY_INVALIDATED',
                message: 'Biometric enrollment changed',
              );
            }
            final args = call.arguments as Map<Object?, Object?>;
            final wrapped = args['wrappedBase64'] as String;
            return <String, dynamic>{
              'dekBase64': wrapped.replaceFirst('sealed_', ''),
            };
          case 'deleteHardwareKey':
            deletedVaultId =
                (call.arguments as Map<Object?, Object?>)['vaultId'] as String;
            return null;
          default:
            return null;
        }
      });

      try {
        final cap = await PlatformBridge.getHardwareKeyCapability();
        expect(cap.supported, isTrue);
        expect(cap.isHardwareBacked, isTrue);
        expect(cap.backing, 'tpm_cng');

        final origDek = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
        final sealed = await PlatformBridge.sealDekHardware(
          vaultId: 'v-hw-1',
          dek: origDek,
          reason: 'Bind test',
        );
        expect(sealed, isNotNull);
        expect(sealed!.backing, 'tpm_cng');

        final unsealed = await PlatformBridge.unsealDekHardware(
          vaultId: 'v-hw-1',
          wrappedBase64: sealed.wrappedBase64,
          ivBase64: sealed.ivBase64,
          backing: sealed.backing,
          reason: 'Unseal test',
        );
        expect(unsealed, equals(origDek));

        invalidated = true;
        await expectLater(
          () => PlatformBridge.unsealDekHardware(
            vaultId: 'v-hw-1',
            wrappedBase64: sealed.wrappedBase64,
            ivBase64: sealed.ivBase64,
            backing: sealed.backing,
            reason: 'Unseal invalidated',
          ),
          throwsA(
            isA<HardwareKeyException>().having(
              (e) => e.code,
              'code',
              'KEY_INVALIDATED',
            ),
          ),
        );

        await PlatformBridge.deleteHardwareKey('v-hw-1');
        expect(deletedVaultId, 'v-hw-1');
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      }
    });

    test(
        'VaultRepository.patchSummary preserves biometricEnabled during concurrent sync metadata writes and persists across restart',
        () async {
      final tmpDir =
          await Directory.systemTemp.createTemp('vaultpass_patch_summary_');
      final ks = _TestHardwareKeyStore();
      final repo = VaultRepository(
        keyStore: ks,
        rootDirProvider: () async => tmpDir,
      );
      try {
        final created = await repo.createVault(
          name: 'Sync Bio Vault',
          masterPassword: 'SyncBio#2026',
          enableBiometric: false,
        );
        final syncedAt = DateTime.utc(2026, 12, 30, 7, 0);

        await Future.wait([
          repo.saveHardwareBiometricDek(
            created.summary,
            const HardwareKeyEnvelope(
              platform: 'android',
              backing: 'tee',
              wrappedBase64: 'c2VhbGVk',
              ivBase64: 'aXY=',
            ),
          ),
          repo.patchSummary(
            created.summary.id,
            (v) => v.copyWith(lastSyncedAt: syncedAt),
          ),
        ]);

        // Simulate app restart with a fresh VaultRepository instance reading vaults_index.json.
        repo.closeAllStores();
        final freshRepo = VaultRepository(
          keyStore: ks,
          rootDirProvider: () async => tmpDir,
        );
        final reloaded = await freshRepo.listVaults();
        expect(reloaded, hasLength(1));
        expect(reloaded.single.id, created.summary.id);
        expect(reloaded.single.biometricEnabled, isTrue);
        expect(reloaded.single.lastSyncedAt, syncedAt);

        VaultCrypto.zeroize(created.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test(
        'concurrent patchSummary and listVaults avoid index corruption and unknown vaultId is a safe no-op',
        () async {
      final tmpDir =
          await Directory.systemTemp.createTemp('vaultpass_patch_stress_');
      final ks = _TestHardwareKeyStore();
      final repo = VaultRepository(
        keyStore: ks,
        rootDirProvider: () async => tmpDir,
      );
      try {
        final created = await repo.createVault(
          name: 'Stress Vault',
          masterPassword: 'Stress#2026',
          enableBiometric: true,
        );
        final lastSynced = DateTime.utc(2026, 12, 30, 8, 30);

        final ops = <Future<Object?>>[
          for (var i = 0; i < 12; i++) ...[
            repo.listVaults(),
            repo.patchSummary(
              created.summary.id,
              (v) => v.copyWith(
                lastSyncedAt: lastSynced.subtract(Duration(seconds: 12 - i)),
              ),
            ),
          ],
          repo.patchSummary(
            created.summary.id,
            (v) => v.copyWith(lastSyncedAt: lastSynced),
          ),
          repo.patchSummary(
            'non-existent-vault-id',
            (v) => v.copyWith(biometricEnabled: false),
          ),
        ];
        final results = await Future.wait(ops);
        for (final r in results) {
          expect(r, isA<List<VaultSummary>>());
          final list = r! as List<VaultSummary>;
          expect(list, hasLength(1));
          expect(list.single.biometricEnabled, isTrue);
        }

        final reloaded = await repo.listVaults();
        expect(reloaded, hasLength(1));
        expect(reloaded.single.biometricEnabled, isTrue);
        expect(reloaded.single.lastSyncedAt, lastSynced);

        final bakFile = File(
          '${tmpDir.path}${Platform.pathSeparator}vaults${Platform.pathSeparator}vaults_index.json.bak',
        );
        expect(await bakFile.exists(), isFalse);

        VaultCrypto.zeroize(created.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });
  });
}
