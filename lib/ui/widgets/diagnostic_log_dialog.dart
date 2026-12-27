import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/diagnostics/diagnostic_log_service.dart';
import '../../core/platform/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';

String _formatLogBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

int _countLines(String text) {
  var count = 0;
  var hasNonWhitespace = false;
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c == 0x0A || c == 0x0D) {
      if (hasNonWhitespace) {
        count++;
        hasNonWhitespace = false;
      }
      if (c == 0x0D && i + 1 < text.length && text.codeUnitAt(i + 1) == 0x0A) {
        i++;
      }
    } else if (c > 0x20) {
      hasNonWhitespace = true;
    }
  }
  if (hasNonWhitespace) count++;
  return count;
}

int _countNonEmptyLines(List<String> lines) {
  var count = 0;
  for (final line in lines) {
    if (line.trim().isNotEmpty) count++;
  }
  return count;
}

Future<void> _exportDiagnosticReport(
  BuildContext context, {
  String? importedLogs,
  String? importedFileName,
}) async {
  final l10n = context.l10n;
  final report = await DiagnosticLogService.instance.buildFullReport(
    importedLogs: importedLogs,
    importedFileName: importedFileName,
  );
  if (!context.mounted) return;

  final stamp = DateTime.now()
      .toUtc()
      .toIso8601String()
      .replaceAll(':', '-')
      .split('.')
      .first;
  final fileName = 'vaultpass-diagnostics-$stamp.log';

  if (PlatformBridge.isDesktop) {
    try {
      final targetPath = await FilePicker.platform.saveFile(
        dialogTitle: l10n.diagExportLogsDialogTitle,
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: const ['log', 'txt'],
      );
      if (targetPath == null || !context.mounted) return;
      await File(targetPath).writeAsString(report, encoding: utf8, flush: true);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.diagExportSuccessToast(targetPath))),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.diagExportFailedToast('$e'))),
      );
    }
    return;
  }

  File? tmpFile;
  try {
    final tmpDir = await getTemporaryDirectory();
    final outPath = '${tmpDir.path}${Platform.pathSeparator}$fileName';
    tmpFile = File(outPath);
    await tmpFile.writeAsString(report, encoding: utf8, flush: true);
    await Share.shareXFiles([XFile(outPath)], text: l10n.diagLogViewerTitle);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.diagExportFailedToast('$e'))),
      );
    }
  } finally {
    final cleanup = tmpFile;
    if (cleanup != null) {
      unawaited(
        Future<void>.delayed(const Duration(seconds: 60), () async {
          try {
            if (await cleanup.exists()) await cleanup.delete();
          } catch (_) {}
        }),
      );
    }
  }
}

Future<void> showDiagnosticLogViewerDialog(
  BuildContext context,
  WidgetRef ref,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _DiagnosticLogViewerDialog(),
  );
}

Future<void> showGitHubFeedbackDialog(
  BuildContext context,
  WidgetRef ref, {
  String? initialImportedLogs,
  String? initialImportedFileName,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _GitHubFeedbackDialog(
      initialImportedLogs: initialImportedLogs,
      initialImportedFileName: initialImportedFileName,
    ),
  );
}

class _DiagnosticLogViewerDialog extends ConsumerStatefulWidget {
  const _DiagnosticLogViewerDialog();

  @override
  ConsumerState<_DiagnosticLogViewerDialog> createState() =>
      _DiagnosticLogViewerDialogState();
}

