import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:http/http.dart' as http;

import '../app_info.dart';
import '../diagnostics/app_diagnostics.dart';
import '../platform/platform_bridge.dart';

enum UpdateCheckErrorKind {
  network,
  timeout,
  rateLimited,
  noRelease,
  httpError,
  invalidResponse,
}

class UpdateCheckException implements Exception {
  const UpdateCheckException(
    this.kind,
    this.message, {
    this.statusCode,
  });

  final UpdateCheckErrorKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() =>
      'UpdateCheckException($kind${statusCode != null ? ', HTTP $statusCode' : ''}): $message';
}

/// SemVer 2.0.0 parser and comparator supporting optional `v`/`V` prefix,
/// 1-3 core numeric components, optional `-prerelease`, and ignored `+build`.
/// Leading zeros are rejected on core and numeric pre-release identifiers so
/// `compareTo == 0` stays consistent with `operator ==`.
class AppVersion implements Comparable<AppVersion> {
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.preRelease = const [],
  });

  final int major;
  final int minor;
  final int patch;
  final List<String> preRelease;

  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

  static AppVersion? tryParse(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return null;
    if (text.startsWith('v') || text.startsWith('V')) {
      text = text.substring(1);
    }
    if (text.isEmpty) return null;

    final buildSep = text.indexOf('+');
    if (buildSep >= 0) {
      final buildPart = text.substring(buildSep + 1);
      if (buildPart.isEmpty) return null;
      text = text.substring(0, buildSep);
    }

    List<String> preRelease = const [];
    final preSep = text.indexOf('-');
    if (preSep >= 0) {
      final prePart = text.substring(preSep + 1);
      if (prePart.isEmpty) return null;
      final segments = prePart.split('.');
      for (final seg in segments) {
        if (seg.isEmpty) return null;
        if (_digitsOnly.hasMatch(seg) && seg.length > 1 && seg.startsWith('0')) {
          return null;
        }
      }
      preRelease = List<String>.unmodifiable(segments);
      text = text.substring(0, preSep);
    }

    final coreParts = text.split('.');
    if (coreParts.isEmpty || coreParts.length > 3) return null;

    final nums = <int>[];
    for (final part in coreParts) {
      if (!_digitsOnly.hasMatch(part)) return null;
      if (part.length > 1 && part.startsWith('0')) return null;
      final val = int.tryParse(part);
      if (val == null || val < 0) return null;
      nums.add(val);
    }

    return AppVersion(
      major: nums[0],
      minor: nums.length > 1 ? nums[1] : 0,
      patch: nums.length > 2 ? nums[2] : 0,
      preRelease: preRelease,
    );
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);

    if (preRelease.isEmpty && other.preRelease.isEmpty) return 0;
    if (preRelease.isEmpty) return 1;
    if (other.preRelease.isEmpty) return -1;

    final minLen = preRelease.length < other.preRelease.length
        ? preRelease.length
        : other.preRelease.length;
    for (var i = 0; i < minLen; i++) {
      final a = preRelease[i];
      final b = other.preRelease[i];
      if (a == b) continue;
      final aIsNum = _digitsOnly.hasMatch(a);
      final bIsNum = _digitsOnly.hasMatch(b);
      if (aIsNum && bIsNum) {
        final aVal = int.tryParse(a);
        final bVal = int.tryParse(b);
        if (aVal != null && bVal != null) {
          return aVal.compareTo(bVal);
        }
        return a.length != b.length
            ? a.length.compareTo(b.length)
            : a.compareTo(b);
      }
      if (aIsNum) return -1;
      if (bIsNum) return 1;
      return a.compareTo(b);
    }
    return preRelease.length.compareTo(other.preRelease.length);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;
  bool operator >=(AppVersion other) => compareTo(other) >= 0;
  bool operator <(AppVersion other) => compareTo(other) < 0;
  bool operator <=(AppVersion other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppVersion &&
          major == other.major &&
          minor == other.minor &&
          patch == other.patch &&
          _listEquals(preRelease, other.preRelease);

  @override
  int get hashCode =>
      Object.hash(major, minor, patch, Object.hashAll(preRelease));

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() {
    final core = '$major.$minor.$patch';
    if (preRelease.isEmpty) return core;
    return '$core-${preRelease.join('.')}';
  }
}

