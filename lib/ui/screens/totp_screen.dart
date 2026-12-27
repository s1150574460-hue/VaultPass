import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/category_icon.dart';
import '../widgets/totp_import_sheet.dart';
import '../widgets/vp_components.dart';
import 'item_detail_screen.dart';
import 'login_template_picker_screen.dart';

class TotpScreen extends ConsumerStatefulWidget {
  const TotpScreen({super.key});

  @override
  ConsumerState<TotpScreen> createState() => _TotpScreenState();
}

class _TotpCacheEntry {
  const _TotpCacheEntry({
    required this.raw,
    required this.config,
    required this.counter,
    required this.code,
  });

  final String raw;
  final TotpConfig config;
  final int counter;
  final String code;
}

class _TotpScreenState extends ConsumerState<TotpScreen> {
  Timer? _timer;
  final Map<String, _TotpCacheEntry> _cache = {};
  final Map<String, String?> _attemptedRawById = {};
  final ValueNotifier<Map<String, ({String code, int remaining, int period})>>
      _codesNotifier = ValueNotifier(const {});
  bool _recomputing = false;
  bool _recomputePending = false;
  bool _tickerEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final visible = ref.read(appWindowVisibleProvider) && _tickerEnabled;
      _syncTimer(visible);
      if (visible) _recompute();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.of(context);
    if (enabled != _tickerEnabled) {
      _tickerEnabled = enabled;
      final visible = ref.read(appWindowVisibleProvider) && enabled;
      _syncTimer(visible);
      if (visible) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _recompute();
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codesNotifier.dispose();
    super.dispose();
  }

