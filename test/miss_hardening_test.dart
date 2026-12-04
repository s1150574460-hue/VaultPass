import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sq;
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';
import 'package:vaultpass/core/import_export/backup_service.dart';
import 'package:vaultpass/core/ipc/browser_ipc_protocol.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/platform/clipboard_image_reader.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/core/storage/attachment_store.dart';
import 'package:vaultpass/core/storage/sqlcipher_vault_store.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/sync/hlc.dart';
import 'package:vaultpass/core/sync/hlc_merge.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';
import 'package:vaultpass/state/app_providers.dart';

class _MemKeyStore extends BiometricKeyStore {
  @override
  Future<void> deleteDek(String vaultId) async {}

  @override
  Future<void> deletePinEnvelope(String vaultId) async {}

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}
}

class _TestIpcClient {
  _TestIpcClient({
    required this.clientId,
    required this.clientName,
    required this.origin,
  });

  final String clientId;
  final String clientName;
  final String origin;

  final X25519 _x25519 = X25519();
  final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  final Hmac _hmac = Hmac.sha256();

  Uint8List? sessionKey;
  int txSeq = 0;
  SimpleKeyPair? _ephemeral;

  Future<Map<String, dynamic>> buildHello() async {
    _ephemeral = await _x25519.newKeyPair();
    final pub = Uint8List.fromList((await _ephemeral!.extractPublicKey()).bytes);
    return {
      'type': 'hello',
      'clientId': clientId,
      'clientName': clientName,
      'origin': origin,
      'clientPubKey': base64Encode(pub),
    };
  }

  Future<Map<String, dynamic>> buildPairConfirm({
    required String serverPubB64,
    required String serverNonceB64,
    required String code,
  }) async {
    final serverPub = base64Decode(serverPubB64);
    final serverNonce = Uint8List.fromList(base64Decode(serverNonceB64));
    final shared = await _x25519.sharedSecretKey(
      keyPair: _ephemeral!,
      remotePublicKey: SimplePublicKey(serverPub, type: KeyPairType.x25519),
    );
    final sharedBytes = Uint8List.fromList(await shared.extractBytes());
    final pairKey = Uint8List.fromList(
      await (await _hkdf.deriveKey(
        secretKey: SecretKey(sharedBytes),
        nonce: serverNonce,
        info: utf8.encode('vaultpass-pair-v1'),
      ))
          .extractBytes(),
    );
    sessionKey = Uint8List.fromList(
      await (await _hkdf.deriveKey(
        secretKey: SecretKey(sharedBytes),
        nonce: serverNonce,
        info: utf8.encode('vaultpass-session-v1|$clientId'),
      ))
          .extractBytes(),
    );
    txSeq = 0;

    final proof = await _hmac.calculateMac(
      utf8.encode('pair|$clientId|$code'),
      secretKey: SecretKey(pairKey),
    );
    return {
      'type': 'pair_confirm',
      'clientId': clientId,
      'proof': base64Encode(proof.bytes),
    };
  }

  Future<Map<String, dynamic>> buildEncryptedRpc(
    String id,
    String cmd, [
    Map<String, dynamic> params = const {},
  ]) async {
    final seq = ++txSeq;
    final aad = Uint8List.fromList(utf8.encode('vp-ipc:1|$clientId|c2s|$seq'));
    final plain = Uint8List.fromList(
      utf8.encode(jsonEncode({'id': id, 'cmd': cmd, 'params': params})),
    );
    final enc = await VaultCrypto.encryptRawAesGcm(
      plain,
      sessionKey!,
      aad: aad,
    );
    return {
      'type': 'enc',
      'seq': seq,
      'nonce': base64Encode(enc.nonce),
      'ct': base64Encode(enc.ciphertext),
      'tag': base64Encode(enc.tag),
    };
  }