class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.tagName,
    required this.releaseName,
    required this.releaseNotes,
    required this.releaseUrl,
    this.publishedAt,
    required this.hasUpdate,
    this.assets = const [],
    this.recommendedAsset,
  });

  final String currentVersion;
  final String latestVersion;
  final String tagName;
  final String releaseName;
  final String releaseNotes;
  final String releaseUrl;
  final DateTime? publishedAt;
  final bool hasUpdate;
  final List<ReleaseAsset> assets;
  final ReleaseAsset? recommendedAsset;
}

enum UpdateTargetPlatform {
  windows,
  android,
  macos,
  ios,
  linux,
  unknown;

  static UpdateTargetPlatform current() {
    if (Platform.isWindows) return UpdateTargetPlatform.windows;
    if (Platform.isAndroid) return UpdateTargetPlatform.android;
    if (Platform.isMacOS) return UpdateTargetPlatform.macos;
    if (Platform.isIOS) return UpdateTargetPlatform.ios;
    if (Platform.isLinux) return UpdateTargetPlatform.linux;
    return UpdateTargetPlatform.unknown;
  }
}

enum UpdateTargetAbi {
  arm64,
  arm32,
  x64,
  unknown;

  static UpdateTargetAbi current() {
    return switch (Abi.current()) {
      Abi.androidArm || Abi.linuxArm => UpdateTargetAbi.arm32,
      Abi.androidArm64 ||
      Abi.linuxArm64 ||
      Abi.macosArm64 ||
      Abi.iosArm64 ||
      Abi.windowsArm64 =>
        UpdateTargetAbi.arm64,
      Abi.androidX64 ||
      Abi.linuxX64 ||
      Abi.macosX64 ||
      Abi.windowsX64 =>
        UpdateTargetAbi.x64,
      _ => UpdateTargetAbi.unknown,
    };
  }
}

