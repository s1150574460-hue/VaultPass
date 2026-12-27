import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import 'vp_components.dart';

/// Enpass-style Home Security Dashboard (Security Score bar + 2-column metric cards).
class DashboardPane extends ConsumerWidget {
  const DashboardPane({
    super.key,
    required this.onSelectAuditFilter,
    required this.onOpenTotp,
    this.showHeader = true,
  });

  static final DateFormat _breachDialogDateFmt = DateFormat('yyyy-MM-dd HH:mm');
  static final DateFormat _breachInlineDateFmt = DateFormat('MM-dd HH:mm');

  final ValueChanged<AuditFilterType> onSelectAuditFilter;
  final VoidCallback onOpenTotp;
  final bool showHeader;

  String _scoreLabel(AppLocalizations l10n, int score) {
    if (score >= 85) return l10n.dashboardScoreExcellent;
    if (score >= 70) return l10n.dashboardScoreGood;
    if (score >= 50) return l10n.dashboardScoreFair;
    return l10n.dashboardScoreLow;
  }

  Color _scoreColor(VaultThemeTokens tokens, int score) {
    if (score >= 80) return tokens.success;
    if (score >= 50) return tokens.warning;
    return tokens.danger;
  }

  Color _scoreBg(VaultThemeTokens tokens, int score) {
    if (score >= 80) return tokens.successBg;
    if (score >= 50) return tokens.warningBg;
    return tokens.dangerBg;
  }

