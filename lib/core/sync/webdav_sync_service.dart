import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../crypto/vault_crypto.dart';
import '../diagnostics/app_diagnostics.dart';
import '../models/vault_models.dart';
import '../storage/attachment_store.dart';
import '../utils/text_encoding_repair.dart';
import 'hlc.dart';
import 'hlc_merge.dart';

class WebDavConfig {
  const WebDavConfig({
    required this.serverUrl,
    required this.username,
    required this.password,
    this.remoteFolder = '/VaultPass',
    this.autoSyncOnChange = true,
  });

  final String serverUrl;
  final String username;
  final String password;
  final String remoteFolder;
  final bool autoSyncOnChange;

  WebDavConfig copyWith({
    String? serverUrl,
    String? username,
    String? password,
    String? remoteFolder,
    bool? autoSyncOnChange,
  }) {
    return WebDavConfig(
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
      password: password ?? this.password,
      remoteFolder: remoteFolder ?? this.remoteFolder,
      autoSyncOnChange: autoSyncOnChange ?? this.autoSyncOnChange,
    );
  }

  String get _normalizedBaseUrl {
    var base = serverUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return base;
  }

  String get _normalizedFolder {
    var folder = remoteFolder.trim();
    if (folder.isEmpty) return '';
    if (!folder.startsWith('/')) folder = '/$folder';
    while (folder.endsWith('/')) {
      folder = folder.substring(0, folder.length - 1);
    }
    return folder;
  }

  static final RegExp _remoteFolderSplitPattern = RegExp(r'[/\\]');
  static final RegExp _safeIdPattern = RegExp(r'^[a-zA-Z0-9_-]+$');
  static final RegExp _vpxExtPattern = RegExp(r'\.vpx$', caseSensitive: false);
  static final RegExp _v2DirSuffixPattern = RegExp(r'_v2$', caseSensitive: false);
  static final RegExp _vpxFilePattern = RegExp(r'^([a-zA-Z0-9_-]+)\.vpx$');
  static final RegExp _v2DirPattern = RegExp(r'^([a-zA-Z0-9_-]+)_v2$');

  void validate() {
    final uri = Uri.tryParse(_normalizedBaseUrl);
    if (uri == null || uri.host.isEmpty) {
      throw WebDavSyncException('WebDAV 服务器地址格式无效');
    }
    if (uri.userInfo.isNotEmpty) {
      throw WebDavSyncException('WebDAV 服务器地址不应包含内嵌用户名或密码');
    }
    if (uri.hasQuery || uri.hasFragment) {
      throw WebDavSyncException('WebDAV 服务器地址不能包含查询参数 (?) 或片段 (#)');
    }
    if (remoteFolder.contains('?') || remoteFolder.contains('#')) {
      throw WebDavSyncException('远程目录路径不能包含 ? 或 #');
    }
    if (uri.scheme == 'http') {
      if (!_isPrivateOrLocalHost(uri.host)) {
        throw WebDavSyncException(
          '出于安全考虑，公网 WebDAV 仅支持 HTTPS 连接（局域网 NAS 可使用 HTTP）',
        );
      }
    } else if (uri.scheme != 'https') {
      throw WebDavSyncException('WebDAV 服务器地址必须使用 HTTPS 或局域网 HTTP');
    }
    if (remoteFolder.split(_remoteFolderSplitPattern).contains('..')) {
      throw WebDavSyncException('远程目录路径非法');
    }
  }

  static bool _isPrivateOrLocalHost(String host) {
    var lower = host.toLowerCase().trim();
    if (lower.startsWith('[') && lower.endsWith(']') && lower.length > 2) {
      lower = lower.substring(1, lower.length - 1);
    }
    if (lower == 'localhost' || lower.endsWith('.local')) {
      return true;
    }
    final ip = InternetAddress.tryParse(lower);
    if (ip == null) {
      return false;
    }
    final raw = ip.rawAddress;
    if (ip.type == InternetAddressType.IPv4 && raw.length == 4) {
      final a = raw[0];
      final b = raw[1];
      if (a == 10) return true; // 10.0.0.0/8
      if (a == 127) return true; // 127.0.0.0/8 loopback
      if (a == 169 && b == 254) return true; // 169.254.0.0/16 link-local
      if (a == 172 && b >= 16 && b <= 31) return true; // 172.16.0.0/12
      if (a == 192 && b == 168) return true; // 192.168.0.0/16
      return false;
    }
    if (ip.type == InternetAddressType.IPv6 && raw.length == 16) {
      if (ip.isLoopback) return true; // ::1
      if ((raw[0] & 0xFE) == 0xFC) return true; // fc00::/7 ULA
      if (raw[0] == 0xFE && (raw[1] & 0xC0) == 0x80) return true; // fe80::/10
      return false;
    }
    return false;
  }

  Uri folderUri() => Uri.parse('$_normalizedBaseUrl$_normalizedFolder/');

  /// Stable identifier for invalidating cached remote sync validators when
  /// the target server, folder, or account changes.
  String get syncFingerprint => '${folderUri()}|$username';

  Uri vaultFileUri(String vaultId) {
    if (!_safeIdPattern.hasMatch(vaultId)) {
      throw WebDavSyncException('无效的保险库 ID');
    }
    return Uri.parse('$_normalizedBaseUrl$_normalizedFolder/$vaultId.vpx');
  }

  Uri v2FolderUri(String vaultId) {
    _validateSafeId(vaultId, '保险库 ID');
    return Uri.parse('$_normalizedBaseUrl$_normalizedFolder/${vaultId}_v2/');
  }

  Uri v2ItemsFolderUri(String vaultId) {
    _validateSafeId(vaultId, '保险库 ID');
    return Uri.parse(
      '$_normalizedBaseUrl$_normalizedFolder/${vaultId}_v2/items/',
    );
  }

  Uri v2AttachmentsFolderUri(String vaultId) {
    _validateSafeId(vaultId, '保险库 ID');
    return Uri.parse(
      '$_normalizedBaseUrl$_normalizedFolder/${vaultId}_v2/attachments/',
    );
  }

  Uri v2ManifestUri(String vaultId) {
    _validateSafeId(vaultId, '保险库 ID');
    return Uri.parse(
      '$_normalizedBaseUrl$_normalizedFolder/${vaultId}_v2/manifest.json',
    );
  }

  static final RegExp _safeItemBlobPattern =
      RegExp(r'^[a-zA-Z0-9._-]+\.vpi$');

  Uri v2ItemUri(String vaultId, String itemId) {
    _validateSafeId(vaultId, '保险库 ID');
    _validateSafeId(itemId, '条目 ID');
    return Uri.parse(
      '$_normalizedBaseUrl$_normalizedFolder/${vaultId}_v2/items/$itemId.vpi',
    );
  }

  Uri v2ItemBlobUri(String vaultId, String blobName) {
    _validateSafeId(vaultId, '保险库 ID');
    if (!_safeItemBlobPattern.hasMatch(blobName) || blobName.contains('..')) {
      throw WebDavSyncException('无效的条目文件名');
    }
    return Uri.parse(
      '$_normalizedBaseUrl$_normalizedFolder/${vaultId}_v2/items/$blobName',
    );
  }

  Uri v2AttachmentUri(String vaultId, String attachmentId) {
    _validateSafeId(vaultId, '保险库 ID');
    _validateSafeId(attachmentId, '附件 ID');
    return Uri.parse(
      '$_normalizedBaseUrl$_normalizedFolder/${vaultId}_v2/attachments/$attachmentId.vpa',
    );
  }

  static void _validateSafeId(String id, String label) {
    if (!_safeIdPattern.hasMatch(id)) {
      throw WebDavSyncException('无效的$label');
    }
  }

  Map<String, String> authHeaders() {
    final token = base64Encode(utf8.encode('$username:$password'));
    return {
      'Authorization': 'Basic $token',
    };
  }

  Map<String, dynamic> toJson() => {
        'serverUrl': serverUrl,
        'username': username,
        'password': password,
        'remoteFolder': remoteFolder,
        'autoSyncOnChange': autoSyncOnChange,
      };

  factory WebDavConfig.fromJson(Map<String, dynamic> json) => WebDavConfig(
        serverUrl: json['serverUrl'] as String? ?? '',
        username: json['username'] as String? ?? '',
        password: json['password'] as String? ?? '',
        remoteFolder: json['remoteFolder'] as String? ?? '/VaultPass',
        autoSyncOnChange: json['autoSyncOnChange'] as bool? ?? true,
      );
}

class RemoteVaultFile {
  const RemoteVaultFile({
    required this.vaultId,
    required this.fileName,
    this.contentLength,
    this.lastModified,
    this.isV2 = false,
  });

  final String vaultId;
  final String fileName;
  final int? contentLength;
  final DateTime? lastModified;
  final bool isV2;
}

class RemoteManifestItemEntry {
  const RemoteManifestItemEntry({
    required this.hlc,
    required this.hash,
    this.deleted = false,
    this.blobName,
  });

  final String hlc;
  final String hash;
  final bool deleted;
  final String? blobName;

  static final RegExp _safeBlobPattern = RegExp(r'^[a-zA-Z0-9._-]+\.vpi$');

  Map<String, dynamic> toJson() => {
        'hlc': hlc,
        'hash': hash,
        'deleted': deleted,
        if (blobName != null && blobName!.isNotEmpty) 'blobName': blobName,
      };

  factory RemoteManifestItemEntry.fromJson(Map<String, dynamic> json) {
    final hlc = json['hlc'];
    final hash = json['hash'];
    final deleted = json['deleted'];
    final rawBlobName = json['blobName'];
    if (hlc is! String ||
        hlc.isEmpty ||
        hash is! String ||
        hash.isEmpty ||
        (deleted != null && deleted is! bool) ||
        (rawBlobName != null &&
            (rawBlobName is! String ||
                !_safeBlobPattern.hasMatch(rawBlobName) ||
                rawBlobName.contains('..')))) {
      throw WebDavSyncException('远端 manifest 条目字段无效');
    }
    return RemoteManifestItemEntry(
      hlc: hlc,
      hash: hash,
      deleted: deleted as bool? ?? false,
      blobName: rawBlobName as String?,
    );
  }
}

class RemoteManifestAttachmentEntry {
  const RemoteManifestAttachmentEntry({
    required this.itemId,
    required this.sizeBytes,
    required this.sha256,
  });

  final String itemId;
  final int sizeBytes;
  final String sha256;

  Map<String, dynamic> toJson() => {
        'itemId': itemId,
        'sizeBytes': sizeBytes,
        'sha256': sha256,
      };

  factory RemoteManifestAttachmentEntry.fromJson(Map<String, dynamic> json) {
    final itemId = json['itemId'];
    final sizeBytes = json['sizeBytes'];
    final sha256 = json['sha256'];
    if (itemId is! String ||
        itemId.isEmpty ||
        sizeBytes is! int ||
        sizeBytes < 0 ||
        sha256 is! String ||
        sha256.isEmpty) {
      throw WebDavSyncException('远端 manifest 附件字段无效');
    }
    return RemoteManifestAttachmentEntry(
      itemId: itemId,
      sizeBytes: sizeBytes,
      sha256: sha256,
    );
  }
}

class RemoteSyncManifest {
  const RemoteSyncManifest({
    this.protocolVersion = 2,
    required this.vaultId,
    required this.header,
    required this.updatedAt,
    required this.items,
    this.attachments = const {},
    this.purgedItems = const {},
    this.purgedCutoffHlc,
  });

  final int protocolVersion;
  final String vaultId;
  final VaultHeader header;
  final DateTime updatedAt;
  final Map<String, RemoteManifestItemEntry> items;
  final Map<String, RemoteManifestAttachmentEntry> attachments;
  final Map<String, String> purgedItems;
  final String? purgedCutoffHlc;

