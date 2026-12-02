import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/totp/qr_image_decoder.dart';
import 'package:vaultpass/core/totp/totp_service.dart';

List<int> _encodeVarint(int value) {
  final out = <int>[];
  var v = value;
  while (true) {
    if ((v & ~0x7F) == 0) {
      out.add(v);
      break;
    }
    out.add((v & 0x7F) | 0x80);
    v >>= 7;
  }
  return out;
}

List<int> _pbBytes(int fieldNumber, List<int> data) => [
      ..._encodeVarint((fieldNumber << 3) | 2),
      ..._encodeVarint(data.length),
      ...data,
    ];

List<int> _pbVarint(int fieldNumber, int value) => [
      ..._encodeVarint((fieldNumber << 3) | 0),
      ..._encodeVarint(value),
    ];

void main() {
  group('TotpService RFC 6238 vectors & migration import', () {
    // Base32 of "12345678901234567890" (20 bytes) = GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ
    const sha1Secret = 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ';

    test('matches RFC 6238 SHA-1 test vectors', () async {
      final cfg = TotpConfig(
        secret: sha1Secret,
        digits: 8,
        period: 30,
        algorithm: TotpAlgorithm.sha1,
      );

      expect(
        await TotpService.generateCode(
          cfg,
          now: DateTime.fromMillisecondsSinceEpoch(59 * 1000, isUtc: true),
        ),
        '94287082',
      );
      expect(
        await TotpService.generateCode(
          cfg,
          now: DateTime.fromMillisecondsSinceEpoch(1111111109 * 1000, isUtc: true),
        ),
        '07081804',
      );
      expect(
        await TotpService.generateCode(
          cfg,
          now: DateTime.fromMillisecondsSinceEpoch(1234567890 * 1000, isUtc: true),
        ),
        '89005924',
      );
    });

    test('parses otpauth URI and normalizes whitespace in Base32 secrets', () {
      final parsed = TotpConfig.parse(
        'otpauth://totp/GitHub:alice%40example.com?secret=jbsw y3dp ehp k3pxp&issuer=GitHub&digits=6&period=30&algorithm=SHA256',
      );
      expect(parsed, isNotNull);
      expect(parsed!.issuer, 'GitHub');
      expect(parsed.account, 'alice@example.com');
      expect(parsed.secret, 'JBSWY3DPEHPK3PXP');
      expect(parsed.algorithm, TotpAlgorithm.sha256);
      expect(parsed.digits, 6);
    });

    test('encodeBase32 and toOtpAuthUri round-trip cleanly', () {
      final raw = TotpService.decodeBase32('JBSWY3DPEHPK3PXP');
      expect(TotpService.encodeBase32(raw), 'JBSWY3DPEHPK3PXP');

      const cfg = TotpConfig(
        secret: 'JBSWY3DPEHPK3PXP',
        issuer: 'GitHub',
        account: 'alice@example.com',
        digits: 8,
        period: 30,
        algorithm: TotpAlgorithm.sha256,
      );
      final roundTripped = TotpConfig.parse(cfg.toOtpAuthUri());
      expect(roundTripped, isNotNull);
      expect(roundTripped!.issuer, 'GitHub');
      expect(roundTripped.account, 'alice@example.com');
      expect(roundTripped.secret, 'JBSWY3DPEHPK3PXP');
      expect(roundTripped.digits, 8);
      expect(roundTripped.algorithm, TotpAlgorithm.sha256);
    });

    test('parses Google Authenticator otpauth-migration batch payload and skips HOTP',
        () {
      final secret1 = TotpService.decodeBase32('JBSWY3DPEHPK3PXP');
      final secret2 = TotpService.decodeBase32(sha1Secret);

      final otp1 = [
        ..._pbBytes(1, secret1),
        ..._pbBytes(2, utf8.encode('GitHub:alice@example.com')),
        ..._pbBytes(3, utf8.encode('GitHub')),
        ..._pbVarint(4, 1), // SHA1
        ..._pbVarint(5, 1), // SIX digits
        ..._pbVarint(6, 2), // TOTP
      ];
      final otp2 = [
        ..._pbBytes(1, secret2),
        ..._pbBytes(2, utf8.encode('bob@google.com')),
        ..._pbBytes(3, utf8.encode('Google')),
        ..._pbVarint(4, 2), // SHA256
        ..._pbVarint(5, 2), // EIGHT digits
        ..._pbVarint(6, 2), // TOTP
      ];
      final otpHotp = [
        ..._pbBytes(1, secret1),
        ..._pbBytes(2, utf8.encode('legacy-token')),
        ..._pbVarint(6, 1), // HOTP -> skipped
      ];

      final payload = [
        ..._pbBytes(1, otp1),
        ..._pbBytes(1, otp2),
        ..._pbBytes(1, otpHotp),
      ];
      final uri =
          'otpauth-migration://offline?data=${Uri.encodeQueryComponent(base64Encode(payload))}';

      final result = TotpService.parseImportPayload(uri);
      expect(result, isNotNull);
      expect(result!.isMigrationBatch, isTrue);
      expect(result.skippedHotpCount, 1);
      expect(result.configs.length, 2);

      expect(result.configs[0].issuer, 'GitHub');
      expect(result.configs[0].account, 'alice@example.com');
      expect(result.configs[0].secret, 'JBSWY3DPEHPK3PXP');
      expect(result.configs[0].algorithm, TotpAlgorithm.sha1);
      expect(result.configs[0].digits, 6);

      expect(result.configs[1].issuer, 'Google');
      expect(result.configs[1].account, 'bob@google.com');
      expect(result.configs[1].secret, sha1Secret);
      expect(result.configs[1].algorithm, TotpAlgorithm.sha256);
      expect(result.configs[1].digits, 8);
    });

    test('QrImageDecoder returns null safely for invalid image bytes',
        () async {
      final decoded =
          await QrImageDecoder.decodeFromBytes(Uint8List.fromList([1, 2, 3, 4]));
      expect(decoded, isNull);
    });

    test('Rust native TOTP matches pure Dart across SHA1, SHA256, SHA512',
        () async {
      if (!Platform.isWindows) return;
      expect(VaultCrypto.isNativeCryptoActive, isTrue);

      final testTime = DateTime.fromMillisecondsSinceEpoch(59 * 1000, isUtc: true);
      final secrets = [
        TotpAlgorithm.sha1,
        TotpAlgorithm.sha256,
        TotpAlgorithm.sha512,
      ];
      try {
        for (final algo in secrets) {
          const cfg = TotpConfig(
            secret: 'JBSWY3DPEHPK3PXP',
            digits: 8,
            period: 30,
          );
          final algoCfg = TotpConfig(
            secret: cfg.secret,
            digits: 8,
            period: 30,
            algorithm: algo,
          );
          VaultCrypto.preferNativeBackend = true;
          final rustCode = await TotpService.generateCode(algoCfg, now: testTime);
          VaultCrypto.preferNativeBackend = false;
          final dartCode = await TotpService.generateCode(algoCfg, now: testTime);
          expect(rustCode, equals(dartCode), reason: 'Mismatch on $algo');
        }
      } finally {
        VaultCrypto.preferNativeBackend = true;
      }
    });
  });
}
