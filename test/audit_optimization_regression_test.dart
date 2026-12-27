import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/import_export/backup_service.dart';
import 'package:vaultpass/core/ipc/browser_ipc_protocol.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/attachment_store.dart';
import 'package:vaultpass/core/storage/sqlcipher_vault_store.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/sync/hlc.dart';
import 'package:vaultpass/core/sync/hlc_merge.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';
import 'package:vaultpass/core/utils/chinese_sort.dart';
import 'package:vaultpass/core/utils/text_encoding_repair.dart';

class _InMemoryKeyStore extends BiometricKeyStore {
  @override
  Future<void> deleteDek(String vaultId) async {}

  @override
  Future<void> deletePinEnvelope(String vaultId) async {}

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}

  @override
  Future<List<PairedBrowserClient>> listPairedBrowsers() async => const [];

  @override
  Future<void> savePairedBrowsers(List<PairedBrowserClient> clients) async {}
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('vp_audit_reg_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  VaultRepository makeRepo() => VaultRepository(
        keyStore: _InMemoryKeyStore(),
        rootDirProvider: () async => tempDir,
      );

  group('SEC-01 WebDavConfig.validate', () {
    test('rejects lookalike private IP domains, userInfo, query/fragment', () {
      for (final badUrl in [
        'http://10.0.attacker.com/dav',
        'http://192.168.evil.org/dav',
        'http://127.1.evil.net/dav',
        'https://user:pass@example.com/dav',
        'https://example.com/dav?token=1',
        'https://example.com/dav#frag',
      ]) {
        expect(
          () => WebDavConfig(
            serverUrl: badUrl,
            username: 'u',
            password: 'p',
            remoteFolder: '/VaultPass',
          ).validate(),
          throwsA(isA<WebDavSyncException>()),
          reason: 'Should reject $badUrl',
        );
      }

      expect(
        () => const WebDavConfig(
          serverUrl: 'https://example.com',
          username: 'u',
          password: 'p',
          remoteFolder: '/VaultPass?bad=1',
        ).validate(),
        throwsA(isA<WebDavSyncException>()),
      );
      expect(
        () => const WebDavConfig(
          serverUrl: 'https://example.com',
          username: 'u',
          password: 'p',
          remoteFolder: '/VaultPass#bad',
        ).validate(),
        throwsA(isA<WebDavSyncException>()),
      );
    });

    test('allows RFC1918 IPv4, IPv6 loopback, localhost, and .local', () {
      for (final okUrl in [
        'http://10.0.0.5:8080',
        'http://192.168.1.10/webdav',
        'http://172.16.5.4/webdav',
        'http://127.0.0.1:5005',
        'http://[::1]:5005',
        'http://localhost:5005',
        'http://nas.local/webdav',
      ]) {
        expect(
          () => WebDavConfig(
            serverUrl: okUrl,
            username: 'u',
            password: 'p',
            remoteFolder: '/VaultPass',
          ).validate(),
          returnsNormally,
          reason: 'Should allow $okUrl',
        );
      }
    });
  });

  group('SEC-02 BrowserIpcServer.domainsMatch', () {
    test('isolates cloud tenant suffixes and allows normal subdomains', () {
      expect(
        BrowserIpcServer.domainsMatch(
          'alice.s3.amazonaws.com',
          'bob.s3.amazonaws.com',
        ),
        isFalse,
      );
      expect(
        BrowserIpcServer.domainsMatch('a.web.app', 'b.web.app'),
        isFalse,
      );
      expect(
        BrowserIpcServer.domainsMatch('app.web.app', 'app.web.app'),
        isTrue,
      );
      expect(
        BrowserIpcServer.domainsMatch('sub.example.com', 'example.com'),
        isTrue,
      );
      expect(
        BrowserIpcServer.domainsMatch('sub.example.com', 'login.example.com'),
        isTrue,
      );
    });
  });

  group('SEC-03 VaultRepository fail-closed after closeAllStores', () {
    test('saveItem throws instead of reopening closed store', () async {
      final repo = makeRepo();
      final unlocked = await repo.createVault(
        name: 'FailClosed',
        masterPassword: 'MasterPassword!123',
      );
      final now = DateTime.now().toUtc();
      final item = VaultItem(
        id: 'fc-1',
        vaultId: unlocked.summary.id,
        category: ItemCategory.login,
        title: 'Example',
        fields: const [],
        createdAt: now,
        updatedAt: now,
      );

      repo.closeAllStores();

      await expectLater(
        () => repo.saveItem(unlocked, item),
        throwsA(isA<VaultDecryptionException>()),
      );
    });
  });

  group('SEC-04 & OPT-01 VPX backup completeness and streaming round-trip', () {
    test('rejects .vpx stripped of active item attachment', () async {
      final repo = makeRepo();
      final unlocked = await repo.createVault(
        name: 'CompleteBackup',
        masterPassword: 'MasterPassword!123',
      );
      final srcFile = File('${tempDir.path}/secret.txt')
        ..writeAsStringSync('attachment payload');
      final att = await repo.attachmentStore.encryptFile(
        vaultId: unlocked.summary.id,
        itemId: 'item-att',
        sourceFile: srcFile,
        dek: unlocked.dek,
      );
      final now = DateTime.now().toUtc();
      final item = VaultItem(
        id: 'item-att',
        vaultId: unlocked.summary.id,
        category: ItemCategory.secureNote,
        title: 'With Attachment',
        fields: const [],
        attachments: [att],
        createdAt: now,
        updatedAt: now,
      );
      final data = unlocked.data.copyWith(items: [item], updatedAt: now);
      final envelope = await VaultCrypto.encryptVaultContainer(
        data: data,
        header: unlocked.header,
        dek: unlocked.dek,
        attachments: const {}, // Stripped!
      );

      await expectLater(
        () => repo.importEncryptedBackup(
          envelopeJson: envelope,
          masterPassword: 'MasterPassword!123',
          preserveVaultId: false,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
      repo.closeAllStores();
    });

    test('encryptVaultContainerToFile + importEncryptedBackupFromFile round-trip',
        () async {
      final repo = makeRepo();
      final unlocked = await repo.createVault(
        name: 'StreamVault',
        masterPassword: 'MasterPassword!123',
      );
      final srcFile = File('${tempDir.path}/doc.bin')
        ..writeAsBytesSync(Uint8List.fromList(List.generate(4096, (i) => i & 255)));
      final att = await repo.attachmentStore.encryptFile(
        vaultId: unlocked.summary.id,
        itemId: 'item-stream',
        sourceFile: srcFile,
        dek: unlocked.dek,
      );
      final attFile = await repo.attachmentStore.attachmentFile(
        unlocked.summary.id,
        att.id,
      );
      final now = DateTime.now().toUtc();
      final item = VaultItem(
        id: 'item-stream',
        vaultId: unlocked.summary.id,
        category: ItemCategory.login,
        title: 'Streamed Item',
        fields: const [
          ItemField(
            id: 'password',
            label: '密码',
            value: 'S3cr3t!Pass',
            type: FieldType.password,
            isSensitive: true,
          ),
        ],
        attachments: [att],
        createdAt: now,
        updatedAt: now,
      );
      final data = unlocked.data.copyWith(items: [item], updatedAt: now);
      final vpxFile = File('${tempDir.path}/stream_backup.vpx');

      await VaultCrypto.encryptVaultContainerToFile(
        targetFile: vpxFile,
        data: data,
        header: unlocked.header,
        dek: unlocked.dek,
        attachmentFiles: {att.id: attFile},
      );

      final restored = await repo.importEncryptedBackupFromFile(
        backupFile: vpxFile,
        masterPassword: 'MasterPassword!123',
        preserveVaultId: false,
      );
      expect(restored.data.items.length, 1);
      final restoredItem = restored.data.items.first;
      expect(restoredItem.title, 'Streamed Item');
      expect(restoredItem.primaryPassword, 'S3cr3t!Pass');
      expect(restoredItem.attachments.length, 1);
      final restoredBytes = await repo.attachmentStore.decryptToBytes(
        vaultId: restored.summary.id,
        itemId: restoredItem.id,
        attachment: restoredItem.attachments.first,
        dek: restored.dek,
      );
      expect(restoredBytes, await srcFile.readAsBytes());
      repo.closeAllStores();
    });
  });

  group('SEC-07 BrowserIpcServer PAIR_BUSY', () {
    test('rejects concurrent unauthenticated pairing hijacks', () async {
      final sent = <int, List<Map<String, dynamic>>>{};
      final server = BrowserIpcServer(
        sendRaw: (cid, payload) async {
          sent.putIfAbsent(cid, () => []).add(jsonDecode(payload) as Map<String, dynamic>);
        },
        loadPairedClients: () async => const [],
        savePairedClients: (_) async {},
        isVaultUnlocked: () => true,
        getActiveItems: () => const [],
        onPendingPairingChanged: (_) {},
        onPairedClientsChanged: (_) {},
        onSaveCredentialRequested: ({
          required String url,
          required String title,
          required String username,
          required String password,
        }) {},
      );
      await server.init();

      final x = X25519();
      final pub1 = base64Encode((await (await x.newKeyPair()).extractPublicKey()).bytes);
      final pub2 = base64Encode((await (await x.newKeyPair()).extractPublicKey()).bytes);

      await server.handleIncomingMessage(
        1,
        jsonEncode({
          'type': 'hello',
          'clientId': 'client-1',
          'clientName': 'Chrome 1',
          'origin': 'chrome-extension://aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'clientPubKey': pub1,
        }),
      );
      await server.handleIncomingMessage(
        2,
        jsonEncode({
          'type': 'hello',
          'clientId': 'client-2',
          'clientName': 'Chrome 2',
          'origin': 'chrome-extension://bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          'clientPubKey': pub2,
        }),
      );

      expect(sent[1]!.last['type'], 'pair_required');
      expect(sent[2]!.last['type'], 'error');
      expect(sent[2]!.last['code'], 'PAIR_BUSY');
    });
  });

  group('BUG-01, BUG-02 & HIGH-03 HLC merge and monotonicity', () {
    test('concurrent field and attachment additions merge commutatively', () async {
      final t0 = DateTime.utc(2026, 1, 1, 0, 0, 0);
      final h0 = HlcTimestamp.parse('0001767225600000-0001-nodeA');
      final hA = HlcTimestamp.parse('0001767225601000-0001-nodeA');
      final hB = HlcTimestamp.parse('0001767225601000-0001-nodeB');

      final base = HlcMergeEngine.stampItemChanges(
        next: VaultItem(
          id: 'item-comm',
          vaultId: 'v1',
          category: ItemCategory.login,
          title: 'Commutative',
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名',
              value: 'u',
              type: FieldType.text,
            ),
          ],
          createdAt: t0,
          updatedAt: t0,
        ),
        hlc: h0,
      );

      final attA = VaultAttachment(
        id: 'att-a',
        fileName: 'a.txt',
        mimeType: 'text/plain',
        sizeBytes: 10,
        chunkCount: 1,
        sha256Hex: 'a' * 64,
        createdAt: t0,
      );
      final attB = VaultAttachment(
        id: 'att-b',
        fileName: 'b.txt',
        mimeType: 'text/plain',
        sizeBytes: 10,
        chunkCount: 1,
        sha256Hex: 'b' * 64,
        createdAt: t0,
      );

      final branchA = HlcMergeEngine.stampItemChanges(
        previous: base,
        next: base.copyWith(
          fields: [
            ...base.fields,
            const ItemField(
              id: 'fA',
              label: 'A',
              value: 'valA',
              type: FieldType.text,
              isCustom: true,
            ),
          ],
          attachments: [attA],
          updatedAt: t0.add(const Duration(seconds: 1)),
        ),
        hlc: hA,
      );
      final branchB = HlcMergeEngine.stampItemChanges(
        previous: base,
        next: base.copyWith(
          fields: [
            ...base.fields,
            const ItemField(
              id: 'fB',
              label: 'B',
              value: 'valB',
              type: FieldType.text,
              isCustom: true,
            ),
          ],
          attachments: [attB],
          updatedAt: t0.add(const Duration(seconds: 1)),
        ),
        hlc: hB,
      );

      final ab = HlcMergeEngine.mergeItem(branchA, branchB).merged;
      final ba = HlcMergeEngine.mergeItem(branchB, branchA).merged;

      expect(
        await HlcMergeEngine.computeItemHash(ab),
        await HlcMergeEngine.computeItemHash(ba),
      );
      expect(ab.attachments.map((e) => e.id).toSet(), {'att-a', 'att-b'});
    });

    test('stampItemChanges enforces monotonicity and validates far-future drift',
        () {
      final t0 = DateTime.utc(2026, 1, 1);
      final prevHlc = HlcTimestamp.parse('0001767225605000-0005-nodeA');
      final staleHlc = HlcTimestamp.parse('0001767225600000-0001-nodeB');

      final prev = VaultItem(
        id: 'mono-1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'Old',
        fields: const [],
        itemHlc: prevHlc.toString(),
        fieldHlcs: const {HlcMergeEngine.kTitle: '0001767225605000-0005-nodeA'},
        createdAt: t0,
        updatedAt: t0,
      );
      final next = HlcMergeEngine.stampItemChanges(
        previous: prev,
        next: prev.copyWith(title: 'New'),
        hlc: staleHlc,
      );
      expect(
        HlcTimestamp.parse(next.itemHlc).compareTo(prevHlc),
        greaterThan(0),
      );
      expect(
        HlcTimestamp.parse(next.fieldHlcs[HlcMergeEngine.kTitle]!)
            .compareTo(prevHlc),
        greaterThan(0),
      );

      final farFuture = HlcTimestamp.fromLegacyDateTime(DateTime.utc(2099, 1, 1));
      expect(
        () => HlcClock.validateNotFutureDrifted(farFuture),
        throwsA(isA<HlcClockDriftException>()),
      );
    });
  });

  group('BUG-03 SQLCipher two-phase header AAD recovery', () {
    test('verifyHeaderAadHash self-heals via prev_header_aad_sha256', () {
      final dbPath = '${tempDir.path}/aad_test.db';
      final dek = Uint8List.fromList(List.generate(32, (i) => i + 1));
      final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
      try {
        store.beginHeaderAadTransition('hash-old');
        store.commitHeaderAadTransition();
        // Simulate crash between beginHeaderAadTransition and .vph write.
        store.beginHeaderAadTransition('hash-new');
        expect(
          () => store.verifyHeaderAadHash('hash-old'),
          returnsNormally,
        );
        expect(store.getMeta('header_aad_sha256'), 'hash-old');
        expect(store.getMeta('prev_header_aad_sha256'), isNull);
      } finally {
        store.close();
      }
    });
  });

  group('BUG-06 Mojibake repair preserves European names', () {
    test('preserves valid accented Latin + punctuation while repairing mojibake',
        () {
      expect(repairMojibakeText("É’s Vault"), "É’s Vault");
      expect(repairMojibakeText("Ö–Privat"), "Ö–Privat");
      expect(repairMojibakeText("Ä…"), "Ä…");
      expect(repairMojibakeText("ß—Work"), "ß—Work");

      expect(repairMojibakeText("ä¸»"), "主");
      expect(repairMojibakeText("ä¸»ä¿\u009dé™©åº“"), "主保险库");
      expect(repairMojibakeText("Ã¤Â¸Â»"), "主");
    });
  });

  group('HIGH-04 & MED-03 Import/Export', () {
    test('imports compound Chinese CSV headers', () {
      const csv = '站点名称,登录邮箱,登录密码,登录网址\n'
          '测试站点,user@example.com,P@ss!1,https://example.com\n';
      final res = VaultImportExportService.importAuto(
        csv,
        vaultId: 'v1',
        fileExtension: 'csv',
      );
      expect(res.items.length, 1);
      expect(res.items.first.title, '测试站点');
      expect(res.items.first.primaryEmail, 'user@example.com');
      expect(res.items.first.primaryPassword, 'P@ss!1');
      expect(res.items.first.primaryUrl, 'https://example.com');
    });

    test('imports Bitwarden type 5 sshKey into passkey category', () {
      final bwJson = jsonEncode({
        'items': [
          {
            'type': 5,
            'name': 'Prod SSH Key',
            'sshKey': {
              'privateKey': '-----BEGIN OPENSSH PRIVATE KEY-----',
              'publicKey': 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA',
              'keyFingerprint': 'SHA256:abc123',
            },
          },
        ],
      });
      final res = VaultImportExportService.importAuto(
        bwJson,
        vaultId: 'v1',
        fileExtension: 'json',
      );
      expect(res.items.length, 1);
      expect(res.items.first.category, ItemCategory.passkey);
      expect(res.items.first.title, 'Prod SSH Key');
    });

    test('exportToCsv escapes formulas in metadata while keeping password verbatim',
        () {
      final now = DateTime.utc(2026, 1, 1);
      final item = VaultItem(
        id: 'csv-1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: '=cmd|calc',
        fields: const [
          ItemField(
            id: 'password',
            label: '密码',
            value: '=ExactPwd+1!',
            type: FieldType.password,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final csv = VaultImportExportService.exportToCsv([item]);
      expect(csv, contains("'=cmd|calc"));
      expect(csv, contains('=ExactPwd+1!'));
      expect(csv, isNot(contains("'=ExactPwd+1!")));
    });
  });

  group('MED-01 & MED-04 Search, sorting and attachment validation', () {
    test('searchItemIds matches both prefix and substring queries', () {
      final dbPath = '${tempDir.path}/search_test.db';
      final dek = Uint8List.fromList(List.generate(32, (i) => i + 9));
      final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
      try {
        final now = DateTime.now().toUtc();
        store.replaceAllItems(
          VaultData(
            vaultId: 'v1',
            items: [
              VaultItem(
                id: 's1',
                vaultId: 'v1',
                category: ItemCategory.login,
                title: '招商证券',
                fields: const [],
                createdAt: now,
                updatedAt: now,
              ),
              VaultItem(
                id: 's2',
                vaultId: 'v1',
                category: ItemCategory.login,
                title: '中国招商银行',
                fields: const [],
                createdAt: now,
                updatedAt: now,
              ),
            ],
            updatedAt: now,
          ),
        );
        expect(store.searchItemIds('招商'), containsAll(['s1', 's2']));
      } finally {
        store.close();
      }
    });

    test('ChineseSort places CJK Ext B before BMP punctuation symbols', () {
      expect(
        ChineseSort.compareStringsZh('𠮷', '★'),
        lessThan(0),
      );
    });

    test('VaultAttachment.fromJson rejects mismatched chunkCount', () {
      expect(
        () => VaultAttachment.fromJson({
          'id': 'a' * 16,
          'fileName': 'ok.bin',
          'mimeType': 'application/octet-stream',
          'sizeBytes': AttachmentStore.defaultChunkSize * 2,
          'chunkCount': 1, // Should be 2
          'sha256Hex': 'b' * 64,
          'createdAt': DateTime.utc(2026, 1, 1).toIso8601String(),
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
