import 'dart:math';
import 'dart:typed_data';

import '../models/vault_models.dart';
import 'password_generator.dart';

class PasswordAuditReport {
  const PasswordAuditReport({
    required this.totalChecked,
    required this.healthScore,
    required this.strongItems,
    required this.weakItems,
    required this.reusedGroups,
    required this.similarItems,
    required this.oldItems,
    required this.missing2faItems,
    required this.expiringCards,
  });

  final int totalChecked;
  final int healthScore;
  final List<VaultItem> strongItems;
  final List<VaultItem> weakItems;
  final Map<String, List<VaultItem>> reusedGroups;
  final List<VaultItem> similarItems;
  final List<VaultItem> oldItems;
  final List<VaultItem> missing2faItems;
  final List<VaultItem> expiringCards;

  int get reusedCount => reusedGroups.values.fold<int>(
        0,
        (sum, list) => sum + list.length,
      );
}

class PasswordAuditService {
  static final RegExp _trailingNoiseRe =
      RegExp(r'[\d!@#\$%^&*()\-_=+\[\]{};:,.<>?/\\]+$');
  static final RegExp _leadingNoiseRe =
      RegExp(r'^[\d!@#\$%^&*()\-_=+\[\]{};:,.<>?/\\]+');
  static final RegExp _mmYyRe = RegExp(r'^(\d{1,2})[/\-](\d{2,4})$');
  // Keyed on immutable VaultItem identity so cached reports auto-GC on lockAll().
  static final Expando<PasswordStrengthReport> _itemStrengthCache =
      Expando<PasswordStrengthReport>('auditStrength');

  static int _charMask64(String s) {
    var mask = 0;
    for (var i = 0; i < s.length; i++) {
      mask |= 1 << (s.codeUnitAt(i) & 63);
    }
    return mask;
  }

  static int _popcount64(int x) {
    var v = x;
    var c = 0;
    while (v != 0) {
      v &= v - 1;
      c++;
    }
    return c;
  }

