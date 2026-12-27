import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/english_ime_guard.dart';
import '../widgets/import_export_dialogs.dart';
import '../widgets/webdav_restore_dialog.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key});

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  final _pwdCtrl = TextEditingController();
  final _inputFocus = FocusNode();
  bool _obscure = true;
  bool? _manualPinMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(appWindowVisibleProvider)) {
        _inputFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _inputFocus.dispose();
    _pwdCtrl.clear();
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(VaultSummary vault, bool isPinMode) async {
    final text = _pwdCtrl.text;
    if (text.isEmpty || ref.read(vaultSessionProvider).isBusy) return;
    final notifier = ref.read(vaultSessionProvider.notifier);
    final ok = isPinMode
        ? await notifier.unlockWithPin(vault, text)
        : await notifier.unlockWithPassword(vault, text);
    if (!mounted) return;
    if (ok) {
      _pwdCtrl.clear();
      return;
    }
    if (isPinMode) {
      final session = ref.read(vaultSessionProvider);
      final settings = ref.read(settingsProvider);
      final currentVault =
          session.vaults.where((v) => v.id == vault.id).firstOrNull ?? vault;
      final stillCanUsePin = session.canUsePinQuickUnlock(
        currentVault,
        requireOnAppStart: settings.requireMasterPasswordOnAppStart,
        settingsLoaded: settings.loaded,
      );
      if (!stillCanUsePin) {
        _pwdCtrl.clear();
        setState(() => _manualPinMode = false);
      }
    }
  }

  void _switchMode(bool pinMode) {
    setState(() {
      _manualPinMode = pinMode;
      _pwdCtrl.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      appWindowVisibleProvider,
      (prev, next) {
        if (next && prev == false) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _inputFocus.requestFocus();
          });
        } else if (!next) {
          _inputFocus.unfocus();
          _pwdCtrl.clear();
        }
      },
    );

    final l10n = context.l10n;
    ref.watch(
      vaultSessionProvider.select(
        (s) => (
          s.vaults,
          s.selectedVaultId,
          s.isBusy,
          s.errorMessage,
          s.masterUnlockedVaultIdsThisAppRun,
          s.masterUnlockedVaultIdsThisOsBoot,
          s.pendingAutofill,
        ),
      ),
    );
    ref.watch(
      settingsProvider.select(
        (s) => (s.requireMasterPasswordOnAppStart, s.loaded),
      ),
    );
    final session = ref.read(vaultSessionProvider);
    final settings = ref.read(settingsProvider);
    final vaults = session.vaults;
    final selectedVault = session.primaryVaultSummary;

    if (selectedVault == null) {
      if (session.errorMessage != null && session.errorMessage!.isNotEmpty) {
        return Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      session.errorMessage!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () {
                        ref.invalidate(vaultSessionProvider);
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(context.l10n.settingsAndroidAutofillRefresh),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final canUsePin = session.canUsePinQuickUnlock(
      selectedVault,
      requireOnAppStart: settings.requireMasterPasswordOnAppStart,
      settingsLoaded: settings.loaded,
    );
    final canUseBiometric = session.canUseBiometricQuickUnlock(
      selectedVault,
      requireOnAppStart: settings.requireMasterPasswordOnAppStart,
      settingsLoaded: settings.loaded,
    );
    final pinBlockKind = session.pinBlockKind(
      selectedVault,
      requireOnAppStart: settings.requireMasterPasswordOnAppStart,
      settingsLoaded: settings.loaded,
    );
    final bioBlockKind = session.biometricBlockKind(
      selectedVault,
      requireOnAppStart: settings.requireMasterPasswordOnAppStart,
      settingsLoaded: settings.loaded,
    );
    final activeBlockKind = pinBlockKind ?? bioBlockKind;
    final activeBlockReason = switch (activeBlockKind) {
      null => null,
      QuickUnlockBlockKind.loadingSettings => l10n.unlockBlockLoadingSettings,
      QuickUnlockBlockKind.osRebooted => l10n.unlockBlockOsRebooted,
      QuickUnlockBlockKind.appRestarted => l10n.unlockBlockAppRestarted,
    };
    final isPinMode = canUsePin && (_manualPinMode ?? true);

    final tokens = context.vpTokens;
    final colorScheme = Theme.of(context).colorScheme;
    final topBandColor = tokens.sidebarBg;
    final bottomAreaColor = tokens.listBg;
    final dividerColor = tokens.borderSubtle;
    final inputBorderColor = tokens.borderStrong;
    final submitBtnBg = tokens.subtleSurfaceBg;
    final switcherBg = tokens.subtleSurfaceBg;

    return Scaffold(
      backgroundColor: bottomAreaColor,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final hasTopOverlay =
              session.pendingAutofill != null || vaults.length > 1;
          final topMinSpacer = session.pendingAutofill != null
              ? 92.0
              : (hasTopOverlay ? 60.0 : 24.0);
          final hasSwitchers = isPinMode || canUsePin || canUseBiometric;

          return CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Container(
                            constraints: BoxConstraints(minHeight: topMinSpacer),
                            color: topBandColor,
                          ),
                        ),
                        SizedBox(
                          height: 88,
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                top: -1,
                                left: 0,
                                right: 0,
                                bottom: 44,
                                child: Container(color: topBandColor),
                              ),
                              Positioned(
                                bottom: 44,
                                child: IgnorePointer(
                                  child: Container(
                                    width: 520,
                                    height: 260,
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        center: Alignment.bottomCenter,
                                        radius: 1.0,
                                        colors: [
                                          tokens.accent.withValues(
                                            alpha: tokens.isDark ? 0.18 : 0.11,
                                          ),
                                          tokens.accent.withValues(
                                            alpha: tokens.isDark ? 0.08 : 0.045,
                                          ),
                                          tokens.accent.withValues(
                                            alpha: tokens.isDark ? 0.02 : 0.012,
                                          ),
                                          topBandColor.withValues(alpha: 0.0),
                                        ],
                                        stops: const [0.0, 0.42, 0.76, 1.0],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 44,
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Container(color: bottomAreaColor),
                              ),
                              Positioned(
                                top: 43,
                                left: 0,
                                right: 0,
                                height: 1,
                                child: ColoredBox(color: dividerColor),
                              ),
                              Container(
                                key: const ValueKey('unlock_badge'),
                                width: 88,
                                height: 88,
                                padding: const EdgeInsets.all(4.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: tokens.accentGradient,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: tokens.accentGradientStart
                                          .withValues(
                                        alpha: tokens.isDark ? 0.36 : 0.24,
                                      ),
                                      blurRadius: 20,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: bottomAreaColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isPinMode
                                        ? LucideIcons.grid3x3
                                        : LucideIcons.keyRound,
                                    size: 32,
                                    color: tokens.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          color: bottomAreaColor,
                          padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 340,
                                height: 44,
                                child: EnglishImeGuard(
                                  activeOnMount: false,
                                  child: TextField(
                                    controller: _pwdCtrl,
                                    focusNode: _inputFocus,
                                    obscureText: _obscure,
                                    enabled: !session.isBusy,
                                    textAlignVertical:
                                        TextAlignVertical.center,
                                    style: const TextStyle(fontSize: 14),
                                    onSubmitted: (_) =>
                                        _submit(selectedVault, isPinMode),
                                    decoration: InputDecoration(
                                      hintText: isPinMode
                                          ? l10n.labelPinCode
                                          : l10n.labelMasterPassword,
                                      hintStyle: TextStyle(
                                        fontSize: 13.5,
                                        color: colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.7),
                                      ),
                                      filled: true,
                                      fillColor: tokens.inputBg,
                                      isDense: true,
                                      contentPadding: const EdgeInsets.only(
                                        left: 14,
                                        right: 4,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(
                                          VaultThemeTokens.radiusMd,
                                        ),
                                        borderSide: BorderSide(
                                          color: inputBorderColor,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(
                                          VaultThemeTokens.radiusMd,
                                        ),
                                        borderSide: BorderSide(
                                          color: inputBorderColor,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(
                                          VaultThemeTokens.radiusMd,
                                        ),
                                        borderSide: BorderSide(
                                          color: tokens.accent,
                                          width: 1.5,
                                        ),
                                      ),
                                      suffixIconConstraints:
                                          const BoxConstraints(
                                        minHeight: 36,
                                        minWidth: 74,
                                      ),
                                      suffixIcon: Padding(
                                        padding:
                                            const EdgeInsets.only(right: 5),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: _obscure
                                                  ? l10n.tooltipShowContent
                                                  : l10n.tooltipHideContent,
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(
                                                minWidth: 32,
                                                minHeight: 32,
                                              ),
                                              icon: Icon(
                                                _obscure
                                                    ? LucideIcons.eye
                                                    : LucideIcons.eyeOff,
                                                size: 16.5,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              onPressed: () => setState(
                                                () => _obscure = !_obscure,
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            ValueListenableBuilder<
                                                TextEditingValue>(
                                              valueListenable: _pwdCtrl,
                                              builder: (_, val, _) {
                                                final hasText =
                                                    val.text.isNotEmpty &&
                                                        !session.isBusy;
                                                return Material(
                                                  color: hasText
                                                      ? tokens.accent
                                                      : submitBtnBg,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  child: InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      6,
                                                    ),
                                                    onTap: session.isBusy
                                                        ? null
                                                        : () => _submit(
                                                              selectedVault,
                                                              isPinMode,
                                                            ),
                                                    child: SizedBox(
                                                      width: 32,
                                                      height: 32,
                                                      child: Center(
                                                        child: session.isBusy
                                                            ? const SizedBox(
                                                                width: 15,
                                                                height: 15,
                                                                child:
                                                                    CircularProgressIndicator(
                                                                  strokeWidth:
                                                                      2,
                                                                ),
                                                              )
                                                            : Icon(
                                                                LucideIcons
                                                                    .arrowRight,
                                                                size: 16.5,
                                                                color: hasText
                                                                    ? colorScheme
                                                                        .onPrimary
                                                                    : colorScheme
                                                                        .onSurfaceVariant,
                                                              ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (session.errorMessage != null) ...[
                                const SizedBox(height: 10),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 340),
                                  child: Text(
                                    session.errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: colorScheme.error,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ] else if (!isPinMode &&
                                  activeBlockReason != null) ...[
                                const SizedBox(height: 10),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 340),
                                  child: Text(
                                    activeBlockReason,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 28),
                              SizedBox(
                                width: 340,
                                child: Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: dividerColor,
                                ),
                              ),
                              if (hasSwitchers) ...[
                                const SizedBox(height: 22),
                                if (isPinMode)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _UnlockModeCircleButton(
                                        label: l10n.unlockUseMasterPassword,
                                        icon: LucideIcons.keyRound,
                                        backgroundColor: switcherBg,
                                        iconColor: colorScheme.onSurfaceVariant,
                                        onTap: session.isBusy
                                            ? null
                                            : () => _switchMode(false),
                                      ),
                                      if (canUseBiometric) ...[
                                        const SizedBox(width: 28),
                                        _UnlockModeCircleButton(
                                          label: PlatformBridge.isDesktop
                                              ? 'Windows Hello'
                                              : l10n.unlockBiometricGeneric,
                                          icon: LucideIcons.fingerprint,
                                          backgroundColor: switcherBg,
                                          iconColor:
                                              colorScheme.onSurfaceVariant,
                                          onTap: session.isBusy
                                              ? null
                                              : () => ref
                                                  .read(vaultSessionProvider
                                                      .notifier)
                                                  .unlockWithBiometric(
                                                      selectedVault),
                                        ),
                                      ],
                                    ],
                                  )
                                else
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (canUsePin)
                                        _UnlockModeCircleButton(
                                          label: l10n.unlockUsePin,
                                          icon: LucideIcons.grid3x3,
                                          backgroundColor: switcherBg,
                                          iconColor:
                                              colorScheme.onSurfaceVariant,
                                          onTap: session.isBusy
                                              ? null
                                              : () => _switchMode(true),
                                        ),
                                      if (canUsePin && canUseBiometric)
                                        const SizedBox(width: 28),
                                      if (canUseBiometric)
                                        _UnlockModeCircleButton(
                                          label: PlatformBridge.isDesktop
                                              ? l10n.unlockWithWindowsHello
                                              : l10n.unlockWithFingerprintOrFace,
                                          icon: LucideIcons.fingerprint,
                                          backgroundColor: switcherBg,
                                          iconColor:
                                              colorScheme.onSurfaceVariant,
                                          onTap: session.isBusy
                                              ? null
                                              : () => ref
                                                  .read(vaultSessionProvider
                                                      .notifier)
                                                  .unlockWithBiometric(
                                                      selectedVault),
                                        ),
                                    ],
                                  ),
                                const SizedBox(height: 24),
                              ] else
                                const SizedBox(height: 20),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  TextButton(
                                    key: const ValueKey('unlock_webdav_button'),
                                    onPressed: session.isBusy
                                        ? null
                                        : () => showRestoreFromWebDavDialog(
                                              context,
                                              ref,
                                            ),
                                    child: Text(
                                      l10n.unlockRestoreFromWebDav,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.75),
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey('unlock_vpx_button'),
                                    onPressed: session.isBusy
                                        ? null
                                        : () => showRestoreFromLocalVpxDialog(
                                              context,
                                              ref,
                                            ),
                                    child: Text(
                                      l10n.onboardingRestoreVpxBtn,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.75),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Container(
                            color: bottomAreaColor,
                            constraints: const BoxConstraints(minHeight: 24),
                          ),
                        ),
                      ],
                    ),
                    if (hasTopOverlay)
                      Positioned(
                        top: 16,
                        left: 16,
                        right: 16,
                        child: SafeArea(
                          bottom: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (session.pendingAutofill != null)
                                Container(
                                  constraints:
                                      const BoxConstraints(maxWidth: 420),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  margin: const EdgeInsets.only(bottom: 10),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.auto_fix_high_rounded,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          l10n.unlockPendingAutofillBanner(
                                            session.pendingAutofill!
                                                .displayTarget,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (vaults.length > 1)
                                PopupMenuButton<String>(
                                  tooltip: l10n.unlockSwitchVaultTooltip,
                                  position: PopupMenuPosition.under,
                                  offset: const Offset(0, 6),
                                  initialValue: selectedVault.id,
                                  onSelected: (id) {
                                    _pwdCtrl.clear();
                                    setState(() => _manualPinMode = null);
                                    ref
                                        .read(vaultSessionProvider.notifier)
                                        .selectVault(id);
                                  },
                                  itemBuilder: (_) => vaults
                                      .map(
                                        (v) => PopupMenuItem<String>(
                                          value: v.id,
                                          child: Text(v.name),
                                        ),
                                      )
                                      .toList(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bottomAreaColor,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: dividerColor),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.folder_outlined,
                                          size: 15,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            selectedVault.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 16,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UnlockModeCircleButton extends StatelessWidget {
  const _UnlockModeCircleButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vpTokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: tokens.borderSubtle),
          ),
          child: Material(
            color: backgroundColor,
            shape: const CircleBorder(),
            elevation: 0,
            child: InkWell(
              customBorder: const CircleBorder(),
              hoverColor: tokens.hoverBg,
              onTap: onTap,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(icon, size: 20, color: iconColor),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
