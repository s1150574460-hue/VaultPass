import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../crypto/native_crypto.dart';
import '../crypto/vault_crypto.dart';
import '../diagnostics/app_diagnostics.dart';

enum TotpAlgorithm { sha1, sha256, sha512 }

class TotpConfig {
  const TotpConfig({
    required this.secret,
    this.issuer = '',
    this.account = '',
    this.digits = 6,
    this.period = 30,
    this.algorithm = TotpAlgorithm.sha1,
  });

  final String secret;
  final String issuer;
  final String account;
  final int digits;
  final int period;
  final TotpAlgorithm algorithm;

  String toOtpAuthUri() {
    final trimmedIssuer = issuer.trim();
    final trimmedAccount = account.trim();
    final label = trimmedIssuer.isNotEmpty && trimmedAccount.isNotEmpty
        ? '$trimmedIssuer:$trimmedAccount'
        : (trimmedAccount.isNotEmpty
            ? trimmedAccount
            : (trimmedIssuer.isNotEmpty ? trimmedIssuer : 'Account'));
    final algoStr = switch (algorithm) {
      TotpAlgorithm.sha1 => 'SHA1',
      TotpAlgorithm.sha256 => 'SHA256',
      TotpAlgorithm.sha512 => 'SHA512',
    };
    final params = <String, String>{
      'secret': secret,
      if (trimmedIssuer.isNotEmpty) 'issuer': trimmedIssuer,
      'algorithm': algoStr,
      'digits': '$digits',
      'period': '$period',
    };
    return Uri(
      scheme: 'otpauth',
      host: 'totp',
      pathSegments: [label],
      queryParameters: params,
    ).toString();
  }

  static final RegExp _zeroWidthRegex = RegExp(r'[\uFEFF\u200B-\u200D]');
  static final RegExp _algoSepRegex = RegExp(r'[\s\-_]');
  static final RegExp _algoHmacPrefixRegex = RegExp(r'^HMAC');

  /// Parses either a raw Base32 secret, an `otpauth://totp/...` URI,
  /// or a single-entry Google Authenticator `otpauth-migration://` URI.
  static TotpConfig? parse(String rawInput) {
    final trimmed = rawInput.replaceAll(_zeroWidthRegex, '').trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.toLowerCase().startsWith('otpauth-migration://')) {
      final result = TotpService.parseImportPayload(trimmed);
      if (result != null && result.configs.length == 1) {
        return result.configs.first;
      }
      return null;
    }

    if (trimmed.toLowerCase().startsWith('otpauth://')) {
      final qIdx = trimmed.indexOf('?');
      final sanitizedUri = (qIdx > 0 && trimmed.substring(0, qIdx).contains('#'))
          ? '${trimmed.substring(0, qIdx).replaceAll('#', '%23')}${trimmed.substring(qIdx)}'
          : trimmed;
      final uri = Uri.tryParse(sanitizedUri);
      if (uri == null || uri.host.toLowerCase() != 'totp') return null;

      final String pathLabel;
      final Map<String, String> queryParams;
      try {
        final afterScheme = sanitizedUri.substring('otpauth://'.length);
        final pathEndInAfter =
            afterScheme.contains('?') ? afterScheme.indexOf('?') : afterScheme.length;
        final slashInAfter = afterScheme.indexOf('/');
        final rawPath = (slashInAfter >= 0 && slashInAfter < pathEndInAfter)
            ? afterScheme.substring(slashInAfter, pathEndInAfter)
            : '';
        pathLabel = rawPath
            .split('/')
            .where((s) => s.isNotEmpty)
            .map(Uri.decodeComponent)
            .join('/');
        queryParams = <String, String>{};
        for (final entry in uri.queryParameters.entries) {
          queryParams[entry.key.toLowerCase()] = entry.value;
        }
      } on ArgumentError {
        return null;
      } on FormatException {
        return null;
      }

      final secret = queryParams['secret'] ?? '';
      if (secret.trim().isEmpty) return null;

      var issuer = queryParams['issuer'] ?? '';
      var account = pathLabel;
      if (pathLabel.contains(':')) {
        final idx = pathLabel.indexOf(':');
        if (issuer.isEmpty) issuer = pathLabel.substring(0, idx).trim();
        account = pathLabel.substring(idx + 1).trim();
      }

      final digitsParam = queryParams['digits']?.trim();
      final int digits;
      if (digitsParam == null || digitsParam.isEmpty) {
        digits = 6;
      } else {
        final parsedDigits = int.tryParse(digitsParam);
        if (parsedDigits == null || parsedDigits < 6 || parsedDigits > 8) {
          return null;
        }
        digits = parsedDigits;
      }

      final periodParam = queryParams['period']?.trim();
      final int period;
      if (periodParam == null || periodParam.isEmpty) {
        period = 30;
      } else {
        final parsedPeriod = int.tryParse(periodParam);
        if (parsedPeriod == null || parsedPeriod <= 0) {
          return null;
        }
        period = parsedPeriod;
      }

      final algoParam = queryParams['algorithm']?.trim();
      final TotpAlgorithm algorithm;
      if (algoParam == null || algoParam.isEmpty) {
        algorithm = TotpAlgorithm.sha1;
      } else {
        final normalizedAlgo = algoParam
            .toUpperCase()
            .replaceAll(_algoSepRegex, '')
            .replaceFirst(_algoHmacPrefixRegex, '');
        switch (normalizedAlgo) {
          case 'SHA1':
            algorithm = TotpAlgorithm.sha1;
          case 'SHA256':
            algorithm = TotpAlgorithm.sha256;
          case 'SHA512':
            algorithm = TotpAlgorithm.sha512;
          default:
            return null;
        }
      }

      final normalized = normalizeBase32(secret);
      if (!_isValidBase32(normalized)) return null;

      return TotpConfig(
        secret: normalized,
        issuer: issuer,
        account: account,
        digits: digits,
        period: period,
        algorithm: algorithm,
      );
    }

