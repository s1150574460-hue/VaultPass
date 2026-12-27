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

  static final DynamicLibrary _user32 = DynamicLibrary.open('user32.dll');
  static final DynamicLibrary _kernel32 = DynamicLibrary.open('kernel32.dll');
  static final _OpenClipboardDart _openClipboard =
      _user32.lookupFunction<_OpenClipboardNative, _OpenClipboardDart>(
    'OpenClipboard',
  );
  static final _IsClipboardFormatAvailableDart _isFormatAvailable =
      _user32.lookupFunction<_IsClipboardFormatAvailableNative,
          _IsClipboardFormatAvailableDart>(
    'IsClipboardFormatAvailable',
  );
  static final _GetClipboardDataDart _getClipboardData =
      _user32.lookupFunction<_GetClipboardDataNative, _GetClipboardDataDart>(
    'GetClipboardData',
  );
  static final _CloseClipboardDart _closeClipboard =
      _user32.lookupFunction<_CloseClipboardNative, _CloseClipboardDart>(
    'CloseClipboard',
  );
  static final _GlobalLockDart _globalLock =
      _kernel32.lookupFunction<_GlobalLockNative, _GlobalLockDart>(
    'GlobalLock',
  );
  static final _GlobalUnlockDart _globalUnlock =
      _kernel32.lookupFunction<_GlobalUnlockNative, _GlobalUnlockDart>(
    'GlobalUnlock',
  );
  static final _GlobalSizeDart _globalSize =
      _kernel32.lookupFunction<_GlobalSizeNative, _GlobalSizeDart>(
    'GlobalSize',
  );

  static Future<Uint8List?> readImageBytes() async {
    if (!Platform.isWindows) return null;

    try {
      final openClipboard = _openClipboard;
      final isFormatAvailable = _isFormatAvailable;
      final getClipboardData = _getClipboardData;
      final closeClipboard = _closeClipboard;
      final globalLock = _globalLock;
      final globalUnlock = _globalUnlock;
      final globalSize = _globalSize;

      if (isFormatAvailable(_cfDib) == 0) {
        return null;
      }
      var opened = false;
      for (var attempt = 0; attempt < 5; attempt++) {
        if (openClipboard(0) != 0) {
          opened = true;
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      if (!opened) {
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
          return wrapDibAsBmp(ptr.asTypedList(size));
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
