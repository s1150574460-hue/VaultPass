import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/ipc/browser_ipc_protocol.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/sync/hlc.dart';
import 'package:vaultpass/core/sync/hlc_merge.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';
import 'package:vaultpass/core/utils/text_encoding_repair.dart';
import 'package:vaultpass/state/app_providers.dart';

class _MemDavServer {
  final Map<String, List<int>> files = {};
  final Map<String, String> etags = {};
  final Map<String, String> lastModified = {};
  final Set<String> collections = {'/dav/VaultPass'};
  final List<(String method, String path)> log = [];
  int _etagCounter = 0;
  bool rejectNestedMkcol = false;
  bool rejectHead = false;
  bool sendEtags = true;
  bool sendLastModified = false;
  bool failAllRequests = false;
  bool sendHeadersOnPut = true;
  int injectNextManifest412 = 0;

  Future<void> Function()? onBeforeNextManifestPut;
  Future<void> Function()? onBeforeNextManifestGet;

  String nextEtag() => '"etag-${++_etagCounter}"';

  MockClient buildClient() {
    return MockClient((req) async {
      final method = req.method;
      var path = req.url.path;
      log.add((method, path));

      if (failAllRequests) {
        throw const SocketException('Simulated offline');
      }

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

      if (method == 'HEAD') {
        if (rejectHead) return http.Response('Method Not Allowed', 405);
        final data = files[path];
        if (data == null) return http.Response('', 404);
        final headers = <String, String>{
          'content-length': '${data.length}',
        };
        if (sendEtags && etags.containsKey(path)) {
          headers['ETag'] = etags[path]!;
        }
        if (sendLastModified && lastModified.containsKey(path)) {
          headers['Last-Modified'] = lastModified[path]!;
        }
        final ifNoneMatch = req.headers['If-None-Match'];
        if (ifNoneMatch != null &&
            sendEtags &&
            etags[path] != null &&
            ifNoneMatch == etags[path]) {
          return http.Response('', 304, headers: headers);
        }
        final ifModifiedSince = req.headers['If-Modified-Since'];
        if (ifModifiedSince != null &&
            sendLastModified &&
            lastModified[path] != null &&
            ifModifiedSince == lastModified[path]) {
          return http.Response('', 304, headers: headers);
        }
        return http.Response('', 200, headers: headers);
      }

      if (method == 'GET') {
        if (path.endsWith('/manifest.json') && onBeforeNextManifestGet != null) {
          final cb = onBeforeNextManifestGet!;
          onBeforeNextManifestGet = null;
          await cb();
        }
        final data = files[path];
        if (data == null) return http.Response('', 404);
        final headers = <String, String>{
          'content-length': '${data.length}',
        };
        if (sendEtags && etags.containsKey(path)) {
          headers['ETag'] = etags[path]!;
        }
        if (sendLastModified && lastModified.containsKey(path)) {
          headers['Last-Modified'] = lastModified[path]!;
        }
        final ifNoneMatch = req.headers['If-None-Match'];
        if (ifNoneMatch != null &&
            sendEtags &&
            etags[path] != null &&
            ifNoneMatch == etags[path]) {
          return http.Response('', 304, headers: headers);
        }
        final ifModifiedSince = req.headers['If-Modified-Since'];
        if (ifModifiedSince != null &&
            sendLastModified &&
            lastModified[path] != null &&
            ifModifiedSince == lastModified[path]) {
          return http.Response('', 304, headers: headers);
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
        final existed = files.containsKey(path);
        files[path] = req.bodyBytes;
        etags[path] = nextEtag();
        lastModified[path] = HttpDate.format(DateTime.now().toUtc());
        final respHeaders = <String, String>{};
        if (sendHeadersOnPut) {
          if (sendEtags) respHeaders['ETag'] = etags[path]!;
          if (sendLastModified) {
            respHeaders['Last-Modified'] = lastModified[path]!;
          }
        }
        return http.Response('', existed ? 204 : 201, headers: respHeaders);
      }

      if (method == 'DELETE') {
        final existed = files.remove(path) != null;
        etags.remove(path);
        lastModified.remove(path);
        return http.Response('', existed ? 204 : 404);
      }

      return http.Response('', 404);
    });
  }
}

class _MemKeyStore extends BiometricKeyStore {
  final Map<String, WebDavConfig> _configs = {};

  @override
  Future<void> saveWebDavConfig(String vaultId, WebDavConfig config) async {
    _configs[vaultId] = config;
  }

  @override
  Future<WebDavConfig?> readWebDavConfig(String vaultId) async =>
      _configs[vaultId];

  @override
  Future<void> deleteDek(String vaultId) async {}
  @override
  Future<void> deleteWebDavConfig(String vaultId) async {
    _configs.remove(vaultId);
  }
  @override
  Future<void> deletePinEnvelope(String vaultId) async {}
  @override
  Future<List<PairedBrowserClient>> listPairedBrowsers() async => const [];
  @override
  Future<void> savePairedBrowsers(List<PairedBrowserClient> clients) async {}
}

class _TestSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(loaded: true);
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
        expect(putPaths.length, 2);
        expect(
          putPaths.first,
          matches(
            RegExp(
              '^/dav/VaultPass/${RegExp.escape(vaultId)}_v2/items/item-5_[0-9a-f]{16}\\.vpi\$',
            ),
          ),
        );
        expect(
          putPaths.last,
          '/dav/VaultPass/${vaultId}_v2/manifest.json',
        );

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

