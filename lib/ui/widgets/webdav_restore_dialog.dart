import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/sync/webdav_sync_service.dart';
import '../../l10n/l10n.dart';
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
  final _vaultNameCtrl = TextEditingController();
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
    _vaultNameCtrl.dispose();
    _masterPwdCtrl.dispose();
    super.dispose();
  }

  static final DateFormat _modifiedFmt = DateFormat('yyyy-MM-dd HH:mm');

  WebDavConfig _buildConfig() => WebDavConfig(
        serverUrl: _urlCtrl.text.trim(),
        username: _userCtrl.text.trim(),
        password: _pwdCtrl.text,
        remoteFolder: _folderCtrl.text.trim().isEmpty
            ? '/VaultPass'
            : _folderCtrl.text.trim(),
      );

  Future<void> _scanRemote() async {
    final l10n = context.l10n;
    if (_urlCtrl.text.trim().isEmpty || _userCtrl.text.trim().isEmpty) {
      setState(() => _statusError = l10n.webdavRequireUrlAndUser);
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
          _statusError = l10n.webdavRestoreNoFiles;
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
    final l10n = context.l10n;
    final targetId = (_selectedVaultId != null && _selectedVaultId!.isNotEmpty)
        ? _selectedVaultId!
        : _manualIdCtrl.text.trim();
    if (targetId.isEmpty) {
      setState(() => _statusError = l10n.webdavRestoreMissingId);
      return;
    }
    if (_masterPwdCtrl.text.isEmpty) {
      setState(() => _statusError = l10n.webdavRestoreMissingPwd);
      return;
    }

    setState(() {
      _restoring = true;
      _statusError = null;
    });
    try {
      final overrideName = _vaultNameCtrl.text.trim();
      final result = await ref
          .read(vaultSessionProvider.notifier)
          .restoreVaultFromWebDav(
            config: _buildConfig(),
            vaultId: targetId,
            masterPassword: _masterPwdCtrl.text,
            overrideName: overrideName.isEmpty ? null : overrideName,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.preservedId
                ? l10n.webdavRestoreLinkedToast(result.vault.summary.name)
                : l10n.webdavRestoreClonedToast(result.vault.summary.name),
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
    final l10n = context.l10n;
    final busy = _scanning || _restoring;
    return AlertDialog(
      title: Text(l10n.webdavRestoreTitle),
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
                    label: Text(l10n.webdavPresetJianguoyun),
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
                decoration: InputDecoration(
                  labelText: l10n.webdavServerUrlLabel,
                  hintText: 'https://dav.jianguoyun.com/dav',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _userCtrl,
                enabled: !busy,
                decoration: InputDecoration(labelText: l10n.webdavUsernameLabel),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _pwdCtrl,
                enabled: !busy,
                obscureText: _obscureDavPwd,
                decoration: InputDecoration(
                  labelText: l10n.webdavPasswordLabel,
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
                decoration: InputDecoration(
                  labelText: l10n.webdavRemoteDirLabel,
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
                label: Text(
                  _scanning
                      ? l10n.webdavRestoreScanningBtn
                      : l10n.webdavRestoreScanBtn,
                ),
              ),
              if (_remoteFiles.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.webdavRestoreFoundCount(_remoteFiles.length),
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
                          _modifiedFmt.format(file.lastModified!.toLocal()),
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
                  decoration: InputDecoration(
                    labelText: l10n.webdavRestoreManualIdLabel,
                    hintText: l10n.webdavRestoreManualIdHint,
                  ),
                ),
              ],
              if (_remoteFiles.isNotEmpty || _scanned) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _vaultNameCtrl,
                  enabled: !busy,
                  decoration: InputDecoration(
                    labelText: l10n.onboardingVaultNameLabel,
                    hintText: l10n.onboardingDefaultVaultName,
                  ),
                ),
                const SizedBox(height: 10),
                EnglishImeGuard(
                  child: TextField(
                    controller: _masterPwdCtrl,
                    enabled: !busy,
                    obscureText: _obscureMaster,
                    decoration: InputDecoration(
                      labelText: l10n.webdavRestoreVaultPwdLabel,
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
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: busy || (!_scanned && _remoteFiles.isEmpty)
              ? null
              : _restore,
          child: Text(
            _restoring ? l10n.webdavRestoreActionBusy : l10n.webdavRestoreAction,
          ),
        ),
      ],
    );
  }
}
