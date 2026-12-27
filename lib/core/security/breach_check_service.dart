import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;

import '../models/vault_models.dart';

class BreachCheckException implements Exception {
  BreachCheckException(this.message);
  final String message;

  @override
  String toString() => 'BreachCheckException: $message';
}

/// Privacy-preserving HaveIBeenPwned (HIBP) k-anonymity password breach checker.
/// Only sends the 5-character uppercase SHA-1 hash prefix to the API;
/// plaintext passwords and full hashes never leave the device.
class BreachCheckService {
  BreachCheckService({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  static const int maxRangeResponseBytes = 512 * 1024;
  static const Duration _cacheTtl = Duration(minutes: 5);

  final http.Client _client;
  final bool _ownsClient;
  static final _sha1 = Sha1();
  final Map<String, ({String body, DateTime expiresAt})> _prefixCache = {};

  void clearCache() {
    _prefixCache.clear();
  }

  void close() {
    _prefixCache.clear();
    if (_ownsClient) {
      _client.close();
    }
  }

  static Future<String> sha1HexUpper(String input) async {
    final digest = await _sha1.hash(utf8.encode(input));
    final buffer = StringBuffer();
    for (final b in digest.bytes) {
      buffer.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString().toUpperCase();
  }

  /// Checks active items with non-empty passwords against HIBP Pwned Passwords
  /// using a concurrent worker pool. Returns a map of `itemId -> breachCount`.
  Future<Map<String, int>> checkItems(
    List<VaultItem> items, {
    int concurrency = 6,
    void Function(int completed, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final pwdToItemIds = <String, List<String>>{};
    for (final item in items) {
      if (item.isDeleted || item.isArchived) continue;
      final pwd = item.primaryPassword;
      if (pwd == null || pwd.isEmpty) continue;
      pwdToItemIds.putIfAbsent(pwd, () => []).add(item.id);
    }

    if (pwdToItemIds.isEmpty) {
      onProgress?.call(0, 0);
      return const {};
    }

    // Compute local SHA-1 hashes and group by 5-char prefix.
    final prefixToEntries =
        <String, List<({String suffix, List<String> itemIds})>>{};
    for (final entry in pwdToItemIds.entries) {
      if (isCancelled?.call() == true) {
        return const {};
      }
      final hex = await sha1HexUpper(entry.key);
      final prefix = hex.substring(0, 5);
      final suffix = hex.substring(5);
      prefixToEntries
          .putIfAbsent(prefix, () => [])
          .add((suffix: suffix, itemIds: entry.value));
    }

    final batches = prefixToEntries.entries.toList();
    final total = batches.length;
    onProgress?.call(0, total);

    final results = <String, int>{};
    var nextIndex = 0;
    var completed = 0;
    var aborted = false;
    final workerCount = concurrency.clamp(1, total);

    Future<String> fetchRangeBody(String prefix) async {
      final now = DateTime.now();
      final cached = _prefixCache[prefix];
      if (cached != null && now.isBefore(cached.expiresAt)) {
        return cached.body;
      }

      final uri = Uri.parse('https://api.pwnedpasswords.com/range/$prefix');
      const maxAttempts = 3;
      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        if (aborted || isCancelled?.call() == true) {
          throw BreachCheckException('检测已取消');
        }
        final http.Response resp;
        try {
          resp = await _client.get(
            uri,
            headers: const {
              'Add-Padding': 'true',
              'User-Agent': 'VaultPass-Desktop-Mobile/1.0',
            },
          ).timeout(const Duration(seconds: 12));
        } catch (e) {
          if (attempt + 1 < maxAttempts && !aborted && isCancelled?.call() != true) {
            await Future<void>.delayed(Duration(milliseconds: 250 * (attempt + 1)));
            continue;
          }
          throw BreachCheckException('无法连接到在线泄露检测服务: $e');
        }

        if (resp.statusCode == 429 || resp.statusCode >= 500) {
          if (attempt + 1 < maxAttempts && !aborted && isCancelled?.call() != true) {
            final retryAfterSec = int.tryParse(resp.headers['retry-after'] ?? '');
            final delay = retryAfterSec != null && retryAfterSec > 0
                ? Duration(seconds: retryAfterSec.clamp(1, 5))
                : Duration(milliseconds: 300 * (attempt + 1));
            await Future<void>.delayed(delay);
            continue;
          }
          throw BreachCheckException(
            '泄露检测服务返回异常状态: HTTP ${resp.statusCode}',
          );
        }

        if (resp.statusCode != 200) {
          throw BreachCheckException(
            '泄露检测服务返回异常状态: HTTP ${resp.statusCode}',
          );
        }
        if (resp.bodyBytes.length > maxRangeResponseBytes) {
          throw BreachCheckException('泄露检测服务响应体超出安全限制');
        }
        final body = resp.body;
        _prefixCache[prefix] = (
          body: body,
          expiresAt: DateTime.now().add(_cacheTtl),
        );
        return body;
      }
      throw BreachCheckException('泄露检测重试超出上限');
    }

    Future<void> runWorker() async {
      while (true) {
        if (aborted || isCancelled?.call() == true) return;
        if (nextIndex >= total) return;
        final batch = batches[nextIndex++];

        final String body;
        try {
          body = await fetchRangeBody(batch.key);
        } catch (_) {
          aborted = true;
          rethrow;
        }

        if (aborted || isCancelled?.call() == true) return;

        final targets = <String, List<String>>{
          for (final itemGroup in batch.value)
            itemGroup.suffix: itemGroup.itemIds,
        };
        var remaining = targets.length;
        var pos = 0;
        while (pos < body.length && remaining > 0) {
          var end = body.indexOf('\n', pos);
          if (end < 0) end = body.length;
          final line = body.substring(pos, end).trim();
          pos = end + 1;
          if (line.isEmpty) continue;
          final sep = line.indexOf(':');
          if (sep <= 0) continue;
          final suffix = line.substring(0, sep).trim().toUpperCase();
          final itemIds = targets[suffix];
          if (itemIds == null) continue;
          remaining--;
          final count = int.tryParse(line.substring(sep + 1).trim()) ?? 0;
          if (count > 0) {
            for (final itemId in itemIds) {
              results[itemId] = count;
            }
          }
        }

        completed++;
        onProgress?.call(completed, total);
      }
    }

    await Future.wait(
      List.generate(workerCount, (_) => runWorker()),
    );

    if (isCancelled?.call() == true) {
      return const {};
    }
    return results;
  }
}
