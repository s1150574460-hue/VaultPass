// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => '取消';

  @override
  String get actionConfirm => '确定';

  @override
  String get actionSave => '保存';

  @override
  String get actionSaving => '保存中...';

  @override
  String get actionClose => '关闭';

  @override
  String get actionDelete => '删除';

  @override
  String get actionCreate => '创建';

  @override
  String get actionEdit => '编辑';

  @override
  String get actionCopy => '复制';

  @override
  String get actionGotIt => '知道了';

  @override
  String get actionNewItem => '新项目';

  @override
  String get actionFill => '填充';

  @override
  String get actionSearch => '搜索';

  @override
  String get actionAll => '全部';

  @override
  String get actionPopular => '热门';

  @override
  String get actionClear => '清空';

  @override
  String get trayShowMainWindow => '打开 VaultPass 主窗口';

  @override
  String get trayFloatingAssistant => '悬浮快捷助手 (Ctrl+Alt+V)';

  @override
  String get trayLockNow => '立即锁定保险库';

  @override
  String get trayExitApp => '退出 VaultPass';

  @override
  String get browserPairingTitle => '浏览器扩展安全配对请求';

  @override
  String browserPairingClient(String clientName) {
    return '客户端：$clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return '来源：$origin';
  }

  @override
  String get browserPairingInstruction =>
      '请在浏览器扩展弹窗中输入以下 6 位动态配对码，完成 X25519 密钥交换：';

  @override
  String browserPairingAttempts(int attempts) {
    return '剩余可尝试次数：$attempts（2 分钟内有效）';
  }

  @override
  String get browserPairingReject => '拒绝 / 取消配对';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsTitleSync => '设置与同步';

  @override
  String get settingsCloseTooltip => '关闭设置';

  @override
  String get settingsSectionSecurity => '安全与自动填充';

  @override
  String get settingsSectionVaults => '保险库管理';

  @override
  String get settingsSectionBrowserIpc => '浏览器扩展与安全 IPC';

  @override
  String get settingsSectionBackup => '备份与迁移';

  @override
  String get settingsSectionAppearance => '外观与关于';

  @override
  String get settingsSwitchOn => '开启';

  @override
  String get settingsSwitchOff => '关闭';

  @override
  String get settingsGroupDesktopRuntime => '桌面与运行';

  @override
  String get settingsGroupSecurityLock => '安全与锁定';

  @override
  String get settingsGroupAppearanceTools => '外观与工具';

  @override
  String get settingsGroupAbout => '关于';

  @override
  String get settingsAndroidAutofillTitle => 'Android 系统自动填充服务';

  @override
  String get settingsAndroidAutofillEnabled => '已启用';

  @override
  String get settingsAndroidAutofillDisabled => '未启用（点击前往系统开启）';

  @override
  String get settingsAndroidAutofillRefresh => '刷新状态';

  @override
  String get settingsAndroidAutofillGoEnable => '去开启';

  @override
  String get settingsLaunchAtStartup => '开机自启动';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      '登录 Windows 时自动在后台托盘启动 VaultPass';

  @override
  String get settingsLaunchAtStartupFailed => '设置开机自启动失败，请检查系统权限或安全软件拦截';

  @override
  String get settingsMinimizeToTray => '关闭窗口时最小化到系统托盘';

  @override
  String get settingsMinimizeToTraySubtitle =>
      '保持后台托盘驻留，可通过托盘图标或 Ctrl+Alt+V 随时唤起';

  @override
  String get settingsGlobalHotkey => '全局快捷键唤起悬浮助手 (Ctrl+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      '任意桌面应用中按下 Ctrl+Alt+V 快速搜索并复制账号、密码与 2FA';

  @override
  String get settingsGlobalHotkeyFailed => '全局快捷键 Ctrl+Alt+V 注册失败，可能已被其他软件占用';

  @override
  String get settingsOpenFloatingAssistant => '打开桌面悬浮快捷助手';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      '切换为置顶紧凑小窗模式（Esc 可快速隐藏回托盘）';

  @override
  String get settingsLockOnSystemLock => '系统锁屏或休眠时自动锁定';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      '按下 Win+L 锁屏、切换桌面或系统进入睡眠/休眠时立即锁定保险库';

  @override
  String get settingsFlagSecureAndroid => '禁止截屏与最近任务预览';

  @override
  String get settingsFlagSecureWindows => '禁止截屏与屏幕录制保护';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      '开启 Android FLAG_SECURE 保护敏感界面';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      '启用 Windows 窗口防捕获保护（使用远程桌面/虚拟显示器时请保持关闭，否则窗口不可见）';

  @override
  String get settingsRequireMasterOnStart => '每次启动应用先验证主密码';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      '重新打开软件时禁止直接使用 PIN / 生物识别解锁（系统重启后始终强制主密码）';

  @override
  String get settingsAutoLockTitle => '无操作自动锁定';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get settingsNever => '从不';

  @override
  String get settingsClipboardClearTitle => '剪贴板自动清除';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds 秒';
  }

  @override
  String settingsCurrentVault(String name) {
    return '当前保险库 ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return '全部保险库管理 ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle => 'Windows Hello 快捷解锁（含设备 PIN）';

  @override
  String get settingsBiometricMobileTitle => '指纹 / 面容解锁';

  @override
  String get settingsBackingDisabledAndroid =>
      '开启后将通过 Keystore + 生物识别芯片强绑定密钥（重启后强制主密码）';

  @override
  String get settingsBackingDisabledDesktop =>
      '开启后将通过 TPM / CNG 不可导出密钥封存解锁凭据（重启后强制主密码）';

  @override
  String get settingsBackingStrongbox => 'StrongBox 独立安全芯片绑定（重启系统后仍强制主密码）';

  @override
  String get settingsBackingTee => 'Android TEE 硬件密钥库绑定（重启系统后仍强制主密码）';

  @override
  String get settingsBackingTpmCng => 'Windows TPM 2.0 硬件密钥绑定（重启系统后仍强制主密码）';

  @override
  String get settingsBackingSoftwareCng =>
      'Windows CNG 不可导出密钥保护（设备无可用 TPM；重启后强制主密码）';

  @override
  String get settingsBackingLegacy => '旧版兼容模式（建议关闭并重新开启以升级硬件加密绑定）';

  @override
  String get settingsBackingDefault => '重启系统后始终强制验证主密码';

  @override
  String get settingsQuickPinTitle => 'PIN 码快捷解锁';

  @override
  String get settingsQuickPinEnabledSubtitle => '已启用（自动锁定后打开应用时可直接输入 PIN 码解锁）';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      '设置 4–16 位应用内 PIN 码，自动锁定后无需系统弹窗直接输入解锁';

  @override
  String get settingsQuickPinDisabledToast => '已关闭快捷 PIN 码解锁';

  @override
  String get settingsQuickPinChange => '修改快捷 PIN 码';

  @override
  String get settingsQuickPinSetupTitle => '设置快捷 PIN 码';

  @override
  String get settingsQuickPinChangeTitle => '修改快捷 PIN 码';

  @override
  String get settingsQuickPinInputLabel => '输入新 PIN 码（4–16 位）';

  @override
  String get settingsQuickPinConfirmLabel => '确认 PIN 码';

  @override
  String get settingsQuickPinLengthError => 'PIN 码长度需为 4 至 16 位且不能全为空白';

  @override
  String get settingsQuickPinMismatchError => '两次输入的 PIN 码不一致';

  @override
  String get settingsQuickPinSavedToast => '快捷 PIN 码已保存';

  @override
  String get settingsChangeMasterPassword => '修改主密码';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return '修改「$name」主密码';
  }

  @override
  String get settingsCurrentMasterPassword => '当前主密码';

  @override
  String get settingsNewMasterPassword => '新主密码（至少 8 位）';

  @override
  String get settingsConfirmNewMasterPassword => '确认新主密码';

  @override
  String get settingsConfirmChange => '确认修改';

  @override
  String get settingsNewPasswordMismatchError => '新密码需至少 8 位且两次输入一致';

  @override
  String get settingsMasterPasswordUpdated => '主密码已更新';

  @override
  String get settingsWebDavConfig => 'WebDAV 云同步配置';

  @override
  String get settingsWebDavNeverSynced => '尚未同步';

  @override
  String settingsWebDavLastSynced(String time) {
    return '上次同步: $time';
  }

  @override
  String get settingsSyncNow => '立即同步此保险库';

  @override
  String get settingsSyncIncrementalDone => '增量同步完成';

  @override
  String get settingsSyncDone => '同步完成';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return '，附件 ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix：下载 $downloaded 项，上传 $uploaded 项$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return '同步失败: $error';
  }

  @override
  String get settingsCreateVaultMulti => '创建新保险库（多库隔离）';

  @override
  String get settingsCreateVaultTitle => '新建保险库';

  @override
  String get settingsCreateVaultNameHint => '保险库名称（如：工作、家庭）';

  @override
  String get settingsMasterPwdMin8 => '主密码（至少 8 位）';

  @override
  String get settingsMasterPwdMin8Error => '主密码至少需要 8 位字符';

  @override
  String get settingsRestoreFromWebDav => '从 WebDAV 发现并恢复保险库';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return '已解锁 ($count 项)';
  }

  @override
  String get settingsVaultLockedStatus => '已锁定';

  @override
  String get settingsVaultUnlockTooltip => '解锁保险库';

  @override
  String get settingsVaultSetPrimaryTooltip => '切换为主视图';

  @override
  String get settingsVaultRenameTooltip => '重命名';

  @override
  String get settingsVaultDeleteTooltip => '删除保险库';

  @override
  String get settingsRenameVaultTitle => '重命名保险库';

  @override
  String get settingsRenameVaultLabel => '新保险库名称';

  @override
  String get settingsVaultNameEmptyError => '保险库名称不能为空';

  @override
  String settingsVaultRenamedToast(String name) {
    return '已重命名为「$name」';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return '删除保险库「$name」';
  }

  @override
  String get settingsDeleteVaultWarning =>
      '此操作将永久删除本设备上的 .vpx 保险库文件与本地生物识别/WebDAV 凭据且无法恢复（若此前同步至 WebDAV，云端副本不会被删除）。';

  @override
  String get settingsDeleteVaultEnterPwd => '输入主密码确认删除';

  @override
  String get settingsDeleteVaultEnterPwdRequired => '请输入主密码以确认删除';

  @override
  String get settingsDeleteVaultVerifyFailed => '主密码验证失败';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return '输入「$name」确认删除';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return '请准确输入保险库名称「$name」';
  }

  @override
  String get settingsDeleteVaultVerifying => '验证中...';

  @override
  String get settingsDeleteVaultConfirm => '确认删除';

  @override
  String settingsVaultDeletedToast(String name) {
    return '已删除保险库「$name」';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle => '配置 Chrome / Edge / Firefox 扩展通信';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM 已就绪';

  @override
  String get settingsNmhMissing => '未检测到 vaultpass-nmh.exe（请构建后注册）';

  @override
  String get settingsNmhButton => '注册 Host';

  @override
  String get settingsNmhDialogTitle => '注册浏览器 Native Messaging Host';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox 扩展 (vaultpass@vaultpass.app) 将自动注册，无需额外 ID；\n• Chrome / Edge 请在扩展管理页面加载 browser_extension 目录后，复制 32 位扩展 ID 填入下方（可逗号分隔多个）。';

  @override
  String get settingsNmhDialogFieldLabel => 'Chrome / Edge 扩展 ID（32 位字母，可选）';

  @override
  String get settingsNmhDialogFieldHint =>
      '例如：abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => '写入配置并注册';

  @override
  String get settingsPairedBrowsersGroup => '已配对浏览器';

  @override
  String get settingsNoPairedBrowsers => '暂无已配对浏览器';

  @override
  String get settingsNoPairedBrowsersSubtitle => '在浏览器扩展点击连接时，将弹出 6 位配对码进行首次绑定';

  @override
  String get settingsRevokeAuth => '撤销授权';

  @override
  String get settingsImportExportGroup => '导入与导出';

  @override
  String get settingsImportPasswords => '导入密码文件（CSV / JSON / TXT）';

  @override
  String get settingsImportPasswordsSubtitle =>
      '支持 Enpass、Chrome、Bitwarden 及 VaultPass 导出文件';

  @override
  String get settingsExportPasswords => '导出密码（选择文件格式）';

  @override
  String get settingsExportPasswordsSubtitle =>
      '支持 .vpx 加密备份与 .json / .csv / .txt（需验证主密码）';

  @override
  String get settingsThemeTitle => '界面主题';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsAccentTitle => '主题强调色';

  @override
  String get settingsAccentBlue => '深海蓝';

  @override
  String get settingsAccentIndigo => '极光靛';

  @override
  String get settingsAccentEmerald => '翡翠绿';

  @override
  String get settingsAccentTeal => '曜石青';

  @override
  String get settingsLanguage => '界面语言';

  @override
  String get settingsLanguageSubtitle => '切换应用显示语言，立即生效';

  @override
  String get languageFollowSystem => '跟随系统';

  @override
  String get settingsPasswordGeneratorTitle => '强密码生成器';

  @override
  String get settingsPasswordGeneratorSubtitle => '随机高熵密码与易记短语生成';

  @override
  String get settingsAboutTitle => 'VaultPass 跨平台密码管理器';

  @override
  String get settingsAboutEngineNative => 'Rust 原生加密引擎 (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart => 'Dart 兼容加密引擎';

  @override
  String get categoryLogin => '登录';

  @override
  String get categoryCreditCard => '信用卡';

  @override
  String get categoryIdentity => '身份';

  @override
  String get categorySecureNote => '备注';

  @override
  String get categoryPassword => '密码';

  @override
  String get categoryBankAccount => '财务';

  @override
  String get categoryLicense => '许可证';

  @override
  String get categoryPassport => '旅游 / 护照';

  @override
  String get categoryComputer => '电脑';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get categoryMisc => '杂项';

  @override
  String get categoryPasskey => '密钥';

  @override
  String get auditStrongLabel => '非常好';

  @override
  String get auditStrongDesc => '高强度且无重复与老化风险的密码';

  @override
  String get auditBreachedLabel => '已外泄';

  @override
  String get auditBreachedDesc => '在已知公开数据泄露库中出现过的密码';

  @override
  String get auditWeakLabel => '弱';

  @override
  String get auditWeakDesc => '长度不足 10 位或熵值过低的密码';

  @override
  String get auditSimilarLabel => '相似';

  @override
  String get auditSimilarDesc => '与其他条目重复或高度相似的密码';

  @override
  String get auditOldLabel => '长期未换';

  @override
  String get auditOldDesc => '超过 180 天未更换的密码';

  @override
  String get auditMissing2faLabel => '缺失 2FA';

  @override
  String get auditMissing2faDesc => '尚未绑定动态验证码的登录项';

  @override
  String get auditExpiringLabel => '已过期';

  @override
  String get auditExpiringDesc => '60 天内到期或已过期的银行卡与证件';

  @override
  String get sortTitle => '头衔';

  @override
  String get sortChineseFirstChar => '中文首字';

  @override
  String get sortUpdatedAt => '更新时间';

  @override
  String get sortCreatedAt => '创建时间';

  @override
  String get browseAllItems => '全部项目';

  @override
  String get browseFavorites => '收藏夹';

  @override
  String get browseCategory => '类别';

  @override
  String get browseAudit => '安全审计';

  @override
  String get sidebarOther => '其他';

  @override
  String get sidebarTotp => '一次性代码';

  @override
  String get sidebarAttachments => '附件';

  @override
  String get sidebarArchived => '已归档';

  @override
  String get sidebarTrash => '已丢弃';

  @override
  String get sidebarHome => '主页';

  @override
  String get sidebarCategories => '类别';

  @override
  String get sidebarTags => '标签';

  @override
  String get sidebarNoTags => '暂无标签';

  @override
  String get sidebarAudit => '审计';

  @override
  String get sidebarSwitchVaultTooltip => '切换或解锁保险库';

  @override
  String get sidebarAllUnlockedVaults => '全部已解锁保险库';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name（已锁定）';
  }

  @override
  String get sidebarNewVault => '新建保险库';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return '全部已解锁 ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => '主保险库';

  @override
  String get sidebarLocalOffline => '本地离线';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return '解锁「$name」';
  }

  @override
  String get sidebarPinWrong => 'PIN 码错误';

  @override
  String get sidebarMasterWrong => '主密码错误';

  @override
  String get sidebarQuickUnlockFailed => '快捷解锁未通过';

  @override
  String get sidebarSwitchToMaster => '改用主密码解锁';

  @override
  String get sidebarSwitchToPin => '改用快捷 PIN 码解锁';

  @override
  String get sidebarUnlockWithWindowsHello => 'Windows Hello 解锁';

  @override
  String get sidebarUnlockWithBiometric => '生物识别解锁';

  @override
  String get sidebarUnlocking => '解锁中...';

  @override
  String get sidebarUnlock => '解锁';

  @override
  String get labelPinCode => 'PIN 码';

  @override
  String get labelMasterPassword => '主密码';

  @override
  String get tooltipShowContent => '显示内容';

  @override
  String get tooltipHideContent => '隐藏内容';

  @override
  String get unlockUseMasterPassword => '使用主密码解锁';

  @override
  String get unlockUsePin => '使用 PIN 码解锁';

  @override
  String get unlockWithWindowsHello => '使用 Windows Hello 解锁';

  @override
  String get unlockWithFingerprintOrFace => '使用指纹 / 面容解锁';

  @override
  String get unlockBiometricGeneric => '生物识别解锁';

  @override
  String get unlockRestoreFromWebDav => '从 WebDAV 恢复其他保险库';

  @override
  String unlockPendingAutofillBanner(String target) {
    return '正在为 $target 自动填充凭据';
  }

  @override
  String get unlockSwitchVaultTooltip => '切换保险库';

  @override
  String get unlockBlockLoadingSettings => '正在加载安全设置...';

  @override
  String get unlockBlockOsRebooted => '检测到系统已重启，为保障安全请先输入主密码解锁';

  @override
  String get unlockBlockAppRestarted => '应用重新启动后，为保障安全请先输入主密码解锁';

  @override
  String get onboardingDefaultVaultName => '个人保险库';

  @override
  String get onboardingSubtitle => '离线优先 · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro => '你的所有密码均在本地加密存储，不依赖中心服务器。请设置主密码——忘记主密码将无法恢复数据。';

  @override
  String get onboardingVaultNameLabel => '保险库名称';

  @override
  String get onboardingMasterPwdLabel => '设置主密码';

  @override
  String get onboardingConfirmPwdLabel => '确认主密码';

  @override
  String get onboardingPwdTooShort => '主密码建议至少 8 个字符';

  @override
  String get onboardingPwdMismatch => '两次输入的主密码不一致';

  @override
  String get onboardingEnableWinHello => '启用 Windows Hello 快捷解锁（可选）';

  @override
  String get onboardingEnableBiometric => '启用指纹 / 面容快速解锁';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      '可能允许系统 PIN 解锁；重启电脑或重启软件后仍强制要求主密码';

  @override
  String get onboardingEnableBiometricSubtitle =>
      '使用系统安全硬件密钥库保管解锁凭据（重启设备后仍需先验证主密码）';

  @override
  String get onboardingCreatingBtn => '正在派生密钥...';

  @override
  String get onboardingCreateBtn => '创建保险库并开始';

  @override
  String get onboardingRestoreVpxBtn => '从 .vpx 加密备份恢复';

  @override
  String get onboardingRestoreWebDavBtn => '从 WebDAV 云端恢复';

  @override
  String get onboardingPickVpxTitle => '选择 .vpx 加密备份文件';

  @override
  String get onboardingBackupPwdDialogTitle => '输入备份主密码';

  @override
  String get onboardingBackupPwdHint => '输入该 .vpx 保险库的主密码';

  @override
  String get onboardingRestoreAction => '恢复';

  @override
  String onboardingRestoreFailed(String error) {
    return '恢复失败: $error';
  }

  @override
  String get menuFile => '文件';

  @override
  String get menuFileNewVault => '新建保险库...';

  @override
  String get menuFileImport => '导入密码文件 (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => '导出密码...';

  @override
  String get menuFileLockNow => '立即锁定';

  @override
  String get menuView => '查看';

  @override
  String get menuViewLight => '浅色模式';

  @override
  String get menuViewDark => '深色模式';

  @override
  String get menuViewSystemTheme => '跟随系统主题';

  @override
  String get menuViewSortTitle => '按头衔排序';

  @override
  String get menuViewSortChinese => '按中文首字排序';

  @override
  String get menuViewSortUpdated => '按更新时间排序';

  @override
  String get menuViewSortCreated => '按创建时间排序';

  @override
  String get menuViewShowItemCount => '显示项目计数';

  @override
  String get menuViewHideSensitive => '隐藏敏感';

  @override
  String get menuViewCategories => '类别';

  @override
  String get menuViewTags => '标签';

  @override
  String get menuViewAuditInSidebar => '在侧栏审计';

  @override
  String get menuViewShowOldPasswords => '显示旧密码';

  @override
  String get menuViewOthers => '其他';

  @override
  String get menuViewPrevGroup => '上一组';

  @override
  String get menuViewNextGroup => '下一组';

  @override
  String get menuItem => '项目';

  @override
  String get menuItemDuplicate => '复制';

  @override
  String get menuItemArchive => '归档';

  @override
  String get menuItemUnarchive => '取消归档';

  @override
  String get menuItemTrash => '移到垃圾桶';

  @override
  String get menuItemCopyUsername => '复制用户名';

  @override
  String get menuItemCopyEmail => '复制电子邮件';

  @override
  String get menuItemCopyPassword => '复制密码';

  @override
  String get menuItemShowPassword => '显示密码';

  @override
  String get menuItemHidePassword => '隐藏密码';

  @override
  String get menuItemCopyUrl => '复制 URL';

  @override
  String get menuItemCopyOtp => '复制 OTP';

  @override
  String get menuItemLaunchUrl => '启动 URL';

  @override
  String get menuItemChangeCategory => '更改类别';

  @override
  String get menuItemAddToVault => '添加到保险库';

  @override
  String get menuTools => '工具';

  @override
  String get menuToolsBreachCheck => '联网泄露检测 (k-匿名)';

  @override
  String get menuHelp => '帮助';

  @override
  String get menuHelpAbout => '关于 VaultPass';

  @override
  String get homeCreateVaultHint => '保险库名称（如：工作）';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• 离线优先跨平台密码管理器（Argon2id + AES-256-GCM · $engine）\n• 支持多保险库隔离、TOTP 2FA、$templateCount 套热门登录模板、WebDAV 端到端加密同步与 k-匿名泄露检测。';
  }

  @override
  String get homeAboutEngineNative => 'Rust 原生加密引擎';

  @override
  String get homeAboutEngineDart => 'Dart 兼容加密引擎';

  @override
  String get homeSaveCredUnknownApp => '未知应用';

  @override
  String get homeSaveCredUpdateTitle => '更新或保存凭据';

  @override
  String get homeSaveCredNewTitle => '保存新凭据到 VaultPass';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return '（账号：$username）';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return '检测到来自「$target」的登录凭据$account。\n\n本地已存在条目「$existingTitle」，是否更新其密码或另存为新条目？';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return '检测到来自「$target」的登录凭据$account。\n\n是否将其保存到当前保险库？';
  }

  @override
  String get homeSaveCredIgnore => '忽略';

  @override
  String get homeSaveCredSaveNew => '另存为新条目';

  @override
  String get homeSaveCredUpdateBtn => '更新密码';

  @override
  String get homeSaveCredSaveBtn => '去保存';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return '已更新「$title」的密码';
  }

  @override
  String get homeToolbarGeneratePwd => '生成密码';

  @override
  String get homeToolbarLockTooltip => '立即锁定';

  @override
  String get homeToolbarNavTooltip => '打开导航栏';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return '已将「$title」的类别更改为「$category」';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count 个项目';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return '已将「$title」添加到保险库「$vaultName」';
  }

  @override
  String homeDuplicatedToast(String title) {
    return '已复制项目「$title」';
  }

  @override
  String homeUnarchivedToast(String title) {
    return '已取消归档「$title」';
  }

  @override
  String homeArchivedToast(String title) {
    return '已归档「$title」';
  }

  @override
  String homeTrashedToast(String title) {
    return '已将「$title」移到垃圾桶';
  }

  @override
  String get homeInvalidUrlToast => '无法打开无效网址';

  @override
  String get homeTabItems => '项目';

  @override
  String get homeTabTotp => '验证码';

  @override
  String homeClipboardBanner(int seconds) {
    return '剪贴板敏感数据将在 $seconds 秒后自动清空';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return '已复制「$label」（$seconds 秒后自动清除）';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return '已复制「$label」';
  }

  @override
  String get dashboardBadge => 'VaultPass 离线加密版';

  @override
  String get dashboardSecurityScore => '安全分数';

  @override
  String get dashboardScoreExcellent => '优';

  @override
  String get dashboardScoreGood => '良';

  @override
  String get dashboardScoreFair => '中';

  @override
  String get dashboardScoreLow => '低';

  @override
  String get dashboardScoreExplainLink => '这个分数是什么意思?';

  @override
  String get dashboardScoreDialogTitle => '安全分数计算说明';

  @override
  String get dashboardScoreDialogBody =>
      '安全分数基于所有活跃密码条目的综合安全性计算：\n\n• 弱密码、重复或高度相似密码、超过 180 天未更新密码以及未启用两步验证 (2FA) 都会降低分数。\n• 点击「已外泄」卡片可按需通过 HaveIBeenPwned k-匿名协议在线检测密码是否出现在公开数据泄露库中（仅发送 SHA-1 哈希前 5 位前缀，明文密码与完整哈希永不离开本地设备）。';

  @override
  String get dashboardTotalItems => '项目总数';

  @override
  String dashboardBreachCheckedAt(String time) {
    return '泄露检测: $time';
  }

  @override
  String get dashboardCardSuffix => '项目';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return '检测 $completed/$total';
  }

  @override
  String get dashboardChecking => '检测中...';

  @override
  String get dashboardCheckOnline => '联网检测';

  @override
  String get dashboardRecheck => '重新检测';

  @override
  String get dashboardStrongDialogTitle => '非常好项目';

  @override
  String get dashboardBreachedDialogTitle => '已外泄项目（k-匿名在线检测）';

  @override
  String get dashboardBreachedDialogPrivacy =>
      '隐私保障：仅向 HaveIBeenPwned 发送密码 SHA-1 哈希的前 5 位字符，在本地完成完整比对，服务器无法得知您的密码。';

  @override
  String dashboardLastCheckTime(String time) {
    return '上次检测：$time';
  }

  @override
  String get dashboardWeakDialogTitle => '弱密码项目';

  @override
  String get dashboardSimilarDialogTitle => '相似 / 重复项目';

  @override
  String get dashboardMissing2faDialogTitle => '未开启两步验证';

  @override
  String get dashboardOldDialogTitle => '长期未更换密码';

  @override
  String get dashboardExpiringDialogTitle => '即将过期卡证';

  @override
  String get dashboardTotpCardLabel => '动态验证码';

  @override
  String get dashboardTotpDialogTitle => '支持 TOTP 2FA';

  @override
  String get dashboardTotpDialogBody =>
      '已绑定 RFC 6238 动态验证码密钥，可点击查看实时 6/8 位一次性口令。';

  @override
  String get listEmptyTrashTitle => '确认清空已丢弃项目？';

  @override
  String get listEmptyTrashBody => '清空后，已丢弃列表中的所有条目将被永久删除且无法恢复。';

  @override
  String get listEmptyTrashConfirm => '永久删除';

  @override
  String listAutofillBanner(String target) {
    return '自动填充：$target';
  }

  @override
  String get listSortTooltip => '更改排序方式';

  @override
  String get listSortPrefix => '排序依据: ';

  @override
  String get listEmptyTrashState => '已丢弃列表为空';

  @override
  String get listEmptyArchivedState => '暂无已归档条目';

  @override
  String get listEmptyAttachmentsState => '暂无包含附件的条目';

  @override
  String get listEmptyPasskeyState => '暂无密钥条目';

  @override
  String get listEmptyTotpState => '暂无一次性代码条目';

  @override
  String get listEmptyGenericState => '暂无匹配条目';

  @override
  String itemAttachmentCount(int count) {
    return '$count 个附件';
  }

  @override
  String get listCopyPasswordTooltip => '复制密码';

  @override
  String get listCopiedPasswordToast => '已复制密码到剪贴板';

  @override
  String get detailPreviewCopyContent => '复制内容';

  @override
  String detailPreviewFailed(String error) {
    return '附件解密预览失败: $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return '导出加密附件「$fileName」';
  }

  @override
  String detailExportAttDone(String path) {
    return '已解密导出到: $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return '导出附件失败: $error';
  }

  @override
  String get detailAddAttPickerTitle => '选择要加密附加的文件（最大 50 MB）';

  @override
  String get detailAttTooLarge => '单个加密附件不能超过 50 MB';

  @override
  String detailAttAddedToast(String fileName) {
    return '已加密附加「$fileName」';
  }

  @override
  String detailAttAddFailed(String error) {
    return '附加失败: $error';
  }

  @override
  String get detailDeleteAttTitle => '删除加密附件';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return '确定删除附件「$fileName」？删除后本地分块密文将被彻底清除。';
  }

  @override
  String detailHistoryTitle(int count) {
    return '历史密码记录 ($count)';
  }

  @override
  String get detailHistoryEmpty => '暂无历史密码变更记录';

  @override
  String get detailHistoryCopyLabel => '历史密码';

  @override
  String get detailFavoriteTooltip => '收藏';

  @override
  String get detailUnfavoriteTooltip => '取消收藏';

  @override
  String get detailMenuHistory => '查看历史密码';

  @override
  String get detailMenuRestore => '还原条目';

  @override
  String get detailMenuDeletePerm => '永久删除';

  @override
  String get detailMenuMoveTrash => '移至已丢弃';

  @override
  String get detailBackHomeTooltip => '返回主页看板';

  @override
  String get detailNotFound => '条目不存在或已被移除';

  @override
  String get detailBackHomeBtn => '返回主页';

  @override
  String get detailArchivedBanner => '此条目已归档';

  @override
  String detailBreachWarning(int count) {
    return '安全警告：此密码在公开数据泄露记录中已出现 $count 次，建议立即更换为高强度随机密码！';
  }

  @override
  String detailAutofillTo(String target) {
    return '一键填充到 $target';
  }

  @override
  String get detailTotpSubtitle => '动态两步验证码 (TOTP)';

  @override
  String get detailTotpCopyLabel => '验证码';

  @override
  String detailAttHeader(int count) {
    return '加密附件 ($count)';
  }

  @override
  String get detailAttAddBtn => '添加附件';

  @override
  String get detailAttEmptyHint => '尚未附加文件，可点击右侧添加护照/私钥/恢复码等 64KB 分块加密附件';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks 块 AES-GCM · ';
  }

  @override
  String get detailAttPreviewTooltip => '内存解密预览';

  @override
  String get detailAttExportTooltip => '解密导出';

  @override
  String get detailAttDeleteTooltip => '删除附件';

  @override
  String detailLastUpdated(String time) {
    return '最后更新：$time';
  }

  @override
  String get assistantTitle => 'VaultPass 助手';

  @override
  String get assistantLockTooltip => '锁定保险库';

  @override
  String get assistantExpandMainTooltip => '展开主窗口';

  @override
  String get assistantHideToTrayTooltip => '隐藏到托盘 (Esc)';

  @override
  String get assistantSearchHint => '搜索站点 / 用户名 / 标签...';

  @override
  String get assistantEmptyVault => '当前保险库暂无可用条目';

  @override
  String get assistantNoMatches => '未找到匹配的条目';

  @override
  String get assistantCopyAccountTooltip => '复制账号 (Ctrl+U)';

  @override
  String get assistantCopyPasswordTooltip => '复制密码 (Enter)';

  @override
  String get assistantCopyTotpTooltip => '复制 2FA 验证码 (Ctrl+T)';

  @override
  String get assistantFooterHint =>
      'Enter 密码 · Ctrl+U 账号 · Ctrl+T 2FA · Esc 隐藏';

  @override
  String get assistantCopiedLabelPassword => '密码';

  @override
  String get assistantCopiedLabelAccount => '账号';

  @override
  String get assistantCopiedLabelTotp => '验证码';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return '已复制$label（$seconds 秒后清除）';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return '已复制$label';
  }

  @override
  String get addItemTitle => '添加项目';

  @override
  String get addItemSearchHint => '在所有类别中搜索...';

  @override
  String get addItemDefault => '默认';

  @override
  String get addItemFromClipboard => '从剪贴板添加项目';

  @override
  String get addItemClipboardEmpty => '剪贴板为空';

  @override
  String get addItemClipboardNoteTitle => '剪贴板备注';

  @override
  String get addItemNoMatch => '未找到匹配的模板或类别';

  @override
  String get addItemCreateDefaultLogin => '创建默认登录';

  @override
  String editorNewTitle(String category) {
    return '新建$category';
  }

  @override
  String get editorEditTitle => '编辑项目';

  @override
  String get editorTitleLabel => '条目标题 *';

  @override
  String get editorTitleHint => '例如：GitHub、招商银行信用卡';

  @override
  String get editorTitleRequired => '请填写条目标题';

  @override
  String editorSaveFailed(String error) {
    return '保存失败: $error';
  }

  @override
  String get editorDefaultLoginBadge => '默认登录';

  @override
  String get editorChangeTemplate => '更换模板';

  @override
  String get editorTargetVaultLabel => '保存到保险库';

  @override
  String get editorSectionFields => '字段信息';

  @override
  String get editorGeneratePasswordTooltip => '生成强密码';

  @override
  String get editorImportTotpTooltip => '扫码 / 识图导入 2FA';

  @override
  String get editorDeleteFieldTooltip => '删除字段';

  @override
  String get editorTotpHint => '粘贴 Base32 密钥或 otpauth://totp/... 链接';

  @override
  String get editorAddCustomField => '添加自定义字段';

  @override
  String get editorCustomFieldName => '字段名称';

  @override
  String get editorCustomFieldType => '字段类型';

  @override
  String get editorCustomFieldSensitive => '作为敏感信息隐藏显示';

  @override
  String get editorAddBtn => '添加';

  @override
  String get editorSectionTagsAttachments => '标签与附件';

  @override
  String get editorTagsLabel => '标签（支持逗号或分号分隔）';

  @override
  String get editorTagsHint => '例如：工作, 金融; 常用';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · 待保存加密';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · 已分 $chunks 块加密';
  }

  @override
  String get editorAttHint => '支持 64KB 分块 AES-256-GCM 加密存储证件照片、SSH 私钥、恢复码等文件';

  @override
  String get editorTotpInvalid => '未识别到有效的 TOTP 密钥或二维码';

  @override
  String get editorTotpSelectTitle => '选择要填入当前条目的 2FA 账号';

  @override
  String editorTotpAccountFallback(int index) {
    return '账号 #$index';
  }

  @override
  String get editorTotpFilledToast => '已填入 2FA 动态验证码配置';

  @override
  String get fieldTypeText => '文本';

  @override
  String get fieldTypeEmail => '邮箱';

  @override
  String get fieldTypePhone => '手机号';

  @override
  String get fieldTypePassword => '密码 / 机密';

  @override
  String get fieldTypeUrl => '网址';

  @override
  String get fieldTypeTotp => 'TOTP 密钥';

  @override
  String get fieldTypePasskey => '密钥 / Passkey';

  @override
  String get fieldTypeNote => '多行备注';

  @override
  String get fieldLabelUsername => '用户名 / 账号';

  @override
  String get fieldLabelUsernameShort => '用户名';

  @override
  String get fieldLabelEmail => '邮箱';

  @override
  String get fieldLabelEmailFull => '电子邮箱';

  @override
  String get fieldLabelPhone => '手机号';

  @override
  String get fieldLabelPassword => '密码';

  @override
  String get fieldLabelUrl => '网址 (URL)';

  @override
  String get fieldLabelTotp => '动态验证码 (TOTP)';

  @override
  String get fieldLabelNote => '备注';

  @override
  String get fieldLabelHolder => '持卡人姓名';

  @override
  String get fieldLabelCardNumber => '卡号';

  @override
  String get fieldLabelCardExpiry => '有效期 (MM/YY)';

  @override
  String get fieldLabelCvv => '安全码 (CVV)';

  @override
  String get fieldLabelCardPin => '取款密码 (PIN)';

  @override
  String get fieldLabelBank => '发卡银行';

  @override
  String get fieldLabelBankName => '银行名称';

  @override
  String get fieldLabelBankOwner => '户名';

  @override
  String get fieldLabelAccountNo => '银行账号';

  @override
  String get fieldLabelBranch => '开户行 / Swift';

  @override
  String get fieldLabelBankPin => '查询密码 / 网银 PIN';

  @override
  String get fieldLabelReservedPhone => '预留手机号';

  @override
  String get fieldLabelFullName => '姓名';

  @override
  String get fieldLabelIdNumber => '证件号码';

  @override
  String get fieldLabelContactPhone => '联系电话';

  @override
  String get fieldLabelAddress => '居住地址';

  @override
  String get fieldLabelBirthday => '出生日期';

  @override
  String get fieldLabelSecureNoteContent => '加密笔记内容';

  @override
  String get fieldLabelProduct => '软件名称';

  @override
  String get fieldLabelLicenseKey => '序列号 / 激活码';

  @override
  String get fieldLabelLicenseEmail => '授权邮箱';

  @override
  String get fieldLabelLicenseUrl => '官网 / 下载地址';

  @override
  String get fieldLabelExpiryDate => '到期日期';

  @override
  String get fieldLabelSsid => '网络名称 (SSID)';

  @override
  String get fieldLabelWifiPassword => 'Wi-Fi 密码';

  @override
  String get fieldLabelWifiSecurity => '加密类型';

  @override
  String get fieldLabelRouterUrl => '路由器管理地址';

  @override
  String get fieldLabelAdminPassword => '管理员密码';

  @override
  String get fieldLabelPassportHolder => '持照人姓名';

  @override
  String get fieldLabelPassportNo => '护照号';

  @override
  String get fieldLabelCountry => '签发国家 / 地区';

  @override
  String get fieldLabelIssuedAt => '签发日期';

  @override
  String get fieldLabelPassportExpiry => '有效期至 (YYYY-MM-DD)';

  @override
  String get fieldLabelRelatedUrl => '关联网址 (URL)';

  @override
  String get fieldLabelHost => '主机名 / IP';

  @override
  String get fieldLabelOs => '操作系统';

  @override
  String get fieldLabelLoginPassword => '登录密码';

  @override
  String get fieldLabelPort => '端口 / SSH';

  @override
  String get fieldLabelMiscAccount => '编号 / 账号';

  @override
  String get fieldLabelMiscSecret => '机密内容';

  @override
  String get fieldLabelMiscUrl => '相关链接';

  @override
  String get fieldLabelPasskeyRpId => '网站 / 域名 (RP ID)';

  @override
  String get fieldLabelPasskeyId => '通行密钥 / 公钥';

  @override
  String get fieldLabelPasskeyPrivateKey => '私钥 / 凭据密钥';

  @override
  String get fieldLabelPasskeyRecovery => '恢复码';

  @override
  String get strengthEnterPassword => '请输入密码';

  @override
  String strengthPrefix(String level) {
    return '密码强度：$level';
  }

  @override
  String get strengthVeryWeak => '极弱';

  @override
  String get strengthWeak => '弱';

  @override
  String get strengthFair => '一般';

  @override
  String get strengthStrong => '强';

  @override
  String get strengthVeryStrong => '极强';

  @override
  String get templatePickerTitle => '选择登录模板';

  @override
  String get templatePickerSearchHint => '搜索网站名称、拼音或网址（如 谷歌、Steam、淘宝）...';

  @override
  String get templatePickerEmpty => '未找到匹配的登录模板';

  @override
  String get templatePickerNotFound => '未找到预设网站模板';

  @override
  String templatePickerCreateNamed(String name) {
    return '使用「$name」新建自定义登录';
  }

  @override
  String get templatePickerCustomTitle => '自定义登录（空白模板）';

  @override
  String get templatePickerCustomSubtitle => '手动输入网站名称与网址';

  @override
  String get auditTitle => '安全审计';

  @override
  String get auditGoodEmpty => '状态良好，无此类风险条目';

  @override
  String get auditScoreTitle => '密码健康度评分';

  @override
  String auditTotalChecked(int count) {
    return '已检测 $count 个包含密码的条目';
  }

  @override
  String get auditCardWeakTitle => '弱密码';

  @override
  String get auditCardWeakSubtitle => '长度不足 10 位或熵值过低';

  @override
  String get auditCardWeakGroup => '弱密码条目';

  @override
  String get auditCardReusedTitle => '重复使用的密码';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count 组密码被多个网站共用';
  }

  @override
  String get auditCardReusedGroup => '重复密码条目';

  @override
  String get auditCardOldTitle => '长期未更换密码';

  @override
  String get auditCardOldSubtitle => '超过 180 天未更新';

  @override
  String get auditCardMissing2faTitle => '未开启两步验证 (2FA)';

  @override
  String get auditCardMissing2faSubtitle => '登录条目尚未绑定 TOTP 密钥';

  @override
  String get auditCardMissing2faGroup => '未开启 2FA 的登录项';

  @override
  String get auditCardExpiringTitle => '即将过期或已过期证件/银行卡';

  @override
  String get auditCardExpiringSubtitle => '60 天内到期';

  @override
  String get auditCardExpiringGroup => '即将过期的卡证';

  @override
  String get browseOpenMenuTooltip => '打开分类菜单';

  @override
  String get pwdGenTitle => '强密码生成器';

  @override
  String get pwdGenRegenerate => '重新生成';

  @override
  String get pwdGenUseThis => '使用此密码';

  @override
  String get pwdGenCopy => '复制密码';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return '已复制密码到剪贴板（$seconds 秒后自动清除）';
  }

  @override
  String get pwdGenCopied => '已复制密码到剪贴板';

  @override
  String get pwdGenModeRandom => '随机强密码';

  @override
  String get pwdGenModePassphrase => '易记短语';

  @override
  String get pwdGenLengthLabel => '密码长度';

  @override
  String pwdGenLengthValue(int length) {
    return '$length 位';
  }

  @override
  String get pwdGenUppercase => '包含大写字母 (A-Z)';

  @override
  String get pwdGenLowercase => '包含小写字母 (a-z)';

  @override
  String get pwdGenDigits => '包含数字 (0-9)';

  @override
  String get pwdGenSymbols => '包含特殊符号 (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous => '排除易混淆字符 (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => '单词数量';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count 个';
  }

  @override
  String get pwdGenSeparatorLabel => '分隔符';

  @override
  String get pwdGenSpace => '空格';

  @override
  String get pwdGenCapitalize => '首字母大写';

  @override
  String get pwdGenIncludeNumber => '附加随机数字';

  @override
  String get pwdGenWordlistHint => '词表：EFF 7,776 词标准词库（约 12.9 bits/词）';

  @override
  String get totpScreenTitle => '动态验证码 (2FA)';

  @override
  String get totpImportTooltip => '扫码 / 识图导入 2FA';

  @override
  String get totpManualAddTooltip => '手动添加带 TOTP 的登录项';

  @override
  String get totpEmptyHint =>
      '暂无配置 TOTP 的条目。\n可直接扫描二维码、识别截图或粘贴 otpauth:// 与 Google 验证器迁移链接导入。';

  @override
  String totpCopiedToast(String title) {
    return '已复制 $title 验证码';
  }

  @override
  String get totpSheetTitle => '扫码 / 导入 2FA 动态验证码';

  @override
  String get totpSheetCameraTitle => '摄像头实时扫码';

  @override
  String get totpSheetCameraSubtitle => '扫描网页 2FA 二维码或 Google 验证器迁移码';

  @override
  String get totpSheetClipboardTitle => '识别剪贴板截图';

  @override
  String get totpSheetClipboardSubtitle => '使用 Win+Shift+S 截取二维码后点击一键识别';

  @override
  String get totpSheetFileTitle => '从图片文件识别二维码';

  @override
  String get totpSheetFileSubtitle => '支持 PNG / JPG / BMP / WebP 等常见二维码截图';

  @override
  String get totpSheetManualTitle => '粘贴 otpauth:// 链接或 Base32 密钥';

  @override
  String get totpSheetManualSubtitle => '也支持粘贴 Google Authenticator 迁移链接';

  @override
  String get totpClipboardNoImage => '剪贴板中没有图片，请先截图（如 Win+Shift+S）再试';

  @override
  String get totpClipboardNoQr => '未能在剪贴板截图中识别到二维码';

  @override
  String get totpPickImageTitle => '选择包含 2FA 二维码的图片';

  @override
  String get totpFileNoQr => '未能在所选图片中识别到二维码';

  @override
  String get totpManualDialogTitle => '粘贴 2FA 密钥或二维码链接';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/...、otpauth-migration://... 或 Base32 密钥';

  @override
  String get totpManualParseBtn => '解析';

  @override
  String get totpDefaultLoginTitle => '2FA 登录项';

  @override
  String get totpInvalidData => '未识别到有效的 2FA 二维码或迁移数据';

  @override
  String get totpHotpUnsupported => '仅检测到 HOTP 计数器令牌，当前版本仅支持 TOTP 动态验证码';

  @override
  String get totpRecognizedTitle => '识别到 2FA 动态验证码';

  @override
  String get totpUnspecifiedIssuer => '未指定服务商';

  @override
  String get totpBindExistingBtn => '绑定到已有条目';

  @override
  String get totpCreateNewBtn => '新建登录条目';

  @override
  String totpCreatedWith2fa(String title) {
    return '已新建「$title」并启用 2FA';
  }

  @override
  String get totpNoBindableItems => '当前没有可绑定的已有条目，请先新建';

  @override
  String get totpSelectBindTitle => '选择要绑定的条目';

  @override
  String totpBoundToItem(String title) {
    return '已为「$title」绑定 2FA 验证码';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Google 验证器批量迁移 ($count 项)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return '注：已自动跳过 $count 个仅支持计数器的 HOTP 条目。';
  }

  @override
  String totpBatchImportBtn(int count) {
    return '导入选中项 ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return '成功批量导入 $count 个 2FA 登录条目';
  }

  @override
  String get qrScannerTitle => '扫描 2FA 二维码';

  @override
  String get qrFlashOffTooltip => '关闭闪光灯';

  @override
  String get qrFlashOnTooltip => '开启闪光灯';

  @override
  String get qrGalleryBtn => '相册识图';

  @override
  String get qrScannerHint => '对准 2FA 二维码或 Google Authenticator 迁移二维码';

  @override
  String webdavConfigTitle(String name) {
    return 'WebDAV 云同步 · $name';
  }

  @override
  String get webdavConfigInfo =>
      '所有数据在本地使用 AES-256-GCM 加密后才上传至你的 WebDAV 服务器（支持坚果云、群晖 NAS、Nextcloud 等）。';

  @override
  String get webdavPresetJianguoyun => '坚果云预设';

  @override
  String get webdavPresetNextcloud => 'Nextcloud 示例';

  @override
  String get webdavServerUrlLabel => 'WebDAV 服务器地址';

  @override
  String get webdavUsernameLabel => '用户名 / 邮箱';

  @override
  String get webdavPasswordLabel => '应用专用密码 / WebDAV 密码';

  @override
  String get webdavRemoteDirLabel => '远程目录路径';

  @override
  String get webdavAutoSyncTitle => '变更后自动同步';

  @override
  String get webdavAutoSyncSubtitle => '新增、编辑或删除条目后自动防抖上传合并（推荐开启）';

  @override
  String get webdavTestBtn => '测试连接';

  @override
  String get webdavTestSuccess => 'WebDAV 连接测试成功！';

  @override
  String get webdavSaveAndSyncBtn => '保存并立即同步';

  @override
  String get webdavRequireUrlAndUser => '请填写 WebDAV 服务器地址和用户名';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return '已保存并同步：拉取 $downloaded 项，上传 $uploaded 项';
  }

  @override
  String get webdavRestoreTitle => '从 WebDAV 恢复保险库';

  @override
  String get webdavRestoreScanBtn => '扫描远端保险库 (.vpx / 增量目录)';

  @override
  String get webdavRestoreScanningBtn => '正在扫描...';

  @override
  String webdavRestoreFoundCount(int count) {
    return '发现 $count 个远端保险库：';
  }

  @override
  String get webdavRestoreNoFiles => '目录中暂未发现 .vpx 文件，可在下方手动输入保险库文件名恢复';

  @override
  String get webdavRestoreManualIdLabel => '手动输入远端文件名或保险库 ID';

  @override
  String get webdavRestoreManualIdHint => '例如：6f1a2b3c-... 或 myvault.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => '保险库主密码';

  @override
  String get webdavRestoreMissingId => '请选择或输入要恢复的远端保险库文件 ID';

  @override
  String get webdavRestoreMissingPwd => '请输入该保险库的主密码以解密验证';

  @override
  String get webdavRestoreAction => '拉取并解锁';

  @override
  String get webdavRestoreActionBusy => '正在恢复...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return '已从 WebDAV 恢复「$name」并关联原同步 ID';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return '检测到本地已存在同 ID 保险库，已作为新副本「$name」导入';
  }

  @override
  String get exportVerifyTitle => '导出二次验证';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return '保险库：$vaultName\n导出格式：$formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return '安全警告：$ext 为明文格式，不包含任何加密保护，导出的所有密码与 TOTP 密钥均可直接读取。请妥善保管并在迁移完成后彻底删除！';
  }

  @override
  String get exportVerifyEncryptedDesc =>
      '导出加密备份文件前需要重新验证主密码，以防止他人趁设备未锁定时复制您的保险库数据。';

  @override
  String get exportVerifyPwdLabel => '请输入主密码以继续导出';

  @override
  String get exportVerifyPwdWrong => '主密码错误，请重新输入';

  @override
  String get exportVerifyBtn => '验证并导出';

  @override
  String get exportVerifyingBtn => '正在验证...';

  @override
  String get exportFormatTitle => '导出密码 — 选择文件格式';

  @override
  String exportFormatSubtitle(String name, int count) {
    return '当前保险库「$name」共有 $count 条有效记录：';
  }

  @override
  String get exportBadgeEncrypted => '已加密';

  @override
  String get exportBadgePlaintext => '明文';

  @override
  String get exportNextVerifyBtn => '下一步（验证主密码）';

  @override
  String get exportLockedCancelled => '保险库已锁定，导出已取消';

  @override
  String exportDialogTitleEncrypted(String label) {
    return '导出$label';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return '导出$label（明文请注意保密）';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return '已导出 $label 到: $path';
  }

  @override
  String exportFailedToast(String error) {
    return '导出失败：$error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'VaultPass 加密保险库备份 ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'VaultPass $label 导出（明文请注意保密）';
  }

  @override
  String get importPickTitle => '选择密码导入文件（支持 CSV / JSON / TXT）';

  @override
  String get importVpxRedirect => '这是加密保险库 (.vpx)，请在解锁/欢迎页使用“从 .vpx 加密备份恢复”';

  @override
  String importUnsupportedExt(Object ext) {
    return '不支持导入 .$ext 二进制文件，请选择 CSV、JSON 或 TXT 文件';
  }

  @override
  String get importTooLarge => '导入文件过大（超过 50 MB）';

  @override
  String get importNoRecords => '未在文件中识别到可导入的密码记录，请检查文件内容';

  @override
  String importSuccessToast(int count, String format) {
    return '成功导入 $count 条记录（识别格式：$format）';
  }

  @override
  String importFailedToast(String error) {
    return '导入失败：$error';
  }

  @override
  String get totpLiveCodeLabel => '当前动态验证码';

  @override
  String get totpInvalidConfigHint => '无法解析为有效的 TOTP 配置，请检查密钥或重新扫码';

  @override
  String get totpMultiMigrationHint =>
      '检测到多账号迁移二维码，请点击右侧扫码按钮选择单个账号或前往动态验证码页批量导入';

  @override
  String get detailTotpSecretLabel => 'TOTP 密钥配置';

  @override
  String get totpComputingPlaceholder => '计算中...';

  @override
  String get settingsGroupDiagnostics => '诊断与反馈';

  @override
  String get settingsDiagnosticLoggingTitle => '启用本地诊断日志';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      '记录运行错误与诊断事件到脱敏日志文件（不包含密码、密钥或网址）';

  @override
  String get settingsViewDiagnosticsTitle => '查看与导出诊断日志';

  @override
  String get settingsViewDiagnosticsSubtitle => '检查已脱敏的运行日志、导出日志文件或清空记录';

  @override
  String get settingsGithubFeedbackTitle => '一键提交 GitHub 问题反馈';

  @override
  String get settingsGithubFeedbackSubtitle =>
      '自动导入脱敏日志与环境信息，直达 GitHub Issue 页面';

  @override
  String get menuHelpDiagnostics => '查看诊断日志';

  @override
  String get menuHelpFeedback => '提交 GitHub 反馈...';

  @override
  String get diagLogViewerTitle => '诊断日志';

  @override
  String get diagLogStatusEnabled => '日志记录已开启';

  @override
  String get diagLogStatusDisabled => '日志记录已关闭（仅内存缓存）';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count 条记录 · $size';
  }

  @override
  String get diagLogEmptyHint => '暂无诊断日志。若要排查问题，请先开启本地诊断日志后复现问题。';

  @override
  String get diagCopyLogs => '复制日志';

  @override
  String get diagLogsCopiedToast => '脱敏诊断日志已复制到剪贴板';

  @override
  String get diagExportLogs => '导出日志';

  @override
  String get diagExportLogsDialogTitle => '导出诊断日志';

  @override
  String diagExportSuccessToast(String path) {
    return '诊断日志已导出至 $path';
  }

  @override
  String diagExportFailedToast(String error) {
    return '导出诊断日志失败：$error';
  }

  @override
  String get diagClearLogs => '清空日志';

  @override
  String get diagLogsClearedToast => '已清空诊断日志';

  @override
  String get diagSubmitToGithub => '提交到 GitHub 反馈';

  @override
  String get feedbackGithubTitle => '提交 GitHub 问题反馈';

  @override
  String get feedbackTypeBug => 'Bug 反馈';

  @override
  String get feedbackTypeFeature => '功能建议';

  @override
  String get feedbackTitleLabel => '反馈标题（可选）';

  @override
  String get feedbackTitleHint => '简要描述遇到的问题或建议';

  @override
  String get feedbackDescLabel => '问题描述 / 复现步骤';

  @override
  String get feedbackDescHint => '请描述问题现象、复现步骤或改进建议...';

  @override
  String get feedbackIncludeLogsTitle => '自动导入诊断日志（已脱敏）';

  @override
  String get feedbackIncludeLogsSubtitle => '自动脱敏密码、密钥、TOTP、邮箱、网址与用户目录后附带到反馈内容';

  @override
  String get feedbackImportLogFile => '导入外部日志文件...';

  @override
  String get feedbackImportLogFileDialogTitle => '选择要导入的日志文件';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return '已导入 $name（$lines 行）';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return '读取日志文件失败：$error';
  }

  @override
  String get feedbackLoggingOffBanner => '当前未开启本地诊断日志且暂无缓存记录，建议先开启后再复现问题。';

  @override
  String get feedbackEnableLoggingNow => '立即开启';

  @override
  String feedbackLogsLineCount(int lines) {
    return '当前将附带 $lines 行脱敏日志';
  }

  @override
  String get feedbackNoLogsWillAttach => '当前无可用日志，将仅附带环境信息';

  @override
  String get feedbackOpenGithubBtn => '一键导入并打开 GitHub';

  @override
  String get feedbackOpenedToast => '已打开 GitHub 反馈页面，完整内容也已复制到剪贴板';

  @override
  String get feedbackOpenedTruncatedToast =>
      '已打开 GitHub 反馈页面（日志较长已在 URL 中截断，完整内容已复制到剪贴板可直接 Ctrl+V 粘贴）';

  @override
  String get feedbackLaunchFailedToast =>
      '无法打开浏览器，完整反馈内容已复制到剪贴板，请手动访问 GitHub Issues 粘贴提交';

  @override
  String get editorVaultLockedError => '保险库已锁定';

  @override
  String get editorDiscardTitle => '放弃未保存的更改？';

  @override
  String get editorDiscardMessage => '当前有未保存的更改，离开后将丢失这些修改。';

  @override
  String get editorDiscardBtn => '放弃更改';

  @override
  String get settingsAutofillOpenFailed => '无法打开系统自动填充设置，请在系统设置中手动启用 VaultPass';

  @override
  String importSkippedSuffix(Object count) {
    return '（已跳过 $count 条无效或已删除记录）';
  }

  @override
  String get feedbackLogTooLarge => '文件超出 5 MB 大小限制';

  @override
  String get exportFormatVpxLabel => '加密备份 (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Argon2id + AES-256-GCM 端到端加密，完整保留全部数据，推荐用于备份与跨设备迁移';

  @override
  String get exportFormatJsonLabel => 'JSON 文件 (.json)';

  @override
  String get exportFormatJsonDesc => '结构化明文，完整保留类别、自定义字段、标签与收藏状态';

  @override
  String get exportFormatCsvLabel => 'CSV 表格 (.csv)';

  @override
  String get exportFormatCsvDesc =>
      '通用明文表格（UTF-8 含 BOM，Excel 可直接打开无乱码），兼容主流密码管理器';

  @override
  String get exportFormatTxtLabel => '纯文本 (.txt)';

  @override
  String get exportFormatTxtDesc => '按条目分块排版，便于人工查阅、打印归档或重新导入 VaultPass';

  @override
  String get templateGroupTechAndCloud => '科技与云盘';

  @override
  String get templateGroupSocial => '社交与社区';

  @override
  String get templateGroupShoppingAndPay => '购物与支付';

  @override
  String get templateGroupGaming => '游戏平台';

  @override
  String get templateGroupMedia => '影音娱乐';

  @override
  String get templateGroupDevAndWork => '开发与办公';

  @override
  String get pwdWarn1 => '连续键盘按键路径极易被猜测';

  @override
  String get pwdWarn2 => '短键盘规律组合容易被猜测';

  @override
  String get pwdWarn3 => '单字符重复（如 aaa）极易被破解';

  @override
  String get pwdWarn4 => '重复片段组合仅略强于简单重复';

  @override
  String get pwdWarn5 => '属于全球 Top-10 高危常见密码';

  @override
  String get pwdWarn6 => '属于全球 Top-100 常见弱密码';

  @override
  String get pwdWarn7 => '属于非常常见的弱密码';

  @override
  String get pwdWarn8 => '与常见弱密码高度相似';

  @override
  String get pwdWarn9 => '连续字母或数字序列（如 abc / 1234）易被猜测';

  @override
  String get pwdWarn10 => '包含近期年份容易被猜中';

  @override
  String get pwdWarn11 => '单个常见英文单词易被字典攻击';

  @override
  String get pwdWarn12 => '包含常见日期模式容易被猜中';

  @override
  String get pwdWarn13 => '纯姓名或常见姓氏组合易被猜中';

  @override
  String get pwdWarn14 => '包含常见人名或姓氏';

  @override
  String get pwdWarn15 => '属于常见弱密码，极易被字典攻击破解';

  @override
  String get pwdWarn16 => '包含常见弱密码词根、键盘路径或年份组合，容易被猜解';

  @override
  String get settingsCheckUpdateTitle => '检查更新';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return '当前版本 v$version · 从 GitHub Releases 检查最新版本';
  }

  @override
  String get settingsCheckUpdateChecking => '正在检查更新...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return '当前已是最新版本 (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return '发现新版本 v$version，点击查看更新详情与下载';
  }

  @override
  String get settingsCheckUpdateBadgeNew => '有新版本';

  @override
  String get settingsCheckUpdateActionRetry => '重试';

  @override
  String get menuHelpCheckUpdate => '检查更新...';

  @override
  String get updateDialogTitle => '检查更新';

  @override
  String get updateDialogAvailableTitle => '发现新版本';

  @override
  String get updateDialogUpToDateTitle => '已是最新版本';

  @override
  String get updateDialogFailedTitle => '检查更新失败';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return '当前版本 v$current → 最新版本 v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return '发布时间：$date';
  }

  @override
  String get updateDialogReleaseNotesLabel => '更新说明';

  @override
  String get updateDialogNoReleaseNotes => '本次发布未附带更新说明。';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return '下载安装包 ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => '前往 GitHub 发布页';

  @override
  String get updateDialogRecheckBtn => '重新检查';

  @override
  String updateUpToDateToast(String version) {
    return '当前已是最新版本 (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast => '无法打开浏览器，下载链接已复制到剪贴板';

  @override
  String get updateErrorNetwork => '网络连接失败，无法访问 GitHub 更新服务';

  @override
  String get updateErrorTimeout => '检查更新超时，请稍后重试';

  @override
  String get updateErrorRateLimited => 'GitHub API 请求频率受限，请稍后再试';

  @override
  String get updateErrorNoRelease => '暂未找到已发布的版本';

  @override
  String updateErrorHttp(int code) {
    return '更新服务返回异常状态 (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse => '无法解析版本更新信息';
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => '取消';

  @override
  String get actionConfirm => '確定';

  @override
  String get actionSave => '儲存';

  @override
  String get actionSaving => '儲存中...';

  @override
  String get actionClose => '關閉';

  @override
  String get actionDelete => '刪除';

  @override
  String get actionCreate => '建立';

  @override
  String get actionEdit => '編輯';

  @override
  String get actionCopy => '複製';

  @override
  String get actionGotIt => '知道了';

  @override
  String get actionNewItem => '新增項目';

  @override
  String get actionFill => '填充';

  @override
  String get actionSearch => '搜尋';

  @override
  String get actionAll => '全部';

  @override
  String get actionPopular => '熱門';

  @override
  String get actionClear => '清空';

  @override
  String get trayShowMainWindow => '開啟 VaultPass 主視窗';

  @override
  String get trayFloatingAssistant => '懸浮快捷助手 (Ctrl+Alt+V)';

  @override
  String get trayLockNow => '立即鎖定保險庫';

  @override
  String get trayExitApp => '結束 VaultPass';

  @override
  String get browserPairingTitle => '瀏覽器擴充功能安全配對請求';

  @override
  String browserPairingClient(String clientName) {
    return '用戶端：$clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return '來源：$origin';
  }

  @override
  String get browserPairingInstruction =>
      '請在瀏覽器擴充功能彈窗中輸入以下 6 位動態配對碼，完成 X25519 金鑰交換：';

  @override
  String browserPairingAttempts(int attempts) {
    return '剩餘可嘗試次數：$attempts（2 分鐘內有效）';
  }

  @override
  String get browserPairingReject => '拒絕 / 取消配對';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsTitleSync => '設定與同步';

  @override
  String get settingsCloseTooltip => '關閉設定';

  @override
  String get settingsSectionSecurity => '安全與自動填充';

  @override
  String get settingsSectionVaults => '保險庫管理';

  @override
  String get settingsSectionBrowserIpc => '瀏覽器擴充與安全 IPC';

  @override
  String get settingsSectionBackup => '備份與遷移';

  @override
  String get settingsSectionAppearance => '外觀與關於';

  @override
  String get settingsSwitchOn => '開啟';

  @override
  String get settingsSwitchOff => '關閉';

  @override
  String get settingsGroupDesktopRuntime => '桌面與執行';

  @override
  String get settingsGroupSecurityLock => '安全與鎖定';

  @override
  String get settingsGroupAppearanceTools => '外觀與工具';

  @override
  String get settingsGroupAbout => '關於';

  @override
  String get settingsAndroidAutofillTitle => 'Android 系統自動填充服務';

  @override
  String get settingsAndroidAutofillEnabled => '已啟用';

  @override
  String get settingsAndroidAutofillDisabled => '未啟用（點擊前往系統開啟）';

  @override
  String get settingsAndroidAutofillRefresh => '重新整理狀態';

  @override
  String get settingsAndroidAutofillGoEnable => '前往開啟';

  @override
  String get settingsLaunchAtStartup => '開機自動啟動';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      '登入 Windows 時自動於背景系統匣啟動 VaultPass';

  @override
  String get settingsLaunchAtStartupFailed => '設定開機自動啟動失敗，請檢查系統權限或安全軟體攔截';

  @override
  String get settingsMinimizeToTray => '關閉視窗時最小化到系統匣';

  @override
  String get settingsMinimizeToTraySubtitle =>
      '保持背景系統匣常駐，可透過匣圖示或 Ctrl+Alt+V 隨時喚起';

  @override
  String get settingsGlobalHotkey => '全域快速鍵喚起懸浮助手 (Ctrl+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      '任意桌面應用中按下 Ctrl+Alt+V 快速搜尋並複製帳號、密碼與 2FA';

  @override
  String get settingsGlobalHotkeyFailed => '全域快速鍵 Ctrl+Alt+V 註冊失敗，可能已被其他軟體佔用';

  @override
  String get settingsOpenFloatingAssistant => '開啟桌面懸浮快捷助手';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      '切換為置頂精簡小窗模式（Esc 可快速隱藏回系統匣）';

  @override
  String get settingsLockOnSystemLock => '系統鎖定或休眠時自動鎖定';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      '按下 Win+L 鎖定螢幕、切換桌面或系統進入睡眠/休眠時立即鎖定保險庫';

  @override
  String get settingsFlagSecureAndroid => '禁止截圖與最近工作預覽';

  @override
  String get settingsFlagSecureWindows => '禁止截圖與螢幕錄製保護';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      '開啟 Android FLAG_SECURE 保護敏感介面';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      '啟用 Windows 視窗防擷取保護（使用遠端桌面/虛擬顯示器時請保持關閉，否則視窗不可見）';

  @override
  String get settingsRequireMasterOnStart => '每次啟動應用先驗證主密碼';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      '重新開啟軟體時禁止直接使用 PIN / 生物辨識解鎖（系統重新啟動後始終強制主密碼）';

  @override
  String get settingsAutoLockTitle => '閒置自動鎖定';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get settingsNever => '永不';

  @override
  String get settingsClipboardClearTitle => '剪貼簿自動清除';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds 秒';
  }

  @override
  String settingsCurrentVault(String name) {
    return '目前保險庫 ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return '全部保險庫管理 ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle => 'Windows Hello 快捷解鎖（含裝置 PIN）';

  @override
  String get settingsBiometricMobileTitle => '指紋 / 臉部解鎖';

  @override
  String get settingsBackingDisabledAndroid =>
      '開啟後將透過 Keystore + 生物辨識晶片強綁定金鑰（重開機後強制主密碼）';

  @override
  String get settingsBackingDisabledDesktop =>
      '開啟後將透過 TPM / CNG 不可匯出金鑰封存解鎖憑證（重開機後強制主密碼）';

  @override
  String get settingsBackingStrongbox => 'StrongBox 獨立安全晶片綁定（系統重開機後仍強制主密碼）';

  @override
  String get settingsBackingTee => 'Android TEE 硬體金鑰庫綁定（系統重開機後仍強制主密碼）';

  @override
  String get settingsBackingTpmCng => 'Windows TPM 2.0 硬體金鑰綁定（系統重開機後仍強制主密碼）';

  @override
  String get settingsBackingSoftwareCng =>
      'Windows CNG 不可匯出金鑰保護（裝置無可用 TPM；重開機後強制主密碼）';

  @override
  String get settingsBackingLegacy => '舊版相容模式（建議關閉並重新開啟以升級硬體加密綁定）';

  @override
  String get settingsBackingDefault => '系統重開機後始終強制驗證主密碼';

  @override
  String get settingsQuickPinTitle => 'PIN 碼快捷解鎖';

  @override
  String get settingsQuickPinEnabledSubtitle => '已啟用（自動鎖定後開啟應用時可直接輸入 PIN 碼解鎖）';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      '設定 4–16 位應用內 PIN 碼，自動鎖定後無需系統彈窗直接輸入解鎖';

  @override
  String get settingsQuickPinDisabledToast => '已關閉快捷 PIN 碼解鎖';

  @override
  String get settingsQuickPinChange => '修改快捷 PIN 碼';

  @override
  String get settingsQuickPinSetupTitle => '設定快捷 PIN 碼';

  @override
  String get settingsQuickPinChangeTitle => '修改快捷 PIN 碼';

  @override
  String get settingsQuickPinInputLabel => '輸入新 PIN 碼（4–16 位）';

  @override
  String get settingsQuickPinConfirmLabel => '確認 PIN 碼';

  @override
  String get settingsQuickPinLengthError => 'PIN 碼長度需為 4 至 16 位且不能全為空白';

  @override
  String get settingsQuickPinMismatchError => '兩次輸入的 PIN 碼不一致';

  @override
  String get settingsQuickPinSavedToast => '快捷 PIN 碼已儲存';

  @override
  String get settingsChangeMasterPassword => '修改主密碼';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return '修改「$name」主密碼';
  }

  @override
  String get settingsCurrentMasterPassword => '目前主密碼';

  @override
  String get settingsNewMasterPassword => '新主密碼（至少 8 位）';

  @override
  String get settingsConfirmNewMasterPassword => '確認新主密碼';

  @override
  String get settingsConfirmChange => '確認修改';

  @override
  String get settingsNewPasswordMismatchError => '新密碼需至少 8 位且兩次輸入一致';

  @override
  String get settingsMasterPasswordUpdated => '主密碼已更新';

  @override
  String get settingsWebDavConfig => 'WebDAV 雲端同步設定';

  @override
  String get settingsWebDavNeverSynced => '尚未同步';

  @override
  String settingsWebDavLastSynced(String time) {
    return '上次同步: $time';
  }

  @override
  String get settingsSyncNow => '立即同步此保險庫';

  @override
  String get settingsSyncIncrementalDone => '增量同步完成';

  @override
  String get settingsSyncDone => '同步完成';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return '，附件 ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix：下載 $downloaded 項，上傳 $uploaded 項$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return '同步失敗: $error';
  }

  @override
  String get settingsCreateVaultMulti => '建立新保險庫（多庫隔離）';

  @override
  String get settingsCreateVaultTitle => '新增保險庫';

  @override
  String get settingsCreateVaultNameHint => '保險庫名稱（如：工作、家庭）';

  @override
  String get settingsMasterPwdMin8 => '主密碼（至少 8 位）';

  @override
  String get settingsMasterPwdMin8Error => '主密碼至少需要 8 位字元';

  @override
  String get settingsRestoreFromWebDav => '從 WebDAV 探索並還原保險庫';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return '已解鎖 ($count 項)';
  }

  @override
  String get settingsVaultLockedStatus => '已鎖定';

  @override
  String get settingsVaultUnlockTooltip => '解鎖保險庫';

  @override
  String get settingsVaultSetPrimaryTooltip => '切換為主檢視';

  @override
  String get settingsVaultRenameTooltip => '重新命名';

  @override
  String get settingsVaultDeleteTooltip => '刪除保險庫';

  @override
  String get settingsRenameVaultTitle => '重新命名保險庫';

  @override
  String get settingsRenameVaultLabel => '新保險庫名稱';

  @override
  String get settingsVaultNameEmptyError => '保險庫名稱不能為空';

  @override
  String settingsVaultRenamedToast(String name) {
    return '已重新命名為「$name」';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return '刪除保險庫「$name」';
  }

  @override
  String get settingsDeleteVaultWarning =>
      '此操作將永久刪除本裝置上的 .vpx 保險庫檔案與本地生物辨識/WebDAV 憑證且無法復原（若先前曾同步至 WebDAV，雲端副本不會被刪除）。';

  @override
  String get settingsDeleteVaultEnterPwd => '輸入主密碼確認刪除';

  @override
  String get settingsDeleteVaultEnterPwdRequired => '請輸入主密碼以確認刪除';

  @override
  String get settingsDeleteVaultVerifyFailed => '主密碼驗證失敗';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return '輸入「$name」確認刪除';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return '請準確輸入保險庫名稱「$name」';
  }

  @override
  String get settingsDeleteVaultVerifying => '驗證中...';

  @override
  String get settingsDeleteVaultConfirm => '確認刪除';

  @override
  String settingsVaultDeletedToast(String name) {
    return '已刪除保險庫「$name」';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle => '設定 Chrome / Edge / Firefox 擴充功能通訊';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM 已就緒';

  @override
  String get settingsNmhMissing => '未偵測到 vaultpass-nmh.exe（請建置後註冊）';

  @override
  String get settingsNmhButton => '註冊 Host';

  @override
  String get settingsNmhDialogTitle => '註冊瀏覽器 Native Messaging Host';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox 擴充功能 (vaultpass@vaultpass.app) 將自動註冊，無需額外 ID；\n• Chrome / Edge 請在擴充功能管理頁面載入 browser_extension 目錄後，複製 32 位擴充 ID 填入下方（可逗號分隔多個）。';

  @override
  String get settingsNmhDialogFieldLabel => 'Chrome / Edge 擴充 ID（32 位字母，選填）';

  @override
  String get settingsNmhDialogFieldHint =>
      '例如：abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => '寫入設定並註冊';

  @override
  String get settingsPairedBrowsersGroup => '已配對瀏覽器';

  @override
  String get settingsNoPairedBrowsers => '暫無已配對瀏覽器';

  @override
  String get settingsNoPairedBrowsersSubtitle =>
      '在瀏覽器擴充功能點擊連線時，將彈出 6 位配對碼進行首次綁定';

  @override
  String get settingsRevokeAuth => '撤銷授權';

  @override
  String get settingsImportExportGroup => '匯入與匯出';

  @override
  String get settingsImportPasswords => '匯入密碼檔案（CSV / JSON / TXT）';

  @override
  String get settingsImportPasswordsSubtitle =>
      '支援 Enpass、Chrome、Bitwarden 及 VaultPass 匯出檔案';

  @override
  String get settingsExportPasswords => '匯出密碼（選擇檔案格式）';

  @override
  String get settingsExportPasswordsSubtitle =>
      '支援 .vpx 加密備份與 .json / .csv / .txt（需驗證主密碼）';

  @override
  String get settingsThemeTitle => '介面主題';

  @override
  String get settingsThemeSystem => '跟隨系統';

  @override
  String get settingsThemeLight => '淺色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsAccentTitle => '主題強調色';

  @override
  String get settingsAccentBlue => '深海藍';

  @override
  String get settingsAccentIndigo => '極光靛';

  @override
  String get settingsAccentEmerald => '翡翠綠';

  @override
  String get settingsAccentTeal => '曜石青';

  @override
  String get settingsLanguage => '介面語言';

  @override
  String get settingsLanguageSubtitle => '切換應用顯示語言，立即生效';

  @override
  String get languageFollowSystem => '跟隨系統';

  @override
  String get settingsPasswordGeneratorTitle => '強密碼產生器';

  @override
  String get settingsPasswordGeneratorSubtitle => '隨機高熵密碼與易記短語產生';

  @override
  String get settingsAboutTitle => 'VaultPass 跨平台密碼管理器';

  @override
  String get settingsAboutEngineNative => 'Rust 原生加密引擎 (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart => 'Dart 相容加密引擎';

  @override
  String get categoryLogin => '登入';

  @override
  String get categoryCreditCard => '信用卡';

  @override
  String get categoryIdentity => '身分';

  @override
  String get categorySecureNote => '備忘錄';

  @override
  String get categoryPassword => '密碼';

  @override
  String get categoryBankAccount => '財務';

  @override
  String get categoryLicense => '授權';

  @override
  String get categoryPassport => '旅遊 / 護照';

  @override
  String get categoryComputer => '電腦';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get categoryMisc => '雜項';

  @override
  String get categoryPasskey => '金鑰';

  @override
  String get auditStrongLabel => '非常好';

  @override
  String get auditStrongDesc => '高強度且無重複與老化風險的密碼';

  @override
  String get auditBreachedLabel => '已外洩';

  @override
  String get auditBreachedDesc => '在已知公開資料外洩庫中出現過的密碼';

  @override
  String get auditWeakLabel => '弱';

  @override
  String get auditWeakDesc => '長度不足 10 位或熵值過低的密碼';

  @override
  String get auditSimilarLabel => '相似';

  @override
  String get auditSimilarDesc => '與其他項目重複或高度相似的密碼';

  @override
  String get auditOldLabel => '長期未換';

  @override
  String get auditOldDesc => '超過 180 天未更換的密碼';

  @override
  String get auditMissing2faLabel => '缺失 2FA';

  @override
  String get auditMissing2faDesc => '尚未綁定動態驗證碼的登入項目';

  @override
  String get auditExpiringLabel => '已過期';

  @override
  String get auditExpiringDesc => '60 天內到期或已過期的銀行卡與證件';

  @override
  String get sortTitle => '標題';

  @override
  String get sortChineseFirstChar => '中文首字';

  @override
  String get sortUpdatedAt => '更新時間';

  @override
  String get sortCreatedAt => '建立時間';

  @override
  String get browseAllItems => '全部項目';

  @override
  String get browseFavorites => '我的最愛';

  @override
  String get browseCategory => '類別';

  @override
  String get browseAudit => '安全稽核';

  @override
  String get sidebarOther => '其他';

  @override
  String get sidebarTotp => '一次性代碼';

  @override
  String get sidebarAttachments => '附件';

  @override
  String get sidebarArchived => '已封存';

  @override
  String get sidebarTrash => '已丟棄';

  @override
  String get sidebarHome => '首頁';

  @override
  String get sidebarCategories => '類別';

  @override
  String get sidebarTags => '標籤';

  @override
  String get sidebarNoTags => '暫無標籤';

  @override
  String get sidebarAudit => '稽核';

  @override
  String get sidebarSwitchVaultTooltip => '切換或解鎖保險庫';

  @override
  String get sidebarAllUnlockedVaults => '全部已解鎖保險庫';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name（已鎖定）';
  }

  @override
  String get sidebarNewVault => '新增保險庫';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return '全部已解鎖 ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => '主保險庫';

  @override
  String get sidebarLocalOffline => '本機離線';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return '解鎖「$name」';
  }

  @override
  String get sidebarPinWrong => 'PIN 碼錯誤';

  @override
  String get sidebarMasterWrong => '主密碼錯誤';

  @override
  String get sidebarQuickUnlockFailed => '快捷解鎖未通過';

  @override
  String get sidebarSwitchToMaster => '改用主密碼解鎖';

  @override
  String get sidebarSwitchToPin => '改用快捷 PIN 碼解鎖';

  @override
  String get sidebarUnlockWithWindowsHello => 'Windows Hello 解鎖';

  @override
  String get sidebarUnlockWithBiometric => '生物辨識解鎖';

  @override
  String get sidebarUnlocking => '解鎖中...';

  @override
  String get sidebarUnlock => '解鎖';

  @override
  String get labelPinCode => 'PIN 碼';

  @override
  String get labelMasterPassword => '主密碼';

  @override
  String get tooltipShowContent => '顯示內容';

  @override
  String get tooltipHideContent => '隱藏內容';

  @override
  String get unlockUseMasterPassword => '使用主密碼解鎖';

  @override
  String get unlockUsePin => '使用 PIN 碼解鎖';

  @override
  String get unlockWithWindowsHello => '使用 Windows Hello 解鎖';

  @override
  String get unlockWithFingerprintOrFace => '使用指紋 / 臉部解鎖';

  @override
  String get unlockBiometricGeneric => '生物辨識解鎖';

  @override
  String get unlockRestoreFromWebDav => '從 WebDAV 還原其他保險庫';

  @override
  String unlockPendingAutofillBanner(String target) {
    return '正在為 $target 自動填充憑證';
  }

  @override
  String get unlockSwitchVaultTooltip => '切換保險庫';

  @override
  String get unlockBlockLoadingSettings => '正在載入安全設定...';

  @override
  String get unlockBlockOsRebooted => '偵測到系統已重新啟動，為保障安全請先輸入主密碼解鎖';

  @override
  String get unlockBlockAppRestarted => '應用重新啟動後，為保障安全請先輸入主密碼解鎖';

  @override
  String get onboardingDefaultVaultName => '個人保險庫';

  @override
  String get onboardingSubtitle => '離線優先 · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro => '你的所有密碼均在本機加密儲存，不依賴中心伺服器。請設定主密碼——忘記主密碼將無法還原資料。';

  @override
  String get onboardingVaultNameLabel => '保險庫名稱';

  @override
  String get onboardingMasterPwdLabel => '設定主密碼';

  @override
  String get onboardingConfirmPwdLabel => '確認主密碼';

  @override
  String get onboardingPwdTooShort => '主密碼建議至少 8 個字元';

  @override
  String get onboardingPwdMismatch => '兩次輸入的主密碼不一致';

  @override
  String get onboardingEnableWinHello => '啟用 Windows Hello 快捷解鎖（選填）';

  @override
  String get onboardingEnableBiometric => '啟用指紋 / 臉部快速解鎖';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      '可能允許系統 PIN 解鎖；重新開機或重啟軟體後仍強制要求主密碼';

  @override
  String get onboardingEnableBiometricSubtitle =>
      '使用系統安全硬體金鑰庫保管解鎖憑證（重新開機後仍需先驗證主密碼）';

  @override
  String get onboardingCreatingBtn => '正在衍生金鑰...';

  @override
  String get onboardingCreateBtn => '建立保險庫並開始';

  @override
  String get onboardingRestoreVpxBtn => '從 .vpx 加密備份還原';

  @override
  String get onboardingRestoreWebDavBtn => '從 WebDAV 雲端還原';

  @override
  String get onboardingPickVpxTitle => '選擇 .vpx 加密備份檔案';

  @override
  String get onboardingBackupPwdDialogTitle => '輸入備份主密碼';

  @override
  String get onboardingBackupPwdHint => '輸入該 .vpx 保險庫的主密碼';

  @override
  String get onboardingRestoreAction => '還原';

  @override
  String onboardingRestoreFailed(String error) {
    return '還原失敗: $error';
  }

  @override
  String get menuFile => '檔案';

  @override
  String get menuFileNewVault => '新增保險庫...';

  @override
  String get menuFileImport => '匯入密碼檔案 (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => '匯出密碼...';

  @override
  String get menuFileLockNow => '立即鎖定';

  @override
  String get menuView => '檢視';

  @override
  String get menuViewLight => '淺色模式';

  @override
  String get menuViewDark => '深色模式';

  @override
  String get menuViewSystemTheme => '跟隨系統主題';

  @override
  String get menuViewSortTitle => '依標題排序';

  @override
  String get menuViewSortChinese => '依中文首字排序';

  @override
  String get menuViewSortUpdated => '依更新時間排序';

  @override
  String get menuViewSortCreated => '依建立時間排序';

  @override
  String get menuViewShowItemCount => '顯示項目計數';

  @override
  String get menuViewHideSensitive => '隱藏敏感';

  @override
  String get menuViewCategories => '類別';

  @override
  String get menuViewTags => '標籤';

  @override
  String get menuViewAuditInSidebar => '在側欄稽核';

  @override
  String get menuViewShowOldPasswords => '顯示舊密碼';

  @override
  String get menuViewOthers => '其他';

  @override
  String get menuViewPrevGroup => '上一組';

  @override
  String get menuViewNextGroup => '下一組';

  @override
  String get menuItem => '項目';

  @override
  String get menuItemDuplicate => '複製';

  @override
  String get menuItemArchive => '封存';

  @override
  String get menuItemUnarchive => '取消封存';

  @override
  String get menuItemTrash => '移到垃圾桶';

  @override
  String get menuItemCopyUsername => '複製使用者名稱';

  @override
  String get menuItemCopyEmail => '複製電子郵件';

  @override
  String get menuItemCopyPassword => '複製密碼';

  @override
  String get menuItemShowPassword => '顯示密碼';

  @override
  String get menuItemHidePassword => '隱藏密碼';

  @override
  String get menuItemCopyUrl => '複製 URL';

  @override
  String get menuItemCopyOtp => '複製 OTP';

  @override
  String get menuItemLaunchUrl => '啟動 URL';

  @override
  String get menuItemChangeCategory => '變更類別';

  @override
  String get menuItemAddToVault => '新增至保險庫';

  @override
  String get menuTools => '工具';

  @override
  String get menuToolsBreachCheck => '連線外洩偵測 (k-匿名)';

  @override
  String get menuHelp => '說明';

  @override
  String get menuHelpAbout => '關於 VaultPass';

  @override
  String get homeCreateVaultHint => '保險庫名稱（如：工作）';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• 離線優先跨平台密碼管理器（Argon2id + AES-256-GCM · $engine）\n• 支援多保險庫隔離、TOTP 2FA、$templateCount 套熱門登入範本、WebDAV 端對端加密同步與 k-匿名外洩偵測。';
  }

  @override
  String get homeAboutEngineNative => 'Rust 原生加密引擎';

  @override
  String get homeAboutEngineDart => 'Dart 相容加密引擎';

  @override
  String get homeSaveCredUnknownApp => '未知應用';

  @override
  String get homeSaveCredUpdateTitle => '更新或儲存憑證';

  @override
  String get homeSaveCredNewTitle => '儲存新憑證到 VaultPass';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return '（帳號：$username）';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return '偵測到來自「$target」的登入憑證$account。\n\n本機已存在項目「$existingTitle」，是否更新其密碼或另存為新項目？';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return '偵測到來自「$target」的登入憑證$account。\n\n是否將其儲存到目前保險庫？';
  }

  @override
  String get homeSaveCredIgnore => '忽略';

  @override
  String get homeSaveCredSaveNew => '另存為新項目';

  @override
  String get homeSaveCredUpdateBtn => '更新密碼';

  @override
  String get homeSaveCredSaveBtn => '前往儲存';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return '已更新「$title」的密碼';
  }

  @override
  String get homeToolbarGeneratePwd => '產生密碼';

  @override
  String get homeToolbarLockTooltip => '立即鎖定';

  @override
  String get homeToolbarNavTooltip => '開啟導覽列';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return '已將「$title」的類別變更為「$category」';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count 個項目';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return '已將「$title」新增至保險庫「$vaultName」';
  }

  @override
  String homeDuplicatedToast(String title) {
    return '已複製項目「$title」';
  }

  @override
  String homeUnarchivedToast(String title) {
    return '已取消封存「$title」';
  }

  @override
  String homeArchivedToast(String title) {
    return '已封存「$title」';
  }

  @override
  String homeTrashedToast(String title) {
    return '已將「$title」移到垃圾桶';
  }

  @override
  String get homeInvalidUrlToast => '無法開啟無效網址';

  @override
  String get homeTabItems => '項目';

  @override
  String get homeTabTotp => '驗證碼';

  @override
  String homeClipboardBanner(int seconds) {
    return '剪貼簿敏感資料將於 $seconds 秒後自動清空';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return '已複製「$label」（$seconds 秒後自動清除）';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return '已複製「$label」';
  }

  @override
  String get dashboardBadge => 'VaultPass 離線加密版';

  @override
  String get dashboardSecurityScore => '安全分數';

  @override
  String get dashboardScoreExcellent => '優';

  @override
  String get dashboardScoreGood => '良';

  @override
  String get dashboardScoreFair => '中';

  @override
  String get dashboardScoreLow => '低';

  @override
  String get dashboardScoreExplainLink => '這個分數是什麼意思?';

  @override
  String get dashboardScoreDialogTitle => '安全分數計算說明';

  @override
  String get dashboardScoreDialogBody =>
      '安全分數基於所有活躍密碼項目的綜合安全性計算：\n\n• 弱密碼、重複或高度相似密碼、超過 180 天未更新密碼以及未啟用兩步驗證 (2FA) 都會降低分數。\n• 點擊「已外洩」卡片可按需透過 HaveIBeenPwned k-匿名協定線上偵測密碼是否出現在公開資料外洩庫中（僅發送 SHA-1 雜湊前 5 位前綴，明文密碼與完整雜湊永不離開本機裝置）。';

  @override
  String get dashboardTotalItems => '項目總數';

  @override
  String dashboardBreachCheckedAt(String time) {
    return '外洩偵測: $time';
  }

  @override
  String get dashboardCardSuffix => '項目';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return '偵測 $completed/$total';
  }

  @override
  String get dashboardChecking => '偵測中...';

  @override
  String get dashboardCheckOnline => '連線偵測';

  @override
  String get dashboardRecheck => '重新偵測';

  @override
  String get dashboardStrongDialogTitle => '非常好項目';

  @override
  String get dashboardBreachedDialogTitle => '已外洩項目（k-匿名線上偵測）';

  @override
  String get dashboardBreachedDialogPrivacy =>
      '隱私保障：僅向 HaveIBeenPwned 發送密碼 SHA-1 雜湊的前 5 位字元，在本機完成完整比對，伺服器無法得知您的密碼。';

  @override
  String dashboardLastCheckTime(String time) {
    return '上次偵測：$time';
  }

  @override
  String get dashboardWeakDialogTitle => '弱密碼項目';

  @override
  String get dashboardSimilarDialogTitle => '相似 / 重複項目';

  @override
  String get dashboardMissing2faDialogTitle => '未開啟兩步驗證';

  @override
  String get dashboardOldDialogTitle => '長期未更換密碼';

  @override
  String get dashboardExpiringDialogTitle => '即將過期卡證';

  @override
  String get dashboardTotpCardLabel => '動態驗證碼';

  @override
  String get dashboardTotpDialogTitle => '支援 TOTP 2FA';

  @override
  String get dashboardTotpDialogBody =>
      '已綁定 RFC 6238 動態驗證碼金鑰，可點擊檢視即時 6/8 位一次性密碼。';

  @override
  String get listEmptyTrashTitle => '確認清空已丟棄項目？';

  @override
  String get listEmptyTrashBody => '清空後，已丟棄清單中的所有項目將被永久刪除且無法復原。';

  @override
  String get listEmptyTrashConfirm => '永久刪除';

  @override
  String listAutofillBanner(String target) {
    return '自動填充：$target';
  }

  @override
  String get listSortTooltip => '變更排序方式';

  @override
  String get listSortPrefix => '排序依據: ';

  @override
  String get listEmptyTrashState => '已丟棄清單為空';

  @override
  String get listEmptyArchivedState => '暫無已封存項目';

  @override
  String get listEmptyAttachmentsState => '暫無包含附件的項目';

  @override
  String get listEmptyPasskeyState => '暫無金鑰項目';

  @override
  String get listEmptyTotpState => '暫無一次性代碼項目';

  @override
  String get listEmptyGenericState => '暫無符合項目';

  @override
  String itemAttachmentCount(int count) {
    return '$count 個附件';
  }

  @override
  String get listCopyPasswordTooltip => '複製密碼';

  @override
  String get listCopiedPasswordToast => '已複製密碼到剪貼簿';

  @override
  String get detailPreviewCopyContent => '複製內容';

  @override
  String detailPreviewFailed(String error) {
    return '附件解密預覽失敗: $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return '匯出加密附件「$fileName」';
  }

  @override
  String detailExportAttDone(String path) {
    return '已解密匯出到: $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return '匯出附件失敗: $error';
  }

  @override
  String get detailAddAttPickerTitle => '選擇要加密附加的檔案（最大 50 MB）';

  @override
  String get detailAttTooLarge => '單個加密附件不能超過 50 MB';

  @override
  String detailAttAddedToast(String fileName) {
    return '已加密附加「$fileName」';
  }

  @override
  String detailAttAddFailed(String error) {
    return '附加失敗: $error';
  }

  @override
  String get detailDeleteAttTitle => '刪除加密附件';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return '確定刪除附件「$fileName」？刪除後本機分塊密文將被徹底清除。';
  }

  @override
  String detailHistoryTitle(int count) {
    return '歷史密碼記錄 ($count)';
  }

  @override
  String get detailHistoryEmpty => '暫無歷史密碼變更記錄';

  @override
  String get detailHistoryCopyLabel => '歷史密碼';

  @override
  String get detailFavoriteTooltip => '收藏';

  @override
  String get detailUnfavoriteTooltip => '取消收藏';

  @override
  String get detailMenuHistory => '檢視歷史密碼';

  @override
  String get detailMenuRestore => '還原項目';

  @override
  String get detailMenuDeletePerm => '永久刪除';

  @override
  String get detailMenuMoveTrash => '移至已丟棄';

  @override
  String get detailBackHomeTooltip => '返回首頁看板';

  @override
  String get detailNotFound => '項目不存在或已被移除';

  @override
  String get detailBackHomeBtn => '返回首頁';

  @override
  String get detailArchivedBanner => '此項目已封存';

  @override
  String detailBreachWarning(int count) {
    return '安全警告：此密碼在公開資料外洩記錄中已出現 $count 次，建議立即更換為高強度隨機密碼！';
  }

  @override
  String detailAutofillTo(String target) {
    return '一鍵填充到 $target';
  }

  @override
  String get detailTotpSubtitle => '動態兩步驗證碼 (TOTP)';

  @override
  String get detailTotpCopyLabel => '驗證碼';

  @override
  String detailAttHeader(int count) {
    return '加密附件 ($count)';
  }

  @override
  String get detailAttAddBtn => '新增附件';

  @override
  String get detailAttEmptyHint => '尚未附加檔案，可點擊右側新增護照/私鑰/復原碼等 64KB 分塊加密附件';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks 塊 AES-GCM · ';
  }

  @override
  String get detailAttPreviewTooltip => '記憶體解密預覽';

  @override
  String get detailAttExportTooltip => '解密匯出';

  @override
  String get detailAttDeleteTooltip => '刪除附件';

  @override
  String detailLastUpdated(String time) {
    return '最後更新：$time';
  }

  @override
  String get assistantTitle => 'VaultPass 助手';

  @override
  String get assistantLockTooltip => '鎖定保險庫';

  @override
  String get assistantExpandMainTooltip => '展開主視窗';

  @override
  String get assistantHideToTrayTooltip => '隱藏到系統匣 (Esc)';

  @override
  String get assistantSearchHint => '搜尋網站 / 使用者名稱 / 標籤...';

  @override
  String get assistantEmptyVault => '目前保險庫暫無可用項目';

  @override
  String get assistantNoMatches => '未找到符合的項目';

  @override
  String get assistantCopyAccountTooltip => '複製帳號 (Ctrl+U)';

  @override
  String get assistantCopyPasswordTooltip => '複製密碼 (Enter)';

  @override
  String get assistantCopyTotpTooltip => '複製 2FA 驗證碼 (Ctrl+T)';

  @override
  String get assistantFooterHint =>
      'Enter 密碼 · Ctrl+U 帳號 · Ctrl+T 2FA · Esc 隱藏';

  @override
  String get assistantCopiedLabelPassword => '密碼';

  @override
  String get assistantCopiedLabelAccount => '帳號';

  @override
  String get assistantCopiedLabelTotp => '驗證碼';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return '已複製$label（$seconds 秒後清除）';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return '已複製$label';
  }

  @override
  String get addItemTitle => '新增項目';

  @override
  String get addItemSearchHint => '在所有類別中搜尋...';

  @override
  String get addItemDefault => '預設';

  @override
  String get addItemFromClipboard => '從剪貼簿新增項目';

  @override
  String get addItemClipboardEmpty => '剪貼簿為空';

  @override
  String get addItemClipboardNoteTitle => '剪貼簿備註';

  @override
  String get addItemNoMatch => '未找到符合的範本或類別';

  @override
  String get addItemCreateDefaultLogin => '建立預設登入';

  @override
  String editorNewTitle(String category) {
    return '新增$category';
  }

  @override
  String get editorEditTitle => '編輯項目';

  @override
  String get editorTitleLabel => '項目標題 *';

  @override
  String get editorTitleHint => '例如：GitHub、中國信託信用卡';

  @override
  String get editorTitleRequired => '請填寫項目標題';

  @override
  String editorSaveFailed(String error) {
    return '儲存失敗: $error';
  }

  @override
  String get editorDefaultLoginBadge => '預設登入';

  @override
  String get editorChangeTemplate => '更換範本';

  @override
  String get editorTargetVaultLabel => '儲存到保險庫';

  @override
  String get editorSectionFields => '欄位資訊';

  @override
  String get editorGeneratePasswordTooltip => '產生強密碼';

  @override
  String get editorImportTotpTooltip => '掃碼 / 識圖匯入 2FA';

  @override
  String get editorDeleteFieldTooltip => '刪除欄位';

  @override
  String get editorTotpHint => '貼上 Base32 金鑰或 otpauth://totp/... 連結';

  @override
  String get editorAddCustomField => '新增自訂欄位';

  @override
  String get editorCustomFieldName => '欄位名稱';

  @override
  String get editorCustomFieldType => '欄位類型';

  @override
  String get editorCustomFieldSensitive => '作為敏感資訊隱藏顯示';

  @override
  String get editorAddBtn => '新增';

  @override
  String get editorSectionTagsAttachments => '標籤與附件';

  @override
  String get editorTagsLabel => '標籤（支援逗號或分號分隔）';

  @override
  String get editorTagsHint => '例如：工作, 金融; 常用';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · 待儲存加密';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · 已分 $chunks 塊加密';
  }

  @override
  String get editorAttHint => '支援 64KB 分塊 AES-256-GCM 加密儲存證件照片、SSH 私鑰、復原碼等檔案';

  @override
  String get editorTotpInvalid => '未識別到有效的 TOTP 金鑰或 QR Code';

  @override
  String get editorTotpSelectTitle => '選擇要填入目前項目的 2FA 帳號';

  @override
  String editorTotpAccountFallback(int index) {
    return '帳號 #$index';
  }

  @override
  String get editorTotpFilledToast => '已填入 2FA 動態驗證碼設定';

  @override
  String get fieldTypeText => '文字';

  @override
  String get fieldTypeEmail => '電子郵件';

  @override
  String get fieldTypePhone => '手機號碼';

  @override
  String get fieldTypePassword => '密碼 / 機密';

  @override
  String get fieldTypeUrl => '網址';

  @override
  String get fieldTypeTotp => 'TOTP 金鑰';

  @override
  String get fieldTypePasskey => '金鑰 / Passkey';

  @override
  String get fieldTypeNote => '多行備忘';

  @override
  String get fieldLabelUsername => '使用者名稱 / 帳號';

  @override
  String get fieldLabelUsernameShort => '使用者名稱';

  @override
  String get fieldLabelEmail => '電子郵件';

  @override
  String get fieldLabelEmailFull => '電子信箱';

  @override
  String get fieldLabelPhone => '手機號碼';

  @override
  String get fieldLabelPassword => '密碼';

  @override
  String get fieldLabelUrl => '網址 (URL)';

  @override
  String get fieldLabelTotp => '動態驗證碼 (TOTP)';

  @override
  String get fieldLabelNote => '備註';

  @override
  String get fieldLabelHolder => '持卡人姓名';

  @override
  String get fieldLabelCardNumber => '卡號';

  @override
  String get fieldLabelCardExpiry => '有效期限 (MM/YY)';

  @override
  String get fieldLabelCvv => '安全碼 (CVV)';

  @override
  String get fieldLabelCardPin => '提款密碼 (PIN)';

  @override
  String get fieldLabelBank => '發卡銀行';

  @override
  String get fieldLabelBankName => '銀行名稱';

  @override
  String get fieldLabelBankOwner => '戶名';

  @override
  String get fieldLabelAccountNo => '銀行帳號';

  @override
  String get fieldLabelBranch => '開戶行 / Swift';

  @override
  String get fieldLabelBankPin => '查詢密碼 / 網銀 PIN';

  @override
  String get fieldLabelReservedPhone => '預留手機號';

  @override
  String get fieldLabelFullName => '姓名';

  @override
  String get fieldLabelIdNumber => '證件號碼';

  @override
  String get fieldLabelContactPhone => '聯絡電話';

  @override
  String get fieldLabelAddress => '居住地址';

  @override
  String get fieldLabelBirthday => '出生日期';

  @override
  String get fieldLabelSecureNoteContent => '加密筆記內容';

  @override
  String get fieldLabelProduct => '軟體名稱';

  @override
  String get fieldLabelLicenseKey => '序號 / 啟用碼';

  @override
  String get fieldLabelLicenseEmail => '授權信箱';

  @override
  String get fieldLabelLicenseUrl => '官網 / 下載位址';

  @override
  String get fieldLabelExpiryDate => '到期日期';

  @override
  String get fieldLabelSsid => '網路名稱 (SSID)';

  @override
  String get fieldLabelWifiPassword => 'Wi-Fi 密碼';

  @override
  String get fieldLabelWifiSecurity => '加密類型';

  @override
  String get fieldLabelRouterUrl => '路由器管理位址';

  @override
  String get fieldLabelAdminPassword => '管理員密碼';

  @override
  String get fieldLabelPassportHolder => '持照人姓名';

  @override
  String get fieldLabelPassportNo => '護照號碼';

  @override
  String get fieldLabelCountry => '簽發國家 / 地區';

  @override
  String get fieldLabelIssuedAt => '簽發日期';

  @override
  String get fieldLabelPassportExpiry => '有效期至 (YYYY-MM-DD)';

  @override
  String get fieldLabelRelatedUrl => '關聯網址 (URL)';

  @override
  String get fieldLabelHost => '主機名稱 / IP';

  @override
  String get fieldLabelOs => '作業系統';

  @override
  String get fieldLabelLoginPassword => '登入密碼';

  @override
  String get fieldLabelPort => '連接埠 / SSH';

  @override
  String get fieldLabelMiscAccount => '編號 / 帳號';

  @override
  String get fieldLabelMiscSecret => '機密內容';

  @override
  String get fieldLabelMiscUrl => '相關連結';

  @override
  String get fieldLabelPasskeyRpId => '網站 / 網域 (RP ID)';

  @override
  String get fieldLabelPasskeyId => '通行金鑰 / 公鑰';

  @override
  String get fieldLabelPasskeyPrivateKey => '私鑰 / 憑證金鑰';

  @override
  String get fieldLabelPasskeyRecovery => '復原碼';

  @override
  String get strengthEnterPassword => '請輸入密碼';

  @override
  String strengthPrefix(String level) {
    return '密碼強度：$level';
  }

  @override
  String get strengthVeryWeak => '極弱';

  @override
  String get strengthWeak => '弱';

  @override
  String get strengthFair => '一般';

  @override
  String get strengthStrong => '強';

  @override
  String get strengthVeryStrong => '極強';

  @override
  String get templatePickerTitle => '選擇登入範本';

  @override
  String get templatePickerSearchHint => '搜尋網站名稱、拼音或網址（如 Google、Steam）...';

  @override
  String get templatePickerEmpty => '未找到符合的登入範本';

  @override
  String get templatePickerNotFound => '未找到預設網站範本';

  @override
  String templatePickerCreateNamed(String name) {
    return '使用「$name」新增自訂登入';
  }

  @override
  String get templatePickerCustomTitle => '自訂登入（空白範本）';

  @override
  String get templatePickerCustomSubtitle => '手動輸入網站名稱與網址';

  @override
  String get auditTitle => '安全稽核';

  @override
  String get auditGoodEmpty => '狀態良好，無此類風險項目';

  @override
  String get auditScoreTitle => '密碼健康度評分';

  @override
  String auditTotalChecked(int count) {
    return '已偵測 $count 個包含密碼的項目';
  }

  @override
  String get auditCardWeakTitle => '弱密碼';

  @override
  String get auditCardWeakSubtitle => '長度不足 10 位或熵值過低';

  @override
  String get auditCardWeakGroup => '弱密碼項目';

  @override
  String get auditCardReusedTitle => '重複使用的密碼';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count 組密碼被多個網站共用';
  }

  @override
  String get auditCardReusedGroup => '重複密碼項目';

  @override
  String get auditCardOldTitle => '長期未更換密碼';

  @override
  String get auditCardOldSubtitle => '超過 180 天未更新';

  @override
  String get auditCardMissing2faTitle => '未開啟兩步驗證 (2FA)';

  @override
  String get auditCardMissing2faSubtitle => '登入項目尚未綁定 TOTP 金鑰';

  @override
  String get auditCardMissing2faGroup => '未開啟 2FA 的登入項';

  @override
  String get auditCardExpiringTitle => '即將過期或已過期證件/銀行卡';

  @override
  String get auditCardExpiringSubtitle => '60 天內到期';

  @override
  String get auditCardExpiringGroup => '即將過期的卡證';

  @override
  String get browseOpenMenuTooltip => '開啟分類選單';

  @override
  String get pwdGenTitle => '強密碼產生器';

  @override
  String get pwdGenRegenerate => '重新產生';

  @override
  String get pwdGenUseThis => '使用此密碼';

  @override
  String get pwdGenCopy => '複製密碼';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return '已複製密碼到剪貼簿（$seconds 秒後自動清除）';
  }

  @override
  String get pwdGenCopied => '已複製密碼到剪貼簿';

  @override
  String get pwdGenModeRandom => '隨機強密碼';

  @override
  String get pwdGenModePassphrase => '易記短語';

  @override
  String get pwdGenLengthLabel => '密碼長度';

  @override
  String pwdGenLengthValue(int length) {
    return '$length 位';
  }

  @override
  String get pwdGenUppercase => '包含大寫字母 (A-Z)';

  @override
  String get pwdGenLowercase => '包含小寫字母 (a-z)';

  @override
  String get pwdGenDigits => '包含數字 (0-9)';

  @override
  String get pwdGenSymbols => '包含特殊符號 (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous => '排除易混淆字元 (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => '單詞數量';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count 個';
  }

  @override
  String get pwdGenSeparatorLabel => '分隔符號';

  @override
  String get pwdGenSpace => '空格';

  @override
  String get pwdGenCapitalize => '首字母大寫';

  @override
  String get pwdGenIncludeNumber => '附加隨機數字';

  @override
  String get pwdGenWordlistHint => '詞表：EFF 7,776 詞標準詞庫（約 12.9 bits/詞）';

  @override
  String get totpScreenTitle => '動態驗證碼 (2FA)';

  @override
  String get totpImportTooltip => '掃碼 / 識圖匯入 2FA';

  @override
  String get totpManualAddTooltip => '手動新增帶 TOTP 的登入項';

  @override
  String get totpEmptyHint =>
      '暫無設定 TOTP 的項目。\n可直接掃描 QR Code、辨識截圖或貼上 otpauth:// 與 Google Authenticator 遷移連結匯入。';

  @override
  String totpCopiedToast(String title) {
    return '已複製 $title 驗證碼';
  }

  @override
  String get totpSheetTitle => '掃碼 / 匯入 2FA 動態驗證碼';

  @override
  String get totpSheetCameraTitle => '攝影機即時掃碼';

  @override
  String get totpSheetCameraSubtitle =>
      '掃描網頁 2FA QR Code 或 Google Authenticator 遷移碼';

  @override
  String get totpSheetClipboardTitle => '辨識剪貼簿截圖';

  @override
  String get totpSheetClipboardSubtitle => '使用 Win+Shift+S 擷取 QR Code 後點擊一鍵辨識';

  @override
  String get totpSheetFileTitle => '從圖片檔案辨識 QR Code';

  @override
  String get totpSheetFileSubtitle =>
      '支援 PNG / JPG / BMP / WebP 等常見 QR Code 截圖';

  @override
  String get totpSheetManualTitle => '貼上 otpauth:// 連結或 Base32 金鑰';

  @override
  String get totpSheetManualSubtitle => '也支援貼上 Google Authenticator 遷移連結';

  @override
  String get totpClipboardNoImage => '剪貼簿中沒有圖片，請先截圖（如 Win+Shift+S）再試';

  @override
  String get totpClipboardNoQr => '未能在剪貼簿截圖中辨識到 QR Code';

  @override
  String get totpPickImageTitle => '選擇包含 2FA QR Code 的圖片';

  @override
  String get totpFileNoQr => '未能在所選圖片中辨識到 QR Code';

  @override
  String get totpManualDialogTitle => '貼上 2FA 金鑰或 QR Code 連結';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/...、otpauth-migration://... 或 Base32 金鑰';

  @override
  String get totpManualParseBtn => '解析';

  @override
  String get totpDefaultLoginTitle => '2FA 登入項';

  @override
  String get totpInvalidData => '未識別到有效的 2FA QR Code 或遷移資料';

  @override
  String get totpHotpUnsupported => '僅偵測到 HOTP 計數器權杖，目前版本僅支援 TOTP 動態驗證碼';

  @override
  String get totpRecognizedTitle => '識別到 2FA 動態驗證碼';

  @override
  String get totpUnspecifiedIssuer => '未指定服務商';

  @override
  String get totpBindExistingBtn => '綁定到已有項目';

  @override
  String get totpCreateNewBtn => '新增登入項目';

  @override
  String totpCreatedWith2fa(String title) {
    return '已新增「$title」並啟用 2FA';
  }

  @override
  String get totpNoBindableItems => '目前沒有可綁定的已有項目，請先新增';

  @override
  String get totpSelectBindTitle => '選擇要綁定的項目';

  @override
  String totpBoundToItem(String title) {
    return '已為「$title」綁定 2FA 驗證碼';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Google Authenticator 批次遷移 ($count 項)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return '註：已自動略過 $count 個僅支援計數器的 HOTP 項目。';
  }

  @override
  String totpBatchImportBtn(int count) {
    return '匯入選中項目 ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return '成功批次匯入 $count 個 2FA 登入項目';
  }

  @override
  String get qrScannerTitle => '掃描 2FA QR Code';

  @override
  String get qrFlashOffTooltip => '關閉閃光燈';

  @override
  String get qrFlashOnTooltip => '開啟閃光燈';

  @override
  String get qrGalleryBtn => '相簿識圖';

  @override
  String get qrScannerHint =>
      '對準 2FA QR Code 或 Google Authenticator 遷移 QR Code';

  @override
  String webdavConfigTitle(String name) {
    return 'WebDAV 雲端同步 · $name';
  }

  @override
  String get webdavConfigInfo =>
      '所有資料在本機使用 AES-256-GCM 加密後才上傳至你的 WebDAV 伺服器（支援堅果雲、Synology NAS、Nextcloud 等）。';

  @override
  String get webdavPresetJianguoyun => '堅果雲預設';

  @override
  String get webdavPresetNextcloud => 'Nextcloud 範例';

  @override
  String get webdavServerUrlLabel => 'WebDAV 伺服器位址';

  @override
  String get webdavUsernameLabel => '使用者名稱 / 信箱';

  @override
  String get webdavPasswordLabel => '應用程式專用密碼 / WebDAV 密碼';

  @override
  String get webdavRemoteDirLabel => '遠端目錄路徑';

  @override
  String get webdavAutoSyncTitle => '變更後自動同步';

  @override
  String get webdavAutoSyncSubtitle => '新增、編輯或刪除項目後自動防抖上傳合併（建議開啟）';

  @override
  String get webdavTestBtn => '測試連線';

  @override
  String get webdavTestSuccess => 'WebDAV 連線測試成功！';

  @override
  String get webdavSaveAndSyncBtn => '儲存並立即同步';

  @override
  String get webdavRequireUrlAndUser => '請填寫 WebDAV 伺服器位址與使用者名稱';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return '已儲存並同步：拉取 $downloaded 項，上傳 $uploaded 項';
  }

  @override
  String get webdavRestoreTitle => '從 WebDAV 還原保險庫';

  @override
  String get webdavRestoreScanBtn => '掃描遠端保險庫 (.vpx / 增量目錄)';

  @override
  String get webdavRestoreScanningBtn => '正在掃描...';

  @override
  String webdavRestoreFoundCount(int count) {
    return '發現 $count 個遠端保險庫：';
  }

  @override
  String get webdavRestoreNoFiles => '目錄中暫未發現 .vpx 檔案，可在下方手動輸入保險庫檔名還原';

  @override
  String get webdavRestoreManualIdLabel => '手動輸入遠端檔名或保險庫 ID';

  @override
  String get webdavRestoreManualIdHint => '例如：6f1a2b3c-... 或 myvault.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => '保險庫主密碼';

  @override
  String get webdavRestoreMissingId => '請選擇或輸入要還原的遠端保險庫檔案 ID';

  @override
  String get webdavRestoreMissingPwd => '請輸入該保險庫的主密碼以解密驗證';

  @override
  String get webdavRestoreAction => '拉取並解鎖';

  @override
  String get webdavRestoreActionBusy => '正在還原...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return '已從 WebDAV 還原「$name」並關聯原同步 ID';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return '偵測到本機已存在同 ID 保險庫，已作為新副本「$name」匯入';
  }

  @override
  String get exportVerifyTitle => '匯出二次驗證';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return '保險庫：$vaultName\n匯出格式：$formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return '安全警告：$ext 為明文格式，不包含任何加密保護，匯出的所有密碼與 TOTP 金鑰均可直接讀取。請妥善保管並在遷移完成後徹底刪除！';
  }

  @override
  String get exportVerifyEncryptedDesc =>
      '匯出加密備份檔案前需要重新驗證主密碼，以防止他人趁裝置未鎖定時複製您的保險庫資料。';

  @override
  String get exportVerifyPwdLabel => '請輸入主密碼以繼續匯出';

  @override
  String get exportVerifyPwdWrong => '主密碼錯誤，請重新輸入';

  @override
  String get exportVerifyBtn => '驗證並匯出';

  @override
  String get exportVerifyingBtn => '正在驗證...';

  @override
  String get exportFormatTitle => '匯出密碼 — 選擇檔案格式';

  @override
  String exportFormatSubtitle(String name, int count) {
    return '目前保險庫「$name」共有 $count 筆有效記錄：';
  }

  @override
  String get exportBadgeEncrypted => '已加密';

  @override
  String get exportBadgePlaintext => '明文';

  @override
  String get exportNextVerifyBtn => '下一步（驗證主密碼）';

  @override
  String get exportLockedCancelled => '保險庫已鎖定，匯出已取消';

  @override
  String exportDialogTitleEncrypted(String label) {
    return '匯出$label';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return '匯出$label（明文請注意保密）';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return '已匯出 $label 到: $path';
  }

  @override
  String exportFailedToast(String error) {
    return '匯出失敗：$error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'VaultPass 加密保險庫備份 ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'VaultPass $label 匯出（明文請注意保密）';
  }

  @override
  String get importPickTitle => '選擇密碼匯入檔案（支援 CSV / JSON / TXT）';

  @override
  String get importVpxRedirect => '這是加密保險庫 (.vpx)，請在解鎖/歡迎頁使用「從 .vpx 加密備份還原」';

  @override
  String importUnsupportedExt(Object ext) {
    return '不支援匯入 .$ext 二進位檔案，請選擇 CSV、JSON 或 TXT 檔案';
  }

  @override
  String get importTooLarge => '匯入檔案過大（超過 50 MB）';

  @override
  String get importNoRecords => '未在檔案中識別到可匯入的密碼記錄，請檢查檔案內容';

  @override
  String importSuccessToast(int count, String format) {
    return '成功匯入 $count 筆記錄（識別格式：$format）';
  }

  @override
  String importFailedToast(String error) {
    return '匯入失敗：$error';
  }

  @override
  String get totpLiveCodeLabel => '目前動態驗證碼';

  @override
  String get totpInvalidConfigHint => '無法解析為有效的 TOTP 設定，請檢查金鑰或重新掃碼';

  @override
  String get totpMultiMigrationHint =>
      '偵測到多帳號遷移 QR Code，請點擊右側掃碼按鈕選擇單一帳號或前往動態驗證碼頁批次匯入';

  @override
  String get detailTotpSecretLabel => 'TOTP 金鑰設定';

  @override
  String get totpComputingPlaceholder => '計算中...';

  @override
  String get settingsGroupDiagnostics => '診斷與意見回饋';

  @override
  String get settingsDiagnosticLoggingTitle => '啟用本機診斷記錄';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      '將執行錯誤與診斷事件寫入去識別化記錄檔（不含密碼、金鑰或網址）';

  @override
  String get settingsViewDiagnosticsTitle => '檢視與匯出診斷記錄';

  @override
  String get settingsViewDiagnosticsSubtitle => '檢查已去識別化的執行記錄、匯出記錄檔或清除記錄';

  @override
  String get settingsGithubFeedbackTitle => '一鍵提交 GitHub 問題回饋';

  @override
  String get settingsGithubFeedbackSubtitle =>
      '自動匯入去識別化記錄與環境資訊，直達 GitHub Issue 頁面';

  @override
  String get menuHelpDiagnostics => '檢視診斷記錄';

  @override
  String get menuHelpFeedback => '提交 GitHub 回饋...';

  @override
  String get diagLogViewerTitle => '診斷記錄';

  @override
  String get diagLogStatusEnabled => '記錄功能已開啟';

  @override
  String get diagLogStatusDisabled => '記錄功能已關閉（僅記憶體快取）';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count 筆記錄 · $size';
  }

  @override
  String get diagLogEmptyHint => '尚無診斷記錄。若要排查問題，請先開啟本機診斷記錄並重現問題。';

  @override
  String get diagCopyLogs => '複製記錄';

  @override
  String get diagLogsCopiedToast => '去識別化診斷記錄已複製到剪貼簿';

  @override
  String get diagExportLogs => '匯出記錄';

  @override
  String get diagExportLogsDialogTitle => '匯出診斷記錄';

  @override
  String diagExportSuccessToast(String path) {
    return '診斷記錄已匯出至 $path';
  }

  @override
  String diagExportFailedToast(String error) {
    return '匯出診斷記錄失敗：$error';
  }

  @override
  String get diagClearLogs => '清除記錄';

  @override
  String get diagLogsClearedToast => '已清除診斷記錄';

  @override
  String get diagSubmitToGithub => '提交到 GitHub 回饋';

  @override
  String get feedbackGithubTitle => '提交 GitHub 問題回饋';

  @override
  String get feedbackTypeBug => 'Bug 回報';

  @override
  String get feedbackTypeFeature => '功能建議';

  @override
  String get feedbackTitleLabel => '回饋標題（選填）';

  @override
  String get feedbackTitleHint => '簡要說明遇到的問題或建議';

  @override
  String get feedbackDescLabel => '問題說明 / 重現步驟';

  @override
  String get feedbackDescHint => '請描述問題現象、重現步驟或改進建議...';

  @override
  String get feedbackIncludeLogsTitle => '自動匯入診斷記錄（已去識別化）';

  @override
  String get feedbackIncludeLogsSubtitle =>
      '自動移除密碼、金鑰、TOTP、電子郵件、網址與使用者目錄後附帶於回饋內容';

  @override
  String get feedbackImportLogFile => '匯入外部記錄檔...';

  @override
  String get feedbackImportLogFileDialogTitle => '選擇要匯入的記錄檔';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return '已匯入 $name（$lines 行）';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return '讀取記錄檔失敗：$error';
  }

  @override
  String get feedbackLoggingOffBanner => '目前未開啟本機診斷記錄且無快取記錄，建議先開啟後再重現問題。';

  @override
  String get feedbackEnableLoggingNow => '立即開啟';

  @override
  String feedbackLogsLineCount(int lines) {
    return '目前將附帶 $lines 行去識別化記錄';
  }

  @override
  String get feedbackNoLogsWillAttach => '目前無可用記錄，將僅附帶環境資訊';

  @override
  String get feedbackOpenGithubBtn => '一鍵匯入並開啟 GitHub';

  @override
  String get feedbackOpenedToast => '已開啟 GitHub 回饋頁面，完整內容亦已複製到剪貼簿';

  @override
  String get feedbackOpenedTruncatedToast =>
      '已開啟 GitHub 回饋頁面（記錄較長已於 URL 中截斷，完整內容已複製到剪貼簿可直接貼上）';

  @override
  String get feedbackLaunchFailedToast =>
      '無法開啟瀏覽器，完整回饋內容已複製到剪貼簿，請手動前往 GitHub Issues 貼上提交';

  @override
  String get editorVaultLockedError => '保險庫已鎖定';

  @override
  String get editorDiscardTitle => '放棄未儲存的變更？';

  @override
  String get editorDiscardMessage => '目前有未儲存的變更，離開後將遺失這些修改。';

  @override
  String get editorDiscardBtn => '放棄變更';

  @override
  String get settingsAutofillOpenFailed => '無法開啟系統自動填寫設定，請在系統設定中手動啟用 VaultPass';

  @override
  String importSkippedSuffix(Object count) {
    return '（已略過 $count 筆無效或已刪除紀錄）';
  }

  @override
  String get feedbackLogTooLarge => '檔案超過 5 MB 大小限制';

  @override
  String get exportFormatVpxLabel => '加密備份 (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Argon2id + AES-256-GCM 端對端加密，完整保留全部資料，建議用於備份與跨裝置遷移';

  @override
  String get exportFormatJsonLabel => 'JSON 檔案 (.json)';

  @override
  String get exportFormatJsonDesc => '結構化明文，完整保留類別、自訂欄位、標籤與收藏狀態';

  @override
  String get exportFormatCsvLabel => 'CSV 表格 (.csv)';

  @override
  String get exportFormatCsvDesc =>
      '通用明文表格（UTF-8 含 BOM，Excel 可直接開啟無亂碼），相容主流密碼管理器';

  @override
  String get exportFormatTxtLabel => '純文字 (.txt)';

  @override
  String get exportFormatTxtDesc => '依項目分塊排版，便於人工查閱、列印封存或重新匯入 VaultPass';

  @override
  String get templateGroupTechAndCloud => '科技與雲端';

  @override
  String get templateGroupSocial => '社交與社群';

  @override
  String get templateGroupShoppingAndPay => '購物與支付';

  @override
  String get templateGroupGaming => '遊戲平台';

  @override
  String get templateGroupMedia => '影音娛樂';

  @override
  String get templateGroupDevAndWork => '開發與辦公';

  @override
  String get pwdWarn1 => '連續鍵盤按鍵路徑極易被猜測';

  @override
  String get pwdWarn2 => '短鍵盤規律組合容易被猜測';

  @override
  String get pwdWarn3 => '單字元重複（如 aaa）極易被破解';

  @override
  String get pwdWarn4 => '重複片段組合僅略強於簡單重複';

  @override
  String get pwdWarn5 => '屬於全球 Top-10 高危常見密碼';

  @override
  String get pwdWarn6 => '屬於全球 Top-100 常見弱密碼';

  @override
  String get pwdWarn7 => '屬於非常常見的弱密碼';

  @override
  String get pwdWarn8 => '與常見弱密碼高度相似';

  @override
  String get pwdWarn9 => '連續字母或數字序列（如 abc / 1234）易被猜測';

  @override
  String get pwdWarn10 => '包含近期年份容易被猜中';

  @override
  String get pwdWarn11 => '單個常見英文單字易被字典攻擊';

  @override
  String get pwdWarn12 => '包含常見日期模式容易被猜中';

  @override
  String get pwdWarn13 => '純姓名或常見姓氏組合易被猜中';

  @override
  String get pwdWarn14 => '包含常見人名或姓氏';

  @override
  String get pwdWarn15 => '屬於常見弱密碼，極易被字典攻擊破解';

  @override
  String get pwdWarn16 => '包含常見弱密碼詞根、鍵盤路徑或年份組合，容易被猜解';

  @override
  String get settingsCheckUpdateTitle => '檢查更新';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return '目前版本 v$version · 從 GitHub Releases 檢查最新版本';
  }

  @override
  String get settingsCheckUpdateChecking => '正在檢查更新...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return '目前已是最新版本 (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return '發現新版本 v$version，點擊查看更新詳情與下載';
  }

  @override
  String get settingsCheckUpdateBadgeNew => '有新版本';

  @override
  String get settingsCheckUpdateActionRetry => '重試';

  @override
  String get menuHelpCheckUpdate => '檢查更新...';

  @override
  String get updateDialogTitle => '檢查更新';

  @override
  String get updateDialogAvailableTitle => '發現新版本';

  @override
  String get updateDialogUpToDateTitle => '已是最新版本';

  @override
  String get updateDialogFailedTitle => '檢查更新失敗';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return '目前版本 v$current → 最新版本 v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return '發布時間：$date';
  }

  @override
  String get updateDialogReleaseNotesLabel => '更新說明';

  @override
  String get updateDialogNoReleaseNotes => '本次發布未附帶更新說明。';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return '下載安裝包 ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => '前往 GitHub 發布頁';

  @override
  String get updateDialogRecheckBtn => '重新檢查';

  @override
  String updateUpToDateToast(String version) {
    return '目前已是最新版本 (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast => '無法開啟瀏覽器，下載連結已複製到剪貼簿';

  @override
  String get updateErrorNetwork => '網路連線失敗，無法存取 GitHub 更新服務';

  @override
  String get updateErrorTimeout => '檢查更新逾時，請稍後重試';

  @override
  String get updateErrorRateLimited => 'GitHub API 請求頻率受限，請稍後再試';

  @override
  String get updateErrorNoRelease => '暫未找到已發布的版本';

  @override
  String updateErrorHttp(int code) {
    return '更新服務回傳異常狀態 (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse => '無法解析版本更新資訊';
}
