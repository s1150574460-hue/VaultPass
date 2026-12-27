import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/vault_models.dart';
import '../../core/security/password_audit.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/category_icon.dart';
import '../widgets/vp_components.dart';
import 'item_detail_screen.dart';

class AuditScreen extends ConsumerWidget {
  const AuditScreen({super.key});

  void _openGroup(
    BuildContext context,
    String title,
    List<VaultItem> Function(PasswordAuditReport report) selector,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _AuditGroupScreen(
          title: title,
          selector: selector,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    final report = ref.watch(
      vaultSessionProvider.select((s) => s.auditReport),
    );

    final scoreColor = report.healthScore >= 80
        ? tokens.success
        : (report.healthScore >= 50 ? tokens.warning : tokens.danger);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.auditTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  VpSurfaceCard(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 78,
                          height: 78,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: report.healthScore / 100.0,
                                strokeWidth: 7,
                                backgroundColor: tokens.subtleSurfaceBg,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(scoreColor),
                              ),
                              Text(
                                '${report.healthScore}',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: scoreColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.auditScoreTitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Text(l10n.auditTotalChecked(report.totalChecked)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _AuditTile(
                    icon: LucideIcons.triangleAlert,
                    color: tokens.danger,
                    title: l10n.auditCardWeakTitle,
                    subtitle: l10n.auditCardWeakSubtitle,
                    count: report.weakItems.length,
                    onTap: () => _openGroup(
                      context,
                      l10n.auditCardWeakGroup,
                      (r) => r.weakItems,
                    ),
                  ),
                  _AuditTile(
                    icon: LucideIcons.copy,
                    color: tokens.isDark
                        ? const Color(0xFFFB923C)
                        : const Color(0xFFEA580C),
                    title: l10n.auditCardReusedTitle,
                    subtitle: l10n.auditCardReusedSubtitle(
                      report.reusedGroups.length,
                    ),
                    count: report.reusedCount,
                    onTap: () => _openGroup(
                      context,
                      l10n.auditCardReusedGroup,
                      (r) => r.reusedGroups.values
                          .expand((list) => list)
                          .toList(),
                    ),
                  ),
                  _AuditTile(
                    icon: LucideIcons.history,
                    color: tokens.warning,
                    title: l10n.auditCardOldTitle,
                    subtitle: l10n.auditCardOldSubtitle,
                    count: report.oldItems.length,
                    onTap: () => _openGroup(
                      context,
                      l10n.auditCardOldTitle,
                      (r) => r.oldItems,
                    ),
                  ),
                  _AuditTile(
                    icon: LucideIcons.smartphone,
                    color: tokens.info,
                    title: l10n.auditCardMissing2faTitle,
                    subtitle: l10n.auditCardMissing2faSubtitle,
                    count: report.missing2faItems.length,
                    onTap: () => _openGroup(
                      context,
                      l10n.auditCardMissing2faGroup,
                      (r) => r.missing2faItems,
                    ),
                  ),
                  _AuditTile(
                    icon: LucideIcons.calendarX,
                    color: tokens.isDark
                        ? const Color(0xFFA78BFA)
                        : const Color(0xFF7C3AED),
                    title: l10n.auditCardExpiringTitle,
                    subtitle: l10n.auditCardExpiringSubtitle,
                    count: report.expiringCards.length,
                    onTap: () => _openGroup(
                      context,
                      l10n.auditCardExpiringGroup,
                      (r) => r.expiringCards,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditGroupScreen extends ConsumerWidget {
  const _AuditGroupScreen({
    required this.title,
    required this.selector,
  });

  final String title;
  final List<VaultItem> Function(PasswordAuditReport report) selector;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final items = ref.watch(
      vaultSessionProvider.select((s) => selector(s.auditReport)),
    );
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: items.isEmpty
          ? Center(child: Text(l10n.auditGoodEmpty))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (ctx, i) {
                final item = items[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: ItemAvatar(item: item),
                    title: Text(item.title),
                    subtitle: Text(item.localizedDerivedSubtitle(l10n)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(
                      ctx,
                      MaterialPageRoute(
                        builder: (_) => ItemDetailScreen(itemId: item.id),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final badgeColor = count > 0 ? color : tokens.success;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: VpSurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: tokens.isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: color.withValues(alpha: tokens.isDark ? 0.28 : 0.16),
                ),
              ),
              child: Icon(icon, size: 17.5, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            VpBadge(
              label: '$count',
              color: badgeColor,
              backgroundColor:
                  badgeColor.withValues(alpha: tokens.isDark ? 0.18 : 0.12),
              pill: true,
            ),
          ],
        ),
      ),
    );
  }
}
