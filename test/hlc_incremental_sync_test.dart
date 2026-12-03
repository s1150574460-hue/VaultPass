import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/sync/hlc.dart';
import 'package:vaultpass/core/sync/hlc_merge.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';
import 'package:vaultpass/core/utils/text_encoding_repair.dart';

class _MemDavServer {
  final Map<String, List<int>> files = {};
  final Map<String, String> etags = {};
  final Set<String> collections = {'/dav/VaultPass'};
  final List<(String method, String path)> log = [];
  int _etagCounter = 0;
  bool rejectNestedMkcol = false;
  int injectNextManifest412 = 0;

  Future<void> Function()? onBeforeNextManifestPut;

  String nextEtag() => '"etag-${++_etagCounter}"';

  MockClient buildClient() {
    return MockClient((req) async {
      final method = req.method;
      var path = req.url.path;
      log.add((method, path));

      if (method == 'MKCOL') {
        final clean = path.endsWith('/') && path.length > 1
            ? path.substring(0, path.length - 1)
            : path;
        if (rejectNestedMkcol && clean.endsWith('_v2')) {
          return http.Response('Not Implemented', 501);
        }
        if (collections.contains(clean)) {
          return http.Response('Method Not Allowed', 405);
        }
        collections.add(clean);
        return http.Response('', 201);
      }

      if (method == 'PROPFIND') {
        final entries = <String>[
          '''
  <D:response>
    <D:href>/dav/VaultPass/</D:href>
    <D:propstat><D:prop><D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat>
  </D:response>''',
        ];
        final seenV2 = <String>{};
        for (final col in collections) {
          final m = RegExp(r'^/dav/VaultPass/([^/]+_v2)$').firstMatch(col);
          if (m != null) {
            final name = m.group(1)!;
            if (seenV2.add(name)) {
              entries.add('''
  <D:response>
    <D:href>/dav/VaultPass/$name/</D:href>
    <D:propstat><D:prop><D:resourcetype><D:collection/></D:resourcetype><D:getlastmodified>2026-11-30T12:00:00Z</D:getlastmodified></D:prop></D:propstat>
  </D:response>''');
            }
          }
        }
        for (final f in files.keys) {
          if (RegExp(r'^/dav/VaultPass/[^/]+\.vpx$').hasMatch(f)) {
            entries.add('''
  <D:response>
    <D:href>$f</D:href>
    <D:propstat><D:prop><D:getcontentlength>${files[f]!.length}</D:getcontentlength><D:getlastmodified>2026-11-30T11:00:00Z</D:getlastmodified></D:prop></D:propstat>
  </D:response>''');
          }
        }
        final xml = '''<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:">
${entries.join('\n')}
</D:multistatus>''';
        return http.Response(xml, 207);
      }

      if (method == 'GET') {
        final data = files[path];
        if (data == null) return http.Response('', 404);
        final headers = <String, String>{};
        if (etags.containsKey(path)) {
          headers['ETag'] = etags[path]!;
        }
        return http.Response.bytes(data, 200, headers: headers);
      }

      if (method == 'PUT') {
        if (path.endsWith('/manifest.json')) {
          if (onBeforeNextManifestPut != null) {
            final cb = onBeforeNextManifestPut!;
            onBeforeNextManifestPut = null;
            await cb();
          }
          if (injectNextManifest412 > 0) {
            injectNextManifest412--;
            return http.Response('Precondition Failed', 412);
          }
        }
        final ifMatch = req.headers['If-Match'];
        final ifNoneMatch = req.headers['If-None-Match'];
        final currentEtag = etags[path];
        if (ifNoneMatch == '*' && files.containsKey(path)) {
          return http.Response('Precondition Failed', 412);
        }
        if (ifMatch != null && currentEtag != null && ifMatch != currentEtag) {
          return http.Response('Precondition Failed', 412);
        }
        files[path] = req.bodyBytes;
        etags[path] = nextEtag();
        return http.Response('', files.containsKey(path) ? 204 : 201);
      }

      return http.Response('', 404);
    });
  }
}

