import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../crypto/vault_crypto.dart';
import '../models/vault_models.dart';
import '../security/password_generator.dart';
import '../totp/totp_service.dart';

/// Persisted trusted browser client paired via 6-digit code + X25519.
class PairedBrowserClient {
  const PairedBrowserClient({
    required this.clientId,
    required this.clientName,
    required this.origin,
    required this.pairingSecretBase64,
    required this.pairedAt,
  });

  final String clientId;
  final String clientName;
  final String origin;
  final String pairingSecretBase64;
  final DateTime pairedAt;

  Map<String, dynamic> toJson() => {
        'clientId': clientId,
        'clientName': clientName,
        'origin': origin,
        'pairingSecretBase64': pairingSecretBase64,
        'pairedAt': pairedAt.toUtc().toIso8601String(),
      };

  factory PairedBrowserClient.fromJson(Map<String, dynamic> json) =>
      PairedBrowserClient(
        clientId: json['clientId'] as String? ?? '',
        clientName: json['clientName'] as String? ?? 'VaultPass Extension',
        origin: json['origin'] as String? ?? '',
        pairingSecretBase64: json['pairingSecretBase64'] as String? ?? '',
        // Display-only UI metadata; does not participate in crypto auth or replay checks.
        pairedAt:
            DateTime.tryParse(json['pairedAt'] as String? ?? '')?.toUtc() ??
                DateTime.now().toUtc(),
      );
}

/// Active 6-digit pairing challenge waiting to be typed into the browser extension.
class PendingBrowserPairing {
  const PendingBrowserPairing({
    required this.connectionId,
    required this.clientId,
    required this.clientName,
    required this.origin,
    required this.pairingCode,
    required this.expiresAt,
    required this.remainingAttempts,
  });

  final int connectionId;
  final String clientId;
  final String clientName;
  final String origin;
  final String pairingCode;
  final DateTime expiresAt;
  final int remainingAttempts;

  String get formattedCode => pairingCode.length == 6
      ? '${pairingCode.substring(0, 3)} ${pairingCode.substring(3)}'
      : pairingCode;
}

class _IpcSessionState {
  _IpcSessionState({
    required this.connectionId,
  });

  final int connectionId;
  String? clientId;
  Uint8List? sessionKey;
  int sessionEpoch = 0;
  int lastRxSeq = 0;
  int txSeq = 0;
  bool disposed = false;
  Future<void> rxQueue = Future.value();
  Future<void> txQueue = Future.value();

  // Ephemeral pairing challenge state
  String? pendingClientName;
  String? pendingOrigin;
  String? pendingCode;
  Uint8List? pendingPairKey;
  Uint8List? pendingPairingSecret;
  Uint8List? pendingSessionKey;
  Uint8List? pendingServerNonce;
  DateTime? pendingExpiresAt;
  int remainingAttempts = 3;

  void clearPending() {
    pendingCode = null;
    pendingExpiresAt = null;
    if (pendingPairKey != null) {
      VaultCrypto.zeroize(pendingPairKey!);
      pendingPairKey = null;
    }
    if (pendingPairingSecret != null) {
      VaultCrypto.zeroize(pendingPairingSecret!);
      pendingPairingSecret = null;
    }
    if (pendingSessionKey != null) {
      VaultCrypto.zeroize(pendingSessionKey!);
      pendingSessionKey = null;
    }
    if (pendingServerNonce != null) {
      VaultCrypto.zeroize(pendingServerNonce!);
      pendingServerNonce = null;
    }
  }

  void dispose() {
    disposed = true;
    clearPending();
    sessionEpoch++;
    if (sessionKey != null) {
      VaultCrypto.zeroize(sessionKey!);
      sessionKey = null;
    }
  }
}

/// Summary metadata about a desktop vault exposed over encrypted IPC status.
class BrowserIpcVaultInfo {
  const BrowserIpcVaultInfo({
    required this.id,
    required this.name,
    this.unlocked = false,
    this.canUsePin = false,
  });

  final String id;
  final String name;
  final bool unlocked;
  final bool canUsePin;

  Map<String, dynamic> toJson({int? unlockCooldownSeconds}) => {
        'id': id,
        'name': name,
        'unlocked': unlocked,
        'canUsePin': canUsePin,
        if (unlockCooldownSeconds != null && unlockCooldownSeconds > 0)
          'unlockCooldownSeconds': unlockCooldownSeconds,
      };
}

/// Result returned by the desktop unlock callback invoked via `unlock_vault`.
class BrowserIpcUnlockResult {
  const BrowserIpcUnlockResult({
    required this.ok,
    this.code,
    this.error,
    this.alreadyUnlocked = false,
    this.vaultId,
    this.canUsePin,
  });

  final bool ok;
  final String? code;
  final String? error;
  final bool alreadyUnlocked;
  final String? vaultId;
  final bool? canUsePin;
}

/// Cryptographic X25519 + HKDF-SHA256 + AES-256-GCM desktop IPC protocol handler.
/// Decoupled from Win32 pipe transport so all security properties are unit-testable.
class BrowserIpcServer {
  BrowserIpcServer({
    required this.sendRaw,
    required this.loadPairedClients,
    required this.savePairedClients,
    required this.isVaultUnlocked,
    required this.getActiveItems,
    required this.onPendingPairingChanged,
    required this.onPairedClientsChanged,
    required this.onSaveCredentialRequested,
    this.getVaults,
    this.getSelectedVaultId,
    this.getVaultPhase,
    this.onUnlockRequested,
    DateTime Function()? nowProvider,
  }) : _now = nowProvider ?? DateTime.now;

  static const int maxConsecutiveUnlockFailures = 5;
  static const Duration unlockCooldownDuration = Duration(seconds: 30);
  static const int maxUnlockPasswordLength = 1024;

  final Future<void> Function(int connectionId, String payload) sendRaw;
  final Future<List<PairedBrowserClient>> Function() loadPairedClients;
  final Future<void> Function(List<PairedBrowserClient> clients)
      savePairedClients;
  final bool Function() isVaultUnlocked;
  final List<VaultItem> Function() getActiveItems;
  final void Function(PendingBrowserPairing? pairing) onPendingPairingChanged;
  final void Function(List<PairedBrowserClient> clients) onPairedClientsChanged;
  final void Function({
    required String url,
    required String title,
    required String username,
    required String password,
  }) onSaveCredentialRequested;
  final List<BrowserIpcVaultInfo> Function()? getVaults;
  final String? Function()? getSelectedVaultId;
  final String Function()? getVaultPhase;
  final Future<BrowserIpcUnlockResult> Function({
    String? vaultId,
    required String password,
    required String mode,
  })? onUnlockRequested;
  final DateTime Function() _now;

  static final X25519 _x25519 = X25519();
  static final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final Hmac _hmac = Hmac.sha256();
  static final Random _secureRandom = Random.secure();

