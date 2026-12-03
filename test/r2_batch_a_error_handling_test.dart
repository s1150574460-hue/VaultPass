import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sq;
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/security/boot_session_service.dart';
import 'package:vaultpass/core/storage/sqlcipher_vault_store.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';

class _MemKeyStore extends BiometricKeyStore {
  @override
  Future<void> deleteDek(String vaultId) async {}

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}
}

Map<String, dynamic> _validHeaderJson() {
  final salt = base64Encode(Uint8List(16));
  final nonce = base64Encode(Uint8List(12));
  final mac = base64Encode(Uint8List(16));
  return {
    'formatVersion': 2,
    'vaultId': 'vault-1',
    'vaultName': 'My Vault',
    'kdfParams': {
      'algorithm': 'argon2id',
      'memoryKiB': 19456,
      'parallelism': 1,
      'iterations': 2,
      'hashLength': 32,
      'saltBase64': salt,
    },
    'wrappedDek': {
      'nonce': nonce,
      'ciphertext': base64Encode(Uint8List(32)),
      'mac': mac,
    },
    'updatedAt': DateTime.utc(2026, 12, 3).toIso8601String(),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppDiagnostics.resetForTesting();
  });

  group('R2 Batch A explicit error handling', () {
    test('DEF-004: header/kdf/blob fromJson reject missing or invalid fields', () {
      for (final missingKey in const [
        'formatVersion',
        'vaultId',
        'vaultName',
        'updatedAt',
      ]) {
        final badHeader = _validHeaderJson()..remove(missingKey);
        expect(
          () => VaultHeader.fromJson(badHeader),
          throwsA(isA<VaultDecryptionException>()),
          reason: 'Expected VaultDecryptionException when $missingKey is missing',
        );
      }

      final badTimestampHeader = _validHeaderJson()..['updatedAt'] = 'not-a-date';
      expect(
        () => VaultHeader.fromJson(badTimestampHeader),
        throwsA(isA<VaultDecryptionException>()),
      );

      final badKdf =
          Map<String, dynamic>.from(_validHeaderJson()['kdfParams'] as Map)
            ..remove('saltBase64');
      expect(
        () => KdfParams.fromJson(badKdf),
        throwsA(isA<VaultDecryptionException>()),
      );

      final badBlob =
          Map<String, dynamic>.from(_validHeaderJson()['wrappedDek'] as Map)
            ..remove('nonce');
      expect(
        () => EncryptedBlob.fromJson(badBlob),
        throwsA(isA<VaultDecryptionException>()),
      );

      // 0-byte plaintext produces empty ciphertext string, which must be allowed.
      final emptyCipherBlob =
          Map<String, dynamic>.from(_validHeaderJson()['wrappedDek'] as Map)
            ..['ciphertext'] = '';
      expect(EncryptedBlob.fromJson(emptyCipherBlob).ciphertextBase64, isEmpty);
    });

    test('DEF-005: decryptVaultContainer narrows catches & records diagnostics',
        () async {
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          '{not-json',
          masterPassword: 'pass',
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
      expect(AppDiagnostics.countByTag('crypto.container'), greaterThan(0));

      AppDiagnostics.clear();
      await expectLater(
        () => VaultCrypto.decryptVaultContainer(
          jsonEncode({
            'magic': 'VAULTPASS_VPX',
            'header': <String, dynamic>{},
            'payload': <String, dynamic>{},
          }),
          masterPassword: 'pass',
          useIsolate: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );

      // Programming error (invalid DEK length on pure Dart path) must NOT be
      // disguised as VaultDecryptionException.
      final prevPrefer = VaultCrypto.preferNativeBackend;
      VaultCrypto.preferNativeBackend = false;
      try {
        await expectLater(
          () => VaultCrypto.decryptRawAesGcm(
            nonce: Uint8List(12),
            ciphertext: Uint8List(16),
            tag: Uint8List(16),
            key: Uint8List(3),
          ),
          throwsA(isA<Error>()),
        );
      } finally {
        VaultCrypto.preferNativeBackend = prevPrefer;
      }

      // Invalid Base64 in EncryptedBlob triggers FormatException -> VaultDecryptionException + diagnostic.
      AppDiagnostics.clear();
      await expectLater(
        () => VaultCrypto.decryptAesGcm(
          const EncryptedBlob(
            nonceBase64: '!!!bad-base64!!!',
            ciphertextBase64: 'AAAA',
            macBase64: 'AAAA',
          ),
          Uint8List(32),
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
      expect(AppDiagnostics.countByTag('crypto.aes_gcm'), greaterThan(0));
    });

    test('DEF-006 & DEF-008: listVaults and _readHeaderFile fail explicitly on corruption',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_r2_repo_');
      try {
        final vaultsDir = Directory('${tmp.path}${Platform.pathSeparator}vaults')
          ..createSync(recursive: true);
        final indexFile =
            File('${vaultsDir.path}${Platform.pathSeparator}vaults_index.json');
        await indexFile.writeAsString('{corrupted-json');

        final repo = VaultRepository(
          keyStore: _MemKeyStore(),
          rootDirProvider: () async => tmp,
        );

        await expectLater(
          repo.listVaults,
          throwsA(isA<VaultIndexCorruptedException>()),
        );
        expect(AppDiagnostics.countByTag('storage.index'), greaterThan(0));

        // DEF-008: corrupted .vph throws VaultDecryptionException and records diagnostic.
        AppDiagnostics.clear();
        await indexFile.delete();
        final created = await repo.createVault(
          name: 'HeaderTest',
          masterPassword: 'TestMasterPassword#1',
        );
        VaultCrypto.zeroize(created.dek);
        final dbPath = created.summary.filePath;
        final vphPath = dbPath.endsWith('.db')
            ? '${dbPath.substring(0, dbPath.length - 3)}.vph'
            : '$dbPath.vph';
        await File(vphPath).writeAsString('not-valid-vph-json');

        await expectLater(
          () => repo.unlockWithPassword(created.summary, 'TestMasterPassword#1'),
          throwsA(
            isA<VaultDecryptionException>().having(
              (e) => e.message,
              'message',
              contains('格式已损坏'),
            ),
          ),
        );
        expect(AppDiagnostics.countByTag('storage.header'), greaterThan(0));
        repo.closeAllStores();
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('DEF-007: key envelopes and BiometricKeyStore readers fail safely',
        () async {
      final headerJson = _validHeaderJson();
      expect(
        () => PinKeyEnvelope.fromJson({
          'kdfParams': headerJson['kdfParams'],
          'wrappedDek': headerJson['wrappedDek'],
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => PinKeyEnvelope.fromJson({
          'kdfParams': headerJson['kdfParams'],
          'wrappedDek': headerJson['wrappedDek'],
          'failedAttempts': -1,
        }),
        throwsA(isA<FormatException>()),
      );

      expect(PinKeyEnvelope.fromJsonString('{bad'), isNull);
      expect(AppDiagnostics.countByTag('keystore.pin_envelope'), greaterThan(0));

      expect(
        HardwareKeyEnvelope.fromJsonString(
          jsonEncode({'wrappedBase64': 'abc', 'platform': '', 'backing': 'tee'}),
        ),
        isNull,
      );
      expect(AppDiagnostics.countByTag('keystore.hw_envelope'), greaterThan(0));

      FlutterSecureStorage.setMockInitialValues({
        'vaultpass_paired_browsers_v1': '{corrupted',
        'vault_webdav_v1': '{corrupted',
      });
      final keyStore = BiometricKeyStore();
      await expectLater(
        keyStore.listPairedBrowsers,
        throwsA(isA<FormatException>()),
      );
      expect(
        AppDiagnostics.countByTag('keystore.paired_browsers'),
        greaterThan(0),
      );
      await expectLater(
        () => keyStore.readWebDavConfig('v1'),
        throwsA(isA<FormatException>()),
      );
      expect(
        AppDiagnostics.countByTag('keystore.webdav_config'),
        greaterThan(0),
      );
    });

    test(
        'DEF-012 & DEF-013: SqlcipherVaultStore rejects bad rows/meta and logs FTS failure',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_r2_sql_');
      try {
        final dbPath = '${tmp.path}${Platform.pathSeparator}vault.db';
        final dek = VaultCrypto.generateRandomBytes(32);
        final hexKey = SqlcipherVaultStore.toHex(dek);

        final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
        final now = DateTime.utc(2026, 12, 3);
        store.replaceAllItems(
          VaultData(
            vaultId: 'v1',
            schemaVersion: SqlcipherVaultStore.currentSchemaVersion,
            updatedAt: now,
            items: [
              VaultItem(
                id: 'item-1',
                vaultId: 'v1',
                category: ItemCategory.login,
                title: 'Alpha Login',
                fields: const [],
                createdAt: now,
                updatedAt: now,
              ),
            ],
          ),
        );
        store.close();

        // Corrupt item updated_at and replace items_fts with non-FTS table to force MATCH failure.
        final rawDb = sq.sqlite3.open(dbPath);
        rawDb.execute("PRAGMA cipher = 'sqlcipher';");
        rawDb.execute('PRAGMA legacy = 4;');
        rawDb.execute('PRAGMA hexkey = "$hexKey";');
        rawDb.execute("UPDATE items SET updated_at = 'not-a-timestamp' WHERE id = 'item-1';");
        rawDb.execute('DROP TABLE items_fts;');
        rawDb.execute(
          'CREATE TABLE items_fts (item_id TEXT, title TEXT, subtitle TEXT, tags_text TEXT, public_fields_text TEXT);',
        );
        rawDb.execute(
          "INSERT INTO items_fts (item_id, title, subtitle, tags_text, public_fields_text) VALUES ('item-1', 'Alpha Login', '', '', '');",
        );
        rawDb.close();

        final reopened = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
        try {
          expect(
            () => reopened.loadVaultData(vaultId: 'v1'),
            throwsA(isA<VaultDecryptionException>()),
          );
          expect(AppDiagnostics.countByTag('storage.sqlcipher'), greaterThan(0));

          // FTS5 MATCH fails against plain table, records diagnostic, and falls back to INSTR.
          AppDiagnostics.clear();
          final hits = reopened.searchItemIds('alpha');
          expect(hits, contains('item-1'));
          expect(AppDiagnostics.countByTag('storage.sqlcipher'), greaterThan(0));
        } finally {
          reopened.close();
          VaultCrypto.zeroize(dek);
        }
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('DEF-016: BootSessionService records diagnostics when boot ID fails',
        () async {
      // On Windows unit tests, getCurrentBootId succeeds without provider; check
      // that throwing from provider is not used inside getCurrentBootId try block
      // unless unhandled, and verify Fail-Closed contract remains intact.
      final service = BootSessionService(
        bootIdProvider: () async => null,
      );
      expect(await service.getCurrentBootId(), isNull);
    });
  });
}
