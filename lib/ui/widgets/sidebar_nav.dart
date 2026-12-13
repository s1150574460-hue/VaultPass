import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import 'category_icon.dart';
import 'english_ime_guard.dart';

/// Prompts the user to unlock a currently locked secondary vault without locking other open vaults.
Future<bool> showUnlockVaultDialog(
  BuildContext context,
  WidgetRef ref,
  VaultSummary summary,
) async {
  final pwdCtrl = TextEditingController();
  var obscure = true;
  var busy = false;
  String? errorMsg;

  final initialSession = ref.read(vaultSessionProvider);
  final initialSettings = ref.read(settingsProvider);
  var canPin = initialSession.canUsePinQuickUnlock(
    summary,
    requireOnAppStart: initialSettings.requireMasterPasswordOnAppStart,
    settingsLoaded: initialSettings.loaded,
  );
  final canBio = initialSession.canUseBiometricQuickUnlock(
    summary,
    requireOnAppStart: initialSettings.requireMasterPasswordOnAppStart,
    settingsLoaded: initialSettings.loaded,
  );
  var usePinMode = canPin;

  try {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final l10n = ctx.l10n;
          Future<void> submitInput() async {
            if (pwdCtrl.text.isEmpty || busy) return;
            setDialogState(() {
              busy = true;
              errorMsg = null;
            });
            final notifier = ref.read(vaultSessionProvider.notifier);
            final ok = usePinMode
                ? await notifier.unlockWithPin(summary, pwdCtrl.text)
                : await notifier.unlockWithPassword(summary, pwdCtrl.text);
            if (!ctx.mounted) return;
            if (ok) {
              Navigator.pop(ctx, true);
            } else {
              final curSession = ref.read(vaultSessionProvider);
              final curSettings = ref.read(settingsProvider);
              final curVault = curSession.vaults
                      .where((v) => v.id == summary.id)
                      .firstOrNull ??
                  summary;
              final stillCanPin = curSession.canUsePinQuickUnlock(
                curVault,
                requireOnAppStart: curSettings.requireMasterPasswordOnAppStart,
                settingsLoaded: curSettings.loaded,
              );
              setDialogState(() {
                busy = false;
                canPin = stillCanPin;
                if (usePinMode && !stillCanPin) {
                  usePinMode = false;
                  pwdCtrl.clear();
                }
                errorMsg = curSession.errorMessage ??
                    (usePinMode
                        ? l10n.sidebarPinWrong
                        : l10n.sidebarMasterWrong);
              });
            }
          }

          Future<void> submitBio() async {
            if (busy) return;
            setDialogState(() {
              busy = true;
              errorMsg = null;
            });
            final ok = await ref
                .read(vaultSessionProvider.notifier)
                .unlockWithBiometric(summary);
            if (!ctx.mounted) return;
            if (ok) {
              Navigator.pop(ctx, true);
            } else {
              setDialogState(() {
                busy = false;
                errorMsg = ref.read(vaultSessionProvider).errorMessage ??
                    l10n.sidebarQuickUnlockFailed;
              });
            }
          }

          return AlertDialog(
            title: Text(l10n.sidebarUnlockVaultTitle(summary.name)),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EnglishImeGuard(
                    activeOnMount: true,
                    child: TextField(
                      controller: pwdCtrl,
                      obscureText: obscure,
                      autofocus: true,
                      enabled: !busy,
                      onSubmitted: (_) => submitInput(),
                      decoration: InputDecoration(
                        labelText: usePinMode
                            ? l10n.labelPinCode
                            : l10n.labelMasterPassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () =>
                              setDialogState(() => obscure = !obscure),
                        ),
                      ),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                      ),
                    ),
                  ],
                  if (canPin) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => setDialogState(() {
                                  usePinMode = !usePinMode;
                                  errorMsg = null;
                                  pwdCtrl.clear();
                                }),
                        icon: Icon(
                          usePinMode ? Icons.key_rounded : Icons.dialpad_rounded,
                          size: 18,
                        ),
                        label: Text(
                          usePinMode
                              ? l10n.sidebarSwitchToMaster
                              : l10n.sidebarSwitchToPin,
                        ),
                      ),
                    ),
                  ],
                  if (canBio) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: busy ? null : submitBio,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: Text(
                        PlatformBridge.isDesktop
                            ? l10n.sidebarUnlockWithWindowsHello
                            : l10n.sidebarUnlockWithBiometric,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx, false),
                child: Text(l10n.actionCancel),
              ),
              FilledButton(
                onPressed: busy ? null : submitInput,
                child: Text(busy ? l10n.sidebarUnlocking : l10n.sidebarUnlock),
              ),
            ],
          );
        },
      ),
    );
    return result == true;
  } finally {
    pwdCtrl.clear();
    pwdCtrl.dispose();
  }
}

