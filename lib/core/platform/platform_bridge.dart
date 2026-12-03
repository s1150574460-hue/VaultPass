import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../ipc/browser_ipc_protocol.dart';
import '../models/vault_models.dart';
import 'windows_clipboard.dart';

class HardwareKeyCapability {
  const HardwareKeyCapability({
    required this.supported,
    required this.backing,
  });

  final bool supported;
  final String backing; // 'strongbox', 'tee', 'tpm_cng', 'software_cng', 'none'

  bool get isHardwareBacked =>
      backing == 'strongbox' || backing == 'tee' || backing == 'tpm_cng';
}

class HardwareSealedDek {
  const HardwareSealedDek({
    required this.wrappedBase64,
    this.ivBase64 = '',
    required this.backing,
  });

  final String wrappedBase64;
  final String ivBase64;
  final String backing;
}

class HardwareKeyException implements Exception {
  const HardwareKeyException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'HardwareKeyException($code): $message';
}

class PendingAutofillRequest {
  const PendingAutofillRequest({
    required this.webDomain,
    required this.packageName,
  });

  final String webDomain;
  final String packageName;

  String get displayTarget =>
      webDomain.isNotEmpty ? webDomain : packageName;
}

class PendingAutofillSave {
  const PendingAutofillSave({
    required this.username,
    required this.password,
    required this.webDomain,
    required this.packageName,
  });

  final String username;
  final String password;
  final String webDomain;
  final String packageName;

  String get displayTarget =>
      webDomain.isNotEmpty ? webDomain : packageName;
}

/// Bridges Flutter with Android native services (FLAG_SECURE, sensitive clipboard, AutofillService).
/// Safely degrades to cross-platform Flutter fallbacks on Windows/macOS/Linux/iOS.
class PlatformBridge {
  static const _channel = MethodChannel('com.vaultpass.app/native');
  static const _windowsChannel =
      MethodChannel('com.vaultpass.app/windows_native');

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static bool get isWindows => !kIsWeb && Platform.isWindows;

  static bool get isIOS => !kIsWeb && Platform.isIOS;

  static bool get isMacOS => !kIsWeb && Platform.isMacOS;

  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  static bool get isLaunchAtStartupSupported => isWindows;

  static Future<bool?> getWindowsLaunchAtStartup() async {
    if (!isWindows) return null;
    try {
      return await _windowsChannel.invokeMethod<bool>('getLaunchAtStartup');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> setWindowsLaunchAtStartup(bool enabled) async {
    if (!isWindows) return false;
    try {
      final ok = await _windowsChannel.invokeMethod<bool>(
        'setLaunchAtStartup',
        {'enabled': enabled},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setWindowsTrayMenuLabels({
    required String showMain,
    required String assistant,
    required String lock,
    required String exit,
  }) async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('setTrayMenuLabels', {
        'showMain': showMain,
        'assistant': assistant,
        'lock': lock,
        'exit': exit,
      });
    } catch (_) {}
  }

  static Future<String?> getSystemBootId() async {
    if (!isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('getSystemBootId');
    } catch (_) {
      return null;
    }
  }

  static Future<void> setFlagSecure(bool enabled) async {
    if (isAndroid) {
      try {
        await _channel.invokeMethod('setFlagSecure', {'enabled': enabled});
      } catch (_) {}
      return;
    }
    if (isWindows) {
      try {
        await _windowsChannel.invokeMethod('setScreenCaptureProtection', {
          'enabled': enabled,
        });
      } catch (_) {}
    }
  }

  static VoidCallback? _windowsSystemLockCb;
  static void Function(bool active)? _windowsAssistantModeCb;
  static VoidCallback? _windowsTrayLockCb;
  static void Function(bool visible)? _windowsVisibilityCb;
  static void Function(int connectionId, String payload)? _windowsIpcMsgCb;
  static void Function(int connectionId)? _windowsIpcDiscCb;
  static bool _windowsHandlerRegistered = false;

  static void _ensureWindowsHandler() {
    if (!isWindows || _windowsHandlerRegistered) return;
    _windowsHandlerRegistered = true;
    _windowsChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onSystemSessionLocked':
        case 'onSystemSuspend':
          _windowsSystemLockCb?.call();
          break;
        case 'onAssistantModeChanged':
          _windowsAssistantModeCb?.call(call.arguments == true);
          break;
        case 'onTrayLockRequested':
          _windowsTrayLockCb?.call();
          break;
        case 'onWindowVisibilityChanged':
          _windowsVisibilityCb?.call(call.arguments == true);
          break;
        case 'onIpcMessage':
          final args = call.arguments;
          if (args is Map) {
            final cid = args['connectionId'];
            final payload = args['payload']?.toString() ?? '';
            if (cid is int && payload.isNotEmpty) {
              _windowsIpcMsgCb?.call(cid, payload);
            }
          }
          break;
        case 'onIpcDisconnected':
          final cid = call.arguments;
          if (cid is int) {
            _windowsIpcDiscCb?.call(cid);
          }
          break;
      }
    });
  }

