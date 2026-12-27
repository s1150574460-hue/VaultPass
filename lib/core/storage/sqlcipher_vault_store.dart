import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:sqlite3/sqlite3.dart';

import '../crypto/vault_crypto.dart';
import '../diagnostics/app_diagnostics.dart';
import '../models/vault_models.dart';

/// Encrypted local vault storage backed by SQLite3MultipleCiphers (SQLCipher mode)
/// with FTS5 full-text search over non-sensitive item metadata.
class SqlcipherVaultStore {
  SqlcipherVaultStore._(this._db, this.dbPath);

  final Database _db;
  final String dbPath;
  bool _closed = false;

  static const int currentSchemaVersion = 2;
  static final RegExp _whitespaceRegex = RegExp(r'\s+');
  static final RegExp _ftsWordRegex =
      RegExp(r'^[\p{L}\p{N}_]+$', unicode: true);

  bool get isClosed => _closed;

  static String toHex(Uint8List bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Future<String> computeHeaderAadSha256(VaultHeader header) async {
    final digest = await Sha256().hash(header.toAadBytes());
    return toHex(Uint8List.fromList(digest.bytes));
  }

  /// Opens (or creates) a SQLCipher-encrypted database using the 32-byte raw [dek].
  /// Throws [VaultDecryptionException] if the key is invalid or the DB is corrupted.
  static SqlcipherVaultStore open({
    required String dbPath,
    required Uint8List dek,
  }) {
    if (dek.length != 32) {
      throw VaultDecryptionException('无效的数据加密密钥长度');
    }

    final db = sqlite3.open(dbPath);
    try {
      final hexKey = toHex(dek);
      try {
        db.execute("PRAGMA cipher = 'sqlcipher';");
        db.execute('PRAGMA legacy = 4;');
        db.execute('PRAGMA hexkey = "$hexKey";');
      } on SqliteException {
        throw VaultDecryptionException('初始化加密数据库密钥失败');
      }

      // Force page 1 decryption/verification immediately.
      try {
        db.select('SELECT count(*) FROM sqlite_master;');
      } on SqliteException {
        throw VaultDecryptionException('无法打开保险库数据库，文件可能已损坏或密钥不匹配');
      }

      db.execute('PRAGMA busy_timeout = 5000;');
      db.execute('PRAGMA journal_mode = WAL;');
      db.execute('PRAGMA synchronous = NORMAL;');
      db.execute('PRAGMA foreign_keys = ON;');
      db.execute('PRAGMA temp_store = MEMORY;');
      db.execute('PRAGMA cache_size = -4000;');

      final store = SqlcipherVaultStore._(db, dbPath);
      store._ensureSchema();
      return store;
    } on SqliteException {
      db.close();
      throw VaultDecryptionException('打开加密数据库失败');
    } catch (e) {
      db.close();
      if (e is VaultDecryptionException) rethrow;
      throw VaultDecryptionException('打开加密数据库失败: $e');
    }
  }

  void _ensureSchema() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS vault_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS items (
        id TEXT PRIMARY KEY,
        vault_id TEXT NOT NULL,
        category TEXT NOT NULL,
        title TEXT NOT NULL,
        subtitle TEXT NOT NULL DEFAULT '',
        tags_json TEXT NOT NULL DEFAULT '[]',
        fields_json TEXT NOT NULL DEFAULT '[]',
        password_history_json TEXT NOT NULL DEFAULT '[]',
        attachments_json TEXT NOT NULL DEFAULT '[]',
        field_hlcs_json TEXT NOT NULL DEFAULT '{}',
        item_hlc TEXT NOT NULL DEFAULT '',
        icon_name TEXT,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        is_archived INTEGER NOT NULL DEFAULT 0,
        deleted_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    ''');

    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_updated ON items(updated_at DESC);',
    );
    _db.execute('DROP INDEX IF EXISTS idx_items_category;');

    _db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS items_fts USING fts5(
        item_id UNINDEXED,
        title,
        subtitle,
        tags_text,
        public_fields_text,
        tokenize = 'unicode61'
      );
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS items_fts_map (
        item_id TEXT PRIMARY KEY,
        fts_rowid INTEGER NOT NULL
      );
    ''');
    _backfillFtsMapIfNeeded();
  }

