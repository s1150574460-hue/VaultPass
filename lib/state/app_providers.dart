import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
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
import '../core/update/update_check_service.dart';
import '../core/utils/chinese_sort.dart';
import '../l10n/app_language.dart';
import '../ui/theme/vault_theme_tokens.dart';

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
    this.accentPreset = VaultAccentPreset.vaultBlue,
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
  final VaultAccentPreset accentPreset;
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
    VaultAccentPreset? accentPreset,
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
      accentPreset: accentPreset ?? this.accentPreset,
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
  static const _kAccentPreset = 'settings_accent_preset';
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
  final Set<String> _dirtyKeys = {};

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
      final accentPreset =
          VaultAccentPreset.fromStorageKey(prefs.getString(_kAccentPreset));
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
        if (osStartup != null && !_dirtyKeys.contains(_kLaunchAtStartup)) {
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
      final cur = state;
      final effectiveTheme = _dirtyKeys.contains(_kTheme)
          ? cur.themeMode
          : ThemeMode.values[themeIdx.clamp(0, ThemeMode.values.length - 1)];
      final effectiveAccent = _dirtyKeys.contains(_kAccentPreset)
          ? cur.accentPreset
          : accentPreset;
      final effectiveLang =
          _dirtyKeys.contains(_kLanguage) ? cur.language : language;
      final effectiveAutoLock =
          _dirtyKeys.contains(_kAutoLock) ? cur.autoLockMinutes : autoLock;
      final effectiveClipClear =
          _dirtyKeys.contains(_kClipClear) ? cur.clipboardClearSeconds : clipClear;
      final effectiveFlagSecure =
          _dirtyKeys.contains(_kFlagSecure) ? cur.flagSecure : flagSecure;
      final effectiveLockOnSystem = _dirtyKeys.contains(_kLockOnSystemLock)
          ? cur.lockOnSystemLock
          : lockOnSystemLock;
      final effectiveMinimize = _dirtyKeys.contains(_kMinimizeToTray)
          ? cur.minimizeToTrayOnClose
          : minimizeToTray;
      final effectiveHotkey = _dirtyKeys.contains(_kAssistantHotkey)
          ? cur.enableGlobalAssistantHotkey
          : assistantHotkey;
      final effectiveStartup = _dirtyKeys.contains(_kLaunchAtStartup)
          ? cur.launchAtStartup
          : launchAtStartup;
      final effectiveRequireMaster = _dirtyKeys.contains(_kRequireMasterOnStart)
          ? cur.requireMasterPasswordOnAppStart
          : requireMasterOnStart;
      final effectiveShowItemCount = _dirtyKeys.contains(_kViewShowItemCount)
          ? cur.showItemCount
          : showItemCount;
      final effectiveHideSensitive = _dirtyKeys.contains(_kViewHideSensitive)
          ? cur.hideSensitive
          : hideSensitive;
      final effectiveShowCat = _dirtyKeys.contains(_kViewSidebarCategories)
          ? cur.showSidebarCategories
          : showSidebarCategories;
      final effectiveShowTags = _dirtyKeys.contains(_kViewSidebarTags)
          ? cur.showSidebarTags
          : showSidebarTags;
      final effectiveShowAudit = _dirtyKeys.contains(_kViewSidebarAudit)
          ? cur.showSidebarAudit
          : showSidebarAudit;
      final effectiveShowOld = _dirtyKeys.contains(_kViewShowOldPasswords)
          ? cur.showOldPasswords
          : showOldPasswords;
      final effectiveShowOthers = _dirtyKeys.contains(_kViewSidebarOthers)
          ? cur.showSidebarOthers
          : showSidebarOthers;
      final effectiveDiag = _dirtyKeys.contains(_kDiagnosticLogging)
          ? cur.diagnosticLoggingEnabled
          : diagnosticLoggingEnabled;

      state = AppSettingsState(
        themeMode: effectiveTheme,
        accentPreset: effectiveAccent,
        language: effectiveLang,
        autoLockMinutes: effectiveAutoLock,
        clipboardClearSeconds: effectiveClipClear,
        flagSecure: effectiveFlagSecure,
        lockOnSystemLock: effectiveLockOnSystem,
        minimizeToTrayOnClose: effectiveMinimize,
        enableGlobalAssistantHotkey: effectiveHotkey,
        launchAtStartup: effectiveStartup,
        requireMasterPasswordOnAppStart: effectiveRequireMaster,
        showItemCount: effectiveShowItemCount,
        hideSensitive: effectiveHideSensitive,
        showSidebarCategories: effectiveShowCat,
        showSidebarTags: effectiveShowTags,
        showSidebarAudit: effectiveShowAudit,
        showOldPasswords: effectiveShowOld,
        showSidebarOthers: effectiveShowOthers,
        diagnosticLoggingEnabled: effectiveDiag,
        loaded: true,
      );
      await DiagnosticLogService.instance.setEnabled(effectiveDiag);
      await PlatformBridge.setFlagSecure(effectiveFlagSecure);
      if (PlatformBridge.isWindows) {
        await PlatformBridge.setWindowsTrayBehavior(effectiveMinimize);
        await PlatformBridge.setWindowsAssistantHotkey(effectiveHotkey);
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
    _dirtyKeys.add(_kTheme);
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kTheme, mode.index);
  }

  Future<void> setAccentPreset(VaultAccentPreset preset) async {
    _dirtyKeys.add(_kAccentPreset);
    state = state.copyWith(accentPreset: preset);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccentPreset, preset.storageKey);
  }

  Future<void> setLanguage(AppLanguage language) async {
    _dirtyKeys.add(_kLanguage);
    state = state.copyWith(language: language);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLanguage, language.storageKey);
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    _dirtyKeys.add(_kAutoLock);
    state = state.copyWith(autoLockMinutes: minutes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kAutoLock, minutes);
  }

  Future<void> setClipboardClearSeconds(int seconds) async {
    _dirtyKeys.add(_kClipClear);
    state = state.copyWith(clipboardClearSeconds: seconds);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kClipClear, seconds);
  }

  Future<void> setFlagSecure(bool enabled) async {
    _dirtyKeys.add(_kFlagSecure);
    state = state.copyWith(flagSecure: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFlagSecure, enabled);
    await PlatformBridge.setFlagSecure(enabled);
  }

  Future<void> setLockOnSystemLock(bool enabled) async {
    _dirtyKeys.add(_kLockOnSystemLock);
    state = state.copyWith(lockOnSystemLock: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLockOnSystemLock, enabled);
  }

  Future<void> setMinimizeToTrayOnClose(bool enabled) async {
    _dirtyKeys.add(_kMinimizeToTray);
    state = state.copyWith(minimizeToTrayOnClose: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kMinimizeToTray, enabled);
    await PlatformBridge.setWindowsTrayBehavior(enabled);
  }

  Future<bool> setEnableGlobalAssistantHotkey(bool enabled) async {
    final ok = await PlatformBridge.setWindowsAssistantHotkey(enabled);
    if (_disposed) return ok;
    if (!ok) return false;
    _dirtyKeys.add(_kAssistantHotkey);
    state = state.copyWith(enableGlobalAssistantHotkey: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAssistantHotkey, enabled);
    return true;
  }

  Future<bool> setLaunchAtStartup(bool enabled) async {
    if (!PlatformBridge.isLaunchAtStartupSupported) return false;
    final ok = await PlatformBridge.setWindowsLaunchAtStartup(enabled);
    if (_disposed || !ok) return ok;
    _dirtyKeys.add(_kLaunchAtStartup);
    state = state.copyWith(launchAtStartup: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLaunchAtStartup, enabled);
    return true;
  }

  Future<void> setRequireMasterPasswordOnAppStart(bool enabled) async {
    _dirtyKeys.add(_kRequireMasterOnStart);
    state = state.copyWith(requireMasterPasswordOnAppStart: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kRequireMasterOnStart, enabled);
  }

  Future<void> setShowItemCount(bool enabled) async {
    _dirtyKeys.add(_kViewShowItemCount);
    state = state.copyWith(showItemCount: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewShowItemCount, enabled);
  }

  Future<void> setHideSensitive(bool enabled) async {
    _dirtyKeys.add(_kViewHideSensitive);
    state = state.copyWith(hideSensitive: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewHideSensitive, enabled);
  }

  Future<void> setShowSidebarCategories(bool enabled) async {
    _dirtyKeys.add(_kViewSidebarCategories);
    state = state.copyWith(showSidebarCategories: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarCategories, enabled);
  }

  Future<void> setShowSidebarTags(bool enabled) async {
    _dirtyKeys.add(_kViewSidebarTags);
    state = state.copyWith(showSidebarTags: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarTags, enabled);
  }

  Future<void> setShowSidebarAudit(bool enabled) async {
    _dirtyKeys.add(_kViewSidebarAudit);
    state = state.copyWith(showSidebarAudit: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarAudit, enabled);
  }

  Future<void> setShowOldPasswords(bool enabled) async {
    _dirtyKeys.add(_kViewShowOldPasswords);
    state = state.copyWith(showOldPasswords: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewShowOldPasswords, enabled);
  }

  Future<void> setShowSidebarOthers(bool enabled) async {
    _dirtyKeys.add(_kViewSidebarOthers);
    state = state.copyWith(showSidebarOthers: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kViewSidebarOthers, enabled);
  }

  Future<void> setDiagnosticLoggingEnabled(bool enabled) async {
    _dirtyKeys.add(_kDiagnosticLogging);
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
    this.allActiveItems,
    this.sidebarStats,
    this.allTags,
    this.auditReport,
    this.sortedUnlockedItems,
    this.sortedOrder,
    this.filteredItems,
  });

  List<VaultItem>? allUnlockedItems;
  Map<String, VaultItem>? itemsById;
  List<VaultItem>? activeItems;
  List<VaultItem>? allActiveItems;
  _SidebarStats? sidebarStats;
  List<String>? allTags;
  PasswordAuditReport? auditReport;
  List<VaultItem>? sortedUnlockedItems;
  ItemSortOrder? sortedOrder;
  List<VaultItem>? filteredItems;
}

class VaultSessionState {
  static final RegExp _searchWhitespaceRegex = RegExp(r'\s+');
  static final Expando<ChineseSortKey> _chineseSortKeyCache =
      Expando<ChineseSortKey>('chineseSortKey');
  static final Expando<String> _searchHaystackCache =
      Expando<String>('searchHaystack');
  static final Expando<({String raw, TotpConfig? config})> _totpParseCache =
      Expando<({String raw, TotpConfig? config})>('totpParse');

  static ChineseSortKey _chineseKeyFor(VaultItem item) {
    return _chineseSortKeyCache[item] ??=
        ChineseSort.keyFor(item.title, item.derivedSubtitle);
  }

  static String _searchHaystackFor(VaultItem item) {
    final cached = _searchHaystackCache[item];
    if (cached != null) return cached;
    final sb = StringBuffer()
      ..write(item.title.toLowerCase())
      ..write('\n')
      ..write(item.subtitle.toLowerCase());
    for (final t in item.tags) {
      sb
        ..write('\n')
        ..write(t.toLowerCase());
    }
    for (final f in item.fields) {
      if (f.isSensitive || f.value.isEmpty) continue;
      sb
        ..write('\n')
        ..write(f.value.toLowerCase());
    }
    final built = sb.toString();
    _searchHaystackCache[item] = built;
    return built;
  }

