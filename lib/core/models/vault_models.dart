import 'dart:convert';

import '../utils/text_encoding_repair.dart';

/// Enpass-inspired item categories (preserving all legacy IDs).
enum ItemCategory {
  login('login', '登录', 'login'),
  creditCard('creditCard', '信用卡', 'credit_card'),
  identity('identity', '身份', 'badge'),
  secureNote('secureNote', '备注', 'note'),
  password('password', '密码', 'password'),
  bankAccount('bankAccount', '财务', 'account_balance'),
  license('license', '许可证', 'key'),
  passport('passport', '旅游 / 护照', 'flight'),
  computer('computer', '电脑', 'computer'),
  wifi('wifi', 'Wi-Fi', 'wifi'),
  misc('misc', '杂项', 'extension'),
  passkey('passkey', '密钥', 'passkey');

  const ItemCategory(this.id, this.label, this.iconName);
  final String id;
  final String label;
  final String iconName;

  static final Map<String, ItemCategory> _byId = {
    for (final c in ItemCategory.values) c.id: c,
  };

  static ItemCategory fromId(String? id) {
    if (id == null) return ItemCategory.login;
    return _byId[id] ?? ItemCategory.login;
  }
}

/// Supported field input and display semantics.
enum FieldType {
  text('text'),
  password('password'),
  url('url'),
  email('email'),
  totp('totp'),
  date('date'),
  note('note'),
  cardNumber('cardNumber'),
  pin('pin'),
  phone('phone'),
  passkey('passkey');

  const FieldType(this.id);
  final String id;

  static final Map<String, FieldType> _byId = {
    for (final t in FieldType.values) t.id: t,
  };

  static FieldType fromId(String? id) {
    if (id == null) return FieldType.text;
    return _byId[id] ?? FieldType.text;
  }
}

