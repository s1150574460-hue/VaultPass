import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../app_info.dart';
import '../crypto/vault_crypto.dart';
import 'app_diagnostics.dart';

class DiagnosticLogStats {
  const DiagnosticLogStats({
    required this.enabled,
    required this.entryCount,
    required this.totalBytes,
    required this.logFilePath,
  });

  final bool enabled;
  final int entryCount;
  final int totalBytes;
  final String? logFilePath;
}

class GitHubFeedbackPayload {
  const GitHubFeedbackPayload({
    required this.issueUri,
    required this.fullMarkdownBody,
    required this.logsTruncatedForUrl,
  });

  final Uri issueUri;
  final String fullMarkdownBody;
  final bool logsTruncatedForUrl;
}

/// Manages optional persistent redacted diagnostic logs and GitHub feedback payloads.
class DiagnosticLogService {
  DiagnosticLogService._();

  static final DiagnosticLogService instance = DiagnosticLogService._();

  static const int defaultMaxFileBytes = 512 * 1024;
  static const int maxGitHubUrlLength = 3600;
  static const int maxExternalLines = 1000;
  static const int maxExternalChars = 256 * 1024;
  static final RegExp _lineBreakRegex = RegExp(r'\r\n|\r|\n');

  int _maxFileBytes = defaultMaxFileBytes;
  FutureOr<Directory> Function()? _dirProviderOverride;
  Directory? _cachedLogsDir;
  Future<Directory?>? _resolvingDir;
  bool _enabled = false;
  final Set<DiagnosticEntry> _flushedEntries = Set<DiagnosticEntry>.identity();

  bool get isEnabled => _enabled;

  Directory? _tryResolveSync() {
    final override = _dirProviderOverride;
    if (override != null) {
      final result = override();
      if (result is Directory) {
        if (!result.existsSync()) {
          result.createSync(recursive: true);
        }
        _cachedLogsDir = result;
        return result;
      }
      return null;
    }
    final cached = _cachedLogsDir;
    if (cached != null) {
      if (!cached.existsSync()) {
        cached.createSync(recursive: true);
      }
      return cached;
    }
    return null;
  }

  Future<Directory?> _resolveLogsDirectory() async {
    final syncDir = _tryResolveSync();
    if (syncDir != null) return syncDir;

    final pending = _resolvingDir;
    if (pending != null) return pending;

    final future = () async {
      try {
        final override = _dirProviderOverride;
        if (override != null) {
          final dir = await override();
          if (!dir.existsSync()) {
            dir.createSync(recursive: true);
          }
          _cachedLogsDir = dir;
          return dir;
        }
        final supportDir = await getApplicationSupportDirectory();
        final logsDir = Directory(
          '${supportDir.path}${Platform.pathSeparator}logs',
        );
        if (!logsDir.existsSync()) {
          logsDir.createSync(recursive: true);
        }
        _cachedLogsDir = logsDir;
        return logsDir;
      } catch (_) {
        return null;
      } finally {
        _resolvingDir = null;
      }
    }();
    _resolvingDir = future;
    return future;
  }

  File _currentLogFile(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}vaultpass.log');

  File _prevLogFile(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}vaultpass.prev.log');

  Future<void> setEnabled(bool enabled) async {
    if (_enabled == enabled) {
      if (enabled) {
        await _flushSerialized();
      }
      return;
    }
    _enabled = enabled;
    if (enabled) {
      await _flushSerialized();
      AppDiagnostics.setEntryListener(_onNewEntry);
      AppDiagnostics.record(
        'diagnostics.logging',
        'Diagnostic file logging enabled '
            '(v${AppInfo.fullVersion}, ${Platform.operatingSystem}, '
            'crypto=${VaultCrypto.isNativeCryptoActive ? "rust" : "dart"})',
        level: AppDiagnosticLevel.info,
      );
      await _flushSerialized();
    } else {
      _flushRequestedAgain = false;
      AppDiagnostics.setEntryListener(null);
    }
  }

  Future<void>? _flushFuture;
  bool _flushRequestedAgain = false;

  void _onNewEntry(DiagnosticEntry entry) {
    if (!_enabled || _flushedEntries.contains(entry)) return;
    _scheduleAsyncFlush();
  }

  Future<void> _scheduleAsyncFlush() {
    final existing = _flushFuture;
    if (existing != null) {
      _flushRequestedAgain = true;
      return existing;
    }
    final future = Future<void>.microtask(() async {
      try {
        do {
          _flushRequestedAgain = false;
          await _flushBuffered();
        } while (_flushRequestedAgain && _enabled);
      } finally {
        _flushFuture = null;
      }
    });
    _flushFuture = future;
    return future;
  }

  Future<void> _flushSerialized() async {
    await _scheduleAsyncFlush();
  }

