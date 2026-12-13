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

/// Tracks whether the user has already unlocked with their Master Password
/// during the current OS boot session, preventing post-reboot Windows Hello /
/// device PIN / biometric bypass.
class BootSessionService {
  BootSessionService({
    this._bootIdProvider,
    this._prefsProvider,
  });

  static const _kLastMasterBootPrefix = 'security_last_master_unlock_boot_id_';

  final Future<String?> Function()? _bootIdProvider;
  final Future<SharedPreferences> Function()? _prefsProvider;

  static _GetTickCount64Dart? _cachedGetTickCount64;
  static _SysctlByNameDart? _cachedSysctlByName;
  static _MallocDart? _cachedMalloc;
  static _FreeDart? _cachedFree;

  static int _readWindowsUptimeMs() {
    final fn = _cachedGetTickCount64 ??= DynamicLibrary.open('kernel32.dll')
        .lookupFunction<_GetTickCount64Native, _GetTickCount64Dart>(
      'GetTickCount64',
    );
    return fn();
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
        final uptimeMs = _readWindowsUptimeMs();
        final bootEpochSec =
            (DateTime.now().toUtc().millisecondsSinceEpoch - uptimeMs) ~/ 1000;
        return 'win:$bootEpochSec';
      }
      if (Platform.isIOS || Platform.isMacOS) {
        final bootSec = _readDarwinBootEpochSec();
        if (bootSec != null) {
          return 'darwin:$bootSec';
        }
      }
      if (Platform.isAndroid) {
        return await PlatformBridge.getSystemBootId();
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
    for (final prefix in const ['win:', 'darwin:']) {
      if (storedBootId.startsWith(prefix) && currentBootId.startsWith(prefix)) {
        final a = int.tryParse(storedBootId.substring(prefix.length));
        final b = int.tryParse(currentBootId.substring(prefix.length));
        if (a == null || b == null) return false;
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
