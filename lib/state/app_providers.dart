import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/crypto/vault_crypto.dart';
import '../core/diagnostics/app_diagnostics.dart';
import '../core/diagnostics/diagnostic_log_service.dart';
import '../core/import_export/backup_service.dart';
import '../core/ipc/browser_extension_registrar.dart';
import '../core/ipc/browser_ipc_protocol.dart';
import '../core/models/vault_models.dart';
import '../core/platform/platform_bridge.dart';
import '../core/platform/windows_idle_monitor.dart';
import '../core/security/boot_session_service.dart';
import '../core/security/breach_check_service.dart';
import '../core/security/password_audit.dart';
import '../core/storage/vault_repository.dart';
import '../core/sync/hlc.dart';
import '../core/sync/hlc_merge.dart';
import '../core/sync/webdav_sync_service.dart';
import '../core/totp/totp_service.dart';
import '../core/utils/chinese_sort.dart';
import '../l10n/app_language.dart';

enum VaultScreenPhase { loading, onboarding, locked, unlocked }

enum QuickUnlockBlockKind { loadingSettings, osRebooted, appRestarted }

enum BrowseFilterKind {
  all,
  favorites,
  category,
  tag,
  audit,
  passkey,
  totp,
  attachments,
  archived,
  trash,
}

enum AuditFilterType {
  strong('非常好', '高强度且无重复与老化风险的密码'),
  breached('已外泄', '在已知公开数据泄露库中出现过的密码'),
  weak('弱', '长度不足 10 位或熵值过低的密码'),
  similar('相似', '与其他条目重复或高度相似的密码'),
  old('长期未换', '超过 180 天未更换的密码'),
  missing2fa('缺失 2FA', '尚未绑定动态验证码的登录项'),
  expiring('已过期', '60 天内到期或已过期的银行卡与证件');

  const AuditFilterType(this.label, this.description);
  final String label;
  final String description;
}

enum ItemSortOrder {
  title('头衔'),
  chineseFirstChar('中文首字'),
  updatedAt('更新时间'),
  createdAt('创建时间');

  const ItemSortOrder(this.label);
  final String label;
}

class BrowseFilter {
  const BrowseFilter({
    this.kind = BrowseFilterKind.all,
    this.category,
    this.tag,
    this.auditType,
  });

  final BrowseFilterKind kind;
  final ItemCategory? category;
  final String? tag;
  final AuditFilterType? auditType;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BrowseFilter &&
          other.kind == kind &&
          other.category == category &&
          other.tag == tag &&
          other.auditType == auditType;

  @override
  int get hashCode => Object.hash(kind, category, tag, auditType);

  String get label {
    switch (kind) {
      case BrowseFilterKind.all:
        return '全部项目';
      case BrowseFilterKind.favorites:
        return '收藏夹';
      case BrowseFilterKind.category:
        return category?.label ?? '类别';
      case BrowseFilterKind.tag:
        return '#$tag';
      case BrowseFilterKind.audit:
        return auditType?.label ?? '安全审计';
      case BrowseFilterKind.passkey:
        return '密钥';
      case BrowseFilterKind.totp:
        return '一次性代码';
      case BrowseFilterKind.attachments:
        return '附件';
      case BrowseFilterKind.archived:
        return '已归档';
      case BrowseFilterKind.trash:
        return '已丢弃';
    }
  }
}

class AppSettingsState {
  AppSettingsState({
    this.themeMode = ThemeMode.system,
    this.language = AppLanguage.system,
    this.autoLockMinutes = 5,
    this.clipboardClearSeconds = 30,
    bool? flagSecure,
    this.lockOnSystemLock = true,
    this.minimizeToTrayOnClose = true,
    this.enableGlobalAssistantHotkey = true,
    this.launchAtStartup = false,
    bool? requireMasterPasswordOnAppStart,
    this.showItemCount = true,
    this.hideSensitive = true,
    this.showSidebarCategories = true,
    this.showSidebarTags = true,
    this.showSidebarAudit = true,
    this.showOldPasswords = true,
    this.showSidebarOthers = true,
    this.diagnosticLoggingEnabled = false,
    this.loaded = false,
  })  : flagSecure = flagSecure ?? defaultFlagSecure,
        requireMasterPasswordOnAppStart =
            requireMasterPasswordOnAppStart ?? defaultRequireMasterOnAppStart;

  static bool get defaultFlagSecure => !PlatformBridge.isWindows;

  static bool get defaultRequireMasterOnAppStart => PlatformBridge.isDesktop;

  final ThemeMode themeMode;
  final AppLanguage language;
  final int autoLockMinutes;
  final int clipboardClearSeconds;
  final bool flagSecure;
  final bool lockOnSystemLock;
  final bool minimizeToTrayOnClose;
  final bool enableGlobalAssistantHotkey;
  final bool launchAtStartup;
  final bool requireMasterPasswordOnAppStart;
  final bool showItemCount;
  final bool hideSensitive;
  final bool showSidebarCategories;
  final bool showSidebarTags;
  final bool showSidebarAudit;
  final bool showOldPasswords;
  final bool showSidebarOthers;
  final bool diagnosticLoggingEnabled;
  final bool loaded;

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    AppLanguage? language,
    int? autoLockMinutes,
    int? clipboardClearSeconds,
    bool? flagSecure,
    bool? lockOnSystemLock,
    bool? minimizeToTrayOnClose,
    bool? enableGlobalAssistantHotkey,
    bool? launchAtStartup,
    bool? requireMasterPasswordOnAppStart,
    bool? showItemCount,
    bool? hideSensitive,
    bool? showSidebarCategories,
    bool? showSidebarTags,
    bool? showSidebarAudit,
    bool? showOldPasswords,
    bool? showSidebarOthers,
    bool? diagnosticLoggingEnabled,
    bool? loaded,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
      clipboardClearSeconds:
          clipboardClearSeconds ?? this.clipboardClearSeconds,
      flagSecure: flagSecure ?? this.flagSecure,
      lockOnSystemLock: lockOnSystemLock ?? this.lockOnSystemLock,
      minimizeToTrayOnClose:
          minimizeToTrayOnClose ?? this.minimizeToTrayOnClose,
      enableGlobalAssistantHotkey:
          enableGlobalAssistantHotkey ?? this.enableGlobalAssistantHotkey,
      launchAtStartup: launchAtStartup ?? this.launchAtStartup,
      requireMasterPasswordOnAppStart: requireMasterPasswordOnAppStart ??
          this.requireMasterPasswordOnAppStart,
      showItemCount: showItemCount ?? this.showItemCount,
      hideSensitive: hideSensitive ?? this.hideSensitive,
      showSidebarCategories:
          showSidebarCategories ?? this.showSidebarCategories,
      showSidebarTags: showSidebarTags ?? this.showSidebarTags,
      showSidebarAudit: showSidebarAudit ?? this.showSidebarAudit,
      showOldPasswords: showOldPasswords ?? this.showOldPasswords,
      showSidebarOthers: showSidebarOthers ?? this.showSidebarOthers,
      diagnosticLoggingEnabled:
          diagnosticLoggingEnabled ?? this.diagnosticLoggingEnabled,
      loaded: loaded ?? this.loaded,
    );
  }
}

class SettingsNotifier extends Notifier<AppSettingsState> {
  static const _kTheme = 'settings_theme_mode';
  static const _kLanguage = 'settings_app_language';
  static const _kAutoLock = 'settings_auto_lock_minutes';
  static const _kClipClear = 'settings_clipboard_clear_seconds';
  static const _kFlagSecure = 'settings_flag_secure';
  static const _kLockOnSystemLock = 'settings_lock_on_system_lock';
  static const _kMinimizeToTray = 'settings_minimize_to_tray_on_close';
  static const _kAssistantHotkey = 'settings_enable_assistant_hotkey';
  static const _kLaunchAtStartup = 'settings_launch_at_startup';
  static const _kRequireMasterOnStart = 'settings_require_master_on_start';
  static const _kViewShowItemCount = 'settings_view_show_item_count';
  static const _kViewHideSensitive = 'settings_view_hide_sensitive';
  static const _kViewSidebarCategories = 'settings_view_sidebar_categories';
  static const _kViewSidebarTags = 'settings_view_sidebar_tags';
  static const _kViewSidebarAudit = 'settings_view_sidebar_audit';
  static const _kViewShowOldPasswords = 'settings_view_show_old_passwords';
  static const _kViewSidebarOthers = 'settings_view_sidebar_others';
  static const _kDiagnosticLogging = 'settings_diagnostic_logging_enabled';

  bool _disposed = false;

  @override
  AppSettingsState build() {
    ref.onDispose(() => _disposed = true);
    unawaited(_load());
    return AppSettingsState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeIdx = prefs.getInt(_kTheme) ?? ThemeMode.system.index;
      final language = AppLanguage.fromStorageKey(prefs.getString(_kLanguage));
      final autoLock = prefs.getInt(_kAutoLock) ?? 5;
      final clipClear = prefs.getInt(_kClipClear) ?? 30;
      final flagSecure =
          prefs.getBool(_kFlagSecure) ?? AppSettingsState.defaultFlagSecure;
      final lockOnSystemLock = prefs.getBool(_kLockOnSystemLock) ?? true;
      final minimizeToTray = prefs.getBool(_kMinimizeToTray) ?? true;
      final assistantHotkey = prefs.getBool(_kAssistantHotkey) ?? true;
      var launchAtStartup = prefs.getBool(_kLaunchAtStartup) ?? false;
      final requireMasterOnStart = prefs.getBool(_kRequireMasterOnStart) ??
          AppSettingsState.defaultRequireMasterOnAppStart;
      final showItemCount = prefs.getBool(_kViewShowItemCount) ?? true;
      final hideSensitive = prefs.getBool(_kViewHideSensitive) ?? true;
      final showSidebarCategories =
          prefs.getBool(_kViewSidebarCategories) ?? true;
      final showSidebarTags = prefs.getBool(_kViewSidebarTags) ?? true;
      final showSidebarAudit = prefs.getBool(_kViewSidebarAudit) ?? true;
      final showOldPasswords = prefs.getBool(_kViewShowOldPasswords) ?? true;
      final showSidebarOthers = prefs.getBool(_kViewSidebarOthers) ?? true;
      final diagnosticLoggingEnabled =
          prefs.getBool(_kDiagnosticLogging) ?? false;

      if (PlatformBridge.isWindows) {
        final osStartup = await PlatformBridge.getWindowsLaunchAtStartup();
        if (osStartup != null) {
          if (osStartup != launchAtStartup) {
            await prefs.setBool(_kLaunchAtStartup, osStartup);
          }
          launchAtStartup = osStartup;
          if (osStartup) {
            await PlatformBridge.setWindowsLaunchAtStartup(true);
          }
        }
      }

      if (_disposed) return;
      state = AppSettingsState(
        themeMode:
            ThemeMode.values[themeIdx.clamp(0, ThemeMode.values.length - 1)],
        language: language,
        autoLockMinutes: autoLock,
        clipboardClearSeconds: clipClear,
        flagSecure: flagSecure,
        lockOnSystemLock: lockOnSystemLock,
        minimizeToTrayOnClose: minimizeToTray,
        enableGlobalAssistantHotkey: assistantHotkey,
        launchAtStartup: launchAtStartup,
        requireMasterPasswordOnAppStart: requireMasterOnStart,
        showItemCount: showItemCount,
        hideSensitive: hideSensitive,
        showSidebarCategories: showSidebarCategories,
        showSidebarTags: showSidebarTags,
        showSidebarAudit: showSidebarAudit,
        showOldPasswords: showOldPasswords,
        showSidebarOthers: showSidebarOthers,
        diagnosticLoggingEnabled: diagnosticLoggingEnabled,
        loaded: true,
      );
      await DiagnosticLogService.instance.setEnabled(diagnosticLoggingEnabled);
      await PlatformBridge.setFlagSecure(flagSecure);
      if (PlatformBridge.isWindows) {
        await PlatformBridge.setWindowsTrayBehavior(minimizeToTray);
        await PlatformBridge.setWindowsAssistantHotkey(assistantHotkey);
      }
    } catch (e) {
      AppDiagnostics.record(
        'settings.load',
        'Failed to load app settings',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      if (!_disposed) {
        state = state.copyWith(loaded: true);
      }
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kTheme, mode.index);
  }

