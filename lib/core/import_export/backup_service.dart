import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:uuid/uuid.dart';

import '../diagnostics/app_diagnostics.dart';
import '../models/login_templates.dart';
import '../models/vault_models.dart';

/// Supported export formats for VaultPass vaults.
enum VaultExportFormat {
  vpx(
    'vpx',
    '加密备份 (.vpx)',
    'Argon2id + AES-256-GCM 端到端加密，完整保留全部数据，推荐用于备份与跨设备迁移',
    isEncrypted: true,
  ),
  json(
    'json',
    'JSON 文件 (.json)',
    '结构化明文，完整保留类别、自定义字段、标签与收藏状态',
    isEncrypted: false,
  ),
  csv(
    'csv',
    'CSV 表格 (.csv)',
    '通用明文表格（UTF-8 含 BOM，Excel 可直接打开无乱码），兼容主流密码管理器',
    isEncrypted: false,
  ),
  txt(
    'txt',
    '纯文本 (.txt)',
    '按条目分块排版，便于人工查阅、打印归档或重新导入 VaultPass',
    isEncrypted: false,
  );

  const VaultExportFormat(
    this.extension,
    this.label,
    this.description, {
    required this.isEncrypted,
  });

  final String extension;
  final String label;
  final String description;
  final bool isEncrypted;
}

/// Result of parsing an imported password file.
class VaultImportResult {
  const VaultImportResult({
    required this.items,
    required this.detectedFormat,
    this.skippedCount = 0,
  });

  final List<VaultItem> items;
  final String detectedFormat;
  final int skippedCount;
}

enum _FieldRole {
  username,
  email,
  password,
  url,
  totp,
  note,
  phone,
  cardNumber,
  pin,
  date,
  passkey,
  custom,
}

/// Multi-format import & export service supporting CSV (Tabular & Enpass KV),
/// JSON (VaultPass / Enpass / Bitwarden / Generic), and structured/delimited TXT.
class VaultImportExportService {
  static const int maxImportBytes = 50 * 1024 * 1024;
  static const int maxImportCharacters = 50 * 1024 * 1024;
  static const _uuid = Uuid();
  static const _txtEntrySeparator = '========== [VaultPass Entry] ==========';
  static final RegExp _tagSplitCommaSemi = RegExp(r'[;,]');
  static final RegExp _tagSplitCommaSemiCn = RegExp(r'[;,，]');
  static final RegExp _txtRuleDividerPattern = RegExp(r'^[-=*_]{4,}$');
  static final RegExp _txtItemDividerPattern =
      RegExp(r'^\[(项目|Item)\s*\d+\]$', caseSensitive: false);
  static final RegExp _categoryParenPattern = RegExp(r'\(([a-zA-Z0-9_]+)\)$');

  static void _enforceTextSizeLimit(String text) {
    if (text.length > maxImportCharacters) {
      throw const FormatException('导入文件超过 50 MB 大小上限');
    }
  }

  static const _csvHeaders = [
    'Title',
    'Category',
    'Username',
    'Email',
    'Password',
    'URL',
    'TOTP',
    'Notes',
    'Tags',
  ];

  // ---------------------------------------------------------------------------
  // Text Decoding
  // ---------------------------------------------------------------------------

