import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/clipboard_image_reader.dart';
import '../../core/totp/qr_image_decoder.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../screens/qr_scanner_screen.dart';
import 'category_icon.dart';

enum _QrInputMethod { camera, clipboardImage, imageFile, pasteText }

bool get _supportsLiveCamera =>
    Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

bool get _supportsClipboardImage => Platform.isWindows;

/// Lets the user scan a live QR code (mobile), decode a Windows clipboard
/// screenshot, pick a QR image file, or paste an `otpauth://` / migration URI.
Future<String?> pickOrScanQrPayload(BuildContext context) async {
  final l10n = context.l10n;
  final isWide = MediaQuery.sizeOf(context).width >= 700;

  Widget buildOptionsList(BuildContext sheetCtx) {
    final sheetL10n = sheetCtx.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_supportsLiveCamera)
          ListTile(
            leading: const Icon(Icons.qr_code_scanner_rounded),
            title: Text(sheetL10n.totpSheetCameraTitle),
            subtitle: Text(sheetL10n.totpSheetCameraSubtitle),
            onTap: () => Navigator.pop(sheetCtx, _QrInputMethod.camera),
          ),
        if (_supportsClipboardImage)
          ListTile(
            leading: const Icon(Icons.content_paste_search_rounded),
            title: Text(sheetL10n.totpSheetClipboardTitle),
            subtitle: Text(sheetL10n.totpSheetClipboardSubtitle),
            onTap: () => Navigator.pop(sheetCtx, _QrInputMethod.clipboardImage),
          ),
        ListTile(
          leading: const Icon(Icons.image_search_rounded),
          title: Text(sheetL10n.totpSheetFileTitle),
          subtitle: Text(sheetL10n.totpSheetFileSubtitle),
          onTap: () => Navigator.pop(sheetCtx, _QrInputMethod.imageFile),
        ),
        ListTile(
          leading: const Icon(Icons.link_rounded),
          title: Text(sheetL10n.totpSheetManualTitle),
          subtitle: Text(sheetL10n.totpSheetManualSubtitle),
          onTap: () => Navigator.pop(sheetCtx, _QrInputMethod.pasteText),
        ),
      ],
    );
  }

  final _QrInputMethod? method;
  if (isWide) {
    method = await showDialog<_QrInputMethod>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.totpSheetTitle),
        content: SizedBox(width: 420, child: buildOptionsList(ctx)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.actionCancel),
          ),
        ],
      ),
    );
  } else {
    method = await showModalBottomSheet<_QrInputMethod>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: buildOptionsList(ctx),
        ),
      ),
    );
  }

  if (method == null || !context.mounted) return null;

  switch (method) {
    case _QrInputMethod.camera:
      return Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => const QrScannerScreen()),
      );

    case _QrInputMethod.clipboardImage:
      final bytes = await ClipboardImageReader.readImageBytes();
      if (!context.mounted) return null;
      if (bytes == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.totpClipboardNoImage)),
        );
        return null;
      }
      final decoded = await QrImageDecoder.decodeFromBytes(bytes);
      if (!context.mounted) return null;
      if (decoded == null || decoded.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.totpClipboardNoQr)),
        );
        return null;
      }
      return decoded.trim();

    case _QrInputMethod.imageFile:
      try {
        final picked = await FilePicker.platform.pickFiles(
          type: FileType.image,
          dialogTitle: l10n.totpPickImageTitle,
        );
        if (picked == null || picked.files.single.path == null) return null;
        final decoded =
            await QrImageDecoder.decodeFromFile(picked.files.single.path!);
        if (!context.mounted) return null;
        if (decoded == null || decoded.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.totpFileNoQr)),
          );
          return null;
        }
        return decoded.trim();
      } on PlatformException catch (e) {
        AppDiagnostics.record(
          'ui.qr_scanner',
          'TOTP image pick permission/platform error',
          error: e,
        );
        if (!context.mounted) return null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.importFailedToast(e.message ?? e.code)),
          ),
        );
        return null;
      } on FileSystemException catch (e) {
        AppDiagnostics.record(
          'ui.qr_scanner',
          'TOTP image file read error',
          error: e,
        );
        if (!context.mounted) return null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.importFailedToast(e.message))),
        );
        return null;
      }

    case _QrInputMethod.pasteText:
      return _showPastePayloadDialog(context);
  }
}

