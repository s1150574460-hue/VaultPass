import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/import_export/backup_service.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';

void main() {
  group('WebDAV LWW merge & CSV backup', () {
    test('merges items by latest updatedAt and preserves tombstones', () {
      final t1 = DateTime.utc(2026, 1, 1);
      final t2 = DateTime.utc(2026, 1, 2);

      final localItem1 = VaultItem(
        id: '1',
        vaultId: 'v',
        category: ItemCategory.login,
        title: 'Local Old',
        fields: const [],
        createdAt: t1,
        updatedAt: t1,
      );
      final remoteItem1 = localItem1.copyWith(title: 'Remote New', updatedAt: t2);

      final localOnly = VaultItem(
        id: '2',
        vaultId: 'v',
        category: ItemCategory.secureNote,
        title: 'Local Note',
        fields: const [],
        createdAt: t1,
        updatedAt: t1,
      );
      final remoteDeleted = VaultItem(
        id: '3',
        vaultId: 'v',
        category: ItemCategory.wifi,
        title: 'Home WiFi',
        fields: const [],
        deletedAt: t2,
        createdAt: t1,
        updatedAt: t2,
      );

      final result = WebDavSyncService.mergeVaultData(
        localData: VaultData(
          vaultId: 'v',
          items: [localItem1, localOnly],
          updatedAt: t1,
        ),
        remoteData: VaultData(
          vaultId: 'v',
          items: [remoteItem1, remoteDeleted],
          updatedAt: t2,
        ),
      );

      expect(result.merged.items.length, 3);
      expect(
        result.merged.items.firstWhere((e) => e.id == '1').title,
        'Remote New',
      );
      expect(
        result.merged.items.firstWhere((e) => e.id == '3').isDeleted,
        isTrue,
      );
    });

    test('CSV export and import round-trip preserves login fields', () {
      final now = DateTime.utc(2026, 1, 1);
      final original = [
        VaultItem(
          id: 'a',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Example',
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名 / 账号',
              value: 'bob',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'Pass!1234',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 'url',
              label: '网址 (URL)',
              value: 'https://example.com',
              type: FieldType.url,
            ),
          ],
          tags: const ['work', 'dev'],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final csvText = VaultImportExportService.exportToCsv(original);
      final restored =
          VaultImportExportService.importFromCsv(csvText, vaultId: 'v').items;

      expect(restored.length, 1);
      expect(restored.first.title, 'Example');
      expect(restored.first.primaryPassword, 'Pass!1234');
      expect(restored.first.primaryUrl, 'https://example.com');
      expect(restored.first.tags, ['work', 'dev']);
    });

    test('WebDavConfig validates HTTPS, private HTTP, and path safety', () {
      const httpsCfg = WebDavConfig(
        serverUrl: 'https://dav.jianguoyun.com/dav',
        username: 'alice',
        password: 'app-password',
      );
      expect(() => httpsCfg.validate(), returnsNormally);
      expect(
        httpsCfg.vaultFileUri('vault_1-abc').toString(),
        'https://dav.jianguoyun.com/dav/VaultPass/vault_1-abc.vpx',
      );

      const lanHttpCfg = WebDavConfig(
        serverUrl: 'http://192.168.1.10:5005',
        username: 'nas',
        password: 'pwd',
      );
      expect(() => lanHttpCfg.validate(), returnsNormally);

      const publicHttpCfg = WebDavConfig(
        serverUrl: 'http://example.com/dav',
        username: 'alice',
        password: 'pwd',
      );
      expect(
        () => publicHttpCfg.validate(),
        throwsA(isA<WebDavSyncException>()),
      );

      const traversalFolderCfg = WebDavConfig(
        serverUrl: 'https://example.com/dav',
        username: 'alice',
        password: 'pwd',
        remoteFolder: '/../secret',
      );
      expect(
        () => traversalFolderCfg.validate(),
        throwsA(isA<WebDavSyncException>()),
      );

      expect(
        () => httpsCfg.vaultFileUri('../evil'),
        throwsA(isA<WebDavSyncException>()),
      );
    });

    test('importEncryptedBackup preserves vaultId when no local conflict and regenerates on conflict',
        () async {
      final tmpSource =
          await Directory.systemTemp.createTemp('vaultpass_src_');
      final tmpTarget =
          await Directory.systemTemp.createTemp('vaultpass_dst_');
      try {
        final srcRepo = VaultRepository(rootDirProvider: () async => tmpSource);
        final dstRepo = VaultRepository(rootDirProvider: () async => tmpTarget);
        try {
          final created = await srcRepo.createVault(
            name: 'Work',
            masterPassword: 'SyncMaster#2026',
            enableBiometric: false,
          );
          final exportedJson = await VaultCrypto.encryptVaultContainer(
            data: created.data,
            header: created.header,
            dek: created.dek,
          );

          // 1. Fresh device restores backup -> keeps exact vaultId!
          final restored1 = await dstRepo.importEncryptedBackup(
            envelopeJson: exportedJson,
            masterPassword: 'SyncMaster#2026',
            preserveVaultId: true,
          );
          expect(restored1.summary.id, created.summary.id);
          expect(restored1.header.vaultId, created.summary.id);
          expect(restored1.dek, created.dek);

          // 2. Second import of same vaultId -> conflict -> allocates new UUID
          final restored2 = await dstRepo.importEncryptedBackup(
            envelopeJson: exportedJson,
            masterPassword: 'SyncMaster#2026',
            preserveVaultId: true,
          );
          expect(restored2.summary.id, isNot(created.summary.id));
          expect(restored2.header.vaultId, restored2.summary.id);

          VaultCrypto.zeroize(created.dek);
          VaultCrypto.zeroize(restored1.dek);
          VaultCrypto.zeroize(restored2.dek);
        } finally {
          srcRepo.closeAllStores();
          dstRepo.closeAllStores();
        }
      } finally {
        if (await tmpSource.exists()) await tmpSource.delete(recursive: true);
        if (await tmpTarget.exists()) await tmpTarget.delete(recursive: true);
      }
    });

    test('listRemoteVaults parses multi-namespace PROPFIND XML and filters invalid names',
        () async {
      const xmlBody = '''<?xml version="1.0" encoding="utf-8"?>
<d:multistatus xmlns:d="DAV:">
  <d:response>
    <d:href>/dav/VaultPass/</d:href>
    <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop></d:propstat>
  </d:response>
  <d:response>
    <d:href>/dav/VaultPass/vault_alpha-1.vpx</d:href>
    <d:propstat>
      <d:prop>
        <d:getcontentlength>4096</d:getcontentlength>
        <d:getlastmodified>2026-11-28T10:00:00Z</d:getlastmodified>
      </d:prop>
    </d:propstat>
  </d:response>
  <response xmlns="DAV:">
    <href>/dav/VaultPass/notes.txt</href>
  </response>
  <D:response xmlns:D="DAV:">
    <D:href>/dav/VaultPass/vault%20bad.vpx</D:href>
  </D:response>
</d:multistatus>''';

      final client = MockClient((req) async {
        expect(req.method, 'PROPFIND');
        expect(req.headers['Depth'], '1');
        return http.Response(xmlBody, 207);
      });

      final service = WebDavSyncService(client: client);
      const cfg = WebDavConfig(
        serverUrl: 'https://dav.example.com/dav',
        username: 'u',
        password: 'p',
      );
      final files = await service.listRemoteVaults(cfg);
      expect(files.length, 1);
      expect(files.first.vaultId, 'vault_alpha-1');
      expect(files.first.fileName, 'vault_alpha-1.vpx');
      expect(files.first.contentLength, 4096);
    });

    test('syncVault sends If-Match ETag and retries automatically on HTTP 412',
        () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'sync-vault-1',
        vaultName: 'Sync Vault',
        masterPassword: 'SyncPwd#2026',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );
      final t1 = DateTime.utc(2026, 1, 1);
      final t2 = DateTime.utc(2026, 1, 2);

      final localItem = VaultItem(
        id: 'local-item',
        vaultId: 'sync-vault-1',
        category: ItemCategory.login,
        title: 'Local',
        fields: const [],
        createdAt: t1,
        updatedAt: t1,
      );
      final remoteItemV1 = VaultItem(
        id: 'remote-v1',
        vaultId: 'sync-vault-1',
        category: ItemCategory.login,
        title: 'Remote V1',
        fields: const [],
        createdAt: t1,
        updatedAt: t1,
      );
      final remoteItemV2 = VaultItem(
        id: 'remote-v2',
        vaultId: 'sync-vault-1',
        category: ItemCategory.login,
        title: 'Remote V2',
        fields: const [],
        createdAt: t2,
        updatedAt: t2,
      );

      final env1 = await VaultCrypto.encryptVaultContainer(
        data: VaultData(
          vaultId: 'sync-vault-1',
          items: [remoteItemV1],
          updatedAt: t1,
        ),
        header: keys.header,
        dek: keys.dek,
      );
      final env2 = await VaultCrypto.encryptVaultContainer(
        data: VaultData(
          vaultId: 'sync-vault-1',
          items: [remoteItemV1, remoteItemV2],
          updatedAt: t2,
        ),
        header: keys.header,
        dek: keys.dek,
      );

      var getCount = 0;
      var putCount = 0;
      final seenIfMatch = <String?>[];

      final client = MockClient((req) async {
        if (req.method == 'MKCOL') {
          return http.Response('', 405);
        }
        if (req.method == 'GET') {
          getCount++;
          if (getCount == 1) {
            return http.Response(env1, 200, headers: {'etag': '"etag-1"'});
          }
          return http.Response(env2, 200, headers: {'ETag': '"etag-2"'});
        }
        if (req.method == 'PUT') {
          putCount++;
          seenIfMatch.add(req.headers['If-Match']);
          if (putCount == 1) {
            return http.Response('Precondition Failed', 412);
          }
          return http.Response('', 204);
        }
        return http.Response('', 404);
      });

      final service = WebDavSyncService(client: client);
      const cfg = WebDavConfig(
        serverUrl: 'https://dav.example.com/dav',
        username: 'u',
        password: 'p',
      );
      final result = await service.syncVault(
        localData: VaultData(
          vaultId: 'sync-vault-1',
          items: [localItem],
          updatedAt: t1,
        ),
        header: keys.header,
        dek: keys.dek,
        config: cfg,
        retryDelay: (_) => Duration.zero,
      );

      expect(getCount, 2);
      expect(putCount, 2);
      expect(seenIfMatch, ['"etag-1"', '"etag-2"']);
      expect(result.optimisticLockUsed, isTrue);
      expect(result.retryCount, 1);
      expect(result.mergedData.items.map((e) => e.id).toSet(), {
        'local-item',
        'remote-v1',
        'remote-v2',
      });
      VaultCrypto.zeroize(keys.dek);
    });

    test('syncVault sends If-None-Match: * on initial creation and falls back on 501',
        () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'sync-vault-new',
        vaultName: 'New Sync',
        masterPassword: 'SyncPwd#2026',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );

      var putCount = 0;
      final seenIfNoneMatch = <String?>[];
      final client = MockClient((req) async {
        if (req.method == 'MKCOL') return http.Response('', 201);
        if (req.method == 'GET') return http.Response('', 404);
        if (req.method == 'PUT') {
          putCount++;
          seenIfNoneMatch.add(req.headers['If-None-Match']);
          if (putCount == 1) {
            return http.Response('Not Implemented', 501);
          }
          return http.Response('', 201);
        }
        return http.Response('', 404);
      });

      final service = WebDavSyncService(client: client);
      const cfg = WebDavConfig(
        serverUrl: 'https://dav.example.com/dav',
        username: 'u',
        password: 'p',
      );
      final result = await service.syncVault(
        localData: VaultData(
          vaultId: 'sync-vault-new',
          items: const [],
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
        header: keys.header,
        dek: keys.dek,
        config: cfg,
      );

      expect(putCount, 2);
      expect(seenIfNoneMatch, ['*', null]);
      expect(result.optimisticLockUsed, isFalse);
      VaultCrypto.zeroize(keys.dek);
    });

    test('RemoteSyncManifest.fromJson parses legacy formatVersion 1 header cleanly',
        () async {
      const vaultId = 'sync-v1-manifest';
      final kdfParams = VaultCrypto.createDefaultKdfParams(
        memoryKiB: 4096,
        iterations: 1,
      );
      final kek = await VaultCrypto.deriveKek(
        'SyncV1Pwd#2026',
        kdfParams,
        useIsolate: false,
      );
      final dek = VaultCrypto.generateRandomBytes(32);
      final legacyWrappedDek = await VaultCrypto.encryptAesGcm(
        dek,
        kek,
        aad: Uint8List.fromList(utf8.encode('dek:$vaultId')),
      );
      final now = DateTime.utc(2026, 12, 1, 12, 0);
      final v1Header = VaultHeader(
        formatVersion: 1,
        vaultId: vaultId,
        vaultName: 'Sync V1 Vault',
        kdfParams: kdfParams,
        wrappedDek: legacyWrappedDek,
        updatedAt: now,
      );
      final manifest = RemoteSyncManifest(
        vaultId: vaultId,
        header: v1Header,
        updatedAt: now,
        items: const {},
      );

      final parsed = RemoteSyncManifest.fromJson(
        jsonDecode(jsonEncode(manifest.toJson())) as Map<String, dynamic>,
      );
      expect(parsed.header.formatVersion, 1);
      final unwrapped = await VaultCrypto.unwrapDek(
        parsed.header.wrappedDek,
        kek,
        vaultId: parsed.header.vaultId,
        formatVersion: parsed.header.formatVersion,
        kdfParams: parsed.header.kdfParams,
      );
      expect(unwrapped, dek);

      VaultCrypto.zeroize(kek);
      VaultCrypto.zeroize(dek);
      VaultCrypto.zeroize(unwrapped);
    });
  });
}