  void _backfillFtsMapIfNeeded() {
    try {
      final mapCount =
          (_db.select('SELECT count(*) AS c FROM items_fts_map;').first['c']
                  as int?) ??
              0;
      if (mapCount > 0) return;
      final itemCount =
          (_db.select('SELECT count(*) AS c FROM items;').first['c'] as int?) ??
              0;
      if (itemCount == 0) return;
      _db.execute(
        'INSERT OR REPLACE INTO items_fts_map (item_id, fts_rowid) '
        'SELECT item_id, rowid FROM items_fts WHERE item_id IS NOT NULL;',
      );
    } on SqliteException {
      // Tolerate intentionally corrupted items_fts tables in defensive tests.
    }
  }

  void _checkOpen() {
    if (_closed) {
      throw StateError('SqlcipherVaultStore has been closed: $dbPath');
    }
  }

  void _runInTransaction(void Function() action) {
    _checkOpen();
    _db.execute('BEGIN IMMEDIATE;');
    try {
      action();
      _db.execute('COMMIT;');
    } catch (_) {
      try {
        _db.execute('ROLLBACK;');
      } on SqliteException catch (e) {
        AppDiagnostics.record(
          'storage.sqlcipher',
          'Transaction rollback failed',
          error: e,
        );
      }
      rethrow;
    }
  }

