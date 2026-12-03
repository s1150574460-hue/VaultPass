import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vaultpass/core/crypto/native_crypto.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/sqlcipher_vault_store.dart';
import 'package:vaultpass/core/sync/hlc.dart';
import 'package:vaultpass/core/sync/hlc_merge.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';
import 'package:vaultpass/core/totp/totp_service.dart';

VaultItem _sampleItem({
  String id = 'item-1',
  String vaultId = 'v-1',
  String itemHlc = '',
  Map<String, String> fieldHlcs = const {},
}) {
  final now = DateTime.utc(2026, 12, 3, 12, 0);
  return VaultItem(
    id: id,
    vaultId: vaultId,
    category: ItemCategory.login,
    title: 'Example',
    subtitle: 'alice@example.com',
    fields: const [],
    itemHlc: itemHlc,
    fieldHlcs: fieldHlcs,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppDiagnostics.resetForTesting();
  });

  group('R3.1 Dart core correctness & Fail-Closed hardening', () {
    test('DEF-001: NativeCrypto exposes failure diagnostics when unavailable', () {
      if (NativeCrypto.isAvailable) {
        expect(NativeCrypto.loadFailureReason, isNull);
      } else {
        expect(NativeCrypto.loadFailureReason, isNotNull);
        expect(NativeCrypto.loadFailureReason, isNotEmpty);
      }
    });

    test(
        'DEF-011: SqlcipherVaultStore.verifyHeaderAadHash is Fail-Closed when missing or mismatched',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_def011_');
      final dbPath = '${tmp.path}${Platform.pathSeparator}vault.db';
      final dek = VaultCrypto.generateRandomBytes(32);
      try {
        final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
        // Fresh DB without header_aad_sha256 must fail-closed.
        expect(
          () => store.verifyHeaderAadHash('expected_hash_hex'),
          throwsA(isA<VaultDecryptionException>()),
        );
        expect(AppDiagnostics.countByTag('storage.sqlcipher'), 1);

        // Empty value must also fail-closed.
        store.storeHeaderAadHash('');
        expect(
          () => store.verifyHeaderAadHash('expected_hash_hex'),
          throwsA(isA<VaultDecryptionException>()),
        );

        // Matching hash passes cleanly.
        store.storeHeaderAadHash('expected_hash_hex');
        store.verifyHeaderAadHash('expected_hash_hex');

        // Mismatched hash fails-closed.
        expect(
          () => store.verifyHeaderAadHash('other_hash_hex'),
          throwsA(isA<VaultDecryptionException>()),
        );
        store.close();
      } finally {
        VaultCrypto.zeroize(dek);
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test(
        'DEF-024: HlcMergeEngine & WebDavSyncService reject non-empty malformed HLCs while keeping legacy empty fallback',
        () async {
      final legacyItem = _sampleItem(itemHlc: '', fieldHlcs: const {});
      expect(
        HlcMergeEngine.effectiveItemHlc(legacyItem).physicalMs,
        legacyItem.updatedAt.toUtc().millisecondsSinceEpoch,
      );
      expect(
        HlcMergeEngine.effectiveFieldHlc(legacyItem, HlcMergeEngine.kTitle)
            .physicalMs,
        legacyItem.updatedAt.toUtc().millisecondsSinceEpoch,
      );

      final badItemHlc = _sampleItem(itemHlc: 'corrupted-hlc');
      expect(
        () => HlcMergeEngine.effectiveItemHlc(badItemHlc),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => HlcMergeEngine.validateItemHlcs(badItemHlc),
        throwsA(isA<FormatException>()),
      );

      final badFieldHlc = _sampleItem(
        itemHlc: const HlcTimestamp(physicalMs: 1000, logical: 0, nodeId: 'node1')
            .toString(),
        fieldHlcs: const {'title': 'not-an-hlc'},
      );
      expect(
        () => HlcMergeEngine.effectiveFieldHlc(badFieldHlc, 'title'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => HlcMergeEngine.validateItemHlcs(badFieldHlc),
        throwsA(isA<FormatException>()),
      );

      // Verify WebDAV download of .vpi with malformed itemHlc rejects explicitly.
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-1',
        vaultName: 'Main',
        masterPassword: 'StrongPassword#2026',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );
      final config = WebDavConfig(
        serverUrl: 'https://dav.example.com',
        username: 'u',
        password: 'p',
        remoteFolder: 'VaultPass',
      );
      final nowIso = DateTime.utc(2026, 12, 3).toIso8601String();
      final manifestJson = jsonEncode({
        'protocolVersion': 2,
        'vaultId': 'v-1',
        'header': keys.header.toJson(),
        'updatedAt': nowIso,
        'items': {
          'item-1': {
            'hlc': '0001764720000000-0000-node1234',
            'hash': 'abc',
            'deleted': false,
          },
        },
      });
      final badEnvelope = jsonEncode({
        'magic': 'VAULTPASS_VPI',
        'version': 2,
        'vaultId': 'v-1',
        'itemId': 'item-1',
        'itemHlc': 'malformed_hlc_token',
        'blob': EncryptedBlob(
          nonceBase64: base64Encode(Uint8List(12)),
          ciphertextBase64: base64Encode(Uint8List(16)),
          macBase64: base64Encode(Uint8List(16)),
        ).toJson(),
      });

      final service = WebDavSyncService(
        client: MockClient((req) async {
          if (req.method == 'GET' && req.url.path.endsWith('/v-1_v2/manifest.json')) {
            return http.Response(manifestJson, 200);
          }
          if (req.method == 'GET' && req.url.path.endsWith('/v-1_v2/items/item-1.vpi')) {
            return http.Response(badEnvelope, 200);
          }
          return http.Response('', 404);
        }),
      );

      try {
        await expectLater(
          () => service.downloadRemoteVaultBundle(
            config: config,
            vaultId: 'v-1',
            masterPassword: 'StrongPassword#2026',
            useIsolate: false,
          ),
          throwsA(
            isA<WebDavSyncException>().having(
              (e) => e.message,
              'message',
              contains('HLC 时间戳格式损坏'),
            ),
          ),
        );
      } finally {
        VaultCrypto.zeroize(keys.dek);
      }
    });

    test('DEF-038: TotpConfig.parse rejects invalid algorithm, digits, and period',
        () {
      const secret = 'JBSWY3DPEHPK3PXP';
      // Unsupported algorithms must be rejected rather than silently becoming SHA-1.
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&algorithm=MD5'),
        isNull,
      );
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&algorithm=SHA3'),
        isNull,
      );

      // Out-of-range or non-numeric digits must be rejected.
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&digits=4'),
        isNull,
      );
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&digits=9'),
        isNull,
      );
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&digits=abc'),
        isNull,
      );

      // Non-positive or non-numeric period must be rejected.
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&period=0'),
        isNull,
      );
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&period=-30'),
        isNull,
      );
      expect(
        TotpConfig.parse('otpauth://totp/Test?secret=$secret&period=bad'),
        isNull,
      );

      // Malformed percent encoding in path label must not throw uncaught ArgumentError.
      expect(
        TotpConfig.parse('otpauth://totp/Bad%ZZLabel?secret=$secret'),
        isNull,
      );

      // Valid values and defaults still parse cleanly.
      final validDefault = TotpConfig.parse('otpauth://totp/Ok?secret=$secret');
      expect(validDefault, isNotNull);
      expect(validDefault!.algorithm, TotpAlgorithm.sha1);
      expect(validDefault.digits, 6);
      expect(validDefault.period, 30);

      final validSha512 = TotpConfig.parse(
        'otpauth://totp/Ok?secret=$secret&algorithm=sha512&digits=8&period=60',
      );
      expect(validSha512, isNotNull);
      expect(validSha512!.algorithm, TotpAlgorithm.sha512);
      expect(validSha512.digits, 8);
      expect(validSha512.period, 60);

      // Migration URI with invalid base64 records diagnostics and returns null.
      expect(
        TotpService.parseImportPayload('otpauth-migration://offline?data=!!!invalid!!!'),
        isNull,
      );
      expect(AppDiagnostics.countByTag('totp.migration'), 1);
    });
  });
}
