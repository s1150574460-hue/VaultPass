import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/crypto/vault_crypto.dart';
import '../../core/import_export/backup_service.dart';
import '../../core/storage/vault_repository.dart';
import '../../state/app_providers.dart';
import 'english_ime_guard.dart';

bool get _isDesktop =>
    !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

const int _maxImportBytes = 50 * 1024 * 1024;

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
        _error = '主密码错误，请重新输入';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isPlaintext = !widget.format.isEncrypted;

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.verified_user_outlined),
          SizedBox(width: 10),
          Expanded(child: Text('导出二次验证')),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '保险库：${widget.vault.summary.name}\n导出格式：${widget.format.label}',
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
                          ? '安全警告：${widget.format.extension.toUpperCase()} 为明文格式，不包含任何加密保护，导出的所有密码与 TOTP 密钥均可直接读取。请妥善保管并在迁移完成后彻底删除！'
                          : '导出加密备份文件前需要重新验证主密码，以防止他人趁设备未锁定时复制您的保险库数据。',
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
                  labelText: '请输入主密码以继续导出',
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
          child: const Text('取消'),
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
          label: Text(_verifying ? '正在验证...' : '验证并导出'),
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
  final activeCount = vault.data.items.where((i) => !i.isDeleted).length;
  var selected = VaultExportFormat.vpx;

  final chosenFormat = await showDialog<VaultExportFormat>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('导出密码 — 选择文件格式'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '当前保险库「${vault.summary.name}」共有 $activeCount 条有效记录：',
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
                                            fmt.isEncrypted ? '已加密' : '明文',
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
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('下一步（验证主密码）'),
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
      const SnackBar(content: Text('保险库已锁定，导出已取消')),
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
      textPayload = await VaultCrypto.encryptVaultContainer(
        data: currentVault.data,
        header: currentVault.header,
        dek: currentVault.dek,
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

  if (_isDesktop) {
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: chosenFormat.isEncrypted
          ? '导出${chosenFormat.label}'
          : '导出${chosenFormat.label}（明文请注意保密）',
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
        SnackBar(content: Text('已导出 ${chosenFormat.label} 到: $targetPath')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导出失败：$e')),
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
          ? 'VaultPass 加密保险库备份 (${currentVault.summary.name})'
          : 'VaultPass ${chosenFormat.label} 导出（明文请注意保密）',
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导出失败：$e')),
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
            } catch (_) {}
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
  final session = ref.read(vaultSessionProvider);
  if (session.activeUnlockedVault == null) return;

  final picked = await FilePicker.platform.pickFiles(
    dialogTitle: '选择密码导入文件（支持 CSV / JSON / TXT）',
    type: _isDesktop ? FileType.custom : FileType.any,
    allowedExtensions: _isDesktop ? ['csv', 'json', 'txt', 'tsv'] : null,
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
      const SnackBar(
        content: Text('这是加密保险库 (.vpx)，请在解锁/欢迎页使用“从 .vpx 加密备份恢复”'),
      ),
    );
    return;
  }
  if (_unsupportedBinaryExtensions.contains(ext)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('不支持导入 .$ext 二进制文件，请选择 CSV、JSON 或 TXT 文件')),
    );
    return;
  }

  try {
    final file = File(filePath);
    final stat = await file.stat();
    if (stat.size > _maxImportBytes) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('导入文件过大（超过 50 MB）')),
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
        const SnackBar(content: Text('未在文件中识别到可导入的密码记录，请检查文件内容')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '成功导入 ${result.items.length} 条记录（识别格式：${result.detectedFormat}）',
        ),
      ),
    );
  } on FormatException catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('导入失败：${e.message}')),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('导入失败：$e')),
    );
  }
}
