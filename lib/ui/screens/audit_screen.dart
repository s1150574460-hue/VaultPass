import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/vault_models.dart';
import '../../state/app_providers.dart';
import '../widgets/category_icon.dart';
import 'item_detail_screen.dart';

class AuditScreen extends ConsumerWidget {
  const AuditScreen({super.key});

  void _openGroup(BuildContext context, String title, List<VaultItem> items) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: items.isEmpty
              ? const Center(child: Text('状态良好，无此类风险条目'))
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
    final report = ref.watch(vaultSessionProvider).auditReport;
    final reusedItems =
        report.reusedGroups.values.expand((list) => list).toList();

    final scoreColor = report.healthScore >= 80
        ? Colors.green
        : (report.healthScore >= 50 ? Colors.orange : Colors.red);

    return Scaffold(
      appBar: AppBar(
        title: const Text('安全审计'),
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
                          '密码健康度评分',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text('已检测 ${report.totalChecked} 个包含密码的条目'),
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
            title: '弱密码',
            subtitle: '长度不足 10 位或熵值过低',
            count: report.weakItems.length,
            onTap: () => _openGroup(context, '弱密码条目', report.weakItems),
          ),
          _AuditTile(
            icon: Icons.content_copy_rounded,
            color: Colors.orange,
            title: '重复使用的密码',
            subtitle: '${report.reusedGroups.length} 组密码被多个网站共用',
            count: report.reusedCount,
            onTap: () => _openGroup(context, '重复密码条目', reusedItems),
          ),
          _AuditTile(
            icon: Icons.schedule_rounded,
            color: Colors.amber.shade800,
            title: '长期未更换密码',
            subtitle: '超过 180 天未更新',
            count: report.oldItems.length,
            onTap: () => _openGroup(context, '长期未更换密码', report.oldItems),
          ),
          _AuditTile(
            icon: Icons.phonelink_lock_rounded,
            color: Colors.blue,
            title: '未开启两步验证 (2FA)',
            subtitle: '登录条目尚未绑定 TOTP 密钥',
            count: report.missing2faItems.length,
            onTap: () =>
                _openGroup(context, '未开启 2FA 的登录项', report.missing2faItems),
          ),
          _AuditTile(
            icon: Icons.credit_card_off_rounded,
            color: Colors.purple,
            title: '即将过期或已过期证件/银行卡',
            subtitle: '60 天内到期',
            count: report.expiringCards.length,
            onTap: () =>
                _openGroup(context, '即将过期的卡证', report.expiringCards),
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
