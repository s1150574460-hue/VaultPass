import 'dart:ffi';
import 'dart:io';

import '../diagnostics/app_diagnostics.dart';

enum ClipboardClearStatus { cleared, mismatch, failed }

typedef _OpenClipboardNative = Int32 Function(IntPtr hWndNewOwner);
typedef _OpenClipboardDart = int Function(int hWndNewOwner);
typedef _EmptyClipboardNative = Int32 Function();
typedef _EmptyClipboardDart = int Function();
typedef _CloseClipboardNative = Int32 Function();
typedef _CloseClipboardDart = int Function();
typedef _IsClipboardFormatAvailableNative = Int32 Function(Uint32 format);
typedef _IsClipboardFormatAvailableDart = int Function(int format);
typedef _GetClipboardDataNative = IntPtr Function(Uint32 uFormat);
typedef _GetClipboardDataDart = int Function(int uFormat);
typedef _SetClipboardDataNative = IntPtr Function(Uint32 uFormat, IntPtr hMem);
typedef _SetClipboardDataDart = int Function(int uFormat, int hMem);
typedef _RegisterClipboardFormatWNative = Uint32 Function(
    Pointer<Uint16> lpszFormat);
typedef _RegisterClipboardFormatWDart = int Function(
    Pointer<Uint16> lpszFormat);

typedef _GlobalAllocNative = IntPtr Function(Uint32 uFlags, IntPtr dwBytes);
typedef _GlobalAllocDart = int Function(int uFlags, int dwBytes);
typedef _GlobalLockNative = Pointer<Uint8> Function(IntPtr hMem);
typedef _GlobalLockDart = Pointer<Uint8> Function(int hMem);
typedef _GlobalUnlockNative = Int32 Function(IntPtr hMem);
typedef _GlobalUnlockDart = int Function(int hMem);
typedef _GlobalFreeNative = IntPtr Function(IntPtr hMem);
typedef _GlobalFreeDart = int Function(int hMem);
typedef _GlobalSizeNative = IntPtr Function(IntPtr hMem);
typedef _GlobalSizeDart = int Function(int hMem);

/// Writes sensitive text to the Windows clipboard via Win32 FFI with privacy flags
/// that exclude it from Win+V Clipboard History, Microsoft Cloud Clipboard, and monitors.
class WindowsClipboard {
  static const int _cfUnicodeText = 13;
  static const int _gmemMoveable = 0x0002;
  static const int _gmemFixedZero = 0x0040; // GPTR

  static const String fmtExcludeMonitor =
      'ExcludeClipboardContentFromMonitorProcessing';
  static const String fmtCanIncludeHistory = 'CanIncludeInClipboardHistory';
  static const String fmtCanUploadCloud = 'CanUploadToCloudClipboard';

  static final Map<String, int> _formatIdCache = {};

  static int _cachedFormatId(String name) {
    final cached = _formatIdCache[name];
    if (cached != null && cached != 0) return cached;
    final id = _registerFormatByName(name);
    if (id != 0) {
      _formatIdCache[name] = id;
    }
    return id;
  }

  static int get _fmtExcludeMonitorId => _cachedFormatId(fmtExcludeMonitor);
  static int get _fmtCanIncludeHistoryId =>
      _cachedFormatId(fmtCanIncludeHistory);
  static int get _fmtCanUploadCloudId => _cachedFormatId(fmtCanUploadCloud);

  static final DynamicLibrary? _user32 =
      Platform.isWindows ? DynamicLibrary.open('user32.dll') : null;
  static final DynamicLibrary? _kernel32 =
      Platform.isWindows ? DynamicLibrary.open('kernel32.dll') : null;

