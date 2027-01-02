import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/app_info.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../core/ipc/browser_extension_registrar.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/storage/vault_repository.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/diagnostic_log_dialog.dart';
import '../widgets/english_ime_guard.dart';
import '../widgets/import_export_dialogs.dart';
import '../widgets/sidebar_nav.dart';
import '../widgets/update_check_dialog.dart';
import '../widgets/vp_components.dart';
import '../widgets/webdav_restore_dialog.dart';
import 'password_generator_screen.dart';
import 'webdav_config_screen.dart';

enum _SettingsSection {
  securityAndAutofill(LucideIcons.shieldCheck, AppTheme.brandBlue),
  vaults(LucideIcons.folderKey, Color(0xFF0284C7)),
  browserIpc(LucideIcons.puzzle, Color(0xFF7C3AED)),
  backupAndMigration(LucideIcons.refreshCw, AppTheme.brandEmerald),
  appearanceAndAbout(LucideIcons.palette, AppTheme.brandAmber);

  const _SettingsSection(this.icon, this.accentColor);
  final IconData icon;
  final Color accentColor;

  String localizedTitle(AppLocalizations l10n) => switch (this) {
        _SettingsSection.securityAndAutofill => l10n.settingsSectionSecurity,
        _SettingsSection.vaults => l10n.settingsSectionVaults,
        _SettingsSection.browserIpc => l10n.settingsSectionBrowserIpc,
        _SettingsSection.backupAndMigration => l10n.settingsSectionBackup,
        _SettingsSection.appearanceAndAbout => l10n.settingsSectionAppearance,
      };
}

