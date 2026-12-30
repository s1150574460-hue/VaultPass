import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../models/vault_models.dart';
import 'hlc.dart';

/// Field-level Hybrid Logical Clock stamping and CRDT-style LWW merge engine.
class HlcMergeEngine {
  static final Sha256 _sha256 = Sha256();
  static final Expando<String> _itemHashCache = Expando<String>('hlcItemHash');
  static final Expando<String> _legacyItemHashCache =
      Expando<String>('hlcLegacyItemHash');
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
  static String attachmentKey(String attId) => 'att:$attId';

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
  /// Guarantees causal monotonicity over [previous]'s existing HLCs.
  static VaultItem stampItemChanges({
    VaultItem? previous,
    required VaultItem next,
    required HlcTimestamp hlc,
  }) {
    var effectiveHlc = hlc;
    if (previous != null) {
      var maxPrev = effectiveItemHlc(previous);
      for (final raw in previous.fieldHlcs.values) {
        final parsed = HlcTimestamp.tryParse(raw);
        if (parsed != null && parsed.compareTo(maxPrev) > 0) {
          maxPrev = parsed;
        }
      }
      if (effectiveHlc.compareTo(maxPrev) <= 0) {
        var nextMs = maxPrev.physicalMs;
        var nextLogical = maxPrev.logical + 1;
        if (nextLogical > HlcTimestamp.maxLogical) {
          nextMs += 1;
          nextLogical = 0;
        }
        effectiveHlc = HlcTimestamp(
          physicalMs: nextMs,
          logical: nextLogical,
          nodeId: hlc.nodeId,
        );
      }
    }
    final hlcStr = effectiveHlc.toString();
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
      for (final a in next.attachments) {
        map[attachmentKey(a.id)] = hlcStr;
      }
      return next.copyWith(itemHlc: hlcStr, fieldHlcs: _sortedFieldHlcs(map));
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

    final prevAtts = {for (final a in previous.attachments) a.id: a};
    final nextAtts = {for (final a in next.attachments) a.id: a};
    for (final a in next.attachments) {
      final prev = prevAtts[a.id];
      if (prev == null ||
          prev.sha256Hex != a.sha256Hex ||
          prev.fileName != a.fileName ||
          prev.mimeType != a.mimeType) {
        map[attachmentKey(a.id)] = hlcStr;
      } else {
        map.putIfAbsent(attachmentKey(a.id), () => prevBaseHlcStr);
      }
    }
    for (final oldAttId in prevAtts.keys) {
      if (!nextAtts.containsKey(oldAttId)) {
        map[attachmentKey(oldAttId)] = hlcStr;
      }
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

    return next.copyWith(itemHlc: hlcStr, fieldHlcs: _sortedFieldHlcs(map));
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

    String canonicalValue(Object? v) {
      if (v == null) return '';
      if (v is DateTime) return v.toUtc().toIso8601String();
      if (v is List || v is Map) return jsonEncode(v);
      return v.toString();
    }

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
      if (cmp < 0) {
        mergedFieldHlcs[key] = lHlc.toString();
        return localVal;
      }
      // Deterministic commutative tie-break when HLCs are identical.
      final lStr = canonicalValue(localVal);
      final rStr = canonicalValue(remoteVal);
      mergedFieldHlcs[key] = lHlc.toString();
      return rStr.compareTo(lStr) > 0 ? remoteVal : localVal;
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

    // Merge attachments (per-attachment HLC union + tombstone when available,
    // deterministic canonical order to prevent multi-device WebDAV ping-pong).
    final lAttHlc =
        _effectiveFieldHlcWithBase(local, kAttachments, localBaseHlc);
    final rAttHlc =
        _effectiveFieldHlcWithBase(remote, kAttachments, remoteBaseHlc);
    final hasPerAttHlcs = local.fieldHlcs.keys.any((k) => k.startsWith('att:')) ||
        remote.fieldHlcs.keys.any((k) => k.startsWith('att:'));
    final List<VaultAttachment> attachments;
    final attCmp = rAttHlc.compareTo(lAttHlc);

    if (hasPerAttHlcs || attCmp == 0) {
      final localAttsMap = {for (final a in local.attachments) a.id: a};
      final remoteAttsMap = {for (final a in remote.attachments) a.id: a};
      final allAttIds = <String>{
        ...localAttsMap.keys,
        ...remoteAttsMap.keys,
        for (final k in [...local.fieldHlcs.keys, ...remote.fieldHlcs.keys])
          if (k.startsWith('att:')) k.substring(4),
      };
      final mergedAtts = <VaultAttachment>[];
      for (final aid in allAttIds) {
        final ak = attachmentKey(aid);
        final la = localAttsMap[aid];
        final ra = remoteAttsMap[aid];
        final laHlc = _effectiveFieldHlcWithBase(local, ak, localBaseHlc);
        final raHlc = _effectiveFieldHlcWithBase(remote, ak, remoteBaseHlc);

        if (la != null && ra != null) {
          final cmp = raHlc.compareTo(laHlc);
          if (cmp > 0) {
            mergedAtts.add(ra);
            mergedFieldHlcs[ak] = raHlc.toString();
          } else if (cmp < 0) {
            mergedAtts.add(la);
            mergedFieldHlcs[ak] = laHlc.toString();
          } else {
            final pickRemote =
                jsonEncode(ra.toJson()).compareTo(jsonEncode(la.toJson())) > 0;
            mergedAtts.add(pickRemote ? ra : la);
            mergedFieldHlcs[ak] = laHlc.toString();
          }
        } else if (la != null && ra == null) {
          final remoteDeletedWins =
              remote.fieldHlcs.containsKey(ak) && raHlc.compareTo(laHlc) >= 0;
          if (remoteDeletedWins) {
            mergedFieldHlcs[ak] = raHlc.toString();
          } else {
            mergedAtts.add(la);
            mergedFieldHlcs[ak] = laHlc.toString();
          }
        } else if (la == null && ra != null) {
          final localDeletedWins =
              local.fieldHlcs.containsKey(ak) && laHlc.compareTo(raHlc) >= 0;
          if (localDeletedWins) {
            mergedFieldHlcs[ak] = laHlc.toString();
          } else {
            mergedAtts.add(ra);
            mergedFieldHlcs[ak] = raHlc.toString();
          }
        } else {
          final hasL = local.fieldHlcs.containsKey(ak);
          final hasR = remote.fieldHlcs.containsKey(ak);
          final chosen = (hasL && hasR)
              ? (raHlc.compareTo(laHlc) > 0 ? raHlc : laHlc)
              : (hasL ? laHlc : (hasR ? raHlc : null));
          if (chosen != null) {
            mergedFieldHlcs[ak] = chosen.toString();
          }
        }
      }
      mergedAtts.sort((a, b) {
        final tCmp = a.createdAt.toUtc().compareTo(b.createdAt.toUtc());
        if (tCmp != 0) return tCmp;
        return a.id.compareTo(b.id);
      });
      attachments = mergedAtts;
      mergedFieldHlcs[kAttachments] =
          attCmp >= 0 ? rAttHlc.toString() : lAttHlc.toString();
    } else if (attCmp > 0) {
      attachments = List<VaultAttachment>.from(remote.attachments);
      mergedFieldHlcs[kAttachments] = rAttHlc.toString();
    } else {
      attachments = List<VaultAttachment>.from(local.attachments);
      mergedFieldHlcs[kAttachments] = lAttHlc.toString();
    }

    // Merge individual fields + field deletion tombstones using a strictly
    // commutative canonical primary ordering so both devices produce identical hashes.
    final localFieldsMap = {for (final f in local.fields) f.id: f};
    final remoteFieldsMap = {for (final f in remote.fields) f.id: f};
    final baseCmp = remoteBaseHlc.compareTo(localBaseHlc);
    final bool remoteLeadsOrder;
    if (baseCmp != 0) {
      remoteLeadsOrder = baseCmp > 0;
    } else {
      final localOrderSig = local.fields.map((f) => f.id).join('\x00');
      final remoteOrderSig = remote.fields.map((f) => f.id).join('\x00');
      final sigCmp = remoteOrderSig.compareTo(localOrderSig);
      if (sigCmp != 0) {
        remoteLeadsOrder = sigCmp > 0;
      } else {
        remoteLeadsOrder = jsonEncode(remote.fields.map((f) => f.toJson()).toList())
                .compareTo(jsonEncode(local.fields.map((f) => f.toJson()).toList())) >
            0;
      }
    }
    final primaryFields = remoteLeadsOrder ? remote.fields : local.fields;
    final secondaryFields = remoteLeadsOrder ? local.fields : remote.fields;
    final primaryIds = {for (final f in primaryFields) f.id};
    final orderedFieldIds = <String>[
      for (final f in primaryFields) f.id,
      for (final f in secondaryFields)
        if (!primaryIds.contains(f.id)) f.id,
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
        final fCmp = rHlc.compareTo(lHlc);
        if (fCmp > 0) {
          mergedFields.add(rf);
          mergedFieldHlcs[fk] = rHlc.toString();
        } else if (fCmp < 0) {
          mergedFields.add(lf);
          mergedFieldHlcs[fk] = lHlc.toString();
        } else {
          final pickRemote =
              jsonEncode(rf.toJson()).compareTo(jsonEncode(lf.toJson())) > 0;
          mergedFields.add(pickRemote ? rf : lf);
          mergedFieldHlcs[fk] = lHlc.toString();
        }
      } else if (lf != null && rf == null) {
        // Consistent deletion-wins tie-break on exact equal HLC (commutative).
        final remoteDeletedWins =
            remote.fieldHlcs.containsKey(fk) && rHlc.compareTo(lHlc) >= 0;
        if (remoteDeletedWins) {
          mergedFieldHlcs[fk] = rHlc.toString();
        } else {
          mergedFields.add(lf);
          mergedFieldHlcs[fk] = lHlc.toString();
        }
      } else if (lf == null && rf != null) {
        final localDeletedWins =
            local.fieldHlcs.containsKey(fk) && lHlc.compareTo(rHlc) >= 0;
        if (localDeletedWins) {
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
        final hasLocal = local.fieldHlcs.containsKey(fk);
        final hasRemote = remote.fieldHlcs.containsKey(fk);
        final lHlc = hasLocal
            ? _effectiveFieldHlcWithBase(local, fk, localBaseHlc)
            : null;
        final rHlc = hasRemote
            ? _effectiveFieldHlcWithBase(remote, fk, remoteBaseHlc)
            : null;
        final chosen = (lHlc != null && rHlc != null)
            ? (rHlc.compareTo(lHlc) > 0 ? rHlc : lHlc)
            : (lHlc ?? rHlc);
        if (chosen != null) {
          mergedFieldHlcs[fk] = chosen.toString();
        }
      }
    }

    // Union merge password history
    final historyByKey = <String, PasswordHistoryEntry>{};
    for (final h in [...local.passwordHistory, ...remote.passwordHistory]) {
      historyByKey['${h.value}|${h.changedAt.toUtc().toIso8601String()}'] = h;
    }
    final mergedHistory = historyByKey.values.toList()
      ..sort((a, b) {
        final tCmp = a.changedAt.compareTo(b.changedAt);
        if (tCmp != 0) return tCmp;
        return a.value.compareTo(b.value);
      });

    final maxHlc =
        remoteBaseHlc.compareTo(localBaseHlc) > 0 ? remoteBaseHlc : localBaseHlc;
    final maxUpdatedAt = remote.updatedAt.isAfter(local.updatedAt)
        ? remote.updatedAt
        : local.updatedAt;
    final createdAt = remote.createdAt.isBefore(local.createdAt)
        ? remote.createdAt
        : local.createdAt;

    final sortedFieldHlcs = <String, String>{
      for (final k in (mergedFieldHlcs.keys.toList()..sort()))
        k: mergedFieldHlcs[k]!,
    };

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
      fieldHlcs: sortedFieldHlcs,
      iconName: iconName,
    );

    final changedFromLocal = !_contentEquals(merged, local) ||
        merged.itemHlc != local.itemHlc ||
        !_mapEquals(merged.fieldHlcs, local.fieldHlcs);
    final changedFromRemote = !_contentEquals(merged, remote) ||
        merged.itemHlc != remote.itemHlc ||
        !_mapEquals(merged.fieldHlcs, remote.fieldHlcs);
    return (
      merged: merged,
      changedFromLocal: changedFromLocal,
      changedFromRemote: changedFromRemote,
    );
  }

