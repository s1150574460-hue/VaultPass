import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../crypto/vault_crypto.dart';
import '../diagnostics/app_diagnostics.dart';
import '../models/vault_models.dart';

/// Streaming 64KB-chunked AES-256-GCM encrypted file attachment storage (`<id>.vpa`).
class AttachmentStore {
  AttachmentStore({
    Future<Directory> Function()? rootDirProvider,
  }) : _rootDirProvider = rootDirProvider ?? getApplicationDocumentsDirectory;

  static const int defaultChunkSize = 65536;
  static const int maxAttachmentBytes = 50 * 1024 * 1024;
  static const int maxVpaWireBytes = maxAttachmentBytes + 1024 * 1024;
  static const int _maxHeaderBytes = 65536;
  static const String _magic = 'VPATT001';
  static const _uuid = Uuid();
  static final RegExp _safeIdPattern = RegExp(r'^[a-zA-Z0-9_-]+$');

  final Future<Directory> Function() _rootDirProvider;

  static void _validateSafeId(String id, String label) {
    if (!_safeIdPattern.hasMatch(id)) {
      throw ArgumentError('Invalid $label: $id');
    }
  }

  Future<Directory> _vaultAttachmentsDir(
    String vaultId, {
    bool create = true,
  }) async {
    _validateSafeId(vaultId, 'vaultId');
    final base = await _rootDirProvider();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}vaults'
      '${Platform.pathSeparator}attachments'
      '${Platform.pathSeparator}$vaultId',
    );
    if (create && !await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> attachmentFile(String vaultId, String attachmentId) async {
    _validateSafeId(attachmentId, 'attachmentId');
    final dir = await _vaultAttachmentsDir(vaultId);
    return File('${dir.path}${Platform.pathSeparator}$attachmentId.vpa');
  }

  Future<bool> hasAttachment(String vaultId, String attachmentId) async {
    final file = await attachmentFile(vaultId, attachmentId);
    return file.exists();
  }

  Future<void> deleteAttachment(String vaultId, String attachmentId) async {
    final dir = await _vaultAttachmentsDir(vaultId, create: false);
    if (!await dir.exists()) return;
    _validateSafeId(attachmentId, 'attachmentId');
    for (final path in [
      '${dir.path}${Platform.pathSeparator}$attachmentId.vpa',
      '${dir.path}${Platform.pathSeparator}$attachmentId.vpa.tmp',
    ]) {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    }
  }

  Future<void> deleteVaultAttachments(String vaultId) async {
    final dir = await _vaultAttachmentsDir(vaultId, create: false);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  static String inferMimeType(String fileName) {
    final dot = fileName.lastIndexOf('.');
    final ext =
        (dot >= 0 && dot + 1 < fileName.length) ? fileName.substring(dot + 1).toLowerCase() : '';
    return switch (ext) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'pdf' => 'application/pdf',
      'txt' || 'log' || 'md' => 'text/plain',
      'json' => 'application/json',
      'pem' || 'key' || 'pub' || 'crt' || 'cer' => 'application/x-pem-file',
      _ => 'application/octet-stream',
    };
  }

  static String _toHex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Uint8List _uint32BE(int value) {
    final data = ByteData(4)..setUint32(0, value, Endian.big);
    return data.buffer.asUint8List();
  }

  static int _readUint32BE(Uint8List bytes, [int offset = 0]) {
    final data = ByteData.sublistView(bytes, offset, offset + 4);
    return data.getUint32(0, Endian.big);
  }

  static Uint8List _chunkAad({
    required String vaultId,
    required String itemId,
    required String attachmentId,
    required int chunkIndex,
    required int chunkCount,
    required String headerSha256Hex,
  }) {
    final isLast = chunkIndex == chunkCount - 1 ? 1 : 0;
    return Uint8List.fromList(
      utf8.encode(
        'vpa:1|$vaultId|$itemId|$attachmentId|$chunkIndex|$chunkCount|$isLast|$headerSha256Hex',
      ),
    );
  }

  /// Encrypts [sourceFile] in 64KB AES-256-GCM chunks and returns attachment metadata.
  Future<VaultAttachment> encryptFile({
    required String vaultId,
    required String itemId,
    required File sourceFile,
    required Uint8List dek,
    String? overrideFileName,
    String? overrideMimeType,
    int chunkSize = defaultChunkSize,
  }) async {
    if (dek.length != 32) {
      throw VaultDecryptionException('无效的数据加密密钥');
    }
    _validateSafeId(vaultId, 'vaultId');
    _validateSafeId(itemId, 'itemId');
    if (chunkSize < 1024 || chunkSize > 1024 * 1024) {
      throw ArgumentError('Unsupported chunkSize: $chunkSize');
    }
    if (!await sourceFile.exists()) {
      throw FileSystemException('附件源文件不存在', sourceFile.path);
    }

    final fileLen = await sourceFile.length();
    if (fileLen > maxAttachmentBytes) {
      throw StateError('附件大小超过 50 MB 上限');
    }

    final fileName = (overrideFileName != null && overrideFileName.trim().isNotEmpty)
        ? overrideFileName.trim()
        : sourceFile.uri.pathSegments.lastWhere(
            (s) => s.isNotEmpty,
            orElse: () => 'attachment.bin',
          );
    final mimeType = overrideMimeType ?? inferMimeType(fileName);

    // Pass 1: streaming SHA-256 over the source file without loading all bytes into RAM.
    final hashSink = Sha256().newHashSink();
    await for (final chunk in sourceFile.openRead()) {
      hashSink.add(chunk);
    }
    hashSink.close();
    final sha256Hex = _toHex((await hashSink.hash()).bytes);

    final attachmentId = _uuid.v4();
    final chunkCount = fileLen == 0 ? 1 : ((fileLen + chunkSize - 1) ~/ chunkSize);
    final now = DateTime.now().toUtc();

    final targetFile = await attachmentFile(vaultId, attachmentId);
    final tmpFile = File('${targetFile.path}.tmp');

    final headerMap = {
      'v': 1,
      'vaultId': vaultId,
      'itemId': itemId,
      'attachmentId': attachmentId,
      'fileName': fileName,
      'mimeType': mimeType,
      'sizeBytes': fileLen,
      'chunkSize': chunkSize,
      'chunkCount': chunkCount,
      'sha256': sha256Hex,
    };
    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(headerMap)));
    final headerSha256Hex = _toHex((await Sha256().hash(headerBytes)).bytes);

    final rafRead = await sourceFile.open(mode: FileMode.read);
    final rafWrite = await tmpFile.open(mode: FileMode.write);
    try {
      await rafWrite.writeFrom(utf8.encode(_magic));
      await rafWrite.writeFrom(_uint32BE(headerBytes.length));
      await rafWrite.writeFrom(headerBytes);

      final verifySink = Sha256().newHashSink();
      var totalRead = 0;

      for (var chunkIndex = 0; chunkIndex < chunkCount; chunkIndex++) {
        final Uint8List plainChunk;
        if (fileLen == 0) {
          plainChunk = Uint8List(0);
        } else {
          final remaining = fileLen - totalRead;
          final toRead = remaining < chunkSize ? remaining : chunkSize;
          plainChunk = await rafRead.read(toRead);
          if (plainChunk.length != toRead) {
            throw FileSystemException('读取附件源数据时文件发生意外截断', sourceFile.path);
          }
          totalRead += plainChunk.length;
          verifySink.add(plainChunk);
        }

        try {
          final aad = _chunkAad(
            vaultId: vaultId,
            itemId: itemId,
            attachmentId: attachmentId,
            chunkIndex: chunkIndex,
            chunkCount: chunkCount,
            headerSha256Hex: headerSha256Hex,
          );
          final enc = await VaultCrypto.encryptRawAesGcm(
            plainChunk,
            dek,
            aad: aad,
          );
          await rafWrite.writeFrom(_uint32BE(plainChunk.length));
          await rafWrite.writeFrom(enc.nonce);
          if (enc.ciphertext.isNotEmpty) {
            await rafWrite.writeFrom(enc.ciphertext);
          }
          await rafWrite.writeFrom(enc.tag);
        } finally {
          VaultCrypto.zeroize(plainChunk);
        }
      }

      verifySink.close();
      final verifyHex = _toHex((await verifySink.hash()).bytes);
      if (totalRead != fileLen || verifyHex != sha256Hex) {
        throw StateError('源文件在加密过程中发生变化，已中止保存');
      }

      await rafWrite.flush();
    } catch (_) {
      await rafWrite.close();
      await rafRead.close();
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } on FileSystemException catch (e) {
          AppDiagnostics.record(
            'storage.attachment',
            'Failed to delete encrypted temp file',
            error: e,
          );
        }
      }
      rethrow;
    }

    await rafRead.close();
    await rafWrite.close();
    if (await targetFile.exists()) {
      await targetFile.delete();
    }
    await tmpFile.rename(targetFile.path);

    return VaultAttachment(
      id: attachmentId,
      fileName: fileName,
      mimeType: mimeType,
      sizeBytes: fileLen,
      sha256Hex: sha256Hex,
      chunkSize: chunkSize,
      chunkCount: chunkCount,
      createdAt: now,
    );
  }

  /// Encrypts raw bytes into a `.vpa` attachment file without requiring a plaintext temp file.
  Future<VaultAttachment> encryptBytes({
    required String vaultId,
    required String itemId,
    required Uint8List bytes,
    required String fileName,
    required Uint8List dek,
    String? mimeType,
    int chunkSize = defaultChunkSize,
  }) async {
    if (dek.length != 32) {
      throw VaultDecryptionException('无效的数据加密密钥');
    }
    _validateSafeId(vaultId, 'vaultId');
    _validateSafeId(itemId, 'itemId');
    if (chunkSize < 1024 || chunkSize > 1024 * 1024) {
      throw ArgumentError('Unsupported chunkSize: $chunkSize');
    }
    if (bytes.length > maxAttachmentBytes) {
      throw StateError('附件大小超过 50 MB 上限');
    }

    final cleanName = fileName.trim().isEmpty ? 'attachment.bin' : fileName.trim();
    final resolvedMime = mimeType ?? inferMimeType(cleanName);
    final sha256Hex = _toHex((await Sha256().hash(bytes)).bytes);
    final attachmentId = _uuid.v4();
    final chunkCount =
        bytes.isEmpty ? 1 : ((bytes.length + chunkSize - 1) ~/ chunkSize);
    final now = DateTime.now().toUtc();

    final targetFile = await attachmentFile(vaultId, attachmentId);
    final tmpFile = File('${targetFile.path}.tmp');
    final headerMap = {
      'v': 1,
      'vaultId': vaultId,
      'itemId': itemId,
      'attachmentId': attachmentId,
      'fileName': cleanName,
      'mimeType': resolvedMime,
      'sizeBytes': bytes.length,
      'chunkSize': chunkSize,
      'chunkCount': chunkCount,
      'sha256': sha256Hex,
    };
    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(headerMap)));
    final headerSha256Hex = _toHex((await Sha256().hash(headerBytes)).bytes);

    final rafWrite = await tmpFile.open(mode: FileMode.write);
    try {
      await rafWrite.writeFrom(utf8.encode(_magic));
      await rafWrite.writeFrom(_uint32BE(headerBytes.length));
      await rafWrite.writeFrom(headerBytes);

      for (var chunkIndex = 0; chunkIndex < chunkCount; chunkIndex++) {
        final start = chunkIndex * chunkSize;
        final end = bytes.isEmpty
            ? 0
            : (start + chunkSize > bytes.length ? bytes.length : start + chunkSize);
        final plainChunk = Uint8List.fromList(bytes.sublist(start, end));
        try {
          final aad = _chunkAad(
            vaultId: vaultId,
            itemId: itemId,
            attachmentId: attachmentId,
            chunkIndex: chunkIndex,
            chunkCount: chunkCount,
            headerSha256Hex: headerSha256Hex,
          );
          final enc = await VaultCrypto.encryptRawAesGcm(
            plainChunk,
            dek,
            aad: aad,
          );
          await rafWrite.writeFrom(_uint32BE(plainChunk.length));
          await rafWrite.writeFrom(enc.nonce);
          if (enc.ciphertext.isNotEmpty) {
            await rafWrite.writeFrom(enc.ciphertext);
          }
          await rafWrite.writeFrom(enc.tag);
        } finally {
          VaultCrypto.zeroize(plainChunk);
        }
      }
      await rafWrite.flush();
    } catch (_) {
      await rafWrite.close();
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } on FileSystemException catch (e) {
          AppDiagnostics.record(
            'storage.attachment',
            'Failed to delete encrypted temp file',
            error: e,
          );
        }
      }
      rethrow;
    }

    await rafWrite.close();
    if (await targetFile.exists()) {
      await targetFile.delete();
    }
    await tmpFile.rename(targetFile.path);

    return VaultAttachment(
      id: attachmentId,
      fileName: cleanName,
      mimeType: resolvedMime,
      sizeBytes: bytes.length,
      sha256Hex: sha256Hex,
      chunkSize: chunkSize,
      chunkCount: chunkCount,
      createdAt: now,
    );
  }

  /// Zero-disk-plaintext streaming re-encryption of an attachment across vaults/items.
  Future<VaultAttachment> reEncryptAttachment({
    required String sourceVaultId,
    required String sourceItemId,
    required VaultAttachment sourceAttachment,
    required Uint8List sourceDek,
    required String targetVaultId,
    required String targetItemId,
    required Uint8List targetDek,
  }) async {
    if (sourceDek.length != 32 || targetDek.length != 32) {
      throw VaultDecryptionException('无效的数据加密密钥');
    }
    _validateSafeId(sourceVaultId, 'sourceVaultId');
    _validateSafeId(sourceItemId, 'sourceItemId');
    _validateSafeId(targetVaultId, 'targetVaultId');
    _validateSafeId(targetItemId, 'targetItemId');

    final newAttachmentId = _uuid.v4();
    final now = DateTime.now().toUtc();
    final targetFile = await attachmentFile(targetVaultId, newAttachmentId);
    final tmpFile = File('${targetFile.path}.tmp');

    final headerMap = {
      'v': 1,
      'vaultId': targetVaultId,
      'itemId': targetItemId,
      'attachmentId': newAttachmentId,
      'fileName': sourceAttachment.fileName,
      'mimeType': sourceAttachment.mimeType,
      'sizeBytes': sourceAttachment.sizeBytes,
      'chunkSize': sourceAttachment.chunkSize,
      'chunkCount': sourceAttachment.chunkCount,
      'sha256': sourceAttachment.sha256Hex,
    };
    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(headerMap)));
    final headerSha256Hex = _toHex((await Sha256().hash(headerBytes)).bytes);

    final rafWrite = await tmpFile.open(mode: FileMode.write);
    var closed = false;
    var chunkIndex = 0;
    try {
      await rafWrite.writeFrom(utf8.encode(_magic));
      await rafWrite.writeFrom(_uint32BE(headerBytes.length));
      await rafWrite.writeFrom(headerBytes);

      await _decryptStreaming(
        vaultId: sourceVaultId,
        itemId: sourceItemId,
        attachment: sourceAttachment,
        dek: sourceDek,
        onPlainChunk: (plainChunk) async {
          final aad = _chunkAad(
            vaultId: targetVaultId,
            itemId: targetItemId,
            attachmentId: newAttachmentId,
            chunkIndex: chunkIndex,
            chunkCount: sourceAttachment.chunkCount,
            headerSha256Hex: headerSha256Hex,
          );
          final enc = await VaultCrypto.encryptRawAesGcm(
            plainChunk,
            targetDek,
            aad: aad,
          );
          await rafWrite.writeFrom(_uint32BE(plainChunk.length));
          await rafWrite.writeFrom(enc.nonce);
          if (enc.ciphertext.isNotEmpty) {
            await rafWrite.writeFrom(enc.ciphertext);
          }
          await rafWrite.writeFrom(enc.tag);
          chunkIndex++;
        },
      );

      if (chunkIndex != sourceAttachment.chunkCount) {
        throw VaultDecryptionException('附件重加密分块数量不匹配');
      }

      await rafWrite.flush();
      await rafWrite.close();
      closed = true;

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetFile.path);

      return VaultAttachment(
        id: newAttachmentId,
        fileName: sourceAttachment.fileName,
        mimeType: sourceAttachment.mimeType,
        sizeBytes: sourceAttachment.sizeBytes,
        sha256Hex: sourceAttachment.sha256Hex,
        chunkSize: sourceAttachment.chunkSize,
        chunkCount: sourceAttachment.chunkCount,
        createdAt: now,
      );
    } catch (_) {
      if (!closed) {
        await rafWrite.close();
      }
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } on FileSystemException catch (e) {
          AppDiagnostics.record(
            'storage.attachment',
            'Failed to delete encrypted temp file',
            error: e,
          );
        }
      }
      rethrow;
    }
  }

  /// Streaming decrypts a `.vpa` attachment to [destinationFile] while verifying all GCM tags & SHA-256.
  Future<void> decryptToFile({
    required String vaultId,
    required String itemId,
    required VaultAttachment attachment,
    required Uint8List dek,
    required File destinationFile,
  }) async {
    final tmpOut = File('${destinationFile.path}.tmp');
    final rafOut = await tmpOut.open(mode: FileMode.write);
    try {
      await _decryptStreaming(
        vaultId: vaultId,
        itemId: itemId,
        attachment: attachment,
        dek: dek,
        onPlainChunk: (chunk) async {
          if (chunk.isNotEmpty) {
            await rafOut.writeFrom(chunk);
          }
        },
      );
      await rafOut.flush();
    } catch (_) {
      await rafOut.close();
      if (await tmpOut.exists()) {
        try {
          await tmpOut.delete();
        } on FileSystemException catch (e) {
          AppDiagnostics.record(
            'storage.attachment',
            'Failed to delete plaintext temp file after decrypt error',
            error: e,
            level: AppDiagnosticLevel.error,
          );
        }
      }
      rethrow;
    }
    await rafOut.close();
    if (await destinationFile.exists()) {
      await destinationFile.delete();
    }
    await tmpOut.rename(destinationFile.path);
  }

  /// Decrypts a `.vpa` attachment into memory (for in-app image/key preview without temp files).
  Future<Uint8List> decryptToBytes({
    required String vaultId,
    required String itemId,
    required VaultAttachment attachment,
    required Uint8List dek,
  }) async {
    final builder = BytesBuilder(copy: false);
    await _decryptStreaming(
      vaultId: vaultId,
      itemId: itemId,
      attachment: attachment,
      dek: dek,
      onPlainChunk: (chunk) async {
        if (chunk.isNotEmpty) {
          builder.add(Uint8List.fromList(chunk));
        }
      },
    );
    return builder.takeBytes();
  }

  /// Verifies an in-memory `.vpa` byte buffer (header, per-chunk AES-256-GCM AAD,
  /// trailing-byte absence, and full plaintext SHA-256) before persisting to disk.
  static Future<void> verifyEncryptedBytes({
    required Uint8List vpaBytes,
    required String vaultId,
    required String itemId,
    required VaultAttachment attachment,
    required Uint8List dek,
  }) async {
    _validateSafeId(vaultId, 'vaultId');
    _validateSafeId(itemId, 'itemId');
    _validateSafeId(attachment.id, 'attachmentId');
    if (vpaBytes.length > maxVpaWireBytes) {
      throw VaultDecryptionException('加密附件体积超出安全上限');
    }
    await _decryptVpaSource(
      source: _MemoryVpaByteSource(vpaBytes),
      vaultId: vaultId,
      itemId: itemId,
      attachment: attachment,
      dek: dek,
      onPlainChunk: (_) async {},
    );
  }

  /// Decrypts and verifies an in-memory `.vpa` byte buffer without staging on disk.
  static Future<Uint8List> decryptFromVpaBytes({
    required Uint8List vpaBytes,
    required String vaultId,
    required String itemId,
    required VaultAttachment attachment,
    required Uint8List dek,
  }) async {
    _validateSafeId(vaultId, 'vaultId');
    _validateSafeId(itemId, 'itemId');
    _validateSafeId(attachment.id, 'attachmentId');
    if (vpaBytes.length > maxVpaWireBytes) {
      throw VaultDecryptionException('加密附件体积超出安全上限');
    }
    final builder = BytesBuilder(copy: false);
    try {
      await _decryptVpaSource(
        source: _MemoryVpaByteSource(vpaBytes),
        vaultId: vaultId,
        itemId: itemId,
        attachment: attachment,
        dek: dek,
        onPlainChunk: (chunk) async {
          if (chunk.isNotEmpty) {
            builder.add(Uint8List.fromList(chunk));
          }
        },
      );
      return builder.takeBytes();
    } catch (_) {
      final partial = builder.takeBytes();
      VaultCrypto.zeroize(partial);
      rethrow;
    }
  }

  Future<void> _decryptStreaming({
    required String vaultId,
    required String itemId,
    required VaultAttachment attachment,
    required Uint8List dek,
    required Future<void> Function(Uint8List chunk) onPlainChunk,
  }) async {
    final vpaFile = await attachmentFile(vaultId, attachment.id);
    if (!await vpaFile.exists()) {
      throw VaultDecryptionException('本地未找到加密附件文件（请先同步或确认未丢失）');
    }

    final raf = await vpaFile.open(mode: FileMode.read);
    try {
      await _decryptVpaSource(
        source: _RafVpaByteSource(raf),
        vaultId: vaultId,
        itemId: itemId,
        attachment: attachment,
        dek: dek,
        onPlainChunk: onPlainChunk,
      );
    } finally {
      await raf.close();
    }
  }

  static Future<void> _decryptVpaSource({
    required _VpaByteSource source,
    required String vaultId,
    required String itemId,
    required VaultAttachment attachment,
    required Uint8List dek,
    required Future<void> Function(Uint8List chunk) onPlainChunk,
  }) async {
    if (dek.length != 32) {
      throw VaultDecryptionException('无效的数据加密密钥');
    }

    final totalFileLen = await source.length;
    if (totalFileLen > maxVpaWireBytes) {
      throw VaultDecryptionException('加密附件体积超出安全上限');
    }
    final magicBytes = await source.read(8);
    if (magicBytes.length != 8 ||
        utf8.decode(magicBytes, allowMalformed: true) != _magic) {
      throw VaultDecryptionException('加密附件格式标识无效');
    }

    final headerLenRaw = await source.read(4);
    if (headerLenRaw.length != 4) {
      throw VaultDecryptionException('加密附件头部已损坏');
    }
    final headerLen = _readUint32BE(headerLenRaw);
    if (headerLen <= 0 || headerLen > _maxHeaderBytes) {
      throw VaultDecryptionException('加密附件头部长度异常');
    }

    final headerBytes = await source.read(headerLen);
    if (headerBytes.length != headerLen) {
      throw VaultDecryptionException('加密附件头部读取不完整');
    }
    final Map<String, dynamic> header;
    try {
      header = jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw VaultDecryptionException('加密附件头部 JSON 解析失败');
    }

    if (header['v'] != 1 ||
        header['vaultId'] != vaultId ||
        header['itemId'] != itemId ||
        header['attachmentId'] != attachment.id) {
      throw VaultDecryptionException('附件归属元数据不匹配（可能被篡改或替换）');
    }

    final expectedSize = header['sizeBytes'] as int? ?? -1;
    final chunkSize = header['chunkSize'] as int? ?? -1;
    final chunkCount = header['chunkCount'] as int? ?? -1;
    final headerSha = header['sha256'] as String? ?? '';

    if (expectedSize != attachment.sizeBytes ||
        expectedSize < 0 ||
        expectedSize > maxAttachmentBytes ||
        chunkSize < 1024 ||
        chunkSize > 1024 * 1024 ||
        chunkCount <= 0 ||
        headerSha != attachment.sha256Hex) {
      throw VaultDecryptionException('附件元信息与索引记录不一致');
    }

    final headerSha256Hex = _toHex((await Sha256().hash(headerBytes)).bytes);
    final hashSink = Sha256().newHashSink();
    var totalPlainBytes = 0;

    for (var chunkIndex = 0; chunkIndex < chunkCount; chunkIndex++) {
      final lenRaw = await source.read(4);
      if (lenRaw.length != 4) {
        throw VaultDecryptionException('加密附件分块长度缺失（文件被截断）');
      }
      final plainLen = _readUint32BE(lenRaw);
      if (plainLen < 0 || plainLen > chunkSize) {
        throw VaultDecryptionException('加密附件分块尺寸非法');
      }

      final nonce = await source.read(12);
      final ciphertext =
          plainLen == 0 ? Uint8List(0) : await source.read(plainLen);
      final tag = await source.read(16);

      if (nonce.length != 12 ||
          ciphertext.length != plainLen ||
          tag.length != 16) {
        throw VaultDecryptionException('加密附件分块数据不完整（文件被截断）');
      }

      final aad = _chunkAad(
        vaultId: vaultId,
        itemId: itemId,
        attachmentId: attachment.id,
        chunkIndex: chunkIndex,
        chunkCount: chunkCount,
        headerSha256Hex: headerSha256Hex,
      );

      final plainChunk = await VaultCrypto.decryptRawAesGcm(
        nonce: nonce,
        ciphertext: ciphertext,
        tag: tag,
        key: dek,
        aad: aad,
      );
      try {
        if (plainChunk.length != plainLen) {
          throw VaultDecryptionException('分块明文长度不匹配');
        }
        totalPlainBytes += plainChunk.length;
        if (totalPlainBytes > expectedSize) {
          throw VaultDecryptionException('解密总大小超出声明长度');
        }
        if (plainChunk.isNotEmpty) {
          hashSink.add(plainChunk);
        }
        await onPlainChunk(plainChunk);
      } finally {
        VaultCrypto.zeroize(plainChunk);
      }
    }

    final pos = await source.position;
    if (pos != totalFileLen) {
      throw VaultDecryptionException('加密附件存在未认证的尾部多余字节');
    }
    if (totalPlainBytes != expectedSize) {
      throw VaultDecryptionException('附件解密总字节数不匹配');
    }

    hashSink.close();
    final actualShaHex = _toHex((await hashSink.hash()).bytes);
    if (actualShaHex != attachment.sha256Hex) {
      throw VaultDecryptionException('附件完整文件 SHA-256 校验失败');
    }
  }
}

abstract class _VpaByteSource {
  Future<int> get length;
  Future<int> get position;
  Future<Uint8List> read(int count);
}

class _RafVpaByteSource implements _VpaByteSource {
  _RafVpaByteSource(this._raf);
  final RandomAccessFile _raf;

  @override
  Future<int> get length => _raf.length();

  @override
  Future<int> get position => _raf.position();

  @override
  Future<Uint8List> read(int count) => _raf.read(count);
}

class _MemoryVpaByteSource implements _VpaByteSource {
  _MemoryVpaByteSource(this._bytes);
  final Uint8List _bytes;
  int _offset = 0;

  @override
  Future<int> get length async => _bytes.length;

  @override
  Future<int> get position async => _offset;

  @override
  Future<Uint8List> read(int count) async {
    if (count <= 0 || _offset >= _bytes.length) {
      return Uint8List(0);
    }
    final end = (_offset + count > _bytes.length) ? _bytes.length : _offset + count;
    final slice = Uint8List.sublistView(_bytes, _offset, end);
    _offset = end;
    return slice;
  }
}