  static PasswordAuditReport analyze(
    List<VaultItem> items, {
    DateTime? now,
    int oldDaysThreshold = 180,
    Set<String> breachedItemIds = const {},
  }) {
    final current = (now ?? DateTime.now()).toUtc();
    final active = items.where((i) => !i.isDeleted && !i.isArchived).toList();

    final weakItems = <VaultItem>[];
    final byPassword = <String, List<VaultItem>>{};
    final oldItems = <VaultItem>[];
    final missing2faItems = <VaultItem>[];
    final expiringCards = <VaultItem>[];
    final passwordEntries = <({VaultItem item, String pwd, int score})>[];

    var checkedCount = 0;

    for (final item in active) {
      final pwd = item.primaryPassword;
      if (pwd != null && pwd.isNotEmpty) {
        checkedCount++;
        var strength = _itemStrengthCache[item];
        if (strength == null) {
          final userInputs = _extractUserInputs(item);
          strength = PasswordGenerator.evaluateStrength(
            pwd,
            userInputs: userInputs,
          );
          _itemStrengthCache[item] = strength;
        }
        passwordEntries.add((
          item: item,
          pwd: pwd,
          score: strength.level.score,
        ));
        if (strength.level.score <= 1 || pwd.length < 10) {
          weakItems.add(item);
        }
        byPassword.putIfAbsent(pwd, () => []).add(item);

        final lastChanged = item.passwordHistory.isNotEmpty
            ? item.passwordHistory.last.changedAt
            : item.createdAt;
        if (current.difference(lastChanged).inDays >= oldDaysThreshold) {
          oldItems.add(item);
        }
      }

      if (item.category == ItemCategory.login &&
          pwd != null &&
          pwd.isNotEmpty &&
          (item.primaryTotp == null || item.primaryTotp!.trim().isEmpty)) {
        missing2faItems.add(item);
      }

      if (item.category == ItemCategory.creditCard ||
          item.category == ItemCategory.passport) {
        if (_isExpiringSoon(item, current)) {
          expiringCards.add(item);
        }
      }
    }

    final reusedGroups = Map<String, List<VaultItem>>.fromEntries(
      byPassword.entries.where((e) => e.value.length >= 2),
    );
    final reusedIds =
        reusedGroups.values.expand((l) => l).map((e) => e.id).toSet();
    final weakIds = weakItems.map((e) => e.id).toSet();
    final oldIds = oldItems.map((e) => e.id).toSet();

    final similarIds = <String>{...reusedIds};
    final markedPasswords = <String>{...reusedGroups.keys};
    final byNormalizedBase = <String, List<String>>{};
    final byLength = <int, List<String>>{};

    for (final pwd in byPassword.keys) {
      final norm = _normalizeBase(pwd);
      if (norm.length >= 5) {
        byNormalizedBase.putIfAbsent(norm, () => []).add(pwd);
      }
      if (pwd.length >= 6 && pwd.length <= 128) {
        byLength.putIfAbsent(pwd.length, () => []).add(pwd);
      }
    }

    for (final group in byNormalizedBase.values) {
      if (group.length < 2) continue;
      for (final pwd in group) {
        markedPasswords.add(pwd);
        for (final item in byPassword[pwd]!) {
          similarIds.add(item.id);
        }
      }
    }

    final bufA = Int32List(130);
    final bufB = Int32List(130);
    final maskByPwd = <String, int>{
      for (final list in byLength.values)
        for (final pwd in list) pwd: _charMask64(pwd),
    };
    final sortedLengths = byLength.keys.toList()..sort();
    for (final len in sortedLengths) {
      final listA = byLength[len]!;
      for (var i = 0; i < listA.length; i++) {
        final pwdA = listA[i];
        final maskA = maskByPwd[pwdA]!;
        var aNowMarked = markedPasswords.contains(pwdA);

        for (var j = i + 1; j < listA.length; j++) {
          final pwdB = listA[j];
          if (aNowMarked && markedPasswords.contains(pwdB)) {
            continue;
          }
          if (_popcount64(maskA ^ maskByPwd[pwdB]!) > 4) {
            continue;
          }
          if (_levenshteinWithin(pwdA, pwdB, 2, bufA, bufB)) {
            markedPasswords.add(pwdA);
            markedPasswords.add(pwdB);
            aNowMarked = true;
            for (final item in byPassword[pwdA]!) {
              similarIds.add(item.id);
            }
            for (final item in byPassword[pwdB]!) {
              similarIds.add(item.id);
            }
          }
        }

        for (var delta = 1; delta <= 2; delta++) {
          final listB = byLength[len + delta];
          if (listB == null) continue;
          for (final pwdB in listB) {
            if (aNowMarked && markedPasswords.contains(pwdB)) continue;
            if (_popcount64(maskA ^ maskByPwd[pwdB]!) > 4) continue;
            if (_levenshteinWithin(pwdA, pwdB, 2, bufA, bufB)) {
              markedPasswords.add(pwdA);
              markedPasswords.add(pwdB);
              aNowMarked = true;
              for (final item in byPassword[pwdA]!) {
                similarIds.add(item.id);
              }
              for (final item in byPassword[pwdB]!) {
                similarIds.add(item.id);
              }
            }
          }
        }
      }
    }
    final similarItems = passwordEntries
        .where((e) => similarIds.contains(e.item.id))
        .map((e) => e.item)
        .toList();

    final strongItems = passwordEntries
        .where(
          (e) =>
              e.score >= 3 &&
              e.pwd.length >= 10 &&
              !weakIds.contains(e.item.id) &&
              !similarIds.contains(e.item.id) &&
              !oldIds.contains(e.item.id) &&
              !breachedItemIds.contains(e.item.id),
        )
        .map((e) => e.item)
        .toList();

    final breachedCount = active
        .where((i) =>
            breachedItemIds.contains(i.id) &&
            (i.primaryPassword?.isNotEmpty ?? false))
        .length;

    final score = _calculateScore(
      totalChecked: checkedCount,
      weakCount: weakItems.length,
      reusedCount: reusedIds.length,
      oldCount: oldItems.length,
      missing2faCount: missing2faItems.length,
      breachedCount: breachedCount,
    );

    return PasswordAuditReport(
      totalChecked: checkedCount,
      healthScore: score,
      strongItems: strongItems,
      weakItems: weakItems,
      reusedGroups: reusedGroups,
      similarItems: similarItems,
      oldItems: oldItems,
      missing2faItems: missing2faItems,
      expiringCards: expiringCards,
    );
  }

  static String _normalizeBase(String input) {
    return input
        .toLowerCase()
        .replaceFirst(_trailingNoiseRe, '')
        .replaceFirst(_leadingNoiseRe, '');
  }