  static bool _isFieldHlcsSorted(Map<String, String> fieldHlcs) {
    if (fieldHlcs.length <= 1) return true;
    String? prev;
    for (final key in fieldHlcs.keys) {
      if (prev != null && key.compareTo(prev) < 0) return false;
      prev = key;
    }
    return true;
  }

  static Map<String, String> _sortedFieldHlcs(Map<String, String> fieldHlcs) {
    if (_isFieldHlcsSorted(fieldHlcs)) return fieldHlcs;
    final sortedKeys = fieldHlcs.keys.toList()..sort();
    return <String, String>{
      for (final k in sortedKeys) k: fieldHlcs[k]!,
    };
  }

  /// Canonical JSON representation of [item] with `fieldHlcs` keys sorted
  /// lexicographically so hashes and encrypted `.vpi` payloads are deterministic.
  static Map<String, dynamic> canonicalItemJson(VaultItem item) {
    final json = item.toJson();
    if (item.fieldHlcs.length > 1 && !_isFieldHlcsSorted(item.fieldHlcs)) {
      json['fieldHlcs'] = _sortedFieldHlcs(item.fieldHlcs);
    }
    return json;
  }

  static Future<String> _sha256Json(Map<String, dynamic> json) async {
    final encoded = utf8.encode(jsonEncode(json));
    final digest = await _sha256.hash(encoded);
    final sb = StringBuffer();
    for (final b in digest.bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// Canonical SHA-256 hash of [item] used by remote `manifest.json` diffing.
  /// Memoized per immutable [VaultItem] instance to avoid O(N) re-hashing on every sync.
  static Future<String> computeItemHash(VaultItem item) async {
    final cached = _itemHashCache[item];
    if (cached != null) return cached;
    final hash = await _sha256Json(canonicalItemJson(item));
    _itemHashCache[item] = hash;
    if (_isFieldHlcsSorted(item.fieldHlcs)) {
      _legacyItemHashCache[item] = hash;
    }
    return hash;
  }

  /// Legacy pre-v2.5.0 SHA-256 hash preserving original `fieldHlcs` insertion order.
  /// Used for backward-compatible verification of remote manifests written before v2.5.0.
  static Future<String> computeLegacyItemHash(VaultItem item) async {
    final cached = _legacyItemHashCache[item];
    if (cached != null) return cached;
    if (_isFieldHlcsSorted(item.fieldHlcs)) {
      return computeItemHash(item);
    }
    final hash = await _sha256Json(item.toJson());
    _legacyItemHashCache[item] = hash;
    return hash;
  }

  /// Returns whether [item] matches [expectedHash] using the canonical hash,
  /// and optionally the legacy unsorted-`fieldHlcs` hash for pre-v2.5.0 manifests.
  static Future<bool> matchesItemHash(
    VaultItem item,
    String expectedHash, {
    bool allowLegacyHash = true,
  }) async {
    if (await computeItemHash(item) == expectedHash) return true;
    if (!allowLegacyHash || _isFieldHlcsSorted(item.fieldHlcs)) return false;
    return await computeLegacyItemHash(item) == expectedHash;
  }

  static bool _mapEquals(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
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
      if (a[i].id != b[i].id ||
          a[i].sha256Hex != b[i].sha256Hex ||
          a[i].fileName != b[i].fileName ||
          a[i].mimeType != b[i].mimeType) {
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
