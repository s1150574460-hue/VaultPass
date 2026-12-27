import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/vault_models.dart';
import '../../core/platform/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../state/app_providers.dart';
import '../theme/app_theme.dart';
import 'category_icon.dart';
import 'english_ime_guard.dart';
import 'vp_components.dart';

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
      builder: (ctx) => Consumer(
        builder: (ctx, dlgRef, _) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final l10n = ctx.l10n;
            Future<void> submitInput() async {
              if (pwdCtrl.text.isEmpty || busy) return;
              setDialogState(() {
                busy = true;
                errorMsg = null;
              });
              final notifier = dlgRef.read(vaultSessionProvider.notifier);
              final ok = usePinMode
                  ? await notifier.unlockWithPin(summary, pwdCtrl.text)
                  : await notifier.unlockWithPassword(summary, pwdCtrl.text);
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.pop(ctx, true);
              } else {
                final curSession = dlgRef.read(vaultSessionProvider);
                final curSettings = dlgRef.read(settingsProvider);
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
              final ok = await dlgRef
                  .read(vaultSessionProvider.notifier)
                  .unlockWithBiometric(summary);
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.pop(ctx, true);
              } else {
                setDialogState(() {
                  busy = false;
                  errorMsg = dlgRef.read(vaultSessionProvider).errorMessage ??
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
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    return Container(
      color: tokens.sidebarBg,
      child: Column(
        children: [
          // Vault selector card
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: PopupMenuButton<String>(
              tooltip: l10n.sidebarSwitchVaultTooltip,
              position: PopupMenuPosition.under,
              offset: const Offset(0, 6),
              constraints: const BoxConstraints(minWidth: 206),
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
                                ? LucideIcons.lockOpen
                                : LucideIcons.lock,
                            size: 15,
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
                            Icon(
                              LucideIcons.cloud,
                              size: 15,
                              color: ctx.vpTokens.success,
                            ),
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
                          const Icon(LucideIcons.plus, size: 16),
                          const SizedBox(width: 8),
                          Text(menuL10n.sidebarNewVault),
                        ],
                      ),
                    ),
                  ],
                ];
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  color: tokens.isDark
                      ? Colors.white.withValues(alpha: 0.03)
                      : Colors.white.withValues(alpha: 0.72),
                  borderRadius:
                      BorderRadius.circular(VaultThemeTokens.radiusMd + 2),
                  border: Border.all(color: tokens.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: tokens.accentGradient,
                        ),
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: tokens.accentGradientStart
                                .withValues(alpha: tokens.isDark ? 0.35 : 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        LucideIcons.shieldCheck,
                        color: Colors.white,
                        size: 18,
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
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: hasWebDav
                                      ? tokens.success
                                      : cs.onSurfaceVariant
                                          .withValues(alpha: 0.45),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  hasWebDav ? 'WebDAV' : l10n.sidebarLocalOffline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        fontSize: 11,
                                        color: cs.onSurfaceVariant,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronDown,
                      size: 15,
                      color: cs.onSurfaceVariant,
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
                  icon: LucideIcons.house,
                  iconColor: cs.primary,
                  label: l10n.sidebarHome,
                  count: showItemCount ? session.activeItems.length : null,
                  selected: isHomeSelected,
                  showCountPill: showItemCount,
                  onTap: () {
                    notifier.setFilter(
                      const BrowseFilter(kind: BrowseFilterKind.all),
                    );
                    onSelectHome();
                  },
                ),
                _NavRow(
                  icon: LucideIcons.star,
                  iconColor: tokens.warning,
                  label: l10n.browseFavorites,
                  count: showItemCount ? session.favoritesCount : null,
                  selected: !isHomeSelected &&
                      session.filter.kind == BrowseFilterKind.favorites,
                  onTap: () => onSelectFilter(
                    const BrowseFilter(kind: BrowseFilterKind.favorites),
                  ),
                ),
                if (showCategories) ...[
                  VpSectionHeader(l10n.sidebarCategories),
                  ...ItemCategory.values
                      .where((cat) => cat != ItemCategory.passkey)
                      .map(
                        (cat) => _NavRow(
                          icon: iconForCategory(cat),
                          iconColor: colorForCategory(cat),
                          label: cat.localizedLabel(l10n),
                          count:
                              showItemCount ? session.countForCategory(cat) : null,
                          selected: !isHomeSelected &&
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
                  VpSectionHeader(l10n.sidebarTags),
                  if (tags.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        l10n.sidebarNoTags,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                      ),
                    )
                  else
                    ...tags.map(
                      (tag) => _NavRow(
                        icon: LucideIcons.tag,
                        iconColor: tokens.warning,
                        label: tag,
                        selected: !isHomeSelected &&
                            session.filter.kind == BrowseFilterKind.tag &&
                            session.filter.tag == tag,
                        onTap: () => onSelectFilter(
                          BrowseFilter(kind: BrowseFilterKind.tag, tag: tag),
                        ),
                      ),
                    ),
                ],
                if (showAudit) ...[
                  VpSectionHeader(l10n.sidebarAudit),
                  _NavRow(
                    icon: LucideIcons.shieldCheck,
                    iconColor: tokens.success,
                    label: AuditFilterType.strong.localizedLabel(l10n),
                    count: showItemCount ? report!.strongItems.length : null,
                    selected: !isHomeSelected &&
                        _isAuditSelected(session, AuditFilterType.strong),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.strong,
                      ),
                    ),
                  ),
                  _NavRow(
                    icon: LucideIcons.triangleAlert,
                    iconColor: tokens.danger,
                    label: AuditFilterType.breached.localizedLabel(l10n),
                    count: showItemCount ? session.breachedItems.length : null,
                    selected: !isHomeSelected &&
                        _isAuditSelected(session, AuditFilterType.breached),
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
                    icon: LucideIcons.lockOpen,
                    iconColor: tokens.isDark
                        ? const Color(0xFFFB923C)
                        : const Color(0xFFEA580C),
                    label: AuditFilterType.weak.localizedLabel(l10n),
                    count: showItemCount ? report!.weakItems.length : null,
                    selected: !isHomeSelected &&
                        _isAuditSelected(session, AuditFilterType.weak),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.weak,
                      ),
                    ),
                  ),
                  _NavRow(
                    icon: LucideIcons.keyRound,
                    iconColor: tokens.warning,
                    label: AuditFilterType.similar.localizedLabel(l10n),
                    count: showItemCount ? report!.similarItems.length : null,
                    selected: !isHomeSelected &&
                        _isAuditSelected(session, AuditFilterType.similar),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.similar,
                      ),
                    ),
                  ),
                  if (showOldPasswords)
                    _NavRow(
                      icon: LucideIcons.history,
                      iconColor: tokens.info,
                      label: AuditFilterType.old.localizedLabel(l10n),
                      count: showItemCount ? report!.oldItems.length : null,
                      selected: !isHomeSelected &&
                          _isAuditSelected(session, AuditFilterType.old),
                      onTap: () => onSelectFilter(
                        const BrowseFilter(
                          kind: BrowseFilterKind.audit,
                          auditType: AuditFilterType.old,
                        ),
                      ),
                    ),
                  _NavRow(
                    icon: LucideIcons.smartphone,
                    iconColor: cs.primary,
                    label: AuditFilterType.missing2fa.localizedLabel(l10n),
                    count:
                        showItemCount ? report!.missing2faItems.length : null,
                    selected: !isHomeSelected &&
                        _isAuditSelected(session, AuditFilterType.missing2fa),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.missing2fa,
                      ),
                    ),
                  ),
                  _NavRow(
                    icon: LucideIcons.calendarX,
                    iconColor: tokens.isDark
                        ? const Color(0xFFA78BFA)
                        : const Color(0xFF7C3AED),
                    label: AuditFilterType.expiring.localizedLabel(l10n),
                    count: showItemCount ? report!.expiringCards.length : null,
                    selected: !isHomeSelected &&
                        _isAuditSelected(session, AuditFilterType.expiring),
                    onTap: () => onSelectFilter(
                      const BrowseFilter(
                        kind: BrowseFilterKind.audit,
                        auditType: AuditFilterType.expiring,
                      ),
                    ),
                  ),
                ],
                if (showOthers) ...[
                  VpSectionHeader(l10n.sidebarOther),
                  _NavRow(
                    icon: LucideIcons.userCog,
                    iconColor: tokens.info,
                    label: ItemCategory.passkey.localizedLabel(l10n),
                    count: showItemCount ? session.passkeyItems.length : null,
                    selected: !isHomeSelected &&
                        session.filter.kind == BrowseFilterKind.passkey,
                    onTap: () => onSelectFilter(
                      const BrowseFilter(kind: BrowseFilterKind.passkey),
                    ),
                  ),
                  _NavRow(
                    icon: LucideIcons.timer,
                    iconColor: tokens.info,
                    label: l10n.sidebarTotp,
                    count: showItemCount ? session.totpItems.length : null,
                    selected: !isHomeSelected &&
                        session.filter.kind == BrowseFilterKind.totp,
                    onTap: onOpenTotp,
                  ),
                  _NavRow(
                    icon: LucideIcons.paperclip,
                    iconColor: tokens.info,
                    label: l10n.sidebarAttachments,
                    count: showItemCount ? attachmentCount : null,
                    showCountPill: showItemCount && attachmentCount > 0,
                    selected: !isHomeSelected &&
                        session.filter.kind == BrowseFilterKind.attachments,
                    onTap: () => onSelectFilter(
                      const BrowseFilter(kind: BrowseFilterKind.attachments),
                    ),
                  ),
                  _NavRow(
                    icon: LucideIcons.archive,
                    iconColor: tokens.warning,
                    label: l10n.sidebarArchived,
                    count: showItemCount ? session.archivedCount : null,
                    selected: !isHomeSelected &&
                        session.filter.kind == BrowseFilterKind.archived,
                    onTap: () => onSelectFilter(
                      const BrowseFilter(kind: BrowseFilterKind.archived),
                    ),
                  ),
                  _NavRow(
                    icon: LucideIcons.trash2,
                    iconColor: tokens.danger,
                    label: l10n.sidebarTrash,
                    count: showItemCount ? session.trashCount : null,
                    selected: !isHomeSelected &&
                        session.filter.kind == BrowseFilterKind.trash,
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
    final tokens = context.vpTokens;
    final cs = Theme.of(context).colorScheme;
    final bg = selected ? tokens.selectedBg : Colors.transparent;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
          hoverColor: tokens.hoverBg,
          onTap: onTap,
          child: SizedBox(
            height: 33,
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 3,
                  height: selected ? 16 : 0,
                  decoration: BoxDecoration(
                    color: selected ? cs.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 9),
                Icon(icon, size: 15.5, color: iconColor),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? cs.onSurface : cs.onSurfaceVariant,
                    ),
                  ),
                ),
                if (count != null && (showCountPill || count! > 0))
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
                    decoration: showCountPill
                        ? BoxDecoration(
                            color: selected
                                ? cs.primary.withValues(
                                    alpha: tokens.isDark ? 0.24 : 0.14,
                                  )
                                : tokens.borderSubtle,
                            borderRadius: BorderRadius.circular(10),
                          )
                        : null,
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            showCountPill ? FontWeight.w600 : FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: showCountPill && selected
                            ? cs.primary
                            : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
