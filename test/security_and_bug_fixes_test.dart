import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';
import 'package:vaultpass/core/ipc/browser_ipc_protocol.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/sync/hlc.dart';
import 'package:vaultpass/core/sync/hlc_merge.dart';

void main() {
  group('Security & bug-fix regressions', () {
    test(
        'VaultCrypto.decryptVaultContainer(useIsolate: false, dek: ...) preserves DEK and decryptRawAesGcm rejects invalid lengths',
        () async {
      final keys = await VaultCrypto.createNewVaultKeys(
        vaultId: 'v-reg-1',
        vaultName: 'RegVault',
        masterPassword: 'CorrectHorseBatteryStaple!2026',
        useIsolate: false,
      );
      final expectedDek = Uint8List.fromList(keys.dek);
      final now = DateTime.utc(2026, 12, 13);
      final data = VaultData(
        vaultId: 'v-reg-1',
        schemaVersion: 2,
        items: const [],
        updatedAt: now,
      );
      final envelope = await VaultCrypto.encryptVaultContainer(
        header: keys.header,
        data: data,
        dek: keys.dek,
        useIsolate: false,
      );

      final decrypted = await VaultCrypto.decryptVaultContainer(
        envelope,
        dek: keys.dek,
        useIsolate: false,
      );
      expect(decrypted.dek, equals(expectedDek));
      expect(decrypted.dek.any((b) => b != 0), isTrue);

      await expectLater(
        VaultCrypto.decryptRawAesGcm(
          nonce: Uint8List(5),
          ciphertext: Uint8List(8),
          tag: Uint8List(16),
          key: keys.dek,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
      await expectLater(
        VaultCrypto.decryptRawAesGcm(
          nonce: Uint8List(12),
          ciphertext: Uint8List(8),
          tag: Uint8List(4),
          key: keys.dek,
        ),
        throwsA(isA<VaultDecryptionException>()),
      );
      VaultCrypto.zeroize(keys.dek);
    });

    test(
        'HlcMergeEngine preserves attachment added on device B when device A edits title',
        () {
      final t1 = const HlcTimestamp(
        physicalMs: 1700000001000,
        logical: 0,
        nodeId: 'devA',
      );
      final t2 = const HlcTimestamp(
        physicalMs: 1700000002000,
        logical: 0,
        nodeId: 'devB',
      );
      final t3 = const HlcTimestamp(
        physicalMs: 1700000003000,
        logical: 0,
        nodeId: 'devA',
      );
      final now = DateTime.utc(2026, 12, 13);
      final base = HlcMergeEngine.stampItemChanges(
        previous: null,
        next: VaultItem(
          id: 'item-1',
          vaultId: 'v1',
          category: ItemCategory.login,
          title: 'Initial',
          fields: const [],
          createdAt: now,
          updatedAt: now,
        ),
        hlc: t1,
      );

      final attachment = VaultAttachment(
        id: 'att-1',
        fileName: 'recovery.txt',
        mimeType: 'text/plain',
        sizeBytes: 128,
        sha256Hex: 'a' * 64,
        chunkSize: 65536,
        chunkCount: 1,
        createdAt: now,
      );
      final deviceB = HlcMergeEngine.stampItemChanges(
        previous: base,
        next: base.copyWith(attachments: [attachment]),
        hlc: t2,
      );
      final deviceA = HlcMergeEngine.stampItemChanges(
        previous: base,
        next: base.copyWith(title: 'Renamed on A'),
        hlc: t3,
      );

      final merged = HlcMergeEngine.mergeItem(deviceA, deviceB).merged;
      expect(merged.title, 'Renamed on A');
      expect(merged.attachments.map((a) => a.id), ['att-1']);
    });

    test('AppDiagnostics.sanitize redacts PRAGMA hexkey values', () {
      final leak = 'SqliteException: PRAGMA hexkey = "${'ab' * 32}"; failed';
      final sanitized = AppDiagnostics.sanitize(leak);
      expect(sanitized, isNot(contains('abababab')));
      expect(sanitized, contains('[REDACTED_SECRET]'));
    });

    test(
        'BrowserIpcServer blocks backslash-@ URL bypass, shields sensitive text fields, preserves TOTP over otpauth text, and handles malformed JSON types',
        () async {
      expect(
        BrowserIpcServer.extractHosts('https://evil.com\\@google.com/login'),
        ['evil.com'],
      );

      final now = DateTime.utc(2026, 12, 13);
      final items = [
        VaultItem(
          id: 'item-sec',
          vaultId: 'v1',
          category: ItemCategory.login,
          title: 'Example',
          fields: const [
            ItemField(
              id: 'custom_secret',
              label: '安全答案',
              value: 'secret-answer-123',
              type: FieldType.text,
              isSensitive: true,
            ),
            ItemField(
              id: 'note_like',
              label: '备注',
              value: 'otpauth-migration://offline?data=abc',
              type: FieldType.note,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'P@ssw0rd!2026',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 'url',
              label: '网址',
              value: 'https://example.com/login',
              type: FieldType.url,
            ),
            ItemField(
              id: 'totp',
              label: 'TOTP',
              value: 'JBSWY3DPEHPK3PXP',
              type: FieldType.totp,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final sent = <Map<String, dynamic>>[];
      var paired = <PairedBrowserClient>[];
      PendingBrowserPairing? pending;

      final server = BrowserIpcServer(
        loadPairedClients: () async => paired,
        savePairedClients: (next) async => paired = next,
        onPendingPairingChanged: (p) => pending = p,
        onPairedClientsChanged: (_) {},
        isVaultUnlocked: () => true,
        getActiveItems: () => items,
        onSaveCredentialRequested: ({
          required String url,
          required String title,
          required String username,
          required String password,
        }) {},
        sendRaw: (connId, jsonLine) async {
          sent.add(jsonDecode(jsonLine) as Map<String, dynamic>);
        },
        nowProvider: () => now,
      );
      await server.init();

      // Wrong JSON types must fail-closed with BAD_JSON instead of throwing TypeError.
      await server.handleIncomingMessage(
        99,
        jsonEncode({'type': 123, 'seq': 'not-an-int'}),
      );
      expect(sent.last['type'], 'error');
      expect(sent.last['code'], 'BAD_JSON');

      // Pair client and test query_credentials.
      final x25519 = X25519();
      final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
      final hmac = Hmac.sha256();
      final clientKeyPair = await x25519.newKeyPair();
      final clientPub =
          Uint8List.fromList((await clientKeyPair.extractPublicKey()).bytes);

      await server.handleIncomingMessage(
        1,
        jsonEncode({
          'type': 'hello',
          'clientId': 'ext-reg-1',
          'clientName': 'Chrome',
          'origin': 'chrome-extension://abc',
          'clientPubKey': base64Encode(clientPub),
        }),
      );
      final pairReq = sent.last;
      expect(pairReq['type'], 'pair_required');
      expect(pending, isNotNull);

      final serverPub = base64Decode(pairReq['serverPubKey'] as String);
      final serverNonce =
          Uint8List.fromList(base64Decode(pairReq['serverNonce'] as String));
      final shared = await x25519.sharedSecretKey(
        keyPair: clientKeyPair,
        remotePublicKey: SimplePublicKey(serverPub, type: KeyPairType.x25519),
      );
      final sharedBytes = Uint8List.fromList(await shared.extractBytes());
      final pairKey = Uint8List.fromList(
        await (await hkdf.deriveKey(
          secretKey: SecretKey(sharedBytes),
          nonce: serverNonce,
          info: utf8.encode('vaultpass-pair-v1'),
        ))
            .extractBytes(),
      );
      final sessionKey = Uint8List.fromList(
        await (await hkdf.deriveKey(
          secretKey: SecretKey(sharedBytes),
          nonce: serverNonce,
          info: utf8.encode('vaultpass-session-v1|ext-reg-1'),
        ))
            .extractBytes(),
      );
      final proof = await hmac.calculateMac(
        utf8.encode('pair|ext-reg-1|${pending!.pairingCode}'),
        secretKey: SecretKey(pairKey),
      );
      await server.handleIncomingMessage(
        1,
        jsonEncode({
          'type': 'pair_confirm',
          'clientId': 'ext-reg-1',
          'proof': base64Encode(proof.bytes),
        }),
      );
      expect(sent.last['type'], 'pair_ok');

      // Send query_credentials and verify sensitive text is NOT leaked and hasTotp is true.
      final encReq = await VaultCrypto.encryptRawAesGcm(
        Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'id': 'q1',
              'cmd': 'query_credentials',
              'params': {'url': 'https://example.com/login'},
            }),
          ),
        ),
        sessionKey,
        aad: Uint8List.fromList(utf8.encode('vp-ipc:1|ext-reg-1|c2s|1')),
      );
      await server.handleIncomingMessage(
        1,
        jsonEncode({
          'type': 'enc',
          'seq': 1,
          'nonce': base64Encode(encReq.nonce),
          'ct': base64Encode(encReq.ciphertext),
          'tag': base64Encode(encReq.tag),
        }),
      );

      final env = sent.last;
      expect(env['type'], 'enc');
      final seq = env['seq'] as int;
      final plainReply = await VaultCrypto.decryptRawAesGcm(
        nonce: Uint8List.fromList(base64Decode(env['nonce'] as String)),
        ciphertext: Uint8List.fromList(base64Decode(env['ct'] as String)),
        tag: Uint8List.fromList(base64Decode(env['tag'] as String)),
        key: sessionKey,
        aad: Uint8List.fromList(utf8.encode('vp-ipc:1|ext-reg-1|s2c|$seq')),
      );
      final reply = jsonDecode(utf8.decode(plainReply)) as Map<String, dynamic>;
      expect(reply['ok'], isTrue);
      final resultItems =
          (reply['data'] as Map<String, dynamic>)['items'] as List<dynamic>;
      expect(resultItems, hasLength(1));
      final first = resultItems.first as Map<String, dynamic>;
      expect(first['username'], '');
      expect(first['accountName'], '');
      expect(first['hasTotp'], isTrue);
      expect((first['totp'] as String).length, 6);
    });
  });
}