/// Checks GitHub Releases on demand for a newer VaultPass version.
class UpdateCheckService {
  UpdateCheckService({
    http.Client? client,
    String? currentVersion,
    Uri? latestReleaseApiUri,
    UpdateTargetPlatform? targetPlatform,
    UpdateTargetAbi? targetAbi,
    String? expectedOwner,
    String? expectedRepo,
    this._timeout = const Duration(seconds: 12),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _currentVersion = currentVersion ?? AppInfo.version,
        _latestReleaseApiUri = latestReleaseApiUri ??
            Uri.parse(AppInfo.githubLatestReleaseApiUrl),
        _targetPlatform = targetPlatform ?? UpdateTargetPlatform.current(),
        _targetAbi = targetAbi ?? UpdateTargetAbi.current(),
        _expectedOwner = expectedOwner ?? AppInfo.githubOwner,
        _expectedRepo = expectedRepo ?? AppInfo.githubRepo;

  static const int maxResponseBytes = 1024 * 1024;
  static const int maxReleaseNotesChars = 16000;
  static const int _maxRedirects = 3;

  final http.Client _client;
  final bool _ownsClient;
  final String _currentVersion;
  final Uri _latestReleaseApiUri;
  final UpdateTargetPlatform _targetPlatform;
  final UpdateTargetAbi _targetAbi;
  final String _expectedOwner;
  final String _expectedRepo;
  final Duration _timeout;

  String? _lastEtag;
  UpdateCheckResult? _lastResult;

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Accepts only HTTPS URLs on `github.com` (default port 443, no userinfo,
  /// no traversal segments) scoped to `/<expectedOwner>/<expectedRepo>/releases/`.
  static bool isTrustedGitHubUrl(
    String rawUrl, {
    String expectedOwner = AppInfo.githubOwner,
    String expectedRepo = AppInfo.githubRepo,
  }) {
    final uri = PlatformBridge.normalizeHttpUri(rawUrl);
    if (uri == null) return false;
    if (uri.scheme.toLowerCase() != 'https') return false;
    if (uri.host.toLowerCase() != 'github.com') return false;
    if (uri.userInfo.isNotEmpty) return false;
    if (uri.hasPort && uri.port != 443) return false;

    final lowerRaw = rawUrl.toLowerCase();
    if (lowerRaw.contains('\\') ||
        lowerRaw.contains('%2f') ||
        lowerRaw.contains('%5c') ||
        lowerRaw.contains('%2e')) {
      return false;
    }

    final segments = uri.pathSegments;
    if (segments.length < 3) return false;
    for (final seg in segments) {
      if (seg == '.' || seg == '..') return false;
    }

    return segments[0].toLowerCase() == expectedOwner.toLowerCase() &&
        segments[1].toLowerCase() == expectedRepo.toLowerCase() &&
        segments[2].toLowerCase() == 'releases';
  }

  /// Selects the most appropriate downloadable release asset for [platform] and [abi].
  static ReleaseAsset? pickRecommendedAsset(
    List<ReleaseAsset> assets,
    UpdateTargetPlatform platform, {
    UpdateTargetAbi abi = UpdateTargetAbi.unknown,
  }) {
    ReleaseAsset? firstMatch(bool Function(String lowerName) predicate) {
      for (final asset in assets) {
        if (predicate(asset.name.toLowerCase())) return asset;
      }
      return null;
    }

    return switch (platform) {
      UpdateTargetPlatform.windows =>
        firstMatch(
              (n) =>
                  n.endsWith('.exe') &&
                  (n.contains('setup') || n.contains('installer')),
            ) ??
            firstMatch((n) => n.endsWith('.exe')) ??
            firstMatch(
              (n) =>
                  n.endsWith('.zip') &&
                  n.contains('windows') &&
                  n.contains('portable'),
            ) ??
            firstMatch((n) => n.endsWith('.zip') && n.contains('windows')),
      UpdateTargetPlatform.android => abi == UpdateTargetAbi.arm32
          ? firstMatch(
                (n) =>
                    n.endsWith('.apk') &&
                    (n.contains('armeabi-v7a') || n.contains('armeabi')),
              ) ??
              firstMatch((n) => n.endsWith('.apk') && !n.contains('arm64')) ??
              firstMatch((n) => n.endsWith('.apk'))
          : firstMatch((n) => n.endsWith('.apk') && n.contains('arm64')) ??
              firstMatch((n) => n.endsWith('.apk')),
      UpdateTargetPlatform.macos => firstMatch((n) => n.endsWith('.dmg')) ??
          firstMatch((n) => n.endsWith('.pkg')) ??
          firstMatch((n) => n.endsWith('.zip') && n.contains('macos')),
      UpdateTargetPlatform.ios => firstMatch((n) => n.endsWith('.ipa')),
      UpdateTargetPlatform.linux =>
        firstMatch((n) => n.endsWith('.appimage')) ??
            firstMatch((n) => n.endsWith('.deb')) ??
            firstMatch((n) => n.endsWith('.tar.gz') && n.contains('linux')),
      UpdateTargetPlatform.unknown => null,
    };
  }

  static bool _isRedirectStatus(int status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;

  void _cancelStream(Stream<List<int>> stream) {
    try {
      final sub = stream.listen((_) {}, onError: (_) {});
      unawaited(sub.cancel().catchError((_) {}));
    } catch (_) {
      // Best-effort stream teardown.
    }
  }

  Duration _remainingBudget(Stopwatch stopwatch) {
    final remaining = _timeout - stopwatch.elapsed;
    if (remaining <= Duration.zero) {
      throw const UpdateCheckException(
        UpdateCheckErrorKind.timeout,
        'Update check request timed out',
      );
    }
    return remaining;
  }

  bool _isTrustedRedirectUri(Uri target) {
    if (target.scheme.toLowerCase() != 'https') return false;
    if (target.userInfo.isNotEmpty) return false;
    if (target.hasPort && target.port != 443) return false;
    return target.host.toLowerCase() ==
        _latestReleaseApiUri.host.toLowerCase();
  }

  Future<List<int>> _readBoundedBytes(
    Stream<List<int>> stream,
    Stopwatch stopwatch,
  ) async {
    final completer = Completer<List<int>>();
    final builder = BytesBuilder(copy: false);
    StreamSubscription<List<int>>? sub;

    void cancelQuietly() {
      final active = sub;
      if (active != null) {
        unawaited(active.cancel().catchError((_) {}));
      }
    }

    sub = stream.listen(
      (chunk) {
        if (completer.isCompleted) return;
        if (builder.length + chunk.length > maxResponseBytes) {
          AppDiagnostics.record(
            'update.check',
            'Update check streaming response exceeded max size',
            level: AppDiagnosticLevel.warning,
          );
          completer.completeError(
            const UpdateCheckException(
              UpdateCheckErrorKind.invalidResponse,
              'Update response exceeded safety size limit',
            ),
          );
          cancelQuietly();
          return;
        }
        builder.add(chunk);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
        cancelQuietly();
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(builder.takeBytes());
        }
      },
      cancelOnError: true,
    );

    try {
      return await completer.future.timeout(_remainingBudget(stopwatch));
    } on TimeoutException {
      cancelQuietly();
      rethrow;
    }
  }

  Future<({http.StreamedResponse response, List<int> bytes})>
      _sendAndReadBounded() async {
    final stopwatch = Stopwatch()..start();
    var currentUri = _latestReleaseApiUri;

    for (var hop = 0; hop <= _maxRedirects; hop++) {
      final req = http.Request('GET', currentUri)
        ..followRedirects = false
        ..headers['Accept'] = 'application/vnd.github+json'
        ..headers['X-GitHub-Api-Version'] = '2022-11-28'
        ..headers['User-Agent'] = 'VaultPass/$_currentVersion';

      if (_lastEtag != null && _lastResult != null) {
        req.headers['If-None-Match'] = _lastEtag!;
      }

      final streamed = await _client.send(req).timeout(
            _remainingBudget(stopwatch),
          );

      final status = streamed.statusCode;
      if (_isRedirectStatus(status)) {
        _cancelStream(streamed.stream);
        if (hop >= _maxRedirects) {
          throw const UpdateCheckException(
            UpdateCheckErrorKind.invalidResponse,
            'Too many redirects during update check',
          );
        }
        final location = streamed.headers['location']?.trim() ?? '';
        if (location.isEmpty) {
          throw const UpdateCheckException(
            UpdateCheckErrorKind.invalidResponse,
            'Redirect response missing Location header',
          );
        }
        final nextUri = currentUri.resolve(location);
        if (!_isTrustedRedirectUri(nextUri)) {
          AppDiagnostics.record(
            'update.check',
            'Rejected untrusted redirect target during update check',
            level: AppDiagnosticLevel.warning,
          );
          throw const UpdateCheckException(
            UpdateCheckErrorKind.invalidResponse,
            'Untrusted redirect target',
          );
        }
        currentUri = nextUri;
        continue;
      }

      if (status == 304) {
        _cancelStream(streamed.stream);
        return (response: streamed, bytes: const <int>[]);
      }

      if (status == 404) {
        _cancelStream(streamed.stream);
        AppDiagnostics.record(
          'update.check',
          'No published GitHub release found (HTTP 404)',
          level: AppDiagnosticLevel.info,
        );
        throw const UpdateCheckException(
          UpdateCheckErrorKind.noRelease,
          'No published release found',
          statusCode: 404,
        );
      }

      final isRateLimited = status == 429 ||
          (status == 403 &&
              (streamed.headers['x-ratelimit-remaining'] == '0' ||
                  streamed.headers.containsKey('retry-after')));
      if (isRateLimited) {
        _cancelStream(streamed.stream);
        AppDiagnostics.record(
          'update.check',
          'GitHub API rate limit reached (HTTP $status)',
          level: AppDiagnosticLevel.warning,
        );
        throw UpdateCheckException(
          UpdateCheckErrorKind.rateLimited,
          'GitHub API rate limit reached',
          statusCode: status,
        );
      }

      if (status != 200) {
        _cancelStream(streamed.stream);
        AppDiagnostics.record(
          'update.check',
          'Unexpected HTTP status from update check: $status',
          level: AppDiagnosticLevel.warning,
        );
        throw UpdateCheckException(
          UpdateCheckErrorKind.httpError,
          'Unexpected HTTP status: $status',
          statusCode: status,
        );
      }

      final declaredLength = streamed.contentLength;
      if (declaredLength != null && declaredLength > maxResponseBytes) {
        _cancelStream(streamed.stream);
        AppDiagnostics.record(
          'update.check',
          'Update check response contentLength exceeded max size ($declaredLength bytes)',
          level: AppDiagnosticLevel.warning,
        );
        throw const UpdateCheckException(
          UpdateCheckErrorKind.invalidResponse,
          'Update response exceeded safety size limit',
        );
      }

      final bytes = await _readBoundedBytes(streamed.stream, stopwatch);
      return (response: streamed, bytes: bytes);
    }

    throw const UpdateCheckException(
      UpdateCheckErrorKind.invalidResponse,
      'Too many redirects during update check',
    );
  }

  Future<UpdateCheckResult> checkForUpdates() async {
    final currentParsed = AppVersion.tryParse(_currentVersion);
    if (currentParsed == null) {
      AppDiagnostics.record(
        'update.check',
        'Invalid local version format: $_currentVersion',
        level: AppDiagnosticLevel.warning,
      );
      throw const UpdateCheckException(
        UpdateCheckErrorKind.invalidResponse,
        'Invalid local application version',
      );
    }

    final ({http.StreamedResponse response, List<int> bytes}) fetched;
    try {
      fetched = await _sendAndReadBounded();
    } on UpdateCheckException {
      rethrow;
    } on TimeoutException catch (e) {
      AppDiagnostics.record(
        'update.check',
        'Update check timed out',
        error: e,
        level: AppDiagnosticLevel.warning,
      );
      throw const UpdateCheckException(
        UpdateCheckErrorKind.timeout,
        'Update check request timed out',
      );
    } on SocketException catch (e) {
      AppDiagnostics.record(
        'update.check',
        'Network error during update check',
        error: e,
        level: AppDiagnosticLevel.warning,
      );
      throw UpdateCheckException(
        UpdateCheckErrorKind.network,
        'Network error: ${e.message}',
      );
    } on HandshakeException catch (e) {
      AppDiagnostics.record(
        'update.check',
        'TLS handshake failed during update check',
        error: e,
        level: AppDiagnosticLevel.warning,
      );
      throw UpdateCheckException(
        UpdateCheckErrorKind.network,
        'TLS handshake error: ${e.message}',
      );
    } on http.ClientException catch (e) {
      AppDiagnostics.record(
        'update.check',
        'HTTP client error during update check',
        error: e,
        level: AppDiagnosticLevel.warning,
      );
      throw UpdateCheckException(
        UpdateCheckErrorKind.network,
        'HTTP client error: ${e.message}',
      );
    } on OSError catch (e) {
      AppDiagnostics.record(
        'update.check',
        'OS socket error during update check',
        error: e,
        level: AppDiagnosticLevel.warning,
      );
      throw UpdateCheckException(
        UpdateCheckErrorKind.network,
        'OS network error: ${e.message}',
      );
    }

    if (fetched.response.statusCode == 304) {
      final cached = _lastResult;
      if (cached == null) {
        throw const UpdateCheckException(
          UpdateCheckErrorKind.invalidResponse,
          'Received 304 Not Modified without cached release data',
          statusCode: 304,
        );
      }
      AppDiagnostics.record(
        'update.check',
        'Release info unchanged (HTTP 304, using cached result)',
        level: AppDiagnosticLevel.info,
      );
      return cached;
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(fetched.bytes, allowMalformed: true));
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'update.check',
        'Malformed JSON in update check response',
        error: e,
        level: AppDiagnosticLevel.warning,
      );
      throw const UpdateCheckException(
        UpdateCheckErrorKind.invalidResponse,
        'Malformed JSON response',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const UpdateCheckException(
        UpdateCheckErrorKind.invalidResponse,
        'Unexpected JSON root type',
      );
    }

    if (decoded['draft'] == true || decoded['prerelease'] == true) {
      AppDiagnostics.record(
        'update.check',
        'Rejected draft or prerelease payload returned by API',
        level: AppDiagnosticLevel.warning,
      );
      throw const UpdateCheckException(
        UpdateCheckErrorKind.invalidResponse,
        'Release payload is marked as draft or prerelease',
      );
    }

    final tagName = (decoded['tag_name'] as String?)?.trim() ?? '';
    final latestParsed = AppVersion.tryParse(tagName);
    if (latestParsed == null) {
      AppDiagnostics.record(
        'update.check',
        'Invalid release tag_name: $tagName',
        level: AppDiagnosticLevel.warning,
      );
      throw const UpdateCheckException(
        UpdateCheckErrorKind.invalidResponse,
        'Invalid release version tag',
      );
    }

    final rawHtmlUrl = (decoded['html_url'] as String?)?.trim() ?? '';
    final releaseUrl = isTrustedGitHubUrl(
      rawHtmlUrl,
      expectedOwner: _expectedOwner,
      expectedRepo: _expectedRepo,
    )
        ? rawHtmlUrl
        : AppInfo.githubReleasesUrl;

    final assets = <ReleaseAsset>[];
    final rawAssets = decoded['assets'];
    if (rawAssets is List) {
      for (final entry in rawAssets) {
        if (entry is! Map) continue;
        final name = (entry['name'] as String?)?.trim() ?? '';
        final downloadUrl =
            (entry['browser_download_url'] as String?)?.trim() ?? '';
        if (name.isEmpty ||
            !isTrustedGitHubUrl(
              downloadUrl,
              expectedOwner: _expectedOwner,
              expectedRepo: _expectedRepo,
            )) {
          continue;
        }
        final rawSize = entry['size'];
        final sizeBytes = rawSize is int && rawSize >= 0 ? rawSize : 0;
        assets.add(
          ReleaseAsset(
            name: name,
            downloadUrl: downloadUrl,
            sizeBytes: sizeBytes,
          ),
        );
      }
    }

    final rawName = (decoded['name'] as String?)?.trim() ?? '';
    final releaseName = rawName.isNotEmpty ? rawName : tagName;

    var releaseNotes = (decoded['body'] as String?)?.trim() ?? '';
    if (releaseNotes.length > maxReleaseNotesChars) {
      releaseNotes = '${releaseNotes.substring(0, maxReleaseNotesChars)}...';
    }

    final rawPublishedAt = (decoded['published_at'] as String?)?.trim();
    final publishedAt = rawPublishedAt != null && rawPublishedAt.isNotEmpty
        ? DateTime.tryParse(rawPublishedAt)
        : null;

    final hasUpdate = latestParsed > currentParsed;
    final recommendedAsset = pickRecommendedAsset(
      assets,
      _targetPlatform,
      abi: _targetAbi,
    );

    AppDiagnostics.record(
      'update.check',
      hasUpdate
          ? 'Update available: $currentParsed -> $latestParsed'
          : 'Already up to date: $currentParsed (latest: $latestParsed)',
      level: AppDiagnosticLevel.info,
    );

    final result = UpdateCheckResult(
      currentVersion: currentParsed.toString(),
      latestVersion: latestParsed.toString(),
      tagName: tagName,
      releaseName: releaseName,
      releaseNotes: releaseNotes,
      releaseUrl: releaseUrl,
      publishedAt: publishedAt,
      hasUpdate: hasUpdate,
      assets: List<ReleaseAsset>.unmodifiable(assets),
      recommendedAsset: recommendedAsset,
    );

    final etag = fetched.response.headers['etag']?.trim();
    if (etag != null && etag.isNotEmpty) {
      _lastEtag = etag;
      _lastResult = result;
    }

    return result;
  }
}
