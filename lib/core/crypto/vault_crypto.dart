import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../diagnostics/app_diagnostics.dart';
import '../models/vault_models.dart';
import '../utils/text_encoding_repair.dart';
import 'native_crypto.dart';

class VaultDecryptionException implements Exception {
  VaultDecryptionException(this.message);
  final String message;

  @override
  String toString() => 'VaultDecryptionException: $message';
}

/// Argon2id parameters stored in the `.vpx` header so every device derives the same KEK.
class KdfParams {
  const KdfParams({
    this.algorithm = 'argon2id',
    this.memoryKiB = 19456,
    this.parallelism = 1,
    this.iterations = 2,
    this.hashLength = 32,
    required this.saltBase64,
  });

  final String algorithm;
  final int memoryKiB;
  final int parallelism;
  final int iterations;
  final int hashLength;
  final String saltBase64;

  Uint8List get saltBytes => Uint8List.fromList(base64Decode(saltBase64));

  void validate() {
    if (algorithm != 'argon2id') {
      throw VaultDecryptionException('不支持的 KDF 算法: $algorithm');
    }
    if (memoryKiB < 4096 || memoryKiB > 262144) {
      throw VaultDecryptionException('KDF 内存参数超出安全范围');
    }
    if (iterations < 1 || iterations > 20) {
      throw VaultDecryptionException('KDF 迭代参数超出安全范围');
    }
    if (parallelism < 1 || parallelism > 8) {
      throw VaultDecryptionException('KDF 并行参数超出安全范围');
    }
    if (hashLength != 32) {
      throw VaultDecryptionException('KDF 输出长度无效');
    }
    try {
      if (saltBytes.length < 16) {
        throw VaultDecryptionException('KDF 盐值长度不足');
      }
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'crypto.kdf',
        'Invalid Base64 salt in KdfParams',
        error: e,
      );
      throw VaultDecryptionException('KDF 盐值格式无效');
    }
  }

  Map<String, dynamic> toJson() => {
        'algorithm': algorithm,
        'memoryKiB': memoryKiB,
        'parallelism': parallelism,
        'iterations': iterations,
        'hashLength': hashLength,
        'saltBase64': saltBase64,
      };

  String toCanonicalString() =>
      '$algorithm|$memoryKiB|$iterations|$parallelism|$hashLength|$saltBase64';

  factory KdfParams.fromJson(Map<String, dynamic> json) {
    final algorithm = json['algorithm'];
    final memoryKiB = json['memoryKiB'];
    final parallelism = json['parallelism'];
    final iterations = json['iterations'];
    final hashLength = json['hashLength'];
    final saltBase64 = json['saltBase64'];
    if (algorithm is! String ||
        algorithm.isEmpty ||
        memoryKiB is! int ||
        parallelism is! int ||
        iterations is! int ||
        hashLength is! int ||
        saltBase64 is! String ||
        saltBase64.isEmpty) {
      throw VaultDecryptionException('KDF 参数字段缺失或类型无效');
    }
    return KdfParams(
      algorithm: algorithm,
      memoryKiB: memoryKiB,
      parallelism: parallelism,
      iterations: iterations,
      hashLength: hashLength,
      saltBase64: saltBase64,
    );
  }
}

/// Authenticated AES-256-GCM payload.
class EncryptedBlob {
  const EncryptedBlob({
    required this.nonceBase64,
    required this.ciphertextBase64,
    required this.macBase64,
  });

  final String nonceBase64;
  final String ciphertextBase64;
  final String macBase64;

  Map<String, dynamic> toJson() => {
        'nonce': nonceBase64,
        'ciphertext': ciphertextBase64,
        'mac': macBase64,
      };

  factory EncryptedBlob.fromJson(Map<String, dynamic> json) {
    final nonce = json['nonce'];
    final ciphertext = json['ciphertext'];
    final mac = json['mac'];
    if (nonce is! String ||
        nonce.isEmpty ||
        ciphertext is! String ||
        mac is! String ||
        mac.isEmpty) {
      throw VaultDecryptionException('密文块字段缺失或类型无效');
    }
    return EncryptedBlob(
      nonceBase64: nonce,
      ciphertextBase64: ciphertext,
      macBase64: mac,
    );
  }
}

