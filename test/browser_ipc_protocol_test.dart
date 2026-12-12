import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/ipc/browser_extension_registrar.dart';
import 'package:vaultpass/core/ipc/browser_ipc_protocol.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/totp/totp_service.dart';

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

      // 2. Disconnecting conn 11 must not wipe active pairing from conn 12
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
      expect(pending?.connectionId, 12);

      await server.handleDisconnected(11);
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
  });
}
