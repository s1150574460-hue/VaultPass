import 'dart:ffi';
import 'dart:io';

import '../diagnostics/app_diagnostics.dart';

typedef _GetLastInputInfoNative = Int32 Function(Pointer<Uint32> plii);
typedef _GetLastInputInfoDart = int Function(Pointer<Uint32> plii);
typedef _GetTickCountNative = Uint32 Function();
typedef _GetTickCountDart = int Function();
typedef _GlobalAllocNative = IntPtr Function(Uint32 uFlags, IntPtr dwBytes);
typedef _GlobalAllocDart = int Function(int uFlags, int dwBytes);

/// Queries OS-wide user input idle duration on Windows using `GetLastInputInfo`.
class WindowsIdleMonitor {
  static const int _gmemFixedZero = 0x0040; // GPTR

  static final DynamicLibrary? _user32 =
      Platform.isWindows ? DynamicLibrary.open('user32.dll') : null;
  static final DynamicLibrary? _kernel32 =
      Platform.isWindows ? DynamicLibrary.open('kernel32.dll') : null;

  static final _GetLastInputInfoDart _getLastInputInfo =
      _user32!.lookupFunction<_GetLastInputInfoNative, _GetLastInputInfoDart>(
    'GetLastInputInfo',
  );
  static final _GetTickCountDart _getTickCount =
      _kernel32!.lookupFunction<_GetTickCountNative, _GetTickCountDart>(
    'GetTickCount',
  );
  static final _GlobalAllocDart _globalAlloc =
      _kernel32!.lookupFunction<_GlobalAllocNative, _GlobalAllocDart>(
    'GlobalAlloc',
  );

  // Reuse a single process-lifetime 8-byte LASTINPUTINFO struct to avoid
  // allocating/freeing Win32 heap memory on every idle poll.
  static int? _cachedStructAddr;

  static bool get isSupported => Platform.isWindows;

  /// Returns OS-wide time elapsed since the last keyboard or mouse input event.
  /// Returns `null` on non-Windows platforms or if the Win32 query fails.
  static Duration? getSystemIdleDuration() {
    if (!isSupported) return null;
    final ptrAddr = _cachedStructAddr ??= _globalAlloc(_gmemFixedZero, 8);
    if (ptrAddr == 0) {
      _cachedStructAddr = null;
      return null;
    }
    try {
      final lii = Pointer<Uint32>.fromAddress(ptrAddr);
      lii[0] = 8; // sizeof(LASTINPUTINFO)
      lii[1] = 0;
      if (_getLastInputInfo(lii) == 0) return null;
      final tickNow = _getTickCount() & 0xFFFFFFFF;
      final lastTick = lii[1] & 0xFFFFFFFF;
      // Unsigned 32-bit difference handles 49.7-day wraparound cleanly,
      // while guarding against dwTime slightly leading GetTickCount() on SMP.
      final idleMs = (tickNow - lastTick) & 0xFFFFFFFF;
      if (idleMs >= 0x80000000) return Duration.zero;
      return Duration(milliseconds: idleMs);
    } catch (e) {
      AppDiagnostics.record(
        'platform.win32_idle',
        'GetLastInputInfo FFI call failed',
        error: e,
      );
      return null;
    }
  }
}