  Map<String, dynamic> toJson() => {
        'protocolVersion': protocolVersion,
        'vaultId': vaultId,
        'header': header.toJson(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'items': items.map((k, v) => MapEntry(k, v.toJson())),
        if (attachments.isNotEmpty)
          'attachments': attachments.map((k, v) => MapEntry(k, v.toJson())),
        if (purgedItems.isNotEmpty) 'purgedItems': purgedItems,
        if (purgedCutoffHlc != null && purgedCutoffHlc!.isNotEmpty)
          'purgedCutoffHlc': purgedCutoffHlc,
      };

  factory RemoteSyncManifest.fromJson(Map<String, dynamic> json) {
    final protocolVersion = json['protocolVersion'];
    if (protocolVersion is! int || protocolVersion != 2) {
      throw WebDavSyncException('不支持的远端同步协议版本: $protocolVersion');
    }
    final vaultId = json['vaultId'];
    final headerRaw = json['header'];
    final updatedAtRaw = json['updatedAt'];
    final rawItems = json['items'];
    if (vaultId is! String ||
        vaultId.isEmpty ||
        headerRaw is! Map<String, dynamic> ||
        updatedAtRaw is! String ||
        updatedAtRaw.isEmpty ||
        rawItems is! Map<String, dynamic>) {
      throw WebDavSyncException('远端同步清单 manifest.json 缺少必填字段或类型无效');
    }
    final parsedUpdatedAt = DateTime.tryParse(updatedAtRaw)?.toUtc();
    if (parsedUpdatedAt == null) {
      throw WebDavSyncException('远端同步清单更新时间格式无效');
    }

    final itemsMap = <String, RemoteManifestItemEntry>{};
    for (final entry in rawItems.entries) {
      if (entry.value is! Map<String, dynamic>) {
        throw WebDavSyncException('远端 manifest 条目格式无效: ${entry.key}');
      }
      itemsMap[entry.key] = RemoteManifestItemEntry.fromJson(
        entry.value as Map<String, dynamic>,
      );
    }

    final attMap = <String, RemoteManifestAttachmentEntry>{};
    final rawAtt = json['attachments'];
    if (rawAtt != null) {
      if (rawAtt is! Map<String, dynamic>) {
        throw WebDavSyncException('远端 manifest 附件索引格式无效');
      }
      for (final entry in rawAtt.entries) {
        if (entry.value is! Map<String, dynamic>) {
          throw WebDavSyncException('远端 manifest 附件条目格式无效: ${entry.key}');
        }
        attMap[entry.key] = RemoteManifestAttachmentEntry.fromJson(
          entry.value as Map<String, dynamic>,
        );
      }
    }

    final purgedMap = <String, String>{};
    final rawPurged = json['purgedItems'];
    if (rawPurged != null) {
      if (rawPurged is! Map<String, dynamic>) {
        throw WebDavSyncException('远端 manifest 已清除索引格式无效');
      }
      for (final entry in rawPurged.entries) {
        final v = entry.value;
        if (v is String && v.isNotEmpty && HlcTimestamp.tryParse(v) != null) {
          purgedMap[entry.key] = v;
        }
      }
    }

    final rawCutoff = json['purgedCutoffHlc'];
    final purgedCutoffHlc = (rawCutoff is String &&
            rawCutoff.isNotEmpty &&
            HlcTimestamp.tryParse(rawCutoff) != null)
        ? rawCutoff
        : null;

    return RemoteSyncManifest(
      protocolVersion: protocolVersion,
      vaultId: vaultId,
      header: VaultHeader.fromJson(headerRaw),
      updatedAt: parsedUpdatedAt,
      items: itemsMap,
      attachments: attMap,
      purgedItems: purgedMap,
      purgedCutoffHlc: purgedCutoffHlc,
    );
  }
}

class RemoteSyncValidator {
  const RemoteSyncValidator({
    this.etag,
    this.lastModified,
    this.contentLength,
    this.isV2 = true,
    this.configFingerprint = '',
  });

  final String? etag;
  final String? lastModified;
  final int? contentLength;
  final bool isV2;
  final String configFingerprint;

  bool get hasValidator =>
      (etag != null && etag!.isNotEmpty) ||
      (lastModified != null && lastModified!.isNotEmpty);

  static String? _normalizeWeakEtag(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.length >= 2 &&
        (trimmed.startsWith('W/') || trimmed.startsWith('w/'))) {
      final inner = trimmed.substring(2).trim();
      return inner.isEmpty ? null : inner;
    }
    return trimmed;
  }

  bool matchesRemote({
    String? etag,
    String? lastModified,
    int? contentLength,
  }) {
    final localEtag = _normalizeWeakEtag(this.etag);
    final remoteEtag = _normalizeWeakEtag(etag);
    if (localEtag != null && remoteEtag != null) {
      return localEtag == remoteEtag;
    }
    final localMod = this.lastModified?.trim();
    final remoteMod = lastModified?.trim();
    if ((localEtag == null || remoteEtag == null) &&
        localMod != null &&
        localMod.isNotEmpty &&
        remoteMod != null &&
        remoteMod.isNotEmpty) {
      final lengthMatches = this.contentLength == null ||
          contentLength == null ||
          this.contentLength == contentLength;
      return localMod == remoteMod && lengthMatches;
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
        if (etag != null && etag!.isNotEmpty) 'etag': etag,
        if (lastModified != null && lastModified!.isNotEmpty)
          'lastModified': lastModified,
        if (contentLength != null) 'contentLength': contentLength,
        'isV2': isV2,
        'configFingerprint': configFingerprint,
      };

  static RemoteSyncValidator? fromJson(Map<String, dynamic> json) {
    final etag = (json['etag'] as String?)?.trim();
    final lastModified = (json['lastModified'] as String?)?.trim();
    final contentLengthRaw = json['contentLength'];
    final contentLength = contentLengthRaw is int && contentLengthRaw >= 0
        ? contentLengthRaw
        : null;
    final isV2 = json['isV2'] as bool? ?? true;
    final configFingerprint = json['configFingerprint'] as String? ?? '';
    final validator = RemoteSyncValidator(
      etag: (etag == null || etag.isEmpty) ? null : etag,
      lastModified:
          (lastModified == null || lastModified.isEmpty) ? null : lastModified,
      contentLength: contentLength,
      isV2: isV2,
      configFingerprint: configFingerprint,
    );
    return validator.hasValidator ? validator : null;
  }
}

class WebDavSyncException implements Exception {
  WebDavSyncException(this.message);
  final String message;

  @override
  String toString() => 'WebDavSyncException: $message';
}

class WebDavSyncResult {
  const WebDavSyncResult({
    required this.mergedData,
    required this.downloadedItems,
    required this.uploadedItems,
    required this.syncedAt,
    this.optimisticLockUsed = false,
    this.retryCount = 0,
    this.downloadedAttachments = 0,
    this.uploadedAttachments = 0,
    this.incrementalUsed = false,
    this.updatedHeader,
    this.notModified = false,
    this.remoteValidator,
    this.downloadedRemoteItems = const [],
    this.mergedPurgedItems = const {},
  });

  final VaultData mergedData;
  final int downloadedItems;
  final int uploadedItems;
  final DateTime syncedAt;
  final bool optimisticLockUsed;
  final int retryCount;
  final int downloadedAttachments;
  final int uploadedAttachments;
  final bool incrementalUsed;
  final VaultHeader? updatedHeader;
  final bool notModified;
  final RemoteSyncValidator? remoteValidator;
  final List<VaultItem> downloadedRemoteItems;
  final Map<String, String> mergedPurgedItems;
}

class RestoredRemoteVault {
  const RestoredRemoteVault({
    required this.header,
    required this.data,
    required this.dek,
    required this.restoredAttachments,
    this.restoredAttachmentFiles = const {},
    this.stagingDirectory,
    this.fromV2Incremental = false,
    this.repairedVaultName = false,
    this.remoteValidator,
  });

  final VaultHeader header;
  final VaultData data;
  final Uint8List dek;
  final Map<String, Uint8List> restoredAttachments;
  final Map<String, File> restoredAttachmentFiles;
  final Directory? stagingDirectory;
  final bool fromV2Incremental;
  final bool repairedVaultName;
  final RemoteSyncValidator? remoteValidator;
}

class WebDavSyncService {
  WebDavSyncService({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  static const int maxResponseBytes = 50 * 1024 * 1024;
  static const int maxXmlResponseBytes = 10 * 1024 * 1024;
  static const int maxVpaWireBytes = AttachmentStore.maxVpaWireBytes;
  static const int _maxRedirects = 3;
  static final RegExp _unsafeXmlDeclarationPattern = RegExp(
    r'<!(?:DOCTYPE|ENTITY)\b',
    caseSensitive: false,
  );

  final http.Client _client;
  final bool _ownsClient;

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  static int _effectivePort(Uri uri) {
    if (uri.hasPort) return uri.port;
    return uri.scheme.toLowerCase() == 'https' ? 443 : 80;
  }

  static bool _isSameOrigin(Uri a, Uri b) {
    return a.scheme.toLowerCase() == b.scheme.toLowerCase() &&
        a.host.toLowerCase() == b.host.toLowerCase() &&
        _effectivePort(a) == _effectivePort(b);
  }

  static String? _findHeaderIgnoreCase(Map<String, String> headers, String name) {
    final target = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        return entry.value;
      }
    }
    return null;
  }

  Future<http.Response> _sendBounded({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    List<int>? bodyBytes,
    String? bodyText,
    required Duration timeout,
    required int maxBytes,
    bool followSafeRedirects = true,
  }) async {
    var currentMethod = method;
    var currentUri = uri;
    var currentBodyBytes = bodyBytes;
    var currentBodyText = bodyText;

    for (var redirectCount = 0; redirectCount <= _maxRedirects; redirectCount++) {
      final request = http.Request(currentMethod, currentUri)
        ..followRedirects = false
        ..headers.addAll(headers);
      if (currentBodyBytes != null) {
        request.bodyBytes = currentBodyBytes;
      } else if (currentBodyText != null) {
        request.body = currentBodyText;
      }

      final streamed = await _client.send(request).timeout(timeout);
      final status = streamed.statusCode;

      if (followSafeRedirects &&
          (status == 301 ||
              status == 302 ||
              status == 303 ||
              status == 307 ||
              status == 308)) {
        final location = _findHeaderIgnoreCase(streamed.headers, 'location')?.trim();
        if (location != null && location.isNotEmpty) {
          await _abortStream(streamed.stream);
          if (redirectCount >= _maxRedirects) {
            throw WebDavSyncException('WebDAV 重定向次数过多');
          }
          final nextUri = currentUri.resolve(location);
          if (currentUri.scheme.toLowerCase() == 'https' &&
              nextUri.scheme.toLowerCase() != 'https') {
            throw WebDavSyncException('拒绝将 WebDAV HTTPS 请求重定向降级为不安全协议');
          }
          if (!_isSameOrigin(currentUri, nextUri)) {
            throw WebDavSyncException('拒绝跨源 WebDAV 重定向以防凭据泄漏');
          }
          currentUri = nextUri;
          if (status == 303 && currentMethod.toUpperCase() != 'HEAD') {
            currentMethod = 'GET';
            currentBodyBytes = null;
            currentBodyText = null;
          }
          continue;
        }
      }

      final isHead = currentMethod.toUpperCase() == 'HEAD';
      if (isHead) {
        // Drain normally (bounded to 1024 stray bytes) so HttpClient preserves
        // HTTP keep-alive / TLS session reuse for any follow-up GET.
        var strayBytes = 0;
        var aborted = false;
        await for (final chunk in streamed.stream.timeout(timeout)) {
          strayBytes += chunk.length;
          if (strayBytes > 1024) {
            aborted = true;
            break;
          }
        }
        if (aborted) {
          AppDiagnostics.record(
            'webdav.head',
            'Truncated unexpected response body on HEAD request',
            level: AppDiagnosticLevel.warning,
          );
        }
        return http.Response.bytes(
          const <int>[],
          status,
          request: streamed.request,
          headers: streamed.headers,
          isRedirect: streamed.isRedirect,
          persistentConnection: streamed.persistentConnection,
          reasonPhrase: streamed.reasonPhrase,
        );
      }

      final declaredLen = streamed.contentLength;
      if (declaredLen != null && declaredLen > maxBytes) {
        await _abortStream(streamed.stream);
        throw WebDavSyncException('远端响应体大小超出安全上限');
      }

      final builder = BytesBuilder(copy: false);
      var totalBytes = 0;
      await for (final chunk in streamed.stream.timeout(timeout)) {
        totalBytes += chunk.length;
        if (totalBytes > maxBytes) {
          throw WebDavSyncException('远端响应体大小超出安全上限');
        }
        builder.add(chunk);
      }

      return http.Response.bytes(
        builder.takeBytes(),
        status,
        request: streamed.request,
        headers: streamed.headers,
        isRedirect: streamed.isRedirect,
        persistentConnection: streamed.persistentConnection,
        reasonPhrase: streamed.reasonPhrase,
      );
    }

    throw WebDavSyncException('WebDAV 重定向次数过多');
  }

  static Future<void> _abortStream(Stream<List<int>> stream) async {
    final sub = stream.listen((_) {}, onError: (_) {});
    await sub.cancel().catchError((_) {});
  }

  static Duration _transferTimeoutForBytes(int byteLength) {
    final seconds = (byteLength / (128 * 1024)).ceil();
    return Duration(seconds: seconds < 45 ? 45 : seconds);
  }

  static bool _isStrongEtag(String? etag) {
    if (etag == null) return false;
    final trimmed = etag.trim();
    if (trimmed.isEmpty) return false;
    return !trimmed.startsWith('W/') && !trimmed.startsWith('w/');
  }

  Future<http.Response> _sendStreamingFilePut({
    required Uri uri,
    required Map<String, String> headers,
    required File file,
    required int fileLength,
  }) async {
    final timeout = _transferTimeoutForBytes(fileLength);
    if (fileLength <= 2 * 1024 * 1024) {
      return _sendBounded(
        method: 'PUT',
        uri: uri,
        headers: headers,
        bodyBytes: await file.readAsBytes(),
        timeout: timeout,
        maxBytes: 1024 * 1024,
        followSafeRedirects: false,
      );
    }
    final req = http.StreamedRequest('PUT', uri)
      ..followRedirects = false
      ..contentLength = fileLength;
    req.headers.addAll(headers);
    final sendFuture = _client.send(req);
    try {
      await for (final chunk in file.openRead()) {
        req.sink.add(chunk);
      }
      await req.sink.close();
    } catch (e) {
      try {
        await req.sink.close();
      } catch (_) {}
      rethrow;
    }
    final streamed = await sendFuture.timeout(timeout);
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in streamed.stream.timeout(timeout)) {
      total += chunk.length;
      if (total > 1024 * 1024) {
        throw WebDavSyncException('远端上传响应体超出安全上限');
      }
      builder.add(chunk);
    }
    return http.Response.bytes(
      builder.takeBytes(),
      streamed.statusCode,
      request: streamed.request,
      headers: streamed.headers,
      isRedirect: streamed.isRedirect,
      persistentConnection: streamed.persistentConnection,
      reasonPhrase: streamed.reasonPhrase,
    );
  }