class _MemKeyStore extends BiometricKeyStore {
  @override
  Future<void> deleteDek(String vaultId) async {}
  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}
}

void main() {
  const davCfg = WebDavConfig(
    serverUrl: 'https://dav.example.com/dav',
    username: 'alice',
    password: 'pwd',
  );

  group('Phase 2C Batch 4: HLC + manifest.json incremental sync', () {
    test('HlcClock stays strictly monotonic under clock skew and remote advances',
        () {
      final clockA = HlcClock(nodeId: 'aaaa1111');
      final clockB = HlcClock(nodeId: 'bbbb2222');

      final t10 = DateTime.fromMillisecondsSinceEpoch(1796000000000, isUtc: true);
      final h1 = clockA.now(wallClock: t10);
      // Wall clock steps backward by 60 seconds!
      final h2 = clockA.now(
        wallClock: t10.subtract(const Duration(seconds: 60)),
      );
      expect(h2 > h1, isTrue);
      expect(h2.toString().compareTo(h1.toString()), greaterThan(0));

      // Remote event 30 seconds in the future pulls clockA forward
      final futureWall = t10.add(const Duration(seconds: 30));
      final r1 = clockB.now(wallClock: futureWall);
      final afterReceive = clockA.receive(r1, wallClock: t10);
      expect(afterReceive > r1, isTrue);
      expect(afterReceive > h2, isTrue);

      final reparsed = HlcTimestamp.parse(afterReceive.toString());
      expect(reparsed, afterReceive);
    });

    test('HlcMergeEngine merges concurrent field edits and password history without overwriting',
        () {
      final clockA = HlcClock(nodeId: 'dev_aaaa');
      final clockB = HlcClock(nodeId: 'dev_bbbb');
      final t0 = DateTime.utc(2026, 11, 30, 10, 0);

      final base = HlcMergeEngine.stampItemChanges(
        next: VaultItem(
          id: 'item-1',
          vaultId: 'v-1',
          category: ItemCategory.login,
          title: 'GitHub',
          tags: const ['dev'],
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名',
              value: 'alice',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'OldPass#1',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 'note',
              label: '备注',
              value: 'initial',
              type: FieldType.note,
            ),
          ],
          createdAt: t0,
          updatedAt: t0,
        ),
        hlc: clockA.now(wallClock: t0),
      );

      // Device A updates password at t0 + 10s
      final tA = t0.add(const Duration(seconds: 10));
      final devA = HlcMergeEngine.stampItemChanges(
        previous: base,
        next: base.copyWith(
          fields: [
            base.fields[0],
            base.fields[1].copyWith(value: 'NewPass#A'),
            base.fields[2],
          ],
          passwordHistory: [
            PasswordHistoryEntry(value: 'OldPass#1', changedAt: tA),
          ],
          updatedAt: tA,
        ),
        hlc: clockA.now(wallClock: tA),
      );

      // Device B concurrently updates tags + note at t0 + 12s (without seeing Device A's password)
      final tB = t0.add(const Duration(seconds: 12));
      final devB = HlcMergeEngine.stampItemChanges(
        previous: base,
        next: base.copyWith(
          tags: const ['dev', 'prod'],
          fields: [
            base.fields[0],
            base.fields[1],
            base.fields[2].copyWith(value: '2FA backup on YubiKey'),
          ],
          updatedAt: tB,
        ),
        hlc: clockB.now(wallClock: tB),
      );

      final merged = HlcMergeEngine.mergeItem(devA, devB).merged;
      // Password from Device A preserved AND note + tags from Device B preserved!
      expect(merged.primaryPassword, 'NewPass#A');
      expect(
        merged.fields.firstWhere((f) => f.id == 'note').value,
        '2FA backup on YubiKey',
      );
      expect(merged.tags, ['dev', 'prod']);
      expect(merged.passwordHistory.length, 1);
      expect(merged.passwordHistory.single.value, 'OldPass#1');
    });

    test(
        'syncVaultIncremental bootstraps legacy .vpx, transfers ONLY 1/50 changed item, handles 412 retry, syncs .vpa attachments, and restores new device',
        () async {
      final tmpDirA = await Directory.systemTemp.createTemp('vp_inc_a_');
      final tmpDirB = await Directory.systemTemp.createTemp('vp_inc_b_');
      final repoA = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDirA,
      );
      final repoB = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDirB,
      );

      try {
        final server = _MemDavServer();
        final service = WebDavSyncService(client: server.buildClient());
        final clockA = HlcClock(nodeId: 'node_aaa');
        final clockB = HlcClock(nodeId: 'node_bbb');

        final vaultA = await repoA.createVault(
          name: 'Incremental Vault',
          masterPassword: 'IncMaster#2026',
        );
        final vaultId = vaultA.summary.id;
        final t0 = DateTime.utc(2026, 11, 30, 8, 0);

        // Seed legacy <vaultId>.vpx with 1 pre-existing legacy item on server
        final legacyItem = VaultItem(
          id: 'legacy-item-0',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'Legacy Remote Entry',
          fields: const [
            ItemField(
              id: 'password',
              label: '密码',
              value: 'LegPwd#1',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: t0,
          updatedAt: t0,
        );
        final legacyEnv = await VaultCrypto.encryptVaultContainer(
          data: VaultData(vaultId: vaultId, items: [legacyItem], updatedAt: t0),
          header: vaultA.header,
          dek: vaultA.dek,
        );
        server.files['/dav/VaultPass/$vaultId.vpx'] = utf8.encode(legacyEnv);
        server.etags['/dav/VaultPass/$vaultId.vpx'] = server.nextEtag();

        // Create 49 local items on Device A + 1 attachment on item-1
        final attBytes = Uint8List.fromList(utf8.encode('SSH-PRIVATE-KEY-DATA'));
        final attMeta = await repoA.attachmentStore.encryptBytes(
          vaultId: vaultId,
          itemId: 'item-1',
          bytes: attBytes,
          fileName: 'id_rsa',
          dek: vaultA.dek,
        );
        final itemsA = List.generate(49, (i) {
          final id = 'item-${i + 1}';
          return HlcMergeEngine.stampItemChanges(
            next: VaultItem(
              id: id,
              vaultId: vaultId,
              category: ItemCategory.login,
              title: 'Entry $i',
              fields: [
                ItemField(
                  id: 'password',
                  label: '密码',
                  value: 'Pass#$i',
                  type: FieldType.password,
                  isSensitive: true,
                ),
              ],
              attachments: i == 0 ? [attMeta] : const [],
              createdAt: t0,
              updatedAt: t0,
            ),
            hlc: clockA.now(wallClock: t0),
          );
        });

        // 1. Initial incremental sync: bootstraps legacy item + uploads all 50 .vpi + 1 .vpa + manifest
        final res1 = await service.syncVaultIncremental(
          localData: VaultData(vaultId: vaultId, items: itemsA, updatedAt: t0),
          header: vaultA.header,
          dek: vaultA.dek,
          config: davCfg,
          attachmentStore: repoA.attachmentStore,
        );
        expect(res1.incrementalUsed, isTrue);
        expect(res1.mergedData.items.length, 50);
        expect(res1.uploadedItems, 50);
        expect(res1.downloadedItems, 1);
        expect(res1.uploadedAttachments, 1);
        expect(
          server.files.containsKey('/dav/VaultPass/${vaultId}_v2/manifest.json'),
          isTrue,
        );
        expect(
          server.files.containsKey(
            '/dav/VaultPass/${vaultId}_v2/attachments/${attMeta.id}.vpa',
          ),
          isTrue,
        );

        // 2. Edit ONLY 1 of 50 items -> MUST upload ONLY that 1 .vpi + manifest.json!
        server.log.clear();
        final t1 = t0.add(const Duration(minutes: 1));
        final editedItems = List<VaultItem>.from(res1.mergedData.items);
        final idxTarget = editedItems.indexWhere((e) => e.id == 'item-5');
        editedItems[idxTarget] = HlcMergeEngine.stampItemChanges(
          previous: editedItems[idxTarget],
          next: editedItems[idxTarget].copyWith(title: 'Entry 4 Updated', updatedAt: t1),
          hlc: clockA.now(wallClock: t1),
        );

        final res2 = await service.syncVaultIncremental(
          localData: VaultData(vaultId: vaultId, items: editedItems, updatedAt: t1),
          header: vaultA.header,
          dek: vaultA.dek,
          config: davCfg,
          attachmentStore: repoA.attachmentStore,
        );
        expect(res2.uploadedItems, 1);
        expect(res2.downloadedItems, 0);
        final putPaths = server.log
            .where((e) => e.$1 == 'PUT')
            .map((e) => e.$2)
            .toList();
        expect(putPaths, [
          '/dav/VaultPass/${vaultId}_v2/items/item-5.vpi',
          '/dav/VaultPass/${vaultId}_v2/manifest.json',
        ]);

        // 3. Simulate HTTP 412 race on manifest.json during concurrent remote edit -> auto-retry + delta merge!
        final t2 = t1.add(const Duration(minutes: 1));
        final concurrentLocal = List<VaultItem>.from(res2.mergedData.items);
        final local5Idx = concurrentLocal.indexWhere((e) => e.id == 'item-5');
        concurrentLocal[local5Idx] = HlcMergeEngine.stampItemChanges(
          previous: concurrentLocal[local5Idx],
          next: concurrentLocal[local5Idx].copyWith(isFavorite: true, updatedAt: t2),
          hlc: clockA.now(wallClock: t2),
        );

        // Before Device A's first PUT manifest.json, Device B modifies item-5's password + uploads item-5.vpi & manifest
        server.onBeforeNextManifestPut = () async {
          final item5 = concurrentLocal[local5Idx];
          final remoteUpdated5 = HlcMergeEngine.stampItemChanges(
            previous: res2.mergedData.items.firstWhere((e) => e.id == 'item-5'),
            next: res2.mergedData.items.firstWhere((e) => e.id == 'item-5').copyWith(
              fields: [
                item5.fields.first.copyWith(value: 'RemoteRacePwd#99'),
              ],
              updatedAt: t2.add(const Duration(seconds: 5)),
            ),
            hlc: clockB.now(wallClock: t2.add(const Duration(seconds: 5))),
          );
          final encBlob = await VaultCrypto.encryptAesGcm(
            Uint8List.fromList(
              utf8.encode(jsonEncode({'v': 2, 'item': remoteUpdated5.toJson()})),
            ),
            vaultA.dek,
            aad: Uint8List.fromList(
              utf8.encode('vpi:2|$vaultId|item-5|${remoteUpdated5.itemHlc}'),
            ),
          );
          final vpiJson = jsonEncode({
            'magic': 'VAULTPASS_VPI',
            'v': 2,
            'vaultId': vaultId,
            'itemId': 'item-5',
            'itemHlc': remoteUpdated5.itemHlc,
            'blob': encBlob.toJson(),
          });
          server.files['/dav/VaultPass/${vaultId}_v2/items/item-5.vpi'] =
              utf8.encode(vpiJson);
          final manMap = jsonDecode(
            utf8.decode(
              server.files['/dav/VaultPass/${vaultId}_v2/manifest.json']!,
            ),
          ) as Map<String, dynamic>;
          (manMap['items'] as Map<String, dynamic>)['item-5'] = {
            'hlc': remoteUpdated5.itemHlc,
            'hash': await HlcMergeEngine.computeItemHash(remoteUpdated5),
            'deleted': false,
          };
          server.files['/dav/VaultPass/${vaultId}_v2/manifest.json'] =
              utf8.encode(jsonEncode(manMap));
          server.etags['/dav/VaultPass/${vaultId}_v2/manifest.json'] =
              server.nextEtag();
        };
        server.injectNextManifest412 = 1;

        final res3 = await service.syncVaultIncremental(
          localData:
              VaultData(vaultId: vaultId, items: concurrentLocal, updatedAt: t2),
          header: vaultA.header,
          dek: vaultA.dek,
          config: davCfg,
          attachmentStore: repoA.attachmentStore,
          retryDelay: (_) => const Duration(milliseconds: 50),
        );
        expect(res3.retryCount, 1);
        final mergedItem5 =
            res3.mergedData.items.firstWhere((e) => e.id == 'item-5');
        expect(mergedItem5.isFavorite, isTrue);
        expect(mergedItem5.primaryPassword, 'RemoteRacePwd#99');

        // 4. Discovery & fresh-device restore from v2 incremental directory (including .vpa attachments)
        final listed = await service.listRemoteVaults(davCfg);
        expect(listed.length, 1);
        expect(listed.single.vaultId, vaultId);
        expect(listed.single.isV2, isTrue);

        final bundle = await service.downloadRemoteVaultBundle(
          config: davCfg,
          vaultId: vaultId,
          masterPassword: 'IncMaster#2026',
          useIsolate: false,
        );
        expect(bundle.fromV2Incremental, isTrue);
        expect(bundle.data.items.length, 50);
        expect(bundle.restoredAttachments.containsKey(attMeta.id), isTrue);

        final restoredB = await repoB.importRestoredRemoteVault(
          restored: bundle,
          masterPassword: 'IncMaster#2026',
          preserveVaultId: true,
        );
        expect(restoredB.summary.id, vaultId);
        final restoredAttPlain = await repoB.attachmentStore.decryptToBytes(
          vaultId: vaultId,
          itemId: 'item-1',
          attachment: attMeta,
          dek: restoredB.dek,
        );
        expect(restoredAttPlain, equals(attBytes));

        VaultCrypto.zeroize(vaultA.dek);
        VaultCrypto.zeroize(restoredB.dek);
      } finally {
        repoA.closeAllStores();
        repoB.closeAllStores();
        if (await tmpDirA.exists()) await tmpDirA.delete(recursive: true);
        if (await tmpDirB.exists()) await tmpDirB.delete(recursive: true);
      }
    });

    test('syncVaultIncremental falls back gracefully to legacy .vpx when server rejects _v2 MKCOL with 501',
        () async {
      final server = _MemDavServer()..rejectNestedMkcol = true;
      final service = WebDavSyncService(client: server.buildClient());
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'fallback-v1',
        vaultName: 'Fallback',
        masterPassword: 'FallbackPwd#2026',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );

      final res = await service.syncVaultIncremental(
        localData: VaultData(
          vaultId: 'fallback-v1',
          items: const [],
          updatedAt: DateTime.utc(2026, 11, 30),
        ),
        header: keys.header,
        dek: keys.dek,
        config: davCfg,
      );
      expect(res.incrementalUsed, isFalse);
      expect(
        server.files.containsKey('/dav/VaultPass/fallback-v1.vpx'),
        isTrue,
      );
      VaultCrypto.zeroize(keys.dek);
    });

    test(
        'restoring v2 incremental vault preserves Chinese/Unicode vaultName when server omits charset',
        () async {
      const expectedName = '主保险库 · 工作🔑';
      final tmpDirA = await Directory.systemTemp.createTemp('vp_utf8_v2_a_');
      final tmpDirB = await Directory.systemTemp.createTemp('vp_utf8_v2_b_');
      final repoA = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDirA,
      );
      final repoB = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDirB,
      );

      try {
        final server = _MemDavServer();
        final baseClient = server.buildClient();
        // Simulate real WebDAV servers returning `Content-Type: application/json`
        // without `; charset=utf-8`, which causes package:http `response.body`
        // to default to Latin-1.
        final clientNoCharset = MockClient((req) async {
          final fwd = http.Request(req.method, req.url)
            ..headers.addAll(req.headers)
            ..bodyBytes = req.bodyBytes;
          final resp = await baseClient.send(fwd);
          final bodyBytes = await resp.stream.toBytes();
          final headers = Map<String, String>.from(resp.headers);
          if (req.method == 'GET') {
            headers['content-type'] = 'application/json';
          }
          return http.Response.bytes(
            bodyBytes,
            resp.statusCode,
            headers: headers,
          );
        });
        final service = WebDavSyncService(client: clientNoCharset);

        final vaultA = await repoA.createVault(
          name: expectedName,
          masterPassword: 'Utf8Master#2026',
        );
        final vaultId = vaultA.summary.id;
        final t0 = DateTime.utc(2026, 12, 2, 10, 0);
        final item = VaultItem(
          id: 'item-cn-1',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: '微信账号',
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名',
              value: 'zhangsan',
              type: FieldType.text,
            ),
          ],
          createdAt: t0,
          updatedAt: t0,
        );

        await service.syncVaultIncremental(
          localData: VaultData(vaultId: vaultId, items: [item], updatedAt: t0),
          header: vaultA.header,
          dek: vaultA.dek,
          config: davCfg,
        );

        final bundle = await service.downloadRemoteVaultBundle(
          config: davCfg,
          vaultId: vaultId,
          masterPassword: 'Utf8Master#2026',
          useIsolate: false,
        );
        expect(bundle.fromV2Incremental, isTrue);
        expect(bundle.header.vaultName, expectedName);

        final restoredB = await repoB.importRestoredRemoteVault(
          restored: bundle,
          masterPassword: 'Utf8Master#2026',
          preserveVaultId: true,
        );
        expect(restoredB.header.vaultName, expectedName);
        expect(restoredB.summary.name, expectedName);
        expect(restoredB.data.items.single.title, '微信账号');

        VaultCrypto.zeroize(vaultA.dek);
        VaultCrypto.zeroize(restoredB.dek);
      } finally {
        repoA.closeAllStores();
        repoB.closeAllStores();
        if (await tmpDirA.exists()) await tmpDirA.delete(recursive: true);
        if (await tmpDirB.exists()) await tmpDirB.delete(recursive: true);
      }
    });

    test(
        'restoring legacy .vpx vault preserves Chinese vaultName with octet-stream and UTF-8 BOM',
        () async {
      const expectedName = '个人密码库';
      final tmpDirB = await Directory.systemTemp.createTemp('vp_utf8_vpx_b_');
      final repoB = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDirB,
      );

      try {
        final keys = await VaultCrypto.createNewVaultKeys(
          vaultId: 'legacy-cn-vault',
          vaultName: expectedName,
          masterPassword: 'LegacyMaster#2026',
          useIsolate: false,
          memoryKiB: 4096,
          iterations: 1,
        );
        final t0 = DateTime.utc(2026, 12, 2, 11, 0);
        final vpxJson = await VaultCrypto.encryptVaultContainer(
          data: VaultData(
            vaultId: 'legacy-cn-vault',
            items: const [],
            updatedAt: t0,
          ),
          header: keys.header,
          dek: keys.dek,
        );
        final bomPrefixedBytes = Uint8List.fromList([
          0xEF,
          0xBB,
          0xBF,
          ...utf8.encode(vpxJson),
        ]);

        final client = MockClient((req) async {
          if (req.method == 'GET' && req.url.path.endsWith('/manifest.json')) {
            return http.Response('', 404);
          }
          if (req.method == 'GET' &&
              req.url.path.endsWith('/legacy-cn-vault.vpx')) {
            return http.Response.bytes(
              bomPrefixedBytes,
              200,
              headers: {'content-type': 'application/octet-stream'},
            );
          }
          return http.Response('', 404);
        });

        final service = WebDavSyncService(client: client);
        final bundle = await service.downloadRemoteVaultBundle(
          config: davCfg,
          vaultId: 'legacy-cn-vault',
          masterPassword: 'LegacyMaster#2026',
          useIsolate: false,
        );
        expect(bundle.fromV2Incremental, isFalse);
        expect(bundle.header.vaultName, expectedName);

        final restoredB = await repoB.importRestoredRemoteVault(
          restored: bundle,
          masterPassword: 'LegacyMaster#2026',
          preserveVaultId: true,
        );
        expect(restoredB.header.vaultName, expectedName);
        expect(restoredB.summary.name, expectedName);

        VaultCrypto.zeroize(keys.dek);
        VaultCrypto.zeroize(restoredB.dek);
      } finally {
        repoB.closeAllStores();
        if (await tmpDirB.exists()) await tmpDirB.delete(recursive: true);
      }
    });

    test(
        'repairMojibakeText recovers 1x/2x/3x ISO-8859-1, CP1252, and mixed mojibake with zero false positives',
        () {
      String encodeLatin1Mojibake(String input, int rounds) {
        var cur = input;
        for (var i = 0; i < rounds; i++) {
          cur = latin1.decode(utf8.encode(cur));
        }
        return cur;
      }

      // 1x, 2x, 3x ISO-8859-1 mojibake
      for (final original in ['主保险库', '个人保险库', '主', '工作 · 家庭🔑']) {
        expect(repairMojibakeText(encodeLatin1Mojibake(original, 1)), original);
        expect(repairMojibakeText(encodeLatin1Mojibake(original, 2)), original);
        expect(repairMojibakeText(encodeLatin1Mojibake(original, 3)), original);
      }

      // CP1252 mapped bytes (e.g. 0x99 -> ™, 0x93 -> “)
      // "主保险库" = E4 B8 BB | E4 BF 9D | E9 99 A9 | E5 BA 93
      const cp1252Mojibake = 'ä¸»ä¿\u009dé™©åº“';
      expect(repairMojibakeText(cp1252Mojibake), '主保险库');

      // Mixed mojibake + ASCII / valid Chinese
      final mixedAscii = '${encodeLatin1Mojibake('主保险库', 1)} (Copy)';
      expect(repairMojibakeText(mixedAscii), '主保险库 (Copy)');
      final mixedCn = '${encodeLatin1Mojibake('主保险库', 1)} 副本';
      expect(repairMojibakeText(mixedCn), '主保险库 副本');

      // Zero false positives on valid ASCII, Unicode, Western European & punctuation
      for (final clean in [
        'Personal Vault',
        '主保险库',
        'ワーク 🔐',
        'Café',
        'Müller',
        'Naïve',
        'Résumé',
        'Über',
        'Apple™',
        'Work — 2026',
        '“Vault”',
      ]) {
        expect(repairMojibakeText(clean), clean);
      }

      // VaultSummary.fromJson & VaultHeader.fromJson repair on deserialize
      final summary = VaultSummary.fromJson({
        'id': 'v-1',
        'name': encodeLatin1Mojibake('个人保险库', 2),
        'filePath': '/tmp/v-1.db',
        'createdAt': DateTime.utc(2026, 12, 3).toIso8601String(),
      });
      expect(summary.name, '个人保险库');
    });

    test(
        'downloadRemoteVaultBundle heals pre-tainted cloud 1x/2x mojibake manifest.json and legacy .vpx headers',
        () async {
      String encodeLatin1Mojibake(String input, int rounds) {
        var cur = input;
        for (var i = 0; i < rounds; i++) {
          cur = latin1.decode(utf8.encode(cur));
        }
        return cur;
      }

      final tmpDirB = await Directory.systemTemp.createTemp('vp_heal_b_');
      final repoB = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDirB,
      );

      try {
        // Case 1: v2 manifest.json containing pre-tainted 2x mojibake in UTF-8 JSON
        const v2Id = 'tainted-v2-vault';
        final v2Keys = await VaultCrypto.createNewVaultKeys(
          vaultId: v2Id,
          vaultName: encodeLatin1Mojibake('个人保险库', 2),
          masterPassword: 'HealMaster#2026',
          useIsolate: false,
          memoryKiB: 4096,
          iterations: 1,
        );
        final v2ManifestMap = RemoteSyncManifest(
          vaultId: v2Id,
          header: v2Keys.header,
          updatedAt: DateTime.utc(2026, 12, 3),
          items: const {},
        ).toJson();
        // Inject raw double-encoded vaultName directly into JSON payload
        (v2ManifestMap['header'] as Map<String, dynamic>)['vaultName'] =
            encodeLatin1Mojibake('个人保险库', 2);

        // Case 2: legacy .vpx containing pre-tainted 1x mojibake in UTF-8 JSON
        const v1Id = 'tainted-v1-vault';
        final v1Keys = await VaultCrypto.createNewVaultKeys(
          vaultId: v1Id,
          vaultName: '个人保险库',
          masterPassword: 'HealMaster#2026',
          useIsolate: false,
          memoryKiB: 4096,
          iterations: 1,
        );
        final v1RawJson = await VaultCrypto.encryptVaultContainer(
          data: VaultData(
            vaultId: v1Id,
            items: const [],
            updatedAt: DateTime.utc(2026, 12, 3),
          ),
          header: v1Keys.header,
          dek: v1Keys.dek,
        );
        final v1Map = jsonDecode(v1RawJson) as Map<String, dynamic>;
        (v1Map['header'] as Map<String, dynamic>)['vaultName'] =
            encodeLatin1Mojibake('工作保险库', 1);

        final client = MockClient((req) async {
          if (req.method == 'GET' &&
              req.url.path.endsWith('/${v2Id}_v2/manifest.json')) {
            return http.Response.bytes(
              utf8.encode(jsonEncode(v2ManifestMap)),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (req.method == 'GET' && req.url.path.endsWith('/$v1Id.vpx')) {
            return http.Response.bytes(
              utf8.encode(jsonEncode(v1Map)),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('', 404);
        });

        final service = WebDavSyncService(client: client);

        final bundleV2 = await service.downloadRemoteVaultBundle(
          config: davCfg,
          vaultId: v2Id,
          masterPassword: 'HealMaster#2026',
          useIsolate: false,
        );
        expect(bundleV2.repairedVaultName, isTrue);
        expect(bundleV2.header.vaultName, '个人保险库');

        final importedV2 = await repoB.importRestoredRemoteVault(
          restored: bundleV2,
          masterPassword: 'HealMaster#2026',
          preserveVaultId: true,
        );
        expect(importedV2.header.vaultName, '个人保险库');
        expect(importedV2.summary.name, '个人保险库');

        final bundleV1 = await service.downloadRemoteVaultBundle(
          config: davCfg,
          vaultId: v1Id,
          masterPassword: 'HealMaster#2026',
          useIsolate: false,
        );
        expect(bundleV1.repairedVaultName, isTrue);
        expect(bundleV1.header.vaultName, '工作保险库');

        VaultCrypto.zeroize(v2Keys.dek);
        VaultCrypto.zeroize(v1Keys.dek);
        VaultCrypto.zeroize(importedV2.dek);
        VaultCrypto.zeroize(bundleV1.dek);
      } finally {
        repoB.closeAllStores();
        if (await tmpDirB.exists()) await tmpDirB.delete(recursive: true);
      }
    });
  });
}