  static final _OpenClipboardDart _openClipboard =
      _user32!.lookupFunction<_OpenClipboardNative, _OpenClipboardDart>(
    'OpenClipboard',
  );
  static final _EmptyClipboardDart _emptyClipboard =
      _user32!.lookupFunction<_EmptyClipboardNative, _EmptyClipboardDart>(
    'EmptyClipboard',
  );
  static final _CloseClipboardDart _closeClipboard =
      _user32!.lookupFunction<_CloseClipboardNative, _CloseClipboardDart>(
    'CloseClipboard',
  );
  static final _IsClipboardFormatAvailableDart _isFormatAvailable =
      _user32!.lookupFunction<_IsClipboardFormatAvailableNative,
          _IsClipboardFormatAvailableDart>('IsClipboardFormatAvailable');
  static final _GetClipboardDataDart _getClipboardData =
      _user32!.lookupFunction<_GetClipboardDataNative, _GetClipboardDataDart>(
    'GetClipboardData',
  );
  static final _SetClipboardDataDart _setClipboardData =
      _user32!.lookupFunction<_SetClipboardDataNative, _SetClipboardDataDart>(
    'SetClipboardData',
  );
  static final _RegisterClipboardFormatWDart _registerFormat =
      _user32!.lookupFunction<_RegisterClipboardFormatWNative,
          _RegisterClipboardFormatWDart>('RegisterClipboardFormatW');

  static final _GlobalAllocDart _globalAlloc =
      _kernel32!.lookupFunction<_GlobalAllocNative, _GlobalAllocDart>(
    'GlobalAlloc',
  );
  static final _GlobalLockDart _globalLock =
      _kernel32!.lookupFunction<_GlobalLockNative, _GlobalLockDart>(
    'GlobalLock',
  );
  static final _GlobalUnlockDart _globalUnlock =
      _kernel32!.lookupFunction<_GlobalUnlockNative, _GlobalUnlockDart>(
    'GlobalUnlock',
  );
  static final _GlobalFreeDart _globalFree =
      _kernel32!.lookupFunction<_GlobalFreeNative, _GlobalFreeDart>(
    'GlobalFree',
  );
  static final _GlobalSizeDart _globalSize =
      _kernel32!.lookupFunction<_GlobalSizeNative, _GlobalSizeDart>(
    'GlobalSize',
  );

  static bool get isSupported => Platform.isWindows;

