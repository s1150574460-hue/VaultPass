import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';

/// Displays a live RFC 6238 TOTP code with countdown ring and one-tap copy,
/// or a localized diagnostic hint if [rawValue] is invalid or a multi-account migration URI.
class TotpCodePreview extends ConsumerStatefulWidget {
  const TotpCodePreview({
    super.key,
    required this.rawValue,
    this.titleOverride,
    this.compact = false,
    this.showInvalidHint = true,
    this.onCopyCode,
  });

  final String rawValue;
  final String? titleOverride;
  final bool compact;
  final bool showInvalidHint;
  final Future<void> Function(String code)? onCopyCode;

  @override
  ConsumerState<TotpCodePreview> createState() => _TotpCodePreviewState();
}

class _TotpCodePreviewState extends ConsumerState<TotpCodePreview> {
  Timer? _timer;
  String _cachedRaw = '';
  TotpConfig? _cachedConfig;
  bool _isMultiMigration = false;
  int _cachedCounter = -1;
  String? _code;
  int _remaining = 30;
  int _period = 30;
  int _generation = 0;
  bool _tickerEnabled = true;

  @override
  void initState() {
    super.initState();
    _parseRaw(widget.rawValue);
    if (_cachedConfig != null) {
      final visible = ref.read(appWindowVisibleProvider);
      _syncTimer(visible);
      if (visible) {
        unawaited(_recompute(force: true));
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.of(context);
    if (enabled != _tickerEnabled) {
      _tickerEnabled = enabled;
      if (_cachedConfig == null) {
        _syncTimer(false);
        return;
      }
      final visible = ref.read(appWindowVisibleProvider) && enabled;
      _syncTimer(visible);
      if (visible) {
        unawaited(_recompute());
      }
    }
  }

  @override
  void didUpdateWidget(covariant TotpCodePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawValue != widget.rawValue) {
      _generation++;
      _cachedCounter = -1;
      _code = null;
      _parseRaw(widget.rawValue);
      final visible = ref.read(appWindowVisibleProvider) && _tickerEnabled;
      if (_cachedConfig == null) {
        _syncTimer(false);
      } else {
        _syncTimer(visible);
        if (visible) {
          unawaited(_recompute(force: true));
        }
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  void _parseRaw(String raw) {
    _cachedRaw = raw;
    final trimmed = raw.trim();
    _cachedConfig = trimmed.isEmpty ? null : TotpConfig.parse(raw);
    _isMultiMigration = _cachedConfig == null &&
        trimmed.toLowerCase().startsWith('otpauth-migration://') &&
        ((TotpService.parseImportPayload(trimmed)?.configs.length ?? 0) > 1);
    if (_cachedConfig != null) {
      _period = _cachedConfig!.period;
      _remaining = TotpService.remainingSeconds(_cachedConfig!);
    }
  }

  void _syncTimer(bool shouldRun) {
    if (!shouldRun || _cachedConfig == null) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (_timer == null || !_timer!.isActive) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(_recompute()),
      );
    }
  }

  Future<void> _recompute({bool force = false}) async {
    final cfg = _cachedConfig;
    if (cfg == null) return;
    final visible = ref.read(appWindowVisibleProvider) && _tickerEnabled;
    _syncTimer(visible);
    if (!visible) return;

    final gen = _generation;
    final rawSnapshot = _cachedRaw;
    final nowUtc = DateTime.now().toUtc();
    final counter = (nowUtc.millisecondsSinceEpoch ~/ 1000) ~/ cfg.period;
    final rem = TotpService.remainingSeconds(cfg, now: nowUtc);

    String? nextCode = _code;
    if (force || nextCode == null || _cachedCounter != counter) {
      try {
        nextCode = await TotpService.generateCode(cfg, now: nowUtc);
      } catch (e) {
        AppDiagnostics.record(
          'totp.preview',
          'Failed to generate live TOTP code',
          error: e,
        );
        if (!mounted || gen != _generation || rawSnapshot != _cachedRaw) return;
        if (_code != null) {
          setState(() => _code = null);
        }
        return;
      }
      if (!mounted || gen != _generation || rawSnapshot != _cachedRaw) return;
      _cachedCounter = counter;
    }

    if (!mounted || gen != _generation || rawSnapshot != _cachedRaw) return;
    if (_code != nextCode || _remaining != rem || _period != cfg.period) {
      setState(() {
        _code = nextCode;
        _remaining = rem;
        _period = cfg.period;
      });
    }
  }

  Future<void> _handleCopy() async {
    final code = _code;
    if (code == null || code.isEmpty) return;
    if (widget.onCopyCode != null) {
      await widget.onCopyCode!(code);
      return;
    }
    await ref.read(vaultSessionProvider.notifier).copySensitive(code);
    if (!mounted) return;
    final l10n = context.l10n;
    final clearSec = ref.read(settingsProvider).clipboardClearSeconds;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          clearSec > 0
              ? l10n.copiedWithAutoClear(l10n.detailTotpCopyLabel, clearSec)
              : l10n.copiedWithoutAutoClear(l10n.detailTotpCopyLabel),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(appWindowVisibleProvider, (_, visible) {
      if (_cachedConfig == null) {
        _syncTimer(false);
        return;
      }
      final shouldRun = visible && _tickerEnabled;
      _syncTimer(shouldRun);
      if (shouldRun) {
        unawaited(_recompute());
      }
    });

    final l10n = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final cfg = _cachedConfig;

    if (cfg == null) {
      if (!widget.showInvalidHint || widget.rawValue.trim().isEmpty) {
        return const SizedBox.shrink();
      }
      final isMultiMigration = _isMultiMigration;
      final bgColor = isMultiMigration
          ? cs.secondaryContainer.withValues(alpha: 0.65)
          : cs.errorContainer.withValues(alpha: 0.65);
      final fgColor =
          isMultiMigration ? cs.onSecondaryContainer : cs.onErrorContainer;
      return Container(
        margin: EdgeInsets.only(top: widget.compact ? 8 : 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              isMultiMigration
                  ? Icons.info_outline_rounded
                  : Icons.warning_amber_rounded,
              size: 18,
              color: fgColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMultiMigration
                    ? l10n.totpMultiMigrationHint
                    : l10n.totpInvalidConfigHint,
                style: TextStyle(fontSize: 12, color: fgColor),
              ),
            ),
          ],
        ),
      );
    }

