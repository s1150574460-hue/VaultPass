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
import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/storage/attachment_store.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../screens/item_editor_screen.dart';
import '../theme/app_theme.dart';
import 'category_icon.dart';
import 'totp_code_preview.dart';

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
  static final DateFormat _dateTimeFmt = DateFormat('yyyy-MM-dd HH:mm');
  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd');

  final Map<String, bool> _fieldRevealOverrides = {};

  @override
  void initState() {
    super.initState();
    final hideSensitive = ref.read(settingsProvider).hideSensitive;
    if (widget.revealPasswords != !hideSensitive) {
      _applyExternalReveal(
        _findItem(ref.read(vaultSessionProvider)),
        widget.revealPasswords,
      );
    }
  }

  @override
  void didUpdateWidget(covariant ItemDetailPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId) {
      _fieldRevealOverrides.clear();
      final hideSensitive = ref.read(settingsProvider).hideSensitive;
      if (widget.revealPasswords != !hideSensitive) {
        _applyExternalReveal(
          _findItem(ref.read(vaultSessionProvider)),
          widget.revealPasswords,
        );
      }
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

  bool _isFieldRevealed(ItemField field, bool hideSensitive) =>
      !field.isSensitive ||
      (_fieldRevealOverrides[field.id] ?? !hideSensitive);

  void _applyExternalReveal(VaultItem? item, bool reveal) {
    if (item == null) return;
    for (final id in _passwordFieldIds(item)) {
      _fieldRevealOverrides[id] = reveal;
    }
  }

  VaultItem? _findItem(VaultSessionState session) {
    return session.findUnlockedItemById(widget.itemId);
  }

  Future<void> _copy(String label, String value) async {
    await ref.read(vaultSessionProvider.notifier).copySensitive(value);
    if (!mounted) return;
    final l10n = context.l10n;
    final clearSec = ref.read(settingsProvider).clipboardClearSeconds;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          clearSec > 0
              ? l10n.copiedWithAutoClear(label, clearSec)
              : l10n.copiedWithoutAutoClear(label),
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
        builder: (ctx) {
          final l10n = ctx.l10n;
          return AlertDialog(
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
                  label: Text(l10n.detailPreviewCopyContent),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.actionClose),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.detailPreviewFailed('$e'))),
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
    final l10n = context.l10n;
    try {
      if (PlatformBridge.isDesktop) {
        final savePath = await FilePicker.platform.saveFile(
          dialogTitle: l10n.detailExportAttTitle(att.fileName),
          fileName: att.fileName,
        );
        if (savePath == null || !mounted) return;
        await notifier.exportAttachmentToFile(item, att, File(savePath));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.detailExportAttDone(savePath))),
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
            } on FileSystemException catch (e) {
              AppDiagnostics.record(
                'ui.temp_cleanup',
                'Failed to delete temporary decrypted attachment file',
                error: e,
                level: AppDiagnosticLevel.error,
              );
            }
          }),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.detailExportAttFailed('$e'))),
        );
      }
    }
  }

  Future<void> _addAttachmentQuick(VaultItem item) async {
    final l10n = context.l10n;
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: l10n.detailAddAttPickerTitle,
      allowMultiple: false,
    );
    if (picked == null || picked.files.single.path == null || !mounted) return;
    final file = File(picked.files.single.path!);
    if (!await file.exists()) return;
    final len = await file.length();
    if (len > AttachmentStore.maxAttachmentBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.detailAttTooLarge)),
        );
      }
      return;
    }
    try {
      await ref.read(vaultSessionProvider.notifier).addAttachmentToItem(item, file);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.detailAttAddedToast(picked.files.single.name),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.detailAttAddFailed('$e'))),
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
      builder: (ctx) {
        final l10n = ctx.l10n;
        return AlertDialog(
          title: Text(l10n.detailDeleteAttTitle),
          content: Text(l10n.detailDeleteAttConfirm(att.fileName)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.actionDelete),
            ),
          ],
        );
      },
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
        builder: (ctx, setSheetState) {
          final l10n = ctx.l10n;
          return SafeArea(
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
                      l10n.detailHistoryTitle(reversed.length),
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (reversed.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(l10n.detailHistoryEmpty),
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
                                _dateTimeFmt.format(h.changedAt.toLocal()),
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
                                    onPressed: () => _copy(
                                      l10n.detailHistoryCopyLabel,
                                      h.value,
                                    ),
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
          );
        },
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
    final l10n = context.l10n;
    return [
      IconButton(
        tooltip: item.isFavorite
            ? l10n.detailUnfavoriteTooltip
            : l10n.detailFavoriteTooltip,
        icon: Icon(
          item.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
          color: item.isFavorite ? Colors.amber : null,
        ),
        onPressed: () => notifier.toggleFavorite(item),
      ),
      if (!item.isDeleted)
        IconButton(
          tooltip: l10n.actionEdit,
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
            PopupMenuItem(
              value: 'history',
              child: Text(l10n.detailMenuHistory),
            ),
          if (item.isDeleted) ...[
            PopupMenuItem(
              value: 'restore',
              child: Text(l10n.detailMenuRestore),
            ),
            PopupMenuItem(
              value: 'delete_perm',
              child: Text(l10n.detailMenuDeletePerm),
            ),
          ] else ...[
            PopupMenuItem(
              value: item.isArchived ? 'unarchive' : 'archive',
              child: Text(
                item.isArchived ? l10n.menuItemUnarchive : l10n.menuItemArchive,
              ),
            ),
            PopupMenuItem(
              value: 'trash',
              child: Text(l10n.detailMenuMoveTrash),
            ),
          ],
        ],
      ),
      if (widget.embedded && widget.onClose != null)
        IconButton(
          tooltip: l10n.detailBackHomeTooltip,
          icon: const Icon(Icons.close_rounded),
          onPressed: widget.onClose,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen<bool>(settingsProvider.select((s) => s.hideSensitive),
        (prev, next) {
      if (prev != next && _fieldRevealOverrides.isNotEmpty) {
        setState(() => _fieldRevealOverrides.clear());
      }
    });
    final hideSensitive = ref.watch(
      settingsProvider.select((s) => s.hideSensitive),
    );

    final item = ref.watch(
      vaultSessionProvider.select((s) => _findItem(s)),
    );
    if (item == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.detailNotFound),
            if (widget.embedded && widget.onClose != null) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: widget.onClose,
                child: Text(l10n.detailBackHomeBtn),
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
    final primaryTotpField = item.firstFieldOfType(FieldType.totp) ??
        item.fields.where((f) {
          final t = f.value.trim();
          return t.toLowerCase().startsWith('otpauth://totp/');
        }).firstOrNull;
    final secondaryValidTotpFields = <ItemField>[];
    final invalidTotpFields = <ItemField>[];
    final visibleStandardFields = <ItemField>[];
    for (final f in item.fields) {
      if (f.value.trim().isEmpty) continue;
      final isTotpRole =
          identical(f, primaryTotpField) || f.type == FieldType.totp;
      if (isTotpRole) {
        if (TotpConfig.parse(f.value) != null) {
          if (!identical(f, primaryTotpField)) {
            secondaryValidTotpFields.add(f);
          }
        } else {
          invalidTotpFields.add(f);
        }
      } else {
        visibleStandardFields.add(f);
      }
    }

    final body = ListView(
      primary: false,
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
                  Expanded(child: Text(l10n.detailArchivedBanner)),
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
                    child: Text(l10n.menuItemUnarchive),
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
                      l10n.detailBreachWarning(breachCount),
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
                      l10n.detailAutofillTo(pendingAutofill.displayTarget),
                    ),
                  ),
                  FilledButton(
                    onPressed: () => notifier.fulfillAutofill(item),
                    child: Text(l10n.actionFill),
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
                        item.category.localizedLabel(l10n),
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
        _PrimaryTotpCard(
          itemId: item.id,
          rawTotp: item.primaryTotp,
          onCopy: (code) => _copy(l10n.detailTotpCopyLabel, code),
        ),
        for (final secField in secondaryValidTotpFields) ...[
          TotpCodePreview(
            rawValue: secField.value,
            titleOverride: localizedFieldLabel(secField, l10n),
            compact: false,
            onCopyCode: (code) =>
                _copy(localizedFieldLabel(secField, l10n), code),
          ),
          const SizedBox(height: 12),
        ],
        for (final badField in invalidTotpFields) ...[
          TotpCodePreview(
            rawValue: badField.value,
            compact: false,
          ),
          const SizedBox(height: 12),
        ],
        if (visibleStandardFields.isNotEmpty)
          Card(
            child: Column(
              children: visibleStandardFields.map((field) {
                final fieldLabel = localizedFieldLabel(field, l10n);
                final revealed = _isFieldRevealed(field, hideSensitive);
                final displayValue = (field.isSensitive && !revealed)
                    ? '•' * field.value.length.clamp(6, 16)
                    : field.value;

                return Column(
                  children: [
                    ListTile(
                      title: Text(
                        fieldLabel,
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
                                  _fieldRevealOverrides[field.id] = !revealed;
                                });
                                if (field.type == FieldType.password) {
                                  final pwdIds =
                                      _passwordFieldIds(item).toList();
                                  final allRevealed = pwdIds.isNotEmpty &&
                                      pwdIds.every(
                                        (id) =>
                                            _fieldRevealOverrides[id] ??
                                            !hideSensitive,
                                      );
                                  widget.onRevealPasswordsChanged
                                      ?.call(allRevealed);
                                }
                              },
                            ),
                          IconButton(
                            icon: const Icon(Icons.copy_rounded),
                            onPressed: () => _copy(fieldLabel, field.value),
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
                      Flexible(
                        child: Text(
                          l10n.detailAttHeader(item.attachments.length),
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (!item.isDeleted)
                        TextButton.icon(
                          onPressed: () => _addAttachmentQuick(item),
                          icon: const Icon(Icons.attach_file_rounded, size: 18),
                          label: Text(l10n.detailAttAddBtn),
                        ),
                    ],
                  ),
                  if (item.attachments.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        l10n.detailAttEmptyHint,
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
                          '${l10n.detailAttChunkMeta(_formatAttachmentSize(att.sizeBytes), att.chunkCount)}'
                          '${_dateFmt.format(att.createdAt.toLocal())}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (canPreview)
                              IconButton(
                                tooltip: l10n.detailAttPreviewTooltip,
                                icon: const Icon(Icons.visibility_outlined),
                                onPressed: () => _previewAttachment(item, att),
                              ),
                            IconButton(
                              tooltip: l10n.detailAttExportTooltip,
                              icon: const Icon(Icons.download_outlined),
                              onPressed: () => _exportAttachment(item, att),
                            ),
                            if (!item.isDeleted)
                              IconButton(
                                tooltip: l10n.detailAttDeleteTooltip,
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
          l10n.detailLastUpdated(
            _dateTimeFmt.format(item.updatedAt.toLocal()),
          ),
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
                    item.category.localizedLabel(l10n),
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

class _PrimaryTotpCard extends ConsumerStatefulWidget {
  const _PrimaryTotpCard({
    required this.itemId,
    required this.rawTotp,
    required this.onCopy,
  });

  final String itemId;
  final String? rawTotp;
  final ValueChanged<String> onCopy;

  @override
  ConsumerState<_PrimaryTotpCard> createState() => _PrimaryTotpCardState();
}

class _PrimaryTotpCardState extends ConsumerState<_PrimaryTotpCard> {
  Timer? _totpTimer;
  String? _totpCode;
  String? _cachedTotpRaw;
  TotpConfig? _cachedTotpConfig;
  int _cachedTotpCounter = -1;
  int _totpRemaining = 30;
  int _totpPeriod = 30;
  int _generation = 0;
  bool _tickerEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshTotp();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.of(context);
    if (enabled != _tickerEnabled) {
      _tickerEnabled = enabled;
      if (!enabled) {
        _syncTotpTimer(false);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _refreshTotp();
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant _PrimaryTotpCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId ||
        oldWidget.rawTotp != widget.rawTotp) {
      _generation++;
      if (oldWidget.itemId != widget.itemId) {
        _totpCode = null;
      }
      _cachedTotpRaw = null;
      _cachedTotpConfig = null;
      _cachedTotpCounter = -1;
      _syncTotpTimer(false);
      _refreshTotp();
    }
  }

  @override
  void dispose() {
    _generation++;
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

  Future<void> _refreshTotp() async {
    final visible = ref.read(appWindowVisibleProvider) &&
        (!mounted || TickerMode.of(context));
    final rawTotp = widget.rawTotp;
    final TotpConfig? cfg = (rawTotp == null || rawTotp.trim().isEmpty)
        ? null
        : ((_cachedTotpRaw == rawTotp && _cachedTotpConfig != null)
            ? _cachedTotpConfig
            : TotpConfig.parse(rawTotp));
    if (cfg == null) {
      _cachedTotpRaw = null;
      _cachedTotpConfig = null;
      _cachedTotpCounter = -1;
      _syncTotpTimer(false);
      if (mounted && _totpCode != null) {
        setState(() => _totpCode = null);
      }
      return;
    }

    _syncTotpTimer(visible);
    if (!visible) return;

    final gen = ++_generation;
    final nowUtc = DateTime.now().toUtc();
    final counter = (nowUtc.millisecondsSinceEpoch ~/ 1000) ~/ cfg.period;
    final String code;
    if (_totpCode != null &&
        _cachedTotpRaw == rawTotp &&
        _cachedTotpCounter == counter) {
      code = _totpCode!;
    } else {
      try {
        code = await TotpService.generateCode(cfg, now: nowUtc);
      } catch (e) {
        AppDiagnostics.record(
          'totp.detail',
          'Failed to generate TOTP code for ${widget.itemId}',
          error: e,
        );
        if (mounted && gen == _generation && _totpCode != null) {
          setState(() => _totpCode = null);
        }
        return;
      }
      if (!mounted || gen != _generation) return;
      _cachedTotpRaw = rawTotp;
      _cachedTotpConfig = cfg;
      _cachedTotpCounter = counter;
    }
    final rem = TotpService.remainingSeconds(cfg, now: nowUtc);
    if (mounted &&
        gen == _generation &&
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen<bool>(appWindowVisibleProvider, (_, visible) {
      if (visible && TickerMode.of(context)) {
        _refreshTotp();
      } else {
        _syncTotpTimer(false);
      }
    });

    final code = _totpCode;
    if (code == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: ListTile(
          leading: SizedBox(
            width: 36,
            height: 36,
            child: Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  child: CircularProgressIndicator(
                    value: _totpRemaining / _totpPeriod,
                    strokeWidth: 3.5,
                  ),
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
            TotpService.formatCode(code),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          subtitle: Text(l10n.detailTotpSubtitle),
          trailing: IconButton(
            icon: const Icon(Icons.copy_rounded),
            onPressed: () => widget.onCopy(code),
          ),
        ),
      ),
    );
  }
}