  Future<void> setLanguage(AppLanguage language) async {
    state = state.copyWith(language: language);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLanguage, language.storageKey);
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    state = state.copyWith(autoLockMinutes: minutes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kAutoLock, minutes);
  }

  Future<void> setClipboardClearSeconds(int seconds) async {
    state = state.copyWith(clipboardClearSeconds: seconds);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kClipClear, seconds);
  }

  Future<void> setFlagSecure(bool enabled) async {
    state = state.copyWith(flagSecure: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFlagSecure, enabled);
    await PlatformBridge.setFlagSecure(enabled);
  }

  Future<void> setLockOnSystemLock(bool enabled) async {
    state = state.copyWith(lockOnSystemLock: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLockOnSystemLock, enabled);
  }

  Future<void> setMinimizeToTrayOnClose(bool enabled) async {
    state = state.copyWith(minimizeToTrayOnClose: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kMinimizeToTray, enabled);
    await PlatformBridge.setWindowsTrayBehavior(enabled);
  }

  Future<bool> setEnableGlobalAssistantHotkey(bool enabled) async {
    state = state.copyWith(enableGlobalAssistantHotkey: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAssistantHotkey, enabled);
    return PlatformBridge.setWindowsAssistantHotkey(enabled);
  }

  Future<bool> setLaunchAtStartup(bool enabled) async {
    if (!PlatformBridge.isLaunchAtStartupSupported) return false;
    final ok = await PlatformBridge.setWindowsLaunchAtStartup(enabled);
    if (!ok) return false;
    state = state.copyWith(launchAtStartup: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLaunchAtStartup, enabled);
    return true;
  }

  Future<void> setRequireMasterPasswordOnAppStart(bool enabled) async {
    state = state.copyWith(requireMasterPasswordOnAppStart: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kRequireMasterOnStart, enabled);
  }

  Future<void> setShowItemCount(bool enabled) async {
    state = state.copyWith(showItemCount: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewShowItemCount, enabled);
  }

  Future<void> setHideSensitive(bool enabled) async {
    state = state.copyWith(hideSensitive: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewHideSensitive, enabled);
  }

  Future<void> setShowSidebarCategories(bool enabled) async {
    state = state.copyWith(showSidebarCategories: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarCategories, enabled);
  }

  Future<void> setShowSidebarTags(bool enabled) async {
    state = state.copyWith(showSidebarTags: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarTags, enabled);
  }

  Future<void> setShowSidebarAudit(bool enabled) async {
    state = state.copyWith(showSidebarAudit: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarAudit, enabled);
  }

  Future<void> setShowOldPasswords(bool enabled) async {
    state = state.copyWith(showOldPasswords: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewShowOldPasswords, enabled);
  }

  Future<void> setShowSidebarOthers(bool enabled) async {
    state = state.copyWith(showSidebarOthers: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarOthers, enabled);
  }

  Future<void> setDiagnosticLoggingEnabled(bool enabled) async {
    state = state.copyWith(diagnosticLoggingEnabled: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDiagnosticLogging, enabled);
    await DiagnosticLogService.instance.setEnabled(enabled);
  }
}

class _VaultSessionDerivedCache {
  _VaultSessionDerivedCache({
    this.allUnlockedItems,
    this.itemsById,
    this.activeItems,
    this.sidebarStats,
    this.allTags,
    this.auditReport,
    this.filteredItems,
  });

  List<VaultItem>? allUnlockedItems;
  Map<String, VaultItem>? itemsById;
  List<VaultItem>? activeItems;
  _SidebarStats? sidebarStats;
  List<String>? allTags;
  PasswordAuditReport? auditReport;
  List<VaultItem>? filteredItems;
}

class VaultSessionState {
  const VaultSessionState({
    this.phase = VaultScreenPhase.loading,
    this.vaults = const [],
    this.unlockedVaults = const {},
    this.selectedVaultId,
    this.selectedItemId,
    this.searchQuery = '',
    this.ftsMatchedItemIds,
    this.filter = const BrowseFilter(),
    this.sortOrder = ItemSortOrder.title,
    this.isBusy = false,
    this.errorMessage,
    this.pendingAutofill,
    this.pendingAutofillSave,
    this.clipboardCountdown = 0,
    this.lastSyncMessage,
    this.breachCountsByItemId = const {},
    this.breachCheckedAt,
    this.isCheckingBreaches = false,
    this.breachCheckCompleted = 0,
    this.breachCheckTotal = 0,
    this.breachError,
    this.masterUnlockedVaultIdsThisAppRun = const {},
    this.masterUnlockedVaultIdsThisOsBoot = const {},
    this.assistantMode = false,
    this.pendingBrowserPairing,
    this.pairedBrowsers = const [],
  });

  static final Expando<_VaultSessionDerivedCache> _fallbackCache =
      Expando<_VaultSessionDerivedCache>();

  _VaultSessionDerivedCache get _derived =>
      _fallbackCache[this] ??= _VaultSessionDerivedCache();

  final VaultScreenPhase phase;
  final List<VaultSummary> vaults;
  final Map<String, UnlockedVault> unlockedVaults;
  final String? selectedVaultId; // null = 全部已解锁保险库
  final String? selectedItemId; // null = 主页仪表盘
  final String searchQuery;
  final Set<String>? ftsMatchedItemIds;
  final BrowseFilter filter;
  final ItemSortOrder sortOrder;
  final bool isBusy;
  final String? errorMessage;
  final PendingAutofillRequest? pendingAutofill;
  final PendingAutofillSave? pendingAutofillSave;
  final int clipboardCountdown;
  final String? lastSyncMessage;
  final Map<String, int> breachCountsByItemId;
  final DateTime? breachCheckedAt;
  final bool isCheckingBreaches;
  final int breachCheckCompleted;
  final int breachCheckTotal;
  final String? breachError;
  final Set<String> masterUnlockedVaultIdsThisAppRun;
  final Set<String> masterUnlockedVaultIdsThisOsBoot;
  final bool assistantMode;
  final PendingBrowserPairing? pendingBrowserPairing;
  final List<PairedBrowserClient> pairedBrowsers;

