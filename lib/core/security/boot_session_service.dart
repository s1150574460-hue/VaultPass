import 'dart:ffi';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../diagnostics/app_diagnostics.dart';
import '../platform/platform_bridge.dart';

typedef _GetTickCount64Native = Uint64 Function();
typedef _GetTickCount64Dart = int Function();

typedef _SysctlByNameNative = Int32 Function(
  Pointer<Uint8> name,
  Pointer<Void> oldp,
  Pointer<IntPtr> oldlenp,
  Pointer<Void> newp,
  IntPtr newlen,
);
typedef _SysctlByNameDart = int Function(
  Pointer<Uint8> name,
  Pointer<Void> oldp,
  Pointer<IntPtr> oldlenp,
  Pointer<Void> newp,
  int newlen,
);

typedef _MallocNative = Pointer<Uint8> Function(IntPtr size);
typedef _MallocDart = Pointer<Uint8> Function(int size);

typedef _FreeNative = Void Function(Pointer<Void> ptr);
typedef _FreeDart = void Function(Pointer<Void> ptr);

typedef _RegGetValueWNative = Int32 Function(
  IntPtr hkey,
  Pointer<Uint16> lpSubKey,
  Pointer<Uint16> lpValue,
  Uint32 dwFlags,
  Pointer<Uint32> pdwType,
  Pointer<Void> pvData,
  Pointer<Uint32> pcbData,
);
typedef _RegGetValueWDart = int Function(
  int hkey,
  Pointer<Uint16> lpSubKey,
  Pointer<Uint16> lpValue,
  int dwFlags,
  Pointer<Uint32> pdwType,
  Pointer<Void> pvData,
  Pointer<Uint32> pcbData,
);

typedef _GlobalAllocNative = IntPtr Function(Uint32 uFlags, IntPtr dwBytes);
typedef _GlobalAllocDart = int Function(int uFlags, int dwBytes);
typedef _GlobalFreeNative = IntPtr Function(IntPtr hMem);
typedef _GlobalFreeDart = int Function(int hMem);

/// Tracks whether the user has already unlocked with their Master Password
/// during the current OS boot session, preventing post-reboot Windows Hello /
/// device PIN / biometric bypass.
class BootSessionService {
  BootSessionService({
    this._bootIdProvider,
    this._prefsProvider,
  });

  static const _kLastMasterBootPrefix = 'security_last_master_unlock_boot_id_';
  static const int _hkeyLocalMachine = 0x80000002;
  static const int _rrfRtRegDword = 0x00000010;
  static const int _gmemFixedZero = 0x0040;

  final Future<String?> Function()? _bootIdProvider;
  final Future<SharedPreferences> Function()? _prefsProvider;

  static _GetTickCount64Dart? _cachedGetTickCount64;
  static _RegGetValueWDart? _cachedRegGetValueW;
  static _GlobalAllocDart? _cachedGlobalAlloc;
  static _GlobalFreeDart? _cachedGlobalFree;
  static _SysctlByNameDart? _cachedSysctlByName;
  static _MallocDart? _cachedMalloc;
  static _FreeDart? _cachedFree;

