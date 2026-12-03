import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../widgets/english_ime_guard.dart';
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
        if (!mounted) return;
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

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final topBandColor =
        isDark ? colorScheme.surfaceContainerLow : const Color(0xFFF6F7FA);
    final bottomAreaColor = isDark ? colorScheme.surface : Colors.white;
    final dividerColor =
        isDark ? colorScheme.outlineVariant : const Color(0xFFE5E7EB);
    final inputBorderColor =
        isDark ? colorScheme.outline : const Color(0xFFC5D8F8);
    final submitBtnBg =
        isDark ? colorScheme.surfaceContainerHighest : const Color(0xFFF1F3F5);
    final switcherBg =
        isDark ? colorScheme.surfaceContainerHigh : const Color(0xFFF3F4F6);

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

          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                minHeight: constraints.maxHeight,
              ),
              child: IntrinsicHeight(
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Container(
                            color: topBandColor,
                            constraints: BoxConstraints(minHeight: topMinSpacer),
                          ),
                        ),
                        SizedBox(
                          height: 84,
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                top: -1,
                                left: 0,
                                right: 0,
                                bottom: 42,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: topBandColor,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: dividerColor,
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 42,
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Container(color: bottomAreaColor),
                              ),
                              Container(
                                key: const ValueKey('unlock_badge'),
                                width: 84,
                                height: 84,
                                padding: const EdgeInsets.all(4.5),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF4F46E5),
                                      Color(0xFF3B82F6),
                                    ],
                                  ),
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: bottomAreaColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isPinMode
                                        ? Icons.dialpad_rounded
                                        : Icons.key_rounded,
                                    size: 36,
                                    color: const Color(0xFF4361EE),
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
                                      fillColor: bottomAreaColor,
                                      isDense: true,
                                      contentPadding: const EdgeInsets.only(
                                        left: 14,
                                        right: 4,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: BorderSide(
                                            color: inputBorderColor),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: BorderSide(
                                            color: inputBorderColor),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF3B82F6),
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
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                        .visibility_off_outlined,
                                                size: 19,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              onPressed: () => setState(
                                                () => _obscure = !_obscure,
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            Material(
                                              color: submitBtnBg,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(6),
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
                                                            width: 16,
                                                            height: 16,
                                                            child:
                                                                CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                            ),
                                                          )
                                                        : Icon(
                                                            Icons
                                                                .arrow_forward_rounded,
                                                            size: 18,
                                                            color: colorScheme
                                                                .onSurfaceVariant,
                                                          ),
                                                  ),
                                                ),
                                              ),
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
                                        icon: Icons.key_rounded,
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
                                          icon: Icons.fingerprint_rounded,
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
                                          icon: Icons.dialpad_rounded,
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
                                          icon: Icons.fingerprint_rounded,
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
                              TextButton(
                                key: const ValueKey('unlock_webdav_button'),
                                onPressed: session.isBusy
                                    ? null
                                    : () =>
                                        showRestoreFromWebDavDialog(context, ref),
                                child: Text(
                                  l10n.unlockRestoreFromWebDav,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.75),
                                  ),
                                ),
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
                                        Text(
                                          selectedVault.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w500,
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
            ),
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
        const SizedBox(height: 14),
        Material(
          color: backgroundColor,
          shape: const CircleBorder(),
          elevation: 1.5,
          shadowColor: Colors.black26,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, size: 22, color: iconColor),
            ),
          ),
        ),
      ],
    );
  }
}
