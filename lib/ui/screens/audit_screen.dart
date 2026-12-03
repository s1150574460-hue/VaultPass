import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/vault_models.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../widgets/category_icon.dart';
import 'item_detail_screen.dart';

class AuditScreen extends ConsumerWidget {
  const AuditScreen({super.key});

  void _openGroup(BuildContext context, String title, List<VaultItem> items) {
    final l10n = context.l10n;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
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
                        subtitle: Text(item.derivedSubtitle),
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
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final report = ref.watch(
      vaultSessionProvider.select((s) => s.auditReport),
    );
    final reusedItems =
        report.reusedGroups.values.expand((list) => list).toList();

    final scoreColor = report.healthScore >= 80
        ? Colors.green
        : (report.healthScore >= 50 ? Colors.orange : Colors.red);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.auditTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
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
                          strokeWidth: 8,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(scoreColor),
                        ),
                        Text(
                          '${report.healthScore}',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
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
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(l10n.auditTotalChecked(report.totalChecked)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _AuditTile(
            icon: Icons.warning_amber_rounded,
            color: Colors.red,
            title: l10n.auditCardWeakTitle,
            subtitle: l10n.auditCardWeakSubtitle,
            count: report.weakItems.length,
            onTap: () =>
                _openGroup(context, l10n.auditCardWeakGroup, report.weakItems),
          ),
          _AuditTile(
            icon: Icons.content_copy_rounded,
            color: Colors.orange,
            title: l10n.auditCardReusedTitle,
            subtitle: l10n.auditCardReusedSubtitle(report.reusedGroups.length),
            count: report.reusedCount,
            onTap: () =>
                _openGroup(context, l10n.auditCardReusedGroup, reusedItems),
          ),
          _AuditTile(
            icon: Icons.schedule_rounded,
            color: Colors.amber.shade800,
            title: l10n.auditCardOldTitle,
            subtitle: l10n.auditCardOldSubtitle,
            count: report.oldItems.length,
            onTap: () =>
                _openGroup(context, l10n.auditCardOldTitle, report.oldItems),
          ),
          _AuditTile(
            icon: Icons.phonelink_lock_rounded,
            color: Colors.blue,
            title: l10n.auditCardMissing2faTitle,
            subtitle: l10n.auditCardMissing2faSubtitle,
            count: report.missing2faItems.length,
            onTap: () => _openGroup(
              context,
              l10n.auditCardMissing2faGroup,
              report.missing2faItems,
            ),
          ),
          _AuditTile(
            icon: Icons.credit_card_off_rounded,
            color: Colors.purple,
            title: l10n.auditCardExpiringTitle,
            subtitle: l10n.auditCardExpiringSubtitle,
            count: report.expiringCards.length,
            onTap: () => _openGroup(
              context,
              l10n.auditCardExpiringGroup,
              report.expiringCards,
            ),
          ),
        ],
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
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: Chip(
          label: Text('$count'),
          backgroundColor: count > 0
              ? color.withValues(alpha: 0.14)
              : Colors.green.withValues(alpha: 0.14),
        ),
        onTap: onTap,
      ),
    );
  }
}