  static int? _readWindowsBootId() {
    try {
      final regGetValueW = _cachedRegGetValueW ??=
          DynamicLibrary.open('advapi32.dll')
              .lookupFunction<_RegGetValueWNative, _RegGetValueWDart>(
        'RegGetValueW',
      );
      final k32 = _cachedGlobalAlloc == null || _cachedGlobalFree == null
          ? DynamicLibrary.open('kernel32.dll')
          : null;
      final globalAlloc = _cachedGlobalAlloc ??=
          k32!.lookupFunction<_GlobalAllocNative, _GlobalAllocDart>(
        'GlobalAlloc',
      );
      final globalFree = _cachedGlobalFree ??=
          k32!.lookupFunction<_GlobalFreeNative, _GlobalFreeDart>(
        'GlobalFree',
      );

      const subKey =
          r'SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters';
      const valueName = 'BootId';
      final subKeyAddr = globalAlloc(_gmemFixedZero, (subKey.length + 1) * 2);
      final valNameAddr =
          globalAlloc(_gmemFixedZero, (valueName.length + 1) * 2);
      final dataAddr = globalAlloc(_gmemFixedZero, 4);
      final sizeAddr = globalAlloc(_gmemFixedZero, 4);
      if (subKeyAddr == 0 ||
          valNameAddr == 0 ||
          dataAddr == 0 ||
          sizeAddr == 0) {
        if (subKeyAddr != 0) globalFree(subKeyAddr);
        if (valNameAddr != 0) globalFree(valNameAddr);
        if (dataAddr != 0) globalFree(dataAddr);
        if (sizeAddr != 0) globalFree(sizeAddr);
        return null;
      }
      try {
        final subKeyPtr = Pointer<Uint16>.fromAddress(subKeyAddr);
        final subKeyView = subKeyPtr.asTypedList(subKey.length + 1);
        for (var i = 0; i < subKey.length; i++) {
          subKeyView[i] = subKey.codeUnitAt(i);
        }
        subKeyView[subKey.length] = 0;

        final valNamePtr = Pointer<Uint16>.fromAddress(valNameAddr);
        final valNameView = valNamePtr.asTypedList(valueName.length + 1);
        for (var i = 0; i < valueName.length; i++) {
          valNameView[i] = valueName.codeUnitAt(i);
        }
        valNameView[valueName.length] = 0;

        final sizePtr = Pointer<Uint32>.fromAddress(sizeAddr);
        sizePtr.value = 4;
        final dataPtr = Pointer<Uint32>.fromAddress(dataAddr);
        dataPtr.value = 0;

        final rc = regGetValueW(
          _hkeyLocalMachine,
          subKeyPtr,
          valNamePtr,
          _rrfRtRegDword,
          nullptr,
          dataPtr.cast(),
          sizePtr,
        );
        if (rc == 0 && sizePtr.value == 4 && dataPtr.value > 0) {
          return dataPtr.value;
        }
        return null;
      } finally {
        globalFree(subKeyAddr);
        globalFree(valNameAddr);
        globalFree(dataAddr);
        globalFree(sizeAddr);
      }
    } catch (e) {
      AppDiagnostics.record(
        'security.boot_session',
        'Windows BootId registry query unavailable; falling back to GetTickCount64',
        error: e,
      );
      return null;
    }
  }

  static int _readWindowsUptimeMs() {
    final fn = _cachedGetTickCount64 ??= DynamicLibrary.open('kernel32.dll')
        .lookupFunction<_GetTickCount64Native, _GetTickCount64Dart>(
      'GetTickCount64',
    );
    return fn();
  }

