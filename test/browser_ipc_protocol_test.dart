import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/ipc/browser_extension_registrar.dart';
import 'package:vaultpass/core/ipc/browser_ipc_protocol.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/totp/totp_service.dart';
import 'package:vaultpass/state/app_providers.dart';

class _InMemoryBrowserKeyStore extends BiometricKeyStore {
  List<PairedBrowserClient> paired = const [];
  final Map<String, PinKeyEnvelope> pinEnvelopes = {};

  @override
  Future<List<PairedBrowserClient>> listPairedBrowsers() async => paired;

  @override
  Future<void> savePairedBrowsers(List<PairedBrowserClient> clients) async {
    paired = clients;
  }

  @override
  Future<void> savePinEnvelope(
    String vaultId,
    PinKeyEnvelope envelope,
  ) async {
    pinEnvelopes[vaultId] = envelope;
  }

  @override
  Future<PinKeyEnvelope?> readPinEnvelope(String vaultId) async =>
      pinEnvelopes[vaultId];

  @override
  Future<void> deletePinEnvelope(String vaultId) async {
    pinEnvelopes.remove(vaultId);
  }

  @override
  Future<void> deleteDek(String vaultId) async {}

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}
}

class _TestUnlockSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(
        loaded: true,
        requireMasterPasswordOnAppStart: false,
      );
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

  Uint8List? pairingSecret;
  Uint8List? sessionKey;
  int txSeq = 0;

  SimpleKeyPair? _ephemeral;
  Uint8List? _clientNonce;

  Future<Map<String, dynamic>> buildHello() async {
    _ephemeral = await _x25519.newKeyPair();
    final pub = Uint8List.fromList((await _ephemeral!.extractPublicKey()).bytes);
    final pubB64 = base64Encode(pub);

    if (pairingSecret == null) {
      return {
        'type': 'hello',
        'clientId': clientId,
        'clientName': clientName,
        'origin': origin,
        'clientPubKey': pubB64,
      };
    }

    _clientNonce = VaultCrypto.generateRandomBytes(16);
    final nonceB64 = base64Encode(_clientNonce!);
    final mac = await _hmac.calculateMac(
      utf8.encode('hello|$clientId|$pubB64|$nonceB64'),
      secretKey: SecretKey(pairingSecret!),
    );
    return {
      'type': 'hello',
      'clientId': clientId,
      'clientName': clientName,
      'origin': origin,
      'clientPubKey': pubB64,
      'clientNonce': nonceB64,
      'authProof': base64Encode(mac.bytes),
    };
  }

  Future<Map<String, dynamic>> buildPairConfirm({
    required String serverPubB64,
    required String serverNonceB64,
    required String code,
    bool keepSessionSecrets = true,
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

    if (keepSessionSecrets) {
      pairingSecret = Uint8List.fromList(
        await (await _hkdf.deriveKey(
          secretKey: SecretKey(sharedBytes),
          nonce: serverNonce,
          info: utf8.encode('vaultpass-pairing-secret-v1|$code'),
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
    }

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

  Future<void> completeReconnect({
    required String serverPubB64,
    required String serverNonceB64,
    required String serverProofB64,
  }) async {
    final serverPub = base64Decode(serverPubB64);
    final serverNonce = Uint8List.fromList(base64Decode(serverNonceB64));
    final expectedProof = await _hmac.calculateMac(
      utf8.encode('hello_ok|$clientId|$serverPubB64|$serverNonceB64'),
      secretKey: SecretKey(pairingSecret!),
    );
    expect(base64Decode(serverProofB64), equals(expectedProof.bytes));

    final shared = await _x25519.sharedSecretKey(
      keyPair: _ephemeral!,
      remotePublicKey: SimplePublicKey(serverPub, type: KeyPairType.x25519),
    );
    final sharedBytes = Uint8List.fromList(await shared.extractBytes());
    final salt = Uint8List.fromList([..._clientNonce!, ...serverNonce]);
    sessionKey = Uint8List.fromList(
      await (await _hkdf.deriveKey(
        secretKey: SecretKey(sharedBytes),
        nonce: salt,
        info: utf8.encode('vaultpass-session-v2|$clientId'),
      ))
          .extractBytes(),
    );
    txSeq = 0;
  }

  Future<Map<String, dynamic>> buildEncryptedRpc(
    String id,
    String cmd, [
    Map<String, dynamic> params = const {},
    int? overrideSeq,
  ]) async {
    final seq = overrideSeq ?? (++txSeq);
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

void main() {
  group('Phase 2D BrowserIpcProtocol & Extension Registrar', () {
    test('X25519 6-digit pairing, lockout, reconnect, strict domain RPC, anti-replay, and revocation',
        () async {
      final sent = <Map<String, dynamic>>[];
      var pairedStorage = <PairedBrowserClient>[];
      PendingBrowserPairing? pendingPairing;
      var unlocked = true;
      Map<String, String>? savedCred;

      final now = DateTime.utc(2026, 12, 1, 15, 0);
      final items = [
        VaultItem(
          id: 'gh-1',
          vaultId: 'v1',
          category: ItemCategory.login,
          title: 'GitHub',
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名',
              value: 'octocat',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'GhTopSecret#2026',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 'url',
              label: '网址',
              value: 'https://github.com/login',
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
        VaultItem(
          id: 'evil-lookalike',
          vaultId: 'v1',
          category: ItemCategory.login,
          title: 'Other Site',
          fields: const [
            ItemField(
              id: 'password',
              label: '密码',
              value: 'OtherSecret',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 'url',
              label: '网址',
              value: 'https://google.com',
              type: FieldType.url,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final server = BrowserIpcServer(
        sendRaw: (cid, payload) async {
          sent.add(jsonDecode(payload) as Map<String, dynamic>);
        },
        loadPairedClients: () async => pairedStorage,
        savePairedClients: (clients) async => pairedStorage = clients,
        isVaultUnlocked: () => unlocked,
        getActiveItems: () => items,
        onPendingPairingChanged: (p) => pendingPairing = p,
        onPairedClientsChanged: (_) {},
        onSaveCredentialRequested: ({
          required url,
          required title,
          required username,
          required password,
        }) {
          savedCred = {
            'url': url,
            'title': title,
            'username': username,
            'password': password,
          };
        },
        nowProvider: () => now,
      );
      await server.init();

      final client = _TestIpcClient(
        clientId: 'ext-chrome-1',
        clientName: 'Chrome Extension',
        origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
      );

      // 1. Hello -> pair_required + 6-digit code
      await server.handleIncomingMessage(1, jsonEncode(await client.buildHello()));
      expect(sent.last['type'], 'pair_required');
      expect(pendingPairing, isNotNull);
      final code = pendingPairing!.pairingCode;
      expect(RegExp(r'^\d{6}$').hasMatch(code), isTrue);

      // 2. Wrong pairing code fails safely with decrementing attempts
      final badConfirm = await client.buildPairConfirm(
        serverPubB64: sent.last['serverPubKey'] as String,
        serverNonceB64: sent.last['serverNonce'] as String,
        code: code == '000000' ? '111111' : '000000',
        keepSessionSecrets: false,
      );
      await server.handleIncomingMessage(1, jsonEncode(badConfirm));
      expect(sent.last['type'], 'error');
      expect(sent.last['code'], 'PAIR_BAD_CODE');
      expect(pendingPairing!.remainingAttempts, 2);

      // 3. Correct pairing code completes binding
      final pairReq = sent[0];
      final okConfirm = await client.buildPairConfirm(
        serverPubB64: pairReq['serverPubKey'] as String,
        serverNonceB64: pairReq['serverNonce'] as String,
        code: code,
      );
      await server.handleIncomingMessage(1, jsonEncode(okConfirm));
      expect(sent.last['type'], 'pair_ok');
      expect(pendingPairing, isNull);
      expect(pairedStorage.length, 1);

      // 4. Query credentials with strict domain matching & NO password leakage
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('r1', 'query_credentials', {
            'url': 'https://gist.github.com/octocat',
          }),
        ),
      );
      final qReply = await client.decryptServerEnvelope(sent.last);
      expect(qReply['ok'], isTrue);
      final list = (qReply['data'] as Map<String, dynamic>)['items'] as List;
      expect(list.length, 1);
      final ghSummary = list.first as Map<String, dynamic>;
      final expectedGhTotp = await TotpService.generateCode(
        TotpConfig.parse('JBSWY3DPEHPK3PXP')!,
        now: now,
      );
      expect(ghSummary['id'], 'gh-1');
      expect(ghSummary.containsKey('password'), isFalse);
      expect(ghSummary['hasPassword'], isTrue);
      expect(ghSummary['hasTotp'], isTrue);
      expect(ghSummary['totp'], expectedGhTotp);
      expect(ghSummary['totpPeriod'], 30);
      expect(ghSummary['totpRemaining'], 30);
      expect(ghSummary['totpRemainingMs'], 30000);
      expect(jsonEncode(ghSummary).contains('JBSWY3DPEHPK3PXP'), isFalse);

      // Substring trick (`evilgoogle.com`) must NOT match `google.com`
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('r2', 'query_credentials', {
            'url': 'https://evilgoogle.com/login',
          }),
        ),
      );
      final qEvil = await client.decryptServerEnvelope(sent.last);
      expect(((qEvil['data'] as Map)['items'] as List), isEmpty);

      // 5. get_credential returns password + live 6-digit TOTP
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('r3', 'get_credential', {
            'itemId': 'gh-1',
            'url': 'https://github.com',
          }),
        ),
      );
      final credReply = await client.decryptServerEnvelope(sent.last);
      expect(credReply['ok'], isTrue);
      expect((credReply['data'] as Map)['password'], 'GhTopSecret#2026');
      expect(
        RegExp(r'^\d{6}$').hasMatch((credReply['data'] as Map)['totp'] as String),
        isTrue,
      );

      // 6. Anti-replay rejects reused seq
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc(
            'r4',
            'status',
            const {},
            client.txSeq, // duplicate seq!
          ),
        ),
      );
      expect(sent.last['type'], 'error');
      expect(sent.last['code'], 'REPLAY_OR_BAD_SEQ');

      // 7. Reconnect on new connection ID with fresh forward-secret session key
      await server.handleIncomingMessage(2, jsonEncode(await client.buildHello()));
      expect(sent.last['type'], 'hello_ok');
      await client.completeReconnect(
        serverPubB64: sent.last['serverPubKey'] as String,
        serverNonceB64: sent.last['serverNonce'] as String,
        serverProofB64: sent.last['serverProof'] as String,
      );

      // Locked vault refuses get_credential but save_credential queues when unlocked
      unlocked = false;
      await server.handleIncomingMessage(
        2,
        jsonEncode(
          await client.buildEncryptedRpc('r5', 'get_credential', {
            'itemId': 'gh-1',
          }),
        ),
      );
      final lockedReply = await client.decryptServerEnvelope(sent.last);
      expect(lockedReply['ok'], isFalse);
      expect(lockedReply['code'], 'VAULT_LOCKED');

      unlocked = true;
      await server.handleIncomingMessage(
        2,
        jsonEncode(
          await client.buildEncryptedRpc('r6', 'save_credential', {
            'url': 'https://example.org/login',
            'title': 'Example Org',
            'username': 'bob',
            'password': 'NewSitePassword#99',
          }),
        ),
      );
      final saveReply = await client.decryptServerEnvelope(sent.last);
      expect(saveReply['ok'], isTrue);
      expect(savedCred?['username'], 'bob');

      // 8. Revoking paired client blocks subsequent reconnects
      await server.revokeClient('ext-chrome-1');
      await server.handleIncomingMessage(3, jsonEncode(await client.buildHello()));
      expect(sent.last['type'], 'error');
      expect(sent.last['code'], 'NOT_PAIRED');
    });

    test('BrowserExtensionRegistrar validates 32-char Chrome extension IDs cleanly',
        () {
      const valid1 = 'abcdefghijklmnopabcdefghijklmnop';
      const valid2 = 'ponmlkjihgfedcbaponmlkjihgfedcba';
      const invalidNonAp = 'abcdefghijklmnopqrstuvwxyzabcdef';
      final parsed = BrowserExtensionRegistrar.parseChromeExtensionIds(
        ' $valid1 , $invalidNonAp, invalid_id;  $valid2\n$valid1 ',
      );
      expect(parsed, [valid1, valid2]);
    });

    test('domainsMatch blocks multi-label public suffixes and cross-IP matches',
        () {
      expect(BrowserIpcServer.domainsMatch('sub.bank.co.uk', 'bank.co.uk'),
          isTrue);
      expect(BrowserIpcServer.domainsMatch('evil.co.uk', 'bank.co.uk'),
          isFalse);
      expect(
        BrowserIpcServer.domainsMatch('attacker.github.io', 'myorg.github.io'),
        isFalse,
      );
      expect(BrowserIpcServer.domainsMatch('evil.com.cn', 'site.com.cn'),
          isFalse);
      expect(BrowserIpcServer.domainsMatch('10.0.1.10', '192.168.1.10'),
          isFalse);
      expect(BrowserIpcServer.domainsMatch('127.0.0.1', '127.0.0.1'), isTrue);
      expect(BrowserIpcServer.domainsMatch('[::1]', '::1'), isTrue);
    });

    test('rejects all-zero X25519 low-order key and isolates concurrent pairing state',
        () async {
      final sent = <Map<String, dynamic>>[];
      PendingBrowserPairing? pending;

      final server = BrowserIpcServer(
        sendRaw: (_, raw) async {
          sent.add(jsonDecode(raw) as Map<String, dynamic>);
        },
        loadPairedClients: () async => const [],
        savePairedClients: (_) async {},
        isVaultUnlocked: () => true,
        getActiveItems: () => const [],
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

      // 1. All-zero X25519 public key yields all-zero shared secret -> rejected
      final zeroKeyB64 = base64Encode(Uint8List(32));
      await server.handleIncomingMessage(
        10,
        jsonEncode({
          'type': 'hello',
          'clientId': 'bad-client',
          'clientName': 'Bad',
          'origin': 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
          'clientPubKey': zeroKeyB64,
        }),
      );
      expect(sent.last['type'], 'error');
      expect(sent.last['code'], 'INVALID_PUBKEY');
      expect(pending, isNull);

      // 2. Concurrent unauthenticated pairing hijack from conn 12 is rejected with PAIR_BUSY
      // while conn 11's pairing dialog is active; disconnecting conn 11 clears it so conn 12 can pair.
      final c1 = _TestIpcClient(
        clientId: 'ext-1',
        clientName: 'Ext 1',
        origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
      );
      final c2 = _TestIpcClient(
        clientId: 'ext-2',
        clientName: 'Ext 2',
        origin: 'chrome-extension://ponmlkjihgfedcbaponmlkjihgfedcba',
      );
      await server.handleIncomingMessage(11, jsonEncode(await c1.buildHello()));
      expect(pending?.connectionId, 11);

      await server.handleIncomingMessage(12, jsonEncode(await c2.buildHello()));
      expect(sent.last['type'], 'error');
      expect(sent.last['code'], 'PAIR_BUSY');
      expect(pending?.connectionId, 11);

      await server.handleDisconnected(11);
      expect(pending, isNull);

      await server.handleIncomingMessage(12, jsonEncode(await c2.buildHello()));
      expect(pending?.connectionId, 12);
    });

    test('extractHosts handles parameterized/noisy URLs, equivalent brand domains, and phone fields',
        () async {
      // 1. Noisy parameterized Google URL with raw brackets/notes
      expect(
        BrowserIpcServer.extractHost(
          'https://accounts.google.com/v3/signin/identifier?continue=https://mail.google.com/[raw]&hl=zh-CN （主账号）',
        ),
        'accounts.google.com',
      );
      expect(
        BrowserIpcServer.extractHosts('apple.com, https://idmsa.apple.com/auth'),
        ['apple.com', 'idmsa.apple.com'],
      );

      // 2. Official equivalent brand domains match while lookalikes fail
      expect(
        BrowserIpcServer.domainsMatch('mail.google.com', 'accounts.google.com'),
        isTrue,
      );
      expect(
        BrowserIpcServer.domainsMatch('youtube.com', 'accounts.google.com'),
        isTrue,
      );
      expect(
        BrowserIpcServer.domainsMatch('idmsa.apple.com', 'icloud.com'),
        isTrue,
      );
      expect(
        BrowserIpcServer.domainsMatch('evilgoogle.com', 'accounts.google.com'),
        isFalse,
      );

      // 3. Phone-only login item exposes phone & username fallback via RPC
      final sent = <Map<String, dynamic>>[];
      var pairedStorage = <PairedBrowserClient>[];
      PendingBrowserPairing? pending;
      final now = DateTime.utc(2026, 12, 1, 18, 0);
      final phoneItem = VaultItem(
        id: 'apple-phone-1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'Apple',
        fields: const [
          ItemField(
            id: 'phone',
            label: '手机号',
            value: '13800138000',
            type: FieldType.phone,
          ),
          ItemField(
            id: 'password',
            label: '密码',
            value: 'ApplePass#88',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'url',
            label: '网址 (URL)',
            value: 'https://account.apple.com/sign-in?flow=web',
            type: FieldType.url,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final server = BrowserIpcServer(
        sendRaw: (_, raw) async => sent.add(jsonDecode(raw) as Map<String, dynamic>),
        loadPairedClients: () async => pairedStorage,
        savePairedClients: (list) async => pairedStorage = list,
        isVaultUnlocked: () => true,
        getActiveItems: () => [phoneItem],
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
        clientId: 'ext-apple-1',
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

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('q1', 'get_credential', {
            'itemId': 'apple-phone-1',
            'url': 'https://idmsa.apple.com/appleauth/auth/signin',
          }),
        ),
      );
      final reply = await client.decryptServerEnvelope(sent.last);
      expect(reply['ok'], isTrue);
      expect(reply['data']['phone'], '13800138000');
      expect(reply['data']['username'], '13800138000');
      expect(reply['data']['password'], 'ApplePass#88');

      // 4. When both username/account and email exist, autofill prioritizes Email > Phone > Username
      final mixedItem = VaultItem(
        id: 'google-mixed-1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'Google',
        fields: const [
          ItemField(id: 'username', label: '用户名 / 账号', value: 'nick_name', type: FieldType.text),
          ItemField(id: 'email', label: '邮箱', value: 'real.user@gmail.com', type: FieldType.email),
          ItemField(id: 'phone', label: '手机号', value: '13900139000', type: FieldType.phone),
          ItemField(id: 'password', label: '密码', value: 'GooglePass#99', type: FieldType.password, isSensitive: true),
          ItemField(id: 'url', label: '网址', value: 'https://accounts.google.com', type: FieldType.url),
        ],
        createdAt: now,
        updatedAt: now,
      );
      expect(mixedItem.preferredAutofillAccount, 'real.user@gmail.com');

      final phonePriorityItem = VaultItem(
        id: 'app-phone-user',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'PhoneApp',
        fields: const [
          ItemField(id: 'username', label: '用户名 / 账号', value: 'nick_only', type: FieldType.text),
          ItemField(id: 'phone', label: '手机号', value: '13900139000', type: FieldType.phone),
        ],
        createdAt: now,
        updatedAt: now,
      );
      expect(phonePriorityItem.preferredAutofillAccount, '13900139000');
    });

    test('query_credentials and get_credential expose live TOTP countdown metadata and TOTP-only items without leaking secrets',
        () async {
      final sent = <Map<String, dynamic>>[];
      var pairedStorage = <PairedBrowserClient>[];
      PendingBrowserPairing? pending;
      final now = DateTime.utc(2026, 12, 1, 15, 0, 12, 500);

      final loginWithTotp = VaultItem(
        id: 'item-totp',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'GitLab',
        fields: const [
          ItemField(
            id: 'username',
            label: '用户名',
            value: 'alice@example.com',
            type: FieldType.email,
          ),
          ItemField(
            id: 'password',
            label: '密码',
            value: 'GlSecret#2026',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'url',
            label: '网址',
            value: 'https://gitlab.example.com/users/sign_in',
            type: FieldType.url,
          ),
          ItemField(
            id: 'totp',
            label: '一次性代码',
            value: 'otpauth://totp/GitLab:alice?secret=JBSWY3DPEHPK3PXP&issuer=GitLab&digits=6&period=30',
            type: FieldType.totp,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final loginWithoutTotp = VaultItem(
        id: 'item-no-totp',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'Docs',
        fields: const [
          ItemField(
            id: 'username',
            label: '用户名',
            value: 'reader',
            type: FieldType.text,
          ),
          ItemField(
            id: 'password',
            label: '密码',
            value: 'DocsSecret#1',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'url',
            label: '网址',
            value: 'https://docs.sample.org',
            type: FieldType.url,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final totpOnlyItem = VaultItem(
        id: 'item-totp-only',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'VPN Token',
        fields: const [
          ItemField(
            id: 'url',
            label: '网址',
            value: 'https://vpn.corp.net/auth',
            type: FieldType.url,
          ),
          ItemField(
            id: 'totp',
            label: '一次性代码',
            value: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
            type: FieldType.totp,
            isSensitive: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final server = BrowserIpcServer(
        sendRaw: (_, raw) async =>
            sent.add(jsonDecode(raw) as Map<String, dynamic>),
        loadPairedClients: () async => pairedStorage,
        savePairedClients: (list) async => pairedStorage = list,
        isVaultUnlocked: () => true,
        getActiveItems: () => [loginWithTotp, loginWithoutTotp, totpOnlyItem],
        onPendingPairingChanged: (p) => pending = p,
        onPairedClientsChanged: (_) {},
        onSaveCredentialRequested: ({
          required String url,
          required String title,
          required String username,
          required String password,
        }) {},
        nowProvider: () => now,
      );
      await server.init();

      final client = _TestIpcClient(
        clientId: 'ext-totp-display',
        clientName: 'Chrome',
        origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
      );
      await server.handleIncomingMessage(1, jsonEncode(await client.buildHello()));
      final pairReq = sent.last;
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildPairConfirm(
            serverPubB64: pairReq['serverPubKey'] as String,
            serverNonceB64: pairReq['serverNonce'] as String,
            code: pending!.pairingCode,
          ),
        ),
      );

      // 1. Login item with TOTP at mid-window (12.5s elapsed -> 18s / 17500ms left)
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('t1', 'query_credentials', {
            'url': 'https://gitlab.example.com/login',
          }),
        ),
      );
      final qWithTotp = await client.decryptServerEnvelope(sent.last);
      final itemsWithTotp =
          (qWithTotp['data'] as Map<String, dynamic>)['items'] as List;
      expect(itemsWithTotp.length, 1);
      final summaryWithTotp = itemsWithTotp.first as Map<String, dynamic>;
      final expectedTotp1 = await TotpService.generateCode(
        TotpConfig.parse(loginWithTotp.primaryTotp!)!,
        now: now,
      );
      expect(summaryWithTotp['hasPassword'], isTrue);
      expect(summaryWithTotp['hasTotp'], isTrue);
      expect(summaryWithTotp['totp'], expectedTotp1);
      expect(summaryWithTotp['totpPeriod'], 30);
      expect(summaryWithTotp['totpRemaining'], 18);
      expect(summaryWithTotp['totpRemainingMs'], 17500);
      expect(summaryWithTotp.containsKey('password'), isFalse);
      expect(jsonEncode(summaryWithTotp).contains('JBSWY3DPEHPK3PXP'), isFalse);

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('t1b', 'get_credential', {
            'itemId': 'item-totp',
            'url': 'https://gitlab.example.com/login',
          }),
        ),
      );
      final credWithTotp = await client.decryptServerEnvelope(sent.last);
      final credData = credWithTotp['data'] as Map<String, dynamic>;
      expect(credData['password'], 'GlSecret#2026');
      expect(credData['totp'], expectedTotp1);
      expect(credData['totpPeriod'], 30);
      expect(credData['totpRemaining'], 18);
      expect(credData['totpRemainingMs'], 17500);

      // 2. Login item WITHOUT TOTP omits TOTP countdown fields
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('t2', 'query_credentials', {
            'url': 'https://docs.sample.org',
          }),
        ),
      );
      final qNoTotp = await client.decryptServerEnvelope(sent.last);
      final itemsNoTotp =
          (qNoTotp['data'] as Map<String, dynamic>)['items'] as List;
      expect(itemsNoTotp.length, 1);
      final summaryNoTotp = itemsNoTotp.first as Map<String, dynamic>;
      expect(summaryNoTotp['hasPassword'], isTrue);
      expect(summaryNoTotp['hasTotp'], isFalse);
      expect(summaryNoTotp.containsKey('totp'), isFalse);
      expect(summaryNoTotp.containsKey('totpPeriod'), isFalse);
      expect(summaryNoTotp.containsKey('totpRemaining'), isFalse);
      expect(summaryNoTotp.containsKey('totpRemainingMs'), isFalse);

      // 3. TOTP-only item (no password) matches its URL and returns live TOTP
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('t3', 'query_credentials', {
            'url': 'https://vpn.corp.net',
          }),
        ),
      );
      final qTotpOnly = await client.decryptServerEnvelope(sent.last);
      final itemsTotpOnly =
          (qTotpOnly['data'] as Map<String, dynamic>)['items'] as List;
      expect(itemsTotpOnly.length, 1);
      final summaryTotpOnly = itemsTotpOnly.first as Map<String, dynamic>;
      final expectedTotpOnly = await TotpService.generateCode(
        TotpConfig.parse(totpOnlyItem.primaryTotp!)!,
        now: now,
      );
      expect(summaryTotpOnly['id'], 'item-totp-only');
      expect(summaryTotpOnly['hasPassword'], isFalse);
      expect(summaryTotpOnly['hasTotp'], isTrue);
      expect(summaryTotpOnly['totp'], expectedTotpOnly);
      expect(summaryTotpOnly['totpPeriod'], 30);
      expect(summaryTotpOnly['totpRemaining'], 18);
      expect(summaryTotpOnly['totpRemainingMs'], 17500);
      expect(
        jsonEncode(summaryTotpOnly).contains('GEZDGNBVGY3TQOJQ'),
        isFalse,
      );

      // Non-matching URL returns empty
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('t4', 'query_credentials', {
            'url': 'https://unrelated.org',
          }),
        ),
      );
      final qUnrelated = await client.decryptServerEnvelope(sent.last);
      expect(
        ((qUnrelated['data'] as Map<String, dynamic>)['items'] as List),
        isEmpty,
      );
    });

    test('unlock_vault returns UNSUPPORTED when onUnlockRequested is omitted',
        () async {
      final sent = <Map<String, dynamic>>[];
      var pairedStorage = <PairedBrowserClient>[];
      PendingBrowserPairing? pending;

      final server = BrowserIpcServer(
        sendRaw: (_, raw) async =>
            sent.add(jsonDecode(raw) as Map<String, dynamic>),
        loadPairedClients: () async => pairedStorage,
        savePairedClients: (list) async => pairedStorage = list,
        isVaultUnlocked: () => false,
        getActiveItems: () => const [],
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
        clientId: 'ext-unsupported',
        clientName: 'Chrome',
        origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
      );
      await server.handleIncomingMessage(1, jsonEncode(await client.buildHello()));
      final pairReq = sent.last;
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildPairConfirm(
            serverPubB64: pairReq['serverPubKey'] as String,
            serverNonceB64: pairReq['serverNonce'] as String,
            code: pending!.pairingCode,
          ),
        ),
      );

      await server.handleIncomingMessage(
        1,
        jsonEncode(await client.buildEncryptedRpc('s1', 'status')),
      );
      final statusReply = await client.decryptServerEnvelope(sent.last);
      expect(statusReply['ok'], isTrue);
      expect(statusReply['data']['canUnlock'], isFalse);
      expect(statusReply['data']['phase'], 'locked');
      expect(statusReply['data']['vaults'], isEmpty);

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('u1', 'unlock_vault', {
            'password': 'secret',
          }),
        ),
      );
      final unlockReply = await client.decryptServerEnvelope(sent.last);
      expect(unlockReply['ok'], isFalse);
      expect(unlockReply['code'], 'UNSUPPORTED');
    });

    test('unlock_vault supports validation, exact password, PIN disablement, busy guard, and rate limiting',
        () async {
      final sent = <Map<String, dynamic>>[];
      var pairedStorage = <PairedBrowserClient>[];
      PendingBrowserPairing? pending;
      var unlocked = false;
      var pinEnabled = true;
      var now = DateTime.utc(2026, 12, 19, 15, 0, 0);
      Completer<void>? hangUnlock;
      final receivedCalls = <({String? vaultId, String password, String mode})>[];

      final secretItem = VaultItem(
        id: 'gh-unlock',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'GitHub',
        fields: const [
          ItemField(
            id: 'username',
            label: '用户名',
            value: 'alice@example.com',
            type: FieldType.email,
          ),
          ItemField(
            id: 'password',
            label: '密码',
            value: 'UnlockWorks#2026',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'url',
            label: '网址',
            value: 'https://github.com/login',
            type: FieldType.url,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final server = BrowserIpcServer(
        sendRaw: (_, raw) async =>
            sent.add(jsonDecode(raw) as Map<String, dynamic>),
        loadPairedClients: () async => pairedStorage,
        savePairedClients: (list) async => pairedStorage = list,
        isVaultUnlocked: () => unlocked,
        getActiveItems: () => unlocked ? [secretItem] : const [],
        getVaults: () => [
          BrowserIpcVaultInfo(
            id: 'v1',
            name: '主保险库',
            unlocked: unlocked,
            canUsePin: pinEnabled,
          ),
          const BrowserIpcVaultInfo(
            id: 'v2',
            name: '工作保险库',
            unlocked: false,
            canUsePin: false,
          ),
        ],
        getSelectedVaultId: () => 'v1',
        getVaultPhase: () => unlocked ? 'unlocked' : 'locked',
        onUnlockRequested: ({
          String? vaultId,
          required String password,
          required String mode,
        }) async {
          receivedCalls.add((vaultId: vaultId, password: password, mode: mode));
          if (hangUnlock != null) {
            await hangUnlock.future;
          }
          if (mode == 'pin') {
            if (password == '000000') {
              pinEnabled = false;
              return const BrowserIpcUnlockResult(
                ok: false,
                code: 'PIN_DISABLED',
                error: 'PIN 码错误次数过多已停用',
                vaultId: 'v1',
                canUsePin: false,
              );
            }
            if (password == '246810' && vaultId == 'v1') {
              unlocked = true;
              return const BrowserIpcUnlockResult(ok: true, vaultId: 'v1');
            }
            return const BrowserIpcUnlockResult(
              ok: false,
              code: 'INVALID_PASSWORD',
              error: 'PIN 码不正确',
              vaultId: 'v1',
              canUsePin: true,
            );
          }
          if (password == '  Master Space#1  ') {
            unlocked = true;
            return BrowserIpcUnlockResult(ok: true, vaultId: vaultId ?? 'v1');
          }
          return const BrowserIpcUnlockResult(
            ok: false,
            code: 'INVALID_PASSWORD',
            error: '主密码不正确',
          );
        },
        onPendingPairingChanged: (p) => pending = p,
        onPairedClientsChanged: (_) {},
        onSaveCredentialRequested: ({
          required String url,
          required String title,
          required String username,
          required String password,
        }) {},
        nowProvider: () => now,
      );
      await server.init();

      final client = _TestIpcClient(
        clientId: 'ext-unlock-client',
        clientName: 'Chrome',
        origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
      );
      await server.handleIncomingMessage(1, jsonEncode(await client.buildHello()));
      final pairReq = sent.last;
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildPairConfirm(
            serverPubB64: pairReq['serverPubKey'] as String,
            serverNonceB64: pairReq['serverNonce'] as String,
            code: pending!.pairingCode,
          ),
        ),
      );

      // 1. Status exposes unlock metadata
      await server.handleIncomingMessage(
        1,
        jsonEncode(await client.buildEncryptedRpc('st1', 'status')),
      );
      final st1 = await client.decryptServerEnvelope(sent.last);
      expect(st1['ok'], isTrue);
      expect(st1['data']['unlocked'], isFalse);
      expect(st1['data']['phase'], 'locked');
      expect(st1['data']['canUnlock'], isTrue);
      expect(st1['data']['selectedVaultId'], 'v1');
      expect((st1['data']['vaults'] as List).length, 2);

      // 2. Parameter validation
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('bad1', 'unlock_vault', {
            'password': 123,
          }),
        ),
      );
      expect((await client.decryptServerEnvelope(sent.last))['code'], 'BAD_RPC');

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('bad2', 'unlock_vault', {
            'password': 'abc',
            'mode': 'faceid',
          }),
        ),
      );
      expect(
        (await client.decryptServerEnvelope(sent.last))['code'],
        'INVALID_MODE',
      );

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('bad3', 'unlock_vault', {
            'password': '',
          }),
        ),
      );
      expect(
        (await client.decryptServerEnvelope(sent.last))['code'],
        'EMPTY_PASSWORD',
      );

      // 3. PIN forwarding & PIN_DISABLED propagation
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('pin1', 'unlock_vault', {
            'vaultId': 'v1',
            'password': '000000',
            'mode': 'pin',
          }),
        ),
      );
      final pinDisabledReply = await client.decryptServerEnvelope(sent.last);
      expect(pinDisabledReply['ok'], isFalse);
      expect(pinDisabledReply['code'], 'PIN_DISABLED');
      expect(pinDisabledReply['data']['canUsePin'], isFalse);
      expect(receivedCalls.last.mode, 'pin');
      expect(receivedCalls.last.vaultId, 'v1');

      // 4. Busy guard prevents concurrent unlock requests
      hangUnlock = Completer<void>();
      final firstUnlockFuture = server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('busy1', 'unlock_vault', {
            'password': 'wrong',
          }),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('busy2', 'unlock_vault', {
            'password': 'wrong',
          }),
        ),
      );
      final busyReply = await client.decryptServerEnvelope(sent.last);
      expect(busyReply['ok'], isFalse);
      expect(busyReply['code'], 'UNLOCK_BUSY');
      hangUnlock.complete();
      await firstUnlockFuture;
      hangUnlock = null;

      // 5. 5 consecutive INVALID_PASSWORD failures trigger 30s cooldown
      for (var i = 0; i < 3; i++) {
        await server.handleIncomingMessage(
          1,
          jsonEncode(
            await client.buildEncryptedRpc('fail-$i', 'unlock_vault', {
              'password': 'wrong',
            }),
          ),
        );
        final r = await client.decryptServerEnvelope(sent.last);
        expect(r['ok'], isFalse);
        expect(r['code'], 'INVALID_PASSWORD');
      }
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('fail-5th', 'unlock_vault', {
            'password': 'wrong',
          }),
        ),
      );
      final rateLimitReply = await client.decryptServerEnvelope(sent.last);
      expect(rateLimitReply['ok'], isFalse);
      expect(rateLimitReply['code'], 'UNLOCK_RATE_LIMITED');
      expect(rateLimitReply['data']['retryAfterSeconds'], 30);

      // Status reports active cooldown seconds
      now = now.add(const Duration(seconds: 10));
      await server.handleIncomingMessage(
        1,
        jsonEncode(await client.buildEncryptedRpc('st2', 'status')),
      );
      final stCooldown = await client.decryptServerEnvelope(sent.last);
      expect(stCooldown['data']['unlockCooldownSeconds'], 20);

      // Even correct password is rejected during cooldown
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('cool-try', 'unlock_vault', {
            'password': '  Master Space#1  ',
          }),
        ),
      );
      final blockedReply = await client.decryptServerEnvelope(sent.last);
      expect(blockedReply['ok'], isFalse);
      expect(blockedReply['code'], 'UNLOCK_RATE_LIMITED');
      expect(blockedReply['data']['retryAfterSeconds'], 20);

      // After cooldown expires, exact password (preserving spaces) unlocks
      now = now.add(const Duration(seconds: 21));
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('ok-unlock', 'unlock_vault', {
            'vaultId': 'v1',
            'password': '  Master Space#1  ',
          }),
        ),
      );
      final okReply = await client.decryptServerEnvelope(sent.last);
      expect(okReply['ok'], isTrue);
      expect(okReply['data']['unlocked'], isTrue);
      expect(okReply['data']['vaultId'], 'v1');
      expect(okReply['data']['itemCount'], 1);

      // Credentials are immediately queryable and readable
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('q-after', 'query_credentials', {
            'url': 'https://github.com/login',
          }),
        ),
      );
      final qAfter = await client.decryptServerEnvelope(sent.last);
      expect(qAfter['ok'], isTrue);
      expect(qAfter['data']['unlocked'], isTrue);
      expect((qAfter['data']['items'] as List).length, 1);

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('g-after', 'get_credential', {
            'itemId': 'gh-unlock',
            'url': 'https://github.com/login',
          }),
        ),
      );
      final gAfter = await client.decryptServerEnvelope(sent.last);
      expect(gAfter['ok'], isTrue);
      expect(gAfter['data']['password'], 'UnlockWorks#2026');

      // Already unlocked returns ok: true, alreadyUnlocked: true
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('repeat', 'unlock_vault', {
            'password': '',
          }),
        ),
      );
      final repeatReply = await client.decryptServerEnvelope(sent.last);
      expect(repeatReply['ok'], isTrue);
      expect(repeatReply['data']['alreadyUnlocked'], isTrue);
    });

    test('VaultSessionNotifier.unlockFromBrowserIpc unlocks a real vault end-to-end',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final tmpDir = await Directory.systemTemp.createTemp('vp_ipc_unlock_');
      final ks = _InMemoryBrowserKeyStore();
      final repo = VaultRepository(
        keyStore: ks,
        rootDirProvider: () async => tmpDir,
      );
      try {
        // 1. Before any vault exists -> NO_VAULT
        final emptyContainer = ProviderContainer(
          overrides: [
            settingsProvider.overrideWith(() => _TestUnlockSettingsNotifier()),
            vaultSessionProvider.overrideWith(
              () => VaultSessionNotifier(repository: repo),
            ),
          ],
        );
        final emptyNotifier =
            emptyContainer.read(vaultSessionProvider.notifier);
        for (var i = 0; i < 40; i++) {
          if (emptyContainer.read(vaultSessionProvider).phase ==
              VaultScreenPhase.onboarding) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        final noVaultRes = await emptyNotifier.unlockFromBrowserIpc(
          password: 'any',
        );
        expect(noVaultRes.ok, isFalse);
        expect(noVaultRes.code, 'NO_VAULT');
        emptyContainer.dispose();

        // 2. Create a vault and lock it
        final created = await repo.createVault(
          name: '测试保险库',
          masterPassword: '  IpcMaster#2026  ',
        );
        VaultCrypto.zeroize(created.dek);
        repo.closeAllStores();

        final container = ProviderContainer(
          overrides: [
            settingsProvider.overrideWith(() => _TestUnlockSettingsNotifier()),
            vaultSessionProvider.overrideWith(
              () => VaultSessionNotifier(repository: repo),
            ),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(vaultSessionProvider.notifier);
        for (var i = 0; i < 40; i++) {
          if (container.read(vaultSessionProvider).phase ==
                  VaultScreenPhase.locked &&
              container.read(vaultSessionProvider).vaults.isNotEmpty) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        expect(
          container.read(vaultSessionProvider).phase,
          VaultScreenPhase.locked,
        );

        // Missing vaultId -> VAULT_NOT_FOUND
        final missingRes = await notifier.unlockFromBrowserIpc(
          vaultId: 'does-not-exist',
          password: '  IpcMaster#2026  ',
        );
        expect(missingRes.ok, isFalse);
        expect(missingRes.code, 'VAULT_NOT_FOUND');

        // Wrong password -> INVALID_PASSWORD
        final badRes = await notifier.unlockFromBrowserIpc(
          vaultId: created.summary.id,
          password: 'IpcMaster#2026', // trimmed -> mismatch!
        );
        expect(badRes.ok, isFalse);
        expect(badRes.code, 'INVALID_PASSWORD');
        expect(
          container.read(vaultSessionProvider).phase,
          VaultScreenPhase.locked,
        );

        // Correct exact password -> unlocks session
        final okRes = await notifier.unlockFromBrowserIpc(
          vaultId: created.summary.id,
          password: '  IpcMaster#2026  ',
        );
        expect(okRes.ok, isTrue);
        expect(okRes.vaultId, created.summary.id);
        expect(
          container.read(vaultSessionProvider).phase,
          VaultScreenPhase.unlocked,
        );

        // Repeat call -> alreadyUnlocked: true
        final repeatRes = await notifier.unlockFromBrowserIpc(
          vaultId: created.summary.id,
          password: 'ignored',
        );
        expect(repeatRes.ok, isTrue);
        expect(repeatRes.alreadyUnlocked, isTrue);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test('audit regressions: S1 per-vault cooldown isolation, S2 password length cap, B1 monotonic txSeq under concurrency, B4 PIN/IO exclusion',
        () async {
      final sent = <Map<String, dynamic>>[];
      var pairedStorage = <PairedBrowserClient>[];
      PendingBrowserPairing? pending;
      const vaultAUnlocked = true;
      var vaultBUnlocked = false;
      var now = DateTime.utc(2026, 12, 20, 4, 0, 0);
      var unlockCallCount = 0;
      Completer<void>? slowUnlock;

      final server = BrowserIpcServer(
        sendRaw: (_, raw) async {
          sent.add(jsonDecode(raw) as Map<String, dynamic>);
        },
        loadPairedClients: () async => pairedStorage,
        savePairedClients: (list) async => pairedStorage = list,
        isVaultUnlocked: () => true,
        getActiveItems: () => const [],
        getVaults: () => [
          const BrowserIpcVaultInfo(
            id: 'vault-a',
            name: 'A',
            unlocked: vaultAUnlocked,
            canUsePin: false,
          ),
          BrowserIpcVaultInfo(
            id: 'vault-b',
            name: 'B',
            unlocked: vaultBUnlocked,
            canUsePin: true,
          ),
        ],
        getSelectedVaultId: () => 'vault-b',
        getVaultPhase: () => 'unlocked',
        onUnlockRequested: ({
          String? vaultId,
          required String password,
          required String mode,
        }) async {
          unlockCallCount++;
          if (slowUnlock != null) {
            await slowUnlock.future;
          }
          if (password == 'io-error') {
            return BrowserIpcUnlockResult(
              ok: false,
              code: 'UNLOCK_IO_ERROR',
              error: '数据库文件不存在',
              vaultId: vaultId,
            );
          }
          if (mode == 'pin') {
            return BrowserIpcUnlockResult(
              ok: false,
              code: 'INVALID_PASSWORD',
              error: 'PIN 不正确',
              vaultId: vaultId,
              canUsePin: true,
            );
          }
          if (vaultId == 'vault-b' && password == 'correct-b') {
            vaultBUnlocked = true;
            return const BrowserIpcUnlockResult(ok: true, vaultId: 'vault-b');
          }
          return BrowserIpcUnlockResult(
            ok: false,
            code: 'INVALID_PASSWORD',
            error: '主密码不正确',
            vaultId: vaultId,
          );
        },
        onPendingPairingChanged: (p) => pending = p,
        onPairedClientsChanged: (_) {},
        onSaveCredentialRequested: ({
          required String url,
          required String title,
          required String username,
          required String password,
        }) {},
        nowProvider: () => now,
      );
      await server.init();

      final client = _TestIpcClient(
        clientId: 'ext-audit-reg',
        clientName: 'Chrome',
        origin: 'chrome-extension://abcdefghijklmnopabcdefghijklmnop',
      );
      await server.handleIncomingMessage(1, jsonEncode(await client.buildHello()));
      final pairReq = sent.last;
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildPairConfirm(
            serverPubB64: pairReq['serverPubKey'] as String,
            serverNonceB64: pairReq['serverNonce'] as String,
            code: pending!.pairingCode,
          ),
        ),
      );
      sent.clear();

      // S2: Oversized password rejected before invoking callback
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('too-long', 'unlock_vault', {
            'vaultId': 'vault-b',
            'password': 'x' * (BrowserIpcServer.maxUnlockPasswordLength + 1),
          }),
        ),
      );
      final tooLongReply = await client.decryptServerEnvelope(sent.last);
      expect(tooLongReply['ok'], isFalse);
      expect(tooLongReply['code'], 'PASSWORD_TOO_LONG');
      expect(unlockCallCount, 0);

      // SEC-07: PIN failures ARE included in per-vault rate limiting/cooldown;
      // UNLOCK_IO_ERROR still does not trigger cooldown.
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('io-fail', 'unlock_vault', {
            'vaultId': 'vault-b',
            'password': 'io-error',
            'mode': 'password',
          }),
        ),
      );
      expect((await client.decryptServerEnvelope(sent.last))['code'], 'UNLOCK_IO_ERROR');

      for (var i = 0; i < 5; i++) {
        await server.handleIncomingMessage(
          1,
          jsonEncode(
            await client.buildEncryptedRpc('pin-fail-$i', 'unlock_vault', {
              'vaultId': 'vault-b',
              'password': '0000',
              'mode': 'pin',
            }),
          ),
        );
        final r = await client.decryptServerEnvelope(sent.last);
        expect(
          r['code'],
          i == 4 ? 'UNLOCK_RATE_LIMITED' : 'INVALID_PASSWORD',
        );
      }
      now = now.add(const Duration(seconds: 31));

      // S1: Trigger 5 master-password failures on vault-b -> cooldown
      for (var i = 0; i < 5; i++) {
        await server.handleIncomingMessage(
          1,
          jsonEncode(
            await client.buildEncryptedRpc('b-fail-$i', 'unlock_vault', {
              'vaultId': 'vault-b',
              'password': 'wrong-$i',
              'mode': 'password',
            }),
          ),
        );
        final r = await client.decryptServerEnvelope(sent.last);
        expect(
          r['code'],
          i == 4 ? 'UNLOCK_RATE_LIMITED' : 'INVALID_PASSWORD',
        );
      }

      // Calling unlock_vault on already-unlocked vault-a OR vaultId: null must NOT clear vault-b cooldown
      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('a-already', 'unlock_vault', {
            'vaultId': 'vault-a',
            'password': '',
          }),
        ),
      );
      expect((await client.decryptServerEnvelope(sent.last))['data']['alreadyUnlocked'], isTrue);

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('null-already', 'unlock_vault', {
            'password': '',
          }),
        ),
      );
      expect((await client.decryptServerEnvelope(sent.last))['data']['alreadyUnlocked'], isTrue);

      // status still reports vault-b cooldown & retrying vault-b is still rate limited
      await server.handleIncomingMessage(
        1,
        jsonEncode(await client.buildEncryptedRpc('st-cool', 'status')),
      );
      final stCool = await client.decryptServerEnvelope(sent.last);
      final vaultsList = (stCool['data']['vaults'] as List).cast<Map<String, dynamic>>();
      final vaultBStatus = vaultsList.firstWhere((v) => v['id'] == 'vault-b');
      expect(vaultBStatus['unlockCooldownSeconds'], 30);

      await server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('b-still-blocked', 'unlock_vault', {
            'vaultId': 'vault-b',
            'password': 'correct-b',
            'mode': 'password',
          }),
        ),
      );
      expect((await client.decryptServerEnvelope(sent.last))['code'], 'UNLOCK_RATE_LIMITED');

      // B1: After cooldown expires, concurrent unlock_vault + generate_password produce strict monotonic s2c seq
      now = now.add(const Duration(seconds: 31));
      sent.clear();
      slowUnlock = Completer<void>();
      final f1 = server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('conc-unlock', 'unlock_vault', {
            'vaultId': 'vault-b',
            'password': 'correct-b',
          }),
        ),
      );
      final f2 = server.handleIncomingMessage(
        1,
        jsonEncode(
          await client.buildEncryptedRpc('conc-gen', 'generate_password', {
            'length': 16,
          }),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      slowUnlock.complete();
      await Future.wait([f1, f2]);
      slowUnlock = null;

      expect(sent.length, 2);
      final seqs = sent.map((m) => m['seq'] as int).toList();
      expect(seqs[1], seqs[0] + 1);
      final dec0 = await client.decryptServerEnvelope(sent[0]);
      final dec1 = await client.decryptServerEnvelope(sent[1]);
      expect(dec0['ok'], isTrue);
      expect(dec1['ok'], isTrue);
      expect({dec0['id'], dec1['id']}, {'conc-unlock', 'conc-gen'});
    });
  });
}