  /// Returns whether the Levenshtein edit distance between [s] and [t] is at
  /// most [maxDist], reusing caller-provided [prev] and [curr] DP row buffers.
  static bool _levenshteinWithin(
    String s,
    String t,
    int maxDist,
    Int32List prev,
    Int32List curr,
  ) {
    final m = s.length;
    final n = t.length;
    if ((m - n).abs() > maxDist) return false;
    final inf = maxDist + 1;
    final initEnd = min(n, maxDist);
    for (var j = 0; j <= initEnd; j++) {
      prev[j] = j;
    }
    if (maxDist + 1 <= n) {
      prev[maxDist + 1] = inf;
    }

    var rowPrev = prev;
    var rowCurr = curr;
    for (var i = 1; i <= m; i++) {
      final jStart = max(1, i - maxDist);
      final jEnd = min(n, i + maxDist);
      if (jStart == 1) {
        rowCurr[0] = i;
      } else {
        rowCurr[jStart - 1] = inf;
      }

      final chS = s.codeUnitAt(i - 1);
      final prevValidEnd = (i - 1) + maxDist;
      var rowMin = inf;
      for (var j = jStart; j <= jEnd; j++) {
        final del = j <= prevValidEnd ? rowPrev[j] + 1 : inf;
        final ins = rowCurr[j - 1] + 1;
        final sub = rowPrev[j - 1] + (chS == t.codeUnitAt(j - 1) ? 0 : 1);
        final best = min(min(del, ins), sub);
        rowCurr[j] = best;
        if (best < rowMin) rowMin = best;
      }
      if (jEnd + 1 <= n) {
        rowCurr[jEnd + 1] = inf;
      }
      if (rowMin > maxDist) return false;
      final tmp = rowPrev;
      rowPrev = rowCurr;
      rowCurr = tmp;
    }
    return rowPrev[n] <= maxDist;
  }

  static int _calculateScore({
    required int totalChecked,
    required int weakCount,
    required int reusedCount,
    required int oldCount,
    required int missing2faCount,
    int breachedCount = 0,
  }) {
    if (totalChecked == 0) return 100;
    final weakPenalty = (weakCount / totalChecked) * 45;
    final reusedPenalty = (reusedCount / totalChecked) * 30;
    final oldPenalty = (oldCount / totalChecked) * 15;
    final tfaPenalty = (missing2faCount / totalChecked) * 10;
    final breachPenalty = (breachedCount / totalChecked) * 25;
    final raw = 100 -
        weakPenalty -
        reusedPenalty -
        oldPenalty -
        tfaPenalty -
        breachPenalty;
    return raw.round().clamp(0, 100);
  }

  static bool _isExpiringSoon(VaultItem item, DateTime now) {
    final threshold = now.add(const Duration(days: 60));
    for (final f in item.fields) {
      if (f.type != FieldType.date || f.value.trim().isEmpty) continue;
      final parsed = _tryParseExpiry(f.value.trim());
      if (parsed != null && !parsed.isAfter(threshold)) {
        return true;
      }
    }
    return false;
  }

  static DateTime? _tryParseExpiry(String raw) {
    // Support MM/YY, MM/YYYY, YYYY-MM-DD
    final mmYy = _mmYyRe.firstMatch(raw);
    if (mmYy != null) {
      final month = int.tryParse(mmYy.group(1)!);
      var year = int.tryParse(mmYy.group(2)!);
      if (month == null || year == null || month < 1 || month > 12) {
        return null;
      }
      if (year < 100) year += 2000;
      // End of expiry month
      return DateTime.utc(year, month + 1, 0, 23, 59, 59);
    }
    return DateTime.tryParse(raw)?.toUtc();
  }

  static List<String> _extractUserInputs(VaultItem item) {
    final inputs = <String>[];
    if (item.title.trim().length >= 3) {
      inputs.add(item.title.trim());
    }
    final user = item.primaryUsername;
    if (user != null && user.trim().length >= 3) {
      inputs.add(user.trim());
    }
    final rawUrl = item.primaryUrl;
    if (rawUrl != null && rawUrl.trim().isNotEmpty) {
      final candidate = rawUrl.contains('://') ? rawUrl : 'https://$rawUrl';
      final host = Uri.tryParse(candidate)?.host ?? '';
      if (host.length >= 3) {
        inputs.add(host);
      }
    }
    return inputs;
  }
}
