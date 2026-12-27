import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:zxing2/qrcode.dart';

/// Offline QR code image decoder backed by Flutter's native `dart:ui` image
/// codec (Skia/Impeller) for decoding/downscaling and `zxing2` inside an
/// Isolate for QR binarization and symbol decoding.
class QrImageDecoder {
  static const int maxFileBytes = 25 * 1024 * 1024;

  static Future<String?> decodeFromFile(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final stat = await file.stat();
    if (stat.size <= 0 || stat.size > maxFileBytes) {
      throw const FormatException('二维码图片文件过大（上限 25 MB）');
    }
    final bytes = await file.readAsBytes();
    return decodeFromBytes(bytes);
  }

  static Future<String?> decodeFromBytes(Uint8List bytes) async {
    if (bytes.isEmpty) return null;

    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final srcW = descriptor.width;
      final srcH = descriptor.height;
      if (srcW <= 0 || srcH <= 0) {
        return null;
      }

      int? targetWidth;
      int? targetHeight;
      if (srcW > 1400 || srcH > 1400) {
        if (srcW >= srcH) {
          targetWidth = 1400;
        } else {
          targetHeight = 1400;
        }
      }

      codec = await descriptor.instantiateCodec(
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      frame = await codec.getNextFrame();
      final decodedImage = frame.image;
      final width = decodedImage.width;
      final height = decodedImage.height;
      final byteData = await decodedImage.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null || width <= 0 || height <= 0) {
        return null;
      }
      final rgbaBytes = Uint8List.sublistView(byteData);
      return await Isolate.run(() => decodeRgbaSync(rgbaBytes, width, height));
    } catch (_) {
      // T7 untrusted image input boundary: malformed image bytes return null cleanly.
      return null;
    } finally {
      frame?.image.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  /// Decodes a QR code from raw RGBA8888 pixel bytes.
  static String? decodeRgbaSync(Uint8List rgbaBytes, int width, int height) {
    final pixelCount = width * height;
    if (width <= 0 || height <= 0 || rgbaBytes.length < pixelCount * 4) {
      return null;
    }

    final pixels = Int32List(pixelCount);
    for (var i = 0, p = 0; p < pixelCount; i += 4, p++) {
      final alpha = rgbaBytes[i + 3];
      if (alpha < 128) {
        pixels[p] = 0xFFFFFFFF;
      } else {
        final r = rgbaBytes[i];
        final g = rgbaBytes[i + 1];
        final b = rgbaBytes[i + 2];
        pixels[p] = 0xFF000000 | (r << 16) | (g << 8) | b;
      }
    }

    final source = RGBLuminanceSource(width, height, pixels);
    final reader = QRCodeReader();
    final hints = DecodeHints()..put(DecodeHintType.tryHarder);

    for (var attempt = 0; attempt < 3; attempt++) {
      final bitmap = switch (attempt) {
        0 => BinaryBitmap(HybridBinarizer(source)),
        1 => BinaryBitmap(GlobalHistogramBinarizer(source)),
        _ => BinaryBitmap(HybridBinarizer(InvertedLuminanceSource(source))),
      };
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