  QuickUnlockBlockKind? quickUnlockBlockKind(
    VaultSummary vault, {
    required bool enabled,
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    if (!enabled) return null;
    if (!settingsLoaded) return QuickUnlockBlockKind.loadingSettings;
    if (!masterUnlockedVaultIdsThisOsBoot.contains(vault.id)) {
      return QuickUnlockBlockKind.osRebooted;
    }
    if (requireOnAppStart &&
        !masterUnlockedVaultIdsThisAppRun.contains(vault.id)) {
      return QuickUnlockBlockKind.appRestarted;
    }
    return null;
  }

  String? _quickUnlockBlockReason(
    VaultSummary vault, {
    required bool enabled,
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    return switch (quickUnlockBlockKind(
      vault,
      enabled: enabled,
      requireOnAppStart: requireOnAppStart,
      settingsLoaded: settingsLoaded,
    )) {
      null => null,
      QuickUnlockBlockKind.loadingSettings => '正在加载安全设置...',
      QuickUnlockBlockKind.osRebooted => '检测到系统已重启，为保障安全请先输入主密码解锁',
      QuickUnlockBlockKind.appRestarted => '应用重新启动后，为保障安全请先输入主密码解锁',
    };
  }

  QuickUnlockBlockKind? biometricBlockKind(
    VaultSummary vault, {
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    return quickUnlockBlockKind(
      vault,
      enabled: vault.biometricEnabled,
      requireOnAppStart: requireOnAppStart,
      settingsLoaded: settingsLoaded,
    );
  }

  QuickUnlockBlockKind? pinBlockKind(
    VaultSummary vault, {
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    return quickUnlockBlockKind(
      vault,
      enabled: vault.pinEnabled,
      requireOnAppStart: requireOnAppStart,
      settingsLoaded: settingsLoaded,
    );
  }

  String? biometricBlockReason(
    VaultSummary vault, {
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    return _quickUnlockBlockReason(
      vault,
      enabled: vault.biometricEnabled,
      requireOnAppStart: requireOnAppStart,
      settingsLoaded: settingsLoaded,
    );
  }

  bool canUseBiometricQuickUnlock(
    VaultSummary vault, {
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    return vault.biometricEnabled &&
        biometricBlockReason(
              vault,
              requireOnAppStart: requireOnAppStart,
              settingsLoaded: settingsLoaded,
            ) ==
            null;
  }

  String? pinBlockReason(
    VaultSummary vault, {
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    return _quickUnlockBlockReason(
      vault,
      enabled: vault.pinEnabled,
      requireOnAppStart: requireOnAppStart,
      settingsLoaded: settingsLoaded,
    );
  }

  bool canUsePinQuickUnlock(
    VaultSummary vault, {
    required bool requireOnAppStart,
    bool settingsLoaded = true,
  }) {
    return vault.pinEnabled &&
        pinBlockReason(
              vault,
              requireOnAppStart: requireOnAppStart,
              settingsLoaded: settingsLoaded,
            ) ==
            null;
  }

  VaultSummary? get primaryVaultSummary {
    if (vaults.isEmpty) return null;
    if (selectedVaultId != null) {
      return vaults.where((v) => v.id == selectedVaultId).firstOrNull ??
          vaults.first;
    }
    return vaults.first;
  }

  UnlockedVault? get activeUnlockedVault {
    if (unlockedVaults.isEmpty) return null;
    if (selectedVaultId != null && unlockedVaults.containsKey(selectedVaultId)) {
      return unlockedVaults[selectedVaultId];
    }
    return unlockedVaults.values.first;
  }

  List<VaultItem> get allUnlockedItems {
    final cache = _derived;
    final cached = cache.allUnlockedItems;
    if (cached != null) return cached;
    final list = selectedVaultId != null
        ? List<VaultItem>.unmodifiable(
            unlockedVaults[selectedVaultId]?.data.items ?? const <VaultItem>[],
          )
        : List<VaultItem>.unmodifiable(
            unlockedVaults.values.expand((v) => v.data.items),
          );
    cache.allUnlockedItems = list;
    return list;
  }

  VaultItem? itemById(String? id) => id == null ? null : findUnlockedItemById(id);

  VaultItem? findUnlockedItemById(String id) {
    final cache = _derived;
    var byId = cache.itemsById;
    if (byId == null) {
      final map = <String, VaultItem>{};
      for (final item in allUnlockedItems) {
        map[item.id] = item;
      }
      byId = Map<String, VaultItem>.unmodifiable(map);
      cache.itemsById = byId;
    }
    return byId[id];
  }

  List<VaultItem> get activeItems {
    final cache = _derived;
    final cached = cache.activeItems;
    if (cached != null) return cached;
    final list = List<VaultItem>.unmodifiable(
      allUnlockedItems.where((i) => !i.isDeleted && !i.isArchived),
    );
    cache.activeItems = list;
    return list;
  }

  _SidebarStats get _sidebarStats {
    final cache = _derived;
    final cached = cache.sidebarStats;
    if (cached != null) return cached;

    final categoryCounts = <ItemCategory, int>{};
    final passkeys = <VaultItem>[];
    final totps = <VaultItem>[];
    final attachments = <VaultItem>[];
    final archived = <VaultItem>[];
    final breached = <VaultItem>[];
    var favorites = 0;
    var trash = 0;

    for (final item in allUnlockedItems) {
      if (item.isDeleted) {
        trash++;
        continue;
      }
      if (item.isArchived) {
        archived.add(item);
        continue;
      }
      categoryCounts[item.category] = (categoryCounts[item.category] ?? 0) + 1;
      if (item.isFavorite) favorites++;
      if (item.hasPasskey) passkeys.add(item);
      if (item.hasAttachments) attachments.add(item);
      if (breachCountsByItemId.containsKey(item.id)) breached.add(item);
      final rawTotp = item.primaryTotp;
      if (rawTotp != null &&
          rawTotp.trim().isNotEmpty &&
          TotpConfig.parse(rawTotp) != null) {
        totps.add(item);
      }
    }

    final stats = _SidebarStats(
      categoryCounts: Map<ItemCategory, int>.unmodifiable(categoryCounts),
      favoritesCount: favorites,
      trashCount: trash,
      passkeyItems: List<VaultItem>.unmodifiable(passkeys),
      totpItems: List<VaultItem>.unmodifiable(totps),
      attachmentItems: List<VaultItem>.unmodifiable(attachments),
      archivedItems: List<VaultItem>.unmodifiable(archived),
      breachedItems: List<VaultItem>.unmodifiable(breached),
    );
    cache.sidebarStats = stats;
    return stats;
  }

  List<VaultItem> get breachedItems => _sidebarStats.breachedItems;

  List<VaultItem> get totpItems => _sidebarStats.totpItems;

  List<VaultItem> get passkeyItems => _sidebarStats.passkeyItems;

  List<VaultItem> get attachmentItems => _sidebarStats.attachmentItems;

  List<VaultItem> get archivedItems => _sidebarStats.archivedItems;

  int get archivedCount => _sidebarStats.archivedItems.length;

  int countForCategory(ItemCategory category) =>
      _sidebarStats.categoryCounts[category] ?? 0;

  int get favoritesCount => _sidebarStats.favoritesCount;

  int get trashCount => _sidebarStats.trashCount;

  List<VaultItem> get filteredItems {
    final cache = _derived;
    final cached = cache.filteredItems;
    if (cached != null) return cached;
    final query = searchQuery.trim().toLowerCase();
    Set<String>? auditIds;
    if (filter.kind == BrowseFilterKind.audit) {
      final report = auditReport;
      final list = switch (filter.auditType) {
        AuditFilterType.strong => report.strongItems,
        AuditFilterType.breached => breachedItems,
        AuditFilterType.weak => report.weakItems,
        AuditFilterType.similar => report.similarItems,
        AuditFilterType.old => report.oldItems,
        AuditFilterType.missing2fa => report.missing2faItems,
        AuditFilterType.expiring => report.expiringCards,
        null => const <VaultItem>[],
      };
      auditIds = list.map((e) => e.id).toSet();
    } else if (filter.kind == BrowseFilterKind.totp) {
      auditIds = totpItems.map((e) => e.id).toSet();
    }

    final items = allUnlockedItems.where((item) {
      if (filter.kind == BrowseFilterKind.trash) {
        if (!item.isDeleted) return false;
      } else if (filter.kind == BrowseFilterKind.archived) {
        if (item.isDeleted || !item.isArchived) return false;
      } else {
        if (item.isDeleted || item.isArchived) return false;
        switch (filter.kind) {
          case BrowseFilterKind.all:
            break;
          case BrowseFilterKind.favorites:
            if (!item.isFavorite) return false;
          case BrowseFilterKind.category:
            if (item.category != filter.category) return false;
          case BrowseFilterKind.tag:
            if (!item.tags.contains(filter.tag)) return false;
          case BrowseFilterKind.audit:
          case BrowseFilterKind.totp:
            if (auditIds == null || !auditIds.contains(item.id)) return false;
          case BrowseFilterKind.passkey:
            if (!item.hasPasskey) return false;
          case BrowseFilterKind.attachments:
            if (!item.hasAttachments) return false;
          case BrowseFilterKind.archived:
          case BrowseFilterKind.trash:
            break;
        }
      }

      if (query.isEmpty) return true;
      final ftsIds = ftsMatchedItemIds;
      if (ftsIds != null) {
        return ftsIds.contains(item.id);
      }
      if (item.title.toLowerCase().contains(query)) return true;
      if (item.subtitle.toLowerCase().contains(query)) return true;
      if (item.tags.any((t) => t.toLowerCase().contains(query))) return true;
      return item.fields.any(
        (f) => !f.isSensitive && f.value.toLowerCase().contains(query),
      );
    }).toList();

    switch (sortOrder) {
      case ItemSortOrder.title:
        final keyed = items
            .map(
              (item) => (
                item: item,
                key: item.title.trim().toLowerCase(),
              ),
            )
            .toList(growable: false);
        keyed.sort((a, b) {
          final cmp = a.key.compareTo(b.key);
          if (cmp != 0) return cmp;
          return b.item.updatedAt.compareTo(a.item.updatedAt);
        });
        items
          ..clear()
          ..addAll(keyed.map((e) => e.item));
      case ItemSortOrder.chineseFirstChar:
        final keyed = items
            .map(
              (item) => (
                item: item,
                key: ChineseSort.keyFor(item.title, item.derivedSubtitle),
              ),
            )
            .toList(growable: false);
        keyed.sort((a, b) {
          final cmp = ChineseSort.compareKeys(a.key, b.key);
          if (cmp != 0) return cmp;
          return b.item.updatedAt.compareTo(a.item.updatedAt);
        });
        items
          ..clear()
          ..addAll(keyed.map((e) => e.item));
      case ItemSortOrder.updatedAt:
        items.sort((a, b) {
          if (a.isFavorite != b.isFavorite) {
            return a.isFavorite ? -1 : 1;
          }
          return b.updatedAt.compareTo(a.updatedAt);
        });
      case ItemSortOrder.createdAt:
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    final frozen = List<VaultItem>.unmodifiable(items);
    cache.filteredItems = frozen;
    return frozen;
  }

  List<String> get allTags {
    final cache = _derived;
    final cached = cache.allTags;
    if (cached != null) return cached;
    final tags = <String>{};
    for (final item in activeItems) {
      tags.addAll(item.tags);
    }
    final list = List<String>.unmodifiable(tags.toList()..sort());
    cache.allTags = list;
    return list;
  }

  PasswordAuditReport get auditReport {
    final cache = _derived;
    final cached = cache.auditReport;
    if (cached != null) return cached;
    final computed = PasswordAuditService.analyze(
      allUnlockedItems,
      breachedItemIds: breachCountsByItemId.keys.toSet(),
    );
    cache.auditReport = computed;
    return computed;
  }

  VaultSessionState copyWith({
    VaultScreenPhase? phase,
    List<VaultSummary>? vaults,
    Map<String, UnlockedVault>? unlockedVaults,
    String? selectedVaultId,
    bool clearSelectedVaultId = false,
    String? selectedItemId,
    bool clearSelectedItemId = false,
    String? searchQuery,
    Set<String>? ftsMatchedItemIds,
    bool clearFtsMatchedItemIds = false,
    BrowseFilter? filter,
    ItemSortOrder? sortOrder,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    PendingAutofillRequest? pendingAutofill,
    bool clearPendingAutofill = false,
    PendingAutofillSave? pendingAutofillSave,
    bool clearPendingAutofillSave = false,
    int? clipboardCountdown,
    String? lastSyncMessage,
    Map<String, int>? breachCountsByItemId,
    DateTime? breachCheckedAt,
    bool clearBreachCheckedAt = false,
    bool? isCheckingBreaches,
    int? breachCheckCompleted,
    int? breachCheckTotal,
    String? breachError,
    bool clearBreachError = false,
    Set<String>? masterUnlockedVaultIdsThisAppRun,
    Set<String>? masterUnlockedVaultIdsThisOsBoot,
    bool? assistantMode,
    PendingBrowserPairing? pendingBrowserPairing,
    bool clearPendingBrowserPairing = false,
    List<PairedBrowserClient>? pairedBrowsers,
  }) {
    final nextUnlockedVaults = unlockedVaults ?? this.unlockedVaults;
    final nextSelectedVaultId = clearSelectedVaultId
        ? null
        : (selectedVaultId ?? this.selectedVaultId);
    final nextSearchQuery = searchQuery ?? this.searchQuery;
    final nextFtsIds = clearFtsMatchedItemIds
        ? null
        : (ftsMatchedItemIds ?? this.ftsMatchedItemIds);
    final nextFilter = filter ?? this.filter;
    final nextSortOrder = sortOrder ?? this.sortOrder;
    final nextBreachCounts = breachCountsByItemId ?? this.breachCountsByItemId;

    final sameVaultScope =
        identical(nextUnlockedVaults, this.unlockedVaults) &&
            nextSelectedVaultId == this.selectedVaultId;
    final sameBreach =
        identical(nextBreachCounts, this.breachCountsByItemId);
    final sameFilterDeps = sameVaultScope &&
        sameBreach &&
        nextSearchQuery == this.searchQuery &&
        identical(nextFtsIds, this.ftsMatchedItemIds) &&
        nextFilter == this.filter &&
        nextSortOrder == this.sortOrder;

    final _VaultSessionDerivedCache? nextCache;
    if (sameFilterDeps) {
      nextCache = _derived;
    } else if (sameVaultScope && sameBreach) {
      final src = _derived;
      nextCache = _VaultSessionDerivedCache(
        allUnlockedItems: src.allUnlockedItems,
        itemsById: src.itemsById,
        activeItems: src.activeItems,
        sidebarStats: src.sidebarStats,
        allTags: src.allTags,
        auditReport: src.auditReport,
      );
    } else if (sameVaultScope) {
      final src = _derived;
      nextCache = _VaultSessionDerivedCache(
        allUnlockedItems: src.allUnlockedItems,
        itemsById: src.itemsById,
        activeItems: src.activeItems,
        allTags: src.allTags,
        filteredItems: nextFilter.kind != BrowseFilterKind.audit
            ? src.filteredItems
            : null,
      );
    } else {
      nextCache = null;
    }

    final next = VaultSessionState(
      phase: phase ?? this.phase,
      vaults: vaults ?? this.vaults,
      unlockedVaults: nextUnlockedVaults,
      selectedVaultId: nextSelectedVaultId,
      selectedItemId: clearSelectedItemId
          ? null
          : (selectedItemId ?? this.selectedItemId),
      searchQuery: nextSearchQuery,
      ftsMatchedItemIds: nextFtsIds,
      filter: nextFilter,
      sortOrder: nextSortOrder,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pendingAutofill: clearPendingAutofill
          ? null
          : (pendingAutofill ?? this.pendingAutofill),
      pendingAutofillSave: clearPendingAutofillSave
          ? null
          : (pendingAutofillSave ?? this.pendingAutofillSave),
      clipboardCountdown: clipboardCountdown ?? this.clipboardCountdown,
      lastSyncMessage: lastSyncMessage ?? this.lastSyncMessage,
      breachCountsByItemId: nextBreachCounts,
      breachCheckedAt: clearBreachCheckedAt
          ? null
          : (breachCheckedAt ?? this.breachCheckedAt),
      isCheckingBreaches: isCheckingBreaches ?? this.isCheckingBreaches,
      breachCheckCompleted: breachCheckCompleted ?? this.breachCheckCompleted,
      breachCheckTotal: breachCheckTotal ?? this.breachCheckTotal,
      breachError: clearBreachError ? null : (breachError ?? this.breachError),
      masterUnlockedVaultIdsThisAppRun: masterUnlockedVaultIdsThisAppRun ??
          this.masterUnlockedVaultIdsThisAppRun,
      masterUnlockedVaultIdsThisOsBoot: masterUnlockedVaultIdsThisOsBoot ??
          this.masterUnlockedVaultIdsThisOsBoot,
      assistantMode: assistantMode ?? this.assistantMode,
      pendingBrowserPairing: clearPendingBrowserPairing
          ? null
          : (pendingBrowserPairing ?? this.pendingBrowserPairing),
      pairedBrowsers: pairedBrowsers ?? this.pairedBrowsers,
    );
    if (nextCache != null) {
      _fallbackCache[next] = nextCache;
    }
    return next;
  }
}

class _SidebarStats {
  const _SidebarStats({
    required this.categoryCounts,
    required this.favoritesCount,
    required this.trashCount,
    required this.passkeyItems,
    required this.totpItems,
    required this.attachmentItems,
    required this.archivedItems,
    required this.breachedItems,
  });

  final Map<ItemCategory, int> categoryCounts;
  final int favoritesCount;
  final int trashCount;
  final List<VaultItem> passkeyItems;
  final List<VaultItem> totpItems;
  final List<VaultItem> attachmentItems;
  final List<VaultItem> archivedItems;
  final List<VaultItem> breachedItems;
}

class VaultSessionNotifier extends Notifier<VaultSessionState> {
  static const _kSortOrder = 'vault_sort_order';
  final VaultRepository _repo = VaultRepository();
  final WebDavSyncService _webDav = WebDavSyncService();
  final BreachCheckService _breachCheck = BreachCheckService();
  final BootSessionService _bootSession = BootSessionService();
  final LocalAuthentication _localAuth = LocalAuthentication();
  final HlcClock _hlcClock = HlcClock();
  BrowserIpcServer? _ipcServer;
  static const _uuid = Uuid();

  Timer? _autoLockTimer;
  Timer? _windowsIdleCheckTimer;
  DateTime _lastActivityAt = DateTime.now();
  DateTime _lastAutoLockTimerResetAt = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _clipboardTimer;
  String? _lastCopiedSensitiveValue;
  final Map<String, Timer> _autoSyncTimers = {};
  final Map<String, Future<WebDavSyncResult>> _activeSyncFutures = {};

  @override
  VaultSessionState build() {
    ref.listen<int>(
      settingsProvider.select((s) => s.autoLockMinutes),
      (_, _) => recordUserActivity(),
    );
    ref.onDispose(() {
      _disposed = true;
      _autoLockTimer?.cancel();
      _windowsIdleCheckTimer?.cancel();
      _clipboardTimer?.cancel();
      PlatformBridge.setWindowsSystemLockListener(null);
      PlatformBridge.setWindowsAssistantModeListener(null);
      PlatformBridge.setWindowsTrayLockListener(null);
      PlatformBridge.setWindowsIpcListeners();
      for (final timer in _autoSyncTimers.values) {
        timer.cancel();
      }
      _autoSyncTimers.clear();
      _lastCopiedSensitiveValue = null;
    });
    unawaited(_init());
    return const VaultSessionState();
  }

  bool _disposed = false;

  VaultRepository get repository => _repo;

  void _triggerLockAll(String reason) {
    unawaited(
      lockAll().catchError((Object e) {
        AppDiagnostics.record(
          'session.lock',
          'Failed to lock vaults ($reason)',
          error: e,
          level: AppDiagnosticLevel.error,
        );
      }),
    );
  }

  Future<void> _init() async {
    try {
      await _hlcClock.ensurePersistentNodeId();
      PlatformBridge.setWindowsSystemLockListener(() {
        if (state.phase == VaultScreenPhase.unlocked &&
            ref.read(settingsProvider).lockOnSystemLock) {
          _triggerLockAll('system_lock');
        }
      });
      PlatformBridge.setWindowsAssistantModeListener((active) {
        state = state.copyWith(assistantMode: active);
        recordUserActivity();
      });
      PlatformBridge.setWindowsTrayLockListener(() {
        if (state.phase == VaultScreenPhase.unlocked) {
          _triggerLockAll('tray_lock');
        }
      });
      if (PlatformBridge.isWindows) {
        final server = BrowserIpcServer(
          sendRaw: PlatformBridge.sendWindowsIpcMessage,
          loadPairedClients: _repo.keyStore.listPairedBrowsers,
          savePairedClients: _repo.keyStore.savePairedBrowsers,
          isVaultUnlocked: () => state.phase == VaultScreenPhase.unlocked,
          getActiveItems: () => state.unlockedVaults.values
              .expand((v) => v.data.items)
              .where((i) => !i.isDeleted && !i.isArchived)
              .toList(),
          onPendingPairingChanged: (pairing) {
            state = pairing == null
                ? state.copyWith(clearPendingBrowserPairing: true)
                : state.copyWith(pendingBrowserPairing: pairing);
            if (pairing != null) {
              unawaited(PlatformBridge.showWindowsMainWindow());
            }
          },
          onPairedClientsChanged: (clients) {
            state = state.copyWith(pairedBrowsers: clients);
          },
          onSaveCredentialRequested: ({
            required String url,
            required String title,
            required String username,
            required String password,
          }) {
            final host = BrowserIpcServer.extractHost(url) ?? title;
            state = state.copyWith(
              pendingAutofillSave: PendingAutofillSave(
                username: username,
                password: password,
                webDomain: host,
                packageName: '',
              ),
            );
            unawaited(PlatformBridge.showWindowsMainWindow());
          },
        );
        _ipcServer = server;
        await server.init();
        PlatformBridge.setWindowsIpcListeners(
          onMessage: (cid, payload) => unawaited(
            server.handleIncomingMessage(cid, payload).catchError((Object e) {
              AppDiagnostics.record(
                'ipc.server',
                'Failed handling incoming IPC message',
                error: e,
                level: AppDiagnosticLevel.error,
              );
            }),
          ),
          onDisconnected: (cid) => unawaited(
            server.handleDisconnected(cid).catchError((Object e) {
              AppDiagnostics.record(
                'ipc.server',
                'Failed handling IPC disconnect',
                error: e,
                level: AppDiagnosticLevel.error,
              );
            }),
          ),
        );
      }
      // Only start the Windows OS idle timer when a vault is actually unlocked.
      _syncWindowsIdleTimer();
      PlatformBridge.setPendingAutofillListener((req) {
        if (req == null) {
          state = state.copyWith(clearPendingAutofill: true);
        } else {
          state = state.copyWith(
            pendingAutofill: req,
            searchQuery:
                req.webDomain.isNotEmpty ? req.webDomain : state.searchQuery,
          );
        }
      });
      PlatformBridge.setPendingAutofillSaveListener((save) {
        if (save == null) {
          state = state.copyWith(clearPendingAutofillSave: true);
        } else {
          state = state.copyWith(pendingAutofillSave: save);
        }
      });
      final vaults = await _repo.listVaults();
      final autofillReq = await PlatformBridge.getPendingAutofillRequest();
      final autofillSave = await PlatformBridge.getPendingAutofillSave();
      final bootUnlockedIds =
          await _bootSession.getUnlockedVaultIdsInCurrentBoot(
        vaults.map((v) => v.id),
      );
      var savedSortOrder = ItemSortOrder.title;
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedName = prefs.getString(_kSortOrder);
        if (savedName != null) {
          savedSortOrder = ItemSortOrder.values.firstWhere(
            (o) => o.name == savedName,
            orElse: () => ItemSortOrder.title,
          );
        }
      } on Exception catch (e) {
        AppDiagnostics.record(
          'session.prefs',
          'Failed to load sortOrder preference',
          error: e,
        );
      }
      if (_disposed) return;
      state = state.copyWith(
        vaults: vaults,
        selectedVaultId: vaults.isNotEmpty ? vaults.first.id : null,
        phase: vaults.isEmpty
            ? VaultScreenPhase.onboarding
            : VaultScreenPhase.locked,
        sortOrder: savedSortOrder,
        pendingAutofill: autofillReq,
        pendingAutofillSave: autofillSave,
        searchQuery: autofillReq?.webDomain ?? '',
        masterUnlockedVaultIdsThisAppRun: const {},
        masterUnlockedVaultIdsThisOsBoot: bootUnlockedIds,
      );
    } catch (e) {
      AppDiagnostics.record(
        'session.init',
        'Failed to initialize vault session',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      if (!_disposed) {
        state = state.copyWith(
          phase: VaultScreenPhase.locked,
          errorMessage:
              '初始化保险库会话失败: ${e.toString().replaceFirst('VaultDecryptionException: ', '')}',
        );
      }
    }
  }

  void _syncWindowsIdleTimer() {
    if (!PlatformBridge.isWindows) return;
    final minutes = ref.read(settingsProvider).autoLockMinutes;
    final shouldRun =
        state.phase == VaultScreenPhase.unlocked && minutes > 0;
    if (!shouldRun) {
      _windowsIdleCheckTimer?.cancel();
      _windowsIdleCheckTimer = null;
      return;
    }
    if (_windowsIdleCheckTimer == null || !_windowsIdleCheckTimer!.isActive) {
      _windowsIdleCheckTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _checkWindowsIdleLock(),
      );
    }
  }

  void _checkWindowsIdleLock() {
    if (state.phase != VaultScreenPhase.unlocked) {
      _syncWindowsIdleTimer();
      return;
    }
    final minutes = ref.read(settingsProvider).autoLockMinutes;
    if (minutes <= 0) {
      _syncWindowsIdleTimer();
      return;
    }
    final threshold = Duration(minutes: minutes);
    final appIdle = DateTime.now().difference(_lastActivityAt);
    final osIdle = WindowsIdleMonitor.getSystemIdleDuration();
    if (appIdle >= threshold && (osIdle == null || osIdle >= threshold)) {
      _triggerLockAll('windows_idle');
    }
  }

  Future<void> openAssistantMode() async {
    state = state.copyWith(assistantMode: true);
    await PlatformBridge.setWindowsAssistantMode(true);
    recordUserActivity();
  }

  Future<void> dismissAssistant() async {
    state = state.copyWith(assistantMode: false);
    await PlatformBridge.setWindowsAssistantMode(false, hideIfInactive: true);
  }

  Future<void> expandFromAssistant() async {
    state = state.copyWith(assistantMode: false);
    await PlatformBridge.setWindowsAssistantMode(false, hideIfInactive: false);
    recordUserActivity();
  }

  Future<void> rejectPendingBrowserPairing(int connectionId) async {
    await _ipcServer?.rejectPendingPairing(connectionId);
  }

  Future<void> revokePairedBrowser(String clientId) async {
    await _ipcServer?.revokeClient(clientId);
  }

  Future<BrowserRegistrationResult> registerBrowserExtensions(
    String chromeIdsRaw,
  ) {
    final ids = BrowserExtensionRegistrar.parseChromeExtensionIds(chromeIdsRaw);
    return BrowserExtensionRegistrar.registerWindowsHosts(
      chromeExtensionIds: ids,
    );
  }

  void recordUserActivity() {
    final now = DateTime.now();
    _lastActivityAt = now;
    if (state.phase != VaultScreenPhase.unlocked) return;
    _syncWindowsIdleTimer();
    final minutes = ref.read(settingsProvider).autoLockMinutes;
    if (minutes <= 0) {
      _autoLockTimer?.cancel();
      _autoLockTimer = null;
      return;
    }
    if (_autoLockTimer == null ||
        !_autoLockTimer!.isActive ||
        now.difference(_lastAutoLockTimerResetAt).inSeconds >= 5) {
      _autoLockTimer?.cancel();
      _autoLockTimer = Timer(Duration(minutes: minutes), lockAll);
      _lastAutoLockTimerResetAt = now;
    }
  }

  Future<void> lockAll() async {
    _autoLockTimer?.cancel();
    _autoLockTimer = null;
    _lastAutoLockTimerResetAt = DateTime.fromMillisecondsSinceEpoch(0);
    _windowsIdleCheckTimer?.cancel();
    _windowsIdleCheckTimer = null;
    for (final timer in _autoSyncTimers.values) {
      timer.cancel();
    }
    _autoSyncTimers.clear();
    final hadActiveClipboardTimer = _clipboardTimer?.isActive ?? false;
    _clipboardTimer?.cancel();
    _clipboardTimer = null;
    final copiedVal = _lastCopiedSensitiveValue;
    _lastCopiedSensitiveValue = null;

    final toZeroize = state.unlockedVaults.values.toList();
    final pendingPairingConnId = state.pendingBrowserPairing?.connectionId;
    if (state.vaults.isEmpty) {
      state = state.copyWith(
        phase: VaultScreenPhase.onboarding,
        unlockedVaults: const {},
        clearSelectedItemId: true,
        clearFtsMatchedItemIds: true,
        clearPendingAutofillSave: true,
        clearPendingBrowserPairing: true,
        clipboardCountdown: 0,
        breachCountsByItemId: const {},
        clearBreachCheckedAt: true,
        isCheckingBreaches: false,
        breachCheckCompleted: 0,
        breachCheckTotal: 0,
        clearBreachError: true,
      );
    } else {
      state = state.copyWith(
        phase: VaultScreenPhase.locked,
        unlockedVaults: const {},
        clearSelectedItemId: true,
        clearFtsMatchedItemIds: true,
        clearPendingAutofillSave: true,
        clearPendingBrowserPairing: true,
        clipboardCountdown: 0,
        breachCountsByItemId: const {},
        clearBreachCheckedAt: true,
        isCheckingBreaches: false,
        breachCheckCompleted: 0,
        breachCheckTotal: 0,
        clearBreachError: true,
        clearError: true,
      );
    }

    _repo.closeAllStores();
    for (final unlocked in toZeroize) {
      VaultCrypto.zeroize(unlocked.dek);
    }

    if (hadActiveClipboardTimer && copiedVal != null) {
      unawaited(PlatformBridge.clearSensitiveClipboardIfMatches(copiedVal));
    }
    await PlatformBridge.clearAutofillSessionCache();
    await PlatformBridge.clearPendingAutofillSave();
    if (pendingPairingConnId != null) {
      try {
        await _ipcServer?.rejectPendingPairing(pendingPairingConnId);
      } on Exception catch (e) {
        AppDiagnostics.record(
          'ipc.lock',
          'Failed to reject pending browser pairing during lockAll',
          error: e,
        );
      }
    }
  }

  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported || canCheck;
    } on MissingPluginException catch (e) {
      AppDiagnostics.record(
        'auth.biometric',
        'Biometric availability check failed',
        error: e,
      );
      return false;
    } on PlatformException catch (e) {
      AppDiagnostics.record(
        'auth.biometric',
        'Biometric availability check failed',
        error: e,
      );
      return false;
    }
  }

  Future<void> createInitialVault({
    required String name,
    required String masterPassword,
    bool enableBiometric = false,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      var bioOk = enableBiometric;
      if (bioOk) {
        bioOk = await isBiometricAvailable();
      }
      final cap = bioOk ? await PlatformBridge.getHardwareKeyCapability() : null;
      final useImmediateLegacySave = bioOk && (cap == null || !cap.supported);
      var unlocked = await _repo.createVault(
        name: name.trim().isEmpty ? '个人保险库' : name.trim(),
        masterPassword: masterPassword,
        enableBiometric: useImmediateLegacySave,
      );
      String? bioBindWarning;
      if (bioOk && cap != null && cap.supported) {
        try {
          final sealed = await PlatformBridge.sealDekHardware(
            vaultId: unlocked.summary.id,
            dek: unlocked.dek,
            reason: '验证身份以绑定硬件生物识别密钥',
          );
          if (sealed != null) {
            final envelope = HardwareKeyEnvelope(
              platform: PlatformBridge.isAndroid ? 'android' : 'windows',
              backing: sealed.backing,
              wrappedBase64: sealed.wrappedBase64,
              ivBase64: sealed.ivBase64,
            );
            await _repo.saveHardwareBiometricDek(unlocked.summary, envelope);
            unlocked = unlocked.copyWith(
              summary: unlocked.summary.copyWith(biometricEnabled: true),
            );
          }
        } on HardwareKeyException catch (e) {
          if (e.code != 'AUTH_CANCELLED') {
            AppDiagnostics.record(
              'auth.hw_bind',
              'Hardware key binding failed during onboarding',
              error: e,
              level: AppDiagnosticLevel.error,
            );
            bioBindWarning = '保险库已创建，但硬件生物识别绑定失败: ${e.message}';
          }
        } on Exception catch (e) {
          AppDiagnostics.record(
            'auth.hw_bind',
            'Unexpected error during onboarding hardware binding',
            error: e,
            level: AppDiagnosticLevel.error,
          );
          bioBindWarning = '保险库已创建，但硬件生物识别绑定失败';
        }
      }
      await _bootSession.markMasterPasswordUnlocked(unlocked.summary.id);
      final vaults = await _repo.listVaults();
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
        vaults: vaults,
        unlockedVaults: {unlocked.summary.id: unlocked},
        selectedVaultId: unlocked.summary.id,
        isBusy: false,
        errorMessage: bioBindWarning,
        masterUnlockedVaultIdsThisAppRun: {
          ...state.masterUnlockedVaultIdsThisAppRun,
          unlocked.summary.id,
        },
        masterUnlockedVaultIdsThisOsBoot: {
          ...state.masterUnlockedVaultIdsThisOsBoot,
          unlocked.summary.id,
        },
      );
      await _syncAutofillCache();
      recordUserActivity();
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: '创建保险库失败: $e');
    }
  }

  Future<String?> createAdditionalVault({
    required String name,
    required String masterPassword,
    int colorValue = 0xFF0EA5E9,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final unlocked = await _repo.createVault(
        name: name.trim().isEmpty ? '工作保险库' : name.trim(),
        masterPassword: masterPassword,
        colorValue: colorValue,
      );
      await _bootSession.markMasterPasswordUnlocked(unlocked.summary.id);
      final vaults = await _repo.listVaults();
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[unlocked.summary.id] = unlocked;
      state = state.copyWith(
        vaults: vaults,
        unlockedVaults: nextUnlocked,
        selectedVaultId: unlocked.summary.id,
        isBusy: false,
        masterUnlockedVaultIdsThisAppRun: {
          ...state.masterUnlockedVaultIdsThisAppRun,
          unlocked.summary.id,
        },
        masterUnlockedVaultIdsThisOsBoot: {
          ...state.masterUnlockedVaultIdsThisOsBoot,
          unlocked.summary.id,
        },
      );
      await _syncAutofillCache();
      return null;
    } catch (e) {
      AppDiagnostics.record(
        'session.create_vault',
        'Failed to create additional vault',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      final msg = '新增保险库失败: $e';
      state = state.copyWith(isBusy: false, errorMessage: msg);
      return msg;
    }
  }

  Future<bool> unlockWithPassword(
    VaultSummary summary,
    String password,
  ) async {
    if (state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final unlocked = await _repo.unlockWithPassword(summary, password);
      await _bootSession.markMasterPasswordUnlocked(summary.id);
      final vaults = await _repo.listVaults();
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[summary.id] = unlocked;
      final ftsIds = _computeFtsMatchIds(
        state.searchQuery,
        nextUnlocked.keys,
      );
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
        vaults: vaults,
        unlockedVaults: nextUnlocked,
        selectedVaultId: summary.id,
        ftsMatchedItemIds: ftsIds,
        clearFtsMatchedItemIds: ftsIds == null,
        isBusy: false,
        masterUnlockedVaultIdsThisAppRun: {
          ...state.masterUnlockedVaultIdsThisAppRun,
          summary.id,
        },
        masterUnlockedVaultIdsThisOsBoot: {
          ...state.masterUnlockedVaultIdsThisOsBoot,
          summary.id,
        },
      );
      await _syncAutofillCache();
      recordUserActivity();
      return true;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('VaultDecryptionException: ', ''),
      );
      return false;
    }
  }

  Future<bool> unlockWithPin(VaultSummary summary, String pin) async {
    if (state.isBusy) return false;
    final settings = ref.read(settingsProvider);
    final blockReason = state.pinBlockReason(
      summary,
      requireOnAppStart: settings.requireMasterPasswordOnAppStart,
      settingsLoaded: settings.loaded,
    );
    if (blockReason != null) {
      state = state.copyWith(isBusy: false, errorMessage: blockReason);
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final unlocked = await _repo.unlockWithPin(summary, pin);
      final vaults = await _repo.listVaults();
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[summary.id] = unlocked;
      final ftsIds = _computeFtsMatchIds(
        state.searchQuery,
        nextUnlocked.keys,
      );
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
        vaults: vaults,
        unlockedVaults: nextUnlocked,
        selectedVaultId: summary.id,
        ftsMatchedItemIds: ftsIds,
        clearFtsMatchedItemIds: ftsIds == null,
        isBusy: false,
      );
      await _syncAutofillCache();
      recordUserActivity();
      return true;
    } catch (e) {
      final vaults = await _repo.listVaults();
      state = state.copyWith(
        vaults: vaults,
        isBusy: false,
        errorMessage: e.toString().replaceFirst('VaultDecryptionException: ', ''),
      );
      return false;
    }
  }

  Future<bool> unlockWithBiometric(VaultSummary summary) async {
    if (state.isBusy) return false;
    final settings = ref.read(settingsProvider);
    final blockReason = state.biometricBlockReason(
      summary,
      requireOnAppStart: settings.requireMasterPasswordOnAppStart,
      settingsLoaded: settings.loaded,
    );
    if (blockReason != null) {
      state = state.copyWith(isBusy: false, errorMessage: blockReason);
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final hwEnvelope = await _repo.keyStore.readHardwareEnvelope(summary.id);
      UnlockedVault unlocked;

      if (hwEnvelope != null) {
        if (!PlatformBridge.isAndroid) {
          final authenticated = await _localAuth.authenticate(
            localizedReason: '验证身份以解锁 ${summary.name}',
            options: const AuthenticationOptions(
              biometricOnly: false,
              stickyAuth: true,
            ),
          );
          if (!authenticated) {
            state = state.copyWith(isBusy: false);
            return false;
          }
        }

        Uint8List? plainDek;
        try {
          plainDek = await PlatformBridge.unsealDekHardware(
            vaultId: summary.id,
            wrappedBase64: hwEnvelope.wrappedBase64,
            ivBase64: hwEnvelope.ivBase64,
            backing: hwEnvelope.backing,
            reason: '验证生物识别以解封「${summary.name}」',
          );
        } on HardwareKeyException catch (e) {
          if (e.code == 'KEY_INVALIDATED' || e.code == 'KEY_MISSING') {
            await _repo.disableBiometricForSummary(summary);
            final vaults = await _repo.listVaults();
            state = state.copyWith(
              vaults: vaults,
              isBusy: false,
              errorMessage: e.code == 'KEY_INVALIDATED'
                  ? '检测到系统生物识别信息已变更，原硬件密钥已失效，请使用主密码解锁后重新开启'
                  : '硬件密钥凭据缺失，请使用主密码解锁后重新开启',
            );
            return false;
          }
          if (e.code == 'AUTH_CANCELLED') {
            state = state.copyWith(isBusy: false);
            return false;
          }
          state = state.copyWith(isBusy: false, errorMessage: e.message);
          return false;
        }

        if (plainDek == null) {
          state = state.copyWith(
            isBusy: false,
            errorMessage: '当前设备不支持硬件解封，请使用主密码解锁',
          );
          return false;
        }
        unlocked = await _repo.unlockWithResolvedDek(summary, plainDek);
      } else {
        // Legacy DEK path (compatibility with pre-2B vaults)
        final authenticated = await _localAuth.authenticate(
          localizedReason: '验证身份以解锁 ${summary.name}',
          options: AuthenticationOptions(
            biometricOnly: PlatformBridge.isAndroid,
            stickyAuth: true,
          ),
        );
        if (!authenticated) {
          state = state.copyWith(isBusy: false);
          return false;
        }

        unlocked = await _repo.unlockWithBiometric(summary);

        // Opportunistically upgrade Windows legacy DEK to CNG/TPM after successful unlock.
        if (PlatformBridge.isWindows) {
          try {
            final cap = await PlatformBridge.getHardwareKeyCapability();
            if (cap.supported) {
              final sealed = await PlatformBridge.sealDekHardware(
                vaultId: summary.id,
                dek: unlocked.dek,
                reason: '升级硬件密钥保护',
              );
              if (sealed != null) {
                await _repo.saveHardwareBiometricDek(
                  summary,
                  HardwareKeyEnvelope(
                    platform: 'windows',
                    backing: sealed.backing,
                    wrappedBase64: sealed.wrappedBase64,
                    ivBase64: sealed.ivBase64,
                  ),
                );
              }
            }
          } on HardwareKeyException catch (e) {
            AppDiagnostics.record(
              'auth.hw_upgrade',
              'Opportunistic Windows hardware DEK upgrade failed',
              error: e,
            );
          } on Exception catch (e) {
            AppDiagnostics.record(
              'auth.hw_upgrade',
              'Opportunistic Windows hardware DEK upgrade failed',
              error: e,
            );
          }
        }
      }

      final vaults = await _repo.listVaults();
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[summary.id] = unlocked;
      final ftsIds = _computeFtsMatchIds(
        state.searchQuery,
        nextUnlocked.keys,
      );
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
        vaults: vaults,
        unlockedVaults: nextUnlocked,
        selectedVaultId: summary.id,
        ftsMatchedItemIds: ftsIds,
        clearFtsMatchedItemIds: ftsIds == null,
        isBusy: false,
      );
      await _syncAutofillCache();
      recordUserActivity();
      return true;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('VaultDecryptionException: ', ''),
      );
      return false;
    }
  }

  void selectVault(String? vaultId) {
    state = vaultId == null
        ? state.copyWith(
            clearSelectedVaultId: true,
            clearSelectedItemId: true,
            clearError: true,
          )
        : state.copyWith(
            selectedVaultId: vaultId,
            clearSelectedItemId: true,
            clearError: true,
          );
    recordUserActivity();
  }

  void selectItem(String? itemId) {
    if (itemId == state.selectedItemId) {
      recordUserActivity();
      return;
    }
    state = itemId == null
        ? state.copyWith(clearSelectedItemId: true)
        : state.copyWith(selectedItemId: itemId);
    recordUserActivity();
  }

  Set<String>? _computeFtsMatchIds(String query, Iterable<String> vaultIds) {
    if (query.trim().isEmpty || vaultIds.isEmpty) return null;
    return _repo.searchItemIdsAcrossVaults(vaultIds, query);
  }

  void setSearchQuery(String query) {
    if (query == state.searchQuery) return;
    final ftsIds = _computeFtsMatchIds(query, state.unlockedVaults.keys);
    state = state.copyWith(
      searchQuery: query,
      ftsMatchedItemIds: ftsIds,
      clearFtsMatchedItemIds: ftsIds == null,
    );
    recordUserActivity();
  }

  void setFilter(BrowseFilter filter) {
    if (filter == state.filter) return;
    state = state.copyWith(filter: filter);
    recordUserActivity();
  }

  void setSortOrder(ItemSortOrder order) {
    if (order == state.sortOrder) return;
    state = state.copyWith(sortOrder: order);
    recordUserActivity();
    unawaited(_saveSortOrder(order));
  }

  Future<void> _saveSortOrder(ItemSortOrder order) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSortOrder, order.name);
    } on Exception catch (e) {
      AppDiagnostics.record(
        'session.prefs',
        'Failed to save sortOrder preference',
        error: e,
      );
    }
  }

  Future<void> checkBreachesOnline() async {
    if (state.isCheckingBreaches) return;
    state = state.copyWith(
      isCheckingBreaches: true,
      breachCheckCompleted: 0,
      breachCheckTotal: 0,
      clearBreachError: true,
    );
    try {
      final results = await _breachCheck.checkItems(
        state.activeItems,
        concurrency: 6,
        isCancelled: () => state.phase != VaultScreenPhase.unlocked,
        onProgress: (completed, total) {
          if (state.phase == VaultScreenPhase.unlocked &&
              state.isCheckingBreaches) {
            state = state.copyWith(
              breachCheckCompleted: completed,
              breachCheckTotal: total,
            );
          }
        },
      );
      if (state.phase != VaultScreenPhase.unlocked) return;
      state = state.copyWith(
        breachCountsByItemId: results,
        breachCheckedAt: DateTime.now().toUtc(),
        isCheckingBreaches: false,
      );
    } catch (e) {
      if (state.phase != VaultScreenPhase.unlocked) return;
      state = state.copyWith(
        isCheckingBreaches: false,
        breachError: e.toString().replaceFirst('BreachCheckException: ', ''),
      );
    }
    recordUserActivity();
  }

  Future<void> renameVault(UnlockedVault vault, String newName) async {
    final updated = await _repo.renameVault(vault, newName);
    final vaults = await _repo.listVaults();
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[vault.summary.id] = updated;
    state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
    if (updated.summary.webDavEnabled) {
      _scheduleAutoSync(updated.summary.id);
    }
    recordUserActivity();
  }

  Future<void> deleteVault(VaultSummary summary) async {
    _autoSyncTimers[summary.id]?.cancel();
    _autoSyncTimers.remove(summary.id);

    final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults);
    final removed = nextUnlocked.remove(summary.id);
    if (removed != null) {
      VaultCrypto.zeroize(removed.dek);
    }

    await _repo.deleteVault(summary.id);
    await _bootSession.clearBootVerification(summary.id);
    final remainingVaults = await _repo.listVaults();

    String? nextSelectedVaultId = state.selectedVaultId;
    if (nextSelectedVaultId == summary.id) {
      nextSelectedVaultId =
          nextUnlocked.isNotEmpty ? nextUnlocked.keys.first : null;
    }

    final VaultScreenPhase nextPhase;
    if (remainingVaults.isEmpty) {
      nextPhase = VaultScreenPhase.onboarding;
    } else if (nextUnlocked.isEmpty) {
      nextPhase = VaultScreenPhase.locked;
      nextSelectedVaultId = remainingVaults.first.id;
    } else {
      nextPhase = VaultScreenPhase.unlocked;
    }

    state = state.copyWith(
      phase: nextPhase,
      vaults: remainingVaults,
      unlockedVaults: nextUnlocked,
      selectedVaultId: nextSelectedVaultId,
      clearSelectedVaultId: nextSelectedVaultId == null,
      clearSelectedItemId: true,
      masterUnlockedVaultIdsThisAppRun:
          state.masterUnlockedVaultIdsThisAppRun.difference({summary.id}),
      masterUnlockedVaultIdsThisOsBoot:
          state.masterUnlockedVaultIdsThisOsBoot.difference({summary.id}),
    );
    await _syncAutofillCache();
    recordUserActivity();
  }

  Future<void> saveItem(VaultItem item) async {
    final targetVaultId = item.vaultId;
    final vault = state.unlockedVaults[targetVaultId];
    if (vault == null) return;

    final now = DateTime.now().toUtc();
    final existingIdx = vault.data.items.indexWhere((i) => i.id == item.id);
    final oldItem = existingIdx >= 0 ? vault.data.items[existingIdx] : null;
    var updatedItem = item.copyWith(updatedAt: now);

    if (oldItem != null) {
      final oldPwd = oldItem.primaryPassword;
      final newPwd = updatedItem.primaryPassword;
      if (oldPwd != null &&
          oldPwd.isNotEmpty &&
          newPwd != null &&
          oldPwd != newPwd) {
        final history = [
          ...oldItem.passwordHistory,
          PasswordHistoryEntry(value: oldPwd, changedAt: now),
        ];
        updatedItem = updatedItem.copyWith(passwordHistory: history);
      }
    }

    updatedItem = HlcMergeEngine.stampItemChanges(
      previous: oldItem,
      next: updatedItem,
      hlc: _hlcClock.now(wallClock: now),
    );

    final nextItems = List<VaultItem>.from(vault.data.items);
    if (existingIdx >= 0) {
      nextItems[existingIdx] = updatedItem;
    } else {
      nextItems.insert(0, updatedItem);
    }

    final nextVault = vault.copyWith(
      data: vault.data.copyWith(items: nextItems, updatedAt: now),
    );
    await _persistUnlockedVault(nextVault, upsertItems: [updatedItem]);
  }

  Future<int> saveItemsBatch(List<VaultItem> newItems) async {
    if (newItems.isEmpty) return 0;
    final grouped = <String, List<VaultItem>>{};
    for (final item in newItems) {
      grouped.putIfAbsent(item.vaultId, () => []).add(item);
    }

    var savedCount = 0;
    final now = DateTime.now().toUtc();
    for (final entry in grouped.entries) {
      final vault = state.unlockedVaults[entry.key];
      if (vault == null) continue;
      final stampedBatch = entry.value.reversed.map((i) {
        final stamped = i.copyWith(updatedAt: now);
        return HlcMergeEngine.stampItemChanges(
          next: stamped,
          hlc: _hlcClock.now(wallClock: now),
        );
      }).toList();
      final nextItems = [
        ...stampedBatch,
        ...vault.data.items,
      ];
      final nextVault = vault.copyWith(
        data: vault.data.copyWith(items: nextItems, updatedAt: now),
      );
      await _persistUnlockedVault(nextVault, upsertItems: stampedBatch);
      savedCount += entry.value.length;
    }
    return savedCount;
  }

  Future<void> toggleFavorite(VaultItem item) async {
    await saveItem(item.copyWith(isFavorite: !item.isFavorite));
  }

  Future<void> archiveItem(VaultItem item) async {
    await saveItem(item.copyWith(isArchived: true));
  }

  Future<void> unarchiveItem(VaultItem item) async {
    await saveItem(item.copyWith(isArchived: false));
  }

  Future<void> moveToTrash(VaultItem item) async {
    await saveItem(item.copyWith(deletedAt: DateTime.now().toUtc()));
  }

  Future<void> restoreFromTrash(VaultItem item) async {
    await saveItem(item.copyWith(clearDeletedAt: true));
  }

  Future<List<VaultAttachment>> _cloneAttachments(
    VaultItem source, {
    required String targetVaultId,
    required String targetItemId,
  }) async {
    if (source.attachments.isEmpty) return const [];
    final srcVault = state.unlockedVaults[source.vaultId];
    final dstVault = state.unlockedVaults[targetVaultId];
    if (srcVault == null || dstVault == null) return const [];
    final srcDek = Uint8List.fromList(srcVault.dek);
    final dstDek = Uint8List.fromList(dstVault.dek);

    final clonedAttachments = <VaultAttachment>[];
    try {
      for (final att in source.attachments) {
        final exists =
            await _repo.attachmentStore.hasAttachment(source.vaultId, att.id);
        if (!exists) continue;
        final reEncrypted = await _repo.attachmentStore.reEncryptAttachment(
          sourceVaultId: source.vaultId,
          sourceItemId: source.id,
          sourceAttachment: att,
          sourceDek: srcDek,
          targetVaultId: targetVaultId,
          targetItemId: targetItemId,
          targetDek: dstDek,
        );
        clonedAttachments.add(reEncrypted);
      }
      return clonedAttachments;
    } catch (_) {
      await _cleanupClonedAttachments(targetVaultId, clonedAttachments);
      rethrow;
    } finally {
      VaultCrypto.zeroize(srcDek);
      VaultCrypto.zeroize(dstDek);
    }
  }

  Future<void> _deleteAttachmentBestEffort(
    String vaultId,
    String attachmentId,
  ) async {
    try {
      await _repo.attachmentStore.deleteAttachment(vaultId, attachmentId);
    } on FileSystemException catch (e) {
      AppDiagnostics.record(
        'storage.attachment',
        'Failed to delete local attachment file',
        error: e,
      );
    }
  }

  Future<void> _cleanupClonedAttachments(
    String vaultId,
    List<VaultAttachment> attachments,
  ) async {
    for (final att in attachments) {
      await _deleteAttachmentBestEffort(vaultId, att.id);
    }
  }

  Future<VaultItem?> duplicateItem(VaultItem source) async {
    if (state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(source.vaultId)) {
      return null;
    }
    final newId = createNewItemId();
    final now = DateTime.now().toUtc();
    final clonedAttachments = await _cloneAttachments(
      source,
      targetVaultId: source.vaultId,
      targetItemId: newId,
    );
    if (state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(source.vaultId)) {
      await _cleanupClonedAttachments(source.vaultId, clonedAttachments);
      return null;
    }
    final cloned = VaultItem(
      id: newId,
      vaultId: source.vaultId,
      category: source.category,
      title: '${source.title} (副本)',
      subtitle: source.subtitle,
      fields: source.fields.map((f) => f.copyWith()).toList(),
      tags: List<String>.from(source.tags),
      isFavorite: false,
      isArchived: false,
      deletedAt: null,
      createdAt: now,
      updatedAt: now,
      passwordHistory: const [],
      attachments: clonedAttachments,
      itemHlc: '',
      fieldHlcs: const {},
      iconName: source.iconName,
    );
    try {
      await saveItem(cloned);
    } catch (_) {
      await _cleanupClonedAttachments(source.vaultId, clonedAttachments);
      rethrow;
    }
    if (state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(source.vaultId)) {
      return null;
    }
    selectItem(cloned.id);
    return cloned;
  }

  Future<VaultItem?> copyItemToVault(
    VaultItem source,
    String targetVaultId,
  ) async {
    if (targetVaultId == source.vaultId) return null;
    if (state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(source.vaultId) ||
        !state.unlockedVaults.containsKey(targetVaultId)) {
      return null;
    }
    final newId = createNewItemId();
    final now = DateTime.now().toUtc();
    final clonedAttachments = await _cloneAttachments(
      source,
      targetVaultId: targetVaultId,
      targetItemId: newId,
    );
    if (state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(targetVaultId)) {
      await _cleanupClonedAttachments(targetVaultId, clonedAttachments);
      return null;
    }
    final cloned = VaultItem(
      id: newId,
      vaultId: targetVaultId,
      category: source.category,
      title: source.title,
      subtitle: source.subtitle,
      fields: source.fields.map((f) => f.copyWith()).toList(),
      tags: List<String>.from(source.tags),
      isFavorite: source.isFavorite,
      isArchived: false,
      deletedAt: null,
      createdAt: now,
      updatedAt: now,
      passwordHistory: const [],
      attachments: clonedAttachments,
      itemHlc: '',
      fieldHlcs: const {},
      iconName: source.iconName,
    );
    try {
      await saveItem(cloned);
    } catch (_) {
      await _cleanupClonedAttachments(targetVaultId, clonedAttachments);
      rethrow;
    }
    return cloned;
  }

  Future<void> deletePermanently(VaultItem item) async {
    final vault = state.unlockedVaults[item.vaultId];
    if (vault == null) return;
    final nextItems =
        vault.data.items.where((i) => i.id != item.id).toList();
    final nextVault = vault.copyWith(
      data: vault.data.copyWith(
        items: nextItems,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    await _persistUnlockedVault(nextVault, deleteItemIds: [item.id]);
    for (final att in item.attachments) {
      await _deleteAttachmentBestEffort(item.vaultId, att.id);
    }
    if (state.selectedItemId == item.id) {
      state = state.copyWith(clearSelectedItemId: true);
    }
  }

  Future<void> emptyTrash() async {
    for (final entry in state.unlockedVaults.entries) {
      final trashedItems =
          entry.value.data.items.where((i) => i.isDeleted).toList();
      final deletedIds = trashedItems.map((i) => i.id).toList();
      final kept = entry.value.data.items.where((i) => !i.isDeleted).toList();
      if (deletedIds.isNotEmpty) {
        await _persistUnlockedVault(
          entry.value.copyWith(
            data: entry.value.data.copyWith(
              items: kept,
              updatedAt: DateTime.now().toUtc(),
            ),
          ),
          deleteItemIds: deletedIds,
        );
        for (final item in trashedItems) {
          for (final att in item.attachments) {
            await _deleteAttachmentBestEffort(item.vaultId, att.id);
          }
        }
      }
    }
  }

  Future<VaultAttachment> encryptAttachmentFile({
    required String vaultId,
    required String itemId,
    required File sourceFile,
    String? overrideFileName,
  }) async {
    final vault = state.unlockedVaults[vaultId];
    if (vault == null) {
      throw VaultDecryptionException('保险库已锁定，无法加密附件');
    }
    return _repo.attachmentStore.encryptFile(
      vaultId: vaultId,
      itemId: itemId,
      sourceFile: sourceFile,
      dek: vault.dek,
      overrideFileName: overrideFileName,
    );
  }

  Future<void> deleteLocalAttachment(String vaultId, String attachmentId) async {
    await _repo.attachmentStore.deleteAttachment(vaultId, attachmentId);
  }

  Future<VaultItem> addAttachmentToItem(
    VaultItem item,
    File sourceFile,
  ) async {
    final att = await encryptAttachmentFile(
      vaultId: item.vaultId,
      itemId: item.id,
      sourceFile: sourceFile,
    );
    final updatedItem = item.copyWith(
      attachments: [...item.attachments, att],
    );
    await saveItem(updatedItem);
    return updatedItem;
  }

  Future<VaultItem> removeAttachmentFromItem(
    VaultItem item,
    VaultAttachment attachment,
  ) async {
    final nextAttachments =
        item.attachments.where((a) => a.id != attachment.id).toList();
    final updatedItem = item.copyWith(attachments: nextAttachments);
    await saveItem(updatedItem);
    await _deleteAttachmentBestEffort(item.vaultId, attachment.id);
    return updatedItem;
  }

  Future<Uint8List> readAttachmentBytes(
    VaultItem item,
    VaultAttachment attachment,
  ) async {
    final vault = state.unlockedVaults[item.vaultId];
    if (vault == null) {
      throw VaultDecryptionException('保险库已锁定，无法读取附件');
    }
    recordUserActivity();
    return _repo.attachmentStore.decryptToBytes(
      vaultId: item.vaultId,
      itemId: item.id,
      attachment: attachment,
      dek: vault.dek,
    );
  }

  Future<void> exportAttachmentToFile(
    VaultItem item,
    VaultAttachment attachment,
    File destinationFile,
  ) async {
    final vault = state.unlockedVaults[item.vaultId];
    if (vault == null) {
      throw VaultDecryptionException('保险库已锁定，无法导出附件');
    }
    recordUserActivity();
    await _repo.attachmentStore.decryptToFile(
      vaultId: item.vaultId,
      itemId: item.id,
      attachment: attachment,
      dek: vault.dek,
      destinationFile: destinationFile,
    );
  }

  Future<void> _persistUnlockedVault(
    UnlockedVault nextVault, {
    List<VaultItem>? upsertItems,
    List<String>? deleteItemIds,
  }) async {
    // Pre-await lock check: avoid opening/writing SQLCipher using a DEK zeroized by auto-lock.
    if (state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(nextVault.summary.id)) {
      return;
    }
    if (upsertItems != null && upsertItems.isNotEmpty) {
      if (upsertItems.length == 1) {
        await _repo.saveItem(nextVault, upsertItems.first);
      } else {
        await _repo.saveItemsBatch(nextVault, upsertItems);
      }
    } else if (deleteItemIds != null && deleteItemIds.isNotEmpty) {
      if (deleteItemIds.length == 1) {
        await _repo.deleteItemPermanently(nextVault, deleteItemIds.first);
      } else {
        await _repo.deleteItemsPermanently(nextVault, deleteItemIds);
      }
    } else {
      await _repo.saveUnlockedVault(nextVault);
    }
    // Post-await lock check: auto-lock may have locked & cleared memory during the async write.
    if (state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(nextVault.summary.id)) {
      return;
    }
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[nextVault.summary.id] = nextVault;
    final ftsIds = _computeFtsMatchIds(state.searchQuery, nextMap.keys);
    state = state.copyWith(
      unlockedVaults: nextMap,
      ftsMatchedItemIds: ftsIds,
      clearFtsMatchedItemIds: ftsIds == null,
    );
    await _syncAutofillCache();
    recordUserActivity();
    if (nextVault.summary.webDavEnabled) {
      _scheduleAutoSync(nextVault.summary.id);
    }
  }

  void _scheduleAutoSync(String vaultId) {
    _autoSyncTimers[vaultId]?.cancel();
    _autoSyncTimers[vaultId] = Timer(const Duration(seconds: 5), () {
      _autoSyncTimers.remove(vaultId);
      unawaited(_runAutoSyncIfEligible(vaultId));
    });
  }

  Future<void> _runAutoSyncIfEligible(String vaultId) async {
    if (state.phase != VaultScreenPhase.unlocked) return;
    final vault = state.unlockedVaults[vaultId];
    if (vault == null || !vault.summary.webDavEnabled) return;
    if (_activeSyncFutures.containsKey(vaultId)) {
      _scheduleAutoSync(vaultId);
      return;
    }
    try {
      final config = await _repo.keyStore.readWebDavConfig(vaultId);
      if (config == null || !config.autoSyncOnChange) return;
      await syncVaultWithWebDav(vault);
    } catch (e) {
      AppDiagnostics.record(
        'webdav.auto_sync',
        'Auto sync failed',
        error: e,
      );
      if (state.phase == VaultScreenPhase.unlocked) {
        state = state.copyWith(
          lastSyncMessage:
              '自动同步暂缓: ${e.toString().replaceFirst('WebDavSyncException: ', '')}',
        );
      }
    }
  }

  Future<void> _syncAutofillCache() async {
    final allItems =
        state.unlockedVaults.values.expand((v) => v.data.items).toList();
    await PlatformBridge.updateAutofillSessionCache(allItems);
  }

  Future<void> copySensitive(String value) async {
    final seconds = ref.read(settingsProvider).clipboardClearSeconds;
    final nativeClearScheduled = await PlatformBridge.copySensitiveToClipboard(
      value,
      clearAfterSeconds: seconds,
    );
    _clipboardTimer?.cancel();
    if (seconds > 0) {
      _lastCopiedSensitiveValue = value;
      state = state.copyWith(clipboardCountdown: seconds);
      _clipboardTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        final next = state.clipboardCountdown - 1;
        if (next <= 0) {
          timer.cancel();
          _lastCopiedSensitiveValue = null;
          state = state.copyWith(clipboardCountdown: 0);
          if (!nativeClearScheduled) {
            unawaited(
              PlatformBridge.clearSensitiveClipboardIfMatches(value),
            );
          }
        } else {
          state = state.copyWith(clipboardCountdown: next);
        }
      });
    } else {
      _lastCopiedSensitiveValue = null;
    }
    recordUserActivity();
  }

  Future<String> getVaultBiometricBacking(String vaultId) =>
      _repo.getBiometricBackingMode(vaultId);

  Future<String?> toggleBiometric(UnlockedVault vault, bool enabled) async {
    if (enabled) {
      final available = await isBiometricAvailable();
      if (!available) {
        return '当前设备不支持生物识别解锁';
      }
      final HardwareKeyCapability cap;
      try {
        cap = await PlatformBridge.getHardwareKeyCapability();
      } on HardwareKeyException catch (e) {
        return e.message;
      }
      if (PlatformBridge.isAndroid && cap.supported) {
        try {
          final sealed = await PlatformBridge.sealDekHardware(
            vaultId: vault.summary.id,
            dek: vault.dek,
            reason: '验证指纹或面容以绑定硬件密钥',
          );
          if (sealed == null) {
            return '硬件密钥绑定不可用';
          }
          await _repo.saveHardwareBiometricDek(
            vault.summary,
            HardwareKeyEnvelope(
              platform: 'android',
              backing: sealed.backing,
              wrappedBase64: sealed.wrappedBase64,
              ivBase64: sealed.ivBase64,
            ),
          );
        } on HardwareKeyException catch (e) {
          if (e.code == 'AUTH_CANCELLED') {
            return '生物识别验证未通过';
          }
          return e.message;
        }
      } else {
        try {
          final authenticated = await _localAuth.authenticate(
            localizedReason: '验证身份以开启快捷解锁',
            options: AuthenticationOptions(
              biometricOnly: PlatformBridge.isAndroid,
              stickyAuth: true,
            ),
          );
          if (!authenticated) {
            return '生物识别验证未通过';
          }
        } catch (e) {
          return '生物识别验证失败: $e';
        }

        if (cap.supported) {
          try {
            final sealed = await PlatformBridge.sealDekHardware(
              vaultId: vault.summary.id,
              dek: vault.dek,
              reason: '绑定硬件密钥',
            );
            if (sealed == null) {
              return '硬件密钥绑定不可用';
            }
            await _repo.saveHardwareBiometricDek(
              vault.summary,
              HardwareKeyEnvelope(
                platform: PlatformBridge.isWindows ? 'windows' : 'android',
                backing: sealed.backing,
                wrappedBase64: sealed.wrappedBase64,
                ivBase64: sealed.ivBase64,
              ),
            );
          } on HardwareKeyException catch (e) {
            return e.message;
          }
        } else {
          await _repo.setBiometricEnabled(vault, true);
        }
      }
    } else {
      await _repo.setBiometricEnabled(vault, false);
    }

    final vaults = await _repo.listVaults();
    final updatedSummary = vault.summary.copyWith(biometricEnabled: enabled);
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[vault.summary.id] = vault.copyWith(summary: updatedSummary);
    state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
    return null;
  }

  Future<String?> enableQuickPin(UnlockedVault vault, String pin) async {
    try {
      await _repo.setQuickPin(vault, pin);
      final vaults = await _repo.listVaults();
      final updatedSummary = vault.summary.copyWith(pinEnabled: true);
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vault.summary.id] = vault.copyWith(summary: updatedSummary);
      state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
      recordUserActivity();
      return null;
    } catch (e) {
      return e.toString().replaceFirst('VaultDecryptionException: ', '');
    }
  }

  Future<void> disableQuickPin(UnlockedVault vault) async {
    await _repo.disableQuickPin(vault.summary);
    final vaults = await _repo.listVaults();
    final updatedSummary = vault.summary.copyWith(pinEnabled: false);
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[vault.summary.id] = vault.copyWith(summary: updatedSummary);
    state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
    recordUserActivity();
  }

  Future<bool> verifyMasterPassword(
    UnlockedVault vault,
    String masterPassword,
  ) async {
    final ok = await _repo.verifyMasterPassword(vault, masterPassword);
    recordUserActivity();
    return ok;
  }

  Future<String?> changeMasterPassword({
    required UnlockedVault vault,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final updated = await _repo.changeMasterPassword(
        vault: vault,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vault.summary.id] = updated;
      state = state.copyWith(unlockedVaults: nextMap);
      return null;
    } catch (e) {
      return e.toString().replaceFirst('VaultDecryptionException: ', '');
    }
  }

  Future<WebDavConfig?> getWebDavConfig(String vaultId) =>
      _repo.keyStore.readWebDavConfig(vaultId);

  Future<void> testWebDav(WebDavConfig config) => _webDav.testConnection(config);

  Future<void> saveWebDavConfig(String vaultId, WebDavConfig config) async {
    await _repo.keyStore.saveWebDavConfig(vaultId, config);
    final target = state.vaults.where((v) => v.id == vaultId).firstOrNull;
    if (target != null) {
      final updatedSummary = target.copyWith(webDavEnabled: true);
      await _repo.updateSummary(updatedSummary);
      final vaults = await _repo.listVaults();
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults);
      if (nextMap.containsKey(vaultId)) {
        nextMap[vaultId] = nextMap[vaultId]!.copyWith(summary: updatedSummary);
      }
      state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
    }
  }

  Future<List<RemoteVaultFile>> discoverWebDavVaults(WebDavConfig config) =>
      _webDav.listRemoteVaults(config);

  Future<({UnlockedVault vault, bool preservedId})> restoreVaultFromWebDav({
    required WebDavConfig config,
    required String vaultId,
    required String masterPassword,
    String? overrideName,
  }) async {
    final restored = await _webDav.downloadRemoteVaultBundle(
      config: config,
      vaultId: vaultId,
      masterPassword: masterPassword,
    );
    final existingIds = state.vaults.map((v) => v.id).toSet();
    final imported = await _repo.importRestoredRemoteVault(
      restored: restored,
      masterPassword: masterPassword,
      overrideName: overrideName,
      preserveVaultId: true,
    );
    _advanceHlcClockFromItems(imported.data.items);
    final cleanTargetId = vaultId
        .trim()
        .replaceFirst(RegExp(r'\.vpx$', caseSensitive: false), '')
        .replaceFirst(RegExp(r'_v2$', caseSensitive: false), '');
    final preservedId =
        !existingIds.contains(imported.summary.id) &&
        imported.summary.id == cleanTargetId;
    await _bootSession.markMasterPasswordUnlocked(imported.summary.id);
    await _repo.keyStore.saveWebDavConfig(imported.summary.id, config);
    final updatedSummary = imported.summary.copyWith(
      webDavEnabled: true,
      lastSyncedAt: DateTime.now().toUtc(),
    );
    await _repo.updateSummary(updatedSummary);
    final finalVault = imported.copyWith(summary: updatedSummary);
    final vaults = await _repo.listVaults();
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[finalVault.summary.id] = finalVault;
    state = state.copyWith(
      phase: VaultScreenPhase.unlocked,
      vaults: vaults,
      unlockedVaults: nextMap,
      selectedVaultId: finalVault.summary.id,
      masterUnlockedVaultIdsThisAppRun: {
        ...state.masterUnlockedVaultIdsThisAppRun,
        finalVault.summary.id,
      },
      masterUnlockedVaultIdsThisOsBoot: {
        ...state.masterUnlockedVaultIdsThisOsBoot,
        finalVault.summary.id,
      },
      clearError: true,
    );
    await _syncAutofillCache();
    if (preservedId &&
        config.autoSyncOnChange &&
        (restored.repairedVaultName ||
            (overrideName != null && overrideName.trim().isNotEmpty))) {
      _scheduleAutoSync(finalVault.summary.id);
    }
    recordUserActivity();
    return (vault: finalVault, preservedId: preservedId);
  }

  Future<WebDavSyncResult> syncVaultWithWebDav(UnlockedVault vault) {
    final vaultId = vault.summary.id;
    final inFlight = _activeSyncFutures[vaultId];
    if (inFlight != null) {
      return inFlight;
    }
    _autoSyncTimers[vaultId]?.cancel();
    _autoSyncTimers.remove(vaultId);

    final future = _runTrackedSync(vaultId);
    _activeSyncFutures[vaultId] = future;
    return future;
  }

  Future<WebDavSyncResult> _runTrackedSync(String vaultId) async {
    try {
      return await _executeSyncVaultWithWebDav(vaultId);
    } finally {
      _activeSyncFutures.remove(vaultId);
    }
  }

  Future<WebDavSyncResult> _executeSyncVaultWithWebDav(String vaultId) async {
    final vault = state.unlockedVaults[vaultId];
    if (vault == null) {
      throw WebDavSyncException('保险库已锁定，无法同步');
    }
    final config = await _repo.keyStore.readWebDavConfig(vaultId);
    if (config == null) {
      throw WebDavSyncException('尚未配置 WebDAV 服务器');
    }
    final dekCopy = Uint8List.fromList(vault.dek);
    try {
      final result = await _webDav.syncVaultIncremental(
        localData: vault.data,
        header: vault.header,
        dek: dekCopy,
        config: config,
        attachmentStore: _repo.attachmentStore,
      );
      if (state.phase != VaultScreenPhase.unlocked ||
          !state.unlockedVaults.containsKey(vaultId)) {
        throw WebDavSyncException('同步期间保险库已锁定，已取消写入本地');
      }
      _advanceHlcClockFromItems(result.mergedData.items);
      final latestVault = state.unlockedVaults[vaultId] ?? vault;
      final finalData = latestVault.data.updatedAt != vault.data.updatedAt
          ? WebDavSyncService.mergeVaultData(
              localData: latestVault.data,
              remoteData: result.mergedData,
            ).merged
          : result.mergedData;
      final updatedSummary =
          latestVault.summary.copyWith(lastSyncedAt: result.syncedAt);
      await _repo.updateSummary(updatedSummary);

      final updatedVault = latestVault.copyWith(
        summary: updatedSummary,
        data: finalData,
        dek: dekCopy,
      );
      await _repo.saveUnlockedVault(updatedVault);
      if (state.phase != VaultScreenPhase.unlocked ||
          !state.unlockedVaults.containsKey(vaultId)) {
        throw WebDavSyncException('同步期间保险库已锁定');
      }
      final vaults = await _repo.listVaults();
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vaultId] = latestVault.copyWith(
          summary: updatedSummary,
          data: finalData,
        );
      final attSuffix =
          (result.downloadedAttachments > 0 || result.uploadedAttachments > 0)
              ? '，附件 ↓${result.downloadedAttachments}/↑${result.uploadedAttachments}'
              : '';
      state = state.copyWith(
        vaults: vaults,
        unlockedVaults: nextMap,
        lastSyncMessage:
            '${result.incrementalUsed ? '增量同步成功' : '同步成功'}：下载 ${result.downloadedItems} 项，上传 ${result.uploadedItems} 项$attSuffix',
      );
      await _syncAutofillCache();
      return result;
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
  }

  void _advanceHlcClockFromItems(List<VaultItem> items) {
    for (final item in items) {
      final h = HlcTimestamp.tryParse(item.itemHlc);
      if (h != null) {
        try {
          _hlcClock.receive(h);
        } on HlcClockDriftException catch (e) {
          AppDiagnostics.record(
            'sync.hlc',
            'Ignored drifted local itemHlc for item ${item.id}',
            error: e,
          );
        }
      }
      for (final raw in item.fieldHlcs.values) {
        final fh = HlcTimestamp.tryParse(raw);
        if (fh != null) {
          try {
            _hlcClock.receive(fh);
          } on HlcClockDriftException catch (e) {
            AppDiagnostics.record(
              'sync.hlc',
              'Ignored drifted local fieldHlc for item ${item.id}',
              error: e,
            );
          }
        }
      }
    }
  }

  Future<Map<String, Uint8List>> collectEncryptedAttachmentsForBackup(
    UnlockedVault vault,
  ) async {
    final result = <String, Uint8List>{};
    for (final item in vault.data.items) {
      for (final att in item.attachments) {
        if (result.containsKey(att.id)) continue;
        final file = await _repo.attachmentStore.attachmentFile(
          vault.summary.id,
          att.id,
        );
        if (await file.exists()) {
          result[att.id] = await file.readAsBytes();
        }
      }
    }
    return result;
  }

  Future<void> importEncryptedVaultFile(
    String filePath,
    String password,
  ) async {
    final content = await File(filePath).readAsString();
    final imported = await _repo.importEncryptedBackup(
      envelopeJson: content,
      masterPassword: password,
    );
    await _bootSession.markMasterPasswordUnlocked(imported.summary.id);
    final vaults = await _repo.listVaults();
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[imported.summary.id] = imported;
    state = state.copyWith(
      phase: VaultScreenPhase.unlocked,
      vaults: vaults,
      unlockedVaults: nextMap,
      selectedVaultId: imported.summary.id,
      masterUnlockedVaultIdsThisAppRun: {
        ...state.masterUnlockedVaultIdsThisAppRun,
        imported.summary.id,
      },
      masterUnlockedVaultIdsThisOsBoot: {
        ...state.masterUnlockedVaultIdsThisOsBoot,
        imported.summary.id,
      },
    );
    await _syncAutofillCache();
  }

  Future<VaultImportResult> importContentIntoActiveVault(
    String content, {
    String? fileExtension,
  }) async {
    final vault = state.activeUnlockedVault;
    if (vault == null) {
      return const VaultImportResult(
        items: [],
        detectedFormat: '未解锁',
      );
    }
    final result = VaultImportExportService.importAuto(
      content,
      vaultId: vault.summary.id,
      fileExtension: fileExtension,
    );
    if (result.items.isEmpty) return result;

    final now = DateTime.now().toUtc();
    final stampedItems = result.items
        .map(
          (i) => HlcMergeEngine.stampItemChanges(
            next: i.copyWith(updatedAt: now),
            hlc: _hlcClock.now(wallClock: now),
          ),
        )
        .toList();

    final nextVault = vault.copyWith(
      data: vault.data.copyWith(
        items: [...stampedItems, ...vault.data.items],
        updatedAt: now,
      ),
    );
    await _persistUnlockedVault(nextVault, upsertItems: stampedItems);
    return result;
  }

  Future<int> importCsvIntoActiveVault(String csvContent) async {
    final result = await importContentIntoActiveVault(
      csvContent,
      fileExtension: 'csv',
    );
    return result.items.length;
  }

  String createNewItemId() => _uuid.v4();

  Future<void> dismissPendingAutofillSave() async {
    await PlatformBridge.clearPendingAutofillSave();
    state = state.copyWith(clearPendingAutofillSave: true);
  }

  Future<void> fulfillAutofill(VaultItem item) async {
    final username = item.preferredAutofillAccount ?? '';
    final password = item.primaryPassword ?? '';
    final rawTotp = item.primaryTotp;
    if (PlatformBridge.isAndroid &&
        rawTotp != null &&
        rawTotp.trim().isNotEmpty) {
      final cfg = TotpConfig.parse(rawTotp);
      if (cfg != null) {
        final code = await TotpService.generateCode(cfg);
        await PlatformBridge.copySensitiveToClipboard(
          code,
          clearAfterSeconds: 30,
        );
      }
    }
    await PlatformBridge.completeAutofillSelection(
      username: username,
      password: password,
    );
    state = state.copyWith(clearPendingAutofill: true);
  }
}

class AppWindowVisibilityNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void setVisible(bool visible) {
    if (state == visible) return;
    state = visible;
    if (!visible) {
      try {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      } on StateError catch (e) {
        AppDiagnostics.record(
          'ui.visibility',
          'Image cache clear skipped (binding unavailable)',
          error: e,
          level: AppDiagnosticLevel.info,
        );
      }
    }
  }
}

final appWindowVisibleProvider =
    NotifierProvider<AppWindowVisibilityNotifier, bool>(
  AppWindowVisibilityNotifier.new,
);

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettingsState>(SettingsNotifier.new);

final vaultSessionProvider =
    NotifierProvider<VaultSessionNotifier, VaultSessionState>(
  VaultSessionNotifier.new,
);
