import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/crypto/vault_crypto.dart';
import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/import_export/backup_service.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/storage/vault_repository.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import 'english_ime_guard.dart';

const Set<String> _unsupportedBinaryExtensions = {
  'png',
  'jpg',
  'jpeg',
  'gif',
  'webp',
  'bmp',
  'pdf',
  'zip',
  '7z',
  'rar',
  'tar',
  'gz',
  'apk',
  'exe',
  'dll',
  'msi',
};

/// Prompts the user to re-enter the Master Password before exporting vault data.
Future<bool> showMasterPasswordReauthDialog(
  BuildContext context,
  WidgetRef ref,
  UnlockedVault vault, {
  required VaultExportFormat format,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _MasterPasswordReauthDialog(
      vault: vault,
      format: format,
    ),
  );
  return result == true;
}

class _MasterPasswordReauthDialog extends ConsumerStatefulWidget {
  const _MasterPasswordReauthDialog({
    required this.vault,
    required this.format,
  });

  final UnlockedVault vault;
  final VaultExportFormat format;

  @override
  ConsumerState<_MasterPasswordReauthDialog> createState() =>
      _MasterPasswordReauthDialogState();
}

class _MasterPasswordReauthDialogState
    extends ConsumerState<_MasterPasswordReauthDialog> {
  final _pwdCtrl = TextEditingController();
  bool _obscure = true;
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _pwdCtrl.clear();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pwd = _pwdCtrl.text;
    if (pwd.isEmpty || _verifying) return;

    setState(() {
      _verifying = true;
      _error = null;
    });

    final ok = await ref
        .read(vaultSessionProvider.notifier)
        .verifyMasterPassword(widget.vault, pwd);
    if (!mounted) return;

    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _verifying = false;
        _error = context.l10n.exportVerifyPwdWrong;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final isPlaintext = !widget.format.isEncrypted;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.verified_user_outlined),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.exportVerifyTitle)),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.exportVerifyHeader(
                widget.vault.summary.name,
                widget.format.label,
              ),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isPlaintext
                    ? cs.errorContainer
                    : cs.secondaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isPlaintext
                        ? Icons.warning_amber_rounded
                        : Icons.lock_outline_rounded,
                    size: 20,
                    color: isPlaintext
                        ? cs.onErrorContainer
                        : cs.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isPlaintext
                          ? l10n.exportVerifyPlaintextWarn(
                              widget.format.extension.toUpperCase(),
                            )
                          : l10n.exportVerifyEncryptedDesc,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isPlaintext
                                ? cs.onErrorContainer
                                : cs.onSecondaryContainer,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            EnglishImeGuard(
              activeOnMount: true,
              child: TextField(
                controller: _pwdCtrl,
                obscureText: _obscure,
                autofocus: true,
                enabled: !_verifying,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: l10n.exportVerifyPwdLabel,
                  prefixIcon: const Icon(Icons.key_rounded),
                  errorText: _error,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _verifying ? null : () => Navigator.pop(context, false),
          child: Text(l10n.actionCancel),
        ),
        FilledButton.icon(
          onPressed: _verifying ? null : _submit,
          icon: _verifying
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_rounded, size: 18),
          label: Text(
            _verifying ? l10n.exportVerifyingBtn : l10n.exportVerifyBtn,
          ),
        ),
      ],
    );
  }
}

