import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../diagnostics/app_diagnostics.dart';

class HlcClockDriftException extends FormatException {
  HlcClockDriftException(super.message);
}

/// Hybrid Logical Clock (HLC) timestamp formatted canonically so string sort == causal order:
/// `<16-digit ms>-<4-digit hex counter>-<nodeId>`.
class HlcTimestamp implements Comparable<HlcTimestamp> {
  const HlcTimestamp({
    required this.physicalMs,
    required this.logical,
    required this.nodeId,
  });

  final int physicalMs;
  final int logical;
  final String nodeId;

  static final RegExp _pattern =
      RegExp(r'^(\d{1,16})-([0-9a-fA-F]{4})-([a-zA-Z0-9_-]+)$');

  factory HlcTimestamp.fromLegacyDateTime(
    DateTime dt, {
    String nodeId = '00000000',
  }) {
    final ms = dt.toUtc().millisecondsSinceEpoch;
    return HlcTimestamp(
      physicalMs: ms < 0 ? 0 : ms,
      logical: 0,
      nodeId: nodeId,
    );
  }

  static const int maxLogical = 0xFFFF;

  static HlcTimestamp? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final match = _pattern.firstMatch(raw.trim());
    if (match == null) return null;
    final ms = int.tryParse(match.group(1)!);
    final counter = int.tryParse(match.group(2)!, radix: 16);
    final node = match.group(3)!;
    if (ms == null || counter == null || ms < 0 || counter < 0) {
      return null;
    }
    return HlcTimestamp(physicalMs: ms, logical: counter, nodeId: node);
  }

  factory HlcTimestamp.parse(String raw) {
    final parsed = tryParse(raw);
    if (parsed == null) {
      throw FormatException('Invalid HLC timestamp: $raw');
    }
    return parsed;
  }

  @override
  int compareTo(HlcTimestamp other) {
    final pCmp = physicalMs.compareTo(other.physicalMs);
    if (pCmp != 0) return pCmp;
    final lCmp = logical.compareTo(other.logical);
    if (lCmp != 0) return lCmp;
    return nodeId.compareTo(other.nodeId);
  }

  bool operator >(HlcTimestamp other) => compareTo(other) > 0;
  bool operator <(HlcTimestamp other) => compareTo(other) < 0;
  bool operator >=(HlcTimestamp other) => compareTo(other) >= 0;
  bool operator <=(HlcTimestamp other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) =>
      other is HlcTimestamp &&
      physicalMs == other.physicalMs &&
      logical == other.logical &&
      nodeId == other.nodeId;

  @override
  int get hashCode => Object.hash(physicalMs, logical, nodeId);

  @override
  String toString() {
    final p = physicalMs.toString().padLeft(16, '0');
    final c = (logical & 0xFFFF).toRadixString(16).padLeft(4, '0');
    return '$p-$c-$nodeId';
  }
}

/// Monotonic Hybrid Logical Clock that maintains causal ordering across devices
/// even when system wall clocks drift or step backward.
class HlcClock {
  HlcClock({
    String? nodeId,
    Future<SharedPreferences> Function()? prefsProvider,
    HlcTimestamp? initialLast,
  })  : _nodeId = nodeId ?? _randomNodeId(),
        _prefsProvider = prefsProvider ?? SharedPreferences.getInstance {
    _last = initialLast ??
        HlcTimestamp(
          physicalMs: 0,
          logical: 0,
          nodeId: _nodeId,
        );
  }

  static const _prefsKey = 'vaultpass_hlc_node_id';
  static const Duration maxFutureDrift = Duration(minutes: 10);
  static final _random = Random.secure();

  String _nodeId;
  final Future<SharedPreferences> Function() _prefsProvider;
  late HlcTimestamp _last;

  String get nodeId => _nodeId;
  HlcTimestamp get last => _last;