  void _showScoreDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final l10n = ctx.l10n;
        return AlertDialog(
          title: Text(l10n.dashboardScoreDialogTitle),
          content: Text(l10n.dashboardScoreDialogBody),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.actionGotIt),
            ),
          ],
        );
      },
    );
  }

  void _showMetricInfo(BuildContext context, String title, String desc) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(desc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.actionClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final (
      report,
      activeCount,
      breachedCount,
      totpCount,
      breachCheckedAt,
      breachError,
    ) = ref.watch(
      vaultSessionProvider.select(
        (s) => (
          s.auditReport,
          s.activeItems.length,
          s.breachedItems.length,
          s.totpItems.length,
          s.breachCheckedAt,
          s.breachError,
        ),
      ),
    );
    final showOldPasswords = ref.watch(
      settingsProvider.select((s) => s.showOldPasswords),
    );
    final notifier = ref.read(vaultSessionProvider.notifier);
    final scoreColor = _scoreColor(tokens, report.healthScore);
    final scoreBg = _scoreBg(tokens, report.healthScore);
    final scoreRating = _scoreLabel(l10n, report.healthScore);
    final orangeAccent =
        tokens.isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C);
    final purpleAccent =
        tokens.isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
    final tealAccent =
        tokens.isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488);

    return Container(
      color: tokens.canvasBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTwoCol = constraints.maxWidth >= 520;
          final horizontalPad = constraints.maxWidth >= 700 ? 28.0 : 16.0;

          final cards = <Widget>[
            _MetricCard(
              icon: LucideIcons.shieldCheck,
              count: report.strongItems.length,
              countColor: tokens.success,
              label: AuditFilterType.strong.localizedLabel(l10n),
              suffix: l10n.dashboardCardSuffix,
              onInfo: () => _showMetricInfo(
                context,
                l10n.dashboardStrongDialogTitle,
                AuditFilterType.strong.localizedDescription(l10n),
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.strong),
            ),
            _MetricCard(
              icon: LucideIcons.triangleAlert,
              count: breachedCount,
              countColor: tokens.danger,
              label: AuditFilterType.breached.localizedLabel(l10n),
              suffix: l10n.dashboardCardSuffix,
              trailing: Consumer(
                builder: (ctx, cRef, _) {
                  final (
                    isChecking,
                    completed,
                    total,
                    checkedAt,
                  ) = cRef.watch(
                    vaultSessionProvider.select(
                      (s) => (
                        s.isCheckingBreaches,
                        s.breachCheckCompleted,
                        s.breachCheckTotal,
                        s.breachCheckedAt,
                      ),
                    ),
                  );
                  final cTokens = ctx.vpTokens;
                  final cPrimary = Theme.of(ctx).colorScheme.primary;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: isChecking ? null : notifier.checkBreachesOnline,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: cTokens.selectedBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cTokens.selectedBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isChecking) ...[
                            SizedBox(
                              width: 11,
                              height: 11,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cPrimary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              total > 0
                                  ? l10n.dashboardCheckProgress(
                                      completed,
                                      total,
                                    )
                                  : l10n.dashboardChecking,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: cPrimary,
                              ),
                            ),
                          ] else ...[
                            Icon(
                              LucideIcons.refreshCw,
                              size: 12.5,
                              color: cPrimary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              checkedAt == null
                                  ? l10n.dashboardCheckOnline
                                  : l10n.dashboardRecheck,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: cPrimary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
              onInfo: () => _showMetricInfo(
                context,
                l10n.dashboardBreachedDialogTitle,
                '${AuditFilterType.breached.localizedDescription(l10n)}.\n\n'
                    '${l10n.dashboardBreachedDialogPrivacy}'
                    '${breachCheckedAt != null ? '\n\n${l10n.dashboardLastCheckTime(_breachDialogDateFmt.format(breachCheckedAt.toLocal()))}' : ''}',
              ),
              onTap: () {
                if (breachCheckedAt == null &&
                    !ref.read(vaultSessionProvider).isCheckingBreaches) {
                  notifier.checkBreachesOnline();
                }
                onSelectAuditFilter(AuditFilterType.breached);
              },
            ),
            _MetricCard(
              icon: LucideIcons.lockOpen,
              count: report.weakItems.length,
              countColor: orangeAccent,
              label: AuditFilterType.weak.localizedLabel(l10n),
              suffix: l10n.dashboardCardSuffix,
              onInfo: () => _showMetricInfo(
                context,
                l10n.dashboardWeakDialogTitle,
                AuditFilterType.weak.localizedDescription(l10n),
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.weak),
            ),
            _MetricCard(
              icon: LucideIcons.keyRound,
              count: report.similarItems.length,
              countColor: tokens.warning,
              label: AuditFilterType.similar.localizedLabel(l10n),
              suffix: l10n.dashboardCardSuffix,
              onInfo: () => _showMetricInfo(
                context,
                l10n.dashboardSimilarDialogTitle,
                AuditFilterType.similar.localizedDescription(l10n),
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.similar),
            ),
            _MetricCard(
              icon: LucideIcons.smartphone,
              count: report.missing2faItems.length,
              countColor: cs.primary,
              label: AuditFilterType.missing2fa.localizedLabel(l10n),
              suffix: l10n.dashboardCardSuffix,
              onInfo: () => _showMetricInfo(
                context,
                l10n.dashboardMissing2faDialogTitle,
                AuditFilterType.missing2fa.localizedDescription(l10n),
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.missing2fa),
            ),
            if (showOldPasswords)
              _MetricCard(
                icon: LucideIcons.history,
                count: report.oldItems.length,
                countColor: tokens.info,
                label: AuditFilterType.old.localizedLabel(l10n),
                suffix: l10n.dashboardCardSuffix,
                onInfo: () => _showMetricInfo(
                  context,
                  l10n.dashboardOldDialogTitle,
                  AuditFilterType.old.localizedDescription(l10n),
                ),
                onTap: () => onSelectAuditFilter(AuditFilterType.old),
              ),
            _MetricCard(
              icon: LucideIcons.calendarX,
              count: report.expiringCards.length,
              countColor: purpleAccent,
              label: AuditFilterType.expiring.localizedLabel(l10n),
              suffix: l10n.dashboardCardSuffix,
              onInfo: () => _showMetricInfo(
                context,
                l10n.dashboardExpiringDialogTitle,
                AuditFilterType.expiring.localizedDescription(l10n),
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.expiring),
            ),
            _MetricCard(
              icon: LucideIcons.timer,
              count: totpCount,
              countColor: tealAccent,
              label: l10n.dashboardTotpCardLabel,
              suffix: l10n.dashboardCardSuffix,
              onInfo: () => _showMetricInfo(
                context,
                l10n.dashboardTotpDialogTitle,
                l10n.dashboardTotpDialogBody,
              ),
              onTap: onOpenTotp,
            ),
          ];

          return ListView(
            primary: false,
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              22,
              horizontalPad,
              32,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showHeader) ...[
                        Row(
                          children: [
                            Text(
                              l10n.sidebarHome,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const Spacer(),
                            VpBadge(
                              icon: LucideIcons.shieldCheck,
                              label: l10n.dashboardBadge,
                              color: cs.primary,
                              backgroundColor: tokens.selectedBg,
                              borderColor: tokens.selectedBorder,
                              pill: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (breachError != null) ...[
                        VpBanner(
                          tone: VpBannerTone.danger,
                          message: breachError,
                        ),
                        const SizedBox(height: 12),
                      ],
                      VpSurfaceCard(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.dashboardSecurityScore,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                          value: report.healthScore / 100.0,
                                          minHeight: 10,
                                          backgroundColor:
                                              tokens.subtleSurfaceBg,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            scoreColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(6),
                                        onTap: () => _showScoreDialog(context),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 2,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.info,
                                                size: 13,
                                                color: cs.primary,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                l10n.dashboardScoreExplainLink,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: cs.primary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 28),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${report.healthScore}',
                                      style: TextStyle(
                                        fontSize: 38,
                                        fontWeight: FontWeight.w700,
                                        color: scoreColor,
                                        height: 1.0,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    VpBadge(
                                      label: scoreRating,
                                      color: scoreColor,
                                      backgroundColor: scoreBg,
                                      pill: true,
                                      fontSize: 11,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Divider(height: 1, color: tokens.borderSubtle),
                            const SizedBox(height: 14),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '$activeCount',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: cs.primary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l10n.dashboardTotalItems,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                const Spacer(),
                                if (breachCheckedAt != null)
                                  Text(
                                    l10n.dashboardBreachCheckedAt(
                                      _breachInlineDateFmt.format(
                                        breachCheckedAt.toLocal(),
                                      ),
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          fontSize: 11.5,
                                          color: cs.onSurfaceVariant,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: cards.length,
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isTwoCol ? 2 : 1,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          mainAxisExtent: 76,
                        ),
                        itemBuilder: (_, i) => cards[i],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.count,
    required this.countColor,
    required this.label,
    required this.suffix,
    required this.onInfo,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final int count;
  final Color countColor;
  final String label;
  final String suffix;
  final VoidCallback onInfo;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    return VpSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: countColor.withValues(alpha: tokens.isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: countColor.withValues(alpha: tokens.isDark ? 0.28 : 0.16),
              ),
            ),
            child: Icon(icon, size: 17, color: countColor),
          ),
          const SizedBox(width: 12),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: countColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            suffix,
            style: TextStyle(
              fontSize: 12.5,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 5),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onInfo,
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(
                LucideIcons.info,
                size: 14,
                color: cs.onSurfaceVariant.withValues(alpha: 0.72),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing!,
          ],
        ],
      ),
    );
  }
}