  static String? _readDarwinBootSessionUuid() {
    final proc = _cachedSysctlByName == null ? DynamicLibrary.process() : null;
    final sysctlbyname = _cachedSysctlByName ??=
        proc!.lookupFunction<_SysctlByNameNative, _SysctlByNameDart>(
      'sysctlbyname',
    );
    final malloc = _cachedMalloc ??=
        (proc ?? DynamicLibrary.process())
            .lookupFunction<_MallocNative, _MallocDart>('malloc');
    final free = _cachedFree ??=
        (proc ?? DynamicLibrary.process())
            .lookupFunction<_FreeNative, _FreeDart>('free');

    const nameBytes = <int>[
      0x6b, 0x65, 0x72, 0x6e, 0x2e, 0x62, 0x6f, // "kern.bo"
      0x6f, 0x74, 0x73, 0x65, 0x73, 0x73, 0x69, // "otsessi"
      0x6f, 0x6e, 0x75, 0x75, 0x69, 0x64, 0x00, // "onuuid\0"
    ];
    Pointer<Uint8> namePtr = nullptr;
    Pointer<Uint8> lenBuf = nullptr;
    Pointer<Uint8> strBuf = nullptr;
    try {
      namePtr = malloc(nameBytes.length);
      lenBuf = malloc(8);
      strBuf = malloc(128);
      if (namePtr == nullptr || lenBuf == nullptr || strBuf == nullptr) {
        return null;
      }
      namePtr.asTypedList(nameBytes.length).setAll(0, nameBytes);
      final lenPtr = lenBuf.cast<IntPtr>();
      lenPtr.value = 128;
      final rc = sysctlbyname(namePtr, strBuf.cast(), lenPtr, nullptr, 0);
      if (rc == 0 && lenPtr.value > 1 && lenPtr.value <= 128) {
        final bytes = strBuf.asTypedList(lenPtr.value);
        final end = bytes.indexOf(0);
        final len = end >= 0 ? end : bytes.length;
        final uuid = String.fromCharCodes(bytes.sublist(0, len)).trim();
        return uuid.isNotEmpty ? uuid : null;
      }
      return null;
    } finally {
      if (namePtr != nullptr) free(namePtr.cast());
      if (lenBuf != nullptr) free(lenBuf.cast());
      if (strBuf != nullptr) free(strBuf.cast());
    }
  }

  static int? _readDarwinBootEpochSec() {
    final proc = _cachedSysctlByName == null ? DynamicLibrary.process() : null;
    final sysctlbyname = _cachedSysctlByName ??=
        proc!.lookupFunction<_SysctlByNameNative, _SysctlByNameDart>(
      'sysctlbyname',
    );
    final malloc = _cachedMalloc ??=
        (proc ?? DynamicLibrary.process())
            .lookupFunction<_MallocNative, _MallocDart>('malloc');
    final free = _cachedFree ??=
        (proc ?? DynamicLibrary.process())
            .lookupFunction<_FreeNative, _FreeDart>('free');

    const nameBytes = <int>[
      0x6b, 0x65, 0x72, 0x6e, 0x2e, 0x62, 0x6f, // "kern.bo"
      0x6f, 0x74, 0x74, 0x69, 0x6d, 0x65, 0x00, // "ottime\0"
    ];
    Pointer<Uint8> namePtr = nullptr;
    Pointer<Uint8> lenBuf = nullptr;
    Pointer<Uint8> tvBuf = nullptr;
    try {
      namePtr = malloc(nameBytes.length);
      lenBuf = malloc(8);
      tvBuf = malloc(16);
      if (namePtr == nullptr || lenBuf == nullptr || tvBuf == nullptr) {
        return null;
      }
      namePtr.asTypedList(nameBytes.length).setAll(0, nameBytes);
      final lenPtr = lenBuf.cast<IntPtr>();
      lenPtr.value = 16;
      final rc = sysctlbyname(namePtr, tvBuf.cast(), lenPtr, nullptr, 0);
      if (rc == 0 && lenPtr.value >= 8) {
        final sec = tvBuf.cast<Int64>().value;
        return sec > 0 ? sec : null;
      }
      return null;
    } finally {
      if (namePtr != nullptr) free(namePtr.cast());
      if (lenBuf != nullptr) free(lenBuf.cast());
      if (tvBuf != nullptr) free(tvBuf.cast());
    }
  }

  String _keyForVault(String vaultId) => '$_kLastMasterBootPrefix$vaultId';

  Future<SharedPreferences> _getPrefs() =>
      _prefsProvider?.call() ?? SharedPreferences.getInstance();

