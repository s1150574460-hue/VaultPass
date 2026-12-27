import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../diagnostics/app_diagnostics.dart';

class BrowserRegistrationResult {
  const BrowserRegistrationResult({
    required this.success,
    required this.message,
    this.nmhPath,
    this.chromeRegistered = false,
    this.edgeRegistered = false,
    this.firefoxRegistered = false,
  });

  final bool success;
  final String message;
  final String? nmhPath;
  final bool chromeRegistered;
  final bool edgeRegistered;
  final bool firefoxRegistered;
}

/// Manages Windows Registry + Native Messaging Host manifests for Chrome, Edge, and Firefox.
class BrowserExtensionRegistrar {
  static const String hostName = 'com.vaultpass.app';
  static const String firefoxExtensionId = 'vaultpass@vaultpass.app';
  static final RegExp chromeExtensionIdPattern = RegExp(r'^[a-p]{32}$');

  static String? resolveNmhExecutablePath() {
    if (!Platform.isWindows) return null;
    final sep = Platform.pathSeparator;
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = [
      '$exeDir${sep}vaultpass-nmh.exe',
      if (!kReleaseMode)
        '${Directory.current.path}${sep}rust${sep}vaultpass_nmh${sep}target${sep}release${sep}vaultpass-nmh.exe',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) {
        return File(path).absolute.path;
      }
    }
    return null;
  }

  static Directory _manifestDir() {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    final sep = Platform.pathSeparator;
    final base = (localAppData != null && localAppData.isNotEmpty)
        ? '$localAppData${sep}VaultPass${sep}nmh'
        : '${File(Platform.resolvedExecutable).parent.path}${sep}nmh';
    return Directory(base);
  }

  static Future<List<String>> readRegisteredChromeExtensionIds() async {
    if (!Platform.isWindows) return const [];
    final sep = Platform.pathSeparator;
    final file = File('${_manifestDir().path}$sep$hostName.chrome.json');
    if (!await file.exists()) return const [];
    try {
      final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final origins = map['allowed_origins'] as List<dynamic>? ?? const [];
      final ids = <String>[];
      for (final raw in origins) {
        final s = raw.toString().trim();
        final m = RegExp(r'^chrome-extension://([a-p]{32})/?$').firstMatch(s);
        if (m != null) {
          ids.add(m.group(1)!);
        }
      }
      return ids;
    } on FileSystemException catch (e) {
      AppDiagnostics.record(
        'ipc.registrar',
        'Failed to read Chrome NMH manifest file',
        error: e,
      );
      return const [];
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'ipc.registrar',
        'Corrupted Chrome NMH manifest JSON',
        error: e,
      );
      return const [];
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'ipc.registrar',
        'Unexpected structure in Chrome NMH manifest',
        error: e,
      );
      return const [];
    }
  }

  static List<String> parseChromeExtensionIds(String rawInput) {
    return rawInput
        .split(RegExp(r'[\s,;，；]+'))
        .map((s) => s.trim().toLowerCase())
        .where((s) => chromeExtensionIdPattern.hasMatch(s))
        .toSet()
        .toList();
  }

  static Future<BrowserRegistrationResult> registerWindowsHosts({
    required List<String> chromeExtensionIds,
  }) async {
    if (!Platform.isWindows) {
      return const BrowserRegistrationResult(
        success: false,
        message: '仅 Windows 桌面端支持注册浏览器 Native Messaging Host',
      );
    }

    final nmhPath = resolveNmhExecutablePath();
    if (nmhPath == null) {
      return const BrowserRegistrationResult(
        success: false,
        message: '未找到 vaultpass-nmh.exe，请先构建桌面应用或运行 scripts/build_windows_nmh.ps1',
      );
    }

    final validChromeIds = chromeExtensionIds
        .map((e) => e.trim().toLowerCase())
        .where((e) => chromeExtensionIdPattern.hasMatch(e))
        .toSet()
        .toList();

    final dir = _manifestDir();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final sep = Platform.pathSeparator;

    // 1. Firefox manifest (fixed gecko ID, works immediately without extension ID copy)
    final firefoxManifest = File('${dir.path}$sep$hostName.firefox.json');
    await firefoxManifest.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'name': hostName,
        'description': 'VaultPass Desktop Secure IPC Native Messaging Host',
        'path': nmhPath,
        'type': 'stdio',
        'allowed_extensions': [firefoxExtensionId],
      }),
      flush: true,
    );

    final fxOk = await _writeHkcuDefaultReg(
      'HKCU\\Software\\Mozilla\\NativeMessagingHosts\\$hostName',
      firefoxManifest.path,
    );

    // 2. Chrome & Edge manifest
    var chromeOk = false;
    var edgeOk = false;
    final chromeManifest = File('${dir.path}$sep$hostName.chrome.json');
    if (validChromeIds.isNotEmpty) {
      await chromeManifest.writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'name': hostName,
          'description': 'VaultPass Desktop Secure IPC Native Messaging Host',
          'path': nmhPath,
          'type': 'stdio',
          'allowed_origins': validChromeIds
              .map((id) => 'chrome-extension://$id/')
              .toList(),
        }),
        flush: true,
      );
      chromeOk = await _writeHkcuDefaultReg(
        'HKCU\\Software\\Google\\Chrome\\NativeMessagingHosts\\$hostName',
        chromeManifest.path,
      );
      edgeOk = await _writeHkcuDefaultReg(
        'HKCU\\Software\\Microsoft\\Edge\\NativeMessagingHosts\\$hostName',
        chromeManifest.path,
      );
    } else {
      if (await chromeManifest.exists()) {
        try {
          await chromeManifest.delete();
        } on FileSystemException catch (e) {
          AppDiagnostics.record(
            'ipc.registrar',
            'Failed to delete stale Chrome/Edge NMH manifest',
            error: e,
          );
        }
      }
      await _deleteHkcuRegKey(
        'HKCU\\Software\\Google\\Chrome\\NativeMessagingHosts\\$hostName',
      );
      await _deleteHkcuRegKey(
        'HKCU\\Software\\Microsoft\\Edge\\NativeMessagingHosts\\$hostName',
      );
    }

    final parts = <String>[];
    if (fxOk) parts.add('Firefox');
    if (chromeOk) parts.add('Chrome');
    if (edgeOk) parts.add('Edge');

    if (parts.isEmpty) {
      return BrowserRegistrationResult(
        success: false,
        message: '注册表写入失败，请检查权限或填写有效的 32 位 Chrome/Edge 扩展 ID',
        nmhPath: nmhPath,
      );
    }

    return BrowserRegistrationResult(
      success: true,
      message: validChromeIds.isEmpty
          ? '已注册 Firefox Host；如需 Chrome/Edge 请填写扩展 ID 后再保存'
          : '已成功注册 ${parts.join(' / ')} Native Messaging Host',
      nmhPath: nmhPath,
      chromeRegistered: chromeOk,
      edgeRegistered: edgeOk,
      firefoxRegistered: fxOk,
    );
  }

  static Future<bool> _writeHkcuDefaultReg(String keyPath, String value) async {
    try {
      final res = await Process.run(
        'reg.exe',
        ['add', keyPath, '/ve', '/t', 'REG_SZ', '/d', value, '/f'],
      );
      if (res.exitCode != 0) {
        AppDiagnostics.record(
          'ipc.registrar',
          'reg.exe exited with code ${res.exitCode} for $keyPath',
          level: AppDiagnosticLevel.error,
        );
        return false;
      }
      return true;
    } on ProcessException catch (e) {
      AppDiagnostics.record(
        'ipc.registrar',
        'Failed to execute reg.exe for HKCU registration',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      return false;
    } on IOException catch (e) {
      AppDiagnostics.record(
        'ipc.registrar',
        'IO error executing reg.exe for HKCU registration',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      return false;
    }
  }

  static Future<void> _deleteHkcuRegKey(String keyPath) async {
    try {
      await Process.run('reg.exe', ['delete', keyPath, '/f']);
    } on ProcessException catch (e) {
      AppDiagnostics.record(
        'ipc.registrar',
        'Failed to execute reg.exe delete for $keyPath',
        error: e,
      );
    } on IOException catch (e) {
      AppDiagnostics.record(
        'ipc.registrar',
        'IO error executing reg.exe delete for $keyPath',
        error: e,
      );
    }
  }
}