  static void setWindowsSystemLockListener(VoidCallback? onSystemLock) {
    if (!isWindows) return;
    _windowsSystemLockCb = onSystemLock;
    _ensureWindowsHandler();
  }

  static void setWindowsAssistantModeListener(
    void Function(bool active)? onChanged,
  ) {
    if (!isWindows) return;
    _windowsAssistantModeCb = onChanged;
    _ensureWindowsHandler();
  }

  static void setWindowsTrayLockListener(VoidCallback? onTrayLock) {
    if (!isWindows) return;
    _windowsTrayLockCb = onTrayLock;
    _ensureWindowsHandler();
  }

  static void setWindowsVisibilityListener(
    void Function(bool visible)? onChanged,
  ) {
    if (!isWindows) return;
    _windowsVisibilityCb = onChanged;
    _ensureWindowsHandler();
  }

  static void setWindowsIpcListeners({
    void Function(int connectionId, String payload)? onMessage,
    void Function(int connectionId)? onDisconnected,
  }) {
    if (!isWindows) return;
    _windowsIpcMsgCb = onMessage;
    _windowsIpcDiscCb = onDisconnected;
    _ensureWindowsHandler();
  }

  static Future<void> setWindowsTrayBehavior(bool minimizeToTray) async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('setTrayBehavior', {
        'minimizeToTray': minimizeToTray,
      });
    } catch (_) {}
  }

  static Future<bool> setWindowsAssistantHotkey(bool enabled) async {
    if (!isWindows) return false;
    try {
      final res = await _windowsChannel.invokeMethod<bool>(
        'setAssistantHotkey',
        {'enabled': enabled},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setWindowsAssistantMode(
    bool active, {
    bool hideIfInactive = false,
  }) async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('setAssistantMode', {
        'active': active,
        'hideIfInactive': hideIfInactive,
      });
    } catch (_) {}
  }

  static Future<void> showWindowsMainWindow() async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('showMainWindow');
    } catch (_) {}
  }

  static Future<void> hideWindowsToTray() async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('hideToTray');
    } catch (_) {}
  }

  static final RegExp _controlOrSpacePattern = RegExp(r'[\x00-\x20\x7F]');
  static final RegExp _explicitSchemePattern = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:');

  /// Normalizes a user-supplied URL to an `http` or `https` [Uri], or `null` if unsafe/invalid.
  static Uri? normalizeHttpUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || trimmed.length > 4096) return null;
    if (_controlOrSpacePattern.hasMatch(trimmed)) return null;

    final hasExplicitScheme = _explicitSchemePattern.hasMatch(trimmed);
    final lower = trimmed.toLowerCase();
    if (hasExplicitScheme &&
        !lower.startsWith('http://') &&
        !lower.startsWith('https://')) {
      return null;
    }

    final candidate = hasExplicitScheme ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(candidate);
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    if (uri.host.isEmpty) return null;
    return uri;
  }

  /// Launches an external HTTP(S) URL using the host OS browser without shell interpolation.
  static Future<bool> launchExternalUrl(String rawUrl) async {
    final uri = normalizeHttpUri(rawUrl);
    if (uri == null) return false;
    final normalized = uri.toString();
    if (isWindows) {
      try {
        final ok = await _windowsChannel.invokeMethod<bool>(
          'launchExternalUrl',
          {'url': normalized},
        );
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }
    if (Platform.isMacOS) {
      try {
        await Process.start('open', [normalized], runInShell: false);
        return true;
      } catch (_) {
        return false;
      }
    }
    if (Platform.isLinux) {
      try {
        await Process.start('xdg-open', [normalized], runInShell: false);
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  static Future<void> pushWindowsEnglishIme() async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('pushEnglishImeMode');
    } catch (_) {}
  }

  static Future<void> popWindowsIme() async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('popImeMode');
    } catch (_) {}
  }

  static Future<void> sendWindowsIpcMessage(
    int connectionId,
    String payload,
  ) async {
    if (!isWindows) return;
    try {
      await _windowsChannel.invokeMethod('sendIpcMessage', {
        'connectionId': connectionId,
        'payload': payload,
      });
    } catch (_) {}
  }

  static Future<void> copySensitiveToClipboard(
    String text, {
    int clearAfterSeconds = 30,
  }) async {
    if (isAndroid) {
      try {
        await _channel.invokeMethod('copySensitive', {
          'text': text,
          'clearAfterSeconds': clearAfterSeconds,
        });
        return;
      } catch (_) {}
    }
    if (isWindows) {
      final ok = await WindowsClipboard.setSensitiveText(text);
      if (ok) return;
    }
    await Clipboard.setData(ClipboardData(text: text));
  }

  static Future<void> clearSensitiveClipboardIfMatches(String expected) async {
    if (isAndroid) {
      try {
        await _channel.invokeMethod('copySensitive', {
          'text': '',
          'clearAfterSeconds': 0,
        });
      } catch (_) {}
      return;
    }
    if (isWindows) {
      final cleared = await WindowsClipboard.clearIfMatches(expected);
      if (cleared) return;
      // Fallback check via Flutter clipboard only if Windows FFI returned false on non-matching?
      // If it didn't match, we MUST NOT clear user's newer clipboard text.
      return;
    }
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data?.text == expected) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } catch (_) {}
  }

  static Future<bool> isAutofillServiceEnabled() async {
    if (!isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('isAutofillEnabled');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestEnableAutofillService() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('requestAutofillSettings');
    } catch (_) {}
  }

  static Future<void> updateAutofillSessionCache(List<VaultItem> items) async {
    if (!isAndroid) return;
    final entries = items
        .where((i) => !i.isDeleted && !i.isArchived && i.primaryPassword != null)
        .map((i) {
      final url = i.primaryUrl ?? '';
      final domain = BrowserIpcServer.extractHost(url) ?? '';
      return {
        'id': i.id,
        'title': i.title,
        'username': i.preferredAutofillAccount ?? '',
        'password': i.primaryPassword ?? '',
        'domain': domain,
        'totpUri': i.primaryTotp ?? '',
      };
    }).toList();

    try {
      await _channel.invokeMethod('updateAutofillCache', {'entries': entries});
    } catch (_) {}
  }

  static Future<void> clearAutofillSessionCache() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('clearAutofillCache');
    } catch (_) {}
  }

  static void Function(PendingAutofillRequest? request)? _autofillRequestCb;
  static void Function(PendingAutofillSave? save)? _autofillSaveCb;
  static bool _nativeHandlerRegistered = false;

  static void _ensureNativeHandler() {
    if (!isAndroid || _nativeHandlerRegistered) return;
    _nativeHandlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onPendingAutofillChanged') {
        final args = call.arguments;
        if (args is Map && args['active'] == true) {
          _autofillRequestCb?.call(
            PendingAutofillRequest(
              webDomain: args['webDomain']?.toString() ?? '',
              packageName: args['packageName']?.toString() ?? '',
            ),
          );
        } else {
          _autofillRequestCb?.call(null);
        }
      } else if (call.method == 'onPendingAutofillSaveChanged') {
        final args = call.arguments;
        if (args is Map && args['active'] == true) {
          _autofillSaveCb?.call(
            PendingAutofillSave(
              username: args['username']?.toString() ?? '',
              password: args['password']?.toString() ?? '',
              webDomain: args['webDomain']?.toString() ?? '',
              packageName: args['packageName']?.toString() ?? '',
            ),
          );
        } else {
          _autofillSaveCb?.call(null);
        }
      }
    });
  }

  static Future<PendingAutofillRequest?> getPendingAutofillRequest() async {
    if (!isAndroid) return null;
    try {
      final map = await _channel
          .invokeMapMethod<String, dynamic>('getPendingAutofillRequest');
      if (map == null || map['active'] != true) return null;
      return PendingAutofillRequest(
        webDomain: map['webDomain'] as String? ?? '',
        packageName: map['packageName'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  static void setPendingAutofillListener(
    void Function(PendingAutofillRequest? request) onChanged,
  ) {
    _autofillRequestCb = onChanged;
    _ensureNativeHandler();
  }

  static Future<PendingAutofillSave?> getPendingAutofillSave() async {
    if (!isAndroid) return null;
    try {
      final map = await _channel
          .invokeMapMethod<String, dynamic>('getPendingAutofillSave');
      if (map == null || map['active'] != true) return null;
      final pwd = map['password'] as String? ?? '';
      if (pwd.isEmpty) return null;
      return PendingAutofillSave(
        username: map['username'] as String? ?? '',
        password: pwd,
        webDomain: map['webDomain'] as String? ?? '',
        packageName: map['packageName'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearPendingAutofillSave() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('clearPendingAutofillSave');
    } catch (_) {}
  }

  static void setPendingAutofillSaveListener(
    void Function(PendingAutofillSave? save) onChanged,
  ) {
    _autofillSaveCb = onChanged;
    _ensureNativeHandler();
  }

  static Future<void> completeAutofillSelection({
    required String username,
    required String password,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod('completeAutofillSelection', {
        'username': username,
        'password': password,
      });
    } catch (_) {}
  }

  static MethodChannel? get _activeHardwareChannel {
    if (isAndroid) return _channel;
    if (isWindows) return _windowsChannel;
    return null;
  }

  static Future<HardwareKeyCapability> getHardwareKeyCapability() async {
    final ch = _activeHardwareChannel;
    if (ch == null) {
      return const HardwareKeyCapability(supported: false, backing: 'none');
    }
    try {
      final map =
          await ch.invokeMapMethod<String, dynamic>('hardwareKeyCapability');
      if (map == null) {
        return const HardwareKeyCapability(supported: false, backing: 'none');
      }
      return HardwareKeyCapability(
        supported: map['supported'] == true,
        backing: map['backing']?.toString() ?? 'none',
      );
    } catch (_) {
      return const HardwareKeyCapability(supported: false, backing: 'none');
    }
  }

  static Future<HardwareSealedDek?> sealDekHardware({
    required String vaultId,
    required Uint8List dek,
    required String reason,
  }) async {
    final ch = _activeHardwareChannel;
    if (ch == null) return null;
    try {
      final map = await ch.invokeMapMethod<String, dynamic>('sealDekHardware', {
        'vaultId': vaultId,
        'dekBase64': base64Encode(dek),
        'reason': reason,
      });
      if (map == null) return null;
      final wrapped = map['wrappedBase64']?.toString() ?? '';
      if (wrapped.isEmpty) return null;
      return HardwareSealedDek(
        wrappedBase64: wrapped,
        ivBase64: map['ivBase64']?.toString() ?? '',
        backing: map['backing']?.toString() ?? 'none',
      );
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw HardwareKeyException(
        e.code,
        e.message ?? '硬件密钥绑定失败',
      );
    }
  }

  static Future<Uint8List?> unsealDekHardware({
    required String vaultId,
    required String wrappedBase64,
    String ivBase64 = '',
    String backing = '',
    required String reason,
  }) async {
    final ch = _activeHardwareChannel;
    if (ch == null) return null;
    try {
      final map =
          await ch.invokeMapMethod<String, dynamic>('unsealDekHardware', {
        'vaultId': vaultId,
        'wrappedBase64': wrappedBase64,
        'ivBase64': ivBase64,
        'backing': backing,
        'reason': reason,
      });
      final b64 = map?['dekBase64']?.toString() ?? '';
      if (b64.isEmpty) return null;
      return Uint8List.fromList(base64Decode(b64));
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw HardwareKeyException(
        e.code,
        e.message ?? '硬件密钥解封失败',
      );
    }
  }

  static Future<void> deleteHardwareKey(String vaultId) async {
    final ch = _activeHardwareChannel;
    if (ch == null) return;
    try {
      await ch.invokeMethod('deleteHardwareKey', {'vaultId': vaultId});
    } catch (_) {}
  }
}
