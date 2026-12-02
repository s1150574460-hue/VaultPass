import 'dart:math';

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
        final userInputs = _extractUserInputs(item);
        final strength = PasswordGenerator.evaluateStrength(
          pwd,
          userInputs: userInputs,
        );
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
    final uniquePasswords = byPassword.keys.toList();
    for (var i = 0; i < uniquePasswords.length; i++) {
      final pwdA = uniquePasswords[i];
      for (var j = i + 1; j < uniquePasswords.length; j++) {
        final pwdB = uniquePasswords[j];
        if (_areSimilarPasswords(pwdA, pwdB)) {
          for (final item in byPassword[pwdA]!) {
            similarIds.add(item.id);
          }
          for (final item in byPassword[pwdB]!) {
            similarIds.add(item.id);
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

  static bool _areSimilarPasswords(String a, String b) {
    final normA = _normalizeBase(a);
    final normB = _normalizeBase(b);
    if (normA.length >= 5 && normA == normB) {
      return true;
    }
    if (a.length >= 6 &&
        b.length >= 6 &&
        a.length <= 128 &&
        b.length <= 128 &&
        (a.length - b.length).abs() <= 2) {
      return _levenshtein(a, b) <= 2;
    }
    return false;
  }

  static String _normalizeBase(String input) {
    return input
        .toLowerCase()
        .replaceFirst(RegExp(r'[\d!@#\$%^&*()\-_=+\[\]{};:,.<>?/\\]+$'), '')
        .replaceFirst(RegExp(r'^[\d!@#\$%^&*()\-_=+\[\]{};:,.<>?/\\]+'), '');
  }

  static int _levenshtein(String s, String t) {
    final m = s.length;
    final n = t.length;
    var prev = List<int>.generate(n + 1, (j) => j);
    var curr = List<int>.filled(n + 1, 0);
    for (var i = 1; i <= m; i++) {
      curr[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = s.codeUnitAt(i - 1) == t.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = min(
          min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[n];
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
    final mmYy = RegExp(r'^(\d{1,2})[/\-](\d{2,4})$').firstMatch(raw);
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