  void _syncTimer(bool visible) {
    if (!visible) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (_timer == null || !_timer!.isActive) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _recompute());
    }
  }

  Future<void> _recompute({bool force = false}) async {
    if (_recomputing) {
      _recomputePending = true;
      return;
    }
    _recomputing = true;
    try {
      final nowUtc = DateTime.now().toUtc();
      final nowSec = nowUtc.millisecondsSinceEpoch ~/ 1000;
      final items = ref.read(vaultSessionProvider).totpItems;
      final next = <String, ({String code, int remaining, int period})>{};
      final activeIds = <String>{};
      final attemptedIds = <String>{};

      for (final item in items) {
        final raw = item.primaryTotp;
        attemptedIds.add(item.id);
        _attemptedRawById[item.id] = raw;
        if (raw == null || raw.trim().isEmpty) continue;
        final cached = _cache[item.id];
        final TotpConfig? cfg = (cached != null && cached.raw == raw)
            ? cached.config
            : TotpConfig.parse(raw);
        if (cfg == null) continue;

        activeIds.add(item.id);
        final counter = nowSec ~/ cfg.period;
        final String code;
        if (!force &&
            cached != null &&
            cached.raw == raw &&
            cached.config.period == cfg.period &&
            cached.counter == counter) {
          code = cached.code;
        } else {
          try {
            code = await TotpService.generateCode(cfg, now: nowUtc);
          } catch (e) {
            AppDiagnostics.record(
              'totp.screen',
              'Failed to generate TOTP code for ${item.id}',
              error: e,
            );
            continue;
          }
          _cache[item.id] = _TotpCacheEntry(
            raw: raw,
            config: cfg,
            counter: counter,
            code: code,
          );
        }
        final rem = TotpService.remainingSeconds(cfg, now: nowUtc);
        next[item.id] = (code: code, remaining: rem, period: cfg.period);
      }
      _cache.removeWhere((key, _) => !activeIds.contains(key));
      _attemptedRawById.removeWhere((key, _) => !attemptedIds.contains(key));
      if (mounted) {
        _codesNotifier.value = next;
      }
    } finally {
      _recomputing = false;
      if (_recomputePending && mounted) {
        _recomputePending = false;
        unawaited(_recompute(force: force));
      } else {
        _recomputePending = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen<bool>(appWindowVisibleProvider, (_, visible) {
      final shouldRun = visible && _tickerEnabled;
      _syncTimer(shouldRun);
      if (shouldRun) {
        _recompute();
      }
    });
    final totpItems = ref.watch(
      vaultSessionProvider.select((s) => s.totpItems),
    );
    final needsSync = _attemptedRawById.length != totpItems.length ||
        totpItems.any(
          (item) =>
              !_attemptedRawById.containsKey(item.id) ||
              _attemptedRawById[item.id] != item.primaryTotp,
        );
    if (needsSync && ref.read(appWindowVisibleProvider) && _tickerEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _recompute();
      });
    }

    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.totpScreenTitle),
        actions: [
          IconButton(
            tooltip: l10n.totpImportTooltip,
            icon: const Icon(LucideIcons.scanQrCode, size: 18),
            onPressed: () async {
              final raw = await pickOrScanQrPayload(context);
              if (raw == null || !context.mounted) return;
              await importTotpPayloadFlow(context, ref, raw);
              if (mounted) _recompute();
            },
          ),
          IconButton(
            tooltip: l10n.totpManualAddTooltip,
            icon: const Icon(LucideIcons.plus, size: 18.5),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LoginTemplatePickerScreen(),
                ),
              );
              if (mounted) _recompute();
            },
          ),
        ],
      ),
      body: totpItems.isEmpty
          ? VpEmptyState(
              icon: LucideIcons.timer,
              title: l10n.totpEmptyHint,
              action: FilledButton.icon(
                onPressed: () async {
                  final raw = await pickOrScanQrPayload(context);
                  if (raw == null || !context.mounted) return;
                  await importTotpPayloadFlow(context, ref, raw);
                  if (mounted) _recompute();
                },
                icon: const Icon(LucideIcons.scanQrCode, size: 16),
                label: Text(l10n.totpImportTooltip),
              ),
            )
          : ListView.builder(
              primary: false,
              padding: const EdgeInsets.all(18),
              itemCount: totpItems.length,
              itemBuilder: (context, index) {
                final item = totpItems[index];
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: VpSurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        onTap: () async {
                          final entry = _codesNotifier.value[item.id];
                          if (entry == null) return;
                          await ref
                              .read(vaultSessionProvider.notifier)
                              .copySensitive(entry.code);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.totpCopiedToast(item.title)),
                            ),
                          );
                        },
                        onLongPress: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ItemDetailScreen(itemId: item.id),
                            ),
                          );
                        },
                        child: Row(
                          children: [
                              ItemAvatar(item: item, size: 40),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.localizedDerivedSubtitle(l10n),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: cs.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              ValueListenableBuilder<
                                  Map<
                                      String,
                                      ({
                                        String code,
                                        int remaining,
                                        int period
                                      })>>(
                                valueListenable: _codesNotifier,
                                builder: (context, codes, _) {
                                  final entry = codes[item.id];
                                  if (entry == null) {
                                    return Text(
                                      l10n.totpComputingPlaceholder,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    );
                                  }
                                  final isUrgent = entry.remaining <= 5;
                                  final ringColor =
                                      isUrgent ? tokens.danger : cs.primary;
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            TotpService.formatCode(entry.code),
                                            style: AppTheme.monoStyle(
                                              context,
                                              fontSize: 19,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.4,
                                              color: isUrgent
                                                  ? tokens.danger
                                                  : cs.onSurface,
                                            ),
                                          ),
                                          Text(
                                            '${entry.remaining}s',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontSize: 11,
                                                  fontWeight: isUrgent
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: isUrgent
                                                      ? tokens.danger
                                                      : cs.onSurfaceVariant,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures(),
                                                  ],
                                                ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        width: 26,
                                        height: 26,
                                        child: RepaintBoundary(
                                          child: CircularProgressIndicator(
                                            value:
                                                (entry.remaining / entry.period)
                                                    .clamp(0.0, 1.0),
                                            strokeWidth: 3,
                                            backgroundColor:
                                                tokens.subtleSurfaceBg,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              ringColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                );
              },
            ),
    );
  }
}
