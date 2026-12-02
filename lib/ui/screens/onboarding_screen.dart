import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/platform_bridge.dart';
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
  final _nameCtrl = TextEditingController(text: '个人保险库');
  final _pwdCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure = true;
  bool _enableBiometric = true;
  bool _biometricSupported = false;
  String? _localError;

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
    final pwd = _pwdCtrl.text;
    final confirm = _confirmCtrl.text;
    if (pwd.length < 8) {
      setState(() => _localError = '主密码建议至少 8 个字符');
      return;
    }
    if (pwd != confirm) {
      setState(() => _localError = '两次输入的主密码不一致');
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
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.any,
      dialogTitle: '选择 .vpx 加密备份文件',
    );
    if (picked == null || picked.files.single.path == null || !mounted) return;

    final filePath = picked.files.single.path!;
    final pwdCtrl = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('输入备份主密码'),
          content: EnglishImeGuard(
            activeOnMount: true,
            child: TextField(
              controller: pwdCtrl,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '主密码',
                hintText: '输入该 .vpx 保险库的主密码',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('恢复'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      try {
        await ref
            .read(vaultSessionProvider.notifier)
            .importEncryptedVaultFile(filePath, pwdCtrl.text);
      } catch (e) {
        if (mounted) {
          setState(() => _localError = '恢复失败: $e');
        }
      }
    } finally {
      pwdCtrl.clear();
      pwdCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(vaultSessionProvider);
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
                                  'VaultPass',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  '离线优先 · Argon2id + AES-256-GCM',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        '你的所有密码均在本地加密存储，不依赖中心服务器。请设置主密码——忘记主密码将无法恢复数据。',
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: '保险库名称',
                          prefixIcon: Icon(Icons.folder_special_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      EnglishImeGuard(
                        child: TextField(
                          controller: _pwdCtrl,
                          obscureText: _obscure,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: '设置主密码',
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
                      PasswordStrengthMeter(password: _pwdCtrl.text),
                      const SizedBox(height: 14),
                      EnglishImeGuard(
                        child: TextField(
                          controller: _confirmCtrl,
                          obscureText: _obscure,
                          decoration: const InputDecoration(
                            labelText: '确认主密码',
                            prefixIcon:
                                Icon(Icons.check_circle_outline_rounded),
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
                                ? '启用 Windows Hello 快捷解锁（可选）'
                                : '启用指纹 / 面容快速解锁',
                          ),
                          subtitle: Text(
                            PlatformBridge.isDesktop
                                ? '可能允许系统 PIN 解锁；重启电脑或重启软件后仍强制要求主密码'
                                : '使用系统安全硬件密钥库保管解锁凭据（重启设备后仍需先验证主密码）',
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
                          session.isBusy ? '正在派生密钥...' : '创建保险库并开始',
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: session.isBusy ? null : _restoreFromVpx,
                        icon: const Icon(Icons.restore_page_outlined),
                        label: const Text('从 .vpx 加密备份恢复'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: session.isBusy
                            ? null
                            : () => showRestoreFromWebDavDialog(context, ref),
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: const Text('从 WebDAV 云端恢复'),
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
