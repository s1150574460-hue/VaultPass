import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/crypto/vault_crypto.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/storage/attachment_store.dart';
import '../../core/totp/totp_service.dart';
import '../../state/app_providers.dart';
import '../screens/item_editor_screen.dart';
import '../theme/app_theme.dart';
import 'category_icon.dart';

/// Shared item detail content supporting both standalone screen (Mobile) and embedded pane (Desktop).
class ItemDetailPane extends ConsumerStatefulWidget {
  const ItemDetailPane({
    super.key,
    required this.itemId,
    this.embedded = false,
    this.onClose,
    this.revealPasswords = false,
    this.onRevealPasswordsChanged,
    this.onEdit,
  });

  final String itemId;
  final bool embedded;
  final VoidCallback? onClose;
  final bool revealPasswords;
  final ValueChanged<bool>? onRevealPasswordsChanged;
  final ValueChanged<VaultItem>? onEdit;

  @override
  ConsumerState<ItemDetailPane> createState() => _ItemDetailPaneState();
}

class _ItemDetailPaneState extends ConsumerState<ItemDetailPane> {
  final Set<String> _revealedFields = {};
  Timer? _totpTimer;
  String? _totpCode;
  String? _cachedTotpRaw;
  int _cachedTotpCounter = -1;
  int _totpRemaining = 30;
  int _totpPeriod = 30;
  bool _hasValidTotp = false;

  @override
  void initState() {
    super.initState();
    if (widget.revealPasswords) {
      _applyExternalReveal(_findItem(ref.read(vaultSessionProvider)), true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshTotp();
    });
  }