  Future<Map<String, dynamic>> decryptServerEnvelope(
    Map<String, dynamic> env,
  ) async {
    final seq = env['seq'] as int;
    final aad = Uint8List.fromList(utf8.encode('vp-ipc:1|$clientId|s2c|$seq'));
    final plain = await VaultCrypto.decryptRawAesGcm(
      nonce: Uint8List.fromList(base64Decode(env['nonce'] as String)),
      ciphertext: Uint8List.fromList(base64Decode(env['ct'] as String)),
      tag: Uint8List.fromList(base64Decode(env['tag'] as String)),
      key: sessionKey!,
      aad: aad,
    );
    return jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
  }
}

class _TestSessionNotifier extends VaultSessionNotifier {
  void seedPendingForTest({
    required PendingAutofillSave save,
    required PendingBrowserPairing pairing,
  }) {
    state = state.copyWith(
      phase: VaultScreenPhase.unlocked,
      pendingAutofillSave: save,
      pendingBrowserPairing: pairing,
    );
  }
}

Uint8List _buildMinimalDib({
  int biSize = 40,
  int biWidth = 2,
  int biHeight = 2,
  int biBitCount = 24,
  int biCompression = 0,
  int biClrUsed = 0,
  int extraPayloadBytes = 16,
}) {
  final total = biSize + extraPayloadBytes;
  final bytes = Uint8List(total);
  final bd = ByteData.sublistView(bytes);
  bd.setUint32(0, biSize, Endian.little);
  bd.setInt32(4, biWidth, Endian.little);
  bd.setInt32(8, biHeight, Endian.little);
  bd.setUint16(12, 1, Endian.little);
  bd.setUint16(14, biBitCount, Endian.little);
  bd.setUint32(16, biCompression, Endian.little);
  bd.setUint32(32, biClrUsed, Endian.little);
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppDiagnostics.resetForTesting();
  });

  group('MISS-04..15 Security Hardening Verification', () {
    test('MISS-04: HlcClock.receive enforces 10-minute max future drift', () {
      final t0 = DateTime.utc(2026, 12, 4, 12, 0, 0);
      final clock = HlcClock(nodeId: 'local_dev');
      final initial = clock.now(wallClock: t0);

      // Within 10 minutes -> accepted and advances clock.
      final validRemote = HlcTimestamp(
        physicalMs: t0.add(const Duration(minutes: 9)).millisecondsSinceEpoch,
        logical: 3,
        nodeId: 'remote_dev',
      );
      final advanced = clock.receive(validRemote, wallClock: t0);
      expect(advanced.physicalMs, validRemote.physicalMs);
      expect(advanced.logical, 4);

      // Beyond 10 minutes -> throws HlcClockDriftException and leaves clock.last untouched.
      final skewedRemote = HlcTimestamp(
        physicalMs: t0.add(const Duration(minutes: 11)).millisecondsSinceEpoch,
        logical: 0,
        nodeId: 'evil_dev',
      );
      expect(
        () => clock.receive(skewedRemote, wallClock: t0),
        throwsA(isA<HlcClockDriftException>()),
      );
      expect(clock.last, advanced);
      expect(clock.last.physicalMs, greaterThanOrEqualTo(initial.physicalMs));
      expect(AppDiagnostics.countByTag('sync.hlc'), greaterThan(0));
    });

    test('MISS-05: WebDavSyncService rejects oversized responses, unsafe redirects, and DTD/ENTITY XML',
        () async {
      const cfg = WebDavConfig(
        serverUrl: 'https://dav.example.com/dav',
        username: 'alice',
        password: 'secret',
      );

      // 1. Oversized response rejected before buffering
      final oversizedSvc = WebDavSyncService(
        client: MockClient.streaming((req, bodyStream) async {
          return http.StreamedResponse(
            Stream.value(Uint8List(1024)),
            200,
            contentLength: WebDavSyncService.maxResponseBytes + 1,
          );
        }),
      );
      await expectLater(
        () => oversizedSvc.downloadRemoteVaultEnvelope(cfg, 'v-1'),
        throwsA(
          isA<WebDavSyncException>().having(
            (e) => e.message,
            'message',
            contains('超出安全上限'),
          ),
        ),
      );

      // 2. Cross-origin redirect rejected
      final crossOriginSvc = WebDavSyncService(
        client: MockClient((req) async {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://evil.attacker.com/steal'},
          );
        }),
      );
      await expectLater(
        () => crossOriginSvc.testConnection(cfg),
        throwsA(
          isA<WebDavSyncException>().having(
            (e) => e.message,
            'message',
            contains('跨源'),
          ),
        ),
      );

      // 3. HTTPS -> HTTP downgrade redirect rejected
      final downgradeSvc = WebDavSyncService(
        client: MockClient((req) async {
          return http.Response(
            '',
            301,
            headers: {'location': 'http://dav.example.com/dav/'},
          );
        }),
      );
      await expectLater(
        () => downgradeSvc.testConnection(cfg),
        throwsA(
          isA<WebDavSyncException>().having(
            (e) => e.message,
            'message',
            contains('降级'),
          ),
        ),
      );

      // 4. XML DOCTYPE / ENTITY declaration rejected before parsing
      final xxeSvc = WebDavSyncService(
        client: MockClient((req) async {
          return http.Response(
            '<?xml version="1.0"?><!DOCTYPE foo [<!ENTITY xxe "boom">]><D:multistatus xmlns:D="DAV:"/>',
            207,
          );
        }),
      );
      await expectLater(
        () => xxeSvc.listRemoteVaults(cfg),
        throwsA(
          isA<WebDavSyncException>().having(
            (e) => e.message,
            'message',
            contains('DTD 或实体声明'),
          ),
        ),
      );
    });

    test('MISS-05 & MISS-15: WebDavSyncService rejects tampered .vpa before disk write and enforces .vpi v2 & HLC consistency',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_miss05_');
      try {
        final attStore = AttachmentStore(rootDirProvider: () async => tmp);
        final keys = await VaultCrypto.createNewVaultKeys(
          vaultId: 'v-sync',
          vaultName: 'Sync',
          masterPassword: 'StrongPassword#2026',
          useIsolate: false,
          memoryKiB: 4096,
          iterations: 1,
        );
        try {
          final attMeta = await attStore.encryptBytes(
            vaultId: 'v-sync',
            itemId: 'item-1',
            bytes: Uint8List.fromList(utf8.encode('secret-attachment-data')),
            fileName: 'secret.txt',
            dek: keys.dek,
          );
          final validVpaBytes =
              await (await attStore.attachmentFile('v-sync', attMeta.id))
                  .readAsBytes();
          // Delete local .vpa so syncVaultIncremental tries to download it.
          await attStore.deleteAttachment('v-sync', attMeta.id);

          final clock = HlcClock(nodeId: 'dev_remote');
          final now = DateTime.utc(2026, 12, 4, 10, 0);
          final remoteItem = HlcMergeEngine.stampItemChanges(
            next: VaultItem(
              id: 'item-1',
              vaultId: 'v-sync',
              category: ItemCategory.login,
              title: 'Portal',
              fields: const [],
              attachments: [attMeta],
              createdAt: now,
              updatedAt: now,
            ),
            hlc: clock.now(wallClock: now),
          );
          final itemHash = await HlcMergeEngine.computeItemHash(remoteItem);
          final manifest = RemoteSyncManifest(
            vaultId: 'v-sync',
            header: keys.header,
            updatedAt: now,
            items: {
              'item-1': RemoteManifestItemEntry(
                hlc: remoteItem.itemHlc,
                hash: itemHash,
              ),
            },
            attachments: {
              attMeta.id: RemoteManifestAttachmentEntry(
                itemId: 'item-1',
                sizeBytes: attMeta.sizeBytes,
                sha256: attMeta.sha256Hex,
              ),
            },
          );

          final plainBytes = Uint8List.fromList(
            utf8.encode(jsonEncode({'v': 2, 'item': remoteItem.toJson()})),
          );
          final vpiBlob = await VaultCrypto.encryptAesGcm(
            plainBytes,
            keys.dek,
            aad: Uint8List.fromList(
              utf8.encode('vpi:2|v-sync|item-1|${remoteItem.itemHlc}'),
            ),
          );
          VaultCrypto.zeroize(plainBytes);

          final validVpiJson = jsonEncode({
            'magic': 'VAULTPASS_VPI',
            'v': 2,
            'vaultId': 'v-sync',
            'itemId': 'item-1',
            'itemHlc': remoteItem.itemHlc,
            'blob': vpiBlob.toJson(),
          });

          // Tamper last byte (GCM tag) of .vpa before serving over WebDAV.
          final tamperedVpa = Uint8List.fromList(validVpaBytes);
          tamperedVpa[tamperedVpa.length - 1] ^= 0xFF;

          const cfg = WebDavConfig(
            serverUrl: 'https://dav.example.com/dav',
            username: 'u',
            password: 'p',
          );

          final tamperedVpaSvc = WebDavSyncService(
            client: MockClient((req) async {
              if (req.method == 'MKCOL') return http.Response('', 201);
              if (req.method == 'GET' && req.url.path.endsWith('/manifest.json')) {
                return http.Response(jsonEncode(manifest.toJson()), 200);
              }
              if (req.method == 'GET' && req.url.path.endsWith('/item-1.vpi')) {
                return http.Response(validVpiJson, 200);
              }
              if (req.method == 'GET' &&
                  req.url.path.endsWith('/${attMeta.id}.vpa')) {
                return http.Response.bytes(tamperedVpa, 200);
              }
              return http.Response('', 404);
            }),
          );

          await expectLater(
            () => tamperedVpaSvc.syncVaultIncremental(
              localData: VaultData(
                vaultId: 'v-sync',
                schemaVersion: 2,
                items: const [],
                updatedAt: now,
              ),
              header: keys.header,
              dek: keys.dek,
              config: cfg,
              attachmentStore: attStore,
            ),
            throwsA(isA<VaultDecryptionException>()),
          );
          // Critical MISS-05 assertion: tampered .vpa must NOT exist on disk!
          expect(await attStore.hasAttachment('v-sync', attMeta.id), isFalse);

          // MISS-05 downloadRemoteVaultBundle also rejects tampered .vpa
          await expectLater(
            () => tamperedVpaSvc.downloadRemoteVaultBundle(
              config: cfg,
              vaultId: 'v-sync',
              masterPassword: 'StrongPassword#2026',
              useIsolate: false,
            ),
            throwsA(isA<VaultDecryptionException>()),
          );

          // MISS-15: wrong outer v in .vpi rejected
          final wrongOuterV = jsonEncode({
            'magic': 'VAULTPASS_VPI',
            'v': 1,
            'vaultId': 'v-sync',
            'itemId': 'item-1',
            'itemHlc': remoteItem.itemHlc,
            'blob': vpiBlob.toJson(),
          });
          final badVpiSvc = WebDavSyncService(
            client: MockClient((req) async {
              if (req.method == 'GET' && req.url.path.endsWith('/manifest.json')) {
                return http.Response(jsonEncode(manifest.toJson()), 200);
              }
              if (req.method == 'GET' && req.url.path.endsWith('/item-1.vpi')) {
                return http.Response(wrongOuterV, 200);
              }
              return http.Response('', 404);
            }),
          );
          await expectLater(
            () => badVpiSvc.downloadRemoteVaultBundle(
              config: cfg,
              vaultId: 'v-sync',
              masterPassword: 'StrongPassword#2026',
              useIsolate: false,
            ),
            throwsA(
              isA<WebDavSyncException>().having(
                (e) => e.message,
                'message',
                contains('协议版本'),
              ),
            ),
          );

          // MISS-15: inner vs outer itemHlc mismatch rejected
          final otherHlc = clock.now(wallClock: now.add(const Duration(seconds: 5))).toString();
          final innerBytes = Uint8List.fromList(
            utf8.encode(jsonEncode({'v': 2, 'item': remoteItem.toJson()})),
          );
          final mismatchedBlob = await VaultCrypto.encryptAesGcm(
            innerBytes,
            keys.dek,
            aad: Uint8List.fromList(
              utf8.encode('vpi:2|v-sync|item-1|$otherHlc'),
            ),
          );
          VaultCrypto.zeroize(innerBytes);
          final mismatchedVpi = jsonEncode({
            'magic': 'VAULTPASS_VPI',
            'v': 2,
            'vaultId': 'v-sync',
            'itemId': 'item-1',
            'itemHlc': otherHlc,
            'blob': mismatchedBlob.toJson(),
          });
          final mismatchSvc = WebDavSyncService(
            client: MockClient((req) async {
              if (req.method == 'GET' && req.url.path.endsWith('/manifest.json')) {
                return http.Response(jsonEncode(manifest.toJson()), 200);
              }
              if (req.method == 'GET' && req.url.path.endsWith('/item-1.vpi')) {
                return http.Response(mismatchedVpi, 200);
              }
              return http.Response('', 404);
            }),
          );
          await expectLater(
            () => mismatchSvc.downloadRemoteVaultBundle(
              config: cfg,
              vaultId: 'v-sync',
              masterPassword: 'StrongPassword#2026',
              useIsolate: false,
            ),
            throwsA(
              isA<WebDavSyncException>().having(
                (e) => e.message,
                'message',
                contains('HLC 不一致'),
              ),
            ),
          );
        } finally {
          VaultCrypto.zeroize(keys.dek);
        }
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('MISS-05, MISS-06 & MISS-15: .vpx backup bundles attachments, rejects tampered .vpa, and avoids safeOrigId collision on conflict',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_miss06_');
      try {
        final repo = VaultRepository(
          keyStore: _MemKeyStore(),
          rootDirProvider: () async => tmp,
        );
        final attStore = repo.attachmentStore;

        // 1. Create an existing local vault and item with an attachment
        final localVault = await repo.createVault(
          name: 'Local Existing',
          masterPassword: 'LocalPassword#2026',
        );
        final existingId = localVault.summary.id;
        final existingAtt = await attStore.encryptBytes(
          vaultId: existingId,
          itemId: 'item-local',
          bytes: Uint8List.fromList(utf8.encode('DO_NOT_OVERWRITE_LOCAL')),
          fileName: 'local.txt',
          dek: localVault.dek,
        );
        final existingVpaFile =
            await attStore.attachmentFile(existingId, existingAtt.id);
        final originalLocalBytes = await existingVpaFile.readAsBytes();

        // 2. Build a separate encrypted backup that happens to share BOTH vaultId AND att.id!
        final remoteKeys = await VaultCrypto.createNewVaultKeys(
          vaultId: existingId,
          vaultName: 'Remote Backup',
          masterPassword: 'RemotePassword#2026',
          useIsolate: false,
          memoryKiB: 4096,
          iterations: 1,
        );
        final remoteAttStore = AttachmentStore(
          rootDirProvider: () async =>
              Directory('${tmp.path}${Platform.pathSeparator}remote_src')
                ..createSync(recursive: true),
        );
        final remoteAttMetaRaw = await remoteAttStore.encryptBytes(
          vaultId: existingId,
          itemId: 'item-remote',
          bytes: Uint8List.fromList(utf8.encode('REMOTE_RECOVERED_SECRET')),
          fileName: 'remote.txt',
          dek: remoteKeys.dek,
        );
        // Re-encrypt under existingAtt.id via manual header/chunk construction by
        // reading bytes and constructing a colliding attachment ID in RestoredRemoteVault:
        final collidingFile =
            await remoteAttStore.attachmentFile(existingId, remoteAttMetaRaw.id);
        final collidingVpaBytes = await collidingFile.readAsBytes();

        // Test A (MISS-06): importRestoredRemoteVault with preserveVaultId: false (and idConflict)
        // when restored item uses remoteAttMetaRaw.id, PLUS also test colliding ID by
        // seeding a file at existingId/remoteAttMetaRaw.id locally!
        final localSentinelFile =
            await attStore.attachmentFile(existingId, remoteAttMetaRaw.id);
        final sentinelBytes = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
        await localSentinelFile.writeAsBytes(sentinelBytes, flush: true);

        final now = DateTime.utc(2026, 12, 4, 11, 0);
        final remoteItem = VaultItem(
          id: 'item-remote',
          vaultId: existingId,
          category: ItemCategory.login,
          title: 'Remote Login',
          fields: const [],
          attachments: [remoteAttMetaRaw],
          createdAt: now,
          updatedAt: now,
        );
        final restoredObj = RestoredRemoteVault(
          header: remoteKeys.header,
          data: VaultData(
            vaultId: existingId,
            schemaVersion: 2,
            items: [remoteItem],
            updatedAt: now,
          ),
          dek: Uint8List.fromList(remoteKeys.dek),
          restoredAttachments: {remoteAttMetaRaw.id: collidingVpaBytes},
          fromV2Incremental: true,
        );

        final imported = await repo.importRestoredRemoteVault(
          restored: restoredObj,
          masterPassword: 'RemotePassword#2026',
          preserveVaultId: false,
        );
        expect(imported.summary.id, isNot(existingId));
        // Sentinel file at existingId/remoteAttMetaRaw.id must NOT be overwritten or deleted!
        expect(await localSentinelFile.exists(), isTrue);
        expect(await localSentinelFile.readAsBytes(), equals(sentinelBytes));
        // Local vault's own attachment must remain untouched!
        expect(await existingVpaFile.readAsBytes(), equals(originalLocalBytes));

        // Newly imported vault's re-encrypted attachment must decrypt cleanly under new vaultId!
        final importedAtt = imported.data.items.single.attachments.single;
        final decryptedPlain = await attStore.decryptToBytes(
          vaultId: imported.summary.id,
          itemId: 'item-remote',
          attachment: importedAtt,
          dek: imported.dek,
        );
        expect(utf8.decode(decryptedPlain), 'REMOTE_RECOVERED_SECRET');

        // Test B (MISS-15): .vpx container with bundled attachments round-trips cleanly
        final vpxWithAtts = await VaultCrypto.encryptVaultContainer(
          data: imported.data,
          header: imported.header,
          dek: imported.dek,
          attachments: {
            importedAtt.id: await (await attStore.attachmentFile(
              imported.summary.id,
              importedAtt.id,
            ))
                .readAsBytes(),
          },
        );
        // Delete imported vault so preserveVaultId: true path runs
        await repo.deleteVault(imported.summary.id);
        final reimported = await repo.importEncryptedBackup(
          envelopeJson: vpxWithAtts,
          masterPassword: 'RemotePassword#2026',
          preserveVaultId: true,
        );
        final restoredPlain = await attStore.decryptToBytes(
          vaultId: reimported.summary.id,
          itemId: 'item-remote',
          attachment: reimported.data.items.single.attachments.single,
          dek: reimported.dek,
        );
        expect(utf8.decode(restoredPlain), 'REMOTE_RECOVERED_SECRET');

        // Test C (MISS-05): tampered .vpa inside .vpx (preserveVaultId: true) rejected before disk write
        await repo.deleteVault(reimported.summary.id);
        final decodedVpx = jsonDecode(vpxWithAtts) as Map<String, dynamic>;
        final attMap = decodedVpx['attachments'] as Map<String, dynamic>;
        final rawAttBytes = base64Decode(attMap[importedAtt.id] as String);
        rawAttBytes[rawAttBytes.length - 1] ^= 0xAA;
        attMap[importedAtt.id] = base64Encode(rawAttBytes);
        await expectLater(
          () => repo.importEncryptedBackup(
            envelopeJson: jsonEncode(decodedVpx),
            masterPassword: 'RemotePassword#2026',
            preserveVaultId: true,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );
        expect(
          await attStore.hasAttachment(reimported.summary.id, importedAtt.id),
          isFalse,
        );

        repo.closeAllStores();
        VaultCrypto.zeroize(localVault.dek);
        VaultCrypto.zeroize(remoteKeys.dek);
        VaultCrypto.zeroize(imported.dek);
        VaultCrypto.zeroize(reimported.dek);
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('MISS-09: BrowserIpcServer rejects get_credential with empty or missing url',
        () async {
      final sent = <Map<String, dynamic>>[];
      var pairedStorage = <PairedBrowserClient>[];
      PendingBrowserPairing? pending;
      final now = DateTime.utc(2026, 12, 4, 12, 0);
      final item = VaultItem(
        id: 'gh-1',
        vaultId: 'v-1',
        category: ItemCategory.login,
        title: 'GitHub',
        fields: const [
          ItemField(id: 'username', label: 'Username', value: 'alice', type: FieldType.text),
          ItemField(id: 'password', label: 'Password', value: 'Secret#123', type: FieldType.password, isSensitive: true),
          ItemField(id: 'url', label: 'URL', value: 'https://github.com', type: FieldType.url),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final server = BrowserIpcServer(
        sendRaw: (_, raw) async => sent.add(jsonDecode(raw) as Map<String, dynamic>),
        loadPairedClients: () async => pairedStorage,
        savePairedClients: (list) async => pairedStorage = list,
        isVaultUnlocked: () => true,
        getActiveItems: () => [item],
        onPendingPairingChanged: (p) => pending = p,
        onPairedClientsChanged: (_) {},
        onSaveCredentialRequested: ({
          required String url,
          required String title,
          required String username,
          required String password,
        }) {},
      );
      await server.init();

      final client = _TestIpcClient(
        clientId: 'ext-miss09',
        clientName: 'Chrome',
        origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
      );
      await server.handleIncomingMessage(1, jsonEncode(await client.buildHello()));
      final pairReq = sent.last;
      final confirm = await client.buildPairConfirm(
        serverPubB64: pairReq['serverPubKey'] as String,
        serverNonceB64: pairReq['serverNonce'] as String,
        code: pending!.pairingCode,
      );
      await server.handleIncomingMessage(1, jsonEncode(confirm));

      // Empty url must be rejected with MISSING_URL
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('r-empty', 'get_credential', {
            'itemId': 'gh-1',
            'url': '   ',
          }),
        ),
      );
      final emptyReply = await client.decryptServerEnvelope(sent.last);
      expect(emptyReply['ok'], isFalse);
      expect(emptyReply['code'], 'MISSING_URL');

      // Omitted url must also be rejected with MISSING_URL
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('r-omitted', 'get_credential', {
            'itemId': 'gh-1',
          }),
        ),
      );
      final omittedReply = await client.decryptServerEnvelope(sent.last);
      expect(omittedReply['ok'], isFalse);
      expect(omittedReply['code'], 'MISSING_URL');
    });

    test('MISS-10: VaultSessionNotifier.lockAll clears pendingAutofillSave and pendingBrowserPairing',
        () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});

      final tmp = await Directory.systemTemp.createTemp('vp_miss10_');
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (call) async => tmp.path);
      try {
        final container = ProviderContainer(
          overrides: [
            vaultSessionProvider.overrideWith(_TestSessionNotifier.new),
          ],
        );
        addTearDown(container.dispose);

        final notifier =
            container.read(vaultSessionProvider.notifier) as _TestSessionNotifier;
        await Future<void>.delayed(const Duration(milliseconds: 50));

        notifier.seedPendingForTest(
          save: const PendingAutofillSave(
            username: 'alice',
            password: 'PlaintextPassword#1',
            webDomain: 'example.com',
            packageName: '',
          ),
          pairing: PendingBrowserPairing(
            connectionId: 42,
            clientId: 'ext-1',
            clientName: 'Chrome',
            origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
            pairingCode: '123456',
            expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 2)),
            remainingAttempts: 5,
          ),
        );
        expect(container.read(vaultSessionProvider).pendingAutofillSave, isNotNull);
        expect(container.read(vaultSessionProvider).pendingBrowserPairing, isNotNull);

        await notifier.lockAll();
        final locked = container.read(vaultSessionProvider);
        expect(locked.pendingAutofillSave, isNull);
        expect(locked.pendingBrowserPairing, isNull);
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null);
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('MISS-11: ClipboardImageReader.wrapDibAsBmp blocks biClrUsed/offset overflows and accepts valid DIBs',
        () {
      // Malicious biClrUsed attempting 32-bit overflow / out-of-bounds offset
      final maliciousClrUsed = _buildMinimalDib(
        biBitCount: 8,
        biClrUsed: 0x40000000,
        extraPayloadBytes: 16,
      );
      expect(ClipboardImageReader.wrapDibAsBmp(maliciousClrUsed), isNull);

      // Invalid biBitCount
      final badBpp = _buildMinimalDib(biBitCount: 99, extraPayloadBytes: 64);
      expect(ClipboardImageReader.wrapDibAsBmp(badBpp), isNull);

      // Valid 8-bit indexed DIB with 4-color table (16 bytes) + 16 bytes pixels
      final valid8Bit = _buildMinimalDib(
        biBitCount: 8,
        biClrUsed: 4,
        extraPayloadBytes: 32,
      );
      final bmp8 = ClipboardImageReader.wrapDibAsBmp(valid8Bit);
      expect(bmp8, isNotNull);
      final bd8 = ByteData.sublistView(bmp8!);
      expect(bd8.getUint32(10, Endian.little), 14 + 40 + 16);

      // Valid 24-bit DIB
      final valid24 = _buildMinimalDib(biBitCount: 24, extraPayloadBytes: 16);
      final bmp24 = ClipboardImageReader.wrapDibAsBmp(valid24);
      expect(bmp24, isNotNull);
      expect(bmp24!.length, 14 + valid24.length);
    });

    test('MISS-12: SqlcipherVaultStore.loadVaultData rejects newer schema_version (> currentSchemaVersion)',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_miss12_');
      try {
        final dbPath = '${tmp.path}${Platform.pathSeparator}future.db';
        final dek = VaultCrypto.generateRandomBytes(32);
        try {
          final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
          store.setMeta('schema_version', '99');
          store.close();

          final rawDb = sq.sqlite3.open(dbPath);
          final hexKey = SqlcipherVaultStore.toHex(dek);
          rawDb.execute("PRAGMA cipher = 'sqlcipher';");
          rawDb.execute('PRAGMA legacy = 4;');
          rawDb.execute('PRAGMA hexkey = "$hexKey";');
          expect(
            rawDb.select("SELECT value FROM vault_meta WHERE key = 'schema_version';")
                .first['value'],
            '99',
          );
          rawDb.close();

          final reopened = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
          try {
            expect(
              () => reopened.loadVaultData(vaultId: 'v-future'),
              throwsA(
                isA<VaultDecryptionException>().having(
                  (e) => e.message,
                  'message',
                  contains('v99'),
                ),
              ),
            );
          } finally {
            reopened.close();
          }
        } finally {
          VaultCrypto.zeroize(dek);
        }
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('MISS-13: AttachmentStore.encryptBytes rejects out-of-range chunkSize',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_miss13_');
      try {
        final store = AttachmentStore(rootDirProvider: () async => tmp);
        final dek = VaultCrypto.generateRandomBytes(32);
        try {
          for (final badSize in const [0, -1, 512, 2 * 1024 * 1024]) {
            await expectLater(
              () => store.encryptBytes(
                vaultId: 'v-1',
                itemId: 'i-1',
                bytes: Uint8List.fromList([1, 2, 3]),
                fileName: 'a.bin',
                dek: dek,
                chunkSize: badSize,
              ),
              throwsA(isA<ArgumentError>()),
            );
          }
        } finally {
          VaultCrypto.zeroize(dek);
        }
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('MISS-15: VaultImportExportService rejects >50 MB inputs at service layer',
        () {
      final overBytes = Uint8List(VaultImportExportService.maxImportBytes + 1);
      expect(
        () => VaultImportExportService.decodeTextBytes(overBytes),
        throwsA(isA<FormatException>()),
      );

      final overString =
          'a' * (VaultImportExportService.maxImportCharacters + 1);
      expect(
        () => VaultImportExportService.importAuto(
          overString,
          vaultId: 'v-1',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
