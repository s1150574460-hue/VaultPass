import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('ja'),
    Locale('ko'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In zh, this message translates to:
  /// **'VaultPass'**
  String get appTitle;

  /// No description provided for @actionCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get actionCancel;

  /// No description provided for @actionConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get actionConfirm;

  /// No description provided for @actionSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get actionSave;

  /// No description provided for @actionSaving.
  ///
  /// In zh, this message translates to:
  /// **'保存中...'**
  String get actionSaving;

  /// No description provided for @actionClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get actionClose;

  /// No description provided for @actionDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get actionDelete;

  /// No description provided for @actionCreate.
  ///
  /// In zh, this message translates to:
  /// **'创建'**
  String get actionCreate;

  /// No description provided for @actionEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get actionEdit;

  /// No description provided for @actionCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get actionCopy;

  /// No description provided for @actionGotIt.
  ///
  /// In zh, this message translates to:
  /// **'知道了'**
  String get actionGotIt;

  /// No description provided for @actionNewItem.
  ///
  /// In zh, this message translates to:
  /// **'新项目'**
  String get actionNewItem;

  /// No description provided for @actionFill.
  ///
  /// In zh, this message translates to:
  /// **'填充'**
  String get actionFill;

  /// No description provided for @actionSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get actionSearch;

  /// No description provided for @actionAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get actionAll;

  /// No description provided for @actionPopular.
  ///
  /// In zh, this message translates to:
  /// **'热门'**
  String get actionPopular;

  /// No description provided for @actionClear.
  ///
  /// In zh, this message translates to:
  /// **'清空'**
  String get actionClear;

  /// No description provided for @trayShowMainWindow.
  ///
  /// In zh, this message translates to:
  /// **'打开 VaultPass 主窗口'**
  String get trayShowMainWindow;

  /// No description provided for @trayFloatingAssistant.
  ///
  /// In zh, this message translates to:
  /// **'悬浮快捷助手 (Ctrl+Alt+V)'**
  String get trayFloatingAssistant;

  /// No description provided for @trayLockNow.
  ///
  /// In zh, this message translates to:
  /// **'立即锁定保险库'**
  String get trayLockNow;

  /// No description provided for @trayExitApp.
  ///
  /// In zh, this message translates to:
  /// **'退出 VaultPass'**
  String get trayExitApp;

  /// No description provided for @browserPairingTitle.
  ///
  /// In zh, this message translates to:
  /// **'浏览器扩展安全配对请求'**
  String get browserPairingTitle;

  /// No description provided for @browserPairingClient.
  ///
  /// In zh, this message translates to:
  /// **'客户端：{clientName}'**
  String browserPairingClient(String clientName);

  /// No description provided for @browserPairingOrigin.
  ///
  /// In zh, this message translates to:
  /// **'来源：{origin}'**
  String browserPairingOrigin(String origin);

  /// No description provided for @browserPairingInstruction.
  ///
  /// In zh, this message translates to:
  /// **'请在浏览器扩展弹窗中输入以下 6 位动态配对码，完成 X25519 密钥交换：'**
  String get browserPairingInstruction;

  /// No description provided for @browserPairingAttempts.
  ///
  /// In zh, this message translates to:
  /// **'剩余可尝试次数：{attempts}（2 分钟内有效）'**
  String browserPairingAttempts(int attempts);

  /// No description provided for @browserPairingReject.
  ///
  /// In zh, this message translates to:
  /// **'拒绝 / 取消配对'**
  String get browserPairingReject;

  /// No description provided for @settingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTitle;

  /// No description provided for @settingsTitleSync.
  ///
  /// In zh, this message translates to:
  /// **'设置与同步'**
  String get settingsTitleSync;

  /// No description provided for @settingsCloseTooltip.
  ///
  /// In zh, this message translates to:
  /// **'关闭设置'**
  String get settingsCloseTooltip;

  /// No description provided for @settingsSectionSecurity.
  ///
  /// In zh, this message translates to:
  /// **'安全与自动填充'**
  String get settingsSectionSecurity;

  /// No description provided for @settingsSectionVaults.
  ///
  /// In zh, this message translates to:
  /// **'保险库管理'**
  String get settingsSectionVaults;

  /// No description provided for @settingsSectionBrowserIpc.
  ///
  /// In zh, this message translates to:
  /// **'浏览器扩展与安全 IPC'**
  String get settingsSectionBrowserIpc;

  /// No description provided for @settingsSectionBackup.
  ///
  /// In zh, this message translates to:
  /// **'备份与迁移'**
  String get settingsSectionBackup;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In zh, this message translates to:
  /// **'外观与关于'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsSwitchOn.
  ///
  /// In zh, this message translates to:
  /// **'开启'**
  String get settingsSwitchOn;

  /// No description provided for @settingsSwitchOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get settingsSwitchOff;

  /// No description provided for @settingsGroupDesktopRuntime.
  ///
  /// In zh, this message translates to:
  /// **'桌面与运行'**
  String get settingsGroupDesktopRuntime;

  /// No description provided for @settingsGroupSecurityLock.
  ///
  /// In zh, this message translates to:
  /// **'安全与锁定'**
  String get settingsGroupSecurityLock;

  /// No description provided for @settingsGroupAppearanceTools.
  ///
  /// In zh, this message translates to:
  /// **'外观与工具'**
  String get settingsGroupAppearanceTools;

  /// No description provided for @settingsGroupAbout.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get settingsGroupAbout;

  /// No description provided for @settingsAndroidAutofillTitle.
  ///
  /// In zh, this message translates to:
  /// **'Android 系统自动填充服务'**
  String get settingsAndroidAutofillTitle;

  /// No description provided for @settingsAndroidAutofillEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get settingsAndroidAutofillEnabled;

  /// No description provided for @settingsAndroidAutofillDisabled.
  ///
  /// In zh, this message translates to:
  /// **'未启用（点击前往系统开启）'**
  String get settingsAndroidAutofillDisabled;

  /// No description provided for @settingsAndroidAutofillRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新状态'**
  String get settingsAndroidAutofillRefresh;

  /// No description provided for @settingsAndroidAutofillGoEnable.
  ///
  /// In zh, this message translates to:
  /// **'去开启'**
  String get settingsAndroidAutofillGoEnable;

  /// No description provided for @settingsLaunchAtStartup.
  ///
  /// In zh, this message translates to:
  /// **'开机自启动'**
  String get settingsLaunchAtStartup;

  /// No description provided for @settingsLaunchAtStartupSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'登录 Windows 时自动在后台托盘启动 VaultPass'**
  String get settingsLaunchAtStartupSubtitle;

  /// No description provided for @settingsLaunchAtStartupFailed.
  ///
  /// In zh, this message translates to:
  /// **'设置开机自启动失败，请检查系统权限或安全软件拦截'**
  String get settingsLaunchAtStartupFailed;

  /// No description provided for @settingsMinimizeToTray.
  ///
  /// In zh, this message translates to:
  /// **'关闭窗口时最小化到系统托盘'**
  String get settingsMinimizeToTray;

  /// No description provided for @settingsMinimizeToTraySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'保持后台托盘驻留，可通过托盘图标或 Ctrl+Alt+V 随时唤起'**
  String get settingsMinimizeToTraySubtitle;

  /// No description provided for @settingsGlobalHotkey.
  ///
  /// In zh, this message translates to:
  /// **'全局快捷键唤起悬浮助手 (Ctrl+Alt+V)'**
  String get settingsGlobalHotkey;

  /// No description provided for @settingsGlobalHotkeySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'任意桌面应用中按下 Ctrl+Alt+V 快速搜索并复制账号、密码与 2FA'**
  String get settingsGlobalHotkeySubtitle;

  /// No description provided for @settingsGlobalHotkeyFailed.
  ///
  /// In zh, this message translates to:
  /// **'全局快捷键 Ctrl+Alt+V 注册失败，可能已被其他软件占用'**
  String get settingsGlobalHotkeyFailed;

  /// No description provided for @settingsOpenFloatingAssistant.
  ///
  /// In zh, this message translates to:
  /// **'打开桌面悬浮快捷助手'**
  String get settingsOpenFloatingAssistant;

  /// No description provided for @settingsOpenFloatingAssistantSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'切换为置顶紧凑小窗模式（Esc 可快速隐藏回托盘）'**
  String get settingsOpenFloatingAssistantSubtitle;

  /// No description provided for @settingsLockOnSystemLock.
  ///
  /// In zh, this message translates to:
  /// **'系统锁屏或休眠时自动锁定'**
  String get settingsLockOnSystemLock;

  /// No description provided for @settingsLockOnSystemLockSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'按下 Win+L 锁屏、切换桌面或系统进入睡眠/休眠时立即锁定保险库'**
  String get settingsLockOnSystemLockSubtitle;

  /// No description provided for @settingsFlagSecureAndroid.
  ///
  /// In zh, this message translates to:
  /// **'禁止截屏与最近任务预览'**
  String get settingsFlagSecureAndroid;

  /// No description provided for @settingsFlagSecureWindows.
  ///
  /// In zh, this message translates to:
  /// **'禁止截屏与屏幕录制保护'**
  String get settingsFlagSecureWindows;

  /// No description provided for @settingsFlagSecureAndroidSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'开启 Android FLAG_SECURE 保护敏感界面'**
  String get settingsFlagSecureAndroidSubtitle;

  /// No description provided for @settingsFlagSecureWindowsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'启用 Windows 窗口防捕获保护（使用远程桌面/虚拟显示器时请保持关闭，否则窗口不可见）'**
  String get settingsFlagSecureWindowsSubtitle;

  /// No description provided for @settingsRequireMasterOnStart.
  ///
  /// In zh, this message translates to:
  /// **'每次启动应用先验证主密码'**
  String get settingsRequireMasterOnStart;

  /// No description provided for @settingsRequireMasterOnStartSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'重新打开软件时禁止直接使用 PIN / 生物识别解锁（系统重启后始终强制主密码）'**
  String get settingsRequireMasterOnStartSubtitle;

  /// No description provided for @settingsAutoLockTitle.
  ///
  /// In zh, this message translates to:
  /// **'无操作自动锁定'**
  String get settingsAutoLockTitle;

  /// No description provided for @settingsMinutesCount.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟'**
  String settingsMinutesCount(int minutes);

  /// No description provided for @settingsNever.
  ///
  /// In zh, this message translates to:
  /// **'从不'**
  String get settingsNever;

  /// No description provided for @settingsClipboardClearTitle.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板自动清除'**
  String get settingsClipboardClearTitle;

  /// No description provided for @settingsSecondsCount.
  ///
  /// In zh, this message translates to:
  /// **'{seconds} 秒'**
  String settingsSecondsCount(int seconds);

  /// No description provided for @settingsCurrentVault.
  ///
  /// In zh, this message translates to:
  /// **'当前保险库 ({name})'**
  String settingsCurrentVault(String name);

  /// No description provided for @settingsAllVaults.
  ///
  /// In zh, this message translates to:
  /// **'全部保险库管理 ({count})'**
  String settingsAllVaults(int count);

  /// No description provided for @settingsBiometricDesktopTitle.
  ///
  /// In zh, this message translates to:
  /// **'Windows Hello 快捷解锁（含设备 PIN）'**
  String get settingsBiometricDesktopTitle;

  /// No description provided for @settingsBiometricMobileTitle.
  ///
  /// In zh, this message translates to:
  /// **'指纹 / 面容解锁'**
  String get settingsBiometricMobileTitle;

  /// No description provided for @settingsBackingDisabledAndroid.
  ///
  /// In zh, this message translates to:
  /// **'开启后将通过 Keystore + 生物识别芯片强绑定密钥（重启后强制主密码）'**
  String get settingsBackingDisabledAndroid;

  /// No description provided for @settingsBackingDisabledDesktop.
  ///
  /// In zh, this message translates to:
  /// **'开启后将通过 TPM / CNG 不可导出密钥封存解锁凭据（重启后强制主密码）'**
  String get settingsBackingDisabledDesktop;

  /// No description provided for @settingsBackingStrongbox.
  ///
  /// In zh, this message translates to:
  /// **'StrongBox 独立安全芯片绑定（重启系统后仍强制主密码）'**
  String get settingsBackingStrongbox;

  /// No description provided for @settingsBackingTee.
  ///
  /// In zh, this message translates to:
  /// **'Android TEE 硬件密钥库绑定（重启系统后仍强制主密码）'**
  String get settingsBackingTee;

  /// No description provided for @settingsBackingTpmCng.
  ///
  /// In zh, this message translates to:
  /// **'Windows TPM 2.0 硬件密钥绑定（重启系统后仍强制主密码）'**
  String get settingsBackingTpmCng;

  /// No description provided for @settingsBackingSoftwareCng.
  ///
  /// In zh, this message translates to:
  /// **'Windows CNG 不可导出密钥保护（设备无可用 TPM；重启后强制主密码）'**
  String get settingsBackingSoftwareCng;

  /// No description provided for @settingsBackingLegacy.
  ///
  /// In zh, this message translates to:
  /// **'旧版兼容模式（建议关闭并重新开启以升级硬件加密绑定）'**
  String get settingsBackingLegacy;

  /// No description provided for @settingsBackingDefault.
  ///
  /// In zh, this message translates to:
  /// **'重启系统后始终强制验证主密码'**
  String get settingsBackingDefault;

  /// No description provided for @settingsQuickPinTitle.
  ///
  /// In zh, this message translates to:
  /// **'PIN 码快捷解锁'**
  String get settingsQuickPinTitle;

  /// No description provided for @settingsQuickPinEnabledSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'已启用（自动锁定后打开应用时可直接输入 PIN 码解锁）'**
  String get settingsQuickPinEnabledSubtitle;

  /// No description provided for @settingsQuickPinDisabledSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'设置 4–16 位应用内 PIN 码，自动锁定后无需系统弹窗直接输入解锁'**
  String get settingsQuickPinDisabledSubtitle;

  /// No description provided for @settingsQuickPinDisabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已关闭快捷 PIN 码解锁'**
  String get settingsQuickPinDisabledToast;

  /// No description provided for @settingsQuickPinChange.
  ///
  /// In zh, this message translates to:
  /// **'修改快捷 PIN 码'**
  String get settingsQuickPinChange;

  /// No description provided for @settingsQuickPinSetupTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置快捷 PIN 码'**
  String get settingsQuickPinSetupTitle;

  /// No description provided for @settingsQuickPinChangeTitle.
  ///
  /// In zh, this message translates to:
  /// **'修改快捷 PIN 码'**
  String get settingsQuickPinChangeTitle;

  /// No description provided for @settingsQuickPinInputLabel.
  ///
  /// In zh, this message translates to:
  /// **'输入新 PIN 码（4–16 位）'**
  String get settingsQuickPinInputLabel;

  /// No description provided for @settingsQuickPinConfirmLabel.
  ///
  /// In zh, this message translates to:
  /// **'确认 PIN 码'**
  String get settingsQuickPinConfirmLabel;

  /// No description provided for @settingsQuickPinLengthError.
  ///
  /// In zh, this message translates to:
  /// **'PIN 码长度需为 4 至 16 位且不能全为空白'**
  String get settingsQuickPinLengthError;

  /// No description provided for @settingsQuickPinMismatchError.
  ///
  /// In zh, this message translates to:
  /// **'两次输入的 PIN 码不一致'**
  String get settingsQuickPinMismatchError;

  /// No description provided for @settingsQuickPinSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'快捷 PIN 码已保存'**
  String get settingsQuickPinSavedToast;

  /// No description provided for @settingsChangeMasterPassword.
  ///
  /// In zh, this message translates to:
  /// **'修改主密码'**
  String get settingsChangeMasterPassword;

  /// No description provided for @settingsChangeMasterPasswordTitle.
  ///
  /// In zh, this message translates to:
  /// **'修改「{name}」主密码'**
  String settingsChangeMasterPasswordTitle(String name);

  /// No description provided for @settingsCurrentMasterPassword.
  ///
  /// In zh, this message translates to:
  /// **'当前主密码'**
  String get settingsCurrentMasterPassword;

  /// No description provided for @settingsNewMasterPassword.
  ///
  /// In zh, this message translates to:
  /// **'新主密码（至少 8 位）'**
  String get settingsNewMasterPassword;

  /// No description provided for @settingsConfirmNewMasterPassword.
  ///
  /// In zh, this message translates to:
  /// **'确认新主密码'**
  String get settingsConfirmNewMasterPassword;

  /// No description provided for @settingsConfirmChange.
  ///
  /// In zh, this message translates to:
  /// **'确认修改'**
  String get settingsConfirmChange;

  /// No description provided for @settingsNewPasswordMismatchError.
  ///
  /// In zh, this message translates to:
  /// **'新密码需至少 8 位且两次输入一致'**
  String get settingsNewPasswordMismatchError;

  /// No description provided for @settingsMasterPasswordUpdated.
  ///
  /// In zh, this message translates to:
  /// **'主密码已更新'**
  String get settingsMasterPasswordUpdated;

  /// No description provided for @settingsWebDavConfig.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 云同步配置'**
  String get settingsWebDavConfig;

  /// No description provided for @settingsWebDavNeverSynced.
  ///
  /// In zh, this message translates to:
  /// **'尚未同步'**
  String get settingsWebDavNeverSynced;

  /// No description provided for @settingsWebDavLastSynced.
  ///
  /// In zh, this message translates to:
  /// **'上次同步: {time}'**
  String settingsWebDavLastSynced(String time);

  /// No description provided for @settingsSyncNow.
  ///
  /// In zh, this message translates to:
  /// **'立即同步此保险库'**
  String get settingsSyncNow;

  /// No description provided for @settingsSyncIncrementalDone.
  ///
  /// In zh, this message translates to:
  /// **'增量同步完成'**
  String get settingsSyncIncrementalDone;

  /// No description provided for @settingsSyncDone.
  ///
  /// In zh, this message translates to:
  /// **'同步完成'**
  String get settingsSyncDone;

  /// No description provided for @settingsSyncAttachmentDelta.
  ///
  /// In zh, this message translates to:
  /// **'，附件 ↓{down}/↑{up}'**
  String settingsSyncAttachmentDelta(int down, int up);

  /// No description provided for @settingsSyncResult.
  ///
  /// In zh, this message translates to:
  /// **'{prefix}：下载 {downloaded} 项，上传 {uploaded} 项{att}'**
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  );

  /// No description provided for @settingsSyncFailed.
  ///
  /// In zh, this message translates to:
  /// **'同步失败: {error}'**
  String settingsSyncFailed(String error);

  /// No description provided for @settingsCreateVaultMulti.
  ///
  /// In zh, this message translates to:
  /// **'创建新保险库（多库隔离）'**
  String get settingsCreateVaultMulti;

  /// No description provided for @settingsCreateVaultTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建保险库'**
  String get settingsCreateVaultTitle;

  /// No description provided for @settingsCreateVaultNameHint.
  ///
  /// In zh, this message translates to:
  /// **'保险库名称（如：工作、家庭）'**
  String get settingsCreateVaultNameHint;

  /// No description provided for @settingsMasterPwdMin8.
  ///
  /// In zh, this message translates to:
  /// **'主密码（至少 8 位）'**
  String get settingsMasterPwdMin8;

  /// No description provided for @settingsMasterPwdMin8Error.
  ///
  /// In zh, this message translates to:
  /// **'主密码至少需要 8 位字符'**
  String get settingsMasterPwdMin8Error;

  /// No description provided for @settingsRestoreFromWebDav.
  ///
  /// In zh, this message translates to:
  /// **'从 WebDAV 发现并恢复保险库'**
  String get settingsRestoreFromWebDav;

  /// No description provided for @settingsVaultUnlockedStatus.
  ///
  /// In zh, this message translates to:
  /// **'已解锁 ({count} 项)'**
  String settingsVaultUnlockedStatus(int count);

  /// No description provided for @settingsVaultLockedStatus.
  ///
  /// In zh, this message translates to:
  /// **'已锁定'**
  String get settingsVaultLockedStatus;

  /// No description provided for @settingsVaultUnlockTooltip.
  ///
  /// In zh, this message translates to:
  /// **'解锁保险库'**
  String get settingsVaultUnlockTooltip;

  /// No description provided for @settingsVaultSetPrimaryTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切换为主视图'**
  String get settingsVaultSetPrimaryTooltip;

  /// No description provided for @settingsVaultRenameTooltip.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get settingsVaultRenameTooltip;

  /// No description provided for @settingsVaultDeleteTooltip.
  ///
  /// In zh, this message translates to:
  /// **'删除保险库'**
  String get settingsVaultDeleteTooltip;

  /// No description provided for @settingsRenameVaultTitle.
  ///
  /// In zh, this message translates to:
  /// **'重命名保险库'**
  String get settingsRenameVaultTitle;

  /// No description provided for @settingsRenameVaultLabel.
  ///
  /// In zh, this message translates to:
  /// **'新保险库名称'**
  String get settingsRenameVaultLabel;

  /// No description provided for @settingsVaultNameEmptyError.
  ///
  /// In zh, this message translates to:
  /// **'保险库名称不能为空'**
  String get settingsVaultNameEmptyError;

  /// No description provided for @settingsVaultRenamedToast.
  ///
  /// In zh, this message translates to:
  /// **'已重命名为「{name}」'**
  String settingsVaultRenamedToast(String name);

  /// No description provided for @settingsDeleteVaultTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除保险库「{name}」'**
  String settingsDeleteVaultTitle(String name);

  /// No description provided for @settingsDeleteVaultWarning.
  ///
  /// In zh, this message translates to:
  /// **'此操作将永久删除本设备上的 .vpx 保险库文件与本地生物识别/WebDAV 凭据且无法恢复（若此前同步至 WebDAV，云端副本不会被删除）。'**
  String get settingsDeleteVaultWarning;

  /// No description provided for @settingsDeleteVaultEnterPwd.
  ///
  /// In zh, this message translates to:
  /// **'输入主密码确认删除'**
  String get settingsDeleteVaultEnterPwd;

  /// No description provided for @settingsDeleteVaultEnterPwdRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入主密码以确认删除'**
  String get settingsDeleteVaultEnterPwdRequired;

  /// No description provided for @settingsDeleteVaultVerifyFailed.
  ///
  /// In zh, this message translates to:
  /// **'主密码验证失败'**
  String get settingsDeleteVaultVerifyFailed;

  /// No description provided for @settingsDeleteVaultEnterName.
  ///
  /// In zh, this message translates to:
  /// **'输入「{name}」确认删除'**
  String settingsDeleteVaultEnterName(String name);

  /// No description provided for @settingsDeleteVaultNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请准确输入保险库名称「{name}」'**
  String settingsDeleteVaultNameRequired(String name);

  /// No description provided for @settingsDeleteVaultVerifying.
  ///
  /// In zh, this message translates to:
  /// **'验证中...'**
  String get settingsDeleteVaultVerifying;

  /// No description provided for @settingsDeleteVaultConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认删除'**
  String get settingsDeleteVaultConfirm;

  /// No description provided for @settingsVaultDeletedToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除保险库「{name}」'**
  String settingsVaultDeletedToast(String name);

  /// No description provided for @settingsNmhGroup.
  ///
  /// In zh, this message translates to:
  /// **'Native Messaging Host'**
  String get settingsNmhGroup;

  /// No description provided for @settingsNmhTitle.
  ///
  /// In zh, this message translates to:
  /// **'配置 Chrome / Edge / Firefox 扩展通信'**
  String get settingsNmhTitle;

  /// No description provided for @settingsNmhReady.
  ///
  /// In zh, this message translates to:
  /// **'Same-SID Named Pipe + X25519 + AES-256-GCM 已就绪'**
  String get settingsNmhReady;

  /// No description provided for @settingsNmhMissing.
  ///
  /// In zh, this message translates to:
  /// **'未检测到 vaultpass-nmh.exe（请构建后注册）'**
  String get settingsNmhMissing;

  /// No description provided for @settingsNmhButton.
  ///
  /// In zh, this message translates to:
  /// **'注册 Host'**
  String get settingsNmhButton;

  /// No description provided for @settingsNmhDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'注册浏览器 Native Messaging Host'**
  String get settingsNmhDialogTitle;

  /// No description provided for @settingsNmhDialogDesc.
  ///
  /// In zh, this message translates to:
  /// **'• Firefox 扩展 (vaultpass@vaultpass.app) 将自动注册，无需额外 ID；\n• Chrome / Edge 请在扩展管理页面加载 browser_extension 目录后，复制 32 位扩展 ID 填入下方（可逗号分隔多个）。'**
  String get settingsNmhDialogDesc;

  /// No description provided for @settingsNmhDialogFieldLabel.
  ///
  /// In zh, this message translates to:
  /// **'Chrome / Edge 扩展 ID（32 位字母，可选）'**
  String get settingsNmhDialogFieldLabel;

  /// No description provided for @settingsNmhDialogFieldHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：abcdefghijklmnopqrstuvwxyzabcdef'**
  String get settingsNmhDialogFieldHint;

  /// No description provided for @settingsNmhDialogSubmit.
  ///
  /// In zh, this message translates to:
  /// **'写入配置并注册'**
  String get settingsNmhDialogSubmit;

  /// No description provided for @settingsPairedBrowsersGroup.
  ///
  /// In zh, this message translates to:
  /// **'已配对浏览器'**
  String get settingsPairedBrowsersGroup;

  /// No description provided for @settingsNoPairedBrowsers.
  ///
  /// In zh, this message translates to:
  /// **'暂无已配对浏览器'**
  String get settingsNoPairedBrowsers;

  /// No description provided for @settingsNoPairedBrowsersSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'在浏览器扩展点击连接时，将弹出 6 位配对码进行首次绑定'**
  String get settingsNoPairedBrowsersSubtitle;

  /// No description provided for @settingsRevokeAuth.
  ///
  /// In zh, this message translates to:
  /// **'撤销授权'**
  String get settingsRevokeAuth;

  /// No description provided for @settingsImportExportGroup.
  ///
  /// In zh, this message translates to:
  /// **'导入与导出'**
  String get settingsImportExportGroup;

  /// No description provided for @settingsImportPasswords.
  ///
  /// In zh, this message translates to:
  /// **'导入密码文件（CSV / JSON / TXT）'**
  String get settingsImportPasswords;

  /// No description provided for @settingsImportPasswordsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'支持 Enpass、Chrome、Bitwarden 及 VaultPass 导出文件'**
  String get settingsImportPasswordsSubtitle;

  /// No description provided for @settingsExportPasswords.
  ///
  /// In zh, this message translates to:
  /// **'导出密码（选择文件格式）'**
  String get settingsExportPasswords;

  /// No description provided for @settingsExportPasswordsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'支持 .vpx 加密备份与 .json / .csv / .txt（需验证主密码）'**
  String get settingsExportPasswordsSubtitle;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In zh, this message translates to:
  /// **'界面主题'**
  String get settingsThemeTitle;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get settingsThemeDark;

  /// No description provided for @settingsAccentTitle.
  ///
  /// In zh, this message translates to:
  /// **'主题强调色'**
  String get settingsAccentTitle;

  /// No description provided for @settingsAccentBlue.
  ///
  /// In zh, this message translates to:
  /// **'深海蓝'**
  String get settingsAccentBlue;

  /// No description provided for @settingsAccentIndigo.
  ///
  /// In zh, this message translates to:
  /// **'极光靛'**
  String get settingsAccentIndigo;

  /// No description provided for @settingsAccentEmerald.
  ///
  /// In zh, this message translates to:
  /// **'翡翠绿'**
  String get settingsAccentEmerald;

  /// No description provided for @settingsAccentTeal.
  ///
  /// In zh, this message translates to:
  /// **'曜石青'**
  String get settingsAccentTeal;

  /// No description provided for @settingsLanguage.
  ///
  /// In zh, this message translates to:
  /// **'界面语言'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'切换应用显示语言，立即生效'**
  String get settingsLanguageSubtitle;

  /// No description provided for @languageFollowSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get languageFollowSystem;

  /// No description provided for @settingsPasswordGeneratorTitle.
  ///
  /// In zh, this message translates to:
  /// **'强密码生成器'**
  String get settingsPasswordGeneratorTitle;

  /// No description provided for @settingsPasswordGeneratorSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'随机高熵密码与易记短语生成'**
  String get settingsPasswordGeneratorSubtitle;

  /// No description provided for @settingsAboutTitle.
  ///
  /// In zh, this message translates to:
  /// **'VaultPass 跨平台密码管理器'**
  String get settingsAboutTitle;

  /// No description provided for @settingsAboutEngineNative.
  ///
  /// In zh, this message translates to:
  /// **'Rust 原生加密引擎 (mlock + zxcvbn)'**
  String get settingsAboutEngineNative;

  /// No description provided for @settingsAboutEngineDart.
  ///
  /// In zh, this message translates to:
  /// **'Dart 兼容加密引擎'**
  String get settingsAboutEngineDart;

  /// No description provided for @categoryLogin.
  ///
  /// In zh, this message translates to:
  /// **'登录'**
  String get categoryLogin;

  /// No description provided for @categoryCreditCard.
  ///
  /// In zh, this message translates to:
  /// **'信用卡'**
  String get categoryCreditCard;

  /// No description provided for @categoryIdentity.
  ///
  /// In zh, this message translates to:
  /// **'身份'**
  String get categoryIdentity;

  /// No description provided for @categorySecureNote.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get categorySecureNote;

  /// No description provided for @categoryPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get categoryPassword;

  /// No description provided for @categoryBankAccount.
  ///
  /// In zh, this message translates to:
  /// **'财务'**
  String get categoryBankAccount;

  /// No description provided for @categoryLicense.
  ///
  /// In zh, this message translates to:
  /// **'许可证'**
  String get categoryLicense;

  /// No description provided for @categoryPassport.
  ///
  /// In zh, this message translates to:
  /// **'旅游 / 护照'**
  String get categoryPassport;

  /// No description provided for @categoryComputer.
  ///
  /// In zh, this message translates to:
  /// **'电脑'**
  String get categoryComputer;

  /// No description provided for @categoryWifi.
  ///
  /// In zh, this message translates to:
  /// **'Wi-Fi'**
  String get categoryWifi;

  /// No description provided for @categoryMisc.
  ///
  /// In zh, this message translates to:
  /// **'杂项'**
  String get categoryMisc;

  /// No description provided for @categoryPasskey.
  ///
  /// In zh, this message translates to:
  /// **'密钥'**
  String get categoryPasskey;

  /// No description provided for @auditStrongLabel.
  ///
  /// In zh, this message translates to:
  /// **'非常好'**
  String get auditStrongLabel;

  /// No description provided for @auditStrongDesc.
  ///
  /// In zh, this message translates to:
  /// **'高强度且无重复与老化风险的密码'**
  String get auditStrongDesc;

  /// No description provided for @auditBreachedLabel.
  ///
  /// In zh, this message translates to:
  /// **'已外泄'**
  String get auditBreachedLabel;

  /// No description provided for @auditBreachedDesc.
  ///
  /// In zh, this message translates to:
  /// **'在已知公开数据泄露库中出现过的密码'**
  String get auditBreachedDesc;

  /// No description provided for @auditWeakLabel.
  ///
  /// In zh, this message translates to:
  /// **'弱'**
  String get auditWeakLabel;

  /// No description provided for @auditWeakDesc.
  ///
  /// In zh, this message translates to:
  /// **'长度不足 10 位或熵值过低的密码'**
  String get auditWeakDesc;

  /// No description provided for @auditSimilarLabel.
  ///
  /// In zh, this message translates to:
  /// **'相似'**
  String get auditSimilarLabel;

  /// No description provided for @auditSimilarDesc.
  ///
  /// In zh, this message translates to:
  /// **'与其他条目重复或高度相似的密码'**
  String get auditSimilarDesc;

  /// No description provided for @auditOldLabel.
  ///
  /// In zh, this message translates to:
  /// **'长期未换'**
  String get auditOldLabel;

  /// No description provided for @auditOldDesc.
  ///
  /// In zh, this message translates to:
  /// **'超过 180 天未更换的密码'**
  String get auditOldDesc;

  /// No description provided for @auditMissing2faLabel.
  ///
  /// In zh, this message translates to:
  /// **'缺失 2FA'**
  String get auditMissing2faLabel;

  /// No description provided for @auditMissing2faDesc.
  ///
  /// In zh, this message translates to:
  /// **'尚未绑定动态验证码的登录项'**
  String get auditMissing2faDesc;

  /// No description provided for @auditExpiringLabel.
  ///
  /// In zh, this message translates to:
  /// **'已过期'**
  String get auditExpiringLabel;

  /// No description provided for @auditExpiringDesc.
  ///
  /// In zh, this message translates to:
  /// **'60 天内到期或已过期的银行卡与证件'**
  String get auditExpiringDesc;

  /// No description provided for @sortTitle.
  ///
  /// In zh, this message translates to:
  /// **'头衔'**
  String get sortTitle;

  /// No description provided for @sortChineseFirstChar.
  ///
  /// In zh, this message translates to:
  /// **'中文首字'**
  String get sortChineseFirstChar;

  /// No description provided for @sortUpdatedAt.
  ///
  /// In zh, this message translates to:
  /// **'更新时间'**
  String get sortUpdatedAt;

  /// No description provided for @sortCreatedAt.
  ///
  /// In zh, this message translates to:
  /// **'创建时间'**
  String get sortCreatedAt;

  /// No description provided for @browseAllItems.
  ///
  /// In zh, this message translates to:
  /// **'全部项目'**
  String get browseAllItems;

  /// No description provided for @browseFavorites.
  ///
  /// In zh, this message translates to:
  /// **'收藏夹'**
  String get browseFavorites;

  /// No description provided for @browseCategory.
  ///
  /// In zh, this message translates to:
  /// **'类别'**
  String get browseCategory;

  /// No description provided for @browseAudit.
  ///
  /// In zh, this message translates to:
  /// **'安全审计'**
  String get browseAudit;

  /// No description provided for @sidebarOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get sidebarOther;

  /// No description provided for @sidebarTotp.
  ///
  /// In zh, this message translates to:
  /// **'一次性代码'**
  String get sidebarTotp;

  /// No description provided for @sidebarAttachments.
  ///
  /// In zh, this message translates to:
  /// **'附件'**
  String get sidebarAttachments;

  /// No description provided for @sidebarArchived.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get sidebarArchived;

  /// No description provided for @sidebarTrash.
  ///
  /// In zh, this message translates to:
  /// **'已丢弃'**
  String get sidebarTrash;

  /// No description provided for @sidebarHome.
  ///
  /// In zh, this message translates to:
  /// **'主页'**
  String get sidebarHome;

  /// No description provided for @sidebarCategories.
  ///
  /// In zh, this message translates to:
  /// **'类别'**
  String get sidebarCategories;

  /// No description provided for @sidebarTags.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get sidebarTags;

  /// No description provided for @sidebarNoTags.
  ///
  /// In zh, this message translates to:
  /// **'暂无标签'**
  String get sidebarNoTags;

  /// No description provided for @sidebarAudit.
  ///
  /// In zh, this message translates to:
  /// **'审计'**
  String get sidebarAudit;

  /// No description provided for @sidebarSwitchVaultTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切换或解锁保险库'**
  String get sidebarSwitchVaultTooltip;

  /// No description provided for @sidebarAllUnlockedVaults.
  ///
  /// In zh, this message translates to:
  /// **'全部已解锁保险库'**
  String get sidebarAllUnlockedVaults;

  /// No description provided for @sidebarVaultLockedSuffix.
  ///
  /// In zh, this message translates to:
  /// **'{name}（已锁定）'**
  String sidebarVaultLockedSuffix(String name);

  /// No description provided for @sidebarNewVault.
  ///
  /// In zh, this message translates to:
  /// **'新建保险库'**
  String get sidebarNewVault;

  /// No description provided for @sidebarAllUnlockedTitle.
  ///
  /// In zh, this message translates to:
  /// **'全部已解锁 ({count})'**
  String sidebarAllUnlockedTitle(int count);

  /// No description provided for @sidebarPrimaryVaultDefault.
  ///
  /// In zh, this message translates to:
  /// **'主保险库'**
  String get sidebarPrimaryVaultDefault;

  /// No description provided for @sidebarLocalOffline.
  ///
  /// In zh, this message translates to:
  /// **'本地离线'**
  String get sidebarLocalOffline;

  /// No description provided for @sidebarUnlockVaultTitle.
  ///
  /// In zh, this message translates to:
  /// **'解锁「{name}」'**
  String sidebarUnlockVaultTitle(String name);

  /// No description provided for @sidebarPinWrong.
  ///
  /// In zh, this message translates to:
  /// **'PIN 码错误'**
  String get sidebarPinWrong;

  /// No description provided for @sidebarMasterWrong.
  ///
  /// In zh, this message translates to:
  /// **'主密码错误'**
  String get sidebarMasterWrong;

  /// No description provided for @sidebarQuickUnlockFailed.
  ///
  /// In zh, this message translates to:
  /// **'快捷解锁未通过'**
  String get sidebarQuickUnlockFailed;

  /// No description provided for @sidebarSwitchToMaster.
  ///
  /// In zh, this message translates to:
  /// **'改用主密码解锁'**
  String get sidebarSwitchToMaster;

  /// No description provided for @sidebarSwitchToPin.
  ///
  /// In zh, this message translates to:
  /// **'改用快捷 PIN 码解锁'**
  String get sidebarSwitchToPin;

  /// No description provided for @sidebarUnlockWithWindowsHello.
  ///
  /// In zh, this message translates to:
  /// **'Windows Hello 解锁'**
  String get sidebarUnlockWithWindowsHello;

  /// No description provided for @sidebarUnlockWithBiometric.
  ///
  /// In zh, this message translates to:
  /// **'生物识别解锁'**
  String get sidebarUnlockWithBiometric;

  /// No description provided for @sidebarUnlocking.
  ///
  /// In zh, this message translates to:
  /// **'解锁中...'**
  String get sidebarUnlocking;

  /// No description provided for @sidebarUnlock.
  ///
  /// In zh, this message translates to:
  /// **'解锁'**
  String get sidebarUnlock;

  /// No description provided for @labelPinCode.
  ///
  /// In zh, this message translates to:
  /// **'PIN 码'**
  String get labelPinCode;

  /// No description provided for @labelMasterPassword.
  ///
  /// In zh, this message translates to:
  /// **'主密码'**
  String get labelMasterPassword;

  /// No description provided for @tooltipShowContent.
  ///
  /// In zh, this message translates to:
  /// **'显示内容'**
  String get tooltipShowContent;

  /// No description provided for @tooltipHideContent.
  ///
  /// In zh, this message translates to:
  /// **'隐藏内容'**
  String get tooltipHideContent;

  /// No description provided for @unlockUseMasterPassword.
  ///
  /// In zh, this message translates to:
  /// **'使用主密码解锁'**
  String get unlockUseMasterPassword;

  /// No description provided for @unlockUsePin.
  ///
  /// In zh, this message translates to:
  /// **'使用 PIN 码解锁'**
  String get unlockUsePin;

  /// No description provided for @unlockWithWindowsHello.
  ///
  /// In zh, this message translates to:
  /// **'使用 Windows Hello 解锁'**
  String get unlockWithWindowsHello;

  /// No description provided for @unlockWithFingerprintOrFace.
  ///
  /// In zh, this message translates to:
  /// **'使用指纹 / 面容解锁'**
  String get unlockWithFingerprintOrFace;

  /// No description provided for @unlockBiometricGeneric.
  ///
  /// In zh, this message translates to:
  /// **'生物识别解锁'**
  String get unlockBiometricGeneric;

  /// No description provided for @unlockRestoreFromWebDav.
  ///
  /// In zh, this message translates to:
  /// **'从 WebDAV 恢复其他保险库'**
  String get unlockRestoreFromWebDav;

  /// No description provided for @unlockPendingAutofillBanner.
  ///
  /// In zh, this message translates to:
  /// **'正在为 {target} 自动填充凭据'**
  String unlockPendingAutofillBanner(String target);

  /// No description provided for @unlockSwitchVaultTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切换保险库'**
  String get unlockSwitchVaultTooltip;

  /// No description provided for @unlockBlockLoadingSettings.
  ///
  /// In zh, this message translates to:
  /// **'正在加载安全设置...'**
  String get unlockBlockLoadingSettings;

  /// No description provided for @unlockBlockOsRebooted.
  ///
  /// In zh, this message translates to:
  /// **'检测到系统已重启，为保障安全请先输入主密码解锁'**
  String get unlockBlockOsRebooted;

  /// No description provided for @unlockBlockAppRestarted.
  ///
  /// In zh, this message translates to:
  /// **'应用重新启动后，为保障安全请先输入主密码解锁'**
  String get unlockBlockAppRestarted;

  /// No description provided for @onboardingDefaultVaultName.
  ///
  /// In zh, this message translates to:
  /// **'个人保险库'**
  String get onboardingDefaultVaultName;

  /// No description provided for @onboardingSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'离线优先 · Argon2id + AES-256-GCM'**
  String get onboardingSubtitle;

  /// No description provided for @onboardingIntro.
  ///
  /// In zh, this message translates to:
  /// **'你的所有密码均在本地加密存储，不依赖中心服务器。请设置主密码——忘记主密码将无法恢复数据。'**
  String get onboardingIntro;

  /// No description provided for @onboardingVaultNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'保险库名称'**
  String get onboardingVaultNameLabel;

  /// No description provided for @onboardingMasterPwdLabel.
  ///
  /// In zh, this message translates to:
  /// **'设置主密码'**
  String get onboardingMasterPwdLabel;

  /// No description provided for @onboardingConfirmPwdLabel.
  ///
  /// In zh, this message translates to:
  /// **'确认主密码'**
  String get onboardingConfirmPwdLabel;

  /// No description provided for @onboardingPwdTooShort.
  ///
  /// In zh, this message translates to:
  /// **'主密码建议至少 8 个字符'**
  String get onboardingPwdTooShort;

  /// No description provided for @onboardingPwdMismatch.
  ///
  /// In zh, this message translates to:
  /// **'两次输入的主密码不一致'**
  String get onboardingPwdMismatch;

  /// No description provided for @onboardingEnableWinHello.
  ///
  /// In zh, this message translates to:
  /// **'启用 Windows Hello 快捷解锁（可选）'**
  String get onboardingEnableWinHello;

  /// No description provided for @onboardingEnableBiometric.
  ///
  /// In zh, this message translates to:
  /// **'启用指纹 / 面容快速解锁'**
  String get onboardingEnableBiometric;

  /// No description provided for @onboardingEnableWinHelloSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'可能允许系统 PIN 解锁；重启电脑或重启软件后仍强制要求主密码'**
  String get onboardingEnableWinHelloSubtitle;

  /// No description provided for @onboardingEnableBiometricSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'使用系统安全硬件密钥库保管解锁凭据（重启设备后仍需先验证主密码）'**
  String get onboardingEnableBiometricSubtitle;

  /// No description provided for @onboardingCreatingBtn.
  ///
  /// In zh, this message translates to:
  /// **'正在派生密钥...'**
  String get onboardingCreatingBtn;

  /// No description provided for @onboardingCreateBtn.
  ///
  /// In zh, this message translates to:
  /// **'创建保险库并开始'**
  String get onboardingCreateBtn;

  /// No description provided for @onboardingRestoreVpxBtn.
  ///
  /// In zh, this message translates to:
  /// **'从 .vpx 加密备份恢复'**
  String get onboardingRestoreVpxBtn;

  /// No description provided for @onboardingRestoreWebDavBtn.
  ///
  /// In zh, this message translates to:
  /// **'从 WebDAV 云端恢复'**
  String get onboardingRestoreWebDavBtn;

  /// No description provided for @onboardingPickVpxTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择 .vpx 加密备份文件'**
  String get onboardingPickVpxTitle;

  /// No description provided for @onboardingBackupPwdDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'输入备份主密码'**
  String get onboardingBackupPwdDialogTitle;

  /// No description provided for @onboardingBackupPwdHint.
  ///
  /// In zh, this message translates to:
  /// **'输入该 .vpx 保险库的主密码'**
  String get onboardingBackupPwdHint;

  /// No description provided for @onboardingRestoreAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get onboardingRestoreAction;

  /// No description provided for @onboardingRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'恢复失败: {error}'**
  String onboardingRestoreFailed(String error);

  /// No description provided for @menuFile.
  ///
  /// In zh, this message translates to:
  /// **'文件'**
  String get menuFile;

  /// No description provided for @menuFileNewVault.
  ///
  /// In zh, this message translates to:
  /// **'新建保险库...'**
  String get menuFileNewVault;

  /// No description provided for @menuFileImport.
  ///
  /// In zh, this message translates to:
  /// **'导入密码文件 (CSV / JSON / TXT)...'**
  String get menuFileImport;

  /// No description provided for @menuFileExport.
  ///
  /// In zh, this message translates to:
  /// **'导出密码...'**
  String get menuFileExport;

  /// No description provided for @menuFileLockNow.
  ///
  /// In zh, this message translates to:
  /// **'立即锁定'**
  String get menuFileLockNow;

  /// No description provided for @menuView.
  ///
  /// In zh, this message translates to:
  /// **'查看'**
  String get menuView;

  /// No description provided for @menuViewLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色模式'**
  String get menuViewLight;

  /// No description provided for @menuViewDark.
  ///
  /// In zh, this message translates to:
  /// **'深色模式'**
  String get menuViewDark;

  /// No description provided for @menuViewSystemTheme.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统主题'**
  String get menuViewSystemTheme;

  /// No description provided for @menuViewSortTitle.
  ///
  /// In zh, this message translates to:
  /// **'按头衔排序'**
  String get menuViewSortTitle;

  /// No description provided for @menuViewSortChinese.
  ///
  /// In zh, this message translates to:
  /// **'按中文首字排序'**
  String get menuViewSortChinese;

  /// No description provided for @menuViewSortUpdated.
  ///
  /// In zh, this message translates to:
  /// **'按更新时间排序'**
  String get menuViewSortUpdated;

  /// No description provided for @menuViewSortCreated.
  ///
  /// In zh, this message translates to:
  /// **'按创建时间排序'**
  String get menuViewSortCreated;

  /// No description provided for @menuViewShowItemCount.
  ///
  /// In zh, this message translates to:
  /// **'显示项目计数'**
  String get menuViewShowItemCount;

  /// No description provided for @menuViewHideSensitive.
  ///
  /// In zh, this message translates to:
  /// **'隐藏敏感'**
  String get menuViewHideSensitive;

  /// No description provided for @menuViewCategories.
  ///
  /// In zh, this message translates to:
  /// **'类别'**
  String get menuViewCategories;

  /// No description provided for @menuViewTags.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get menuViewTags;

  /// No description provided for @menuViewAuditInSidebar.
  ///
  /// In zh, this message translates to:
  /// **'在侧栏审计'**
  String get menuViewAuditInSidebar;

  /// No description provided for @menuViewShowOldPasswords.
  ///
  /// In zh, this message translates to:
  /// **'显示旧密码'**
  String get menuViewShowOldPasswords;

  /// No description provided for @menuViewOthers.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get menuViewOthers;

  /// No description provided for @menuViewPrevGroup.
  ///
  /// In zh, this message translates to:
  /// **'上一组'**
  String get menuViewPrevGroup;

  /// No description provided for @menuViewNextGroup.
  ///
  /// In zh, this message translates to:
  /// **'下一组'**
  String get menuViewNextGroup;

  /// No description provided for @menuItem.
  ///
  /// In zh, this message translates to:
  /// **'项目'**
  String get menuItem;

  /// No description provided for @menuItemDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get menuItemDuplicate;

  /// No description provided for @menuItemArchive.
  ///
  /// In zh, this message translates to:
  /// **'归档'**
  String get menuItemArchive;

  /// No description provided for @menuItemUnarchive.
  ///
  /// In zh, this message translates to:
  /// **'取消归档'**
  String get menuItemUnarchive;

  /// No description provided for @menuItemTrash.
  ///
  /// In zh, this message translates to:
  /// **'移到垃圾桶'**
  String get menuItemTrash;

  /// No description provided for @menuItemCopyUsername.
  ///
  /// In zh, this message translates to:
  /// **'复制用户名'**
  String get menuItemCopyUsername;

  /// No description provided for @menuItemCopyEmail.
  ///
  /// In zh, this message translates to:
  /// **'复制电子邮件'**
  String get menuItemCopyEmail;

  /// No description provided for @menuItemCopyPassword.
  ///
  /// In zh, this message translates to:
  /// **'复制密码'**
  String get menuItemCopyPassword;

  /// No description provided for @menuItemShowPassword.
  ///
  /// In zh, this message translates to:
  /// **'显示密码'**
  String get menuItemShowPassword;

  /// No description provided for @menuItemHidePassword.
  ///
  /// In zh, this message translates to:
  /// **'隐藏密码'**
  String get menuItemHidePassword;

  /// No description provided for @menuItemCopyUrl.
  ///
  /// In zh, this message translates to:
  /// **'复制 URL'**
  String get menuItemCopyUrl;

  /// No description provided for @menuItemCopyOtp.
  ///
  /// In zh, this message translates to:
  /// **'复制 OTP'**
  String get menuItemCopyOtp;

  /// No description provided for @menuItemLaunchUrl.
  ///
  /// In zh, this message translates to:
  /// **'启动 URL'**
  String get menuItemLaunchUrl;

  /// No description provided for @menuItemChangeCategory.
  ///
  /// In zh, this message translates to:
  /// **'更改类别'**
  String get menuItemChangeCategory;

  /// No description provided for @menuItemAddToVault.
  ///
  /// In zh, this message translates to:
  /// **'添加到保险库'**
  String get menuItemAddToVault;

  /// No description provided for @menuTools.
  ///
  /// In zh, this message translates to:
  /// **'工具'**
  String get menuTools;

  /// No description provided for @menuToolsBreachCheck.
  ///
  /// In zh, this message translates to:
  /// **'联网泄露检测 (k-匿名)'**
  String get menuToolsBreachCheck;

  /// No description provided for @menuHelp.
  ///
  /// In zh, this message translates to:
  /// **'帮助'**
  String get menuHelp;

  /// No description provided for @menuHelpAbout.
  ///
  /// In zh, this message translates to:
  /// **'关于 VaultPass'**
  String get menuHelpAbout;

  /// No description provided for @homeCreateVaultHint.
  ///
  /// In zh, this message translates to:
  /// **'保险库名称（如：工作）'**
  String get homeCreateVaultHint;

  /// No description provided for @homeAboutBody.
  ///
  /// In zh, this message translates to:
  /// **'VaultPass v{version}\n\n• 离线优先跨平台密码管理器（Argon2id + AES-256-GCM · {engine}）\n• 支持多保险库隔离、TOTP 2FA、{templateCount} 套热门登录模板、WebDAV 端到端加密同步与 k-匿名泄露检测。'**
  String homeAboutBody(String version, String engine, int templateCount);

  /// No description provided for @homeAboutEngineNative.
  ///
  /// In zh, this message translates to:
  /// **'Rust 原生加密引擎'**
  String get homeAboutEngineNative;

  /// No description provided for @homeAboutEngineDart.
  ///
  /// In zh, this message translates to:
  /// **'Dart 兼容加密引擎'**
  String get homeAboutEngineDart;

  /// No description provided for @homeSaveCredUnknownApp.
  ///
  /// In zh, this message translates to:
  /// **'未知应用'**
  String get homeSaveCredUnknownApp;

  /// No description provided for @homeSaveCredUpdateTitle.
  ///
  /// In zh, this message translates to:
  /// **'更新或保存凭据'**
  String get homeSaveCredUpdateTitle;

  /// No description provided for @homeSaveCredNewTitle.
  ///
  /// In zh, this message translates to:
  /// **'保存新凭据到 VaultPass'**
  String get homeSaveCredNewTitle;

  /// No description provided for @homeSaveCredAccountSuffix.
  ///
  /// In zh, this message translates to:
  /// **'（账号：{username}）'**
  String homeSaveCredAccountSuffix(String username);

  /// No description provided for @homeSaveCredUpdateBody.
  ///
  /// In zh, this message translates to:
  /// **'检测到来自「{target}」的登录凭据{account}。\n\n本地已存在条目「{existingTitle}」，是否更新其密码或另存为新条目？'**
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  );

  /// No description provided for @homeSaveCredNewBody.
  ///
  /// In zh, this message translates to:
  /// **'检测到来自「{target}」的登录凭据{account}。\n\n是否将其保存到当前保险库？'**
  String homeSaveCredNewBody(String target, String account);

  /// No description provided for @homeSaveCredIgnore.
  ///
  /// In zh, this message translates to:
  /// **'忽略'**
  String get homeSaveCredIgnore;

  /// No description provided for @homeSaveCredSaveNew.
  ///
  /// In zh, this message translates to:
  /// **'另存为新条目'**
  String get homeSaveCredSaveNew;

  /// No description provided for @homeSaveCredUpdateBtn.
  ///
  /// In zh, this message translates to:
  /// **'更新密码'**
  String get homeSaveCredUpdateBtn;

  /// No description provided for @homeSaveCredSaveBtn.
  ///
  /// In zh, this message translates to:
  /// **'去保存'**
  String get homeSaveCredSaveBtn;

  /// No description provided for @homeSaveCredUpdatedToast.
  ///
  /// In zh, this message translates to:
  /// **'已更新「{title}」的密码'**
  String homeSaveCredUpdatedToast(String title);

  /// No description provided for @homeToolbarGeneratePwd.
  ///
  /// In zh, this message translates to:
  /// **'生成密码'**
  String get homeToolbarGeneratePwd;

  /// No description provided for @homeToolbarLockTooltip.
  ///
  /// In zh, this message translates to:
  /// **'立即锁定'**
  String get homeToolbarLockTooltip;

  /// No description provided for @homeToolbarNavTooltip.
  ///
  /// In zh, this message translates to:
  /// **'打开导航栏'**
  String get homeToolbarNavTooltip;

  /// No description provided for @homeCategoryChangedToast.
  ///
  /// In zh, this message translates to:
  /// **'已将「{title}」的类别更改为「{category}」'**
  String homeCategoryChangedToast(String title, String category);

  /// No description provided for @homeVaultItemCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个项目'**
  String homeVaultItemCount(int count);

  /// No description provided for @homeAddedToVaultToast.
  ///
  /// In zh, this message translates to:
  /// **'已将「{title}」添加到保险库「{vaultName}」'**
  String homeAddedToVaultToast(String title, String vaultName);

  /// No description provided for @homeDuplicatedToast.
  ///
  /// In zh, this message translates to:
  /// **'已复制项目「{title}」'**
  String homeDuplicatedToast(String title);

  /// No description provided for @homeUnarchivedToast.
  ///
  /// In zh, this message translates to:
  /// **'已取消归档「{title}」'**
  String homeUnarchivedToast(String title);

  /// No description provided for @homeArchivedToast.
  ///
  /// In zh, this message translates to:
  /// **'已归档「{title}」'**
  String homeArchivedToast(String title);

  /// No description provided for @homeTrashedToast.
  ///
  /// In zh, this message translates to:
  /// **'已将「{title}」移到垃圾桶'**
  String homeTrashedToast(String title);

  /// No description provided for @homeInvalidUrlToast.
  ///
  /// In zh, this message translates to:
  /// **'无法打开无效网址'**
  String get homeInvalidUrlToast;

  /// No description provided for @homeTabItems.
  ///
  /// In zh, this message translates to:
  /// **'项目'**
  String get homeTabItems;

  /// No description provided for @homeTabTotp.
  ///
  /// In zh, this message translates to:
  /// **'验证码'**
  String get homeTabTotp;

  /// No description provided for @homeClipboardBanner.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板敏感数据将在 {seconds} 秒后自动清空'**
  String homeClipboardBanner(int seconds);

  /// No description provided for @copiedWithAutoClear.
  ///
  /// In zh, this message translates to:
  /// **'已复制「{label}」（{seconds} 秒后自动清除）'**
  String copiedWithAutoClear(String label, int seconds);

  /// No description provided for @copiedWithoutAutoClear.
  ///
  /// In zh, this message translates to:
  /// **'已复制「{label}」'**
  String copiedWithoutAutoClear(String label);

  /// No description provided for @dashboardBadge.
  ///
  /// In zh, this message translates to:
  /// **'VaultPass 离线加密版'**
  String get dashboardBadge;

  /// No description provided for @dashboardSecurityScore.
  ///
  /// In zh, this message translates to:
  /// **'安全分数'**
  String get dashboardSecurityScore;

  /// No description provided for @dashboardScoreExcellent.
  ///
  /// In zh, this message translates to:
  /// **'优'**
  String get dashboardScoreExcellent;

  /// No description provided for @dashboardScoreGood.
  ///
  /// In zh, this message translates to:
  /// **'良'**
  String get dashboardScoreGood;

  /// No description provided for @dashboardScoreFair.
  ///
  /// In zh, this message translates to:
  /// **'中'**
  String get dashboardScoreFair;

  /// No description provided for @dashboardScoreLow.
  ///
  /// In zh, this message translates to:
  /// **'低'**
  String get dashboardScoreLow;

  /// No description provided for @dashboardScoreExplainLink.
  ///
  /// In zh, this message translates to:
  /// **'这个分数是什么意思?'**
  String get dashboardScoreExplainLink;

  /// No description provided for @dashboardScoreDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'安全分数计算说明'**
  String get dashboardScoreDialogTitle;

  /// No description provided for @dashboardScoreDialogBody.
  ///
  /// In zh, this message translates to:
  /// **'安全分数基于所有活跃密码条目的综合安全性计算：\n\n• 弱密码、重复或高度相似密码、超过 180 天未更新密码以及未启用两步验证 (2FA) 都会降低分数。\n• 点击「已外泄」卡片可按需通过 HaveIBeenPwned k-匿名协议在线检测密码是否出现在公开数据泄露库中（仅发送 SHA-1 哈希前 5 位前缀，明文密码与完整哈希永不离开本地设备）。'**
  String get dashboardScoreDialogBody;

  /// No description provided for @dashboardTotalItems.
  ///
  /// In zh, this message translates to:
  /// **'项目总数'**
  String get dashboardTotalItems;

  /// No description provided for @dashboardBreachCheckedAt.
  ///
  /// In zh, this message translates to:
  /// **'泄露检测: {time}'**
  String dashboardBreachCheckedAt(String time);

  /// No description provided for @dashboardCardSuffix.
  ///
  /// In zh, this message translates to:
  /// **'项目'**
  String get dashboardCardSuffix;

  /// No description provided for @dashboardCheckProgress.
  ///
  /// In zh, this message translates to:
  /// **'检测 {completed}/{total}'**
  String dashboardCheckProgress(int completed, int total);

  /// No description provided for @dashboardChecking.
  ///
  /// In zh, this message translates to:
  /// **'检测中...'**
  String get dashboardChecking;

  /// No description provided for @dashboardCheckOnline.
  ///
  /// In zh, this message translates to:
  /// **'联网检测'**
  String get dashboardCheckOnline;

  /// No description provided for @dashboardRecheck.
  ///
  /// In zh, this message translates to:
  /// **'重新检测'**
  String get dashboardRecheck;

  /// No description provided for @dashboardStrongDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'非常好项目'**
  String get dashboardStrongDialogTitle;

  /// No description provided for @dashboardBreachedDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'已外泄项目（k-匿名在线检测）'**
  String get dashboardBreachedDialogTitle;

  /// No description provided for @dashboardBreachedDialogPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'隐私保障：仅向 HaveIBeenPwned 发送密码 SHA-1 哈希的前 5 位字符，在本地完成完整比对，服务器无法得知您的密码。'**
  String get dashboardBreachedDialogPrivacy;

  /// No description provided for @dashboardLastCheckTime.
  ///
  /// In zh, this message translates to:
  /// **'上次检测：{time}'**
  String dashboardLastCheckTime(String time);

  /// No description provided for @dashboardWeakDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'弱密码项目'**
  String get dashboardWeakDialogTitle;

  /// No description provided for @dashboardSimilarDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'相似 / 重复项目'**
  String get dashboardSimilarDialogTitle;

  /// No description provided for @dashboardMissing2faDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'未开启两步验证'**
  String get dashboardMissing2faDialogTitle;

  /// No description provided for @dashboardOldDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'长期未更换密码'**
  String get dashboardOldDialogTitle;

  /// No description provided for @dashboardExpiringDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'即将过期卡证'**
  String get dashboardExpiringDialogTitle;

  /// No description provided for @dashboardTotpCardLabel.
  ///
  /// In zh, this message translates to:
  /// **'动态验证码'**
  String get dashboardTotpCardLabel;

  /// No description provided for @dashboardTotpDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'支持 TOTP 2FA'**
  String get dashboardTotpDialogTitle;

  /// No description provided for @dashboardTotpDialogBody.
  ///
  /// In zh, this message translates to:
  /// **'已绑定 RFC 6238 动态验证码密钥，可点击查看实时 6/8 位一次性口令。'**
  String get dashboardTotpDialogBody;

  /// No description provided for @listEmptyTrashTitle.
  ///
  /// In zh, this message translates to:
  /// **'确认清空已丢弃项目？'**
  String get listEmptyTrashTitle;

  /// No description provided for @listEmptyTrashBody.
  ///
  /// In zh, this message translates to:
  /// **'清空后，已丢弃列表中的所有条目将被永久删除且无法恢复。'**
  String get listEmptyTrashBody;

  /// No description provided for @listEmptyTrashConfirm.
  ///
  /// In zh, this message translates to:
  /// **'永久删除'**
  String get listEmptyTrashConfirm;

  /// No description provided for @listAutofillBanner.
  ///
  /// In zh, this message translates to:
  /// **'自动填充：{target}'**
  String listAutofillBanner(String target);

  /// No description provided for @listSortTooltip.
  ///
  /// In zh, this message translates to:
  /// **'更改排序方式'**
  String get listSortTooltip;

  /// No description provided for @listSortPrefix.
  ///
  /// In zh, this message translates to:
  /// **'排序依据: '**
  String get listSortPrefix;

  /// No description provided for @listEmptyTrashState.
  ///
  /// In zh, this message translates to:
  /// **'已丢弃列表为空'**
  String get listEmptyTrashState;

  /// No description provided for @listEmptyArchivedState.
  ///
  /// In zh, this message translates to:
  /// **'暂无已归档条目'**
  String get listEmptyArchivedState;

  /// No description provided for @listEmptyAttachmentsState.
  ///
  /// In zh, this message translates to:
  /// **'暂无包含附件的条目'**
  String get listEmptyAttachmentsState;

  /// No description provided for @listEmptyPasskeyState.
  ///
  /// In zh, this message translates to:
  /// **'暂无密钥条目'**
  String get listEmptyPasskeyState;

  /// No description provided for @listEmptyTotpState.
  ///
  /// In zh, this message translates to:
  /// **'暂无一次性代码条目'**
  String get listEmptyTotpState;

  /// No description provided for @listEmptyGenericState.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配条目'**
  String get listEmptyGenericState;

  /// No description provided for @itemAttachmentCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个附件'**
  String itemAttachmentCount(int count);

  /// No description provided for @listCopyPasswordTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制密码'**
  String get listCopyPasswordTooltip;

  /// No description provided for @listCopiedPasswordToast.
  ///
  /// In zh, this message translates to:
  /// **'已复制密码到剪贴板'**
  String get listCopiedPasswordToast;

  /// No description provided for @detailPreviewCopyContent.
  ///
  /// In zh, this message translates to:
  /// **'复制内容'**
  String get detailPreviewCopyContent;

  /// No description provided for @detailPreviewFailed.
  ///
  /// In zh, this message translates to:
  /// **'附件解密预览失败: {error}'**
  String detailPreviewFailed(String error);

  /// No description provided for @detailExportAttTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出加密附件「{fileName}」'**
  String detailExportAttTitle(String fileName);

  /// No description provided for @detailExportAttDone.
  ///
  /// In zh, this message translates to:
  /// **'已解密导出到: {path}'**
  String detailExportAttDone(String path);

  /// No description provided for @detailExportAttFailed.
  ///
  /// In zh, this message translates to:
  /// **'导出附件失败: {error}'**
  String detailExportAttFailed(String error);

  /// No description provided for @detailAddAttPickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择要加密附加的文件（最大 50 MB）'**
  String get detailAddAttPickerTitle;

  /// No description provided for @detailAttTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'单个加密附件不能超过 50 MB'**
  String get detailAttTooLarge;

  /// No description provided for @detailAttAddedToast.
  ///
  /// In zh, this message translates to:
  /// **'已加密附加「{fileName}」'**
  String detailAttAddedToast(String fileName);

  /// No description provided for @detailAttAddFailed.
  ///
  /// In zh, this message translates to:
  /// **'附加失败: {error}'**
  String detailAttAddFailed(String error);

  /// No description provided for @detailDeleteAttTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除加密附件'**
  String get detailDeleteAttTitle;

  /// No description provided for @detailDeleteAttConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确定删除附件「{fileName}」？删除后本地分块密文将被彻底清除。'**
  String detailDeleteAttConfirm(String fileName);

  /// No description provided for @detailHistoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'历史密码记录 ({count})'**
  String detailHistoryTitle(int count);

  /// No description provided for @detailHistoryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无历史密码变更记录'**
  String get detailHistoryEmpty;

  /// No description provided for @detailHistoryCopyLabel.
  ///
  /// In zh, this message translates to:
  /// **'历史密码'**
  String get detailHistoryCopyLabel;

  /// No description provided for @detailFavoriteTooltip.
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get detailFavoriteTooltip;

  /// No description provided for @detailUnfavoriteTooltip.
  ///
  /// In zh, this message translates to:
  /// **'取消收藏'**
  String get detailUnfavoriteTooltip;

  /// No description provided for @detailMenuHistory.
  ///
  /// In zh, this message translates to:
  /// **'查看历史密码'**
  String get detailMenuHistory;

  /// No description provided for @detailMenuRestore.
  ///
  /// In zh, this message translates to:
  /// **'还原条目'**
  String get detailMenuRestore;

  /// No description provided for @detailMenuDeletePerm.
  ///
  /// In zh, this message translates to:
  /// **'永久删除'**
  String get detailMenuDeletePerm;

  /// No description provided for @detailMenuMoveTrash.
  ///
  /// In zh, this message translates to:
  /// **'移至已丢弃'**
  String get detailMenuMoveTrash;

  /// No description provided for @detailBackHomeTooltip.
  ///
  /// In zh, this message translates to:
  /// **'返回主页看板'**
  String get detailBackHomeTooltip;

  /// No description provided for @detailNotFound.
  ///
  /// In zh, this message translates to:
  /// **'条目不存在或已被移除'**
  String get detailNotFound;

  /// No description provided for @detailBackHomeBtn.
  ///
  /// In zh, this message translates to:
  /// **'返回主页'**
  String get detailBackHomeBtn;

  /// No description provided for @detailArchivedBanner.
  ///
  /// In zh, this message translates to:
  /// **'此条目已归档'**
  String get detailArchivedBanner;

  /// No description provided for @detailBreachWarning.
  ///
  /// In zh, this message translates to:
  /// **'安全警告：此密码在公开数据泄露记录中已出现 {count} 次，建议立即更换为高强度随机密码！'**
  String detailBreachWarning(int count);

  /// No description provided for @detailAutofillTo.
  ///
  /// In zh, this message translates to:
  /// **'一键填充到 {target}'**
  String detailAutofillTo(String target);

  /// No description provided for @detailTotpSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'动态两步验证码 (TOTP)'**
  String get detailTotpSubtitle;

  /// No description provided for @detailTotpCopyLabel.
  ///
  /// In zh, this message translates to:
  /// **'验证码'**
  String get detailTotpCopyLabel;

  /// No description provided for @detailAttHeader.
  ///
  /// In zh, this message translates to:
  /// **'加密附件 ({count})'**
  String detailAttHeader(int count);

  /// No description provided for @detailAttAddBtn.
  ///
  /// In zh, this message translates to:
  /// **'添加附件'**
  String get detailAttAddBtn;

  /// No description provided for @detailAttEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'尚未附加文件，可点击右侧添加护照/私钥/恢复码等 64KB 分块加密附件'**
  String get detailAttEmptyHint;

  /// No description provided for @detailAttChunkMeta.
  ///
  /// In zh, this message translates to:
  /// **'{size} · {chunks} 块 AES-GCM · '**
  String detailAttChunkMeta(String size, int chunks);

  /// No description provided for @detailAttPreviewTooltip.
  ///
  /// In zh, this message translates to:
  /// **'内存解密预览'**
  String get detailAttPreviewTooltip;

  /// No description provided for @detailAttExportTooltip.
  ///
  /// In zh, this message translates to:
  /// **'解密导出'**
  String get detailAttExportTooltip;

  /// No description provided for @detailAttDeleteTooltip.
  ///
  /// In zh, this message translates to:
  /// **'删除附件'**
  String get detailAttDeleteTooltip;

  /// No description provided for @detailLastUpdated.
  ///
  /// In zh, this message translates to:
  /// **'最后更新：{time}'**
  String detailLastUpdated(String time);

  /// No description provided for @assistantTitle.
  ///
  /// In zh, this message translates to:
  /// **'VaultPass 助手'**
  String get assistantTitle;

  /// No description provided for @assistantLockTooltip.
  ///
  /// In zh, this message translates to:
  /// **'锁定保险库'**
  String get assistantLockTooltip;

  /// No description provided for @assistantExpandMainTooltip.
  ///
  /// In zh, this message translates to:
  /// **'展开主窗口'**
  String get assistantExpandMainTooltip;

  /// No description provided for @assistantHideToTrayTooltip.
  ///
  /// In zh, this message translates to:
  /// **'隐藏到托盘 (Esc)'**
  String get assistantHideToTrayTooltip;

  /// No description provided for @assistantSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索站点 / 用户名 / 标签...'**
  String get assistantSearchHint;

  /// No description provided for @assistantEmptyVault.
  ///
  /// In zh, this message translates to:
  /// **'当前保险库暂无可用条目'**
  String get assistantEmptyVault;

  /// No description provided for @assistantNoMatches.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的条目'**
  String get assistantNoMatches;

  /// No description provided for @assistantCopyAccountTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制账号 (Ctrl+U)'**
  String get assistantCopyAccountTooltip;

  /// No description provided for @assistantCopyPasswordTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制密码 (Enter)'**
  String get assistantCopyPasswordTooltip;

  /// No description provided for @assistantCopyTotpTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制 2FA 验证码 (Ctrl+T)'**
  String get assistantCopyTotpTooltip;

  /// No description provided for @assistantFooterHint.
  ///
  /// In zh, this message translates to:
  /// **'Enter 密码 · Ctrl+U 账号 · Ctrl+T 2FA · Esc 隐藏'**
  String get assistantFooterHint;

  /// No description provided for @assistantCopiedLabelPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get assistantCopiedLabelPassword;

  /// No description provided for @assistantCopiedLabelAccount.
  ///
  /// In zh, this message translates to:
  /// **'账号'**
  String get assistantCopiedLabelAccount;

  /// No description provided for @assistantCopiedLabelTotp.
  ///
  /// In zh, this message translates to:
  /// **'验证码'**
  String get assistantCopiedLabelTotp;

  /// No description provided for @assistantCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已复制{label}（{seconds} 秒后清除）'**
  String assistantCopiedToast(String label, int seconds);

  /// No description provided for @assistantCopiedToastPlain.
  ///
  /// In zh, this message translates to:
  /// **'已复制{label}'**
  String assistantCopiedToastPlain(String label);

  /// No description provided for @addItemTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加项目'**
  String get addItemTitle;

  /// No description provided for @addItemSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'在所有类别中搜索...'**
  String get addItemSearchHint;

  /// No description provided for @addItemDefault.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get addItemDefault;

  /// No description provided for @addItemFromClipboard.
  ///
  /// In zh, this message translates to:
  /// **'从剪贴板添加项目'**
  String get addItemFromClipboard;

  /// No description provided for @addItemClipboardEmpty.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板为空'**
  String get addItemClipboardEmpty;

  /// No description provided for @addItemClipboardNoteTitle.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板备注'**
  String get addItemClipboardNoteTitle;

  /// No description provided for @addItemNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的模板或类别'**
  String get addItemNoMatch;

  /// No description provided for @addItemCreateDefaultLogin.
  ///
  /// In zh, this message translates to:
  /// **'创建默认登录'**
  String get addItemCreateDefaultLogin;

  /// No description provided for @editorNewTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建{category}'**
  String editorNewTitle(String category);

  /// No description provided for @editorEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑项目'**
  String get editorEditTitle;

  /// No description provided for @editorTitleLabel.
  ///
  /// In zh, this message translates to:
  /// **'条目标题 *'**
  String get editorTitleLabel;

  /// No description provided for @editorTitleHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：GitHub、招商银行信用卡'**
  String get editorTitleHint;

  /// No description provided for @editorTitleRequired.
  ///
  /// In zh, this message translates to:
  /// **'请填写条目标题'**
  String get editorTitleRequired;

  /// No description provided for @editorSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存失败: {error}'**
  String editorSaveFailed(String error);

  /// No description provided for @editorDefaultLoginBadge.
  ///
  /// In zh, this message translates to:
  /// **'默认登录'**
  String get editorDefaultLoginBadge;

  /// No description provided for @editorChangeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'更换模板'**
  String get editorChangeTemplate;

  /// No description provided for @editorTargetVaultLabel.
  ///
  /// In zh, this message translates to:
  /// **'保存到保险库'**
  String get editorTargetVaultLabel;

  /// No description provided for @editorSectionFields.
  ///
  /// In zh, this message translates to:
  /// **'字段信息'**
  String get editorSectionFields;

  /// No description provided for @editorGeneratePasswordTooltip.
  ///
  /// In zh, this message translates to:
  /// **'生成强密码'**
  String get editorGeneratePasswordTooltip;

  /// No description provided for @editorImportTotpTooltip.
  ///
  /// In zh, this message translates to:
  /// **'扫码 / 识图导入 2FA'**
  String get editorImportTotpTooltip;

  /// No description provided for @editorDeleteFieldTooltip.
  ///
  /// In zh, this message translates to:
  /// **'删除字段'**
  String get editorDeleteFieldTooltip;

  /// No description provided for @editorTotpHint.
  ///
  /// In zh, this message translates to:
  /// **'粘贴 Base32 密钥或 otpauth://totp/... 链接'**
  String get editorTotpHint;

  /// No description provided for @editorAddCustomField.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义字段'**
  String get editorAddCustomField;

  /// No description provided for @editorCustomFieldName.
  ///
  /// In zh, this message translates to:
  /// **'字段名称'**
  String get editorCustomFieldName;

  /// No description provided for @editorCustomFieldType.
  ///
  /// In zh, this message translates to:
  /// **'字段类型'**
  String get editorCustomFieldType;

  /// No description provided for @editorCustomFieldSensitive.
  ///
  /// In zh, this message translates to:
  /// **'作为敏感信息隐藏显示'**
  String get editorCustomFieldSensitive;

  /// No description provided for @editorAddBtn.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get editorAddBtn;

  /// No description provided for @editorSectionTagsAttachments.
  ///
  /// In zh, this message translates to:
  /// **'标签与附件'**
  String get editorSectionTagsAttachments;

  /// No description provided for @editorTagsLabel.
  ///
  /// In zh, this message translates to:
  /// **'标签（支持逗号或分号分隔）'**
  String get editorTagsLabel;

  /// No description provided for @editorTagsHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：工作, 金融; 常用'**
  String get editorTagsHint;

  /// No description provided for @editorAttPendingMeta.
  ///
  /// In zh, this message translates to:
  /// **'{size} · 待保存加密'**
  String editorAttPendingMeta(String size);

  /// No description provided for @editorAttSavedMeta.
  ///
  /// In zh, this message translates to:
  /// **'{size} · 已分 {chunks} 块加密'**
  String editorAttSavedMeta(String size, int chunks);

  /// No description provided for @editorAttHint.
  ///
  /// In zh, this message translates to:
  /// **'支持 64KB 分块 AES-256-GCM 加密存储证件照片、SSH 私钥、恢复码等文件'**
  String get editorAttHint;

  /// No description provided for @editorTotpInvalid.
  ///
  /// In zh, this message translates to:
  /// **'未识别到有效的 TOTP 密钥或二维码'**
  String get editorTotpInvalid;

  /// No description provided for @editorTotpSelectTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择要填入当前条目的 2FA 账号'**
  String get editorTotpSelectTitle;

  /// No description provided for @editorTotpAccountFallback.
  ///
  /// In zh, this message translates to:
  /// **'账号 #{index}'**
  String editorTotpAccountFallback(int index);

  /// No description provided for @editorTotpFilledToast.
  ///
  /// In zh, this message translates to:
  /// **'已填入 2FA 动态验证码配置'**
  String get editorTotpFilledToast;

  /// No description provided for @fieldTypeText.
  ///
  /// In zh, this message translates to:
  /// **'文本'**
  String get fieldTypeText;

  /// No description provided for @fieldTypeEmail.
  ///
  /// In zh, this message translates to:
  /// **'邮箱'**
  String get fieldTypeEmail;

  /// No description provided for @fieldTypePhone.
  ///
  /// In zh, this message translates to:
  /// **'手机号'**
  String get fieldTypePhone;

  /// No description provided for @fieldTypePassword.
  ///
  /// In zh, this message translates to:
  /// **'密码 / 机密'**
  String get fieldTypePassword;

  /// No description provided for @fieldTypeUrl.
  ///
  /// In zh, this message translates to:
  /// **'网址'**
  String get fieldTypeUrl;

  /// No description provided for @fieldTypeTotp.
  ///
  /// In zh, this message translates to:
  /// **'TOTP 密钥'**
  String get fieldTypeTotp;

  /// No description provided for @fieldTypePasskey.
  ///
  /// In zh, this message translates to:
  /// **'密钥 / Passkey'**
  String get fieldTypePasskey;

  /// No description provided for @fieldTypeNote.
  ///
  /// In zh, this message translates to:
  /// **'多行备注'**
  String get fieldTypeNote;

  /// No description provided for @fieldLabelUsername.
  ///
  /// In zh, this message translates to:
  /// **'用户名 / 账号'**
  String get fieldLabelUsername;

  /// No description provided for @fieldLabelUsernameShort.
  ///
  /// In zh, this message translates to:
  /// **'用户名'**
  String get fieldLabelUsernameShort;

  /// No description provided for @fieldLabelEmail.
  ///
  /// In zh, this message translates to:
  /// **'邮箱'**
  String get fieldLabelEmail;

  /// No description provided for @fieldLabelEmailFull.
  ///
  /// In zh, this message translates to:
  /// **'电子邮箱'**
  String get fieldLabelEmailFull;

  /// No description provided for @fieldLabelPhone.
  ///
  /// In zh, this message translates to:
  /// **'手机号'**
  String get fieldLabelPhone;

  /// No description provided for @fieldLabelPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get fieldLabelPassword;

  /// No description provided for @fieldLabelUrl.
  ///
  /// In zh, this message translates to:
  /// **'网址 (URL)'**
  String get fieldLabelUrl;

  /// No description provided for @fieldLabelTotp.
  ///
  /// In zh, this message translates to:
  /// **'动态验证码 (TOTP)'**
  String get fieldLabelTotp;

  /// No description provided for @fieldLabelNote.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get fieldLabelNote;

  /// No description provided for @fieldLabelHolder.
  ///
  /// In zh, this message translates to:
  /// **'持卡人姓名'**
  String get fieldLabelHolder;

  /// No description provided for @fieldLabelCardNumber.
  ///
  /// In zh, this message translates to:
  /// **'卡号'**
  String get fieldLabelCardNumber;

  /// No description provided for @fieldLabelCardExpiry.
  ///
  /// In zh, this message translates to:
  /// **'有效期 (MM/YY)'**
  String get fieldLabelCardExpiry;

  /// No description provided for @fieldLabelCvv.
  ///
  /// In zh, this message translates to:
  /// **'安全码 (CVV)'**
  String get fieldLabelCvv;

  /// No description provided for @fieldLabelCardPin.
  ///
  /// In zh, this message translates to:
  /// **'取款密码 (PIN)'**
  String get fieldLabelCardPin;

  /// No description provided for @fieldLabelBank.
  ///
  /// In zh, this message translates to:
  /// **'发卡银行'**
  String get fieldLabelBank;

  /// No description provided for @fieldLabelBankName.
  ///
  /// In zh, this message translates to:
  /// **'银行名称'**
  String get fieldLabelBankName;

  /// No description provided for @fieldLabelBankOwner.
  ///
  /// In zh, this message translates to:
  /// **'户名'**
  String get fieldLabelBankOwner;

  /// No description provided for @fieldLabelAccountNo.
  ///
  /// In zh, this message translates to:
  /// **'银行账号'**
  String get fieldLabelAccountNo;

  /// No description provided for @fieldLabelBranch.
  ///
  /// In zh, this message translates to:
  /// **'开户行 / Swift'**
  String get fieldLabelBranch;

  /// No description provided for @fieldLabelBankPin.
  ///
  /// In zh, this message translates to:
  /// **'查询密码 / 网银 PIN'**
  String get fieldLabelBankPin;

  /// No description provided for @fieldLabelReservedPhone.
  ///
  /// In zh, this message translates to:
  /// **'预留手机号'**
  String get fieldLabelReservedPhone;

  /// No description provided for @fieldLabelFullName.
  ///
  /// In zh, this message translates to:
  /// **'姓名'**
  String get fieldLabelFullName;

  /// No description provided for @fieldLabelIdNumber.
  ///
  /// In zh, this message translates to:
  /// **'证件号码'**
  String get fieldLabelIdNumber;

  /// No description provided for @fieldLabelContactPhone.
  ///
  /// In zh, this message translates to:
  /// **'联系电话'**
  String get fieldLabelContactPhone;

  /// No description provided for @fieldLabelAddress.
  ///
  /// In zh, this message translates to:
  /// **'居住地址'**
  String get fieldLabelAddress;

  /// No description provided for @fieldLabelBirthday.
  ///
  /// In zh, this message translates to:
  /// **'出生日期'**
  String get fieldLabelBirthday;

  /// No description provided for @fieldLabelSecureNoteContent.
  ///
  /// In zh, this message translates to:
  /// **'加密笔记内容'**
  String get fieldLabelSecureNoteContent;

  /// No description provided for @fieldLabelProduct.
  ///
  /// In zh, this message translates to:
  /// **'软件名称'**
  String get fieldLabelProduct;

  /// No description provided for @fieldLabelLicenseKey.
  ///
  /// In zh, this message translates to:
  /// **'序列号 / 激活码'**
  String get fieldLabelLicenseKey;

  /// No description provided for @fieldLabelLicenseEmail.
  ///
  /// In zh, this message translates to:
  /// **'授权邮箱'**
  String get fieldLabelLicenseEmail;

  /// No description provided for @fieldLabelLicenseUrl.
  ///
  /// In zh, this message translates to:
  /// **'官网 / 下载地址'**
  String get fieldLabelLicenseUrl;

  /// No description provided for @fieldLabelExpiryDate.
  ///
  /// In zh, this message translates to:
  /// **'到期日期'**
  String get fieldLabelExpiryDate;

  /// No description provided for @fieldLabelSsid.
  ///
  /// In zh, this message translates to:
  /// **'网络名称 (SSID)'**
  String get fieldLabelSsid;

  /// No description provided for @fieldLabelWifiPassword.
  ///
  /// In zh, this message translates to:
  /// **'Wi-Fi 密码'**
  String get fieldLabelWifiPassword;

  /// No description provided for @fieldLabelWifiSecurity.
  ///
  /// In zh, this message translates to:
  /// **'加密类型'**
  String get fieldLabelWifiSecurity;

  /// No description provided for @fieldLabelRouterUrl.
  ///
  /// In zh, this message translates to:
  /// **'路由器管理地址'**
  String get fieldLabelRouterUrl;

  /// No description provided for @fieldLabelAdminPassword.
  ///
  /// In zh, this message translates to:
  /// **'管理员密码'**
  String get fieldLabelAdminPassword;

  /// No description provided for @fieldLabelPassportHolder.
  ///
  /// In zh, this message translates to:
  /// **'持照人姓名'**
  String get fieldLabelPassportHolder;

  /// No description provided for @fieldLabelPassportNo.
  ///
  /// In zh, this message translates to:
  /// **'护照号'**
  String get fieldLabelPassportNo;

  /// No description provided for @fieldLabelCountry.
  ///
  /// In zh, this message translates to:
  /// **'签发国家 / 地区'**
  String get fieldLabelCountry;

  /// No description provided for @fieldLabelIssuedAt.
  ///
  /// In zh, this message translates to:
  /// **'签发日期'**
  String get fieldLabelIssuedAt;

  /// No description provided for @fieldLabelPassportExpiry.
  ///
  /// In zh, this message translates to:
  /// **'有效期至 (YYYY-MM-DD)'**
  String get fieldLabelPassportExpiry;

  /// No description provided for @fieldLabelRelatedUrl.
  ///
  /// In zh, this message translates to:
  /// **'关联网址 (URL)'**
  String get fieldLabelRelatedUrl;

  /// No description provided for @fieldLabelHost.
  ///
  /// In zh, this message translates to:
  /// **'主机名 / IP'**
  String get fieldLabelHost;

  /// No description provided for @fieldLabelOs.
  ///
  /// In zh, this message translates to:
  /// **'操作系统'**
  String get fieldLabelOs;

  /// No description provided for @fieldLabelLoginPassword.
  ///
  /// In zh, this message translates to:
  /// **'登录密码'**
  String get fieldLabelLoginPassword;

  /// No description provided for @fieldLabelPort.
  ///
  /// In zh, this message translates to:
  /// **'端口 / SSH'**
  String get fieldLabelPort;

  /// No description provided for @fieldLabelMiscAccount.
  ///
  /// In zh, this message translates to:
  /// **'编号 / 账号'**
  String get fieldLabelMiscAccount;

  /// No description provided for @fieldLabelMiscSecret.
  ///
  /// In zh, this message translates to:
  /// **'机密内容'**
  String get fieldLabelMiscSecret;

  /// No description provided for @fieldLabelMiscUrl.
  ///
  /// In zh, this message translates to:
  /// **'相关链接'**
  String get fieldLabelMiscUrl;

  /// No description provided for @fieldLabelPasskeyRpId.
  ///
  /// In zh, this message translates to:
  /// **'网站 / 域名 (RP ID)'**
  String get fieldLabelPasskeyRpId;

  /// No description provided for @fieldLabelPasskeyId.
  ///
  /// In zh, this message translates to:
  /// **'通行密钥 / 公钥'**
  String get fieldLabelPasskeyId;

  /// No description provided for @fieldLabelPasskeyPrivateKey.
  ///
  /// In zh, this message translates to:
  /// **'私钥 / 凭据密钥'**
  String get fieldLabelPasskeyPrivateKey;

  /// No description provided for @fieldLabelPasskeyRecovery.
  ///
  /// In zh, this message translates to:
  /// **'恢复码'**
  String get fieldLabelPasskeyRecovery;

  /// No description provided for @strengthEnterPassword.
  ///
  /// In zh, this message translates to:
  /// **'请输入密码'**
  String get strengthEnterPassword;

  /// No description provided for @strengthPrefix.
  ///
  /// In zh, this message translates to:
  /// **'密码强度：{level}'**
  String strengthPrefix(String level);

  /// No description provided for @strengthVeryWeak.
  ///
  /// In zh, this message translates to:
  /// **'极弱'**
  String get strengthVeryWeak;

  /// No description provided for @strengthWeak.
  ///
  /// In zh, this message translates to:
  /// **'弱'**
  String get strengthWeak;

  /// No description provided for @strengthFair.
  ///
  /// In zh, this message translates to:
  /// **'一般'**
  String get strengthFair;

  /// No description provided for @strengthStrong.
  ///
  /// In zh, this message translates to:
  /// **'强'**
  String get strengthStrong;

  /// No description provided for @strengthVeryStrong.
  ///
  /// In zh, this message translates to:
  /// **'极强'**
  String get strengthVeryStrong;

  /// No description provided for @templatePickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择登录模板'**
  String get templatePickerTitle;

  /// No description provided for @templatePickerSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索网站名称、拼音或网址（如 谷歌、Steam、淘宝）...'**
  String get templatePickerSearchHint;

  /// No description provided for @templatePickerEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的登录模板'**
  String get templatePickerEmpty;

  /// No description provided for @templatePickerNotFound.
  ///
  /// In zh, this message translates to:
  /// **'未找到预设网站模板'**
  String get templatePickerNotFound;

  /// No description provided for @templatePickerCreateNamed.
  ///
  /// In zh, this message translates to:
  /// **'使用「{name}」新建自定义登录'**
  String templatePickerCreateNamed(String name);

  /// No description provided for @templatePickerCustomTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义登录（空白模板）'**
  String get templatePickerCustomTitle;

  /// No description provided for @templatePickerCustomSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'手动输入网站名称与网址'**
  String get templatePickerCustomSubtitle;

  /// No description provided for @auditTitle.
  ///
  /// In zh, this message translates to:
  /// **'安全审计'**
  String get auditTitle;

  /// No description provided for @auditGoodEmpty.
  ///
  /// In zh, this message translates to:
  /// **'状态良好，无此类风险条目'**
  String get auditGoodEmpty;

  /// No description provided for @auditScoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'密码健康度评分'**
  String get auditScoreTitle;

  /// No description provided for @auditTotalChecked.
  ///
  /// In zh, this message translates to:
  /// **'已检测 {count} 个包含密码的条目'**
  String auditTotalChecked(int count);

  /// No description provided for @auditCardWeakTitle.
  ///
  /// In zh, this message translates to:
  /// **'弱密码'**
  String get auditCardWeakTitle;

  /// No description provided for @auditCardWeakSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'长度不足 10 位或熵值过低'**
  String get auditCardWeakSubtitle;

  /// No description provided for @auditCardWeakGroup.
  ///
  /// In zh, this message translates to:
  /// **'弱密码条目'**
  String get auditCardWeakGroup;

  /// No description provided for @auditCardReusedTitle.
  ///
  /// In zh, this message translates to:
  /// **'重复使用的密码'**
  String get auditCardReusedTitle;

  /// No description provided for @auditCardReusedSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{count} 组密码被多个网站共用'**
  String auditCardReusedSubtitle(int count);

  /// No description provided for @auditCardReusedGroup.
  ///
  /// In zh, this message translates to:
  /// **'重复密码条目'**
  String get auditCardReusedGroup;

  /// No description provided for @auditCardOldTitle.
  ///
  /// In zh, this message translates to:
  /// **'长期未更换密码'**
  String get auditCardOldTitle;

  /// No description provided for @auditCardOldSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'超过 180 天未更新'**
  String get auditCardOldSubtitle;

  /// No description provided for @auditCardMissing2faTitle.
  ///
  /// In zh, this message translates to:
  /// **'未开启两步验证 (2FA)'**
  String get auditCardMissing2faTitle;

  /// No description provided for @auditCardMissing2faSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'登录条目尚未绑定 TOTP 密钥'**
  String get auditCardMissing2faSubtitle;

  /// No description provided for @auditCardMissing2faGroup.
  ///
  /// In zh, this message translates to:
  /// **'未开启 2FA 的登录项'**
  String get auditCardMissing2faGroup;

  /// No description provided for @auditCardExpiringTitle.
  ///
  /// In zh, this message translates to:
  /// **'即将过期或已过期证件/银行卡'**
  String get auditCardExpiringTitle;

  /// No description provided for @auditCardExpiringSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'60 天内到期'**
  String get auditCardExpiringSubtitle;

  /// No description provided for @auditCardExpiringGroup.
  ///
  /// In zh, this message translates to:
  /// **'即将过期的卡证'**
  String get auditCardExpiringGroup;

  /// No description provided for @browseOpenMenuTooltip.
  ///
  /// In zh, this message translates to:
  /// **'打开分类菜单'**
  String get browseOpenMenuTooltip;

  /// No description provided for @pwdGenTitle.
  ///
  /// In zh, this message translates to:
  /// **'强密码生成器'**
  String get pwdGenTitle;

  /// No description provided for @pwdGenRegenerate.
  ///
  /// In zh, this message translates to:
  /// **'重新生成'**
  String get pwdGenRegenerate;

  /// No description provided for @pwdGenUseThis.
  ///
  /// In zh, this message translates to:
  /// **'使用此密码'**
  String get pwdGenUseThis;

  /// No description provided for @pwdGenCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制密码'**
  String get pwdGenCopy;

  /// No description provided for @pwdGenCopiedAutoClear.
  ///
  /// In zh, this message translates to:
  /// **'已复制密码到剪贴板（{seconds} 秒后自动清除）'**
  String pwdGenCopiedAutoClear(int seconds);

  /// No description provided for @pwdGenCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制密码到剪贴板'**
  String get pwdGenCopied;

  /// No description provided for @pwdGenModeRandom.
  ///
  /// In zh, this message translates to:
  /// **'随机强密码'**
  String get pwdGenModeRandom;

  /// No description provided for @pwdGenModePassphrase.
  ///
  /// In zh, this message translates to:
  /// **'易记短语'**
  String get pwdGenModePassphrase;

  /// No description provided for @pwdGenLengthLabel.
  ///
  /// In zh, this message translates to:
  /// **'密码长度'**
  String get pwdGenLengthLabel;

  /// No description provided for @pwdGenLengthValue.
  ///
  /// In zh, this message translates to:
  /// **'{length} 位'**
  String pwdGenLengthValue(int length);

  /// No description provided for @pwdGenUppercase.
  ///
  /// In zh, this message translates to:
  /// **'包含大写字母 (A-Z)'**
  String get pwdGenUppercase;

  /// No description provided for @pwdGenLowercase.
  ///
  /// In zh, this message translates to:
  /// **'包含小写字母 (a-z)'**
  String get pwdGenLowercase;

  /// No description provided for @pwdGenDigits.
  ///
  /// In zh, this message translates to:
  /// **'包含数字 (0-9)'**
  String get pwdGenDigits;

  /// No description provided for @pwdGenSymbols.
  ///
  /// In zh, this message translates to:
  /// **'包含特殊符号 (!@#\\\$...)'**
  String get pwdGenSymbols;

  /// No description provided for @pwdGenExcludeAmbiguous.
  ///
  /// In zh, this message translates to:
  /// **'排除易混淆字符 (0/O, 1/l/I)'**
  String get pwdGenExcludeAmbiguous;

  /// No description provided for @pwdGenWordCountLabel.
  ///
  /// In zh, this message translates to:
  /// **'单词数量'**
  String get pwdGenWordCountLabel;

  /// No description provided for @pwdGenWordCountValue.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个'**
  String pwdGenWordCountValue(int count);

  /// No description provided for @pwdGenSeparatorLabel.
  ///
  /// In zh, this message translates to:
  /// **'分隔符'**
  String get pwdGenSeparatorLabel;

  /// No description provided for @pwdGenSpace.
  ///
  /// In zh, this message translates to:
  /// **'空格'**
  String get pwdGenSpace;

  /// No description provided for @pwdGenCapitalize.
  ///
  /// In zh, this message translates to:
  /// **'首字母大写'**
  String get pwdGenCapitalize;

  /// No description provided for @pwdGenIncludeNumber.
  ///
  /// In zh, this message translates to:
  /// **'附加随机数字'**
  String get pwdGenIncludeNumber;

  /// No description provided for @pwdGenWordlistHint.
  ///
  /// In zh, this message translates to:
  /// **'词表：EFF 7,776 词标准词库（约 12.9 bits/词）'**
  String get pwdGenWordlistHint;

  /// No description provided for @totpScreenTitle.
  ///
  /// In zh, this message translates to:
  /// **'动态验证码 (2FA)'**
  String get totpScreenTitle;

  /// No description provided for @totpImportTooltip.
  ///
  /// In zh, this message translates to:
  /// **'扫码 / 识图导入 2FA'**
  String get totpImportTooltip;

  /// No description provided for @totpManualAddTooltip.
  ///
  /// In zh, this message translates to:
  /// **'手动添加带 TOTP 的登录项'**
  String get totpManualAddTooltip;

  /// No description provided for @totpEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'暂无配置 TOTP 的条目。\n可直接扫描二维码、识别截图或粘贴 otpauth:// 与 Google 验证器迁移链接导入。'**
  String get totpEmptyHint;

  /// No description provided for @totpCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {title} 验证码'**
  String totpCopiedToast(String title);

  /// No description provided for @totpSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'扫码 / 导入 2FA 动态验证码'**
  String get totpSheetTitle;

  /// No description provided for @totpSheetCameraTitle.
  ///
  /// In zh, this message translates to:
  /// **'摄像头实时扫码'**
  String get totpSheetCameraTitle;

  /// No description provided for @totpSheetCameraSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'扫描网页 2FA 二维码或 Google 验证器迁移码'**
  String get totpSheetCameraSubtitle;

  /// No description provided for @totpSheetClipboardTitle.
  ///
  /// In zh, this message translates to:
  /// **'识别剪贴板截图'**
  String get totpSheetClipboardTitle;

  /// No description provided for @totpSheetClipboardSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'使用 Win+Shift+S 截取二维码后点击一键识别'**
  String get totpSheetClipboardSubtitle;

  /// No description provided for @totpSheetFileTitle.
  ///
  /// In zh, this message translates to:
  /// **'从图片文件识别二维码'**
  String get totpSheetFileTitle;

  /// No description provided for @totpSheetFileSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'支持 PNG / JPG / BMP / WebP 等常见二维码截图'**
  String get totpSheetFileSubtitle;

  /// No description provided for @totpSheetManualTitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴 otpauth:// 链接或 Base32 密钥'**
  String get totpSheetManualTitle;

  /// No description provided for @totpSheetManualSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'也支持粘贴 Google Authenticator 迁移链接'**
  String get totpSheetManualSubtitle;

  /// No description provided for @totpClipboardNoImage.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板中没有图片，请先截图（如 Win+Shift+S）再试'**
  String get totpClipboardNoImage;

  /// No description provided for @totpClipboardNoQr.
  ///
  /// In zh, this message translates to:
  /// **'未能在剪贴板截图中识别到二维码'**
  String get totpClipboardNoQr;

  /// No description provided for @totpPickImageTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择包含 2FA 二维码的图片'**
  String get totpPickImageTitle;

  /// No description provided for @totpFileNoQr.
  ///
  /// In zh, this message translates to:
  /// **'未能在所选图片中识别到二维码'**
  String get totpFileNoQr;

  /// No description provided for @totpManualDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴 2FA 密钥或二维码链接'**
  String get totpManualDialogTitle;

  /// No description provided for @totpManualDialogHint.
  ///
  /// In zh, this message translates to:
  /// **'otpauth://totp/...、otpauth-migration://... 或 Base32 密钥'**
  String get totpManualDialogHint;

  /// No description provided for @totpManualParseBtn.
  ///
  /// In zh, this message translates to:
  /// **'解析'**
  String get totpManualParseBtn;

  /// No description provided for @totpDefaultLoginTitle.
  ///
  /// In zh, this message translates to:
  /// **'2FA 登录项'**
  String get totpDefaultLoginTitle;

  /// No description provided for @totpInvalidData.
  ///
  /// In zh, this message translates to:
  /// **'未识别到有效的 2FA 二维码或迁移数据'**
  String get totpInvalidData;

  /// No description provided for @totpHotpUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'仅检测到 HOTP 计数器令牌，当前版本仅支持 TOTP 动态验证码'**
  String get totpHotpUnsupported;

  /// No description provided for @totpRecognizedTitle.
  ///
  /// In zh, this message translates to:
  /// **'识别到 2FA 动态验证码'**
  String get totpRecognizedTitle;

  /// No description provided for @totpUnspecifiedIssuer.
  ///
  /// In zh, this message translates to:
  /// **'未指定服务商'**
  String get totpUnspecifiedIssuer;

  /// No description provided for @totpBindExistingBtn.
  ///
  /// In zh, this message translates to:
  /// **'绑定到已有条目'**
  String get totpBindExistingBtn;

  /// No description provided for @totpCreateNewBtn.
  ///
  /// In zh, this message translates to:
  /// **'新建登录条目'**
  String get totpCreateNewBtn;

  /// No description provided for @totpCreatedWith2fa.
  ///
  /// In zh, this message translates to:
  /// **'已新建「{title}」并启用 2FA'**
  String totpCreatedWith2fa(String title);

  /// No description provided for @totpNoBindableItems.
  ///
  /// In zh, this message translates to:
  /// **'当前没有可绑定的已有条目，请先新建'**
  String get totpNoBindableItems;

  /// No description provided for @totpSelectBindTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择要绑定的条目'**
  String get totpSelectBindTitle;

  /// No description provided for @totpBoundToItem.
  ///
  /// In zh, this message translates to:
  /// **'已为「{title}」绑定 2FA 验证码'**
  String totpBoundToItem(String title);

  /// No description provided for @totpBatchMigrateTitle.
  ///
  /// In zh, this message translates to:
  /// **'Google 验证器批量迁移 ({count} 项)'**
  String totpBatchMigrateTitle(int count);

  /// No description provided for @totpBatchHotpSkipped.
  ///
  /// In zh, this message translates to:
  /// **'注：已自动跳过 {count} 个仅支持计数器的 HOTP 条目。'**
  String totpBatchHotpSkipped(int count);

  /// No description provided for @totpBatchImportBtn.
  ///
  /// In zh, this message translates to:
  /// **'导入选中项 ({count})'**
  String totpBatchImportBtn(int count);

  /// No description provided for @totpBatchImportedToast.
  ///
  /// In zh, this message translates to:
  /// **'成功批量导入 {count} 个 2FA 登录条目'**
  String totpBatchImportedToast(int count);

  /// No description provided for @qrScannerTitle.
  ///
  /// In zh, this message translates to:
  /// **'扫描 2FA 二维码'**
  String get qrScannerTitle;

  /// No description provided for @qrFlashOffTooltip.
  ///
  /// In zh, this message translates to:
  /// **'关闭闪光灯'**
  String get qrFlashOffTooltip;

  /// No description provided for @qrFlashOnTooltip.
  ///
  /// In zh, this message translates to:
  /// **'开启闪光灯'**
  String get qrFlashOnTooltip;

  /// No description provided for @qrGalleryBtn.
  ///
  /// In zh, this message translates to:
  /// **'相册识图'**
  String get qrGalleryBtn;

  /// No description provided for @qrScannerHint.
  ///
  /// In zh, this message translates to:
  /// **'对准 2FA 二维码或 Google Authenticator 迁移二维码'**
  String get qrScannerHint;

  /// No description provided for @webdavConfigTitle.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 云同步 · {name}'**
  String webdavConfigTitle(String name);

  /// No description provided for @webdavConfigInfo.
  ///
  /// In zh, this message translates to:
  /// **'所有数据在本地使用 AES-256-GCM 加密后才上传至你的 WebDAV 服务器（支持坚果云、群晖 NAS、Nextcloud 等）。'**
  String get webdavConfigInfo;

  /// No description provided for @webdavPresetJianguoyun.
  ///
  /// In zh, this message translates to:
  /// **'坚果云预设'**
  String get webdavPresetJianguoyun;

  /// No description provided for @webdavPresetNextcloud.
  ///
  /// In zh, this message translates to:
  /// **'Nextcloud 示例'**
  String get webdavPresetNextcloud;

  /// No description provided for @webdavServerUrlLabel.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 服务器地址'**
  String get webdavServerUrlLabel;

  /// No description provided for @webdavUsernameLabel.
  ///
  /// In zh, this message translates to:
  /// **'用户名 / 邮箱'**
  String get webdavUsernameLabel;

  /// No description provided for @webdavPasswordLabel.
  ///
  /// In zh, this message translates to:
  /// **'应用专用密码 / WebDAV 密码'**
  String get webdavPasswordLabel;

  /// No description provided for @webdavRemoteDirLabel.
  ///
  /// In zh, this message translates to:
  /// **'远程目录路径'**
  String get webdavRemoteDirLabel;

  /// No description provided for @webdavAutoSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'变更后自动同步'**
  String get webdavAutoSyncTitle;

  /// No description provided for @webdavAutoSyncSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'新增、编辑或删除条目后自动防抖上传合并（推荐开启）'**
  String get webdavAutoSyncSubtitle;

  /// No description provided for @webdavTestBtn.
  ///
  /// In zh, this message translates to:
  /// **'测试连接'**
  String get webdavTestBtn;

  /// No description provided for @webdavTestSuccess.
  ///
  /// In zh, this message translates to:
  /// **'WebDAV 连接测试成功！'**
  String get webdavTestSuccess;

  /// No description provided for @webdavSaveAndSyncBtn.
  ///
  /// In zh, this message translates to:
  /// **'保存并立即同步'**
  String get webdavSaveAndSyncBtn;

  /// No description provided for @webdavRequireUrlAndUser.
  ///
  /// In zh, this message translates to:
  /// **'请填写 WebDAV 服务器地址和用户名'**
  String get webdavRequireUrlAndUser;

  /// No description provided for @webdavSaveAndSyncDone.
  ///
  /// In zh, this message translates to:
  /// **'已保存并同步：拉取 {downloaded} 项，上传 {uploaded} 项'**
  String webdavSaveAndSyncDone(int downloaded, int uploaded);

  /// No description provided for @webdavRestoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'从 WebDAV 恢复保险库'**
  String get webdavRestoreTitle;

  /// No description provided for @webdavRestoreScanBtn.
  ///
  /// In zh, this message translates to:
  /// **'扫描远端保险库 (.vpx / 增量目录)'**
  String get webdavRestoreScanBtn;

  /// No description provided for @webdavRestoreScanningBtn.
  ///
  /// In zh, this message translates to:
  /// **'正在扫描...'**
  String get webdavRestoreScanningBtn;

  /// No description provided for @webdavRestoreFoundCount.
  ///
  /// In zh, this message translates to:
  /// **'发现 {count} 个远端保险库：'**
  String webdavRestoreFoundCount(int count);

  /// No description provided for @webdavRestoreNoFiles.
  ///
  /// In zh, this message translates to:
  /// **'目录中暂未发现 .vpx 文件，可在下方手动输入保险库文件名恢复'**
  String get webdavRestoreNoFiles;

  /// No description provided for @webdavRestoreManualIdLabel.
  ///
  /// In zh, this message translates to:
  /// **'手动输入远端文件名或保险库 ID'**
  String get webdavRestoreManualIdLabel;

  /// No description provided for @webdavRestoreManualIdHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：6f1a2b3c-... 或 myvault.vpx'**
  String get webdavRestoreManualIdHint;

  /// No description provided for @webdavRestoreVaultPwdLabel.
  ///
  /// In zh, this message translates to:
  /// **'保险库主密码'**
  String get webdavRestoreVaultPwdLabel;

  /// No description provided for @webdavRestoreMissingId.
  ///
  /// In zh, this message translates to:
  /// **'请选择或输入要恢复的远端保险库文件 ID'**
  String get webdavRestoreMissingId;

  /// No description provided for @webdavRestoreMissingPwd.
  ///
  /// In zh, this message translates to:
  /// **'请输入该保险库的主密码以解密验证'**
  String get webdavRestoreMissingPwd;

  /// No description provided for @webdavRestoreAction.
  ///
  /// In zh, this message translates to:
  /// **'拉取并解锁'**
  String get webdavRestoreAction;

  /// No description provided for @webdavRestoreActionBusy.
  ///
  /// In zh, this message translates to:
  /// **'正在恢复...'**
  String get webdavRestoreActionBusy;

  /// No description provided for @webdavRestoreLinkedToast.
  ///
  /// In zh, this message translates to:
  /// **'已从 WebDAV 恢复「{name}」并关联原同步 ID'**
  String webdavRestoreLinkedToast(String name);

  /// No description provided for @webdavRestoreClonedToast.
  ///
  /// In zh, this message translates to:
  /// **'检测到本地已存在同 ID 保险库，已作为新副本「{name}」导入'**
  String webdavRestoreClonedToast(String name);

  /// No description provided for @exportVerifyTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出二次验证'**
  String get exportVerifyTitle;

  /// No description provided for @exportVerifyHeader.
  ///
  /// In zh, this message translates to:
  /// **'保险库：{vaultName}\n导出格式：{formatLabel}'**
  String exportVerifyHeader(String vaultName, String formatLabel);

  /// No description provided for @exportVerifyPlaintextWarn.
  ///
  /// In zh, this message translates to:
  /// **'安全警告：{ext} 为明文格式，不包含任何加密保护，导出的所有密码与 TOTP 密钥均可直接读取。请妥善保管并在迁移完成后彻底删除！'**
  String exportVerifyPlaintextWarn(String ext);

  /// No description provided for @exportVerifyEncryptedDesc.
  ///
  /// In zh, this message translates to:
  /// **'导出加密备份文件前需要重新验证主密码，以防止他人趁设备未锁定时复制您的保险库数据。'**
  String get exportVerifyEncryptedDesc;

  /// No description provided for @exportVerifyPwdLabel.
  ///
  /// In zh, this message translates to:
  /// **'请输入主密码以继续导出'**
  String get exportVerifyPwdLabel;

  /// No description provided for @exportVerifyPwdWrong.
  ///
  /// In zh, this message translates to:
  /// **'主密码错误，请重新输入'**
  String get exportVerifyPwdWrong;

  /// No description provided for @exportVerifyBtn.
  ///
  /// In zh, this message translates to:
  /// **'验证并导出'**
  String get exportVerifyBtn;

  /// No description provided for @exportVerifyingBtn.
  ///
  /// In zh, this message translates to:
  /// **'正在验证...'**
  String get exportVerifyingBtn;

  /// No description provided for @exportFormatTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出密码 — 选择文件格式'**
  String get exportFormatTitle;

  /// No description provided for @exportFormatSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'当前保险库「{name}」共有 {count} 条有效记录：'**
  String exportFormatSubtitle(String name, int count);

  /// No description provided for @exportBadgeEncrypted.
  ///
  /// In zh, this message translates to:
  /// **'已加密'**
  String get exportBadgeEncrypted;

  /// No description provided for @exportBadgePlaintext.
  ///
  /// In zh, this message translates to:
  /// **'明文'**
  String get exportBadgePlaintext;

  /// No description provided for @exportNextVerifyBtn.
  ///
  /// In zh, this message translates to:
  /// **'下一步（验证主密码）'**
  String get exportNextVerifyBtn;

  /// No description provided for @exportLockedCancelled.
  ///
  /// In zh, this message translates to:
  /// **'保险库已锁定，导出已取消'**
  String get exportLockedCancelled;

  /// No description provided for @exportDialogTitleEncrypted.
  ///
  /// In zh, this message translates to:
  /// **'导出{label}'**
  String exportDialogTitleEncrypted(String label);

  /// No description provided for @exportDialogTitlePlaintext.
  ///
  /// In zh, this message translates to:
  /// **'导出{label}（明文请注意保密）'**
  String exportDialogTitlePlaintext(String label);

  /// No description provided for @exportSuccessToast.
  ///
  /// In zh, this message translates to:
  /// **'已导出 {label} 到: {path}'**
  String exportSuccessToast(String label, String path);

  /// No description provided for @exportFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'导出失败：{error}'**
  String exportFailedToast(String error);

  /// No description provided for @exportShareSubjectEncrypted.
  ///
  /// In zh, this message translates to:
  /// **'VaultPass 加密保险库备份 ({name})'**
  String exportShareSubjectEncrypted(String name);

  /// No description provided for @exportShareSubjectPlaintext.
  ///
  /// In zh, this message translates to:
  /// **'VaultPass {label} 导出（明文请注意保密）'**
  String exportShareSubjectPlaintext(String label);

  /// No description provided for @importPickTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择密码导入文件（支持 CSV / JSON / TXT）'**
  String get importPickTitle;

  /// No description provided for @importVpxRedirect.
  ///
  /// In zh, this message translates to:
  /// **'这是加密保险库 (.vpx)，请在解锁/欢迎页使用“从 .vpx 加密备份恢复”'**
  String get importVpxRedirect;

  /// No description provided for @importUnsupportedExt.
  ///
  /// In zh, this message translates to:
  /// **'不支持导入 .{ext} 二进制文件，请选择 CSV、JSON 或 TXT 文件'**
  String importUnsupportedExt(Object ext);

  /// No description provided for @importTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'导入文件过大（超过 50 MB）'**
  String get importTooLarge;

  /// No description provided for @importNoRecords.
  ///
  /// In zh, this message translates to:
  /// **'未在文件中识别到可导入的密码记录，请检查文件内容'**
  String get importNoRecords;

  /// No description provided for @importSuccessToast.
  ///
  /// In zh, this message translates to:
  /// **'成功导入 {count} 条记录（识别格式：{format}）'**
  String importSuccessToast(int count, String format);

  /// No description provided for @importFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'导入失败：{error}'**
  String importFailedToast(String error);

  /// No description provided for @totpLiveCodeLabel.
  ///
  /// In zh, this message translates to:
  /// **'当前动态验证码'**
  String get totpLiveCodeLabel;

  /// No description provided for @totpInvalidConfigHint.
  ///
  /// In zh, this message translates to:
  /// **'无法解析为有效的 TOTP 配置，请检查密钥或重新扫码'**
  String get totpInvalidConfigHint;

  /// No description provided for @totpMultiMigrationHint.
  ///
  /// In zh, this message translates to:
  /// **'检测到多账号迁移二维码，请点击右侧扫码按钮选择单个账号或前往动态验证码页批量导入'**
  String get totpMultiMigrationHint;

  /// No description provided for @detailTotpSecretLabel.
  ///
  /// In zh, this message translates to:
  /// **'TOTP 密钥配置'**
  String get detailTotpSecretLabel;

  /// No description provided for @totpComputingPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'计算中...'**
  String get totpComputingPlaceholder;

  /// No description provided for @settingsGroupDiagnostics.
  ///
  /// In zh, this message translates to:
  /// **'诊断与反馈'**
  String get settingsGroupDiagnostics;

  /// No description provided for @settingsDiagnosticLoggingTitle.
  ///
  /// In zh, this message translates to:
  /// **'启用本地诊断日志'**
  String get settingsDiagnosticLoggingTitle;

  /// No description provided for @settingsDiagnosticLoggingSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'记录运行错误与诊断事件到脱敏日志文件（不包含密码、密钥或网址）'**
  String get settingsDiagnosticLoggingSubtitle;

  /// No description provided for @settingsViewDiagnosticsTitle.
  ///
  /// In zh, this message translates to:
  /// **'查看与导出诊断日志'**
  String get settingsViewDiagnosticsTitle;

  /// No description provided for @settingsViewDiagnosticsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'检查已脱敏的运行日志、导出日志文件或清空记录'**
  String get settingsViewDiagnosticsSubtitle;

  /// No description provided for @settingsGithubFeedbackTitle.
  ///
  /// In zh, this message translates to:
  /// **'一键提交 GitHub 问题反馈'**
  String get settingsGithubFeedbackTitle;

  /// No description provided for @settingsGithubFeedbackSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'自动导入脱敏日志与环境信息，直达 GitHub Issue 页面'**
  String get settingsGithubFeedbackSubtitle;

  /// No description provided for @menuHelpDiagnostics.
  ///
  /// In zh, this message translates to:
  /// **'查看诊断日志'**
  String get menuHelpDiagnostics;

  /// No description provided for @menuHelpFeedback.
  ///
  /// In zh, this message translates to:
  /// **'提交 GitHub 反馈...'**
  String get menuHelpFeedback;

  /// No description provided for @diagLogViewerTitle.
  ///
  /// In zh, this message translates to:
  /// **'诊断日志'**
  String get diagLogViewerTitle;

  /// No description provided for @diagLogStatusEnabled.
  ///
  /// In zh, this message translates to:
  /// **'日志记录已开启'**
  String get diagLogStatusEnabled;

  /// No description provided for @diagLogStatusDisabled.
  ///
  /// In zh, this message translates to:
  /// **'日志记录已关闭（仅内存缓存）'**
  String get diagLogStatusDisabled;

  /// No description provided for @diagLogStatsSummary.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条记录 · {size}'**
  String diagLogStatsSummary(int count, String size);

  /// No description provided for @diagLogEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'暂无诊断日志。若要排查问题，请先开启本地诊断日志后复现问题。'**
  String get diagLogEmptyHint;

  /// No description provided for @diagCopyLogs.
  ///
  /// In zh, this message translates to:
  /// **'复制日志'**
  String get diagCopyLogs;

  /// No description provided for @diagLogsCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'脱敏诊断日志已复制到剪贴板'**
  String get diagLogsCopiedToast;

  /// No description provided for @diagExportLogs.
  ///
  /// In zh, this message translates to:
  /// **'导出日志'**
  String get diagExportLogs;

  /// No description provided for @diagExportLogsDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出诊断日志'**
  String get diagExportLogsDialogTitle;

  /// No description provided for @diagExportSuccessToast.
  ///
  /// In zh, this message translates to:
  /// **'诊断日志已导出至 {path}'**
  String diagExportSuccessToast(String path);

  /// No description provided for @diagExportFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'导出诊断日志失败：{error}'**
  String diagExportFailedToast(String error);

  /// No description provided for @diagClearLogs.
  ///
  /// In zh, this message translates to:
  /// **'清空日志'**
  String get diagClearLogs;

  /// No description provided for @diagLogsClearedToast.
  ///
  /// In zh, this message translates to:
  /// **'已清空诊断日志'**
  String get diagLogsClearedToast;

  /// No description provided for @diagSubmitToGithub.
  ///
  /// In zh, this message translates to:
  /// **'提交到 GitHub 反馈'**
  String get diagSubmitToGithub;

  /// No description provided for @feedbackGithubTitle.
  ///
  /// In zh, this message translates to:
  /// **'提交 GitHub 问题反馈'**
  String get feedbackGithubTitle;

  /// No description provided for @feedbackTypeBug.
  ///
  /// In zh, this message translates to:
  /// **'Bug 反馈'**
  String get feedbackTypeBug;

  /// No description provided for @feedbackTypeFeature.
  ///
  /// In zh, this message translates to:
  /// **'功能建议'**
  String get feedbackTypeFeature;

  /// No description provided for @feedbackTitleLabel.
  ///
  /// In zh, this message translates to:
  /// **'反馈标题（可选）'**
  String get feedbackTitleLabel;

  /// No description provided for @feedbackTitleHint.
  ///
  /// In zh, this message translates to:
  /// **'简要描述遇到的问题或建议'**
  String get feedbackTitleHint;

  /// No description provided for @feedbackDescLabel.
  ///
  /// In zh, this message translates to:
  /// **'问题描述 / 复现步骤'**
  String get feedbackDescLabel;

  /// No description provided for @feedbackDescHint.
  ///
  /// In zh, this message translates to:
  /// **'请描述问题现象、复现步骤或改进建议...'**
  String get feedbackDescHint;

  /// No description provided for @feedbackIncludeLogsTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动导入诊断日志（已脱敏）'**
  String get feedbackIncludeLogsTitle;

  /// No description provided for @feedbackIncludeLogsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'自动脱敏密码、密钥、TOTP、邮箱、网址与用户目录后附带到反馈内容'**
  String get feedbackIncludeLogsSubtitle;

  /// No description provided for @feedbackImportLogFile.
  ///
  /// In zh, this message translates to:
  /// **'导入外部日志文件...'**
  String get feedbackImportLogFile;

  /// No description provided for @feedbackImportLogFileDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择要导入的日志文件'**
  String get feedbackImportLogFileDialogTitle;

  /// No description provided for @feedbackImportedFileChip.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {name}（{lines} 行）'**
  String feedbackImportedFileChip(String name, int lines);

  /// No description provided for @feedbackImportFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'读取日志文件失败：{error}'**
  String feedbackImportFailedToast(String error);

  /// No description provided for @feedbackLoggingOffBanner.
  ///
  /// In zh, this message translates to:
  /// **'当前未开启本地诊断日志且暂无缓存记录，建议先开启后再复现问题。'**
  String get feedbackLoggingOffBanner;

  /// No description provided for @feedbackEnableLoggingNow.
  ///
  /// In zh, this message translates to:
  /// **'立即开启'**
  String get feedbackEnableLoggingNow;

  /// No description provided for @feedbackLogsLineCount.
  ///
  /// In zh, this message translates to:
  /// **'当前将附带 {lines} 行脱敏日志'**
  String feedbackLogsLineCount(int lines);

  /// No description provided for @feedbackNoLogsWillAttach.
  ///
  /// In zh, this message translates to:
  /// **'当前无可用日志，将仅附带环境信息'**
  String get feedbackNoLogsWillAttach;

  /// No description provided for @feedbackOpenGithubBtn.
  ///
  /// In zh, this message translates to:
  /// **'一键导入并打开 GitHub'**
  String get feedbackOpenGithubBtn;

  /// No description provided for @feedbackOpenedToast.
  ///
  /// In zh, this message translates to:
  /// **'已打开 GitHub 反馈页面，完整内容也已复制到剪贴板'**
  String get feedbackOpenedToast;

  /// No description provided for @feedbackOpenedTruncatedToast.
  ///
  /// In zh, this message translates to:
  /// **'已打开 GitHub 反馈页面（日志较长已在 URL 中截断，完整内容已复制到剪贴板可直接 Ctrl+V 粘贴）'**
  String get feedbackOpenedTruncatedToast;

  /// No description provided for @feedbackLaunchFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'无法打开浏览器，完整反馈内容已复制到剪贴板，请手动访问 GitHub Issues 粘贴提交'**
  String get feedbackLaunchFailedToast;

  /// No description provided for @editorVaultLockedError.
  ///
  /// In zh, this message translates to:
  /// **'保险库已锁定'**
  String get editorVaultLockedError;

  /// No description provided for @editorDiscardTitle.
  ///
  /// In zh, this message translates to:
  /// **'放弃未保存的更改？'**
  String get editorDiscardTitle;

  /// No description provided for @editorDiscardMessage.
  ///
  /// In zh, this message translates to:
  /// **'当前有未保存的更改，离开后将丢失这些修改。'**
  String get editorDiscardMessage;

  /// No description provided for @editorDiscardBtn.
  ///
  /// In zh, this message translates to:
  /// **'放弃更改'**
  String get editorDiscardBtn;

  /// No description provided for @settingsAutofillOpenFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开系统自动填充设置，请在系统设置中手动启用 VaultPass'**
  String get settingsAutofillOpenFailed;

  /// No description provided for @importSkippedSuffix.
  ///
  /// In zh, this message translates to:
  /// **'（已跳过 {count} 条无效或已删除记录）'**
  String importSkippedSuffix(Object count);

  /// No description provided for @feedbackLogTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'文件超出 5 MB 大小限制'**
  String get feedbackLogTooLarge;

  /// No description provided for @exportFormatVpxLabel.
  ///
  /// In zh, this message translates to:
  /// **'加密备份 (.vpx)'**
  String get exportFormatVpxLabel;

  /// No description provided for @exportFormatVpxDesc.
  ///
  /// In zh, this message translates to:
  /// **'Argon2id + AES-256-GCM 端到端加密，完整保留全部数据，推荐用于备份与跨设备迁移'**
  String get exportFormatVpxDesc;

  /// No description provided for @exportFormatJsonLabel.
  ///
  /// In zh, this message translates to:
  /// **'JSON 文件 (.json)'**
  String get exportFormatJsonLabel;

  /// No description provided for @exportFormatJsonDesc.
  ///
  /// In zh, this message translates to:
  /// **'结构化明文，完整保留类别、自定义字段、标签与收藏状态'**
  String get exportFormatJsonDesc;

  /// No description provided for @exportFormatCsvLabel.
  ///
  /// In zh, this message translates to:
  /// **'CSV 表格 (.csv)'**
  String get exportFormatCsvLabel;

  /// No description provided for @exportFormatCsvDesc.
  ///
  /// In zh, this message translates to:
  /// **'通用明文表格（UTF-8 含 BOM，Excel 可直接打开无乱码），兼容主流密码管理器'**
  String get exportFormatCsvDesc;

  /// No description provided for @exportFormatTxtLabel.
  ///
  /// In zh, this message translates to:
  /// **'纯文本 (.txt)'**
  String get exportFormatTxtLabel;

  /// No description provided for @exportFormatTxtDesc.
  ///
  /// In zh, this message translates to:
  /// **'按条目分块排版，便于人工查阅、打印归档或重新导入 VaultPass'**
  String get exportFormatTxtDesc;

  /// No description provided for @templateGroupTechAndCloud.
  ///
  /// In zh, this message translates to:
  /// **'科技与云盘'**
  String get templateGroupTechAndCloud;

  /// No description provided for @templateGroupSocial.
  ///
  /// In zh, this message translates to:
  /// **'社交与社区'**
  String get templateGroupSocial;

  /// No description provided for @templateGroupShoppingAndPay.
  ///
  /// In zh, this message translates to:
  /// **'购物与支付'**
  String get templateGroupShoppingAndPay;

  /// No description provided for @templateGroupGaming.
  ///
  /// In zh, this message translates to:
  /// **'游戏平台'**
  String get templateGroupGaming;

  /// No description provided for @templateGroupMedia.
  ///
  /// In zh, this message translates to:
  /// **'影音娱乐'**
  String get templateGroupMedia;

  /// No description provided for @templateGroupDevAndWork.
  ///
  /// In zh, this message translates to:
  /// **'开发与办公'**
  String get templateGroupDevAndWork;

  /// No description provided for @pwdWarn1.
  ///
  /// In zh, this message translates to:
  /// **'连续键盘按键路径极易被猜测'**
  String get pwdWarn1;

  /// No description provided for @pwdWarn2.
  ///
  /// In zh, this message translates to:
  /// **'短键盘规律组合容易被猜测'**
  String get pwdWarn2;

  /// No description provided for @pwdWarn3.
  ///
  /// In zh, this message translates to:
  /// **'单字符重复（如 aaa）极易被破解'**
  String get pwdWarn3;

  /// No description provided for @pwdWarn4.
  ///
  /// In zh, this message translates to:
  /// **'重复片段组合仅略强于简单重复'**
  String get pwdWarn4;

  /// No description provided for @pwdWarn5.
  ///
  /// In zh, this message translates to:
  /// **'属于全球 Top-10 高危常见密码'**
  String get pwdWarn5;

  /// No description provided for @pwdWarn6.
  ///
  /// In zh, this message translates to:
  /// **'属于全球 Top-100 常见弱密码'**
  String get pwdWarn6;

  /// No description provided for @pwdWarn7.
  ///
  /// In zh, this message translates to:
  /// **'属于非常常见的弱密码'**
  String get pwdWarn7;

  /// No description provided for @pwdWarn8.
  ///
  /// In zh, this message translates to:
  /// **'与常见弱密码高度相似'**
  String get pwdWarn8;

  /// No description provided for @pwdWarn9.
  ///
  /// In zh, this message translates to:
  /// **'连续字母或数字序列（如 abc / 1234）易被猜测'**
  String get pwdWarn9;

  /// No description provided for @pwdWarn10.
  ///
  /// In zh, this message translates to:
  /// **'包含近期年份容易被猜中'**
  String get pwdWarn10;

  /// No description provided for @pwdWarn11.
  ///
  /// In zh, this message translates to:
  /// **'单个常见英文单词易被字典攻击'**
  String get pwdWarn11;

  /// No description provided for @pwdWarn12.
  ///
  /// In zh, this message translates to:
  /// **'包含常见日期模式容易被猜中'**
  String get pwdWarn12;

  /// No description provided for @pwdWarn13.
  ///
  /// In zh, this message translates to:
  /// **'纯姓名或常见姓氏组合易被猜中'**
  String get pwdWarn13;

  /// No description provided for @pwdWarn14.
  ///
  /// In zh, this message translates to:
  /// **'包含常见人名或姓氏'**
  String get pwdWarn14;

  /// No description provided for @pwdWarn15.
  ///
  /// In zh, this message translates to:
  /// **'属于常见弱密码，极易被字典攻击破解'**
  String get pwdWarn15;

  /// No description provided for @pwdWarn16.
  ///
  /// In zh, this message translates to:
  /// **'包含常见弱密码词根、键盘路径或年份组合，容易被猜解'**
  String get pwdWarn16;

  /// No description provided for @settingsCheckUpdateTitle.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get settingsCheckUpdateTitle;

  /// No description provided for @settingsCheckUpdateSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'当前版本 v{version} · 从 GitHub Releases 检查最新版本'**
  String settingsCheckUpdateSubtitle(String version);

  /// No description provided for @settingsCheckUpdateChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在检查更新...'**
  String get settingsCheckUpdateChecking;

  /// No description provided for @settingsCheckUpdateUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'当前已是最新版本 (v{version})'**
  String settingsCheckUpdateUpToDate(String version);

  /// No description provided for @settingsCheckUpdateAvailable.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本 v{version}，点击查看更新详情与下载'**
  String settingsCheckUpdateAvailable(String version);

  /// No description provided for @settingsCheckUpdateBadgeNew.
  ///
  /// In zh, this message translates to:
  /// **'有新版本'**
  String get settingsCheckUpdateBadgeNew;

  /// No description provided for @settingsCheckUpdateActionRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get settingsCheckUpdateActionRetry;

  /// No description provided for @menuHelpCheckUpdate.
  ///
  /// In zh, this message translates to:
  /// **'检查更新...'**
  String get menuHelpCheckUpdate;

  /// No description provided for @updateDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get updateDialogTitle;

  /// No description provided for @updateDialogAvailableTitle.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本'**
  String get updateDialogAvailableTitle;

  /// No description provided for @updateDialogUpToDateTitle.
  ///
  /// In zh, this message translates to:
  /// **'已是最新版本'**
  String get updateDialogUpToDateTitle;

  /// No description provided for @updateDialogFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'检查更新失败'**
  String get updateDialogFailedTitle;

  /// No description provided for @updateDialogVersionCompare.
  ///
  /// In zh, this message translates to:
  /// **'当前版本 v{current} → 最新版本 v{latest}'**
  String updateDialogVersionCompare(String current, String latest);

  /// No description provided for @updateDialogPublishedAt.
  ///
  /// In zh, this message translates to:
  /// **'发布时间：{date}'**
  String updateDialogPublishedAt(String date);

  /// No description provided for @updateDialogReleaseNotesLabel.
  ///
  /// In zh, this message translates to:
  /// **'更新说明'**
  String get updateDialogReleaseNotesLabel;

  /// No description provided for @updateDialogNoReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'本次发布未附带更新说明。'**
  String get updateDialogNoReleaseNotes;

  /// No description provided for @updateDialogDownloadAssetBtn.
  ///
  /// In zh, this message translates to:
  /// **'下载安装包 ({name})'**
  String updateDialogDownloadAssetBtn(String name);

  /// No description provided for @updateDialogOpenReleaseBtn.
  ///
  /// In zh, this message translates to:
  /// **'前往 GitHub 发布页'**
  String get updateDialogOpenReleaseBtn;

  /// No description provided for @updateDialogRecheckBtn.
  ///
  /// In zh, this message translates to:
  /// **'重新检查'**
  String get updateDialogRecheckBtn;

  /// No description provided for @updateUpToDateToast.
  ///
  /// In zh, this message translates to:
  /// **'当前已是最新版本 (v{version})'**
  String updateUpToDateToast(String version);

  /// No description provided for @updateOpenUrlFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'无法打开浏览器，下载链接已复制到剪贴板'**
  String get updateOpenUrlFailedToast;

  /// No description provided for @updateErrorNetwork.
  ///
  /// In zh, this message translates to:
  /// **'网络连接失败，无法访问 GitHub 更新服务'**
  String get updateErrorNetwork;

  /// No description provided for @updateErrorTimeout.
  ///
  /// In zh, this message translates to:
  /// **'检查更新超时，请稍后重试'**
  String get updateErrorTimeout;

  /// No description provided for @updateErrorRateLimited.
  ///
  /// In zh, this message translates to:
  /// **'GitHub API 请求频率受限，请稍后再试'**
  String get updateErrorRateLimited;

  /// No description provided for @updateErrorNoRelease.
  ///
  /// In zh, this message translates to:
  /// **'暂未找到已发布的版本'**
  String get updateErrorNoRelease;

  /// No description provided for @updateErrorHttp.
  ///
  /// In zh, this message translates to:
  /// **'更新服务返回异常状态 (HTTP {code})'**
  String updateErrorHttp(int code);

  /// No description provided for @updateErrorInvalidResponse.
  ///
  /// In zh, this message translates to:
  /// **'无法解析版本更新信息'**
  String get updateErrorInvalidResponse;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'ja',
    'ko',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
