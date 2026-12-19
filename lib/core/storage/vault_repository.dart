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

  void _ensureSqlcipherSummary(VaultSummary summary) {
    if (summary.storageEngine != 'sqlcipher' &&
        !summary.filePath.toLowerCase().endsWith('.db')) {
      throw VaultDecryptionException(
        '不再支持 v1.x 本地 .vpx 存储格式，请通过导入加密备份迁移至 v2.0+',
      );
    }
  }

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

  static final RegExp _safeVaultIdRegex = RegExp(r'^[a-zA-Z0-9_-]+$');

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
      final summaries = list
          .map((e) => VaultSummary.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
      final existsList = await Future.wait(
        summaries.map((v) => File(v.filePath).exists()),
      );
      return [
        for (var i = 0; i < summaries.length; i++)
          if (existsList[i]) summaries[i],
      ];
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

    try {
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
    } catch (_) {
      closeVaultStore(vaultId);
      VaultCrypto.zeroize(keys.dek);
      rethrow;
    }
  }

  Future<UnlockedVault> unlockWithPassword(
    VaultSummary summary,
    String masterPassword,
  ) async {
    _ensureSqlcipherSummary(summary);
    return _unlockSqlcipherWithPassword(summary, masterPassword);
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
    try {
      _ensureSqlcipherSummary(summary);
    } catch (_) {
      VaultCrypto.zeroize(dek);
      rethrow;
    }
    return _unlockSqlcipherWithDek(summary, dek);
  }

  Future<UnlockedVault> _unlockSqlcipherWithPassword(
    VaultSummary summary,
    String masterPassword,
  ) async {
    final dbFile = File(summary.filePath);
    if (!await dbFile.exists()) {
      throw VaultDecryptionException('保险库数据库文件不存在');
    }
    final headerFile = File(_headerFilePathFromDbPath(summary.filePath));
    final header = await _readHeaderFile(headerFile);
    header.kdfParams.validate();

    final kek = await VaultCrypto.deriveKek(
      masterPassword,
      header.kdfParams,
      useIsolate: true,
    );
    Uint8List? dek;
    try {
      dek = await VaultCrypto.unwrapDek(
        header.wrappedDek,
        kek,
        vaultId: header.vaultId,
        formatVersion: header.formatVersion,
        kdfParams: header.kdfParams,
      );
      final unlocked = await _unlockSqlcipherWithDek(
        summary,
        dek,
        preloadedHeader: header,
      );
      dek = null;

      if (header.formatVersion < VaultHeader.currentFormatVersion) {
        try {
          final v1AadHash =
              await SqlcipherVaultStore.computeHeaderAadSha256(header);
          final upgradedHeader = await VaultCrypto.upgradeHeaderToV2(
            legacyHeader: header,
            dek: unlocked.dek,
            kek: kek,
          );
          final v2AadHash =
              await SqlcipherVaultStore.computeHeaderAadSha256(upgradedHeader);
          final store = _openStores[summary.id]!;
          store.storeHeaderAadHash(v2AadHash);
          try {
            await _writeHeaderFile(headerFile, upgradedHeader);
          } catch (_) {
            try {
              store.storeHeaderAadHash(v1AadHash);
            } catch (rollbackError) {
              AppDiagnostics.record(
                'storage.migration',
                'Failed to roll back SQLCipher header_aad_sha256 after .vph write failure',
                error: rollbackError,
                level: AppDiagnosticLevel.error,
              );
            }
            rethrow;
          }
          AppDiagnostics.record(
            'storage.migration',
            'Upgraded SQLCipher vault header from v${header.formatVersion} to v${VaultHeader.currentFormatVersion}',
            level: AppDiagnosticLevel.info,
          );
          return unlocked.copyWith(header: upgradedHeader);
        } catch (_) {
          closeVaultStore(summary.id);
          VaultCrypto.zeroize(unlocked.dek);
          rethrow;
        }
      }
      return unlocked;
    } catch (_) {
      if (dek != null) {
        VaultCrypto.zeroize(dek);
      }
      rethrow;
    } finally {
      VaultCrypto.zeroize(kek);
    }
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

  SqlcipherVaultStore _getOrOpenStore(UnlockedVault vault) {
    _ensureSqlcipherSummary(vault.summary);
    final existing = _openStores[vault.summary.id];
    if (existing != null && !existing.isClosed) return existing;
    final opened = SqlcipherVaultStore.open(
      dbPath: vault.summary.filePath,
      dek: vault.dek,
    );
    _openStores[vault.summary.id] = opened;
    return opened;
  }

  static const String _kWebDavRemoteValidatorMetaKey =
      'webdav_remote_validator_v1';

  RemoteSyncValidator? readWebDavSyncValidator(String vaultId) {
    final store = _openStores[vaultId];
    if (store == null || store.isClosed) return null;
    final raw = store.getMeta(_kWebDavRemoteValidatorMetaKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return RemoteSyncValidator.fromJson(decoded);
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'storage.webdav_validator',
        'Corrupted cached WebDAV validator JSON',
        error: e,
      );
      return null;
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'storage.webdav_validator',
        'Invalid structure in cached WebDAV validator',
        error: e,
      );
      return null;
    }
  }

  void saveWebDavSyncValidator(
    String vaultId,
    RemoteSyncValidator? validator,
  ) {
    final store = _openStores[vaultId];
    if (store == null || store.isClosed) return;
    if (validator == null || !validator.hasValidator) {
      store.deleteMeta(_kWebDavRemoteValidatorMetaKey);
      return;
    }
    store.setMeta(
      _kWebDavRemoteValidatorMetaKey,
      jsonEncode(validator.toJson()),
    );
  }

  Future<void> saveItem(UnlockedVault vault, VaultItem item) async {
    final store = _getOrOpenStore(vault);
    store.upsertItem(item, vault.data.updatedAt);
  }

  Future<void> saveItemsBatch(
    UnlockedVault vault,
    List<VaultItem> items,
  ) async {
    final store = _getOrOpenStore(vault);
    store.upsertItemsBatch(items, vault.data.updatedAt);
  }

  Future<void> deleteItemPermanently(
    UnlockedVault vault,
    String itemId,
  ) async {
    final store = _getOrOpenStore(vault);
    store.deleteItemPermanently(itemId, vault.data.updatedAt);
  }

  Future<void> deleteItemsPermanently(
    UnlockedVault vault,
    List<String> itemIds,
  ) async {
    final store = _getOrOpenStore(vault);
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
    final updatedHeader =
        vault.header.copyWith(updatedAt: DateTime.now().toUtc());
    final aadHash =
        await SqlcipherVaultStore.computeHeaderAadSha256(updatedHeader);
    store.replaceAllItems(vault.data, headerAadSha256: aadHash);
    await _writeHeaderFile(
      File(_headerFilePathFromDbPath(vault.summary.filePath)),
      updatedHeader,
    );
  }

  Future<void> _saveHeaderOnly(UnlockedVault vault, VaultHeader newHeader) async {
    final store = _getOrOpenStore(vault);
    final aadHash =
        await SqlcipherVaultStore.computeHeaderAadSha256(newHeader);
    store.storeHeaderAadHash(aadHash);
    await _writeHeaderFile(
      File(_headerFilePathFromDbPath(vault.summary.filePath)),
      newHeader,
    );
  }

  Future<List<VaultSummary>> updateSummary(VaultSummary updated) async {
    final list = await listVaults();
    final next = list.map((v) => v.id == updated.id ? updated : v).toList();
    await _saveVaultIndex(next);
    return next;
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
      restoredAttachments: result.attachments,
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
      attachmentsAlreadyVerified: restored.fromV2Incremental,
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
    bool attachmentsAlreadyVerified = false,
  }) async {
    String? targetVaultId;
    try {
      final existing = await listVaults();
      final safeOrigId = origHeader.vaultId;
      final hasValidOrigId = _safeVaultIdRegex.hasMatch(safeOrigId);
      final idConflict = existing.any((v) => v.id == safeOrigId);
      final shouldPreserveId =
          preserveVaultId && hasValidOrigId && !idConflict;

      final resolvedVaultId = shouldPreserveId ? safeOrigId : _uuid.v4();
      targetVaultId = resolvedVaultId;
      final dir = await _vaultsDir();
      final dbPath = _dbPathForVault(dir, resolvedVaultId);
      final headerPath = _headerFilePathFromDbPath(dbPath);
      final name = (overrideName != null && overrideName.trim().isNotEmpty)
          ? overrideName.trim()
          : origHeader.vaultName;

      final VaultHeader targetHeader;
      final VaultData targetData;
      final now = DateTime.now().toUtc();

      final attMetaById = <String, ({String itemId, VaultAttachment meta})>{};
      for (final item in origData.items) {
        for (final att in item.attachments) {
          attMetaById[att.id] = (itemId: item.id, meta: att);
        }
      }
      for (final attId in restoredAttachments.keys) {
        if (!attMetaById.containsKey(attId)) {
          throw VaultDecryptionException('备份包含未被引用的附件数据: $attId');
        }
      }

      if (shouldPreserveId) {
        final renamedHeader = origHeader.copyWith(vaultName: name);
        targetHeader =
            renamedHeader.formatVersion < VaultHeader.currentFormatVersion
                ? await VaultCrypto.rewrapHeaderWithNewPassword(
                    currentHeader: renamedHeader,
                    dek: dek,
                    newMasterPassword: masterPassword,
                    useIsolate: true,
                  )
                : renamedHeader;
        targetData = origData.copyWith(
          schemaVersion: SqlcipherVaultStore.currentSchemaVersion,
        );
        if (!attachmentsAlreadyVerified) {
          for (final entry in restoredAttachments.entries) {
            final ref = attMetaById[entry.key]!;
            await AttachmentStore.verifyEncryptedBytes(
              vpaBytes: entry.value,
              vaultId: resolvedVaultId,
              itemId: ref.itemId,
              attachment: ref.meta,
              dek: dek,
            );
          }
        }
        for (final entry in restoredAttachments.entries) {
          final f = await _attachmentStore.attachmentFile(
            resolvedVaultId,
            entry.key,
          );
          final tmp = File('${f.path}.tmp');
          await tmp.writeAsBytes(entry.value, flush: true);
          if (await f.exists()) await f.delete();
          await tmp.rename(f.path);
        }
      } else {
        final newHeader = origHeader.copyWith(
          vaultId: resolvedVaultId,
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
                // Decrypt & re-bind AAD to resolvedVaultId purely in memory to
                // avoid colliding with any existing local vault sharing safeOrigId.
                final plain = await AttachmentStore.decryptFromVpaBytes(
                  vpaBytes: vpaBytes,
                  vaultId: safeOrigId,
                  itemId: item.id,
                  attachment: att,
                  dek: dek,
                );
                try {
                  final reEncrypted = await _attachmentStore.encryptBytes(
                    vaultId: resolvedVaultId,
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
              } else {
                updatedAtts.add(att);
              }
            }
            nextAtts = updatedAtts;
          }
          remappedItems.add(
            item.copyWith(vaultId: resolvedVaultId, attachments: nextAtts),
          );
        }
        targetData = origData.copyWith(
          vaultId: resolvedVaultId,
          schemaVersion: SqlcipherVaultStore.currentSchemaVersion,
          items: remappedItems,
          updatedAt: now,
        );
      }

      final aadHash =
          await SqlcipherVaultStore.computeHeaderAadSha256(targetHeader);
      closeVaultStore(resolvedVaultId);
      final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
      try {
        store.replaceAllItems(targetData, headerAadSha256: aadHash);
        await _writeHeaderFile(File(headerPath), targetHeader);
        _openStores[resolvedVaultId] = store;
      } catch (_) {
        store.close();
        rethrow;
      }

      final summary = VaultSummary(
        id: resolvedVaultId,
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
    } catch (_) {
      if (targetVaultId != null) {
        closeVaultStore(targetVaultId);
      }
      VaultCrypto.zeroize(dek);
      rethrow;
    }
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
    if (!_safeVaultIdRegex.hasMatch(vaultId)) {
      throw ArgumentError.value(vaultId, 'vaultId', 'Invalid vault ID');
    }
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

    await _attachmentStore.deleteVaultAttachments(vaultId);

    await _keyStore.deleteDek(vaultId);
    await _keyStore.deletePinEnvelope(vaultId);
    await PlatformBridge.deleteHardwareKey(vaultId);
    await _keyStore.deleteWebDavConfig(vaultId);
    await _saveVaultIndex(list.where((v) => v.id != vaultId).toList());
  }
}
