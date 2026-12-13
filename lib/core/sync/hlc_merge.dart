import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../models/vault_models.dart';
import 'hlc.dart';

/// Field-level Hybrid Logical Clock stamping and CRDT-style LWW merge engine.
class HlcMergeEngine {
  static final Sha256 _sha256 = Sha256();
  static const String kTitle = 'title';
  static const String kSubtitle = 'subtitle';
  static const String kCategory = 'category';
  static const String kTags = 'tags';
  static const String kIsFavorite = 'isFavorite';
  static const String kIsArchived = 'isArchived';
  static const String kDeletedAt = 'deletedAt';
  static const String kIconName = 'iconName';
  static const String kAttachments = 'attachments';

  static String fieldKey(String fieldId) => 'field:$fieldId';

  static void validateItemHlcs(VaultItem item) {
    if (item.itemHlc.isNotEmpty && HlcTimestamp.tryParse(item.itemHlc) == null) {
      throw FormatException(
        'Malformed itemHlc for item ${item.id}: ${item.itemHlc}',
      );
    }
    for (final entry in item.fieldHlcs.entries) {
      if (entry.value.isNotEmpty &&
          HlcTimestamp.tryParse(entry.value) == null) {
        throw FormatException(
          'Malformed fieldHlc for item ${item.id} (${entry.key}): ${entry.value}',
        );
      }
    }
  }

  static HlcTimestamp effectiveItemHlc(VaultItem item) {
    if (item.itemHlc.isEmpty) {
      return HlcTimestamp.fromLegacyDateTime(item.updatedAt);
    }
    final parsed = HlcTimestamp.tryParse(item.itemHlc);
    if (parsed == null) {
      throw FormatException(
        'Malformed itemHlc for item ${item.id}: ${item.itemHlc}',
      );
    }
    return parsed;
  }

  static HlcTimestamp effectiveFieldHlc(VaultItem item, String key) {
    final raw = item.fieldHlcs[key];
    if (raw == null || raw.isEmpty) {
      return effectiveItemHlc(item);
    }
    final parsed = HlcTimestamp.tryParse(raw);
    if (parsed == null) {
      throw FormatException(
        'Malformed fieldHlc for item ${item.id} ($key): $raw',
      );
    }
    return parsed;
  }

  /// Stamps [next.itemHlc] and updates [next.fieldHlcs] ONLY for properties/fields
  /// that changed relative to [previous] (or all fields when [previous] is null).
  static VaultItem stampItemChanges({
    VaultItem? previous,
    required VaultItem next,
    required HlcTimestamp hlc,
  }) {
    final hlcStr = hlc.toString();
    final map = Map<String, String>.from(previous?.fieldHlcs ?? next.fieldHlcs);

    if (previous == null) {
      map[kTitle] = hlcStr;
      map[kSubtitle] = hlcStr;
      map[kCategory] = hlcStr;
      map[kTags] = hlcStr;
      map[kIsFavorite] = hlcStr;
      map[kIsArchived] = hlcStr;
      map[kDeletedAt] = hlcStr;
      map[kIconName] = hlcStr;
      map[kAttachments] = hlcStr;
      for (final f in next.fields) {
        map[fieldKey(f.id)] = hlcStr;
      }
      return next.copyWith(itemHlc: hlcStr, fieldHlcs: map);
    }

    final prevBaseHlcStr = effectiveItemHlc(previous).toString();
    for (final propKey in const [
      kTitle,
      kSubtitle,
      kCategory,
      kTags,
      kIsFavorite,
      kIsArchived,
      kDeletedAt,
      kIconName,
      kAttachments,
    ]) {
      map.putIfAbsent(propKey, () => prevBaseHlcStr);
    }

    if (previous.title != next.title) map[kTitle] = hlcStr;
    if (previous.subtitle != next.subtitle) map[kSubtitle] = hlcStr;
    if (previous.category != next.category) map[kCategory] = hlcStr;
    if (!_listEquals(previous.tags, next.tags)) map[kTags] = hlcStr;
    if (previous.isFavorite != next.isFavorite) map[kIsFavorite] = hlcStr;
    if (previous.isArchived != next.isArchived) map[kIsArchived] = hlcStr;
    if (previous.deletedAt?.toUtc() != next.deletedAt?.toUtc()) {
      map[kDeletedAt] = hlcStr;
    }
    if (previous.iconName != next.iconName) map[kIconName] = hlcStr;
    if (!_attachmentsEqual(previous.attachments, next.attachments)) {
      map[kAttachments] = hlcStr;
    }

    final prevFields = {for (final f in previous.fields) f.id: f};
    final nextFields = {for (final f in next.fields) f.id: f};

    for (final f in next.fields) {
      final prev = prevFields[f.id];
      if (prev == null || !_fieldEquals(prev, f)) {
        map[fieldKey(f.id)] = hlcStr;
      } else {
        map.putIfAbsent(
          fieldKey(f.id),
          () => effectiveItemHlc(previous).toString(),
        );
      }
    }
    for (final oldId in prevFields.keys) {
      if (!nextFields.containsKey(oldId)) {
        // Tombstone deleted field so concurrent merge does not resurrect it unless edited later.
        map[fieldKey(oldId)] = hlcStr;
      }
    }

    return next.copyWith(itemHlc: hlcStr, fieldHlcs: map);
  }

