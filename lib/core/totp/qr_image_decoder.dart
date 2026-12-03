import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

/// Offline QR code image decoder backed by `image` + `zxing2`.
/// Runs decoding inside an Isolate so UI remains smooth on large screenshots.
class QrImageDecoder {
  static Future<String?> decodeFromFile(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    return decodeFromBytes(bytes);
  }

  static Future<String?> decodeFromBytes(Uint8List bytes) async {
    if (bytes.isEmpty) return null;
    return Isolate.run(() => _decodeSync(bytes));
  }

  static String? _decodeSync(Uint8List bytes) {
    img.Image? image;
    try {
      image = img.decodeImage(bytes);
    } on Exception {
      // T7 untrusted image input boundary: malformed image bytes return null cleanly.
      return null;
    }
    if (image == null || image.width <= 0 || image.height <= 0) {
      return null;
    }

    if (image.width > 1400 || image.height > 1400) {
      image = image.width >= image.height
          ? img.copyResize(image, width: 1400)
          : img.copyResize(image, height: 1400);
    }

    final width = image.width;
    final height = image.height;
    final pixels = Int32List(width * height);
    var idx = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final p = image.getPixel(x, y);
        final alpha = p.a.toInt();
        final r = alpha < 128 ? 255 : p.r.toInt();
        final g = alpha < 128 ? 255 : p.g.toInt();
        final b = alpha < 128 ? 255 : p.b.toInt();
        pixels[idx++] = 0xFF000000 | (r << 16) | (g << 8) | b;
      }
    }

    final source = RGBLuminanceSource(width, height, pixels);
    final reader = QRCodeReader();
    final hints = DecodeHints()..put(DecodeHintType.tryHarder);

    final candidates = [
      BinaryBitmap(HybridBinarizer(source)),
      BinaryBitmap(GlobalHistogramBinarizer(source)),
      BinaryBitmap(HybridBinarizer(InvertedLuminanceSource(source))),
    ];

    for (final bitmap in candidates) {
      try {
        final result = reader.decode(bitmap, hints: hints);
        if (result.text.isNotEmpty) {
          return result.text;
        }
      } on Exception {
        // T7 untrusted image decode: fall through to next binarizer / polarity candidate.
      }
    }
    return null;
  }
}