/// A single field within a vault item.
class ItemField {
  const ItemField({
    required this.id,
    required this.label,
    required this.value,
    required this.type,
    this.isSensitive = false,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final String value;
  final FieldType type;
  final bool isSensitive;
  final bool isCustom;

  ItemField copyWith({
    String? id,
    String? label,
    String? value,
    FieldType? type,
    bool? isSensitive,
    bool? isCustom,
  }) {
    return ItemField(
      id: id ?? this.id,
      label: label ?? this.label,
      value: value ?? this.value,
      type: type ?? this.type,
      isSensitive: isSensitive ?? this.isSensitive,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'value': value,
        'type': type.id,
        'isSensitive': isSensitive,
        'isCustom': isCustom,
      };

  factory ItemField.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final label = json['label'];
    final value = json['value'];
    if (id is! String || id.isEmpty || label is! String || value is! String) {
      throw const FormatException('ItemField 缺少必填字段或类型无效');
    }
    return ItemField(
      id: id,
      label: label,
      value: value,
      type: FieldType.fromId(json['type'] as String?),
      isSensitive: json['isSensitive'] as bool? ?? false,
      isCustom: json['isCustom'] as bool? ?? false,
    );
  }
}

/// Historical password entry recorded when a password field changes.
class PasswordHistoryEntry {
  const PasswordHistoryEntry({
    required this.value,
    required this.changedAt,
  });

  final String value;
  final DateTime changedAt;

  Map<String, dynamic> toJson() => {
        'value': value,
        'changedAt': changedAt.toUtc().toIso8601String(),
      };

  factory PasswordHistoryEntry.fromJson(Map<String, dynamic> json) {
    final value = json['value'];
    final changedAtRaw = json['changedAt'];
    final changedAt =
        changedAtRaw is String ? DateTime.tryParse(changedAtRaw)?.toUtc() : null;
    if (value is! String || changedAt == null) {
      throw const FormatException('PasswordHistoryEntry 缺少必填字段或时间戳无效');
    }
    return PasswordHistoryEntry(
      value: value,
      changedAt: changedAt,
    );
  }
}

/// Encrypted binary file attachment metadata stored inside an item.
class VaultAttachment {
  const VaultAttachment({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.sha256Hex,
    this.chunkSize = 65536,
    required this.chunkCount,
    required this.createdAt,
  });

  final String id;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String sha256Hex;
  final int chunkSize;
  final int chunkCount;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'mimeType': mimeType,
        'sizeBytes': sizeBytes,
        'sha256Hex': sha256Hex,
        'chunkSize': chunkSize,
        'chunkCount': chunkCount,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  static final RegExp _safeAttachmentIdRegex = RegExp(r'^[a-zA-Z0-9_-]+$');

  factory VaultAttachment.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final sha256Hex = json['sha256Hex'];
    final sizeBytes = json['sizeBytes'];
    final chunkSize = json['chunkSize'] ?? 65536;
    final chunkCount = json['chunkCount'];
    final createdAtRaw = json['createdAt'];
    final createdAt =
        createdAtRaw is String ? DateTime.tryParse(createdAtRaw)?.toUtc() : null;
    if (id is! String ||
        id.isEmpty ||
        !_safeAttachmentIdRegex.hasMatch(id) ||
        sha256Hex is! String ||
        sha256Hex.isEmpty ||
        sizeBytes is! int ||
        sizeBytes < 0 ||
        sizeBytes > 50 * 1024 * 1024 ||
        chunkSize is! int ||
        chunkSize < 1024 ||
        chunkSize > 1024 * 1024 ||
        chunkCount is! int ||
        chunkCount < 1 ||
        createdAt == null) {
      throw const FormatException('VaultAttachment 缺少必填字段、数值越界或时间戳无效');
    }
    final expectedChunks =
        sizeBytes == 0 ? 1 : ((sizeBytes + chunkSize - 1) ~/ chunkSize);
    if (chunkCount != expectedChunks) {
      throw const FormatException('VaultAttachment 分块数量与文件字节长度不匹配');
    }
    return VaultAttachment(
      id: id,
      fileName: json['fileName'] as String? ?? 'attachment.bin',
      mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
      sizeBytes: sizeBytes,
      sha256Hex: sha256Hex,
      chunkSize: chunkSize,
      chunkCount: chunkCount,
      createdAt: createdAt,
    );
  }
}

/// Core vault entry supporting templates, custom fields, tags, attachments, and tombstones.
class VaultItem {
  const VaultItem({
    required this.id,
    required this.vaultId,
    required this.category,
    required this.title,
    this.subtitle = '',
    required this.fields,
    this.tags = const [],
    this.isFavorite = false,
    this.isArchived = false,
    this.deletedAt,
    required this.createdAt,
    required this.updatedAt,
    this.passwordHistory = const [],
    this.attachments = const [],
    this.itemHlc = '',
    this.fieldHlcs = const {},
    this.iconName,
  });

  final String id;
  final String vaultId;
  final ItemCategory category;
  final String title;
  final String subtitle;
  final List<ItemField> fields;
  final List<String> tags;
  final bool isFavorite;
  final bool isArchived;
  final DateTime? deletedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<PasswordHistoryEntry> passwordHistory;
  final List<VaultAttachment> attachments;
  final String itemHlc;
  final Map<String, String> fieldHlcs;
  final String? iconName;

  bool get isDeleted => deletedAt != null;

  bool get hasPasskey =>
      category == ItemCategory.passkey ||
      fields.any(
        (f) => f.type == FieldType.passkey && f.value.trim().isNotEmpty,
      );

  bool get hasAttachments => attachments.isNotEmpty;

  String get derivedSubtitle {
    if (subtitle.trim().isNotEmpty) return subtitle;
    for (final f in fields) {
      if (!f.isSensitive &&
          f.value.trim().isNotEmpty &&
          (f.type == FieldType.email ||
              f.type == FieldType.phone ||
              f.type == FieldType.text ||
              f.type == FieldType.url)) {
        return f.value.trim();
      }
    }
    return category.label;
  }

  ItemField? firstFieldOfType(FieldType type) {
    for (final f in fields) {
      if (f.type == type && f.value.trim().isNotEmpty) return f;
    }
    return null;
  }

  String? get primaryEmail => firstFieldOfType(FieldType.email)?.value.trim();

  String? get primaryPhone => firstFieldOfType(FieldType.phone)?.value.trim();

  /// Preferred login identifier for autofill: Email > Phone > Username/Account.
  String? get preferredAutofillAccount =>
      primaryEmail ?? primaryPhone ?? primaryUsername;

