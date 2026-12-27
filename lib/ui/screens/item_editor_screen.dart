import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/models/item_preset_templates.dart';
import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../core/storage/attachment_store.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/category_icon.dart';
import '../widgets/totp_code_preview.dart';
import '../widgets/totp_import_sheet.dart';
import '../widgets/vp_components.dart';
import 'login_template_picker_screen.dart';
import 'password_generator_screen.dart';

class ItemEditorScreen extends ConsumerStatefulWidget {
  const ItemEditorScreen({
    super.key,
    this.existingItem,
    this.initialCategory = ItemCategory.login,
    this.loginTemplate,
    this.presetTemplate,
    this.initialTitle,
    this.initialUsername,
    this.initialPassword,
    this.initialUrl,
    this.initialTotp,
    this.initialNote,
    this.embedded = false,
    this.onSaved,
    this.onCancel,
    this.onDirtyChanged,
  });

  static List<String> parseTags(String raw) {
    return raw
        .split(RegExp(r'[,，;；]'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
  }

  final VaultItem? existingItem;
  final ItemCategory initialCategory;
  final LoginTemplate? loginTemplate;
  final ItemPresetTemplate? presetTemplate;
  final String? initialTitle;
  final String? initialUsername;
  final String? initialPassword;
  final String? initialUrl;
  final String? initialTotp;
  final String? initialNote;
  final bool embedded;
  final ValueChanged<VaultItem>? onSaved;
  final VoidCallback? onCancel;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<ItemEditorScreen> createState() => _ItemEditorScreenState();
}

class _EditableField {
  _EditableField({
    required this.id,
    required this.label,
    required String value,
    required this.type,
    required this.isSensitive,
    required this.isCustom,
    this.obscureText = false,
  }) : controller = TextEditingController(text: value);

  final String id;
  final String label;
  final TextEditingController controller;
  final FieldType type;
  final bool isSensitive;
  final bool isCustom;
  bool obscureText;

  void dispose() => controller.dispose();
}

class _ItemEditorScreenState extends ConsumerState<ItemEditorScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _tagsCtrl;
  late ItemCategory _category;
  late String _vaultId;
  late String _draftItemId;
  String? _iconName;
  late List<_EditableField> _fields;
  late List<VaultAttachment> _attachments;
  final List<({String name, int sizeBytes, File file})> _pendingAttachments =
      [];
  final List<VaultAttachment> _removedAttachments = [];
  bool _saving = false;
  bool _saved = false;
  bool _lastNotifiedDirty = false;
  late String _initialSnapshot;

  String _computeFormSnapshot() {
    final buf = StringBuffer()
      ..write(_titleCtrl.text)
      ..write('\x00')
      ..write(_tagsCtrl.text)
      ..write('\x00')
      ..write(_vaultId)
      ..write('\x00')
      ..write(_iconName ?? '')
      ..write('\x00');
    for (final f in _fields) {
      buf
        ..write(f.id)
        ..write('\x01')
        ..write(f.label)
        ..write('\x01')
        ..write(f.controller.text)
        ..write('\x01')
        ..write(f.type.name)
        ..write('\x01')
        ..write(f.isSensitive ? '1' : '0')
        ..write('\x01')
        ..write(f.isCustom ? '1' : '0')
        ..write('\x02');
    }
    return buf.toString();
  }

  bool get _isDirty {
    if (_saved) return false;
    if (_pendingAttachments.isNotEmpty || _removedAttachments.isNotEmpty) {
      return true;
    }
    return _computeFormSnapshot() != _initialSnapshot;
  }

  void _syncDirtyState() {
    final dirty = _isDirty;
    if (dirty == _lastNotifiedDirty) return;
    _lastNotifiedDirty = dirty;
    widget.onDirtyChanged?.call(dirty);
    if (mounted && !widget.embedded) {
      setState(() {});
    }
  }

  Future<bool> _confirmDiscardIfDirty() async {
    if (!_isDirty || _saving || _saved) return true;
    final l10n = context.l10n;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.editorDiscardTitle),
        content: Text(l10n.editorDiscardMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.editorDiscardBtn),
          ),
        ],
      ),
    );
    return discard == true;
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existingItem;
    final template = widget.loginTemplate;
    final preset = widget.presetTemplate;
    final notifier = ref.read(vaultSessionProvider.notifier);
    _category = existing?.category ?? widget.initialCategory;
    _iconName = existing?.iconName ?? template?.id ?? preset?.id;
    _titleCtrl = TextEditingController(
      text: existing?.title ??
          template?.name ??
          widget.initialTitle ??
          preset?.name ??
          '',
    );
    _tagsCtrl = TextEditingController(
      text: existing?.tags.join(', ') ?? '',
    );

    final session = ref.read(vaultSessionProvider);
    _vaultId = existing?.vaultId ??
        session.activeUnlockedVault?.summary.id ??
        (session.unlockedVaults.isNotEmpty
            ? session.unlockedVaults.keys.first
            : '');
    _draftItemId = existing?.id ?? notifier.createNewItemId();
    _attachments = List<VaultAttachment>.from(existing?.attachments ?? const []);

    final baseFields = List<ItemField>.from(
      existing?.fields ??
          preset?.fields ??
          ItemTemplates.defaultFieldsFor(_category),
    );
    if (existing != null &&
        _category == ItemCategory.login &&
        !baseFields.any((f) => f.type == FieldType.phone)) {
      final emailIdx = baseFields.indexWhere((f) => f.type == FieldType.email);
      final userIdx = baseFields.indexWhere((f) => f.id == 'username');
      final insertIdx = emailIdx >= 0
          ? emailIdx + 1
          : (userIdx >= 0 ? userIdx + 1 : baseFields.length);
      baseFields.insert(
        insertIdx,
        const ItemField(
          id: 'phone',
          label: '手机号',
          value: '',
          type: FieldType.phone,
        ),
      );
    }

    final initUser = widget.initialUsername?.trim();
    final initIsEmail = initUser != null && initUser.contains('@');
    final initIsPhone = initUser != null &&
        !initIsEmail &&
        RegExp(r'^\+?[\d\-\s]{7,18}$').hasMatch(initUser);

    _fields = baseFields
        .map(
          (f) {
            var val = f.value;
            if (existing == null) {
              if (template != null && f.type == FieldType.url && val.isEmpty) {
                val = template.url;
              }
              if (widget.initialUrl != null &&
                  widget.initialUrl!.isNotEmpty &&
                  f.type == FieldType.url &&
                  val.isEmpty) {
                val = widget.initialUrl!;
              }
              if (initUser != null && initUser.isNotEmpty && val.isEmpty) {
                if (initIsEmail && f.type == FieldType.email) {
                  val = initUser;
                } else if (initIsPhone && f.type == FieldType.phone) {
                  val = initUser;
                } else if (!initIsEmail && !initIsPhone && f.id == 'username') {
                  val = initUser;
                }
              }
              if (widget.initialPassword != null &&
                  widget.initialPassword!.isNotEmpty &&
                  f.type == FieldType.password &&
                  val.isEmpty) {
                val = widget.initialPassword!;
              }
              if (widget.initialTotp != null &&
                  widget.initialTotp!.isNotEmpty &&
                  f.type == FieldType.totp &&
                  val.isEmpty) {
                val = widget.initialTotp!;
              }
              if (widget.initialNote != null &&
                  widget.initialNote!.isNotEmpty &&
                  f.type == FieldType.note &&
                  val.isEmpty) {
                val = widget.initialNote!;
              }
            }
            final shouldObscureByDefault = existing != null &&
                f.type != FieldType.note &&
                (f.type == FieldType.password ||
                    f.type == FieldType.pin ||
                    f.isSensitive);
            return _EditableField(
              id: f.id,
              label: f.label,
              value: val,
              type: f.type,
              isSensitive: f.isSensitive,
              isCustom: f.isCustom,
              obscureText: shouldObscureByDefault,
            );
          },
        )
        .toList();
    _initialSnapshot = _computeFormSnapshot();
    _titleCtrl.addListener(_syncDirtyState);
    _tagsCtrl.addListener(_syncDirtyState);
    for (final f in _fields) {
      f.controller.addListener(_syncDirtyState);
    }
  }

  final List<_EditableField> _fieldsPendingDispose = [];

  void _disposeFieldControllerIfSensitive(_EditableField f) {
    f.controller.removeListener(_syncDirtyState);
    if (f.isSensitive ||
        f.type == FieldType.password ||
        f.type == FieldType.pin ||
        f.type == FieldType.totp ||
        f.type == FieldType.passkey ||
        f.type == FieldType.cardNumber) {
      f.controller.clear();
    }
    f.dispose();
  }

  void _deferDisposeField(_EditableField field) {
    field.controller.removeListener(_syncDirtyState);
    if (field.isSensitive ||
        field.type == FieldType.password ||
        field.type == FieldType.pin ||
        field.type == FieldType.totp ||
        field.type == FieldType.passkey ||
        field.type == FieldType.cardNumber) {
      field.controller.clear();
    }
    _fieldsPendingDispose.add(field);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_fieldsPendingDispose.remove(field)) {
        field.dispose();
      }
    });
  }

  @override
  void dispose() {
    _titleCtrl.removeListener(_syncDirtyState);
    _tagsCtrl.removeListener(_syncDirtyState);
    _titleCtrl.dispose();
    _tagsCtrl.dispose();
    for (final f in _fields) {
      _disposeFieldControllerIfSensitive(f);
    }
    for (final f in _fieldsPendingDispose) {
      f.dispose();
    }
    _fieldsPendingDispose.clear();
    super.dispose();
  }

  Future<void> _addCustomField() async {
    final result = await showDialog<
        ({String label, FieldType type, bool isSensitive})>(
      context: context,
      builder: (_) => const _AddCustomFieldDialog(),
    );
    if (!mounted || result == null) return;
    final customLabel = result.label.trim();
    if (customLabel.isEmpty) return;
    final customField = _EditableField(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      label: customLabel,
      value: '',
      type: result.type,
      isSensitive: result.isSensitive,
      isCustom: true,
    );
    customField.controller.addListener(_syncDirtyState);
    setState(() {
      _fields.add(customField);
    });
    _syncDirtyState();
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _pickAttachment() async {
    final l10n = context.l10n;
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: l10n.detailAddAttPickerTitle,
      allowMultiple: false,
    );
    if (picked == null || picked.files.single.path == null || !mounted) return;
    final pf = picked.files.single;
    final file = File(pf.path!);
    if (!await file.exists()) return;
    final size = await file.length();
    if (size > AttachmentStore.maxAttachmentBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.detailAttTooLarge)),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _pendingAttachments.add((name: pf.name, sizeBytes: size, file: file));
    });
    _syncDirtyState();
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.editorTitleRequired)),
      );
      return;
    }

    final notifier = ref.read(vaultSessionProvider.notifier);
    final unlockedVaults = ref.read(vaultSessionProvider).unlockedVaults;
    final existing = widget.existingItem;
    final String? targetVaultId;
    if (existing != null) {
      targetVaultId = unlockedVaults.containsKey(_vaultId) ? _vaultId : null;
    } else if (unlockedVaults.containsKey(_vaultId)) {
      targetVaultId = _vaultId;
    } else if (unlockedVaults.isNotEmpty) {
      targetVaultId = unlockedVaults.values.first.summary.id;
    } else {
      targetVaultId = null;
    }
    if (targetVaultId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.editorSaveFailed(context.l10n.editorVaultLockedError),
          ),
        ),
      );
      return;
    }

    setState(() {
      _vaultId = targetVaultId!;
      _saving = true;
    });
    final now = DateTime.now().toUtc();

    final encryptedNewAttachments = <VaultAttachment>[];
    try {
      for (final pending in _pendingAttachments) {
        final meta = await notifier.encryptAttachmentFile(
          vaultId: targetVaultId,
          itemId: _draftItemId,
          sourceFile: pending.file,
          overrideFileName: pending.name,
        );
        encryptedNewAttachments.add(meta);
      }

      final tags = ItemEditorScreen.parseTags(_tagsCtrl.text);

      final item = VaultItem(
        id: _draftItemId,
        vaultId: targetVaultId,
        category: _category,
        title: title,
        fields: _fields
            .map(
              (f) => ItemField(
                id: f.id,
                label: f.label,
                value: f.controller.text,
                type: f.type,
                isSensitive: f.isSensitive,
                isCustom: f.isCustom,
              ),
            )
            .toList(),
        tags: tags,
        isFavorite: existing?.isFavorite ?? false,
        isArchived: existing?.isArchived ?? false,
        deletedAt: existing?.deletedAt,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        passwordHistory: existing?.passwordHistory ?? const [],
        attachments: [..._attachments, ...encryptedNewAttachments],
        iconName: _iconName,
      );

      final saved = await notifier.saveItem(item);
      if (!saved) {
        if (!mounted) return;
        throw VaultDecryptionException(context.l10n.editorVaultLockedError);
      }
      for (final removed in _removedAttachments) {
        try {
          await notifier.deleteLocalAttachment(targetVaultId, removed.id);
        } on Exception catch (e) {
          AppDiagnostics.record(
            'ui.editor_cleanup',
            'Failed to delete removed attachment after item save',
            error: e,
          );
        }
      }
      if (!mounted) return;
      _saved = true;
      _lastNotifiedDirty = false;
      widget.onDirtyChanged?.call(false);
      if (widget.embedded) {
        widget.onSaved?.call(item);
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      for (final orphan in encryptedNewAttachments) {
        try {
          await notifier.deleteLocalAttachment(targetVaultId, orphan.id);
        } on Exception catch (cleanupErr) {
          AppDiagnostics.record(
            'ui.editor_cleanup',
            'Failed to clean up orphan attachment after save rollback',
            error: cleanupErr,
          );
        }
      }
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.editorSaveFailed('$e'))),
        );
      }
    }
  }

  Future<void> _pickTemplate() async {
    final selected = await Navigator.push<LoginTemplate>(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginTemplatePickerScreen(pickOnly: true),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _iconName = selected.id;
      if (_titleCtrl.text.trim().isEmpty ||
          LoginTemplates.byId(widget.existingItem?.iconName)?.name ==
              _titleCtrl.text.trim() ||
          LoginTemplates.all.any((t) => t.name == _titleCtrl.text.trim())) {
        _titleCtrl.text = selected.name;
      }
      for (final f in _fields) {
        if (f.type == FieldType.url) {
          final currentUrl = f.controller.text.trim();
          final prevTplUrl =
              LoginTemplates.byId(widget.existingItem?.iconName)?.url ?? '';
          if (currentUrl.isEmpty ||
              currentUrl == prevTplUrl ||
              LoginTemplates.all.any((t) => t.url == currentUrl)) {
            f.controller.text = selected.url;
          }
          break;
        }
      }
    });
    _syncDirtyState();
  }

  Future<void> _scanOrPickTotp(_EditableField totpField) async {
    final raw = await pickOrScanQrPayload(context);
    if (raw == null || !mounted) return;
    final parsed = TotpService.parseImportPayload(raw);
    if (parsed == null || parsed.configs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.editorTotpInvalid)),
      );
      return;
    }

    TotpConfig? chosen;
    if (parsed.configs.length == 1) {
      chosen = parsed.configs.first;
    } else {
      chosen = await showDialog<TotpConfig>(
        context: context,
        builder: (ctx) {
          final l10n = ctx.l10n;
          return AlertDialog(
            title: Text(l10n.editorTotpSelectTitle),
            content: SizedBox(
              width: 380,
              height: 320,
              child: ListView.builder(
                itemCount: parsed.configs.length,
                itemBuilder: (_, i) {
                  final c = parsed.configs[i];
                  return ListTile(
                    title: Text(
                      c.issuer.isNotEmpty
                          ? c.issuer
                          : l10n.editorTotpAccountFallback(i + 1),
                    ),
                    subtitle: c.account.isNotEmpty ? Text(c.account) : null,
                    onTap: () => Navigator.pop(ctx, c),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.actionCancel),
              ),
            ],
          );
        },
      );
    }

    if (chosen == null || !mounted) return;
    final selectedCfg = chosen;
    setState(() {
      totpField.controller.text = selectedCfg.toOtpAuthUri();
      if (_titleCtrl.text.trim().isEmpty && selectedCfg.issuer.isNotEmpty) {
        _titleCtrl.text = selectedCfg.issuer;
      }
      if (_category == ItemCategory.login &&
          _iconName == null &&
          selectedCfg.issuer.isNotEmpty) {
        final tpl = matchLoginTemplateForIssuer(selectedCfg.issuer);
        if (tpl != null) {
          _iconName = tpl.id;
          for (final f in _fields) {
            if (f.type == FieldType.url && f.controller.text.trim().isEmpty) {
              f.controller.text = tpl.url;
              break;
            }
          }
        }
      }
      if (selectedCfg.account.isNotEmpty) {
        final targetType =
            selectedCfg.account.contains('@') ? FieldType.email : FieldType.text;
        for (final f in _fields) {
          if (f.type == targetType && f.controller.text.trim().isEmpty) {
            f.controller.text = selectedCfg.account;
            break;
          }
        }
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.editorTotpFilledToast)),
    );
  }

  Widget _buildLiveAvatar(LoginTemplate? activeTemplate, double size) {
    if (activeTemplate != null) {
      return LoginTemplateAvatar(template: activeTemplate, size: size);
    }
    final activePreset = ItemPresetTemplates.byId(_iconName);
    if (activePreset != null) {
      return PresetTemplateAvatar(template: activePreset, size: size);
    }
    if (_category == ItemCategory.login) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF0097A7),
          borderRadius: BorderRadius.circular(size * 0.24),
        ),
        child: Icon(
          Icons.language_rounded,
          color: Colors.white,
          size: size * 0.56,
        ),
      );
    }
    return CategoryAvatar(category: _category, size: size);
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return VpSectionHeader(
      title,
      padding: const EdgeInsets.only(left: 4, bottom: 8),
    );
  }

  Widget _buildCardContainer(BuildContext context, {required Widget child}) {
    return VpSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final activeTemplate = LoginTemplates.byId(_iconName);
    final isNew = widget.existingItem == null;
    final headerTitle = isNew
        ? l10n.editorNewTitle(_category.localizedLabel(l10n))
        : l10n.editorEditTitle;
    final isDark = AppTheme.isDark(context);
    final borderColor = AppTheme.borderColor(context);

    final bodyContent = Container(
      color: AppTheme.canvasBg(context),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Card 1: Identity & Title
                  _buildCardContainer(
                    context,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _buildLiveAvatar(activeTemplate, 52),
                            const SizedBox(width: 14),
                            Expanded(
                              child: TextField(
                                controller: _titleCtrl,
                                decoration: InputDecoration(
                                  labelText: l10n.editorTitleLabel,
                                  hintText: l10n.editorTitleHint,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_category == ItemCategory.login) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.web_rounded,
                                  size: 16,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    activeTemplate?.name ??
                                        l10n.editorDefaultLoginBadge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 30),
                                  ),
                                  onPressed: _pickTemplate,
                                  child: Text(l10n.editorChangeTemplate),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (isNew)
                          Consumer(
                            builder: (ctx, cRef, _) {
                              final unlockedVaults = cRef.watch(
                                vaultSessionProvider
                                    .select((s) => s.unlockedVaults),
                              );
                              if (unlockedVaults.length <= 1) {
                                return const SizedBox.shrink();
                              }
                              final unlockedList =
                                  unlockedVaults.values.toList(growable: false);
                              final effectiveVaultId =
                                  unlockedVaults.containsKey(_vaultId)
                                      ? _vaultId
                                      : unlockedList.first.summary.id;
                              return Column(
                                children: [
                                  const SizedBox(height: 14),
                                  VpDropdownFormField<String>(
                                    key: ValueKey(effectiveVaultId),
                                    value: effectiveVaultId,
                                    decoration: InputDecoration(
                                      labelText: l10n.editorTargetVaultLabel,
                                      prefixIcon:
                                          const Icon(Icons.folder_outlined),
                                    ),
                                    items: unlockedList
                                        .map(
                                          (v) => DropdownMenuItem(
                                            value: v.summary.id,
                                            child: Text(v.summary.name),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _vaultId = v);
                                        _syncDirtyState();
                                      }
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Card 2: Fields
                  _buildSectionTitle(context, l10n.editorSectionFields),
                  _buildCardContainer(
                    context,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ..._fields.map((field) {
                          final isMultiline = field.type == FieldType.note;
                          final canToggleObscure = !isMultiline &&
                              (field.type == FieldType.password ||
                                  field.type == FieldType.pin ||
                                  field.isSensitive);
                          final displayLabel = localizedFieldLabel(
                            ItemField(
                              id: field.id,
                              label: field.label,
                              value: '',
                              type: field.type,
                              isCustom: field.isCustom,
                            ),
                            l10n,
                          );
                          final suffixIcons = <Widget>[
                            if (canToggleObscure)
                              IconButton(
                                tooltip: field.obscureText
                                    ? l10n.tooltipShowContent
                                    : l10n.tooltipHideContent,
                                iconSize: 17,
                                icon: Icon(
                                  field.obscureText
                                      ? LucideIcons.eye
                                      : LucideIcons.eyeOff,
                                ),
                                onPressed: () => setState(
                                  () => field.obscureText = !field.obscureText,
                                ),
                              ),
                            if (field.type == FieldType.password)
                              IconButton(
                                tooltip: l10n.editorGeneratePasswordTooltip,
                                iconSize: 17,
                                icon: const Icon(LucideIcons.sparkles),
                                onPressed: () async {
                                  final generated =
                                      await showPasswordGeneratorDialog(
                                    context,
                                    pickMode: true,
                                  );
                                  if (!mounted) return;
                                  if (generated != null &&
                                      _fields.contains(field)) {
                                    field.controller.text = generated;
                                  }
                                },
                              ),
                            if (field.type == FieldType.totp)
                              IconButton(
                                tooltip: l10n.editorImportTotpTooltip,
                                iconSize: 17,
                                icon: const Icon(LucideIcons.qrCode),
                                onPressed: () => _scanOrPickTotp(field),
                              ),
                            if (field.isCustom)
                              IconButton(
                                tooltip: l10n.editorDeleteFieldTooltip,
                                iconSize: 17,
                                icon: const Icon(LucideIcons.trash2),
                                onPressed: () {
                                  setState(() {
                                    _fields.remove(field);
                                  });
                                  _deferDisposeField(field);
                                  _syncDirtyState();
                                },
                              ),
                          ];
                          return Padding(
                            key: ValueKey(field.id),
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                  controller: field.controller,
                                  obscureText:
                                      !isMultiline && field.obscureText,
                                  maxLines: isMultiline ? 4 : 1,
                                  keyboardType: switch (field.type) {
                                    FieldType.email =>
                                      TextInputType.emailAddress,
                                    FieldType.url => TextInputType.url,
                                    FieldType.phone => TextInputType.phone,
                                    _ => TextInputType.text,
                                  },
                                  decoration: InputDecoration(
                                    labelText: displayLabel,
                                    hintText: field.type == FieldType.totp
                                        ? l10n.editorTotpHint
                                        : null,
                                    suffixIcon: suffixIcons.isEmpty
                                        ? null
                                        : suffixIcons.length == 1
                                            ? suffixIcons.first
                                            : Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: suffixIcons,
                                              ),
                                  ),
                                ),
                                if (field.type == FieldType.password)
                                  ValueListenableBuilder<TextEditingValue>(
                                    valueListenable: field.controller,
                                    builder: (_, val, _) => val.text.isEmpty
                                        ? const SizedBox.shrink()
                                        : Padding(
                                            padding:
                                                const EdgeInsets.only(top: 8),
                                            child: PasswordStrengthMeter(
                                              password: val.text,
                                            ),
                                          ),
                                  ),
                                if (field.type == FieldType.totp)
                                  ValueListenableBuilder<TextEditingValue>(
                                    valueListenable: field.controller,
                                    builder: (_, val, _) =>
                                        val.text.trim().isEmpty
                                            ? const SizedBox.shrink()
                                            : TotpCodePreview(
                                                rawValue: val.text,
                                                compact: true,
                                              ),
                                  ),
                              ],
                            ),
                          );
                        }),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _addCustomField,
                            icon: const Icon(LucideIcons.plus, size: 15.5),
                            label: Text(l10n.editorAddCustomField),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Card 3: Tags & Attachments
                  _buildSectionTitle(
                    context,
                    l10n.editorSectionTagsAttachments,
                  ),
                  _buildCardContainer(
                    context,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _tagsCtrl,
                          decoration: InputDecoration(
                            labelText: l10n.editorTagsLabel,
                            hintText: l10n.editorTagsHint,
                            prefixIcon: const Icon(LucideIcons.tag, size: 16),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Divider(height: 1, color: borderColor),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                l10n.detailAttHeader(
                                  _attachments.length +
                                      _pendingAttachments.length,
                                ),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _saving ? null : _pickAttachment,
                              icon: const Icon(
                                LucideIcons.paperclip,
                                size: 15,
                              ),
                              label: Text(l10n.detailAttAddBtn),
                            ),
                          ],
                        ),
                        if (_attachments.isEmpty && _pendingAttachments.isEmpty)
                          Text(
                            l10n.editorAttHint,
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        else ...[
                          ..._attachments.map(
                            (att) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.lock_outline_rounded),
                              title: Text(att.fileName),
                              subtitle: Text(
                                l10n.editorAttSavedMeta(
                                  _formatSize(att.sizeBytes),
                                  att.chunkCount,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: _saving
                                    ? null
                                    : () {
                                        setState(() {
                                          _attachments.remove(att);
                                          _removedAttachments.add(att);
                                        });
                                        _syncDirtyState();
                                      },
                              ),
                            ),
                          ),
                          ..._pendingAttachments.map(
                            (pending) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.upload_file_rounded),
                              title: Text(pending.name),
                              subtitle: Text(
                                l10n.editorAttPendingMeta(
                                  _formatSize(pending.sizeBytes),
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: _saving
                                    ? null
                                    : () {
                                        setState(() {
                                          _pendingAttachments.remove(pending);
                                        });
                                        _syncDirtyState();
                                      },
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.embedded) {
      final catColor = colorForCategory(_category);
      final tokens = context.vpTokens;
      final cs = Theme.of(context).colorScheme;
      return Column(
        children: [
          VpPaneHeader(
            leading: _buildLiveAvatar(activeTemplate, 32),
            title: headerTitle,
            badge: VpBadge(
              label: _category.localizedLabel(l10n),
              color: catColor,
              backgroundColor: catColor.withValues(
                alpha: tokens.isDark ? 0.18 : 0.10,
              ),
              fontSize: 11,
            ),
            actions: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 34),
                ),
                onPressed: _saving
                    ? null
                    : () async {
                        final ok = await _confirmDiscardIfDirty();
                        if (!ok || !context.mounted) return;
                        if (widget.onCancel != null) {
                          widget.onCancel!();
                        } else {
                          Navigator.maybePop(context);
                        }
                      },
                child: Text(l10n.actionCancel),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: cs.primary,
                  foregroundColor: cs.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 34),
                ),
                onPressed: _saving ? null : _save,
                icon: const Icon(LucideIcons.check, size: 15.5),
                label: Text(_saving ? l10n.actionSaving : l10n.actionSave),
              ),
            ],
          ),
          Expanded(child: bodyContent),
        ],
      );
    }

    return PopScope(
      canPop: !_isDirty || _saving || _saved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscardIfDirty();
        if (ok && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(headerTitle),
          actions: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                minimumSize: const Size(0, 34),
              ),
              onPressed: _saving ? null : _save,
              icon: const Icon(LucideIcons.check, size: 15.5),
              label: Text(_saving ? l10n.actionSaving : l10n.actionSave),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: bodyContent,
      ),
    );
  }
}

