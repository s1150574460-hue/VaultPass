import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zxing2/qrcode.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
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

    test('QrImageDecoder decodes valid QR RGBA and PNG bytes', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const payload = 'otpauth://totp/GitHub:alice?secret=JBSWY3DPEHPK3PXP';
      final qr = Encoder.encode(payload, ErrorCorrectionLevel.l);
      final matrix = qr.matrix!;
      const scale = 4;
      const quiet = 4;
      final w = (matrix.width + quiet * 2) * scale;
      final h = (matrix.height + quiet * 2) * scale;
      final rgba = Uint8List(w * h * 4);
      rgba.fillRange(0, rgba.length, 255);
      for (var my = 0; my < matrix.height; my++) {
        for (var mx = 0; mx < matrix.width; mx++) {
          if (matrix.get(mx, my) == 1) {
            final startY = (my + quiet) * scale;
            final startX = (mx + quiet) * scale;
            for (var dy = 0; dy < scale; dy++) {
              for (var dx = 0; dx < scale; dx++) {
                final off = ((startY + dy) * w + (startX + dx)) * 4;
                rgba[off] = 0;
                rgba[off + 1] = 0;
                rgba[off + 2] = 0;
                rgba[off + 3] = 255;
              }
            }
          }
        }
      }
      expect(QrImageDecoder.decodeRgbaSync(rgba, w, h), payload);

      // Wrap raw RGBA scanlines in a minimal valid PNG and test decodeFromBytes via dart:ui
      final rawScanlines = BytesBuilder(copy: false);
      for (var y = 0; y < h; y++) {
        rawScanlines.addByte(0); // filter type 0
        rawScanlines.add(rgba.sublist(y * w * 4, (y + 1) * w * 4));
      }
      final idatData = zlib.encode(rawScanlines.takeBytes());
      int crc32(List<int> data) {
        var crc = 0xFFFFFFFF;
        for (final b in data) {
          crc ^= b;
          for (var i = 0; i < 8; i++) {
            crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
          }
        }
        return crc ^ 0xFFFFFFFF;
      }

      List<int> pngChunk(String type, List<int> data) {
        final typeBytes = ascii.encode(type);
        final out = BytesBuilder(copy: false);
        final len = ByteData(4)..setUint32(0, data.length);
        out.add(len.buffer.asUint8List());
        out.add(typeBytes);
        out.add(data);
        final crcInput = [...typeBytes, ...data];
        final crcBuf = ByteData(4)..setUint32(0, crc32(crcInput));
        out.add(crcBuf.buffer.asUint8List());
        return out.takeBytes();
      }

      final ihdr = ByteData(13)
        ..setUint32(0, w)
        ..setUint32(4, h)
        ..setUint8(8, 8) // bit depth
        ..setUint8(9, 6) // RGBA
        ..setUint8(10, 0)
        ..setUint8(11, 0)
        ..setUint8(12, 0);
      final png = BytesBuilder(copy: false)
        ..add([137, 80, 78, 71, 13, 10, 26, 10])
        ..add(pngChunk('IHDR', ihdr.buffer.asUint8List()))
        ..add(pngChunk('IDAT', idatData))
        ..add(pngChunk('IEND', const []));
      final decodedPng =
          await QrImageDecoder.decodeFromBytes(png.takeBytes());
      expect(decodedPng, payload);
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

    test('parses % in labels, round-trips special characters, and handles # before ?',
        () {
      final percentParsed = TotpConfig.parse(
        'otpauth://totp/50%25Off:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=50%25Off',
      );
      expect(percentParsed, isNotNull);
      expect(percentParsed!.issuer, '50%Off');
      expect(percentParsed.account, 'alice@example.com');

      const specialCfg = TotpConfig(
        secret: 'JBSWY3DPEHPK3PXP',
        issuer: 'Corp 100% / Team',
        account: '测试:用户/1',
        digits: 6,
        period: 30,
        algorithm: TotpAlgorithm.sha256,
      );
      final roundTripped = TotpConfig.parse(specialCfg.toOtpAuthUri());
      expect(roundTripped, isNotNull);
      expect(roundTripped!.issuer, 'Corp 100% / Team');
      expect(roundTripped.account, '测试:用户/1');
      expect(roundTripped.algorithm, TotpAlgorithm.sha256);

      final hashParsed = TotpConfig.parse(
        'otpauth://totp/App#1:user@example.com?secret=JBSWY3DPEHPK3PXP&issuer=App%231',
      );
      expect(hashParsed, isNotNull);
      expect(hashParsed!.secret, 'JBSWY3DPEHPK3PXP');
      expect(hashParsed.account, 'user@example.com');
    });

    test('supports case-insensitive query keys and common algorithm aliases', () {
      final upperParams = TotpConfig.parse(
        'otpauth://totp/Service:alice?SECRET=JBSWY3DPEHPK3PXP&ISSUER=Service&ALGORITHM=SHA-256&DIGITS=8&PERIOD=60',
      );
      expect(upperParams, isNotNull);
      expect(upperParams!.secret, 'JBSWY3DPEHPK3PXP');
      expect(upperParams.issuer, 'Service');
      expect(upperParams.algorithm, TotpAlgorithm.sha256);
      expect(upperParams.digits, 8);
      expect(upperParams.period, 60);

      for (final alias in ['SHA-1', 'HMAC-SHA1', 'sha1']) {
        final cfg = TotpConfig.parse(
          'otpauth://totp/Test?secret=JBSWY3DPEHPK3PXP&algorithm=$alias',
        );
        expect(cfg?.algorithm, TotpAlgorithm.sha1, reason: alias);
      }
      for (final alias in ['SHA-256', 'HmacSHA256', 'HMAC_SHA256']) {
        final cfg = TotpConfig.parse(
          'otpauth://totp/Test?secret=JBSWY3DPEHPK3PXP&algorithm=$alias',
        );
        expect(cfg?.algorithm, TotpAlgorithm.sha256, reason: alias);
      }
      for (final alias in ['SHA-512', 'HmacSHA512', 'HMAC_SHA512']) {
        final cfg = TotpConfig.parse(
          'otpauth://totp/Test?secret=JBSWY3DPEHPK3PXP&algorithm=$alias',
        );
        expect(cfg?.algorithm, TotpAlgorithm.sha512, reason: alias);
      }
    });

    test('rejects 1-char Base32 secrets and parses single-entry migration URI', () {
      expect(TotpConfig.parse('A'), isNull);
      expect(TotpConfig.parse(''), isNull);
      expect(() => TotpService.decodeBase32('A'), throwsFormatException);

      final secretBytes = TotpService.decodeBase32('JBSWY3DPEHPK3PXP');
      final otpSingle = [
        ..._pbBytes(1, secretBytes),
        ..._pbBytes(2, utf8.encode('GitHub:alice@example.com')),
        ..._pbBytes(3, utf8.encode('GitHub')),
        ..._pbVarint(4, 1),
        ..._pbVarint(5, 1),
        ..._pbVarint(6, 2),
      ];
      final singleUri =
          'otpauth-migration://offline?data=${Uri.encodeQueryComponent(base64Encode(_pbBytes(1, otpSingle)))}';
      final parsedSingle = TotpConfig.parse(singleUri);
      expect(parsedSingle, isNotNull);
      expect(parsedSingle!.issuer, 'GitHub');
      expect(parsedSingle.account, 'alice@example.com');
      expect(parsedSingle.secret, 'JBSWY3DPEHPK3PXP');

      final multiPayload = [
        ..._pbBytes(1, otpSingle),
        ..._pbBytes(1, otpSingle),
      ];
      final multiUri =
          'otpauth-migration://offline?data=${Uri.encodeQueryComponent(base64Encode(multiPayload))}';
      expect(TotpConfig.parse(multiUri), isNull);
    });

    test('VaultItem.primaryTotp falls back to otpauth://totp/ in non-totp fields', () {
      final now = DateTime.utc(2026, 12, 6);
      final item = VaultItem(
        id: 'i1',
        vaultId: 'v1',
        category: ItemCategory.login,
        title: 'Example',
        fields: const [
          ItemField(
            id: 'totp',
            label: '动态验证码 (TOTP)',
            value: '',
            type: FieldType.totp,
            isSensitive: true,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: 'otpauth://totp/Example:alice?secret=JBSWY3DPEHPK3PXP',
            type: FieldType.note,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      expect(
        item.primaryTotp,
        'otpauth://totp/Example:alice?secret=JBSWY3DPEHPK3PXP',
      );
    });
  });
}