  static bool _isAccountCandidateField(ItemField f) {
    if (f.value.trim().isEmpty || f.isSensitive) return false;
    return f.type != FieldType.password &&
        f.type != FieldType.pin &&
        f.type != FieldType.totp &&
        f.type != FieldType.cardNumber &&
        f.type != FieldType.passkey &&
        f.type != FieldType.note;
  }

  String? get primaryUsername {
    for (final f in fields) {
      if (!_isAccountCandidateField(f)) continue;
      if (f.id == 'username' ||
          f.id == 'account' ||
          f.type == FieldType.email ||
          f.type == FieldType.phone ||
          f.label.contains('用户名') ||
          f.label.contains('账号') ||
          f.label.contains('手机') ||
          f.label.toLowerCase().contains('user')) {
        return f.value.trim();
      }
    }
    return null;
  }

  /// Explicit non-email username/account field value for the "复制用户名" menu action.
  String? get copyableUsername {
    for (final f in fields) {
      if (!_isAccountCandidateField(f) || f.type == FieldType.email) continue;
      if (f.id == 'username' ||
          f.id == 'account' ||
          f.label.contains('用户名') ||
          f.label.contains('账号') ||
          f.label.toLowerCase().contains('user')) {
        return f.value.trim();
      }
    }
    return null;
  }

  String? get primaryPassword => firstFieldOfType(FieldType.password)?.value;
  String? get primaryUrl => firstFieldOfType(FieldType.url)?.value;
  String? get primaryTotp {
    final explicit = firstFieldOfType(FieldType.totp)?.value;
    if (explicit != null) return explicit;
    for (final f in fields) {
      final trimmed = f.value.trim();
      if (trimmed.toLowerCase().startsWith('otpauth://totp/')) {
        return trimmed;
      }
    }
    return null;
  }