    final normalized = normalizeBase32(trimmed);
    if (!_isValidBase32(normalized)) return null;
    return TotpConfig(secret: normalized);
  }

  static final RegExp _base32StripRegex = RegExp(r'[\s\-=]');
  static final RegExp _base32ValidRegex = RegExp(r'^[A-Z2-7]+$');

  static String normalizeBase32(String input) {
    return input.replaceAll(_base32StripRegex, '').toUpperCase();
  }

  static bool _isValidBase32(String normalized) {
    if (normalized.length < 2) return false;
    return _base32ValidRegex.hasMatch(normalized);
  }
}

class TotpImportResult {
  const TotpImportResult({
    required this.configs,
    this.isMigrationBatch = false,
    this.skippedHotpCount = 0,
  });

  final List<TotpConfig> configs;
  final bool isMigrationBatch;
  final int skippedHotpCount;
}

/// RFC 6238 TOTP generator supporting SHA-1 / SHA-256 / SHA-512
/// and Google Authenticator `otpauth-migration://` batch import.
class TotpService {
  static const _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  static final Hmac _hmacSha1 = Hmac.sha1();
  static final Hmac _hmacSha256 = Hmac.sha256();
  static final Hmac _hmacSha512 = Hmac.sha512();

  static String encodeBase32(Uint8List bytes) {
    if (bytes.isEmpty) return '';
    final out = StringBuffer();
    var buffer = 0;
    var bitsLeft = 0;
    for (final b in bytes) {
      buffer = (buffer << 8) | (b & 0xFF);
      bitsLeft += 8;
      while (bitsLeft >= 5) {
        out.write(_base32Alphabet[(buffer >> (bitsLeft - 5)) & 0x1F]);
        bitsLeft -= 5;
      }
    }
    if (bitsLeft > 0) {
      out.write(_base32Alphabet[(buffer << (5 - bitsLeft)) & 0x1F]);
    }
    return out.toString();
  }

  static Uint8List decodeBase32(String input) {
    final clean = TotpConfig.normalizeBase32(input);
    if (clean.isEmpty) {
      throw const FormatException('Empty Base32 secret');
    }
    var buffer = 0;
    var bitsLeft = 0;
    final outLen = (clean.length * 5) ~/ 8;
    if (outLen <= 0) {
      throw const FormatException('Empty Base32 decoded key');
    }
    final out = Uint8List(outLen);
    var outIdx = 0;

    for (var i = 0; i < clean.length; i++) {
      final code = clean.codeUnitAt(i);
      final int val;
      if (code >= 65 && code <= 90) {
        val = code - 65; // 'A'..'Z' -> 0..25
      } else if (code >= 50 && code <= 55) {
        val = code - 24; // '2'..'7' -> 26..31
      } else {
        out.fillRange(0, out.length, 0);
        throw FormatException('Invalid Base32 character: ${clean[i]}');
      }
      buffer = (buffer << 5) | val;
      bitsLeft += 5;
      if (bitsLeft >= 8 && outIdx < outLen) {
        out[outIdx++] = (buffer >> (bitsLeft - 8)) & 0xFF;
        bitsLeft -= 8;
      }
    }
    if (outIdx == 0) {
      throw const FormatException('Empty Base32 decoded key');
    }
    return outIdx == outLen ? out : Uint8List.sublistView(out, 0, outIdx);
  }