Future<String?> _showPastePayloadDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dlgL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dlgL10n.totpManualDialogTitle),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            autofocus: true,
            decoration: InputDecoration(
              hintText: dlgL10n.totpManualDialogHint,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(dlgL10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(dlgL10n.totpManualParseBtn),
            ),
          ],
        );
      },
    );
    if (ok != true) return null;
    final text = ctrl.text.trim();
    return text.isEmpty ? null : text;
  } finally {
    ctrl.clear();
    ctrl.dispose();
  }
}

LoginTemplate? matchLoginTemplateForIssuer(String issuer) {
  final q = issuer.trim();
  if (q.isEmpty) return null;
  final lower = q.toLowerCase();
  for (final tpl in LoginTemplates.all) {
    if (tpl.id == lower ||
        tpl.name.toLowerCase() == lower ||
        tpl.keywords.any((k) => k.toLowerCase() == lower)) {
      return tpl;
    }
  }
  final hits = LoginTemplates.search(query: q);
  return hits.isNotEmpty ? hits.first : null;
}

VaultItem _buildLoginItemFromTotp({
  required String id,
  required String vaultId,
  required TotpConfig cfg,
  required DateTime now,
  required String defaultTitle,
}) {
  final tpl = matchLoginTemplateForIssuer(cfg.issuer);
  final title = cfg.issuer.trim().isNotEmpty
      ? cfg.issuer.trim()
      : (tpl?.name ??
          (cfg.account.trim().isNotEmpty ? cfg.account.trim() : defaultTitle));
  final account = cfg.account.trim();
  final looksEmail = account.contains('@');

  final fields = ItemTemplates.defaultFieldsFor(ItemCategory.login).map((f) {
    if (f.id == 'username' && !looksEmail && account.isNotEmpty) {
      return f.copyWith(value: account);
    }
    if (f.type == FieldType.email && looksEmail) {
      return f.copyWith(value: account);
    }
    if (f.type == FieldType.url && tpl != null) {
      return f.copyWith(value: tpl.url);
    }
    if (f.type == FieldType.totp) {
      return f.copyWith(value: cfg.toOtpAuthUri());
    }
    return f;
  }).toList();

  return VaultItem(
    id: id,
    vaultId: vaultId,
    category: ItemCategory.login,
    title: title,
    fields: fields,
    createdAt: now,
    updatedAt: now,
    iconName: tpl?.id,
  );
}

enum _SingleTotpAction { createNew, bindExisting }