  static HlcTimestamp _effectiveFieldHlcWithBase(
    VaultItem item,
    String key,
    HlcTimestamp baseHlc,
  ) {
    final raw = item.fieldHlcs[key];
    if (raw == null || raw.isEmpty) {
      return baseHlc;
    }
    final parsed = HlcTimestamp.tryParse(raw);
    if (parsed == null) {
      throw FormatException(
        'Malformed fieldHlc for item ${item.id} ($key): $raw',
      );
    }
    return parsed;
  }

  /// Merges [local] and [remote] independently at field granularity using HLCs.
  static ({
    VaultItem merged,
    bool changedFromLocal,
    bool changedFromRemote,
  }) mergeItem(VaultItem local, VaultItem remote) {
    final localBaseHlc = effectiveItemHlc(local);
    final remoteBaseHlc = effectiveItemHlc(remote);
    final mergedFieldHlcs = <String, String>{};

    T pickProp<T>(
      String key,
      T localVal,
      T remoteVal,
    ) {
      final lHlc = _effectiveFieldHlcWithBase(local, key, localBaseHlc);
      final rHlc = _effectiveFieldHlcWithBase(remote, key, remoteBaseHlc);
      final cmp = rHlc.compareTo(lHlc);
      if (cmp > 0) {
        mergedFieldHlcs[key] = rHlc.toString();
        return remoteVal;
      }
      mergedFieldHlcs[key] = lHlc.toString();
      return localVal;
    }

    final title = pickProp(kTitle, local.title, remote.title);
    final subtitle = pickProp(kSubtitle, local.subtitle, remote.subtitle);
    final category = pickProp(kCategory, local.category, remote.category);
    final tags = List<String>.from(pickProp(kTags, local.tags, remote.tags));
    final isFavorite =
        pickProp(kIsFavorite, local.isFavorite, remote.isFavorite);
    final isArchived =
        pickProp(kIsArchived, local.isArchived, remote.isArchived);
    final deletedAt = pickProp(kDeletedAt, local.deletedAt, remote.deletedAt);
    final iconName = pickProp(kIconName, local.iconName, remote.iconName);

    // Merge attachments
    final lAttHlc =
        _effectiveFieldHlcWithBase(local, kAttachments, localBaseHlc);
    final rAttHlc =
        _effectiveFieldHlcWithBase(remote, kAttachments, remoteBaseHlc);
    final List<VaultAttachment> attachments;
    final attCmp = rAttHlc.compareTo(lAttHlc);
    if (attCmp > 0) {
      attachments = List<VaultAttachment>.from(remote.attachments);
      mergedFieldHlcs[kAttachments] = rAttHlc.toString();
    } else if (attCmp < 0) {
      attachments = List<VaultAttachment>.from(local.attachments);
      mergedFieldHlcs[kAttachments] = lAttHlc.toString();
    } else {
      final byId = <String, VaultAttachment>{};
      for (final a in local.attachments) {
        byId[a.id] = a;
      }
      for (final a in remote.attachments) {
        byId.putIfAbsent(a.id, () => a);
      }
      attachments = byId.values.toList();
      if (attachments.isNotEmpty) {
        mergedFieldHlcs[kAttachments] = lAttHlc.toString();
      }
    }

    // Merge individual fields + field deletion tombstones
    final localFieldsMap = {for (final f in local.fields) f.id: f};
    final remoteFieldsMap = {for (final f in remote.fields) f.id: f};
    final orderedFieldIds = <String>[
      for (final f in local.fields) f.id,
      for (final f in remote.fields)
        if (!localFieldsMap.containsKey(f.id)) f.id,
    ];
    final tombstoneFieldIds = <String>{
      for (final k in [...local.fieldHlcs.keys, ...remote.fieldHlcs.keys])
        if (k.startsWith('field:')) k.substring(6),
    };

    final mergedFields = <ItemField>[];
    for (final fid in orderedFieldIds) {
      final fk = fieldKey(fid);
      final lf = localFieldsMap[fid];
      final rf = remoteFieldsMap[fid];
      final lHlc = _effectiveFieldHlcWithBase(local, fk, localBaseHlc);
      final rHlc = _effectiveFieldHlcWithBase(remote, fk, remoteBaseHlc);

      if (lf != null && rf != null) {
        if (rHlc.compareTo(lHlc) > 0) {
          mergedFields.add(rf);
          mergedFieldHlcs[fk] = rHlc.toString();
        } else {
          mergedFields.add(lf);
          mergedFieldHlcs[fk] = lHlc.toString();
        }
      } else if (lf != null && rf == null) {
        final remoteDeletedLater =
            remote.fieldHlcs.containsKey(fk) && rHlc.compareTo(lHlc) > 0;
        if (remoteDeletedLater) {
          mergedFieldHlcs[fk] = rHlc.toString();
        } else {
          mergedFields.add(lf);
          mergedFieldHlcs[fk] = lHlc.toString();
        }
      } else if (lf == null && rf != null) {
        final localDeletedLater =
            local.fieldHlcs.containsKey(fk) && lHlc.compareTo(rHlc) >= 0;
        if (localDeletedLater) {
          mergedFieldHlcs[fk] = lHlc.toString();
        } else {
          mergedFields.add(rf);
          mergedFieldHlcs[fk] = rHlc.toString();
        }
      }
    }

    for (final tid in tombstoneFieldIds) {
      final fk = fieldKey(tid);
      if (!mergedFieldHlcs.containsKey(fk)) {
        final lHlc = _effectiveFieldHlcWithBase(local, fk, localBaseHlc);
        final rHlc = _effectiveFieldHlcWithBase(remote, fk, remoteBaseHlc);
        mergedFieldHlcs[fk] =
            (rHlc.compareTo(lHlc) > 0 ? rHlc : lHlc).toString();
      }
    }

    // Union merge password history
    final historyByKey = <String, PasswordHistoryEntry>{};
    for (final h in [...local.passwordHistory, ...remote.passwordHistory]) {
      historyByKey['${h.value}|${h.changedAt.toUtc().toIso8601String()}'] = h;
    }
    final mergedHistory = historyByKey.values.toList()
      ..sort((a, b) => a.changedAt.compareTo(b.changedAt));

    final maxHlc =
        remoteBaseHlc.compareTo(localBaseHlc) > 0 ? remoteBaseHlc : localBaseHlc;
    final maxUpdatedAt = remote.updatedAt.isAfter(local.updatedAt)
        ? remote.updatedAt
        : local.updatedAt;
    final createdAt = remote.createdAt.isBefore(local.createdAt)
        ? remote.createdAt
        : local.createdAt;

    final merged = VaultItem(
      id: local.id,
      vaultId: local.vaultId,
      category: category,
      title: title,
      subtitle: subtitle,
      fields: mergedFields,
      tags: tags,
      isFavorite: isFavorite,
      isArchived: isArchived,
      deletedAt: deletedAt,
      createdAt: createdAt,
      updatedAt: maxUpdatedAt,
      passwordHistory: mergedHistory,
      attachments: attachments,
      itemHlc: maxHlc.toString(),
      fieldHlcs: mergedFieldHlcs,
      iconName: iconName,
    );

    final changedFromLocal = !_contentEquals(merged, local);
    final changedFromRemote = !_contentEquals(merged, remote);
    return (
      merged: merged,
      changedFromLocal: changedFromLocal,
      changedFromRemote: changedFromRemote,
    );
  }