class _AddCustomFieldDialog extends StatefulWidget {
  const _AddCustomFieldDialog();

  @override
  State<_AddCustomFieldDialog> createState() => _AddCustomFieldDialogState();
}

class _AddCustomFieldDialogState extends State<_AddCustomFieldDialog> {
  final TextEditingController _labelCtrl = TextEditingController();
  FieldType _type = FieldType.text;
  bool _sensitive = false;

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.editorAddCustomField),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _labelCtrl,
            decoration: InputDecoration(
              labelText: l10n.editorCustomFieldName,
            ),
          ),
          const SizedBox(height: 12),
          VpDropdownFormField<FieldType>(
            value: _type,
            decoration: InputDecoration(
              labelText: l10n.editorCustomFieldType,
            ),
            items: [
              DropdownMenuItem(
                value: FieldType.text,
                child: Text(l10n.fieldTypeText),
              ),
              DropdownMenuItem(
                value: FieldType.email,
                child: Text(l10n.fieldTypeEmail),
              ),
              DropdownMenuItem(
                value: FieldType.phone,
                child: Text(l10n.fieldTypePhone),
              ),
              DropdownMenuItem(
                value: FieldType.password,
                child: Text(l10n.fieldTypePassword),
              ),
              DropdownMenuItem(
                value: FieldType.url,
                child: Text(l10n.fieldTypeUrl),
              ),
              DropdownMenuItem(
                value: FieldType.totp,
                child: Text(l10n.fieldTypeTotp),
              ),
              DropdownMenuItem(
                value: FieldType.passkey,
                child: Text(l10n.fieldTypePasskey),
              ),
              DropdownMenuItem(
                value: FieldType.note,
                child: Text(l10n.fieldTypeNote),
              ),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _type = v;
                _sensitive = v == FieldType.password ||
                    v == FieldType.totp ||
                    v == FieldType.passkey;
              });
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _sensitive,
            title: Text(l10n.editorCustomFieldSensitive),
            onChanged: (v) => setState(() => _sensitive = v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            (label: _labelCtrl.text, type: _type, isSensitive: _sensitive),
          ),
          child: Text(l10n.editorAddBtn),
        ),
      ],
    );
  }
}