/// Parses a scanned/pasted TOTP payload (single or Google Authenticator batch migration)
/// and walks the user through binding or creating vault entries.
Future<void> importTotpPayloadFlow(
  BuildContext context,
  WidgetRef ref,
  String rawPayload,
) async {
  final l10n = context.l10n;
  final parsed = TotpService.parseImportPayload(rawPayload);
  if (parsed == null ||
      (parsed.configs.isEmpty && parsed.skippedHotpCount == 0)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.totpInvalidData)),
    );
    return;
  }

  if (parsed.configs.isEmpty && parsed.skippedHotpCount > 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.totpHotpUnsupported)),
    );
    return;
  }

  final session = ref.read(vaultSessionProvider);
  final activeVault = session.activeUnlockedVault;
  if (activeVault == null) return;

  if (!parsed.isMigrationBatch && parsed.configs.length == 1) {
    final cfg = parsed.configs.first;
    final liveCode = await TotpService.generateCode(cfg);
    if (!context.mounted) return;
    final tpl = matchLoginTemplateForIssuer(cfg.issuer);

    final action = await showDialog<_SingleTotpAction>(
      context: context,
      builder: (ctx) {
        final dlgL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dlgL10n.totpRecognizedTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (tpl != null)
                    LoginTemplateAvatar(template: tpl, size: 42)
                  else
                    const CategoryAvatar(category: ItemCategory.login, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cfg.issuer.isNotEmpty
                              ? cfg.issuer
                              : dlgL10n.totpUnspecifiedIssuer,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        if (cfg.account.isNotEmpty)
                          Text(
                            cfg.account,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  TotpService.formatCode(liveCode),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(dlgL10n.actionCancel),
            ),
            OutlinedButton(
              onPressed: () =>
                  Navigator.pop(ctx, _SingleTotpAction.bindExisting),
              child: Text(dlgL10n.totpBindExistingBtn),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, _SingleTotpAction.createNew),
              child: Text(dlgL10n.totpCreateNewBtn),
            ),
          ],
        );
      },
    );

    if (action == null || !context.mounted) return;
    final notifier = ref.read(vaultSessionProvider.notifier);

    if (action == _SingleTotpAction.createNew) {
      final item = _buildLoginItemFromTotp(
        id: notifier.createNewItemId(),
        vaultId: activeVault.summary.id,
        cfg: cfg,
        now: DateTime.now().toUtc(),
        defaultTitle: l10n.totpDefaultLoginTitle,
      );
      await notifier.saveItem(item);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.totpCreatedWith2fa(item.title))),
      );
      return;
    }

    // Bind to existing item
    final candidates = session.activeItems
        .where((i) => !i.isDeleted)
        .toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.totpNoBindableItems)),
      );
      return;
    }

    final target = await showDialog<VaultItem>(
      context: context,
      builder: (ctx) {
        final dlgL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dlgL10n.totpSelectBindTitle),
          content: SizedBox(
            width: 380,
            height: 360,
            child: ListView.builder(
              itemCount: candidates.length,
              itemBuilder: (_, idx) {
                final item = candidates[idx];
                return ListTile(
                  leading: ItemAvatar(item: item, size: 36),
                  title: Text(item.title),
                  subtitle: Text(item.localizedDerivedSubtitle(dlgL10n)),
                  onTap: () => Navigator.pop(ctx, item),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(dlgL10n.actionCancel),
            ),
          ],
        );
      },
    );
    if (target == null || !context.mounted) return;

    final updatedFields = List<ItemField>.from(target.fields);
    final totpIdx = updatedFields.indexWhere((f) => f.type == FieldType.totp);
    final uriValue = cfg.toOtpAuthUri();
    if (totpIdx >= 0) {
      updatedFields[totpIdx] = updatedFields[totpIdx].copyWith(value: uriValue);
    } else {
      updatedFields.add(
        ItemField(
          id: 'totp',
          label: l10n.fieldLabelTotp,
          value: uriValue,
          type: FieldType.totp,
          isSensitive: true,
        ),
      );
    }
    await notifier.saveItem(target.copyWith(fields: updatedFields));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.totpBoundToItem(target.title))),
    );
    return;
  }

  // Batch Google Authenticator migration flow
  final selectedIndexes = Set<int>.from(
    List<int>.generate(parsed.configs.length, (i) => i),
  );
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final dlgL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dlgL10n.totpBatchMigrateTitle(parsed.configs.length)),
          content: SizedBox(
            width: 440,
            height: 380,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (parsed.skippedHotpCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      dlgL10n.totpBatchHotpSkipped(parsed.skippedHotpCount),
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: parsed.configs.length,
                    itemBuilder: (_, i) {
                      final c = parsed.configs[i];
                      final checked = selectedIndexes.contains(i);
                      final title = c.issuer.isNotEmpty
                          ? c.issuer
                          : (c.account.isNotEmpty
                              ? c.account
                              : dlgL10n.editorTotpAccountFallback(i + 1));
                      return CheckboxListTile(
                        value: checked,
                        title: Text(title),
                        subtitle: c.account.isNotEmpty ? Text(c.account) : null,
                        onChanged: (v) {
                          setDialogState(() {
                            if (v == true) {
                              selectedIndexes.add(i);
                            } else {
                              selectedIndexes.remove(i);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(dlgL10n.actionCancel),
            ),
            FilledButton(
              onPressed: selectedIndexes.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: Text(dlgL10n.totpBatchImportBtn(selectedIndexes.length)),
            ),
          ],
        );
      },
    ),
  );

  if (confirmed != true || selectedIndexes.isEmpty || !context.mounted) return;
  final notifier = ref.read(vaultSessionProvider.notifier);
  final now = DateTime.now().toUtc();
  final toSave = <VaultItem>[];
  for (var i = 0; i < parsed.configs.length; i++) {
    if (!selectedIndexes.contains(i)) continue;
    toSave.add(
      _buildLoginItemFromTotp(
        id: notifier.createNewItemId(),
        vaultId: activeVault.summary.id,
        cfg: parsed.configs[i],
        now: now,
        defaultTitle: l10n.totpDefaultLoginTitle,
      ),
    );
  }
  final importedCount = await notifier.saveItemsBatch(toSave);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(l10n.totpBatchImportedToast(importedCount))),
  );
}
