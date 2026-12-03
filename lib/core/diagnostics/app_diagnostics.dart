import 'dart:collection';

enum AppDiagnosticLevel {
  info,
  warning,
  error,
}

class DiagnosticEntry {
  const DiagnosticEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
    this.errorType,
    this.errorDetail,
  });

  final DateTime timestamp;
  final AppDiagnosticLevel level;
  final String tag;
  final String message;
  final String? errorType;
  final String? errorDetail;

  String formatLine() {
    final ts = timestamp.toUtc().toIso8601String();
    final lvl = level.name.toUpperCase();
    final errPart = errorType == null
        ? ''
        : errorDetail == null || errorDetail!.isEmpty
            ? ' ($errorType)'
            : ' ($errorType: $errorDetail)';
    return '[$ts] [$lvl] [$tag] $message$errPart';
  }
}

/// In-memory redacted ring buffer for runtime diagnostics (Q5).
/// Never persists to disk and redacts secrets, tokens, URLs, and OTP URIs.
class AppDiagnostics {
  AppDiagnostics._();

  static const int defaultMaxEntries = 300;
  static const int maxDetailLength = 240;

  static int _maxEntries = defaultMaxEntries;
  static final ListQueue<DiagnosticEntry> _buffer = ListQueue<DiagnosticEntry>();

  static final RegExp _otpUriRegex = RegExp(
    r'''otpauth://[^\s"']+''',
    caseSensitive: false,
  );
  static final RegExp _httpUrlRegex = RegExp(
    r'''https?://[^\s"']+''',
    caseSensitive: false,
  );
  static final RegExp _authHeaderRegex = RegExp(
    r'(?:Bearer|Basic)\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _secretKvRegex = RegExp(
    r'''(?:password|passwd|pwd|secret|token|dek|kek|pin|passphrase)\s*[:=]\s*[^\s,;}"']+''',
    caseSensitive: false,
  );
  static final RegExp _longTokenRegex = RegExp(r'[A-Za-z0-9+/=_-]{32,}');

  /// Redacts sensitive material and caps the string at [maxDetailLength] chars.
  static String sanitize(String input) {
    var out = input.replaceAll(RegExp(r'[\r\n]+'), ' ');
    out = out.replaceAll(_otpUriRegex, '[REDACTED_OTP]');
    out = out.replaceAll(_httpUrlRegex, '[REDACTED_URL]');
    out = out.replaceAll(_authHeaderRegex, '[REDACTED_AUTH]');
    out = out.replaceAll(_secretKvRegex, '[REDACTED_SECRET]');
    out = out.replaceAll(_longTokenRegex, '[REDACTED_TOKEN]');
    if (out.length > maxDetailLength) {
      return '${out.substring(0, maxDetailLength - 3)}...';
    }
    return out;
  }

  static void record(
    String tag,
    String message, {
    Object? error,
    AppDiagnosticLevel level = AppDiagnosticLevel.warning,
  }) {
    final safeTag = sanitize(tag);
    final safeMessage = sanitize(message);
    final errorType = error?.runtimeType.toString();
    final errorDetail = error == null ? null : sanitize(error.toString());

    while (_buffer.length >= _maxEntries) {
      _buffer.removeFirst();
    }
    _buffer.addLast(
      DiagnosticEntry(
        timestamp: DateTime.now().toUtc(),
        level: level,
        tag: safeTag,
        message: safeMessage,
        errorType: errorType,
        errorDetail: errorDetail,
      ),
    );
  }

  static List<DiagnosticEntry> get entries =>
      List<DiagnosticEntry>.unmodifiable(_buffer);

  static int countByTag(String tag) {
    var count = 0;
    for (final entry in _buffer) {
      if (entry.tag == tag) count++;
    }
    return count;
  }

  static String exportText() {
    if (_buffer.isEmpty) {
      return 'VaultPass Diagnostics: (empty)';
    }
    final lines = _buffer.map((e) => e.formatLine()).join('\n');
    return 'VaultPass Diagnostics (${_buffer.length} entries)\n$lines';
  }

  static void clear() {
    _buffer.clear();
  }

  static void setCapacityForTesting(int capacity) {
    _maxEntries = capacity < 1 ? 1 : capacity;
    while (_buffer.length > _maxEntries) {
      _buffer.removeFirst();
    }
  }

  static void resetForTesting() {
    _maxEntries = defaultMaxEntries;
    _buffer.clear();
  }
}
