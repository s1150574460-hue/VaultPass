import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/app_info.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/update/update_check_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';

String localizeUpdateError(
  AppLocalizations l10n,
  UpdateCheckErrorKind? kind,
  int? statusCode,
) {
  return switch (kind) {
    UpdateCheckErrorKind.timeout => l10n.updateErrorTimeout,
    UpdateCheckErrorKind.rateLimited => l10n.updateErrorRateLimited,
    UpdateCheckErrorKind.noRelease => l10n.updateErrorNoRelease,
    UpdateCheckErrorKind.httpError =>
      l10n.updateErrorHttp(statusCode ?? 0),
    UpdateCheckErrorKind.invalidResponse => l10n.updateErrorInvalidResponse,
    UpdateCheckErrorKind.network || null => l10n.updateErrorNetwork,
  };
}

String formatReleaseAssetSize(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _formatPublishedDate(DateTime dateTime) {
  final local = dateTime.toLocal();
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

Future<void> triggerUpdateCheckFromSettings(
  BuildContext context,
  WidgetRef ref,
) async {
  final current = ref.read(updateCheckProvider);
  if (current.isChecking) return;
  if (current.hasUpdate) {
    await showUpdateCheckDialog(context, ref, autoCheckIfIdle: false);
    return;
  }

  final next = await ref.read(updateCheckProvider.notifier).checkForUpdates();
  if (!context.mounted) return;
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.maybeOf(context);
  switch (next.status) {
    case UpdateCheckStatus.updateAvailable:
      await showUpdateCheckDialog(context, ref, autoCheckIfIdle: false);
      break;
    case UpdateCheckStatus.upToDate:
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              l10n.updateUpToDateToast(
                next.result?.currentVersion ?? AppInfo.version,
              ),
            ),
          ),
        );
      break;
    case UpdateCheckStatus.error:
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              localizeUpdateError(l10n, next.errorKind, next.errorStatusCode),
            ),
          ),
        );
      break;
    case UpdateCheckStatus.idle:
    case UpdateCheckStatus.checking:
      break;
  }
}

Future<void> showUpdateCheckDialog(
  BuildContext context,
  WidgetRef ref, {
  bool autoCheckIfIdle = true,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _UpdateCheckDialog(autoCheckIfIdle: autoCheckIfIdle),
  );
}

class _UpdateCheckDialog extends ConsumerStatefulWidget {
  const _UpdateCheckDialog({required this.autoCheckIfIdle});

  final bool autoCheckIfIdle;

  @override
  ConsumerState<_UpdateCheckDialog> createState() => _UpdateCheckDialogState();
}

class _UpdateCheckDialogState extends ConsumerState<_UpdateCheckDialog> {
  String? _inlineNotice;

