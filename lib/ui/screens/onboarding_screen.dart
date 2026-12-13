import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../widgets/category_icon.dart';
import '../widgets/english_ime_guard.dart';
import '../widgets/webdav_restore_dialog.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameCtrl = TextEditingController();
  bool _nameInitialized = false;
  final _pwdCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _enableBiometric = true;
  bool _biometricSupported = false;
  String? _localError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_nameInitialized) {
      _nameInitialized = true;
      _nameCtrl.text = context.l10n.onboardingDefaultVaultName;
    }
  }

  @override
  void initState() {
    super.initState();
    _checkBiometric();
  }

  Future<void> _checkBiometric() async {
    final ok = await ref.read(vaultSessionProvider.notifier).isBiometricAvailable();
    if (mounted) {
      setState(() {
        _biometricSupported = ok;
        _enableBiometric = PlatformBridge.isAndroid && ok;
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pwdCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitCreate() async {
    final l10n = context.l10n;
    final pwd = _pwdCtrl.text;
    final confirm = _confirmCtrl.text;
    if (pwd.length < 8) {
      setState(() => _localError = l10n.onboardingPwdTooShort);
      return;
    }
    if (pwd != confirm) {
      setState(() => _localError = l10n.onboardingPwdMismatch);
      return;
    }
    setState(() => _localError = null);
    await ref.read(vaultSessionProvider.notifier).createInitialVault(
          name: _nameCtrl.text,
          masterPassword: pwd,
          enableBiometric: _biometricSupported && _enableBiometric,
        );
  }

  Future<void> _restoreFromVpx() async {
    final l10n = context.l10n;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.any,
      dialogTitle: l10n.onboardingPickVpxTitle,
    );
    if (picked == null || picked.files.single.path == null || !mounted) return;

    final filePath = picked.files.single.path!;
    final pwdCtrl = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final dlgL10n = ctx.l10n;
          return AlertDialog(
            title: Text(dlgL10n.onboardingBackupPwdDialogTitle),
            content: EnglishImeGuard(
              activeOnMount: true,
              child: TextField(
                controller: pwdCtrl,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: dlgL10n.labelMasterPassword,
                  hintText: dlgL10n.onboardingBackupPwdHint,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(dlgL10n.actionCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(dlgL10n.onboardingRestoreAction),
              ),
            ],
          );
        },
      );
      if (confirmed != true) return;
      try {
        await ref
            .read(vaultSessionProvider.notifier)
            .importEncryptedVaultFile(filePath, pwdCtrl.text);
      } catch (e) {
        if (mounted) {
          setState(
            () => _localError = context.l10n.onboardingRestoreFailed('$e'),
          );
        }
      }
    } finally {
      pwdCtrl.clear();
      pwdCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.watch(
      vaultSessionProvider.select((s) => (s.isBusy, s.errorMessage)),
    );
    final session = ref.read(vaultSessionProvider);
    final error = _localError ?? session.errorMessage;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.shield_rounded,
                              size: 32,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.appTitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  l10n.onboardingSubtitle,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(l10n.onboardingIntro),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: l10n.onboardingVaultNameLabel,
                          prefixIcon: const Icon(Icons.folder_special_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      EnglishImeGuard(
                        child: TextField(
                          controller: _pwdCtrl,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: l10n.onboardingMasterPwdLabel,
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _pwdCtrl,
                        builder: (_, value, _) =>
                            PasswordStrengthMeter(password: value.text),
                      ),
                      const SizedBox(height: 14),
                      EnglishImeGuard(
                        child: TextField(
                          controller: _confirmCtrl,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: l10n.onboardingConfirmPwdLabel,
                            prefixIcon:
                                const Icon(Icons.check_circle_outline_rounded),
                          ),
                        ),
                      ),
                      if (_biometricSupported) ...[
                        const SizedBox(height: 10),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _enableBiometric,
                          onChanged: (v) =>
                              setState(() => _enableBiometric = v),
                          title: Text(
                            PlatformBridge.isDesktop
                                ? l10n.onboardingEnableWinHello
                                : l10n.onboardingEnableBiometric,
                          ),
                          subtitle: Text(
                            PlatformBridge.isDesktop
                                ? l10n.onboardingEnableWinHelloSubtitle
                                : l10n.onboardingEnableBiometricSubtitle,
                          ),
                        ),
                      ],
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            error,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: session.isBusy ? null : _submitCreate,
                        icon: session.isBusy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.arrow_forward_rounded),
                        label: Text(
                          session.isBusy
                              ? l10n.onboardingCreatingBtn
                              : l10n.onboardingCreateBtn,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: session.isBusy ? null : _restoreFromVpx,
                        icon: const Icon(Icons.restore_page_outlined),
                        label: Text(l10n.onboardingRestoreVpxBtn),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: session.isBusy
                            ? null
                            : () => showRestoreFromWebDavDialog(context, ref),
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: Text(l10n.onboardingRestoreWebDavBtn),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