  static TotpConfig? _parsedTotpFor(VaultItem item) {
    final raw = item.primaryTotp;
    if (raw == null || raw.trim().isEmpty) return null;
    final cached = _totpParseCache[item];
    if (cached != null && cached.raw == raw) {
      return cached.config;
    }
    final parsed = TotpConfig.parse(raw);
    _totpParseCache[item] = (raw: raw, config: parsed);
    return parsed;
  }

  static bool _sameVaultItems(
    Map<String, UnlockedVault> a,
    Map<String, UnlockedVault> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null || !identical(entry.value.data.items, other.data.items)) {
        return false;
      }
    }
    return true;
  }

  static bool _sameAuditInputs(
    Map<String, UnlockedVault> a,
    Map<String, UnlockedVault> b,
    String? selectedVaultId,
  ) {
    if (selectedVaultId != null) {
      final listA = a[selectedVaultId]?.data.items ?? const <VaultItem>[];
      final listB = b[selectedVaultId]?.data.items ?? const <VaultItem>[];
      return _sameItemListAuditInputs(listA, listB);
    }
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null) return false;
      if (!_sameItemListAuditInputs(entry.value.data.items, other.data.items)) {
        return false;
      }
    }
    return true;
  }

  static bool _sameItemListAuditInputs(
    List<VaultItem> a,
    List<VaultItem> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!PasswordAuditService.itemAuditInputsEqual(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }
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

  List<VaultItem> get allActiveItemsAcrossVaults {
    if (selectedVaultId == null) return activeItems;
    final cache = _derived;
    final cached = cache.allActiveItems;
    if (cached != null) return cached;
    final list = List<VaultItem>.unmodifiable(
      unlockedVaults.values
          .expand((v) => v.data.items)
          .where((i) => !i.isDeleted && !i.isArchived),
    );
    cache.allActiveItems = list;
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
      if (_parsedTotpFor(item) != null) {
        totps.add(item);
      }
    }

    final stats = _SidebarStats(
      categoryCounts: Map<ItemCategory, int>.unmodifiable(categoryCounts),
      favoritesCount: favorites,
      trashCount: trash,
      passkeyItems: List<VaultItem>.unmodifiable(passkeys),
      totpItems: List<VaultItem>.unmodifiable(totps),
      totpItemIds: Set<String>.unmodifiable(totps.map((e) => e.id)),
      attachmentItems: List<VaultItem>.unmodifiable(attachments),
      archivedItems: List<VaultItem>.unmodifiable(archived),
      breachedItems: List<VaultItem>.unmodifiable(breached),
    );
    cache.sidebarStats = stats;
    return stats;
  }

  List<VaultItem> get breachedItems => _sidebarStats.breachedItems;

  List<VaultItem> get totpItems => _sidebarStats.totpItems;

  Set<String> get totpItemIds => _sidebarStats.totpItemIds;

  List<VaultItem> get passkeyItems => _sidebarStats.passkeyItems;

  List<VaultItem> get attachmentItems => _sidebarStats.attachmentItems;

  List<VaultItem> get archivedItems => _sidebarStats.archivedItems;

  int get archivedCount => _sidebarStats.archivedItems.length;

  int countForCategory(ItemCategory category) =>
      _sidebarStats.categoryCounts[category] ?? 0;

  int get favoritesCount => _sidebarStats.favoritesCount;

  int get trashCount => _sidebarStats.trashCount;

  List<VaultItem> get _sortedUnlockedItems {
    final cache = _derived;
    final cached = cache.sortedUnlockedItems;
    if (cached != null && cache.sortedOrder == sortOrder) {
      return cached;
    }
    final items = List<VaultItem>.from(allUnlockedItems);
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
                key: _chineseKeyFor(item),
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
    cache.sortedUnlockedItems = frozen;
    cache.sortedOrder = sortOrder;
    return frozen;
  }

  List<VaultItem> get filteredItems {
    final cache = _derived;
    final cached = cache.filteredItems;
    if (cached != null) return cached;
    final query = searchQuery.trim().toLowerCase();
    final tokens = query.isEmpty
        ? const <String>[]
        : query.split(_searchWhitespaceRegex);
    final ftsIds = ftsMatchedItemIds;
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
      auditIds = totpItemIds;
    }

    final sortedBase = _sortedUnlockedItems;
    final items = <VaultItem>[];
    for (final item in sortedBase) {
      if (filter.kind == BrowseFilterKind.trash) {
        if (!item.isDeleted) continue;
      } else if (filter.kind == BrowseFilterKind.archived) {
        if (item.isDeleted || !item.isArchived) continue;
      } else {
        if (item.isDeleted || item.isArchived) continue;
        switch (filter.kind) {
          case BrowseFilterKind.all:
            break;
          case BrowseFilterKind.favorites:
            if (!item.isFavorite) continue;
          case BrowseFilterKind.category:
            if (item.category != filter.category) continue;
          case BrowseFilterKind.tag:
            if (!item.tags.contains(filter.tag)) continue;
          case BrowseFilterKind.audit:
          case BrowseFilterKind.totp:
            if (auditIds == null || !auditIds.contains(item.id)) continue;
          case BrowseFilterKind.passkey:
            if (!item.hasPasskey) continue;
          case BrowseFilterKind.attachments:
            if (!item.hasAttachments) continue;
          case BrowseFilterKind.archived:
          case BrowseFilterKind.trash:
            break;
        }
      }

      if (tokens.isNotEmpty) {
        if (ftsIds != null) {
          if (!ftsIds.contains(item.id)) continue;
        } else {
          final haystack = _searchHaystackFor(item);
          var allMatched = true;
          for (final tok in tokens) {
            if (!haystack.contains(tok)) {
              allMatched = false;
              break;
            }
          }
          if (!allMatched) continue;
        }
      }
      items.add(item);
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
        nextSelectedVaultId == this.selectedVaultId &&
            _sameVaultItems(nextUnlockedVaults, this.unlockedVaults);
    final sameBreach =
        identical(nextBreachCounts, this.breachCountsByItemId);
    final sameSort = nextSortOrder == this.sortOrder;
    final sameFilterDeps = sameVaultScope &&
        sameBreach &&
        nextSearchQuery == this.searchQuery &&
        identical(nextFtsIds, this.ftsMatchedItemIds) &&
        nextFilter == this.filter &&
        sameSort;

    final _VaultSessionDerivedCache? nextCache;
    if (sameFilterDeps) {
      nextCache = _derived;
    } else if (sameVaultScope && sameBreach) {
      final src = _derived;
      nextCache = _VaultSessionDerivedCache(
        allUnlockedItems: src.allUnlockedItems,
        itemsById: src.itemsById,
        activeItems: src.activeItems,
        allActiveItems: src.allActiveItems,
        sidebarStats: src.sidebarStats,
        allTags: src.allTags,
        auditReport: src.auditReport,
        sortedUnlockedItems: sameSort ? src.sortedUnlockedItems : null,
        sortedOrder: sameSort ? src.sortedOrder : null,
      );
    } else if (sameVaultScope) {
      final src = _derived;
      final canReuseFiltered =
          nextSearchQuery == this.searchQuery &&
              identical(nextFtsIds, this.ftsMatchedItemIds) &&
              nextFilter == this.filter &&
              sameSort &&
              nextFilter.kind != BrowseFilterKind.audit;
      final updatedAudit = src.auditReport != null
          ? PasswordAuditService.withBreachedItemIds(
              src.auditReport!,
              src.allUnlockedItems ?? allUnlockedItems,
              nextBreachCounts.keys.toSet(),
            )
          : null;
      nextCache = _VaultSessionDerivedCache(
        allUnlockedItems: src.allUnlockedItems,
        itemsById: src.itemsById,
        activeItems: src.activeItems,
        allActiveItems: src.allActiveItems,
        allTags: src.allTags,
        auditReport: updatedAudit,
        sortedUnlockedItems: sameSort ? src.sortedUnlockedItems : null,
        sortedOrder: sameSort ? src.sortedOrder : null,
        filteredItems: canReuseFiltered ? src.filteredItems : null,
      );
    } else if (nextSelectedVaultId == this.selectedVaultId &&
        _derived.auditReport != null &&
        _sameAuditInputs(
          nextUnlockedVaults,
          this.unlockedVaults,
          nextSelectedVaultId,
        )) {
      final nextItemsList = nextSelectedVaultId != null
          ? (nextUnlockedVaults[nextSelectedVaultId]?.data.items ??
              const <VaultItem>[])
          : nextUnlockedVaults.values
              .expand((v) => v.data.items)
              .toList(growable: false);
      final nextById = <String, VaultItem>{
        for (final item in nextItemsList) item.id: item,
      };
      final remapped =
          PasswordAuditService.remapItems(_derived.auditReport!, nextById);
      final reusedAudit = sameBreach
          ? remapped
          : PasswordAuditService.withBreachedItemIds(
              remapped,
              nextItemsList,
              nextBreachCounts.keys.toSet(),
            );
      nextCache = _VaultSessionDerivedCache(auditReport: reusedAudit);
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
    required this.totpItemIds,
    required this.attachmentItems,
    required this.archivedItems,
    required this.breachedItems,
  });

  final Map<ItemCategory, int> categoryCounts;
  final int favoritesCount;
  final int trashCount;
  final List<VaultItem> passkeyItems;
  final List<VaultItem> totpItems;
  final Set<String> totpItemIds;
  final List<VaultItem> attachmentItems;
  final List<VaultItem> archivedItems;
  final List<VaultItem> breachedItems;
}

class VaultSessionNotifier extends Notifier<VaultSessionState> {
  VaultSessionNotifier({
    VaultRepository? repository,
    WebDavSyncService? webDav,
    BootSessionService? bootSession,
  })  : _repo = repository ?? VaultRepository(),
        _webDav = webDav ?? WebDavSyncService(),
        _bootSession = bootSession ?? BootSessionService();

  static const _kSortOrder = 'vault_sort_order';
  static final RegExp _vpxExtRegex = RegExp(r'\.vpx$', caseSensitive: false);
  static final RegExp _v2DirRegex = RegExp(r'_v2$', caseSensitive: false);
  final VaultRepository _repo;
  final WebDavSyncService _webDav;
  final BreachCheckService _breachCheck = BreachCheckService();
  final BootSessionService _bootSession;
  final LocalAuthentication _localAuth = LocalAuthentication();
  final HlcClock _hlcClock = HlcClock();
  BrowserIpcServer? _ipcServer;
  static const _uuid = Uuid();

  Timer? _autoLockTimer;
  Timer? _windowsIdleCheckTimer;
  DateTime _lastActivityAt = DateTime.now();
  DateTime _lastAutoLockTimerResetAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastUserActivityPingAt = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _clipboardClearTimer;
  Timer? _clipboardUiTicker;
  DateTime? _clipboardClearAt;
  bool _clipboardNativeClearScheduled = false;
  String? _lastCopiedSensitiveValue;
  final Map<String, Timer> _autoSyncTimers = {};
  final Map<String, Future<WebDavSyncResult>> _activeSyncFutures = {};
  final Set<String> _startupPulledVaultIds = {};
  final Map<String, Future<void>> _activeStartupPullFutures = {};

