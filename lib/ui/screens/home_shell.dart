import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/app_info.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/models/item_preset_templates.dart';
import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/storage/vault_repository.dart';
import '../../core/totp/totp_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/category_icon.dart';
import '../widgets/dashboard_pane.dart';
import '../widgets/desktop_menu_bar.dart';
import '../widgets/diagnostic_log_dialog.dart';
import '../widgets/english_ime_guard.dart';
import '../widgets/import_export_dialogs.dart';
import '../widgets/item_detail_pane.dart';
import '../widgets/item_list_pane.dart';
import '../widgets/new_item_picker.dart';
import '../widgets/sidebar_nav.dart';
import '../widgets/update_check_dialog.dart';
import 'browse_screen.dart';
import 'item_editor_screen.dart';
import 'password_generator_screen.dart';
import 'settings_screen.dart';
import 'totp_screen.dart';
import 'webdav_config_screen.dart';

enum _DesktopRightView { home, totp }

const TextStyle _kTopBarTextStyle = TextStyle(
  fontSize: 13.5,
  fontWeight: FontWeight.w500,
);

class _DesktopEditorDraft {
  const _DesktopEditorDraft({
    this.existingItem,
    this.initialCategory = ItemCategory.login,
    this.loginTemplate,
    this.presetTemplate,
    this.initialTitle,
    this.initialUrl,
    this.initialTotp,
    this.initialNote,
  });

  factory _DesktopEditorDraft.fromSelection(NewItemSelection selection) {
    return _DesktopEditorDraft(
      initialCategory: selection.category,
      loginTemplate: selection.loginTemplate,
      presetTemplate: selection.presetTemplate,
      initialTitle: selection.initialTitle,
      initialUrl: selection.initialUrl,
      initialTotp: selection.initialTotp,
      initialNote: selection.initialNote,
    );
  }

  factory _DesktopEditorDraft.forEdit(VaultItem item) {
    return _DesktopEditorDraft(existingItem: item);
  }

  final VaultItem? existingItem;
  final ItemCategory initialCategory;
  final LoginTemplate? loginTemplate;
  final ItemPresetTemplate? presetTemplate;
  final String? initialTitle;
  final String? initialUrl;
  final String? initialTotp;
  final String? initialNote;
}

enum _DesktopTopMenu { file, view, item, tools, help }

enum _DesktopViewMenuAction {
  showItemCount,
  hideSensitive,
  showCategories,
  showTags,
  showAudit,
  showOldPasswords,
  showOthers,
  previousGroup,
  nextGroup,
}

enum _DesktopItemMenuAction {
  duplicate,
  archive,
  trash,
  copyUsername,
  copyEmail,
  copyPassword,
  togglePassword,
  copyUrl,
  copyOtp,
  launchUrl,
  changeCategory,
  addToVault,
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final GlobalKey<ScaffoldState> _mobileScaffoldKey =
      GlobalKey<ScaffoldState>();
  int _mobileTabIndex = 0; // 0: 主页, 1: 项目, 2: 验证码, 3: 设置
  _DesktopRightView _desktopView = _DesktopRightView.home;
  bool _showingAutofillSaveDialog = false;
  bool _revealSelectedPasswords = false;
  _DesktopEditorDraft? _desktopEditorDraft;
  bool _desktopEditorDirty = false;
  int _editorRevision = 0;

