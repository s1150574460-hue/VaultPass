import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:sqlite3/sqlite3.dart';

import '../crypto/vault_crypto.dart';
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
      db.execute("PRAGMA cipher = 'sqlcipher';");
      db.execute('PRAGMA legacy = 4;');
      db.execute('PRAGMA hexkey = "$hexKey";');

      // Force page 1 decryption/verification immediately.
      try {
        db.select('SELECT count(*) FROM sqlite_master;');
      } on SqliteException {
        throw VaultDecryptionException('主密码错误或保险库数据库已损坏');
      }

      db.execute('PRAGMA busy_timeout = 5000;');
      db.execute('PRAGMA journal_mode = WAL;');
      db.execute('PRAGMA synchronous = NORMAL;');
      db.execute('PRAGMA foreign_keys = ON;');

      final store = SqlcipherVaultStore._(db, dbPath);
      store._ensureSchema();
      return store;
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
    _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_category ON items(category);',
    );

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
      } catch (_) {}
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

  void storeHeaderAadHash(String sha256Hex) {
    setMeta('header_aad_sha256', sha256Hex);
  }

  void verifyHeaderAadHash(String expectedSha256Hex) {
    final stored = getMeta('header_aad_sha256');
    if (stored != null && stored.isNotEmpty && stored != expectedSha256Hex) {
      throw VaultDecryptionException('保险库头部参数与加密数据库不匹配，可能已被篡改');
    }
  }

  VaultData loadVaultData({required String vaultId}) {
    _checkOpen();
    final metaUpdatedAtRaw = getMeta('updated_at');
    final schemaVersion =
        int.tryParse(getMeta('schema_version') ?? '') ?? 1;
    final rows = _db.select(
      'SELECT * FROM items ORDER BY updated_at DESC;',
    );

    final items = rows.map(_rowToItem).toList();
    final updatedAt = (metaUpdatedAtRaw != null
            ? DateTime.tryParse(metaUpdatedAtRaw)?.toUtc()
            : null) ??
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

  void replaceAllItems(VaultData data, {String? headerAadSha256}) {
    _runInTransaction(() {
      _db.execute('DELETE FROM items;');
      _db.execute('DELETE FROM items_fts;');
      for (final item in data.items) {
        _insertItemRow(item);
        _insertFtsRow(item);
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
      _db.execute('DELETE FROM items_fts WHERE item_id = ?;', [item.id]);
      _insertFtsRow(item);
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
    });
  }

  void upsertItemsBatch(List<VaultItem> items, DateTime vaultUpdatedAt) {
    if (items.isEmpty) return;
    _runInTransaction(() {
      for (final item in items) {
        _insertItemRow(item);
        _db.execute('DELETE FROM items_fts WHERE item_id = ?;', [item.id]);
        _insertFtsRow(item);
      }
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
    });
  }

  void deleteItemPermanently(String itemId, DateTime vaultUpdatedAt) {
    _runInTransaction(() {
      _db.execute('DELETE FROM items WHERE id = ?;', [itemId]);
      _db.execute('DELETE FROM items_fts WHERE item_id = ?;', [itemId]);
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
    });
  }

  void deleteItemsPermanently(List<String> itemIds, DateTime vaultUpdatedAt) {
    if (itemIds.isEmpty) return;
    _runInTransaction(() {
      for (final id in itemIds) {
        _db.execute('DELETE FROM items WHERE id = ?;', [id]);
        _db.execute('DELETE FROM items_fts WHERE item_id = ?;', [id]);
      }
      setMeta('updated_at', vaultUpdatedAt.toUtc().toIso8601String());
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
      } catch (_) {
        // Fallback to substring scan below if FTS syntax cannot parse token.
      }
    }

    // 2. Substring match on non-sensitive text columns in C-level SQLite
    // (handles infix ASCII, CJK 1-char queries, emails/URLs with '@' or '.').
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
    _db.execute(
      '''
      INSERT OR REPLACE INTO items (
        id, vault_id, category, title, subtitle,
        tags_json, fields_json, password_history_json,
        attachments_json, field_hlcs_json, item_hlc,
        icon_name, is_favorite, is_archived,
        deleted_at, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
      ''',
      [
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
      ],
    );
  }

  void _insertFtsRow(VaultItem item) {
    final publicFields = item.fields
        .where((f) => !f.isSensitive && f.value.trim().isNotEmpty)
        .map((f) => f.value.trim())
        .join(' ');
    _db.execute(
      '''
      INSERT INTO items_fts (
        item_id, title, subtitle, tags_text, public_fields_text
      ) VALUES (?, ?, ?, ?, ?);
      ''',
      [
        item.id,
        item.title,
        item.subtitle,
        item.tags.join(' '),
        publicFields,
      ],
    );
  }

  VaultItem _rowToItem(Row row) {
    final fieldsRaw =
        jsonDecode(row['fields_json'] as String? ?? '[]') as List<dynamic>;
    final tagsRaw =
        jsonDecode(row['tags_json'] as String? ?? '[]') as List<dynamic>;
    final historyRaw =
        jsonDecode(row['password_history_json'] as String? ?? '[]')
            as List<dynamic>;
    final attachmentsRaw =
        jsonDecode(row['attachments_json'] as String? ?? '[]') as List<dynamic>;
    final fieldHlcsRaw =
        jsonDecode(row['field_hlcs_json'] as String? ?? '{}') as Map<String, dynamic>;
    final itemHlc = row['item_hlc'] as String? ?? '';
    final deletedRaw = row['deleted_at'] as String?;

    return VaultItem(
      id: row['id'] as String? ?? '',
      vaultId: row['vault_id'] as String? ?? '',
      category: ItemCategory.fromId(row['category'] as String?),
      title: row['title'] as String? ?? '',
      subtitle: row['subtitle'] as String? ?? '',
      fields: fieldsRaw
          .map((e) => ItemField.fromJson(e as Map<String, dynamic>))
          .toList(),
      tags: tagsRaw.map((e) => e.toString()).toList(),
      isFavorite: (row['is_favorite'] as int? ?? 0) == 1,
      isArchived: (row['is_archived'] as int? ?? 0) == 1,
      deletedAt: deletedRaw == null ? null : DateTime.tryParse(deletedRaw)?.toUtc(),
      createdAt:
          DateTime.tryParse(row['created_at'] as String? ?? '')?.toUtc() ??
              DateTime.now().toUtc(),
      updatedAt:
          DateTime.tryParse(row['updated_at'] as String? ?? '')?.toUtc() ??
              DateTime.now().toUtc(),
      passwordHistory: historyRaw
          .map(
            (e) => PasswordHistoryEntry.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      attachments: attachmentsRaw
          .map((e) => VaultAttachment.fromJson(e as Map<String, dynamic>))
          .toList(),
      itemHlc: itemHlc,
      fieldHlcs: fieldHlcsRaw.map((k, v) => MapEntry(k, v.toString())),
      iconName: row['icon_name'] as String?,
    );
  }

  void close() {
    if (_closed) return;
    _closed = true;
    try {
      _db.execute('PRAGMA wal_checkpoint(TRUNCATE);');
    } catch (_) {}
    _db.close();
  }
}