  group('Startup data-efficient cloud pull', () {
    Future<List<VaultItem>> seedVaultOnServer({
      required VaultRepository repo,
      required UnlockedVault vault,
      required WebDavSyncService service,
      required HlcClock clock,
      required int count,
      required DateTime baseTime,
    }) async {
      final items = List.generate(count, (i) {
        return HlcMergeEngine.stampItemChanges(
          next: VaultItem(
            id: 'item-${i + 1}',
            vaultId: vault.summary.id,
            category: ItemCategory.login,
            title: 'Site ${i + 1}',
            fields: [
              ItemField(
                id: 'password',
                label: '密码',
                value: 'Pwd#${i + 1}',
                type: FieldType.password,
                isSensitive: true,
              ),
            ],
            createdAt: baseTime,
            updatedAt: baseTime,
          ),
          hlc: clock.now(wallClock: baseTime),
        );
      });
      await repo.saveItemsBatch(vault, items);
      final res = await service.syncVaultIncremental(
        localData: vault.data.copyWith(items: items, updatedAt: baseTime),
        header: vault.header,
        dek: vault.dek,
        config: davCfg,
      );
      expect(res.incrementalUsed, isTrue);
      expect(res.remoteValidator, isNotNull);
      return res.mergedData.items;
    }

    test(
        'pullVaultIncremental sends only HEAD when ETag matches, falls back to conditional GET on 405, and matches Last-Modified + Content-Length',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('vp_pull_head_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDir,
      );
      try {
        final server = _MemDavServer();
        final service = WebDavSyncService(client: server.buildClient());
        final clock = HlcClock(nodeId: 'dev_a');
        final t0 = DateTime.utc(2026, 12, 10, 8, 0);
        final vault = await repo.createVault(
          name: 'Pull Head Test',
          masterPassword: 'PullMaster#2026',
        );
        final items = await seedVaultOnServer(
          repo: repo,
          vault: vault,
          service: service,
          clock: clock,
          count: 5,
          baseTime: t0,
        );
        final localData = vault.data.copyWith(items: items, updatedAt: t0);

        // First pull without cache populates validator
        server.log.clear();
        final first = await service.pullVaultIncremental(
          localData: localData,
          dek: vault.dek,
          config: davCfg,
        );
        expect(first.downloadedItems, 0);
        expect(first.uploadedItems, 0);
        expect(first.notModified, isFalse);
        expect(first.remoteValidator?.etag, isNotNull);

        // 1. Subsequent pull with matching ETag sends ONLY HEAD manifest.json (0 GET, 0 PUT)
        server.log.clear();
        final unchanged = await service.pullVaultIncremental(
          localData: localData,
          dek: vault.dek,
          config: davCfg,
          cachedValidator: first.remoteValidator,
        );
        expect(unchanged.notModified, isTrue);
        expect(unchanged.downloadedItems, 0);
        expect(unchanged.uploadedItems, 0);
        expect(server.log, [
          ('HEAD', '/dav/VaultPass/${vault.summary.id}_v2/manifest.json'),
        ]);

        // 2. When server rejects HEAD with 405, falls back to conditional GET -> 304
        server.rejectHead = true;
        server.log.clear();
        final condGet = await service.pullVaultIncremental(
          localData: localData,
          dek: vault.dek,
          config: davCfg,
          cachedValidator: first.remoteValidator,
        );
        expect(condGet.notModified, isTrue);
        expect(server.log, [
          ('HEAD', '/dav/VaultPass/${vault.summary.id}_v2/manifest.json'),
          ('GET', '/dav/VaultPass/${vault.summary.id}_v2/manifest.json'),
        ]);
        server.rejectHead = false;

        // 3. When server omits ETag, matches Last-Modified + Content-Length via HEAD
        server.sendEtags = false;
        server.sendLastModified = true;
        final manifestPath = '/dav/VaultPass/${vault.summary.id}_v2/manifest.json';
        server.lastModified[manifestPath] =
            HttpDate.format(DateTime.utc(2026, 12, 10, 9, 0));
        final lmSeed = await service.pullVaultIncremental(
          localData: localData,
          dek: vault.dek,
          config: davCfg,
        );
        expect(lmSeed.remoteValidator?.etag, isNull);
        expect(lmSeed.remoteValidator?.lastModified, isNotNull);
        expect(lmSeed.remoteValidator?.contentLength, isNotNull);

        server.log.clear();
        final lmUnchanged = await service.pullVaultIncremental(
          localData: localData,
          dek: vault.dek,
          config: davCfg,
          cachedValidator: lmSeed.remoteValidator,
        );
        expect(lmUnchanged.notModified, isTrue);
        expect(server.log, [('HEAD', manifestPath)]);

        // 4. Config fingerprint change invalidates cached validator (forces GET)
        final otherCfg = davCfg.copyWith(remoteFolder: '/OtherFolder');
        server.sendEtags = true;
        server.sendLastModified = false;
        server.log.clear();
        final mismatchFuture = service.pullVaultIncremental(
          localData: localData,
          dek: vault.dek,
          config: otherCfg,
          cachedValidator: first.remoteValidator,
        );
        final mismatch = await mismatchFuture;
        expect(mismatch.notModified, isTrue); // 404 on manifest + 404 on legacy
        expect(
          server.log.any((e) => e.$1 == 'GET' && e.$2.endsWith('manifest.json')),
          isTrue,
        );
        expect(
          server.log.any((e) => e.$1 == 'HEAD'),
          isFalse,
        );

        VaultCrypto.zeroize(vault.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });

    test(
        'pullVaultIncremental downloads only the single changed .vpi item and performs zero uploads',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('vp_pull_delta_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDir,
      );
      try {
        final server = _MemDavServer();
        final service = WebDavSyncService(client: server.buildClient());
        final clockA = HlcClock(nodeId: 'dev_aaa');
        final clockB = HlcClock(nodeId: 'dev_bbb');
        final t0 = DateTime.utc(2026, 12, 10, 10, 0);
        final vault = await repo.createVault(
          name: 'Pull Delta Test',
          masterPassword: 'DeltaMaster#2026',
        );
        final items = await seedVaultOnServer(
          repo: repo,
          vault: vault,
          service: service,
          clock: clockA,
          count: 10,
          baseTime: t0,
        );
        final initialSync = await service.syncVaultIncremental(
          localData: vault.data.copyWith(items: items, updatedAt: t0),
          header: vault.header,
          dek: vault.dek,
          config: davCfg,
        );

        // Device B updates ONLY item-3 on cloud
        final t1 = t0.add(const Duration(minutes: 5));
        final remoteItems = List<VaultItem>.from(initialSync.mergedData.items);
        final targetIdx = remoteItems.indexWhere((e) => e.id == 'item-3');
        remoteItems[targetIdx] = HlcMergeEngine.stampItemChanges(
          previous: remoteItems[targetIdx],
          next: remoteItems[targetIdx].copyWith(
            title: 'Site 3 From Phone',
            updatedAt: t1,
          ),
          hlc: clockB.now(wallClock: t1),
        );
        await service.syncVaultIncremental(
          localData: vault.data.copyWith(items: remoteItems, updatedAt: t1),
          header: vault.header,
          dek: vault.dek,
          config: davCfg,
        );

        // Device A also adds a local-only item-local (must NOT be uploaded by pull)
        final localOnly = HlcMergeEngine.stampItemChanges(
          next: VaultItem(
            id: 'item-local',
            vaultId: vault.summary.id,
            category: ItemCategory.login,
            title: 'Local Draft',
            fields: const [],
            createdAt: t1,
            updatedAt: t1,
          ),
          hlc: clockA.now(wallClock: t1),
        );
        final localDataWithDraft = initialSync.mergedData.copyWith(
          items: [...initialSync.mergedData.items, localOnly],
        );

        server.log.clear();
        final pulled = await service.pullVaultIncremental(
          localData: localDataWithDraft,
          dek: vault.dek,
          config: davCfg,
          cachedValidator: initialSync.remoteValidator,
        );
        expect(pulled.notModified, isFalse);
        expect(pulled.downloadedItems, 1);
        expect(pulled.uploadedItems, 0);
        expect(
          pulled.mergedData.items.firstWhere((e) => e.id == 'item-3').title,
          'Site 3 From Phone',
        );
        expect(
          pulled.mergedData.items.any((e) => e.id == 'item-local'),
          isTrue,
        );
        expect(server.log.where((e) => e.$1 == 'PUT'), isEmpty);
        expect(server.log.where((e) => e.$1 == 'MKCOL'), isEmpty);
        final getPaths = server.log
            .where((e) => e.$1 == 'GET')
            .map((e) => e.$2)
            .toList();
        expect(getPaths.length, 2);
        expect(
          getPaths.first,
          '/dav/VaultPass/${vault.summary.id}_v2/manifest.json',
        );
        expect(
          getPaths.last,
          matches(
            RegExp(
              '^/dav/VaultPass/${RegExp.escape(vault.summary.id)}_v2/items/item-3_[0-9a-f]{16}\\.vpi\$',
            ),
          ),
        );

        VaultCrypto.zeroize(vault.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });

    test(
        'pullVaultIncremental handles legacy .vpx HEAD 304 and pulls updates without uploading',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('vp_pull_legacy_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDir,
      );
      try {
        final server = _MemDavServer();
        final service = WebDavSyncService(client: server.buildClient());
        final t0 = DateTime.utc(2026, 12, 10, 12, 0);
        final vault = await repo.createVault(
          name: 'Legacy Pull Test',
          masterPassword: 'LegacyPull#2026',
        );
        final initialRes = await service.syncVault(
          localData: vault.data.copyWith(updatedAt: t0),
          header: vault.header,
          dek: vault.dek,
          config: davCfg,
        );
        expect(initialRes.remoteValidator?.isV2, isFalse);

        // Unchanged legacy .vpx -> HEAD 404 (v2 missing) + HEAD 304 (legacy)?
        // First pull detects v2 404 and checks legacy with HEAD -> 304!
        server.log.clear();
        final unchanged = await service.pullVaultIncremental(
          localData: vault.data,
          dek: vault.dek,
          config: davCfg,
          cachedValidator: initialRes.remoteValidator,
        );
        expect(unchanged.notModified, isTrue);
        expect(unchanged.incrementalUsed, isFalse);
        expect(server.log, [
          ('HEAD', '/dav/VaultPass/${vault.summary.id}_v2/manifest.json'),
          ('HEAD', '/dav/VaultPass/${vault.summary.id}.vpx'),
        ]);

        // Another device updates legacy .vpx with 1 item
        final t1 = t0.add(const Duration(minutes: 2));
        final remoteItem = VaultItem(
          id: 'legacy-remote-1',
          vaultId: vault.summary.id,
          category: ItemCategory.login,
          title: 'From Legacy Phone',
          fields: const [],
          createdAt: t1,
          updatedAt: t1,
        );
        await service.syncVault(
          localData: vault.data.copyWith(items: [remoteItem], updatedAt: t1),
          header: vault.header,
          dek: vault.dek,
          config: davCfg,
        );

        server.log.clear();
        final pulled = await service.pullVaultIncremental(
          localData: vault.data,
          dek: vault.dek,
          config: davCfg,
          cachedValidator: initialRes.remoteValidator,
        );
        expect(pulled.notModified, isFalse);
        expect(pulled.incrementalUsed, isFalse);
        expect(pulled.downloadedItems, 1);
        expect(pulled.uploadedItems, 0);
        expect(
          pulled.mergedData.items.single.title,
          'From Legacy Phone',
        );
        expect(server.log.where((e) => e.$1 == 'PUT'), isEmpty);

        VaultCrypto.zeroize(vault.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });

    test(
        'VaultSessionNotifier triggers startup pull once on first unlock, persists validator, updates state, and handles offline gracefully',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final tmpDir = await Directory.systemTemp.createTemp('vp_session_pull_');
      final keyStore = _MemKeyStore();
      final repo = VaultRepository(
        keyStore: keyStore,
        rootDirProvider: () async => tmpDir,
      );
      final server = _MemDavServer();
      final service = WebDavSyncService(client: server.buildClient());
      final clock = HlcClock(nodeId: 'remote_phone');
      const pwd = 'SessionPull#2026';

      try {
        // Seed local vault with WebDAV enabled + 1 item synced to cloud
        final created = await repo.createVault(
          name: 'Auto Pull Vault',
          masterPassword: pwd,
        );
        final vaultId = created.summary.id;
        await keyStore.saveWebDavConfig(vaultId, davCfg);
        final updatedSummary = created.summary.copyWith(webDavEnabled: true);
        await repo.updateSummary(updatedSummary);
        final t0 = DateTime.utc(2026, 12, 11, 9, 0);
        final initialItems = await seedVaultOnServer(
          repo: repo,
          vault: created,
          service: service,
          clock: clock,
          count: 1,
          baseTime: t0,
        );

        // Remote device pushes item-2 while desktop app is closed
        final t1 = t0.add(const Duration(minutes: 10));
        final remoteItem2 = HlcMergeEngine.stampItemChanges(
          next: VaultItem(
            id: 'item-2',
            vaultId: vaultId,
            category: ItemCategory.login,
            title: 'Added On Mobile',
            fields: const [],
            createdAt: t1,
            updatedAt: t1,
          ),
          hlc: clock.now(wallClock: t1),
        );
        await service.syncVaultIncremental(
          localData: created.data.copyWith(
            items: [...initialItems, remoteItem2],
            updatedAt: t1,
          ),
          header: created.header,
          dek: created.dek,
          config: davCfg,
        );
        VaultCrypto.zeroize(created.dek);
        repo.closeAllStores();

        // Launch a fresh session notifier (simulates app startup)
        final container = ProviderContainer(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(
              () => VaultSessionNotifier(repository: repo, webDav: service),
            ),
          ],
        );
        addTearDown(container.dispose);

        // Wait for _init() to load vault summary
        final notifier = container.read(vaultSessionProvider.notifier);
        for (var i = 0; i < 40; i++) {
          if (container.read(vaultSessionProvider).vaults.isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        final summary = container.read(vaultSessionProvider).vaults.single;
        expect(summary.webDavEnabled, isTrue);

        // 1. Offline first unlock must succeed and fail gracefully without marking pulled
        server.failAllRequests = true;
        server.log.clear();
        expect(await notifier.unlockWithPassword(summary, pwd), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(container.read(vaultSessionProvider).phase, VaultScreenPhase.unlocked);
        expect(container.read(vaultSessionProvider).allUnlockedItems.length, 1);

        // 2. Lock and unlock again while online -> pulls remote item-2 and saves validator!
        await notifier.lockAll();
        server.failAllRequests = false;
        server.log.clear();
        expect(await notifier.unlockWithPassword(summary, pwd), isTrue);
        for (var i = 0; i < 60; i++) {
          if (container.read(vaultSessionProvider).allUnlockedItems.length == 2) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        final afterPullState = container.read(vaultSessionProvider);
        expect(
          afterPullState.allUnlockedItems.any((it) => it.title == 'Added On Mobile'),
          isTrue,
        );
        expect(afterPullState.lastSyncMessage, contains('拉取 1 项'));
        expect(repo.readWebDavSyncValidator(vaultId)?.etag, isNotNull);
        expect(server.log.where((e) => e.$1 == 'PUT'), isEmpty);

        // 3. Locking and unlocking again in the SAME app run must NOT re-pull
        await notifier.lockAll();
        server.log.clear();
        expect(await notifier.unlockWithPassword(summary, pwd), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(server.log, isEmpty);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });

    test(
        'RemoteSyncValidator matches weak ETag, suppresses compressed Content-Length, and HEAD keeps method on 303',
        () async {
      const weakCache = RemoteSyncValidator(
        etag: 'W/"abc123"',
        lastModified: 'Wed, 10 Dec 2026 08:00:00 GMT',
        isV2: true,
        configFingerprint: 'https://dav.example.com/dav/VaultPass/|alice',
      );
      expect(weakCache.matchesRemote(etag: '"abc123"'), isTrue);
      expect(weakCache.matchesRemote(etag: 'w/"abc123"'), isTrue);
      expect(weakCache.matchesRemote(etag: '"other"'), isFalse);

      // Gzip Content-Encoding on GET must suppress compressed Content-Length so
      // a subsequent uncompressed HEAD matches on Last-Modified.
      final lastMod = HttpDate.format(DateTime.utc(2026, 12, 10, 8, 0));
      final manifestJson = jsonEncode(
        RemoteSyncManifest(
          vaultId: 'gzip-v1',
          header: (await VaultCrypto.createNewVaultKeys(
            vaultId: 'gzip-v1',
            vaultName: 'Gzip',
            masterPassword: 'GzipPassword#2026',
            useIsolate: false,
            memoryKiB: 4096,
            iterations: 1,
          ))
              .header,
          updatedAt: DateTime.utc(2026, 12, 10, 8, 0),
          items: const {},
        ).toJson(),
      );
      final reqLog = <(String, String, String?)>[];
      final client = MockClient((req) async {
        reqLog.add((req.method, req.url.path, req.headers['If-Modified-Since']));
        if (req.url.path.endsWith('/redirect-manifest.json')) {
          return http.Response(
            '',
            303,
            headers: {
              'location': 'https://dav.example.com/dav/VaultPass/gzip-v1_v2/manifest.json',
            },
          );
        }
        if (req.method == 'HEAD') {
          return http.Response(
            '',
            200,
            headers: {
              'last-modified': lastMod,
              'content-length': '${utf8.encode(manifestJson).length}',
            },
          );
        }
        return http.Response.bytes(
          utf8.encode(manifestJson),
          200,
          headers: {
            'last-modified': lastMod,
            'content-encoding': 'gzip',
            'content-length': '42',
          },
        );
      });
      final service = WebDavSyncService(client: client);
      final localData = VaultData(
        vaultId: 'gzip-v1',
        items: const [],
        updatedAt: DateTime.utc(2026, 12, 10, 8, 0),
      );
      final first = await service.pullVaultIncremental(
        localData: localData,
        dek: Uint8List(32),
        config: davCfg,
      );
      expect(first.remoteValidator?.contentLength, isNull);
      expect(first.remoteValidator?.lastModified, lastMod);

      // Subsequent HEAD returns uncompressed length != 42 -> must still be notModified!
      reqLog.clear();
      final second = await service.pullVaultIncremental(
        localData: localData,
        dek: Uint8List(32),
        config: davCfg,
        cachedValidator: first.remoteValidator,
      );
      expect(second.notModified, isTrue);
      expect(reqLog.single.$1, 'HEAD');
      expect(reqLog.single.$3, lastMod);

      // HEAD receiving 303 must follow redirect using HEAD (not GET).
      final redirectLog = <String>[];
      final redirectClient = MockClient((req) async {
        redirectLog.add(req.method);
        if (req.url.path.endsWith('/gzip-v1_v2/manifest.json') &&
            redirectLog.length == 1) {
          return http.Response(
            '',
            303,
            headers: {
              'location':
                  'https://dav.example.com/dav/VaultPass/gzip-v1_v2/manifest-final.json',
            },
          );
        }
        return http.Response(
          '',
          200,
          headers: {'etag': '"final-etag"', 'content-length': '99999'},
        );
      });
      final redirectSvc = WebDavSyncService(client: redirectClient);
      final redirectRes = await redirectSvc.pullVaultIncremental(
        localData: localData,
        dek: Uint8List(32),
        config: davCfg,
        cachedValidator: RemoteSyncValidator(
          etag: '"final-etag"',
          lastModified: lastMod,
          isV2: true,
          configFingerprint: davCfg.syncFingerprint,
        ),
      );
      expect(redirectRes.notModified, isTrue);
      expect(redirectLog, ['HEAD', 'HEAD']);
    });

    test(
        'Full sync omitting ETag clears stale validator; mid-flight lock allows retry; concurrent permanent delete is not resurrected',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final tmpDir = await Directory.systemTemp.createTemp('vp_audit_fixes_');
      final keyStore = _MemKeyStore();
      final repo = VaultRepository(
        keyStore: keyStore,
        rootDirProvider: () async => tmpDir,
      );
      final server = _MemDavServer();
      final service = WebDavSyncService(client: server.buildClient());
      final clock = HlcClock(nodeId: 'remote_dev');
      const pwd = 'AuditFixPassword#2026';

      try {
        final created = await repo.createVault(
          name: 'Audit Fixes Vault',
          masterPassword: pwd,
        );
        final vaultId = created.summary.id;
        await keyStore.saveWebDavConfig(vaultId, davCfg);
        await repo.updateSummary(created.summary.copyWith(webDavEnabled: true));
        final t0 = DateTime.utc(2026, 12, 12, 8, 0);
        final seeded = await seedVaultOnServer(
          repo: repo,
          vault: created,
          service: service,
          clock: clock,
          count: 1,
          baseTime: t0,
        );

        // Remote adds item-2 and modifies item-1 while desktop is closed
        final t1 = t0.add(const Duration(minutes: 5));
        final remoteItem1 = HlcMergeEngine.stampItemChanges(
          previous: seeded.single,
          next: seeded.single.copyWith(title: 'Site 1 Remote', updatedAt: t1),
          hlc: clock.now(wallClock: t1),
        );
        final remoteItem2 = HlcMergeEngine.stampItemChanges(
          next: VaultItem(
            id: 'item-2',
            vaultId: vaultId,
            category: ItemCategory.login,
            title: 'Site 2 Remote',
            fields: const [],
            createdAt: t1,
            updatedAt: t1,
          ),
          hlc: clock.now(wallClock: t1),
        );
        await service.syncVaultIncremental(
          localData: created.data.copyWith(
            items: [remoteItem1, remoteItem2],
            updatedAt: t1,
          ),
          header: created.header,
          dek: created.dek,
          config: davCfg,
        );
        VaultCrypto.zeroize(created.dek);
        repo.closeAllStores();

        final container = ProviderContainer(
          overrides: [
            settingsProvider.overrideWith(() => _TestSettingsNotifier()),
            vaultSessionProvider.overrideWith(
              () => VaultSessionNotifier(repository: repo, webDav: service),
            ),
          ],
        );
        addTearDown(container.dispose);
        final notifier = container.read(vaultSessionProvider.notifier);
        for (var i = 0; i < 40; i++) {
          if (container.read(vaultSessionProvider).vaults.isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        final summary = container.read(vaultSessionProvider).vaults.single;

        // 1. Mid-flight lockAll() aborts startup pull cleanly AND allows retry on next unlock
        final getStarted = Completer<void>();
        final releaseGet = Completer<void>();
        server.onBeforeNextManifestGet = () async {
          if (!getStarted.isCompleted) getStarted.complete();
          await releaseGet.future;
        };
        expect(await notifier.unlockWithPassword(summary, pwd), isTrue);
        await getStarted.future.timeout(const Duration(seconds: 2));
        await notifier.lockAll();
        releaseGet.complete();
        await Future<void>.delayed(const Duration(milliseconds: 80));

        // 2. Next unlock retries startup pull; concurrently permanently delete item-1 while in flight!
        final retryGetStarted = Completer<void>();
        final releaseRetryGet = Completer<void>();
        server.onBeforeNextManifestGet = () async {
          if (!retryGetStarted.isCompleted) retryGetStarted.complete();
          await releaseRetryGet.future;
        };
        expect(await notifier.unlockWithPassword(summary, pwd), isTrue);
        await retryGetStarted.future.timeout(const Duration(seconds: 2));
        final localItem1 =
            container.read(vaultSessionProvider).allUnlockedItems.firstWhere(
                  (e) => e.id == 'item-1',
                );
        await notifier.deletePermanently(localItem1);
        releaseRetryGet.complete();
        for (var i = 0; i < 60; i++) {
          if (container
              .read(vaultSessionProvider)
              .allUnlockedItems
              .any((e) => e.id == 'item-2')) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        final afterPullItems =
            container.read(vaultSessionProvider).allUnlockedItems;
        // item-2 pulled from cloud, item-1 NOT resurrected after permanent delete!
        expect(afterPullItems.any((e) => e.id == 'item-2'), isTrue);
        expect(afterPullItems.any((e) => e.id == 'item-1'), isFalse);
        expect(repo.readWebDavSyncValidator(vaultId)?.etag, isNotNull);

        // 3. Full sync PUT omitting ETag/Last-Modified must clear stale cached validator
        server.sendHeadersOnPut = false;
        await notifier.saveItem(
          VaultItem(
            id: 'item-local-3',
            vaultId: vaultId,
            category: ItemCategory.login,
            title: 'Local Upload Item',
            fields: const [],
            createdAt: t1,
            updatedAt: t1,
          ),
        );
        final unlockedNow =
            container.read(vaultSessionProvider).unlockedVaults[vaultId]!;
        await notifier.syncVaultWithWebDav(unlockedNow);
        expect(repo.readWebDavSyncValidator(vaultId), isNull);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });
  });

  group('Pre-v2.5.0 legacy item hash backward compatibility', () {
    const davCfg = WebDavConfig(
      serverUrl: 'https://dav.example.com/dav',
      username: 'u',
      password: 'p',
      remoteFolder: 'VaultPass',
    );

    Future<String> encryptRawVpi(
      VaultItem item, {
      required Uint8List dek,
      required Map<String, dynamic> serializedItem,
    }) async {
      final plainBytes = Uint8List.fromList(
        utf8.encode(jsonEncode({'v': 2, 'item': serializedItem})),
      );
      final blob = await VaultCrypto.encryptAesGcm(
        plainBytes,
        dek,
        aad: Uint8List.fromList(
          utf8.encode('vpi:2|${item.vaultId}|${item.id}|${item.itemHlc}'),
        ),
      );
      return jsonEncode({
        'magic': 'VAULTPASS_VPI',
        'v': 2,
        'vaultId': item.vaultId,
        'itemId': item.id,
        'itemHlc': item.itemHlc,
        'blob': blob.toJson(),
      });
    }

    Future<Map<String, dynamic>> decryptRawVpiItem(
      List<int> rawBytes, {
      required String vaultId,
      required String itemId,
      required Uint8List dek,
    }) async {
      final env = jsonDecode(utf8.decode(rawBytes)) as Map<String, dynamic>;
      final itemHlc = env['itemHlc'] as String;
      final blob = EncryptedBlob.fromJson(env['blob'] as Map<String, dynamic>);
      final plain = await VaultCrypto.decryptAesGcm(
        blob,
        dek,
        aad: Uint8List.fromList(
          utf8.encode('vpi:2|$vaultId|$itemId|$itemHlc'),
        ),
      );
      final payload = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      return payload['item'] as Map<String, dynamic>;
    }

    VaultItem buildUnsortedLegacyItem({
      required String vaultId,
      required String id,
      required String hlc,
      required DateTime time,
      String title = 'Legacy Site',
      String password = 'LegacyPassword#1',
    }) {
      return VaultItem(
        id: id,
        vaultId: vaultId,
        category: ItemCategory.login,
        title: title,
        fields: [
          ItemField(
            id: 'password',
            label: '密码',
            value: password,
            type: FieldType.password,
            isSensitive: true,
          ),
        ],
        createdAt: time,
        updatedAt: time,
        itemHlc: hlc,
        // Unsorted insertion order matching pre-v2.5.0 stampItemChanges output.
        fieldHlcs: <String, String>{
          HlcMergeEngine.kTitle: hlc,
          HlcMergeEngine.kSubtitle: hlc,
          HlcMergeEngine.kCategory: hlc,
          HlcMergeEngine.fieldKey('password'): hlc,
        },
      );
    }

    test('hash helpers distinguish legacy unsorted vs canonical sorted fieldHlcs',
        () async {
      final t0 = DateTime.utc(2026, 12, 7, 6, 0);
      final hlc = HlcTimestamp.fromLegacyDateTime(t0, nodeId: 'dev_legacy')
          .toString();
      final legacyItem = buildUnsortedLegacyItem(
        vaultId: 'v-hash',
        id: 'item-legacy',
        hlc: hlc,
        time: t0,
      );

      final canonicalHash = await HlcMergeEngine.computeItemHash(legacyItem);
      final legacyHash = await HlcMergeEngine.computeLegacyItemHash(legacyItem);

      expect(canonicalHash, isNot(equals(legacyHash)));
      expect(await HlcMergeEngine.matchesItemHash(legacyItem, canonicalHash),
          isTrue);
      expect(
          await HlcMergeEngine.matchesItemHash(legacyItem, legacyHash), isTrue);
      expect(
          await HlcMergeEngine.matchesItemHash(
            legacyItem,
            legacyHash,
            allowLegacyHash: false,
          ),
          isFalse);
      expect(
          await HlcMergeEngine.matchesItemHash(legacyItem, '0' * 64), isFalse);

      final stamped = HlcMergeEngine.stampItemChanges(
        next: legacyItem.copyWith(itemHlc: '', fieldHlcs: const {}),
        hlc: HlcTimestamp.parse(hlc),
      );
      final stampedKeys = stamped.fieldHlcs.keys.toList();
      expect(stampedKeys, equals(List<String>.from(stampedKeys)..sort()));
      expect(
        await HlcMergeEngine.computeItemHash(stamped),
        equals(await HlcMergeEngine.computeLegacyItemHash(stamped)),
      );
    });

    test(
        'pull, sync (with canonical upgrade), and restore succeed on pre-v2.5.0 manifest',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('vp_legacy_hash_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDir,
      );
      final server = _MemDavServer();
      final service = WebDavSyncService(client: server.buildClient());
      const pwd = 'LegacySyncMaster#2026';

      try {
        final vault = await repo.createVault(
          name: 'Legacy Vault',
          masterPassword: pwd,
        );
        final vaultId = vault.summary.id;
        final t0 = DateTime.utc(2026, 12, 7, 6, 0);
        final hlc = HlcTimestamp.fromLegacyDateTime(t0, nodeId: 'dev_old')
            .toString();
        final legacyItem = buildUnsortedLegacyItem(
          vaultId: vaultId,
          id: 'item-1',
          hlc: hlc,
          time: t0,
        );
        final legacyHash = await HlcMergeEngine.computeLegacyItemHash(legacyItem);
        final canonicalHash = await HlcMergeEngine.computeItemHash(legacyItem);
        expect(legacyHash, isNot(equals(canonicalHash)));

        final vpiPath = '/dav/VaultPass/${vaultId}_v2/items/item-1.vpi';
        final manifestPath = '/dav/VaultPass/${vaultId}_v2/manifest.json';
        server.collections.addAll({
          '/dav/VaultPass/${vaultId}_v2',
          '/dav/VaultPass/${vaultId}_v2/items',
        });
        server.files[vpiPath] = utf8.encode(
          await encryptRawVpi(
            legacyItem,
            dek: vault.dek,
            serializedItem: legacyItem.toJson(),
          ),
        );
        final manifest = RemoteSyncManifest(
          vaultId: vaultId,
          header: vault.header,
          updatedAt: t0,
          items: {
            'item-1': RemoteManifestItemEntry(
              hlc: hlc,
              hash: legacyHash,
              deleted: false,
            ),
          },
        );
        server.files[manifestPath] = utf8.encode(jsonEncode(manifest.toJson()));
        server.etags[manifestPath] = server.nextEtag();

        // 1. pullVaultIncremental downloads and merges legacy item without hash error.
        final pullRes = await service.pullVaultIncremental(
          localData: VaultData(vaultId: vaultId, items: const [], updatedAt: t0),
          dek: vault.dek,
          config: davCfg,
        );
        expect(pullRes.downloadedItems, 1);
        expect(pullRes.mergedData.items.single.id, 'item-1');

        // 2. pullVaultIncremental skips downloading when local already matches legacy hash.
        server.log.clear();
        final pullSkipRes = await service.pullVaultIncremental(
          localData: VaultData(
            vaultId: vaultId,
            items: [legacyItem],
            updatedAt: t0,
          ),
          dek: vault.dek,
          config: davCfg,
        );
        expect(pullSkipRes.downloadedItems, 0);
        expect(
          server.log.where((e) => e.$1 == 'GET' && e.$2.endsWith('.vpi')),
          isEmpty,
        );

        // 3. downloadRemoteVaultBundle restores pre-v2.5.0 backup cleanly.
        final restored = await service.downloadRemoteVaultBundle(
          config: davCfg,
          vaultId: vaultId,
          masterPassword: pwd,
          useIsolate: false,
        );
        expect(restored.data.items.single.id, 'item-1');
        expect(restored.data.items.single.title, 'Legacy Site');

        // 4. syncVaultIncremental succeeds and upgrades manifest to canonical hash + blobName
        //    with sorted fieldHlcs inside the uploaded .vpi.
        final syncRes = await service.syncVaultIncremental(
          localData: VaultData(
            vaultId: vaultId,
            items: [legacyItem],
            updatedAt: t0,
          ),
          header: vault.header,
          dek: vault.dek,
          config: davCfg,
        );
        expect(syncRes.uploadedItems, 1);
        final upgradedManifest = RemoteSyncManifest.fromJson(
          jsonDecode(utf8.decode(server.files[manifestPath]!))
              as Map<String, dynamic>,
        );
        final upgradedEntry = upgradedManifest.items['item-1']!;
        expect(upgradedEntry.hash, equals(canonicalHash));
        expect(upgradedEntry.blobName, isNotNull);
        expect(server.files.containsKey(vpiPath), isFalse);
        final upgradedBlobBytes =
            server.files['/dav/VaultPass/${vaultId}_v2/items/${upgradedEntry.blobName}']!;
        final upgradedItemJson = await decryptRawVpiItem(
          upgradedBlobBytes,
          vaultId: vaultId,
          itemId: 'item-1',
          dek: vault.dek,
        );
        final uploadedHlcKeys =
            (upgradedItemJson['fieldHlcs'] as Map<String, dynamic>)
                .keys
                .toList();
        expect(
          uploadedHlcKeys,
          equals(List<String>.from(uploadedHlcKeys)..sort()),
        );

        // 5. Subsequent syncVaultIncremental is a complete no-op (0 downloads, 0 uploads).
        server.log.clear();
        final syncRes2 = await service.syncVaultIncremental(
          localData: syncRes.mergedData,
          header: vault.header,
          dek: vault.dek,
          config: davCfg,
        );
        expect(syncRes2.downloadedItems, 0);
        expect(syncRes2.uploadedItems, 0);
        expect(
          server.log.where((e) => e.$1 == 'GET' && e.$2.endsWith('.vpi')),
          isEmpty,
        );
        expect(
          server.log.where((e) => e.$1 == 'PUT' && e.$2.endsWith('.vpi')),
          isEmpty,
        );

        VaultCrypto.zeroize(vault.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });

    test(
        'pull, sync, and restore still reject blob matching neither canonical nor legacy hash',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('vp_bad_hash_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDir,
      );
      final server = _MemDavServer();
      final service = WebDavSyncService(client: server.buildClient());
      const pwd = 'BadHashMaster#2026';

      try {
        final vault = await repo.createVault(
          name: 'Bad Hash Vault',
          masterPassword: pwd,
        );
        final vaultId = vault.summary.id;
        final t0 = DateTime.utc(2026, 12, 7, 6, 0);
        final hlc = HlcTimestamp.fromLegacyDateTime(t0, nodeId: 'dev_old')
            .toString();
        final legacyItem = buildUnsortedLegacyItem(
          vaultId: vaultId,
          id: 'item-1',
          hlc: hlc,
          time: t0,
        );
        final swappedItem = legacyItem.copyWith(title: 'Overwritten Title');

        server.collections.addAll({
          '/dav/VaultPass/${vaultId}_v2',
          '/dav/VaultPass/${vaultId}_v2/items',
        });
        server.files['/dav/VaultPass/${vaultId}_v2/items/item-1.vpi'] =
            utf8.encode(
          await encryptRawVpi(
            swappedItem,
            dek: vault.dek,
            serializedItem: swappedItem.toJson(),
          ),
        );
        final manifest = RemoteSyncManifest(
          vaultId: vaultId,
          header: vault.header,
          updatedAt: t0,
          items: {
            'item-1': RemoteManifestItemEntry(
              hlc: hlc,
              hash: 'f' * 64,
              deleted: false,
            ),
          },
        );
        final manifestPath = '/dav/VaultPass/${vaultId}_v2/manifest.json';
        server.files[manifestPath] = utf8.encode(jsonEncode(manifest.toJson()));
        server.etags[manifestPath] = server.nextEtag();

        await expectLater(
          () => service.pullVaultIncremental(
            localData: VaultData(
              vaultId: vaultId,
              items: const [],
              updatedAt: t0,
            ),
            dek: vault.dek,
            config: davCfg,
          ),
          throwsA(
            isA<WebDavSyncException>().having(
              (e) => e.message,
              'message',
              contains('哈希校验失败'),
            ),
          ),
        );

        await expectLater(
          () => service.syncVaultIncremental(
            localData: VaultData(
              vaultId: vaultId,
              items: const [],
              updatedAt: t0,
            ),
            header: vault.header,
            dek: vault.dek,
            config: davCfg,
          ),
          throwsA(
            isA<WebDavSyncException>().having(
              (e) => e.message,
              'message',
              contains('哈希校验失败'),
            ),
          ),
        );

        await expectLater(
          () => service.downloadRemoteVaultBundle(
            config: davCfg,
            vaultId: vaultId,
            masterPassword: pwd,
            useIsolate: false,
          ),
          throwsA(
            isA<WebDavSyncException>().having(
              (e) => e.message,
              'message',
              contains('哈希校验失败'),
            ),
          ),
        );

        VaultCrypto.zeroize(vault.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });

    test(
        'rejects legacy hash when blobName is present and rejects spoofed entry.hlc',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('vp_strict_hash_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmpDir,
      );
      final server = _MemDavServer();
      final service = WebDavSyncService(client: server.buildClient());
      const pwd = 'StrictHashMaster#2026';

      try {
        final vault = await repo.createVault(
          name: 'Strict Hash Vault',
          masterPassword: pwd,
        );
        final vaultId = vault.summary.id;
        final t0 = DateTime.utc(2026, 12, 7, 6, 0);
        final hlc = HlcTimestamp.fromLegacyDateTime(t0, nodeId: 'dev_old')
            .toString();
        final spoofedHlc = HlcTimestamp.fromLegacyDateTime(
          t0.add(const Duration(minutes: 5)),
          nodeId: 'dev_attacker',
        ).toString();
        final legacyItem = buildUnsortedLegacyItem(
          vaultId: vaultId,
          id: 'item-1',
          hlc: hlc,
          time: t0,
        );
        final legacyHash = await HlcMergeEngine.computeLegacyItemHash(legacyItem);
        final canonicalHash = await HlcMergeEngine.computeItemHash(legacyItem);
        final rawVpi = await encryptRawVpi(
          legacyItem,
          dek: vault.dek,
          serializedItem: legacyItem.toJson(),
        );
        final manifestPath = '/dav/VaultPass/${vaultId}_v2/manifest.json';
        server.collections.addAll({
          '/dav/VaultPass/${vaultId}_v2',
          '/dav/VaultPass/${vaultId}_v2/items',
        });

        Future<void> expectAllThreeReject() async {
          await expectLater(
            () => service.pullVaultIncremental(
              localData: VaultData(
                vaultId: vaultId,
                items: const [],
                updatedAt: t0,
              ),
              dek: vault.dek,
              config: davCfg,
            ),
            throwsA(
              isA<WebDavSyncException>().having(
                (e) => e.message,
                'message',
                contains('哈希校验失败'),
              ),
            ),
          );
          await expectLater(
            () => service.syncVaultIncremental(
              localData: VaultData(
                vaultId: vaultId,
                items: const [],
                updatedAt: t0,
              ),
              header: vault.header,
              dek: vault.dek,
              config: davCfg,
            ),
            throwsA(
              isA<WebDavSyncException>().having(
                (e) => e.message,
                'message',
                contains('哈希校验失败'),
              ),
            ),
          );
          await expectLater(
            () => service.downloadRemoteVaultBundle(
              config: davCfg,
              vaultId: vaultId,
              masterPassword: pwd,
              useIsolate: false,
            ),
            throwsA(
              isA<WebDavSyncException>().having(
                (e) => e.message,
                'message',
                contains('哈希校验失败'),
              ),
            ),
          );
        }

        // Case A: content-addressed blobName != null must reject legacy unsorted hash.
        server.files['/dav/VaultPass/${vaultId}_v2/items/item-1_legacy.vpi'] =
            utf8.encode(rawVpi);
        server.files[manifestPath] = utf8.encode(
          jsonEncode(
            RemoteSyncManifest(
              vaultId: vaultId,
              header: vault.header,
              updatedAt: t0,
              items: {
                'item-1': RemoteManifestItemEntry(
                  hlc: hlc,
                  hash: legacyHash,
                  deleted: false,
                  blobName: 'item-1_legacy.vpi',
                ),
              },
            ).toJson(),
          ),
        );
        server.etags[manifestPath] = server.nextEtag();
        await expectAllThreeReject();

        // Also ensure pre-download diff does not skip downloading when blobName != null
        // and remote carries legacyHash matching localItem.
        server.log.clear();
        await expectLater(
          () => service.pullVaultIncremental(
            localData: VaultData(
              vaultId: vaultId,
              items: [legacyItem],
              updatedAt: t0,
            ),
            dek: vault.dek,
            config: davCfg,
          ),
          throwsA(
            isA<WebDavSyncException>().having(
              (e) => e.message,
              'message',
              contains('哈希校验失败'),
            ),
          ),
        );
        expect(
          server.log.where((e) => e.$1 == 'GET' && e.$2.endsWith('.vpi')),
          hasLength(1),
        );

        // Case B: valid hash with spoofed entry.hlc (legacy blobName == null).
        server.files['/dav/VaultPass/${vaultId}_v2/items/item-1.vpi'] =
            utf8.encode(rawVpi);
        server.files[manifestPath] = utf8.encode(
          jsonEncode(
            RemoteSyncManifest(
              vaultId: vaultId,
              header: vault.header,
              updatedAt: t0,
              items: {
                'item-1': RemoteManifestItemEntry(
                  hlc: spoofedHlc,
                  hash: legacyHash,
                  deleted: false,
                ),
              },
            ).toJson(),
          ),
        );
        server.etags[manifestPath] = server.nextEtag();
        await expectAllThreeReject();

        // Case C: valid canonical hash with spoofed entry.hlc (blobName != null).
        server.files['/dav/VaultPass/${vaultId}_v2/items/item-1_canon.vpi'] =
            utf8.encode(rawVpi);
        server.files[manifestPath] = utf8.encode(
          jsonEncode(
            RemoteSyncManifest(
              vaultId: vaultId,
              header: vault.header,
              updatedAt: t0,
              items: {
                'item-1': RemoteManifestItemEntry(
                  hlc: spoofedHlc,
                  hash: canonicalHash,
                  deleted: false,
                  blobName: 'item-1_canon.vpi',
                ),
              },
            ).toJson(),
          ),
        );
        server.etags[manifestPath] = server.nextEtag();
        await expectAllThreeReject();

        VaultCrypto.zeroize(vault.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      }
    });
  });
}
