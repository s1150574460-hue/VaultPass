import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../diagnostics/app_diagnostics.dart';

typedef _OpenClipboardNative = Int32 Function(IntPtr hWndNewOwner);
typedef _OpenClipboardDart = int Function(int hWndNewOwner);
typedef _IsClipboardFormatAvailableNative = Int32 Function(Uint32 format);
typedef _IsClipboardFormatAvailableDart = int Function(int format);
typedef _GetClipboardDataNative = IntPtr Function(Uint32 uFormat);
typedef _GetClipboardDataDart = int Function(int uFormat);
typedef _CloseClipboardNative = Int32 Function();
typedef _CloseClipboardDart = int Function();

typedef _GlobalLockNative = Pointer<Uint8> Function(IntPtr hMem);
typedef _GlobalLockDart = Pointer<Uint8> Function(int hMem);
typedef _GlobalUnlockNative = Int32 Function(IntPtr hMem);
typedef _GlobalUnlockDart = int Function(int hMem);
typedef _GlobalSizeNative = IntPtr Function(IntPtr hMem);
typedef _GlobalSizeDart = int Function(int hMem);

/// Reads screenshot / bitmap image bytes from the Windows clipboard (`CF_DIB`)
/// and wraps them in a valid BMP container so cross-platform image decoders
/// can inspect screenshots taken via `Win+Shift+S` or `PrtSc`.
class ClipboardImageReader {
  static const int _cfDib = 8;
  static const int _biBitfields = 3;
  static const int maxDibBytes = 50 * 1024 * 1024;
  static const int _maxColorTableEntries = 65536;

  static Future<Uint8List?> readImageBytes() async {
    if (!Platform.isWindows) return null;

    try {
      final user32 = DynamicLibrary.open('user32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');

      final openClipboard = user32
          .lookupFunction<_OpenClipboardNative, _OpenClipboardDart>(
              'OpenClipboard');
      final isFormatAvailable = user32.lookupFunction<
          _IsClipboardFormatAvailableNative,
          _IsClipboardFormatAvailableDart>('IsClipboardFormatAvailable');
      final getClipboardData = user32
          .lookupFunction<_GetClipboardDataNative, _GetClipboardDataDart>(
              'GetClipboardData');
      final closeClipboard = user32
          .lookupFunction<_CloseClipboardNative, _CloseClipboardDart>(
              'CloseClipboard');

      final globalLock = kernel32
          .lookupFunction<_GlobalLockNative, _GlobalLockDart>('GlobalLock');
      final globalUnlock = kernel32
          .lookupFunction<_GlobalUnlockNative, _GlobalUnlockDart>(
              'GlobalUnlock');
      final globalSize = kernel32
          .lookupFunction<_GlobalSizeNative, _GlobalSizeDart>('GlobalSize');

      if (isFormatAvailable(_cfDib) == 0) {
        return null;
      }
      if (openClipboard(0) == 0) {
        return null;
      }

      try {
        final hMem = getClipboardData(_cfDib);
        if (hMem == 0) return null;

        final size = globalSize(hMem);
        if (size < 40 || size > maxDibBytes) return null;

        final ptr = globalLock(hMem);
        if (ptr == nullptr) return null;

        try {
          final dibBytes = Uint8List.fromList(ptr.asTypedList(size));
          return wrapDibAsBmp(dibBytes);
        } finally {
          globalUnlock(hMem);
        }
      } finally {
        closeClipboard();
      }
    } catch (e) {
      AppDiagnostics.record(
        'platform.win32_dib',
        'Clipboard DIB read failed',
        error: e,
      );
      return null;
    }
  }

  @visibleForTesting
  static Uint8List? wrapDibAsBmp(Uint8List dib) {
    if (dib.length < 40 || dib.length > maxDibBytes) return null;
    final bd = ByteData.sublistView(dib);
    final biSize = bd.getUint32(0, Endian.little);
    if (biSize < 12 || biSize > dib.length) return null;

    var colorTableBytes = 0;
    if (biSize >= 40) {
      final biBitCount = bd.getUint16(14, Endian.little);
      final biCompression = bd.getUint32(16, Endian.little);
      final biClrUsed = bd.getUint32(32, Endian.little);

      const allowedBpp = {0, 1, 4, 8, 16, 24, 32};
      if (!allowedBpp.contains(biBitCount)) return null;
      if (biClrUsed > _maxColorTableEntries) return null;
      if (biBitCount > 0 &&
          biBitCount <= 8 &&
          biClrUsed > (1 << biBitCount)) {
        return null;
      }

      if (biSize == 40 && biCompression == _biBitfields) {
        colorTableBytes += 12;
      }
      if (biClrUsed > 0) {
        colorTableBytes += biClrUsed * 4;
      } else if (biBitCount > 0 && biBitCount <= 8) {
        colorTableBytes += (1 << biBitCount) * 4;
      }
      if (colorTableBytes < 0 || biSize + colorTableBytes > dib.length) {
        return null;
      }
    }

    const fileHeaderSize = 14;
    final bfOffBits = fileHeaderSize + biSize + colorTableBytes;
    final totalSize = fileHeaderSize + dib.length;
    if (bfOffBits > totalSize ||
        totalSize > 0xFFFFFFFF ||
        bfOffBits > 0xFFFFFFFF) {
      return null;
    }

    final out = Uint8List(totalSize);
    final outBd = ByteData.sublistView(out);
    out[0] = 0x42; // 'B'
    out[1] = 0x4D; // 'M'
    outBd.setUint32(2, totalSize, Endian.little);
    outBd.setUint32(10, bfOffBits, Endian.little);
    out.setRange(fileHeaderSize, totalSize, dib);
    return out;
  }
}