  final Map<int, _IpcSessionState> _sessions = {};
  List<PairedBrowserClient> _pairedCache = const [];
  bool _cacheLoaded = false;
  int? _activePairingConnectionId;
  bool _unlockInFlight = false;
  final Map<String, int> _failedPasswordAttemptsByVault = {};
  final Map<String, DateTime> _passwordCooldownUntilByVault = {};

  String _cooldownKey(String? targetVaultId) {
    final trimmed = targetVaultId?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    final selected = getSelectedVaultId?.call()?.trim();
    if (selected != null && selected.isNotEmpty) return selected;
    return '__default__';
  }

  int _remainingCooldownSeconds(String key, DateTime nowUtc) {
    final until = _passwordCooldownUntilByVault[key];
    if (until == null) return 0;
    if (nowUtc.isBefore(until)) {
      final remMs = until.difference(nowUtc).inMilliseconds;
      return (remMs / 1000).ceil();
    }
    _passwordCooldownUntilByVault.remove(key);
    _failedPasswordAttemptsByVault.remove(key);
    return 0;
  }

  void _clearCooldownForKey(String key) {
    _passwordCooldownUntilByVault.remove(key);
    _failedPasswordAttemptsByVault.remove(key);
  }

  Future<T> _runOnRxQueue<T>(
    _IpcSessionState session,
    Future<T> Function() action,
  ) {
    final completer = Completer<T>();
    final prev = session.rxQueue;
    session.rxQueue = prev.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> init() async {
    await _ensurePairedLoaded();
    onPairedClientsChanged(_pairedCache);
  }

  Future<void> _ensurePairedLoaded() async {
    if (_cacheLoaded) return;
    _pairedCache = await loadPairedClients();
    _cacheLoaded = true;
  }

  List<PairedBrowserClient> get pairedClients => List.unmodifiable(_pairedCache);

  Future<void> revokeClient(String clientId) async {
    await _ensurePairedLoaded();
    _pairedCache = _pairedCache.where((c) => c.clientId != clientId).toList();
    await savePairedClients(_pairedCache);
    onPairedClientsChanged(_pairedCache);

    final toDrop = _sessions.values
        .where((s) => s.clientId == clientId)
        .map((s) => s.connectionId)
        .toList();
    for (final cid in toDrop) {
      await handleDisconnected(cid);
    }
  }

  Future<void> rejectPendingPairing(int connectionId) async {
    final s = _sessions[connectionId];
    if (s == null) {
      if (_activePairingConnectionId == connectionId) {
        _activePairingConnectionId = null;
        onPendingPairingChanged(null);
      }
      return;
    }
    final wasActive =
        _activePairingConnectionId == connectionId && s.pendingCode != null;
    s.clearPending();
    if (wasActive) {
      _activePairingConnectionId = null;
      onPendingPairingChanged(null);
    }
    await _sendJson(connectionId, {
      'type': 'error',
      'code': 'PAIR_REJECTED',
      'message': '用户已在桌面端取消配对',
    });
  }

  Future<void> handleDisconnected(int connectionId) async {
    final removed = _sessions.remove(connectionId);
    if (removed != null) {
      final wasPending = removed.pendingCode != null &&
          _activePairingConnectionId == connectionId;
      removed.dispose();
      if (wasPending) {
        _activePairingConnectionId = null;
        onPendingPairingChanged(null);
      }
    }
  }

  Future<void> handleIncomingMessage(int connectionId, String rawJson) async {
    final Map<String, dynamic> msg;
    try {
      msg = jsonDecode(rawJson) as Map<String, dynamic>;
    } catch (_) {
      // T1 Fail-Closed IPC boundary: reject malformed Named Pipe JSON without crashing loop.
      await _sendJson(connectionId, {
        'type': 'error',
        'code': 'BAD_JSON',
        'message': '无效的 IPC JSON 消息',
      });
      return;
    }

    final String type;
    try {
      type = msg['type'] as String? ?? '';
    } on TypeError {
      await _sendJson(connectionId, {
        'type': 'error',
        'code': 'BAD_JSON',
        'message': 'IPC 消息字段类型无效',
      });
      return;
    }
    final session = _sessions.putIfAbsent(
      connectionId,
      () => _IpcSessionState(connectionId: connectionId),
    );

    try {
      switch (type) {
        case 'hello':
          await _runOnRxQueue(session, () => _handleHello(session, msg));
        case 'pair_confirm':
          await _runOnRxQueue(session, () => _handlePairConfirm(session, msg));
        case 'enc':
          await _handleEncryptedRpc(session, msg);
        default:
          await _sendJson(connectionId, {
            'type': 'error',
            'code': 'UNKNOWN_TYPE',
            'message': '未知 IPC 消息类型',
          });
      }
    } on TypeError {
      await _sendJson(connectionId, {
        'type': 'error',
        'code': 'BAD_JSON',
        'message': 'IPC 消息字段类型无效',
      });
    }
  }

  Future<void> _handleHello(
    _IpcSessionState session,
    Map<String, dynamic> msg,
  ) async {
    await _ensurePairedLoaded();
    final clientId = (msg['clientId'] as String? ?? '').trim();
    final clientName = (msg['clientName'] as String? ?? 'VaultPass Browser').trim();
    final origin = (msg['origin'] as String? ?? '').trim();
    final clientPubB64 = (msg['clientPubKey'] as String? ?? '').trim();

    if (clientId.isEmpty || clientPubB64.isEmpty) {
      await _sendJson(session.connectionId, {
        'type': 'error',
        'code': 'INVALID_HELLO',
        'message': '缺少 clientId 或 clientPubKey',
      });
      return;
    }

    final Uint8List clientPubBytes;
    try {
      clientPubBytes = Uint8List.fromList(base64Decode(clientPubB64));
      if (clientPubBytes.length != 32) {
        throw const FormatException('Invalid X25519 public key length');
      }
    } catch (_) {
      // T1 Fail-Closed IPC boundary: return explicit key error frame.
      await _sendJson(session.connectionId, {
        'type': 'error',
        'code': 'INVALID_PUBKEY',
        'message': 'X25519 公钥格式无效',
      });
      return;
    }

    session.clearPending();
    session.sessionEpoch++;
    if (session.sessionKey != null) {
      VaultCrypto.zeroize(session.sessionKey!);
      session.sessionKey = null;
    }
    session.lastRxSeq = 0;
    session.txSeq = 0;
    session.clientId = clientId;

    final authProofB64 = (msg['authProof'] as String? ?? '').trim();
    final clientNonceB64 = (msg['clientNonce'] as String? ?? '').trim();

    final serverKeyPair = await _x25519.newKeyPair();
    final serverPub = await serverKeyPair.extractPublicKey();
    final serverPubBytes = Uint8List.fromList(serverPub.bytes);
    final serverNonce = VaultCrypto.generateRandomBytes(16);

    final sharedSecret = await _x25519.sharedSecretKey(
      keyPair: serverKeyPair,
      remotePublicKey: SimplePublicKey(clientPubBytes, type: KeyPairType.x25519),
    );
    final sharedBytes = Uint8List.fromList(await sharedSecret.extractBytes());
    if (sharedBytes.every((b) => b == 0)) {
      VaultCrypto.zeroize(sharedBytes);
      await _sendJson(session.connectionId, {
        'type': 'error',
        'code': 'INVALID_PUBKEY',
        'message': 'X25519 公钥无效（低阶全零共享密钥）',
      });
      return;
    }

    try {
      if (authProofB64.isNotEmpty) {
        // Reconnect flow for an already-paired browser client.
        final existing =
            _pairedCache.where((c) => c.clientId == clientId).firstOrNull;
        if (existing == null) {
          await _sendJson(session.connectionId, {
            'type': 'error',
            'code': 'NOT_PAIRED',
            'message': '浏览器尚未配对或已取消授权，请重新配对',
          });
          return;
        }
        final Uint8List clientNonceBytes;
        final Uint8List authProofBytes;
        try {
          clientNonceBytes = Uint8List.fromList(base64Decode(clientNonceB64));
          authProofBytes = Uint8List.fromList(base64Decode(authProofB64));
          if (clientNonceBytes.length != 16 || authProofBytes.length != 32) {
            throw const FormatException('Bad nonce/mac length');
          }
        } catch (_) {
          // T1 Fail-Closed IPC boundary: return explicit auth format error frame.
          await _sendJson(session.connectionId, {
            'type': 'error',
            'code': 'AUTH_FAILED',
            'message': '重连认证格式无效',
          });
          return;
        }

        final pairingSecret = Uint8List.fromList(
          base64Decode(existing.pairingSecretBase64),
        );
        try {
          final expectedAuth = await _hmacMac(
            pairingSecret,
            'hello|$clientId|$clientPubB64|$clientNonceB64',
          );
          if (!_constantTimeEquals(expectedAuth, authProofBytes)) {
            await _sendJson(session.connectionId, {
              'type': 'error',
              'code': 'AUTH_FAILED',
              'message': '浏览器身份签名校验失败',
            });
            return;
          }

          final salt = Uint8List.fromList([...clientNonceBytes, ...serverNonce]);
          session.sessionKey = await _hkdfDerive(
            sharedBytes,
            salt: salt,
            info: 'vaultpass-session-v2|$clientId',
          );
          final serverPubB64 = base64Encode(serverPubBytes);
          final serverNonceB64 = base64Encode(serverNonce);
          final serverProof = await _hmacMac(
            pairingSecret,
            'hello_ok|$clientId|$serverPubB64|$serverNonceB64',
          );
          await _sendJson(session.connectionId, {
            'type': 'hello_ok',
            'serverPubKey': serverPubB64,
            'serverNonce': serverNonceB64,
            'serverProof': base64Encode(serverProof),
          });
        } finally {
          VaultCrypto.zeroize(pairingSecret);
        }
        return;
      }

      // First-time 6-digit pairing challenge.
      // Reject concurrent unauthenticated pairing hijacks while another active
      // connection has a non-expired pairing dialog open on the desktop.
      final activePairCid = _activePairingConnectionId;
      if (activePairCid != null && activePairCid != session.connectionId) {
        final activePairSession = _sessions[activePairCid];
        final activeExpires = activePairSession?.pendingExpiresAt;
        if (activePairSession != null &&
            !activePairSession.disposed &&
            activePairSession.pendingCode != null &&
            activeExpires != null &&
            !_now().toUtc().isAfter(activeExpires)) {
          await _sendJson(session.connectionId, {
            'type': 'error',
            'code': 'PAIR_BUSY',
            'message': '桌面端已有正在进行的配对请求，请先完成或取消当前配对',
          });
          return;
        }
        activePairSession?.clearPending();
        _activePairingConnectionId = null;
      }

      final code = _generate6DigitCode();
      final expiresAt = _now().toUtc().add(const Duration(minutes: 2));

      final pairKey = await _hkdfDerive(
        sharedBytes,
        salt: serverNonce,
        info: 'vaultpass-pair-v1',
      );
      final pairingSecret = await _hkdfDerive(
        sharedBytes,
        salt: serverNonce,
        info: 'vaultpass-pairing-secret-v1|$code',
      );
      final sessionKey = await _hkdfDerive(
        sharedBytes,
        salt: serverNonce,
        info: 'vaultpass-session-v1|$clientId',
      );
      if (session.disposed || _sessions[session.connectionId] != session) {
        VaultCrypto.zeroize(pairKey);
        VaultCrypto.zeroize(pairingSecret);
        VaultCrypto.zeroize(sessionKey);
        return;
      }
      session.pendingClientName = clientName;
      session.pendingOrigin = origin;
      session.pendingCode = code;
      session.pendingExpiresAt = expiresAt;
      session.remainingAttempts = 3;
      session.pendingServerNonce = Uint8List.fromList(serverNonce);
      session.pendingPairKey = pairKey;
      session.pendingPairingSecret = pairingSecret;
      session.pendingSessionKey = sessionKey;

      _activePairingConnectionId = session.connectionId;
      onPendingPairingChanged(
        PendingBrowserPairing(
          connectionId: session.connectionId,
          clientId: clientId,
          clientName: clientName,
          origin: origin,
          pairingCode: code,
          expiresAt: expiresAt,
          remainingAttempts: 3,
        ),
      );

      await _sendJson(session.connectionId, {
        'type': 'pair_required',
        'serverPubKey': base64Encode(serverPubBytes),
        'serverNonce': base64Encode(serverNonce),
      });
    } finally {
      VaultCrypto.zeroize(sharedBytes);
    }
  }

  Future<void> _handlePairConfirm(
    _IpcSessionState session,
    Map<String, dynamic> msg,
  ) async {
    final clientId = (msg['clientId'] as String? ?? '').trim();
    final proofB64 = (msg['proof'] as String? ?? '').trim();
    final code = session.pendingCode;
    final pairKey = session.pendingPairKey;
    final expires = session.pendingExpiresAt;

    if (code == null ||
        pairKey == null ||
        expires == null ||
        session.clientId != clientId) {
      await _sendJson(session.connectionId, {
        'type': 'error',
        'code': 'NO_PENDING_PAIR',
        'message': '没有等待验证的配对会话',
      });
      return;
    }

    if (_now().toUtc().isAfter(expires)) {
      session.clearPending();
      if (_activePairingConnectionId == session.connectionId) {
        _activePairingConnectionId = null;
        onPendingPairingChanged(null);
      }
      await _sendJson(session.connectionId, {
        'type': 'error',
        'code': 'PAIR_EXPIRED',
        'message': '配对验证码已过期，请重新发起配对',
      });
      return;
    }

    Uint8List? proofBytes;
    try {
      proofBytes = Uint8List.fromList(base64Decode(proofB64));
    } catch (_) {
      // T1 Fail-Closed IPC boundary: treat invalid Base64 proof as mismatch -> attempt counter.
      proofBytes = null;
    }

    final expected = await _hmacMac(pairKey, 'pair|$clientId|$code');
    if (session.disposed || _sessions[session.connectionId] != session) return;
    final matched =
        proofBytes != null && _constantTimeEquals(expected, proofBytes);

    if (!matched) {
      session.remainingAttempts--;
      if (session.remainingAttempts <= 0) {
        session.clearPending();
        if (_activePairingConnectionId == session.connectionId) {
          _activePairingConnectionId = null;
          onPendingPairingChanged(null);
        }
        await _sendJson(session.connectionId, {
          'type': 'error',
          'code': 'PAIR_LOCKED',
          'message': '配对码错误次数过多，请重新发起配对',
        });
      } else {
        _activePairingConnectionId = session.connectionId;
        onPendingPairingChanged(
          PendingBrowserPairing(
            connectionId: session.connectionId,
            clientId: clientId,
            clientName: session.pendingClientName ?? 'Browser',
            origin: session.pendingOrigin ?? '',
            pairingCode: code,
            expiresAt: expires,
            remainingAttempts: session.remainingAttempts,
          ),
        );
        await _sendJson(session.connectionId, {
          'type': 'error',
          'code': 'PAIR_BAD_CODE',
          'message': '配对码不正确（剩余 ${session.remainingAttempts} 次机会）',
        });
      }
      return;
    }

    final pairingSecret = Uint8List.fromList(session.pendingPairingSecret!);
    final sessionKey = Uint8List.fromList(session.pendingSessionKey!);
    final serverNonceB64 = base64Encode(session.pendingServerNonce!);
    final clientName = session.pendingClientName ?? 'VaultPass Extension';
    final origin = session.pendingOrigin ?? '';

    session.clearPending();
    if (_activePairingConnectionId == session.connectionId) {
      _activePairingConnectionId = null;
      onPendingPairingChanged(null);
    }
    session.sessionEpoch++;
    session.sessionKey = sessionKey;
    session.lastRxSeq = 0;
    session.txSeq = 0;

    final paired = PairedBrowserClient(
      clientId: clientId,
      clientName: clientName,
      origin: origin,
      pairingSecretBase64: base64Encode(pairingSecret),
      pairedAt: _now().toUtc(),
    );
    final serverProof = await _hmacMac(
      pairingSecret,
      'pair_ok|$clientId|$serverNonceB64',
    );
    VaultCrypto.zeroize(pairingSecret);

    _pairedCache = [
      ..._pairedCache.where((c) => c.clientId != clientId),
      paired,
    ];
    await savePairedClients(_pairedCache);
    onPairedClientsChanged(_pairedCache);

    await _sendJson(session.connectionId, {
      'type': 'pair_ok',
      'serverProof': base64Encode(serverProof),
    });
  }

  Future<void> _handleEncryptedRpc(
    _IpcSessionState session,
    Map<String, dynamic> msg,
  ) async {
    final decoded = await _runOnRxQueue<
        ({
          String reqId,
          String cmd,
          Map<String, dynamic> params,
          int expectedEpoch,
        })?>(
      session,
      () async {
        final key = session.sessionKey;
        final clientId = session.clientId;
        if (key == null || clientId == null) {
          await _sendJson(session.connectionId, {
            'type': 'error',
            'code': 'UNAUTHENTICATED',
            'message': 'IPC 会话尚未完成认证握手',
          });
          return null;
        }
        final expectedEpoch = session.sessionEpoch;

        final seq = msg['seq'] as int?;
        final nonceB64 = msg['nonce'] as String? ?? '';
        final ctB64 = msg['ct'] as String? ?? '';
        final tagB64 = msg['tag'] as String? ?? '';

        if (seq == null || seq <= session.lastRxSeq) {
          await _sendJson(session.connectionId, {
            'type': 'error',
            'code': 'REPLAY_OR_BAD_SEQ',
            'message': '无效的防重放序号',
          });
          return null;
        }

        final Uint8List plainBytes;
        try {
          final aad =
              Uint8List.fromList(utf8.encode('vp-ipc:1|$clientId|c2s|$seq'));
          plainBytes = await VaultCrypto.decryptRawAesGcm(
            nonce: Uint8List.fromList(base64Decode(nonceB64)),
            ciphertext: Uint8List.fromList(base64Decode(ctB64)),
            tag: Uint8List.fromList(base64Decode(tagB64)),
            key: key,
            aad: aad,
          );
        } catch (_) {
          // T1 Fail-Closed IPC boundary: reject invalid ciphertexts/envelopes explicitly.
          await _sendJson(session.connectionId, {
            'type': 'error',
            'code': 'DECRYPT_FAILED',
            'message': 'IPC 加密载荷校验失败',
          });
          return null;
        }

        session.lastRxSeq = seq;
        final Map<String, dynamic> rpc;
        try {
          rpc = jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
        } catch (_) {
          // T1 Fail-Closed IPC boundary: return encrypted BAD_RPC error frame.
          await _sendEncrypted(
            session,
            {
              'id': '',
              'ok': false,
              'code': 'BAD_RPC',
              'error': 'RPC 载荷解析失败',
            },
            expectedEpoch: expectedEpoch,
          );
          return null;
        } finally {
          VaultCrypto.zeroize(plainBytes);
        }

        try {
          return (
            reqId: rpc['id']?.toString() ?? '',
            cmd: rpc['cmd'] as String? ?? '',
            params: rpc['params'] as Map<String, dynamic>? ?? const {},
            expectedEpoch: expectedEpoch,
          );
        } on TypeError {
          await _sendEncrypted(
            session,
            {
              'id': '',
              'ok': false,
              'code': 'BAD_RPC',
              'error': 'RPC 参数类型无效',
            },
            expectedEpoch: expectedEpoch,
          );
          return null;
        }
      },
    );

    if (decoded == null) return;

    try {
      final reply = await _dispatchRpcCommand(
        decoded.reqId,
        decoded.cmd,
        decoded.params,
      );
      await _sendEncrypted(
        session,
        reply,
        expectedEpoch: decoded.expectedEpoch,
      );
    } on TypeError {
      await _sendEncrypted(
        session,
        {
          'id': decoded.reqId,
          'ok': false,
          'code': 'BAD_RPC',
          'error': 'RPC 参数类型无效',
        },
        expectedEpoch: decoded.expectedEpoch,
      );
    }
  }

  Future<Map<String, dynamic>> _dispatchRpcCommand(
    String reqId,
    String cmd,
    Map<String, dynamic> params,
  ) async {
    switch (cmd) {
      case 'status':
        final unlocked = isVaultUnlocked();
        final phase = getVaultPhase?.call() ?? (unlocked ? 'unlocked' : 'locked');
        final vaults = getVaults?.call() ?? const <BrowserIpcVaultInfo>[];
        final selectedVaultId = getSelectedVaultId?.call();
        final nowUtc = _now().toUtc();
        final serializedVaults = vaults
            .map(
              (v) => v.toJson(
                unlockCooldownSeconds: _remainingCooldownSeconds(v.id, nowUtc),
              ),
            )
            .toList();
        final cooldownSeconds =
            _remainingCooldownSeconds(_cooldownKey(selectedVaultId), nowUtc);
        final canUnlock = onUnlockRequested != null &&
            !unlocked &&
            phase == 'locked' &&
            vaults.isNotEmpty;
        return {
          'id': reqId,
          'ok': true,
          'data': {
            'unlocked': unlocked,
            'itemCount': unlocked ? getActiveItems().length : 0,
            'phase': phase,
            'vaults': serializedVaults,
            if (selectedVaultId != null && selectedVaultId.isNotEmpty)
              'selectedVaultId': selectedVaultId,
            'canUnlock': canUnlock,
            if (cooldownSeconds > 0) 'unlockCooldownSeconds': cooldownSeconds,
          },
        };

      case 'unlock_vault':
        final unlockHandler = onUnlockRequested;
        if (unlockHandler == null) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'UNSUPPORTED',
            'error': '当前桌面端不支持从浏览器扩展直接解锁',
          };
        }
        final rawVaultId = params['vaultId'];
        if (rawVaultId != null && rawVaultId is! String) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'BAD_RPC',
            'error': 'RPC 参数类型无效',
          };
        }
        final rawPassword = params['password'];
        if (rawPassword is! String) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'BAD_RPC',
            'error': 'RPC 参数类型无效',
          };
        }
        if (rawPassword.length > maxUnlockPasswordLength) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'PASSWORD_TOO_LONG',
            'error': '密码长度超出安全上限（最多 $maxUnlockPasswordLength 个字符）',
          };
        }
        final rawMode = params['mode'];
        if (rawMode != null && rawMode is! String) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'BAD_RPC',
            'error': 'RPC 参数类型无效',
          };
        }
        final mode = (rawMode ?? 'password').trim().toLowerCase();
        if (mode != 'password' && mode != 'pin') {
          return {
            'id': reqId,
            'ok': false,
            'code': 'INVALID_MODE',
            'error': '不支持的解锁方式: $mode',
          };
        }
        final trimmedVaultId = rawVaultId?.trim();
        final targetVaultId =
            (trimmedVaultId != null && trimmedVaultId.isNotEmpty)
                ? trimmedVaultId
                : null;
        final cooldownKey = _cooldownKey(targetVaultId);
        final currentVaults =
            getVaults?.call() ?? const <BrowserIpcVaultInfo>[];
        final alreadyUnlocked = isVaultUnlocked() &&
            (targetVaultId == null ||
                currentVaults.any((v) => v.id == targetVaultId && v.unlocked));
        if (alreadyUnlocked) {
          if (targetVaultId != null) {
            _clearCooldownForKey(targetVaultId);
          } else {
            for (final v in currentVaults) {
              if (v.unlocked) {
                _clearCooldownForKey(v.id);
              }
            }
          }
          return {
            'id': reqId,
            'ok': true,
            'data': {
              'unlocked': true,
              'alreadyUnlocked': true,
              'itemCount': getActiveItems().length,
            },
          };
        }
        if (rawPassword.isEmpty) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'EMPTY_PASSWORD',
            'error': mode == 'pin' ? '请输入 PIN 码' : '请输入主密码',
          };
        }
        final nowUtc = _now().toUtc();
        final remainingSec = _remainingCooldownSeconds(cooldownKey, nowUtc);
        if (remainingSec > 0) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'UNLOCK_RATE_LIMITED',
            'error': '${mode == 'pin' ? 'PIN 码' : '密码'}错误次数过多，请 $remainingSec 秒后再试',
            'data': {'retryAfterSeconds': remainingSec},
          };
        }
        if (_unlockInFlight) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'UNLOCK_BUSY',
            'error': '正在解锁保险库，请稍候',
          };
        }
        _unlockInFlight = true;
        try {
          final result = await unlockHandler(
            vaultId: targetVaultId,
            password: rawPassword,
            mode: mode,
          );
          if (result.ok) {
            _clearCooldownForKey(cooldownKey);
            if (result.vaultId != null && result.vaultId!.isNotEmpty) {
              _clearCooldownForKey(result.vaultId!);
            }
            return {
              'id': reqId,
              'ok': true,
              'data': {
                'unlocked': true,
                'alreadyUnlocked': result.alreadyUnlocked,
                if (result.vaultId != null) 'vaultId': result.vaultId,
                'itemCount': isVaultUnlocked() ? getActiveItems().length : 0,
              },
            };
          }
          final failureCode = (result.code != null && result.code!.isNotEmpty)
              ? result.code!
              : 'UNLOCK_FAILED';
          if (failureCode == 'INVALID_PASSWORD') {
            final effectiveKey =
                (result.vaultId != null && result.vaultId!.isNotEmpty)
                    ? result.vaultId!
                    : cooldownKey;
            final nextAttempts =
                (_failedPasswordAttemptsByVault[effectiveKey] ?? 0) + 1;
            _failedPasswordAttemptsByVault[effectiveKey] = nextAttempts;
            if (nextAttempts >= maxConsecutiveUnlockFailures) {
              _passwordCooldownUntilByVault[effectiveKey] =
                  _now().toUtc().add(unlockCooldownDuration);
              return {
                'id': reqId,
                'ok': false,
                'code': 'UNLOCK_RATE_LIMITED',
                'error':
                    '${mode == 'pin' ? 'PIN 码' : '密码'}错误次数过多，请 ${unlockCooldownDuration.inSeconds} 秒后再试',
                'data': {
                  'retryAfterSeconds': unlockCooldownDuration.inSeconds,
                  if (result.canUsePin != null) 'canUsePin': result.canUsePin,
                },
              };
            }
          }
          return {
            'id': reqId,
            'ok': false,
            'code': failureCode,
            'error': result.error ?? '解锁失败，请检查主密码是否正确',
            if (result.canUsePin != null)
              'data': {'canUsePin': result.canUsePin},
          };
        } catch (_) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'UNLOCK_FAILED',
            'error': '解锁保险库时发生内部错误',
          };
        } finally {
          _unlockInFlight = false;
        }

      case 'query_credentials':
        if (!isVaultUnlocked()) {
          return {
            'id': reqId,
            'ok': true,
            'data': {'unlocked': false, 'items': const []},
          };
        }
        final url = params['url'] as String? ?? '';
        final matches = findMatchingItemsForUrl(getActiveItems(), url);
        final nowUtc = _now().toUtc();
        final serializedItems = <Map<String, dynamic>>[];
        for (final it in matches) {
          final summary = _extractItemCredentialSummary(it);
          final liveTotp = summary.totpCfg != null
              ? await _computeLiveTotp(summary.totpCfg!, nowUtc)
              : null;
          serializedItems.add({
            'id': it.id,
            'title': it.title,
            'username': summary.preferredAccount,
            'email': summary.email,
            'phone': summary.phone,
            'accountName': summary.accountName,
            'url': summary.url,
            'hasPassword': summary.hasPassword,
            'hasTotp': liveTotp != null,
            if (liveTotp != null) ...{
              'totp': liveTotp.code,
              'totpPeriod': liveTotp.period,
              'totpRemaining': liveTotp.remaining,
              'totpRemainingMs': liveTotp.remainingMs,
            },
          });
        }
        return {
          'id': reqId,
          'ok': true,
          'data': {
            'unlocked': true,
            'items': serializedItems,
          },
        };

      case 'get_credential':
        if (!isVaultUnlocked()) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'VAULT_LOCKED',
            'error': 'VaultPass 保险库已锁定，请先解锁',
          };
        }
        final itemId = params['itemId'] as String? ?? '';
        final url = params['url'] as String? ?? '';
        final item = getActiveItems().where((i) => i.id == itemId).firstOrNull;
        if (item == null || item.isDeleted || item.isArchived) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'NOT_FOUND',
            'error': '未找到指定条目',
          };
        }
        if (url.trim().isEmpty) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'MISSING_URL',
            'error': '缺少当前页面网址，拒绝返回凭据',
          };
        }
        if (!itemMatchesUrl(item, url)) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'DOMAIN_MISMATCH',
            'error': '当前页面域名与凭据域名不匹配',
          };
        }
        final summary = _extractItemCredentialSummary(item);
        final totpCfg = summary.totpCfg;
        final liveTotp = totpCfg != null
            ? await _computeLiveTotp(totpCfg, _now().toUtc())
            : null;
        return {
          'id': reqId,
          'ok': true,
          'data': {
            'id': item.id,
            'title': item.title,
            'username': summary.preferredAccount,
            'email': summary.email,
            'phone': summary.phone,
            'accountName': summary.accountName,
            'password': item.primaryPassword ?? '',
            'totp': liveTotp?.code ?? '',
            if (liveTotp != null) ...{
              'totpPeriod': liveTotp.period,
              'totpRemaining': liveTotp.remaining,
              'totpRemainingMs': liveTotp.remainingMs,
            },
          },
        };

      case 'generate_password':
        final len = (params['length'] as int? ?? 16).clamp(8, 64);
        final symbols = params['includeSymbols'] as bool? ?? true;
        final pwd = PasswordGenerator.generateRandom(
          PasswordGeneratorOptions(length: len, includeSymbols: symbols),
        );
        return {
          'id': reqId,
          'ok': true,
          'data': {'password': pwd},
        };

      case 'save_credential':
        if (!isVaultUnlocked()) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'VAULT_LOCKED',
            'error': '请先解锁 VaultPass 后再保存凭据',
          };
        }
        final url = (params['url'] as String? ?? '').trim();
        final title = (params['title'] as String? ?? '').trim();
        final username = (params['username'] as String? ?? '').trim();
        final password = params['password'] as String? ?? '';
        if (password.isEmpty) {
          return {
            'id': reqId,
            'ok': false,
            'code': 'EMPTY_PASSWORD',
            'error': '密码不能为空',
          };
        }
        onSaveCredentialRequested(
          url: url,
          title: title,
          username: username,
          password: password,
        );
        return {
          'id': reqId,
          'ok': true,
          'data': {'queued': true},
        };

      default:
        return {
          'id': reqId,
          'ok': false,
          'code': 'UNKNOWN_CMD',
          'error': '不支持的 RPC 命令: $cmd',
        };
    }
  }

  Future<void> _sendEncrypted(
    _IpcSessionState session,
    Map<String, dynamic> payload, {
    int? expectedEpoch,
  }) {
    final completer = Completer<void>();
    final prev = session.txQueue;
    session.txQueue = prev.then((_) async {
      final key = session.sessionKey;
      final clientId = session.clientId;
      if (key == null ||
          clientId == null ||
          (expectedEpoch != null && session.sessionEpoch != expectedEpoch)) {
        completer.complete();
        return;
      }

      session.txSeq++;
      final seq = session.txSeq;
      final aad = Uint8List.fromList(utf8.encode('vp-ipc:1|$clientId|s2c|$seq'));
      final plain = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
      try {
        final enc = await VaultCrypto.encryptRawAesGcm(plain, key, aad: aad);
        if (expectedEpoch != null && session.sessionEpoch != expectedEpoch) {
          completer.complete();
          return;
        }
        await _sendJson(session.connectionId, {
          'type': 'enc',
          'seq': seq,
          'nonce': base64Encode(enc.nonce),
          'ct': base64Encode(enc.ciphertext),
          'tag': base64Encode(enc.tag),
        });
        completer.complete();
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        VaultCrypto.zeroize(plain);
      }
    });
    return completer.future;
  }

  Future<void> _sendJson(int connectionId, Map<String, dynamic> map) {
    return sendRaw(connectionId, jsonEncode(map));
  }

  static final RegExp _extractHostsSplitPattern =
      RegExp(r'[\s,;，；\n\r]+');
  static final RegExp _hostCutPattern = RegExp(r'[/?#\\\s]');
  static final RegExp _digitsOnlyPattern = RegExp(r'^\d+$');
  static final RegExp _validDomainHostPattern = RegExp(r'^[a-z0-9.-]+$');
  static final Expando<List<String>> _itemHostsCache =
      Expando<List<String>>('ipcItemHosts');

  static List<String> _itemHosts(VaultItem item) {
    final cached = _itemHostsCache[item];
    if (cached != null) return cached;
    final hosts = <String>[];
    final seen = <String>{};
    for (final f in item.fields) {
      if (f.type != FieldType.url || f.value.trim().isEmpty) continue;
      for (final h in extractHosts(f.value)) {
        if (seen.add(h)) {
          hosts.add(h);
        }
      }
    }
    final frozen = List<String>.unmodifiable(hosts);
    _itemHostsCache[item] = frozen;
    return frozen;
  }

  static ({
    String preferredAccount,
    String email,
    String phone,
    String accountName,
    String url,
    bool hasPassword,
    TotpConfig? totpCfg,
  }) _extractItemCredentialSummary(VaultItem item) {
    String? email;
    String? phone;
    String? username;
    String? labelMatchedUsername;
    String? url;
    String? password;
    String? explicitTotp;
    String? fallbackOtpAuth;
    for (final f in item.fields) {
      final v = f.value.trim();
      if (v.isEmpty) continue;
      switch (f.type) {
        case FieldType.email:
          email ??= v;
        case FieldType.phone:
          phone ??= v;
        case FieldType.text:
          if (!f.isSensitive) {
            if (f.id == 'username' || f.id == 'account') {
              username ??= v;
            } else {
              final label = f.label.toLowerCase();
              if (label.contains('用户名') ||
                  label.contains('账号') ||
                  label.contains('user')) {
                labelMatchedUsername ??= v;
              }
            }
          }
        case FieldType.url:
          url ??= v;
        case FieldType.password:
          password ??= v;
        case FieldType.totp:
          explicitTotp ??= v;
        default:
          break;
      }
      if (fallbackOtpAuth == null &&
          v.toLowerCase().startsWith('otpauth://totp/')) {
        fallbackOtpAuth = v;
      }
    }
    final accountName = username ?? labelMatchedUsername ?? '';
    final preferredAccount =
        email ?? phone ?? (username ?? labelMatchedUsername ?? '');
    final totpRaw = explicitTotp ?? fallbackOtpAuth;
    final totpCfg =
        (totpRaw != null && totpRaw.isNotEmpty) ? TotpConfig.parse(totpRaw) : null;
    return (
      preferredAccount: preferredAccount,
      email: email ?? '',
      phone: phone ?? '',
      accountName: accountName,
      url: url ?? '',
      hasPassword: password != null && password.isNotEmpty,
      totpCfg: totpCfg,
    );
  }

  static List<String> extractHosts(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return const [];
    final tokens = trimmed
        .split(_extractHostsSplitPattern)
        .where((t) => t.isNotEmpty)
        .toList();
    final hosts = <String>{};
    for (final token in tokens) {
      final host = _extractSingleHost(token);
      if (host != null && host.isNotEmpty) {
        hosts.add(host);
      }
    }
    if (hosts.isEmpty) {
      final fallback = _extractSingleHost(trimmed);
      if (fallback != null && fallback.isNotEmpty) {
        hosts.add(fallback);
      }
    }
    return hosts.toList();
  }

  static String? extractHost(String rawUrl) {
    final list = extractHosts(rawUrl);
    return list.isEmpty ? null : list.first;
  }

  /// Strict single-URL host extractor for live browser tab / RPC URLs.
  /// Rejects non-HTTP(S) schemes, multi-token delimiter strings, and schemeless
  /// URIs (e.g. `file:///a;github.com`, `mailto:user@github.com`).
  static String? extractTabHost(String rawUrl) {
    final clean = rawUrl.trim();
    if (clean.isEmpty) return null;
    if (RegExp(r'[\s,;，；\r\n]').hasMatch(clean)) return null;
    final uri = Uri.tryParse(clean);
    if (uri == null || !uri.hasScheme) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    if (uri.host.isEmpty) return null;
    final norm = _normalizeHost(uri.host);
    if (!_looksLikeValidHost(norm)) return null;
    return norm;
  }

  static String? _extractSingleHost(String rawToken) {
    var clean = rawToken.trim();
    while (clean.isNotEmpty &&
        (clean.startsWith('"') ||
            clean.startsWith("'") ||
            clean.startsWith('<') ||
            clean.startsWith('('))) {
      clean = clean.substring(1).trim();
    }
    while (clean.isNotEmpty &&
        (clean.endsWith('"') ||
            clean.endsWith("'") ||
            clean.endsWith('>') ||
            clean.endsWith(')'))) {
      clean = clean.substring(0, clean.length - 1).trim();
    }
    if (clean.isEmpty) return null;

    final schemeIdx = clean.indexOf('://');
    if (schemeIdx > 0) {
      final scheme = clean.substring(0, schemeIdx).toLowerCase();
      if (scheme != 'http' && scheme != 'https') {
        return null;
      }
    }

    final withScheme = schemeIdx >= 0 ? clean : 'https://$clean';
    final uri = Uri.tryParse(withScheme);
    if (uri != null && uri.host.isNotEmpty) {
      final norm = _normalizeHost(uri.host);
      if (_looksLikeValidHost(norm)) return norm;
    }

    var rest = schemeIdx >= 0 ? clean.substring(schemeIdx + 3) : clean;
    final cutMatch = _hostCutPattern.firstMatch(rest);
    if (cutMatch != null) {
      rest = rest.substring(0, cutMatch.start);
    }
    final atIdx = rest.lastIndexOf('@');
    if (atIdx >= 0) {
      rest = rest.substring(atIdx + 1);
    }
    if (rest.startsWith('[')) {
      final closeBracket = rest.indexOf(']');
      if (closeBracket > 0) {
        rest = rest.substring(1, closeBracket);
      }
    } else {
      final colonIdx = rest.lastIndexOf(':');
      if (colonIdx > 0 && rest.indexOf(':') == colonIdx) {
        final maybePort = rest.substring(colonIdx + 1);
        if (_digitsOnlyPattern.hasMatch(maybePort)) {
          rest = rest.substring(0, colonIdx);
        }
      }
    }
    final norm = _normalizeHost(rest);
    if (_looksLikeValidHost(norm)) return norm;
    return null;
  }

  static bool _looksLikeValidHost(String host) {
    if (host.isEmpty) return false;
    if (InternetAddress.tryParse(host) != null) return true;
    if (host == 'localhost') return true;
    return host.contains('.') &&
        _validDomainHostPattern.hasMatch(host) &&
        !host.startsWith('-') &&
        !host.endsWith('-');
  }

  static const List<Set<String>> _equivalentDomainGroups = [
    {
      'google.com',
      'gmail.com',
      'youtube.com',
      'google.com.hk',
      'google.cn',
      'google.co.jp',
      'google.co.uk',
    },
    {'apple.com', 'icloud.com', 'icloud.com.cn', 'me.com', 'mac.com'},
    {
      'microsoft.com',
      'microsoftonline.com',
      'live.com',
      'outlook.com',
      'office.com',
      'office365.com',
      'msn.com',
      'xbox.com',
    },
    {'taobao.com', 'tmall.com', 'alipay.com', 'aliyun.com', '1688.com'},
    {'qq.com', 'wechat.com', 'tencent.com'},
    {'jd.com', '360buy.com'},
    {'douyin.com', 'bytedance.com', 'feishu.cn'},
    {'baidu.com'},
  ];

  static final Map<String, int> _domainGroupIndex = () {
    final map = <String, int>{};
    for (var i = 0; i < _equivalentDomainGroups.length; i++) {
      for (final d in _equivalentDomainGroups[i]) {
        map[d] = i;
      }
    }
    return map;
  }();

  /// Multi-depth cloud infrastructure domains where tenant isolation lives at
  /// variable depth (e.g. `bucket.s3.amazonaws.com`, `bucket.s3.us-east-1.amazonaws.com`,
  /// `app.us-east-1.elb.amazonaws.com`) and must never match across sibling tenants.
  static const Set<String> _exactHostCloudParentSuffixes = {
    'amazonaws.com',
    'amazonaws.com.cn',
  };

  static const Set<String> _multiLabelPublicSuffixes = {
    'co.uk',
    'org.uk',
    'ac.uk',
    'gov.uk',
    'com.cn',
    'net.cn',
    'org.cn',
    'gov.cn',
    'edu.cn',
    'com.hk',
    'com.tw',
    'org.tw',
    'com.au',
    'net.au',
    'org.au',
    'co.jp',
    'ne.jp',
    'or.jp',
    'go.jp',
    'co.kr',
    'com.sg',
    'com.br',
    'com.mx',
    'co.in',
    'co.nz',
    'co.za',
    'github.io',
    'gitlab.io',
    'pages.dev',
    'vercel.app',
    'vercel.sh',
    'netlify.app',
    'netlify.com',
    'herokuapp.com',
    'appspot.com',
    'azurewebsites.net',
    'cloudfront.net',
    'workers.dev',
    'web.app',
    'firebaseapp.com',
    'fly.dev',
    'onrender.com',
    'railway.app',
    'ngrok-free.app',
    'ngrok.io',
    'ngrok.app',
    'trycloudflare.com',
    'hf.space',
    'deno.dev',
    'supabase.co',
    'surge.sh',
    'duckdns.org',
    'synology.me',
    'myqnapcloud.com',
    'pythonanywhere.com',
    'repl.co',
    'replit.app',
  };

  static String _normalizeHost(String host) {
    var clean = host.toLowerCase().trim();
    while (clean.endsWith('.')) {
      clean = clean.substring(0, clean.length - 1);
    }
    if (clean.startsWith('[') && clean.endsWith(']') && clean.length > 2) {
      clean = clean.substring(1, clean.length - 1);
    }
    return clean;
  }

  static bool domainsMatch(String tabHost, String itemHost) {
    final cleanTab = _normalizeHost(tabHost);
    final cleanItem = _normalizeHost(itemHost);
    if (cleanTab.isEmpty || cleanItem.isEmpty) return false;
    if (cleanTab == cleanItem) return true;
    // IPv4/IPv6 literals never match across different addresses or suffix rules.
    if (InternetAddress.tryParse(cleanTab) != null ||
        InternetAddress.tryParse(cleanItem) != null) {
      return false;
    }
    // Allow matching subdomains on the same registrable parent domain with boundary dot,
    // refusing public multi-label suffixes and substring tricks like `evilgoogle.com`.
    final tabBase = _registrableBase(cleanTab);
    final itemBase = _registrableBase(cleanItem);
    if (tabBase == null || itemBase == null) return false;
    if (tabBase == itemBase) return true;
    final tabGroup = _domainGroupIndex[tabBase];
    final itemGroup = _domainGroupIndex[itemBase];
    return tabGroup != null && tabGroup == itemGroup;
  }

  static String? _registrableBase(String host) {
    final clean = _normalizeHost(host);
    if (clean.isEmpty) return null;
    final parts = clean.split('.').where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return clean;
    for (final exactParent in _exactHostCloudParentSuffixes) {
      if (clean == exactParent) return null;
      if (clean.endsWith('.$exactParent')) {
        return clean;
      }
    }
    final lastTwo = '${parts[parts.length - 2]}.${parts[parts.length - 1]}';
    if (_multiLabelPublicSuffixes.contains(lastTwo)) {
      if (parts.length < 3) return null;
      return '${parts[parts.length - 3]}.$lastTwo';
    }
    if (parts.length >= 3) {
      final lastThree =
          '${parts[parts.length - 3]}.${parts[parts.length - 2]}.${parts[parts.length - 1]}';
      if (_multiLabelPublicSuffixes.contains(lastThree)) {
        if (parts.length < 4) return null;
        return '${parts[parts.length - 4]}.$lastThree';
      }
    }
    return lastTwo;
  }

  static bool _domainsMatchParsedTab({
    required String cleanTab,
    required bool tabIsIp,
    required String? tabBase,
    required int? tabGroup,
    required String itemHost,
  }) {
    final cleanItem = _normalizeHost(itemHost);
    if (cleanItem.isEmpty) return false;
    if (cleanTab == cleanItem) return true;
    if (tabIsIp || InternetAddress.tryParse(cleanItem) != null) {
      return false;
    }
    if (tabBase == null) return false;
    final itemBase = _registrableBase(cleanItem);
    if (itemBase == null) return false;
    if (tabBase == itemBase) return true;
    if (tabGroup == null) return false;
    return _domainGroupIndex[itemBase] == tabGroup;
  }

  static bool itemMatchesUrl(VaultItem item, String rawUrl) {
    final tabHost = extractTabHost(rawUrl);
    if (tabHost == null) return false;
    final cleanTab = _normalizeHost(tabHost);
    if (cleanTab.isEmpty) return false;
    final tabIsIp = InternetAddress.tryParse(cleanTab) != null;
    final tabBase = tabIsIp ? null : _registrableBase(cleanTab);
    final tabGroup = tabBase == null ? null : _domainGroupIndex[tabBase];
    for (final itemHost in _itemHosts(item)) {
      if (_domainsMatchParsedTab(
        cleanTab: cleanTab,
        tabIsIp: tabIsIp,
        tabBase: tabBase,
        tabGroup: tabGroup,
        itemHost: itemHost,
      )) {
        return true;
      }
    }
    return false;
  }

  static TotpConfig? _parseItemTotp(VaultItem item) {
    final raw = item.primaryTotp;
    if (raw == null || raw.trim().isEmpty) return null;
    return TotpConfig.parse(raw);
  }

  Future<({String code, int period, int remaining, int remainingMs})?>
      _computeLiveTotp(TotpConfig cfg, DateTime nowUtc) async {
    try {
      final code = await TotpService.generateCode(cfg, now: nowUtc);
      final periodMs = cfg.period * 1000;
      final remainingMs =
          periodMs - (nowUtc.millisecondsSinceEpoch % periodMs);
      final remaining = TotpService.remainingSeconds(cfg, now: nowUtc);
      return (
        code: code,
        period: cfg.period,
        remaining: remaining,
        remainingMs: remainingMs,
      );
    } catch (_) {
      return null;
    }
  }

  static List<VaultItem> findMatchingItemsForUrl(
    List<VaultItem> items,
    String rawUrl,
  ) {
    final tabHost = extractTabHost(rawUrl);
    if (tabHost == null) return const [];
    final cleanTab = _normalizeHost(tabHost);
    if (cleanTab.isEmpty) return const [];
    final tabIsIp = InternetAddress.tryParse(cleanTab) != null;
    final tabBase = tabIsIp ? null : _registrableBase(cleanTab);
    final tabGroup = tabBase == null ? null : _domainGroupIndex[tabBase];

    final matched = <VaultItem>[];
    for (final it in items) {
      if (it.isDeleted || it.isArchived) continue;
      final hosts = _itemHosts(it);
      if (hosts.isEmpty) continue;
      var domainHit = false;
      for (final itemHost in hosts) {
        if (_domainsMatchParsedTab(
          cleanTab: cleanTab,
          tabIsIp: tabIsIp,
          tabBase: tabBase,
          tabGroup: tabGroup,
          itemHost: itemHost,
        )) {
          domainHit = true;
          break;
        }
      }
      if (!domainHit) continue;
      if ((it.primaryPassword?.isNotEmpty ?? false) ||
          _parseItemTotp(it) != null) {
        matched.add(it);
      }
    }
    return matched;
  }

  static String _generate6DigitCode() {
    final val = _secureRandom.nextInt(1000000);
    return val.toString().padLeft(6, '0');
  }

  static Future<Uint8List> _hkdfDerive(
    Uint8List ikm, {
    required Uint8List salt,
    required String info,
  }) async {
    final derived = await _hkdf.deriveKey(
      secretKey: SecretKey(ikm),
      nonce: salt,
      info: utf8.encode(info),
    );
    return Uint8List.fromList(await derived.extractBytes());
  }

  static Future<Uint8List> _hmacMac(Uint8List key, String message) async {
    final mac = await _hmac.calculateMac(
      utf8.encode(message),
      secretKey: SecretKey(key),
    );
    return Uint8List.fromList(mac.bytes);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