  static void _validateManifestDrift(RemoteSyncManifest manifest) {
    try {
      if (manifest.purgedCutoffHlc != null &&
          manifest.purgedCutoffHlc!.isNotEmpty) {
        final cutoff = HlcTimestamp.tryParse(manifest.purgedCutoffHlc);
        if (cutoff != null) {
          HlcClock.validateNotFutureDrifted(cutoff);
        }
      }
      for (final entry in manifest.items.values) {
        final h = HlcTimestamp.tryParse(entry.hlc);
        if (h != null) {
          HlcClock.validateNotFutureDrifted(h);
        }
      }
      for (final raw in manifest.purgedItems.values) {
        final h = HlcTimestamp.tryParse(raw);
        if (h != null) {
          HlcClock.validateNotFutureDrifted(h);
        }
      }
    } on HlcClockDriftException catch (e) {
      throw WebDavSyncException(e.message);
    }
  }

  static void _validateItemDrift(VaultItem item) {
    try {
      if (item.itemHlc.isNotEmpty) {
        final h = HlcTimestamp.tryParse(item.itemHlc);
        if (h != null) {
          HlcClock.validateNotFutureDrifted(h);
        }
      }
      for (final raw in item.fieldHlcs.values) {
        if (raw.isEmpty) continue;
        final h = HlcTimestamp.tryParse(raw);
        if (h != null) {
          HlcClock.validateNotFutureDrifted(h);
        }
      }
    } on HlcClockDriftException catch (e) {
      throw WebDavSyncException(e.message);
    }
  }

