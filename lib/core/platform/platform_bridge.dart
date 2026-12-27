import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';

import '../diagnostics/app_diagnostics.dart';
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

  static Future<T?> _invokeOrNull<T>(
    MethodChannel ch,
    String method, {
    Object? arguments,
    String tag = 'platform.channel',
    AppDiagnosticLevel platformErrorLevel = AppDiagnosticLevel.warning,
  }) async {
    try {
      return await ch.invokeMethod<T>(method, arguments);
    } on MissingPluginException catch (e) {
      AppDiagnostics.record(
        tag,
        '$method unavailable (MissingPluginException)',
        error: e,
        level: AppDiagnosticLevel.info,
      );
      return null;
    } on PlatformException catch (e) {
      AppDiagnostics.record(
        tag,
        '$method failed (${e.code})',
        error: e,
        level: platformErrorLevel,
      );
      return null;
    } on FlutterError catch (e) {
      if (!e.message.contains('Binding has not yet been initialized')) rethrow;
      AppDiagnostics.record(
        tag,
        '$method skipped (ServicesBinding not initialized)',
        error: e,
        level: AppDiagnosticLevel.info,
      );
      return null;
    }
  }

  static Future<Map<String, dynamic>?> _invokeMapOrNull(
    MethodChannel ch,
    String method, {
    Object? arguments,
    String tag = 'platform.channel',
    AppDiagnosticLevel platformErrorLevel = AppDiagnosticLevel.warning,
  }) async {
    try {
      return await ch.invokeMapMethod<String, dynamic>(method, arguments);
    } on MissingPluginException catch (e) {
      AppDiagnostics.record(
        tag,
        '$method unavailable (MissingPluginException)',
        error: e,
        level: AppDiagnosticLevel.info,
      );
      return null;
    } on PlatformException catch (e) {
      AppDiagnostics.record(
        tag,
        '$method failed (${e.code})',
        error: e,
        level: platformErrorLevel,
      );
      return null;
    } on FlutterError catch (e) {
      if (!e.message.contains('Binding has not yet been initialized')) rethrow;
      AppDiagnostics.record(
        tag,
        '$method skipped (ServicesBinding not initialized)',
        error: e,
        level: AppDiagnosticLevel.info,
      );
      return null;
    }
  }

  static bool get isAndroid => Platform.isAndroid;

  static bool get isWindows => Platform.isWindows;

  static bool get isIOS => Platform.isIOS;

  static bool get isMacOS => Platform.isMacOS;

  static bool get isDesktop =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  static bool get isLaunchAtStartupSupported => isWindows;

  static Future<bool?> getWindowsLaunchAtStartup() async {
    if (!isWindows) return null;
    return _invokeOrNull<bool>(
      _windowsChannel,
      'getLaunchAtStartup',
      tag: 'platform.autostart',
    );
  }

  static Future<bool> setWindowsLaunchAtStartup(bool enabled) async {
    if (!isWindows) return false;
    final ok = await _invokeOrNull<bool>(
      _windowsChannel,
      'setLaunchAtStartup',
      arguments: {'enabled': enabled},
      tag: 'platform.autostart',
      platformErrorLevel: AppDiagnosticLevel.error,
    );
    return ok ?? false;
  }

  static Future<void> setWindowsTrayMenuLabels({
    required String showMain,
    required String assistant,
    required String lock,
    required String exit,
  }) async {
    if (!isWindows) return;
    await _invokeOrNull<void>(
      _windowsChannel,
      'setTrayMenuLabels',
      arguments: {
        'showMain': showMain,
        'assistant': assistant,
        'lock': lock,
        'exit': exit,
      },
      tag: 'platform.tray',
    );
  }

  // Fail-Closed (Security Whitelist): boot-id unavailability must return null
  // so BootSessionService enforces Master Password unlock.
  static Future<String?> getSystemBootId() async {
    if (!isAndroid) return null;
    return _invokeOrNull<String>(
      _channel,
      'getSystemBootId',
      tag: 'platform.boot_id',
      platformErrorLevel: AppDiagnosticLevel.error,
    );
  }

  static Future<void> setFlagSecure(bool enabled) async {
    if (isAndroid || isIOS) {
      await _invokeOrNull<void>(
        _channel,
        'setFlagSecure',
        arguments: {'enabled': enabled},
        tag: 'platform.flag_secure',
        platformErrorLevel: AppDiagnosticLevel.error,
      );
      return;
    }
    if (isWindows) {
      await _invokeOrNull<void>(
        _windowsChannel,
        'setScreenCaptureProtection',
        arguments: {'enabled': enabled},
        tag: 'platform.flag_secure',
        platformErrorLevel: AppDiagnosticLevel.error,
      );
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
    await _invokeOrNull<void>(
      _windowsChannel,
      'setTrayBehavior',
      arguments: {'minimizeToTray': minimizeToTray},
      tag: 'platform.tray',
    );
  }

  static Future<bool> setWindowsAssistantHotkey(bool enabled) async {
    if (!isWindows) return false;
    final res = await _invokeOrNull<bool>(
      _windowsChannel,
      'setAssistantHotkey',
      arguments: {'enabled': enabled},
      tag: 'platform.hotkey',
    );
    return res ?? false;
  }

  static Future<void> setWindowsAssistantMode(
    bool active, {
    bool hideIfInactive = false,
  }) async {
    if (!isWindows) return;
    await _invokeOrNull<void>(
      _windowsChannel,
      'setAssistantMode',
      arguments: {
        'active': active,
        'hideIfInactive': hideIfInactive,
      },
      tag: 'platform.assistant',
    );
  }

  static Future<void> showWindowsMainWindow() async {
    if (!isWindows) return;
    await _invokeOrNull<void>(
      _windowsChannel,
      'showMainWindow',
      tag: 'platform.window',
    );
  }

  static Future<void> hideWindowsToTray() async {
    if (!isWindows) return;
    await _invokeOrNull<void>(
      _windowsChannel,
      'hideToTray',
      tag: 'platform.window',
    );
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
      final ok = await _invokeOrNull<bool>(
        _windowsChannel,
        'launchExternalUrl',
        arguments: {'url': normalized},
        tag: 'platform.url',
      );
      return ok ?? false;
    }
    if (isAndroid || isIOS) {
      final ok = await _invokeOrNull<bool>(
        _channel,
        'launchExternalUrl',
        arguments: {'url': normalized},
        tag: 'platform.url',
      );
      return ok ?? false;
    }
    if (Platform.isMacOS) {
      try {
        await Process.start('open', [normalized], runInShell: false);
        return true;
      } on ProcessException catch (e) {
        AppDiagnostics.record(
          'platform.url',
          'Failed to launch external URL via open',
          error: e,
        );
        return false;
      }
    }
    if (Platform.isLinux) {
      try {
        await Process.start('xdg-open', [normalized], runInShell: false);
        return true;
      } on ProcessException catch (e) {
        AppDiagnostics.record(
          'platform.url',
          'Failed to launch external URL via xdg-open',
          error: e,
        );
        return false;
      }
    }
    return false;
  }

  static Future<void> pushWindowsEnglishIme() async {
    if (!isWindows) return;
    await _invokeOrNull<void>(
      _windowsChannel,
      'pushEnglishImeMode',
      tag: 'platform.ime',
    );
  }

  static Future<void> popWindowsIme() async {
    if (!isWindows) return;
    await _invokeOrNull<void>(
      _windowsChannel,
      'popImeMode',
      tag: 'platform.ime',
    );
  }

  static Future<void> sendWindowsIpcMessage(
    int connectionId,
    String payload,
  ) async {
    if (!isWindows) return;
    await _invokeOrNull<void>(
      _windowsChannel,
      'sendIpcMessage',
      arguments: {
        'connectionId': connectionId,
        'payload': payload,
      },
      tag: 'platform.ipc',
      platformErrorLevel: AppDiagnosticLevel.error,
    );
  }

  /// Copies sensitive text to the clipboard.
  /// Returns `true` if the host OS scheduled native timed clearing (Android),
  /// or `false` if the Dart timer must clear the clipboard.
  static Future<bool> copySensitiveToClipboard(
    String text, {
    int clearAfterSeconds = 30,
  }) async {
    if (isAndroid || isIOS) {
      try {
        final ok = await _channel.invokeMethod<bool>('copySensitive', {
          'text': text,
          'clearAfterSeconds': clearAfterSeconds,
        });
        if (ok != false) {
          return true;
        }
      } on MissingPluginException catch (e) {
        AppDiagnostics.record(
          'platform.clipboard',
          'Native copySensitive unavailable; falling back to Flutter clipboard',
          error: e,
          level: AppDiagnosticLevel.warning,
        );
      } on PlatformException catch (e) {
        AppDiagnostics.record(
          'platform.clipboard',
          'Native copySensitive failed (${e.code}); falling back to Flutter clipboard',
          error: e,
          level: AppDiagnosticLevel.error,
        );
      } on FlutterError catch (e) {
        if (!e.message.contains('Binding has not yet been initialized')) {
          rethrow;
        }
        AppDiagnostics.record(
          'platform.clipboard',
          'Native copySensitive skipped (binding unavailable)',
          error: e,
          level: AppDiagnosticLevel.info,
        );
      }
    }
    if (isMacOS) {
      final ok = await _invokeOrNull<bool>(
        _channel,
        'copySensitive',
        arguments: {
          'text': text,
          'clearAfterSeconds': clearAfterSeconds,
        },
        tag: 'platform.clipboard',
      );
      if (ok == true) return false;
    }
    if (isWindows) {
      final ok = await WindowsClipboard.setSensitiveText(text);
      if (ok) return false;
    }
    await Clipboard.setData(ClipboardData(text: text));
    return false;
  }

  static Future<void> clearSensitiveClipboardIfMatches(String expected) async {
    if (isAndroid || isIOS) {
      try {
        await _channel.invokeMethod<void>('clearSensitiveClipboardIfUnchanged');
        return;
      } on MissingPluginException catch (e) {
        AppDiagnostics.record(
          'platform.clipboard',
          'Native clipboard clear unavailable; falling back to Flutter clipboard',
          error: e,
          level: AppDiagnosticLevel.warning,
        );
      } on PlatformException catch (e) {
        AppDiagnostics.record(
          'platform.clipboard',
          'Native clipboard clear failed (${e.code}); falling back to Flutter clipboard',
          error: e,
          level: AppDiagnosticLevel.error,
        );
      } on FlutterError catch (e) {
        if (!e.message.contains('Binding has not yet been initialized')) {
          rethrow;
        }
        return;
      }
    }
    if (isMacOS) {
      try {
        await _channel.invokeMethod<void>('clearSensitiveClipboardIfUnchanged');
        return;
      } on MissingPluginException {
        // Fall back to Flutter clipboard below.
      } on PlatformException {
        // Fall back to Flutter clipboard below.
      } on FlutterError catch (e) {
        if (!e.message.contains('Binding has not yet been initialized')) {
          rethrow;
        }
        return;
      }
    }
    if (isWindows) {
      var status = await WindowsClipboard.clearIfMatchesDetailed(expected);
      if (status == ClipboardClearStatus.failed) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        status = await WindowsClipboard.clearIfMatchesDetailed(expected);
      }
      if (status != ClipboardClearStatus.failed) return;
      // Only fall back to Flutter Clipboard when Win32 open/clear failed.
    }
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data?.text == expected) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } on MissingPluginException catch (e) {
      AppDiagnostics.record(
        'platform.clipboard',
        'Clipboard clear unavailable',
        error: e,
        level: AppDiagnosticLevel.info,
      );
    } on PlatformException catch (e) {
      AppDiagnostics.record(
        'platform.clipboard',
        'Clipboard clear failed (${e.code})',
        error: e,
        level: AppDiagnosticLevel.error,
      );
    }
  }

  static Future<bool> isAutofillServiceEnabled() async {
    if (!isAndroid) return false;
    final result = await _invokeOrNull<bool>(
      _channel,
      'isAutofillEnabled',
      tag: 'platform.autofill',
    );
    return result ?? false;
  }

  static Future<bool> requestEnableAutofillService() async {
    if (!isAndroid) return false;
    try {
      await _channel.invokeMethod<bool>('requestAutofillSettings');
      return true;
    } on MissingPluginException catch (e) {
      AppDiagnostics.record(
        'platform.autofill',
        'requestAutofillSettings unavailable',
        error: e,
        level: AppDiagnosticLevel.info,
      );
      return false;
    } on PlatformException catch (e) {
      AppDiagnostics.record(
        'platform.autofill',
        'requestAutofillSettings failed (${e.code})',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      return false;
    }
  }

  static Future<void> updateAutofillSessionCache(List<VaultItem> items) async {
    if (!isAndroid) return;
    final entries = items
        .where((i) => !i.isDeleted && !i.isArchived && i.primaryPassword != null)
        .map((i) {
      final hostSet = <String>{};
      for (final f in i.fields) {
        if (f.type != FieldType.url || f.value.trim().isEmpty) continue;
        hostSet.addAll(BrowserIpcServer.extractHosts(f.value));
      }
      final hosts = hostSet.toList(growable: false);
      return {
        'id': i.id,
        'title': i.title,
        'username': i.preferredAutofillAccount ?? '',
        'password': i.primaryPassword ?? '',
        'domain': hosts.isNotEmpty ? hosts.first : '',
        'domains': hosts,
        'totpUri': i.primaryTotp ?? '',
      };
    }).toList();

    await _invokeOrNull<void>(
      _channel,
      'updateAutofillCache',
      arguments: {'entries': entries},
      tag: 'platform.autofill',
    );
  }

  static Future<void> clearAutofillSessionCache() async {
    if (!isAndroid) return;
    await _invokeOrNull<void>(
      _channel,
      'clearAutofillCache',
      tag: 'platform.autofill',
      platformErrorLevel: AppDiagnosticLevel.error,
    );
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
    final map = await _invokeMapOrNull(
      _channel,
      'getPendingAutofillRequest',
      tag: 'platform.autofill',
    );
    if (map == null || map['active'] != true) return null;
    return PendingAutofillRequest(
      webDomain: map['webDomain'] as String? ?? '',
      packageName: map['packageName'] as String? ?? '',
    );
  }

  static void setPendingAutofillListener(
    void Function(PendingAutofillRequest? request)? onChanged,
  ) {
    _autofillRequestCb = onChanged;
    if (onChanged != null) {
      _ensureNativeHandler();
    }
  }

  static Future<PendingAutofillSave?> getPendingAutofillSave() async {
    if (!isAndroid) return null;
    final map = await _invokeMapOrNull(
      _channel,
      'getPendingAutofillSave',
      tag: 'platform.autofill',
    );
    if (map == null || map['active'] != true) return null;
    final pwd = map['password'] as String? ?? '';
    if (pwd.isEmpty) return null;
    return PendingAutofillSave(
      username: map['username'] as String? ?? '',
      password: pwd,
      webDomain: map['webDomain'] as String? ?? '',
      packageName: map['packageName'] as String? ?? '',
    );
  }

  static Future<void> clearPendingAutofillSave() async {
    if (!isAndroid) return;
    await _invokeOrNull<void>(
      _channel,
      'clearPendingAutofillSave',
      tag: 'platform.autofill',
    );
  }

  static void setPendingAutofillSaveListener(
    void Function(PendingAutofillSave? save)? onChanged,
  ) {
    _autofillSaveCb = onChanged;
    if (onChanged != null) {
      _ensureNativeHandler();
    }
  }

  static Future<void> completeAutofillSelection({
    required String username,
    required String password,
  }) async {
    if (!isAndroid) return;
    await _invokeOrNull<void>(
      _channel,
      'completeAutofillSelection',
      arguments: {
        'username': username,
        'password': password,
      },
      tag: 'platform.autofill',
    );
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
    } on MissingPluginException catch (e) {
      AppDiagnostics.record(
        'platform.hardware_key',
        'hardwareKeyCapability unavailable',
        error: e,
        level: AppDiagnosticLevel.info,
      );
      return const HardwareKeyCapability(supported: false, backing: 'none');
    } on PlatformException catch (e) {
      AppDiagnostics.record(
        'platform.hardware_key',
        'hardwareKeyCapability failed (${e.code})',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw HardwareKeyException(
        e.code,
        e.message ?? '硬件密钥能力查询失败',
      );
    }
  }

  // Canonical D1-c platform bridge handling (DEF-045): MissingPluginException
  // cleanly yields null in tests/unsupported hosts; PlatformException propagates.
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

  // Canonical D1-c platform bridge handling (DEF-045).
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
    await _invokeOrNull<void>(
      ch,
      'deleteHardwareKey',
      arguments: {'vaultId': vaultId},
      tag: 'platform.hardware_key',
      platformErrorLevel: AppDiagnosticLevel.error,
    );
  }
}