  Future<void> _flushBuffered() async {
    if (!_enabled) return;
    final dir = _tryResolveSync() ?? await _resolveLogsDirectory();
    if (!_enabled || dir == null) return;
    final pending = <DiagnosticEntry>[];
    for (final entry in AppDiagnostics.entries) {
      if (!_flushedEntries.contains(entry)) {
        pending.add(entry);
      }
    }
    if (pending.isEmpty) return;
    final ok = await _appendLinesAsync(
      dir,
      pending.map((e) => e.formatLine()).toList(growable: false),
    );
    if (ok) {
      _flushedEntries.addAll(pending);
      _pruneFlushedSet();
    }
  }

  void _pruneFlushedSet() {
    if (_flushedEntries.length > AppDiagnostics.defaultMaxEntries * 2) {
      _flushedEntries.retainAll(AppDiagnostics.entries);
    }
  }

  Future<bool> _appendLinesAsync(Directory dir, List<String> lines) async {
    if (lines.isEmpty) return true;
    try {
      final current = _currentLogFile(dir);
      final prev = _prevLogFile(dir);
      final payload = '${lines.join('\n')}\n';
      final payloadBytes = utf8.encode(payload).length;

      if (await current.exists()) {
        final existingLen = await current.length();
        if (existingLen + payloadBytes > _maxFileBytes) {
          if (await prev.exists()) {
            await prev.delete();
          }
          await current.rename(prev.path);
        }
      }

      await current.writeAsString(
        payload,
        mode: FileMode.append,
        encoding: utf8,
        flush: false,
      );
      return true;
    } catch (_) {
      // Never throw from diagnostic disk persistence; leave entries unflushed for retry/export.
      return false;
    }
  }

  Future<DiagnosticLogStats> getStats() async {
    String? filePath;
    var totalBytes = 0;
    var diskLineCount = 0;

    try {
      final dir = _tryResolveSync() ?? await _resolveLogsDirectory();
      if (dir != null) {
        final prev = _prevLogFile(dir);
        final current = _currentLogFile(dir);
        filePath = current.path;
        if (await prev.exists()) {
          totalBytes += await prev.length();
          diskLineCount +=
              _countNonEmptyLines(await prev.readAsString(encoding: utf8));
        }
        if (await current.exists()) {
          totalBytes += await current.length();
          diskLineCount += _countNonEmptyLines(
            await current.readAsString(encoding: utf8),
          );
        }
      }
    } catch (_) {
      // Ignore file read errors when computing stats.
    }

    var unpersistedCount = 0;
    for (final entry in AppDiagnostics.entries) {
      if (!_flushedEntries.contains(entry)) {
        unpersistedCount++;
      }
    }

    return DiagnosticLogStats(
      enabled: _enabled,
      entryCount: diskLineCount + unpersistedCount,
      totalBytes: totalBytes,
      logFilePath: filePath,
    );
  }

  Future<String> readCombinedLogs() async {
    final lines = <String>[];

    try {
      final dir = _tryResolveSync() ?? await _resolveLogsDirectory();
      if (dir != null) {
        final prev = _prevLogFile(dir);
        final current = _currentLogFile(dir);
        if (await prev.exists()) {
          lines.addAll(
            _splitNonEmptyLines(await prev.readAsString(encoding: utf8)),
          );
        }
        if (await current.exists()) {
          lines.addAll(
            _splitNonEmptyLines(await current.readAsString(encoding: utf8)),
          );
        }
      }
    } catch (_) {
      // Fall back to in-memory buffer if disk access fails.
    }

    for (final entry in AppDiagnostics.entries) {
      if (!_flushedEntries.contains(entry)) {
        lines.add(entry.formatLine());
      }
    }

    return lines.join('\n');
  }

  /// Loads both [DiagnosticLogStats] and combined redacted log content in a
  /// single disk pass so opening the diagnostic viewer halves file I/O.
  Future<({DiagnosticLogStats stats, String logs})> loadViewerSnapshot() async {
    String? filePath;
    var totalBytes = 0;
    var diskLineCount = 0;
    final lines = <String>[];

    try {
      final dir = _tryResolveSync() ?? await _resolveLogsDirectory();
      if (dir != null) {
        final prev = _prevLogFile(dir);
        final current = _currentLogFile(dir);
        filePath = current.path;
        if (await prev.exists()) {
          totalBytes += await prev.length();
          final prevLines =
              _splitNonEmptyLines(await prev.readAsString(encoding: utf8));
          diskLineCount += prevLines.length;
          lines.addAll(prevLines);
        }
        if (await current.exists()) {
          totalBytes += await current.length();
          final currLines =
              _splitNonEmptyLines(await current.readAsString(encoding: utf8));
          diskLineCount += currLines.length;
          lines.addAll(currLines);
        }
      }
    } catch (_) {
      // Fall back to in-memory buffer if disk access fails.
    }

    var unpersistedCount = 0;
    for (final entry in AppDiagnostics.entries) {
      if (!_flushedEntries.contains(entry)) {
        unpersistedCount++;
        lines.add(entry.formatLine());
      }
    }

    return (
      stats: DiagnosticLogStats(
        enabled: _enabled,
        entryCount: diskLineCount + unpersistedCount,
        totalBytes: totalBytes,
        logFilePath: filePath,
      ),
      logs: lines.join('\n'),
    );
  }