  static Future<String> generateCode(
    TotpConfig config, {
    DateTime? now,
  }) async {
    final time = (now ?? DateTime.now()).toUtc();
    final epochSeconds = time.millisecondsSinceEpoch ~/ 1000;
    final counter = epochSeconds ~/ config.period;

    final keyBytes = decodeBase32(config.secret);
    try {
      if (VaultCrypto.isNativeCryptoActive) {
        final algoId = switch (config.algorithm) {
          TotpAlgorithm.sha1 => 1,
          TotpAlgorithm.sha256 => 256,
          TotpAlgorithm.sha512 => 512,
        };
        final nativeCode = NativeCrypto.generateTotp(
          secretBytes: keyBytes,
          counter: counter,
          algorithm: algoId,
          digits: config.digits,
        );
        if (nativeCode != null) {
          return nativeCode.toString().padLeft(config.digits, '0');
        }
      }

      final counterBytes = Uint8List(8);
      var temp = counter;
      for (var i = 7; i >= 0; i--) {
        counterBytes[i] = temp & 0xFF;
        temp >>= 8;
      }

      final hmac = switch (config.algorithm) {
        TotpAlgorithm.sha1 => _hmacSha1,
        TotpAlgorithm.sha256 => _hmacSha256,
        TotpAlgorithm.sha512 => _hmacSha512,
      };

      final mac = await hmac.calculateMac(
        counterBytes,
        secretKey: SecretKey(keyBytes),
      );
      final hash = mac.bytes;

      final offset = hash.last & 0x0F;
      final binary = ((hash[offset] & 0x7F) << 24) |
          ((hash[offset + 1] & 0xFF) << 16) |
          ((hash[offset + 2] & 0xFF) << 8) |
          (hash[offset + 3] & 0xFF);

      var mod = 1;
      for (var i = 0; i < config.digits; i++) {
        mod *= 10;
      }
      final otp = binary % mod;
      return otp.toString().padLeft(config.digits, '0');
    } finally {
      VaultCrypto.zeroize(keyBytes);
    }
  }

  static int remainingSeconds(TotpConfig config, {DateTime? now}) {
    final epochSeconds =
        ((now ?? DateTime.now()).toUtc().millisecondsSinceEpoch) ~/ 1000;
    final elapsed = epochSeconds % config.period;
    return config.period - elapsed;
  }

  static String formatCode(String code) {
    if (code.length == 6) {
      return '${code.substring(0, 3)} ${code.substring(3)}';
    }
    if (code.length == 8) {
      return '${code.substring(0, 4)} ${code.substring(4)}';
    }
    return code;
  }

  /// Parses `otpauth-migration://offline?data=...`, `otpauth://totp/...`, or raw Base32 secret.
  static TotpImportResult? parseImportPayload(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.toLowerCase().startsWith('otpauth-migration://')) {
      return _parseGoogleMigrationUri(trimmed);
    }

