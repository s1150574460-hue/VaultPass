import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';

void main() {
  group('VaultCrypto', () {
    test('encrypts and decrypts `.vpx` vault container with Argon2id + AES-256-GCM',
        () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-1',
        vaultName: 'Test Vault',
        masterPassword: 'CorrectHorseBatteryStaple!2026',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );

      final now = DateTime.utc(2026, 1, 1);
      final data = VaultData(
        vaultId: 'v-1',
        updatedAt: now,
        items: [
          VaultItem(
            id: 'item-1',
            vaultId: 'v-1',
            category: ItemCategory.login,
            title: 'GitHub',
            fields: const [
              ItemField(
                id: 'u',
                label: '用户名',
                value: 'alice',
                type: FieldType.text,
              ),
              ItemField(
                id: 'p',
                label: '密码',
                value: 'S3cur3Pass#99',
                type: FieldType.password,
                isSensitive: true,
              ),
            ],
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );

      final envelope = await VaultCrypto.encryptVaultContainer(
        data: data,
        header: keys.header,
        dek: keys.dek,
      );

      final decrypted = await VaultCrypto.decryptVaultContainer(
        envelope,
        masterPassword: 'CorrectHorseBatteryStaple!2026',
        useIsolate: false,
      );

      expect(decrypted.data.items.length, 1);
      expect(decrypted.data.items.first.title, 'GitHub');
      expect(decrypted.data.items.first.primaryPassword, 'S3cur3Pass#99');
    });

    test('fails decryption with wrong master password', () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-2',
        vaultName: 'Vault 2',
        masterPassword: 'RightPassword123!',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );
      final data = VaultData(
        vaultId: 'v-2',
        items: const [],
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final envelope = await VaultCrypto.encryptVaultContainer(
        data: data,
        header: keys.header,
        dek: keys.dek,
      );

      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          envelope,
          masterPassword: 'WrongPassword',
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
    });

    test('detects tampered ciphertext and supports master password rotation',
        () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-3',
        vaultName: 'Vault 3',
        masterPassword: 'OldPassword#1',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );
      final data = VaultData(
        vaultId: 'v-3',
        items: const [],
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      final newHeader = await VaultCrypto.rewrapHeaderWithNewPassword(
        currentHeader: keys.header,
        dek: keys.dek,
        newMasterPassword: 'NewPassword#2',
        useIsolate: false,
      );

      final envelope = await VaultCrypto.encryptVaultContainer(
        data: data,
        header: newHeader,
        dek: keys.dek,
      );

      // Old password must fail; new password must succeed
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          envelope,
          masterPassword: 'OldPassword#1',
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );

      final ok = await VaultCrypto.decryptVaultContainer(
        envelope,
        masterPassword: 'NewPassword#2',
        useIsolate: false,
      );
      expect(ok.header.vaultId, 'v-3');

      // Tamper ciphertext byte
      final map = jsonDecode(envelope) as Map<String, dynamic>;
      final payload = map['payload'] as Map<String, dynamic>;
      final rawCipher = payload['ciphertext'] as String;
      payload['ciphertext'] =
          '${rawCipher.substring(0, rawCipher.length - 2)}AA';
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          jsonEncode(map),
          masterPassword: 'NewPassword#2',
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
    });

    test('rejects unsafe KDF parameters and zeroizes sensitive buffers',
        () async {
      expect(
        () => const KdfParams(
          algorithm: 'pbkdf2',
          saltBase64: 'AAAAAAAAAAAAAAAAAAAAAA==',
        ).validate(),
        throwsA(isA<VaultDecryptionException>()),
      );
      expect(
        () => const KdfParams(
          memoryKiB: 99999999,
          saltBase64: 'AAAAAAAAAAAAAAAAAAAAAA==',
        ).validate(),
        throwsA(isA<VaultDecryptionException>()),
      );
      expect(
        () => const KdfParams(
          saltBase64: 'AAAA',
        ).validate(),
        throwsA(isA<VaultDecryptionException>()),
      );

      final secret = Uint8List.fromList([1, 2, 3, 4, 5, 6]);
      VaultCrypto.zeroize(secret);
      expect(secret, everyElement(0));
    });

    test('VaultRepository.verifyMasterPassword verifies master password strictly',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('vaultpass_repo_test_');
      final repo = VaultRepository(rootDirProvider: () async => tmpDir);
      try {
        final unlocked = await repo.createVault(
          name: 'Test',
          masterPassword: 'ExportVerify#2026',
          enableBiometric: false,
        );

        expect(
          await repo.verifyMasterPassword(
            unlocked,
            'ExportVerify#2026',
            useIsolate: false,
          ),
          isTrue,
        );
        expect(
          await repo.verifyMasterPassword(
            unlocked,
            'WrongPassword!',
            useIsolate: false,
          ),
          isFalse,
        );
        VaultCrypto.zeroize(unlocked.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test('defaults new vaults to formatVersion 2 and rejects tampered header KDF/wrappedDek',
        () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-aad-2',
        vaultName: 'AAD v2 Vault',
        masterPassword: 'StrongPassword#2026',
        useIsolate: false,
        memoryKiB: 8192,
        iterations: 2,
      );
      expect(keys.header.formatVersion, VaultHeader.currentFormatVersion);

      final data = VaultData(
        vaultId: 'v-aad-2',
        items: const [],
        updatedAt: DateTime.utc(2026, 2, 1),
      );
      final envelope = await VaultCrypto.encryptVaultContainer(
        data: data,
        header: keys.header,
        dek: keys.dek,
      );

      // Tamper KDF iterations in header (downgrade attempt)
      final tamperedKdfMap = jsonDecode(envelope) as Map<String, dynamic>;
      ((tamperedKdfMap['header'] as Map<String, dynamic>)['kdfParams']
          as Map<String, dynamic>)['iterations'] = 1;
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          jsonEncode(tamperedKdfMap),
          masterPassword: 'StrongPassword#2026',
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          jsonEncode(tamperedKdfMap),
          dek: keys.dek,
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );

      // Tamper wrappedDek ciphertext even when unlocking with cached DEK
      final tamperedDekMap = jsonDecode(envelope) as Map<String, dynamic>;
      final wDek = (tamperedDekMap['header']
          as Map<String, dynamic>)['wrappedDek'] as Map<String, dynamic>;
      final cipher = wDek['ciphertext'] as String;
      wDek['ciphertext'] = '${cipher.substring(0, cipher.length - 2)}AA';
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          jsonEncode(tamperedDekMap),
          dek: keys.dek,
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
    });

    test(
        'reads legacy formatVersion 1 headers/containers, blocks v1 creation or downgrade tampering, and upgrades v1 to v2',
        () async {
      final kdfParams = VaultCrypto.createDefaultKdfParams(
        memoryKiB: 4096,
        iterations: 1,
      );
      final kek = await VaultCrypto.deriveKek(
        'LegacyPwd#1',
        kdfParams,
        useIsolate: false,
      );
      final dek = VaultCrypto.generateRandomBytes(32);

      // Creating new v1 wrapped DEKs must still be rejected under v2.0+ policy.
      await expectLater(
        () => VaultCrypto.wrapDek(
          dek,
          kek,
          vaultId: 'v-legacy-1',
          formatVersion: 1,
          kdfParams: kdfParams,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );

      // Construct an authentic legacy v1 header and .vpx container.
      final legacyWrappedDek = await VaultCrypto.encryptAesGcm(
        dek,
        kek,
        aad: Uint8List.fromList(utf8.encode('dek:v-legacy-1')),
      );
      final v1Header = VaultHeader(
        formatVersion: 1,
        vaultId: 'v-legacy-1',
        vaultName: 'Legacy Vault',
        kdfParams: kdfParams,
        wrappedDek: legacyWrappedDek,
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final v1Data = VaultData(
        vaultId: 'v-legacy-1',
        items: const [],
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final v1Envelope = await VaultCrypto.encryptVaultContainer(
        data: v1Data,
        header: v1Header,
        dek: dek,
      );

      final decryptedV1ByPwd = await VaultCrypto.decryptVaultContainer(
        v1Envelope,
        masterPassword: 'LegacyPwd#1',
        useIsolate: false,
      );
      expect(decryptedV1ByPwd.header.formatVersion, 1);
      final decryptedV1ByDek = await VaultCrypto.decryptVaultContainer(
        v1Envelope,
        dek: dek,
        useIsolate: false,
      );
      expect(decryptedV1ByDek.header.formatVersion, 1);

      // Upgrade v1 header -> v2 using existing KEK (no Argon2id re-run)
      final upgradedInPlace = await VaultCrypto.upgradeHeaderToV2(
        legacyHeader: v1Header,
        dek: dek,
        kek: kek,
      );
      expect(upgradedInPlace.formatVersion, VaultHeader.currentFormatVersion);
      final upgradedDek = await VaultCrypto.unwrapDek(
        upgradedInPlace.wrappedDek,
        kek,
        vaultId: upgradedInPlace.vaultId,
        formatVersion: upgradedInPlace.formatVersion,
        kdfParams: upgradedInPlace.kdfParams,
      );
      expect(upgradedDek, dek);

      final v2Keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-modern-2',
        vaultName: 'Modern Vault',
        masterPassword: 'LegacyPwd#1',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );

      // Out-of-range format versions (0 or future 3) must be rejected.
      for (final badVersion in const [0, 3]) {
        final badJson = v2Keys.header.toJson()..['formatVersion'] = badVersion;
        expect(
          () => VaultHeader.fromJson(badJson),
          throwsA(isA<VaultDecryptionException>()),
        );
      }

      // Downgrading a v2 container header to formatVersion 1 must still fail AAD/wrap checks.
      final v2Data = VaultData(
        vaultId: 'v-modern-2',
        items: const [],
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final v2RawEnvelope = await VaultCrypto.encryptVaultContainer(
        data: v2Data,
        header: v2Keys.header,
        dek: v2Keys.dek,
      );
      final downgradedMap = jsonDecode(v2RawEnvelope) as Map<String, dynamic>;
      (downgradedMap['header'] as Map<String, dynamic>)['formatVersion'] = 1;
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          jsonEncode(downgradedMap),
          masterPassword: 'LegacyPwd#1',
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          jsonEncode(downgradedMap),
          dek: v2Keys.dek,
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );

      // Password rotation keeps formatVersion == 2 and decrypts cleanly.
      final rotatedHeader = await VaultCrypto.rewrapHeaderWithNewPassword(
        currentHeader: v1Header,
        dek: dek,
        newMasterPassword: 'NewPwd#2026',
        useIsolate: false,
      );
      expect(rotatedHeader.formatVersion, VaultHeader.currentFormatVersion);

      final v2Envelope = await VaultCrypto.encryptVaultContainer(
        data: v1Data,
        header: rotatedHeader,
        dek: dek,
      );
      final decryptedV2 = await VaultCrypto.decryptVaultContainer(
        v2Envelope,
        masterPassword: 'NewPwd#2026',
        useIsolate: false,
      );
      expect(decryptedV2.header.formatVersion, 2);

      VaultCrypto.zeroize(kek);
      VaultCrypto.zeroize(dek);
      VaultCrypto.zeroize(upgradedDek);
      VaultCrypto.zeroize(decryptedV1ByPwd.dek);
      VaultCrypto.zeroize(decryptedV1ByDek.dek);
      VaultCrypto.zeroize(v2Keys.dek);
      VaultCrypto.zeroize(decryptedV2.dek);
    });

    test('Rust native crypto engine matches pure Dart byte-for-byte across KDF and .vpx v2 containers',
        () async {
      if (!Platform.isWindows) return;
      expect(VaultCrypto.isNativeCryptoActive, isTrue);

      final kdfParams = VaultCrypto.createDefaultKdfParams(
        memoryKiB: 19456,
        iterations: 2,
        parallelism: 1,
      );
      const pwd = 'CrossEngineMaster#2026!中文';

      final swRust = Stopwatch()..start();
      VaultCrypto.preferNativeBackend = true;
      final rustKek = await VaultCrypto.deriveKek(
        pwd,
        kdfParams,
        useIsolate: false,
      );
      swRust.stop();

      final swDart = Stopwatch()..start();
      VaultCrypto.preferNativeBackend = false;
      final dartKek = await VaultCrypto.deriveKek(
        pwd,
        kdfParams,
        useIsolate: false,
      );
      swDart.stop();
      VaultCrypto.preferNativeBackend = true;

      expect(rustKek, equals(dartKek));
      // ignore: avoid_print
      print(
        'Argon2id 19456KiB/2iters: Rust=${swRust.elapsedMilliseconds}ms vs Dart=${swDart.elapsedMilliseconds}ms',
      );

      try {
        // 1. Encrypt v2 with Rust -> Decrypt with pure Dart
        VaultCrypto.preferNativeBackend = true;
        final keysRust = await VaultCrypto.createNewVaultKeys(
          vaultId: 'cross-v2',
          vaultName: 'Cross Engine',
          masterPassword: pwd,
          useIsolate: false,
          memoryKiB: 4096,
          iterations: 1,
        );
        final data = VaultData(
          vaultId: 'cross-v2',
          updatedAt: DateTime.utc(2026, 3, 1),
          items: [
            VaultItem(
              id: 'i-1',
              vaultId: 'cross-v2',
              category: ItemCategory.login,
              title: 'CrossCheck',
              fields: const [
                ItemField(
                  id: 'p',
                  label: '密码',
                  value: 'MySecret#99',
                  type: FieldType.password,
                  isSensitive: true,
                ),
              ],
              createdAt: DateTime.utc(2026, 3, 1),
              updatedAt: DateTime.utc(2026, 3, 1),
            ),
          ],
        );
        final rustEnvelope = await VaultCrypto.encryptVaultContainer(
          data: data,
          header: keysRust.header,
          dek: keysRust.dek,
        );

        VaultCrypto.preferNativeBackend = false;
        final dartDecrypted = await VaultCrypto.decryptVaultContainer(
          rustEnvelope,
          masterPassword: pwd,
          useIsolate: false,
        );
        expect(dartDecrypted.data.items.single.primaryPassword, 'MySecret#99');

        // 2. Encrypt with pure Dart -> Decrypt with Rust
        final dartEnvelope = await VaultCrypto.encryptVaultContainer(
          data: dartDecrypted.data,
          header: dartDecrypted.header,
          dek: dartDecrypted.dek,
        );
        VaultCrypto.preferNativeBackend = true;
        final rustDecrypted = await VaultCrypto.decryptVaultContainer(
          dartEnvelope,
          masterPassword: pwd,
          useIsolate: false,
        );
        expect(rustDecrypted.data.items.single.primaryPassword, 'MySecret#99');

        VaultCrypto.zeroize(keysRust.dek);
        VaultCrypto.zeroize(dartDecrypted.dek);
        VaultCrypto.zeroize(rustDecrypted.dek);
      } finally {
        VaultCrypto.preferNativeBackend = true;
        VaultCrypto.zeroize(rustKek);
        VaultCrypto.zeroize(dartKek);
      }
    });

    test('distinguishes wrong master password from tampered payload error messages',
        () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-err-msg',
        vaultName: 'Test',
        masterPassword: 'CorrectMaster#2026',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );
      final data = VaultData(
        vaultId: 'v-err-msg',
        items: const [],
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      final envelope = await VaultCrypto.encryptVaultContainer(
        data: data,
        header: keys.header,
        dek: keys.dek,
      );
      final wrongKek = await VaultCrypto.deriveKek(
        'WrongMaster#2026',
        keys.header.kdfParams,
        useIsolate: false,
      );
      try {
        // 1. Wrong password in unwrapDek reports password error without scaring corruption wording.
        await expectLater(
          () => VaultCrypto.unwrapDek(
            keys.header.wrappedDek,
            wrongKek,
            vaultId: keys.header.vaultId,
            formatVersion: keys.header.formatVersion,
            kdfParams: keys.header.kdfParams,
          ),
          throwsA(
            isA<VaultDecryptionException>()
                .having((e) => e.isAuthFailure, 'isAuthFailure', isTrue)
                .having(
                  (e) => e.message,
                  'message',
                  '主密码错误，请检查后重试',
                )
                .having(
                  (e) => e.message,
                  'no corruption wording',
                  allOf(isNot(contains('损坏')), isNot(contains('数据完整性'))),
                ),
          ),
        );

        // 2. Wrong password in decryptVaultContainer also reports password error.
        await expectLater(
          () => VaultCrypto.decryptVaultContainer(
            envelope,
            masterPassword: 'WrongMaster#2026',
            useIsolate: false,
          ),
          throwsA(
            isA<VaultDecryptionException>()
                .having((e) => e.isAuthFailure, 'isAuthFailure', isTrue)
                .having(
                  (e) => e.message,
                  'message',
                  '主密码错误，请检查后重试',
                ),
          ),
        );

        // 3. Custom authFailureMessage for changeMasterPassword context.
        await expectLater(
          () => VaultCrypto.unwrapDek(
            keys.header.wrappedDek,
            wrongKek,
            vaultId: keys.header.vaultId,
            formatVersion: keys.header.formatVersion,
            kdfParams: keys.header.kdfParams,
            authFailureMessage: '当前主密码错误，请检查后重试',
          ),
          throwsA(
            isA<VaultDecryptionException>()
                .having((e) => e.isAuthFailure, 'isAuthFailure', isTrue)
                .having(
                  (e) => e.message,
                  'message',
                  '当前主密码错误，请检查后重试',
                ),
          ),
        );

        // 4. Tampered payload with correct password reports backup corruption, not wrong password.
        final parsed = jsonDecode(envelope) as Map<String, dynamic>;
        final payloadMap = parsed['payload'] as Map<String, dynamic>;
        final ctBytes = base64Decode(payloadMap['ciphertext'] as String);
        ctBytes[0] ^= 0xFF;
        payloadMap['ciphertext'] = base64Encode(ctBytes);

        await expectLater(
          () => VaultCrypto.decryptVaultContainer(
            jsonEncode(parsed),
            masterPassword: 'CorrectMaster#2026',
            useIsolate: false,
          ),
          throwsA(
            isA<VaultDecryptionException>()
                .having(
                  (e) => e.message,
                  'message',
                  allOf(
                    contains('备份文件数据校验失败'),
                    contains('损坏'),
                    isNot(contains('主密码错误')),
                  ),
                ),
          ),
        );
      } finally {
        VaultCrypto.zeroize(keys.dek);
        VaultCrypto.zeroize(wrongKek);
      }
    });
  });
}
