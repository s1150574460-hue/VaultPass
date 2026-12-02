import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/clipboard_image_reader.dart';
import '../../core/totp/qr_image_decoder.dart';
import '../../core/totp/totp_service.dart';
import '../../state/app_providers.dart';
import '../screens/qr_scanner_screen.dart';
import 'category_icon.dart';

enum _QrInputMethod { camera, clipboardImage, imageFile, pasteText }

bool get _supportsLiveCamera =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

bool get _supportsClipboardImage => !kIsWeb && Platform.isWindows;

/// Lets the user scan a live QR code (mobile), decode a Windows clipboard
/// screenshot, pick a QR image file, or paste an `otpauth://` / migration URI.
Future<String?> pickOrScanQrPayload(BuildContext context) async {
  final isWide = MediaQuery.sizeOf(context).width >= 700;

  Widget buildOptionsList(BuildContext sheetCtx) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_supportsLiveCamera)
          ListTile(
            leading: const Icon(Icons.qr_code_scanner_rounded),
            title: const Text('摄像头实时扫码'),
            subtitle: const Text('扫描网页 2FA 二维码或 Google 验证器迁移码'),
            onTap: () => Navigator.pop(sheetCtx, _QrInputMethod.camera),
          ),
        if (_supportsClipboardImage)
          ListTile(
            leading: const Icon(Icons.content_paste_search_rounded),
            title: const Text('识别剪贴板截图'),
            subtitle: const Text('使用 Win+Shift+S 截取二维码后点击一键识别'),
            onTap: () => Navigator.pop(sheetCtx, _QrInputMethod.clipboardImage),
          ),
        ListTile(
          leading: const Icon(Icons.image_search_rounded),
          title: const Text('从图片文件识别二维码'),
          subtitle: const Text('支持 PNG / JPG / BMP / WebP 等常见二维码截图'),
          onTap: () => Navigator.pop(sheetCtx, _QrInputMethod.imageFile),
        ),
        ListTile(
          leading: const Icon(Icons.link_rounded),
          title: const Text('粘贴 otpauth:// 链接或 Base32 密钥'),
          subtitle: const Text('也支持粘贴 Google Authenticator 迁移链接'),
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
        title: const Text('扫码 / 导入 2FA 动态验证码'),
        content: SizedBox(width: 420, child: buildOptionsList(ctx)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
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
          const SnackBar(content: Text('剪贴板中没有图片，请先截图（如 Win+Shift+S）再试')),
        );
        return null;
      }
      final decoded = await QrImageDecoder.decodeFromBytes(bytes);
      if (!context.mounted) return null;
      if (decoded == null || decoded.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未能在剪贴板截图中识别到二维码')),
        );
        return null;
      }
      return decoded.trim();

    case _QrInputMethod.imageFile:
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.image,
        dialogTitle: '选择包含 2FA 二维码的图片',
      );
      if (picked == null || picked.files.single.path == null) return null;
      final decoded =
          await QrImageDecoder.decodeFromFile(picked.files.single.path!);
      if (!context.mounted) return null;
      if (decoded == null || decoded.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未能在所选图片中识别到二维码')),
        );
        return null;
      }
      return decoded.trim();

    case _QrInputMethod.pasteText:
      return _showPastePayloadDialog(context);
  }
}

Future<String?> _showPastePayloadDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('粘贴 2FA 密钥或二维码链接'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'otpauth://totp/...、otpauth-migration://... 或 Base32 密钥',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('解析'),
          ),
        ],
      ),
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
}) {
  final tpl = matchLoginTemplateForIssuer(cfg.issuer);
  final title = cfg.issuer.trim().isNotEmpty
      ? cfg.issuer.trim()
      : (tpl?.name ??
          (cfg.account.trim().isNotEmpty ? cfg.account.trim() : '2FA 登录项'));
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
  final parsed = TotpService.parseImportPayload(rawPayload);
  if (parsed == null ||
      (parsed.configs.isEmpty && parsed.skippedHotpCount == 0)) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('未识别到有效的 2FA 二维码或迁移数据')),
    );
    return;
  }

  if (parsed.configs.isEmpty && parsed.skippedHotpCount > 0) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('仅检测到 HOTP 计数器令牌，当前版本仅支持 TOTP 动态验证码')),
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
      builder: (ctx) => AlertDialog(
        title: const Text('识别到 2FA 动态验证码'),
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
                        cfg.issuer.isNotEmpty ? cfg.issuer : '未指定服务商',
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
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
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
            child: const Text('取消'),
          ),
          OutlinedButton(
            onPressed: () =>
                Navigator.pop(ctx, _SingleTotpAction.bindExisting),
            child: const Text('绑定到已有条目'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _SingleTotpAction.createNew),
            child: const Text('新建登录条目'),
          ),
        ],
      ),
    );

    if (action == null || !context.mounted) return;
    final notifier = ref.read(vaultSessionProvider.notifier);

    if (action == _SingleTotpAction.createNew) {
      final item = _buildLoginItemFromTotp(
        id: notifier.createNewItemId(),
        vaultId: activeVault.summary.id,
        cfg: cfg,
        now: DateTime.now().toUtc(),
      );
      await notifier.saveItem(item);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已新建「${item.title}」并启用 2FA')),
      );
      return;
    }

    // Bind to existing item
    final candidates = session.activeItems
        .where((i) => !i.isDeleted)
        .toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (candidates.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('当前没有可绑定的已有条目，请先新建')),
      );
      return;
    }

    final target = await showDialog<VaultItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('选择要绑定的条目'),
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
                subtitle: Text(item.derivedSubtitle),
                onTap: () => Navigator.pop(ctx, item),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
        ],
      ),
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
          label: '动态验证码 (TOTP)',
          value: uriValue,
          type: FieldType.totp,
          isSensitive: true,
        ),
      );
    }
    await notifier.saveItem(target.copyWith(fields: updatedFields));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已为「${target.title}」绑定 2FA 验证码')),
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
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text('Google 验证器批量迁移 (${parsed.configs.length} 项)'),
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
                    '注：已自动跳过 ${parsed.skippedHotpCount} 个仅支持计数器的 HOTP 条目。',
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
                        : (c.account.isNotEmpty ? c.account : '账号 #${i + 1}');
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
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: selectedIndexes.isEmpty
                ? null
                : () => Navigator.pop(ctx, true),
            child: Text('导入选中项 (${selectedIndexes.length})'),
          ),
        ],
      ),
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
      ),
    );
  }
  final importedCount = await notifier.saveItemsBatch(toSave);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('成功批量导入 $importedCount 个 2FA 登录条目')),
  );
}