/// Returns the ordered list of sidebar filters currently visible according to [settings].
List<BrowseFilter> visibleSidebarGroups(
  VaultSessionState session,
  AppSettingsState settings,
) {
  final groups = <BrowseFilter>[
    const BrowseFilter(kind: BrowseFilterKind.all),
    const BrowseFilter(kind: BrowseFilterKind.favorites),
  ];
  if (settings.showSidebarCategories) {
    for (final cat
        in ItemCategory.values.where((c) => c != ItemCategory.passkey)) {
      groups.add(
        BrowseFilter(kind: BrowseFilterKind.category, category: cat),
      );
    }
  }
  if (settings.showSidebarTags) {
    for (final tag in session.allTags) {
      groups.add(BrowseFilter(kind: BrowseFilterKind.tag, tag: tag));
    }
  }
  if (settings.showSidebarAudit) {
    groups.addAll([
      const BrowseFilter(
        kind: BrowseFilterKind.audit,
        auditType: AuditFilterType.strong,
      ),
      const BrowseFilter(
        kind: BrowseFilterKind.audit,
        auditType: AuditFilterType.breached,
      ),
      const BrowseFilter(
        kind: BrowseFilterKind.audit,
        auditType: AuditFilterType.weak,
      ),
      const BrowseFilter(
        kind: BrowseFilterKind.audit,
        auditType: AuditFilterType.similar,
      ),
      if (settings.showOldPasswords)
        const BrowseFilter(
          kind: BrowseFilterKind.audit,
          auditType: AuditFilterType.old,
        ),
      const BrowseFilter(
        kind: BrowseFilterKind.audit,
        auditType: AuditFilterType.missing2fa,
      ),
      const BrowseFilter(
        kind: BrowseFilterKind.audit,
        auditType: AuditFilterType.expiring,
      ),
    ]);
  }
  if (settings.showSidebarOthers) {
    groups.addAll(const [
      BrowseFilter(kind: BrowseFilterKind.passkey),
      BrowseFilter(kind: BrowseFilterKind.totp),
      BrowseFilter(kind: BrowseFilterKind.attachments),
      BrowseFilter(kind: BrowseFilterKind.archived),
      BrowseFilter(kind: BrowseFilterKind.trash),
    ]);
  }
  return groups;
}

/// Enpass-style left navigation sidebar shared by Desktop 3-pane layout and Mobile Drawer.
class SidebarNav extends ConsumerWidget {
  const SidebarNav({
    super.key,
    required this.isHomeSelected,
    required this.onSelectHome,
    required this.onSelectFilter,
    required this.onOpenTotp,
    this.onCreateVault,
  });