  String buildEnvironmentSummary() {
    final cryptoEngine =
        VaultCrypto.isNativeCryptoActive ? 'Rust Native' : 'Dart Fallback';
    final osVer = AppDiagnostics.sanitize(Platform.operatingSystemVersion);
    return [
      '- App: ${AppInfo.name} v${AppInfo.fullVersion}',
      '- OS: ${Platform.operatingSystem} ($osVer)',
      '- Crypto Engine: $cryptoEngine',
      '- Diagnostic Logging: ${_enabled ? 'Enabled' : 'Disabled'}',
      '- Generated At (UTC): ${DateTime.now().toUtc().toIso8601String()}',
    ].join('\n');
  }

  Future<String> buildFullReport({
    String? importedLogs,
    String? importedFileName,
  }) async {
    final logs = importedLogs ?? await readCombinedLogs();
    final sourceLabel = importedFileName != null && importedFileName.isNotEmpty
        ? 'Imported File: ${AppDiagnostics.sanitize(importedFileName)}'
        : 'Runtime Diagnostics';
    final body = logs.trim().isEmpty ? '(empty)' : logs.trim();
    return [
      '=== VaultPass Diagnostic Report ===',
      buildEnvironmentSummary(),
      'Source: $sourceLabel',
      '',
      '--- Logs (Redacted) ---',
      body,
    ].join('\n');
  }

  /// Sanitizes an externally imported log file line-by-line and caps its size.
  String sanitizeExternalLogContent(String raw) {
    final rawLines = raw.split(_lineBreakRegex);
    final sanitized = <String>[];
    var totalChars = 0;
    for (final rawLine in rawLines) {
      final trimmed = rawLine.trimRight();
      if (trimmed.isEmpty) continue;
      final safe = AppDiagnostics.sanitize(trimmed);
      if (sanitized.length >= maxExternalLines ||
          totalChars + safe.length + 1 > maxExternalChars) {
        break;
      }
      sanitized.add(safe);
      totalChars += safe.length + 1;
    }
    return sanitized.join('\n');
  }

  Future<void> clearLogs() async {
    _flushedEntries.clear();
    AppDiagnostics.clear();
    try {
      final dir = _tryResolveSync() ?? await _resolveLogsDirectory();
      if (dir != null) {
        final current = _currentLogFile(dir);
        final prev = _prevLogFile(dir);
        if (current.existsSync()) {
          current.deleteSync();
        }
        if (prev.existsSync()) {
          prev.deleteSync();
        }
      }
    } catch (_) {
      // Ignore deletion failures.
    }
  }

