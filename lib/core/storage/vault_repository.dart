import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../crypto/vault_crypto.dart';
import '../diagnostics/app_diagnostics.dart';
import '../ipc/browser_ipc_protocol.dart';
import '../models/vault_models.dart';
import '../platform/platform_bridge.dart';
import '../sync/webdav_sync_service.dart';
import 'attachment_store.dart';
import 'sqlcipher_vault_store.dart';

class VaultIndexCorruptedException extends VaultDecryptionException {
  VaultIndexCorruptedException(super.message);
}

/// Hardware-sealed DEK wrapper metadata stored in OS secure storage (`vault_dek_hw_$vaultId`).
class HardwareKeyEnvelope {
  const HardwareKeyEnvelope({
    this.version = 1,
    required this.platform,
    required this.backing,
    required this.wrappedBase64,
    this.ivBase64 = '',
  });

  final int version;
  final String platform; // 'android' or 'windows'
  final String backing; // 'strongbox', 'tee', 'tpm_cng', 'software_cng'
  final String wrappedBase64;
  final String ivBase64;

  Map<String, dynamic> toJson() => {
        'version': version,
        'platform': platform,
        'backing': backing,
        'wrappedBase64': wrappedBase64,
        'ivBase64': ivBase64,
      };

  static HardwareKeyEnvelope? fromJsonString(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final platform = map['platform'] as String? ?? '';
      final backing = map['backing'] as String? ?? '';
      final wrapped = map['wrappedBase64'] as String? ?? '';
      if (platform.isEmpty || backing.isEmpty || wrapped.isEmpty) {
        AppDiagnostics.record(
          'keystore.hw_envelope',
          'Missing required fields in HardwareKeyEnvelope',
        );
        return null;
      }
      return HardwareKeyEnvelope(
        version: map['version'] as int? ?? 1,
        platform: platform,
        backing: backing,
        wrappedBase64: wrapped,
        ivBase64: map['ivBase64'] as String? ?? '',
      );
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'keystore.hw_envelope',
        'Invalid JSON in HardwareKeyEnvelope',
        error: e,
      );
      return null;
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'keystore.hw_envelope',
        'Invalid field types in HardwareKeyEnvelope',
        error: e,
      );
      return null;
    }
  }
}

/// PIN-protected DEK wrapper stored in OS secure storage (`vault_dek_pin_$vaultId`).
class PinKeyEnvelope {
  const PinKeyEnvelope({
    required this.kdfParams,
    required this.wrappedDek,
    this.failedAttempts = 0,
  });

  final KdfParams kdfParams;
  final EncryptedBlob wrappedDek;
  final int failedAttempts;

  PinKeyEnvelope copyWith({int? failedAttempts}) => PinKeyEnvelope(
        kdfParams: kdfParams,
        wrappedDek: wrappedDek,
        failedAttempts: failedAttempts ?? this.failedAttempts,
      );

  Map<String, dynamic> toJson() => {
        'kdfParams': kdfParams.toJson(),
        'wrappedDek': wrappedDek.toJson(),
        'failedAttempts': failedAttempts,
      };

  factory PinKeyEnvelope.fromJson(Map<String, dynamic> json) {
    final failedAttempts = json['failedAttempts'];
    if (failedAttempts is! int || failedAttempts < 0) {
      throw const FormatException('Invalid failedAttempts in PinKeyEnvelope');
    }
    return PinKeyEnvelope(
      kdfParams: KdfParams.fromJson(json['kdfParams'] as Map<String, dynamic>),
      wrappedDek:
          EncryptedBlob.fromJson(json['wrappedDek'] as Map<String, dynamic>),
      failedAttempts: failedAttempts,
    );
  }

  static PinKeyEnvelope? fromJsonString(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['kdfParams'] is! Map<String, dynamic> ||
          map['wrappedDek'] is! Map<String, dynamic>) {
        AppDiagnostics.record(
          'keystore.pin_envelope',
          'Missing kdfParams or wrappedDek in PinKeyEnvelope',
        );
        return null;
      }
      final env = PinKeyEnvelope.fromJson(map);
      if (env.wrappedDek.ciphertextBase64.isEmpty) {
        AppDiagnostics.record(
          'keystore.pin_envelope',
          'Empty wrappedDek ciphertext in PinKeyEnvelope',
        );
        return null;
      }
      return env;
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'keystore.pin_envelope',
        'Invalid PinKeyEnvelope format',
        error: e,
      );
      return null;
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'keystore.pin_envelope',
        'Invalid field types in PinKeyEnvelope',
        error: e,
      );
      return null;
    } on VaultDecryptionException catch (e) {
      AppDiagnostics.record(
        'keystore.pin_envelope',
        'Invalid cryptographic metadata in PinKeyEnvelope',
        error: e,
      );
      return null;
    }
  }
}

