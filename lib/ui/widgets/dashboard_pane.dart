import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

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

  final ValueChanged<AuditFilterType> onSelectAuditFilter;
  final VoidCallback onOpenTotp;
  final bool showHeader;

  String _scoreLabel(int score) {
    if (score >= 85) return '优';
    if (score >= 70) return '良';
    if (score >= 50) return '中';
    return '低';
  }

  Color _scoreColor(int score) {
    if (score >= 80) return AppTheme.brandEmerald;
    if (score >= 50) return AppTheme.brandAmber;
    return AppTheme.brandRed;
  }

  void _showScoreDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('安全分数计算说明'),
        content: const Text(
          '安全分数基于所有活跃密码条目的综合安全性计算：\n\n'
          '• 弱密码、重复或高度相似密码、超过 180 天未更新密码以及未启用两步验证 (2FA) 都会降低分数。\n'
          '• 点击「已外泄」卡片可按需通过 HaveIBeenPwned k-匿名协议在线检测密码是否出现在公开数据泄露库中（仅发送 SHA-1 哈希前 5 位前缀，明文密码与完整哈希永不离开本地设备）。',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('知道了'),
          ),
        ],
      ),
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
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(vaultSessionProvider);
    final notifier = ref.read(vaultSessionProvider.notifier);
    final report = session.auditReport;
    final scoreColor = _scoreColor(report.healthScore);
    final scoreRating = _scoreLabel(report.healthScore);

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
              label: '非常好',
              suffix: '项目',
              onInfo: () => _showMetricInfo(
                context,
                '非常好项目',
                AuditFilterType.strong.description,
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.strong),
            ),
            _MetricCard(
              count: session.breachedItems.length,
              countColor: const Color(0xFFDC2626),
              label: '已外泄',
              suffix: '项目',
              trailing: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: session.isCheckingBreaches
                    ? null
                    : notifier.checkBreachesOnline,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.selectedTileBg(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (session.isCheckingBreaches) ...[
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          session.breachCheckTotal > 0
                              ? '检测 ${session.breachCheckCompleted}/${session.breachCheckTotal}'
                              : '检测中...',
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
                          session.breachCheckedAt == null ? '联网检测' : '重新检测',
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
              ),
              onInfo: () => _showMetricInfo(
                context,
                '已外泄项目（k-匿名在线检测）',
                '${AuditFilterType.breached.description}。\n\n'
                    '隐私保障：仅向 HaveIBeenPwned 发送密码 SHA-1 哈希的前 5 位字符，在本地完成完整比对，服务器无法得知您的密码。'
                    '${session.breachCheckedAt != null ? '\n\n上次检测：${DateFormat('yyyy-MM-dd HH:mm').format(session.breachCheckedAt!.toLocal())}' : ''}',
              ),
              onTap: () {
                if (session.breachCheckedAt == null &&
                    !session.isCheckingBreaches) {
                  notifier.checkBreachesOnline();
                }
                onSelectAuditFilter(AuditFilterType.breached);
              },
            ),
            _MetricCard(
              count: report.weakItems.length,
              countColor: const Color(0xFFF97316),
              label: '弱',
              suffix: '项目',
              onInfo: () => _showMetricInfo(
                context,
                '弱密码项目',
                AuditFilterType.weak.description,
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.weak),
            ),
            _MetricCard(
              count: report.similarItems.length,
              countColor: const Color(0xFFD97706),
              label: '相似',
              suffix: '项目',
              onInfo: () => _showMetricInfo(
                context,
                '相似 / 重复项目',
                AuditFilterType.similar.description,
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.similar),
            ),
            _MetricCard(
              count: report.missing2faItems.length,
              countColor: AppTheme.brandBlue,
              label: '缺失 2FA',
              suffix: '项目',
              onInfo: () => _showMetricInfo(
                context,
                '未开启两步验证',
                AuditFilterType.missing2fa.description,
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.missing2fa),
            ),
            _MetricCard(
              count: report.oldItems.length,
              countColor: const Color(0xFF0284C7),
              label: '长期未换',
              suffix: '项目',
              onInfo: () => _showMetricInfo(
                context,
                '长期未更换密码',
                AuditFilterType.old.description,
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.old),
            ),
            _MetricCard(
              count: report.expiringCards.length,
              countColor: const Color(0xFF7C3AED),
              label: '已过期',
              suffix: '项目',
              onInfo: () => _showMetricInfo(
                context,
                '即将过期卡证',
                AuditFilterType.expiring.description,
              ),
              onTap: () => onSelectAuditFilter(AuditFilterType.expiring),
            ),
            _MetricCard(
              count: session.totpItems.length,
              countColor: const Color(0xFF0D9488),
              label: '动态验证码',
              suffix: '项目',
              onInfo: () => _showMetricInfo(
                context,
                '支持 TOTP 2FA',
                '已绑定 RFC 6238 动态验证码密钥，可点击查看实时 6/8 位一次性口令。',
              ),
              onTap: onOpenTotp,
            ),
          ];

          return ListView(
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
                    const Text(
                      '主页',
                      style: TextStyle(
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
                            'VaultPass 离线加密版',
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
              if (session.breachError != null) ...[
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
                          session.breachError!,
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
                                const Text(
                                  '安全分数',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(9),
                                  child: LinearProgressIndicator(
                                    value: report.healthScore / 100.0,
                                    minHeight: 16,
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      scoreColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                InkWell(
                                  onTap: () => _showScoreDialog(context),
                                  child: Text(
                                    '这个分数是什么意思?',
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
                            '${session.activeItems.length}',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '项目总数',
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          const Spacer(),
                          if (session.breachCheckedAt != null)
                            Text(
                              '泄露检测: ${DateFormat('MM-dd HH:mm').format(session.breachCheckedAt!.toLocal())}',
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
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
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
              const Spacer(),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