  @override
  void didUpdateWidget(covariant ItemDetailPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId) {
      _revealedFields.clear();
      if (widget.revealPasswords) {
        _applyExternalReveal(_findItem(ref.read(vaultSessionProvider)), true);
      }
      _totpCode = null;
      _cachedTotpRaw = null;
      _cachedTotpCounter = -1;
      _hasValidTotp = false;
      _syncTotpTimer(false);
      _refreshTotp();
    } else if (oldWidget.revealPasswords != widget.revealPasswords) {
      _applyExternalReveal(
        _findItem(ref.read(vaultSessionProvider)),
        widget.revealPasswords,
      );
    }
  }

  Iterable<String> _passwordFieldIds(VaultItem item) sync* {
    for (final f in item.fields) {
      if (f.type == FieldType.password && f.value.trim().isNotEmpty) {
        yield f.id;
      }
    }
  }

  void _applyExternalReveal(VaultItem? item, bool reveal) {
    if (item == null) return;
    final ids = _passwordFieldIds(item);
    if (reveal) {
      _revealedFields.addAll(ids);
    } else {
      _revealedFields.removeAll(ids);
    }
  }

  @override
  void dispose() {
    _totpTimer?.cancel();
    super.dispose();
  }

  void _syncTotpTimer(bool shouldRun) {
    if (!shouldRun) {
      _totpTimer?.cancel();
      _totpTimer = null;
      return;
    }
    if (_totpTimer == null || !_totpTimer!.isActive) {
      _totpTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _refreshTotp(),
      );
    }
  }

  VaultItem? _findItem(VaultSessionState session) {
    return session.allUnlockedItems
        .where((i) => i.id == widget.itemId)
        .firstOrNull;
  }

  Future<void> _refreshTotp() async {
    final visible = ref.read(appWindowVisibleProvider);
    final session = ref.read(vaultSessionProvider);
    final item = _findItem(session);
    final rawTotp = item?.primaryTotp;
    final cfg = (rawTotp == null || rawTotp.trim().isEmpty)
        ? null
        : TotpConfig.parse(rawTotp);
    if (cfg == null) {
      _hasValidTotp = false;
      _cachedTotpRaw = null;
      _cachedTotpCounter = -1;
      _syncTotpTimer(false);
      if (mounted && _totpCode != null) {
        setState(() => _totpCode = null);
      }
      return;
    }

    _hasValidTotp = true;
    _syncTotpTimer(visible);
    if (!visible) return;

    final nowUtc = DateTime.now().toUtc();
    final counter = (nowUtc.millisecondsSinceEpoch ~/ 1000) ~/ cfg.period;
    final String code;
    if (_totpCode != null &&
        _cachedTotpRaw == rawTotp &&
        _cachedTotpCounter == counter) {
      code = _totpCode!;
    } else {
      code = await TotpService.generateCode(cfg, now: nowUtc);
      _cachedTotpRaw = rawTotp;
      _cachedTotpCounter = counter;
    }
    final rem = TotpService.remainingSeconds(cfg, now: nowUtc);
    if (mounted &&
        (_totpCode != code ||
            _totpRemaining != rem ||
            _totpPeriod != cfg.period)) {
      setState(() {
        _totpCode = code;
        _totpRemaining = rem;
        _totpPeriod = cfg.period;
      });
    }
  }

  Future<void> _copy(String label, String value) async {
    await ref.read(vaultSessionProvider.notifier).copySensitive(value);
    if (!mounted) return;
    final clearSec = ref.read(settingsProvider).clipboardClearSeconds;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          clearSec > 0
              ? '已复制「$label」（$clearSec 秒后自动清除）'
              : '已复制「$label」',
        ),
      ),
    );
  }

  String _formatAttachmentSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  bool _isPreviewableAttachment(VaultAttachment att) {
    if (att.mimeType.startsWith('image/')) {
      return att.sizeBytes <= 10 * 1024 * 1024;
    }
    if (att.mimeType.startsWith('text/') ||
        att.mimeType == 'application/json' ||
        att.mimeType == 'application/x-pem-file') {
      return att.sizeBytes <= 512 * 1024;
    }
    return false;
  }

  Future<void> _previewAttachment(
    VaultItem item,
    VaultAttachment att,
  ) async {
    Uint8List? decrypted;
    try {
      decrypted = await ref
          .read(vaultSessionProvider.notifier)
          .readAttachmentBytes(item, att);
      if (!mounted) return;
      final isImage = att.mimeType.startsWith('image/');
      final previewText = isImage
          ? null
          : utf8.decode(decrypted, allowMalformed: true);

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(att.fileName),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 460),
            child: isImage
                ? InteractiveViewer(
                    child: Image.memory(decrypted!, fit: BoxFit.contain),
                  )
                : SingleChildScrollView(
                    child: SelectableText(
                      previewText ?? '',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                    ),
                  ),
          ),
          actions: [
            if (!isImage && previewText != null)
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _copy(att.fileName, previewText);
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('复制内容'),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('关闭'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('附件解密预览失败: $e')),
        );
      }
    } finally {
      if (decrypted != null) {
        VaultCrypto.zeroize(decrypted);
      }
    }
  }

  Future<void> _exportAttachment(
    VaultItem item,
    VaultAttachment att,
  ) async {
    final notifier = ref.read(vaultSessionProvider.notifier);
    try {
      if (PlatformBridge.isDesktop) {
        final savePath = await FilePicker.platform.saveFile(
          dialogTitle: '导出加密附件「${att.fileName}」',
          fileName: att.fileName,
        );
        if (savePath == null || !mounted) return;
        await notifier.exportAttachmentToFile(item, att, File(savePath));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已解密导出到: $savePath')),
          );
        }
        return;
      }

      final tmpDir = await getTemporaryDirectory();
      final safeName = att.fileName.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
      final tmpFile = File('${tmpDir.path}${Platform.pathSeparator}$safeName');
      await notifier.exportAttachmentToFile(item, att, tmpFile);
      try {
        await Share.shareXFiles([XFile(tmpFile.path)], text: att.fileName);
      } finally {
        unawaited(
          Future<void>.delayed(const Duration(seconds: 60), () async {
            try {
              if (await tmpFile.exists()) await tmpFile.delete();
            } catch (_) {}
          }),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出附件失败: $e')),
        );
      }
    }
  }

  Future<void> _addAttachmentQuick(VaultItem item) async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: '选择要加密附加的文件（最大 50 MB）',
      allowMultiple: false,
    );
    if (picked == null || picked.files.single.path == null || !mounted) return;
    final file = File(picked.files.single.path!);
    if (!await file.exists()) return;
    final len = await file.length();
    if (len > AttachmentStore.maxAttachmentBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('单个加密附件不能超过 50 MB')),
        );
      }
      return;
    }
    try {
      await ref.read(vaultSessionProvider.notifier).addAttachmentToItem(item, file);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已加密附加「${picked.files.single.name}」')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('附加失败: $e')),
        );
      }
    }
  }

  Future<void> _deleteAttachment(
    VaultItem item,
    VaultAttachment att,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除加密附件'),
        content: Text('确定删除附件「${att.fileName}」？删除后本地分块密文将被彻底清除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref
        .read(vaultSessionProvider.notifier)
        .removeAttachmentFromItem(item, att);
  }

  void _showHistory(VaultItem item) {
    final revealedIndices = <int>{};
    final reversed = item.passwordHistory.reversed.toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '历史密码记录 (${reversed.length})',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (reversed.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('暂无历史密码变更记录'),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: reversed.length,
                        itemBuilder: (_, idx) {
                          final h = reversed[idx];
                          final revealed = revealedIndices.contains(idx);
                          final displayText = revealed
                              ? h.value
                              : '•' * h.value.length.clamp(6, 16);
                          return ListTile(
                            title: Text(
                              displayText,
                              style: const TextStyle(fontFamily: 'monospace'),
                            ),
                            subtitle: Text(
                              DateFormat('yyyy-MM-dd HH:mm')
                                  .format(h.changedAt.toLocal()),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    revealed
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                  ),
                                  onPressed: () {
                                    setSheetState(() {
                                      if (revealed) {
                                        revealedIndices.remove(idx);
                                      } else {
                                        revealedIndices.add(idx);
                                      }
                                    });
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.copy_rounded),
                                  onPressed: () => _copy('历史密码', h.value),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _closeAfterRemoval() {
    if (widget.embedded) {
      if (mounted) widget.onClose?.call();
    } else if (context.mounted) {
      Navigator.pop(context);
    }
  }

  List<Widget> _buildActionButtons(
    BuildContext context,
    VaultItem item,
    VaultSessionNotifier notifier,
  ) {
    return [
      IconButton(
        tooltip: item.isFavorite ? '取消收藏' : '收藏',
        icon: Icon(
          item.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
          color: item.isFavorite ? Colors.amber : null,
        ),
        onPressed: () => notifier.toggleFavorite(item),
      ),
      if (!item.isDeleted)
        IconButton(
          tooltip: '编辑',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () async {
            if (widget.onEdit != null) {
              widget.onEdit!(item);
              return;
            }
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ItemEditorScreen(existingItem: item),
              ),
            );
            _refreshTotp();
          },
        ),
      PopupMenuButton<String>(
        onSelected: (action) async {
          if (action == 'trash') {
            await notifier.moveToTrash(item);
            _closeAfterRemoval();
          } else if (action == 'archive') {
            await notifier.archiveItem(item);
            _closeAfterRemoval();
          } else if (action == 'unarchive') {
            final isArchivedView = ref.read(vaultSessionProvider).filter.kind ==
                BrowseFilterKind.archived;
            await notifier.unarchiveItem(item);
            if (isArchivedView) {
              _closeAfterRemoval();
            }
          } else if (action == 'restore') {
            await notifier.restoreFromTrash(item);
          } else if (action == 'delete_perm') {
            await notifier.deletePermanently(item);
            _closeAfterRemoval();
          } else if (action == 'history') {
            _showHistory(item);
          }
        },
        itemBuilder: (_) => [
          if (item.passwordHistory.isNotEmpty)
            const PopupMenuItem(
              value: 'history',
              child: Text('查看历史密码'),
            ),
          if (item.isDeleted) ...[
            const PopupMenuItem(
              value: 'restore',
              child: Text('还原条目'),
            ),
            const PopupMenuItem(
              value: 'delete_perm',
              child: Text('永久删除'),
            ),
          ] else ...[
            PopupMenuItem(
              value: item.isArchived ? 'unarchive' : 'archive',
              child: Text(item.isArchived ? '取消归档' : '归档'),
            ),
            const PopupMenuItem(
              value: 'trash',
              child: Text('移至已丢弃'),
            ),
          ],
        ],
      ),
      if (widget.embedded && widget.onClose != null)
        IconButton(
          tooltip: '返回主页看板',
          icon: const Icon(Icons.close_rounded),
          onPressed: widget.onClose,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(appWindowVisibleProvider, (_, visible) {
      if (visible) {
        _refreshTotp();
      } else {
        _syncTotpTimer(false);
      }
    });

    final item = ref.watch(
      vaultSessionProvider.select((s) => _findItem(s)),
    );
    if (item == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('条目不存在或已被移除'),
            if (widget.embedded && widget.onClose != null) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: widget.onClose,
                child: const Text('返回主页'),
              ),
            ],
          ],
        ),
      );
    }

    final notifier = ref.read(vaultSessionProvider.notifier);
    final breachCount = ref.watch(
      vaultSessionProvider.select((s) => s.breachCountsByItemId[item.id]),
    );
    final pendingAutofill = ref.watch(
      vaultSessionProvider.select((s) => s.pendingAutofill),
    );
    if (!_hasValidTotp &&
        item.primaryTotp != null &&
        TotpConfig.parse(item.primaryTotp!) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshTotp();
      });
    }

    final body = ListView(
      padding: EdgeInsets.all(widget.embedded ? 22 : 16),
      children: [
        if (item.isArchived && !item.isDeleted) ...[
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.archive_outlined, size: 18),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('此条目已归档')),
                  TextButton(
                    onPressed: () async {
                      final isArchivedView =
                          ref.read(vaultSessionProvider).filter.kind ==
                              BrowseFilterKind.archived;
                      await notifier.unarchiveItem(item);
                      if (isArchivedView) {
                        _closeAfterRemoval();
                      }
                    },
                    child: const Text('取消归档'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (breachCount != null) ...[
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '安全警告：此密码在公开数据泄露记录中已出现 $breachCount 次，建议立即更换为高强度随机密码！',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (pendingAutofill != null && !item.isDeleted && !item.isArchived) ...[
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.auto_fix_high_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '一键填充到 ${pendingAutofill.displayTarget}',
                    ),
                  ),
                  FilledButton(
                    onPressed: () => notifier.fulfillAutofill(item),
                    child: const Text('填充'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ItemAvatar(item: item, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.category.label,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_totpCode != null) ...[
          Card(
            child: ListTile(
              leading: SizedBox(
                width: 36,
                height: 36,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: _totpRemaining / _totpPeriod,
                      strokeWidth: 3.5,
                    ),
                    Text(
                      '$_totpRemaining',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              title: Text(
                TotpService.formatCode(_totpCode!),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
              subtitle: const Text('动态两步验证码 (TOTP)'),
              trailing: IconButton(
                icon: const Icon(Icons.copy_rounded),
                onPressed: () => _copy('验证码', _totpCode!),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Card(
          child: Column(
            children: item.fields
                .where((f) => f.value.trim().isNotEmpty)
                .map((field) {
              final revealed = _revealedFields.contains(field.id);
              final displayValue = (field.isSensitive && !revealed)
                  ? '•' * field.value.length.clamp(6, 16)
                  : field.value;

              return Column(
                children: [
                  ListTile(
                    title: Text(
                      field.label,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        displayValue,
                        style: TextStyle(
                          fontSize: 16,
                          fontFamily: (field.type == FieldType.password ||
                                  field.type == FieldType.pin ||
                                  field.type == FieldType.cardNumber ||
                                  field.type == FieldType.passkey)
                              ? 'monospace'
                              : null,
                        ),
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (field.isSensitive)
                          IconButton(
                            icon: Icon(
                              revealed
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () {
                              setState(() {
                                if (revealed) {
                                  _revealedFields.remove(field.id);
                                } else {
                                  _revealedFields.add(field.id);
                                }
                              });
                              if (field.type == FieldType.password) {
                                final pwdIds =
                                    _passwordFieldIds(item).toList();
                                final allRevealed = pwdIds.isNotEmpty &&
                                    pwdIds.every(_revealedFields.contains);
                                widget.onRevealPasswordsChanged
                                    ?.call(allRevealed);
                              }
                            },
                          ),
                        IconButton(
                          icon: const Icon(Icons.copy_rounded),
                          onPressed: () => _copy(field.label, field.value),
                        ),
                      ],
                    ),
                  ),
                  if (field.type == FieldType.password)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: PasswordStrengthMeter(password: field.value),
                    ),
                ],
              );
            }).toList(),
          ),
        ),
        if (item.attachments.isNotEmpty || !item.isDeleted) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '加密附件 (${item.attachments.length})',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (!item.isDeleted)
                        TextButton.icon(
                          onPressed: () => _addAttachmentQuick(item),
                          icon: const Icon(Icons.attach_file_rounded, size: 18),
                          label: const Text('添加附件'),
                        ),
                    ],
                  ),
                  if (item.attachments.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '尚未附加文件，可点击右侧添加护照/私钥/恢复码等 64KB 分块加密附件',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  else
                    ...item.attachments.map((att) {
                      final canPreview = _isPreviewableAttachment(att);
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          att.mimeType.startsWith('image/')
                              ? Icons.image_outlined
                              : (att.mimeType == 'application/pdf'
                                  ? Icons.picture_as_pdf_outlined
                                  : Icons.insert_drive_file_outlined),
                        ),
                        title: Text(
                          att.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${_formatAttachmentSize(att.sizeBytes)} · ${att.chunkCount} 块 AES-GCM · '
                          '${DateFormat('yyyy-MM-dd').format(att.createdAt.toLocal())}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (canPreview)
                              IconButton(
                                tooltip: '内存解密预览',
                                icon: const Icon(Icons.visibility_outlined),
                                onPressed: () => _previewAttachment(item, att),
                              ),
                            IconButton(
                              tooltip: '解密导出',
                              icon: const Icon(Icons.download_outlined),
                              onPressed: () => _exportAttachment(item, att),
                            ),
                            if (!item.isDeleted)
                              IconButton(
                                tooltip: '删除附件',
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: () => _deleteAttachment(item, att),
                              ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
        if (item.tags.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: item.tags.map((t) => Chip(label: Text('#$t'))).toList(),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          '最后更新：${DateFormat('yyyy-MM-dd HH:mm').format(item.updatedAt.toLocal())}',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );

    if (!widget.embedded) {
      return Scaffold(
        appBar: AppBar(
          title: Text(item.title),
          actions: _buildActionButtons(context, item, notifier),
        ),
        body: body,
      );
    }

    return Container(
      color: AppTheme.canvasBg(context),
      child: Column(
        children: [
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: AppTheme.listBg(context),
              border: Border(
                bottom: BorderSide(color: AppTheme.borderColor(context)),
              ),
            ),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.selectedTileBg(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.category.label,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
                const Spacer(),
                ..._buildActionButtons(context, item, notifier),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
