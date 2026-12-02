import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/crypto/vault_crypto.dart';
import '../../core/ipc/browser_extension_registrar.dart';
import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../core/storage/vault_repository.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/english_ime_guard.dart';
import '../widgets/import_export_dialogs.dart';
import '../widgets/sidebar_nav.dart';
import '../widgets/webdav_restore_dialog.dart';
import 'password_generator_screen.dart';
import 'webdav_config_screen.dart';

enum _SettingsSection {
  securityAndAutofill('安全与自动填充', Icons.shield_outlined, AppTheme.brandBlue),
  vaults('保险库管理', Icons.folder_special_outlined, Color(0xFF0284C7)),
  browserIpc('浏览器扩展与安全 IPC', Icons.extension_outlined, Color(0xFF7C3AED)),
  backupAndMigration('备份与迁移', Icons.sync_alt_rounded, AppTheme.brandEmerald),
  appearanceAndAbout('外观与关于', Icons.palette_outlined, AppTheme.brandAmber);

  const _SettingsSection(this.title, this.icon, this.accentColor);
  final String title;
  final IconData icon;
  final Color accentColor;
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
        builder: (ctx) => AlertDialog(
          title: const Text('新建保险库'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration:
                    const InputDecoration(labelText: '保险库名称（如：工作、家庭）'),
              ),
              const SizedBox(height: 12),
              EnglishImeGuard(
                child: TextField(
                  controller: pwdCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: '主密码（至少 8 位）'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('创建'),
            ),
          ],
        ),
      );
      if (ok == true) {
        final name = nameCtrl.text;
        final pwd = pwdCtrl.text;
        if (pwd.length >= 8) {
          await ref.read(vaultSessionProvider.notifier).createAdditionalVault(
                name: name,
                masterPassword: pwd,
              );
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('主密码至少需要 8 位字符')),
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
        builder: (ctx) => AlertDialog(
          title: Text('修改「${vault.summary.name}」主密码'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EnglishImeGuard(
                child: TextField(
                  controller: oldCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: '当前主密码'),
                ),
              ),
              const SizedBox(height: 10),
              EnglishImeGuard(
                child: TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: '新主密码（至少 8 位）'),
                ),
              ),
              const SizedBox(height: 10),
              EnglishImeGuard(
                child: TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: '确认新主密码'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('确认修改'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      final oldPwd = oldCtrl.text;
      final newPwd = newCtrl.text;
      final confirmPwd = confirmCtrl.text;
      if (newPwd.length < 8 || newPwd != confirmPwd) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('新密码需至少 8 位且两次输入一致')),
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
        SnackBar(content: Text(err ?? '主密码已更新')),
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
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> submit() async {
              if (saving) return;
              final pin = pinCtrl.text;
              final confirm = confirmCtrl.text;
              if (pin.length < 4 || pin.length > 16 || pin.trim().isEmpty) {
                setDialogState(() => errMsg = 'PIN 码长度需为 4 至 16 位且不能全为空白');
                return;
              }
              if (pin != confirm) {
                setDialogState(() => errMsg = '两次输入的 PIN 码不一致');
                return;
              }
              setDialogState(() {
                saving = true;
                errMsg = null;
              });
              final err = await ref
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
                vault.summary.pinEnabled ? '修改快捷 PIN 码' : '设置快捷 PIN 码',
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
                          labelText: '输入新 PIN 码（4–16 位）',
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
                          labelText: '确认 PIN 码',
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
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: saving ? null : submit,
                  child: Text(saving ? '保存中...' : '确定'),
                ),
              ],
            );
          },
        ),
      );
      if (ok == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('快捷 PIN 码已保存')),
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
        builder: (ctx) => AlertDialog(
          title: const Text('重命名保险库'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: '新保险库名称'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('保存'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      final newName = ctrl.text.trim();
      if (newName.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('保险库名称不能为空')),
        );
        return;
      }
      await ref.read(vaultSessionProvider.notifier).renameVault(vault, newName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已重命名为「$newName」')),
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
        builder: (ctx) => AlertDialog(
          title: const Text('注册浏览器 Native Messaging Host'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '• Firefox 扩展 (vaultpass@vaultpass.app) 将自动注册，无需额外 ID；\n'
                  '• Chrome / Edge 请在扩展管理页面加载 browser_extension 目录后，复制 32 位扩展 ID 填入下方（可逗号分隔多个）。',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  decoration: const InputDecoration(
                    labelText: 'Chrome / Edge 扩展 ID（32 位字母，可选）',
                    hintText: '例如：abcdefghijklmnopqrstuvwxyzabcdef',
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('写入配置并注册'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      final res = await ref
          .read(vaultSessionProvider.notifier)
          .registerBrowserExtensions(ctrl.text);
      if (!mounted) return;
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
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> submit() async {
              if (verifying) return;
              final input = confirmCtrl.text;
              if (needMasterPwd) {
                if (input.isEmpty) {
                  setDialogState(() => errMsg = '请输入主密码以确认删除');
                  return;
                }
                setDialogState(() {
                  verifying = true;
                  errMsg = null;
                });
                final ok = await ref
                    .read(vaultSessionProvider.notifier)
                    .verifyMasterPassword(unlockedVault, input);
                if (!ctx.mounted) return;
                if (!ok) {
                  setDialogState(() {
                    verifying = false;
                    errMsg = '主密码验证失败';
                  });
                  return;
                }
                Navigator.pop(ctx, true);
              } else {
                if (input.trim() != summary.name) {
                  setDialogState(
                    () => errMsg = '请准确输入保险库名称「${summary.name}」',
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              }
            }

            return AlertDialog(
              title: Text('删除保险库「${summary.name}」'),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '此操作将永久删除本设备上的 .vpx 保险库文件与本地生物识别/WebDAV 凭据且无法恢复（若此前同步至 WebDAV，云端副本不会被删除）。',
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
                          decoration: const InputDecoration(
                            labelText: '输入主密码确认删除',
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
                          labelText: '输入「${summary.name}」确认删除',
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
                  child: const Text('取消'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                    foregroundColor: Theme.of(ctx).colorScheme.onError,
                  ),
                  onPressed: verifying ? null : submit,
                  child: Text(verifying ? '验证中...' : '确认删除'),
                ),
              ],
            );
          },
        ),
      );
      if (confirmed == true && mounted) {
        await ref.read(vaultSessionProvider.notifier).deleteVault(summary);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已删除保险库「${summary.name}」')),
          );
        }
      }
    } finally {
      confirmCtrl.clear();
      confirmCtrl.dispose();
    }
  }

  String _backingSubtitle(String backing, bool enabled) {
    if (!enabled) {
      return PlatformBridge.isAndroid
          ? '开启后将通过 Keystore + 生物识别芯片强绑定密钥（重启后强制主密码）'
          : '开启后将通过 TPM / CNG 不可导出密钥封存解锁凭据（重启后强制主密码）';
    }
    return switch (backing) {
      'strongbox' => 'StrongBox 独立安全芯片绑定（重启系统后仍强制主密码）',
      'tee' => 'Android TEE 硬件密钥库绑定（重启系统后仍强制主密码）',
      'tpm_cng' => 'Windows TPM 2.0 硬件密钥绑定（重启系统后仍强制主密码）',
      'software_cng' => 'Windows CNG 不可导出密钥保护（设备无可用 TPM；重启后强制主密码）',
      'legacy' => '旧版兼容模式（建议关闭并重新开启以升级硬件加密绑定）',
      _ => '重启系统后始终强制验证主密码',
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
      final attText =
          (res.downloadedAttachments > 0 || res.uploadedAttachments > 0)
              ? '，附件 ↓${res.downloadedAttachments}/↑${res.uploadedAttachments}'
              : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${res.incrementalUsed ? '增量同步完成' : '同步完成'}：下载 ${res.downloadedItems} 项，上传 ${res.uploadedItems} 项$attText',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('同步失败: $e')),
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

  Widget _buildDialogLayout(
    BuildContext context, {
    required VaultSessionState session,
    required AppSettingsState settings,
    required SettingsNotifier settingsNotifier,
    required VaultSessionNotifier vaultNotifier,
    required UnlockedVault? activeVault,
  }) {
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
              _buildSubGroupHeader(context, '桌面与运行'),
            if (PlatformBridge.isAndroid)
              _SettingsActionCard(
                title: 'Android 系统自动填充服务',
                subtitle: _autofillEnabled ? '已启用' : '未启用（点击前往系统开启）',
                trailing: TextButton(
                  onPressed: () async {
                    await PlatformBridge.requestEnableAutofillService();
                    await Future<void>.delayed(const Duration(seconds: 1));
                    _refreshAutofillStatus();
                  },
                  child: Text(_autofillEnabled ? '刷新状态' : '去开启'),
                ),
              ),
            if (PlatformBridge.isWindows) ...[
              _SettingsSwitchCard(
                title: '关闭窗口时最小化到系统托盘',
                subtitle: '保持后台托盘驻留，可通过托盘图标或 Ctrl+Alt+V 随时唤起',
                value: settings.minimizeToTrayOnClose,
                onChanged: settingsNotifier.setMinimizeToTrayOnClose,
              ),
              _SettingsSwitchCard(
                title: '全局快捷键唤起悬浮助手 (Ctrl+Alt+V)',
                subtitle: '任意桌面应用中按下 Ctrl+Alt+V 快速搜索并复制账号、密码与 2FA',
                value: settings.enableGlobalAssistantHotkey,
                onChanged: (v) async {
                  final ok = await settingsNotifier
                      .setEnableGlobalAssistantHotkey(v);
                  if (!ok && v && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          '全局快捷键 Ctrl+Alt+V 注册失败，可能已被其他软件占用',
                        ),
                      ),
                    );
                  }
                },
              ),
              _SettingsActionCard(
                title: '打开桌面悬浮快捷助手',
                subtitle: '切换为置顶紧凑小窗模式（Esc 可快速隐藏回托盘）',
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
            _buildSubGroupHeader(context, '安全与锁定'),
            if (PlatformBridge.isWindows)
              _SettingsSwitchCard(
                title: '系统锁屏或休眠时自动锁定',
                subtitle: '按下 Win+L 锁屏、切换桌面或系统进入睡眠/休眠时立即锁定保险库',
                value: settings.lockOnSystemLock,
                onChanged: settingsNotifier.setLockOnSystemLock,
              ),
            if (PlatformBridge.isAndroid || PlatformBridge.isWindows)
              _SettingsSwitchCard(
                title: PlatformBridge.isAndroid
                    ? '禁止截屏与最近任务预览'
                    : '禁止截屏与屏幕录制保护',
                subtitle: PlatformBridge.isAndroid
                    ? '开启 Android FLAG_SECURE 保护敏感界面'
                    : '启用 Windows 窗口防捕获保护（使用远程桌面/虚拟显示器时请保持关闭，否则窗口不可见）',
                value: settings.flagSecure,
                onChanged: settingsNotifier.setFlagSecure,
              ),
            _SettingsSwitchCard(
              title: '每次启动应用先验证主密码',
              subtitle: '重新打开软件时禁止直接使用 PIN / 生物识别解锁（系统重启后始终强制主密码）',
              value: settings.requireMasterPasswordOnAppStart,
              onChanged: settingsNotifier.setRequireMasterPasswordOnAppStart,
            ),
            _SettingsActionCard(
              title: '无操作自动锁定',
              trailing: DropdownButton<int>(
                value: settings.autoLockMinutes,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('1 分钟')),
                  DropdownMenuItem(value: 5, child: Text('5 分钟')),
                  DropdownMenuItem(value: 15, child: Text('15 分钟')),
                  DropdownMenuItem(value: 0, child: Text('从不')),
                ],
                onChanged: (v) {
                  if (v != null) settingsNotifier.setAutoLockMinutes(v);
                },
              ),
            ),
            _SettingsActionCard(
              title: '剪贴板自动清除',
              trailing: DropdownButton<int>(
                value: settings.clipboardClearSeconds,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 15, child: Text('15 秒')),
                  DropdownMenuItem(value: 30, child: Text('30 秒')),
                  DropdownMenuItem(value: 60, child: Text('60 秒')),
                  DropdownMenuItem(value: 0, child: Text('关闭')),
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
                '当前保险库 (${activeVault.summary.name})',
              ),
              FutureBuilder<String>(
                future: _getBackingFuture(vaultNotifier, activeVault.summary),
                builder: (ctx, snap) => _SettingsSwitchCard(
                  title: PlatformBridge.isDesktop
                      ? 'Windows Hello 快捷解锁（含设备 PIN）'
                      : '指纹 / 面容解锁',
                  subtitle: _backingSubtitle(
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
                title: 'PIN 码快捷解锁',
                subtitle: activeVault.summary.pinEnabled
                    ? '已启用（自动锁定后打开应用时可直接输入 PIN 码解锁）'
                    : '设置 4–16 位应用内 PIN 码，自动锁定后无需系统弹窗直接输入解锁',
                value: activeVault.summary.pinEnabled,
                onChanged: (v) async {
                  if (v) {
                    await _setupQuickPinDialog(activeVault);
                  } else {
                    await vaultNotifier.disableQuickPin(activeVault);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('已关闭快捷 PIN 码解锁')),
                      );
                    }
                  }
                },
              ),
              if (activeVault.summary.pinEnabled)
                _SettingsActionCard(
                  title: '修改快捷 PIN 码',
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => _setupQuickPinDialog(activeVault),
                ),
              _SettingsActionCard(
                title: '修改主密码',
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => _changeMasterPasswordDialog(activeVault),
              ),
              _SettingsActionCard(
                title: 'WebDAV 云同步配置',
                subtitle: activeVault.summary.lastSyncedAt == null
                    ? '尚未同步'
                    : '上次同步: ${activeVault.summary.lastSyncedAt!.toLocal()}',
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
                  title: '立即同步此保险库',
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
                title: '创建新保险库（多库隔离）',
                trailing: Icon(
                  Icons.add_box_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: _createNewVaultDialog,
              ),
              _SettingsActionCard(
                title: '从 WebDAV 发现并恢复保险库',
                trailing: Icon(
                  Icons.cloud_download_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => showRestoreFromWebDavDialog(context, ref),
              ),
            ],
            if (session.vaults.isNotEmpty) ...[
              _buildSubGroupHeader(
                context,
                '全部保险库管理 (${session.vaults.length})',
              ),
              ...session.vaults.map((v) {
                final unlocked = session.unlockedVaults[v.id];
                final isUnlocked = unlocked != null;
                return _SettingsActionCard(
                  leading: Icon(
                    isUnlocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                    color: isUnlocked ? colorScheme.primary : null,
                  ),
                  title: v.name,
                  subtitle:
                      '${isUnlocked ? '已解锁 (${unlocked.data.items.where((i) => !i.isDeleted).length} 项)' : '已锁定'}'
                      '${v.webDavEnabled ? ' · WebDAV' : ''}',
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      if (!isUnlocked)
                        IconButton(
                          tooltip: '解锁保险库',
                          icon: const Icon(Icons.key_rounded),
                          onPressed: () =>
                              showUnlockVaultDialog(context, ref, v),
                        )
                      else ...[
                        IconButton(
                          tooltip: '切换为主视图',
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          onPressed: () => vaultNotifier.selectVault(v.id),
                        ),
                        IconButton(
                          tooltip: '重命名',
                          icon: const Icon(Icons.drive_file_rename_outline),
                          onPressed: () => _renameVaultDialog(unlocked),
                        ),
                      ],
                      IconButton(
                        tooltip: '删除保险库',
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
            _buildSubGroupHeader(context, 'Native Messaging Host'),
            _SettingsActionCard(
              title: '配置 Chrome / Edge / Firefox 扩展通信',
              subtitle:
                  BrowserExtensionRegistrar.resolveNmhExecutablePath() != null
                      ? 'Same-SID Named Pipe + X25519 + AES-256-GCM 已就绪'
                      : '未检测到 vaultpass-nmh.exe（请构建后注册）',
              trailing: FilledButton.tonal(
                onPressed: _registerBrowserHostDialog,
                child: const Text('注册 Host'),
              ),
            ),
            _buildSubGroupHeader(context, '已配对浏览器'),
            if (session.pairedBrowsers.isEmpty)
              const _SettingsActionCard(
                leading: Icon(Icons.link_off_rounded),
                title: '暂无已配对浏览器',
                subtitle: '在浏览器扩展点击连接时，将弹出 6 位配对码进行首次绑定',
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
                      '撤销授权',
                      style: TextStyle(color: colorScheme.error),
                    ),
                  ),
                ),
              ),
          ];

        case _SettingsSection.backupAndMigration:
          return [
            _buildSubGroupHeader(context, '导入与导出'),
            _SettingsActionCard(
              leading: const Icon(Icons.file_upload_outlined),
              title: '导入密码文件（CSV / JSON / TXT）',
              subtitle: '支持 Enpass、Chrome、Bitwarden 及 VaultPass 导出文件',
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => showImportPasswordFileFlow(context, ref),
            ),
            if (activeVault != null)
              _SettingsActionCard(
                leading: const Icon(Icons.file_download_outlined),
                title: '导出密码（选择文件格式）',
                subtitle: '支持 .vpx 加密备份与 .json / .csv / .txt（需验证主密码）',
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onTap: () => showExportVaultFlow(context, ref, activeVault),
              ),
          ];

        case _SettingsSection.appearanceAndAbout:
          return [
            _buildSubGroupHeader(context, '外观与工具'),
            _SettingsActionCard(
              leading: const Icon(Icons.brightness_6_outlined),
              title: '界面主题',
              trailing: DropdownButton<ThemeMode>(
                value: settings.themeMode,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('跟随系统'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text('浅色'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text('深色'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) settingsNotifier.setThemeMode(v);
                },
              ),
            ),
            _SettingsActionCard(
              leading: const Icon(Icons.password_rounded),
              title: '强密码生成器',
              subtitle: '随机高熵密码与易记短语生成',
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PasswordGeneratorScreen(),
                ),
              ),
            ),
            _buildSubGroupHeader(context, '关于'),
            _SettingsActionCard(
              leading: const Icon(Icons.info_outline_rounded),
              title: 'VaultPass 跨平台密码管理器',
              subtitle:
                  'v${AppInfo.version} · Argon2id + AES-256-GCM · SQLCipher (FTS5)\n'
                  '${VaultCrypto.isNativeCryptoActive ? 'Rust 原生加密引擎 (mlock + zxcvbn)' : 'Dart 兼容加密引擎'}',
            ),
          ];
      }
    }

    return Material(
      color: canvasBg,
      elevation: 14,
      shadowColor: Colors.black38,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          // Left Settings Navigation Sidebar
          Container(
            width: 224,
            color: sidebarBg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 18, 16, 12),
                  child: Text(
                    '设置',
                    style: TextStyle(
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
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF4F46E5),
                              Color(0xFF2563EB),
                            ],
                          ),
                        ),
                        child: const Icon(
                          Icons.shield_rounded,
                          color: Colors.white,
                          size: 22,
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
                              ? AppTheme.selectedTileBg(context)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () =>
                                setState(() => _selectedSection = sec),
                            child: SizedBox(
                              height: 38,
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
                                          ? AppTheme.brandBlue
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  Icon(
                                    sec.icon,
                                    size: 18,
                                    color: sec.accentColor,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      sec.title,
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
          VerticalDivider(width: 1, thickness: 1, color: borderColor),
          // Right Section Panel
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          activeSection.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Material(
                        color: AppTheme.isDark(context)
                            ? colorScheme.surfaceContainerHighest
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: borderColor),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => Navigator.of(context).pop(),
                          child: const Tooltip(
                            message: '关闭设置',
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: Icon(Icons.close_rounded, size: 18),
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
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('设置与同步'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.password_rounded),
              title: const Text('强密码生成器'),
              subtitle: const Text('随机高熵密码与易记短语生成'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PasswordGeneratorScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (activeVault != null) ...[
            Text(
              '当前保险库 (${activeVault.summary.name})',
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
                            ? 'Windows Hello 快捷解锁（含设备 PIN）'
                            : '指纹 / 面容解锁',
                      ),
                      subtitle: Text(
                        _backingSubtitle(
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
                    title: const Text('PIN 码快捷解锁'),
                    subtitle: Text(
                      activeVault.summary.pinEnabled
                          ? '已启用（自动锁定后打开应用时可直接输入 PIN 码解锁）'
                          : '设置 4–16 位应用内 PIN 码，自动锁定后无需系统弹窗直接输入解锁',
                    ),
                    value: activeVault.summary.pinEnabled,
                    onChanged: (v) async {
                      if (v) {
                        await _setupQuickPinDialog(activeVault);
                      } else {
                        await vaultNotifier.disableQuickPin(activeVault);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已关闭快捷 PIN 码解锁')),
                          );
                        }
                      }
                    },
                  ),
                  if (activeVault.summary.pinEnabled)
                    ListTile(
                      leading: const Icon(Icons.password_outlined),
                      title: const Text('修改快捷 PIN 码'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _setupQuickPinDialog(activeVault),
                    ),
                  ListTile(
                    leading: const Icon(Icons.key_rounded),
                    title: const Text('修改主密码'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _changeMasterPasswordDialog(activeVault),
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_sync_outlined),
                    title: const Text('WebDAV 云同步配置'),
                    subtitle: Text(
                      activeVault.summary.lastSyncedAt == null
                          ? '尚未同步'
                          : '上次同步: ${activeVault.summary.lastSyncedAt!.toLocal()}',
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
                      title: const Text('立即同步此保险库'),
                      onTap: _syncing
                          ? null
                          : () async {
                              setState(() => _syncing = true);
                              try {
                                final res = await vaultNotifier
                                    .syncVaultWithWebDav(activeVault);
                                if (!context.mounted) return;
                                final attText = (res.downloadedAttachments > 0 ||
                                        res.uploadedAttachments > 0)
                                    ? '，附件 ↓${res.downloadedAttachments}/↑${res.uploadedAttachments}'
                                    : '';
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${res.incrementalUsed ? '增量同步完成' : '同步完成'}：下载 ${res.downloadedItems} 项，上传 ${res.uploadedItems} 项$attText',
                                    ),
                                  ),
                                );
                              } catch (e) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('同步失败: $e')),
                                );
                              } finally {
                                if (mounted) setState(() => _syncing = false);
                              }
                            },
                    ),
                  ListTile(
                    leading: const Icon(Icons.add_box_outlined),
                    title: const Text('创建新保险库（多库隔离）'),
                    onTap: _createNewVaultDialog,
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_download_outlined),
                    title: const Text('从 WebDAV 发现并恢复保险库'),
                    onTap: () => showRestoreFromWebDavDialog(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (session.vaults.isNotEmpty) ...[
            Text(
              '全部保险库管理 (${session.vaults.length})',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: session.vaults.map((v) {
                  final unlocked = session.unlockedVaults[v.id];
                  final isUnlocked = unlocked != null;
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
                      '${isUnlocked ? '已解锁 (${unlocked.data.items.where((i) => !i.isDeleted).length} 项)' : '已锁定'}'
                      '${v.webDavEnabled ? ' · WebDAV' : ''}',
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        if (!isUnlocked)
                          IconButton(
                            tooltip: '解锁保险库',
                            icon: const Icon(Icons.key_rounded),
                            onPressed: () =>
                                showUnlockVaultDialog(context, ref, v),
                          )
                        else ...[
                          IconButton(
                            tooltip: '切换为主视图',
                            icon: const Icon(Icons.check_circle_outline_rounded),
                            onPressed: () => vaultNotifier.selectVault(v.id),
                          ),
                          IconButton(
                            tooltip: '重命名',
                            icon: const Icon(Icons.drive_file_rename_outline),
                            onPressed: () => _renameVaultDialog(unlocked),
                          ),
                        ],
                        IconButton(
                          tooltip: '删除保险库',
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
          Text('安全与自动填充', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                if (PlatformBridge.isAndroid)
                  ListTile(
                    leading: const Icon(Icons.auto_fix_high_rounded),
                    title: const Text('Android 系统自动填充服务'),
                    subtitle: Text(_autofillEnabled ? '已启用' : '未启用（点击前往系统开启）'),
                    trailing: TextButton(
                      onPressed: () async {
                        await PlatformBridge.requestEnableAutofillService();
                        await Future<void>.delayed(const Duration(seconds: 1));
                        _refreshAutofillStatus();
                      },
                      child: Text(_autofillEnabled ? '刷新状态' : '去开启'),
                    ),
                  ),
                if (PlatformBridge.isAndroid || PlatformBridge.isWindows)
                  SwitchListTile(
                    secondary: const Icon(Icons.screenshot_monitor_outlined),
                    title: Text(
                      PlatformBridge.isAndroid
                          ? '禁止截屏与最近任务预览'
                          : '禁止截屏与屏幕录制保护',
                    ),
                    subtitle: Text(
                      PlatformBridge.isAndroid
                          ? '开启 Android FLAG_SECURE 保护敏感界面'
                          : '启用 Windows 窗口防捕获保护（使用远程桌面/虚拟显示器时请保持关闭，否则窗口不可见）',
                    ),
                    value: settings.flagSecure,
                    onChanged: settingsNotifier.setFlagSecure,
                  ),
                if (PlatformBridge.isWindows) ...[
                  SwitchListTile(
                    secondary: const Icon(Icons.desktop_access_disabled_outlined),
                    title: const Text('系统锁屏或休眠时自动锁定'),
                    subtitle: const Text(
                      '按下 Win+L 锁屏、切换桌面或系统进入睡眠/休眠时立即锁定保险库',
                    ),
                    value: settings.lockOnSystemLock,
                    onChanged: settingsNotifier.setLockOnSystemLock,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.minimize_rounded),
                    title: const Text('关闭窗口时最小化到系统托盘'),
                    subtitle: const Text(
                      '保持后台托盘驻留，可通过托盘图标或 Ctrl+Alt+V 随时唤起',
                    ),
                    value: settings.minimizeToTrayOnClose,
                    onChanged: settingsNotifier.setMinimizeToTrayOnClose,
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.bolt_rounded),
                    title: const Text('全局快捷键唤起悬浮助手 (Ctrl+Alt+V)'),
                    subtitle: const Text(
                      '任意桌面应用中按下 Ctrl+Alt+V 快速搜索并复制账号、密码与 2FA',
                    ),
                    value: settings.enableGlobalAssistantHotkey,
                    onChanged: (v) async {
                      final ok = await settingsNotifier
                          .setEnableGlobalAssistantHotkey(v);
                      if (!ok && v && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              '全局快捷键 Ctrl+Alt+V 注册失败，可能已被其他软件占用',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.picture_in_picture_alt_rounded),
                    title: const Text('打开桌面悬浮快捷助手'),
                    subtitle: const Text('切换为置顶紧凑小窗模式（Esc 可快速隐藏回托盘）'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => vaultNotifier.openAssistantMode(),
                  ),
                ],
                SwitchListTile(
                  secondary: const Icon(Icons.lock_person_outlined),
                  title: const Text('每次启动应用先验证主密码'),
                  subtitle: const Text(
                    '重新打开软件时禁止直接使用 PIN / 生物识别解锁（系统重启后始终强制主密码）',
                  ),
                  value: settings.requireMasterPasswordOnAppStart,
                  onChanged:
                      settingsNotifier.setRequireMasterPasswordOnAppStart,
                ),
                ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: const Text('无操作自动锁定'),
                  trailing: DropdownButton<int>(
                    value: settings.autoLockMinutes,
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 分钟')),
                      DropdownMenuItem(value: 5, child: Text('5 分钟')),
                      DropdownMenuItem(value: 15, child: Text('15 分钟')),
                      DropdownMenuItem(value: 0, child: Text('从不')),
                    ],
                    onChanged: (v) {
                      if (v != null) settingsNotifier.setAutoLockMinutes(v);
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.content_paste_off_outlined),
                  title: const Text('剪贴板自动清除'),
                  trailing: DropdownButton<int>(
                    value: settings.clipboardClearSeconds,
                    items: const [
                      DropdownMenuItem(value: 15, child: Text('15 秒')),
                      DropdownMenuItem(value: 30, child: Text('30 秒')),
                      DropdownMenuItem(value: 60, child: Text('60 秒')),
                      DropdownMenuItem(value: 0, child: Text('关闭')),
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
            Text('浏览器扩展与安全 IPC', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.extension_outlined),
                    title: const Text('配置 Chrome / Edge / Firefox 扩展通信'),
                    subtitle: Text(
                      BrowserExtensionRegistrar.resolveNmhExecutablePath() != null
                          ? 'Same-SID Named Pipe + X25519 + AES-256-GCM 已就绪'
                          : '未检测到 vaultpass-nmh.exe（请构建后注册）',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: _registerBrowserHostDialog,
                      child: const Text('注册 Host'),
                    ),
                  ),
                  if (session.pairedBrowsers.isEmpty)
                    const ListTile(
                      leading: Icon(Icons.link_off_rounded),
                      title: Text('暂无已配对浏览器'),
                      subtitle: Text('在浏览器扩展点击连接时，将弹出 6 位配对码进行首次绑定'),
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
                            '撤销授权',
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
            Text('备份与迁移', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.file_upload_outlined),
                    title: const Text('导入密码文件（CSV / JSON / TXT）'),
                    subtitle: const Text(
                      '支持 Enpass、Chrome、Bitwarden 及 VaultPass 导出文件',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showImportPasswordFileFlow(context, ref),
                  ),
                  ListTile(
                    leading: const Icon(Icons.file_download_outlined),
                    title: const Text('导出密码（选择文件格式）'),
                    subtitle: const Text(
                      '支持 .vpx 加密备份与 .json / .csv / .txt（需验证主密码）',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () =>
                        showExportVaultFlow(context, ref, activeVault),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Text('外观与关于', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: const Text('界面主题'),
                  trailing: DropdownButton<ThemeMode>(
                    value: settings.themeMode,
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('跟随系统'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('浅色'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('深色'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) settingsNotifier.setThemeMode(v);
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('VaultPass 跨平台密码管理器'),
                  subtitle: Text(
                    'v${AppInfo.version} · Argon2id + AES-256-GCM · SQLCipher (FTS5)\n'
                    '${VaultCrypto.isNativeCryptoActive ? 'Rust 原生加密引擎 (mlock + zxcvbn)' : 'Dart 兼容加密引擎'}',
                  ),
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
    final isDark = AppTheme.isDark(context);
    final borderColor = AppTheme.borderColor(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? colorScheme.surface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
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
            value ? '开启' : '关闭',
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
    final isDark = AppTheme.isDark(context);
    final borderColor = AppTheme.borderColor(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isDark ? colorScheme.surface : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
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
        ),
      ),
    );
  }
}