Future<void> showSettingsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 620),
        child: const SettingsScreen(isDialog: true),
      ),
    ),
  );
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.isDialog = false,
  });

  final bool isDialog;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _autofillEnabled = false;
  bool _nmhAvailable = false;
  bool _syncing = false;
  Future<String>? _backingFuture;
  String? _backingVaultId;
  bool? _backingBiometricEnabled;
  _SettingsSection _selectedSection = _SettingsSection.securityAndAutofill;

  Future<String> _getBackingFuture(
    VaultSessionNotifier notifier,
    VaultSummary summary,
  ) {
    if (_backingFuture == null ||
        _backingVaultId != summary.id ||
        _backingBiometricEnabled != summary.biometricEnabled) {
      _backingVaultId = summary.id;
      _backingBiometricEnabled = summary.biometricEnabled;
      _backingFuture = notifier.getVaultBiometricBacking(summary.id);
    }
    return _backingFuture!;
  }

  @override
  void initState() {
    super.initState();
    _refreshAutofillStatus();
    Future.microtask(_refreshNmhStatus);
  }

  void _refreshNmhStatus() {
    if (!mounted) return;
    final available =
        BrowserExtensionRegistrar.resolveNmhExecutablePath() != null;
    if (available != _nmhAvailable) {
      setState(() => _nmhAvailable = available);
    }
  }

  Future<void> _refreshAutofillStatus() async {
    final enabled = await PlatformBridge.isAutofillServiceEnabled();
    if (mounted) setState(() => _autofillEnabled = enabled);
  }

  Future<void> _createNewVaultDialog() async {
    final nameCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final l10n = ctx.l10n;
          return AlertDialog(
            title: Text(l10n.settingsCreateVaultTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.settingsCreateVaultNameHint,
                  ),
                ),
                const SizedBox(height: 12),
                EnglishImeGuard(
                  child: TextField(
                    controller: pwdCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: l10n.settingsMasterPwdMin8,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.actionCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.actionCreate),
              ),
            ],
          );
        },
      );
      if (ok == true && mounted) {
        final name = nameCtrl.text;
        final pwd = pwdCtrl.text;
        if (pwd.length >= 8) {
          final err = await ref
              .read(vaultSessionProvider.notifier)
              .createAdditionalVault(
                name: name,
                masterPassword: pwd,
              );
          if (err != null && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(err)),
            );
          }
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.settingsMasterPwdMin8Error)),
          );
        }
      }
    } finally {
      pwdCtrl.clear();
      nameCtrl.dispose();
      pwdCtrl.dispose();
    }
  }

  Future<void> _changeMasterPasswordDialog(UnlockedVault vault) async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final l10n = ctx.l10n;
          return AlertDialog(
            title: Text(
              l10n.settingsChangeMasterPasswordTitle(vault.summary.name),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                EnglishImeGuard(
                  child: TextField(
                    controller: oldCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: l10n.settingsCurrentMasterPassword,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                EnglishImeGuard(
                  child: TextField(
                    controller: newCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: l10n.settingsNewMasterPassword,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                EnglishImeGuard(
                  child: TextField(
                    controller: confirmCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: l10n.settingsConfirmNewMasterPassword,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.actionCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.settingsConfirmChange),
              ),
            ],
          );
        },
      );
      if (ok != true || !mounted) return;
      final l10n = context.l10n;
      final oldPwd = oldCtrl.text;
      final newPwd = newCtrl.text;
      final confirmPwd = confirmCtrl.text;
      if (newPwd.length < 8 || newPwd != confirmPwd) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsNewPasswordMismatchError)),
        );
        return;
      }
      final err =
          await ref.read(vaultSessionProvider.notifier).changeMasterPassword(
                vault: vault,
                currentPassword: oldPwd,
                newPassword: newPwd,
              );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? l10n.settingsMasterPasswordUpdated)),
      );
    } finally {
      oldCtrl.clear();
      newCtrl.clear();
      confirmCtrl.clear();
      oldCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _setupQuickPinDialog(UnlockedVault vault) async {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    var obscurePin = true;
    var obscureConfirm = true;
    String? errMsg;
    var saving = false;

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => Consumer(
          builder: (ctx, dlgRef, _) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              final l10n = ctx.l10n;
              Future<void> submit() async {
                if (saving) return;
                final pin = pinCtrl.text;
                final confirm = confirmCtrl.text;
                if (!VaultRepository.isValidQuickPin(pin)) {
                  setDialogState(() => errMsg = l10n.settingsQuickPinLengthError);
                  return;
                }
                if (pin != confirm) {
                  setDialogState(
                    () => errMsg = l10n.settingsQuickPinMismatchError,
                  );
                  return;
                }
                setDialogState(() {
                  saving = true;
                  errMsg = null;
                });
                final err = await dlgRef
                    .read(vaultSessionProvider.notifier)
                    .enableQuickPin(vault, pin);
                if (!ctx.mounted) return;
                if (err == null) {
                  Navigator.pop(ctx, true);
                } else {
                  setDialogState(() {
                    saving = false;
                    errMsg = err;
                  });
                }
              }

              return AlertDialog(
              title: Text(
                vault.summary.pinEnabled
                    ? l10n.settingsQuickPinChangeTitle
                    : l10n.settingsQuickPinSetupTitle,
              ),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EnglishImeGuard(
                      activeOnMount: true,
                      child: TextField(
                        controller: pinCtrl,
                        obscureText: obscurePin,
                        autofocus: true,
                        enabled: !saving,
                        decoration: InputDecoration(
                          labelText: l10n.settingsQuickPinInputLabel,
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePin
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setDialogState(() => obscurePin = !obscurePin),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    EnglishImeGuard(
                      child: TextField(
                        controller: confirmCtrl,
                        obscureText: obscureConfirm,
                        enabled: !saving,
                        onSubmitted: (_) => submit(),
                        decoration: InputDecoration(
                          labelText: l10n.settingsQuickPinConfirmLabel,
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setDialogState(
                              () => obscureConfirm = !obscureConfirm,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (errMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errMsg!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx, false),
                  child: Text(l10n.actionCancel),
                ),
                FilledButton(
                  onPressed: saving ? null : submit,
                  child: Text(saving ? l10n.actionSaving : l10n.actionConfirm),
                ),
              ],
            );
            },
          ),
        ),
      );
      if (ok == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsQuickPinSavedToast)),
        );
      }
    } finally {
      pinCtrl.clear();
      confirmCtrl.clear();
      pinCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _renameVaultDialog(UnlockedVault vault) async {
    final ctrl = TextEditingController(text: vault.summary.name);
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final l10n = ctx.l10n;
          return AlertDialog(
            title: Text(l10n.settingsRenameVaultTitle),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.settingsRenameVaultLabel,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.actionCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.actionSave),
              ),
            ],
          );
        },
      );
      if (ok != true || !mounted) return;
      final l10n = context.l10n;
      final newName = ctrl.text.trim();
      if (newName.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsVaultNameEmptyError)),
        );
        return;
      }
      await ref.read(vaultSessionProvider.notifier).renameVault(vault, newName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsVaultRenamedToast(newName))),
        );
      }
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _registerBrowserHostDialog() async {
    final existingIds =
        await BrowserExtensionRegistrar.readRegisteredChromeExtensionIds();
    if (!mounted) return;
    final ctrl = TextEditingController(text: existingIds.join(', '));
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final l10n = ctx.l10n;
          return AlertDialog(
            title: Text(l10n.settingsNmhDialogTitle),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.settingsNmhDialogDesc),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrl,
                    decoration: InputDecoration(
                      labelText: l10n.settingsNmhDialogFieldLabel,
                      hintText: l10n.settingsNmhDialogFieldHint,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.actionCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.settingsNmhDialogSubmit),
              ),
            ],
          );
        },
      );
      if (ok != true || !mounted) return;
      final res = await ref
          .read(vaultSessionProvider.notifier)
          .registerBrowserExtensions(ctrl.text);
      if (!mounted) return;
      _refreshNmhStatus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message)),
      );
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _deleteVaultDialog(
    VaultSummary summary,
    UnlockedVault? unlockedVault,
  ) async {
    final confirmCtrl = TextEditingController();
    String? errMsg;
    var verifying = false;
    final needMasterPwd = unlockedVault != null;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => Consumer(
          builder: (ctx, dlgRef, _) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              final l10n = ctx.l10n;
              Future<void> submit() async {
                if (verifying) return;
                final input = confirmCtrl.text;
                if (needMasterPwd) {
                  if (input.isEmpty) {
                    setDialogState(
                      () => errMsg = l10n.settingsDeleteVaultEnterPwdRequired,
                    );
                    return;
                  }
                  setDialogState(() {
                    verifying = true;
                    errMsg = null;
                  });
                  final ok = await dlgRef
                      .read(vaultSessionProvider.notifier)
                      .verifyMasterPassword(unlockedVault, input);
                  if (!ctx.mounted) return;
                  if (!ok) {
                    setDialogState(() {
                      verifying = false;
                      errMsg = l10n.settingsDeleteVaultVerifyFailed;
                    });
                    return;
                  }
                  Navigator.pop(ctx, true);
                } else {
                  if (input.trim() != summary.name) {
                    setDialogState(
                      () => errMsg =
                          l10n.settingsDeleteVaultNameRequired(summary.name),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                }
              }

              return AlertDialog(
              title: Text(l10n.settingsDeleteVaultTitle(summary.name)),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.settingsDeleteVaultWarning,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (needMasterPwd)
                      EnglishImeGuard(
                        activeOnMount: true,
                        child: TextField(
                          controller: confirmCtrl,
                          obscureText: true,
                          autofocus: true,
                          enabled: !verifying,
                          onSubmitted: (_) => submit(),
                          decoration: InputDecoration(
                            labelText: l10n.settingsDeleteVaultEnterPwd,
                          ),
                        ),
                      )
                    else
                      TextField(
                        controller: confirmCtrl,
                        obscureText: false,
                        autofocus: true,
                        enabled: !verifying,
                        onSubmitted: (_) => submit(),
                        decoration: InputDecoration(
                          labelText:
                              l10n.settingsDeleteVaultEnterName(summary.name),
                        ),
                      ),
                    if (errMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errMsg!,
                        style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: verifying ? null : () => Navigator.pop(ctx, false),
                  child: Text(l10n.actionCancel),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                    foregroundColor: Theme.of(ctx).colorScheme.onError,
                  ),
                  onPressed: verifying ? null : submit,
                  child: Text(
                    verifying
                        ? l10n.settingsDeleteVaultVerifying
                        : l10n.settingsDeleteVaultConfirm,
                  ),
                ),
              ],
            );
            },
          ),
        ),
      );
      if (confirmed == true && mounted) {
        await ref.read(vaultSessionProvider.notifier).deleteVault(summary);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.settingsVaultDeletedToast(summary.name)),
            ),
          );
        }
      }
    } finally {
      confirmCtrl.clear();
      confirmCtrl.dispose();
    }
  }

  String _backingSubtitle(
    AppLocalizations l10n,
    String backing,
    bool enabled,
  ) {
    if (!enabled) {
      return PlatformBridge.isAndroid
          ? l10n.settingsBackingDisabledAndroid
          : l10n.settingsBackingDisabledDesktop;
    }
    return switch (backing) {
      'strongbox' => l10n.settingsBackingStrongbox,
      'tee' => l10n.settingsBackingTee,
      'tpm_cng' => l10n.settingsBackingTpmCng,
      'software_cng' => l10n.settingsBackingSoftwareCng,
      'legacy' => l10n.settingsBackingLegacy,
      _ => l10n.settingsBackingDefault,
    };
  }

  Future<void> _syncNow(
    VaultSessionNotifier vaultNotifier,
    UnlockedVault activeVault,
  ) async {
    setState(() => _syncing = true);
    try {
      final res = await vaultNotifier.syncVaultWithWebDav(activeVault);
      if (!mounted) return;
      final l10n = context.l10n;
      final attText =
          (res.downloadedAttachments > 0 || res.uploadedAttachments > 0)
              ? l10n.settingsSyncAttachmentDelta(
                  res.downloadedAttachments,
                  res.uploadedAttachments,
                )
              : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.settingsSyncResult(
              res.incrementalUsed
                  ? l10n.settingsSyncIncrementalDone
                  : l10n.settingsSyncDone,
              res.downloadedItems,
              res.uploadedItems,
              attText,
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.settingsSyncFailed('$e')),
        ),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Widget _buildSubGroupHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }

  String _updateCheckSubtitle(
    AppLocalizations l10n,
    UpdateCheckState updateState,
  ) {
    return switch (updateState.status) {
      UpdateCheckStatus.checking => l10n.settingsCheckUpdateChecking,
      UpdateCheckStatus.updateAvailable => l10n.settingsCheckUpdateAvailable(
          updateState.result?.latestVersion ?? '',
        ),
      UpdateCheckStatus.upToDate => l10n.settingsCheckUpdateUpToDate(
          updateState.result?.currentVersion ?? AppInfo.version,
        ),
      UpdateCheckStatus.error => localizeUpdateError(
          l10n,
          updateState.errorKind,
          updateState.errorStatusCode,
        ),
      UpdateCheckStatus.idle =>
        l10n.settingsCheckUpdateSubtitle(AppInfo.version),
    };
  }

  Widget _buildUpdateCheckTrailing(
    BuildContext context,
    AppLocalizations l10n,
    UpdateCheckState updateState, {
    required bool isDesktop,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final chevron = isDesktop
        ? Icon(
            LucideIcons.chevronRight,
            size: 16,
            color: colorScheme.onSurfaceVariant,
          )
        : const Icon(Icons.chevron_right_rounded);

    switch (updateState.status) {
      case UpdateCheckStatus.checking:
        return const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case UpdateCheckStatus.updateAvailable:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.brandEmerald.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppTheme.brandEmerald.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                l10n.settingsCheckUpdateBadgeNew,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.brandEmerald,
                ),
              ),
            ),
            const SizedBox(width: 6),
            chevron,
          ],
        );
      case UpdateCheckStatus.error:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.settingsCheckUpdateActionRetry,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colorScheme.error,
              ),
            ),
            const SizedBox(width: 4),
            chevron,
          ],
        );
      case UpdateCheckStatus.idle:
      case UpdateCheckStatus.upToDate:
        return chevron;
    }
  }

  Widget _buildDialogLayout(
    BuildContext context, {
    required VaultSessionState session,
    required AppSettingsState settings,
    required SettingsNotifier settingsNotifier,
    required VaultSessionNotifier vaultNotifier,
    required UnlockedVault? activeVault,
    required UpdateCheckState updateState,
  }) {
    final l10n = context.l10n;
    final visibleSections = <_SettingsSection>[
      _SettingsSection.securityAndAutofill,
      _SettingsSection.vaults,
      if (PlatformBridge.isWindows) _SettingsSection.browserIpc,
      if (activeVault != null) _SettingsSection.backupAndMigration,
      _SettingsSection.appearanceAndAbout,
    ];
    final activeSection = visibleSections.contains(_selectedSection)
        ? _selectedSection
        : visibleSections.first;
    final borderColor = AppTheme.borderColor(context);
    final sidebarBg = AppTheme.sidebarBg(context);
    final canvasBg = AppTheme.canvasBg(context);
    final colorScheme = Theme.of(context).colorScheme;

    List<Widget> buildSectionBody() {
      switch (activeSection) {
        case _SettingsSection.securityAndAutofill:
          return [
            if (PlatformBridge.isWindows || PlatformBridge.isAndroid)
              _buildSubGroupHeader(context, l10n.settingsGroupDesktopRuntime),
            if (PlatformBridge.isAndroid)
              _SettingsActionCard(
                title: l10n.settingsAndroidAutofillTitle,
                subtitle: _autofillEnabled
                    ? l10n.settingsAndroidAutofillEnabled
                    : l10n.settingsAndroidAutofillDisabled,
                trailing: TextButton(
                  onPressed: () async {
                    final opened =
                        await PlatformBridge.requestEnableAutofillService();
                    if (!opened && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(context.l10n.settingsAutofillOpenFailed),
                        ),
                      );
                    }
                    await Future<void>.delayed(const Duration(seconds: 1));
                    _refreshAutofillStatus();
                  },
                  child: Text(
                    _autofillEnabled
                        ? l10n.settingsAndroidAutofillRefresh
                        : l10n.settingsAndroidAutofillGoEnable,
                  ),
                ),
              ),
            if (PlatformBridge.isWindows) ...[
              _SettingsSwitchCard(
                title: l10n.settingsLaunchAtStartup,
                subtitle: l10n.settingsLaunchAtStartupSubtitle,
                value: settings.launchAtStartup,
                onChanged: (v) async {
                  final ok = await settingsNotifier.setLaunchAtStartup(v);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.settingsLaunchAtStartupFailed),
                      ),
                    );
                  }
                },
              ),
              _SettingsSwitchCard(
                title: l10n.settingsMinimizeToTray,
                subtitle: l10n.settingsMinimizeToTraySubtitle,
                value: settings.minimizeToTrayOnClose,
                onChanged: settingsNotifier.setMinimizeToTrayOnClose,
              ),
              _SettingsSwitchCard(
                title: l10n.settingsGlobalHotkey,
                subtitle: l10n.settingsGlobalHotkeySubtitle,
                value: settings.enableGlobalAssistantHotkey,
                onChanged: (v) async {
                  final ok = await settingsNotifier
                      .setEnableGlobalAssistantHotkey(v);
                  if (!ok && v && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.settingsGlobalHotkeyFailed),
                      ),
                    );
                  }
                },
              ),
              _SettingsActionCard(
                title: l10n.settingsOpenFloatingAssistant,
                subtitle: l10n.settingsOpenFloatingAssistantSubtitle,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  vaultNotifier.openAssistantMode();
                },
              ),
            ],
            _buildSubGroupHeader(context, l10n.settingsGroupSecurityLock),
            if (PlatformBridge.isWindows)
              _SettingsSwitchCard(
                title: l10n.settingsLockOnSystemLock,
                subtitle: l10n.settingsLockOnSystemLockSubtitle,
                value: settings.lockOnSystemLock,
                onChanged: settingsNotifier.setLockOnSystemLock,
              ),
            if (PlatformBridge.isAndroid || PlatformBridge.isWindows)
              _SettingsSwitchCard(
                title: PlatformBridge.isAndroid
                    ? l10n.settingsFlagSecureAndroid
                    : l10n.settingsFlagSecureWindows,
                subtitle: PlatformBridge.isAndroid
                    ? l10n.settingsFlagSecureAndroidSubtitle
                    : l10n.settingsFlagSecureWindowsSubtitle,
                value: settings.flagSecure,
                onChanged: settingsNotifier.setFlagSecure,
              ),
            _SettingsSwitchCard(
              title: l10n.settingsRequireMasterOnStart,
              subtitle: l10n.settingsRequireMasterOnStartSubtitle,
              value: settings.requireMasterPasswordOnAppStart,
              onChanged: settingsNotifier.setRequireMasterPasswordOnAppStart,
            ),
            _SettingsActionCard(
              title: l10n.settingsAutoLockTitle,
              trailing: VpDropdownBox<int>(
                value: settings.autoLockMinutes,
                items: [
                  DropdownMenuItem(
                    value: 1,
                    child: Text(l10n.settingsMinutesCount(1)),
                  ),
                  DropdownMenuItem(
                    value: 5,
                    child: Text(l10n.settingsMinutesCount(5)),
                  ),
                  DropdownMenuItem(
                    value: 15,
                    child: Text(l10n.settingsMinutesCount(15)),
                  ),
                  DropdownMenuItem(value: 0, child: Text(l10n.settingsNever)),
                ],
                onChanged: (v) {
                  if (v != null) settingsNotifier.setAutoLockMinutes(v);
                },
              ),
            ),
            _SettingsActionCard(
              title: l10n.settingsClipboardClearTitle,
              trailing: VpDropdownBox<int>(
                value: settings.clipboardClearSeconds,
                items: [
                  DropdownMenuItem(
                    value: 15,
                    child: Text(l10n.settingsSecondsCount(15)),
                  ),
                  DropdownMenuItem(
                    value: 30,
                    child: Text(l10n.settingsSecondsCount(30)),
                  ),
                  DropdownMenuItem(
                    value: 60,
                    child: Text(l10n.settingsSecondsCount(60)),
                  ),
                  DropdownMenuItem(
                    value: 0,
                    child: Text(l10n.settingsSwitchOff),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    settingsNotifier.setClipboardClearSeconds(v);
                  }
                },
              ),
            ),
          ];

        case _SettingsSection.vaults:
          return [
            if (activeVault != null) ...[
              _buildSubGroupHeader(
                context,
                l10n.settingsCurrentVault(activeVault.summary.name),
              ),
              FutureBuilder<String>(
                future: _getBackingFuture(vaultNotifier, activeVault.summary),
                builder: (ctx, snap) => _SettingsSwitchCard(
                  title: PlatformBridge.isDesktop
                      ? l10n.settingsBiometricDesktopTitle
                      : l10n.settingsBiometricMobileTitle,
                  subtitle: _backingSubtitle(
                    l10n,
                    snap.data ?? 'none',
                    activeVault.summary.biometricEnabled,
                  ),
                  value: activeVault.summary.biometricEnabled,
                  onChanged: (v) async {
                    final err =
                        await vaultNotifier.toggleBiometric(activeVault, v);
                    if (err != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(err)),
                      );
                    }
                  },
                ),
              ),
              _SettingsSwitchCard(
                title: l10n.settingsQuickPinTitle,
                subtitle: activeVault.summary.pinEnabled
                    ? l10n.settingsQuickPinEnabledSubtitle
                    : l10n.settingsQuickPinDisabledSubtitle,
                value: activeVault.summary.pinEnabled,
                onChanged: (v) async {
                  if (v) {
                    await _setupQuickPinDialog(activeVault);
                  } else {
                    await vaultNotifier.disableQuickPin(activeVault);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(l10n.settingsQuickPinDisabledToast),
                        ),
                      );
                    }
                  }
                },
              ),
              if (activeVault.summary.pinEnabled)
                _SettingsActionCard(
                  title: l10n.settingsQuickPinChange,
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => _setupQuickPinDialog(activeVault),
                ),
              _SettingsActionCard(
                title: l10n.settingsChangeMasterPassword,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => _changeMasterPasswordDialog(activeVault),
              ),
              _SettingsActionCard(
                title: l10n.settingsWebDavConfig,
                subtitle: activeVault.summary.lastSyncedAt == null
                    ? l10n.settingsWebDavNeverSynced
                    : l10n.settingsWebDavLastSynced(
                        '${activeVault.summary.lastSyncedAt!.toLocal()}',
                      ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WebDavConfigScreen(vault: activeVault),
                  ),
                ),
              ),
              if (activeVault.summary.webDavEnabled)
                _SettingsActionCard(
                  title: l10n.settingsSyncNow,
                  trailing: _syncing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.sync_rounded,
                          color: colorScheme.onSurfaceVariant,
                        ),
                  onTap: _syncing
                      ? null
                      : () => _syncNow(vaultNotifier, activeVault),
                ),
              _SettingsActionCard(
                title: l10n.settingsCreateVaultMulti,
                trailing: Icon(
                  Icons.add_box_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: _createNewVaultDialog,
              ),
              _SettingsActionCard(
                title: l10n.settingsRestoreFromWebDav,
                trailing: Icon(
                  Icons.cloud_download_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => showRestoreFromWebDavDialog(context, ref),
              ),
              _SettingsActionCard(
                title: l10n.onboardingRestoreVpxBtn,
                trailing: Icon(
                  Icons.restore_page_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => showRestoreFromLocalVpxDialog(context, ref),
              ),
            ],
            if (session.vaults.isNotEmpty) ...[
              _buildSubGroupHeader(
                context,
                l10n.settingsAllVaults(session.vaults.length),
              ),
              ...session.vaults.map((v) {
                final unlocked = session.unlockedVaults[v.id];
                final isUnlocked = unlocked != null;
                final statusText = isUnlocked
                    ? l10n.settingsVaultUnlockedStatus(
                        unlocked.data.items.where((i) => !i.isDeleted).length,
                      )
                    : l10n.settingsVaultLockedStatus;
                return _SettingsActionCard(
                  leading: Icon(
                    isUnlocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                    color: isUnlocked ? colorScheme.primary : null,
                  ),
                  title: v.name,
                  subtitle: '$statusText${v.webDavEnabled ? ' · WebDAV' : ''}',
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      if (!isUnlocked)
                        IconButton(
                          tooltip: l10n.settingsVaultUnlockTooltip,
                          icon: const Icon(Icons.key_rounded),
                          onPressed: () =>
                              showUnlockVaultDialog(context, ref, v),
                        )
                      else ...[
                        IconButton(
                          tooltip: l10n.settingsVaultSetPrimaryTooltip,
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          onPressed: () => vaultNotifier.selectVault(v.id),
                        ),
                        IconButton(
                          tooltip: l10n.settingsVaultRenameTooltip,
                          icon: const Icon(Icons.drive_file_rename_outline),
                          onPressed: () => _renameVaultDialog(unlocked),
                        ),
                      ],
                      IconButton(
                        tooltip: l10n.settingsVaultDeleteTooltip,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: colorScheme.error,
                        ),
                        onPressed: () => _deleteVaultDialog(v, unlocked),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ];

        case _SettingsSection.browserIpc:
          return [
            _buildSubGroupHeader(context, l10n.settingsNmhGroup),
            _SettingsActionCard(
              title: l10n.settingsNmhTitle,
              subtitle:
                  _nmhAvailable ? l10n.settingsNmhReady : l10n.settingsNmhMissing,
              trailing: FilledButton.tonal(
                onPressed: _registerBrowserHostDialog,
                child: Text(l10n.settingsNmhButton),
              ),
            ),
            _buildSubGroupHeader(context, l10n.settingsPairedBrowsersGroup),
            if (session.pairedBrowsers.isEmpty)
              _SettingsActionCard(
                leading: const Icon(Icons.link_off_rounded),
                title: l10n.settingsNoPairedBrowsers,
                subtitle: l10n.settingsNoPairedBrowsersSubtitle,
              )
            else
              ...session.pairedBrowsers.map(
                (client) => _SettingsActionCard(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: client.clientName,
                  subtitle: client.origin.isNotEmpty
                      ? client.origin
                      : 'ID: ${client.clientId}',
                  trailing: TextButton(
                    onPressed: () =>
                        vaultNotifier.revokePairedBrowser(client.clientId),
                    child: Text(
                      l10n.settingsRevokeAuth,
                      style: TextStyle(color: colorScheme.error),
                    ),
                  ),
                ),
              ),
          ];

        case _SettingsSection.backupAndMigration:
          return [
            _buildSubGroupHeader(context, l10n.settingsImportExportGroup),
            _SettingsActionCard(
              leading: const Icon(Icons.file_upload_outlined),
              title: l10n.settingsImportPasswords,
              subtitle: l10n.settingsImportPasswordsSubtitle,
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => showImportPasswordFileFlow(context, ref),
            ),
            if (activeVault != null)
              _SettingsActionCard(
                leading: const Icon(Icons.file_download_outlined),
                title: l10n.settingsExportPasswords,
                subtitle: l10n.settingsExportPasswordsSubtitle,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => showExportVaultFlow(context, ref, activeVault),
              ),
            _SettingsActionCard(
              leading: const Icon(Icons.restore_page_outlined),
              title: l10n.onboardingRestoreVpxBtn,
              subtitle: l10n.onboardingPickVpxTitle,
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => showRestoreFromLocalVpxDialog(context, ref),
            ),
          ];

        case _SettingsSection.appearanceAndAbout:
          return [
            _buildSubGroupHeader(context, l10n.settingsGroupAppearanceTools),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.sun, size: 17),
              title: l10n.settingsThemeTitle,
              trailing: VpDropdownBox<ThemeMode>(
                value: settings.themeMode,
                items: [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text(l10n.settingsThemeSystem),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text(l10n.settingsThemeLight),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text(l10n.settingsThemeDark),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) settingsNotifier.setThemeMode(v);
                },
              ),
            ),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.palette, size: 17),
              title: l10n.settingsAccentTitle,
              trailing: _AccentPresetPicker(
                selected: settings.accentPreset,
                onSelected: settingsNotifier.setAccentPreset,
              ),
            ),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.languages, size: 17),
              title: l10n.settingsLanguage,
              subtitle: l10n.settingsLanguageSubtitle,
              trailing: VpDropdownBox<AppLanguage>(
                value: settings.language,
                items: AppLanguage.values
                    .map(
                      (lang) => DropdownMenuItem(
                        value: lang,
                        child: Text(
                          lang == AppLanguage.system
                              ? l10n.languageFollowSystem
                              : lang.nativeName,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) settingsNotifier.setLanguage(v);
                },
              ),
            ),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.keyRound, size: 17),
              title: l10n.settingsPasswordGeneratorTitle,
              subtitle: l10n.settingsPasswordGeneratorSubtitle,
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => showPasswordGeneratorDialog(context),
            ),
            _buildSubGroupHeader(context, l10n.settingsGroupAbout),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.info, size: 17),
              title: l10n.settingsAboutTitle,
              subtitle:
                  'v${AppInfo.version} · Argon2id + AES-256-GCM · SQLCipher (FTS5)\n'
                  '${VaultCrypto.isNativeCryptoActive ? l10n.settingsAboutEngineNative : l10n.settingsAboutEngineDart}',
            ),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.refreshCw, size: 17),
              title: l10n.settingsCheckUpdateTitle,
              subtitle: _updateCheckSubtitle(l10n, updateState),
              trailing: _buildUpdateCheckTrailing(
                context,
                l10n,
                updateState,
                isDesktop: true,
              ),
              onTap: updateState.isChecking
                  ? null
                  : () => triggerUpdateCheckFromSettings(context, ref),
            ),
            _buildSubGroupHeader(context, l10n.settingsGroupDiagnostics),
            _SettingsSwitchCard(
              title: l10n.settingsDiagnosticLoggingTitle,
              subtitle: l10n.settingsDiagnosticLoggingSubtitle,
              value: settings.diagnosticLoggingEnabled,
              onChanged: settingsNotifier.setDiagnosticLoggingEnabled,
            ),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.scrollText, size: 17),
              title: l10n.settingsViewDiagnosticsTitle,
              subtitle: l10n.settingsViewDiagnosticsSubtitle,
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => showDiagnosticLogViewerDialog(context, ref),
            ),
            _SettingsActionCard(
              leading: const Icon(LucideIcons.bug, size: 17),
              title: l10n.settingsGithubFeedbackTitle,
              subtitle: l10n.settingsGithubFeedbackSubtitle,
              trailing: Icon(
                LucideIcons.externalLink,
                size: 15,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => showGitHubFeedbackDialog(context, ref),
            ),
          ];
      }
    }

    final tokens = context.vpTokens;
    return Material(
      color: canvasBg,
      elevation: 14,
      shadowColor: Colors.black.withValues(alpha: tokens.isDark ? 0.55 : 0.24),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          // Left Settings Navigation Sidebar
          RepaintBoundary(
            child: Container(
              width: 224,
              color: sidebarBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 16, 12),
                    child: Text(
                      l10n.settingsTitle,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: tokens.accentGradient,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: tokens.accentGradientStart.withValues(
                                  alpha: tokens.isDark ? 0.35 : 0.24,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            LucideIcons.shieldCheck,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'VaultPass',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'v${AppInfo.version}'
                                '${activeVault != null ? ' · ${activeVault.summary.name}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
                      children: visibleSections.map((sec) {
                        final selected = sec == activeSection;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Material(
                            color: selected
                                ? tokens.selectedBg
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              hoverColor: tokens.hoverBg,
                              onTap: () =>
                                  setState(() => _selectedSection = sec),
                              child: SizedBox(
                                height: 36,
                                child: Row(
                                  children: [
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 140),
                                      width: 3,
                                      height: selected ? 18 : 0,
                                      margin: const EdgeInsets.only(right: 10),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? colorScheme.primary
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    Icon(
                                      sec.icon,
                                      size: 16,
                                      color: sec ==
                                              _SettingsSection
                                                  .securityAndAutofill
                                          ? colorScheme.primary
                                          : sec.accentColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        sec.localizedTitle(l10n),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: selected
                                              ? colorScheme.onSurface
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          VerticalDivider(width: 1, thickness: 1, color: borderColor),
          // Right Section Panel
          Expanded(
            child: RepaintBoundary(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 20, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            activeSection.localizedTitle(l10n),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Material(
                          color: tokens.cardBg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: borderColor),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            hoverColor: tokens.hoverBg,
                            onTap: () => Navigator.of(context).pop(),
                            child: Tooltip(
                              message: l10n.settingsCloseTooltip,
                              child: const SizedBox(
                                width: 32,
                                height: 32,
                                child: Icon(LucideIcons.x, size: 16),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                      children: buildSectionBody(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(
      vaultSessionProvider.select(
        (s) => (
          s.vaults,
          s.unlockedVaults,
          s.selectedVaultId,
          s.pairedBrowsers,
        ),
      ),
    );
    final session = ref.read(vaultSessionProvider);
    final settings = ref.watch(settingsProvider);
    final updateState = ref.watch(updateCheckProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final vaultNotifier = ref.read(vaultSessionProvider.notifier);
    final activeVault = session.activeUnlockedVault;

    if (widget.isDialog) {
      return _buildDialogLayout(
        context,
        session: session,
        settings: settings,
        settingsNotifier: settingsNotifier,
        vaultNotifier: vaultNotifier,
        activeVault: activeVault,
        updateState: updateState,
      );
    }

    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitleSync),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.password_rounded),
              title: Text(l10n.settingsPasswordGeneratorTitle),
              subtitle: Text(l10n.settingsPasswordGeneratorSubtitle),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showPasswordGeneratorDialog(context),
            ),
          ),
          const SizedBox(height: 14),
          if (activeVault != null) ...[
            Text(
              l10n.settingsCurrentVault(activeVault.summary.name),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: [
                  FutureBuilder<String>(
                    future: _getBackingFuture(
                      vaultNotifier,
                      activeVault.summary,
                    ),
                    builder: (ctx, snap) => SwitchListTile(
                      secondary: const Icon(Icons.fingerprint_rounded),
                      title: Text(
                        PlatformBridge.isDesktop
                            ? l10n.settingsBiometricDesktopTitle
                            : l10n.settingsBiometricMobileTitle,
                      ),
                      subtitle: Text(
                        _backingSubtitle(
                          l10n,
                          snap.data ?? 'none',
                          activeVault.summary.biometricEnabled,
                        ),
                      ),
                      value: activeVault.summary.biometricEnabled,
                      onChanged: (v) async {
                        final err =
                            await vaultNotifier.toggleBiometric(activeVault, v);
                        if (err != null && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err)),
                          );
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.dialpad_rounded),
                    title: Text(l10n.settingsQuickPinTitle),
                    subtitle: Text(
                      activeVault.summary.pinEnabled
                          ? l10n.settingsQuickPinEnabledSubtitle
                          : l10n.settingsQuickPinDisabledSubtitle,
                    ),
                    value: activeVault.summary.pinEnabled,
                    onChanged: (v) async {
                      if (v) {
                        await _setupQuickPinDialog(activeVault);
                      } else {
                        await vaultNotifier.disableQuickPin(activeVault);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.settingsQuickPinDisabledToast),
                            ),
                          );
                        }
                      }
                    },
                  ),
                  if (activeVault.summary.pinEnabled)
                    ListTile(
                      leading: const Icon(Icons.password_outlined),
                      title: Text(l10n.settingsQuickPinChange),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _setupQuickPinDialog(activeVault),
                    ),
                  ListTile(
                    leading: const Icon(Icons.key_rounded),
                    title: Text(l10n.settingsChangeMasterPassword),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _changeMasterPasswordDialog(activeVault),
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_sync_outlined),
                    title: Text(l10n.settingsWebDavConfig),
                    subtitle: Text(
                      activeVault.summary.lastSyncedAt == null
                          ? l10n.settingsWebDavNeverSynced
                          : l10n.settingsWebDavLastSynced(
                              '${activeVault.summary.lastSyncedAt!.toLocal()}',
                            ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WebDavConfigScreen(vault: activeVault),
                      ),
                    ),
                  ),
                  if (activeVault.summary.webDavEnabled)
                    ListTile(
                      leading: _syncing
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync_rounded),
                      title: Text(l10n.settingsSyncNow),
                      onTap: _syncing
                          ? null
                          : () => _syncNow(vaultNotifier, activeVault),
                    ),
                  ListTile(
                    leading: const Icon(Icons.add_box_outlined),
                    title: Text(l10n.settingsCreateVaultMulti),
                    onTap: _createNewVaultDialog,
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_download_outlined),
                    title: Text(l10n.settingsRestoreFromWebDav),
                    onTap: () => showRestoreFromWebDavDialog(context, ref),
                  ),
                  ListTile(
                    leading: const Icon(Icons.restore_page_outlined),
                    title: Text(l10n.onboardingRestoreVpxBtn),
                    onTap: () => showRestoreFromLocalVpxDialog(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (session.vaults.isNotEmpty) ...[
            Text(
              l10n.settingsAllVaults(session.vaults.length),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: session.vaults.map((v) {
                  final unlocked = session.unlockedVaults[v.id];
                  final isUnlocked = unlocked != null;
                  final statusText = isUnlocked
                      ? l10n.settingsVaultUnlockedStatus(
                          unlocked.data.items.where((i) => !i.isDeleted).length,
                        )
                      : l10n.settingsVaultLockedStatus;
                  return ListTile(
                    leading: Icon(
                      isUnlocked
                          ? Icons.lock_open_rounded
                          : Icons.lock_outline_rounded,
                      color: isUnlocked
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(v.name),
                    subtitle: Text(
                      '$statusText${v.webDavEnabled ? ' · WebDAV' : ''}',
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        if (!isUnlocked)
                          IconButton(
                            tooltip: l10n.settingsVaultUnlockTooltip,
                            icon: const Icon(Icons.key_rounded),
                            onPressed: () =>
                                showUnlockVaultDialog(context, ref, v),
                          )
                        else ...[
                          IconButton(
                            tooltip: l10n.settingsVaultSetPrimaryTooltip,
                            icon: const Icon(Icons.check_circle_outline_rounded),
                            onPressed: () => vaultNotifier.selectVault(v.id),
                          ),
                          IconButton(
                            tooltip: l10n.settingsVaultRenameTooltip,
                            icon: const Icon(Icons.drive_file_rename_outline),
                            onPressed: () => _renameVaultDialog(unlocked),
                          ),
                        ],
                        IconButton(
                          tooltip: l10n.settingsVaultDeleteTooltip,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          onPressed: () => _deleteVaultDialog(v, unlocked),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Text(
            l10n.settingsSectionSecurity,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                if (PlatformBridge.isAndroid)
                  ListTile(
                    leading: const Icon(Icons.auto_fix_high_rounded),
                    title: Text(l10n.settingsAndroidAutofillTitle),
                    subtitle: Text(
                      _autofillEnabled
                          ? l10n.settingsAndroidAutofillEnabled
                          : l10n.settingsAndroidAutofillDisabled,
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final opened =
                            await PlatformBridge.requestEnableAutofillService();
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.l10n.settingsAutofillOpenFailed,
                              ),
                            ),
                          );
                        }
                        await Future<void>.delayed(const Duration(seconds: 1));
                        _refreshAutofillStatus();
                      },
                      child: Text(
                        _autofillEnabled
                            ? l10n.settingsAndroidAutofillRefresh
                            : l10n.settingsAndroidAutofillGoEnable,
                      ),
                    ),
                  ),
                if (PlatformBridge.isAndroid || PlatformBridge.isWindows)
                  SwitchListTile(
                    secondary: const Icon(Icons.screenshot_monitor_outlined),
                    title: Text(
                      PlatformBridge.isAndroid
                          ? l10n.settingsFlagSecureAndroid
                          : l10n.settingsFlagSecureWindows,
                    ),
                    subtitle: Text(
                      PlatformBridge.isAndroid
                          ? l10n.settingsFlagSecureAndroidSubtitle
                          : l10n.settingsFlagSecureWindowsSubtitle,
                    ),
                    value: settings.flagSecure,
                    onChanged: settingsNotifier.setFlagSecure,
                  ),
                if (PlatformBridge.isWindows) ...[
                  SwitchListTile(
                    secondary: const Icon(Icons.power_settings_new_rounded),
                    title: Text(l10n.settingsLaunchAtStartup),
                    subtitle: Text(l10n.settingsLaunchAtStartupSubtitle),
                    value: settings.launchAtStartup,
                    onChanged: (v) async {
                      final ok = await settingsNotifier.setLaunchAtStartup(v);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.settingsLaunchAtStartupFailed),
                          ),
                        );
                      }
                    },
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.desktop_access_disabled_outlined),
                    title: Text(l10n.settingsLockOnSystemLock),
                    subtitle: Text(l10n.settingsLockOnSystemLockSubtitle),
                    value: settings.lockOnSystemLock,
                    onChanged: settingsNotifier.setLockOnSystemLock,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.minimize_rounded),
                    title: Text(l10n.settingsMinimizeToTray),
                    subtitle: Text(l10n.settingsMinimizeToTraySubtitle),
                    value: settings.minimizeToTrayOnClose,
                    onChanged: settingsNotifier.setMinimizeToTrayOnClose,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.bolt_rounded),
                    title: Text(l10n.settingsGlobalHotkey),
                    subtitle: Text(l10n.settingsGlobalHotkeySubtitle),
                    value: settings.enableGlobalAssistantHotkey,
                    onChanged: (v) async {
                      final ok = await settingsNotifier
                          .setEnableGlobalAssistantHotkey(v);
                      if (!ok && v && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.settingsGlobalHotkeyFailed),
                          ),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.picture_in_picture_alt_rounded),
                    title: Text(l10n.settingsOpenFloatingAssistant),
                    subtitle: Text(l10n.settingsOpenFloatingAssistantSubtitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => vaultNotifier.openAssistantMode(),
                  ),
                ],
                SwitchListTile(
                  secondary: const Icon(Icons.lock_person_outlined),
                  title: Text(l10n.settingsRequireMasterOnStart),
                  subtitle: Text(l10n.settingsRequireMasterOnStartSubtitle),
                  value: settings.requireMasterPasswordOnAppStart,
                  onChanged:
                      settingsNotifier.setRequireMasterPasswordOnAppStart,
                ),
                ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: Text(l10n.settingsAutoLockTitle),
                  trailing: VpDropdownBox<int>(
                    value: settings.autoLockMinutes,
                    items: [
                      DropdownMenuItem(
                        value: 1,
                        child: Text(l10n.settingsMinutesCount(1)),
                      ),
                      DropdownMenuItem(
                        value: 5,
                        child: Text(l10n.settingsMinutesCount(5)),
                      ),
                      DropdownMenuItem(
                        value: 15,
                        child: Text(l10n.settingsMinutesCount(15)),
                      ),
                      DropdownMenuItem(
                        value: 0,
                        child: Text(l10n.settingsNever),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) settingsNotifier.setAutoLockMinutes(v);
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.content_paste_off_outlined),
                  title: Text(l10n.settingsClipboardClearTitle),
                  trailing: VpDropdownBox<int>(
                    value: settings.clipboardClearSeconds,
                    items: [
                      DropdownMenuItem(
                        value: 15,
                        child: Text(l10n.settingsSecondsCount(15)),
                      ),
                      DropdownMenuItem(
                        value: 30,
                        child: Text(l10n.settingsSecondsCount(30)),
                      ),
                      DropdownMenuItem(
                        value: 60,
                        child: Text(l10n.settingsSecondsCount(60)),
                      ),
                      DropdownMenuItem(
                        value: 0,
                        child: Text(l10n.settingsSwitchOff),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        settingsNotifier.setClipboardClearSeconds(v);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (PlatformBridge.isWindows) ...[
            Text(
              l10n.settingsSectionBrowserIpc,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.extension_outlined),
                    title: Text(l10n.settingsNmhTitle),
                    subtitle: Text(
                      _nmhAvailable
                          ? l10n.settingsNmhReady
                          : l10n.settingsNmhMissing,
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: _registerBrowserHostDialog,
                      child: Text(l10n.settingsNmhButton),
                    ),
                  ),
                  if (session.pairedBrowsers.isEmpty)
                    ListTile(
                      leading: const Icon(Icons.link_off_rounded),
                      title: Text(l10n.settingsNoPairedBrowsers),
                      subtitle: Text(l10n.settingsNoPairedBrowsersSubtitle),
                    )
                  else
                    ...session.pairedBrowsers.map(
                      (client) => ListTile(
                        leading: const Icon(Icons.verified_user_outlined),
                        title: Text(client.clientName),
                        subtitle: Text(
                          client.origin.isNotEmpty
                              ? client.origin
                              : 'ID: ${client.clientId}',
                        ),
                        trailing: TextButton(
                          onPressed: () =>
                              vaultNotifier.revokePairedBrowser(client.clientId),
                          child: Text(
                            l10n.settingsRevokeAuth,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (activeVault != null) ...[
            Text(
              l10n.settingsSectionBackup,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.file_upload_outlined),
                    title: Text(l10n.settingsImportPasswords),
                    subtitle: Text(l10n.settingsImportPasswordsSubtitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showImportPasswordFileFlow(context, ref),
                  ),
                  ListTile(
                    leading: const Icon(Icons.file_download_outlined),
                    title: Text(l10n.settingsExportPasswords),
                    subtitle: Text(l10n.settingsExportPasswordsSubtitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () =>
                        showExportVaultFlow(context, ref, activeVault),
                  ),
                  ListTile(
                    leading: const Icon(Icons.restore_page_outlined),
                    title: Text(l10n.onboardingRestoreVpxBtn),
                    subtitle: Text(l10n.onboardingPickVpxTitle),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showRestoreFromLocalVpxDialog(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Text(
            l10n.settingsSectionAppearance,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(LucideIcons.sun, size: 18),
                  title: Text(l10n.settingsThemeTitle),
                  trailing: VpDropdownBox<ThemeMode>(
                    value: settings.themeMode,
                    items: [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text(l10n.settingsThemeSystem),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text(l10n.settingsThemeLight),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text(l10n.settingsThemeDark),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) settingsNotifier.setThemeMode(v);
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.palette, size: 18),
                  title: Text(l10n.settingsAccentTitle),
                  trailing: _AccentPresetPicker(
                    selected: settings.accentPreset,
                    onSelected: settingsNotifier.setAccentPreset,
                  ),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.languages, size: 18),
                  title: Text(l10n.settingsLanguage),
                  subtitle: Text(l10n.settingsLanguageSubtitle),
                  trailing: VpDropdownBox<AppLanguage>(
                    value: settings.language,
                    items: AppLanguage.values
                        .map(
                          (lang) => DropdownMenuItem(
                            value: lang,
                            child: Text(
                              lang == AppLanguage.system
                                  ? l10n.languageFollowSystem
                                  : lang.nativeName,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) settingsNotifier.setLanguage(v);
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: Text(l10n.settingsAboutTitle),
                  subtitle: Text(
                    'v${AppInfo.version} · Argon2id + AES-256-GCM · SQLCipher (FTS5)\n'
                    '${VaultCrypto.isNativeCryptoActive ? l10n.settingsAboutEngineNative : l10n.settingsAboutEngineDart}',
                  ),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.refreshCw, size: 18),
                  title: Text(l10n.settingsCheckUpdateTitle),
                  subtitle: Text(_updateCheckSubtitle(l10n, updateState)),
                  trailing: _buildUpdateCheckTrailing(
                    context,
                    l10n,
                    updateState,
                    isDesktop: false,
                  ),
                  onTap: updateState.isChecking
                      ? null
                      : () => triggerUpdateCheckFromSettings(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.settingsGroupDiagnostics,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.receipt_long_outlined),
                  title: Text(l10n.settingsDiagnosticLoggingTitle),
                  subtitle: Text(l10n.settingsDiagnosticLoggingSubtitle),
                  value: settings.diagnosticLoggingEnabled,
                  onChanged: settingsNotifier.setDiagnosticLoggingEnabled,
                ),
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: Text(l10n.settingsViewDiagnosticsTitle),
                  subtitle: Text(l10n.settingsViewDiagnosticsSubtitle),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showDiagnosticLogViewerDialog(context, ref),
                ),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: Text(l10n.settingsGithubFeedbackTitle),
                  subtitle: Text(l10n.settingsGithubFeedbackSubtitle),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => showGitHubFeedbackDialog(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSwitchCard extends StatelessWidget {
  const _SettingsSwitchCard({
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 14),
          Text(
            value ? l10n.settingsSwitchOn : l10n.settingsSwitchOff,
            style: TextStyle(
              fontSize: 12.5,
              color: value
                  ? colorScheme.onSurface
                  : colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SettingsActionCard extends StatelessWidget {
  const _SettingsActionCard({
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: VpSurfaceCard(
        borderRadius: 10,
        color: tokens.cardBg,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _AccentPresetPicker extends StatelessWidget {
  const _AccentPresetPicker({
    required this.selected,
    required this.onSelected,
  });

  final VaultAccentPreset selected;
  final ValueChanged<VaultAccentPreset> onSelected;

  String _label(AppLocalizations l10n, VaultAccentPreset preset) =>
      switch (preset) {
        VaultAccentPreset.vaultBlue => l10n.settingsAccentBlue,
        VaultAccentPreset.indigo => l10n.settingsAccentIndigo,
        VaultAccentPreset.emerald => l10n.settingsAccentEmerald,
        VaultAccentPreset.teal => l10n.settingsAccentTeal,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final brightness = Theme.of(context).brightness;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: VaultAccentPreset.values.map((preset) {
        final isActive = preset == selected;
        final color = preset.primaryFor(brightness);
        return Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Tooltip(
            message: _label(l10n, preset),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => onSelected(preset),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 26,
                height: 26,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isActive ? color : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                  child: isActive
                      ? Icon(
                          LucideIcons.check,
                          size: 12,
                          color: brightness == Brightness.dark
                              ? const Color(0xFF061326)
                              : Colors.white,
                        )
                      : null,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