    final metaParts = <String>[
      if (cfg.issuer.trim().isNotEmpty) cfg.issuer.trim(),
      if (cfg.account.trim().isNotEmpty) cfg.account.trim(),
      '${_period}s',
    ];
    final headerText = (widget.titleOverride?.trim().isNotEmpty == true)
        ? widget.titleOverride!.trim()
        : l10n.totpLiveCodeLabel;
    final codeText = _code != null
        ? TotpService.formatCode(_code!)
        : l10n.totpComputingPlaceholder;

    return Container(
      margin: EdgeInsets.only(top: widget.compact ? 8 : 0),
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 12 : 14,
        vertical: widget.compact ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: widget.compact ? 32 : 38,
            height: widget.compact ? 32 : 38,
            child: Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  child: CircularProgressIndicator(
                    value: (_remaining / _period).clamp(0.0, 1.0),
                    strokeWidth: widget.compact ? 3.0 : 3.5,
                  ),
                ),
                Text(
                  '$_remaining',
                  style: TextStyle(
                    fontSize: widget.compact ? 10 : 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$headerText · ${metaParts.join(' · ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  codeText,
                  style: TextStyle(
                    fontFamily: _code != null ? 'monospace' : null,
                    fontSize: widget.compact ? 20 : 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: _code != null ? 2 : 0,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.detailTotpCopyLabel,
            icon: const Icon(Icons.copy_rounded),
            onPressed: _code == null ? null : _handleCopy,
          ),
        ],
      ),
    );
  }
}
