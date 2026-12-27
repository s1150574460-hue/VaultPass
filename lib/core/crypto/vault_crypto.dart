import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../diagnostics/app_diagnostics.dart';
import '../models/vault_models.dart';
import '../utils/text_encoding_repair.dart';
import 'native_crypto.dart';

class VaultDecryptionException implements Exception {
  VaultDecryptionException(this.message, {this.isAuthFailure = false});
  final String message;
  final bool isAuthFailure;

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
    this.stagedAttachmentFiles = const {},
  });

  final VaultHeader header;
  final VaultData data;
  final Uint8List dek;
  final bool repairedVaultName;
  final Map<String, Uint8List> attachments;
  final Map<String, File> stagedAttachmentFiles;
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
    String? authFailureMessage,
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
          throw VaultDecryptionException(
            authFailureMessage ?? '数据解密校验失败，文件可能已损坏或密钥不匹配',
            isAuthFailure: true,
          );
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
      throw VaultDecryptionException(
        authFailureMessage ?? '数据解密校验失败，文件可能已损坏或密钥不匹配',
        isAuthFailure: true,
      );
    } on StateError catch (e) {
      AppDiagnostics.record(
        'crypto.aes_gcm',
        'AES-GCM native decrypt error',
        error: e,
      );
      throw VaultDecryptionException('解密失败: ${e.message}');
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
    String? authFailureMessage,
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
        authFailureMessage: authFailureMessage,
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
    String? authFailureMessage,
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
      authFailureMessage: authFailureMessage ?? '主密码错误，请检查后重试',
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
  static const int maxVpxContainerFileBytes = 512 * 1024 * 1024;
  static const int _streamingVpxThresholdBytes = 16 * 1024 * 1024;
  static final RegExp _safeAttachmentIdPattern = RegExp(r'^[a-zA-Z0-9_-]+$');

  /// Streaming `.vpx` exporter that encrypts [VaultData] and streams encrypted
  /// `.vpa` attachment files directly as Base64 into [targetFile], avoiding
  /// multi-hundred-MB RAM spikes when exporting vaults with large attachments.
  static Future<void> encryptVaultContainerToFile({
    required File targetFile,
    required VaultData data,
    required VaultHeader header,
    required Uint8List dek,
    Map<String, File> attachmentFiles = const {},
    bool useIsolate = true,
  }) async {
    for (final entry in attachmentFiles.entries) {
      if (!_safeAttachmentIdPattern.hasMatch(entry.key)) {
        throw ArgumentError('Invalid attachment ID: ${entry.key}');
      }
      if (!await entry.value.exists()) {
        throw VaultDecryptionException('导出备份失败：本地缺少条目引用的加密附件 ${entry.key}');
      }
    }

    Future<({VaultHeader header, EncryptedBlob payload})> encryptCore(
      Uint8List activeDek,
    ) async {
      final updatedHeader = header.copyWith(updatedAt: DateTime.now().toUtc());
      final payloadBytes = Uint8List.fromList(utf8.encode(data.toJsonString()));
      try {
        final payloadBlob = await encryptAesGcm(
          payloadBytes,
          activeDek,
          aad: updatedHeader.toAadBytes(),
        );
        return (header: updatedHeader, payload: payloadBlob);
      } finally {
        zeroize(payloadBytes);
      }
    }

    final ({VaultHeader header, EncryptedBlob payload}) core;
    if (!useIsolate) {
      core = await encryptCore(dek);
    } else {
      final dekCopy = Uint8List.fromList(dek);
      try {
        core = await Isolate.run(() async {
          try {
            return await encryptCore(dekCopy);
          } finally {
            zeroize(dekCopy);
          }
        });
      } finally {
        zeroize(dekCopy);
      }
    }

    final tmpFile = File(
      '${targetFile.path}.tmp.${DateTime.now().microsecondsSinceEpoch}',
    );
    final sink = tmpFile.openWrite(encoding: utf8);
    try {
      const encoder = JsonEncoder.withIndent('  ');
      sink.write('{\n');
      sink.write('  "magic": "VAULTPASS_VPX",\n');
      sink.write(
        '  "header": ${_indentJson(encoder.convert(core.header.toJson()), 2)},\n',
      );
      sink.write(
        '  "payload": ${_indentJson(encoder.convert(core.payload.toJson()), 2)}',
      );
      if (attachmentFiles.isNotEmpty) {
        sink.write(',\n  "attachments": {\n');
        final entries = attachmentFiles.entries.toList(growable: false);
        for (var i = 0; i < entries.length; i++) {
          final entry = entries[i];
          sink.write('    ${jsonEncode(entry.key)}: "');
          await _streamFileAsBase64(entry.value, sink);
          sink.write(i + 1 < entries.length ? '",\n' : '"\n');
        }
        sink.write('  }\n');
      } else {
        sink.write('\n');
      }
      sink.write('}\n');
      await sink.flush();
      await sink.close();
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetFile.path);
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } on FileSystemException {
          // Best-effort temp cleanup.
        }
      }
      rethrow;
    }
  }

  static String _indentJson(String prettyJson, int spaces) {
    final pad = ' ' * spaces;
    return prettyJson.replaceAll('\n', '\n$pad');
  }

  static Future<void> _streamFileAsBase64(File source, IOSink sink) async {
    // 48 KiB is divisible by 3 so every full chunk base64-encodes without padding.
    const chunkBytes = 48 * 1024;
    final raf = await source.open(mode: FileMode.read);
    try {
      while (true) {
        final chunk = await raf.read(chunkBytes);
        if (chunk.isEmpty) break;
        sink.write(base64Encode(chunk));
        if (chunk.length < chunkBytes) break;
      }
    } finally {
      await raf.close();
    }
  }

  /// Decrypts a `.vpx` file directly from disk with a hard size guard and
  /// streaming attachment extraction to [stagingDir] for large backups.
  static Future<DecryptedVaultResult> decryptVaultContainerFromFile(
    File sourceFile, {
    String? masterPassword,
    Uint8List? dek,
    required Directory stagingDir,
    bool useIsolate = true,
  }) async {
    if (!await sourceFile.exists()) {
      throw VaultDecryptionException('备份文件不存在');
    }
    final fileLen = await sourceFile.length();
    if (fileLen <= 0) {
      throw VaultDecryptionException('无效的保险库文件格式');
    }
    if (fileLen > maxVpxContainerFileBytes) {
      throw VaultDecryptionException('备份文件大小超出安全上限（最大 512 MB）');
    }
    if (fileLen <= _streamingVpxThresholdBytes) {
      final raw = await sourceFile.readAsString();
      return decryptVaultContainer(
        raw,
        masterPassword: masterPassword,
        dek: dek,
        useIsolate: useIsolate,
      );
    }

    if (!await stagingDir.exists()) {
      await stagingDir.create(recursive: true);
    }
    final extracted = await _extractLargeVpxSkeletonAndAttachments(
      sourceFile,
      stagingDir,
    );
    try {
      final decrypted = await decryptVaultContainer(
        extracted.skeletonJson,
        masterPassword: masterPassword,
        dek: dek,
        useIsolate: useIsolate,
      );
      return DecryptedVaultResult(
        header: decrypted.header,
        data: decrypted.data,
        dek: decrypted.dek,
        repairedVaultName: decrypted.repairedVaultName,
        attachments: decrypted.attachments,
        stagedAttachmentFiles: extracted.stagedFiles,
      );
    } catch (_) {
      for (final f in extracted.stagedFiles.values) {
        try {
          if (await f.exists()) await f.delete();
        } on FileSystemException {
          // Best-effort cleanup.
        }
      }
      rethrow;
    }
  }

  static Future<({String skeletonJson, Map<String, File> stagedFiles})>
      _extractLargeVpxSkeletonAndAttachments(
    File sourceFile,
    Directory stagingDir,
  ) async {
    const int maxSkeletonBytes = 32 * 1024 * 1024;
    final raf = await sourceFile.open(mode: FileMode.read);
    final stagedFiles = <String, File>{};
    final skeletonBytes = BytesBuilder(copy: false);
    const readBufSize = 64 * 1024;
    var buf = Uint8List(0);
    var pos = 0;
    var eof = false;

    Future<int> nextByte() async {
      if (pos >= buf.length) {
        if (eof) return -1;
        buf = await raf.read(readBufSize);
        pos = 0;
        if (buf.isEmpty) {
          eof = true;
          return -1;
        }
      }
      return buf[pos++];
    }

    Future<int> skipWs() async {
      while (true) {
        final b = await nextByte();
        if (b == -1) return -1;
        if (b != 0x20 && b != 0x09 && b != 0x0A && b != 0x0D) return b;
      }
    }

    Future<String> readJsonString() async {
      final out = <int>[];
      var escaped = false;
      while (true) {
        final b = await nextByte();
        if (b == -1) {
          throw VaultDecryptionException('备份文件 JSON 意外截断');
        }
        if (escaped) {
          out.add(b);
          escaped = false;
          continue;
        }
        if (b == 0x5C) {
          out.add(b);
          escaped = true;
          continue;
        }
        if (b == 0x22) {
          return jsonDecode('"${utf8.decode(out)}"') as String;
        }
        out.add(b);
        if (out.length > 1024 * 1024) {
          throw VaultDecryptionException('备份文件 JSON 字符串键过长');
        }
      }
    }

    Future<void> copyJsonValue(int firstByte, BytesBuilder target) async {
      void emit(int b) {
        target.addByte(b);
        if (target.length > maxSkeletonBytes) {
          throw VaultDecryptionException('备份文件元数据体超出安全上限');
        }
      }

      emit(firstByte);
      if (firstByte == 0x22) {
        var escaped = false;
        while (true) {
          final b = await nextByte();
          if (b == -1) throw VaultDecryptionException('备份文件 JSON 意外截断');
          emit(b);
          if (escaped) {
            escaped = false;
          } else if (b == 0x5C) {
            escaped = true;
          } else if (b == 0x22) {
            return;
          }
        }
      } else if (firstByte == 0x7B || firstByte == 0x5B) {
        var depth = 1;
        var inStr = false;
        var escaped = false;
        while (depth > 0) {
          final b = await nextByte();
          if (b == -1) throw VaultDecryptionException('备份文件 JSON 意外截断');
          emit(b);
          if (inStr) {
            if (escaped) {
              escaped = false;
            } else if (b == 0x5C) {
              escaped = true;
            } else if (b == 0x22) {
              inStr = false;
            }
          } else {
            if (b == 0x22) {
              inStr = true;
            } else if (b == 0x7B || b == 0x5B) {
              depth++;
            } else if (b == 0x7D || b == 0x5D) {
              depth--;
            }
          }
        }
      } else {
        while (true) {
          if (pos >= buf.length) {
            if (eof) return;
            buf = await raf.read(readBufSize);
            pos = 0;
            if (buf.isEmpty) {
              eof = true;
              return;
            }
          }
          final b = buf[pos];
          if (b == 0x2C ||
              b == 0x7D ||
              b == 0x5D ||
              b == 0x20 ||
              b == 0x09 ||
              b == 0x0A ||
              b == 0x0D) {
            return;
          }
          pos++;
          emit(b);
        }
      }
    }

    Future<void> streamAttachmentsObject() async {
      var b = await skipWs();
      if (b == 0x7D) return;
      while (true) {
        if (b != 0x22) {
          throw VaultDecryptionException('备份附件索引格式损坏');
        }
        final attId = await readJsonString();
        if (!_safeAttachmentIdPattern.hasMatch(attId)) {
          throw VaultDecryptionException('备份附件条目格式无效: $attId');
        }
        final colon = await skipWs();
        if (colon != 0x3A) {
          throw VaultDecryptionException('备份附件索引格式损坏');
        }
        final openQuote = await skipWs();
        if (openQuote != 0x22) {
          throw VaultDecryptionException('备份附件条目格式无效: $attId');
        }
        final outFile = File(
          '${stagingDir.path}${Platform.pathSeparator}$attId.vpa',
        );
        final outRaf = await outFile.open(mode: FileMode.write);
        stagedFiles[attId] = outFile;
        var decodedTotal = 0;
        final b64Buf = StringBuffer();
        try {
          while (true) {
            final ch = await nextByte();
            if (ch == -1) {
              throw VaultDecryptionException('备份附件编码被截断: $attId');
            }
            if (ch == 0x22) break;
            if (ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D) {
              continue;
            }
            if (ch == 0x5C) {
              throw VaultDecryptionException('备份附件编码损坏: $attId');
            }
            b64Buf.writeCharCode(ch);
            if (b64Buf.length >= 65536) {
              final chunkStr = b64Buf.toString();
              b64Buf.clear();
              final decoded = base64Decode(chunkStr);
              decodedTotal += decoded.length;
              if (decodedTotal > maxVpaAttachmentWireBytes) {
                throw VaultDecryptionException('备份附件大小超出安全上限: $attId');
              }
              await outRaf.writeFrom(decoded);
            }
          }
          if (b64Buf.isNotEmpty) {
            final decoded = base64Decode(b64Buf.toString());
            decodedTotal += decoded.length;
            if (decodedTotal > maxVpaAttachmentWireBytes) {
              throw VaultDecryptionException('备份附件大小超出安全上限: $attId');
            }
            await outRaf.writeFrom(decoded);
          }
          await outRaf.flush();
        } on FormatException {
          throw VaultDecryptionException('备份附件编码损坏: $attId');
        } finally {
          await outRaf.close();
        }

        final sep = await skipWs();
        if (sep == 0x7D) return;
        if (sep != 0x2C) {
          throw VaultDecryptionException('备份附件索引格式损坏');
        }
        b = await skipWs();
      }
    }

    try {
      final first = await skipWs();
      if (first != 0x7B) {
        throw VaultDecryptionException('无效的保险库文件格式');
      }
      skeletonBytes.addByte(0x7B);
      var firstField = true;
      var b = await skipWs();
      while (b != 0x7D) {
        if (b != 0x22) {
          throw VaultDecryptionException('无效的保险库文件格式');
        }
        final key = await readJsonString();
        final colon = await skipWs();
        if (colon != 0x3A) {
          throw VaultDecryptionException('无效的保险库文件格式');
        }
        final valStart = await skipWs();
        if (valStart == -1) {
          throw VaultDecryptionException('无效的保险库文件格式');
        }
        if (key == 'attachments') {
          if (valStart == 0x7B) {
            await streamAttachmentsObject();
          } else if (valStart == 0x6E) {
            final tmp = BytesBuilder();
            await copyJsonValue(valStart, tmp);
          } else {
            throw VaultDecryptionException('备份附件索引格式损坏');
          }
        } else {
          if (!firstField) skeletonBytes.addByte(0x2C);
          firstField = false;
          skeletonBytes.add(utf8.encode('${jsonEncode(key)}:'));
          await copyJsonValue(valStart, skeletonBytes);
        }
        final sep = await skipWs();
        if (sep == 0x7D) break;
        if (sep != 0x2C) {
          throw VaultDecryptionException('无效的保险库文件格式');
        }
        b = await skipWs();
      }
      skeletonBytes.addByte(0x7D);
      return (
        skeletonJson: utf8.decode(skeletonBytes.takeBytes()),
        stagedFiles: stagedFiles,
      );
    } catch (_) {
      for (final f in stagedFiles.values) {
        try {
          if (await f.exists()) await f.delete();
        } on FileSystemException {
          // Best-effort cleanup.
        }
      }
      rethrow;
    } finally {
      await raf.close();
    }
  }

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
        authFailureMessage: '备份文件数据校验失败，文件可能已损坏',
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