  String? getMeta(String key) {
    _checkOpen();
    final rows = _db.select(
      'SELECT value FROM vault_meta WHERE key = ? LIMIT 1;',
      [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  void setMeta(String key, String value) {
    _checkOpen();
    _db.execute(
      'INSERT OR REPLACE INTO vault_meta (key, value) VALUES (?, ?);',
      [key, value],
    );
  }

  void deleteMeta(String key) {
    _checkOpen();
    _db.execute(
      'DELETE FROM vault_meta WHERE key = ?;',
      [key],
    );
  }

  void storeHeaderAadHash(String sha256Hex) {
    setMeta('header_aad_sha256', sha256Hex);
  }

  /// Crash-safe two-phase header AAD transition: preserves the previous hash
  /// as `prev_header_aad_sha256` until `.vph` is atomically renamed on disk.
  void beginHeaderAadTransition(String nextSha256Hex) {
    _runInTransaction(() {
      final current = getMeta('header_aad_sha256');
      if (current != null && current.isNotEmpty && current != nextSha256Hex) {
        setMeta('prev_header_aad_sha256', current);
      }
      setMeta('header_aad_sha256', nextSha256Hex);
    });
  }

  void commitHeaderAadTransition() {
    deleteMeta('prev_header_aad_sha256');
  }

  void rollbackHeaderAadTransition() {
    _runInTransaction(() {
      final prev = getMeta('prev_header_aad_sha256');
      if (prev != null && prev.isNotEmpty) {
        setMeta('header_aad_sha256', prev);
      }
      deleteMeta('prev_header_aad_sha256');
    });
  }

  void verifyHeaderAadHash(String expectedSha256Hex) {
    final stored = getMeta('header_aad_sha256');
    if (stored != null && stored.isNotEmpty && stored == expectedSha256Hex) {
      if (getMeta('prev_header_aad_sha256') != null) {
        deleteMeta('prev_header_aad_sha256');
      }
      return;
    }
    final prev = getMeta('prev_header_aad_sha256');
    if (prev != null && prev.isNotEmpty && prev == expectedSha256Hex) {
      AppDiagnostics.record(
        'storage.sqlcipher',
        'Recovered interrupted .vph header transition via prev_header_aad_sha256',
        level: AppDiagnosticLevel.warning,
      );
      _runInTransaction(() {
        setMeta('header_aad_sha256', expectedSha256Hex);
        deleteMeta('prev_header_aad_sha256');
      });
      return;
    }
    AppDiagnostics.record(
      'storage.sqlcipher',
      stored == null || stored.isEmpty
          ? 'Missing header_aad_sha256 metadata in SQLCipher vault'
          : 'Header AAD hash mismatch in SQLCipher vault',
      level: AppDiagnosticLevel.error,
    );
    throw VaultDecryptionException('保险库头部参数与加密数据库不匹配，可能已被篡改');
  }

  VaultData loadVaultData({required String vaultId}) {
    _checkOpen();
    final rows = _db.select(
      'SELECT * FROM items ORDER BY updated_at DESC;',
    );
    final schemaRaw = getMeta('schema_version');
    final int schemaVersion;
    if (schemaRaw != null && schemaRaw.isNotEmpty) {
      final parsedSchema = int.tryParse(schemaRaw);
      if (parsedSchema == null || parsedSchema < 1) {
        AppDiagnostics.record(
          'storage.sqlcipher',
          'Corrupted schema_version metadata',
          level: AppDiagnosticLevel.error,
        );
        throw VaultDecryptionException('数据库 schema_version 元数据已损坏');
      }
      if (parsedSchema > currentSchemaVersion) {
        AppDiagnostics.record(
          'storage.sqlcipher',
          'Unsupported newer database schema_version: $parsedSchema',
          level: AppDiagnosticLevel.error,
        );
        throw VaultDecryptionException(
          '该保险库由更新版本的 VaultPass 创建（数据库版本 v$parsedSchema），请升级应用后再打开',
        );
      }
      schemaVersion = parsedSchema;
    } else if (rows.isNotEmpty) {
      AppDiagnostics.record(
        'storage.sqlcipher',
        'Missing schema_version metadata in non-empty database',
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('数据库缺少 schema_version 元数据');
    } else {
      schemaVersion = currentSchemaVersion;
    }

    final metaUpdatedAtRaw = getMeta('updated_at');
    final DateTime? parsedMetaUpdatedAt;
    if (metaUpdatedAtRaw != null && metaUpdatedAtRaw.isNotEmpty) {
      parsedMetaUpdatedAt = DateTime.tryParse(metaUpdatedAtRaw)?.toUtc();
      if (parsedMetaUpdatedAt == null) {
        AppDiagnostics.record(
          'storage.sqlcipher',
          'Corrupted updated_at metadata',
          level: AppDiagnosticLevel.error,
        );
        throw VaultDecryptionException('数据库 updated_at 元数据已损坏');
      }
    } else {
      parsedMetaUpdatedAt = null;
    }

    final items = rows.map(_rowToItem).toList();
    final updatedAt = parsedMetaUpdatedAt ??
        (items.isNotEmpty
            ? items
                .map((i) => i.updatedAt)
                .reduce((a, b) => a.isAfter(b) ? a : b)
            : DateTime.now().toUtc());

    return VaultData(
      vaultId: vaultId,
      schemaVersion: schemaVersion,
      items: items,
      updatedAt: updatedAt,
    );
  }

  static const String _insertItemSql = '''
      INSERT OR REPLACE INTO items (
        id, vault_id, category, title, subtitle,
        tags_json, fields_json, password_history_json,
        attachments_json, field_hlcs_json, item_hlc,
        icon_name, is_favorite, is_archived,
        deleted_at, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''';

  static const String _insertFtsSql = '''
      INSERT INTO items_fts (
        item_id, title, subtitle, tags_text, public_fields_text
      ) VALUES (?, ?, ?, ?, ?);
      ''';

  static List<Object?> _itemRowParams(VaultItem item) => [
        item.id,
        item.vaultId,
        item.category.id,
        item.title,
        item.subtitle,
        jsonEncode(item.tags),
        jsonEncode(item.fields.map((f) => f.toJson()).toList()),
        jsonEncode(item.passwordHistory.map((h) => h.toJson()).toList()),
        jsonEncode(item.attachments.map((a) => a.toJson()).toList()),
        jsonEncode(item.fieldHlcs),
        item.itemHlc,
        item.iconName,
        item.isFavorite ? 1 : 0,
        item.isArchived ? 1 : 0,
        item.deletedAt?.toUtc().toIso8601String(),
        item.createdAt.toUtc().toIso8601String(),
        item.updatedAt.toUtc().toIso8601String(),
      ];

  static List<Object?> _ftsRowParams(VaultItem item) {
    final sb = StringBuffer();
    for (final f in item.fields) {
      if (f.isSensitive) continue;
      final v = f.value.trim();
      if (v.isEmpty) continue;
      if (sb.isNotEmpty) sb.write(' ');
      sb.write(v);
    }
    return [
      item.id,
      item.title,
      item.subtitle,
      item.tags.join(' '),
      sb.toString(),
    ];
  }

  void _deleteFtsById(String itemId) {
    final rows = _db.select(
      'SELECT fts_rowid FROM items_fts_map WHERE item_id = ? LIMIT 1;',
      [itemId],
    );
    if (rows.isNotEmpty) {
      final rowid = rows.first['fts_rowid'];
      _db.execute('DELETE FROM items_fts WHERE rowid = ?;', [rowid]);
      _db.execute('DELETE FROM items_fts_map WHERE item_id = ?;', [itemId]);
    } else {
      _db.execute('DELETE FROM items_fts WHERE item_id = ?;', [itemId]);
    }
  }

  void _deleteFtsByIdsChunked(List<String> ids) {
    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final end = (i + chunkSize > ids.length) ? ids.length : i + chunkSize;
      final chunk = ids.sublist(i, end);
      final placeholders = List.filled(chunk.length, '?').join(',');
      final mappedRows = _db.select(
        'SELECT item_id, fts_rowid FROM items_fts_map WHERE item_id IN ($placeholders);',
        chunk,
      );
      if (mappedRows.isNotEmpty) {
        final rowids =
            mappedRows.map((r) => r['fts_rowid']).toList(growable: false);
        final rowPlaceholders = List.filled(rowids.length, '?').join(',');
        _db.execute(
          'DELETE FROM items_fts WHERE rowid IN ($rowPlaceholders);',
          rowids,
        );
        _db.execute(
          'DELETE FROM items_fts_map WHERE item_id IN ($placeholders);',
          chunk,
        );
      }
      if (mappedRows.length < chunk.length) {
        final mappedSet =
            mappedRows.map((r) => r['item_id'] as String).toSet();
        final unmapped =
            chunk.where((id) => !mappedSet.contains(id)).toList(growable: false);
        if (unmapped.isNotEmpty) {
          final unmappedPlaceholders =
              List.filled(unmapped.length, '?').join(',');
          _db.execute(
            'DELETE FROM items_fts WHERE item_id IN ($unmappedPlaceholders);',
            unmapped,
          );
        }
      }
    }
  }

  void replaceAllItems(VaultData data, {String? headerAadSha256}) {
    _runInTransaction(() {
      _db.execute('DELETE FROM items;');
      _db.execute('DELETE FROM items_fts;');
      _db.execute('DELETE FROM items_fts_map;');
      if (data.items.isNotEmpty) {
        final deduped = <String, VaultItem>{};
        for (final item in data.items) {
          deduped[item.id] = item;
        }
        final itemStmt = _db.prepare(_insertItemSql);
        final ftsStmt = _db.prepare(_insertFtsSql);
        final mapStmt = _db.prepare(
          'INSERT OR REPLACE INTO items_fts_map (item_id, fts_rowid) VALUES (?, ?);',
        );
        try {
          for (final item in deduped.values) {
            itemStmt.execute(_itemRowParams(item));
            ftsStmt.execute(_ftsRowParams(item));
            mapStmt.execute([item.id, _db.lastInsertRowId]);
          }
        } finally {
          itemStmt.close();
          ftsStmt.close();
          mapStmt.close();
        }
      }
      setMeta('schema_version', currentSchemaVersion.toString());
      setMeta('vault_id', data.vaultId);
      setMeta('updated_at', data.updatedAt.toUtc().toIso8601String());
      if (headerAadSha256 != null) {
        setMeta('header_aad_sha256', headerAadSha256);
      }
    });
  }

  void upsertItem(VaultItem item, DateTime vaultUpdatedAt) {
    _runInTransaction(() {
      _insertItemRow(item);
      _deleteFtsById(item.id);
      _insertFtsRow(item);
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
    });
  }

  void upsertItemsBatch(List<VaultItem> items, DateTime vaultUpdatedAt) {
    if (items.isEmpty) return;
    _runInTransaction(() {
      final deduped = <String, VaultItem>{};
      for (final item in items) {
        deduped[item.id] = item;
      }
      final uniqueItems = deduped.values.toList(growable: false);
      _deleteFtsByIdsChunked(deduped.keys.toList(growable: false));
      final itemStmt = _db.prepare(_insertItemSql);
      final ftsStmt = _db.prepare(_insertFtsSql);
      final mapStmt = _db.prepare(
        'INSERT OR REPLACE INTO items_fts_map (item_id, fts_rowid) VALUES (?, ?);',
      );
      try {
        for (final item in uniqueItems) {
          itemStmt.execute(_itemRowParams(item));
          ftsStmt.execute(_ftsRowParams(item));
          mapStmt.execute([item.id, _db.lastInsertRowId]);
        }
      } finally {
        itemStmt.close();
        ftsStmt.close();
        mapStmt.close();
      }
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
    });
  }

  void deleteItemPermanently(
    String itemId,
    DateTime vaultUpdatedAt, {
    String? purgedJsonToSave,
  }) {
    _runInTransaction(() {
      _db.execute('DELETE FROM items WHERE id = ?;', [itemId]);
      _deleteFtsById(itemId);
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
      if (purgedJsonToSave != null) {
        if (purgedJsonToSave.isEmpty) {
          deleteMeta('purged_items_v1');
        } else {
          setMeta('purged_items_v1', purgedJsonToSave);
        }
      }
    });
  }

  void deleteItemsPermanently(
    List<String> itemIds,
    DateTime vaultUpdatedAt, {
    String? purgedJsonToSave,
  }) {
    if (itemIds.isEmpty) return;
    _runInTransaction(() {
      const chunkSize = 400;
      for (var i = 0; i < itemIds.length; i += chunkSize) {
        final end =
            (i + chunkSize > itemIds.length) ? itemIds.length : i + chunkSize;
        final chunk = itemIds.sublist(i, end);
        final placeholders = List.filled(chunk.length, '?').join(',');
        _db.execute(
          'DELETE FROM items WHERE id IN ($placeholders);',
          chunk,
        );
      }
      _deleteFtsByIdsChunked(itemIds);
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
      if (purgedJsonToSave != null) {
        if (purgedJsonToSave.isEmpty) {
          deleteMeta('purged_items_v1');
        } else {
          setMeta('purged_items_v1', purgedJsonToSave);
        }
      }
    });
  }

  /// Searches items via SQLite FTS5 & case-insensitive Unicode substring matching
  /// over non-sensitive fields only (passwords/TOTP secrets are excluded).
  Set<String> searchItemIds(String query) {
    _checkOpen();
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return const {};

    final tokens = trimmed
        .split(_whitespaceRegex)
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return const {};

    final resultIds = <String>{};

    // 1. Fast FTS5 prefix match when tokens form valid unicode61 words.
    final ftsTokens = <String>[];
    for (final tok in tokens) {
      final clean = tok.replaceAll('"', '');
      if (clean.length >= 2 && _ftsWordRegex.hasMatch(clean)) {
        ftsTokens.add('"$clean"*');
      }
    }
    if (ftsTokens.length == tokens.length && ftsTokens.isNotEmpty) {
      try {
        final rows = _db.select(
          'SELECT item_id FROM items_fts WHERE items_fts MATCH ?;',
          [ftsTokens.join(' ')],
        );
        for (final row in rows) {
          final id = row['item_id'] as String?;
          if (id != null) resultIds.add(id);
        }
      } on SqliteException catch (e) {
        AppDiagnostics.record(
          'storage.sqlcipher',
          'FTS5 MATCH failed, falling back to substring scan',
          error: e,
        );
      }
    }

    // 2. Always union C-level substring matches on non-sensitive text columns
    // so infix / CJK substring hits (e.g. "中国招商银行" for query "招商", or
    // "mygithub" for "github") are never omitted when another item matched by prefix.
    final whereClauses = <String>[];
    final args = <Object?>[];
    const combinedExpr =
        "LOWER(title || ' ' || subtitle || ' ' || tags_text || ' ' || public_fields_text)";
    for (final tok in tokens) {
      whereClauses.add('INSTR($combinedExpr, ?) > 0');
      args.add(tok);
    }
    final subRows = _db.select(
      'SELECT item_id FROM items_fts WHERE ${whereClauses.join(' AND ')};',
      args,
    );
    for (final row in subRows) {
      final id = row['item_id'] as String?;
      if (id != null) resultIds.add(id);
    }
    return resultIds;
  }

  void _insertItemRow(VaultItem item) {
    _db.execute(_insertItemSql, _itemRowParams(item));
  }

  void _insertFtsRow(VaultItem item) {
    _db.execute(_insertFtsSql, _ftsRowParams(item));
    _db.execute(
      'INSERT OR REPLACE INTO items_fts_map (item_id, fts_rowid) VALUES (?, ?);',
      [item.id, _db.lastInsertRowId],
    );
  }

  VaultItem _rowToItem(Row row) {
    final id = row['id'];
    final vaultId = row['vault_id'];
    if (id is! String || id.isEmpty || vaultId is! String || vaultId.isEmpty) {
      AppDiagnostics.record(
        'storage.sqlcipher',
        'Database row missing valid id or vault_id',
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('数据库条目缺少有效的 id 或 vault_id');
    }

    final createdRaw = row['created_at'];
    final updatedRaw = row['updated_at'];
    final createdAt =
        createdRaw is String ? DateTime.tryParse(createdRaw)?.toUtc() : null;
    final updatedAt =
        updatedRaw is String ? DateTime.tryParse(updatedRaw)?.toUtc() : null;
    if (createdAt == null || updatedAt == null) {
      AppDiagnostics.record(
        'storage.sqlcipher',
        'Database row has invalid created_at or updated_at timestamp',
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('数据库条目时间戳已损坏');
    }

    final deletedRaw = row['deleted_at'];
    DateTime? deletedAt;
    if (deletedRaw != null) {
      if (deletedRaw is! String) {
        throw VaultDecryptionException('数据库条目删除时间格式无效');
      }
      if (deletedRaw.isNotEmpty) {
        deletedAt = DateTime.tryParse(deletedRaw)?.toUtc();
        if (deletedAt == null) {
          throw VaultDecryptionException('数据库条目删除时间已损坏');
        }
      }
    }

    try {
      final fieldsStr = row['fields_json'] as String? ?? '[]';
      final tagsStr = row['tags_json'] as String? ?? '[]';
      final historyStr = row['password_history_json'] as String? ?? '[]';
      final attachmentsStr = row['attachments_json'] as String? ?? '[]';
      final fieldHlcsStr = row['field_hlcs_json'] as String? ?? '{}';

      final fieldsRaw = fieldsStr == '[]'
          ? const <dynamic>[]
          : jsonDecode(fieldsStr) as List<dynamic>;
      final tagsRaw = tagsStr == '[]'
          ? const <dynamic>[]
          : jsonDecode(tagsStr) as List<dynamic>;
      final historyRaw = historyStr == '[]'
          ? const <dynamic>[]
          : jsonDecode(historyStr) as List<dynamic>;
      final attachmentsRaw = attachmentsStr == '[]'
          ? const <dynamic>[]
          : jsonDecode(attachmentsStr) as List<dynamic>;
      final fieldHlcsRaw = fieldHlcsStr == '{}'
          ? const <String, dynamic>{}
          : jsonDecode(fieldHlcsStr) as Map<String, dynamic>;
      final itemHlc = row['item_hlc'] as String? ?? '';

      return VaultItem(
        id: id,
        vaultId: vaultId,
        category: ItemCategory.fromId(row['category'] as String?),
        title: row['title'] as String? ?? '',
        subtitle: row['subtitle'] as String? ?? '',
        fields: fieldsRaw.isEmpty
            ? const <ItemField>[]
            : fieldsRaw
                .map((e) => ItemField.fromJson(e as Map<String, dynamic>))
                .toList(),
        tags: tagsRaw.isEmpty
            ? const <String>[]
            : tagsRaw.map((e) => e.toString()).toList(),
        isFavorite: (row['is_favorite'] as int? ?? 0) == 1,
        isArchived: (row['is_archived'] as int? ?? 0) == 1,
        deletedAt: deletedAt,
        createdAt: createdAt,
        updatedAt: updatedAt,
        passwordHistory: historyRaw.isEmpty
            ? const <PasswordHistoryEntry>[]
            : historyRaw
                .map(
                  (e) =>
                      PasswordHistoryEntry.fromJson(e as Map<String, dynamic>),
                )
                .toList(),
        attachments: attachmentsRaw.isEmpty
            ? const <VaultAttachment>[]
            : attachmentsRaw
                .map((e) => VaultAttachment.fromJson(e as Map<String, dynamic>))
                .toList(),
        itemHlc: itemHlc,
        fieldHlcs: fieldHlcsRaw.isEmpty
            ? const <String, String>{}
            : fieldHlcsRaw.map((k, v) => MapEntry(k, v.toString())),
        iconName: row['icon_name'] as String?,
      );
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'storage.sqlcipher',
        'Corrupted JSON column in items table',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('数据库条目内容损坏');
    } on TypeError catch (e) {
      AppDiagnostics.record(
        'storage.sqlcipher',
        'Invalid column/JSON structure in items table',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      throw VaultDecryptionException('数据库条目内容损坏');
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    try {
      _db.execute('PRAGMA wal_checkpoint(TRUNCATE);');
    } on SqliteException catch (e) {
      AppDiagnostics.record(
        'storage.sqlcipher',
        'WAL checkpoint on close failed',
        error: e,
      );
    }
    _db.close();
  }
}
