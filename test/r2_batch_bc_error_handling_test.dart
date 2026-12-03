import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';
import 'package:vaultpass/core/import_export/backup_service.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/sync/hlc.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';
import 'package:vaultpass/state/app_providers.dart';

Map<String, dynamic> _validManifestJson() {
  final salt = base64Encode(Uint8List(16));
  final nonce = base64Encode(Uint8List(12));
  final mac = base64Encode(Uint8List(16));
  final nowStr = DateTime.utc(2026, 12, 3).toIso8601String();
  return {
    'protocolVersion': 2,
    'vaultId': 'v-1',
    'header': {
      'formatVersion': 2,
      'vaultId': 'v-1',
      'vaultName': 'SyncVault',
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
      'updatedAt': nowStr,
    },
    'updatedAt': nowStr,
    'items': <String, dynamic>{
      'item-1': {
        'hlc': '0001764720000000-0000-node1234',
        'hash': 'abc123',
        'deleted': false,
      },
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppDiagnostics.resetForTesting();
  });

  group('R2 Batch B & C explicit error handling', () {
    test('DEF-019: RemoteSyncManifest & sub-entries reject invalid fields', () {
      expect(
        () => RemoteSyncManifest.fromJson(
          _validManifestJson()..remove('protocolVersion'),
        ),
        throwsA(isA<WebDavSyncException>()),
      );
      expect(
        () => RemoteSyncManifest.fromJson(
          _validManifestJson()..['protocolVersion'] = 3,
        ),
        throwsA(isA<WebDavSyncException>()),
      );
      expect(
        () => RemoteSyncManifest.fromJson(
          _validManifestJson()..['updatedAt'] = 'bad-ts',
        ),
        throwsA(isA<WebDavSyncException>()),
      );
      expect(
        () => RemoteSyncManifest.fromJson(
          _validManifestJson()..['items'] = {'item-1': 'not-a-map'},
        ),
        throwsA(isA<WebDavSyncException>()),
      );
      expect(
        () => RemoteManifestItemEntry.fromJson({'hlc': '', 'hash': 'h'}),
        throwsA(isA<WebDavSyncException>()),
      );
      expect(
        () => RemoteManifestAttachmentEntry.fromJson({
          'itemId': 'i1',
          'sizeBytes': -1,
          'sha256': 'abc',
        }),
        throwsA(isA<WebDavSyncException>()),
      );
    });

    test('DEF-020: syncVault aborts without PUT when GET returns HTTP 200 empty body',
        () async {
      var putCalled = false;
      final client = MockClient((request) async {
        if (request.method == 'MKCOL') {
          return http.Response('', 201);
        }
        if (request.method == 'GET') {
          return http.Response('   ', 200);
        }
        if (request.method == 'PUT') {
          putCalled = true;
          return http.Response('', 201);
        }
        return http.Response('', 404);
      });

      final service = WebDavSyncService(client: client);
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-empty-200',
        vaultName: 'Empty200',
        masterPassword: 'StrongPassword#1',
        useIsolate: false,
        memoryKiB: 4096,
        iterations: 1,
      );
      try {
        await expectLater(
          () => service.syncVault(
            localData: VaultData(
              vaultId: 'v-empty-200',
              schemaVersion: 2,
              items: const [],
              updatedAt: DateTime.utc(2026, 12, 3),
            ),
            header: keys.header,
            dek: keys.dek,
            config: const WebDavConfig(
              serverUrl: 'https://dav.example.com',
              username: 'u',
              password: 'p',
            ),
            maxRetries: 0,
          ),
          throwsA(isA<WebDavSyncException>()),
        );
        expect(putCalled, isFalse);
        expect(AppDiagnostics.countByTag('webdav.sync'), greaterThan(0));
      } finally {
        VaultCrypto.zeroize(keys.dek);
      }
    });

    test('DEF-022: PROPFIND rejects malformed XML & logs percent/date degradation',
        () async {
      final badXmlClient = MockClient(
        (_) async => http.Response('<not-closed', 207),
      );
      final badXmlSvc = WebDavSyncService(client: badXmlClient);
      await expectLater(
        () => badXmlSvc.listRemoteVaults(
          const WebDavConfig(
            serverUrl: 'https://dav.example.com',
            username: 'u',
            password: 'p',
          ),
        ),
        throwsA(isA<WebDavSyncException>()),
      );
      expect(AppDiagnostics.countByTag('webdav.propfind'), greaterThan(0));

      AppDiagnostics.clear();
      final edgeXml = '''<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:">
  <D:response>
    <D:href>/VaultPass/%C3%28bad_v1.vpx</D:href>
    <D:propstat><D:prop>
      <D:getlastmodified>Invalid-Http-Date</D:getlastmodified>
    </D:prop></D:propstat>
  </D:response>
</D:multistatus>''';
      final edgeClient = MockClient((_) async => http.Response(edgeXml, 207));
      final edgeSvc = WebDavSyncService(client: edgeClient);
      await edgeSvc.listRemoteVaults(
        const WebDavConfig(
          serverUrl: 'https://dav.example.com',
          username: 'u',
          password: 'p',
        ),
      );
      expect(AppDiagnostics.countByTag('webdav.propfind'), greaterThanOrEqualTo(2));
    });

    test('DEF-023: HlcClock logs diagnostic when SharedPreferences fails',
        () async {
      final clock = HlcClock(
        prefsProvider: () async => throw Exception('prefs unavailable'),
      );
      final nodeId = await clock.ensurePersistentNodeId();
      expect(nodeId, isNotEmpty);
      expect(AppDiagnostics.countByTag('sync.hlc'), greaterThan(0));
    });

    test('DEF-027: decodeTextBytes rejects malformed UTF-8 (e.g. GBK) explicitly',
        () {
      // GBK bytes for "你好"
      final gbkBytes = Uint8List.fromList([0xC4, 0xE3, 0xBA, 0xC3]);
      expect(
        () => VaultImportExportService.decodeTextBytes(gbkBytes),
        throwsA(isA<FormatException>()),
      );
      expect(AppDiagnostics.countByTag('import.decode'), greaterThan(0));
    });

    test('DEF-030: core model fromJson factories reject missing IDs and bad dates',
        () {
      final nowStr = DateTime.utc(2026, 12, 3).toIso8601String();

      expect(
        () => ItemField.fromJson({'id': '', 'label': 'User', 'value': 'a'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => PasswordHistoryEntry.fromJson({'value': 'x', 'changedAt': 'bad'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => VaultAttachment.fromJson({
          'id': '',
          'sha256Hex': 'abcd',
          'sizeBytes': 1,
          'chunkSize': 65536,
          'chunkCount': 1,
          'createdAt': nowStr,
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => VaultItem.fromJson({
          'id': 'i1',
          'vaultId': 'v1',
          'createdAt': 'bad',
          'updatedAt': nowStr,
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => VaultData.fromJson({
          'vaultId': '',
          'schemaVersion': 2,
          'items': const [],
          'updatedAt': nowStr,
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => VaultSummary.fromJson({
          'id': 's1',
          'filePath': '',
          'createdAt': nowStr,
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test(
        'DEF-034 & DEF-035: isBiometricAvailable logs MissingPluginException and syncVaultWithWebDav produces zero unhandled zone errors',
        () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});

      final tmp = await Directory.systemTemp.createTemp('vp_r2_bc_');
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (call) async => tmp.path);
      try {
        final vaultsDir = Directory('${tmp.path}${Platform.pathSeparator}vaults')
          ..createSync(recursive: true);
        await File('${vaultsDir.path}${Platform.pathSeparator}vaults_index.json')
            .writeAsString('{broken');

        final container = ProviderContainer();
        addTearDown(container.dispose);

        final notifier = container.read(vaultSessionProvider.notifier);
        // Let _init() settle after reading the corrupted vaults_index.json.
        await Future<void>.delayed(const Duration(milliseconds: 80));

        final stateAfterInit = container.read(vaultSessionProvider);
        expect(stateAfterInit.phase, VaultScreenPhase.locked);
        expect(stateAfterInit.errorMessage, isNotEmpty);
        expect(AppDiagnostics.countByTag('session.init'), greaterThan(0));

        // DEF-034: MissingPluginException on test VM returns false + logs diagnostic.
        AppDiagnostics.clear();
        expect(await notifier.isBiometricAvailable(), isFalse);
        expect(AppDiagnostics.countByTag('auth.biometric'), greaterThan(0));

        // DEF-035: syncVaultWithWebDav error must not leak unhandled Future rejection.
        final uncaught = <Object>[];
        await runZonedGuarded(() async {
          final dummySummary = VaultSummary(
            id: 'missing-v',
            name: 'Missing',
            filePath: '${tmp.path}${Platform.pathSeparator}missing.db',
            storageEngine: 'sqlcipher',
            createdAt: DateTime.utc(2026, 12, 3),
          );
          final dummyHeader = VaultHeader(
            formatVersion: 2,
            vaultId: 'missing-v',
            vaultName: 'Missing',
            kdfParams: VaultCrypto.createDefaultKdfParams(
              memoryKiB: 4096,
              iterations: 1,
            ),
            wrappedDek: EncryptedBlob(
              nonceBase64: base64Encode(Uint8List(12)),
              ciphertextBase64: base64Encode(Uint8List(32)),
              macBase64: base64Encode(Uint8List(16)),
            ),
            updatedAt: DateTime.utc(2026, 12, 3),
          );
          final dummyVault = UnlockedVault(
            summary: dummySummary,
            header: dummyHeader,
            data: VaultData(
              vaultId: 'missing-v',
              schemaVersion: 2,
              items: const [],
              updatedAt: DateTime.utc(2026, 12, 3),
            ),
            dek: Uint8List(32),
          );
          await expectLater(
            () => notifier.syncVaultWithWebDav(dummyVault),
            throwsA(isA<WebDavSyncException>()),
          );
          await Future<void>.delayed(Duration.zero);
        }, (err, _) {
          uncaught.add(err);
        });
        expect(uncaught, isEmpty);
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null);
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });
  });
}
