import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import '../diagnostics/app_diagnostics.dart';

typedef _AbiVersionNative = Uint32 Function();
typedef _AbiVersionDart = int Function();

typedef _VpAllocNative = Pointer<Uint8> Function(IntPtr len);
typedef _VpAllocDart = Pointer<Uint8> Function(int len);

typedef _VpFreeZeroizeNative = Void Function(Pointer<Uint8> ptr, IntPtr len);
typedef _VpFreeZeroizeDart = void Function(Pointer<Uint8> ptr, int len);

typedef _DeriveKekNative = Int32 Function(
  Pointer<Uint8> passwordPtr,
  IntPtr passwordLen,
  Pointer<Uint8> saltPtr,
  IntPtr saltLen,
  Uint32 memoryKiB,
  Uint32 iterations,
  Uint32 parallelism,
  Pointer<Uint8> outPtr,
  IntPtr outLen,
);
typedef _DeriveKekDart = int Function(
  Pointer<Uint8> passwordPtr,
  int passwordLen,
  Pointer<Uint8> saltPtr,
  int saltLen,
  int memoryKiB,
  int iterations,
  int parallelism,
  Pointer<Uint8> outPtr,
  int outLen,
);

typedef _AesGcmEncryptNative = Int32 Function(
  Pointer<Uint8> keyPtr,
  IntPtr keyLen,
  Pointer<Uint8> noncePtr,
  IntPtr nonceLen,
  Pointer<Uint8> aadPtr,
  IntPtr aadLen,
  Pointer<Uint8> plaintextPtr,
  IntPtr plaintextLen,
  Pointer<Uint8> outCiphertextPtr,
  Pointer<Uint8> outTagPtr,
);
typedef _AesGcmEncryptDart = int Function(
  Pointer<Uint8> keyPtr,
  int keyLen,
  Pointer<Uint8> noncePtr,
  int nonceLen,
  Pointer<Uint8> aadPtr,
  int aadLen,
  Pointer<Uint8> plaintextPtr,
  int plaintextLen,
  Pointer<Uint8> outCiphertextPtr,
  Pointer<Uint8> outTagPtr,
);

typedef _AesGcmDecryptNative = Int32 Function(
  Pointer<Uint8> keyPtr,
  IntPtr keyLen,
  Pointer<Uint8> noncePtr,
  IntPtr nonceLen,
  Pointer<Uint8> aadPtr,
  IntPtr aadLen,
  Pointer<Uint8> ciphertextPtr,
  IntPtr ciphertextLen,
  Pointer<Uint8> tagPtr,
  IntPtr tagLen,
  Pointer<Uint8> outPlaintextPtr,
);
typedef _AesGcmDecryptDart = int Function(
  Pointer<Uint8> keyPtr,
  int keyLen,
  Pointer<Uint8> noncePtr,
  int nonceLen,
  Pointer<Uint8> aadPtr,
  int aadLen,
  Pointer<Uint8> ciphertextPtr,
  int ciphertextLen,
  Pointer<Uint8> tagPtr,
  int tagLen,
  Pointer<Uint8> outPlaintextPtr,
);

typedef _TotpGenerateNative = Int32 Function(
  Pointer<Uint8> secretPtr,
  IntPtr secretLen,
  Uint64 counter,
  Uint32 algorithm,
  Uint32 digits,
  Pointer<Uint32> outCode,
);
typedef _TotpGenerateDart = int Function(
  Pointer<Uint8> secretPtr,
  int secretLen,
  int counter,
  int algorithm,
  int digits,
  Pointer<Uint32> outCode,
);

typedef _ZxcvbnEvaluateNative = Int32 Function(
  Pointer<Uint8> passwordPtr,
  IntPtr passwordLen,
  Pointer<Uint8> userInputsPtr,
  IntPtr userInputsLen,
  Pointer<Uint8> outScore,
  Pointer<Double> outGuessesLog10,
  Pointer<Uint32> outWarningCode,
  Pointer<Uint32> outSuggestionMask,
);
typedef _ZxcvbnEvaluateDart = int Function(
  Pointer<Uint8> passwordPtr,
  int passwordLen,
  Pointer<Uint8> userInputsPtr,
  int userInputsLen,
  Pointer<Uint8> outScore,
  Pointer<Double> outGuessesLog10,
  Pointer<Uint32> outWarningCode,
  Pointer<Uint32> outSuggestionMask,
);