  /// Decodes raw file bytes with BOM awareness (UTF-8 BOM, UTF-16 LE/BE BOM).
  static String decodeTextBytes(Uint8List bytes) {
    if (bytes.length > maxImportBytes) {
      throw const FormatException('导入文件超过 50 MB 大小上限');
    }
    if (bytes.isEmpty) return '';
    // UTF-8 BOM
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      final slice = bytes.sublist(3);
      try {
        return utf8.decode(slice);
      } on FormatException catch (e) {
        AppDiagnostics.record(
          'import.decode',
          'Non-UTF-8 byte sequence rejected (UTF-8 BOM)',
          error: e,
        );
        throw const FormatException(
          '文件编码不是有效的 UTF-8（可能是 GBK/ANSI），请先将其转换为 UTF-8 后再导入',
        );
      }
    }
    // UTF-16 LE BOM
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      final count = (bytes.length - 2) ~/ 2;
      final codeUnits = Uint16List(count);
      for (var j = 0, i = 2; j < count; j++, i += 2) {
        codeUnits[j] = bytes[i] | (bytes[i + 1] << 8);
      }
      return String.fromCharCodes(codeUnits);
    }
    // UTF-16 BE BOM
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      final count = (bytes.length - 2) ~/ 2;
      final codeUnits = Uint16List(count);
      for (var j = 0, i = 2; j < count; j++, i += 2) {
        codeUnits[j] = (bytes[i] << 8) | bytes[i + 1];
      }
      return String.fromCharCodes(codeUnits);
    }
    try {
      return utf8.decode(bytes);
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'import.decode',
        'Non-UTF-8 byte sequence rejected',
        error: e,
      );
      throw const FormatException(
        '文件编码不是有效的 UTF-8（可能是 GBK/ANSI），请先将其转换为 UTF-8 后再导入',
      );
    }
  }

  static String _normalizeText(String raw) {
    var text = raw;
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1);
    }
    return text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }

  // ---------------------------------------------------------------------------
  // Export Methods
  // ---------------------------------------------------------------------------

  static String _escapeCsvFormula(String value) {
    if (value.isEmpty) return value;
    final first = value.codeUnitAt(0);
    if (first == 0x3D /* = */ ||
        first == 0x2B /* + */ ||
        first == 0x2D /* - */ ||
        first == 0x40 /* @ */ ||
        first == 0x09 /* \t */ ||
        first == 0x0D /* \r */) {
      return "'$value";
    }
    return value;
  }

  /// Exports active (non-deleted) items to CSV.
  static String exportToCsv(List<VaultItem> items, {bool includeBom = false}) {
    final active = items.where((i) => !i.isDeleted).toList();
    final rows = <List<dynamic>>[_csvHeaders];

    for (final item in active) {
      final usedFields = <ItemField>{};

      final usernameField = item.fields
          .where(
            (f) =>
                f.value.trim().isNotEmpty &&
                (f.id == 'username' ||
                    (f.type == FieldType.text &&
                        (f.label.contains('用户名') ||
                            f.label.contains('账号') ||
                            f.label.toLowerCase().contains('user')))),
          )
          .firstOrNull;
      if (usernameField != null) usedFields.add(usernameField);

      final emailField = item.firstFieldOfType(FieldType.email);
      if (emailField != null) usedFields.add(emailField);

      final pwdField = item.firstFieldOfType(FieldType.password);
      if (pwdField != null) usedFields.add(pwdField);

      final urlField = item.firstFieldOfType(FieldType.url);
      if (urlField != null) usedFields.add(urlField);

      final totpField = item.firstFieldOfType(FieldType.totp);
      if (totpField != null) usedFields.add(totpField);

      final noteField = item.firstFieldOfType(FieldType.note);
      if (noteField != null) usedFields.add(noteField);

      final extraLines = <String>[];
      for (final f in item.fields) {
        if (usedFields.contains(f)) continue;
        if (f.value.trim().isEmpty) continue;
        extraLines.add('${f.label}: ${f.value}');
      }

      final baseNote = noteField?.value ?? '';
      final mergedNotes = [
        if (baseNote.trim().isNotEmpty) baseNote.trimRight(),
        ...extraLines,
      ].join('\n');

      rows.add([
        _escapeCsvFormula(item.title),
        item.category.id,
        _escapeCsvFormula(usernameField?.value ?? ''),
        _escapeCsvFormula(emailField?.value ?? ''),
        pwdField?.value ?? '',
        _escapeCsvFormula(urlField?.value ?? ''),
        totpField?.value ?? '',
        _escapeCsvFormula(mergedNotes),
        _escapeCsvFormula(item.tags.join(';')),
      ]);
    }

    final csvText = const ListToCsvConverter().convert(rows);
    return includeBom ? '\uFEFF$csvText' : csvText;
  }

  /// Exports active items to VaultPass structured JSON.
  static String exportToJson(
    List<VaultItem> items, {
    String vaultName = '',
  }) {
    final active = items.where((i) => !i.isDeleted).toList();
    final payload = {
      'format': 'vaultpass_json',
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      if (vaultName.isNotEmpty) 'vaultName': vaultName,
      'itemCount': active.length,
      'items': active.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Exports active items to human-readable, round-trip compatible TXT.
  static String exportToTxt(
    List<VaultItem> items, {
    String vaultName = '',
  }) {
    final active = items.where((i) => !i.isDeleted).toList();
    final buf = StringBuffer()
      ..writeln('=== VaultPass 密码导出 (明文) ===')
      ..writeln('保险库: ${vaultName.isEmpty ? '默认保险库' : vaultName}')
      ..writeln('导出时间: ${DateTime.now().toUtc().toIso8601String()}')
      ..writeln('条目数量: ${active.length}')
      ..writeln('========================================');

    for (var i = 0; i < active.length; i++) {
      final item = active[i];
      buf
        ..writeln()
        ..writeln(_txtEntrySeparator)
        ..writeln('标题: ${item.title}')
        ..writeln('分类: ${item.category.label} (${item.category.id})');
      if (item.isFavorite) {
        buf.writeln('收藏: 是');
      }
      if (item.isArchived) {
        buf.writeln('归档: 是');
      }
      if (item.tags.isNotEmpty) {
        buf.writeln('标签: ${item.tags.join(', ')}');
      }

      // Emit non-note fields first, note/multiline fields last for clean TXT round-trip
      final nonNotes = <ItemField>[];
      final notes = <ItemField>[];
      for (final f in item.fields) {
        if (f.value.trim().isEmpty) continue;
        if (f.type == FieldType.note || f.value.contains('\n')) {
          notes.add(f);
        } else {
          nonNotes.add(f);
        }
      }

      for (final f in nonNotes) {
        final prefix = (f.isCustom && f.isSensitive) ? '*' : '';
        buf.writeln('$prefix${f.label}: ${f.value}');
      }
      for (final f in notes) {
        final prefix = (f.isCustom && f.isSensitive) ? '*' : '';
        buf.writeln('$prefix${f.label}: ${f.value}');
      }
    }

    return buf.toString();
  }

  // ---------------------------------------------------------------------------
  // Auto-dispatch Import
  // ---------------------------------------------------------------------------

  /// Automatically detects file format by extension and content heuristics.
  static VaultImportResult importAuto(
    String rawContent, {
    required String vaultId,
    String? fileExtension,
  }) {
    _enforceTextSizeLimit(rawContent);
    final normalized = _normalizeText(rawContent);
    if (normalized.trim().isEmpty) {
      return const VaultImportResult(items: [], detectedFormat: '空文件');
    }

    final ext = (fileExtension ?? '').trim().toLowerCase().replaceAll('.', '');
    final trimmed = normalized.trimLeft();
    final looksJson = trimmed.startsWith('{') || trimmed.startsWith('[');

    if (ext == 'json') {
      return _importFromJsonNormalized(normalized, vaultId: vaultId);
    }
    if (ext == 'csv' || ext == 'tsv') {
      if (looksJson) {
        return _importFromJsonNormalized(normalized, vaultId: vaultId);
      }
      return _importFromCsvNormalized(normalized, vaultId: vaultId);
    }
    if (ext == 'txt') {
      return _importFromTxtNormalized(normalized, vaultId: vaultId);
    }

    // No reliable extension provided
    if (looksJson) {
      return _importFromJsonNormalized(normalized, vaultId: vaultId);
    }
    final csvRes = _importFromCsvNormalized(normalized, vaultId: vaultId);
    if (csvRes.items.isNotEmpty) return csvRes;
    return _importFromTxtNormalized(normalized, vaultId: vaultId);
  }

  // ---------------------------------------------------------------------------
  // CSV Import (Tabular + Enpass Key-Value Pairs)
  // ---------------------------------------------------------------------------

  static VaultImportResult importFromCsv(
    String csvContent, {
    required String vaultId,
  }) {
    _enforceTextSizeLimit(csvContent);
    return _importFromCsvNormalized(_normalizeText(csvContent), vaultId: vaultId);
  }

  static VaultImportResult _importFromCsvNormalized(
    String normalized, {
    required String vaultId,
  }) {
    if (normalized.trim().isEmpty) {
      return const VaultImportResult(items: [], detectedFormat: '空 CSV');
    }

    final delimiter = _detectCsvDelimiter(normalized);
    final rawRows = CsvToListConverter(
      fieldDelimiter: delimiter,
      eol: '\n',
      shouldParseNumbers: false,
    ).convert(normalized);

    final rows = rawRows
        .where((r) => r.any((c) => c.toString().trim().isNotEmpty))
        .toList();
    if (rows.isEmpty) {
      return const VaultImportResult(items: [], detectedFormat: '空 CSV');
    }

    final firstRow = rows.first;
    if (_looksLikeEnpassKvHeader(firstRow)) {
      return _parseEnpassKvRows(
        rows.sublist(1),
        vaultId: vaultId,
        detectedFormat: delimiter == '\t' ? 'Enpass TSV' : 'Enpass CSV',
      );
    }

    if (_looksLikeTabularHeader(firstRow)) {
      return _parseTabularCsvRows(
        rows,
        vaultId: vaultId,
        detectedFormat: delimiter == '\t' ? '通用表格 TSV' : '通用表格 CSV',
      );
    }

    if (rows.length >= 2 && rows.skip(1).take(5).any(_looksLikeEnpassKvRow)) {
      return _parseEnpassKvRows(
        rows,
        vaultId: vaultId,
        detectedFormat: delimiter == '\t' ? 'Enpass TSV' : 'Enpass CSV',
      );
    }

    if (rows.length == 1 && _looksLikeEnpassKvRow(rows.first)) {
      return _parseEnpassKvRows(
        rows,
        vaultId: vaultId,
        detectedFormat: delimiter == '\t' ? 'Enpass TSV' : 'Enpass CSV',
      );
    }

    return const VaultImportResult(items: [], detectedFormat: '未识别 CSV');
  }

  static String _detectCsvDelimiter(String text) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(5)
        .toList();
    var commas = 0;
    var tabs = 0;
    var semicolons = 0;
    var inQuotes = false;

    for (final line in lines) {
      for (var i = 0; i < line.length; i++) {
        final ch = line[i];
        if (ch == '"') {
          if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
            i++;
          } else {
            inQuotes = !inQuotes;
          }
        } else if (!inQuotes) {
          if (ch == ',') {
            commas++;
          } else if (ch == '\t') {
            tabs++;
          } else if (ch == ';') {
            semicolons++;
          }
        }
      }
    }

    if (tabs > 0 && tabs >= commas) return '\t';
    if (commas == 0 && semicolons > 0) return ';';
    return ',';
  }

  static String _cleanHeaderToken(String raw) {
    var s = raw.trim().toLowerCase();
    if (s.startsWith('*')) s = s.substring(1).trim();
    return s;
  }

  static bool _isKnownTabularHeaderToken(String raw) {
    final t = _cleanHeaderToken(raw);
    if (t.isEmpty) return false;
    return _tabularHeaderTokens.contains(t);
  }

  static bool _isKnownFieldLabel(String raw) {
    final stripped = raw.trim();
    if (stripped.isEmpty) return false;
    final hasStar = stripped.startsWith('*');
    final clean = hasStar ? stripped.substring(1).trim() : stripped;
    if (_classifyFieldRole(clean) != _FieldRole.custom) return true;
    final lower = clean.toLowerCase();
    return _extraEnpassLabels.contains(lower);
  }

  static bool _looksLikeEnpassKvHeader(List<dynamic> row) {
    if (row.length < 3) return false;
    final c0 = _cleanHeaderToken(row[0].toString());
    final c1 = _cleanHeaderToken(row[1].toString());
    final c2 = _cleanHeaderToken(row[2].toString());
    final titleMatch = c0 == 'title' || c0 == '标题' || c0 == 'name';
    final kvPairMatch = (c1.startsWith('field') || c1.startsWith('字段')) &&
        (c2.startsWith('value') || c2.startsWith('值'));
    return titleMatch && kvPairMatch;
  }

  static bool _looksLikeTabularHeader(List<dynamic> row) {
    final nonEmpty =
        row.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
    if (nonEmpty.length < 2) return false;

    for (final cell in nonEmpty) {
      if (cell.startsWith('*') || cell.contains('://') || cell.contains('@')) {
        return false;
      }
    }

    var matched = 0;
    var evenMatches = 0;
    var oddMatches = 0;
    for (var i = 0; i < row.length; i++) {
      final token = row[i].toString().trim();
      if (token.isEmpty) continue;
      if (_isKnownTabularHeaderToken(token)) {
        matched++;
        if (i.isEven) {
          evenMatches++;
        } else {
          oddMatches++;
        }
      }
    }

    if (matched < 2) return false;
    if (matched / nonEmpty.length < 0.5) return false;

    // Guard against rows like `Title, Username, foo, Password, bar`
    if (row.length >= 5 && oddMatches > evenMatches && evenMatches <= 1) {
      return false;
    }
    return true;
  }

  static bool _looksLikeEnpassKvRow(List<dynamic> row) {
    if (row.length < 3) return false;
    var oddLabelMatches = 0;
    var anyOddAsterisk = false;
    for (var j = 1; j < row.length; j += 2) {
      final raw = row[j].toString().trim();
      if (raw.isEmpty) continue;
      if (raw.startsWith('*')) anyOddAsterisk = true;
      if (_isKnownFieldLabel(raw)) {
        oddLabelMatches++;
      }
    }
    if (oddLabelMatches >= 2) return true;
    if (oddLabelMatches >= 1 && anyOddAsterisk) return true;
    final firstIsHeader = _isKnownTabularHeaderToken(row[0].toString());
    return oddLabelMatches >= 1 && !firstIsHeader;
  }

  static VaultImportResult _parseEnpassKvRows(
    List<List<dynamic>> rows, {
    required String vaultId,
    required String detectedFormat,
  }) {
    final now = DateTime.now().toUtc();
    final items = <VaultItem>[];
    var skipped = 0;

    String cell(List<dynamic> row, int idx) {
      if (idx < 0 || idx >= row.length) return '';
      return row[idx]?.toString().trim() ?? '';
    }

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((c) => c.toString().trim().isEmpty)) {
        skipped++;
        continue;
      }

      final rawTitle = cell(row, 0);
      final parsedFields = <({String label, String value, bool starSensitive, _FieldRole role})>[];

      for (var j = 1; j < row.length; j += 2) {
        final rawLabel = cell(row, j);
        if (j + 1 < row.length) {
          final rawVal = row[j + 1]?.toString() ?? '';
          final trimmedVal = rawVal.trim();
          if (rawLabel.isEmpty) {
            if (trimmedVal.isNotEmpty) {
              parsedFields.add((
                label: '备注',
                value: trimmedVal,
                starSensitive: false,
                role: _FieldRole.note,
              ));
            }
            continue;
          }
          final starSensitive = rawLabel.startsWith('*');
          final cleanLabel =
              starSensitive ? rawLabel.substring(1).trim() : rawLabel.trim();
          final role = _classifyFieldRole(cleanLabel);
          final val = role == _FieldRole.password ? rawVal : trimmedVal;
          parsedFields.add((
            label: cleanLabel.isEmpty ? '字段' : cleanLabel,
            value: val,
            starSensitive: starSensitive,
            role: role,
          ));
        } else {
          // Odd trailing column in Enpass CSV often stores the free-form note
          if (rawLabel.isNotEmpty && !_isKnownFieldLabel(rawLabel)) {
            parsedFields.add((
              label: '备注',
              value: rawLabel,
              starSensitive: false,
              role: _FieldRole.note,
            ));
          }
        }
      }

      String username = '';
      String email = '';
      String password = '';
      String url = '';
      String totp = '';
      final notes = <String>[];
      final extraFields = <ItemField>[];

      var customIndex = 0;
      for (final entry in parsedFields) {
        if (entry.value.isEmpty) continue;
        switch (entry.role) {
          case _FieldRole.username:
            if (username.isEmpty) {
              username = entry.value;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIndex++}',
                label: entry.label,
                value: entry.value,
                type: FieldType.text,
                isSensitive: entry.starSensitive,
                isCustom: true,
              ));
            }
          case _FieldRole.email:
            if (email.isEmpty) {
              email = entry.value;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIndex++}',
                label: entry.label,
                value: entry.value,
                type: FieldType.email,
                isSensitive: entry.starSensitive,
                isCustom: true,
              ));
            }
          case _FieldRole.password:
            if (password.isEmpty) {
              password = entry.value;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIndex++}',
                label: entry.label,
                value: entry.value,
                type: FieldType.password,
                isSensitive: true,
                isCustom: true,
              ));
            }
          case _FieldRole.url:
            if (url.isEmpty) {
              url = entry.value;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIndex++}',
                label: entry.label,
                value: entry.value,
                type: FieldType.url,
                isSensitive: entry.starSensitive,
                isCustom: true,
              ));
            }
          case _FieldRole.totp:
            if (totp.isEmpty) {
              totp = entry.value;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIndex++}',
                label: entry.label,
                value: entry.value,
                type: FieldType.totp,
                isSensitive: true,
                isCustom: true,
              ));
            }
          case _FieldRole.note:
            notes.add(entry.value);
          case _FieldRole.phone:
            extraFields.add(ItemField(
              id: 'custom_${customIndex++}',
              label: entry.label,
              value: entry.value,
              type: FieldType.phone,
              isSensitive: entry.starSensitive,
              isCustom: true,
            ));
          case _FieldRole.cardNumber:
            extraFields.add(ItemField(
              id: 'custom_${customIndex++}',
              label: entry.label,
              value: entry.value,
              type: FieldType.cardNumber,
              isSensitive: true,
              isCustom: true,
            ));
          case _FieldRole.pin:
            extraFields.add(ItemField(
              id: 'custom_${customIndex++}',
              label: entry.label,
              value: entry.value,
              type: FieldType.pin,
              isSensitive: true,
              isCustom: true,
            ));
          case _FieldRole.date:
            extraFields.add(ItemField(
              id: 'custom_${customIndex++}',
              label: entry.label,
              value: entry.value,
              type: FieldType.date,
              isSensitive: entry.starSensitive,
              isCustom: true,
            ));
          case _FieldRole.passkey:
            extraFields.add(ItemField(
              id: 'custom_${customIndex++}',
              label: entry.label,
              value: entry.value,
              type: FieldType.passkey,
              isSensitive: true,
              isCustom: true,
            ));
          case _FieldRole.custom:
            extraFields.add(ItemField(
              id: 'custom_${customIndex++}',
              label: entry.label,
              value: entry.value,
              type: entry.starSensitive ? FieldType.password : FieldType.text,
              isSensitive: entry.starSensitive,
              isCustom: true,
            ));
        }
      }

      final hasAnyValue = username.isNotEmpty ||
          email.isNotEmpty ||
          password.isNotEmpty ||
          url.isNotEmpty ||
          totp.isNotEmpty ||
          notes.isNotEmpty ||
          extraFields.isNotEmpty;

      if (rawTitle.isEmpty && !hasAnyValue) {
        skipped++;
        continue;
      }

      final category = _inferCategory(
        username: username,
        email: email,
        password: password,
        url: url,
        totp: totp,
        note: notes.join('\n'),
        extraFields: extraFields,
      );

      final title = rawTitle.isNotEmpty
          ? rawTitle
          : (url.isNotEmpty
              ? url
              : (email.isNotEmpty ? email : '导入条目 #${items.length + 1}'));

      final fields = _buildStandardFields(
        category: category,
        username: username,
        email: email,
        password: password,
        url: url,
        totp: totp,
        note: notes.join('\n'),
        extraFields: extraFields,
      );

      items.add(
        VaultItem(
          id: _uuid.v4(),
          vaultId: vaultId,
          category: category,
          title: title,
          fields: fields,
          iconName: category == ItemCategory.login
              ? _matchLoginIconByUrl(url, title)
              : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return VaultImportResult(
      items: items,
      detectedFormat: detectedFormat,
      skippedCount: skipped,
    );
  }

  static VaultImportResult _parseTabularCsvRows(
    List<List<dynamic>> rows, {
    required String vaultId,
    required String detectedFormat,
  }) {
    if (rows.length < 2) {
      return VaultImportResult(items: const [], detectedFormat: detectedFormat);
    }

    final header = rows.first.map((e) => _cleanHeaderToken(e.toString())).toList();

    int colIndex(List<String> candidates) {
      for (final c in candidates) {
        final idx = header.indexOf(c);
        if (idx >= 0) return idx;
      }
      return -1;
    }

    final titleIdx = colIndex([
      'title',
      'name',
      'account',
      'account name',
      'service',
      'site name',
      '标题',
      '名称',
      '头衔',
      '站点名称',
      '网站名称',
    ]);
    final catIdx = colIndex(['category', 'type', '分类', '类别']);
    final userIdx = colIndex([
      'username',
      'login_username',
      'user',
      'user name',
      'login',
      'login name',
      '用户名',
      '账号',
      '登录账号',
      '帐户',
      '账户',
    ]);
    final emailIdx = colIndex([
      'email',
      'e-mail',
      'email address',
      'user email',
      'login email',
      '邮箱',
      '登录邮箱',
      '电子邮箱',
      '电子邮件',
    ]);
    final pwdIdx = colIndex([
      'password',
      'login_password',
      'login password',
      'login pass',
      'pass',
      'pwd',
      '密码',
      '登录密码',
      '口令',
    ]);
    final urlIdx = colIndex([
      'url',
      'login_uri',
      'uri',
      'website',
      'web site',
      'homepage',
      '网址',
      '登录网址',
      '网站',
      '链接',
    ]);
    final totpIdx = colIndex([
      'totp',
      'login_totp',
      'otp',
      'otpauth',
      'otpsecret',
      'otp_secret',
      '2fa',
      '动态验证码',
      '验证码',
    ]);
    final noteIdx = colIndex([
      'notes',
      'note',
      'extra',
      'comments',
      'comment',
      '备注',
      '笔记',
      '其他详细信息',
    ]);
    final tagsIdx = colIndex([
      'tags',
      'tag',
      'folders',
      'folder',
      'group',
      'grouping',
      '标签',
      '分组',
      '文件夹',
    ]);
    final favIdx = colIndex(['favorite', 'fav', 'starred', '收藏']);
    final fieldsIdx = colIndex(['fields', 'custom_fields']);

    if (titleIdx < 0 &&
        userIdx < 0 &&
        emailIdx < 0 &&
        pwdIdx < 0 &&
        urlIdx < 0 &&
        totpIdx < 0 &&
        noteIdx < 0) {
      return const VaultImportResult(items: [], detectedFormat: '未识别 CSV');
    }

    final knownIndices = <int>{
      titleIdx,
      catIdx,
      userIdx,
      emailIdx,
      pwdIdx,
      urlIdx,
      totpIdx,
      noteIdx,
      tagsIdx,
      favIdx,
      fieldsIdx,
    }..remove(-1);

    String cell(List<dynamic> row, int idx) {
      if (idx < 0 || idx >= row.length) return '';
      return row[idx]?.toString().trim() ?? '';
    }

    final now = DateTime.now().toUtc();
    final items = <VaultItem>[];
    var skipped = 0;

    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((c) => c.toString().trim().isEmpty)) {
        skipped++;
        continue;
      }

      final rawTitle = cell(row, titleIdx);
      final url = cell(row, urlIdx);
      var username = cell(row, userIdx);
      var email = cell(row, emailIdx);
      final password =
          (pwdIdx >= 0 && pwdIdx < row.length) ? (row[pwdIdx]?.toString() ?? '') : '';
      final totp = cell(row, totpIdx);
      final note = cell(row, noteIdx);

      if (email.isEmpty && username.contains('@') && !username.contains(' ')) {
        // Chrome / Bitwarden store email addresses inside `username`
        email = username;
        username = '';
      }

      final catRaw = cell(row, catIdx);
      final extraFields = <ItemField>[];
      var customIndex = 0;

      // Bitwarden CSV `fields` column uses `Name: Value` lines
      final bwFieldsRaw = cell(row, fieldsIdx);
      if (bwFieldsRaw.isNotEmpty) {
        for (final line in bwFieldsRaw.split('\n')) {
          final kv = _splitKeyValueLine(line);
          if (kv == null) continue;
          extraFields.add(ItemField(
            id: 'custom_${customIndex++}',
            label: kv.key,
            value: kv.value,
            type: _fieldTypeForRole(_classifyFieldRole(kv.key)),
            isSensitive: _isSensitiveRole(_classifyFieldRole(kv.key)),
            isCustom: true,
          ));
        }
      }

      // Preserve non-metadata extra columns
      for (var c = 0; c < row.length && c < header.length; c++) {
        if (knownIndices.contains(c)) continue;
        final h = header[c];
        if (h.isEmpty || _ignoredMetadataColumns.contains(h)) continue;
        final val = cell(row, c);
        if (val.isEmpty) continue;
        final role = _classifyFieldRole(h);
        extraFields.add(ItemField(
          id: 'custom_${customIndex++}',
          label: rows.first[c].toString().trim(),
          value: val,
          type: _fieldTypeForRole(role),
          isSensitive: _isSensitiveRole(role),
          isCustom: true,
        ));
      }

      final category = catRaw.isNotEmpty
          ? _parseCategory(catRaw)
          : _inferCategory(
              username: username,
              email: email,
              password: password,
              url: url,
              totp: totp,
              note: note,
              extraFields: extraFields,
            );

      final title = rawTitle.isNotEmpty
          ? rawTitle
          : (url.isNotEmpty
              ? url
              : (email.isNotEmpty ? email : '导入条目 #${items.length + 1}'));

      final rawTags = cell(row, tagsIdx);
      final tags = rawTags.isEmpty
          ? <String>[]
          : rawTags
              .split(_tagSplitCommaSemi)
              .map((t) => t.trim())
              .where((t) => t.isNotEmpty)
              .toSet()
              .toList();

      final favRaw = cell(row, favIdx).toLowerCase();
      final isFavorite = favRaw == '1' ||
          favRaw == 'true' ||
          favRaw == 'yes' ||
          favRaw == '是';

      final fields = _buildStandardFields(
        category: category,
        username: username,
        email: email,
        password: password,
        url: url,
        totp: totp,
        note: note,
        extraFields: extraFields,
      );

      items.add(
        VaultItem(
          id: _uuid.v4(),
          vaultId: vaultId,
          category: category,
          title: title,
          fields: fields,
          tags: tags,
          isFavorite: isFavorite,
          iconName: category == ItemCategory.login
              ? _matchLoginIconByUrl(url, title)
              : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return VaultImportResult(
      items: items,
      detectedFormat: detectedFormat,
      skippedCount: skipped,
    );
  }

  // ---------------------------------------------------------------------------
  // JSON Import (VaultPass / Enpass / Bitwarden / Generic)
  // ---------------------------------------------------------------------------

  static VaultImportResult importFromJson(
    String jsonContent, {
    required String vaultId,
  }) {
    _enforceTextSizeLimit(jsonContent);
    return _importFromJsonNormalized(
      _normalizeText(jsonContent),
      vaultId: vaultId,
    );
  }

  static VaultImportResult _importFromJsonNormalized(
    String normalizedText, {
    required String vaultId,
  }) {
    final normalized = normalizedText.trim();
    if (normalized.isEmpty) {
      return const VaultImportResult(items: [], detectedFormat: '空 JSON');
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(normalized);
    } on FormatException catch (e) {
      AppDiagnostics.record(
        'import.json',
        'Invalid JSON syntax in import file',
        error: e,
      );
      throw const FormatException('JSON 格式无效，无法解析文件内容');
    }

    if (decoded is List) {
      return _parseGenericJsonList(
        decoded,
        vaultId: vaultId,
        detectedFormat: '通用 JSON',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('JSON 根节点必须是对象或数组');
    }

    if (decoded['magic'] == 'VAULTPASS_VPX') {
      throw const FormatException(
        '这是 VaultPass 加密备份文件 (.vpx)，请在欢迎页使用“从 .vpx 加密备份恢复”',
      );
    }
    if (decoded['encrypted'] == true) {
      throw const FormatException(
        '检测到加密的 JSON 文件，请先在原软件中导出未加密的 JSON 后再导入',
      );
    }

    // 1. VaultPass JSON
    if (decoded['format'] == 'vaultpass_json') {
      final rawItems = decoded['items'];
      if (rawItems is List) {
        return _parseVaultPassJsonItems(rawItems, vaultId: vaultId);
      }
    }

    // Check root `items` list shape to distinguish Enpass, Bitwarden, VaultPass, Generic
    final rootItems = decoded['items'];
    if (rootItems is List) {
      if (rootItems.isEmpty) {
        return const VaultImportResult(items: [], detectedFormat: 'JSON (无条目)');
      }

      final firstMap = rootItems.whereType<Map<String, dynamic>>().firstOrNull;
      if (firstMap != null) {
        // VaultPass schema check
        final firstFields = firstMap['fields'];
        if (firstMap.containsKey('vaultId') ||
            (firstFields is List &&
                firstFields.any((f) => f is Map && f.containsKey('isSensitive')))) {
          return _parseVaultPassJsonItems(rootItems, vaultId: vaultId);
        }

        // Bitwarden schema check
        if (firstMap.containsKey('login') ||
            firstMap.containsKey('secureNote') ||
            firstMap.containsKey('card') ||
            firstMap['type'] is int) {
          return _parseBitwardenJson(decoded, vaultId: vaultId);
        }

        // Enpass schema check
        if (decoded['folders'] is List &&
                (decoded['folders'] as List)
                    .any((f) => f is Map && f.containsKey('uuid')) ||
            (firstFields is List &&
                firstFields.any((f) =>
                    f is Map &&
                    (f.containsKey('sensitive') ||
                        f.containsKey('deleted') ||
                        f.containsKey('uid')))) ||
            firstMap.containsKey('trashed') ||
            firstMap.containsKey('subtitle')) {
          return _parseEnpassJson(decoded, vaultId: vaultId);
        }
      }

      return _parseGenericJsonList(
        rootItems,
        vaultId: vaultId,
        detectedFormat: '通用 JSON',
      );
    }

    // Other common wrapper keys
    for (final key in ['passwords', 'logins', 'entries', 'records', 'data']) {
      final candidate = decoded[key];
      if (candidate is List) {
        return _parseGenericJsonList(
          candidate,
          vaultId: vaultId,
          detectedFormat: '通用 JSON',
        );
      }
    }

    throw const FormatException('未在 JSON 文件中识别到受支持的密码条目列表');
  }

  static VaultImportResult _parseVaultPassJsonItems(
    List<dynamic> rawItems, {
    required String vaultId,
  }) {
    final now = DateTime.now().toUtc();
    final items = <VaultItem>[];
    var skipped = 0;

    for (final entry in rawItems) {
      if (entry is! Map<String, dynamic>) {
        skipped++;
        continue;
      }
      final VaultItem parsed;
      try {
        parsed = VaultItem.fromJson(entry);
      } on FormatException catch (e) {
        AppDiagnostics.record(
          'import.vaultpass_json',
          'Skipped malformed VaultPass JSON item',
          error: e,
        );
        skipped++;
        continue;
      } on TypeError catch (e) {
        AppDiagnostics.record(
          'import.vaultpass_json',
          'Skipped VaultPass JSON item with invalid field types',
          error: e,
        );
        skipped++;
        continue;
      }
      if (parsed.isDeleted) {
        skipped++;
        continue;
      }
      final title = parsed.title.trim().isNotEmpty
          ? parsed.title.trim()
          : '导入条目 #${items.length + 1}';
      items.add(
        parsed.copyWith(
          id: _uuid.v4(),
          vaultId: vaultId,
          title: title,
          clearDeletedAt: true,
          attachments: const [],
          itemHlc: '',
          fieldHlcs: const {},
          updatedAt: now,
        ),
      );
    }

    return VaultImportResult(
      items: items,
      detectedFormat: 'VaultPass JSON',
      skippedCount: skipped,
    );
  }

  static VaultImportResult _parseEnpassJson(
    Map<String, dynamic> root, {
    required String vaultId,
  }) {
    final folderNames = <String, String>{};
    final rawFolders = root['folders'];
    if (rawFolders is List) {
      for (final f in rawFolders) {
        if (f is Map<String, dynamic>) {
          final id = f['uuid']?.toString() ?? f['id']?.toString() ?? '';
          final title = f['title']?.toString().trim() ?? '';
          if (id.isNotEmpty && title.isNotEmpty) {
            folderNames[id] = title;
          }
        }
      }
    }

    final rawItems = root['items'] as List? ?? const [];
    final now = DateTime.now().toUtc();
    final items = <VaultItem>[];
    var skipped = 0;

    for (final raw in rawItems) {
      if (raw is! Map<String, dynamic>) {
        skipped++;
        continue;
      }
      final trashed = raw['trashed'];
      if (trashed == 1 || trashed == true) {
        skipped++;
        continue;
      }

      final title = raw['title']?.toString().trim() ?? '';
      final subtitle = raw['subtitle']?.toString().trim() ?? '';
      final category = _parseCategory(raw['category']?.toString() ?? '');
      final favorite = raw['favorite'] == 1 || raw['favorite'] == true;
      final noteTop = raw['note']?.toString().trim() ?? '';

      final tags = <String>[];
      final rawItemFolders = raw['folders'];
      if (rawItemFolders is List) {
        for (final fid in rawItemFolders) {
          final name = folderNames[fid.toString()];
          if (name != null && name.isNotEmpty) tags.add(name);
        }
      }

      String username = '';
      String email = '';
      String password = '';
      String url = '';
      String totp = '';
      final noteParts = <String>[if (noteTop.isNotEmpty) noteTop];
      final extraFields = <ItemField>[];
      var customIdx = 0;

      final rawFields = raw['fields'];
      if (rawFields is List) {
        for (final rf in rawFields) {
          if (rf is! Map<String, dynamic>) continue;
          if (rf['deleted'] == 1 || rf['deleted'] == true) continue;
          final rawVal = rf['value']?.toString() ?? '';
          final trimmedVal = rawVal.trim();
          if (trimmedVal.isEmpty && rawVal.isEmpty) continue;

          final label = rf['label']?.toString().trim() ?? '字段';
          final rawType = rf['type']?.toString().trim().toLowerCase() ?? '';
          final sensitive =
              rf['sensitive'] == 1 || rf['sensitive'] == true;
          final role = rawType.isNotEmpty
              ? _classifyEnpassJsonType(rawType, label)
              : _classifyFieldRole(label);
          final val = role == _FieldRole.password ? rawVal : trimmedVal;
          if (val.isEmpty) continue;

          switch (role) {
            case _FieldRole.username:
              if (username.isEmpty) {
                username = val;
              } else {
                extraFields.add(ItemField(
                  id: 'custom_${customIdx++}',
                  label: label,
                  value: val,
                  type: FieldType.text,
                  isSensitive: sensitive,
                  isCustom: true,
                ));
              }
            case _FieldRole.email:
              if (email.isEmpty) {
                email = val;
              } else {
                extraFields.add(ItemField(
                  id: 'custom_${customIdx++}',
                  label: label,
                  value: val,
                  type: FieldType.email,
                  isSensitive: sensitive,
                  isCustom: true,
                ));
              }
            case _FieldRole.password:
              if (password.isEmpty) {
                password = val;
              } else {
                extraFields.add(ItemField(
                  id: 'custom_${customIdx++}',
                  label: label,
                  value: val,
                  type: FieldType.password,
                  isSensitive: true,
                  isCustom: true,
                ));
              }
            case _FieldRole.url:
              if (url.isEmpty) {
                url = val;
              } else {
                extraFields.add(ItemField(
                  id: 'custom_${customIdx++}',
                  label: label,
                  value: val,
                  type: FieldType.url,
                  isSensitive: sensitive,
                  isCustom: true,
                ));
              }
            case _FieldRole.totp:
              if (totp.isEmpty) {
                totp = val;
              } else {
                extraFields.add(ItemField(
                  id: 'custom_${customIdx++}',
                  label: label,
                  value: val,
                  type: FieldType.totp,
                  isSensitive: true,
                  isCustom: true,
                ));
              }
            case _FieldRole.note:
              noteParts.add(val);
            case _FieldRole.passkey:
              extraFields.add(ItemField(
                id: 'custom_${customIdx++}',
                label: label,
                value: val,
                type: FieldType.passkey,
                isSensitive: true,
                isCustom: true,
              ));
            default:
              extraFields.add(ItemField(
                id: 'custom_${customIdx++}',
                label: label,
                value: val,
                type: _fieldTypeForRole(role),
                isSensitive: sensitive || _isSensitiveRole(role),
                isCustom: true,
              ));
          }
        }
      }

      final fields = _buildStandardFields(
        category: category,
        username: username,
        email: email,
        password: password,
        url: url,
        totp: totp,
        note: noteParts.join('\n'),
        extraFields: extraFields,
      );

      final resolvedTitle = title.isNotEmpty
          ? title
          : (url.isNotEmpty ? url : '导入条目 #${items.length + 1}');

      items.add(
        VaultItem(
          id: _uuid.v4(),
          vaultId: vaultId,
          category: category,
          title: resolvedTitle,
          subtitle: subtitle,
          fields: fields,
          tags: tags.toSet().toList(),
          isFavorite: favorite,
          iconName: category == ItemCategory.login
              ? _matchLoginIconByUrl(url, resolvedTitle)
              : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return VaultImportResult(
      items: items,
      detectedFormat: 'Enpass JSON',
      skippedCount: skipped,
    );
  }

  static VaultImportResult _parseBitwardenJson(
    Map<String, dynamic> root, {
    required String vaultId,
  }) {
    final folderNames = <String, String>{};
    final rawFolders = root['folders'];
    if (rawFolders is List) {
      for (final f in rawFolders) {
        if (f is Map<String, dynamic>) {
          final id = f['id']?.toString() ?? '';
          final name = f['name']?.toString().trim() ?? '';
          if (id.isNotEmpty && name.isNotEmpty) {
            folderNames[id] = name;
          }
        }
      }
    }

    final rawItems = root['items'] as List? ?? const [];
    final now = DateTime.now().toUtc();
    final items = <VaultItem>[];
    var skipped = 0;

    for (final raw in rawItems) {
      if (raw is! Map<String, dynamic>) {
        skipped++;
        continue;
      }
      if (raw['deletedDate'] != null) {
        skipped++;
        continue;
      }

      final rawType = raw['type'];
      final type = rawType is int
          ? rawType
          : (int.tryParse('${rawType ?? ''}') ?? 1);
      final name = raw['name']?.toString().trim() ?? '';
      final notes = raw['notes']?.toString().trim() ?? '';
      final favorite = raw['favorite'] == true;
      final folderId = raw['folderId']?.toString() ?? '';
      final tags = <String>[
        if (folderNames[folderId]?.isNotEmpty == true) folderNames[folderId]!,
      ];

      final extraFields = <ItemField>[];
      var customIdx = 0;
      final bwFields = raw['fields'];
      if (bwFields is List) {
        for (final bf in bwFields) {
          if (bf is! Map<String, dynamic>) continue;
          final fName = bf['name']?.toString().trim() ?? '自定义字段';
          final fVal = bf['value']?.toString().trim() ?? '';
          if (fVal.isEmpty) continue;
          final isHidden = bf['type'] == 1;
          extraFields.add(ItemField(
            id: 'custom_${customIdx++}',
            label: fName,
            value: fVal,
            type: isHidden ? FieldType.password : FieldType.text,
            isSensitive: isHidden,
            isCustom: true,
          ));
        }
      }

      if (type == 3 && raw['card'] is Map<String, dynamic>) {
        // Credit card
        final card = raw['card'] as Map<String, dynamic>;
        final holder = card['cardholderName']?.toString().trim() ?? '';
        final number = card['number']?.toString().trim() ?? '';
        final expMonth = card['expMonth']?.toString().trim() ?? '';
        final expYear = card['expYear']?.toString().trim() ?? '';
        final expiry = (expMonth.isNotEmpty && expYear.isNotEmpty)
            ? '${expMonth.padLeft(2, '0')}/${expYear.length == 4 ? expYear.substring(2) : expYear}'
            : '$expMonth$expYear';
        final cvv = card['code']?.toString().trim() ?? '';
        final brand = card['brand']?.toString().trim() ?? '';

        items.add(
          VaultItem(
            id: _uuid.v4(),
            vaultId: vaultId,
            category: ItemCategory.creditCard,
            title: name.isNotEmpty ? name : '信用卡 #${items.length + 1}',
            fields: [
              ItemField(id: 'holder', label: '持卡人姓名', value: holder, type: FieldType.text),
              ItemField(id: 'card_number', label: '卡号', value: number, type: FieldType.cardNumber, isSensitive: true),
              ItemField(id: 'expiry', label: '有效期 (MM/YY)', value: expiry, type: FieldType.date),
              ItemField(id: 'cvv', label: '安全码 (CVV)', value: cvv, type: FieldType.pin, isSensitive: true),
              ItemField(id: 'bank', label: '发卡银行', value: brand, type: FieldType.text),
              ItemField(id: 'note', label: '备注', value: notes, type: FieldType.note),
              ...extraFields,
            ],
            tags: tags,
            isFavorite: favorite,
            createdAt: now,
            updatedAt: now,
          ),
        );
        continue;
      }

      if (type == 4 && raw['identity'] is Map<String, dynamic>) {
        final idMap = raw['identity'] as Map<String, dynamic>;
        final fullName = [
          idMap['firstName']?.toString().trim() ?? '',
          idMap['middleName']?.toString().trim() ?? '',
          idMap['lastName']?.toString().trim() ?? '',
        ].where((s) => s.isNotEmpty).join(' ');
        String firstNonEmpty(List<Object?> candidates) {
          for (final c in candidates) {
            final s = c?.toString().trim() ?? '';
            if (s.isNotEmpty) return s;
          }
          return '';
        }
        final idNumber = firstNonEmpty([
          idMap['ssn'],
          idMap['passportNumber'],
          idMap['licenseNumber'],
        ]);
        final phone = idMap['phone']?.toString().trim() ?? '';
        final email = idMap['email']?.toString().trim() ?? '';
        final address = [
          idMap['address1']?.toString().trim() ?? '',
          idMap['city']?.toString().trim() ?? '',
          idMap['country']?.toString().trim() ?? '',
        ].where((s) => s.isNotEmpty).join(', ');

        items.add(
          VaultItem(
            id: _uuid.v4(),
            vaultId: vaultId,
            category: ItemCategory.identity,
            title: name.isNotEmpty ? name : (fullName.isNotEmpty ? fullName : '身份信息 #${items.length + 1}'),
            fields: [
              ItemField(id: 'full_name', label: '姓名', value: fullName, type: FieldType.text),
              ItemField(id: 'id_number', label: '证件号码', value: idNumber, type: FieldType.text, isSensitive: true),
              ItemField(id: 'phone', label: '联系电话', value: phone, type: FieldType.phone),
              ItemField(id: 'email', label: '电子邮箱', value: email, type: FieldType.email),
              ItemField(id: 'address', label: '居住地址', value: address, type: FieldType.text),
              ItemField(id: 'note', label: '备注', value: notes, type: FieldType.note),
              ...extraFields,
            ],
            tags: tags,
            isFavorite: favorite,
            createdAt: now,
            updatedAt: now,
          ),
        );
        continue;
      }

      if (type == 2) {
        items.add(
          VaultItem(
            id: _uuid.v4(),
            vaultId: vaultId,
            category: ItemCategory.secureNote,
            title: name.isNotEmpty ? name : '加密笔记 #${items.length + 1}',
            fields: [
              ItemField(
                id: 'note',
                label: '加密笔记内容',
                value: notes,
                type: FieldType.note,
                isSensitive: true,
              ),
              ...extraFields,
            ],
            tags: tags,
            isFavorite: favorite,
            createdAt: now,
            updatedAt: now,
          ),
        );
        continue;
      }

      if (type == 5 && raw['sshKey'] is Map<String, dynamic>) {
        final ssh = raw['sshKey'] as Map<String, dynamic>;
        final privateKey = ssh['privateKey']?.toString() ?? '';
        final publicKey = ssh['publicKey']?.toString() ?? '';
        final fingerprint = ssh['keyFingerprint']?.toString().trim() ?? '';
        items.add(
          VaultItem(
            id: _uuid.v4(),
            vaultId: vaultId,
            category: ItemCategory.passkey,
            title: name.isNotEmpty ? name : 'SSH 密钥 #${items.length + 1}',
            fields: [
              const ItemField(
                id: 'rp_id',
                label: '网站 / 域名 (RP ID)',
                value: '',
                type: FieldType.url,
              ),
              ItemField(
                id: 'passkey_id',
                label: '通行密钥 / 公钥',
                value: publicKey,
                type: FieldType.passkey,
              ),
              ItemField(
                id: 'private_key',
                label: '私钥 / 凭据密钥',
                value: privateKey,
                type: FieldType.passkey,
                isSensitive: true,
              ),
              if (fingerprint.isNotEmpty)
                ItemField(
                  id: 'ssh_fingerprint',
                  label: '密钥指纹',
                  value: fingerprint,
                  type: FieldType.text,
                  isCustom: true,
                ),
              ItemField(
                id: 'note',
                label: '备注',
                value: notes,
                type: FieldType.note,
              ),
              ...extraFields,
            ],
            tags: tags,
            isFavorite: favorite,
            createdAt: now,
            updatedAt: now,
          ),
        );
        continue;
      }

      // Login (type == 1)
      final login = raw['login'] as Map<String, dynamic>? ?? const {};
      final rawUsername = login['username']?.toString().trim() ?? '';
      final isEmailLogin =
          rawUsername.contains('@') && !rawUsername.contains(' ');
      final username = isEmailLogin ? '' : rawUsername;
      final email = isEmailLogin ? rawUsername : '';
      final password = login['password']?.toString() ?? '';
      final totp = login['totp']?.toString().trim() ?? '';
      final uris = login['uris'] as List? ?? const [];
      var primaryUrl = '';
      for (final u in uris) {
        final uriStr = (u is Map ? u['uri'] : u)?.toString().trim() ?? '';
        if (uriStr.isEmpty) continue;
        if (primaryUrl.isEmpty) {
          primaryUrl = uriStr;
        } else {
          extraFields.add(ItemField(
            id: 'custom_${customIdx++}',
            label: '备用网址',
            value: uriStr,
            type: FieldType.url,
            isCustom: true,
          ));
        }
      }

      final resolvedTitle = name.isNotEmpty
          ? name
          : (primaryUrl.isNotEmpty ? primaryUrl : '导入条目 #${items.length + 1}');

      items.add(
        VaultItem(
          id: _uuid.v4(),
          vaultId: vaultId,
          category: ItemCategory.login,
          title: resolvedTitle,
          fields: _buildStandardFields(
            category: ItemCategory.login,
            username: username,
            email: email,
            password: password,
            url: primaryUrl,
            totp: totp,
            note: notes,
            extraFields: extraFields,
          ),
          tags: tags,
          isFavorite: favorite,
          iconName: _matchLoginIconByUrl(primaryUrl, resolvedTitle),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return VaultImportResult(
      items: items,
      detectedFormat: 'Bitwarden JSON',
      skippedCount: skipped,
    );
  }

  static VaultImportResult _parseGenericJsonList(
    List<dynamic> rawList, {
    required String vaultId,
    required String detectedFormat,
  }) {
    final now = DateTime.now().toUtc();
    final items = <VaultItem>[];
    var skipped = 0;

    for (final raw in rawList) {
      if (raw is! Map<String, dynamic>) {
        skipped++;
        continue;
      }

      String pick(List<String> keys) {
        for (final k in keys) {
          final v = raw[k];
          if (v != null && v.toString().trim().isNotEmpty) {
            return v.toString().trim();
          }
        }
        return '';
      }

      final rawTitle = pick(['title', 'name', 'account', 'service', '标题', '名称']);
      var username = pick(['username', 'user', 'login_username', '用户名', '账号']);
      var email = pick(['email', 'e-mail', '邮箱', '电子邮箱']);
      if (email.isEmpty && username.contains('@') && !username.contains(' ')) {
        email = username;
        username = '';
      }
      String pickRaw(List<String> keys) {
        for (final k in keys) {
          final v = raw[k];
          if (v != null && v.toString().isNotEmpty) {
            return v.toString();
          }
        }
        return '';
      }
      final password = pickRaw(['password', 'pass', 'pwd', '密码']);
      final url = pick(['url', 'uri', 'website', '网址', '网站']);
      final totp = pick(['totp', 'otp', '2fa', 'otpauth']);
      final note = pick(['notes', 'note', 'comment', '备注', '其他详细信息']);
      final catStr = pick(['category', 'type', '分类']);

      final tags = <String>[];
      final rawTags = raw['tags'];
      if (rawTags is List) {
        tags.addAll(rawTags.map((e) => e.toString().trim()).where((s) => s.isNotEmpty));
      } else if (rawTags is String && rawTags.trim().isNotEmpty) {
        tags.addAll(
          rawTags.split(_tagSplitCommaSemi).map((s) => s.trim()).where((s) => s.isNotEmpty),
        );
      }

      if (rawTitle.isEmpty &&
          username.isEmpty &&
          email.isEmpty &&
          password.isEmpty &&
          url.isEmpty &&
          note.isEmpty) {
        skipped++;
        continue;
      }

      final category = catStr.isNotEmpty
          ? _parseCategory(catStr)
          : _inferCategory(
              username: username,
              email: email,
              password: password,
              url: url,
              totp: totp,
              note: note,
            );
      final title = rawTitle.isNotEmpty
          ? rawTitle
          : (url.isNotEmpty ? url : '导入条目 #${items.length + 1}');

      items.add(
        VaultItem(
          id: _uuid.v4(),
          vaultId: vaultId,
          category: category,
          title: title,
          fields: _buildStandardFields(
            category: category,
            username: username,
            email: email,
            password: password,
            url: url,
            totp: totp,
            note: note,
          ),
          tags: tags,
          isFavorite: raw['favorite'] == true || raw['isFavorite'] == true,
          iconName: category == ItemCategory.login
              ? _matchLoginIconByUrl(url, title)
              : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    return VaultImportResult(
      items: items,
      detectedFormat: detectedFormat,
      skippedCount: skipped,
    );
  }

  // ---------------------------------------------------------------------------
  // TXT Import (Structured Key-Value Blocks + Delimited Fallback)
  // ---------------------------------------------------------------------------

  static VaultImportResult importFromTxt(
    String txtContent, {
    required String vaultId,
  }) {
    _enforceTextSizeLimit(txtContent);
    return _importFromTxtNormalized(
      _normalizeText(txtContent),
      vaultId: vaultId,
    );
  }

  static VaultImportResult _importFromTxtNormalized(
    String normalized, {
    required String vaultId,
  }) {
    if (normalized.trim().isEmpty) {
      return const VaultImportResult(items: [], detectedFormat: '空 TXT');
    }
    final trimmed = normalized.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        return _importFromJsonNormalized(normalized, vaultId: vaultId);
      } on FormatException {
        // Continue to TXT parsing
      }
    }

    final lines = normalized.split('\n');
    final hasVaultPassMarker =
        lines.any((l) => l.trim() == _txtEntrySeparator);
    final hasExplicitSeparator = !hasVaultPassMarker &&
        lines.any((l) {
          final t = l.trim();
          return _txtRuleDividerPattern.hasMatch(t) ||
              _txtItemDividerPattern.hasMatch(t);
        });

    final blocks = <List<String>>[];
    var current = <String>[];

    void flushBlock() {
      if (current.any((l) => l.trim().isNotEmpty)) {
        blocks.add(current);
      }
      current = <String>[];
    }

    for (final line in lines) {
      final t = line.trim();
      final isDivider = t == _txtEntrySeparator ||
          t.startsWith('=== VaultPass') ||
          t == '========================================' ||
          (!hasVaultPassMarker &&
              (_txtRuleDividerPattern.hasMatch(t) ||
                  _txtItemDividerPattern.hasMatch(t)));
      if (isDivider) {
        flushBlock();
        continue;
      }
      if (!hasVaultPassMarker && !hasExplicitSeparator && t.isEmpty) {
        flushBlock();
        continue;
      }
      current.add(line);
    }
    flushBlock();

    final now = DateTime.now().toUtc();
    final items = <VaultItem>[];
    var skipped = 0;

    for (final block in blocks) {
      final nonEmptyLines = block.where((l) => l.trim().isNotEmpty).toList();
      if (nonEmptyLines.isEmpty) continue;

      // Skip VaultPass TXT file header block
      final isExportBanner = nonEmptyLines.every((l) {
        final kv = _splitKeyValueLine(l);
        if (kv == null) return l.trim().startsWith('===');
        const bannerKeys = {'保险库', '导出时间', '条目数量', 'vault', 'exportedat', 'count'};
        return bannerKeys.contains(kv.key.toLowerCase());
      });
      if (isExportBanner) continue;

      var title = '';
      var catRaw = '';
      var isFavorite = false;
      var isArchived = false;
      final tags = <String>[];

      var username = '';
      var email = '';
      var password = '';
      var url = '';
      var totp = '';
      final noteLines = <String>[];
      final extraFields = <ItemField>[];
      var customIdx = 0;
      var inNoteSection = false;
      var seenNonEmpty = false;
      var structuredHits = 0;

      for (var li = 0; li < block.length; li++) {
        final rawLine = block[li];
        final lineTrim = rawLine.trim();
        if (lineTrim.isEmpty) {
          if (inNoteSection && noteLines.isNotEmpty) {
            noteLines.add('');
          }
          continue;
        }

        final kv = _splitKeyValueLine(rawLine);
        if (kv == null) {
          // If first non-empty line has no colon and a subsequent line has key-value,
          // treat first line as block title (Enpass TXT style).
          if (title.isEmpty &&
              !inNoteSection &&
              !seenNonEmpty &&
              block.skip(li + 1).any((l) => _splitKeyValueLine(l) != null)) {
            title = lineTrim;
            seenNonEmpty = true;
            continue;
          }
          seenNonEmpty = true;
          if (inNoteSection) {
            noteLines.add(rawLine.trimRight());
          } else if (extraFields.isNotEmpty) {
            final last = extraFields.last;
            extraFields[extraFields.length - 1] = last.copyWith(
              value: '${last.value}\n${rawLine.trimRight()}',
            );
          }
          continue;
        }

        seenNonEmpty = true;
        final rawKey = kv.key;
        final starSensitive = rawKey.startsWith('*');
        final cleanKey = starSensitive ? rawKey.substring(1).trim() : rawKey;
        final keyLower = cleanKey.toLowerCase();
        final val = kv.value;

        final isHeaderKey = keyLower == 'title' ||
            keyLower == 'name' ||
            keyLower == '标题' ||
            keyLower == '名称' ||
            keyLower == '头衔' ||
            keyLower == 'category' ||
            keyLower == 'type' ||
            keyLower == '分类' ||
            keyLower == '类别' ||
            keyLower == 'favorite' ||
            keyLower == 'fav' ||
            keyLower == '收藏' ||
            keyLower == 'archived' ||
            keyLower == 'isarchived' ||
            keyLower == '归档' ||
            keyLower == '已归档' ||
            keyLower == 'tags' ||
            keyLower == 'tag' ||
            keyLower == '标签' ||
            keyLower == 'folders';
        final role = _classifyFieldRole(cleanKey);

        // Preserve lines containing colons inside multiline notes (e.g. `10:30 meeting`, `User: deploy`, `名称: foo`).
        if (inNoteSection && !starSensitive) {
          noteLines.add(rawLine.trimRight());
          continue;
        }

        structuredHits++;
        inNoteSection = false;

        if (isHeaderKey) {
          if (keyLower == 'title' ||
              keyLower == 'name' ||
              keyLower == '标题' ||
              keyLower == '名称' ||
              keyLower == '头衔') {
            if (title.isEmpty) title = val;
            continue;
          }
          if (keyLower == 'category' ||
              keyLower == 'type' ||
              keyLower == '分类' ||
              keyLower == '类别') {
            catRaw = val;
            continue;
          }
          if (keyLower == 'favorite' || keyLower == 'fav' || keyLower == '收藏') {
            final vLow = val.toLowerCase();
            isFavorite =
                vLow == '是' || vLow == 'true' || vLow == '1' || vLow == 'yes';
            continue;
          }
          if (keyLower == 'archived' ||
              keyLower == 'isarchived' ||
              keyLower == '归档' ||
              keyLower == '已归档') {
            final vLow = val.toLowerCase();
            isArchived =
                vLow == '是' || vLow == 'true' || vLow == '1' || vLow == 'yes';
            continue;
          }
          if (keyLower == 'tags' ||
              keyLower == 'tag' ||
              keyLower == '标签' ||
              keyLower == 'folders') {
            tags.addAll(
              val
                  .split(_tagSplitCommaSemiCn)
                  .map((t) => t.trim())
                  .where((t) => t.isNotEmpty),
            );
            continue;
          }
        }

        if (role == _FieldRole.note) {
          inNoteSection = true;
          if (val.isNotEmpty) noteLines.add(val);
          continue;
        }

        if (val.isEmpty) continue;

        switch (role) {
          case _FieldRole.username:
            if (username.isEmpty) {
              username = val;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIdx++}',
                label: cleanKey,
                value: val,
                type: FieldType.text,
                isSensitive: starSensitive,
                isCustom: true,
              ));
            }
          case _FieldRole.email:
            if (email.isEmpty) {
              email = val;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIdx++}',
                label: cleanKey,
                value: val,
                type: FieldType.email,
                isSensitive: starSensitive,
                isCustom: true,
              ));
            }
          case _FieldRole.password:
            if (password.isEmpty) {
              password = val;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIdx++}',
                label: cleanKey,
                value: val,
                type: FieldType.password,
                isSensitive: true,
                isCustom: true,
              ));
            }
          case _FieldRole.url:
            if (url.isEmpty) {
              url = val;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIdx++}',
                label: cleanKey,
                value: val,
                type: FieldType.url,
                isSensitive: starSensitive,
                isCustom: true,
              ));
            }
          case _FieldRole.totp:
            if (totp.isEmpty) {
              totp = val;
            } else {
              extraFields.add(ItemField(
                id: 'custom_${customIdx++}',
                label: cleanKey,
                value: val,
                type: FieldType.totp,
                isSensitive: true,
                isCustom: true,
              ));
            }
          case _FieldRole.note:
            noteLines.add(val);
          case _FieldRole.passkey:
            extraFields.add(ItemField(
              id: 'custom_${customIdx++}',
              label: cleanKey,
              value: val,
              type: FieldType.passkey,
              isSensitive: true,
              isCustom: true,
            ));
          default:
            extraFields.add(ItemField(
              id: 'custom_${customIdx++}',
              label: cleanKey,
              value: val,
              type: _fieldTypeForRole(role),
              isSensitive: starSensitive || _isSensitiveRole(role),
              isCustom: true,
            ));
        }
      }

      final hasContent = structuredHits > 0 &&
          (title.isNotEmpty ||
              username.isNotEmpty ||
              email.isNotEmpty ||
              password.isNotEmpty ||
              url.isNotEmpty ||
              totp.isNotEmpty ||
              noteLines.isNotEmpty ||
              extraFields.isNotEmpty);

      if (!hasContent) {
        skipped++;
        continue;
      }

      final noteStr = noteLines.join('\n').trim();
      final category = catRaw.isNotEmpty
          ? _parseCategory(catRaw)
          : _inferCategory(
              username: username,
              email: email,
              password: password,
              url: url,
              totp: totp,
              note: noteStr,
              extraFields: extraFields,
            );
      final resolvedTitle = title.isNotEmpty
          ? title
          : (url.isNotEmpty
              ? url
              : (email.isNotEmpty ? email : '导入条目 #${items.length + 1}'));

      items.add(
        VaultItem(
          id: _uuid.v4(),
          vaultId: vaultId,
          category: category,
          title: resolvedTitle,
          fields: _buildStandardFields(
            category: category,
            username: username,
            email: email,
            password: password,
            url: url,
            totp: totp,
            note: noteStr,
            extraFields: extraFields,
          ),
          tags: tags.toSet().toList(),
          isFavorite: isFavorite,
          isArchived: isArchived,
          iconName: category == ItemCategory.login
              ? _matchLoginIconByUrl(url, resolvedTitle)
              : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    if (items.isNotEmpty) {
      return VaultImportResult(
        items: items,
        detectedFormat: '结构化 TXT',
        skippedCount: skipped,
      );
    }

    // Fallback: TSV or CSV content saved with `.txt` extension
    final csvFallback = importFromCsv(normalized, vaultId: vaultId);
    if (csvFallback.items.isNotEmpty) {
      return VaultImportResult(
        items: csvFallback.items,
        detectedFormat: '${csvFallback.detectedFormat} (TXT)',
        skippedCount: csvFallback.skippedCount,
      );
    }

    return const VaultImportResult(items: [], detectedFormat: '未识别 TXT');
  }

  static ({String key, String value})? _splitKeyValueLine(String rawLine) {
    final line = rawLine.trimLeft();
    if (line.isEmpty) return null;
    // Do not misinterpret bare URLs/URIs as Key:Value
    final lower = line.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('otpauth://') ||
        lower.startsWith('otpauth-migration://')) {
      return null;
    }

    var sepIdx = -1;
    final colonAscii = line.indexOf(':');
    final colonFull = line.indexOf('：');
    if (colonAscii > 0 && colonFull > 0) {
      sepIdx = colonAscii < colonFull ? colonAscii : colonFull;
    } else if (colonAscii > 0) {
      sepIdx = colonAscii;
    } else if (colonFull > 0) {
      sepIdx = colonFull;
    }

    if (sepIdx <= 0) {
      final eqIdx = line.indexOf('=');
      if (eqIdx > 0 && eqIdx <= 40) {
        final k = line.substring(0, eqIdx).trim();
        final v = line.substring(eqIdx + 1).trim();
        if (k.isNotEmpty && !k.contains('://')) {
          return (key: k, value: v);
        }
      }
      return null;
    }

    final key = line.substring(0, sepIdx).trim();
    if (key.isEmpty || key.length > 40 || key.contains('//')) {
      return null;
    }
    final value = line.substring(sepIdx + 1);
    final keyLower = key.toLowerCase();
    final isPwdLike = keyLower == 'password' ||
        keyLower == 'passwd' ||
        keyLower == 'pwd' ||
        keyLower == 'pass' ||
        key == '密码';
    return (key: key, value: isPwdLike ? value.replaceFirst(RegExp(r'^ '), '') : value.trim());
  }

  // ---------------------------------------------------------------------------
  // Shared Classification & Item Construction Helpers
  // ---------------------------------------------------------------------------

  static _FieldRole _classifyEnpassJsonType(String rawType, String label) {
    switch (rawType) {
      case 'username':
        return _FieldRole.username;
      case 'email':
        return _FieldRole.email;
      case 'password':
        return _FieldRole.password;
      case 'url':
        return _FieldRole.url;
      case 'totp':
        return _FieldRole.totp;
      case 'phone':
        return _FieldRole.phone;
      case 'ccnum':
      case 'card_number':
        return _FieldRole.cardNumber;
      case 'pin':
      case 'cccvc':
      case 'cvv':
        return _FieldRole.pin;
      case 'date':
      case 'ccexpiry':
        return _FieldRole.date;
      case 'multiline':
      case 'note':
        return _FieldRole.note;
      case 'passkey':
        return _FieldRole.passkey;
      default:
        return _classifyFieldRole(label);
    }
  }

  static _FieldRole _classifyFieldRole(String rawLabel) {
    final l = rawLabel.trim().toLowerCase();
    if (l.isEmpty) return _FieldRole.custom;

    if (l == 'username' ||
        l == 'user' ||
        l == 'user name' ||
        l == 'login' ||
        l == 'login name' ||
        l == '用户名' ||
        l == '用户名 / 账号' ||
        l == '账号' ||
        l == '帐户' ||
        l == '账户' ||
        l.contains('用户名')) {
      return _FieldRole.username;
    }
    if (l == 'email' ||
        l == 'e-mail' ||
        l == 'email address' ||
        l == '邮箱' ||
        l == '电子邮箱' ||
        l == '电子邮件' ||
        l.contains('邮箱')) {
      return _FieldRole.email;
    }
    if (l == 'password' ||
        l == 'pass' ||
        l == 'pwd' ||
        l == '密码' ||
        l == '登录密码' ||
        l == 'wi-fi 密码' ||
        l == '口令') {
      return _FieldRole.password;
    }
    if (l == 'url' ||
        l == 'uri' ||
        l == 'website' ||
        l == 'web site' ||
        l == 'homepage' ||
        l == '网站' ||
        l == '网址' ||
        l == '网址 (url)' ||
        l == '关联网址 (url)' ||
        l == '官网 / 下载地址' ||
        l == '链接') {
      return _FieldRole.url;
    }
    if (l == 'totp' ||
        l == 'otp' ||
        l == '2fa' ||
        l == 'one-time password' ||
        l == '动态验证码' ||
        l == '动态验证码 (totp)' ||
        l == '一次性密码' ||
        l.contains('totp')) {
      return _FieldRole.totp;
    }
    if (l == 'note' ||
        l == 'notes' ||
        l == 'extra' ||
        l == 'comment' ||
        l == 'comments' ||
        l == '备注' ||
        l == '笔记' ||
        l == '加密笔记内容' ||
        l == '其他详细信息') {
      return _FieldRole.note;
    }
    if (l == 'phone' ||
        l == 'mobile' ||
        l == 'telephone' ||
        l.contains('手机') ||
        l.contains('电话')) {
      return _FieldRole.phone;
    }
    if (l == 'card number' || l == '卡号' || l == '银行账号') {
      return _FieldRole.cardNumber;
    }
    if (l == 'pin' ||
        l == 'cvv' ||
        l == 'cvc' ||
        l.contains('安全码') ||
        l.contains('取款密码')) {
      return _FieldRole.pin;
    }
    if (l == 'expiry' ||
        l == 'expiration' ||
        l.contains('有效期') ||
        l.contains('到期日期') ||
        l.contains('日期')) {
      return _FieldRole.date;
    }
    if (l == 'passkey' ||
        l == '通行密钥' ||
        l == '通行密钥 / 公钥' ||
        l == '密钥 / passkey' ||
        l.contains('passkey') ||
        l.contains('通行密钥')) {
      return _FieldRole.passkey;
    }
    return _FieldRole.custom;
  }

  static FieldType _fieldTypeForRole(_FieldRole role) {
    switch (role) {
      case _FieldRole.username:
      case _FieldRole.custom:
        return FieldType.text;
      case _FieldRole.email:
        return FieldType.email;
      case _FieldRole.password:
        return FieldType.password;
      case _FieldRole.url:
        return FieldType.url;
      case _FieldRole.totp:
        return FieldType.totp;
      case _FieldRole.note:
        return FieldType.note;
      case _FieldRole.phone:
        return FieldType.phone;
      case _FieldRole.cardNumber:
        return FieldType.cardNumber;
      case _FieldRole.pin:
        return FieldType.pin;
      case _FieldRole.date:
        return FieldType.date;
      case _FieldRole.passkey:
        return FieldType.passkey;
    }
  }

  static bool _isSensitiveRole(_FieldRole role) {
    return role == _FieldRole.password ||
        role == _FieldRole.totp ||
        role == _FieldRole.cardNumber ||
        role == _FieldRole.pin ||
        role == _FieldRole.passkey;
  }

  static ItemCategory _parseCategory(String raw) {
    var clean = raw.trim();
    if (clean.isEmpty) return ItemCategory.login;

    // Extract `(id)` from formats like `登录 (login)`
    final parenMatch = _categoryParenPattern.firstMatch(clean);
    if (parenMatch != null) {
      clean = parenMatch.group(1)!;
    }

    final lower = clean.toLowerCase();
    for (final c in ItemCategory.values) {
      if (c.id.toLowerCase() == lower || c.label.toLowerCase() == lower) {
        return c;
      }
    }

    if (lower.contains('credit') || lower.contains('card') || lower.contains('信用')) {
      return ItemCategory.creditCard;
    }
    if (lower.contains('ident') || lower.contains('身份')) {
      return ItemCategory.identity;
    }
    if (lower.contains('note') || lower.contains('备注') || lower.contains('笔记')) {
      return ItemCategory.secureNote;
    }
    if (lower == 'password' || lower == '密码') {
      return ItemCategory.password;
    }
    if (lower.contains('bank') || lower.contains('finance') || lower.contains('财务')) {
      return ItemCategory.bankAccount;
    }
    if (lower.contains('licens') || lower.contains('许可')) {
      return ItemCategory.license;
    }
    if (lower.contains('passport') ||
        lower.contains('travel') ||
        lower.contains('旅游') ||
        lower.contains('护照')) {
      return ItemCategory.passport;
    }
    if (lower.contains('computer') || lower.contains('server') || lower.contains('电脑')) {
      return ItemCategory.computer;
    }
    if (lower.contains('wifi') || lower.contains('wi-fi')) {
      return ItemCategory.wifi;
    }
    if (lower.contains('misc') || lower.contains('other') || lower.contains('杂项')) {
      return ItemCategory.misc;
    }
    if (lower.contains('passkey') ||
        lower.contains('通行密钥') ||
        lower == '密钥') {
      return ItemCategory.passkey;
    }
    return ItemCategory.login;
  }

  static ItemCategory _inferCategory({
    required String username,
    required String email,
    required String password,
    required String url,
    required String totp,
    required String note,
    List<ItemField> extraFields = const [],
  }) {
    if (extraFields.any((f) => f.type == FieldType.cardNumber)) {
      return ItemCategory.creditCard;
    }
    if (username.isEmpty &&
        email.isEmpty &&
        password.isEmpty &&
        url.isEmpty &&
        totp.isEmpty &&
        extraFields.isEmpty &&
        note.isNotEmpty) {
      return ItemCategory.secureNote;
    }
    if (username.isEmpty &&
        email.isEmpty &&
        password.isNotEmpty &&
        totp.isEmpty &&
        extraFields.isEmpty) {
      return ItemCategory.password;
    }
    return ItemCategory.login;
  }

  static List<ItemField> _buildStandardFields({
    required ItemCategory category,
    required String username,
    required String email,
    required String password,
    required String url,
    required String totp,
    required String note,
    List<ItemField> extraFields = const [],
  }) {
    if (category == ItemCategory.secureNote) {
      return [
        ItemField(
          id: 'note',
          label: '加密笔记内容',
          value: note,
          type: FieldType.note,
          isSensitive: true,
        ),
        ...extraFields,
      ];
    }

    if (category != ItemCategory.login) {
      final templateFields = ItemTemplates.defaultFieldsFor(category);
      final remainingExtras = List<ItemField>.from(extraFields);
      final mapped = <ItemField>[];
      var usedUser = false;
      var usedEmail = false;
      var usedPwd = false;
      var usedUrl = false;
      var usedTotp = false;
      var usedNote = false;
      for (final tf in templateFields) {
        String val = tf.value;
        if (!usedEmail && tf.type == FieldType.email && email.isNotEmpty) {
          val = email;
          usedEmail = true;
        } else if (!usedPwd && tf.type == FieldType.password && password.isNotEmpty) {
          val = password;
          usedPwd = true;
        } else if (!usedUrl && tf.type == FieldType.url && url.isNotEmpty) {
          val = url;
          usedUrl = true;
        } else if (!usedTotp && tf.type == FieldType.totp && totp.isNotEmpty) {
          val = totp;
          usedTotp = true;
        } else if (!usedNote && tf.type == FieldType.note && note.isNotEmpty) {
          val = note;
          usedNote = true;
        } else if (!usedUser &&
            tf.type == FieldType.text &&
            (tf.id == 'username' || tf.id == 'user') &&
            username.isNotEmpty) {
          val = username;
          usedUser = true;
        } else if (val.isEmpty && remainingExtras.isNotEmpty) {
          final tfLabelNorm = tf.label.trim().toLowerCase();
          final matchIdx = remainingExtras.indexWhere((ef) {
            final efLabelNorm = ef.label.trim().toLowerCase();
            if (efLabelNorm == tfLabelNorm) return true;
            if (ef.id == tf.id) return true;
            return tfLabelNorm.isNotEmpty &&
                efLabelNorm.isNotEmpty &&
                (efLabelNorm.contains(tfLabelNorm) ||
                    tfLabelNorm.contains(efLabelNorm));
          });
          if (matchIdx >= 0) {
            val = remainingExtras.removeAt(matchIdx).value;
          }
        }
        mapped.add(val == tf.value ? tf : tf.copyWith(value: val));
      }
      final leftover = <ItemField>[
        if (!usedUser && username.isNotEmpty)
          ItemField(id: 'username', label: '用户名 / 账号', value: username, type: FieldType.text),
        if (!usedEmail && email.isNotEmpty)
          ItemField(id: 'email', label: '邮箱', value: email, type: FieldType.email),
        if (!usedPwd && password.isNotEmpty)
          ItemField(id: 'password', label: '密码', value: password, type: FieldType.password, isSensitive: true),
        if (!usedUrl && url.isNotEmpty)
          ItemField(id: 'url', label: '网址 (URL)', value: url, type: FieldType.url),
        if (!usedTotp && totp.isNotEmpty)
          ItemField(id: 'totp', label: '动态验证码 (TOTP)', value: totp, type: FieldType.totp, isSensitive: true),
        if (!usedNote && note.isNotEmpty)
          ItemField(id: 'note', label: '备注', value: note, type: FieldType.note),
      ];
      return [...mapped, ...leftover, ...remainingExtras];
    }

    return [
      ItemField(
        id: 'username',
        label: '用户名 / 账号',
        value: username,
        type: FieldType.text,
      ),
      ItemField(
        id: 'email',
        label: '邮箱',
        value: email,
        type: FieldType.email,
      ),
      const ItemField(
        id: 'phone',
        label: '手机号',
        value: '',
        type: FieldType.phone,
      ),
      ItemField(
        id: 'password',
        label: '密码',
        value: password,
        type: FieldType.password,
        isSensitive: true,
      ),
      ItemField(
        id: 'url',
        label: '网址 (URL)',
        value: url,
        type: FieldType.url,
      ),
      ItemField(
        id: 'totp',
        label: '动态验证码 (TOTP)',
        value: totp,
        type: FieldType.totp,
        isSensitive: true,
      ),
      ItemField(
        id: 'note',
        label: '备注',
        value: note,
        type: FieldType.note,
      ),
      ...extraFields,
    ];
  }

  static final ({
    Map<String, String> exactHostToId,
    Map<String, String> idPartToId,
    Map<String, String> keywordHostToId,
  }) _loginIconLookup = () {
    final exactHostToId = <String, String>{};
    final idPartToId = <String, String>{};
    final keywordHostToId = <String, String>{};
    for (final tpl in LoginTemplates.all) {
      final tplHost = Uri.tryParse(tpl.url)?.host.toLowerCase() ?? '';
      if (tplHost.isNotEmpty) {
        exactHostToId.putIfAbsent(tplHost, () => tpl.id);
      }
      if (tpl.id.length >= 4) {
        idPartToId.putIfAbsent(tpl.id.toLowerCase(), () => tpl.id);
      }
      for (final kw in tpl.keywords) {
        final k = kw.toLowerCase();
        if (k.contains('.')) {
          keywordHostToId.putIfAbsent(k, () => tpl.id);
        }
      }
    }
    return (
      exactHostToId: exactHostToId,
      idPartToId: idPartToId,
      keywordHostToId: keywordHostToId,
    );
  }();

  static String? _matchLoginIconByUrl(String url, String title) {
    final trimmedUrl = url.trim();
    if (trimmedUrl.isEmpty) return null;
    final uri = Uri.tryParse(
      trimmedUrl.contains('://') ? trimmedUrl : 'https://$trimmedUrl',
    );
    final host = uri?.host.toLowerCase() ?? '';
    if (host.isEmpty) return null;

    final lookup = _loginIconLookup;
    final direct = lookup.exactHostToId[host];
    if (direct != null) return direct;

    // Walk suffix boundaries of `host` (e.g. a.b.github.com -> b.github.com -> github.com)
    var dotIdx = host.indexOf('.');
    while (dotIdx >= 0 && dotIdx + 1 < host.length) {
      final suffix = host.substring(dotIdx + 1);
      final hit = lookup.exactHostToId[suffix];
      if (hit != null) return hit;
      dotIdx = host.indexOf('.', dotIdx + 1);
    }

    for (final part in host.split('.')) {
      final hit = lookup.idPartToId[part];
      if (hit != null) return hit;
    }

    final kwDirect = lookup.keywordHostToId[host];
    if (kwDirect != null) return kwDirect;
    dotIdx = host.indexOf('.');
    while (dotIdx >= 0 && dotIdx + 1 < host.length) {
      final suffix = host.substring(dotIdx + 1);
      final hit = lookup.keywordHostToId[suffix];
      if (hit != null) return hit;
      dotIdx = host.indexOf('.', dotIdx + 1);
    }
    return null;
  }

  static const Set<String> _tabularHeaderTokens = {
    'title',
    'name',
    'account',
    'account name',
    'service',
    'site name',
    '标题',
    '名称',
    '头衔',
    '站点名称',
    '网站名称',
    'category',
    'type',
    '分类',
    '类别',
    'username',
    'login_username',
    'user',
    'user name',
    'login',
    'login name',
    '用户名',
    '账号',
    '登录账号',
    '帐户',
    '账户',
    'email',
    'e-mail',
    'email address',
    'user email',
    'login email',
    '邮箱',
    '登录邮箱',
    '电子邮箱',
    '电子邮件',
    'password',
    'login_password',
    'login password',
    'login pass',
    'pass',
    'pwd',
    '密码',
    '登录密码',
    '口令',
    'url',
    'login_uri',
    'uri',
    'website',
    'web site',
    'homepage',
    '网址',
    '登录网址',
    '网站',
    '链接',
    'totp',
    'login_totp',
    'otp',
    'otpauth',
    'otpsecret',
    'otp_secret',
    '2fa',
    '动态验证码',
    '验证码',
    'notes',
    'note',
    'extra',
    'comments',
    'comment',
    '备注',
    '笔记',
    '其他详细信息',
    'tags',
    'tag',
    'folders',
    'folder',
    'group',
    'grouping',
    '标签',
    '分组',
    '文件夹',
    'favorite',
    'fav',
    'starred',
    '收藏',
    'httprealm',
    'formactionorigin',
    'guid',
    'timecreated',
    'timelastused',
    'timepasswordchanged',
    'reprompt',
    'fields',
    'archived',
    'icon',
    'created',
    'last modified',
  };

  static const Set<String> _extraEnpassLabels = {
    'ssid',
    'ip',
    'host',
    'port',
    'license',
    'key',
    'iban',
    'swift',
    '持卡人姓名',
    '银行名称',
    '开户行',
    '软件名称',
    '序列号',
    '护照号',
  };

  static const Set<String> _ignoredMetadataColumns = {
    'httprealm',
    'formactionorigin',
    'guid',
    'timecreated',
    'timelastused',
    'timepasswordchanged',
    'reprompt',
    'archived',
    'icon',
    'created',
    'last modified',
  };
}