  GitHubFeedbackPayload buildGitHubFeedbackPayload({
    required String title,
    required String description,
    required bool isBug,
    required bool includeLogs,
    required String combinedLogs,
    String? importedFileName,
  }) {
    final cleanTitle = title.trim().isNotEmpty
        ? title.trim()
        : (isBug ? '[Bug]: ' : '[Feature]: ');
    final cleanDesc = description.trim().isNotEmpty
        ? description.trim()
        : '请在此补充复现步骤、预期行为与实际结果。';
    final envSummary = buildEnvironmentSummary();
    final labels = isBug ? 'bug' : 'enhancement';
    final safeImportedName = importedFileName == null || importedFileName.isEmpty
        ? null
        : AppDiagnostics.sanitize(importedFileName);

    String composeBody(String? logSnippet, {String? notice}) {
      final buf = StringBuffer()
        ..writeln('## 问题描述')
        ..writeln()
        ..writeln(cleanDesc)
        ..writeln()
        ..writeln('## 环境信息')
        ..writeln()
        ..writeln(envSummary);
      if (includeLogs) {
        buf
          ..writeln()
          ..writeln('<details>')
          ..writeln(
            safeImportedName != null
                ? '<summary>诊断日志（已脱敏 · 来源：$safeImportedName）</summary>'
                : '<summary>诊断日志（已脱敏）</summary>',
          )
          ..writeln();
        if (notice != null && notice.isNotEmpty) {
          buf
            ..writeln(notice)
            ..writeln();
        }
        buf
          ..writeln('```log')
          ..writeln(
            (logSnippet == null || logSnippet.trim().isEmpty)
                ? '(暂无日志记录)'
                : logSnippet.trim(),
          )
          ..writeln('```')
          ..writeln()
          ..writeln('</details>');
      }
      return buf.toString().trimRight();
    }

    Uri buildUri(String body) {
      return Uri.https(
        'github.com',
        '/s1150574460-hue/VaultPass/issues/new',
        <String, String>{
          'title': cleanTitle,
          'labels': labels,
          'body': body,
        },
      );
    }

    final normalizedLogs = _splitNonEmptyLines(combinedLogs)
        .map(AppDiagnostics.redactSecrets)
        .join('\n');
    final fullBody = composeBody(normalizedLogs);

    if (!includeLogs || normalizedLogs.isEmpty) {
      var candidateUri = buildUri(fullBody);
      if (candidateUri.toString().length > maxGitHubUrlLength) {
        final shortenedDesc = cleanDesc.length > 400
            ? '${cleanDesc.substring(0, 400)}...'
            : cleanDesc;
        final shortBody = [
          '## 问题描述',
          '',
          shortenedDesc,
          '',
          '## 环境信息',
          '',
          envSummary,
        ].join('\n');
        candidateUri = buildUri(shortBody);
      }
      return GitHubFeedbackPayload(
        issueUri: candidateUri,
        fullMarkdownBody: fullBody,
        logsTruncatedForUrl: false,
      );
    }

    final directUri = buildUri(fullBody);
    if (directUri.toString().length <= maxGitHubUrlLength) {
      return GitHubFeedbackPayload(
        issueUri: directUri,
        fullMarkdownBody: fullBody,
        logsTruncatedForUrl: false,
      );
    }

    final allLines = _splitNonEmptyLines(normalizedLogs);
    var lo = 0;
    var hi = allLines.length;
    var bestK = 0;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final omitted = allLines.length - mid;
      final notice = omitted > 0
          ? '已省略更早的 $omitted 行日志（完整内容已复制到剪贴板，可直接粘贴补充）。'
          : null;
      final tail = mid == 0
          ? ''
          : allLines.sublist(allLines.length - mid).join('\n');
      final uri = buildUri(composeBody(tail, notice: notice));
      if (uri.toString().length <= maxGitHubUrlLength) {
        bestK = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }

    final omitted = allLines.length - bestK;
    final notice = omitted > 0
        ? '已省略更早的 $omitted 行日志（完整内容已复制到剪贴板，可直接粘贴补充）。'
        : null;
    final bestTail = bestK == 0
        ? '(日志已复制到剪贴板，请直接粘贴到此处)'
        : allLines.sublist(allLines.length - bestK).join('\n');
    var fittedUri = buildUri(composeBody(bestTail, notice: notice));

    if (fittedUri.toString().length > maxGitHubUrlLength) {
      final fallbackBody = [
        '## 问题描述',
        '',
        cleanDesc.length > 300 ? '${cleanDesc.substring(0, 300)}...' : cleanDesc,
        '',
        '## 环境信息',
        '',
        envSummary,
        '',
        '> 完整脱敏日志已自动复制到剪贴板，请在此处粘贴（Ctrl+V）。',
      ].join('\n');
      fittedUri = buildUri(fallbackBody);
    }

    return GitHubFeedbackPayload(
      issueUri: fittedUri,
      fullMarkdownBody: fullBody,
      logsTruncatedForUrl: true,
    );
  }

  int _countNonEmptyLines(String content) {
    var count = 0;
    var hasNonWhitespace = false;
    for (var i = 0; i < content.length; i++) {
      final c = content.codeUnitAt(i);
      if (c == 0x0A || c == 0x0D) {
        if (hasNonWhitespace) {
          count++;
          hasNonWhitespace = false;
        }
      } else if (c != 0x20 && c != 0x09) {
        hasNonWhitespace = true;
      }
    }
    if (hasNonWhitespace) count++;
    return count;
  }

  List<String> _splitNonEmptyLines(String content) {
    return content
        .split(_lineBreakRegex)
        .where((line) => line.trim().isNotEmpty)
        .toList(growable: false);
  }

  Future<void> flushForTesting() => _flushSerialized();

  void setDirectoryProviderForTesting(FutureOr<Directory> Function()? provider) {
    _dirProviderOverride = provider;
    _cachedLogsDir = null;
  }

  void setMaxFileBytesForTesting(int maxBytes) {
    _maxFileBytes = maxBytes < 64 ? 64 : maxBytes;
  }

  Future<void> resetForTesting() async {
    _enabled = false;
    _flushRequestedAgain = false;
    AppDiagnostics.setEntryListener(null);
    await _flushFuture;
    await _resolvingDir;
    _flushedEntries.clear();
    _dirProviderOverride = null;
    _cachedLogsDir = null;
    _resolvingDir = null;
    _maxFileBytes = defaultMaxFileBytes;
  }
}