/// Unencrypted `.vpx` container header authenticated via AEAD AAD.
class VaultHeader {
  static const int currentFormatVersion = 2;

  const VaultHeader({
    this.formatVersion = currentFormatVersion,
    required this.vaultId,
    required this.vaultName,
    required this.kdfParams,
    required this.wrappedDek,
    required this.updatedAt,
  });

  final int formatVersion;
  final String vaultId;
  final String vaultName;
  final KdfParams kdfParams;
  final EncryptedBlob wrappedDek;
  final DateTime updatedAt;

  /// Canonical AAD bytes binding header metadata to encrypted payloads.
  /// Version 1 preserves legacy `vpx:1:$vaultId` read compatibility;
  /// Version 2 binds KDF parameters and wrappedDek to prevent header tampering.
  Uint8List toAadBytes() {
    if (formatVersion < 1) {
      throw VaultDecryptionException('无效的保险库容器格式版本: $formatVersion');
    }
    if (formatVersion == 1) {
      return Uint8List.fromList(utf8.encode('vpx:1:$vaultId'));
    }
    return Uint8List.fromList(
      utf8.encode(
        'vpx:$formatVersion|$vaultId|${kdfParams.toCanonicalString()}|'
        '${wrappedDek.nonceBase64}|${wrappedDek.ciphertextBase64}|'
        '${wrappedDek.macBase64}',
      ),
    );
  }