  /// Canonical SHA-256 hash of [item] used by remote `manifest.json` diffing.
  static Future<String> computeItemHash(VaultItem item) async {
    final encoded = utf8.encode(jsonEncode(item.toJson()));
    final digest = await _sha256.hash(encoded);
    final sb = StringBuffer();
    for (final b in digest.bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _fieldEquals(ItemField a, ItemField b) {
    return a.id == b.id &&
        a.label == b.label &&
        a.value == b.value &&
        a.type == b.type &&
        a.isSensitive == b.isSensitive &&
        a.isCustom == b.isCustom;
  }

  static bool _attachmentsEqual(
    List<VaultAttachment> a,
    List<VaultAttachment> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].sha256Hex != b[i].sha256Hex) {
        return false;
      }
    }
    return true;
  }

  static bool _contentEquals(VaultItem a, VaultItem b) {
    if (a.category != b.category ||
        a.title != b.title ||
        a.subtitle != b.subtitle ||
        a.isFavorite != b.isFavorite ||
        a.isArchived != b.isArchived ||
        a.deletedAt?.toUtc() != b.deletedAt?.toUtc() ||
        a.iconName != b.iconName ||
        !_listEquals(a.tags, b.tags) ||
        !_attachmentsEqual(a.attachments, b.attachments) ||
        a.fields.length != b.fields.length ||
        a.passwordHistory.length != b.passwordHistory.length) {
      return false;
    }
    for (var i = 0; i < a.fields.length; i++) {
      if (!_fieldEquals(a.fields[i], b.fields[i])) return false;
    }
    for (var i = 0; i < a.passwordHistory.length; i++) {
      final ha = a.passwordHistory[i];
      final hb = b.passwordHistory[i];
      if (ha.value != hb.value ||
          ha.changedAt.toUtc() != hb.changedAt.toUtc()) {
        return false;
      }
    }
    return true;
  }
}