  VaultItem copyWith({
    String? id,
    String? vaultId,
    ItemCategory? category,
    String? title,
    String? subtitle,
    List<ItemField>? fields,
    List<String>? tags,
    bool? isFavorite,
    bool? isArchived,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<PasswordHistoryEntry>? passwordHistory,
    List<VaultAttachment>? attachments,
    String? itemHlc,
    Map<String, String>? fieldHlcs,
    String? iconName,
    bool clearIconName = false,
  }) {
    return VaultItem(
      id: id ?? this.id,
      vaultId: vaultId ?? this.vaultId,
      category: category ?? this.category,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      fields: fields ?? this.fields,
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      isArchived: isArchived ?? this.isArchived,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      passwordHistory: passwordHistory ?? this.passwordHistory,
      attachments: attachments ?? this.attachments,
      itemHlc: itemHlc ?? this.itemHlc,
      fieldHlcs: fieldHlcs ?? this.fieldHlcs,
      iconName: clearIconName ? null : (iconName ?? this.iconName),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'vaultId': vaultId,
        'category': category.id,
        'title': title,
        'subtitle': subtitle,
        'fields': fields.map((f) => f.toJson()).toList(),
        'tags': tags,
        'isFavorite': isFavorite,
        'isArchived': isArchived,
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'passwordHistory': passwordHistory.map((h) => h.toJson()).toList(),
        if (attachments.isNotEmpty)
          'attachments': attachments.map((a) => a.toJson()).toList(),
        if (itemHlc.isNotEmpty) 'itemHlc': itemHlc,
        if (fieldHlcs.isNotEmpty) 'fieldHlcs': fieldHlcs,
        'iconName': iconName,
      };

  factory VaultItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final vaultId = json['vaultId'];
    final createdAtRaw = json['createdAt'];
    final updatedAtRaw = json['updatedAt'];
    final createdAt =
        createdAtRaw is String ? DateTime.tryParse(createdAtRaw)?.toUtc() : null;
    final updatedAt =
        updatedAtRaw is String ? DateTime.tryParse(updatedAtRaw)?.toUtc() : null;
    if (id is! String ||
        id.isEmpty ||
        vaultId is! String ||
        vaultId.isEmpty ||
        createdAt == null ||
        updatedAt == null) {
      throw const FormatException('VaultItem 缺少必填 ID 或时间戳无效');
    }
    final deletedRaw = json['deletedAt'];
    DateTime? deletedAt;
    if (deletedRaw != null) {
      if (deletedRaw is! String) {
        throw const FormatException('VaultItem.deletedAt 类型无效');
      }
      deletedAt = DateTime.tryParse(deletedRaw)?.toUtc();
      if (deletedAt == null) {
        throw const FormatException('VaultItem.deletedAt 时间戳无效');
      }
    }
    return VaultItem(
      id: id,
      vaultId: vaultId,
      category: ItemCategory.fromId(json['category'] as String?),
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      fields: (json['fields'] as List<dynamic>? ?? const [])
          .map((e) => ItemField.fromJson(e as Map<String, dynamic>))
          .toList(),
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      isFavorite: json['isFavorite'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
      deletedAt: deletedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      passwordHistory: (json['passwordHistory'] as List<dynamic>? ?? const [])
          .map((e) => PasswordHistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      attachments: (json['attachments'] as List<dynamic>? ?? const [])
          .map((e) => VaultAttachment.fromJson(e as Map<String, dynamic>))
          .toList(),
      itemHlc: json['itemHlc'] as String? ?? '',
      fieldHlcs: (json['fieldHlcs'] as Map<String, dynamic>? ?? const {})
          .map((k, v) => MapEntry(k, v.toString())),
      iconName: json['iconName'] as String?,
    );
  }
}

/// Decrypted payload stored inside a `.vpx` vault container.
class VaultData {
  const VaultData({
    required this.vaultId,
    this.schemaVersion = 1,
    required this.items,
    required this.updatedAt,
  });

  final String vaultId;
  final int schemaVersion;
  final List<VaultItem> items;
  final DateTime updatedAt;

  VaultData copyWith({
    String? vaultId,
    int? schemaVersion,
    List<VaultItem>? items,
    DateTime? updatedAt,
  }) {
    return VaultData(
      vaultId: vaultId ?? this.vaultId,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      items: items ?? this.items,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'vaultId': vaultId,
        'schemaVersion': schemaVersion,
        'items': items.map((e) => e.toJson()).toList(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory VaultData.fromJson(Map<String, dynamic> json) {
    final vaultId = json['vaultId'];
    final schemaVersion = json['schemaVersion'];
    final itemsRaw = json['items'];
    final updatedAtRaw = json['updatedAt'];
    final updatedAt =
        updatedAtRaw is String ? DateTime.tryParse(updatedAtRaw)?.toUtc() : null;
    if (vaultId is! String ||
        vaultId.isEmpty ||
        schemaVersion is! int ||
        schemaVersion < 1 ||
        itemsRaw is! List<dynamic> ||
        updatedAt == null) {
      throw const FormatException('VaultData 缺少必填字段或版本号/时间戳无效');
    }
    return VaultData(
      vaultId: vaultId,
      schemaVersion: schemaVersion,
      items: itemsRaw
          .map((e) => VaultItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      updatedAt: updatedAt,
    );
  }

  String toJsonString() => jsonEncode(toJson());
}

/// Non-sensitive local index metadata for a vault.
class VaultSummary {
  const VaultSummary({
    required this.id,
    required this.name,
    this.iconName = 'shield',
    this.colorValue = 0xFF2563EB,
    required this.filePath,
    this.storageEngine = 'sqlcipher',
    this.biometricEnabled = false,
    this.pinEnabled = false,
    this.webDavEnabled = false,
    this.lastSyncedAt,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String iconName;
  final int colorValue;
  final String filePath;
  final String storageEngine; // 'sqlcipher' (v2.0+)
  final bool biometricEnabled;
  final bool pinEnabled;
  final bool webDavEnabled;
  final DateTime? lastSyncedAt;
  final DateTime createdAt;

  VaultSummary copyWith({
    String? id,
    String? name,
    String? iconName,
    int? colorValue,
    String? filePath,
    String? storageEngine,
    bool? biometricEnabled,
    bool? pinEnabled,
    bool? webDavEnabled,
    DateTime? lastSyncedAt,
    bool clearLastSyncedAt = false,
    DateTime? createdAt,
  }) {
    return VaultSummary(
      id: id ?? this.id,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      colorValue: colorValue ?? this.colorValue,
      filePath: filePath ?? this.filePath,
      storageEngine: storageEngine ?? this.storageEngine,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      pinEnabled: pinEnabled ?? this.pinEnabled,
      webDavEnabled: webDavEnabled ?? this.webDavEnabled,
      lastSyncedAt:
          clearLastSyncedAt ? null : (lastSyncedAt ?? this.lastSyncedAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconName': iconName,
        'colorValue': colorValue,
        'filePath': filePath,
        'storageEngine': storageEngine,
        'biometricEnabled': biometricEnabled,
        'pinEnabled': pinEnabled,
        'webDavEnabled': webDavEnabled,
        'lastSyncedAt': lastSyncedAt?.toUtc().toIso8601String(),
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory VaultSummary.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final filePath = json['filePath'];
    final createdAtRaw = json['createdAt'];
    final createdAt =
        createdAtRaw is String ? DateTime.tryParse(createdAtRaw)?.toUtc() : null;
    if (id is! String ||
        id.isEmpty ||
        filePath is! String ||
        filePath.isEmpty ||
        createdAt == null) {
      throw const FormatException('VaultSummary 缺少必填字段或创建时间无效');
    }
    final lastSyncedRaw = json['lastSyncedAt'];
    DateTime? lastSyncedAt;
    if (lastSyncedRaw != null) {
      if (lastSyncedRaw is! String) {
        throw const FormatException('VaultSummary.lastSyncedAt 类型无效');
      }
      lastSyncedAt = DateTime.tryParse(lastSyncedRaw)?.toUtc();
      if (lastSyncedAt == null) {
        throw const FormatException('VaultSummary.lastSyncedAt 时间戳无效');
      }
    }
    final explicitEngine = json['storageEngine'] as String?;
    return VaultSummary(
      id: id,
      name: repairMojibakeText(json['name'] as String? ?? '主保险库'),
      iconName: json['iconName'] as String? ?? 'shield',
      colorValue: json['colorValue'] as int? ?? 0xFF2563EB,
      filePath: filePath,
      storageEngine: explicitEngine ?? 'sqlcipher',
      biometricEnabled: json['biometricEnabled'] as bool? ?? false,
      pinEnabled: json['pinEnabled'] as bool? ?? false,
      webDavEnabled: json['webDavEnabled'] as bool? ?? false,
      lastSyncedAt: lastSyncedAt,
      createdAt: createdAt,
    );
  }
}

/// Provides Enpass-style pre-populated fields for every template category.
class ItemTemplates {
  static List<ItemField> defaultFieldsFor(ItemCategory category) {
    switch (category) {
      case ItemCategory.login:
        return const [
          ItemField(
            id: 'username',
            label: '用户名 / 账号',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'email',
            label: '邮箱',
            value: '',
            type: FieldType.email,
          ),
          ItemField(
            id: 'phone',
            label: '手机号',
            value: '',
            type: FieldType.phone,
          ),
          ItemField(
            id: 'password',
            label: '密码',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'url',
            label: '网址 (URL)',
            value: '',
            type: FieldType.url,
          ),
          ItemField(
            id: 'totp',
            label: '动态验证码 (TOTP)',
            value: '',
            type: FieldType.totp,
            isSensitive: true,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.creditCard:
        return const [
          ItemField(
            id: 'holder',
            label: '持卡人姓名',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'card_number',
            label: '卡号',
            value: '',
            type: FieldType.cardNumber,
            isSensitive: true,
          ),
          ItemField(
            id: 'expiry',
            label: '有效期 (MM/YY)',
            value: '',
            type: FieldType.date,
          ),
          ItemField(
            id: 'cvv',
            label: '安全码 (CVV)',
            value: '',
            type: FieldType.pin,
            isSensitive: true,
          ),
          ItemField(
            id: 'pin',
            label: '取款密码 (PIN)',
            value: '',
            type: FieldType.pin,
            isSensitive: true,
          ),
          ItemField(
            id: 'bank',
            label: '发卡银行',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.bankAccount:
        return const [
          ItemField(
            id: 'bank_name',
            label: '银行名称',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'owner',
            label: '户名',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'account_no',
            label: '银行账号',
            value: '',
            type: FieldType.cardNumber,
            isSensitive: true,
          ),
          ItemField(
            id: 'branch',
            label: '开户行 / Swift',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'pin',
            label: '查询密码 / 网银 PIN',
            value: '',
            type: FieldType.pin,
            isSensitive: true,
          ),
          ItemField(
            id: 'phone',
            label: '预留手机号',
            value: '',
            type: FieldType.phone,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.identity:
        return const [
          ItemField(
            id: 'full_name',
            label: '姓名',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'id_number',
            label: '证件号码',
            value: '',
            type: FieldType.text,
            isSensitive: true,
          ),
          ItemField(
            id: 'phone',
            label: '联系电话',
            value: '',
            type: FieldType.phone,
          ),
          ItemField(
            id: 'email',
            label: '电子邮箱',
            value: '',
            type: FieldType.email,
          ),
          ItemField(
            id: 'address',
            label: '居住地址',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'birthday',
            label: '出生日期',
            value: '',
            type: FieldType.date,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.secureNote:
        return const [
          ItemField(
            id: 'note',
            label: '加密笔记内容',
            value: '',
            type: FieldType.note,
            isSensitive: true,
          ),
        ];
      case ItemCategory.license:
        return const [
          ItemField(
            id: 'product',
            label: '软件名称',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'license_key',
            label: '序列号 / 激活码',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'email',
            label: '授权邮箱',
            value: '',
            type: FieldType.email,
          ),
          ItemField(
            id: 'url',
            label: '官网 / 下载地址',
            value: '',
            type: FieldType.url,
          ),
          ItemField(
            id: 'expiry',
            label: '到期日期',
            value: '',
            type: FieldType.date,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.wifi:
        return const [
          ItemField(
            id: 'ssid',
            label: '网络名称 (SSID)',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'password',
            label: 'Wi-Fi 密码',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'security',
            label: '加密类型',
            value: 'WPA2/WPA3',
            type: FieldType.text,
          ),
          ItemField(
            id: 'router_url',
            label: '路由器管理地址',
            value: 'http://192.168.1.1',
            type: FieldType.url,
          ),
          ItemField(
            id: 'admin_pwd',
            label: '管理员密码',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.passport:
        return const [
          ItemField(
            id: 'full_name',
            label: '持照人姓名',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'passport_no',
            label: '护照号',
            value: '',
            type: FieldType.text,
            isSensitive: true,
          ),
          ItemField(
            id: 'country',
            label: '签发国家 / 地区',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'issued_at',
            label: '签发日期',
            value: '',
            type: FieldType.date,
          ),
          ItemField(
            id: 'expiry',
            label: '有效期至 (YYYY-MM-DD)',
            value: '',
            type: FieldType.date,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.password:
        return const [
          ItemField(
            id: 'password',
            label: '密码',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'url',
            label: '关联网址 (URL)',
            value: '',
            type: FieldType.url,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.computer:
        return const [
          ItemField(
            id: 'host',
            label: '主机名 / IP',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'os',
            label: '操作系统',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'username',
            label: '用户名',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'password',
            label: '登录密码',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'port',
            label: '端口 / SSH',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.misc:
        return const [
          ItemField(
            id: 'account',
            label: '编号 / 账号',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'secret',
            label: '机密内容',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'url',
            label: '相关链接',
            value: '',
            type: FieldType.url,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
      case ItemCategory.passkey:
        return const [
          ItemField(
            id: 'rp_id',
            label: '网站 / 域名 (RP ID)',
            value: '',
            type: FieldType.url,
          ),
          ItemField(
            id: 'username',
            label: '用户名 / 账号',
            value: '',
            type: FieldType.text,
          ),
          ItemField(
            id: 'passkey_id',
            label: '通行密钥 / 公钥',
            value: '',
            type: FieldType.passkey,
            isSensitive: true,
          ),
          ItemField(
            id: 'private_key',
            label: '私钥 / 凭据密钥',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'recovery_code',
            label: '恢复码',
            value: '',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '',
            type: FieldType.note,
          ),
        ];
    }
  }
}