  @override
  VaultSessionState build() {
    ref.listen<int>(
      settingsProvider.select((s) => s.autoLockMinutes),
      (_, _) => _recordUserActivityInternal(forceReset: true),
    );
    ref.listen<bool>(
      appWindowVisibleProvider,
      (_, visible) => _onWindowVisibilityChanged(visible),
    );
    ref.onDispose(() {
      _disposed = true;
      _autoLockTimer?.cancel();
      _windowsIdleCheckTimer?.cancel();
      _clipboardClearTimer?.cancel();
      _clipboardUiTicker?.cancel();
      _clipboardClearAt = null;
      _webDav.close();
      _breachCheck.close();
      PlatformBridge.setPendingAutofillListener(null);
      PlatformBridge.setPendingAutofillSaveListener(null);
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
  int _lockGeneration = 0;
  int _clipboardCopyGeneration = 0;

  DateTime get lastActivityAt => _lastActivityAt;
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

  Future<void> _cleanupEphemeralShareDir() async {
    try {
      final tmpDir = await getTemporaryDirectory();
      final shareRoot = Directory(
        '${tmpDir.path}${Platform.pathSeparator}vp_ephemeral_share',
      );
      if (await shareRoot.exists()) {
        await shareRoot.delete(recursive: true);
      }
    } on Exception catch (e) {
      AppDiagnostics.record(
        'ui.temp_cleanup',
        'Failed to sweep ephemeral share directory',
        error: e,
      );
    }
  }

  Future<void> _init() async {
    try {
      unawaited(_cleanupEphemeralShareDir());
      PlatformBridge.setWindowsSystemLockListener(() {
        if (_disposed) return;
        if (state.phase == VaultScreenPhase.unlocked &&
            ref.read(settingsProvider).lockOnSystemLock) {
          _triggerLockAll('system_lock');
        }
      });
      PlatformBridge.setWindowsAssistantModeListener((active) {
        if (_disposed) return;
        state = state.copyWith(assistantMode: active);
        recordUserActivity();
      });
      PlatformBridge.setWindowsTrayLockListener(() {
        if (_disposed) return;
        if (state.phase == VaultScreenPhase.unlocked) {
          _triggerLockAll('tray_lock');
        }
      });

      Future<void>? ipcInitFuture;
      if (PlatformBridge.isWindows) {
        final server = BrowserIpcServer(
          sendRaw: PlatformBridge.sendWindowsIpcMessage,
          loadPairedClients: _repo.keyStore.listPairedBrowsers,
          savePairedClients: _repo.keyStore.savePairedBrowsers,
          isVaultUnlocked: () => state.phase == VaultScreenPhase.unlocked,
          getActiveItems: () => state.allActiveItemsAcrossVaults,
          getVaults: () {
            final settings = ref.read(settingsProvider);
            return state.vaults
                .map(
                  (v) => BrowserIpcVaultInfo(
                    id: v.id,
                    name: v.name,
                    unlocked: state.unlockedVaults.containsKey(v.id),
                    canUsePin: state.canUsePinQuickUnlock(
                      v,
                      requireOnAppStart:
                          settings.requireMasterPasswordOnAppStart,
                      settingsLoaded: settings.loaded,
                    ),
                  ),
                )
                .toList();
          },
          getSelectedVaultId: () => state.primaryVaultSummary?.id,
          getVaultPhase: () => state.phase.name,
          onUnlockRequested: unlockFromBrowserIpc,
          onPendingPairingChanged: (pairing) {
            if (_disposed) return;
            state = pairing == null
                ? state.copyWith(clearPendingBrowserPairing: true)
                : state.copyWith(pendingBrowserPairing: pairing);
            if (pairing != null) {
              unawaited(PlatformBridge.showWindowsMainWindow());
            }
          },
          onPairedClientsChanged: (clients) {
            if (_disposed) return;
            state = state.copyWith(pairedBrowsers: clients);
          },
          onSaveCredentialRequested: ({
            required String url,
            required String title,
            required String username,
            required String password,
          }) {
            if (_disposed) return;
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
        ipcInitFuture = server.init().then((_) {
          if (_disposed) return;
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
        }).catchError((Object e) {
          AppDiagnostics.record(
            'ipc.init',
            'Browser IPC server init failed; continuing without IPC',
            error: e,
            level: AppDiagnosticLevel.error,
          );
        });
      }

      // Register pending autofill listeners after build() completes initial state.
      PlatformBridge.setPendingAutofillListener((req) {
        if (_disposed) return;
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
        if (_disposed) return;
        if (save == null) {
          state = state.copyWith(clearPendingAutofillSave: true);
        } else {
          state = state.copyWith(pendingAutofillSave: save);
        }
      });

      final nodeIdFuture = _hlcClock.ensurePersistentNodeId().catchError((Object e) {
        AppDiagnostics.record(
          'sync.hlc',
          'Failed to initialize persistent HLC node ID',
          error: e,
        );
        return _hlcClock.nodeId;
      });
      final vaultsFuture = _repo.listVaults();
      final autofillReqFuture =
          PlatformBridge.getPendingAutofillRequest().catchError((Object e) {
        AppDiagnostics.record(
          'session.autofill',
          'Failed to read pending autofill request',
          error: e,
        );
        return null;
      });
      final autofillSaveFuture =
          PlatformBridge.getPendingAutofillSave().catchError((Object e) {
        AppDiagnostics.record(
          'session.autofill',
          'Failed to read pending autofill save',
          error: e,
        );
        return null;
      });
      final sortOrderFuture = () async {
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
        return savedSortOrder;
      }();

      await Future.wait([
        nodeIdFuture,
        ?ipcInitFuture,
        vaultsFuture,
        autofillReqFuture,
        autofillSaveFuture,
        sortOrderFuture,
      ]);

      final vaults = await vaultsFuture;
      final autofillReq = await autofillReqFuture;
      final autofillSave = await autofillSaveFuture;
      final savedSortOrder = await sortOrderFuture;
      final bootUnlockedIds =
          await _bootSession.getUnlockedVaultIdsInCurrentBoot(
        vaults.map((v) => v.id),
      );
      if (_disposed) return;
      final gatedVaultCount = vaults
          .where((v) =>
              (v.biometricEnabled || v.pinEnabled) &&
              !bootUnlockedIds.contains(v.id))
          .length;
      if (gatedVaultCount > 0) {
        AppDiagnostics.record(
          'security.boot_session',
          'Quick unlock gated for $gatedVaultCount vault(s) pending master password unlock in current OS boot session',
          level: AppDiagnosticLevel.info,
        );
      }
      _syncWindowsIdleTimer();
      final effectiveAutofillReq = state.pendingAutofill ?? autofillReq;
      final effectiveAutofillSave = state.pendingAutofillSave ?? autofillSave;
      state = state.copyWith(
        vaults: vaults,
        selectedVaultId: vaults.isNotEmpty ? vaults.first.id : null,
        phase: vaults.isEmpty
            ? VaultScreenPhase.onboarding
            : VaultScreenPhase.locked,
        sortOrder: savedSortOrder,
        pendingAutofill: effectiveAutofillReq,
        pendingAutofillSave: effectiveAutofillSave,
        searchQuery: effectiveAutofillReq?.webDomain ?? state.searchQuery,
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
    // Windows idle checks are driven by the smart one-shot _autoLockTimer
    // (no periodic wakeups while hidden to tray).
    _windowsIdleCheckTimer?.cancel();
    _windowsIdleCheckTimer = null;
  }

  void _onAutoLockTimerFired() {
    if (_disposed || state.phase != VaultScreenPhase.unlocked) return;
    final minutes = ref.read(settingsProvider).autoLockMinutes;
    if (minutes <= 0) return;
    if (PlatformBridge.isWindows) {
      final threshold = Duration(minutes: minutes);
      final osIdle = WindowsIdleMonitor.getSystemIdleDuration();
      if (osIdle != null && osIdle < threshold) {
        final remaining = threshold - osIdle;
        final nextDelay = remaining < const Duration(seconds: 1)
            ? const Duration(seconds: 1)
            : remaining;
        _autoLockTimer?.cancel();
        _autoLockTimer = Timer(nextDelay, _onAutoLockTimerFired);
        return;
      }
      _triggerLockAll('windows_idle');
      return;
    }
    _triggerLockAll('idle_timeout');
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

  void recordUserActivity() => _recordUserActivityInternal(forceReset: false);

  void _recordUserActivityInternal({required bool forceReset}) {
    final now = DateTime.now();
    _lastActivityAt = now;
    if (state.phase != VaultScreenPhase.unlocked) return;
    if (!forceReset &&
        now.difference(_lastUserActivityPingAt).inMilliseconds < 1000 &&
        _autoLockTimer != null &&
        _autoLockTimer!.isActive) {
      return;
    }
    _lastUserActivityPingAt = now;
    _syncWindowsIdleTimer();
    final minutes = ref.read(settingsProvider).autoLockMinutes;
    if (minutes <= 0) {
      _autoLockTimer?.cancel();
      _autoLockTimer = null;
      return;
    }
    if (forceReset ||
        _autoLockTimer == null ||
        !_autoLockTimer!.isActive ||
        now.difference(_lastAutoLockTimerResetAt).inSeconds >= 5) {
      _autoLockTimer?.cancel();
      _autoLockTimer = Timer(Duration(minutes: minutes), _onAutoLockTimerFired);
      _lastAutoLockTimerResetAt = now;
    }
  }

  void rescheduleAutoLockAfterResume() {
    if (_disposed || state.phase != VaultScreenPhase.unlocked) return;
    final minutes = ref.read(settingsProvider).autoLockMinutes;
    if (minutes <= 0) {
      _autoLockTimer?.cancel();
      _autoLockTimer = null;
      return;
    }
    final threshold = Duration(minutes: minutes);
    final elapsed = DateTime.now().difference(_lastActivityAt);
    final remaining = threshold - elapsed;
    if (remaining <= Duration.zero) {
      _triggerLockAll('resume_expired');
      return;
    }
    _autoLockTimer?.cancel();
    _autoLockTimer = Timer(remaining, _onAutoLockTimerFired);
    _lastAutoLockTimerResetAt = DateTime.now();
  }

  Future<void> lockAll() async {
    unawaited(_cleanupEphemeralShareDir());
    _lockGeneration++;
    _autoLockTimer?.cancel();
    _autoLockTimer = null;
    _lastAutoLockTimerResetAt = DateTime.fromMillisecondsSinceEpoch(0);
    _lastUserActivityPingAt = DateTime.fromMillisecondsSinceEpoch(0);
    _windowsIdleCheckTimer?.cancel();
    _windowsIdleCheckTimer = null;
    for (final timer in _autoSyncTimers.values) {
      timer.cancel();
    }
    _autoSyncTimers.clear();
    final hadActiveClipboardTimer = _clipboardClearTimer?.isActive ?? false;
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = null;
    _clipboardUiTicker?.cancel();
    _clipboardUiTicker = null;
    _clipboardClearAt = null;
    _clipboardNativeClearScheduled = false;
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
    _breachCheck.clearCache();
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

  bool _isSessionValid(int lockGen, [String? vaultId]) =>
      !_disposed &&
      _lockGeneration == lockGen &&
      state.phase == VaultScreenPhase.unlocked &&
      (vaultId == null || state.unlockedVaults.containsKey(vaultId));

  void _discardUnlockedVault(UnlockedVault unlocked) {
    _repo.closeStore(unlocked.summary.id);
    VaultCrypto.zeroize(unlocked.dek);
  }

  Future<void> createInitialVault({
    required String name,
    required String masterPassword,
    bool enableBiometric = false,
  }) async {
    final lockGen = _lockGeneration;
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
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return;
      }
      String? bioBindWarning;
      if (bioOk && cap != null && cap.supported) {
        final dekCopy = Uint8List.fromList(unlocked.dek);
        try {
          final sealed = await PlatformBridge.sealDekHardware(
            vaultId: unlocked.summary.id,
            dek: dekCopy,
            reason: '验证身份以绑定硬件生物识别密钥',
          );
          if (_disposed || _lockGeneration != lockGen) {
            _discardUnlockedVault(unlocked);
            return;
          }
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
        } finally {
          VaultCrypto.zeroize(dekCopy);
        }
      }
      await _bootSession.markMasterPasswordUnlocked(unlocked.summary.id);
      final vaults = await _repo.listVaults();
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return;
      }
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
      if (!_disposed) {
        state = state.copyWith(isBusy: false, errorMessage: '创建保险库失败: $e');
      }
    }
  }

  Future<String?> createAdditionalVault({
    required String name,
    required String masterPassword,
    int colorValue = 0xFF0EA5E9,
  }) async {
    final lockGen = _lockGeneration;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final unlocked = await _repo.createVault(
        name: name.trim().isEmpty ? '工作保险库' : name.trim(),
        masterPassword: masterPassword,
        colorValue: colorValue,
      );
      await _bootSession.markMasterPasswordUnlocked(unlocked.summary.id);
      final vaults = await _repo.listVaults();
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return null;
      }
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[unlocked.summary.id] = unlocked;
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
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
      recordUserActivity();
      return null;
    } catch (e) {
      AppDiagnostics.record(
        'session.create_vault',
        'Failed to create additional vault',
        error: e,
        level: AppDiagnosticLevel.error,
      );
      final msg = '新增保险库失败: $e';
      if (!_disposed) {
        state = state.copyWith(isBusy: false, errorMessage: msg);
      }
      return msg;
    }
  }

  Object? _lastUnlockError;

  static bool _isAuthenticationFailure(Object? error) {
    if (error is VaultIndexCorruptedException) return false;
    if (error is! VaultDecryptionException) return false;
    if (error.isAuthFailure) return true;
    final msg = error.message;
    return msg.contains('主密码错误') ||
        msg.contains('密码不正确') ||
        msg.contains('PIN');
  }

  Future<BrowserIpcUnlockResult> unlockFromBrowserIpc({
    String? vaultId,
    required String password,
    String mode = 'password',
  }) async {
    if (_disposed || state.phase == VaultScreenPhase.loading) {
      return const BrowserIpcUnlockResult(
        ok: false,
        code: 'NOT_READY',
        error: 'VaultPass 桌面端正在初始化，请稍候重试',
      );
    }
    if (state.vaults.isEmpty || state.phase == VaultScreenPhase.onboarding) {
      return const BrowserIpcUnlockResult(
        ok: false,
        code: 'NO_VAULT',
        error: '桌面端尚未创建保险库，请先在桌面端完成初始化',
      );
    }
    final normalizedVaultId = vaultId?.trim();
    final VaultSummary? target =
        (normalizedVaultId != null && normalizedVaultId.isNotEmpty)
            ? state.vaults.where((v) => v.id == normalizedVaultId).firstOrNull
            : state.primaryVaultSummary;
    if (target == null) {
      return BrowserIpcUnlockResult(
        ok: false,
        code: (normalizedVaultId != null && normalizedVaultId.isNotEmpty)
            ? 'VAULT_NOT_FOUND'
            : 'NO_VAULT',
        error: (normalizedVaultId != null && normalizedVaultId.isNotEmpty)
            ? '未找到指定的保险库'
            : '桌面端尚未创建保险库，请先在桌面端完成初始化',
      );
    }
    if (state.unlockedVaults.containsKey(target.id)) {
      recordUserActivity();
      return BrowserIpcUnlockResult(
        ok: true,
        alreadyUnlocked: true,
        vaultId: target.id,
      );
    }
    if (state.isBusy) {
      return BrowserIpcUnlockResult(
        ok: false,
        code: 'UNLOCK_BUSY',
        error: '正在处理其他解锁操作，请稍候',
        vaultId: target.id,
      );
    }

    if (mode == 'pin') {
      final settings = ref.read(settingsProvider);
      final blockReason = state.pinBlockReason(
        target,
        requireOnAppStart: settings.requireMasterPasswordOnAppStart,
        settingsLoaded: settings.loaded,
      );
      if (!target.pinEnabled || blockReason != null) {
        return BrowserIpcUnlockResult(
          ok: false,
          code: 'PIN_UNAVAILABLE',
          error: blockReason ?? '该保险库未启用快捷 PIN，请使用主密码解锁',
          vaultId: target.id,
          canUsePin: false,
        );
      }
      final ok = await unlockWithPin(target, password);
      if (ok) {
        return BrowserIpcUnlockResult(ok: true, vaultId: target.id);
      }
      final refreshedVault =
          state.vaults.where((v) => v.id == target.id).firstOrNull ?? target;
      final refreshedSettings = ref.read(settingsProvider);
      final stillCanUsePin = state.canUsePinQuickUnlock(
        refreshedVault,
        requireOnAppStart: refreshedSettings.requireMasterPasswordOnAppStart,
        settingsLoaded: refreshedSettings.loaded,
      );
      return BrowserIpcUnlockResult(
        ok: false,
        code: stillCanUsePin ? 'INVALID_PASSWORD' : 'PIN_DISABLED',
        error: state.errorMessage ?? 'PIN 码不正确',
        vaultId: target.id,
        canUsePin: stillCanUsePin,
      );
    }

    final ok = await unlockWithPassword(target, password);
    if (ok) {
      return BrowserIpcUnlockResult(ok: true, vaultId: target.id);
    }
    return BrowserIpcUnlockResult(
      ok: false,
      code: _isAuthenticationFailure(_lastUnlockError)
          ? 'INVALID_PASSWORD'
          : 'UNLOCK_IO_ERROR',
      error: state.errorMessage ?? '主密码不正确，请重试',
      vaultId: target.id,
    );
  }

  Future<bool> unlockWithPassword(
    VaultSummary summary,
    String password,
  ) async {
    if (state.isBusy) return false;
    final lockGen = _lockGeneration;
    _lastUnlockError = null;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final unlocked = await _repo.unlockWithPassword(summary, password);
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return false;
      }
      _seedHlcClockForVault(summary.id, unlocked.data.items);
      await _bootSession.markMasterPasswordUnlocked(summary.id);
      final vaults = await _repo.listVaults();
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return false;
      }
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[summary.id] = unlocked;
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
        vaults: vaults,
        unlockedVaults: nextUnlocked,
        selectedVaultId: summary.id,
        clearFtsMatchedItemIds: true,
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
      if (unlocked.summary.webDavEnabled) {
        _scheduleStartupPullIfNeeded(summary.id);
      }
      return true;
    } catch (e) {
      _lastUnlockError = e;
      if (!_disposed) {
        state = state.copyWith(
          isBusy: false,
          errorMessage: e.toString().replaceFirst('VaultDecryptionException: ', ''),
        );
      }
      return false;
    }
  }

  Future<bool> unlockWithPin(VaultSummary summary, String pin) async {
    if (state.isBusy) return false;
    final lockGen = _lockGeneration;
    _lastUnlockError = null;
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
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return false;
      }
      _seedHlcClockForVault(summary.id, unlocked.data.items);
      final vaults = await _repo.listVaults();
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return false;
      }
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[summary.id] = unlocked;
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
        vaults: vaults,
        unlockedVaults: nextUnlocked,
        selectedVaultId: summary.id,
        clearFtsMatchedItemIds: true,
        isBusy: false,
      );
      await _syncAutofillCache();
      recordUserActivity();
      if (unlocked.summary.webDavEnabled) {
        _scheduleStartupPullIfNeeded(summary.id);
      }
      return true;
    } catch (e) {
      _lastUnlockError = e;
      final vaults = await _repo.listVaults();
      if (!_disposed) {
        state = state.copyWith(
          vaults: vaults,
          isBusy: false,
          errorMessage: e.toString().replaceFirst('VaultDecryptionException: ', ''),
        );
      }
      return false;
    }
  }

  Future<bool> unlockWithBiometric(VaultSummary summary) async {
    if (state.isBusy) return false;
    final lockGen = _lockGeneration;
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
      if (_disposed || _lockGeneration != lockGen) return false;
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
          if (_disposed || _lockGeneration != lockGen || !authenticated) {
            if (!_disposed) state = state.copyWith(isBusy: false);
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
          if (_disposed || _lockGeneration != lockGen) return false;
          if (e.code == 'KEY_INVALIDATED' || e.code == 'KEY_MISSING') {
            await _repo.disableBiometricForSummary(summary);
            final vaults = await _repo.listVaults();
            if (!_disposed) {
              state = state.copyWith(
                vaults: vaults,
                isBusy: false,
                errorMessage: e.code == 'KEY_INVALIDATED'
                    ? '检测到系统生物识别信息已变更，原硬件密钥已失效，请使用主密码解锁后重新开启'
                    : '硬件密钥凭据缺失，请使用主密码解锁后重新开启',
              );
            }
            return false;
          }
          if (e.code == 'AUTH_CANCELLED') {
            state = state.copyWith(isBusy: false);
            return false;
          }
          state = state.copyWith(isBusy: false, errorMessage: e.message);
          return false;
        }

        if (_disposed || _lockGeneration != lockGen) {
          if (plainDek != null) VaultCrypto.zeroize(plainDek);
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
        if (_disposed || _lockGeneration != lockGen || !authenticated) {
          if (!_disposed) state = state.copyWith(isBusy: false);
          return false;
        }

        unlocked = await _repo.unlockWithBiometric(summary);
        if (_disposed || _lockGeneration != lockGen) {
          _discardUnlockedVault(unlocked);
          return false;
        }

        // Opportunistically upgrade Windows legacy DEK to CNG/TPM after successful unlock.
        if (PlatformBridge.isWindows) {
          final dekCopy = Uint8List.fromList(unlocked.dek);
          try {
            final cap = await PlatformBridge.getHardwareKeyCapability();
            if (cap.supported && !_disposed && _lockGeneration == lockGen) {
              final sealed = await PlatformBridge.sealDekHardware(
                vaultId: summary.id,
                dek: dekCopy,
                reason: '升级硬件密钥保护',
              );
              if (sealed != null && !_disposed && _lockGeneration == lockGen) {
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
          } finally {
            VaultCrypto.zeroize(dekCopy);
          }
        }
      }

      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return false;
      }
      _seedHlcClockForVault(summary.id, unlocked.data.items);
      final vaults = await _repo.listVaults();
      if (_disposed || _lockGeneration != lockGen) {
        _discardUnlockedVault(unlocked);
        return false;
      }
      final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[summary.id] = unlocked;
      state = state.copyWith(
        phase: VaultScreenPhase.unlocked,
        vaults: vaults,
        unlockedVaults: nextUnlocked,
        selectedVaultId: summary.id,
        clearFtsMatchedItemIds: true,
        isBusy: false,
      );
      await _syncAutofillCache();
      recordUserActivity();
      if (unlocked.summary.webDavEnabled) {
        _scheduleStartupPullIfNeeded(summary.id);
      }
      return true;
    } catch (e) {
      if (!_disposed) {
        state = state.copyWith(
          isBusy: false,
          errorMessage: e.toString().replaceFirst('VaultDecryptionException: ', ''),
        );
      }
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

  void setSearchQuery(String query) {
    if (query == state.searchQuery) return;
    state = state.copyWith(
      searchQuery: query,
      clearFtsMatchedItemIds: true,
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
      var lastProgressEmitAt = DateTime.fromMillisecondsSinceEpoch(0);
      final results = await _breachCheck.checkItems(
        state.activeItems,
        concurrency: 6,
        isCancelled: () => state.phase != VaultScreenPhase.unlocked,
        onProgress: (completed, total) {
          if (state.phase == VaultScreenPhase.unlocked &&
              state.isCheckingBreaches) {
            final now = DateTime.now();
            if (completed == 0 ||
                completed >= total ||
                now.difference(lastProgressEmitAt).inMilliseconds >= 120) {
              lastProgressEmitAt = now;
              state = state.copyWith(
                breachCheckCompleted: completed,
                breachCheckTotal: total,
              );
            }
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
    final lockGen = _lockGeneration;
    final dekCopy = Uint8List.fromList(vault.dek);
    try {
      final updated = await _repo.renameVault(
        vault.copyWith(dek: dekCopy),
        newName,
      );
      final vaults = await _repo.listVaults();
      if (!_isSessionValid(lockGen, vault.summary.id)) return;
      final current = state.unlockedVaults[vault.summary.id] ?? vault;
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vault.summary.id] = current.copyWith(
          summary: updated.summary,
          header: updated.header,
        );
      state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
      if (updated.summary.webDavEnabled) {
        _scheduleAutoSync(updated.summary.id);
      }
      recordUserActivity();
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
  }

  Future<void> deleteVault(VaultSummary summary) async {
    _autoSyncTimers[summary.id]?.cancel();
    _autoSyncTimers.remove(summary.id);
    _startupPulledVaultIds.remove(summary.id);
    _activeStartupPullFutures.remove(summary.id);

    final nextUnlocked = Map<String, UnlockedVault>.from(state.unlockedVaults);
    final removed = nextUnlocked.remove(summary.id);

    await _repo.deleteVault(summary.id);
    if (removed != null) {
      VaultCrypto.zeroize(removed.dek);
    }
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

    var hadActiveClipboardTimer = false;
    String? copiedVal;
    int? pendingPairingConnId;
    if (nextPhase != VaultScreenPhase.unlocked) {
      _lockGeneration++;
      _autoLockTimer?.cancel();
      _autoLockTimer = null;
      _windowsIdleCheckTimer?.cancel();
      _windowsIdleCheckTimer = null;
      hadActiveClipboardTimer = _clipboardClearTimer?.isActive ?? false;
      _clipboardClearTimer?.cancel();
      _clipboardClearTimer = null;
      _clipboardUiTicker?.cancel();
      _clipboardUiTicker = null;
      _clipboardClearAt = null;
      _clipboardNativeClearScheduled = false;
      copiedVal = _lastCopiedSensitiveValue;
      _lastCopiedSensitiveValue = null;
      pendingPairingConnId = state.pendingBrowserPairing?.connectionId;
    }

    state = state.copyWith(
      phase: nextPhase,
      vaults: remainingVaults,
      unlockedVaults: nextUnlocked,
      selectedVaultId: nextSelectedVaultId,
      clearSelectedVaultId: nextSelectedVaultId == null,
      clearSelectedItemId: true,
      clearFtsMatchedItemIds: nextPhase != VaultScreenPhase.unlocked,
      clearPendingAutofillSave: nextPhase != VaultScreenPhase.unlocked,
      clearPendingBrowserPairing: nextPhase != VaultScreenPhase.unlocked,
      clipboardCountdown: nextPhase != VaultScreenPhase.unlocked ? 0 : null,
      breachCountsByItemId:
          nextPhase != VaultScreenPhase.unlocked ? const {} : null,
      masterUnlockedVaultIdsThisAppRun:
          state.masterUnlockedVaultIdsThisAppRun.difference({summary.id}),
      masterUnlockedVaultIdsThisOsBoot:
          state.masterUnlockedVaultIdsThisOsBoot.difference({summary.id}),
    );
    if (nextPhase != VaultScreenPhase.unlocked) {
      if (hadActiveClipboardTimer && copiedVal != null) {
        unawaited(PlatformBridge.clearSensitiveClipboardIfMatches(copiedVal));
      }
      await PlatformBridge.clearPendingAutofillSave();
      if (pendingPairingConnId != null) {
        try {
          await _ipcServer?.rejectPendingPairing(pendingPairingConnId);
        } on Exception catch (e) {
          AppDiagnostics.record(
            'ipc.delete_vault',
            'Failed to reject pending browser pairing during deleteVault',
            error: e,
          );
        }
      }
    }
    await _syncAutofillCache();
    if (nextPhase == VaultScreenPhase.unlocked) {
      recordUserActivity();
    }
  }

  Future<bool> saveItem(VaultItem item) async {
    final targetVaultId = item.vaultId;
    final vault = state.unlockedVaults[targetVaultId];
    if (vault == null) return false;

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
    return _persistUnlockedVault(nextVault, upsertItems: [updatedItem]);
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
    final purgeHlc = _hlcClock.now().toString();
    final purged = Map<String, String>.from(_repo.readPurgedItems(item.vaultId))
      ..[item.id] = purgeHlc;
    final saved = await _persistUnlockedVault(
      nextVault,
      deleteItemIds: [item.id],
      purgedItemsToSave: purged,
    );
    if (saved) {
      _repo.saveHlcLast(item.vaultId, _hlcClock.last.toString());
      for (final att in item.attachments) {
        await _deleteAttachmentBestEffort(item.vaultId, att.id);
      }
      if (state.selectedItemId == item.id) {
        state = state.copyWith(clearSelectedItemId: true);
      }
    }
  }

  Future<void> emptyTrash() async {
    for (final entry in state.unlockedVaults.entries) {
      final trashedItems =
          entry.value.data.items.where((i) => i.isDeleted).toList();
      final deletedIds = trashedItems.map((i) => i.id).toList();
      final kept = entry.value.data.items.where((i) => !i.isDeleted).toList();
      if (deletedIds.isNotEmpty) {
        final purged = Map<String, String>.from(_repo.readPurgedItems(entry.key));
        for (final id in deletedIds) {
          purged[id] = _hlcClock.now().toString();
        }
        final saved = await _persistUnlockedVault(
          entry.value.copyWith(
            data: entry.value.data.copyWith(
              items: kept,
              updatedAt: DateTime.now().toUtc(),
            ),
          ),
          deleteItemIds: deletedIds,
          purgedItemsToSave: purged,
        );
        if (saved) {
          _repo.saveHlcLast(entry.key, _hlcClock.last.toString());
          for (final item in trashedItems) {
            for (final att in item.attachments) {
              await _deleteAttachmentBestEffort(item.vaultId, att.id);
            }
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
    final lockGen = _lockGeneration;
    final dekCopy = Uint8List.fromList(vault.dek);
    try {
      final att = await _repo.attachmentStore.encryptFile(
        vaultId: vaultId,
        itemId: itemId,
        sourceFile: sourceFile,
        dek: dekCopy,
        overrideFileName: overrideFileName,
      );
      if (!_isSessionValid(lockGen, vaultId)) {
        await _deleteAttachmentBestEffort(vaultId, att.id);
        throw VaultDecryptionException('保险库已锁定，已取消保存附件');
      }
      return att;
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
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
    try {
      final latestVault = state.unlockedVaults[item.vaultId];
      final latestItem = latestVault?.data.items
          .where((i) => i.id == item.id)
          .firstOrNull;
      if (latestVault == null || latestItem == null) {
        throw VaultDecryptionException('保险库已锁定或条目已被删除，无法附加文件');
      }
      final updatedItem = latestItem.copyWith(
        attachments: [...latestItem.attachments, att],
      );
      final saved = await _saveItemWithResult(updatedItem);
      if (!saved) {
        throw VaultDecryptionException('保险库已锁定，无法保存附件');
      }
      return updatedItem;
    } catch (_) {
      await _deleteAttachmentBestEffort(item.vaultId, att.id);
      rethrow;
    }
  }

  Future<VaultItem> removeAttachmentFromItem(
    VaultItem item,
    VaultAttachment attachment,
  ) async {
    final nextAttachments =
        item.attachments.where((a) => a.id != attachment.id).toList();
    final updatedItem = item.copyWith(attachments: nextAttachments);
    final saved = await _saveItemWithResult(updatedItem);
    if (saved) {
      await _deleteAttachmentBestEffort(item.vaultId, attachment.id);
    }
    return updatedItem;
  }

  Future<bool> _saveItemWithResult(VaultItem item) async {
    final vault = state.unlockedVaults[item.vaultId];
    if (vault == null) return false;
    final now = DateTime.now().toUtc();
    final existingIdx = vault.data.items.indexWhere((i) => i.id == item.id);
    final oldItem = existingIdx >= 0 ? vault.data.items[existingIdx] : null;
    final updatedItem = HlcMergeEngine.stampItemChanges(
      previous: oldItem,
      next: item.copyWith(updatedAt: now),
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
    return _persistUnlockedVault(nextVault, upsertItems: [updatedItem]);
  }

  Future<Uint8List> readAttachmentBytes(
    VaultItem item,
    VaultAttachment attachment,
  ) async {
    final vault = state.unlockedVaults[item.vaultId];
    if (vault == null) {
      throw VaultDecryptionException('保险库已锁定，无法读取附件');
    }
    final dekCopy = Uint8List.fromList(vault.dek);
    try {
      recordUserActivity();
      return await _repo.attachmentStore.decryptToBytes(
        vaultId: item.vaultId,
        itemId: item.id,
        attachment: attachment,
        dek: dekCopy,
      );
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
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
    final dekCopy = Uint8List.fromList(vault.dek);
    try {
      recordUserActivity();
      await _repo.attachmentStore.decryptToFile(
        vaultId: item.vaultId,
        itemId: item.id,
        attachment: attachment,
        dek: dekCopy,
        destinationFile: destinationFile,
      );
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
  }

  Future<bool> _persistUnlockedVault(
    UnlockedVault nextVault, {
    List<VaultItem>? upsertItems,
    List<String>? deleteItemIds,
    Map<String, String>? purgedItemsToSave,
  }) async {
    // Pre-await lock check: avoid opening/writing SQLCipher using a DEK zeroized by auto-lock.
    if (_disposed ||
        state.phase != VaultScreenPhase.unlocked ||
        !state.unlockedVaults.containsKey(nextVault.summary.id)) {
      return false;
    }
    final lockGen = _lockGeneration;
    if (upsertItems != null && upsertItems.isNotEmpty) {
      if (upsertItems.length == 1) {
        await _repo.saveItem(nextVault, upsertItems.first);
      } else {
        await _repo.saveItemsBatch(nextVault, upsertItems);
      }
      _repo.saveHlcLast(nextVault.summary.id, _hlcClock.last.toString());
    } else if (deleteItemIds != null && deleteItemIds.isNotEmpty) {
      if (deleteItemIds.length == 1) {
        await _repo.deleteItemPermanently(
          nextVault,
          deleteItemIds.first,
          purgedItemsToSave: purgedItemsToSave,
        );
      } else {
        await _repo.deleteItemsPermanently(
          nextVault,
          deleteItemIds,
          purgedItemsToSave: purgedItemsToSave,
        );
      }
    } else {
      await _repo.saveUnlockedVault(nextVault);
    }
    // Post-await lock check: auto-lock may have locked & cleared memory during the async write.
    if (!_isSessionValid(lockGen, nextVault.summary.id)) {
      return false;
    }
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[nextVault.summary.id] = nextVault;
    state = state.copyWith(
      unlockedVaults: nextMap,
      clearFtsMatchedItemIds: true,
    );
    await _syncAutofillCache();
    recordUserActivity();
    if (nextVault.summary.webDavEnabled) {
      _scheduleAutoSync(nextVault.summary.id);
    }
    return true;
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
    if (!PlatformBridge.isAndroid) return;
    final allItems =
        state.unlockedVaults.values.expand((v) => v.data.items).toList();
    await PlatformBridge.updateAutofillSessionCache(allItems);
  }

  void _onWindowVisibilityChanged(bool visible) {
    if (!visible) {
      _clipboardUiTicker?.cancel();
      _clipboardUiTicker = null;
      return;
    }
    if (_clipboardClearAt != null) {
      _tickClipboardCountdown();
      if (_clipboardClearAt != null &&
          (_clipboardUiTicker == null || !_clipboardUiTicker!.isActive)) {
        _clipboardUiTicker = Timer.periodic(
          const Duration(seconds: 1),
          (_) => _tickClipboardCountdown(),
        );
      }
    }
  }

  void _tickClipboardCountdown() {
    final clearAt = _clipboardClearAt;
    if (clearAt == null) {
      _clipboardUiTicker?.cancel();
      _clipboardUiTicker = null;
      return;
    }
    final remainingMs = clearAt.difference(DateTime.now()).inMilliseconds;
    final nextSec = remainingMs <= 0 ? 0 : ((remainingMs + 999) ~/ 1000);
    if (nextSec <= 0) {
      _handleClipboardExpired();
    } else if (state.clipboardCountdown != nextSec) {
      state = state.copyWith(clipboardCountdown: nextSec);
    }
  }

  void _handleClipboardExpired() {
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = null;
    _clipboardUiTicker?.cancel();
    _clipboardUiTicker = null;
    _clipboardClearAt = null;
    final val = _lastCopiedSensitiveValue;
    final nativeScheduled = _clipboardNativeClearScheduled;
    _lastCopiedSensitiveValue = null;
    _clipboardNativeClearScheduled = false;
    if (state.clipboardCountdown != 0) {
      state = state.copyWith(clipboardCountdown: 0);
    }
    if (!nativeScheduled && val != null) {
      unawaited(PlatformBridge.clearSensitiveClipboardIfMatches(val));
    }
  }

  Future<void> copySensitive(String value) async {
    final copyGen = ++_clipboardCopyGeneration;
    final lockGen = _lockGeneration;
    final seconds = ref.read(settingsProvider).clipboardClearSeconds;
    final nativeClearScheduled = await PlatformBridge.copySensitiveToClipboard(
      value,
      clearAfterSeconds: seconds,
    );
    if (_disposed || copyGen != _clipboardCopyGeneration) return;
    if (_lockGeneration != lockGen ||
        state.phase != VaultScreenPhase.unlocked) {
      if (seconds > 0) {
        unawaited(PlatformBridge.clearSensitiveClipboardIfMatches(value));
      }
      return;
    }
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = null;
    _clipboardUiTicker?.cancel();
    _clipboardUiTicker = null;
    if (seconds > 0) {
      _lastCopiedSensitiveValue = value;
      _clipboardNativeClearScheduled = nativeClearScheduled;
      _clipboardClearAt = DateTime.now().add(Duration(seconds: seconds));
      state = state.copyWith(clipboardCountdown: seconds);
      _clipboardClearTimer = Timer(
        Duration(seconds: seconds),
        _handleClipboardExpired,
      );
      if (ref.read(appWindowVisibleProvider)) {
        _clipboardUiTicker = Timer.periodic(
          const Duration(seconds: 1),
          (_) => _tickClipboardCountdown(),
        );
      }
    } else {
      _clipboardClearAt = null;
      _clipboardNativeClearScheduled = false;
      _lastCopiedSensitiveValue = null;
      if (state.clipboardCountdown != 0) {
        state = state.copyWith(clipboardCountdown: 0);
      }
    }
    recordUserActivity();
  }

  Future<String> getVaultBiometricBacking(String vaultId) =>
      _repo.getBiometricBackingMode(vaultId);

  Future<String?> toggleBiometric(UnlockedVault vault, bool enabled) async {
    final lockGen = _lockGeneration;
    final dekCopy = Uint8List.fromList(vault.dek);
    final vaultCopy = vault.copyWith(dek: dekCopy);
    try {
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
        if (!_isSessionValid(lockGen, vault.summary.id)) {
          return '保险库已锁定，操作已取消';
        }
        if (PlatformBridge.isAndroid && cap.supported) {
          try {
            final sealed = await PlatformBridge.sealDekHardware(
              vaultId: vault.summary.id,
              dek: dekCopy,
              reason: '验证指纹或面容以绑定硬件密钥',
            );
            if (!_isSessionValid(lockGen, vault.summary.id)) {
              return '保险库已锁定，操作已取消';
            }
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
          if (!_isSessionValid(lockGen, vault.summary.id)) {
            return '保险库已锁定，操作已取消';
          }

          if (cap.supported) {
            try {
              final sealed = await PlatformBridge.sealDekHardware(
                vaultId: vault.summary.id,
                dek: dekCopy,
                reason: '绑定硬件密钥',
              );
              if (!_isSessionValid(lockGen, vault.summary.id)) {
                return '保险库已锁定，操作已取消';
              }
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
            await _repo.setBiometricEnabled(vaultCopy, true);
          }
        }
      } else {
        await _repo.setBiometricEnabled(vaultCopy, false);
      }

      if (enabled &&
          _isSessionValid(lockGen, vault.summary.id) &&
          state.masterUnlockedVaultIdsThisAppRun.contains(vault.summary.id)) {
        try {
          await _bootSession.markMasterPasswordUnlocked(vault.summary.id);
        } on Exception catch (e) {
          AppDiagnostics.record(
            'security.boot_session',
            'Failed to persist boot session marker during toggleBiometric',
            error: e,
          );
        }
      }

      final vaults = await _repo.listVaults();
      if (!_isSessionValid(lockGen, vault.summary.id)) {
        if (!_disposed &&
            state.phase == VaultScreenPhase.locked &&
            vaults.isNotEmpty) {
          state = state.copyWith(vaults: vaults);
        }
        return null;
      }
      final current = state.unlockedVaults[vault.summary.id] ?? vault;
      final updatedSummary =
          vaults.where((v) => v.id == vault.summary.id).firstOrNull ??
              current.summary.copyWith(biometricEnabled: enabled);
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vault.summary.id] = current.copyWith(summary: updatedSummary);
      state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
      return null;
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
  }

  Future<String?> enableQuickPin(UnlockedVault vault, String pin) async {
    final lockGen = _lockGeneration;
    final dekCopy = Uint8List.fromList(vault.dek);
    final vaultCopy = vault.copyWith(dek: dekCopy);
    try {
      await _repo.setQuickPin(vaultCopy, pin);
      if (!_isSessionValid(lockGen, vault.summary.id)) {
        return '保险库已锁定，操作已取消';
      }
      if (state.masterUnlockedVaultIdsThisAppRun.contains(vault.summary.id)) {
        try {
          await _bootSession.markMasterPasswordUnlocked(vault.summary.id);
        } on Exception catch (e) {
          AppDiagnostics.record(
            'security.boot_session',
            'Failed to persist boot session marker during enableQuickPin',
            error: e,
          );
        }
      }
      final vaults = await _repo.listVaults();
      if (!_isSessionValid(lockGen, vault.summary.id)) {
        if (!_disposed &&
            state.phase == VaultScreenPhase.locked &&
            vaults.isNotEmpty) {
          state = state.copyWith(vaults: vaults);
        }
        return null;
      }
      final current = state.unlockedVaults[vault.summary.id] ?? vault;
      final updatedSummary =
          vaults.where((v) => v.id == vault.summary.id).firstOrNull ??
              current.summary.copyWith(pinEnabled: true);
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vault.summary.id] = current.copyWith(summary: updatedSummary);
      state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
      recordUserActivity();
      return null;
    } catch (e) {
      return e.toString().replaceFirst('VaultDecryptionException: ', '');
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
  }

  Future<void> disableQuickPin(UnlockedVault vault) async {
    final lockGen = _lockGeneration;
    await _repo.disableQuickPin(vault.summary);
    final vaults = await _repo.listVaults();
    if (!_isSessionValid(lockGen, vault.summary.id)) {
      if (!_disposed &&
          state.phase == VaultScreenPhase.locked &&
          vaults.isNotEmpty) {
        state = state.copyWith(vaults: vaults);
      }
      return;
    }
    final current = state.unlockedVaults[vault.summary.id] ?? vault;
    final updatedSummary =
        vaults.where((v) => v.id == vault.summary.id).firstOrNull ??
            current.summary.copyWith(pinEnabled: false);
    final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
      ..[vault.summary.id] = current.copyWith(summary: updatedSummary);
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
    final lockGen = _lockGeneration;
    final dekCopy = Uint8List.fromList(vault.dek);
    final vaultCopy = vault.copyWith(dek: dekCopy);
    try {
      final updated = await _repo.changeMasterPassword(
        vault: vaultCopy,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      final vaults = await _repo.listVaults();
      if (!_isSessionValid(lockGen, vault.summary.id)) return null;
      final current = state.unlockedVaults[vault.summary.id] ?? vault;
      final freshSummary =
          vaults.where((v) => v.id == vault.summary.id).firstOrNull ??
              updated.summary;
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vault.summary.id] = current.copyWith(
          summary: freshSummary,
          header: updated.header,
        );
      state = state.copyWith(vaults: vaults, unlockedVaults: nextMap);
      if (freshSummary.webDavEnabled) {
        _scheduleAutoSync(vault.summary.id);
      }
      return null;
    } catch (e) {
      return e.toString().replaceFirst('VaultDecryptionException: ', '');
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
  }

  Future<WebDavConfig?> getWebDavConfig(String vaultId) =>
      _repo.keyStore.readWebDavConfig(vaultId);

  Future<void> testWebDav(WebDavConfig config) => _webDav.testConnection(config);

  Future<void> saveWebDavConfig(String vaultId, WebDavConfig config) async {
    await _repo.keyStore.saveWebDavConfig(vaultId, config);
    if (_disposed) return;
    _repo.saveWebDavSyncValidator(vaultId, null);
    final target = state.vaults.where((v) => v.id == vaultId).firstOrNull;
    if (target != null) {
      final vaults = await _repo.patchSummary(
        vaultId,
        (v) => v.copyWith(webDavEnabled: true),
      );
      if (_disposed) return;
      final patchedSummary =
          vaults.where((v) => v.id == vaultId).firstOrNull ??
              target.copyWith(webDavEnabled: true);
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults);
      if (nextMap.containsKey(vaultId)) {
        nextMap[vaultId] = nextMap[vaultId]!.copyWith(summary: patchedSummary);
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
    final lockGen = _lockGeneration;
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
    if (_disposed || _lockGeneration != lockGen) {
      _discardUnlockedVault(imported);
      throw WebDavSyncException('恢复期间保险库已锁定，已取消打开');
    }
    _seedHlcClockForVault(imported.summary.id, imported.data.items);
    _repo.saveHlcLast(imported.summary.id, _hlcClock.last.toString());
    _repo.saveLastSyncedItemIds(
      imported.summary.id,
      imported.data.items.map((i) => i.id),
    );
    final cleanTargetId = vaultId
        .trim()
        .replaceFirst(_vpxExtRegex, '')
        .replaceFirst(_v2DirRegex, '');
    final preservedId =
        !existingIds.contains(imported.summary.id) &&
        imported.summary.id == cleanTargetId;
    await _bootSession.markMasterPasswordUnlocked(imported.summary.id);
    await _repo.keyStore.saveWebDavConfig(imported.summary.id, config);
    _repo.saveWebDavSyncValidator(imported.summary.id, restored.remoteValidator);
    _startupPulledVaultIds.add(imported.summary.id);
    final syncAt = DateTime.now().toUtc();
    final vaults = await _repo.patchSummary(
      imported.summary.id,
      (v) => v.copyWith(
        webDavEnabled: true,
        lastSyncedAt: syncAt,
      ),
    );
    final updatedSummary =
        vaults.where((v) => v.id == imported.summary.id).firstOrNull ??
            imported.summary.copyWith(
              webDavEnabled: true,
              lastSyncedAt: syncAt,
            );
    if (_disposed || _lockGeneration != lockGen) {
      _discardUnlockedVault(imported);
      throw WebDavSyncException('恢复期间保险库已锁定，已取消打开');
    }
    final finalVault = imported.copyWith(summary: updatedSummary);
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

  void _scheduleStartupPullIfNeeded(String vaultId) {
    if (_disposed ||
        _startupPulledVaultIds.contains(vaultId) ||
        _activeSyncFutures.containsKey(vaultId) ||
        _activeStartupPullFutures.containsKey(vaultId)) {
      return;
    }
    _startupPulledVaultIds.add(vaultId);
    late final Future<void> future;
    future = _runStartupPull(vaultId).whenComplete(() {
      if (identical(_activeStartupPullFutures[vaultId], future)) {
        _activeStartupPullFutures.remove(vaultId);
      }
    });
    _activeStartupPullFutures[vaultId] = future;
    unawaited(future);
  }

  VaultData _reconcileItems(
    VaultData baseAtStart,
    VaultData latestInMemory,
    Iterable<VaultItem> incomingItems, {
    DateTime? incomingUpdatedAt,
  }) {
    final latestById = {for (final it in latestInMemory.items) it.id: it};
    final deletedDuringOpIds = {
      for (final it in baseAtStart.items)
        if (!latestById.containsKey(it.id)) it.id,
    };
    final mergedMap = Map<String, VaultItem>.from(latestById);
    for (final incomingItem in incomingItems) {
      if (deletedDuringOpIds.contains(incomingItem.id)) continue;
      final localItem = mergedMap[incomingItem.id];
      if (localItem == null) {
        mergedMap[incomingItem.id] = incomingItem;
      } else {
        mergedMap[incomingItem.id] =
            HlcMergeEngine.mergeItem(localItem, incomingItem).merged;
      }
    }
    final mergedItems = mergedMap.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final latestUpdate = (incomingUpdatedAt != null &&
            incomingUpdatedAt.isAfter(latestInMemory.updatedAt))
        ? incomingUpdatedAt
        : latestInMemory.updatedAt;
    return latestInMemory.copyWith(
      items: mergedItems,
      updatedAt: latestUpdate,
    );
  }

  Future<void> _cleanupOrphanedLocalAttachments(
    String vaultId,
    Iterable<VaultItem> prevItems,
    Iterable<VaultItem> nextItems,
  ) async {
    final prevAttIds = <String>{
      for (final it in prevItems)
        for (final att in it.attachments) att.id,
    };
    if (prevAttIds.isEmpty) return;
    final nextAttIds = <String>{
      for (final it in nextItems)
        for (final att in it.attachments) att.id,
    };
    for (final orphanId in prevAttIds.difference(nextAttIds)) {
      await _deleteAttachmentBestEffort(vaultId, orphanId);
    }
  }

  Future<void> _runStartupPull(String vaultId) async {
    if (_disposed || state.phase != VaultScreenPhase.unlocked) {
      _startupPulledVaultIds.remove(vaultId);
      return;
    }
    final vault = state.unlockedVaults[vaultId];
    if (vault == null || !vault.summary.webDavEnabled) {
      return;
    }
    final lockGen = _lockGeneration;
    final dekCopy = Uint8List.fromList(vault.dek);
    try {
      final config = await _repo.keyStore.readWebDavConfig(vaultId);
      if (config == null) return;
      final cachedValidator = _repo.readWebDavSyncValidator(vaultId);
      final localPurged = _repo.readPurgedItems(vaultId);
      final lastSyncedIds = _repo.readLastSyncedItemIds(vaultId);
      final result = await _webDav.pullVaultIncremental(
        localData: vault.data,
        localHeader: vault.header,
        dek: dekCopy,
        config: config,
        attachmentStore: _repo.attachmentStore,
        cachedValidator: cachedValidator,
        localPurgedItems: localPurged,
        lastSyncedItemIds: lastSyncedIds,
      );
      if (!_isSessionValid(lockGen, vaultId)) {
        if (!_disposed) {
          _startupPulledVaultIds.remove(vaultId);
        }
        return;
      }
      if (result.remoteValidator != null) {
        _repo.saveWebDavSyncValidator(vaultId, result.remoteValidator);
      }
      if (result.mergedPurgedItems.isNotEmpty) {
        _repo.savePurgedItems(vaultId, result.mergedPurgedItems);
      }
      var effectiveHeader = vault.header;
      if (result.updatedHeader != null &&
          _headersDiffer(vault.header, result.updatedHeader!)) {
        await _repo.updateHeaderFromSync(
          vault.copyWith(dek: dekCopy),
          result.updatedHeader!,
        );
        if (!_isSessionValid(lockGen, vaultId)) {
          if (!_disposed) {
            _startupPulledVaultIds.remove(vaultId);
          }
          return;
        }
        effectiveHeader = result.updatedHeader!;
        final cur = state.unlockedVaults[vaultId];
        if (cur != null) {
          state = state.copyWith(
            unlockedVaults: Map<String, UnlockedVault>.from(state.unlockedVaults)
              ..[vaultId] = cur.copyWith(header: effectiveHeader),
          );
        }
      }
      if (result.notModified ||
          (result.downloadedItems == 0 && result.downloadedAttachments == 0)) {
        return;
      }
      _advanceHlcClockFromItems(result.mergedData.items);
      _repo.saveHlcLast(vaultId, _hlcClock.last.toString());
      final latestVault = state.unlockedVaults[vaultId] ?? vault;
      final VaultData finalData =
          !identical(latestVault.data.items, vault.data.items)
              ? _reconcileItems(
                  vault.data,
                  latestVault.data,
                  result.downloadedRemoteItems,
                  incomingUpdatedAt: result.mergedData.updatedAt,
                )
              : result.mergedData;
      final updatedSummary =
          latestVault.summary.copyWith(lastSyncedAt: result.syncedAt);
      await _repo.patchSummary(
        vaultId,
        (v) => v.copyWith(lastSyncedAt: result.syncedAt),
      );
      if (!_isSessionValid(lockGen, vaultId)) {
        if (!_disposed) {
          _startupPulledVaultIds.remove(vaultId);
        }
        return;
      }
      final updatedVault = latestVault.copyWith(
        summary: updatedSummary,
        header: effectiveHeader,
        data: finalData,
        dek: dekCopy,
      );
      final prevById = {for (final it in latestVault.data.items) it.id: it};
      final nextById = {for (final it in finalData.items) it.id: it};
      final changedItems = <VaultItem>[
        for (final it in finalData.items)
          if (!identical(prevById[it.id], it)) it,
      ];
      final removedIds = <String>[
        for (final id in prevById.keys)
          if (!nextById.containsKey(id)) id,
      ];
      if (changedItems.isNotEmpty) {
        await _repo.saveItemsBatch(updatedVault, changedItems);
      }
      if (!_isSessionValid(lockGen, vaultId)) {
        if (!_disposed) {
          _startupPulledVaultIds.remove(vaultId);
        }
        return;
      }
      if (removedIds.isNotEmpty) {
        await _repo.deleteItemsPermanently(updatedVault, removedIds);
      }
      if (!_isSessionValid(lockGen, vaultId)) {
        if (!_disposed) {
          _startupPulledVaultIds.remove(vaultId);
        }
        return;
      }
      _repo.saveLastSyncedItemIds(
        vaultId,
        finalData.items.map((i) => i.id),
      );
      await _cleanupOrphanedLocalAttachments(
        vaultId,
        latestVault.data.items,
        finalData.items,
      );
      if (!_isSessionValid(lockGen, vaultId)) {
        if (!_disposed) {
          _startupPulledVaultIds.remove(vaultId);
        }
        return;
      }
      final currentVault = state.unlockedVaults[vaultId] ?? latestVault;
      final reconciledFinalData =
          !identical(currentVault.data.items, latestVault.data.items)
              ? _reconcileItems(
                  latestVault.data,
                  currentVault.data,
                  finalData.items,
                  incomingUpdatedAt: finalData.updatedAt,
                )
              : finalData;
      final mergedSummary =
          currentVault.summary.copyWith(lastSyncedAt: result.syncedAt);
      final nextVaults = state.vaults
          .map((v) => v.id == vaultId ? mergedSummary : v)
          .toList(growable: false);
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vaultId] = currentVault.copyWith(
          summary: mergedSummary,
          header: effectiveHeader,
          data: reconciledFinalData,
        );
      final syncMsg = result.downloadedItems > 0
          ? '启动同步：已从云端拉取 ${result.downloadedItems} 项更新${result.downloadedAttachments > 0 ? '，附件 ↓${result.downloadedAttachments}' : ''}'
          : '启动同步：已从云端拉取 ${result.downloadedAttachments} 个附件';
      state = state.copyWith(
        vaults: nextVaults,
        unlockedVaults: nextMap,
        lastSyncMessage: syncMsg,
      );
      await _syncAutofillCache();
    } catch (e) {
      _startupPulledVaultIds.remove(vaultId);
      AppDiagnostics.record(
        'webdav.startup_pull',
        'Startup cloud pull failed',
        error: e,
      );
    } finally {
      VaultCrypto.zeroize(dekCopy);
    }
  }

  Future<WebDavSyncResult> _executeSyncVaultWithWebDav(String vaultId) async {
    final activePull = _activeStartupPullFutures[vaultId];
    if (activePull != null) {
      await activePull.catchError((Object _) {});
    }
    final vault = state.unlockedVaults[vaultId];
    if (vault == null) {
      throw WebDavSyncException('保险库已锁定，无法同步');
    }
    final config = await _repo.keyStore.readWebDavConfig(vaultId);
    if (config == null) {
      throw WebDavSyncException('尚未配置 WebDAV 服务器');
    }
    final lockGen = _lockGeneration;
    final dekCopy = Uint8List.fromList(vault.dek);
    try {
      final localPurged = _repo.readPurgedItems(vaultId);
      final lastSyncedIds = _repo.readLastSyncedItemIds(vaultId);
      final result = await _webDav.syncVaultIncremental(
        localData: vault.data,
        header: vault.header,
        dek: dekCopy,
        config: config,
        attachmentStore: _repo.attachmentStore,
        localPurgedItems: localPurged,
        lastSyncedItemIds: lastSyncedIds,
      );
      if (!_isSessionValid(lockGen, vaultId)) {
        throw WebDavSyncException('同步期间保险库已锁定，已取消写入本地');
      }
      _advanceHlcClockFromItems(result.mergedData.items);
      _repo.saveHlcLast(vaultId, _hlcClock.last.toString());
      final latestVault = state.unlockedVaults[vaultId] ?? vault;
      final VaultData finalData =
          !identical(latestVault.data.items, vault.data.items)
              ? _reconcileItems(
                  vault.data,
                  latestVault.data,
                  result.mergedData.items,
                  incomingUpdatedAt: result.mergedData.updatedAt,
                )
              : result.mergedData;
      final updatedSummary =
          latestVault.summary.copyWith(lastSyncedAt: result.syncedAt);
      await _repo.patchSummary(
        vaultId,
        (v) => v.copyWith(lastSyncedAt: result.syncedAt),
      );
      if (!_isSessionValid(lockGen, vaultId)) {
        throw WebDavSyncException('同步期间保险库已锁定');
      }

      final updatedVault = latestVault.copyWith(
        summary: updatedSummary,
        data: finalData,
        dek: dekCopy,
      );
      final prevById = {for (final it in latestVault.data.items) it.id: it};
      final nextById = {for (final it in finalData.items) it.id: it};
      final changedItems = <VaultItem>[
        for (final it in finalData.items)
          if (!identical(prevById[it.id], it)) it,
      ];
      final removedIds = <String>[
        for (final id in prevById.keys)
          if (!nextById.containsKey(id)) id,
      ];
      if (changedItems.isNotEmpty) {
        await _repo.saveItemsBatch(updatedVault, changedItems);
      }
      if (!_isSessionValid(lockGen, vaultId)) {
        throw WebDavSyncException('同步期间保险库已锁定');
      }
      if (removedIds.isNotEmpty) {
        await _repo.deleteItemsPermanently(updatedVault, removedIds);
      }
      if (!_isSessionValid(lockGen, vaultId)) {
        throw WebDavSyncException('同步期间保险库已锁定');
      }
      if (result.mergedPurgedItems.isNotEmpty) {
        _repo.savePurgedItems(vaultId, result.mergedPurgedItems);
      }
      _repo.saveLastSyncedItemIds(
        vaultId,
        finalData.items.map((i) => i.id),
      );
      await _cleanupOrphanedLocalAttachments(
        vaultId,
        latestVault.data.items,
        finalData.items,
      );
      var effectiveHeader = latestVault.header;
      if (result.updatedHeader != null &&
          _headersDiffer(latestVault.header, result.updatedHeader!)) {
        await _repo.updateHeaderFromSync(updatedVault, result.updatedHeader!);
        effectiveHeader = result.updatedHeader!;
      }
      if (!_isSessionValid(lockGen, vaultId)) {
        throw WebDavSyncException('同步期间保险库已锁定');
      }
      _startupPulledVaultIds.add(vaultId);
      if (result.remoteValidator != null) {
        _repo.saveWebDavSyncValidator(vaultId, result.remoteValidator);
      } else if (result.uploadedItems > 0 ||
          result.uploadedAttachments > 0 ||
          !result.incrementalUsed) {
        _repo.saveWebDavSyncValidator(vaultId, null);
      }
      final currentAfterWrite = state.unlockedVaults[vaultId] ?? latestVault;
      final reconciledFinalData =
          !identical(currentAfterWrite.data.items, latestVault.data.items)
              ? _reconcileItems(
                  latestVault.data,
                  currentAfterWrite.data,
                  finalData.items,
                  incomingUpdatedAt: finalData.updatedAt,
                )
              : finalData;
      final mergedSummary =
          currentAfterWrite.summary.copyWith(lastSyncedAt: result.syncedAt);
      final nextVaults = state.vaults
          .map((v) => v.id == vaultId ? mergedSummary : v)
          .toList(growable: false);
      final nextMap = Map<String, UnlockedVault>.from(state.unlockedVaults)
        ..[vaultId] = currentAfterWrite.copyWith(
          summary: mergedSummary,
          header: effectiveHeader,
          data: reconciledFinalData,
        );
      final attSuffix =
          (result.downloadedAttachments > 0 || result.uploadedAttachments > 0)
              ? '，附件 ↓${result.downloadedAttachments}/↑${result.uploadedAttachments}'
              : '';
      state = state.copyWith(
        vaults: nextVaults,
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

  static bool _headersDiffer(VaultHeader a, VaultHeader b) =>
      a.wrappedDek.ciphertextBase64 != b.wrappedDek.ciphertextBase64 ||
      a.vaultName != b.vaultName ||
      a.updatedAt != b.updatedAt ||
      a.kdfParams.saltBase64 != b.kdfParams.saltBase64 ||
      a.kdfParams.iterations != b.kdfParams.iterations ||
      a.kdfParams.memoryKiB != b.kdfParams.memoryKiB ||
      a.kdfParams.parallelism != b.kdfParams.parallelism;

  void _seedHlcClockForVault(String vaultId, List<VaultItem> items) {
    _hlcClock.seedFromRaw(_repo.readHlcLast(vaultId));
    for (final raw in _repo.readPurgedItems(vaultId).values) {
      _hlcClock.seedFromRaw(raw);
    }
    for (final item in items) {
      _hlcClock.seedFromRaw(item.itemHlc);
      for (final raw in item.fieldHlcs.values) {
        _hlcClock.seedFromRaw(raw);
      }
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

  Future<Map<String, File>> collectEncryptedAttachmentFilesForBackup(
    UnlockedVault vault,
  ) async {
    final result = <String, File>{};
    for (final item in vault.data.items) {
      for (final att in item.attachments) {
        if (result.containsKey(att.id)) continue;
        final file = await _repo.attachmentStore.attachmentFile(
          vault.summary.id,
          att.id,
        );
        if (await file.exists()) {
          result[att.id] = file;
        } else if (!item.isDeleted) {
          throw VaultDecryptionException('附件文件缺失，无法完整备份: ${att.fileName}');
        }
      }
    }
    return result;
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
        } else if (!item.isDeleted) {
          throw VaultDecryptionException('附件文件缺失，无法完整备份: ${att.fileName}');
        }
      }
    }
    return result;
  }

  Future<void> importEncryptedVaultFile(
    String filePath,
    String password,
  ) async {
    final lockGen = _lockGeneration;
    final imported = await _repo.importEncryptedBackupFromFile(
      backupFile: File(filePath),
      masterPassword: password,
    );
    if (_disposed || _lockGeneration != lockGen) {
      _discardUnlockedVault(imported);
      return;
    }
    _seedHlcClockForVault(imported.summary.id, imported.data.items);
    _repo.saveHlcLast(imported.summary.id, _hlcClock.last.toString());
    await _bootSession.markMasterPasswordUnlocked(imported.summary.id);
    final vaults = await _repo.listVaults();
    if (_disposed || _lockGeneration != lockGen) {
      _discardUnlockedVault(imported);
      return;
    }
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
    final lockGen = _lockGeneration;
    final vaultId = vault.summary.id;
    final result = await Isolate.run(
      () => VaultImportExportService.importAuto(
        content,
        vaultId: vaultId,
        fileExtension: fileExtension,
      ),
    );
    if (result.items.isEmpty) return result;
    if (!_isSessionValid(lockGen, vaultId)) {
      return const VaultImportResult(
        items: [],
        detectedFormat: '已锁定',
      );
    }
    final currentVault = state.unlockedVaults[vaultId] ?? vault;

    final now = DateTime.now().toUtc();
    final stampedItems = result.items
        .map(
          (i) => HlcMergeEngine.stampItemChanges(
            next: i.copyWith(updatedAt: now),
            hlc: _hlcClock.now(wallClock: now),
          ),
        )
        .toList();

    final nextVault = currentVault.copyWith(
      data: currentVault.data.copyWith(
        items: [...stampedItems, ...currentVault.data.items],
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
        final clearSec = ref.read(settingsProvider).clipboardClearSeconds;
        final effectiveSec = clearSec > 0 ? clearSec : 30;
        final code = await TotpService.generateCode(cfg);
        final nativeScheduled = await PlatformBridge.copySensitiveToClipboard(
          code,
          clearAfterSeconds: effectiveSec,
        );
        if (!nativeScheduled) {
          _lastCopiedSensitiveValue = code;
          _clipboardNativeClearScheduled = false;
          _clipboardClearTimer?.cancel();
          _clipboardClearTimer = Timer(
            Duration(seconds: effectiveSec),
            _handleClipboardExpired,
          );
        }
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

enum UpdateCheckStatus { idle, checking, upToDate, updateAvailable, error }

class UpdateCheckState {
  const UpdateCheckState({
    this.status = UpdateCheckStatus.idle,
    this.result,
    this.errorKind,
    this.errorStatusCode,
    this.checkedAt,
  });

  final UpdateCheckStatus status;
  final UpdateCheckResult? result;
  final UpdateCheckErrorKind? errorKind;
  final int? errorStatusCode;
  final DateTime? checkedAt;

  bool get isChecking => status == UpdateCheckStatus.checking;
  bool get hasUpdate =>
      status == UpdateCheckStatus.updateAvailable && result?.hasUpdate == true;

  UpdateCheckState copyWith({
    UpdateCheckStatus? status,
    UpdateCheckResult? result,
    bool clearResult = false,
    UpdateCheckErrorKind? errorKind,
    bool clearErrorKind = false,
    int? errorStatusCode,
    bool clearErrorStatusCode = false,
    DateTime? checkedAt,
  }) {
    return UpdateCheckState(
      status: status ?? this.status,
      result: clearResult ? null : (result ?? this.result),
      errorKind: clearErrorKind ? null : (errorKind ?? this.errorKind),
      errorStatusCode: clearErrorStatusCode
          ? null
          : (errorStatusCode ?? this.errorStatusCode),
      checkedAt: checkedAt ?? this.checkedAt,
    );
  }
}

final updateCheckServiceProvider = Provider<UpdateCheckService>((ref) {
  final service = UpdateCheckService();
  ref.onDispose(service.close);
  return service;
});

class UpdateCheckNotifier extends Notifier<UpdateCheckState> {
  bool _disposed = false;
  Future<UpdateCheckState>? _inFlight;

  @override
  UpdateCheckState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
    });
    return const UpdateCheckState();
  }

  Future<UpdateCheckState> checkForUpdates() {
    if (_disposed) return Future.value(const UpdateCheckState());
    final existing = _inFlight;
    if (existing != null) return existing;

    final future = _runCheck();
    _inFlight = future;
    return future;
  }

  Future<UpdateCheckState> _runCheck() async {
    final previousResult = _disposed ? null : state.result;
    if (!_disposed) {
      state = state.copyWith(
        status: UpdateCheckStatus.checking,
        clearErrorKind: true,
        clearErrorStatusCode: true,
      );
    }

    UpdateCheckState nextState;
    try {
      final result = await ref.read(updateCheckServiceProvider).checkForUpdates();
      nextState = UpdateCheckState(
        status: result.hasUpdate
            ? UpdateCheckStatus.updateAvailable
            : UpdateCheckStatus.upToDate,
        result: result,
        checkedAt: DateTime.now(),
      );
    } on UpdateCheckException catch (e) {
      nextState = UpdateCheckState(
        status: UpdateCheckStatus.error,
        result: previousResult,
        errorKind: e.kind,
        errorStatusCode: e.statusCode,
        checkedAt: DateTime.now(),
      );
    } catch (e) {
      AppDiagnostics.record(
        'update.check',
        'Unexpected error during update check',
        error: e,
        level: AppDiagnosticLevel.warning,
      );
      nextState = UpdateCheckState(
        status: UpdateCheckStatus.error,
        result: previousResult,
        errorKind: UpdateCheckErrorKind.network,
        checkedAt: DateTime.now(),
      );
    } finally {
      _inFlight = null;
    }

    if (!_disposed) {
      state = nextState;
    }
    return nextState;
  }
}

final updateCheckProvider =
    NotifierProvider<UpdateCheckNotifier, UpdateCheckState>(
  UpdateCheckNotifier.new,
);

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