  Future<bool> _confirmDiscardDesktopEditor() async {
    if (_desktopEditorDraft == null || !_desktopEditorDirty) return true;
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
  final MenuController _topMenuGroupController = MenuController();
  final Map<_DesktopTopMenu, MenuController> _topMenuControllers = {
    for (final menu in _DesktopTopMenu.values) menu: MenuController(),
  };
  _DesktopTopMenu? _openTopMenu;

  @override
  void initState() {
    super.initState();
    _revealSelectedPasswords = !ref.read(settingsProvider).hideSensitive;
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pendingSave = ref.read(vaultSessionProvider).pendingAutofillSave;
      if (pendingSave != null) {
        _handlePendingAutofillSave(pendingSave);
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    super.dispose();
  }

  Future<void> _handlePendingAutofillSave(PendingAutofillSave save) async {
    if (_showingAutofillSaveDialog || !mounted) return;
    _showingAutofillSaveDialog = true;
    final l10n = context.l10n;
    final notifier = ref.read(vaultSessionProvider.notifier);
    final session = ref.read(vaultSessionProvider);
    final targetLabel = save.displayTarget.isNotEmpty
        ? save.displayTarget
        : l10n.homeSaveCredUnknownApp;
    final urlValue =
        save.webDomain.isNotEmpty ? 'https://${save.webDomain}' : '';

    // Check if an existing item matches target + username
    final domainLower = save.webDomain.toLowerCase();
    final userLower = save.username.trim().toLowerCase();
    final matchingExisting = session.activeItems.where((item) {
      final itemUser =
          (item.primaryUsername ?? item.firstFieldOfType(FieldType.email)?.value ?? '')
              .trim()
              .toLowerCase();
      final itemUrl = (item.primaryUrl ?? '').toLowerCase();
      final hostMatch = domainLower.isNotEmpty && itemUrl.contains(domainLower);
      final titleMatch = save.packageName.isNotEmpty &&
          item.title.toLowerCase().contains(save.packageName.split('.').last.toLowerCase());
      return (hostMatch || titleMatch) &&
          (userLower.isEmpty || itemUser == userLower);
    }).firstOrNull;

    try {
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) {
          final dlgL10n = ctx.l10n;
          final accountSuffix = save.username.isNotEmpty
              ? dlgL10n.homeSaveCredAccountSuffix(save.username)
              : '';
          return AlertDialog(
            title: Text(
              matchingExisting != null
                  ? dlgL10n.homeSaveCredUpdateTitle
                  : dlgL10n.homeSaveCredNewTitle,
            ),
            content: Text(
              matchingExisting != null
                  ? dlgL10n.homeSaveCredUpdateBody(
                      targetLabel,
                      accountSuffix,
                      matchingExisting.title,
                    )
                  : dlgL10n.homeSaveCredNewBody(targetLabel, accountSuffix),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'dismiss'),
                child: Text(dlgL10n.homeSaveCredIgnore),
              ),
              if (matchingExisting != null)
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, 'new'),
                  child: Text(dlgL10n.homeSaveCredSaveNew),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(
                  ctx,
                  matchingExisting != null ? 'update' : 'new',
                ),
                child: Text(
                  matchingExisting != null
                      ? dlgL10n.homeSaveCredUpdateBtn
                      : dlgL10n.homeSaveCredSaveBtn,
                ),
              ),
            ],
          );
        },
      );

      if (!mounted) return;
      if (action == 'update' && matchingExisting != null) {
        final updatedFields = matchingExisting.fields.map((f) {
          if (f.type == FieldType.password) {
            return f.copyWith(value: save.password);
          }
          return f;
        }).toList();
        await notifier.saveItem(
          matchingExisting.copyWith(fields: updatedFields),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.l10n.homeSaveCredUpdatedToast(matchingExisting.title),
              ),
            ),
          );
        }
      } else if (action == 'new') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ItemEditorScreen(
              initialCategory: ItemCategory.login,
              initialTitle: targetLabel,
              initialUsername: save.username,
              initialPassword: save.password,
              initialUrl: urlValue,
            ),
          ),
        );
      }
    } finally {
      await notifier.dismissPendingAutofillSave();
      _showingAutofillSaveDialog = false;
    }
  }

  Future<void> _showCreateVaultDialog() async {
    final result = await showDialog<({String name, String password})>(
      context: context,
      builder: (_) => const _CreateVaultDialog(),
    );
    if (!mounted || result == null) return;
    if (result.password.length >= 8) {
      final err = await ref
          .read(vaultSessionProvider.notifier)
          .createAdditionalVault(
            name: result.name,
            masterPassword: result.password,
          );
      if (err != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsMasterPwdMin8Error)),
      );
    }
  }

  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final l10n = ctx.l10n;
        return AlertDialog(
          title: Text(l10n.menuHelpAbout),
          content: Text(
            l10n.homeAboutBody(
              AppInfo.version,
              VaultCrypto.isNativeCryptoActive
                  ? l10n.homeAboutEngineNative
                  : l10n.homeAboutEngineDart,
              LoginTemplates.all.length,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                showUpdateCheckDialog(context, ref);
              },
              child: Text(l10n.settingsCheckUpdateTitle),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.actionConfirm),
            ),
          ],
        );
      },
    );
  }

  void _stepSidebarGroup(int delta) {
    final session = ref.read(vaultSessionProvider);
    final settings = ref.read(settingsProvider);
    final notifier = ref.read(vaultSessionProvider.notifier);
    final groups = visibleSidebarGroups(session, settings);
    if (groups.isEmpty) return;

    final curIdx = groups.indexOf(session.filter);
    final int nextIdx;
    if (curIdx < 0) {
      nextIdx = delta > 0 ? 0 : groups.length - 1;
    } else {
      nextIdx = (curIdx + delta).clamp(0, groups.length - 1);
    }
    final target = groups[nextIdx];
    if (target.kind == BrowseFilterKind.totp) {
      _openDesktopTotp(notifier);
      return;
    }
    notifier.setFilter(target);
    notifier.selectItem(null);
    setState(() {
      _desktopEditorDraft = null;
      _desktopEditorDirty = false;
      _desktopView = _DesktopRightView.home;
    });
  }

  bool _onHardwareKey(KeyEvent event) {
    if (!mounted) return false;
    if (_desktopEditorDraft != null) return false;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    final isKeyDown = event is KeyDownEvent;
    if (MediaQuery.sizeOf(context).width < 960) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;

    final session = ref.read(vaultSessionProvider);
    if (session.phase != VaultScreenPhase.unlocked || session.assistantMode) {
      return false;
    }

    final kb = HardwareKeyboard.instance;
    final ctrl = kb.isControlPressed;
    final shift = kb.isShiftPressed;
    final alt = kb.isAltPressed;
    final meta = kb.isMetaPressed;
    if (alt || meta) return false;

    final key = event.logicalKey;
    if (_openTopMenu != null && _topMenuGroupController.isOpen) {
      if (!isKeyDown) return false;
      if (key == LogicalKeyboardKey.escape) {
        _topMenuGroupController.close();
        return true;
      }
      if (!ctrl &&
          !shift &&
          (key == LogicalKeyboardKey.arrowLeft ||
              key == LogicalKeyboardKey.arrowRight)) {
        const menus = _DesktopTopMenu.values;
        final curIdx = menus.indexOf(_openTopMenu!);
        final delta = key == LogicalKeyboardKey.arrowRight ? 1 : -1;
        final nextMenu = menus[(curIdx + delta + menus.length) % menus.length];
        _topMenuControllers[nextMenu]?.open();
        return true;
      }
      return false;
    }

    final primaryCtx = FocusManager.instance.primaryFocus?.context;
    final isEditingText = primaryCtx != null &&
        (primaryCtx.widget is EditableText ||
            primaryCtx.findAncestorStateOfType<EditableTextState>() != null);

    if (ctrl &&
        !shift &&
        !isEditingText &&
        (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown)) {
      _stepSidebarGroup(key == LogicalKeyboardKey.arrowUp ? -1 : 1);
      return true;
    }

    if (!isKeyDown) return false;

    final selectedId = session.selectedItemId;
    if (selectedId == null) return false;
    final selectedItem = session.itemById(selectedId);
    if (selectedItem == null) return false;

    if (key == LogicalKeyboardKey.backspace) {
      if (ctrl || isEditingText || selectedItem.isDeleted) return false;
      final action = shift
          ? _DesktopItemMenuAction.archive
          : _DesktopItemMenuAction.trash;
      unawaited(_handleDesktopItemAction(action, selectedItem));
      return true;
    }

    if (ctrl && !shift && key == LogicalKeyboardKey.keyD) {
      if (isEditingText || selectedItem.isDeleted) return false;
      unawaited(
        _handleDesktopItemAction(
          _DesktopItemMenuAction.duplicate,
          selectedItem,
        ),
      );
      return true;
    }

    if (ctrl && shift) {
      final _DesktopItemMenuAction? action = switch (key) {
        LogicalKeyboardKey.keyU
            when selectedItem.copyableUsername != null =>
          _DesktopItemMenuAction.copyUsername,
        LogicalKeyboardKey.keyE when selectedItem.primaryEmail != null =>
          _DesktopItemMenuAction.copyEmail,
        LogicalKeyboardKey.keyP when selectedItem.primaryPassword != null =>
          _DesktopItemMenuAction.copyPassword,
        LogicalKeyboardKey.keyH when selectedItem.primaryPassword != null =>
          _DesktopItemMenuAction.togglePassword,
        LogicalKeyboardKey.keyR when selectedItem.primaryUrl != null =>
          _DesktopItemMenuAction.copyUrl,
        LogicalKeyboardKey.keyT when _parseTotp(selectedItem) != null =>
          _DesktopItemMenuAction.copyOtp,
        LogicalKeyboardKey.keyL when selectedItem.primaryUrl != null =>
          _DesktopItemMenuAction.launchUrl,
        _ => null,
      };
      if (action != null) {
        unawaited(_handleDesktopItemAction(action, selectedItem));
        return true;
      }
    }

    return false;
  }

  TotpConfig? _parseTotp(VaultItem item) {
    final raw = item.primaryTotp;
    if (raw == null || raw.trim().isEmpty) return null;
    return TotpConfig.parse(raw);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _copyFieldForMenu(String label, String value) async {
    await ref.read(vaultSessionProvider.notifier).copySensitive(value);
    if (!mounted) return;
    final l10n = context.l10n;
    final clearSec = ref.read(settingsProvider).clipboardClearSeconds;
    _showSnack(
      clearSec > 0
          ? l10n.copiedWithAutoClear(label, clearSec)
          : l10n.copiedWithoutAutoClear(label),
    );
  }

  Future<void> _showChangeCategoryDialog(VaultItem item) async {
    final chosen = await showDialog<ItemCategory>(
      context: context,
      builder: (ctx) {
        final l10n = ctx.l10n;
        return AlertDialog(
          title: Text(l10n.menuItemChangeCategory),
          content: SizedBox(
            width: 440,
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 4,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: ItemCategory.values.map((cat) {
                final isCurrent = cat == item.category;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pop(ctx, cat),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: isCurrent
                          ? Theme.of(ctx).colorScheme.primaryContainer
                          : null,
                      border: isCurrent
                          ? Border.all(
                              color: Theme.of(ctx).colorScheme.primary,
                              width: 1.5,
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CategoryAvatar(category: cat, size: 40),
                        const SizedBox(height: 6),
                        Text(
                          cat.localizedLabel(l10n),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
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
    if (!mounted || chosen == null || chosen == item.category) return;
    await ref
        .read(vaultSessionProvider.notifier)
        .saveItem(item.copyWith(category: chosen));
    if (!mounted) return;
    final l10n = context.l10n;
    _showSnack(
      l10n.homeCategoryChangedToast(item.title, chosen.localizedLabel(l10n)),
    );
  }

  Future<void> _showAddToVaultDialog(
    VaultItem item,
    List<UnlockedVault> otherVaults,
  ) async {
    if (otherVaults.isEmpty) return;
    final target = await showDialog<UnlockedVault>(
      context: context,
      builder: (ctx) {
        final l10n = ctx.l10n;
        return AlertDialog(
          title: Text(l10n.menuItemAddToVault),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: otherVaults
                  .map(
                    (v) => ListTile(
                      leading: const Icon(Icons.folder_outlined),
                      title: Text(v.summary.name),
                      subtitle: Text(
                        l10n.homeVaultItemCount(v.data.items.length),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      onTap: () => Navigator.pop(ctx, v),
                    ),
                  )
                  .toList(),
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
    if (!mounted || target == null) return;
    final copied = await ref
        .read(vaultSessionProvider.notifier)
        .copyItemToVault(item, target.summary.id);
    if (copied != null && mounted) {
      _showSnack(
        context.l10n.homeAddedToVaultToast(item.title, target.summary.name),
      );
    }
  }

  Future<void> _handleDesktopItemAction(
    _DesktopItemMenuAction action,
    VaultItem item,
  ) async {
    final notifier = ref.read(vaultSessionProvider.notifier);
    final session = ref.read(vaultSessionProvider);
    final l10n = context.l10n;
    switch (action) {
      case _DesktopItemMenuAction.duplicate:
        final duplicated = await notifier.duplicateItem(item);
        if (!mounted || duplicated == null) return;
        setState(() {
          _desktopEditorDraft = null;
          _desktopEditorDirty = false;
          _desktopView = _DesktopRightView.home;
        });
        _showSnack(context.l10n.homeDuplicatedToast(duplicated.title));
      case _DesktopItemMenuAction.archive:
        if (item.isArchived) {
          await notifier.unarchiveItem(item);
          if (!mounted) return;
          if (session.filter.kind == BrowseFilterKind.archived) {
            notifier.selectItem(null);
          }
          _showSnack(context.l10n.homeUnarchivedToast(item.title));
        } else {
          await notifier.archiveItem(item);
          if (!mounted) return;
          if (session.filter.kind != BrowseFilterKind.archived) {
            notifier.selectItem(null);
          }
          _showSnack(context.l10n.homeArchivedToast(item.title));
        }
      case _DesktopItemMenuAction.trash:
        await notifier.moveToTrash(item);
        if (!mounted) return;
        if (session.filter.kind != BrowseFilterKind.trash) {
          notifier.selectItem(null);
        }
        _showSnack(context.l10n.homeTrashedToast(item.title));
      case _DesktopItemMenuAction.copyUsername:
        final username = item.copyableUsername;
        if (username != null) {
          await _copyFieldForMenu(l10n.fieldLabelUsernameShort, username);
        }
      case _DesktopItemMenuAction.copyEmail:
        final email = item.primaryEmail;
        if (email != null) {
          await _copyFieldForMenu(l10n.fieldLabelEmail, email);
        }
      case _DesktopItemMenuAction.copyPassword:
        final pwd = item.primaryPassword;
        if (pwd != null) {
          await _copyFieldForMenu(l10n.fieldLabelPassword, pwd);
        }
      case _DesktopItemMenuAction.togglePassword:
        if (item.primaryPassword == null) return;
        setState(() {
          _desktopEditorDraft = null;
          _desktopEditorDirty = false;
          _desktopView = _DesktopRightView.home;
          _revealSelectedPasswords = !_revealSelectedPasswords;
        });
      case _DesktopItemMenuAction.copyUrl:
        final url = item.primaryUrl;
        if (url != null) {
          await _copyFieldForMenu('URL', url);
        }
      case _DesktopItemMenuAction.copyOtp:
        final cfg = _parseTotp(item);
        if (cfg == null) return;
        try {
          final code = await TotpService.generateCode(cfg);
          if (!mounted) return;
          await _copyFieldForMenu('OTP', code);
        } catch (e) {
          AppDiagnostics.record(
            'ui.totp',
            'Failed to generate OTP for desktop menu copy',
            error: e,
          );
        }
      case _DesktopItemMenuAction.launchUrl:
        final url = item.primaryUrl;
        if (url == null) return;
        final ok = await PlatformBridge.launchExternalUrl(url);
        if (!ok && mounted) {
          _showSnack(context.l10n.homeInvalidUrlToast);
        }
      case _DesktopItemMenuAction.changeCategory:
        await _showChangeCategoryDialog(item);
      case _DesktopItemMenuAction.addToVault:
        final otherVaults = session.unlockedVaults.values
            .where((v) => v.summary.id != item.vaultId)
            .toList();
        await _showAddToVaultDialog(item, otherVaults);
    }
  }

  void _handleTopMenuOpen(_DesktopTopMenu menu) {
    if (!mounted) return;
    if (_openTopMenu != menu) {
      setState(() => _openTopMenu = menu);
    }
  }

  void _handleTopMenuClose(_DesktopTopMenu menu) {
    if (!mounted) return;
    if (_openTopMenu == menu) {
      setState(() => _openTopMenu = null);
    }
  }

  DesktopMenuItem<T> _buildShortcutMenuItem<T>(
    BuildContext context, {
    required T value,
    required String label,
    String? shortcut,
    bool enabled = true,
  }) {
    final theme = Theme.of(context);
    final labelColor = enabled
        ? theme.colorScheme.onSurface
        : theme.colorScheme.onSurface.withValues(alpha: 0.38);
    final shortcutColor = enabled
        ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85)
        : theme.colorScheme.onSurface.withValues(alpha: 0.32);

    return DesktopMenuItem<T>(
      value: value,
      enabled: enabled,
      height: 38,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                color: labelColor,
              ),
            ),
          ),
          if (shortcut != null) ...[
            const SizedBox(width: 24),
            Text(
              shortcut,
              style: TextStyle(
                fontSize: 12.5,
                color: shortcutColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  DesktopMenuItem<T> _buildCheckMenuItem<T>(
    BuildContext context, {
    required T value,
    required String label,
    required bool checked,
  }) {
    final theme = Theme.of(context);
    return DesktopMenuItem<T>(
      value: value,
      height: 38,
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: checked
                ? Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: theme.colorScheme.onSurface,
                  )
                : null,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PendingAutofillSave?>(
      vaultSessionProvider.select((s) => s.pendingAutofillSave),
      (prev, next) {
        if (next != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _handlePendingAutofillSave(next);
          });
        }
      },
    );
    ref.listen<String?>(
      vaultSessionProvider.select((s) => s.selectedItemId),
      (prev, next) {
        final defaultReveal = !ref.read(settingsProvider).hideSensitive;
        if (prev != next && _revealSelectedPasswords != defaultReveal) {
          setState(() => _revealSelectedPasswords = defaultReveal);
        }
      },
    );
    ref.listen<bool>(
      settingsProvider.select((s) => s.hideSensitive),
      (prev, next) {
        final defaultReveal = !next;
        if (prev != next && _revealSelectedPasswords != defaultReveal) {
          setState(() => _revealSelectedPasswords = defaultReveal);
        }
      },
    );
    ref.listen<String?>(
      vaultSessionProvider.select((s) => s.selectedVaultId),
      (prev, next) {
        if (prev != next && _desktopEditorDraft != null) {
          setState(() {
            _desktopEditorDraft = null;
            _desktopEditorDirty = false;
          });
        }
      },
    );

    final notifier = ref.read(vaultSessionProvider.notifier);
    final isDesktop = MediaQuery.sizeOf(context).width >= 960;
    if (!isDesktop && _openTopMenu != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _openTopMenu != null) {
          setState(() => _openTopMenu = null);
        }
      });
    }

    return isDesktop
        ? _buildDesktopLayout(context, notifier: notifier)
        : _buildMobileLayout(context, notifier);
  }

  Future<void> _openDesktopTotp(VaultSessionNotifier notifier) async {
    if (!await _confirmDiscardDesktopEditor() || !mounted) return;
    notifier.setFilter(const BrowseFilter(kind: BrowseFilterKind.totp));
    notifier.selectItem(null);
    setState(() {
      _desktopEditorDraft = null;
      _desktopEditorDirty = false;
      _desktopView = _DesktopRightView.totp;
    });
  }

  Widget _buildDesktopLayout(
    BuildContext context, {
    required VaultSessionNotifier notifier,
  }) {
    final l10n = context.l10n;
    final selectedItemId = ref.watch(
      vaultSessionProvider.select((s) => s.selectedItemId),
    );
    final filterKind = ref.watch(
      vaultSessionProvider.select((s) => s.filter.kind),
    );

    Widget rightPane;
    final editorDraft = _desktopEditorDraft;
    if (editorDraft != null) {
      rightPane = ItemEditorScreen(
        key: ValueKey('desktop_editor_$_editorRevision'),
        embedded: true,
        existingItem: editorDraft.existingItem,
        initialCategory: editorDraft.initialCategory,
        loginTemplate: editorDraft.loginTemplate,
        presetTemplate: editorDraft.presetTemplate,
        initialTitle: editorDraft.initialTitle,
        initialUrl: editorDraft.initialUrl,
        initialTotp: editorDraft.initialTotp,
        initialNote: editorDraft.initialNote,
        onDirtyChanged: (dirty) => _desktopEditorDirty = dirty,
        onSaved: (saved) {
          notifier.selectItem(saved.id);
          setState(() {
            _desktopEditorDraft = null;
            _desktopEditorDirty = false;
            _desktopView = _DesktopRightView.home;
          });
        },
        onCancel: () => setState(() {
          _desktopEditorDraft = null;
          _desktopEditorDirty = false;
        }),
      );
    } else if (_desktopView == _DesktopRightView.totp) {
      rightPane = const TotpScreen();
    } else if (selectedItemId != null) {
      rightPane = ItemDetailPane(
        itemId: selectedItemId,
        embedded: true,
        revealPasswords: _revealSelectedPasswords,
        onRevealPasswordsChanged: (revealed) {
          if (_revealSelectedPasswords != revealed) {
            setState(() => _revealSelectedPasswords = revealed);
          }
        },
        onEdit: (item) {
          setState(() {
            _editorRevision++;
            _desktopEditorDirty = false;
            _desktopEditorDraft = _DesktopEditorDraft.forEdit(item);
            _desktopView = _DesktopRightView.home;
          });
        },
        onClose: () => notifier.selectItem(null),
      );
    } else {
      rightPane = DashboardPane(
        onSelectAuditFilter: (auditType) async {
          if (!await _confirmDiscardDesktopEditor() || !mounted) return;
          notifier.setFilter(
            BrowseFilter(
              kind: BrowseFilterKind.audit,
              auditType: auditType,
            ),
          );
          notifier.selectItem(null);
          setState(() {
            _desktopEditorDraft = null;
            _desktopEditorDirty = false;
            _desktopView = _DesktopRightView.home;
          });
        },
        onOpenTotp: () => _openDesktopTotp(notifier),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          const _ClipboardBanner(),
          // Enpass-style Desktop Top Menu & Action Bar
          RawMenuAnchorGroup(
            controller: _topMenuGroupController,
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppTheme.topBarBg(context),
                border: Border(
                  bottom: BorderSide(color: AppTheme.borderColor(context)),
                ),
              ),
              child: Row(
                children: [
                  DesktopMenuButton<String>(
                    label: l10n.menuFile,
                    groupController: _topMenuGroupController,
                    controller: _topMenuControllers[_DesktopTopMenu.file]!,
                    textStyle: _kTopBarTextStyle,
                    onOpen: () => _handleTopMenuOpen(_DesktopTopMenu.file),
                    onClose: () => _handleTopMenuClose(_DesktopTopMenu.file),
                    onSelected: (v) {
                      if (v == 'new_vault') {
                        _showCreateVaultDialog();
                      } else if (v == 'import_file') {
                        showImportPasswordFileFlow(context, ref);
                      } else if (v == 'export_vault') {
                        final activeVault =
                            ref.read(vaultSessionProvider).activeUnlockedVault;
                        if (activeVault != null) {
                          showExportVaultFlow(context, ref, activeVault);
                        }
                      } else if (v == 'lock') {
                        notifier.lockAll();
                      }
                    },
                    itemBuilder: (_) {
                      final activeVault =
                          ref.read(vaultSessionProvider).activeUnlockedVault;
                      return [
                        DesktopMenuItem(
                          value: 'new_vault',
                          child: Text(l10n.menuFileNewVault),
                        ),
                        DesktopMenuItem(
                          value: 'import_file',
                          child: Text(l10n.menuFileImport),
                        ),
                        if (activeVault != null)
                          DesktopMenuItem(
                            value: 'export_vault',
                            child: Text(l10n.menuFileExport),
                          ),
                        const DesktopMenuDivider(),
                        DesktopMenuItem(
                          value: 'lock',
                          child: Text(l10n.menuFileLockNow),
                        ),
                      ];
                    },
                  ),
                  DesktopMenuButton<_DesktopViewMenuAction>(
                    label: l10n.menuView,
                    groupController: _topMenuGroupController,
                    controller: _topMenuControllers[_DesktopTopMenu.view]!,
                    constraints: const BoxConstraints(minWidth: 230),
                    textStyle: _kTopBarTextStyle,
                    onOpen: () => _handleTopMenuOpen(_DesktopTopMenu.view),
                    onClose: () => _handleTopMenuClose(_DesktopTopMenu.view),
                    onSelected: (action) {
                      final settings = ref.read(settingsProvider);
                      final settingsNotifier =
                          ref.read(settingsProvider.notifier);
                      switch (action) {
                        case _DesktopViewMenuAction.showItemCount:
                          settingsNotifier
                              .setShowItemCount(!settings.showItemCount);
                        case _DesktopViewMenuAction.hideSensitive:
                          settingsNotifier
                              .setHideSensitive(!settings.hideSensitive);
                        case _DesktopViewMenuAction.showCategories:
                          settingsNotifier.setShowSidebarCategories(
                            !settings.showSidebarCategories,
                          );
                        case _DesktopViewMenuAction.showTags:
                          settingsNotifier
                              .setShowSidebarTags(!settings.showSidebarTags);
                        case _DesktopViewMenuAction.showAudit:
                          settingsNotifier
                              .setShowSidebarAudit(!settings.showSidebarAudit);
                        case _DesktopViewMenuAction.showOldPasswords:
                          settingsNotifier
                              .setShowOldPasswords(!settings.showOldPasswords);
                        case _DesktopViewMenuAction.showOthers:
                          settingsNotifier
                              .setShowSidebarOthers(!settings.showSidebarOthers);
                        case _DesktopViewMenuAction.previousGroup:
                          _stepSidebarGroup(-1);
                        case _DesktopViewMenuAction.nextGroup:
                          _stepSidebarGroup(1);
                      }
                    },
                    itemBuilder: (menuContext) {
                      final settings = ref.read(settingsProvider);
                      return [
                        _buildCheckMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.showItemCount,
                          label: l10n.menuViewShowItemCount,
                          checked: settings.showItemCount,
                        ),
                        _buildCheckMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.hideSensitive,
                          label: l10n.menuViewHideSensitive,
                          checked: settings.hideSensitive,
                        ),
                        const DesktopMenuDivider(height: 12),
                        _buildCheckMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.showCategories,
                          label: l10n.menuViewCategories,
                          checked: settings.showSidebarCategories,
                        ),
                        _buildCheckMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.showTags,
                          label: l10n.menuViewTags,
                          checked: settings.showSidebarTags,
                        ),
                        _buildCheckMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.showAudit,
                          label: l10n.menuViewAuditInSidebar,
                          checked: settings.showSidebarAudit,
                        ),
                        _buildCheckMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.showOldPasswords,
                          label: l10n.menuViewShowOldPasswords,
                          checked: settings.showOldPasswords,
                        ),
                        _buildCheckMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.showOthers,
                          label: l10n.menuViewOthers,
                          checked: settings.showSidebarOthers,
                        ),
                        const DesktopMenuDivider(height: 12),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.previousGroup,
                          label: l10n.menuViewPrevGroup,
                          shortcut: 'Ctrl+up',
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopViewMenuAction.nextGroup,
                          label: l10n.menuViewNextGroup,
                          shortcut: 'Ctrl+down',
                        ),
                      ];
                    },
                  ),
                  DesktopMenuButton<_DesktopItemMenuAction>(
                    label: l10n.menuItem,
                    groupController: _topMenuGroupController,
                    controller: _topMenuControllers[_DesktopTopMenu.item]!,
                    constraints: const BoxConstraints(minWidth: 260),
                    textStyle: _kTopBarTextStyle,
                    onOpen: () => _handleTopMenuOpen(_DesktopTopMenu.item),
                    onClose: () => _handleTopMenuClose(_DesktopTopMenu.item),
                    onSelected: (action) {
                      final session = ref.read(vaultSessionProvider);
                      final item = session.itemById(session.selectedItemId);
                      if (item == null) return;
                      _handleDesktopItemAction(action, item);
                    },
                    itemBuilder: (menuContext) {
                      final session = ref.read(vaultSessionProvider);
                      final selectedItem =
                          session.itemById(session.selectedItemId);
                      final itemActive =
                          selectedItem != null && !selectedItem.isDeleted;
                      final copyableUsername = selectedItem?.copyableUsername;
                      final copyableEmail = selectedItem?.primaryEmail;
                      final copyablePassword = selectedItem?.primaryPassword;
                      final copyableUrl = selectedItem?.primaryUrl;
                      final parsedTotp = selectedItem == null
                          ? null
                          : _parseTotp(selectedItem);
                      final hasOtherVaults = selectedItem != null &&
                          session.unlockedVaults.values
                              .any((v) => v.summary.id != selectedItem.vaultId);
                      return [
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.duplicate,
                          label: l10n.menuItemDuplicate,
                          shortcut: 'Ctrl+D',
                          enabled: itemActive,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.archive,
                          label: selectedItem?.isArchived == true
                              ? l10n.menuItemUnarchive
                              : l10n.menuItemArchive,
                          shortcut: 'Shift+Backspace',
                          enabled: itemActive,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.trash,
                          label: l10n.menuItemTrash,
                          shortcut: 'Backspace',
                          enabled: itemActive,
                        ),
                        const DesktopMenuDivider(height: 12),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.copyUsername,
                          label: l10n.menuItemCopyUsername,
                          shortcut: 'Shift+Ctrl+U',
                          enabled: copyableUsername != null,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.copyEmail,
                          label: l10n.menuItemCopyEmail,
                          shortcut: 'Shift+Ctrl+E',
                          enabled: copyableEmail != null,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.copyPassword,
                          label: l10n.menuItemCopyPassword,
                          shortcut: 'Shift+Ctrl+P',
                          enabled: copyablePassword != null,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.togglePassword,
                          label: _revealSelectedPasswords
                              ? l10n.menuItemHidePassword
                              : l10n.menuItemShowPassword,
                          shortcut: 'Shift+Ctrl+H',
                          enabled: copyablePassword != null,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.copyUrl,
                          label: l10n.menuItemCopyUrl,
                          shortcut: 'Shift+Ctrl+R',
                          enabled: copyableUrl != null,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.copyOtp,
                          label: l10n.menuItemCopyOtp,
                          shortcut: 'Shift+Ctrl+T',
                          enabled: parsedTotp != null,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.launchUrl,
                          label: l10n.menuItemLaunchUrl,
                          shortcut: 'Shift+Ctrl+L',
                          enabled: copyableUrl != null,
                        ),
                        const DesktopMenuDivider(height: 12),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.changeCategory,
                          label: l10n.menuItemChangeCategory,
                          enabled: itemActive,
                        ),
                        _buildShortcutMenuItem(
                          menuContext,
                          value: _DesktopItemMenuAction.addToVault,
                          label: l10n.menuItemAddToVault,
                          enabled: itemActive && hasOtherVaults,
                        ),
                      ];
                    },
                  ),
                  DesktopMenuButton<String>(
                    label: l10n.menuTools,
                    groupController: _topMenuGroupController,
                    controller: _topMenuControllers[_DesktopTopMenu.tools]!,
                    textStyle: _kTopBarTextStyle,
                    onOpen: () => _handleTopMenuOpen(_DesktopTopMenu.tools),
                    onClose: () => _handleTopMenuClose(_DesktopTopMenu.tools),
                    onSelected: (v) {
                      if (v == 'gen') {
                        showPasswordGeneratorDialog(context);
                      } else if (v == 'totp') {
                        _openDesktopTotp(notifier);
                      } else if (v == 'breach') {
                        notifier.checkBreachesOnline();
                        notifier.selectItem(null);
                        setState(() {
                          _desktopEditorDraft = null;
                          _desktopEditorDirty = false;
                          _desktopView = _DesktopRightView.home;
                        });
                      } else if (v == 'webdav') {
                        final activeVault =
                            ref.read(vaultSessionProvider).activeUnlockedVault;
                        if (activeVault != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  WebDavConfigScreen(vault: activeVault),
                            ),
                          );
                        }
                      }
                    },
                    itemBuilder: (_) {
                      final activeVault =
                          ref.read(vaultSessionProvider).activeUnlockedVault;
                      return [
                        DesktopMenuItem(
                          value: 'gen',
                          child: Text(l10n.settingsPasswordGeneratorTitle),
                        ),
                        DesktopMenuItem(
                          value: 'totp',
                          child: Text(l10n.totpScreenTitle),
                        ),
                        DesktopMenuItem(
                          value: 'breach',
                          child: Text(l10n.menuToolsBreachCheck),
                        ),
                        if (activeVault != null)
                          DesktopMenuItem(
                            value: 'webdav',
                            child: Text(l10n.settingsWebDavConfig),
                          ),
                      ];
                    },
                  ),
                  DesktopMenuButton<String>(
                    label: l10n.menuHelp,
                    groupController: _topMenuGroupController,
                    controller: _topMenuControllers[_DesktopTopMenu.help]!,
                    textStyle: _kTopBarTextStyle,
                    onOpen: () => _handleTopMenuOpen(_DesktopTopMenu.help),
                    onClose: () => _handleTopMenuClose(_DesktopTopMenu.help),
                    onSelected: (v) {
                      if (v == 'diagnostics') {
                        showDiagnosticLogViewerDialog(context, ref);
                      } else if (v == 'feedback') {
                        showGitHubFeedbackDialog(context, ref);
                      } else if (v == 'check_update') {
                        showUpdateCheckDialog(context, ref);
                      } else if (v == 'about') {
                        _showAboutDialog();
                      }
                    },
                    itemBuilder: (_) => [
                      DesktopMenuItem(
                        value: 'diagnostics',
                        child: Text(l10n.menuHelpDiagnostics),
                      ),
                      DesktopMenuItem(
                        value: 'feedback',
                        child: Text(l10n.menuHelpFeedback),
                      ),
                      DesktopMenuItem(
                        value: 'check_update',
                        child: Text(l10n.menuHelpCheckUpdate),
                      ),
                      const DesktopMenuDivider(height: 12),
                      DesktopMenuItem(
                        value: 'about',
                        child: Text(l10n.menuHelpAbout),
                      ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      textStyle: _kTopBarTextStyle,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(VaultThemeTokens.radiusMd),
                      ),
                    ),
                    onPressed: () => showNewItemCategoryPicker(
                      context,
                      onSelected: (selection) async {
                        if (!await _confirmDiscardDesktopEditor() || !mounted) {
                          return;
                        }
                        setState(() {
                          _editorRevision++;
                          _desktopEditorDirty = false;
                          _desktopEditorDraft =
                              _DesktopEditorDraft.fromSelection(selection);
                          _desktopView = _DesktopRightView.home;
                        });
                      },
                    ),
                    icon: const Icon(LucideIcons.plus, size: 15.5),
                    label: Text(l10n.actionNewItem),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      textStyle: _kTopBarTextStyle,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(VaultThemeTokens.radiusMd),
                      ),
                    ),
                    onPressed: () => showPasswordGeneratorDialog(context),
                    icon: const Icon(LucideIcons.keyRound, size: 15),
                    label: Text(l10n.homeToolbarGeneratePwd),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: l10n.homeToolbarLockTooltip,
                    icon: const Icon(LucideIcons.lock, size: 17),
                    onPressed: notifier.lockAll,
                  ),
                  IconButton(
                    tooltip: l10n.settingsTitleSync,
                    icon: const Icon(LucideIcons.settings, size: 17.5),
                    onPressed: () => showSettingsDialog(context),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 226,
                  child: SidebarNav(
                    isHomeSelected: _desktopView == _DesktopRightView.home &&
                        filterKind == BrowseFilterKind.all,
                    onSelectHome: () async {
                      if (!await _confirmDiscardDesktopEditor() || !mounted) {
                        return;
                      }
                      notifier.selectItem(null);
                      setState(() {
                        _desktopEditorDraft = null;
                        _desktopEditorDirty = false;
                        _desktopView = _DesktopRightView.home;
                      });
                    },
                    onSelectFilter: (filter) async {
                      if (!await _confirmDiscardDesktopEditor() || !mounted) {
                        return;
                      }
                      notifier.setFilter(filter);
                      notifier.selectItem(null);
                      setState(() {
                        _desktopEditorDraft = null;
                        _desktopEditorDirty = false;
                        _desktopView = _DesktopRightView.home;
                      });
                    },
                    onOpenTotp: () => _openDesktopTotp(notifier),
                    onCreateVault: _showCreateVaultDialog,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppTheme.borderColor(context),
                ),
                SizedBox(
                  width: 300,
                  child: ItemListPane(
                    keyboardNavigationEnabled: _desktopEditorDraft == null &&
                        (_openTopMenu == null || !_topMenuGroupController.isOpen),
                    onItemTap: (item) async {
                      if (!await _confirmDiscardDesktopEditor() || !mounted) {
                        return;
                      }
                      notifier.selectItem(item.id);
                      setState(() {
                        _desktopEditorDraft = null;
                        _desktopEditorDirty = false;
                        _desktopView = _DesktopRightView.home;
                      });
                    },
                    onClearFilter: () {
                      if (_desktopView == _DesktopRightView.totp) {
                        setState(() => _desktopView = _DesktopRightView.home);
                      }
                    },
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppTheme.borderColor(context),
                ),
                Expanded(child: rightPane),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    VaultSessionNotifier notifier,
  ) {
    final l10n = context.l10n;
    final currentPage = IndexedStack(
      index: _mobileTabIndex.clamp(0, 3),
      children: [
        Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: l10n.homeToolbarNavTooltip,
              icon: const Icon(LucideIcons.menu, size: 20),
              onPressed: () => _mobileScaffoldKey.currentState?.openDrawer(),
            ),
            title: Text(l10n.sidebarHome),
            actions: [
              IconButton(
                tooltip: l10n.settingsPasswordGeneratorTitle,
                icon: const Icon(LucideIcons.keyRound, size: 19),
                onPressed: () => showPasswordGeneratorDialog(context),
              ),
              IconButton(
                tooltip: l10n.homeToolbarLockTooltip,
                icon: const Icon(LucideIcons.lock, size: 19),
                onPressed: notifier.lockAll,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            onPressed: () => showNewItemCategoryPicker(context),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: Text(l10n.actionNewItem),
          ),
          body: DashboardPane(
            showHeader: false,
            onSelectAuditFilter: (auditType) {
              notifier.setFilter(
                BrowseFilter(
                  kind: BrowseFilterKind.audit,
                  auditType: auditType,
                ),
              );
              setState(() => _mobileTabIndex = 1);
            },
            onOpenTotp: () => setState(() => _mobileTabIndex = 2),
          ),
        ),
        BrowseScreen(
          onOpenDrawer: () => _mobileScaffoldKey.currentState?.openDrawer(),
        ),
        const TotpScreen(),
        const SettingsScreen(),
      ],
    );

    return Scaffold(
      key: _mobileScaffoldKey,
      drawer: Drawer(
        child: SafeArea(
          child: SidebarNav(
            isHomeSelected: _mobileTabIndex == 0,
            onSelectHome: () {
              Navigator.pop(context);
              setState(() => _mobileTabIndex = 0);
            },
            onSelectFilter: (filter) {
              Navigator.pop(context);
              notifier.setFilter(filter);
              setState(() => _mobileTabIndex = 1);
            },
            onOpenTotp: () {
              Navigator.pop(context);
              setState(() => _mobileTabIndex = 2);
            },
            onCreateVault: () {
              Navigator.pop(context);
              _showCreateVaultDialog();
            },
          ),
        ),
      ),
      body: Column(
        children: [
          const _ClipboardBanner(),
          Expanded(child: currentPage),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _mobileTabIndex,
        onDestinationSelected: (i) => setState(() => _mobileTabIndex = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(LucideIcons.house),
            selectedIcon: const Icon(LucideIcons.house),
            label: l10n.sidebarHome,
          ),
          NavigationDestination(
            icon: const Icon(LucideIcons.folderOpen),
            selectedIcon: const Icon(LucideIcons.folderOpen),
            label: l10n.homeTabItems,
          ),
          NavigationDestination(
            icon: const Icon(LucideIcons.shieldCheck),
            selectedIcon: const Icon(LucideIcons.shieldCheck),
            label: l10n.homeTabTotp,
          ),
          NavigationDestination(
            icon: const Icon(LucideIcons.settings),
            selectedIcon: const Icon(LucideIcons.settings),
            label: l10n.settingsTitle,
          ),
        ],
      ),
    );
  }
}