  final bool isHomeSelected;
  final VoidCallback onSelectHome;
  final ValueChanged<BrowseFilter> onSelectFilter;
  final VoidCallback onOpenTotp;
  final VoidCallback? onCreateVault;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      vaultSessionProvider.select(
        (s) => (
          s.vaults,
          s.unlockedVaults,
          s.selectedVaultId,
          s.filter,
          s.breachedItems.length,
          s.breachCheckedAt,
        ),
      ),
    );
    final (
      showItemCount,
      showCategories,
      showTags,
      showAudit,
      showOldPasswords,
      showOthers,
    ) = ref.watch(
      settingsProvider.select(
        (s) => (
          s.showItemCount,
          s.showSidebarCategories,
          s.showSidebarTags,
          s.showSidebarAudit,
          s.showOldPasswords,
          s.showSidebarOthers,
        ),
      ),
    );
    final session = ref.read(vaultSessionProvider);
    final notifier = ref.read(vaultSessionProvider.notifier);
    final report = (showAudit && showItemCount) ? session.auditReport : null;
    final tags = showTags ? session.allTags : const <String>[];
    final attachmentCount =
        (showOthers && showItemCount) ? session.attachmentItems.length : 0;

    final allVaults = session.vaults;
    final unlockedVaults = allVaults
        .where((v) => session.unlockedVaults.containsKey(v.id))
        .toList();
    final selectedVault = session.selectedVaultId == null
        ? null
        : unlockedVaults
            .where((v) => v.id == session.selectedVaultId)
            .firstOrNull;
    final hasWebDav = selectedVault?.webDavEnabled ??
        unlockedVaults.any((v) => v.webDavEnabled);

    final l10n = context.l10n;
    return Container(
      color: AppTheme.sidebarBg(context),
      child: Column(
        children: [
          // Vault selector card matching Enpass top-left block
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: PopupMenuButton<String>(
              tooltip: l10n.sidebarSwitchVaultTooltip,
              onSelected: (value) {
                if (value == '__all__') {
                  notifier.selectVault(null);
                } else if (value == '__new__') {
                  onCreateVault?.call();
                } else if (session.unlockedVaults.containsKey(value)) {
                  notifier.selectVault(value);
                } else {
                  final target =
                      allVaults.where((v) => v.id == value).firstOrNull;
                  if (target != null) {
                    showUnlockVaultDialog(context, ref, target);
                  }
                }
              },
              itemBuilder: (ctx) {
                final menuL10n = ctx.l10n;
                return [
                  PopupMenuItem<String>(
                    value: '__all__',
                    child: Text(menuL10n.sidebarAllUnlockedVaults),
                  ),
                  ...allVaults.map((v) {
                    final isUnlocked = session.unlockedVaults.containsKey(v.id);
                    return PopupMenuItem<String>(
                      value: v.id,
                      child: Row(
                        children: [
                          Icon(
                            isUnlocked
                                ? Icons.lock_open_rounded
                                : Icons.lock_outline_rounded,
                            size: 16,
                            color: isUnlocked
                                ? Theme.of(ctx).colorScheme.primary
                                : Theme.of(ctx).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isUnlocked
                                  ? v.name
                                  : menuL10n.sidebarVaultLockedSuffix(v.name),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (v.webDavEnabled)
                            const Icon(Icons.cloud_done_outlined, size: 16),
                        ],
                      ),
                    );
                  }),
                  if (onCreateVault != null) ...[
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      value: '__new__',
                      child: Row(
                        children: [
                          const Icon(Icons.add_rounded, size: 18),
                          const SizedBox(width: 8),
                          Text(menuL10n.sidebarNewVault),
                        ],
                      ),
                    ),
                  ],
                ];
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0A2A66),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.shield_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedVault?.name ??
                                (unlockedVaults.length > 1
                                    ? l10n.sidebarAllUnlockedTitle(
                                        unlockedVaults.length,
                                      )
                                    : (unlockedVaults.firstOrNull?.name ??
                                        l10n.sidebarPrimaryVaultDefault)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            hasWebDav ? 'WebDAV' : l10n.sidebarLocalOffline,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              primary: false,
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
              children: [
                _NavRow(
                  icon: Icons.home_rounded,
                  iconColor: AppTheme.brandBlue,
                  label: l10n.sidebarHome,
                  count: showItemCount ? session.activeItems.length : null,
                  selected: isHomeSelected &&
                      session.filter.kind == BrowseFilterKind.all,
                  showCountPill: showItemCount,
                  onTap: () {
                    notifier.setFilter(
                      const BrowseFilter(kind: BrowseFilterKind.all),
                    );
                    onSelectHome();
                  },
                ),
                _NavRow(
                  icon: Icons.star_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  label: l10n.browseFavorites,
                  count: showItemCount ? session.favoritesCount : null,
                  selected: session.filter.kind == BrowseFilterKind.favorites,
                  onTap: () => onSelectFilter(
                    const BrowseFilter(kind: BrowseFilterKind.favorites),
                  ),
                ),
                if (showCategories) ...[
                  _SectionHeader(l10n.sidebarCategories),
                  ...ItemCategory.values
                      .where((cat) => cat != ItemCategory.passkey)
                      .map(
                        (cat) => _NavRow(
                          icon: iconForCategory(cat),
                          iconColor: colorForCategory(cat),
                          label: cat.localizedLabel(l10n),
                          count:
                              showItemCount ? session.countForCategory(cat) : null,
                          selected:
                              session.filter.kind == BrowseFilterKind.category &&
                                  session.filter.category == cat,
                          onTap: () => onSelectFilter(
                            BrowseFilter(
                              kind: BrowseFilterKind.category,
                              category: cat,
                            ),
                          ),
                        ),
                      ),
                ],
                if (showTags) ...[
                  _SectionHeader(l10n.sidebarTags),
                  if (tags.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        l10n.sidebarNoTags,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                              fontSize: 12,
                            ),
                      ),
                    )
                  else
                    ...tags.map(
                      (tag) => _NavRow(
                        icon: Icons.label_rounded,
                        iconColor: const Color(0xFFF59E0B),
                        label: tag,
                        selected: session.filter.kind == BrowseFilterKind.tag &&
                            session.filter.tag == tag,
                        onTap: () => onSelectFilter(
                          BrowseFilter(kind: BrowseFilterKind.tag, tag: tag),
                        ),
                      ),
                    ),
                ],
                if (showAudit) ...[
                  _SectionHeader(l10n.sidebarAudit),
                  _NavRow(
                    icon: Icons.mark_chat_read_rounded,
                    iconColor: const Color(0xFF16A34A),
                    label: AuditFilterType.strong.localizedLabel(l10n),
                    count: showItemCount ? report!.strongItems.length : null,
                    selected: _isAuditSelected(session, AuditFilterType.strong),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.strong,
                      ),
                    ),
                  ),
                  _NavRow(
                    icon: Icons.warning_amber_rounded,
                    iconColor: const Color(0xFFDC2626),
                    label: AuditFilterType.breached.localizedLabel(l10n),
                    count: showItemCount ? session.breachedItems.length : null,
                    selected: _isAuditSelected(session, AuditFilterType.breached),
                    onTap: () {
                      if (session.breachCheckedAt == null) {
                        notifier.checkBreachesOnline();
                      }
                      onSelectFilter(
                        const BrowseFilter(
                          kind: BrowseFilterKind.audit,
                          auditType: AuditFilterType.breached,
                        ),
                      );
                    },
                  ),
                  _NavRow(
                    icon: Icons.lock_open_rounded,
                    iconColor: const Color(0xFFF97316),
                    label: AuditFilterType.weak.localizedLabel(l10n),
                    count: showItemCount ? report!.weakItems.length : null,
                    selected: _isAuditSelected(session, AuditFilterType.weak),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.weak,
                      ),
                    ),
                  ),
                  _NavRow(
                    icon: Icons.vpn_key_rounded,
                    iconColor: const Color(0xFFD97706),
                    label: AuditFilterType.similar.localizedLabel(l10n),
                    count: showItemCount ? report!.similarItems.length : null,
                    selected: _isAuditSelected(session, AuditFilterType.similar),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.similar,
                      ),
                    ),
                  ),
                  if (showOldPasswords)
                    _NavRow(
                      icon: Icons.history_rounded,
                      iconColor: const Color(0xFF0284C7),
                      label: AuditFilterType.old.localizedLabel(l10n),
                      count: showItemCount ? report!.oldItems.length : null,
                      selected: _isAuditSelected(session, AuditFilterType.old),
                      onTap: () => onSelectFilter(
                        const BrowseFilter(
                          kind: BrowseFilterKind.audit,
                          auditType: AuditFilterType.old,
                        ),
                      ),
                    ),
                  _NavRow(
                    icon: Icons.phonelink_lock_rounded,
                    iconColor: const Color(0xFF2563EB),
                    label: AuditFilterType.missing2fa.localizedLabel(l10n),
                    count:
                        showItemCount ? report!.missing2faItems.length : null,
                    selected:
                        _isAuditSelected(session, AuditFilterType.missing2fa),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.missing2fa,
                      ),
                    ),
                  ),
                  _NavRow(
                    icon: Icons.credit_card_off_rounded,
                    iconColor: const Color(0xFF7C3AED),
                    label: AuditFilterType.expiring.localizedLabel(l10n),
                    count: showItemCount ? report!.expiringCards.length : null,
                    selected: _isAuditSelected(session, AuditFilterType.expiring),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.expiring,
                      ),
                    ),
                  ),
                ],
                if (showOthers) ...[
                  _SectionHeader(l10n.sidebarOther),
                  _NavRow(
                    icon: Icons.manage_accounts_rounded,
                    iconColor: const Color(0xFF0284C7),
                    label: ItemCategory.passkey.localizedLabel(l10n),
                    count: showItemCount ? session.passkeyItems.length : null,
                    selected: session.filter.kind == BrowseFilterKind.passkey,
                    onTap: () => onSelectFilter(
                      const BrowseFilter(kind: BrowseFilterKind.passkey),
                    ),
                  ),
                  _NavRow(
                    icon: Icons.av_timer_rounded,
                    iconColor: const Color(0xFF0284C7),
                    label: l10n.sidebarTotp,
                    count: showItemCount ? session.totpItems.length : null,
                    selected: session.filter.kind == BrowseFilterKind.totp,
                    onTap: onOpenTotp,
                  ),
                  _NavRow(
                    icon: Icons.attach_file_rounded,
                    iconColor: const Color(0xFF0284C7),
                    label: l10n.sidebarAttachments,
                    count: showItemCount ? attachmentCount : null,
                    showCountPill: showItemCount && attachmentCount > 0,
                    selected:
                        session.filter.kind == BrowseFilterKind.attachments,
                    onTap: () => onSelectFilter(
                      const BrowseFilter(kind: BrowseFilterKind.attachments),
                    ),
                  ),
                  _NavRow(
                    icon: Icons.archive_rounded,
                    iconColor: const Color(0xFFD97706),
                    label: l10n.sidebarArchived,
                    count: showItemCount ? session.archivedCount : null,
                    selected: session.filter.kind == BrowseFilterKind.archived,
                    onTap: () => onSelectFilter(
                      const BrowseFilter(kind: BrowseFilterKind.archived),
                    ),
                  ),
                  _NavRow(
                    icon: Icons.delete_outline_rounded,
                    iconColor: const Color(0xFFEF4444),
                    label: l10n.sidebarTrash,
                    count: showItemCount ? session.trashCount : null,
                    selected: session.filter.kind == BrowseFilterKind.trash,
                    onTap: () => onSelectFilter(
                      const BrowseFilter(kind: BrowseFilterKind.trash),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _isAuditSelected(VaultSessionState session, AuditFilterType type) {
    return session.filter.kind == BrowseFilterKind.audit &&
        session.filter.auditType == type;
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.showCountPill = false,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool showCountPill;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? AppTheme.selectedTileBg(context)
        : Colors.transparent;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          height: 34,
          child: Row(
            children: [
              Container(
                width: 3,
                height: 18,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.brandBlue : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 9),
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (count != null && (showCountPill || count! > 0))
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                  decoration: showCountPill
                      ? BoxDecoration(
                          color: AppTheme.borderColor(context),
                          borderRadius: BorderRadius.circular(10),
                        )
                      : null,
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                          showCountPill ? FontWeight.w600 : FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