  static String _randomNodeId() {
    final sb = StringBuffer();
    for (var i = 0; i < 4; i++) {
      sb.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  Future<String> ensurePersistentNodeId() async {
    try {
      final prefs = await _prefsProvider();
      final stored = prefs.getString(_prefsKey);
      if (stored != null && RegExp(r'^[a-zA-Z0-9_-]{6,16}$').hasMatch(stored)) {
        _nodeId = stored;
      } else {
        await prefs.setString(_prefsKey, _nodeId);
      }
    } on Exception catch (e) {
      AppDiagnostics.record(
        'sync.hlc',
        'Failed to persist HLC node ID; using ephemeral node ID',
        error: e,
      );
    }
    _last = HlcTimestamp(
      physicalMs: _last.physicalMs,
      logical: _last.logical,
      nodeId: _nodeId,
    );
    return _nodeId;
  }

  /// Validates that [ts] does not exceed local wall clock by more than [maxDrift].
  static void validateNotFutureDrifted(
    HlcTimestamp ts, {
    DateTime? wallClock,
    Duration maxDrift = maxFutureDrift,
  }) {
    final pt = (wallClock ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    if (ts.physicalMs - pt > maxDrift.inMilliseconds) {
      AppDiagnostics.record(
        'sync.hlc',
        'Rejected remote HLC exceeding max future drift (${ts.physicalMs - pt} ms)',
        level: AppDiagnosticLevel.warning,
      );
      throw HlcClockDriftException(
        '远端 HLC 时钟超前本地时间过多（>${maxDrift.inMinutes} 分钟），已拒绝同步以免拉偏本地时钟',
      );
    }
  }

  /// Safely seeds `_last` from a persisted or local timestamp within [maxDrift].
  /// Silently ignores malformed or far-future drifted timestamps.
  bool seedFromTimestamp(
    HlcTimestamp ts, {
    DateTime? wallClock,
    Duration maxDrift = maxFutureDrift,
  }) {
    final pt = (wallClock ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    if (ts.physicalMs - pt > maxDrift.inMilliseconds) {
      return false;
    }
    if (ts.compareTo(_last) > 0) {
      _last = HlcTimestamp(
        physicalMs: ts.physicalMs,
        logical: ts.logical,
        nodeId: _nodeId,
      );
      return true;
    }
    return false;
  }

  bool seedFromRaw(
    String? raw, {
    DateTime? wallClock,
    Duration maxDrift = maxFutureDrift,
  }) {
    final parsed = HlcTimestamp.tryParse(raw);
    if (parsed == null) return false;
    return seedFromTimestamp(parsed, wallClock: wallClock, maxDrift: maxDrift);
  }

  /// Generates a strictly increasing local timestamp.
  HlcTimestamp now({DateTime? wallClock}) {
    final pt = (wallClock ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final lOld = _last.physicalMs;
    var lNew = pt > lOld ? pt : lOld;
    var cNew = lNew == lOld ? (_last.logical + 1) : 0;
    if (cNew > HlcTimestamp.maxLogical) {
      lNew += 1;
      cNew = 0;
    }
    _last = HlcTimestamp(
      physicalMs: lNew,
      logical: cNew,
      nodeId: _nodeId,
    );
    return _last;
  }

  /// Advances the local clock past [remote] and local wall time.
  /// Rejects remote timestamps whose physical time exceeds [maxDrift] ahead of local wall time.
  HlcTimestamp receive(
    HlcTimestamp remote, {
    DateTime? wallClock,
    Duration maxDrift = maxFutureDrift,
  }) {
    final pt = (wallClock ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    validateNotFutureDrifted(remote, wallClock: wallClock, maxDrift: maxDrift);
    final lLast = _last.physicalMs;
    final lRem = remote.physicalMs;
    var lNew = lLast > lRem ? lLast : lRem;
    if (pt > lNew) lNew = pt;

    int cNew;
    if (lNew == lLast && lNew == lRem) {
      cNew = (_last.logical > remote.logical ? _last.logical : remote.logical) + 1;
    } else if (lNew == lLast) {
      cNew = _last.logical + 1;
    } else if (lNew == lRem) {
      cNew = remote.logical + 1;
    } else {
      cNew = 0;
    }
    if (cNew > HlcTimestamp.maxLogical) {
      lNew += 1;
      cNew = 0;
      if (lNew - pt > maxDrift.inMilliseconds) {
        throw HlcClockDriftException(
          '远端 HLC 逻辑计数器溢出且物理时间超过本地容差（>${maxDrift.inMinutes} 分钟）',
        );
      }
    }

    _last = HlcTimestamp(
      physicalMs: lNew,
      logical: cNew,
      nodeId: _nodeId,
    );
    return _last;
  }
}