class _DiagnosticLogViewerDialogState
    extends ConsumerState<_DiagnosticLogViewerDialog> {
  bool _loading = true;
  DiagnosticLogStats? _stats;
  String _logs = '';
  List<String> _logLines = const [];
  int _cachedNonEmptyLines = 0;

  @override
  void initState() {
    super.initState();
    _reload(showSpinner: false);
  }

  Future<void> _reload({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() => _loading = true);
    }
    try {
      final snapshot = await DiagnosticLogService.instance.loadViewerSnapshot();
      final stats = snapshot.stats;
      final logs = snapshot.logs;
      final logLines = logs.trim().isEmpty
          ? const <String>[]
          : const LineSplitter().convert(logs);
      final nonEmptyCount = _countNonEmptyLines(logLines);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _logs = logs;
        _logLines = logLines;
        _cachedNonEmptyLines = nonEmptyCount;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loggingEnabled = ref.watch(
      settingsProvider.select((s) => s.diagnosticLoggingEnabled),
    );
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = AppTheme.borderColor(context);
    final isDark = AppTheme.isDark(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 600),
        child: Material(
          color: isDark ? colorScheme.surface : Colors.white,
          elevation: 14,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                child: Row(
                  children: [
                    const Icon(Icons.article_outlined, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.diagLogViewerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (loggingEnabled
                                  ? AppTheme.brandEmerald
                                  : colorScheme.outline)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          loggingEnabled
                              ? l10n.diagLogStatusEnabled
                              : l10n.diagLogStatusDisabled,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: loggingEnabled
                                ? AppTheme.brandEmerald
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: l10n.settingsCloseTooltip,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                child: Row(
                  children: [
                    Text(
                      l10n.diagLogStatsSummary(
                        _stats?.entryCount ?? _cachedNonEmptyLines,
                        _formatLogBytes(_stats?.totalBytes ?? 0),
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text(l10n.settingsAndroidAutofillRefresh),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.25)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _logs.trim().isEmpty
                            ? Center(
                                child: Text(
                                  l10n.diagLogEmptyHint,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              )
                            : SelectionArea(
                                child: ListView.builder(
                                  primary: false,
                                  itemCount: _logLines.length,
                                  itemBuilder: (_, idx) => Text(
                                    _logLines[idx],
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _loading
                          ? null
                          : () async {
                              await DiagnosticLogService.instance.clearLogs();
                              await _reload();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(l10n.diagLogsClearedToast),
                                ),
                              );
                            },
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: colorScheme.error,
                      ),
                      label: Text(
                        l10n.diagClearLogs,
                        style: TextStyle(color: colorScheme.error),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _loading
                          ? null
                          : () async {
                              final report = await DiagnosticLogService.instance
                                  .buildFullReport();
                              await Clipboard.setData(
                                ClipboardData(text: report),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(l10n.diagLogsCopiedToast),
                                ),
                              );
                            },
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: Text(l10n.diagCopyLogs),
                    ),
                    OutlinedButton.icon(
                      onPressed: _loading
                          ? null
                          : () => _exportDiagnosticReport(context),
                      icon: const Icon(Icons.file_download_outlined, size: 18),
                      label: Text(l10n.diagExportLogs),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.brandBlue,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _loading
                          ? null
                          : () {
                              final nav = Navigator.of(context);
                              final navContext = nav.context;
                              nav.pop();
                              showDialog<void>(
                                context: navContext,
                                builder: (_) => const _GitHubFeedbackDialog(),
                              );
                            },
                      icon: const Icon(Icons.bug_report_outlined, size: 18),
                      label: Text(l10n.diagSubmitToGithub),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GitHubFeedbackDialog extends ConsumerStatefulWidget {
  const _GitHubFeedbackDialog({
    this.initialImportedLogs,
    this.initialImportedFileName,
  });

  final String? initialImportedLogs;
  final String? initialImportedFileName;

  @override
  ConsumerState<_GitHubFeedbackDialog> createState() =>
      _GitHubFeedbackDialogState();
}

class _GitHubFeedbackDialogState extends ConsumerState<_GitHubFeedbackDialog> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _isBug = true;
  bool _includeLogs = true;
  bool _loadingLogs = true;
  bool _submitting = false;
  String _liveLogs = '';
  int _liveLogLineCount = 0;
  String? _importedLogs;
  int _importedLogLineCount = 0;
  String? _importedFileName;

  @override
  void initState() {
    super.initState();
    _importedLogs = widget.initialImportedLogs;
    _importedLogLineCount =
        _importedLogs != null ? _countLines(_importedLogs!) : 0;
    _importedFileName = widget.initialImportedFileName;
    _loadLiveLogs(showSpinner: false);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLiveLogs({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() => _loadingLogs = true);
    }
    try {
      final logs = await DiagnosticLogService.instance.readCombinedLogs();
      if (!mounted) return;
      setState(() {
        _liveLogs = logs;
        _liveLogLineCount = _countLines(logs);
        _loadingLogs = false;
      });
    } catch (e) {
      AppDiagnostics.record(
        'ui.feedback',
        'Failed to load live diagnostic logs',
        error: e,
      );
      if (!mounted) return;
      setState(() => _loadingLogs = false);
    }
  }

  String get _effectiveLogs => _importedLogs ?? _liveLogs;

  Future<void> _pickExternalLogFile() async {
    final l10n = context.l10n;
    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: l10n.feedbackImportLogFileDialogTitle,
        type: PlatformBridge.isDesktop ? FileType.custom : FileType.any,
        allowedExtensions: PlatformBridge.isDesktop ? const ['log', 'txt'] : null,
      );
      if (picked == null || picked.files.single.path == null || !mounted) {
        return;
      }
      const maxImportLogBytes = 5 * 1024 * 1024;
      final file = File(picked.files.single.path!);
      final fileLen = await file.length();
      if (fileLen > maxImportLogBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.feedbackImportFailedToast(l10n.feedbackLogTooLarge),
            ),
          ),
        );
        return;
      }
      final bytes = await file.readAsBytes();
      final raw = utf8.decode(bytes, allowMalformed: true);
      final sanitized =
          DiagnosticLogService.instance.sanitizeExternalLogContent(raw);
      if (!mounted) return;
      setState(() {
        _importedLogs = sanitized;
        _importedLogLineCount = _countLines(sanitized);
        _importedFileName = picked.files.single.name;
        _includeLogs = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.feedbackImportFailedToast('$e'))),
      );
    }
  }

  Future<void> _submitToGithub() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final l10n = context.l10n;
      final payload = DiagnosticLogService.instance.buildGitHubFeedbackPayload(
        title: _titleCtrl.text,
        description: _descCtrl.text,
        isBug: _isBug,
        includeLogs: _includeLogs,
        combinedLogs: _effectiveLogs,
        importedFileName: _importedFileName,
      );
      try {
        await Clipboard.setData(ClipboardData(text: payload.fullMarkdownBody));
      } catch (_) {
        // Ignore clipboard errors on unsupported/headless hosts.
      }
      final launched =
          await PlatformBridge.launchExternalUrl(payload.issueUri.toString());
      if (!mounted) return;
      if (launched) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              payload.logsTruncatedForUrl
                  ? l10n.feedbackOpenedTruncatedToast
                  : l10n.feedbackOpenedToast,
            ),
          ),
        );
      } else {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.feedbackLaunchFailedToast)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loggingEnabled = ref.watch(
      settingsProvider.select((s) => s.diagnosticLoggingEnabled),
    );
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = AppTheme.borderColor(context);
    final isDark = AppTheme.isDark(context);
    final effectiveLineCount =
        _importedLogs != null ? _importedLogLineCount : _liveLogLineCount;
    final showLoggingOffBanner = !loggingEnabled &&
        !_loadingLogs &&
        _liveLogs.trim().isEmpty &&
        _importedLogs == null;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 640),
        child: Material(
          color: isDark ? colorScheme.surface : Colors.white,
          elevation: 14,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                child: Row(
                  children: [
                    const Icon(Icons.bug_report_outlined, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.feedbackGithubTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.settingsCloseTooltip,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(l10n.feedbackTypeBug),
                          selected: _isBug,
                          onSelected: (_) => setState(() => _isBug = true),
                        ),
                        ChoiceChip(
                          label: Text(l10n.feedbackTypeFeature),
                          selected: !_isBug,
                          onSelected: (_) => setState(() => _isBug = false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.feedbackTitleLabel,
                        hintText: l10n.feedbackTitleHint,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: l10n.feedbackDescLabel,
                        hintText: l10n.feedbackDescHint,
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (showLoggingOffBanner) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.brandAmber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppTheme.brandAmber.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppTheme.brandAmber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.feedbackLoggingOffBanner,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                await ref
                                    .read(settingsProvider.notifier)
                                    .setDiagnosticLoggingEnabled(true);
                                await _loadLiveLogs();
                              },
                              child: Text(l10n.feedbackEnableLoggingNow),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            title: Text(
                              l10n.feedbackIncludeLogsTitle,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              l10n.feedbackIncludeLogsSubtitle,
                              style: const TextStyle(fontSize: 12),
                            ),
                            value: _includeLogs,
                            onChanged: (v) => setState(() => _includeLogs = v),
                          ),
                          Divider(height: 1, color: borderColor),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _pickExternalLogFile,
                                      icon: const Icon(
                                        Icons.upload_file_rounded,
                                        size: 17,
                                      ),
                                      label: Text(l10n.feedbackImportLogFile),
                                    ),
                                    if (_importedLogs != null)
                                      InputChip(
                                        label: Text(
                                          l10n.feedbackImportedFileChip(
                                            _importedFileName ?? 'imported.log',
                                            _importedLogLineCount,
                                          ),
                                        ),
                                        onDeleted: () => setState(() {
                                          _importedLogs = null;
                                          _importedLogLineCount = 0;
                                          _importedFileName = null;
                                        }),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  effectiveLineCount > 0
                                      ? l10n.feedbackLogsLineCount(
                                          effectiveLineCount,
                                        )
                                      : l10n.feedbackNoLogsWillAttach,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _exportDiagnosticReport(
                        context,
                        importedLogs: _importedLogs,
                        importedFileName: _importedFileName,
                      ),
                      icon: const Icon(Icons.file_download_outlined, size: 17),
                      label: Text(l10n.diagExportLogs),
                    ),
                    TextButton(
                      onPressed:
                          _submitting ? null : () => Navigator.of(context).pop(),
                      child: Text(l10n.actionCancel),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.brandBlue,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _submitting ? null : _submitToGithub,
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: Text(l10n.feedbackOpenGithubBtn),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