    final single = TotpConfig.parse(trimmed);
    if (single != null) {
      return TotpImportResult(configs: [single]);
    }
    return null;
  }

  static TotpImportResult? _parseGoogleMigrationUri(String rawUri) {
    final uri = Uri.tryParse(rawUri);
    if (uri == null || uri.scheme.toLowerCase() != 'otpauth-migration') {
      return null;
    }
    final String? rawData;
    try {
      rawData = uri.queryParameters['data'];
    } on ArgumentError catch (e) {
      AppDiagnostics.record(
        'totp.migration',
        'Malformed percent-encoding in migration URI',
        error: e,
      );
      return null;
    }
    if (rawData == null || rawData.trim().isEmpty) return null;

    final Uint8List bytes;
    try {
      var normalized =
          rawData.trim().replaceAll(' ', '+').replaceAll('-', '+').replaceAll('_', '/');
      normalized = base64.normalize(normalized);
      bytes = Uint8List.fromList(base64Decode(normalized));
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'totp.migration',
        'Invalid Base64 in migration URI',
        error: e,
      );
      return null;
    }

    try {
      final reader = _ProtoReader(bytes);
      final configs = <TotpConfig>[];
      var skippedHotp = 0;

      while (!reader.isAtEnd) {
        final tag = reader.readVarint();
        final fieldNumber = tag >> 3;
        final wireType = tag & 0x07;
        if (fieldNumber == 1 && wireType == 2) {
          final entryBytes = reader.readBytes();
          final parsed = _parseOtpParameters(entryBytes);
          if (parsed.isHotp) {
            skippedHotp++;
          } else if (parsed.config != null) {
            configs.add(parsed.config!);
          }
        } else {
          reader.skipField(wireType);
        }
      }

      if (configs.isEmpty && skippedHotp == 0) return null;
      return TotpImportResult(
        configs: configs,
        isMigrationBatch: true,
        skippedHotpCount: skippedHotp,
      );
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'totp.migration',
        'Malformed protobuf in migration URI',
        error: e,
      );
      return null;
    } on RangeError catch (e) {
      AppDiagnostics.record(
        'totp.migration',
        'Malformed protobuf length in migration URI',
        error: e,
      );
      return null;
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  static ({TotpConfig? config, bool isHotp}) _parseOtpParameters(
    Uint8List bytes,
  ) {
    final reader = _ProtoReader(bytes);
    Uint8List secret = Uint8List(0);
    var name = '';
    var issuer = '';
    var algoVal = 1;
    var digitsVal = 1;
    var otpTypeVal = 2;

    while (!reader.isAtEnd) {
      final tag = reader.readVarint();
      final fieldNumber = tag >> 3;
      final wireType = tag & 0x07;

      switch (fieldNumber) {
        case 1 when wireType == 2:
          secret = reader.readBytes();
        case 2 when wireType == 2:
          name = utf8.decode(reader.readBytes(), allowMalformed: true).trim();
        case 3 when wireType == 2:
          issuer = utf8.decode(reader.readBytes(), allowMalformed: true).trim();
        case 4 when wireType == 0:
          algoVal = reader.readVarint();
        case 5 when wireType == 0:
          digitsVal = reader.readVarint();
        case 6 when wireType == 0:
          otpTypeVal = reader.readVarint();
        default:
          reader.skipField(wireType);
      }
    }

    // Google Authenticator OtpType: 1 = HOTP, 2 = TOTP, 0 = UNSPECIFIED
    if (otpTypeVal == 1) {
      return (config: null, isHotp: true);
    }
    if (secret.isEmpty) {
      return (config: null, isHotp: false);
    }

    var account = name;
    if (name.contains(':')) {
      final idx = name.indexOf(':');
      if (issuer.isEmpty) {
        issuer = name.substring(0, idx).trim();
      }
      account = name.substring(idx + 1).trim();
    }

    final algorithm = switch (algoVal) {
      2 => TotpAlgorithm.sha256,
      3 => TotpAlgorithm.sha512,
      4 => null, // ALGORITHM_MD5 is unsupported; avoid silently emitting wrong SHA1 codes
      _ => TotpAlgorithm.sha1,
    };
    if (algorithm == null) {
      return (config: null, isHotp: false);
    }
    final digits = switch (digitsVal) {
      2 => 8,
      3 => 7,
      _ => 6,
    };
    final base32Secret = encodeBase32(secret);
    if (base32Secret.isEmpty) {
      return (config: null, isHotp: false);
    }

    return (
      config: TotpConfig(
        secret: base32Secret,
        issuer: issuer,
        account: account,
        digits: digits,
        period: 30,
        algorithm: algorithm,
      ),
      isHotp: false,
    );
  }
}

class _ProtoReader {
  _ProtoReader(this._bytes);

  final Uint8List _bytes;
  int _offset = 0;

  bool get isAtEnd => _offset >= _bytes.length;

  int readVarint() {
    var result = 0;
    var shift = 0;
    while (_offset < _bytes.length) {
      final b = _bytes[_offset++];
      result |= (b & 0x7F) << shift;
      if ((b & 0x80) == 0) {
        return result;
      }
      shift += 7;
      if (shift > 63) {
        throw const FormatException('Malformed varint');
      }
    }
    throw const FormatException('Unexpected EOF in varint');
  }

  Uint8List readBytes() {
    final len = readVarint();
    if (len < 0 || _offset + len > _bytes.length) {
      throw const FormatException('Invalid length-delimited field');
    }
    final slice = Uint8List.sublistView(_bytes, _offset, _offset + len);
    _offset += len;
    return slice;
  }

  void skipField(int wireType) {
    switch (wireType) {
      case 0:
        readVarint();
      case 1:
        if (_offset + 8 > _bytes.length) {
          throw const FormatException('Unexpected EOF in 64-bit field');
        }
        _offset += 8;
      case 2:
        final len = readVarint();
        if (len < 0 || _offset + len > _bytes.length) {
          throw const FormatException('Unexpected EOF in bytes field');
        }
        _offset += len;
      case 5:
        if (_offset + 4 > _bytes.length) {
          throw const FormatException('Unexpected EOF in 32-bit field');
        }
        _offset += 4;
      default:
        throw FormatException('Unsupported wire type: $wireType');
    }
  }
}