  static Future<bool> _openClipboardWithRetry() async {
    for (var i = 0; i < 4; i++) {
      if (_openClipboard(0) != 0) return true;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return false;
  }

  static int _registerFormatByName(String name) {
    final units = name.codeUnits;
    final ptrAddr = _globalAlloc(_gmemFixedZero, (units.length + 1) * 2);
    if (ptrAddr == 0) return 0;
    try {
      final ptr = Pointer<Uint16>.fromAddress(ptrAddr);
      for (var i = 0; i < units.length; i++) {
        ptr[i] = units[i];
      }
      ptr[units.length] = 0;
      return _registerFormat(ptr);
    } finally {
      _globalFree(ptrAddr);
    }
  }

  static bool _setDwordFormat(int formatId, int value) {
    if (formatId == 0) return false;
    final hMem = _globalAlloc(_gmemMoveable, 4);
    if (hMem == 0) return false;
    final ptr = _globalLock(hMem);
    if (ptr == nullptr) {
      _globalFree(hMem);
      return false;
    }
    try {
      ptr.cast<Uint32>().value = value;
    } finally {
      _globalUnlock(hMem);
    }
    final res = _setClipboardData(formatId, hMem);
    if (res == 0) {
      _globalFree(hMem);
      return false;
    }
    // Ownership transferred to OS upon non-zero SetClipboardData return.
    return true;
  }

  /// Copies [text] to the Windows clipboard and attaches privacy exclusion flags
  /// so Windows Clipboard History (Win+V) and Cloud Clipboard will not record it.
  static Future<bool> setSensitiveText(String text) async {
    if (!isSupported) return false;
    if (!await _openClipboardWithRetry()) return false;

    try {
      if (_emptyClipboard() == 0) return false;

      final units = text.codeUnits;
      final byteLen = (units.length + 1) * 2;
      final hText = _globalAlloc(_gmemMoveable, byteLen);
      if (hText == 0) return false;

      final ptr = _globalLock(hText);
      if (ptr == nullptr) {
        _globalFree(hText);
        return false;
      }
      try {
        final u16 = ptr.cast<Uint16>();
        for (var i = 0; i < units.length; i++) {
          u16[i] = units[i];
        }
        u16[units.length] = 0;
      } finally {
        _globalUnlock(hText);
      }

      if (_setClipboardData(_cfUnicodeText, hText) == 0) {
        final wipePtr = _globalLock(hText);
        if (wipePtr != nullptr) {
          try {
            wipePtr.asTypedList(byteLen).fillRange(0, byteLen, 0);
          } finally {
            _globalUnlock(hText);
          }
        }
        _globalFree(hText);
        return false;
      }

      // Set all three Windows privacy exclusion flags to DWORD(0)
      final f1 = _setDwordFormat(_fmtExcludeMonitorId, 0);
      final f2 = _setDwordFormat(_fmtCanIncludeHistoryId, 0);
      final f3 = _setDwordFormat(_fmtCanUploadCloudId, 0);
      if (!f1 || !f2 || !f3) {
        AppDiagnostics.record(
          'platform.win32_clipboard',
          'One or more Windows clipboard privacy flags failed to register/set '
              '(monitor=$f1, history=$f2, cloud=$f3)',
          level: AppDiagnosticLevel.warning,
        );
      }
      return true;
    } catch (e) {
      AppDiagnostics.record(
        'platform.win32_clipboard',
        'Win32 setSensitiveText FFI call failed',
        error: e,
      );
      return false;
    } finally {
      _closeClipboard();
    }
  }

  static String? _readTextWhileOpen() {
    if (_isFormatAvailable(_cfUnicodeText) == 0) return null;
    final hMem = _getClipboardData(_cfUnicodeText);
    if (hMem == 0) return null;
    final byteSize = _globalSize(hMem);
    if (byteSize < 2) return '';
    final ptr = _globalLock(hMem);
    if (ptr == nullptr) return null;
    try {
      final u16 = ptr.cast<Uint16>();
      final maxChars = byteSize ~/ 2;
      final units = <int>[];
      for (var i = 0; i < maxChars; i++) {
        final ch = u16[i];
        if (ch == 0) break;
        units.add(ch);
      }
      return String.fromCharCodes(units);
    } finally {
      _globalUnlock(hMem);
    }
  }

  static Future<String?> readText() async {
    if (!isSupported) return null;
    if (!await _openClipboardWithRetry()) return null;
    try {
      return _readTextWhileOpen();
    } catch (e) {
      AppDiagnostics.record(
        'platform.win32_clipboard',
        'Win32 readText FFI call failed',
        error: e,
      );
      return null;
    } finally {
      _closeClipboard();
    }
  }

  /// Atomically clears the Windows clipboard only if it still holds [expected].
  static Future<bool> clearIfMatches(String expected) async =>
      await clearIfMatchesDetailed(expected) == ClipboardClearStatus.cleared;

  /// Clears the Windows clipboard if it still holds [expected], distinguishing
  /// mismatch from busy-clipboard / FFI failure so callers can retry safely.
  static Future<ClipboardClearStatus> clearIfMatchesDetailed(
    String expected,
  ) async {
    if (!isSupported) return ClipboardClearStatus.failed;
    if (!await _openClipboardWithRetry()) return ClipboardClearStatus.failed;
    try {
      final current = _readTextWhileOpen();
      if (current == expected) {
        return _emptyClipboard() != 0
            ? ClipboardClearStatus.cleared
            : ClipboardClearStatus.failed;
      }
      return ClipboardClearStatus.mismatch;
    } catch (e) {
      AppDiagnostics.record(
        'platform.win32_clipboard',
        'Win32 clearIfMatches FFI call failed',
        error: e,
      );
      return ClipboardClearStatus.failed;
    } finally {
      _closeClipboard();
    }
  }

  static Future<bool> hasFormat(String formatName) async {
    if (!isSupported) return false;
    final id = _registerFormatByName(formatName);
    if (id == 0) return false;
    return _isFormatAvailable(id) != 0;
  }
}