class NativeZxcvbnResult {
  const NativeZxcvbnResult({
    required this.score,
    required this.guessesLog10,
    required this.warningCode,
    required this.suggestionMask,
  });

  final int score;
  final double guessesLog10;
  final int warningCode;
  final int suggestionMask;
}

class NativeCryptoAuthException implements Exception {
  const NativeCryptoAuthException();
}

/// FFI bindings to the native Rust `vaultpass_crypto` dynamic library
/// providing native-speed Argon2id, AES-256-GCM, TOTP, zxcvbn, and `zeroize`/`mlock`/`VirtualLock` buffers.
class NativeCrypto {
  static const int expectedAbiVersion = 2;
  static const int errInvalidArg = -1;
  static const int errKdfFailed = -2;
  static const int errAuthFailed = -3;
  static const int errCryptoFailed = -4;

  static String? _loadFailureReason;
  static final _NativeBindings? _bindings = _loadBindings();

  static bool get isAvailable => _bindings != null;
  static String? get loadFailureReason => _loadFailureReason;

  static _NativeBindings? _loadBindings() {
    final DynamicLibrary? lib = _openPlatformLibrary();
    if (lib == null) return null;

    try {
      final abiFn = lib.lookupFunction<_AbiVersionNative, _AbiVersionDart>(
        'vp_crypto_abi_version',
      );
      final actualAbi = abiFn();
      if (actualAbi != expectedAbiVersion) {
        _loadFailureReason =
            'Native crypto ABI mismatch (expected $expectedAbiVersion, got $actualAbi)';
        AppDiagnostics.record(
          'crypto.native',
          _loadFailureReason!,
          level: AppDiagnosticLevel.error,
        );
        return null;
      }

      final bindings = _NativeBindings(
        alloc: lib.lookupFunction<_VpAllocNative, _VpAllocDart>('vp_alloc'),
        freeZeroize:
            lib.lookupFunction<_VpFreeZeroizeNative, _VpFreeZeroizeDart>(
          'vp_free_zeroize',
        ),
        deriveKek: lib.lookupFunction<_DeriveKekNative, _DeriveKekDart>(
          'vp_derive_kek_argon2id',
        ),
        aesEncrypt:
            lib.lookupFunction<_AesGcmEncryptNative, _AesGcmEncryptDart>(
          'vp_aes256_gcm_encrypt',
        ),
        aesDecrypt:
            lib.lookupFunction<_AesGcmDecryptNative, _AesGcmDecryptDart>(
          'vp_aes256_gcm_decrypt',
        ),
        totpGenerate:
            lib.lookupFunction<_TotpGenerateNative, _TotpGenerateDart>(
          'vp_totp_generate',
        ),
        zxcvbnEvaluate:
            lib.lookupFunction<_ZxcvbnEvaluateNative, _ZxcvbnEvaluateDart>(
          'vp_zxcvbn_evaluate',
        ),
      );
      _loadFailureReason = null;
      return bindings;
    } on ArgumentError catch (e) {
      _loadFailureReason = 'Native crypto symbol lookup failed: $e';
      AppDiagnostics.record(
        'crypto.native',
        'Native crypto symbol lookup failed',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      return null;
    }
  }

  static DynamicLibrary? _openPlatformLibrary() {
    final errors = <String>[];
    if (Platform.isAndroid) {
      try {
        return DynamicLibrary.open('libvaultpass_crypto.so');
      } on ArgumentError catch (e) {
        errors.add('libvaultpass_crypto.so: $e');
      }
    } else if (Platform.isIOS) {
      try {
        return DynamicLibrary.open('VaultPassCrypto.framework/VaultPassCrypto');
      } on ArgumentError catch (e) {
        errors.add('VaultPassCrypto.framework: $e');
      }
      try {
        final proc = DynamicLibrary.process();
        if (proc.providesSymbol('vp_crypto_abi_version')) {
          return proc;
        }
        errors.add('process: vp_crypto_abi_version symbol not found');
      } on ArgumentError catch (e) {
        errors.add('process: $e');
      }
    } else if (Platform.isMacOS) {
      final sep = Platform.pathSeparator;
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final candidates = <String>[
        '$exeDir$sep..${sep}Frameworks${sep}libvaultpass_crypto.dylib',
        'VaultPassCrypto.framework/VaultPassCrypto',
        'libvaultpass_crypto.dylib',
        '${Directory.current.path}${sep}rust${sep}vaultpass_crypto${sep}target${sep}release${sep}libvaultpass_crypto.dylib',
      ];
      for (final path in candidates) {
        try {
          final isFilePath =
              path.contains(sep) && !path.endsWith('.framework/VaultPassCrypto');
          if (!isFilePath || File(path).existsSync()) {
            return DynamicLibrary.open(path);
          }
        } on ArgumentError catch (e) {
          errors.add('$path: $e');
        } on FileSystemException catch (e) {
          errors.add('$path: $e');
        }
      }
    } else if (Platform.isWindows) {
      final sep = Platform.pathSeparator;
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final candidates = <String>[
        '$exeDir${sep}vaultpass_crypto.dll',
        'vaultpass_crypto.dll',
        '${Directory.current.path}${sep}rust${sep}vaultpass_crypto${sep}target${sep}release${sep}vaultpass_crypto.dll',
      ];
      for (final path in candidates) {
        try {
          if (path == 'vaultpass_crypto.dll' || File(path).existsSync()) {
            return DynamicLibrary.open(path);
          }
        } on ArgumentError catch (e) {
          errors.add('$path: $e');
        } on FileSystemException catch (e) {
          errors.add('$path: $e');
        }
      }
    } else if (Platform.isLinux) {
      final sep = Platform.pathSeparator;
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final candidates = <String>[
        '$exeDir${sep}lib${sep}libvaultpass_crypto.so',
        '$exeDir${sep}libvaultpass_crypto.so',
        'libvaultpass_crypto.so',
        '${Directory.current.path}${sep}rust${sep}vaultpass_crypto${sep}target${sep}release${sep}libvaultpass_crypto.so',
      ];
      for (final path in candidates) {
        try {
          if (path == 'libvaultpass_crypto.so' || File(path).existsSync()) {
            return DynamicLibrary.open(path);
          }
        } on ArgumentError catch (e) {
          errors.add('$path: $e');
        } on FileSystemException catch (e) {
          errors.add('$path: $e');
        }
      }
    }
    _loadFailureReason = errors.isEmpty
        ? 'Native crypto library not found for ${Platform.operatingSystem}'
        : errors.join('; ');
    AppDiagnostics.record(
      'crypto.native',
      'Native crypto library unavailable; falling back to pure Dart',
      error: _loadFailureReason,
      level: AppDiagnosticLevel.warning,
    );
    return null;
  }

  static Pointer<Uint8> _allocBytes(_NativeBindings b, int length) {
    if (length <= 0) return nullptr;
    final ptr = b.alloc(length);
    if (ptr == nullptr) {
      throw StateError('Native crypto allocation failed ($length B)');
    }
    return ptr;
  }

  static Pointer<Uint8> _allocCopy(
    _NativeBindings b,
    Uint8List? bytes,
  ) {
    if (bytes == null || bytes.isEmpty) return nullptr;
    final ptr = _allocBytes(b, bytes.length);
    ptr.asTypedList(bytes.length).setAll(0, bytes);
    return ptr;
  }

  static Uint8List? deriveKekArgon2id({
    required Uint8List passwordBytes,
    required Uint8List saltBytes,
    required int memoryKiB,
    required int iterations,
    required int parallelism,
    int hashLength = 32,
  }) {
    final b = _bindings;
    if (b == null) return null;

    Pointer<Uint8> pwdPtr = nullptr;
    Pointer<Uint8> saltPtr = nullptr;
    Pointer<Uint8> outPtr = nullptr;
    try {
      pwdPtr = _allocCopy(b, passwordBytes);
      saltPtr = _allocCopy(b, saltBytes);
      outPtr = _allocBytes(b, hashLength);

      final rc = b.deriveKek(
        pwdPtr,
        passwordBytes.length,
        saltPtr,
        saltBytes.length,
        memoryKiB,
        iterations,
        parallelism,
        outPtr,
        hashLength,
      );
      if (rc != 0) {
        throw StateError('Native Argon2id failed with code $rc');
      }
      return Uint8List.fromList(outPtr.asTypedList(hashLength));
    } finally {
      b.freeZeroize(pwdPtr, passwordBytes.length);
      b.freeZeroize(saltPtr, saltBytes.length);
      b.freeZeroize(outPtr, hashLength);
    }
  }

  static ({Uint8List ciphertext, Uint8List tag})? encryptAes256Gcm({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List plaintext,
    Uint8List? aad,
  }) {
    final b = _bindings;
    if (b == null) return null;

    final aadBytes = aad ?? Uint8List(0);
    Pointer<Uint8> keyPtr = nullptr;
    Pointer<Uint8> noncePtr = nullptr;
    Pointer<Uint8> aadPtr = nullptr;
    Pointer<Uint8> plainPtr = nullptr;
    Pointer<Uint8> cipherPtr = nullptr;
    Pointer<Uint8> tagPtr = nullptr;
    try {
      keyPtr = _allocCopy(b, key);
      noncePtr = _allocCopy(b, nonce);
      aadPtr = _allocCopy(b, aadBytes);
      plainPtr = _allocCopy(b, plaintext);
      cipherPtr = _allocBytes(b, plaintext.length);
      tagPtr = _allocBytes(b, 16);

      final rc = b.aesEncrypt(
        keyPtr,
        key.length,
        noncePtr,
        nonce.length,
        aadPtr,
        aadBytes.length,
        plainPtr,
        plaintext.length,
        cipherPtr,
        tagPtr,
      );
      if (rc != 0) {
        throw StateError('Native AES-256-GCM encrypt failed with code $rc');
      }

      final cipher = plaintext.isEmpty
          ? Uint8List(0)
          : Uint8List.fromList(cipherPtr.asTypedList(plaintext.length));
      final tag = Uint8List.fromList(tagPtr.asTypedList(16));
      return (ciphertext: cipher, tag: tag);
    } finally {
      b.freeZeroize(keyPtr, key.length);
      b.freeZeroize(noncePtr, nonce.length);
      b.freeZeroize(aadPtr, aadBytes.length);
      b.freeZeroize(plainPtr, plaintext.length);
      b.freeZeroize(cipherPtr, plaintext.length);
      b.freeZeroize(tagPtr, 16);
    }
  }

  static Uint8List? decryptAes256Gcm({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List ciphertext,
    required Uint8List tag,
    Uint8List? aad,
  }) {
    final b = _bindings;
    if (b == null) return null;

    final aadBytes = aad ?? Uint8List(0);
    Pointer<Uint8> keyPtr = nullptr;
    Pointer<Uint8> noncePtr = nullptr;
    Pointer<Uint8> aadPtr = nullptr;
    Pointer<Uint8> cipherPtr = nullptr;
    Pointer<Uint8> tagPtr = nullptr;
    Pointer<Uint8> plainPtr = nullptr;
    try {
      keyPtr = _allocCopy(b, key);
      noncePtr = _allocCopy(b, nonce);
      aadPtr = _allocCopy(b, aadBytes);
      cipherPtr = _allocCopy(b, ciphertext);
      tagPtr = _allocCopy(b, tag);
      plainPtr = _allocBytes(b, ciphertext.length);

      final rc = b.aesDecrypt(
        keyPtr,
        key.length,
        noncePtr,
        nonce.length,
        aadPtr,
        aadBytes.length,
        cipherPtr,
        ciphertext.length,
        tagPtr,
        tag.length,
        plainPtr,
      );
      if (rc == errAuthFailed) {
        throw const NativeCryptoAuthException();
      }
      if (rc != 0) {
        throw StateError('Native AES-256-GCM decrypt failed with code $rc');
      }

      return ciphertext.isEmpty
          ? Uint8List(0)
          : Uint8List.fromList(plainPtr.asTypedList(ciphertext.length));
    } finally {
      b.freeZeroize(keyPtr, key.length);
      b.freeZeroize(noncePtr, nonce.length);
      b.freeZeroize(aadPtr, aadBytes.length);
      b.freeZeroize(cipherPtr, ciphertext.length);
      b.freeZeroize(tagPtr, tag.length);
      b.freeZeroize(plainPtr, ciphertext.length);
    }
  }

  /// Generates an integer TOTP code via native Rust HMAC-SHA1/256/512.
  /// [algorithm]: `1` (SHA1), `256` (SHA256), `512` (SHA512).
  static int? generateTotp({
    required Uint8List secretBytes,
    required int counter,
    required int algorithm,
    required int digits,
  }) {
    final b = _bindings;
    if (b == null) return null;

    Pointer<Uint8> secretPtr = nullptr;
    Pointer<Uint8> outRaw = nullptr;
    try {
      secretPtr = _allocCopy(b, secretBytes);
      outRaw = _allocBytes(b, 4);
      final outCode = outRaw.cast<Uint32>();
      final rc = b.totpGenerate(
        secretPtr,
        secretBytes.length,
        counter,
        algorithm,
        digits,
        outCode,
      );
      if (rc != 0) return null;
      return outCode.value;
    } finally {
      b.freeZeroize(secretPtr, secretBytes.length);
      b.freeZeroize(outRaw, 4);
    }
  }

  /// Evaluates password strength via the native Rust `zxcvbn` engine.
  static NativeZxcvbnResult? evaluatePasswordZxcvbn(
    String password, {
    List<String> userInputs = const [],
  }) {
    final b = _bindings;
    if (b == null) return null;

    final pwdBytes = Uint8List.fromList(utf8.encode(password));
    final nonEmptyInputs =
        userInputs.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final inputsBytes = nonEmptyInputs.isEmpty
        ? Uint8List(0)
        : Uint8List.fromList(utf8.encode(nonEmptyInputs.join('\x00')));

    Pointer<Uint8> pwdPtr = nullptr;
    Pointer<Uint8> inputsPtr = nullptr;
    Pointer<Uint8> outScoreRaw = nullptr;
    Pointer<Uint8> outLog10Raw = nullptr;
    Pointer<Uint8> outWarnRaw = nullptr;
    Pointer<Uint8> outSuggRaw = nullptr;

    try {
      pwdPtr = _allocCopy(b, pwdBytes);
      inputsPtr = _allocCopy(b, inputsBytes);
      outScoreRaw = b.alloc(1);
      outLog10Raw = b.alloc(8);
      outWarnRaw = b.alloc(4);
      outSuggRaw = b.alloc(4);

      if (outScoreRaw == nullptr ||
          outLog10Raw == nullptr ||
          outWarnRaw == nullptr ||
          outSuggRaw == nullptr) {
        return null;
      }

      final outScore = outScoreRaw.cast<Uint8>();
      final outLog10 = outLog10Raw.cast<Double>();
      final outWarn = outWarnRaw.cast<Uint32>();
      final outSugg = outSuggRaw.cast<Uint32>();

      final rc = b.zxcvbnEvaluate(
        pwdPtr,
        pwdBytes.length,
        inputsPtr,
        inputsBytes.length,
        outScore,
        outLog10,
        outWarn,
        outSugg,
      );
      if (rc != 0) return null;

      return NativeZxcvbnResult(
        score: outScore.value.clamp(0, 4),
        guessesLog10: outLog10.value,
        warningCode: outWarn.value,
        suggestionMask: outSugg.value,
      );
    } finally {
      pwdBytes.fillRange(0, pwdBytes.length, 0);
      inputsBytes.fillRange(0, inputsBytes.length, 0);
      b.freeZeroize(pwdPtr, pwdBytes.length);
      b.freeZeroize(inputsPtr, inputsBytes.length);
      b.freeZeroize(outScoreRaw, 1);
      b.freeZeroize(outLog10Raw, 8);
      b.freeZeroize(outWarnRaw, 4);
      b.freeZeroize(outSuggRaw, 4);
    }
  }
}

class _NativeBindings {
  const _NativeBindings({
    required this.alloc,
    required this.freeZeroize,
    required this.deriveKek,
    required this.aesEncrypt,
    required this.aesDecrypt,
    required this.totpGenerate,
    required this.zxcvbnEvaluate,
  });

  final _VpAllocDart alloc;
  final _VpFreeZeroizeDart freeZeroize;
  final _DeriveKekDart deriveKek;
  final _AesGcmEncryptDart aesEncrypt;
  final _AesGcmDecryptDart aesDecrypt;
  final _TotpGenerateDart totpGenerate;
  final _ZxcvbnEvaluateDart zxcvbnEvaluate;
}