  Future<String?> getCurrentBootId() async {
    if (_bootIdProvider != null) {
      return _bootIdProvider();
    }

    try {
      if (Platform.isWindows) {
        final bootId = _readWindowsBootId();
        if (bootId != null) {
          return 'win-boot:$bootId';
        }
        final uptimeMs = _readWindowsUptimeMs();
        final bootEpochSec =
            (DateTime.now().toUtc().millisecondsSinceEpoch - uptimeMs) ~/ 1000;
        return 'win:$bootEpochSec';
      }
      if (Platform.isIOS || Platform.isMacOS) {
        final bootUuid = _readDarwinBootSessionUuid();
        if (bootUuid != null) {
          return 'darwin-uuid:$bootUuid';
        }
        final bootSec = _readDarwinBootEpochSec();
        if (bootSec != null) {
          return 'darwin:$bootSec';
        }
      }
      if (Platform.isAndroid) {
        final bootId = await PlatformBridge.getSystemBootId();
        if (bootId == null || bootId.isEmpty) {
          AppDiagnostics.record(
            'security.boot_session',
            'Android getSystemBootId returned null; enforcing Fail-Closed master unlock',
          );
          return null;
        }
        return bootId;
      }
      if (Platform.isLinux) {
        final file = File('/proc/sys/kernel/random/boot_id');
        if (await file.exists()) {
          final id = (await file.readAsString()).trim();
          if (id.isNotEmpty) return 'linux:$id';
        }
      }
      // Fail-Closed (Security Whitelist): any OS boot-id query failure must
      // force Master Password unlock rather than allowing quick unlock.
    } catch (e) {
      AppDiagnostics.record(
        'security.boot_session',
        'Failed to resolve OS boot ID; enforcing Fail-Closed master unlock',
        error: e,
      );
      return null;
    }
    return null;
  }

  /// Compares two boot identifiers; allows small clock/NTP/rounding drift on Windows and Darwin.
  static bool isSameBoot(String? storedBootId, String? currentBootId) {
    if (storedBootId == null ||
        storedBootId.isEmpty ||
        currentBootId == null ||
        currentBootId.isEmpty) {
      return false;
    }
    for (final prefix in const ['win:', 'darwin:', 'android-time:']) {
      if (storedBootId.startsWith(prefix) && currentBootId.startsWith(prefix)) {
        final a = int.tryParse(storedBootId.substring(prefix.length));
        final b = int.tryParse(currentBootId.substring(prefix.length));
        if (a == null || b == null || a <= 0 || b <= 0) return false;
        return (a - b).abs() <= 120;
      }
    }
    return storedBootId == currentBootId;
  }

  /// Fail-closed: returns `false` unless we positively verify the user has
  /// unlocked [vaultId] with its Master Password in the current OS boot session.
  Future<bool> hasUnlockedWithMasterInCurrentBoot(String vaultId) async {
    if (vaultId.isEmpty) return false;
    final currentBootId = await getCurrentBootId();
    if (currentBootId == null) return false;
    final prefs = await _getPrefs();
    final stored = prefs.getString(_keyForVault(vaultId));
    return isSameBoot(stored, currentBootId);
  }

  Future<Set<String>> getUnlockedVaultIdsInCurrentBoot(
    Iterable<String> vaultIds,
  ) async {
    final currentBootId = await getCurrentBootId();
    if (currentBootId == null) return const {};
    final prefs = await _getPrefs();
    final unlockedIds = <String>{};
    for (final vaultId in vaultIds) {
      if (vaultId.isEmpty) continue;
      final stored = prefs.getString(_keyForVault(vaultId));
      if (isSameBoot(stored, currentBootId)) {
        unlockedIds.add(vaultId);
      }
    }
    return unlockedIds;
  }

  Future<void> markMasterPasswordUnlocked(String vaultId) async {
    if (vaultId.isEmpty) return;
    final currentBootId = await getCurrentBootId();
    final prefs = await _getPrefs();
    final key = _keyForVault(vaultId);
    if (currentBootId == null || currentBootId.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, currentBootId);
  }

  Future<void> clearBootVerification(String vaultId) async {
    if (vaultId.isEmpty) return;
    final prefs = await _getPrefs();
    await prefs.remove(_keyForVault(vaultId));
  }
}
