import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/storage/vault_repository.dart';
import '../../core/sync/webdav_sync_service.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../widgets/vp_components.dart';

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
    final l10n = context.l10n;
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
          _statusMsg = l10n.webdavTestSuccess;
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
    final l10n = context.l10n;
    if (_urlCtrl.text.trim().isEmpty || _userCtrl.text.trim().isEmpty) {
      setState(() {
        _isError = true;
        _statusMsg = l10n.webdavRequireUrlAndUser;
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
      if (!mounted) return;
      final latestVault = ref
              .read(vaultSessionProvider)
              .unlockedVaults[widget.vault.summary.id] ??
          widget.vault;
      final res = await notifier.syncVaultWithWebDav(latestVault);
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = l10n.webdavSaveAndSyncDone(
            res.downloadedItems,
            res.uploadedItems,
          );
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
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.webdavConfigTitle(widget.vault.summary.name)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  VpSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.webdavConfigInfo),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ActionChip(
                              label: Text(l10n.webdavPresetJianguoyun),
                              onPressed: () {
                                _urlCtrl.text = 'https://dav.jianguoyun.com/dav';
                              },
                            ),
                            ActionChip(
                              label: Text(l10n.webdavPresetNextcloud),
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
                  const SizedBox(height: 16),
                  VpSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        TextField(
                          controller: _urlCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: l10n.webdavServerUrlLabel,
                            hintText: 'https://dav.jianguoyun.com/dav',
                            prefixIcon:
                                const Icon(LucideIcons.cloud, size: 16.5),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _userCtrl,
                          decoration: InputDecoration(
                            labelText: l10n.webdavUsernameLabel,
                            prefixIcon:
                                const Icon(LucideIcons.user, size: 16.5),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _pwdCtrl,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: l10n.webdavPasswordLabel,
                            prefixIcon:
                                const Icon(LucideIcons.keyRound, size: 16.5),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? LucideIcons.eye
                                    : LucideIcons.eyeOff,
                                size: 16.5,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _folderCtrl,
                          decoration: InputDecoration(
                            labelText: l10n.webdavRemoteDirLabel,
                            hintText: '/VaultPass',
                            prefixIcon:
                                const Icon(LucideIcons.folder, size: 16.5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary:
                              const Icon(LucideIcons.refreshCw, size: 16.5),
                          title: Text(l10n.webdavAutoSyncTitle),
                          subtitle: Text(l10n.webdavAutoSyncSubtitle),
                          value: _autoSyncOnChange,
                          onChanged: _busy
                              ? null
                              : (val) =>
                                  setState(() => _autoSyncOnChange = val),
                        ),
                      ],
                    ),
                  ),
                  if (_statusMsg != null) ...[
                    const SizedBox(height: 16),
                    VpBanner(
                      tone: _isError ? VpBannerTone.danger : VpBannerTone.success,
                      message: _statusMsg!,
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _testConnection,
                          icon: const Icon(LucideIcons.wifi, size: 15.5),
                          label: Text(l10n.webdavTestBtn),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _saveAndSync,
                          icon: _busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(LucideIcons.refreshCw, size: 15.5),
                          label: Text(l10n.webdavSaveAndSyncBtn),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