  @override
  void initState() {
    super.initState();
    if (widget.autoCheckIfIdle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = ref.read(updateCheckProvider);
        if (current.status == UpdateCheckStatus.idle ||
            current.status == UpdateCheckStatus.error ||
            current.status == UpdateCheckStatus.upToDate) {
          _triggerRecheck();
        }
      });
    }
  }

  void _triggerRecheck() {
    if (_inlineNotice != null && mounted) {
      setState(() => _inlineNotice = null);
    }
    ref.read(updateCheckProvider.notifier).checkForUpdates();
  }

  Future<void> _openUrl(String url) async {
    final l10n = context.l10n;
    final launched = await PlatformBridge.launchExternalUrl(url);
    if (launched) {
      if (_inlineNotice != null && mounted) {
        setState(() => _inlineNotice = null);
      }
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: url));
    } catch (_) {
      // Ignore clipboard failures on headless or restricted environments.
    }
    if (!mounted) return;
    setState(() => _inlineNotice = l10n.updateOpenUrlFailedToast);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.updateOpenUrlFailedToast)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final updateState = ref.watch(updateCheckProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = AppTheme.borderColor(context);
    final isDark = AppTheme.isDark(context);

    final (IconData headerIcon, Color iconColor, String headerTitle) =
        switch (updateState.status) {
      UpdateCheckStatus.updateAvailable => (
          LucideIcons.arrowUpCircle,
          AppTheme.brandEmerald,
          l10n.updateDialogAvailableTitle,
        ),
      UpdateCheckStatus.upToDate => (
          LucideIcons.circleCheck,
          AppTheme.brandEmerald,
          l10n.updateDialogUpToDateTitle,
        ),
      UpdateCheckStatus.error => (
          LucideIcons.circleAlert,
          colorScheme.error,
          l10n.updateDialogFailedTitle,
        ),
      UpdateCheckStatus.idle || UpdateCheckStatus.checking => (
          LucideIcons.refreshCw,
          colorScheme.primary,
          l10n.updateDialogTitle,
        ),
    };

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 560),
        child: Material(
          color: isDark ? colorScheme.surface : Colors.white,
          elevation: 14,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                child: Row(
                  children: [
                    Icon(headerIcon, size: 20, color: iconColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        headerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.settingsCloseTooltip,
                      icon: const Icon(LucideIcons.x, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: _buildBody(context, l10n, updateState),
                ),
              ),
              if (_inlineNotice != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.brandAmber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.brandAmber.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.info,
                          size: 15,
                          color: AppTheme.brandAmber,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _inlineNotice!,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Divider(height: 1, color: borderColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: _buildFooter(context, l10n, updateState),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    UpdateCheckState updateState,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = AppTheme.borderColor(context);
    final isDark = AppTheme.isDark(context);

    switch (updateState.status) {
      case UpdateCheckStatus.idle:
      case UpdateCheckStatus.checking:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.settingsCheckUpdateChecking,
                style: TextStyle(
                  fontSize: 13.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );

      case UpdateCheckStatus.upToDate:
        final version = updateState.result?.currentVersion ?? AppInfo.version;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              const Icon(
                LucideIcons.circleCheck,
                size: 24,
                color: AppTheme.brandEmerald,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.settingsCheckUpdateUpToDate(version),
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        );

      case UpdateCheckStatus.error:
        final msg = localizeUpdateError(
          l10n,
          updateState.errorKind,
          updateState.errorStatusCode,
        );
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colorScheme.errorContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: colorScheme.error.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.circleAlert,
                size: 18,
                color: colorScheme.error,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  msg,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );

      case UpdateCheckStatus.updateAvailable:
        final result = updateState.result;
        if (result == null) {
          return const SizedBox.shrink();
        }
        final asset = result.recommendedAsset;
        final sizeText =
            asset != null ? formatReleaseAssetSize(asset.sizeBytes) : '';
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.brandEmerald.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.brandEmerald.withValues(alpha: 0.32),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.releaseName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.updateDialogVersionCompare(
                      result.currentVersion,
                      result.latestVersion,
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (result.publishedAt != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      l10n.updateDialogPublishedAt(
                        _formatPublishedDate(result.publishedAt!),
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (asset != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.package,
                          size: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            sizeText.isNotEmpty
                                ? '${asset.name} ($sizeText)'
                                : asset.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.updateDialogReleaseNotesLabel,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(minHeight: 80, maxHeight: 240),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.25)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: SingleChildScrollView(
                primary: false,
                child: SelectionArea(
                  child: Text(
                    result.releaseNotes.isNotEmpty
                        ? result.releaseNotes
                        : l10n.updateDialogNoReleaseNotes,
                    style: const TextStyle(fontSize: 13, height: 1.45),
                  ),
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildFooter(
    BuildContext context,
    AppLocalizations l10n,
    UpdateCheckState updateState,
  ) {
    final result = updateState.result;
    final releaseUrl = result?.releaseUrl ?? AppInfo.githubReleasesUrl;

    switch (updateState.status) {
      case UpdateCheckStatus.idle:
      case UpdateCheckStatus.checking:
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.actionCancel),
            ),
          ],
        );

      case UpdateCheckStatus.upToDate:
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _openUrl(releaseUrl),
              icon: const Icon(LucideIcons.externalLink, size: 15),
              label: Text(l10n.updateDialogOpenReleaseBtn),
            ),
            TextButton.icon(
              onPressed: _triggerRecheck,
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: Text(l10n.updateDialogRecheckBtn),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.actionConfirm),
            ),
          ],
        );

      case UpdateCheckStatus.error:
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _openUrl(AppInfo.githubReleasesUrl),
              icon: const Icon(LucideIcons.externalLink, size: 15),
              label: Text(l10n.updateDialogOpenReleaseBtn),
            ),
            FilledButton.icon(
              onPressed: _triggerRecheck,
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: Text(l10n.settingsCheckUpdateActionRetry),
            ),
          ],
        );

      case UpdateCheckStatus.updateAvailable:
        final asset = result?.recommendedAsset;
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: _triggerRecheck,
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: Text(l10n.updateDialogRecheckBtn),
            ),
            if (asset != null) ...[
              OutlinedButton.icon(
                onPressed: () => _openUrl(releaseUrl),
                icon: const Icon(LucideIcons.externalLink, size: 15),
                label: Text(l10n.updateDialogOpenReleaseBtn),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: FilledButton.icon(
                  onPressed: () => _openUrl(asset.downloadUrl),
                  icon: const Icon(LucideIcons.download, size: 16),
                  label: Text(
                    l10n.updateDialogDownloadAssetBtn(asset.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ] else
              FilledButton.icon(
                onPressed: () => _openUrl(releaseUrl),
                icon: const Icon(LucideIcons.externalLink, size: 15),
                label: Text(l10n.updateDialogOpenReleaseBtn),
              ),
          ],
        );
    }
  }
}
