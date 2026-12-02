import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/sync/webdav_sync_service.dart';
import '../../state/app_providers.dart';
import 'english_ime_guard.dart';

/// Guides the user through discovering remote `.vpx` vaults on WebDAV (with manual filename fallback)
/// and restoring one onto this device while preserving its original vaultId for seamless sync.
Future<void> showRestoreFromWebDavDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => const _WebDavRestoreDialog(),
  );
}

class _WebDavRestoreDialog extends ConsumerStatefulWidget {
  const _WebDavRestoreDialog();

  @override
  ConsumerState<_WebDavRestoreDialog> createState() =>
      _WebDavRestoreDialogState();
}

class _WebDavRestoreDialogState extends ConsumerState<_WebDavRestoreDialog> {
  final _urlCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  final _folderCtrl = TextEditingController(text: '/VaultPass');
  final _manualIdCtrl = TextEditingController();
  final _masterPwdCtrl = TextEditingController();

  bool _obscureDavPwd = true;
  bool _obscureMaster = true;
  bool _scanning = false;
  bool _restoring = false;
  bool _scanned = false;
  String? _statusError;
  List<RemoteVaultFile> _remoteFiles = const [];
  String? _selectedVaultId;

  @override
  void dispose() {
    _pwdCtrl.clear();
    _masterPwdCtrl.clear();
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    _folderCtrl.dispose();
    _manualIdCtrl.dispose();
    _masterPwdCtrl.dispose();
    super.dispose();
  }

  WebDavConfig _buildConfig() => WebDavConfig(
        serverUrl: _urlCtrl.text.trim(),
        username: _userCtrl.text.trim(),
        password: _pwdCtrl.text,
        remoteFolder: _folderCtrl.text.trim().isEmpty
            ? '/VaultPass'
            : _folderCtrl.text.trim(),
      );

  Future<void> _scanRemote() async {
    if (_urlCtrl.text.trim().isEmpty || _userCtrl.text.trim().isEmpty) {
      setState(() => _statusError = '请先填写 WebDAV 服务器地址和用户名');
      return;
    }
    setState(() {
      _scanning = true;
      _statusError = null;
    });
    try {
      final list = await ref
          .read(vaultSessionProvider.notifier)
          .discoverWebDavVaults(_buildConfig());
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanned = true;
        _remoteFiles = list;
        _selectedVaultId = list.isNotEmpty ? list.first.vaultId : null;
        if (list.isEmpty) {
          _statusError = '目录中暂未发现 .vpx 文件，可在下方手动输入保险库文件名恢复';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanned = true;
        _remoteFiles = const [];
        _statusError = e.toString().replaceFirst('WebDavSyncException: ', '');
      });
    }
  }

  Future<void> _restore() async {
    final targetId = (_selectedVaultId != null && _selectedVaultId!.isNotEmpty)
        ? _selectedVaultId!
        : _manualIdCtrl.text.trim();
    if (targetId.isEmpty) {
      setState(() => _statusError = '请选择或输入要恢复的远端保险库文件 ID');
      return;
    }
    if (_masterPwdCtrl.text.isEmpty) {
      setState(() => _statusError = '请输入该保险库的主密码以解密验证');
      return;
    }

    setState(() {
      _restoring = true;
      _statusError = null;
    });
    try {
      final result = await ref
          .read(vaultSessionProvider.notifier)
          .restoreVaultFromWebDav(
            config: _buildConfig(),
            vaultId: targetId,
            masterPassword: _masterPwdCtrl.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.preservedId
                ? '已从 WebDAV 恢复「${result.vault.summary.name}」并关联原同步 ID'
                : '检测到本地已存在同 ID 保险库，已作为新副本「${result.vault.summary.name}」导入',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _restoring = false;
        _statusError = e
            .toString()
            .replaceFirst('WebDavSyncException: ', '')
            .replaceFirst('VaultDecryptionException: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _scanning || _restoring;
    return AlertDialog(
      title: const Text('从 WebDAV 恢复保险库'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('坚果云预设'),
                    onPressed: busy
                        ? null
                        : () => _urlCtrl.text = 'https://dav.jianguoyun.com/dav',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _urlCtrl,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'WebDAV 服务器地址',
                  hintText: 'https://dav.jianguoyun.com/dav',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _userCtrl,
                enabled: !busy,
                decoration: const InputDecoration(labelText: '用户名 / 邮箱'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _pwdCtrl,
                enabled: !busy,
                obscureText: _obscureDavPwd,
                decoration: InputDecoration(
                  labelText: '应用专用密码 / WebDAV 密码',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureDavPwd
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscureDavPwd = !_obscureDavPwd),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _folderCtrl,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: '远程目录路径',
                  hintText: '/VaultPass',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: busy ? null : _scanRemote,
                icon: _scanning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.travel_explore_rounded),
                label: Text(_scanning ? '正在扫描...' : '扫描远端保险库 (.vpx / 增量目录)'),
              ),
              if (_remoteFiles.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '发现 ${_remoteFiles.length} 个远端保险库：',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                RadioGroup<String>(
                  groupValue: _selectedVaultId,
                  onChanged: busy
                      ? (_) {}
                      : (v) => setState(() => _selectedVaultId = v),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: _remoteFiles.map((file) {
                      final meta = <String>[
                        if (file.contentLength != null)
                          '${(file.contentLength! / 1024).toStringAsFixed(1)} KB',
                        if (file.lastModified != null)
                          DateFormat('yyyy-MM-dd HH:mm')
                              .format(file.lastModified!.toLocal()),
                      ].join(' · ');
                      return RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: file.vaultId,
                        title: Text(file.fileName),
                        subtitle: meta.isEmpty ? null : Text(meta),
                      );
                    }).toList(),
                  ),
                ),
              ],
              if (_scanned && _remoteFiles.isEmpty) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _manualIdCtrl,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    labelText: '手动输入远端文件名或保险库 ID',
                    hintText: '例如：6f1a2b3c-... 或 myvault.vpx',
                  ),
                ),
              ],
              if (_remoteFiles.isNotEmpty || _scanned) ...[
                const SizedBox(height: 10),
                EnglishImeGuard(
                  child: TextField(
                    controller: _masterPwdCtrl,
                    enabled: !busy,
                    obscureText: _obscureMaster,
                    decoration: InputDecoration(
                      labelText: '保险库主密码',
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureMaster
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureMaster = !_obscureMaster),
                      ),
                    ),
                  ),
                ),
              ],
              if (_statusError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _statusError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: busy || (!_scanned && _remoteFiles.isEmpty)
              ? null
              : _restore,
          child: Text(_restoring ? '正在恢复...' : '拉取并解锁'),
        ),
      ],
    );
  }
}
