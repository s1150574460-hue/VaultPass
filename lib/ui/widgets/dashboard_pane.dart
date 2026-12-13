import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';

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

  Color _scoreColor(int score) {
    if (score >= 80) return AppTheme.brandEmerald;
    if (score >= 50) return AppTheme.brandAmber;
    return AppTheme.brandRed;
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
    final scoreColor = _scoreColor(report.healthScore);
    final scoreRating = _scoreLabel(l10n, report.healthScore);

    return Container(
      color: AppTheme.canvasBg(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTwoCol = constraints.maxWidth >= 500;
          final horizontalPad = constraints.maxWidth >= 700 ? 28.0 : 16.0;

          final cards = <Widget>[
            _MetricCard(
              count: report.strongItems.length,
              countColor: const Color(0xFF16A34A),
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
              count: breachedCount,
              countColor: const Color(0xFFDC2626),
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
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: isChecking ? null : notifier.checkBreachesOnline,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.selectedTileBg(ctx),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isChecking) ...[
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              total > 0
                                  ? l10n.dashboardCheckProgress(
                                      completed,
                                      total,
                                    )
                                  : l10n.dashboardChecking,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ] else ...[
                            const Icon(
                              Icons.cloud_sync_outlined,
                              size: 14,
                              color: AppTheme.brandBlue,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              checkedAt == null
                                  ? l10n.dashboardCheckOnline
                                  : l10n.dashboardRecheck,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.brandBlue,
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
              count: report.weakItems.length,
              countColor: const Color(0xFFF97316),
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
              count: report.similarItems.length,
              countColor: const Color(0xFFD97706),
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
              count: report.missing2faItems.length,
              countColor: AppTheme.brandBlue,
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
                count: report.oldItems.length,
                countColor: const Color(0xFF0284C7),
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
              count: report.expiringCards.length,
              countColor: const Color(0xFF7C3AED),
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
              count: totpCount,
              countColor: const Color(0xFF0D9488),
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
              20,
              horizontalPad,
              28,
            ),
            children: [
              if (showHeader) ...[
                Row(
                  children: [
                    Text(
                      l10n.sidebarHome,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        borderRadius: BorderRadius.circular(16),
                        border:
                            Border.all(color: AppTheme.borderColor(context)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_user_rounded,
                            size: 15,
                            color: AppTheme.brandBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l10n.dashboardBadge,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (breachError != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          breachError,
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.dashboardSecurityScore,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                LinearProgressIndicator(
                                  value: report.healthScore / 100.0,
                                  minHeight: 16,
                                  borderRadius: BorderRadius.circular(9),
                                  backgroundColor: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    scoreColor,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                InkWell(
                                  onTap: () => _showScoreDialog(context),
                                  child: Text(
                                    l10n.dashboardScoreExplainLink,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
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
                                  fontSize: 36,
                                  fontWeight: FontWeight.w700,
                                  color: scoreColor,
                                  height: 1.05,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                scoreRating,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Divider(height: 1, color: AppTheme.borderColor(context)),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$activeCount',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.dashboardTotalItems,
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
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
                                  ?.copyWith(fontSize: 11.5),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: isTwoCol ? 2 : 1,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 74,
                ),
                itemBuilder: (_, i) => cards[i],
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
    required this.count,
    required this.countColor,
    required this.label,
    required this.suffix,
    required this.onInfo,
    required this.onTap,
    this.trailing,
  });

  final int count;
  final Color countColor;
  final String label;
  final String suffix;
  final VoidCallback onInfo;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: countColor,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                suffix,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onInfo,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