  /// Decodes an HTTP response body as UTF-8 regardless of whether the server
  /// omitted `charset=` in `Content-Type` (otherwise `package:http` falls back
  /// to Latin-1 and corrupts non-ASCII metadata like Chinese vault names).
  static String _decodeUtf8Body(http.Response response) {
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) return '';
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = response.body;
    }
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1);
    }
    return text;
  }

  Future<void> testConnection(WebDavConfig config) async {
    config.validate();
    final uri = Uri.parse('${config._normalizedBaseUrl}/');
    final response = await _sendBounded(
      method: 'PROPFIND',
      uri: uri,
      headers: {
        ...config.authHeaders(),
        'Depth': '0',
        'Content-Type': 'application/xml; charset=utf-8',
      },
      bodyText:
          '<?xml version="1.0" encoding="utf-8"?><D:propfind xmlns:D="DAV:"><D:prop><D:resourcetype/></D:prop></D:propfind>',
      timeout: const Duration(seconds: 15),
      maxBytes: maxXmlResponseBytes,
    );

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw WebDavSyncException('WebDAV 认证失败 (${response.statusCode})，请检查账号或应用专用密码');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WebDavSyncException('WebDAV 连接异常: HTTP ${response.statusCode}');
    }
  }

  Future<void> ensureRemoteFolder(WebDavConfig config) async {
    config.validate();
    final normalized = config._normalizedFolder;
    if (normalized.isEmpty) return;
    final segments = normalized.split('/').where((s) => s.isNotEmpty).toList();
    var current = '';
    for (final seg in segments) {
      current = '$current/$seg';
      final uri = Uri.parse('${config._normalizedBaseUrl}$current/');
      final response = await _sendBounded(
        method: 'MKCOL',
        uri: uri,
        headers: config.authHeaders(),
        timeout: const Duration(seconds: 15),
        maxBytes: 1024 * 1024,
        followSafeRedirects: false,
      );
      // 201 Created, 405 Already Exists, 301/200/204 OK are acceptable
      if (response.statusCode != 201 &&
          response.statusCode != 405 &&
          response.statusCode != 200 &&
          response.statusCode != 204) {
        throw WebDavSyncException(
          '无法创建远程目录 $current (HTTP ${response.statusCode})',
        );
      }
    }
  }

  Future<List<RemoteVaultFile>> listRemoteVaults(WebDavConfig config) async {
    config.validate();
    final response = await _sendBounded(
      method: 'PROPFIND',
      uri: config.folderUri(),
      headers: {
        ...config.authHeaders(),
        'Depth': '1',
        'Content-Type': 'application/xml; charset=utf-8',
      },
      bodyText:
          '<?xml version="1.0" encoding="utf-8"?><D:propfind xmlns:D="DAV:"><D:prop><D:resourcetype/><D:getcontentlength/><D:getlastmodified/></D:prop></D:propfind>',
      timeout: const Duration(seconds: 20),
      maxBytes: maxXmlResponseBytes,
    );

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw WebDavSyncException('WebDAV 认证失败 (${response.statusCode})，请检查账号或应用专用密码');
    }
    if (response.statusCode == 404) {
      return const [];
    }
    if (response.statusCode == 405 || response.statusCode == 501) {
      throw WebDavSyncException(
        '当前 WebDAV 服务器不支持目录扫描 (HTTP ${response.statusCode})，请直接输入远端文件名恢复',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WebDavSyncException('扫描远程目录失败: HTTP ${response.statusCode}');
    }

    final body = _decodeUtf8Body(response).trim();
    if (body.isEmpty) return const [];
    if (_unsafeXmlDeclarationPattern.hasMatch(body)) {
      AppDiagnostics.record(
        'webdav.propfind',
        'Rejected PROPFIND XML containing DOCTYPE or ENTITY declaration',
        level: AppDiagnosticLevel.warning,
      );
      throw WebDavSyncException('拒绝包含 DTD 或实体声明的 WebDAV XML 响应');
    }

    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(body);
    } on XmlException catch (e) {
      AppDiagnostics.record(
        'webdav.propfind',
        'Malformed PROPFIND XML response',
        error: e,
      );
      throw WebDavSyncException('远程目录 XML 响应解析失败');
    }

    final found = <String, RemoteVaultFile>{};
    final vpxFilePattern = WebDavConfig._vpxFilePattern;
    final v2DirPattern = WebDavConfig._v2DirPattern;
    final folderSegs = config
        .folderUri()
        .path
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();

    for (final respEl in doc.descendants.whereType<XmlElement>().where(
          (e) => e.name.local.toLowerCase() == 'response',
        )) {
      String? href;
      int? length;
      DateTime? modified;

      for (final child in respEl.descendants.whereType<XmlElement>()) {
        final local = child.name.local.toLowerCase();
        if (local == 'href' && href == null) {
          href = child.innerText.trim();
        } else if (local == 'getcontentlength' && length == null) {
          length = int.tryParse(child.innerText.trim());
        } else if (local == 'getlastmodified' && modified == null) {
          final rawDate = child.innerText.trim();
          if (rawDate.isNotEmpty) {
            modified = _tryParseWebDavDate(rawDate);
          }
        }
      }

      if (href == null || href.isEmpty) continue;
      final parsedUri = Uri.tryParse(href);
      final rawPath = parsedUri?.path ?? href;
      final segments =
          rawPath.split('/').where((s) => s.isNotEmpty).toList();
      if (segments.isEmpty) continue;
      // Skip the scanned base folder entry itself.
      if (segments.length <= folderSegs.length &&
          listEquals(segments, folderSegs)) {
        continue;
      }

      String lastSeg;
      try {
        lastSeg = Uri.decodeComponent(segments.last);
      } on FormatException catch (e) {
        AppDiagnostics.record(
          'webdav.propfind',
          'Invalid UTF-8 percent-encoding in PROPFIND href',
          error: e,
        );
        lastSeg = segments.last;
      } on ArgumentError catch (e) {
        AppDiagnostics.record(
          'webdav.propfind',
          'Invalid percent-encoding in PROPFIND href',
          error: e,
        );
        lastSeg = segments.last;
      }

      final v2Match = v2DirPattern.firstMatch(lastSeg);
      if (v2Match != null) {
        final vaultId = v2Match.group(1)!;
        found[vaultId] = RemoteVaultFile(
          vaultId: vaultId,
          fileName: '${vaultId}_v2 (增量同步)',
          contentLength: length,
          lastModified: modified,
          isV2: true,
        );
        continue;
      }

      if (href.endsWith('/')) continue;
      final match = vpxFilePattern.firstMatch(lastSeg);
      if (match == null) continue;

      final vaultId = match.group(1)!;
      final existing = found[vaultId];
      if (existing != null && existing.isV2) continue;
      found[vaultId] = RemoteVaultFile(
        vaultId: vaultId,
        fileName: lastSeg,
        contentLength: length,
        lastModified: modified,
      );
    }

    final list = found.values.toList()
      ..sort((a, b) {
        final am = a.lastModified;
        final bm = b.lastModified;
        if (am != null && bm != null) return bm.compareTo(am);
        return a.fileName.compareTo(b.fileName);
      });
    return list;
  }

  static DateTime? _tryParseWebDavDate(String raw) {
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso.toUtc();
    try {
      return HttpDate.parse(raw).toUtc();
    } on HttpException catch (e) {
      AppDiagnostics.record(
        'webdav.propfind',
        'Unparseable WebDAV Last-Modified date',
        error: e,
      );
      return null;
    }
  }

  Future<http.Response> _downloadRemoteVaultEnvelopeResponse(
    WebDavConfig config,
    String vaultId,
  ) async {
    config.validate();
    final cleanId =
        vaultId.trim().replaceFirst(WebDavConfig._vpxExtPattern, '');
    final fileUri = config.vaultFileUri(cleanId);
    final resp = await _sendBounded(
      method: 'GET',
      uri: fileUri,
      headers: config.authHeaders(),
      timeout: const Duration(seconds: 25),
      maxBytes: maxResponseBytes,
    );

    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw WebDavSyncException('WebDAV 认证失败 (${resp.statusCode})');
    }
    if (resp.statusCode == 404) {
      throw WebDavSyncException('远端未找到保险库文件 $cleanId.vpx');
    }
    if (resp.statusCode != 200 || _decodeUtf8Body(resp).trim().isEmpty) {
      throw WebDavSyncException('下载远程保险库失败: HTTP ${resp.statusCode}');
    }
    return resp;
  }

  Future<String> downloadRemoteVaultEnvelope(
    WebDavConfig config,
    String vaultId,
  ) async {
    final resp = await _downloadRemoteVaultEnvelopeResponse(config, vaultId);
    return _decodeUtf8Body(resp);
  }

  /// Restores either a v2 incremental remote vault (`<vaultId>_v2/manifest.json` + `.vpi` + `.vpa`)
  /// or falls back automatically to legacy `<vaultId>.vpx`.
  Future<RestoredRemoteVault> downloadRemoteVaultBundle({
    required WebDavConfig config,
    required String vaultId,
    required String masterPassword,
    bool useIsolate = true,
  }) async {
    config.validate();
    final cleanId = vaultId
        .trim()
        .replaceFirst(WebDavConfig._vpxExtPattern, '')
        .replaceFirst(WebDavConfig._v2DirSuffixPattern, '');

    final manifestResp = await _sendBounded(
      method: 'GET',
      uri: config.v2ManifestUri(cleanId),
      headers: config.authHeaders(),
      timeout: const Duration(seconds: 20),
      maxBytes: maxResponseBytes,
    );

    if (manifestResp.statusCode == 401 || manifestResp.statusCode == 403) {
      throw WebDavSyncException('WebDAV 认证失败 (${manifestResp.statusCode})');
    }

    final manifestBody = _decodeUtf8Body(manifestResp);
    if (manifestResp.statusCode == 200 && manifestBody.trim().isNotEmpty) {
      final Map<String, dynamic> manifestJson;
      final RemoteSyncManifest manifest;
      try {
        manifestJson = jsonDecode(manifestBody) as Map<String, dynamic>;
        manifest = RemoteSyncManifest.fromJson(manifestJson);
      } on WebDavSyncException {
        rethrow;
      } on VaultDecryptionException {
        rethrow;
      } on FormatException catch (e) {
        AppDiagnostics.record(
          'webdav.manifest',
          'Invalid remote manifest.json format',
          error: e,
        );
        throw WebDavSyncException('远程 manifest.json 解析失败');
      } on TypeError catch (e) {
        AppDiagnostics.record(
          'webdav.manifest',
          'Unexpected remote manifest.json structure',
          error: e,
        );
        throw WebDavSyncException('远程 manifest.json 解析失败');
      }
      final rawVaultName =
          (manifestJson['header'] as Map<String, dynamic>?)?['vaultName']
              as String?;
      final repairedVaultName =
          rawVaultName != null && rawVaultName != manifest.header.vaultName;

      if (manifest.vaultId != cleanId) {
        throw WebDavSyncException('远程 manifest 与所选保险库 ID 不匹配');
      }

      manifest.header.kdfParams.validate();
      final kek = await VaultCrypto.deriveKek(
        masterPassword,
        manifest.header.kdfParams,
        useIsolate: useIsolate,
      );
      final Uint8List dek;
      try {
        dek = await VaultCrypto.unwrapDek(
          manifest.header.wrappedDek,
          kek,
          vaultId: manifest.header.vaultId,
          formatVersion: manifest.header.formatVersion,
          kdfParams: manifest.header.kdfParams,
        );
      } finally {
        VaultCrypto.zeroize(kek);
      }

      try {
        final itemIds = manifest.items.keys.toList();
        final downloadedItems = await _runWorkerPool<String, VaultItem>(
          items: itemIds,
          concurrency: 6,
          worker: (itemId) async {
            final entry = manifest.items[itemId]!;
            final uri = entry.blobName != null
                ? config.v2ItemBlobUri(cleanId, entry.blobName!)
                : config.v2ItemUri(cleanId, itemId);
            final resp = await _sendBounded(
              method: 'GET',
              uri: uri,
              headers: config.authHeaders(),
              timeout: const Duration(seconds: 20),
              maxBytes: maxResponseBytes,
            );
            final itemBody = _decodeUtf8Body(resp);
            if (resp.statusCode != 200 || itemBody.trim().isEmpty) {
              throw WebDavSyncException(
                '下载条目 $itemId.vpi 失败: HTTP ${resp.statusCode}',
              );
            }
            final item = await _decryptItemEnvelope(
              itemBody,
              vaultId: cleanId,
              expectedItemId: itemId,
              dek: dek,
            );
            await _verifyDownloadedItemMatchesManifest(
              itemId: itemId,
              item: item,
              entry: entry,
              errorMessage: '远端条目 $itemId 哈希校验失败，可能存在传输损坏或篡改',
            );
            return item;
          },
        );
        downloadedItems.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

        final referencedAtts = <String, ({String itemId, VaultAttachment meta})>{};
        final activeAttIds = <String>{};
        for (final it in downloadedItems) {
          for (final att in it.attachments) {
            referencedAtts[att.id] = (itemId: it.id, meta: att);
            if (!it.isDeleted) {
              activeAttIds.add(att.id);
            }
          }
        }
        // SEC-04: Reject manifests stripped of active attachment entries.
        for (final requiredAttId in activeAttIds) {
          if (!manifest.attachments.containsKey(requiredAttId)) {
            throw WebDavSyncException(
              '远端清单缺少条目引用的加密附件 $requiredAttId，可能存在同步不完整或篡改',
            );
          }
        }

        final attIds = manifest.attachments.keys.toList();
        final attBytesMap = <String, Uint8List>{};
        final attFilesMap = <String, File>{};
        Directory? stagingDir;
        try {
          if (attIds.isNotEmpty) {
            final entries = await _runWorkerPool<
                String, ({String id, Uint8List? bytes, File? file})>(
              items: attIds,
              concurrency: 2,
              worker: (attId) async {
                final ref = referencedAtts[attId];
                if (ref == null) {
                  throw WebDavSyncException('远端清单包含未被引用的附件 $attId');
                }
                final expectedSize = manifest.attachments[attId]!.sizeBytes;
                final timeout = _transferTimeoutForBytes(expectedSize);
                if (expectedSize <= 4 * 1024 * 1024) {
                  final resp = await _sendBounded(
                    method: 'GET',
                    uri: config.v2AttachmentUri(cleanId, attId),
                    headers: config.authHeaders(),
                    timeout: timeout,
                    maxBytes: maxVpaWireBytes,
                  );
                  if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
                    throw WebDavSyncException(
                      '下载附件 $attId.vpa 失败: HTTP ${resp.statusCode}',
                    );
                  }
                  final vpaBytes = resp.bodyBytes;
                  await AttachmentStore.verifyEncryptedBytes(
                    vpaBytes: vpaBytes,
                    vaultId: cleanId,
                    itemId: ref.itemId,
                    attachment: ref.meta,
                    dek: dek,
                  );
                  return (id: attId, bytes: vpaBytes, file: null);
                }
                stagingDir ??= await Directory.systemTemp.createTemp('vp_dav_att_');
                final target = File(
                  '${stagingDir!.path}${Platform.pathSeparator}$attId.vpa',
                );
                final req = http.Request('GET', config.v2AttachmentUri(cleanId, attId))
                  ..followRedirects = false
                  ..headers.addAll(config.authHeaders());
                final streamed = await _client.send(req).timeout(timeout);
                if (streamed.statusCode != 200) {
                  await _abortStream(streamed.stream);
                  throw WebDavSyncException(
                    '下载附件 $attId.vpa 失败: HTTP ${streamed.statusCode}',
                  );
                }
                final raf = await target.open(mode: FileMode.write);
                var total = 0;
                try {
                  await for (final chunk in streamed.stream.timeout(timeout)) {
                    total += chunk.length;
                    if (total > maxVpaWireBytes) {
                      throw WebDavSyncException('远端附件大小超出安全上限');
                    }
                    await raf.writeFrom(chunk);
                  }
                  await raf.flush();
                } finally {
                  await raf.close();
                }
                if (total == 0) {
                  throw WebDavSyncException('下载附件 $attId.vpa 为空');
                }
                await AttachmentStore.verifyEncryptedFile(
                  vpaFile: target,
                  vaultId: cleanId,
                  itemId: ref.itemId,
                  attachment: ref.meta,
                  dek: dek,
                );
                return (id: attId, bytes: null, file: target);
              },
            );
            for (final e in entries) {
              if (e.bytes != null) {
                attBytesMap[e.id] = e.bytes!;
              } else if (e.file != null) {
                attFilesMap[e.id] = e.file!;
              }
            }
          }

          return RestoredRemoteVault(
            header: manifest.header,
            data: VaultData(
              vaultId: cleanId,
              schemaVersion: 2,
              items: downloadedItems,
              updatedAt: manifest.updatedAt,
            ),
            dek: dek,
            restoredAttachments: attBytesMap,
            restoredAttachmentFiles: attFilesMap,
            stagingDirectory: stagingDir,
            fromV2Incremental: true,
            repairedVaultName: repairedVaultName,
            remoteValidator: _buildValidatorFromHeaders(
              manifestResp.headers,
              isV2: true,
              configFingerprint: config.syncFingerprint,
            ),
          );
        } catch (_) {
          if (stagingDir != null && await stagingDir!.exists()) {
            try {
              await stagingDir!.delete(recursive: true);
            } on FileSystemException {
              // Best-effort cleanup.
            }
          }
          rethrow;
        }
      } catch (_) {
        VaultCrypto.zeroize(dek);
        rethrow;
      }
    }

    // Legacy .vpx fallback
    final legacyResp =
        await _downloadRemoteVaultEnvelopeResponse(config, cleanId);
    final envelope = _decodeUtf8Body(legacyResp);
    final decrypted = await VaultCrypto.decryptVaultContainer(
      envelope,
      masterPassword: masterPassword,
      useIsolate: useIsolate,
    );
    return RestoredRemoteVault(
      header: decrypted.header,
      data: decrypted.data,
      dek: decrypted.dek,
      restoredAttachments: decrypted.attachments,
      fromV2Incremental: false,
      repairedVaultName: decrypted.repairedVaultName,
      remoteValidator: _buildValidatorFromHeaders(
        legacyResp.headers,
        isV2: false,
        configFingerprint: config.syncFingerprint,
      ),
    );
  }

  /// Ensures `_v2/` and `items/` directories exist. Returns `false` if server
  /// rejects nested MKCOL (e.g. 403/409/501), signaling fallback to legacy `.vpx`.
  Future<bool> _tryEnsureCollection(WebDavConfig config, Uri uri) async {
    final response = await _sendBounded(
      method: 'MKCOL',
      uri: uri,
      headers: config.authHeaders(),
      timeout: const Duration(seconds: 15),
      maxBytes: 1024 * 1024,
      followSafeRedirects: false,
    );
    if (response.statusCode == 201 ||
        response.statusCode == 200 ||
        response.statusCode == 204 ||
        response.statusCode == 301 ||
        response.statusCode == 405) {
      return true;
    }
    if (response.statusCode == 401) {
      throw WebDavSyncException('WebDAV 认证失败 (401)');
    }
    if (response.statusCode == 403 ||
        response.statusCode == 409 ||
        response.statusCode == 501) {
      return false;
    }
    throw WebDavSyncException(
      '创建增量同步目录失败 (${uri.path}): HTTP ${response.statusCode}',
    );
  }

  static Uint8List _itemEnvelopeAad({
    required String vaultId,
    required String itemId,
    required String itemHlc,
  }) =>
      Uint8List.fromList(utf8.encode('vpi:2|$vaultId|$itemId|$itemHlc'));

  static Future<void> _verifyDownloadedItemMatchesManifest({
    required String itemId,
    required VaultItem item,
    required RemoteManifestItemEntry entry,
    required String errorMessage,
  }) async {
    if (item.itemHlc != entry.hlc ||
        !await HlcMergeEngine.matchesItemHash(
          item,
          entry.hash,
          allowLegacyHash: entry.blobName == null,
        )) {
      throw WebDavSyncException(errorMessage);
    }
  }

  Future<String> _encryptItemEnvelope(
    VaultItem item, {
    required Uint8List dek,
  }) async {
    final effectiveHlc = HlcMergeEngine.effectiveItemHlc(item).toString();
    final stampedItem = item.itemHlc == effectiveHlc
        ? item
        : item.copyWith(itemHlc: effectiveHlc);
    final plainBytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode({'v': 2, 'item': HlcMergeEngine.canonicalItemJson(stampedItem)}),
      ),
    );
    try {
      final blob = await VaultCrypto.encryptAesGcm(
        plainBytes,
        dek,
        aad: _itemEnvelopeAad(
          vaultId: stampedItem.vaultId,
          itemId: stampedItem.id,
          itemHlc: effectiveHlc,
        ),
      );
      return jsonEncode({
        'magic': 'VAULTPASS_VPI',
        'v': 2,
        'vaultId': stampedItem.vaultId,
        'itemId': stampedItem.id,
        'itemHlc': effectiveHlc,
        'blob': blob.toJson(),
      });
    } finally {
      VaultCrypto.zeroize(plainBytes);
    }
  }

  Future<VaultItem> _decryptItemEnvelope(
    String rawJson, {
    required String vaultId,
    required String expectedItemId,
    required Uint8List dek,
  }) async {
    final Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'webdav.vpi',
        'Invalid .vpi JSON format',
        error: e,
      );
      throw WebDavSyncException('增量条目 $expectedItemId 格式损坏');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'webdav.vpi',
        'Unexpected .vpi JSON structure',
        error: e,
      );
      throw WebDavSyncException('增量条目 $expectedItemId 格式损坏');
    }
    if (decoded['magic'] != 'VAULTPASS_VPI' ||
        decoded['vaultId'] != vaultId ||
        decoded['itemId'] != expectedItemId) {
      throw WebDavSyncException('增量条目 $expectedItemId 元数据校验失败');
    }
    if (decoded['v'] != 2) {
      throw WebDavSyncException('增量条目 $expectedItemId 协议版本不支持');
    }
    final itemHlc = decoded['itemHlc'] as String? ?? '';
    if (itemHlc.isEmpty || HlcTimestamp.tryParse(itemHlc) == null) {
      AppDiagnostics.record(
        'webdav.vpi',
        'Malformed or missing envelope itemHlc in .vpi',
        level: AppDiagnosticLevel.warning,
      );
      throw WebDavSyncException('增量条目 $expectedItemId HLC 时间戳格式损坏');
    }
    final EncryptedBlob blob;
    try {
      blob = EncryptedBlob.fromJson(decoded['blob'] as Map<String, dynamic>);
    } on VaultDecryptionException {
      rethrow;
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'webdav.vpi',
        'Invalid blob structure in .vpi envelope',
        error: e,
      );
      throw WebDavSyncException('增量条目 $expectedItemId 密文头格式损坏');
    }
    final plainBytes = await VaultCrypto.decryptAesGcm(
      blob,
      dek,
      aad: _itemEnvelopeAad(
        vaultId: vaultId,
        itemId: expectedItemId,
        itemHlc: itemHlc,
      ),
    );
    try {
      final payload =
          jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
      if (payload['v'] != 2) {
        throw WebDavSyncException('增量条目 $expectedItemId 内部协议版本不支持');
      }
      final item = VaultItem.fromJson(payload['item'] as Map<String, dynamic>);
      if (item.id != expectedItemId || item.vaultId != vaultId) {
        throw WebDavSyncException('增量条目 $expectedItemId 内部身份不匹配');
      }
      if (item.itemHlc != itemHlc) {
        throw WebDavSyncException('增量条目 $expectedItemId 内外部 HLC 不一致');
      }
      HlcMergeEngine.validateItemHlcs(item);
      return item;
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'webdav.vpi',
        'Corrupted decrypted .vpi item payload',
        error: e,
      );
      throw WebDavSyncException('增量条目 $expectedItemId 内容解析失败');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'webdav.vpi',
        'Invalid decrypted .vpi item structure',
        error: e,
      );
      throw WebDavSyncException('增量条目 $expectedItemId 内容解析失败');
    } finally {
      VaultCrypto.zeroize(plainBytes);
    }
  }

  static Future<List<R>> _runWorkerPool<T, R>({
    required List<T> items,
    required int concurrency,
    required Future<R> Function(T item) worker,
  }) async {
    if (items.isEmpty) return <R>[];
    final results = List<R?>.filled(items.length, null);
    var nextIndex = 0;
    final workerCount = items.length < concurrency ? items.length : concurrency;

    Future<void> runWorker() async {
      while (true) {
        final idx = nextIndex;
        if (idx >= items.length) break;
        nextIndex++;
        results[idx] = await worker(items[idx]);
      }
    }

    await Future.wait(List.generate(workerCount, (_) => runWorker()));
    return results.cast<R>();
  }

  /// Pull-only, minimal-bandwidth incremental cloud fetch.
  ///
  /// Uses a cached [RemoteSyncValidator] with `HEAD` (and conditional `GET`
  /// fallback when `HEAD` is unsupported) so unchanged vaults transfer 0 bytes
  /// of manifest or item payload. When remote changes exist, downloads only
  /// items whose hash differs from local state (or missing locally) and merges
  /// them with HLC without issuing any `MKCOL` or `PUT` uploads.
  static ({Map<String, String> merged, String? cutoffHlc}) _mergePurgedMapsWithCutoff(
    Map<String, String> localPurged,
    Map<String, String> remotePurged, {
    String? remoteCutoffHlc,
  }) {
    final cutoffMs = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 90))
        .millisecondsSinceEpoch;
    HlcTimestamp? maxCutoff = HlcTimestamp.tryParse(remoteCutoffHlc);
    final merged = <String, String>{};
    void consider(String id, String rawHlc) {
      final h = HlcTimestamp.tryParse(rawHlc);
      if (h == null) return;
      if (h.physicalMs < cutoffMs) {
        if (maxCutoff == null || h.compareTo(maxCutoff!) > 0) {
          maxCutoff = h;
        }
        return;
      }
      final existing = merged[id];
      final existingH = existing == null ? null : HlcTimestamp.tryParse(existing);
      if (existingH == null || h.compareTo(existingH) > 0) {
        merged[id] = rawHlc;
      }
    }
    for (final e in localPurged.entries) {
      consider(e.key, e.value);
    }
    for (final e in remotePurged.entries) {
      consider(e.key, e.value);
    }
    return (merged: merged, cutoffHlc: maxCutoff?.toString());
  }

  static bool _isMissingItemPurgedByCutoff({
    required VaultItem localItem,
    required String? purgedCutoffHlc,
    required Set<String> lastSyncedItemIds,
  }) {
    if (purgedCutoffHlc == null || purgedCutoffHlc.isEmpty) return false;
    final cutoff = HlcTimestamp.tryParse(purgedCutoffHlc);
    if (cutoff == null) return false;
    if (!lastSyncedItemIds.contains(localItem.id)) return false;
    final itemHlc = HlcTimestamp.tryParse(localItem.itemHlc);
    if (itemHlc == null) {
      return HlcTimestamp.fromLegacyDateTime(localItem.updatedAt)
              .compareTo(cutoff) <=
          0;
    }
    return itemHlc.compareTo(cutoff) <= 0;
  }

  static bool _isPurgedAtOrAfter(
    Map<String, String> purgedMap,
    String itemId,
    String? itemHlcRaw,
  ) {
    final purgeRaw = purgedMap[itemId];
    if (purgeRaw == null) return false;
    final purgeHlc = HlcTimestamp.tryParse(purgeRaw);
    if (purgeHlc == null) return false;
    if (itemHlcRaw == null || itemHlcRaw.isEmpty) return true;
    final itemHlc = HlcTimestamp.tryParse(itemHlcRaw);
    if (itemHlc == null) return true;
    return purgeHlc.compareTo(itemHlc) >= 0;
  }

  Future<void> _deleteRemoteQuietly(
    WebDavConfig config,
    Uri uri,
    Map<String, String> auth,
  ) async {
    try {
      final resp = await _sendBounded(
        method: 'DELETE',
        uri: uri,
        headers: auth,
        timeout: const Duration(seconds: 15),
        maxBytes: 64 * 1024,
        followSafeRedirects: false,
      );
      if (resp.statusCode != 200 &&
          resp.statusCode != 204 &&
          resp.statusCode != 404 &&
          resp.statusCode != 405) {
        AppDiagnostics.record(
          'webdav.gc',
          'Best-effort DELETE returned HTTP ${resp.statusCode} for ${uri.path}',
        );
      }
    } on Exception catch (e) {
      AppDiagnostics.record(
        'webdav.gc',
        'Best-effort DELETE failed for ${uri.path}',
        error: e,
      );
    }
  }

  Future<WebDavSyncResult> pullVaultIncremental({
    required VaultData localData,
    VaultHeader? localHeader,
    required Uint8List dek,
    required WebDavConfig config,
    AttachmentStore? attachmentStore,
    RemoteSyncValidator? cachedValidator,
    Map<String, String> localPurgedItems = const {},
    Set<String> lastSyncedItemIds = const {},
  }) async {
    config.validate();

    final vaultId = localData.vaultId;
    final auth = config.authHeaders();
    final fingerprint = config.syncFingerprint;
    final validCache = (cachedValidator != null &&
            cachedValidator.hasValidator &&
            cachedValidator.configFingerprint == fingerprint)
        ? cachedValidator
        : null;

    final manifestUri = config.v2ManifestUri(vaultId);
    var headConfirmedChanged = false;
    var tryLegacy = false;

    // 1. Cheap HEAD probe for v2 manifest.json when we have a cached validator
    // (including legacy caches so 404 doesn't transfer an HTML error body).
    if (validCache != null) {
      final headHeaders = validCache.isV2
          ? _conditionalHeaders(auth, validCache)
          : auth;
      final headResp = await _sendBounded(
        method: 'HEAD',
        uri: manifestUri,
        headers: headHeaders,
        timeout: const Duration(seconds: 15),
        maxBytes: 1024,
      );
      if (validCache.isV2 && headResp.statusCode == 304) {
        return WebDavSyncResult(
          mergedData: localData,
          downloadedItems: 0,
          uploadedItems: 0,
          syncedAt: DateTime.now().toUtc(),
          incrementalUsed: true,
          notModified: true,
          remoteValidator: validCache,
        );
      }
      if (headResp.statusCode == 401 || headResp.statusCode == 403) {
        throw WebDavSyncException('WebDAV 认证失败 (${headResp.statusCode})');
      }
      if (headResp.statusCode == 404) {
        tryLegacy = true;
      } else if (headResp.statusCode == 200) {
        if (validCache.isV2 &&
            validCache.matchesRemote(
              etag: _extractEtag(headResp.headers),
              lastModified: _extractLastModified(headResp.headers),
              contentLength: _extractContentLength(headResp.headers),
            )) {
          return WebDavSyncResult(
            mergedData: localData,
            downloadedItems: 0,
            uploadedItems: 0,
            syncedAt: DateTime.now().toUtc(),
            incrementalUsed: true,
            notModified: true,
            remoteValidator: validCache,
          );
        }
        headConfirmedChanged = validCache.isV2;
      } else if (headResp.statusCode == 405 || headResp.statusCode == 501) {
        // Server does not support HEAD; fall through to conditional GET.
      } else {
        throw WebDavSyncException(
          '检查远端同步清单失败: HTTP ${headResp.statusCode}',
        );
      }
    }

    // 2. Conditional or direct GET manifest.json.
    if (!tryLegacy) {
      final getHeaders = (validCache != null &&
              validCache.isV2 &&
              !headConfirmedChanged)
          ? _conditionalHeaders(auth, validCache)
          : auth;
      final getManifest = await _sendBounded(
        method: 'GET',
        uri: manifestUri,
        headers: getHeaders,
        timeout: const Duration(seconds: 20),
        maxBytes: maxResponseBytes,
      );

      if (getManifest.statusCode == 304) {
        return WebDavSyncResult(
          mergedData: localData,
          downloadedItems: 0,
          uploadedItems: 0,
          syncedAt: DateTime.now().toUtc(),
          incrementalUsed: true,
          notModified: true,
          remoteValidator: validCache,
        );
      }
      if (getManifest.statusCode == 401 || getManifest.statusCode == 403) {
        throw WebDavSyncException('WebDAV 认证失败 (${getManifest.statusCode})');
      }
      if (getManifest.statusCode == 404) {
        tryLegacy = true;
      } else if (getManifest.statusCode == 200) {
        final manifestBodyText = _decodeUtf8Body(getManifest);
        if (manifestBodyText.trim().isEmpty) {
          throw WebDavSyncException('远端同步清单响应体为空');
        }
        final RemoteSyncManifest remoteManifest;
        try {
          remoteManifest = RemoteSyncManifest.fromJson(
            jsonDecode(manifestBodyText) as Map<String, dynamic>,
          );
        } on WebDavSyncException {
          rethrow;
        } on FormatException catch (e) {
          AppDiagnostics.record(
            'webdav.pull',
            'Invalid remote sync manifest JSON during startup pull',
            error: e,
          );
          throw WebDavSyncException('远端同步清单 manifest.json 解析失败');
        } on TypeError catch (e) {
          AppDiagnostics.record(
            'webdav.pull',
            'Unexpected remote sync manifest structure during startup pull',
            error: e,
          );
          throw WebDavSyncException('远端同步清单 manifest.json 解析失败');
        }
        if (remoteManifest.vaultId != vaultId) {
          throw WebDavSyncException('远端同步清单与本地保险库 ID 不匹配');
        }
        _validateManifestDrift(remoteManifest);

        final nextValidator = _buildValidatorFromHeaders(
          getManifest.headers,
          isV2: true,
          configFingerprint: fingerprint,
        );

        final purgedState = _mergePurgedMapsWithCutoff(
          localPurgedItems,
          remoteManifest.purgedItems,
          remoteCutoffHlc: remoteManifest.purgedCutoffHlc,
        );
        final mergedPurged = purgedState.merged;
        final localMap = {for (final it in localData.items) it.id: it};
        final toDownloadIds = <String>[];
        for (final entry in remoteManifest.items.entries) {
          if (_isPurgedAtOrAfter(mergedPurged, entry.key, entry.value.hlc)) {
            continue;
          }
          final localItem = localMap[entry.key];
          if (localItem == null) {
            toDownloadIds.add(entry.key);
            continue;
          }
          if (!await HlcMergeEngine.matchesItemHash(
            localItem,
            entry.value.hash,
            allowLegacyHash: entry.value.blobName == null,
          )) {
            toDownloadIds.add(entry.key);
          }
        }

        final downloadedItems = await _runWorkerPool<String, VaultItem>(
          items: toDownloadIds,
          concurrency: 6,
          worker: (itemId) async {
            final entry = remoteManifest.items[itemId]!;
            final uri = entry.blobName != null
                ? config.v2ItemBlobUri(vaultId, entry.blobName!)
                : config.v2ItemUri(vaultId, itemId);
            final resp = await _sendBounded(
              method: 'GET',
              uri: uri,
              headers: auth,
              timeout: const Duration(seconds: 20),
              maxBytes: maxResponseBytes,
            );
            final itemBody = _decodeUtf8Body(resp);
            if (resp.statusCode != 200 || itemBody.trim().isEmpty) {
              throw WebDavSyncException(
                '下载增量条目 $itemId.vpi 失败: HTTP ${resp.statusCode}',
              );
            }
            final item = await _decryptItemEnvelope(
              itemBody,
              vaultId: vaultId,
              expectedItemId: itemId,
              dek: dek,
            );
            await _verifyDownloadedItemMatchesManifest(
              itemId: itemId,
              item: item,
              entry: entry,
              errorMessage: '远端条目 $itemId 哈希校验失败，可能存在并发覆盖或传输损坏',
            );
            _validateItemDrift(item);
            return item;
          },
        );

        Map<String, VaultItem>? mergedMap;
        final downloadedRemoteItems = <VaultItem>[];
        var downloadedCount = 0;
        for (final it in localData.items) {
          if (_isPurgedAtOrAfter(mergedPurged, it.id, it.itemHlc) ||
              (!remoteManifest.items.containsKey(it.id) &&
                  _isMissingItemPurgedByCutoff(
                    localItem: it,
                    purgedCutoffHlc: purgedState.cutoffHlc,
                    lastSyncedItemIds: lastSyncedItemIds,
                  ))) {
            mergedMap ??= Map<String, VaultItem>.from(localMap);
            mergedMap.remove(it.id);
            downloadedCount++;
          }
        }
        for (final remoteItem in downloadedItems) {
          if (_isPurgedAtOrAfter(mergedPurged, remoteItem.id, remoteItem.itemHlc)) {
            continue;
          }
          final localItem = (mergedMap ?? localMap)[remoteItem.id];
          if (localItem == null) {
            mergedMap ??= Map<String, VaultItem>.from(localMap);
            mergedMap[remoteItem.id] = remoteItem;
            downloadedRemoteItems.add(remoteItem);
            downloadedCount++;
          } else {
            final res = HlcMergeEngine.mergeItem(localItem, remoteItem);
            if (res.changedFromLocal) {
              mergedMap ??= Map<String, VaultItem>.from(localMap);
              mergedMap[remoteItem.id] = res.merged;
              downloadedRemoteItems.add(remoteItem);
              downloadedCount++;
            }
          }
        }

        final mergedItems = downloadedCount > 0 && mergedMap != null
            ? (mergedMap.values.toList()
              ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)))
            : localData.items;

        var downloadedAtt = 0;
        if (attachmentStore != null && remoteManifest.attachments.isNotEmpty) {
          final referencedAtts =
              <String, ({String itemId, VaultAttachment meta})>{};
          for (final it in mergedItems) {
            for (final att in it.attachments) {
              referencedAtts[att.id] = (itemId: it.id, meta: att);
            }
          }
          final toDownloadAttIds = <String>[];
          for (final attId in referencedAtts.keys) {
            if (remoteManifest.attachments.containsKey(attId) &&
                !await attachmentStore.hasAttachment(vaultId, attId)) {
              toDownloadAttIds.add(attId);
            }
          }
          if (toDownloadAttIds.isNotEmpty) {
            await _runWorkerPool<String, void>(
              items: toDownloadAttIds,
              concurrency: 2,
              worker: (attId) async {
                final ref = referencedAtts[attId]!;
                final resp = await _sendBounded(
                  method: 'GET',
                  uri: config.v2AttachmentUri(vaultId, attId),
                  headers: auth,
                  timeout: const Duration(seconds: 45),
                  maxBytes: maxVpaWireBytes,
                );
                if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
                  throw WebDavSyncException(
                    '下载加密附件 $attId.vpa 失败: HTTP ${resp.statusCode}',
                  );
                }
                final vpaBytes = resp.bodyBytes;
                await AttachmentStore.verifyEncryptedBytes(
                  vpaBytes: vpaBytes,
                  vaultId: vaultId,
                  itemId: ref.itemId,
                  attachment: ref.meta,
                  dek: dek,
                );
                final target =
                    await attachmentStore.attachmentFile(vaultId, attId);
                final tmpFile = File('${target.path}.tmp');
                try {
                  await tmpFile.writeAsBytes(vpaBytes, flush: true);
                  if (await target.exists()) await target.delete();
                  await tmpFile.rename(target.path);
                } catch (_) {
                  if (await tmpFile.exists()) {
                    try {
                      await tmpFile.delete();
                    } on FileSystemException {
                      // Best-effort temp cleanup.
                    }
                  }
                  rethrow;
                }
                downloadedAtt++;
              },
            );
          }
        }

        var latestUpdatedAt = localData.updatedAt;
        if (downloadedCount > 0 &&
            remoteManifest.updatedAt.isAfter(latestUpdatedAt)) {
          latestUpdatedAt = remoteManifest.updatedAt;
        }
        if (downloadedCount > 0) {
          for (final it in mergedItems) {
            if (it.updatedAt.isAfter(latestUpdatedAt)) {
              latestUpdatedAt = it.updatedAt;
            }
          }
        }

        final hasNewerRemoteHeader = localHeader == null ||
            remoteManifest.header.updatedAt.isAfter(localHeader.updatedAt);
        return WebDavSyncResult(
          mergedData: downloadedCount > 0
              ? localData.copyWith(
                  items: mergedItems,
                  updatedAt: latestUpdatedAt,
                )
              : localData,
          downloadedItems: downloadedCount,
          uploadedItems: 0,
          downloadedAttachments: downloadedAtt,
          uploadedAttachments: 0,
          syncedAt: DateTime.now().toUtc(),
          incrementalUsed: true,
          updatedHeader: hasNewerRemoteHeader ? remoteManifest.header : null,
          notModified: false,
          remoteValidator: nextValidator,
          downloadedRemoteItems: downloadedRemoteItems,
          mergedPurgedItems: mergedPurged,
        );
      } else {
        throw WebDavSyncException(
          '拉取远端同步清单失败: HTTP ${getManifest.statusCode}',
        );
      }
    }

    // 3. Legacy single-file `.vpx` pull-only fallback.
    final fileUri = config.vaultFileUri(vaultId);
    var legacyHeadConfirmedChanged = false;
    if (validCache != null && !validCache.isV2) {
      final headResp = await _sendBounded(
        method: 'HEAD',
        uri: fileUri,
        headers: _conditionalHeaders(auth, validCache),
        timeout: const Duration(seconds: 15),
        maxBytes: 1024,
      );
      if (headResp.statusCode == 304) {
        return WebDavSyncResult(
          mergedData: localData,
          downloadedItems: 0,
          uploadedItems: 0,
          syncedAt: DateTime.now().toUtc(),
          incrementalUsed: false,
          notModified: true,
          remoteValidator: validCache,
        );
      }
      if (headResp.statusCode == 401 || headResp.statusCode == 403) {
        throw WebDavSyncException('WebDAV 认证失败 (${headResp.statusCode})');
      }
      if (headResp.statusCode == 404) {
        return WebDavSyncResult(
          mergedData: localData,
          downloadedItems: 0,
          uploadedItems: 0,
          syncedAt: DateTime.now().toUtc(),
          incrementalUsed: false,
          notModified: true,
          remoteValidator: null,
        );
      }
      if (headResp.statusCode == 200) {
        if (validCache.matchesRemote(
          etag: _extractEtag(headResp.headers),
          lastModified: _extractLastModified(headResp.headers),
          contentLength: _extractContentLength(headResp.headers),
        )) {
          return WebDavSyncResult(
            mergedData: localData,
            downloadedItems: 0,
            uploadedItems: 0,
            syncedAt: DateTime.now().toUtc(),
            incrementalUsed: false,
            notModified: true,
            remoteValidator: validCache,
          );
        }
        legacyHeadConfirmedChanged = true;
      } else if (headResp.statusCode != 405 && headResp.statusCode != 501) {
        throw WebDavSyncException('检查远端保险库失败: HTTP ${headResp.statusCode}');
      }
    }

    final legacyGetHeaders = (validCache != null &&
            !validCache.isV2 &&
            !legacyHeadConfirmedChanged)
        ? _conditionalHeaders(auth, validCache)
        : auth;
    final legacyResp = await _sendBounded(
      method: 'GET',
      uri: fileUri,
      headers: legacyGetHeaders,
      timeout: const Duration(seconds: 20),
      maxBytes: maxResponseBytes,
    );
    if (legacyResp.statusCode == 304) {
      return WebDavSyncResult(
        mergedData: localData,
        downloadedItems: 0,
        uploadedItems: 0,
        syncedAt: DateTime.now().toUtc(),
        incrementalUsed: false,
        notModified: true,
        remoteValidator: validCache,
      );
    }
    if (legacyResp.statusCode == 404) {
      return WebDavSyncResult(
        mergedData: localData,
        downloadedItems: 0,
        uploadedItems: 0,
        syncedAt: DateTime.now().toUtc(),
        incrementalUsed: false,
        notModified: true,
        remoteValidator: null,
      );
    }
    if (legacyResp.statusCode == 401 || legacyResp.statusCode == 403) {
      throw WebDavSyncException('WebDAV 认证失败 (${legacyResp.statusCode})');
    }
    if (legacyResp.statusCode != 200) {
      throw WebDavSyncException('拉取远程保险库失败: HTTP ${legacyResp.statusCode}');
    }
    final legacyBody = _decodeUtf8Body(legacyResp);
    if (legacyBody.trim().isEmpty) {
      throw WebDavSyncException('远端保险库返回 HTTP 200 但响应体为空');
    }
    final legacyDecrypted = await VaultCrypto.decryptVaultContainer(
      legacyBody,
      dek: dek,
    );
    if (legacyDecrypted.data.vaultId != vaultId) {
      throw WebDavSyncException('远程保险库 ID 与本地不匹配');
    }
    final merge = mergeVaultData(
      localData: localData,
      remoteData: legacyDecrypted.data,
    );
    final nextValidator = _buildValidatorFromHeaders(
      legacyResp.headers,
      isV2: false,
      configFingerprint: fingerprint,
    );
    final downloadedRemoteItems = merge.fromRemoteCount > 0
        ? legacyDecrypted.data.items
        : const <VaultItem>[];
    return WebDavSyncResult(
      mergedData: merge.fromRemoteCount > 0 ? merge.merged : localData,
      downloadedItems: merge.fromRemoteCount,
      uploadedItems: 0,
      syncedAt: DateTime.now().toUtc(),
      incrementalUsed: false,
      updatedHeader: (localHeader == null ||
              legacyDecrypted.header.updatedAt.isAfter(localHeader.updatedAt))
          ? legacyDecrypted.header
          : null,
      notModified: false,
      remoteValidator: nextValidator,
      downloadedRemoteItems: downloadedRemoteItems,
    );
  }

  /// Remote `manifest.json` + delta `.vpi` + `.vpa` attachment incremental sync with
  /// HLC field-level merge and optimistic locking (`If-Match` / `If-None-Match` + `412` retry).
  /// Falls back cleanly to single-file `syncVault` if server disallows nested `MKCOL`.
  Future<WebDavSyncResult> syncVaultIncremental({
    required VaultData localData,
    required VaultHeader header,
    required Uint8List dek,
    required WebDavConfig config,
    AttachmentStore? attachmentStore,
    Map<String, String> localPurgedItems = const {},
    Set<String> lastSyncedItemIds = const {},
    int maxRetries = 3,
    Duration Function(int attempt)? retryDelay,
  }) async {
    config.validate();

    final vaultId = localData.vaultId;
    final auth = config.authHeaders();
    final manifestUri = config.v2ManifestUri(vaultId);
    var retries = 0;
    var skipIfNoneMatch = false;
    var ensuredV2Collections = false;
    var ensuredAttachmentsDir = false;
    final uploadedBlobsAcrossAttempts = <Uri>{};

    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      final getManifest = await _sendBounded(
        method: 'GET',
        uri: manifestUri,
        headers: {
          ...auth,
          'Accept-Encoding': 'identity',
        },
        timeout: const Duration(seconds: 20),
        maxBytes: maxResponseBytes,
      );

      String? etag;
      var remoteMissing = false;
      RemoteSyncManifest? remoteManifest;
      var workingLocalData = localData;
      var downloadedCount = 0;

      final manifestBodyText = _decodeUtf8Body(getManifest);
      if (getManifest.statusCode == 200 && manifestBodyText.trim().isNotEmpty) {
        ensuredV2Collections = true;
        etag = _extractEtag(getManifest.headers);
        try {
          remoteManifest = RemoteSyncManifest.fromJson(
            jsonDecode(manifestBodyText) as Map<String, dynamic>,
          );
        } on WebDavSyncException {
          rethrow;
        } on VaultDecryptionException {
          rethrow;
        } on FormatException catch (e) {
          AppDiagnostics.record(
            'webdav.manifest',
            'Invalid remote sync manifest JSON',
            error: e,
          );
          throw WebDavSyncException('远端同步清单 manifest.json 解析失败');
        } on TypeError catch (e) {
          AppDiagnostics.record(
            'webdav.manifest',
            'Unexpected remote sync manifest structure',
            error: e,
          );
          throw WebDavSyncException('远端同步清单 manifest.json 解析失败');
        }
        if (remoteManifest.vaultId != vaultId) {
          throw WebDavSyncException('远端同步清单与本地保险库 ID 不匹配');
        }
        _validateManifestDrift(remoteManifest);
      } else if (getManifest.statusCode == 404) {
        if (!ensuredV2Collections) {
          await ensureRemoteFolder(config);
          final v2Ok =
              await _tryEnsureCollection(config, config.v2FolderUri(vaultId));
          final itemsDirOk = v2Ok &&
              await _tryEnsureCollection(
                config,
                config.v2ItemsFolderUri(vaultId),
              );
          if (!v2Ok || !itemsDirOk) {
            return syncVault(
              localData: localData,
              header: header,
              dek: dek,
              config: config,
              maxRetries: maxRetries,
              retryDelay: retryDelay,
            );
          }
          ensuredV2Collections = true;
        }
        remoteMissing = true;
        // Bootstrap v2 from legacy `<vaultId>.vpx` if present on server.
        final legacyGet = await _sendBounded(
          method: 'GET',
          uri: config.vaultFileUri(vaultId),
          headers: auth,
          timeout: const Duration(seconds: 20),
          maxBytes: maxResponseBytes,
        );
        final legacyBody = _decodeUtf8Body(legacyGet);
        if (legacyGet.statusCode == 200 && legacyBody.trim().isNotEmpty) {
          final legacyDecrypted = await VaultCrypto.decryptVaultContainer(
            legacyBody,
            dek: dek,
          );
          if (legacyDecrypted.data.vaultId == vaultId) {
            final bootstrapMerge = mergeVaultData(
              localData: workingLocalData,
              remoteData: legacyDecrypted.data,
            );
            workingLocalData = bootstrapMerge.merged;
            downloadedCount += bootstrapMerge.fromRemoteCount;
          }
        } else if (legacyGet.statusCode != 404) {
          throw WebDavSyncException(
            '探测远端旧版保险库失败: HTTP ${legacyGet.statusCode}',
          );
        }
      } else {
        throw WebDavSyncException(
          '拉取远端同步清单失败: HTTP ${getManifest.statusCode}',
        );
      }

      // Compute hashes for current local items.
      final localMap = {for (final it in workingLocalData.items) it.id: it};
      final localHashes = <String, String>{};
      for (final it in workingLocalData.items) {
        localHashes[it.id] = await HlcMergeEngine.computeItemHash(it);
      }

      // Merge purge tombstones so permanently deleted items never resurrect.
      final purgedState = _mergePurgedMapsWithCutoff(
        localPurgedItems,
        remoteManifest?.purgedItems ?? const {},
        remoteCutoffHlc: remoteManifest?.purgedCutoffHlc,
      );
      final mergedPurged = purgedState.merged;
      final mergedCutoffHlc = purgedState.cutoffHlc;
      final purgedUrisToDelete = <Uri>[];

      // Determine ONLY items that are missing locally or have differing remote hash.
      final remoteItemsMeta = remoteManifest?.items ?? const {};
      final toDownloadIds = <String>[];
      for (final entry in remoteItemsMeta.entries) {
        if (_isPurgedAtOrAfter(mergedPurged, entry.key, entry.value.hlc)) {
          purgedUrisToDelete.add(
            entry.value.blobName != null
                ? config.v2ItemBlobUri(vaultId, entry.value.blobName!)
                : config.v2ItemUri(vaultId, entry.key),
          );
          continue;
        }
        final localItem = localMap[entry.key];
        final localHash = localHashes[entry.key];
        final matchesRemote = localItem != null &&
            (localHash == entry.value.hash ||
                (entry.value.blobName == null &&
                    await HlcMergeEngine.computeLegacyItemHash(localItem) ==
                        entry.value.hash));
        if (!matchesRemote) {
          toDownloadIds.add(entry.key);
        }
      }

      final downloadedItems = await _runWorkerPool<String, VaultItem>(
        items: toDownloadIds,
        concurrency: 6,
        worker: (itemId) async {
          final entry = remoteItemsMeta[itemId]!;
          final uri = entry.blobName != null
              ? config.v2ItemBlobUri(vaultId, entry.blobName!)
              : config.v2ItemUri(vaultId, itemId);
          final resp = await _sendBounded(
            method: 'GET',
            uri: uri,
            headers: auth,
            timeout: const Duration(seconds: 20),
            maxBytes: maxResponseBytes,
          );
          final itemBody = _decodeUtf8Body(resp);
          if (resp.statusCode != 200 || itemBody.trim().isEmpty) {
            throw WebDavSyncException(
              '下载增量条目 $itemId.vpi 失败: HTTP ${resp.statusCode}',
            );
          }
          final item = await _decryptItemEnvelope(
            itemBody,
            vaultId: vaultId,
            expectedItemId: itemId,
            dek: dek,
          );
          await _verifyDownloadedItemMatchesManifest(
            itemId: itemId,
            item: item,
            entry: entry,
            errorMessage: '远端条目 $itemId 哈希校验失败，可能存在并发覆盖或传输损坏',
          );
          _validateItemDrift(item);
          return item;
        },
      );

      final mergedMap = Map<String, VaultItem>.from(localMap);
      mergedMap.removeWhere((id, it) {
        if (_isPurgedAtOrAfter(mergedPurged, id, it.itemHlc)) return true;
        if (remoteManifest != null &&
            !remoteItemsMeta.containsKey(id) &&
            _isMissingItemPurgedByCutoff(
              localItem: it,
              purgedCutoffHlc: mergedCutoffHlc,
              lastSyncedItemIds: lastSyncedItemIds,
            )) {
          downloadedCount++;
          return true;
        }
        return false;
      });
      final downloadedOrMergedIds = <String>{};
      for (final remoteItem in downloadedItems) {
        if (_isPurgedAtOrAfter(mergedPurged, remoteItem.id, remoteItem.itemHlc)) {
          continue;
        }
        downloadedOrMergedIds.add(remoteItem.id);
        final localItem = mergedMap[remoteItem.id];
        if (localItem == null) {
          mergedMap[remoteItem.id] = remoteItem;
          downloadedCount++;
        } else {
          final res = HlcMergeEngine.mergeItem(localItem, remoteItem);
          mergedMap[remoteItem.id] = res.merged;
          if (res.changedFromLocal) {
            downloadedCount++;
          }
        }
      }

      final mergedItems = mergedMap.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

      // Compute final hashes + determine ONLY changed items to upload.
      final nextManifestItems = <String, RemoteManifestItemEntry>{};
      final toUploadItems = <({VaultItem item, String blobName})>[];
      final supersededBlobs = <Uri>[];
      for (final it in mergedItems) {
        final hlc = HlcMergeEngine.effectiveItemHlc(it).toString();
        final stamped = it.itemHlc == hlc ? it : it.copyWith(itemHlc: hlc);
        final String hash;
        if (identical(stamped, it) &&
            !downloadedOrMergedIds.contains(it.id) &&
            localHashes.containsKey(it.id)) {
          hash = localHashes[it.id]!;
        } else {
          hash = await HlcMergeEngine.computeItemHash(stamped);
        }
        final remoteEntry = remoteItemsMeta[stamped.id];
        final hashPrefix = hash.length >= 16 ? hash.substring(0, 16) : hash;
        final desiredBlobName = '${stamped.id}_$hashPrefix.vpi';
        final needsUpload = remoteEntry == null || remoteEntry.hash != hash;
        final effectiveBlobName = needsUpload
            ? desiredBlobName
            : remoteEntry.blobName;
        nextManifestItems[stamped.id] = RemoteManifestItemEntry(
          hlc: hlc,
          hash: hash,
          deleted: stamped.isDeleted,
          blobName: effectiveBlobName,
        );
        if (needsUpload) {
          toUploadItems.add((item: stamped, blobName: desiredBlobName));
          if (remoteEntry != null) {
            final prevUri = remoteEntry.blobName != null
                ? config.v2ItemBlobUri(vaultId, remoteEntry.blobName!)
                : config.v2ItemUri(vaultId, stamped.id);
            if (prevUri != config.v2ItemBlobUri(vaultId, desiredBlobName)) {
              supersededBlobs.add(prevUri);
            }
          }
        }
      }

      if (toUploadItems.isNotEmpty) {
        final putItemHeaders = {
          ...auth,
          'Content-Type': 'application/json; charset=utf-8',
        };
        await _runWorkerPool<({VaultItem item, String blobName}), void>(
          items: toUploadItems,
          concurrency: 6,
          worker: (upload) async {
            final item = upload.item;
            final blobUri = config.v2ItemBlobUri(vaultId, upload.blobName);
            final env = await _encryptItemEnvelope(item, dek: dek);
            final resp = await _sendBounded(
              method: 'PUT',
              uri: blobUri,
              headers: putItemHeaders,
              bodyBytes: utf8.encode(env),
              timeout: const Duration(seconds: 25),
              maxBytes: 1024 * 1024,
              followSafeRedirects: false,
            );
            if (resp.statusCode < 200 || resp.statusCode >= 300) {
              throw WebDavSyncException(
                '上传增量条目 ${upload.blobName} 失败: HTTP ${resp.statusCode}',
              );
            }
            uploadedBlobsAcrossAttempts.add(blobUri);
          },
        );
      }

      // Sync encrypted .vpa attachments incrementally.
      final nextManifestAttachments = <String, RemoteManifestAttachmentEntry>{};
      var downloadedAtt = 0;
      var uploadedAtt = 0;
      if (attachmentStore != null) {
        final remoteAttMeta = remoteManifest?.attachments ?? const {};
        final referencedAtts = <String, ({String itemId, VaultAttachment meta})>{};
        for (final it in mergedItems) {
          for (final att in it.attachments) {
            referencedAtts[att.id] = (itemId: it.id, meta: att);
            if (remoteAttMeta.containsKey(att.id) ||
                await attachmentStore.hasAttachment(vaultId, att.id)) {
              nextManifestAttachments[att.id] = RemoteManifestAttachmentEntry(
                itemId: it.id,
                sizeBytes: att.sizeBytes,
                sha256: att.sha256Hex,
              );
            }
          }
        }

        // Download attachments referenced in merged items that are missing locally.
        final toDownloadAttIds = <String>[];
        for (final attId in referencedAtts.keys) {
          if (remoteAttMeta.containsKey(attId) &&
              !await attachmentStore.hasAttachment(vaultId, attId)) {
            toDownloadAttIds.add(attId);
          }
        }
        if (toDownloadAttIds.isNotEmpty) {
          await _runWorkerPool<String, void>(
            items: toDownloadAttIds,
            concurrency: 2,
            worker: (attId) async {
              final ref = referencedAtts[attId]!;
              final resp = await _sendBounded(
                method: 'GET',
                uri: config.v2AttachmentUri(vaultId, attId),
                headers: auth,
                timeout: const Duration(seconds: 45),
                maxBytes: maxVpaWireBytes,
              );
              if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
                throw WebDavSyncException(
                  '下载加密附件 $attId.vpa 失败: HTTP ${resp.statusCode}',
                );
              }
              final vpaBytes = resp.bodyBytes;
              await AttachmentStore.verifyEncryptedBytes(
                vpaBytes: vpaBytes,
                vaultId: vaultId,
                itemId: ref.itemId,
                attachment: ref.meta,
                dek: dek,
              );
              final target = await attachmentStore.attachmentFile(vaultId, attId);
              final tmpFile = File('${target.path}.tmp');
              try {
                await tmpFile.writeAsBytes(vpaBytes, flush: true);
                if (await target.exists()) await target.delete();
                await tmpFile.rename(target.path);
              } catch (_) {
                if (await tmpFile.exists()) {
                  try {
                    await tmpFile.delete();
                  } on FileSystemException {
                    // Best-effort temp cleanup.
                  }
                }
                rethrow;
              }
              downloadedAtt++;
            },
          );
        }

        // Upload local .vpa files missing from or differing in remote manifest.
        final toUploadAttIds = <String>[];
        for (final entry in referencedAtts.entries) {
          final attId = entry.key;
          final meta = entry.value.meta;
          final rEntry = remoteAttMeta[attId];
          final needsUpload =
              rEntry == null || rEntry.sha256 != meta.sha256Hex;
          if (needsUpload &&
              await attachmentStore.hasAttachment(vaultId, attId)) {
            toUploadAttIds.add(attId);
          }
        }
        if (toUploadAttIds.isNotEmpty) {
          if (!ensuredAttachmentsDir) {
            ensuredAttachmentsDir = await _tryEnsureCollection(
              config,
              config.v2AttachmentsFolderUri(vaultId),
            );
            if (!ensuredAttachmentsDir) {
              throw WebDavSyncException('无法创建远端附件目录 attachments/');
            }
          }
          final putAttHeaders = {
            ...auth,
            'Content-Type': 'application/octet-stream',
          };
          await _runWorkerPool<String, void>(
            items: toUploadAttIds,
            concurrency: 2,
            worker: (attId) async {
              final f = await attachmentStore.attachmentFile(vaultId, attId);
              final fileLen = await f.length();
              final resp = await _sendStreamingFilePut(
                uri: config.v2AttachmentUri(vaultId, attId),
                headers: putAttHeaders,
                file: f,
                fileLength: fileLen,
              );
              if (resp.statusCode < 200 || resp.statusCode >= 300) {
                throw WebDavSyncException(
                  '上传加密附件 $attId.vpa 失败: HTTP ${resp.statusCode}',
                );
              }
              uploadedAtt++;
            },
          );
        }
      } else {
        for (final it in mergedItems) {
          for (final att in it.attachments) {
            nextManifestAttachments[att.id] = RemoteManifestAttachmentEntry(
              itemId: it.id,
              sizeBytes: att.sizeBytes,
              sha256: att.sha256Hex,
            );
          }
        }
      }

      var latestUpdatedAt = workingLocalData.updatedAt;
      if (remoteManifest != null &&
          remoteManifest.updatedAt.isAfter(latestUpdatedAt)) {
        latestUpdatedAt = remoteManifest.updatedAt;
      }
      for (final it in mergedItems) {
        if (it.updatedAt.isAfter(latestUpdatedAt)) {
          latestUpdatedAt = it.updatedAt;
        }
      }

      // Pick the newer header (remote vs local) so a stale unlocked device
      // cannot silently revert a master password rotation performed elsewhere.
      final repairedLocalName = repairMojibakeText(header.vaultName);
      final localHeaderSanitized = repairedLocalName == header.vaultName
          ? header
          : header.copyWith(
              vaultName: repairedLocalName,
              updatedAt: DateTime.now().toUtc(),
            );
      final VaultHeader chosenHeader;
      if (remoteManifest != null &&
          remoteManifest.header.updatedAt
              .isAfter(localHeaderSanitized.updatedAt)) {
        chosenHeader = remoteManifest.header;
      } else {
        chosenHeader = localHeaderSanitized;
      }
      final nextManifest = RemoteSyncManifest(
        vaultId: vaultId,
        header: chosenHeader,
        updatedAt: latestUpdatedAt,
        items: nextManifestItems,
        attachments: nextManifestAttachments,
        purgedItems: mergedPurged,
        purgedCutoffHlc: mergedCutoffHlc,
      );

      final removedRemoteAttIds = remoteManifest == null
          ? const <String>[]
          : remoteManifest.attachments.keys
              .where((id) => !nextManifestAttachments.containsKey(id))
              .toList(growable: false);

      final purgedUnchanged = remoteManifest == null
          ? mergedPurged.isEmpty
          : (remoteManifest.purgedItems.length == mergedPurged.length &&
              mergedPurged.entries
                  .every((e) => remoteManifest!.purgedItems[e.key] == e.value));
      final headerUnchanged = remoteManifest != null &&
          remoteManifest.header.vaultName == chosenHeader.vaultName &&
          remoteManifest.header.formatVersion == chosenHeader.formatVersion &&
          remoteManifest.header.wrappedDek.ciphertextBase64 ==
              chosenHeader.wrappedDek.ciphertextBase64 &&
          remoteManifest.items.length == nextManifestItems.length &&
          remoteManifest.attachments.length == nextManifestAttachments.length &&
          purgedUnchanged;

      final headerChangedLocally =
          chosenHeader.wrappedDek.ciphertextBase64 !=
                  header.wrappedDek.ciphertextBase64 ||
              chosenHeader.vaultName != header.vaultName ||
              chosenHeader.updatedAt != header.updatedAt;

      if (!remoteMissing &&
          toUploadItems.isEmpty &&
          uploadedAtt == 0 &&
          downloadedCount == 0 &&
          downloadedAtt == 0 &&
          purgedUrisToDelete.isEmpty &&
          removedRemoteAttIds.isEmpty &&
          headerUnchanged) {
        final finalItems = nextManifestItems.isEmpty
            ? mergedItems
            : mergedItems
                .map(
                  (it) => it.itemHlc == nextManifestItems[it.id]?.hlc
                      ? it
                      : it.copyWith(itemHlc: nextManifestItems[it.id]!.hlc),
                )
                .toList();
        return WebDavSyncResult(
          mergedData: workingLocalData.copyWith(
            items: finalItems,
            updatedAt: latestUpdatedAt,
          ),
          downloadedItems: 0,
          uploadedItems: 0,
          downloadedAttachments: 0,
          uploadedAttachments: 0,
          syncedAt: DateTime.now().toUtc(),
          optimisticLockUsed: false,
          retryCount: retries,
          incrementalUsed: true,
          updatedHeader: headerChangedLocally ? chosenHeader : null,
          remoteValidator: _buildValidatorFromHeaders(
            getManifest.headers,
            isV2: true,
            configFingerprint: config.syncFingerprint,
          ),
          mergedPurgedItems: mergedPurged,
        );
      }

      final putHeaders = <String, String>{
        ...auth,
        'Content-Type': 'application/json; charset=utf-8',
      };
      var optimisticLockUsed = false;
      if (!remoteMissing && _isStrongEtag(etag)) {
        putHeaders['If-Match'] = etag!;
        optimisticLockUsed = true;
      } else if (remoteMissing && !skipIfNoneMatch) {
        putHeaders['If-None-Match'] = '*';
        optimisticLockUsed = true;
      }

      final manifestBytes = utf8.encode(jsonEncode(nextManifest.toJson()));
      var putResp = await _sendBounded(
        method: 'PUT',
        uri: manifestUri,
        headers: putHeaders,
        bodyBytes: manifestBytes,
        timeout: const Duration(seconds: 25),
        maxBytes: 1024 * 1024,
        followSafeRedirects: false,
      );

      if (remoteMissing &&
          !skipIfNoneMatch &&
          (putResp.statusCode == 400 || putResp.statusCode == 501)) {
        skipIfNoneMatch = true;
        optimisticLockUsed = false;
        putResp = await _sendBounded(
          method: 'PUT',
          uri: manifestUri,
          headers: {
            ...auth,
            'Content-Type': 'application/json; charset=utf-8',
          },
          bodyBytes: manifestBytes,
          timeout: const Duration(seconds: 25),
          maxBytes: 1024 * 1024,
          followSafeRedirects: false,
        );
      }

      if (putResp.statusCode == 412) {
        if (attempt < maxRetries) {
          retries++;
          final delay = retryDelay != null
              ? retryDelay(attempt)
              : Duration(
                  milliseconds: switch (attempt) {
                    0 => 300,
                    1 => 800,
                    _ => 1500,
                  },
                );
          if (delay > Duration.zero) {
            await Future<void>.delayed(delay);
          }
          continue;
        }
        throw WebDavSyncException('远端同步清单持续被其他设备修改 (HTTP 412)，请稍后重试同步');
      }

      if (putResp.statusCode < 200 || putResp.statusCode >= 300) {
        throw WebDavSyncException('上传同步清单失败: HTTP ${putResp.statusCode}');
      }

      final finalItems = nextManifestItems.isEmpty
          ? mergedItems
          : mergedItems
              .map(
                (it) => it.itemHlc == nextManifestItems[it.id]?.hlc
                    ? it
                    : it.copyWith(itemHlc: nextManifestItems[it.id]!.hlc),
              )
              .toList();

      // Best-effort cleanup of superseded / purged remote .vpi blobs,
      // orphan retry blobs, and removed remote .vpa attachments AFTER manifest commit.
      final activeBlobUris = <Uri>{
        for (final entry in nextManifestItems.entries)
          entry.value.blobName != null
              ? config.v2ItemBlobUri(vaultId, entry.value.blobName!)
              : config.v2ItemUri(vaultId, entry.key),
      };
      final orphanRetryBlobs = uploadedBlobsAcrossAttempts
          .where((u) => !activeBlobUris.contains(u));
      final staleUris = <Uri>{
        ...supersededBlobs,
        ...purgedUrisToDelete,
        ...orphanRetryBlobs,
        for (final attId in removedRemoteAttIds)
          config.v2AttachmentUri(vaultId, attId),
      }..removeAll(activeBlobUris);
      for (final oldUri in staleUris) {
        await _deleteRemoteQuietly(config, oldUri, auth);
      }

      return WebDavSyncResult(
        mergedData: workingLocalData.copyWith(
          items: finalItems,
          updatedAt: latestUpdatedAt,
        ),
        downloadedItems: downloadedCount,
        uploadedItems: toUploadItems.length,
        downloadedAttachments: downloadedAtt,
        uploadedAttachments: uploadedAtt,
        syncedAt: DateTime.now().toUtc(),
        optimisticLockUsed: optimisticLockUsed,
        retryCount: retries,
        incrementalUsed: true,
        updatedHeader: headerChangedLocally ? chosenHeader : null,
        remoteValidator: _buildValidatorFromHeaders(
          putResp.headers,
          isV2: true,
          configFingerprint: config.syncFingerprint,
        ),
        mergedPurgedItems: mergedPurged,
      );
    }

    throw WebDavSyncException('增量同步重试超出上限');
  }

  Future<WebDavSyncResult> syncVault({
    required VaultData localData,
    required VaultHeader header,
    required Uint8List dek,
    required WebDavConfig config,
    Map<String, String> localPurgedItems = const {},
    int maxRetries = 3,
    Duration Function(int attempt)? retryDelay,
  }) async {
    config.validate();
    await ensureRemoteFolder(config);
    final fileUri = config.vaultFileUri(localData.vaultId);

    var retries = 0;
    var skipIfNoneMatch = false;

    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      final getResp = await _sendBounded(
        method: 'GET',
        uri: fileUri,
        headers: {
          ...config.authHeaders(),
          'Accept-Encoding': 'identity',
        },
        timeout: const Duration(seconds: 20),
        maxBytes: maxResponseBytes,
      );

      var mergedData = localData;
      var downloaded = 0;
      var uploaded = localData.items.length;
      String? etag;
      var remoteMissing = false;
      VaultHeader chosenHeader = header.copyWith(
        vaultName: repairMojibakeText(header.vaultName),
      );
      var headerChangedLocally = false;

      final getBody = _decodeUtf8Body(getResp);
      if (getResp.statusCode == 200 && getBody.trim().isNotEmpty) {
        etag = _extractEtag(getResp.headers);
        final remoteDecrypted = await VaultCrypto.decryptVaultContainer(
          getBody,
          dek: dek,
        );
        if (remoteDecrypted.data.vaultId != localData.vaultId) {
          throw WebDavSyncException('远程保险库 ID 与本地不匹配');
        }
        final filteredRemoteItems = remoteDecrypted.data.items
            .where((it) => !_isPurgedAtOrAfter(localPurgedItems, it.id, it.itemHlc))
            .toList(growable: false);
        final filteredLocalItems = localData.items
            .where((it) => !_isPurgedAtOrAfter(localPurgedItems, it.id, it.itemHlc))
            .toList(growable: false);
        final merge = mergeVaultData(
          localData: localData.copyWith(items: filteredLocalItems),
          remoteData: remoteDecrypted.data.copyWith(items: filteredRemoteItems),
        );
        mergedData = merge.merged;
        downloaded = merge.fromRemoteCount;
        uploaded = merge.fromLocalCount;
        if (remoteDecrypted.header.updatedAt.isAfter(chosenHeader.updatedAt)) {
          chosenHeader = remoteDecrypted.header;
          headerChangedLocally = true;
        }
      } else if (getResp.statusCode == 404) {
        remoteMissing = true;
      } else if (getResp.statusCode == 200) {
        AppDiagnostics.record(
          'webdav.sync',
          'Remote vault GET returned HTTP 200 with empty body; aborting overwrite',
          level: AppDiagnosticLevel.error,
        );
        throw WebDavSyncException('远端保险库返回 HTTP 200 但响应体为空，已中止同步以防覆盖远端数据');
      } else {
        throw WebDavSyncException('拉取远程保险库失败: HTTP ${getResp.statusCode}');
      }

      final encryptedBytes = utf8.encode(
        await VaultCrypto.encryptVaultContainer(
          data: mergedData,
          header: chosenHeader,
          dek: dek,
        ),
      );

      final putHeaders = <String, String>{
        ...config.authHeaders(),
        'Content-Type': 'application/json; charset=utf-8',
      };
      var optimisticLockUsed = false;
      if (!remoteMissing && _isStrongEtag(etag)) {
        putHeaders['If-Match'] = etag!;
        optimisticLockUsed = true;
      } else if (remoteMissing && !skipIfNoneMatch) {
        putHeaders['If-None-Match'] = '*';
        optimisticLockUsed = true;
      }

      var putResp = await _sendBounded(
        method: 'PUT',
        uri: fileUri,
        headers: putHeaders,
        bodyBytes: encryptedBytes,
        timeout: const Duration(seconds: 25),
        maxBytes: 1024 * 1024,
        followSafeRedirects: false,
      );

      // Some minimal WebDAV servers reject `If-None-Match: *` with 400/501 on PUT creation.
      if (remoteMissing &&
          !skipIfNoneMatch &&
          (putResp.statusCode == 400 || putResp.statusCode == 501)) {
        skipIfNoneMatch = true;
        optimisticLockUsed = false;
        final fallbackHeaders = <String, String>{
          ...config.authHeaders(),
          'Content-Type': 'application/json; charset=utf-8',
        };
        putResp = await _sendBounded(
          method: 'PUT',
          uri: fileUri,
          headers: fallbackHeaders,
          bodyBytes: encryptedBytes,
          timeout: const Duration(seconds: 25),
          maxBytes: 1024 * 1024,
          followSafeRedirects: false,
        );
      }

      if (putResp.statusCode == 412) {
        if (attempt < maxRetries) {
          retries++;
          final delay = retryDelay != null
              ? retryDelay(attempt)
              : Duration(
                  milliseconds: switch (attempt) {
                    0 => 300,
                    1 => 800,
                    _ => 1500,
                  },
                );
          if (delay > Duration.zero) {
            await Future<void>.delayed(delay);
          }
          continue;
        }
        throw WebDavSyncException('远端保险库持续被其他设备修改 (HTTP 412)，请稍后重试同步');
      }

      if (putResp.statusCode < 200 || putResp.statusCode >= 300) {
        throw WebDavSyncException('上传保险库失败: HTTP ${putResp.statusCode}');
      }

      return WebDavSyncResult(
        mergedData: mergedData,
        downloadedItems: downloaded,
        uploadedItems: uploaded,
        syncedAt: DateTime.now().toUtc(),
        optimisticLockUsed: optimisticLockUsed,
        retryCount: retries,
        updatedHeader: headerChangedLocally ? chosenHeader : null,
        remoteValidator: _buildValidatorFromHeaders(
          putResp.headers,
          isV2: false,
          configFingerprint: config.syncFingerprint,
        ),
        mergedPurgedItems: localPurgedItems,
      );
    }

    throw WebDavSyncException('同步重试超出上限');
  }

  static String? _extractEtag(Map<String, String> headers) {
    final v = _findHeaderIgnoreCase(headers, 'etag')?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  static String? _extractLastModified(Map<String, String> headers) {
    final v = _findHeaderIgnoreCase(headers, 'last-modified')?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  static int? _extractContentLength(Map<String, String> headers) {
    final raw = _findHeaderIgnoreCase(headers, 'content-length')?.trim();
    if (raw == null || raw.isEmpty) return null;
    final parsed = int.tryParse(raw);
    return (parsed != null && parsed >= 0) ? parsed : null;
  }

  static RemoteSyncValidator? _buildValidatorFromHeaders(
    Map<String, String> headers, {
    required bool isV2,
    required String configFingerprint,
  }) {
    final etag = _extractEtag(headers);
    final lastModified = _extractLastModified(headers);
    if (etag == null && lastModified == null) return null;
    final contentEncoding =
        _findHeaderIgnoreCase(headers, 'content-encoding')?.trim().toLowerCase();
    final isCompressed = contentEncoding != null &&
        contentEncoding.isNotEmpty &&
        contentEncoding != 'identity';
    return RemoteSyncValidator(
      etag: etag,
      lastModified: lastModified,
      contentLength: isCompressed ? null : _extractContentLength(headers),
      isV2: isV2,
      configFingerprint: configFingerprint,
    );
  }

  static Map<String, String> _conditionalHeaders(
    Map<String, String> baseAuth,
    RemoteSyncValidator validator,
  ) {
    return {
      ...baseAuth,
      if (validator.etag != null && validator.etag!.isNotEmpty)
        'If-None-Match': validator.etag!,
      if (validator.lastModified != null && validator.lastModified!.isNotEmpty)
        'If-Modified-Since': validator.lastModified!,
    };
  }

  /// Field-level HLC merge (with deterministic legacy `updatedAt` fallback) preserving deletion tombstones.
  static ({VaultData merged, int fromRemoteCount, int fromLocalCount})
      mergeVaultData({
    required VaultData localData,
    required VaultData remoteData,
  }) {
    final localMap = {for (final item in localData.items) item.id: item};
    final remoteMap = {for (final item in remoteData.items) item.id: item};
    final allIds = {...localMap.keys, ...remoteMap.keys};

    final mergedItems = <VaultItem>[];
    var fromRemote = 0;
    var fromLocal = 0;

    for (final id in allIds) {
      final l = localMap[id];
      final r = remoteMap[id];
      if (l == null && r != null) {
        mergedItems.add(r);
        fromRemote++;
      } else if (r == null && l != null) {
        mergedItems.add(l);
        fromLocal++;
      } else if (l != null && r != null) {
        final mergedRes = HlcMergeEngine.mergeItem(l, r);
        mergedItems.add(mergedRes.merged);
        if (mergedRes.changedFromLocal) {
          fromRemote++;
        } else if (mergedRes.changedFromRemote) {
          fromLocal++;
        }
      }
    }

    mergedItems.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final latestUpdate = localData.updatedAt.isAfter(remoteData.updatedAt)
        ? localData.updatedAt
        : remoteData.updatedAt;

    return (
      merged: localData.copyWith(
        items: mergedItems,
        updatedAt: latestUpdate,
      ),
      fromRemoteCount: fromRemote,
      fromLocalCount: fromLocal,
    );
  }
}