class _CreateVaultDialog extends StatefulWidget {
  const _CreateVaultDialog();

  @override
  State<_CreateVaultDialog> createState() => _CreateVaultDialogState();
}

class _CreateVaultDialogState extends State<_CreateVaultDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _pwdCtrl = TextEditingController();

  @override
  void dispose() {
    _pwdCtrl.clear();
    _nameCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.settingsCreateVaultTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(labelText: l10n.homeCreateVaultHint),
          ),
          const SizedBox(height: 12),
          EnglishImeGuard(
            child: TextField(
              controller: _pwdCtrl,
              obscureText: true,
              decoration:
                  InputDecoration(labelText: l10n.settingsMasterPwdMin8),
            ),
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
            (name: _nameCtrl.text, password: _pwdCtrl.text),
          ),
          child: Text(l10n.actionCreate),
        ),
      ],
    );
  }
}

class _ClipboardBanner extends ConsumerWidget {
  const _ClipboardBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seconds = ref.watch(
      vaultSessionProvider.select((s) => s.clipboardCountdown),
    );
    if (seconds <= 0) return const SizedBox.shrink();
    final tokens = context.vpTokens;
    return Container(
      decoration: BoxDecoration(
        color: tokens.infoBg,
        border: Border(
          bottom: BorderSide(
            color: tokens.info.withValues(alpha: tokens.isDark ? 0.35 : 0.22),
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              Icon(LucideIcons.timer, size: 15, color: tokens.info),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.homeClipboardBanner(seconds),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: tokens.info,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
