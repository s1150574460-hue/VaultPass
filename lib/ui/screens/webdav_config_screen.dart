import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/vault_repository.dart';
import '../../core/sync/webdav_sync_service.dart';
import '../../state/app_providers.dart';

class WebDavConfigScreen extends ConsumerStatefulWidget {
  const WebDavConfigScreen({
    super.key,
    required this.vault,
  });

  final UnlockedVault vault;

  @override
  ConsumerState<WebDavConfigScreen> createState() => _WebDavConfigScreenState();
}

class _WebDavConfigScreenState extends ConsumerState<WebDavConfigScreen> {
  final _urlCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  final _folderCtrl = TextEditingController(text: '/VaultPass');
  bool _obscure = true;
  bool _autoSyncOnChange = true;
  bool _busy = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  Future<void> _loadExisting() async {
    final cfg = await ref
        .read(vaultSessionProvider.notifier)
        .getWebDavConfig(widget.vault.summary.id);
    if (cfg != null && mounted) {
      _urlCtrl.text = cfg.serverUrl;
      _userCtrl.text = cfg.username;
      _pwdCtrl.text = cfg.password;
      _folderCtrl.text = cfg.remoteFolder;
      setState(() => _autoSyncOnChange = cfg.autoSyncOnChange);
    }
  }

  @override
  void dispose() {
    _pwdCtrl.clear();
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    _folderCtrl.dispose();
    super.dispose();
  }

  WebDavConfig _buildConfig() => WebDavConfig(
        serverUrl: _urlCtrl.text.trim(),
        username: _userCtrl.text.trim(),
        password: _pwdCtrl.text,
        remoteFolder: _folderCtrl.text.trim().isEmpty
            ? '/VaultPass'
            : _folderCtrl.text.trim(),
        autoSyncOnChange: _autoSyncOnChange,
      );

  Future<void> _testConnection() async {
    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      await ref.read(vaultSessionProvider.notifier).testWebDav(_buildConfig());
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = 'WebDAV 连接测试成功！';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _isError = true;
          _statusMsg = e.toString().replaceFirst('WebDavSyncException: ', '');
        });
      }
    }
  }

  Future<void> _saveAndSync() async {
    if (_urlCtrl.text.trim().isEmpty || _userCtrl.text.trim().isEmpty) {
      setState(() {
        _isError = true;
        _statusMsg = '请填写 WebDAV 服务器地址和用户名';
      });
      return;
    }
    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      final notifier = ref.read(vaultSessionProvider.notifier);
      await notifier.saveWebDavConfig(widget.vault.summary.id, _buildConfig());
      final latestVault = ref
              .read(vaultSessionProvider)
              .unlockedVaults[widget.vault.summary.id] ??
          widget.vault;
      final res = await notifier.syncVaultWithWebDav(latestVault);
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg =
              '已保存并同步：拉取 ${res.downloadedItems} 项，上传 ${res.uploadedItems} 项';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _isError = true;
          _statusMsg = e.toString().replaceFirst('WebDavSyncException: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('WebDAV 云同步 · ${widget.vault.summary.name}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '所有数据在本地使用 AES-256-GCM 加密后才上传至你的 WebDAV 服务器（支持坚果云、群晖 NAS、Nextcloud 等）。',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('坚果云预设'),
                        onPressed: () {
                          _urlCtrl.text = 'https://dav.jianguoyun.com/dav';
                        },
                      ),
                      ActionChip(
                        label: const Text('Nextcloud 示例'),
                        onPressed: () {
                          _urlCtrl.text =
                              'https://cloud.example.com/remote.php/dav/files/USER';
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'WebDAV 服务器地址',
              hintText: 'https://dav.jianguoyun.com/dav',
              prefixIcon: Icon(Icons.cloud_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _userCtrl,
            decoration: const InputDecoration(
              labelText: '用户名 / 邮箱',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pwdCtrl,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: '应用专用密码 / WebDAV 密码',
              prefixIcon: const Icon(Icons.password_outlined),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _folderCtrl,
            decoration: const InputDecoration(
              labelText: '远程目录路径',
              hintText: '/VaultPass',
              prefixIcon: Icon(Icons.folder_outlined),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.autorenew_rounded),
            title: const Text('变更后自动同步'),
            subtitle: const Text('新增、编辑或删除条目后自动防抖上传合并（推荐开启）'),
            value: _autoSyncOnChange,
            onChanged: _busy
                ? null
                : (val) => setState(() => _autoSyncOnChange = val),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isError
                    ? Theme.of(context).colorScheme.errorContainer
                    : Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_statusMsg!),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _testConnection,
                  icon: const Icon(Icons.network_check_rounded),
                  label: const Text('测试连接'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _saveAndSync,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded),
                  label: const Text('保存并立即同步'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