/// Securely stores biometric-unlocked DEKs and WebDAV credentials using OS Keystore/Keychain.
class BiometricKeyStore {
  BiometricKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
              mOptions: MacOsOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
                useDataProtectionKeyChain: false,
              ),
            );

  final FlutterSecureStorage _storage;

  String _dekKey(String vaultId) => 'vault_dek_$vaultId';
  String _hwDekKey(String vaultId) => 'vault_dek_hw_$vaultId';
  String _pinDekKey(String vaultId) => 'vault_dek_pin_$vaultId';
  String _webDavKey(String vaultId) => 'vault_webdav_$vaultId';
  static const String _pairedBrowsersKey = 'vaultpass_paired_browsers_v1';

  Future<List<PairedBrowserClient>> listPairedBrowsers() async {
    final raw = await _storage.read(key: _pairedBrowsersKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PairedBrowserClient.fromJson(e as Map<String, dynamic>))
          .where((c) => c.clientId.isNotEmpty && c.pairingSecretBase64.isNotEmpty)
          .toList();
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'keystore.paired_browsers',
        'Corrupted paired browser list JSON',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw const FormatException('已配对浏览器列表已损坏');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'keystore.paired_browsers',
        'Invalid structure in paired browser list',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw const FormatException('已配对浏览器列表已损坏');
    }
  }

  Future<void> savePairedBrowsers(List<PairedBrowserClient> clients) async {
    if (clients.isEmpty) {
      await _storage.delete(key: _pairedBrowsersKey);
      return;
    }
    await _storage.write(
      key: _pairedBrowsersKey,
      value: jsonEncode(clients.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> saveDek(String vaultId, Uint8List dek) async {
    await _storage.write(
      key: _dekKey(vaultId),
      value: base64Encode(dek),
    );
  }

  Future<Uint8List?> readDek(String vaultId) async {
    final encoded = await _storage.read(key: _dekKey(vaultId));
    if (encoded == null || encoded.isEmpty) return null;
    return Uint8List.fromList(base64Decode(encoded));
  }

  Future<bool> hasLegacyDek(String vaultId) async {
    final encoded = await _storage.read(key: _dekKey(vaultId));
    return encoded != null && encoded.isNotEmpty;
  }

  Future<void> saveHardwareEnvelope(
    String vaultId,
    HardwareKeyEnvelope envelope,
  ) async {
    await _storage.write(
      key: _hwDekKey(vaultId),
      value: jsonEncode(envelope.toJson()),
    );
  }

  Future<HardwareKeyEnvelope?> readHardwareEnvelope(String vaultId) async {
    final raw = await _storage.read(key: _hwDekKey(vaultId));
    if (raw == null || raw.isEmpty) return null;
    return HardwareKeyEnvelope.fromJsonString(raw);
  }

  Future<void> deleteHardwareEnvelope(String vaultId) async {
    await _storage.delete(key: _hwDekKey(vaultId));
  }

  Future<void> deleteLegacyDek(String vaultId) async {
    await _storage.delete(key: _dekKey(vaultId));
  }

  Future<void> deleteDek(String vaultId) async {
    await _storage.delete(key: _dekKey(vaultId));
    await _storage.delete(key: _hwDekKey(vaultId));
  }

  Future<void> savePinEnvelope(
    String vaultId,
    PinKeyEnvelope envelope,
  ) async {
    await _storage.write(
      key: _pinDekKey(vaultId),
      value: jsonEncode(envelope.toJson()),
    );
  }

  Future<PinKeyEnvelope?> readPinEnvelope(String vaultId) async {
    final raw = await _storage.read(key: _pinDekKey(vaultId));
    if (raw == null || raw.isEmpty) return null;
    return PinKeyEnvelope.fromJsonString(raw);
  }

  Future<void> deletePinEnvelope(String vaultId) async {
    await _storage.delete(key: _pinDekKey(vaultId));
  }

  Future<void> saveWebDavConfig(String vaultId, WebDavConfig config) async {
    await _storage.write(
      key: _webDavKey(vaultId),
      value: jsonEncode(config.toJson()),
    );
  }

  Future<WebDavConfig?> readWebDavConfig(String vaultId) async {
    final raw = await _storage.read(key: _webDavKey(vaultId));
    if (raw == null || raw.isEmpty) return null;
    try {
      return WebDavConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'keystore.webdav_config',
        'Corrupted WebDAV config JSON',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw const FormatException('WebDAV 配置已损坏');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'keystore.webdav_config',
        'Invalid structure in WebDAV config',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw const FormatException('WebDAV 配置已损坏');
    }
  }

  Future<void> deleteWebDavConfig(String vaultId) async {
    await _storage.delete(key: _webDavKey(vaultId));
  }
}

class UnlockedVault {
  UnlockedVault({
    required this.summary,
    required this.header,
    required this.data,
    required this.dek,
  });

  final VaultSummary summary;
  final VaultHeader header;
  final VaultData data;
  final Uint8List dek;

  UnlockedVault copyWith({
    VaultSummary? summary,
    VaultHeader? header,
    VaultData? data,
    Uint8List? dek,
  }) {
    return UnlockedVault(
      summary: summary ?? this.summary,
      header: header ?? this.header,
      data: data ?? this.data,
      dek: dek ?? this.dek,
    );
  }
}

/// Manages local encrypted vaults (SQLCipher + FTS5 primary storage with automatic
/// lossless migration from legacy `.vpx` JSON containers).
class VaultRepository {
  VaultRepository({
    BiometricKeyStore? keyStore,
    Future<Directory> Function()? rootDirProvider,
    AttachmentStore? attachmentStore,
  })  : _keyStore = keyStore ?? BiometricKeyStore(),
        _rootDirProvider = rootDirProvider ?? getApplicationDocumentsDirectory,
        _attachmentStore = attachmentStore ??
            AttachmentStore(
              rootDirProvider: rootDirProvider ?? getApplicationDocumentsDirectory,
            );

  final BiometricKeyStore _keyStore;
  final Future<Directory> Function() _rootDirProvider;
  final AttachmentStore _attachmentStore;
  final Map<String, SqlcipherVaultStore> _openStores = {};
  final Set<String> _pinUnlockInFlight = {};
  static const _uuid = Uuid();
  static const int maxPinFailedAttempts = 5;

  BiometricKeyStore get keyStore => _keyStore;
  AttachmentStore get attachmentStore => _attachmentStore;

  void closeVaultStore(String vaultId) {
    final existing = _openStores.remove(vaultId);
    existing?.close();
  }

  void closeAllStores() {
    final stores = _openStores.values.toList();
    _openStores.clear();
    for (final s in stores) {
      s.close();
    }
  }

  Future<Directory> _vaultsDir() async {
    final base = await _rootDirProvider();
    final dir = Directory('${base.path}${Platform.pathSeparator}vaults');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _dbPathForVault(Directory dir, String vaultId) =>
      '${dir.path}${Platform.pathSeparator}$vaultId.db';

  String _vpxPathForVault(Directory dir, String vaultId) =>
      '${dir.path}${Platform.pathSeparator}$vaultId.vpx';

  String _headerFilePathFromDbPath(String dbPath) {
    if (dbPath.toLowerCase().endsWith('.db')) {
      return '${dbPath.substring(0, dbPath.length - 3)}.vph';
    }
    return '$dbPath.vph';
  }

  bool _usesSqlcipher(VaultSummary summary) =>
      summary.storageEngine == 'sqlcipher' ||
      summary.filePath.toLowerCase().endsWith('.db');

  Future<void> _writeHeaderFile(File headerFile, VaultHeader header) async {
    final payload = {
      'magic': 'VAULTPASS_VPH',
      'storageEngine': 'sqlcipher',
      'header': header.toJson(),
    };
    await _atomicWriteString(
      headerFile,
      const JsonEncoder.withIndent('  ').convert(payload),
    );
  }

  Future<VaultHeader> _readHeaderFile(File headerFile) async {
    if (!await headerFile.exists()) {
      throw VaultDecryptionException('保险库密钥头信息 (.vph) 不存在');
    }
    final String raw;
    try {
      raw = await headerFile.readAsString();
    } on FileSystemException catch (e) {
      AppDiagnostics.record(
        'storage.header',
        'Failed to read header file',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('读取保险库密钥头失败: ${e.message}');
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['magic'] != 'VAULTPASS_VPH') {
        throw VaultDecryptionException('无效的保险库密钥头标识');
      }
      return VaultHeader.fromJson(decoded['header'] as Map<String, dynamic>);
    } on VaultDecryptionException {
      rethrow;
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'storage.header',
        'Corrupted .vph header JSON',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('保险库密钥头格式已损坏');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'storage.header',
        'Unexpected .vph header JSON structure',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('保险库密钥头格式已损坏');
    }
  }

  Future<File> _indexFile() async {
    final dir = await _vaultsDir();
    return File('${dir.path}${Platform.pathSeparator}vaults_index.json');
  }

  Future<List<VaultSummary>> listVaults() async {
    final file = await _indexFile();
    if (!await file.exists()) return [];
    final String raw;
    try {
      raw = await file.readAsString();
    } on FileSystemException catch (e) {
      AppDiagnostics.record(
        'storage.index',
        'Failed to read vaults_index.json',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultIndexCorruptedException('读取保险库索引失败: ${e.message}');
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => VaultSummary.fromJson(e as Map<String, dynamic>))
          .where((v) => File(v.filePath).existsSync())
          .toList();
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'storage.index',
        'Corrupted vaults_index.json',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultIndexCorruptedException(
        '保险库索引文件已损坏，已阻止覆盖以保护现有保险库',
      );
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'storage.index',
        'Invalid structure in vaults_index.json',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultIndexCorruptedException(
        '保险库索引文件已损坏，已阻止覆盖以保护现有保险库',
      );
    }
  }

  Future<void> _saveVaultIndex(List<VaultSummary> vaults) async {
    final file = await _indexFile();
    await _atomicWriteString(
      file,
      const JsonEncoder.withIndent('  ')
          .convert(vaults.map((v) => v.toJson()).toList()),
    );
  }

  Future<void> _atomicWriteString(File target, String content) async {
    final tmp = File('${target.path}.tmp');
    final bak = File('${target.path}.bak');
    await tmp.writeAsString(content, flush: true);
    if (await target.exists()) {
      if (await bak.exists()) {
        await bak.delete();
      }
      await target.rename(bak.path);
    }
    try {
      await tmp.rename(target.path);
    } catch (e) {
      if (!await target.exists() && await bak.exists()) {
        await bak.rename(target.path);
      }
      rethrow;
    }
    if (await bak.exists()) {
      try {
        await bak.delete();
      } on FileSystemException catch (e) {
        AppDiagnostics.record(
          'storage.atomic_write',
          'Failed to remove backup file after atomic write',
          error: e,
        );
      }
    }
  }

  Future<UnlockedVault> createVault({
    required String name,
    required String masterPassword,
    String iconName = 'shield',
    int colorValue = 0xFF2563EB,
    bool enableBiometric = false,
  }) async {
    final vaultId = _uuid.v4();
    final dir = await _vaultsDir();
    final dbPath = _dbPathForVault(dir, vaultId);
    final headerPath = _headerFilePathFromDbPath(dbPath);

    final keys = await VaultCrypto.createNewVaultKeys(
      vaultId: vaultId,
      vaultName: name,
      masterPassword: masterPassword,
      useIsolate: true,
    );

    final now = DateTime.now().toUtc();
    final data = VaultData(
      vaultId: vaultId,
      schemaVersion: SqlcipherVaultStore.currentSchemaVersion,
      items: const [],
      updatedAt: now,
    );

    final aadHash =
        await SqlcipherVaultStore.computeHeaderAadSha256(keys.header);
    closeVaultStore(vaultId);
    final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: keys.dek);
    try {
      store.replaceAllItems(data, headerAadSha256: aadHash);
      await _writeHeaderFile(File(headerPath), keys.header);
      _openStores[vaultId] = store;
    } catch (_) {
      store.close();
      VaultCrypto.zeroize(keys.dek);
      rethrow;
    }

    if (enableBiometric) {
      await _keyStore.saveDek(vaultId, keys.dek);
    }

    final summary = VaultSummary(
      id: vaultId,
      name: name,
      iconName: iconName,
      colorValue: colorValue,
      filePath: dbPath,
      storageEngine: 'sqlcipher',
      biometricEnabled: enableBiometric,
      createdAt: now,
    );

    final existing = await listVaults();
    await _saveVaultIndex([...existing, summary]);

    return UnlockedVault(
      summary: summary,
      header: keys.header,
      data: data,
      dek: keys.dek,
    );
  }

  Future<UnlockedVault> unlockWithPassword(
    VaultSummary summary,
    String masterPassword,
  ) async {
    if (_usesSqlcipher(summary)) {
      return _unlockSqlcipherWithPassword(summary, masterPassword);
    }
    return _unlockAndMigrateLegacyVpx(summary, masterPassword: masterPassword);
  }

  Future<UnlockedVault> unlockWithBiometric(VaultSummary summary) async {
    final dek = await _keyStore.readDek(summary.id);
    if (dek == null) {
      throw VaultDecryptionException('未找到生物识别凭据，请使用主密码解锁');
    }
    return unlockWithResolvedDek(summary, dek);
  }

  Future<UnlockedVault> unlockWithResolvedDek(
    VaultSummary summary,
    Uint8List dek,
  ) async {
    if (_usesSqlcipher(summary)) {
      return _unlockSqlcipherWithDek(summary, dek);
    }
    try {
      return await _unlockAndMigrateLegacyVpx(summary, dek: dek);
    } catch (_) {
      VaultCrypto.zeroize(dek);
      rethrow;
    }
  }

  Future<UnlockedVault> _unlockSqlcipherWithPassword(
    VaultSummary summary,
    String masterPassword,
  ) async {
    final dbFile = File(summary.filePath);
    if (!await dbFile.exists()) {
      throw VaultDecryptionException('保险库数据库文件不存在');
    }
    final header =
        await _readHeaderFile(File(_headerFilePathFromDbPath(summary.filePath)));
    header.kdfParams.validate();

    final kek = await VaultCrypto.deriveKek(
      masterPassword,
      header.kdfParams,
      useIsolate: true,
    );
    final Uint8List dek;
    try {
      dek = await VaultCrypto.unwrapDek(
        header.wrappedDek,
        kek,
        vaultId: header.vaultId,
        formatVersion: header.formatVersion,
        kdfParams: header.kdfParams,
      );
    } finally {
      VaultCrypto.zeroize(kek);
    }
    return _unlockSqlcipherWithDek(summary, dek, preloadedHeader: header);
  }

  Future<UnlockedVault> _unlockSqlcipherWithDek(
    VaultSummary summary,
    Uint8List dek, {
    VaultHeader? preloadedHeader,
  }) async {
    final dbFile = File(summary.filePath);
    if (!await dbFile.exists()) {
      VaultCrypto.zeroize(dek);
      throw VaultDecryptionException('保险库数据库文件不存在');
    }

    try {
      final header = preloadedHeader ??
          await _readHeaderFile(
            File(_headerFilePathFromDbPath(summary.filePath)),
          );
      final aadHash = await SqlcipherVaultStore.computeHeaderAadSha256(header);
      closeVaultStore(summary.id);
      final store = SqlcipherVaultStore.open(
        dbPath: summary.filePath,
        dek: dek,
      );
      try {
        store.verifyHeaderAadHash(aadHash);
        final data = store.loadVaultData(vaultId: header.vaultId);
        _openStores[summary.id] = store;
        return UnlockedVault(
          summary: summary,
          header: header,
          data: data,
          dek: dek,
        );
      } catch (_) {
        store.close();
        rethrow;
      }
    } catch (_) {
      VaultCrypto.zeroize(dek);
      rethrow;
    }
  }

  Future<UnlockedVault> _unlockAndMigrateLegacyVpx(
    VaultSummary summary, {
    String? masterPassword,
    Uint8List? dek,
  }) async {
    final legacyFile = File(summary.filePath);
    if (!await legacyFile.exists()) {
      throw VaultDecryptionException('保险库文件不存在');
    }
    final envelope = await legacyFile.readAsString();
    final result = await VaultCrypto.decryptVaultContainer(
      envelope,
      masterPassword: masterPassword,
      dek: dek,
      useIsolate: true,
    );

    final dir = await _vaultsDir();
    final dbPath = _dbPathForVault(dir, summary.id);
    final headerPath = _headerFilePathFromDbPath(dbPath);
    final aadHash =
        await SqlcipherVaultStore.computeHeaderAadSha256(result.header);

    closeVaultStore(summary.id);
    final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: result.dek);
    try {
      final migratedData = result.data.copyWith(
        schemaVersion: SqlcipherVaultStore.currentSchemaVersion,
      );
      store.replaceAllItems(migratedData, headerAadSha256: aadHash);
      final verify = store.loadVaultData(vaultId: result.header.vaultId);
      if (verify.items.length != result.data.items.length) {
        throw StateError('SQLCipher 迁移条目数量校验失败');
      }
      await _writeHeaderFile(File(headerPath), result.header);

      final updatedSummary = summary.copyWith(
        filePath: dbPath,
        storageEngine: 'sqlcipher',
      );
      await updateSummary(updatedSummary);

      final migratedBak = File('${legacyFile.path}.migrated.bak');
      if (await legacyFile.exists() && legacyFile.path != dbPath) {
        if (await migratedBak.exists()) {
          await migratedBak.delete();
        }
        await legacyFile.rename(migratedBak.path);
      }

      _openStores[summary.id] = store;
      return UnlockedVault(
        summary: updatedSummary,
        header: result.header,
        data: migratedData,
        dek: result.dek,
      );
    } catch (_) {
      store.close();
      VaultCrypto.zeroize(result.dek);
      rethrow;
    }
  }

  SqlcipherVaultStore? _getOrOpenStore(UnlockedVault vault) {
    if (!_usesSqlcipher(vault.summary)) return null;
    final existing = _openStores[vault.summary.id];
    if (existing != null && !existing.isClosed) return existing;
    final opened = SqlcipherVaultStore.open(
      dbPath: vault.summary.filePath,
      dek: vault.dek,
    );
    _openStores[vault.summary.id] = opened;
    return opened;
  }

  Future<void> saveItem(UnlockedVault vault, VaultItem item) async {
    final store = _getOrOpenStore(vault);
    if (store == null) {
      await saveUnlockedVault(vault);
      return;
    }
    store.upsertItem(item, vault.data.updatedAt);
  }

  Future<void> saveItemsBatch(
    UnlockedVault vault,
    List<VaultItem> items,
  ) async {
    final store = _getOrOpenStore(vault);
    if (store == null) {
      await saveUnlockedVault(vault);
      return;
    }
    store.upsertItemsBatch(items, vault.data.updatedAt);
  }

  Future<void> deleteItemPermanently(
    UnlockedVault vault,
    String itemId,
  ) async {
    final store = _getOrOpenStore(vault);
    if (store == null) {
      await saveUnlockedVault(vault);
      return;
    }
    store.deleteItemPermanently(itemId, vault.data.updatedAt);
  }

  Future<void> deleteItemsPermanently(
    UnlockedVault vault,
    List<String> itemIds,
  ) async {
    final store = _getOrOpenStore(vault);
    if (store == null) {
      await saveUnlockedVault(vault);
      return;
    }
    store.deleteItemsPermanently(itemIds, vault.data.updatedAt);
  }

  /// Queries SQLCipher FTS5 across open vaults for non-sensitive field matches.
  /// Returns `null` if any requested vault does not have an open SQLCipher store.
  Set<String>? searchItemIdsAcrossVaults(
    Iterable<String> vaultIds,
    String query,
  ) {
    if (query.trim().isEmpty) return null;
    final matched = <String>{};
    for (final vaultId in vaultIds) {
      final store = _openStores[vaultId];
      if (store == null || store.isClosed) {
        return null;
      }
      matched.addAll(store.searchItemIds(query));
    }
    return matched;
  }

  Future<void> saveUnlockedVault(UnlockedVault vault) async {
    final store = _getOrOpenStore(vault);
    if (store != null) {
      final updatedHeader =
          vault.header.copyWith(updatedAt: DateTime.now().toUtc());
      final aadHash =
          await SqlcipherVaultStore.computeHeaderAadSha256(updatedHeader);
      store.replaceAllItems(vault.data, headerAadSha256: aadHash);
      await _writeHeaderFile(
        File(_headerFilePathFromDbPath(vault.summary.filePath)),
        updatedHeader,
      );
      return;
    }
    final envelope = await VaultCrypto.encryptVaultContainer(
      data: vault.data,
      header: vault.header,
      dek: vault.dek,
    );
    await _atomicWriteString(File(vault.summary.filePath), envelope);
  }

  Future<void> _saveHeaderOnly(UnlockedVault vault, VaultHeader newHeader) async {
    final store = _getOrOpenStore(vault);
    if (store != null) {
      final aadHash =
          await SqlcipherVaultStore.computeHeaderAadSha256(newHeader);
      store.storeHeaderAadHash(aadHash);
      await _writeHeaderFile(
        File(_headerFilePathFromDbPath(vault.summary.filePath)),
        newHeader,
      );
      return;
    }
    await saveUnlockedVault(vault.copyWith(header: newHeader));
  }

  Future<void> updateSummary(VaultSummary updated) async {
    final list = await listVaults();
    final next = list.map((v) => v.id == updated.id ? updated : v).toList();
    await _saveVaultIndex(next);
  }

  Future<bool> verifyMasterPassword(
    UnlockedVault vault,
    String masterPassword, {
    bool useIsolate = true,
  }) async {
    final kek = await VaultCrypto.deriveKek(
      masterPassword,
      vault.header.kdfParams,
      useIsolate: useIsolate,
    );
    try {
      final unwrapped = await VaultCrypto.unwrapDek(
        vault.header.wrappedDek,
        kek,
        vaultId: vault.header.vaultId,
        formatVersion: vault.header.formatVersion,
        kdfParams: vault.header.kdfParams,
      );
      VaultCrypto.zeroize(unwrapped);
      return true;
    } on VaultDecryptionException {
      return false;
    } finally {
      VaultCrypto.zeroize(kek);
    }
  }

  Future<UnlockedVault> changeMasterPassword({
    required UnlockedVault vault,
    required String currentPassword,
    required String newPassword,
  }) async {
    // Verify current password first
    final kek = await VaultCrypto.deriveKek(
      currentPassword,
      vault.header.kdfParams,
      useIsolate: true,
    );
    try {
      final unwrapped = await VaultCrypto.unwrapDek(
        vault.header.wrappedDek,
        kek,
        vaultId: vault.header.vaultId,
        formatVersion: vault.header.formatVersion,
        kdfParams: vault.header.kdfParams,
      );
      VaultCrypto.zeroize(unwrapped);
    } finally {
      VaultCrypto.zeroize(kek);
    }

    final newHeader = await VaultCrypto.rewrapHeaderWithNewPassword(
      currentHeader: vault.header,
      dek: vault.dek,
      newMasterPassword: newPassword,
      useIsolate: true,
    );

    final updated = vault.copyWith(header: newHeader);
    await _saveHeaderOnly(updated, newHeader);
    return updated;
  }

  Future<void> setBiometricEnabled(
    UnlockedVault vault,
    bool enabled,
  ) async {
    if (enabled) {
      await _keyStore.saveDek(vault.summary.id, vault.dek);
    } else {
      await _keyStore.deleteDek(vault.summary.id);
      await PlatformBridge.deleteHardwareKey(vault.summary.id);
    }
    await updateSummary(vault.summary.copyWith(biometricEnabled: enabled));
  }

  Future<void> saveHardwareBiometricDek(
    VaultSummary summary,
    HardwareKeyEnvelope envelope,
  ) async {
    await _keyStore.saveHardwareEnvelope(summary.id, envelope);
    await _keyStore.deleteLegacyDek(summary.id);
    await updateSummary(summary.copyWith(biometricEnabled: true));
  }

  Future<void> disableBiometricForSummary(VaultSummary summary) async {
    await _keyStore.deleteDek(summary.id);
    await PlatformBridge.deleteHardwareKey(summary.id);
    await updateSummary(summary.copyWith(biometricEnabled: false));
  }

  Future<String> getBiometricBackingMode(String vaultId) async {
    final hw = await _keyStore.readHardwareEnvelope(vaultId);
    if (hw != null) return hw.backing;
    if (await _keyStore.hasLegacyDek(vaultId)) return 'legacy';
    return 'none';
  }

  static bool isValidQuickPin(String pin) =>
      pin.length >= 4 && pin.length <= 16 && pin.trim().isNotEmpty;

  Future<void> setQuickPin(UnlockedVault vault, String pin) async {
    if (!isValidQuickPin(pin)) {
      throw VaultDecryptionException('PIN 码长度需为 4 至 16 位且不能全为空白');
    }
    final kdfParams = KdfParams(
      saltBase64: base64Encode(VaultCrypto.generateRandomBytes(16)),
    );
    final kek = await VaultCrypto.deriveKek(
      pin,
      kdfParams,
      useIsolate: true,
    );
    try {
      final wrapped = await VaultCrypto.wrapDek(
        vault.dek,
        kek,
        vaultId: '${vault.summary.id}:pin',
        formatVersion: VaultHeader.currentFormatVersion,
        kdfParams: kdfParams,
      );
      await _keyStore.savePinEnvelope(
        vault.summary.id,
        PinKeyEnvelope(
          kdfParams: kdfParams,
          wrappedDek: wrapped,
          failedAttempts: 0,
        ),
      );
      await updateSummary(vault.summary.copyWith(pinEnabled: true));
    } finally {
      VaultCrypto.zeroize(kek);
    }
  }

  Future<void> disableQuickPin(VaultSummary summary) async {
    await _keyStore.deletePinEnvelope(summary.id);
    await updateSummary(summary.copyWith(pinEnabled: false));
  }

  Future<UnlockedVault> unlockWithPin(
    VaultSummary summary,
    String pin,
  ) async {
    if (!_pinUnlockInFlight.add(summary.id)) {
      throw VaultDecryptionException('正在验证 PIN 码，请稍候');
    }
    try {
      final envelope = await _keyStore.readPinEnvelope(summary.id);
      if (envelope == null) {
        await updateSummary(summary.copyWith(pinEnabled: false));
        throw VaultDecryptionException('未找到 PIN 码凭据，请使用主密码解锁');
      }
      if (envelope.failedAttempts >= maxPinFailedAttempts) {
        await disableQuickPin(summary);
        throw VaultDecryptionException(
          'PIN 码连续错误 $maxPinFailedAttempts 次，已停用快捷 PIN，请使用主密码解锁',
        );
      }
      envelope.kdfParams.validate();

      final kek = await VaultCrypto.deriveKek(
        pin,
        envelope.kdfParams,
        useIsolate: true,
      );
      final Uint8List dek;
      try {
        dek = await VaultCrypto.unwrapDek(
          envelope.wrappedDek,
          kek,
          vaultId: '${summary.id}:pin',
          formatVersion: VaultHeader.currentFormatVersion,
          kdfParams: envelope.kdfParams,
        );
      } on VaultDecryptionException {
        final nextFailed = envelope.failedAttempts + 1;
        if (nextFailed >= maxPinFailedAttempts) {
          await disableQuickPin(summary);
          throw VaultDecryptionException(
            'PIN 码连续错误 $maxPinFailedAttempts 次，已停用快捷 PIN，请使用主密码解锁',
          );
        }
        await _keyStore.savePinEnvelope(
          summary.id,
          envelope.copyWith(failedAttempts: nextFailed),
        );
        throw VaultDecryptionException(
          'PIN 码错误，还可尝试 ${maxPinFailedAttempts - nextFailed} 次',
        );
      } finally {
        VaultCrypto.zeroize(kek);
      }

      if (envelope.failedAttempts > 0) {
        try {
          await _keyStore.savePinEnvelope(
            summary.id,
            envelope.copyWith(failedAttempts: 0),
          );
        } catch (_) {
          VaultCrypto.zeroize(dek);
          rethrow;
        }
      }
      return await unlockWithResolvedDek(summary, dek);
    } finally {
      _pinUnlockInFlight.remove(summary.id);
    }
  }

  Future<UnlockedVault> importEncryptedBackup({
    required String envelopeJson,
    required String masterPassword,
    String? overrideName,
    bool preserveVaultId = true,
  }) async {
    final result = await VaultCrypto.decryptVaultContainer(
      envelopeJson,
      masterPassword: masterPassword,
      useIsolate: true,
    );

    return _persistImportedVault(
      origHeader: result.header,
      origData: result.data,
      dek: result.dek,
      masterPassword: masterPassword,
      overrideName: overrideName,
      preserveVaultId: preserveVaultId,
    );
  }

  Future<UnlockedVault> importRestoredRemoteVault({
    required RestoredRemoteVault restored,
    required String masterPassword,
    String? overrideName,
    bool preserveVaultId = true,
  }) {
    return _persistImportedVault(
      origHeader: restored.header,
      origData: restored.data,
      dek: restored.dek,
      masterPassword: masterPassword,
      overrideName: overrideName,
      preserveVaultId: preserveVaultId,
      restoredAttachments: restored.restoredAttachments,
    );
  }

  Future<UnlockedVault> _persistImportedVault({
    required VaultHeader origHeader,
    required VaultData origData,
    required Uint8List dek,
    required String masterPassword,
    String? overrideName,
    bool preserveVaultId = true,
    Map<String, Uint8List> restoredAttachments = const {},
  }) async {
    final existing = await listVaults();
    final safeOrigId = origHeader.vaultId;
    final hasValidOrigId =
        RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(safeOrigId);
    final idConflict = existing.any((v) => v.id == safeOrigId);
    final shouldPreserveId =
        preserveVaultId && hasValidOrigId && !idConflict;

    final targetVaultId = shouldPreserveId ? safeOrigId : _uuid.v4();
    final dir = await _vaultsDir();
    final dbPath = _dbPathForVault(dir, targetVaultId);
    final headerPath = _headerFilePathFromDbPath(dbPath);
    final name = (overrideName != null && overrideName.trim().isNotEmpty)
        ? overrideName.trim()
        : origHeader.vaultName;

    final VaultHeader targetHeader;
    final VaultData targetData;
    final now = DateTime.now().toUtc();

    if (shouldPreserveId) {
      targetHeader = origHeader.copyWith(vaultName: name);
      targetData = origData.copyWith(
        schemaVersion: SqlcipherVaultStore.currentSchemaVersion,
      );
      for (final entry in restoredAttachments.entries) {
        final f = await _attachmentStore.attachmentFile(targetVaultId, entry.key);
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsBytes(entry.value, flush: true);
        if (await f.exists()) await f.delete();
        await tmp.rename(f.path);
      }
    } else {
      final newHeader = origHeader.copyWith(
        vaultId: targetVaultId,
        vaultName: name,
      );
      targetHeader = await VaultCrypto.rewrapHeaderWithNewPassword(
        currentHeader: newHeader,
        dek: dek,
        newMasterPassword: masterPassword,
        useIsolate: true,
      );

      final remappedItems = <VaultItem>[];
      for (final item in origData.items) {
        var nextAtts = item.attachments;
        if (restoredAttachments.isNotEmpty && item.attachments.isNotEmpty) {
          final updatedAtts = <VaultAttachment>[];
          for (final att in item.attachments) {
            final vpaBytes = restoredAttachments[att.id];
            if (vpaBytes != null) {
              // Temporarily stage under safeOrigId to decrypt & re-bind AAD to targetVaultId.
              final stagedFile =
                  await _attachmentStore.attachmentFile(safeOrigId, att.id);
              await stagedFile.writeAsBytes(vpaBytes, flush: true);
              try {
                final plain = await _attachmentStore.decryptToBytes(
                  vaultId: safeOrigId,
                  itemId: item.id,
                  attachment: att,
                  dek: dek,
                );
                try {
                  final reEncrypted = await _attachmentStore.encryptBytes(
                    vaultId: targetVaultId,
                    itemId: item.id,
                    bytes: plain,
                    fileName: att.fileName,
                    mimeType: att.mimeType,
                    chunkSize: att.chunkSize,
                    dek: dek,
                  );
                  updatedAtts.add(reEncrypted);
                } finally {
                  VaultCrypto.zeroize(plain);
                }
              } finally {
                if (await stagedFile.exists()) await stagedFile.delete();
              }
            } else {
              updatedAtts.add(att);
            }
          }
          nextAtts = updatedAtts;
        }
        remappedItems.add(
          item.copyWith(vaultId: targetVaultId, attachments: nextAtts),
        );
      }
      targetData = origData.copyWith(
        vaultId: targetVaultId,
        schemaVersion: SqlcipherVaultStore.currentSchemaVersion,
        items: remappedItems,
        updatedAt: now,
      );
    }

    final aadHash =
        await SqlcipherVaultStore.computeHeaderAadSha256(targetHeader);
    closeVaultStore(targetVaultId);
    final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
    try {
      store.replaceAllItems(targetData, headerAadSha256: aadHash);
      await _writeHeaderFile(File(headerPath), targetHeader);
      _openStores[targetVaultId] = store;
    } catch (_) {
      store.close();
      VaultCrypto.zeroize(dek);
      rethrow;
    }

    final summary = VaultSummary(
      id: targetVaultId,
      name: name,
      filePath: dbPath,
      storageEngine: 'sqlcipher',
      createdAt: now,
    );
    await _saveVaultIndex([...existing, summary]);

    return UnlockedVault(
      summary: summary,
      header: targetHeader,
      data: targetData,
      dek: dek,
    );
  }

  Future<UnlockedVault> renameVault(UnlockedVault vault, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('保险库名称不能为空');
    }
    final updatedHeader = vault.header.copyWith(vaultName: trimmed);
    final updatedSummary = vault.summary.copyWith(name: trimmed);
    final updatedVault = vault.copyWith(
      summary: updatedSummary,
      header: updatedHeader,
    );
    await _saveHeaderOnly(updatedVault, updatedHeader);
    await updateSummary(updatedSummary);
    return updatedVault;
  }

  Future<void> deleteVault(String vaultId) async {
    closeVaultStore(vaultId);
    final dir = await _vaultsDir();
    final list = await listVaults();
    final target = list.where((v) => v.id == vaultId).firstOrNull;
    final pathsToDelete = <String>{
      _dbPathForVault(dir, vaultId),
      '${_dbPathForVault(dir, vaultId)}-wal',
      '${_dbPathForVault(dir, vaultId)}-shm',
      _headerFilePathFromDbPath(_dbPathForVault(dir, vaultId)),
      '${_headerFilePathFromDbPath(_dbPathForVault(dir, vaultId))}.bak',
      '${_headerFilePathFromDbPath(_dbPathForVault(dir, vaultId))}.tmp',
      _vpxPathForVault(dir, vaultId),
      '${_vpxPathForVault(dir, vaultId)}.migrated.bak',
      if (target != null) ...[
        target.filePath,
        '${target.filePath}.bak',
        '${target.filePath}.tmp',
        '${target.filePath}-wal',
        '${target.filePath}-shm',
        '${target.filePath}.migrated.bak',
        _headerFilePathFromDbPath(target.filePath),
        '${_headerFilePathFromDbPath(target.filePath)}.bak',
        '${_headerFilePathFromDbPath(target.filePath)}.tmp',
      ],
    };

    for (final path in pathsToDelete) {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    }

    final attDir = Directory(
      '${dir.path}${Platform.pathSeparator}attachments${Platform.pathSeparator}$vaultId',
    );
    if (await attDir.exists()) {
      await attDir.delete(recursive: true);
    }

    await _keyStore.deleteDek(vaultId);
    await _keyStore.deletePinEnvelope(vaultId);
    await PlatformBridge.deleteHardwareKey(vaultId);
    await _keyStore.deleteWebDavConfig(vaultId);
    await _saveVaultIndex(list.where((v) => v.id != vaultId).toList());
  }
}