/// Complete export flow: select format -> re-verify Master Password -> save/share file.
Future<void> showExportVaultFlow(
  BuildContext context,
  WidgetRef ref,
  UnlockedVault vault,
) async {
  final l10n = context.l10n;
  final activeCount = vault.data.items.where((i) => !i.isDeleted).length;
  var selected = VaultExportFormat.vpx;

  final chosenFormat = await showDialog<VaultExportFormat>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final dlgL10n = ctx.l10n;
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: Text(dlgL10n.exportFormatTitle),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    dlgL10n.exportFormatSubtitle(
                      vault.summary.name,
                      activeCount,
                    ),
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  ...VaultExportFormat.values.map((fmt) {
                    final isSelected = selected == fmt;
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected ? cs.primary : cs.outlineVariant,
                          width: isSelected ? 1.8 : 1,
                        ),
                      ),
                      color: isSelected
                          ? cs.primaryContainer.withValues(alpha: 0.35)
                          : null,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setDialogState(() => selected = fmt),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: isSelected ? cs.primary : cs.outline,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            fmt.label,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: fmt.isEncrypted
                                                ? cs.primaryContainer
                                                : cs.errorContainer,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            fmt.isEncrypted
                                                ? dlgL10n.exportBadgeEncrypted
                                                : dlgL10n.exportBadgePlaintext,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: fmt.isEncrypted
                                                  ? cs.onPrimaryContainer
                                                  : cs.onErrorContainer,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      fmt.description,
                                      style: Theme.of(ctx).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(dlgL10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: Text(dlgL10n.exportNextVerifyBtn),
            ),
          ],
        );
      },
    ),
  );

  if (chosenFormat == null || !context.mounted) return;

  final verified = await showMasterPasswordReauthDialog(
    context,
    ref,
    vault,
    format: chosenFormat,
  );
  if (!verified || !context.mounted) return;

  // Re-verify vault remained unlocked (e.g. auto-lock didn't fire during prompt)
  final currentVault =
      ref.read(vaultSessionProvider).unlockedVaults[vault.summary.id];
  if (currentVault == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.exportLockedCancelled)),
    );
    return;
  }

  final safeBase = currentVault.summary.name
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
      .trim();
  final baseName = safeBase.isEmpty ? 'VaultPass' : safeBase;
  final suffix = chosenFormat == VaultExportFormat.vpx ? 'backup' : 'export';
  final fileName = '${baseName}_$suffix.${chosenFormat.extension}';

  String? textPayload;

  switch (chosenFormat) {
    case VaultExportFormat.vpx:
      final attachments = await ref
          .read(vaultSessionProvider.notifier)
          .collectEncryptedAttachmentsForBackup(currentVault);
      textPayload = await VaultCrypto.encryptVaultContainer(
        data: currentVault.data,
        header: currentVault.header,
        dek: currentVault.dek,
        attachments: attachments,
      );
    case VaultExportFormat.json:
      textPayload = VaultImportExportService.exportToJson(
        currentVault.data.items,
        vaultName: currentVault.summary.name,
      );
    case VaultExportFormat.csv:
      textPayload = VaultImportExportService.exportToCsv(
        currentVault.data.items,
        includeBom: true,
      );
    case VaultExportFormat.txt:
      textPayload = VaultImportExportService.exportToTxt(
        currentVault.data.items,
        vaultName: currentVault.summary.name,
      );
  }

  if (PlatformBridge.isDesktop) {
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: chosenFormat.isEncrypted
          ? l10n.exportDialogTitleEncrypted(chosenFormat.label)
          : l10n.exportDialogTitlePlaintext(chosenFormat.label),
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: [chosenFormat.extension],
    );
    if (savePath == null) return;

    final extDot = '.${chosenFormat.extension}';
    final targetPath = savePath.toLowerCase().endsWith(extDot)
        ? savePath
        : '$savePath$extDot';

    try {
      await File(targetPath).writeAsString(textPayload, flush: true);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.exportSuccessToast(chosenFormat.label, targetPath),
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.exportFailedToast(e.toString()))),
      );
    }
    return;
  }

  File? tmpFile;
  try {
    final tmpDir = await getTemporaryDirectory();
    final outPath = '${tmpDir.path}${Platform.pathSeparator}$fileName';
    tmpFile = File(outPath);
    await tmpFile.writeAsString(textPayload, flush: true);

    await Share.shareXFiles(
      [XFile(outPath)],
      text: chosenFormat.isEncrypted
          ? l10n.exportShareSubjectEncrypted(currentVault.summary.name)
          : l10n.exportShareSubjectPlaintext(chosenFormat.label),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.exportFailedToast(e.toString()))),
      );
    }
  } finally {
    final cleanupTarget = tmpFile;
    if (cleanupTarget != null) {
      unawaited(
        Future<void>.delayed(
          Duration(seconds: chosenFormat.isEncrypted ? 120 : 60),
          () async {
            try {
              if (await cleanupTarget.exists()) await cleanupTarget.delete();
            } on FileSystemException catch (e) {
              AppDiagnostics.record(
                'ui.temp_cleanup',
                'Failed to delete temporary export file',
                error: e,
                level: AppDiagnosticLevel.error,
              );
            }
          },
        ),
      );
    }
  }
}

/// Imports passwords from `.csv`, `.json`, or `.txt` files into the active vault.
Future<void> showImportPasswordFileFlow(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = context.l10n;
  final session = ref.read(vaultSessionProvider);
  if (session.activeUnlockedVault == null) return;

  final picked = await FilePicker.platform.pickFiles(
    dialogTitle: l10n.importPickTitle,
    type: PlatformBridge.isDesktop ? FileType.custom : FileType.any,
    allowedExtensions: PlatformBridge.isDesktop ? ['csv', 'json', 'txt', 'tsv'] : null,
  );
  if (picked == null || picked.files.single.path == null || !context.mounted) {
    return;
  }

  final filePath = picked.files.single.path!;
  final dotIdx = filePath.lastIndexOf('.');
  final ext = (dotIdx >= 0 && dotIdx + 1 < filePath.length)
      ? filePath.substring(dotIdx + 1).toLowerCase()
      : '';

  if (ext == 'vpx') {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.importVpxRedirect),
      ),
    );
    return;
  }
  if (_unsupportedBinaryExtensions.contains(ext)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.importUnsupportedExt(ext))),
    );
    return;
  }

  try {
    final file = File(filePath);
    final stat = await file.stat();
    if (stat.size > VaultImportExportService.maxImportBytes) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.importTooLarge)),
        );
      }
      return;
    }

    final bytes = await file.readAsBytes();
    final content = VaultImportExportService.decodeTextBytes(bytes);

    final result = await ref
        .read(vaultSessionProvider.notifier)
        .importContentIntoActiveVault(content, fileExtension: ext);
    if (!context.mounted) return;
    if (result.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.importNoRecords)),
      );
      return;
    }
    final baseMsg =
        l10n.importSuccessToast(result.items.length, result.detectedFormat);
    final skippedSuffix = result.skippedCount > 0
        ? '（已跳过 ${result.skippedCount} 条无效或已删除记录）'
        : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$baseMsg$skippedSuffix'),
      ),
    );
  } on FormatException catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.importFailedToast(e.message))),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.importFailedToast(e.toString()))),
    );
  }
}