  VaultHeader copyWith({
    int? formatVersion,
    String? vaultId,
    String? vaultName,
    KdfParams? kdfParams,
    EncryptedBlob? wrappedDek,
    DateTime? updatedAt,
  }) {
    return VaultHeader(
      formatVersion: formatVersion ?? this.formatVersion,
      vaultId: vaultId ?? this.vaultId,
      vaultName: vaultName ?? this.vaultName,
      kdfParams: kdfParams ?? this.kdfParams,
      wrappedDek: wrappedDek ?? this.wrappedDek,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'formatVersion': formatVersion,
        'vaultId': vaultId,
        'vaultName': vaultName,
        'kdfParams': kdfParams.toJson(),
        'wrappedDek': wrappedDek.toJson(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static String repairMojibakeName(String raw) => repairMojibakeText(raw);

  factory VaultHeader.fromJson(Map<String, dynamic> json) {
    final formatVersion = json['formatVersion'];
    final vaultId = json['vaultId'];
    final vaultName = json['vaultName'];
    final kdfRaw = json['kdfParams'];
    final wrappedRaw = json['wrappedDek'];
    final updatedAtRaw = json['updatedAt'];
    if (formatVersion is! int ||
        formatVersion < 1 ||
        vaultId is! String ||
        vaultId.isEmpty ||
        vaultName is! String ||
        vaultName.isEmpty ||
        kdfRaw is! Map<String, dynamic> ||
        wrappedRaw is! Map<String, dynamic> ||
        updatedAtRaw is! String ||
        updatedAtRaw.isEmpty) {
      throw VaultDecryptionException('保险库头部字段缺失或类型无效');
    }
    if (formatVersion > currentFormatVersion) {
      throw VaultDecryptionException(
        '不支持更新版本的保险库容器格式 (v$formatVersion)，请升级应用后再打开',
      );
    }
    final parsedUpdatedAt = DateTime.tryParse(updatedAtRaw)?.toUtc();
    if (parsedUpdatedAt == null) {
      throw VaultDecryptionException('保险库头部更新时间格式无效');
    }
    return VaultHeader(
      formatVersion: formatVersion,
      vaultId: vaultId,
      vaultName: repairMojibakeName(vaultName),
      kdfParams: KdfParams.fromJson(kdfRaw),
      wrappedDek: EncryptedBlob.fromJson(wrappedRaw),
      updatedAt: parsedUpdatedAt,
    );
  }
}

class DecryptedVaultResult {
  const DecryptedVaultResult({
    required this.header,
    required this.data,
    required this.dek,
    this.repairedVaultName = false,
    this.attachments = const {},
  });

  final VaultHeader header;
  final VaultData data;
  final Uint8List dek;
  final bool repairedVaultName;
  final Map<String, Uint8List> attachments;
}

/// Cryptographic primitives for `.vpx` vaults: Argon2id KDF + AES-256-GCM + KEK/DEK key wrapping.
/// Uses the native Rust crypto engine when available, with automatic pure-Dart fallback.
class VaultCrypto {
  static final _aesGcm = AesGcm.with256bits();
  static final _secureRandom = Random.secure();

  /// Controls whether the native Rust backend is preferred over pure Dart.
  /// Tests may temporarily toggle this to verify cross-engine byte compatibility.
  static bool preferNativeBackend = true;

  static bool get isNativeCryptoActive =>
      preferNativeBackend && NativeCrypto.isAvailable;

  static Uint8List generateRandomBytes(int length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = _secureRandom.nextInt(256);
    }
    return bytes;
  }

  /// Overwrites sensitive key material in memory.
  static void zeroize(Uint8List bytes) {
    bytes.fillRange(0, bytes.length, 0);
  }

  static KdfParams createDefaultKdfParams({
    int memoryKiB = 19456,
    int iterations = 2,
    int parallelism = 1,
  }) {
    return KdfParams(
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
      saltBase64: base64Encode(generateRandomBytes(16)),
    );
  }

  /// Derives a 256-bit KEK from raw UTF-8 password bytes using Argon2id.
  static Future<Uint8List> deriveKekFromBytes(
    Uint8List passwordBytes,
    KdfParams params, {
    bool useIsolate = true,
  }) async {
    params.validate();
    if (isNativeCryptoActive) {
      final pwdCopy = Uint8List.fromList(passwordBytes);
      final saltCopy = params.saltBytes;
      final mem = params.memoryKiB;
      final iters = params.iterations;
      final par = params.parallelism;
      final hashLen = params.hashLength;

      Future<Uint8List?> computeNative() async {
        try {
          return NativeCrypto.deriveKekArgon2id(
            passwordBytes: pwdCopy,
            saltBytes: saltCopy,
            memoryKiB: mem,
            iterations: iters,
            parallelism: par,
            hashLength: hashLen,
          );
        } finally {
          zeroize(pwdCopy);
        }
      }

      try {
        final nativeResult = useIsolate
            ? await Isolate.run(computeNative)
            : await computeNative();
        if (nativeResult != null) {
          return nativeResult;
        }
      } finally {
        zeroize(pwdCopy);
      }
    }

    final fallbackPassword = utf8.decode(passwordBytes, allowMalformed: true);
    return _deriveKekDart(fallbackPassword, params, useIsolate: useIsolate);
  }

  static Future<Uint8List> _deriveKekDart(
    String masterPassword,
    KdfParams params, {
    bool useIsolate = true,
  }) async {
    Future<Uint8List> compute() async {
      final argon2id = Argon2id(
        parallelism: params.parallelism,
        memory: params.memoryKiB,
        iterations: params.iterations,
        hashLength: params.hashLength,
      );
      final secretKey = await argon2id.deriveKeyFromPassword(
        password: masterPassword,
        nonce: params.saltBytes,
      );
      final bytes = await secretKey.extractBytes();
      return Uint8List.fromList(bytes);
    }

    if (useIsolate) {
      return Isolate.run(compute);
    }
    return compute();
  }

  /// Derives a 256-bit KEK from the master password using Argon2id.
  /// Runs inside an Isolate when [useIsolate] is true to keep UI responsive.
  static Future<Uint8List> deriveKek(
    String masterPassword,
    KdfParams params, {
    bool useIsolate = true,
  }) async {
    params.validate();
    if (isNativeCryptoActive) {
      final pwdBytes = Uint8List.fromList(utf8.encode(masterPassword));
      try {
        return await deriveKekFromBytes(
          pwdBytes,
          params,
          useIsolate: useIsolate,
        );
      } finally {
        zeroize(pwdBytes);
      }
    }
    return _deriveKekDart(masterPassword, params, useIsolate: useIsolate);
  }

  static Future<({Uint8List nonce, Uint8List ciphertext, Uint8List tag})>
      encryptRawAesGcm(
    Uint8List plaintext,
    Uint8List key, {
    Uint8List? aad,
  }) async {
    final nonce = generateRandomBytes(12);
    if (isNativeCryptoActive) {
      final nativeRes = NativeCrypto.encryptAes256Gcm(
        key: key,
        nonce: nonce,
        plaintext: plaintext,
        aad: aad,
      );
      if (nativeRes != null) {
        return (
          nonce: nonce,
          ciphertext: nativeRes.ciphertext,
          tag: nativeRes.tag,
        );
      }
    }
    final secretBox = await _aesGcm.encrypt(
      plaintext,
      secretKey: SecretKey(key),
      nonce: nonce,
      aad: aad ?? const <int>[],
    );
    return (
      nonce: nonce,
      ciphertext: Uint8List.fromList(secretBox.cipherText),
      tag: Uint8List.fromList(secretBox.mac.bytes),
    );
  }

  static Future<Uint8List> decryptRawAesGcm({
    required Uint8List nonce,
    required Uint8List ciphertext,
    required Uint8List tag,
    required Uint8List key,
    Uint8List? aad,
  }) async {
    if (key.length != 32) {
      throw ArgumentError.value(
        key.length,
        'key.length',
        'AES-256-GCM key must be 32 bytes',
      );
    }
    if (nonce.length != 12 || tag.length != 16) {
      throw VaultDecryptionException('密文参数长度无效');
    }
    try {
      if (isNativeCryptoActive) {
        try {
          final plainNative = NativeCrypto.decryptAes256Gcm(
            key: key,
            nonce: nonce,
            ciphertext: ciphertext,
            tag: tag,
            aad: aad,
          );
          if (plainNative != null) {
            return plainNative;
          }
        } on NativeCryptoAuthException {
          throw VaultDecryptionException('主密码错误或数据完整性校验失败');
        }
      }

      final secretBox = SecretBox(
        ciphertext,
        nonce: nonce,
        mac: Mac(tag),
      );
      final plain = await _aesGcm.decrypt(
        secretBox,
        secretKey: SecretKey(key),
        aad: aad ?? const <int>[],
      );
      return Uint8List.fromList(plain);
    } on VaultDecryptionException {
      rethrow;
    } on SecretBoxAuthenticationError {
      throw VaultDecryptionException('主密码错误或数据完整性校验失败');
    } on Exception catch (e) {
      AppDiagnostics.record(
        'crypto.aes_gcm',
        'AES-GCM decrypt failed',
        error: e,
      );
      throw VaultDecryptionException('解密失败: $e');
    }
  }

  static Future<EncryptedBlob> encryptAesGcm(
    Uint8List plaintext,
    Uint8List key, {
    Uint8List? aad,
  }) async {
    final raw = await encryptRawAesGcm(plaintext, key, aad: aad);
    return EncryptedBlob(
      nonceBase64: base64Encode(raw.nonce),
      ciphertextBase64: base64Encode(raw.ciphertext),
      macBase64: base64Encode(raw.tag),
    );
  }

  static Future<Uint8List> decryptAesGcm(
    EncryptedBlob blob,
    Uint8List key, {
    Uint8List? aad,
  }) async {
    try {
      final ciphertext = Uint8List.fromList(base64Decode(blob.ciphertextBase64));
      final nonce = Uint8List.fromList(base64Decode(blob.nonceBase64));
      final macBytes = Uint8List.fromList(base64Decode(blob.macBase64));
      return await decryptRawAesGcm(
        nonce: nonce,
        ciphertext: ciphertext,
        tag: macBytes,
        key: key,
        aad: aad,
      );
    } on VaultDecryptionException {
      rethrow;
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'crypto.aes_gcm',
        'Invalid base64 in EncryptedBlob',
        error: e,
      );
      throw VaultDecryptionException('密文编码格式无效');
    }
  }

  static Uint8List _dekWrapAadBytes({
    required String vaultId,
    required int formatVersion,
    required bool allowLegacyV1,
    KdfParams? kdfParams,
  }) {
    if (formatVersion < 1) {
      throw VaultDecryptionException('无效的密钥封装格式版本: $formatVersion');
    }
    if (formatVersion == 1) {
      if (!allowLegacyV1) {
        throw VaultDecryptionException('不再允许创建旧版 v1 密钥封装，请使用 v2 格式');
      }
      return Uint8List.fromList(utf8.encode('dek:$vaultId'));
    }
    if (kdfParams == null) {
      throw VaultDecryptionException('缺少 KDF 参数，无法校验 v2 密钥封装');
    }
    return Uint8List.fromList(
      utf8.encode(
        'dek:$formatVersion|$vaultId|${kdfParams.toCanonicalString()}',
      ),
    );
  }

  static Future<EncryptedBlob> wrapDek(
    Uint8List dek,
    Uint8List kek, {
    required String vaultId,
    int formatVersion = VaultHeader.currentFormatVersion,
    KdfParams? kdfParams,
  }) {
    return encryptAesGcm(
      dek,
      kek,
      aad: _dekWrapAadBytes(
        vaultId: vaultId,
        formatVersion: formatVersion,
        allowLegacyV1: false,
        kdfParams: kdfParams,
      ),
    );
  }

  static Future<Uint8List> unwrapDek(
    EncryptedBlob wrappedDek,
    Uint8List kek, {
    required String vaultId,
    int formatVersion = VaultHeader.currentFormatVersion,
    KdfParams? kdfParams,
  }) {
    return decryptAesGcm(
      wrappedDek,
      kek,
      aad: _dekWrapAadBytes(
        vaultId: vaultId,
        formatVersion: formatVersion,
        allowLegacyV1: true,
        kdfParams: kdfParams,
      ),
    );
  }

  /// Creates a fresh vault header + random 256-bit DEK wrapped by the master password's KEK.
  static Future<({VaultHeader header, Uint8List dek})> createNewVaultKeys({
    required String vaultId,
    required String vaultName,
    required String masterPassword,
    bool useIsolate = true,
    int memoryKiB = 19456,
    int iterations = 2,
  }) async {
    final kdfParams = createDefaultKdfParams(
      memoryKiB: memoryKiB,
      iterations: iterations,
    );
    final kek = await deriveKek(
      masterPassword,
      kdfParams,
      useIsolate: useIsolate,
    );
    final dek = generateRandomBytes(32);
    final EncryptedBlob wrappedDek;
    try {
      wrappedDek = await wrapDek(
        dek,
        kek,
        vaultId: vaultId,
        formatVersion: VaultHeader.currentFormatVersion,
        kdfParams: kdfParams,
      );
    } catch (_) {
      zeroize(dek);
      rethrow;
    } finally {
      zeroize(kek);
    }
    final header = VaultHeader(
      formatVersion: VaultHeader.currentFormatVersion,
      vaultId: vaultId,
      vaultName: vaultName,
      kdfParams: kdfParams,
      wrappedDek: wrappedDek,
      updatedAt: DateTime.now().toUtc(),
    );
    return (header: header, dek: dek);
  }

  /// Re-wraps the existing DEK with a new master password (no item re-encryption needed).
  /// Upgrades legacy v1 headers to currentFormatVersion (v2).
  static Future<VaultHeader> rewrapHeaderWithNewPassword({
    required VaultHeader currentHeader,
    required Uint8List dek,
    required String newMasterPassword,
    bool useIsolate = true,
  }) async {
    final newKdf = createDefaultKdfParams(
      memoryKiB: currentHeader.kdfParams.memoryKiB,
      iterations: currentHeader.kdfParams.iterations,
      parallelism: currentHeader.kdfParams.parallelism,
    );
    final newKek = await deriveKek(
      newMasterPassword,
      newKdf,
      useIsolate: useIsolate,
    );
    final EncryptedBlob newWrapped;
    try {
      newWrapped = await wrapDek(
        dek,
        newKek,
        vaultId: currentHeader.vaultId,
        formatVersion: VaultHeader.currentFormatVersion,
        kdfParams: newKdf,
      );
    } finally {
      zeroize(newKek);
    }
    return currentHeader.copyWith(
      formatVersion: VaultHeader.currentFormatVersion,
      kdfParams: newKdf,
      wrappedDek: newWrapped,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  /// Upgrades a legacy v1 [VaultHeader] to v2 using an already-derived [kek] and [dek]
  /// (re-wrapping the same DEK with a fresh AES-GCM nonce and v2 AAD without repeating Argon2id).
  static Future<VaultHeader> upgradeHeaderToV2({
    required VaultHeader legacyHeader,
    required Uint8List dek,
    required Uint8List kek,
  }) async {
    if (legacyHeader.formatVersion >= VaultHeader.currentFormatVersion) {
      return legacyHeader;
    }
    final newWrapped = await wrapDek(
      dek,
      kek,
      vaultId: legacyHeader.vaultId,
      formatVersion: VaultHeader.currentFormatVersion,
      kdfParams: legacyHeader.kdfParams,
    );
    return legacyHeader.copyWith(
      formatVersion: VaultHeader.currentFormatVersion,
      wrappedDek: newWrapped,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  static const int maxVpaAttachmentWireBytes = 51 * 1024 * 1024;
  static final RegExp _safeAttachmentIdPattern = RegExp(r'^[a-zA-Z0-9_-]+$');

  /// Encrypts [VaultData] + [VaultHeader] into a `.vpx` JSON envelope.
  /// Optionally bundles encrypted `.vpa` attachments keyed by attachment ID.
  static Future<String> encryptVaultContainer({
    required VaultData data,
    required VaultHeader header,
    required Uint8List dek,
    Map<String, Uint8List> attachments = const {},
    bool useIsolate = true,
  }) async {
    Future<String> runEncrypt(Uint8List activeDek) async {
      final updatedHeader = header.copyWith(updatedAt: DateTime.now().toUtc());
      final payloadBytes = Uint8List.fromList(utf8.encode(data.toJsonString()));
      try {
        final payloadBlob = await encryptAesGcm(
          payloadBytes,
          activeDek,
          aad: updatedHeader.toAadBytes(),
        );
        final encodedAttachments = <String, String>{};
        for (final entry in attachments.entries) {
          if (!_safeAttachmentIdPattern.hasMatch(entry.key)) {
            throw ArgumentError('Invalid attachment ID: ${entry.key}');
          }
          encodedAttachments[entry.key] = base64Encode(entry.value);
        }
        final container = <String, dynamic>{
          'magic': 'VAULTPASS_VPX',
          'header': updatedHeader.toJson(),
          'payload': payloadBlob.toJson(),
          if (encodedAttachments.isNotEmpty) 'attachments': encodedAttachments,
        };
        return const JsonEncoder.withIndent('  ').convert(container);
      } finally {
        zeroize(payloadBytes);
      }
    }

    if (!useIsolate) {
      return runEncrypt(dek);
    }
    final dekCopy = Uint8List.fromList(dek);
    try {
      return await Isolate.run(() async {
        try {
          return await runEncrypt(dekCopy);
        } finally {
          zeroize(dekCopy);
        }
      });
    } finally {
      zeroize(dekCopy);
    }
  }

  /// Decrypts a `.vpx` JSON envelope using either [dek] (biometric unlock) or [masterPassword].
  static Future<DecryptedVaultResult> decryptVaultContainer(
    String jsonEnvelope, {
    String? masterPassword,
    Uint8List? dek,
    bool useIsolate = true,
  }) async {
    if (!useIsolate) {
      return _decryptVaultContainerSync(
        jsonEnvelope,
        masterPassword: masterPassword,
        dek: dek,
        useIsolate: false,
      );
    }
    final hasCallerDek = dek != null;
    final dekCopy = dek == null ? null : Uint8List.fromList(dek);
    try {
      return await Isolate.run(() async {
        try {
          final res = await _decryptVaultContainerSync(
            jsonEnvelope,
            masterPassword: masterPassword,
            dek: dekCopy,
            useIsolate: false,
          );
          if (hasCallerDek) {
            return DecryptedVaultResult(
              header: res.header,
              data: res.data,
              dek: Uint8List(0),
              repairedVaultName: res.repairedVaultName,
              attachments: res.attachments,
            );
          }
          return res;
        } finally {
          if (dekCopy != null) {
            zeroize(dekCopy);
          }
        }
      }).then((res) {
        if (dek != null) {
          return DecryptedVaultResult(
            header: res.header,
            data: res.data,
            dek: dek,
            repairedVaultName: res.repairedVaultName,
            attachments: res.attachments,
          );
        }
        return res;
      });
    } finally {
      if (dekCopy != null) {
        zeroize(dekCopy);
      }
    }
  }

  static Future<DecryptedVaultResult> _decryptVaultContainerSync(
    String jsonEnvelope, {
    String? masterPassword,
    Uint8List? dek,
    bool useIsolate = false,
  }) async {
    final Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(jsonEnvelope) as Map<String, dynamic>;
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'crypto.container',
        'Invalid vault container JSON',
        error: e,
      );
      throw VaultDecryptionException('无效的保险库文件格式');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'crypto.container',
        'Unexpected vault container root type',
        error: e,
      );
      throw VaultDecryptionException('无效的保险库文件格式');
    }
    if (decoded['magic'] != 'VAULTPASS_VPX') {
      throw VaultDecryptionException('不支持的保险库文件标识');
    }

    final VaultHeader header;
    final bool repairedVaultName;
    final EncryptedBlob payloadBlob;
    try {
      final rawHeaderMap = decoded['header'] as Map<String, dynamic>;
      header = VaultHeader.fromJson(rawHeaderMap);
      final rawVaultName = rawHeaderMap['vaultName'] as String?;
      repairedVaultName =
          rawVaultName != null && rawVaultName != header.vaultName;
      payloadBlob =
          EncryptedBlob.fromJson(decoded['payload'] as Map<String, dynamic>);
    } on VaultDecryptionException {
      rethrow;
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'crypto.container',
        'Invalid vault container header/payload format',
        error: e,
      );
      throw VaultDecryptionException('保险库头部或数据格式损坏');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'crypto.container',
        'Invalid vault container header/payload structure',
        error: e,
      );
      throw VaultDecryptionException('保险库头部或数据格式损坏');
    }

    final bool derivedDekLocally = (dek == null);
    Uint8List resolvedDek;
    if (dek != null) {
      resolvedDek = dek;
    } else if (masterPassword != null) {
      final kek = await deriveKek(
        masterPassword,
        header.kdfParams,
        useIsolate: useIsolate,
      );
      try {
        resolvedDek = await unwrapDek(
          header.wrappedDek,
          kek,
          vaultId: header.vaultId,
          formatVersion: header.formatVersion,
          kdfParams: header.kdfParams,
        );
      } finally {
        zeroize(kek);
      }
    } else {
      throw VaultDecryptionException('必须提供主密码或解锁密钥');
    }

    try {
      final plainBytes = await decryptAesGcm(
        payloadBlob,
        resolvedDek,
        aad: header.toAadBytes(),
      );
      final VaultData data;
      try {
        final vaultJson =
            jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
        data = VaultData.fromJson(vaultJson);
      } on VaultDecryptionException {
        rethrow;
      } on FormatException catch (e) {
        AppDiagnostics.record(
          'crypto.container',
          'Corrupted decrypted vault JSON',
          error: e,
        );
        throw VaultDecryptionException('保险库内容解析失败');
      } on TypeError catch (e) {
        AppDiagnostics.record(
          'crypto.container',
          'Unexpected decrypted vault JSON type',
          error: e,
        );
        throw VaultDecryptionException('保险库内容解析失败');
      } finally {
        zeroize(plainBytes);
      }
      if (data.vaultId != header.vaultId) {
        throw VaultDecryptionException('保险库标识不匹配');
      }

      final attachments = <String, Uint8List>{};
      final rawAttachments = decoded['attachments'];
      if (rawAttachments != null) {
        if (rawAttachments is! Map<String, dynamic>) {
          throw VaultDecryptionException('备份附件索引格式损坏');
        }
        for (final entry in rawAttachments.entries) {
          if (!_safeAttachmentIdPattern.hasMatch(entry.key) ||
              entry.value is! String) {
            throw VaultDecryptionException('备份附件条目格式无效: ${entry.key}');
          }
          try {
            final bytes = Uint8List.fromList(base64Decode(entry.value as String));
            if (bytes.length > maxVpaAttachmentWireBytes) {
              throw VaultDecryptionException('备份附件大小超出安全上限: ${entry.key}');
            }
            attachments[entry.key] = bytes;
          } on FormatException catch (e) {
            AppDiagnostics.record(
              'crypto.container',
              'Invalid base64 in bundled .vpx attachment',
              error: e,
            );
            throw VaultDecryptionException('备份附件编码损坏: ${entry.key}');
          }
        }
      }

      return DecryptedVaultResult(
        header: header,
        data: data,
        dek: resolvedDek,
        repairedVaultName: repairedVaultName,
        attachments: attachments,
      );
    } catch (_) {
      if (derivedDekLocally) {
        zeroize(resolvedDek);
      }
      rethrow;
    }
  }
}
