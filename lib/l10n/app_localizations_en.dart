// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionConfirm => 'OK';

  @override
  String get actionSave => 'Save';

  @override
  String get actionSaving => 'Saving...';

  @override
  String get actionClose => 'Close';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionCreate => 'Create';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionCopy => 'Copy';

  @override
  String get actionGotIt => 'Got it';

  @override
  String get actionNewItem => 'New Item';

  @override
  String get actionFill => 'Fill';

  @override
  String get actionSearch => 'Search';

  @override
  String get actionAll => 'All';

  @override
  String get actionPopular => 'Popular';

  @override
  String get actionClear => 'Clear';

  @override
  String get trayShowMainWindow => 'Open VaultPass Main Window';

  @override
  String get trayFloatingAssistant => 'Floating Assistant (Ctrl+Alt+V)';

  @override
  String get trayLockNow => 'Lock Vault Now';

  @override
  String get trayExitApp => 'Quit VaultPass';

  @override
  String get browserPairingTitle => 'Browser Extension Security Pairing';

  @override
  String browserPairingClient(String clientName) {
    return 'Client: $clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return 'Origin: $origin';
  }

  @override
  String get browserPairingInstruction =>
      'Enter the following 6-digit pairing code in the browser extension popup to complete the X25519 key exchange:';

  @override
  String browserPairingAttempts(int attempts) {
    return 'Remaining attempts: $attempts (valid for 2 minutes)';
  }

  @override
  String get browserPairingReject => 'Reject / Cancel Pairing';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsTitleSync => 'Settings & Sync';

  @override
  String get settingsCloseTooltip => 'Close Settings';

  @override
  String get settingsSectionSecurity => 'Security & Autofill';

  @override
  String get settingsSectionVaults => 'Vault Management';

  @override
  String get settingsSectionBrowserIpc => 'Browser Extension & Secure IPC';

  @override
  String get settingsSectionBackup => 'Backup & Migration';

  @override
  String get settingsSectionAppearance => 'Appearance & About';

  @override
  String get settingsSwitchOn => 'On';

  @override
  String get settingsSwitchOff => 'Off';

  @override
  String get settingsGroupDesktopRuntime => 'Desktop & Runtime';

  @override
  String get settingsGroupSecurityLock => 'Security & Locking';

  @override
  String get settingsGroupAppearanceTools => 'Appearance & Tools';

  @override
  String get settingsGroupAbout => 'About';

  @override
  String get settingsAndroidAutofillTitle => 'Android System Autofill Service';

  @override
  String get settingsAndroidAutofillEnabled => 'Enabled';

  @override
  String get settingsAndroidAutofillDisabled =>
      'Disabled (tap to open system settings)';

  @override
  String get settingsAndroidAutofillRefresh => 'Refresh';

  @override
  String get settingsAndroidAutofillGoEnable => 'Enable';

  @override
  String get settingsLaunchAtStartup => 'Launch at Startup';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      'Automatically start VaultPass minimized to the system tray on Windows sign-in';

  @override
  String get settingsLaunchAtStartupFailed =>
      'Failed to update launch-at-startup setting. Check permissions or security software.';

  @override
  String get settingsMinimizeToTray => 'Minimize to System Tray on Close';

  @override
  String get settingsMinimizeToTraySubtitle =>
      'Keep VaultPass running in the tray; reopen via tray icon or Ctrl+Alt+V';

  @override
  String get settingsGlobalHotkey => 'Global Assistant Hotkey (Ctrl+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      'Press Ctrl+Alt+V in any app to quickly search and copy usernames, passwords, and 2FA';

  @override
  String get settingsGlobalHotkeyFailed =>
      'Failed to register Ctrl+Alt+V; it may be in use by another application';

  @override
  String get settingsOpenFloatingAssistant => 'Open Floating Quick Assistant';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      'Switch to compact always-on-top window (press Esc to hide back to tray)';

  @override
  String get settingsLockOnSystemLock => 'Lock on System Lock or Sleep';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      'Immediately lock vaults on Win+L, desktop switch, or system sleep/hibernate';

  @override
  String get settingsFlagSecureAndroid => 'Block Screenshots & Recents Preview';

  @override
  String get settingsFlagSecureWindows => 'Screen Capture Protection';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      'Enable Android FLAG_SECURE to protect sensitive screens';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      'Enable Windows display affinity protection (keep off for remote desktop/virtual displays)';

  @override
  String get settingsRequireMasterOnStart =>
      'Require Master Password on App Start';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      'Disallow PIN/biometric unlock on cold start (master password is always required after OS reboot)';

  @override
  String get settingsAutoLockTitle => 'Auto-Lock After Inactivity';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes min';
  }

  @override
  String get settingsNever => 'Never';

  @override
  String get settingsClipboardClearTitle => 'Auto-Clear Clipboard';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds sec';
  }

  @override
  String settingsCurrentVault(String name) {
    return 'Current Vault ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return 'All Vaults ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle =>
      'Windows Hello Quick Unlock (incl. Device PIN)';

  @override
  String get settingsBiometricMobileTitle => 'Fingerprint / Face Unlock';

  @override
  String get settingsBackingDisabledAndroid =>
      'Bind unlock key via Keystore + Biometric hardware (master password required after reboot)';

  @override
  String get settingsBackingDisabledDesktop =>
      'Seal unlock key via TPM / CNG non-exportable key (master password required after reboot)';

  @override
  String get settingsBackingStrongbox =>
      'StrongBox hardware chip bound (master password required after reboot)';

  @override
  String get settingsBackingTee =>
      'Android TEE hardware keystore bound (master password required after reboot)';

  @override
  String get settingsBackingTpmCng =>
      'Windows TPM 2.0 hardware bound (master password required after reboot)';

  @override
  String get settingsBackingSoftwareCng =>
      'Windows CNG non-exportable key (no TPM available; master password required after reboot)';

  @override
  String get settingsBackingLegacy =>
      'Legacy mode (disable and re-enable to upgrade to hardware binding)';

  @override
  String get settingsBackingDefault =>
      'Master password is always required after OS reboot';

  @override
  String get settingsQuickPinTitle => 'Quick PIN Unlock';

  @override
  String get settingsQuickPinEnabledSubtitle =>
      'Enabled (unlock directly with PIN after auto-lock)';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      'Set a 4–16 character in-app PIN to unlock without OS prompts after auto-lock';

  @override
  String get settingsQuickPinDisabledToast => 'Quick PIN unlock disabled';

  @override
  String get settingsQuickPinChange => 'Change Quick PIN';

  @override
  String get settingsQuickPinSetupTitle => 'Set Up Quick PIN';

  @override
  String get settingsQuickPinChangeTitle => 'Change Quick PIN';

  @override
  String get settingsQuickPinInputLabel => 'New PIN (4–16 characters)';

  @override
  String get settingsQuickPinConfirmLabel => 'Confirm PIN';

  @override
  String get settingsQuickPinLengthError =>
      'PIN must be 4–16 characters and not blank';

  @override
  String get settingsQuickPinMismatchError => 'PINs do not match';

  @override
  String get settingsQuickPinSavedToast => 'Quick PIN saved';

  @override
  String get settingsChangeMasterPassword => 'Change Master Password';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return 'Change Master Password for \"$name\"';
  }

  @override
  String get settingsCurrentMasterPassword => 'Current Master Password';

  @override
  String get settingsNewMasterPassword => 'New Master Password (min 8 chars)';

  @override
  String get settingsConfirmNewMasterPassword => 'Confirm New Master Password';

  @override
  String get settingsConfirmChange => 'Update';

  @override
  String get settingsNewPasswordMismatchError =>
      'New password must be at least 8 characters and match confirmation';

  @override
  String get settingsMasterPasswordUpdated => 'Master password updated';

  @override
  String get settingsWebDavConfig => 'WebDAV Cloud Sync';

  @override
  String get settingsWebDavNeverSynced => 'Never synced';

  @override
  String settingsWebDavLastSynced(String time) {
    return 'Last synced: $time';
  }

  @override
  String get settingsSyncNow => 'Sync This Vault Now';

  @override
  String get settingsSyncIncrementalDone => 'Incremental sync complete';

  @override
  String get settingsSyncDone => 'Sync complete';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return ', attachments ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix: downloaded $downloaded, uploaded $uploaded$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return 'Sync failed: $error';
  }

  @override
  String get settingsCreateVaultMulti =>
      'Create New Vault (Multi-Vault Isolation)';

  @override
  String get settingsCreateVaultTitle => 'Create New Vault';

  @override
  String get settingsCreateVaultNameHint => 'Vault name (e.g. Work, Family)';

  @override
  String get settingsMasterPwdMin8 => 'Master Password (min 8 chars)';

  @override
  String get settingsMasterPwdMin8Error =>
      'Master password must be at least 8 characters';

  @override
  String get settingsRestoreFromWebDav =>
      'Discover & Restore Vault from WebDAV';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return 'Unlocked ($count items)';
  }

  @override
  String get settingsVaultLockedStatus => 'Locked';

  @override
  String get settingsVaultUnlockTooltip => 'Unlock Vault';

  @override
  String get settingsVaultSetPrimaryTooltip => 'Switch to Main View';

  @override
  String get settingsVaultRenameTooltip => 'Rename';

  @override
  String get settingsVaultDeleteTooltip => 'Delete Vault';

  @override
  String get settingsRenameVaultTitle => 'Rename Vault';

  @override
  String get settingsRenameVaultLabel => 'New Vault Name';

  @override
  String get settingsVaultNameEmptyError => 'Vault name cannot be empty';

  @override
  String settingsVaultRenamedToast(String name) {
    return 'Renamed to \"$name\"';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return 'Delete Vault \"$name\"';
  }

  @override
  String get settingsDeleteVaultWarning =>
      'This permanently deletes the local .vpx/database vault and local biometric/WebDAV credentials on this device and cannot be undone (WebDAV cloud backups are not deleted).';

  @override
  String get settingsDeleteVaultEnterPwd =>
      'Enter master password to confirm deletion';

  @override
  String get settingsDeleteVaultEnterPwdRequired =>
      'Please enter the master password to confirm';

  @override
  String get settingsDeleteVaultVerifyFailed =>
      'Master password verification failed';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return 'Type \"$name\" to confirm deletion';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return 'Please enter exact vault name \"$name\"';
  }

  @override
  String get settingsDeleteVaultVerifying => 'Verifying...';

  @override
  String get settingsDeleteVaultConfirm => 'Confirm Delete';

  @override
  String settingsVaultDeletedToast(String name) {
    return 'Deleted vault \"$name\"';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle =>
      'Configure Chrome / Edge / Firefox Extension IPC';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM ready';

  @override
  String get settingsNmhMissing =>
      'vaultpass-nmh.exe not found (build before registering)';

  @override
  String get settingsNmhButton => 'Register Host';

  @override
  String get settingsNmhDialogTitle => 'Register Browser Native Messaging Host';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox extension (vaultpass@vaultpass.app) is registered automatically;\n• For Chrome / Edge, load browser_extension on the extensions page and paste the 32-char extension ID below (comma-separated for multiple).';

  @override
  String get settingsNmhDialogFieldLabel =>
      'Chrome / Edge Extension ID (32 letters, optional)';

  @override
  String get settingsNmhDialogFieldHint =>
      'e.g. abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => 'Save & Register';

  @override
  String get settingsPairedBrowsersGroup => 'Paired Browsers';

  @override
  String get settingsNoPairedBrowsers => 'No paired browsers yet';

  @override
  String get settingsNoPairedBrowsersSubtitle =>
      'Connecting from the browser extension will show a 6-digit pairing code';

  @override
  String get settingsRevokeAuth => 'Revoke';

  @override
  String get settingsImportExportGroup => 'Import & Export';

  @override
  String get settingsImportPasswords => 'Import Passwords (CSV / JSON / TXT)';

  @override
  String get settingsImportPasswordsSubtitle =>
      'Supports Enpass, Chrome, Bitwarden, and VaultPass exports';

  @override
  String get settingsExportPasswords => 'Export Passwords (Choose Format)';

  @override
  String get settingsExportPasswordsSubtitle =>
      'Supports encrypted .vpx backup and .json / .csv / .txt (master password required)';

  @override
  String get settingsThemeTitle => 'Theme';

  @override
  String get settingsThemeSystem => 'Follow System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsAccentTitle => 'Accent color';

  @override
  String get settingsAccentBlue => 'Vault Blue';

  @override
  String get settingsAccentIndigo => 'Indigo';

  @override
  String get settingsAccentEmerald => 'Emerald';

  @override
  String get settingsAccentTeal => 'Teal';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSubtitle => 'Switch display language immediately';

  @override
  String get languageFollowSystem => 'Follow System';

  @override
  String get settingsPasswordGeneratorTitle => 'Password Generator';

  @override
  String get settingsPasswordGeneratorSubtitle =>
      'Generate high-entropy random passwords and passphrases';

  @override
  String get settingsAboutTitle => 'VaultPass Cross-Platform Password Manager';

  @override
  String get settingsAboutEngineNative =>
      'Rust Native Crypto Engine (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart => 'Dart Compatible Crypto Engine';

  @override
  String get categoryLogin => 'Login';

  @override
  String get categoryCreditCard => 'Credit Card';

  @override
  String get categoryIdentity => 'Identity';

  @override
  String get categorySecureNote => 'Secure Note';

  @override
  String get categoryPassword => 'Password';

  @override
  String get categoryBankAccount => 'Finance';

  @override
  String get categoryLicense => 'License';

  @override
  String get categoryPassport => 'Travel / Passport';

  @override
  String get categoryComputer => 'Computer';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get categoryMisc => 'Misc';

  @override
  String get categoryPasskey => 'Passkey';

  @override
  String get auditStrongLabel => 'Strong';

  @override
  String get auditStrongDesc =>
      'High-entropy passwords with no reuse or age risk';

  @override
  String get auditBreachedLabel => 'Compromised';

  @override
  String get auditBreachedDesc =>
      'Passwords found in known public data breaches';

  @override
  String get auditWeakLabel => 'Weak';

  @override
  String get auditWeakDesc =>
      'Passwords shorter than 10 characters or low entropy';

  @override
  String get auditSimilarLabel => 'Similar';

  @override
  String get auditSimilarDesc =>
      'Reused or highly similar passwords across items';

  @override
  String get auditOldLabel => 'Old';

  @override
  String get auditOldDesc => 'Passwords unchanged for over 180 days';

  @override
  String get auditMissing2faLabel => 'No 2FA';

  @override
  String get auditMissing2faDesc =>
      'Login items without TOTP two-factor authentication';

  @override
  String get auditExpiringLabel => 'Expiring';

  @override
  String get auditExpiringDesc =>
      'Cards or IDs expired or expiring within 60 days';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortChineseFirstChar => 'Chinese First Char';

  @override
  String get sortUpdatedAt => 'Updated Time';

  @override
  String get sortCreatedAt => 'Created Time';

  @override
  String get browseAllItems => 'All Items';

  @override
  String get browseFavorites => 'Favorites';

  @override
  String get browseCategory => 'Category';

  @override
  String get browseAudit => 'Security Audit';

  @override
  String get sidebarOther => 'Other';

  @override
  String get sidebarTotp => 'One-Time Codes';

  @override
  String get sidebarAttachments => 'Attachments';

  @override
  String get sidebarArchived => 'Archived';

  @override
  String get sidebarTrash => 'Trash';

  @override
  String get sidebarHome => 'Home';

  @override
  String get sidebarCategories => 'Categories';

  @override
  String get sidebarTags => 'Tags';

  @override
  String get sidebarNoTags => 'No tags';

  @override
  String get sidebarAudit => 'Audit';

  @override
  String get sidebarSwitchVaultTooltip => 'Switch or Unlock Vault';

  @override
  String get sidebarAllUnlockedVaults => 'All Unlocked Vaults';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name (Locked)';
  }

  @override
  String get sidebarNewVault => 'New Vault';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return 'All Unlocked ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => 'Primary Vault';

  @override
  String get sidebarLocalOffline => 'Offline';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return 'Unlock \"$name\"';
  }

  @override
  String get sidebarPinWrong => 'Incorrect PIN';

  @override
  String get sidebarMasterWrong => 'Incorrect master password';

  @override
  String get sidebarQuickUnlockFailed => 'Quick unlock failed';

  @override
  String get sidebarSwitchToMaster => 'Use Master Password';

  @override
  String get sidebarSwitchToPin => 'Use Quick PIN';

  @override
  String get sidebarUnlockWithWindowsHello => 'Unlock with Windows Hello';

  @override
  String get sidebarUnlockWithBiometric => 'Biometric Unlock';

  @override
  String get sidebarUnlocking => 'Unlocking...';

  @override
  String get sidebarUnlock => 'Unlock';

  @override
  String get labelPinCode => 'PIN';

  @override
  String get labelMasterPassword => 'Master Password';

  @override
  String get tooltipShowContent => 'Show';

  @override
  String get tooltipHideContent => 'Hide';

  @override
  String get unlockUseMasterPassword => 'Unlock with Master Password';

  @override
  String get unlockUsePin => 'Unlock with PIN';

  @override
  String get unlockWithWindowsHello => 'Unlock with Windows Hello';

  @override
  String get unlockWithFingerprintOrFace => 'Unlock with Fingerprint / Face';

  @override
  String get unlockBiometricGeneric => 'Biometric Unlock';

  @override
  String get unlockRestoreFromWebDav => 'Restore Another Vault from WebDAV';

  @override
  String unlockPendingAutofillBanner(String target) {
    return 'Autofilling credentials for $target';
  }

  @override
  String get unlockSwitchVaultTooltip => 'Switch Vault';

  @override
  String get unlockBlockLoadingSettings => 'Loading security settings...';

  @override
  String get unlockBlockOsRebooted =>
      'OS reboot detected. Enter your master password to unlock.';

  @override
  String get unlockBlockAppRestarted =>
      'Enter your master password to unlock after restarting the app.';

  @override
  String get onboardingDefaultVaultName => 'Personal Vault';

  @override
  String get onboardingSubtitle => 'Offline-First · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro =>
      'All your passwords are encrypted locally with no central server. Set a master password — lost master passwords cannot be recovered.';

  @override
  String get onboardingVaultNameLabel => 'Vault Name';

  @override
  String get onboardingMasterPwdLabel => 'Master Password';

  @override
  String get onboardingConfirmPwdLabel => 'Confirm Master Password';

  @override
  String get onboardingPwdTooShort =>
      'Master password must be at least 8 characters';

  @override
  String get onboardingPwdMismatch => 'Passwords do not match';

  @override
  String get onboardingEnableWinHello =>
      'Enable Windows Hello Quick Unlock (Optional)';

  @override
  String get onboardingEnableBiometric => 'Enable Fingerprint / Face Unlock';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      'May allow OS PIN unlock; master password is still required after OS or app restart';

  @override
  String get onboardingEnableBiometricSubtitle =>
      'Store unlock key in system hardware keystore (master password required after reboot)';

  @override
  String get onboardingCreatingBtn => 'Deriving Key...';

  @override
  String get onboardingCreateBtn => 'Create Vault & Start';

  @override
  String get onboardingRestoreVpxBtn => 'Restore from .vpx Encrypted Backup';

  @override
  String get onboardingRestoreWebDavBtn => 'Restore from WebDAV Cloud';

  @override
  String get onboardingPickVpxTitle => 'Select .vpx Encrypted Backup File';

  @override
  String get onboardingBackupPwdDialogTitle => 'Enter Backup Master Password';

  @override
  String get onboardingBackupPwdHint =>
      'Enter the master password for this .vpx vault';

  @override
  String get onboardingRestoreAction => 'Restore';

  @override
  String onboardingRestoreFailed(String error) {
    return 'Restore failed: $error';
  }

  @override
  String get menuFile => 'File';

  @override
  String get menuFileNewVault => 'New Vault...';

  @override
  String get menuFileImport => 'Import Passwords (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => 'Export Passwords...';

  @override
  String get menuFileLockNow => 'Lock Now';

  @override
  String get menuView => 'View';

  @override
  String get menuViewLight => 'Light Mode';

  @override
  String get menuViewDark => 'Dark Mode';

  @override
  String get menuViewSystemTheme => 'Follow System Theme';

  @override
  String get menuViewSortTitle => 'Sort by Title';

  @override
  String get menuViewSortChinese => 'Sort by Chinese First Char';

  @override
  String get menuViewSortUpdated => 'Sort by Updated Time';

  @override
  String get menuViewSortCreated => 'Sort by Created Time';

  @override
  String get menuViewShowItemCount => 'Show Item Count';

  @override
  String get menuViewHideSensitive => 'Hide Sensitive';

  @override
  String get menuViewCategories => 'Categories';

  @override
  String get menuViewTags => 'Tags';

  @override
  String get menuViewAuditInSidebar => 'Audit in Sidebar';

  @override
  String get menuViewShowOldPasswords => 'Show Old Passwords';

  @override
  String get menuViewOthers => 'Others';

  @override
  String get menuViewPrevGroup => 'Previous Group';

  @override
  String get menuViewNextGroup => 'Next Group';

  @override
  String get menuItem => 'Item';

  @override
  String get menuItemDuplicate => 'Duplicate';

  @override
  String get menuItemArchive => 'Archive';

  @override
  String get menuItemUnarchive => 'Unarchive';

  @override
  String get menuItemTrash => 'Move to Trash';

  @override
  String get menuItemCopyUsername => 'Copy Username';

  @override
  String get menuItemCopyEmail => 'Copy Email';

  @override
  String get menuItemCopyPassword => 'Copy Password';

  @override
  String get menuItemShowPassword => 'Show Password';

  @override
  String get menuItemHidePassword => 'Hide Password';

  @override
  String get menuItemCopyUrl => 'Copy URL';

  @override
  String get menuItemCopyOtp => 'Copy OTP';

  @override
  String get menuItemLaunchUrl => 'Launch URL';

  @override
  String get menuItemChangeCategory => 'Change Category';

  @override
  String get menuItemAddToVault => 'Add to Vault';

  @override
  String get menuTools => 'Tools';

  @override
  String get menuToolsBreachCheck => 'Online Breach Check (k-Anonymity)';

  @override
  String get menuHelp => 'Help';

  @override
  String get menuHelpAbout => 'About VaultPass';

  @override
  String get homeCreateVaultHint => 'Vault name (e.g. Work)';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• Offline-first cross-platform password manager (Argon2id + AES-256-GCM · $engine)\n• Multi-vault isolation, TOTP 2FA, $templateCount login templates, E2EE WebDAV sync, and k-anonymity breach checks.';
  }

  @override
  String get homeAboutEngineNative => 'Rust Native Crypto Engine';

  @override
  String get homeAboutEngineDart => 'Dart Compatible Crypto Engine';

  @override
  String get homeSaveCredUnknownApp => 'Unknown App';

  @override
  String get homeSaveCredUpdateTitle => 'Update or Save Credentials';

  @override
  String get homeSaveCredNewTitle => 'Save New Credentials to VaultPass';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return ' (Account: $username)';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return 'Detected login credentials from \"$target\"$account.\n\nAn existing item \"$existingTitle\" was found. Update its password or save as a new item?';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return 'Detected login credentials from \"$target\"$account.\n\nSave to the current vault?';
  }

  @override
  String get homeSaveCredIgnore => 'Ignore';

  @override
  String get homeSaveCredSaveNew => 'Save as New';

  @override
  String get homeSaveCredUpdateBtn => 'Update Password';

  @override
  String get homeSaveCredSaveBtn => 'Save';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return 'Updated password for \"$title\"';
  }

  @override
  String get homeToolbarGeneratePwd => 'Generate';

  @override
  String get homeToolbarLockTooltip => 'Lock Now';

  @override
  String get homeToolbarNavTooltip => 'Open Navigation';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return 'Changed category of \"$title\" to \"$category\"';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count items';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return 'Added \"$title\" to vault \"$vaultName\"';
  }

  @override
  String homeDuplicatedToast(String title) {
    return 'Duplicated \"$title\"';
  }

  @override
  String homeUnarchivedToast(String title) {
    return 'Unarchived \"$title\"';
  }

  @override
  String homeArchivedToast(String title) {
    return 'Archived \"$title\"';
  }

  @override
  String homeTrashedToast(String title) {
    return 'Moved \"$title\" to Trash';
  }

  @override
  String get homeInvalidUrlToast => 'Cannot open invalid URL';

  @override
  String get homeTabItems => 'Items';

  @override
  String get homeTabTotp => '2FA';

  @override
  String homeClipboardBanner(int seconds) {
    return 'Clipboard secret will clear in ${seconds}s';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return 'Copied \"$label\" (clears in ${seconds}s)';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return 'Copied \"$label\"';
  }

  @override
  String get dashboardBadge => 'VaultPass Offline Encrypted';

  @override
  String get dashboardSecurityScore => 'Security Score';

  @override
  String get dashboardScoreExcellent => 'Great';

  @override
  String get dashboardScoreGood => 'Good';

  @override
  String get dashboardScoreFair => 'Fair';

  @override
  String get dashboardScoreLow => 'Low';

  @override
  String get dashboardScoreExplainLink => 'What does this score mean?';

  @override
  String get dashboardScoreDialogTitle => 'How Security Score Is Calculated';

  @override
  String get dashboardScoreDialogBody =>
      'The security score reflects the overall health of all active password entries:\n\n• Weak passwords, reused or similar passwords, passwords older than 180 days, and logins missing 2FA lower the score.\n• Tap the \"Compromised\" card to check passwords via the HaveIBeenPwned k-anonymity API (only the first 5 characters of the SHA-1 hash are sent; plaintext passwords never leave your device).';

  @override
  String get dashboardTotalItems => 'Total Items';

  @override
  String dashboardBreachCheckedAt(String time) {
    return 'Breach check: $time';
  }

  @override
  String get dashboardCardSuffix => 'items';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return 'Checking $completed/$total';
  }

  @override
  String get dashboardChecking => 'Checking...';

  @override
  String get dashboardCheckOnline => 'Check Online';

  @override
  String get dashboardRecheck => 'Recheck';

  @override
  String get dashboardStrongDialogTitle => 'Strong Items';

  @override
  String get dashboardBreachedDialogTitle => 'Compromised Items (k-Anonymity)';

  @override
  String get dashboardBreachedDialogPrivacy =>
      'Privacy: Only the first 5 hex chars of each password\'s SHA-1 hash are sent to HaveIBeenPwned; matching happens locally.';

  @override
  String dashboardLastCheckTime(String time) {
    return 'Last checked: $time';
  }

  @override
  String get dashboardWeakDialogTitle => 'Weak Passwords';

  @override
  String get dashboardSimilarDialogTitle => 'Similar / Reused Passwords';

  @override
  String get dashboardMissing2faDialogTitle => 'Missing 2FA';

  @override
  String get dashboardOldDialogTitle => 'Old Passwords';

  @override
  String get dashboardExpiringDialogTitle => 'Expiring Cards & IDs';

  @override
  String get dashboardTotpCardLabel => '2FA Codes';

  @override
  String get dashboardTotpDialogTitle => 'TOTP 2FA Enabled';

  @override
  String get dashboardTotpDialogBody =>
      'Items bound with RFC 6238 TOTP secrets; tap to view live 6/8-digit one-time codes.';

  @override
  String get listEmptyTrashTitle => 'Empty Trash?';

  @override
  String get listEmptyTrashBody =>
      'All items in Trash will be permanently deleted and cannot be recovered.';

  @override
  String get listEmptyTrashConfirm => 'Delete Forever';

  @override
  String listAutofillBanner(String target) {
    return 'Autofill: $target';
  }

  @override
  String get listSortTooltip => 'Change Sort Order';

  @override
  String get listSortPrefix => 'Sort by: ';

  @override
  String get listEmptyTrashState => 'Trash is empty';

  @override
  String get listEmptyArchivedState => 'No archived items';

  @override
  String get listEmptyAttachmentsState => 'No items with attachments';

  @override
  String get listEmptyPasskeyState => 'No passkey items';

  @override
  String get listEmptyTotpState => 'No items with one-time codes';

  @override
  String get listEmptyGenericState => 'No matching items';

  @override
  String itemAttachmentCount(int count) {
    return '$count attachment(s)';
  }

  @override
  String get listCopyPasswordTooltip => 'Copy Password';

  @override
  String get listCopiedPasswordToast => 'Password copied to clipboard';

  @override
  String get detailPreviewCopyContent => 'Copy Content';

  @override
  String detailPreviewFailed(String error) {
    return 'Failed to preview attachment: $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return 'Export Encrypted Attachment \"$fileName\"';
  }

  @override
  String detailExportAttDone(String path) {
    return 'Decrypted and exported to: $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return 'Failed to export attachment: $error';
  }

  @override
  String get detailAddAttPickerTitle =>
      'Select File to Encrypt & Attach (Max 50 MB)';

  @override
  String get detailAttTooLarge =>
      'Single encrypted attachment cannot exceed 50 MB';

  @override
  String detailAttAddedToast(String fileName) {
    return 'Encrypted and attached \"$fileName\"';
  }

  @override
  String detailAttAddFailed(String error) {
    return 'Failed to attach: $error';
  }

  @override
  String get detailDeleteAttTitle => 'Delete Encrypted Attachment';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return 'Delete attachment \"$fileName\"? Its local encrypted chunks will be permanently wiped.';
  }

  @override
  String detailHistoryTitle(int count) {
    return 'Password History ($count)';
  }

  @override
  String get detailHistoryEmpty => 'No password history recorded';

  @override
  String get detailHistoryCopyLabel => 'Historical Password';

  @override
  String get detailFavoriteTooltip => 'Favorite';

  @override
  String get detailUnfavoriteTooltip => 'Unfavorite';

  @override
  String get detailMenuHistory => 'View Password History';

  @override
  String get detailMenuRestore => 'Restore Item';

  @override
  String get detailMenuDeletePerm => 'Delete Permanently';

  @override
  String get detailMenuMoveTrash => 'Move to Trash';

  @override
  String get detailBackHomeTooltip => 'Back to Dashboard';

  @override
  String get detailNotFound => 'Item not found or removed';

  @override
  String get detailBackHomeBtn => 'Back to Home';

  @override
  String get detailArchivedBanner => 'This item is archived';

  @override
  String detailBreachWarning(int count) {
    return 'Security Alert: This password has appeared $count time(s) in public data breaches. Change it immediately!';
  }

  @override
  String detailAutofillTo(String target) {
    return 'Autofill to $target';
  }

  @override
  String get detailTotpSubtitle => 'Two-Factor Code (TOTP)';

  @override
  String get detailTotpCopyLabel => '2FA Code';

  @override
  String detailAttHeader(int count) {
    return 'Encrypted Attachments ($count)';
  }

  @override
  String get detailAttAddBtn => 'Add Attachment';

  @override
  String get detailAttEmptyHint =>
      'No attachments yet. Add passport scans, SSH keys, or recovery codes (64KB AES-256-GCM chunks).';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks AES-GCM chunks · ';
  }

  @override
  String get detailAttPreviewTooltip => 'In-Memory Preview';

  @override
  String get detailAttExportTooltip => 'Decrypt & Export';

  @override
  String get detailAttDeleteTooltip => 'Delete Attachment';

  @override
  String detailLastUpdated(String time) {
    return 'Last updated: $time';
  }

  @override
  String get assistantTitle => 'VaultPass Assistant';

  @override
  String get assistantLockTooltip => 'Lock Vault';

  @override
  String get assistantExpandMainTooltip => 'Expand Main Window';

  @override
  String get assistantHideToTrayTooltip => 'Hide to Tray (Esc)';

  @override
  String get assistantSearchHint => 'Search site / username / tag...';

  @override
  String get assistantEmptyVault => 'No items available in this vault';

  @override
  String get assistantNoMatches => 'No matching items found';

  @override
  String get assistantCopyAccountTooltip => 'Copy Account (Ctrl+U)';

  @override
  String get assistantCopyPasswordTooltip => 'Copy Password (Enter)';

  @override
  String get assistantCopyTotpTooltip => 'Copy 2FA Code (Ctrl+T)';

  @override
  String get assistantFooterHint =>
      'Enter Password · Ctrl+U Account · Ctrl+T 2FA · Esc Hide';

  @override
  String get assistantCopiedLabelPassword => 'Password';

  @override
  String get assistantCopiedLabelAccount => 'Account';

  @override
  String get assistantCopiedLabelTotp => '2FA Code';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return 'Copied $label (clears in ${seconds}s)';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return 'Copied $label';
  }

  @override
  String get addItemTitle => 'Add Item';

  @override
  String get addItemSearchHint => 'Search across all categories...';

  @override
  String get addItemDefault => 'Default';

  @override
  String get addItemFromClipboard => 'Add Item from Clipboard';

  @override
  String get addItemClipboardEmpty => 'Clipboard is empty';

  @override
  String get addItemClipboardNoteTitle => 'Clipboard Note';

  @override
  String get addItemNoMatch => 'No matching template or category found';

  @override
  String get addItemCreateDefaultLogin => 'Create Default Login';

  @override
  String editorNewTitle(String category) {
    return 'New $category';
  }

  @override
  String get editorEditTitle => 'Edit Item';

  @override
  String get editorTitleLabel => 'Title *';

  @override
  String get editorTitleHint => 'e.g. GitHub, Chase Credit Card';

  @override
  String get editorTitleRequired => 'Please enter a title';

  @override
  String editorSaveFailed(String error) {
    return 'Failed to save: $error';
  }

  @override
  String get editorDefaultLoginBadge => 'Default Login';

  @override
  String get editorChangeTemplate => 'Change Template';

  @override
  String get editorTargetVaultLabel => 'Save to Vault';

  @override
  String get editorSectionFields => 'Fields';

  @override
  String get editorGeneratePasswordTooltip => 'Generate Strong Password';

  @override
  String get editorImportTotpTooltip => 'Scan / Import 2FA';

  @override
  String get editorDeleteFieldTooltip => 'Delete Field';

  @override
  String get editorTotpHint => 'Paste Base32 secret or otpauth://totp/... URI';

  @override
  String get editorAddCustomField => 'Add Custom Field';

  @override
  String get editorCustomFieldName => 'Field Name';

  @override
  String get editorCustomFieldType => 'Field Type';

  @override
  String get editorCustomFieldSensitive => 'Mask as sensitive field';

  @override
  String get editorAddBtn => 'Add';

  @override
  String get editorSectionTagsAttachments => 'Tags & Attachments';

  @override
  String get editorTagsLabel => 'Tags (comma or semicolon separated)';

  @override
  String get editorTagsHint => 'e.g. work, finance; frequent';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · Pending encryption on save';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · $chunks encrypted chunks';
  }

  @override
  String get editorAttHint =>
      'Encrypts IDs, SSH keys, or recovery codes in 64KB AES-256-GCM chunks';

  @override
  String get editorTotpInvalid => 'No valid TOTP secret or QR code detected';

  @override
  String get editorTotpSelectTitle => 'Select 2FA Account for This Item';

  @override
  String editorTotpAccountFallback(int index) {
    return 'Account #$index';
  }

  @override
  String get editorTotpFilledToast => '2FA configuration filled';

  @override
  String get fieldTypeText => 'Text';

  @override
  String get fieldTypeEmail => 'Email';

  @override
  String get fieldTypePhone => 'Phone';

  @override
  String get fieldTypePassword => 'Password / Secret';

  @override
  String get fieldTypeUrl => 'URL';

  @override
  String get fieldTypeTotp => 'TOTP Secret';

  @override
  String get fieldTypePasskey => 'Passkey';

  @override
  String get fieldTypeNote => 'Multiline Note';

  @override
  String get fieldLabelUsername => 'Username / Account';

  @override
  String get fieldLabelUsernameShort => 'Username';

  @override
  String get fieldLabelEmail => 'Email';

  @override
  String get fieldLabelEmailFull => 'Email Address';

  @override
  String get fieldLabelPhone => 'Phone';

  @override
  String get fieldLabelPassword => 'Password';

  @override
  String get fieldLabelUrl => 'Website (URL)';

  @override
  String get fieldLabelTotp => 'One-Time Code (TOTP)';

  @override
  String get fieldLabelNote => 'Notes';

  @override
  String get fieldLabelHolder => 'Cardholder Name';

  @override
  String get fieldLabelCardNumber => 'Card Number';

  @override
  String get fieldLabelCardExpiry => 'Expiration (MM/YY)';

  @override
  String get fieldLabelCvv => 'Security Code (CVV)';

  @override
  String get fieldLabelCardPin => 'PIN';

  @override
  String get fieldLabelBank => 'Issuing Bank';

  @override
  String get fieldLabelBankName => 'Bank Name';

  @override
  String get fieldLabelBankOwner => 'Account Holder';

  @override
  String get fieldLabelAccountNo => 'Account Number';

  @override
  String get fieldLabelBranch => 'Branch / Swift';

  @override
  String get fieldLabelBankPin => 'Online Banking PIN';

  @override
  String get fieldLabelReservedPhone => 'Registered Phone';

  @override
  String get fieldLabelFullName => 'Full Name';

  @override
  String get fieldLabelIdNumber => 'ID Number';

  @override
  String get fieldLabelContactPhone => 'Contact Phone';

  @override
  String get fieldLabelAddress => 'Address';

  @override
  String get fieldLabelBirthday => 'Date of Birth';

  @override
  String get fieldLabelSecureNoteContent => 'Encrypted Note';

  @override
  String get fieldLabelProduct => 'Software Name';

  @override
  String get fieldLabelLicenseKey => 'License Key';

  @override
  String get fieldLabelLicenseEmail => 'Licensed Email';

  @override
  String get fieldLabelLicenseUrl => 'Website / Download URL';

  @override
  String get fieldLabelExpiryDate => 'Expiry Date';

  @override
  String get fieldLabelSsid => 'Network Name (SSID)';

  @override
  String get fieldLabelWifiPassword => 'Wi-Fi Password';

  @override
  String get fieldLabelWifiSecurity => 'Security Type';

  @override
  String get fieldLabelRouterUrl => 'Router Admin URL';

  @override
  String get fieldLabelAdminPassword => 'Admin Password';

  @override
  String get fieldLabelPassportHolder => 'Holder Name';

  @override
  String get fieldLabelPassportNo => 'Passport Number';

  @override
  String get fieldLabelCountry => 'Issuing Country / Region';

  @override
  String get fieldLabelIssuedAt => 'Issue Date';

  @override
  String get fieldLabelPassportExpiry => 'Valid Until (YYYY-MM-DD)';

  @override
  String get fieldLabelRelatedUrl => 'Related URL';

  @override
  String get fieldLabelHost => 'Host / IP';

  @override
  String get fieldLabelOs => 'Operating System';

  @override
  String get fieldLabelLoginPassword => 'Login Password';

  @override
  String get fieldLabelPort => 'Port / SSH';

  @override
  String get fieldLabelMiscAccount => 'ID / Account';

  @override
  String get fieldLabelMiscSecret => 'Secret Value';

  @override
  String get fieldLabelMiscUrl => 'Related Link';

  @override
  String get fieldLabelPasskeyRpId => 'Website / Domain (RP ID)';

  @override
  String get fieldLabelPasskeyId => 'Passkey / Public Key';

  @override
  String get fieldLabelPasskeyPrivateKey => 'Private / Credential Key';

  @override
  String get fieldLabelPasskeyRecovery => 'Recovery Code';

  @override
  String get strengthEnterPassword => 'Enter a password';

  @override
  String strengthPrefix(String level) {
    return 'Strength: $level';
  }

  @override
  String get strengthVeryWeak => 'Very Weak';

  @override
  String get strengthWeak => 'Weak';

  @override
  String get strengthFair => 'Fair';

  @override
  String get strengthStrong => 'Strong';

  @override
  String get strengthVeryStrong => 'Very Strong';

  @override
  String get templatePickerTitle => 'Choose Login Template';

  @override
  String get templatePickerSearchHint =>
      'Search website name or URL (e.g. Google, Steam)...';

  @override
  String get templatePickerEmpty => 'No matching login template found';

  @override
  String get templatePickerNotFound => 'No preset website template found';

  @override
  String templatePickerCreateNamed(String name) {
    return 'Create custom login for \"$name\"';
  }

  @override
  String get templatePickerCustomTitle => 'Custom Login (Blank)';

  @override
  String get templatePickerCustomSubtitle =>
      'Enter website name and URL manually';

  @override
  String get auditTitle => 'Security Audit';

  @override
  String get auditGoodEmpty => 'All good! No risky items in this category.';

  @override
  String get auditScoreTitle => 'Password Health Score';

  @override
  String auditTotalChecked(int count) {
    return 'Analyzed $count items with passwords';
  }

  @override
  String get auditCardWeakTitle => 'Weak Passwords';

  @override
  String get auditCardWeakSubtitle =>
      'Shorter than 10 characters or low entropy';

  @override
  String get auditCardWeakGroup => 'Weak Password Items';

  @override
  String get auditCardReusedTitle => 'Reused Passwords';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count password group(s) shared across sites';
  }

  @override
  String get auditCardReusedGroup => 'Reused Password Items';

  @override
  String get auditCardOldTitle => 'Old Passwords';

  @override
  String get auditCardOldSubtitle => 'Unchanged for over 180 days';

  @override
  String get auditCardMissing2faTitle => '2FA Not Enabled';

  @override
  String get auditCardMissing2faSubtitle => 'Login items without a TOTP secret';

  @override
  String get auditCardMissing2faGroup => 'Logins Missing 2FA';

  @override
  String get auditCardExpiringTitle => 'Expiring or Expired Cards / IDs';

  @override
  String get auditCardExpiringSubtitle => 'Expiring within 60 days';

  @override
  String get auditCardExpiringGroup => 'Expiring Cards & IDs';

  @override
  String get browseOpenMenuTooltip => 'Open Categories';

  @override
  String get pwdGenTitle => 'Password Generator';

  @override
  String get pwdGenRegenerate => 'Regenerate';

  @override
  String get pwdGenUseThis => 'Use Password';

  @override
  String get pwdGenCopy => 'Copy Password';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return 'Password copied to clipboard (clears in ${seconds}s)';
  }

  @override
  String get pwdGenCopied => 'Password copied to clipboard';

  @override
  String get pwdGenModeRandom => 'Random Password';

  @override
  String get pwdGenModePassphrase => 'Passphrase';

  @override
  String get pwdGenLengthLabel => 'Length';

  @override
  String pwdGenLengthValue(int length) {
    return '$length chars';
  }

  @override
  String get pwdGenUppercase => 'Uppercase (A-Z)';

  @override
  String get pwdGenLowercase => 'Lowercase (a-z)';

  @override
  String get pwdGenDigits => 'Digits (0-9)';

  @override
  String get pwdGenSymbols => 'Symbols (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous => 'Exclude Ambiguous (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => 'Word Count';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count words';
  }

  @override
  String get pwdGenSeparatorLabel => 'Separator';

  @override
  String get pwdGenSpace => 'Space';

  @override
  String get pwdGenCapitalize => 'Capitalize Words';

  @override
  String get pwdGenIncludeNumber => 'Append Random Number';

  @override
  String get pwdGenWordlistHint =>
      'Wordlist: EFF 7,776-word standard list (~12.9 bits/word)';

  @override
  String get totpScreenTitle => 'One-Time Codes (2FA)';

  @override
  String get totpImportTooltip => 'Scan / Import 2FA';

  @override
  String get totpManualAddTooltip => 'Manually Add Login with TOTP';

  @override
  String get totpEmptyHint =>
      'No items with TOTP configured yet.\nScan a QR code, recognize a screenshot, or paste otpauth:// / Google Authenticator links.';

  @override
  String totpCopiedToast(String title) {
    return 'Copied $title 2FA code';
  }

  @override
  String get totpSheetTitle => 'Scan / Import 2FA Code';

  @override
  String get totpSheetCameraTitle => 'Scan with Camera';

  @override
  String get totpSheetCameraSubtitle =>
      'Scan a web 2FA QR code or Google Authenticator export';

  @override
  String get totpSheetClipboardTitle => 'Scan Clipboard Screenshot';

  @override
  String get totpSheetClipboardSubtitle =>
      'Capture a QR code (e.g. Win+Shift+S) then tap to recognize';

  @override
  String get totpSheetFileTitle => 'Scan QR Code from Image File';

  @override
  String get totpSheetFileSubtitle =>
      'Supports PNG, JPG, BMP, WebP screenshots';

  @override
  String get totpSheetManualTitle => 'Paste otpauth:// URI or Base32 Secret';

  @override
  String get totpSheetManualSubtitle =>
      'Also supports Google Authenticator migration URIs';

  @override
  String get totpClipboardNoImage =>
      'No image found in clipboard. Take a screenshot first.';

  @override
  String get totpClipboardNoQr =>
      'No QR code detected in the clipboard screenshot';

  @override
  String get totpPickImageTitle => 'Select Image Containing 2FA QR Code';

  @override
  String get totpFileNoQr => 'No QR code detected in the selected image';

  @override
  String get totpManualDialogTitle => 'Paste 2FA Key or QR URI';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/..., otpauth-migration://..., or Base32 secret';

  @override
  String get totpManualParseBtn => 'Parse';

  @override
  String get totpDefaultLoginTitle => '2FA Login';

  @override
  String get totpInvalidData =>
      'No valid 2FA QR code or migration data recognized';

  @override
  String get totpHotpUnsupported =>
      'Counter-based HOTP token detected; only TOTP is supported';

  @override
  String get totpRecognizedTitle => '2FA Code Recognized';

  @override
  String get totpUnspecifiedIssuer => 'Unspecified Issuer';

  @override
  String get totpBindExistingBtn => 'Bind to Existing Item';

  @override
  String get totpCreateNewBtn => 'Create New Login';

  @override
  String totpCreatedWith2fa(String title) {
    return 'Created \"$title\" with 2FA enabled';
  }

  @override
  String get totpNoBindableItems =>
      'No existing items available to bind; create one first';

  @override
  String get totpSelectBindTitle => 'Select Item to Bind';

  @override
  String totpBoundToItem(String title) {
    return 'Bound 2FA code to \"$title\"';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Google Authenticator Batch Import ($count)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return 'Note: Skipped $count counter-based HOTP item(s).';
  }

  @override
  String totpBatchImportBtn(int count) {
    return 'Import Selected ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return 'Imported $count 2FA login item(s)';
  }

  @override
  String get qrScannerTitle => 'Scan 2FA QR Code';

  @override
  String get qrFlashOffTooltip => 'Turn Off Flash';

  @override
  String get qrFlashOnTooltip => 'Turn On Flash';

  @override
  String get qrGalleryBtn => 'From Gallery';

  @override
  String get qrScannerHint =>
      'Align with a 2FA QR code or Google Authenticator migration QR code';

  @override
  String webdavConfigTitle(String name) {
    return 'WebDAV Sync · $name';
  }

  @override
  String get webdavConfigInfo =>
      'All data is encrypted locally with AES-256-GCM before uploading to your WebDAV server (supports Jianguoyun, Synology NAS, Nextcloud, etc.).';

  @override
  String get webdavPresetJianguoyun => 'Jianguoyun Preset';

  @override
  String get webdavPresetNextcloud => 'Nextcloud Example';

  @override
  String get webdavServerUrlLabel => 'WebDAV Server URL';

  @override
  String get webdavUsernameLabel => 'Username / Email';

  @override
  String get webdavPasswordLabel => 'App Password / WebDAV Password';

  @override
  String get webdavRemoteDirLabel => 'Remote Directory Path';

  @override
  String get webdavAutoSyncTitle => 'Auto-Sync on Changes';

  @override
  String get webdavAutoSyncSubtitle =>
      'Automatically upload & merge after creating, editing, or deleting items';

  @override
  String get webdavTestBtn => 'Test Connection';

  @override
  String get webdavTestSuccess => 'WebDAV connection test succeeded!';

  @override
  String get webdavSaveAndSyncBtn => 'Save & Sync Now';

  @override
  String get webdavRequireUrlAndUser =>
      'Please enter WebDAV server URL and username';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return 'Saved & synced: downloaded $downloaded, uploaded $uploaded';
  }

  @override
  String get webdavRestoreTitle => 'Restore Vault from WebDAV';

  @override
  String get webdavRestoreScanBtn =>
      'Scan Remote Vaults (.vpx / incremental dirs)';

  @override
  String get webdavRestoreScanningBtn => 'Scanning...';

  @override
  String webdavRestoreFoundCount(int count) {
    return 'Found $count remote vault(s):';
  }

  @override
  String get webdavRestoreNoFiles =>
      'No .vpx files found in directory; enter the remote filename below';

  @override
  String get webdavRestoreManualIdLabel => 'Remote Filename or Vault ID';

  @override
  String get webdavRestoreManualIdHint => 'e.g. 6f1a2b3c-... or myvault.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => 'Vault Master Password';

  @override
  String get webdavRestoreMissingId =>
      'Select or enter a remote vault file ID to restore';

  @override
  String get webdavRestoreMissingPwd =>
      'Enter the vault master password to decrypt';

  @override
  String get webdavRestoreAction => 'Fetch & Unlock';

  @override
  String get webdavRestoreActionBusy => 'Restoring...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return 'Restored \"$name\" from WebDAV and linked sync ID';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return 'A vault with the same ID already exists locally; imported as \"$name\"';
  }

  @override
  String get exportVerifyTitle => 'Verify Identity to Export';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return 'Vault: $vaultName\nFormat: $formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return 'Security Warning: $ext is plaintext with no encryption. All exported passwords and TOTP secrets are readable. Store securely and delete after migration!';
  }

  @override
  String get exportVerifyEncryptedDesc =>
      'Re-enter your master password before exporting an encrypted backup to prevent unauthorized copying.';

  @override
  String get exportVerifyPwdLabel => 'Enter master password to continue';

  @override
  String get exportVerifyPwdWrong =>
      'Incorrect master password, please try again';

  @override
  String get exportVerifyBtn => 'Verify & Export';

  @override
  String get exportVerifyingBtn => 'Verifying...';

  @override
  String get exportFormatTitle => 'Export Passwords — Choose Format';

  @override
  String exportFormatSubtitle(String name, int count) {
    return 'Vault \"$name\" has $count active item(s):';
  }

  @override
  String get exportBadgeEncrypted => 'Encrypted';

  @override
  String get exportBadgePlaintext => 'Plaintext';

  @override
  String get exportNextVerifyBtn => 'Next (Verify Password)';

  @override
  String get exportLockedCancelled => 'Vault locked; export cancelled';

  @override
  String exportDialogTitleEncrypted(String label) {
    return 'Export $label';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return 'Export $label (Plaintext — Handle Carefully)';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return 'Exported $label to: $path';
  }

  @override
  String exportFailedToast(String error) {
    return 'Export failed: $error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'VaultPass Encrypted Backup ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'VaultPass $label Export (Plaintext)';
  }

  @override
  String get importPickTitle => 'Select Password File (CSV / JSON / TXT)';

  @override
  String get importVpxRedirect =>
      'This is an encrypted vault (.vpx). Use \"Restore from .vpx Encrypted Backup\" on the unlock/welcome screen.';

  @override
  String importUnsupportedExt(Object ext) {
    return 'Cannot import .$ext binary file. Choose a CSV, JSON, or TXT file.';
  }

  @override
  String get importTooLarge => 'Import file too large (exceeds 50 MB)';

  @override
  String get importNoRecords => 'No importable password records found in file';

  @override
  String importSuccessToast(int count, String format) {
    return 'Imported $count item(s) (format: $format)';
  }

  @override
  String importFailedToast(String error) {
    return 'Import failed: $error';
  }

  @override
  String get totpLiveCodeLabel => 'Current One-Time Code';

  @override
  String get totpInvalidConfigHint =>
      'Invalid TOTP configuration; check secret or rescan QR code';

  @override
  String get totpMultiMigrationHint =>
      'Multiple accounts detected in migration QR; tap the scan icon to pick one or use the TOTP screen for batch import';

  @override
  String get detailTotpSecretLabel => 'TOTP Secret Configuration';

  @override
  String get totpComputingPlaceholder => 'Generating...';

  @override
  String get settingsGroupDiagnostics => 'Diagnostics & Feedback';

  @override
  String get settingsDiagnosticLoggingTitle =>
      'Enable local diagnostic logging';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      'Record runtime errors and diagnostic events to redacted log files (never stores passwords, keys, or URLs)';

  @override
  String get settingsViewDiagnosticsTitle => 'View & export diagnostic logs';

  @override
  String get settingsViewDiagnosticsSubtitle =>
      'Inspect redacted runtime logs, export log files, or clear history';

  @override
  String get settingsGithubFeedbackTitle => 'Submit feedback on GitHub';

  @override
  String get settingsGithubFeedbackSubtitle =>
      'Auto-attach redacted logs and environment info to a new GitHub Issue';

  @override
  String get menuHelpDiagnostics => 'View Diagnostic Logs';

  @override
  String get menuHelpFeedback => 'Submit GitHub Feedback...';

  @override
  String get diagLogViewerTitle => 'Diagnostic Logs';

  @override
  String get diagLogStatusEnabled => 'Logging Enabled';

  @override
  String get diagLogStatusDisabled => 'Logging Disabled (memory only)';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count entries · $size';
  }

  @override
  String get diagLogEmptyHint =>
      'No diagnostic logs yet. Enable local diagnostic logging and reproduce the issue if troubleshooting.';

  @override
  String get diagCopyLogs => 'Copy Logs';

  @override
  String get diagLogsCopiedToast =>
      'Redacted diagnostic logs copied to clipboard';

  @override
  String get diagExportLogs => 'Export Logs';

  @override
  String get diagExportLogsDialogTitle => 'Export Diagnostic Logs';

  @override
  String diagExportSuccessToast(String path) {
    return 'Diagnostic logs exported to $path';
  }

  @override
  String diagExportFailedToast(String error) {
    return 'Failed to export diagnostic logs: $error';
  }

  @override
  String get diagClearLogs => 'Clear Logs';

  @override
  String get diagLogsClearedToast => 'Diagnostic logs cleared';

  @override
  String get diagSubmitToGithub => 'Submit to GitHub';

  @override
  String get feedbackGithubTitle => 'Submit GitHub Feedback';

  @override
  String get feedbackTypeBug => 'Bug Report';

  @override
  String get feedbackTypeFeature => 'Feature Request';

  @override
  String get feedbackTitleLabel => 'Title (optional)';

  @override
  String get feedbackTitleHint => 'Brief summary of the issue or suggestion';

  @override
  String get feedbackDescLabel => 'Description / Steps to reproduce';

  @override
  String get feedbackDescHint =>
      'Describe what happened, steps to reproduce, or your suggestion...';

  @override
  String get feedbackIncludeLogsTitle =>
      'Auto-import diagnostic logs (redacted)';

  @override
  String get feedbackIncludeLogsSubtitle =>
      'Automatically redacts passwords, keys, TOTP, emails, URLs, and user paths before attaching';

  @override
  String get feedbackImportLogFile => 'Import External Log File...';

  @override
  String get feedbackImportLogFileDialogTitle => 'Select a log file to import';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return 'Imported $name ($lines lines)';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return 'Failed to read log file: $error';
  }

  @override
  String get feedbackLoggingOffBanner =>
      'Local diagnostic logging is off and no logs are buffered. Enable logging before reproducing issues.';

  @override
  String get feedbackEnableLoggingNow => 'Enable Now';

  @override
  String feedbackLogsLineCount(int lines) {
    return '$lines redacted log lines will be attached';
  }

  @override
  String get feedbackNoLogsWillAttach =>
      'No logs available; only environment info will be attached';

  @override
  String get feedbackOpenGithubBtn => 'Import Logs & Open GitHub';

  @override
  String get feedbackOpenedToast =>
      'Opened GitHub feedback page and copied the full report to clipboard';

  @override
  String get feedbackOpenedTruncatedToast =>
      'Opened GitHub feedback page (logs truncated in URL; full report copied to clipboard for easy paste)';

  @override
  String get feedbackLaunchFailedToast =>
      'Could not open browser. Full feedback report copied to clipboard — paste it on GitHub Issues';

  @override
  String get editorVaultLockedError => 'Vault is locked';

  @override
  String get editorDiscardTitle => 'Discard unsaved changes?';

  @override
  String get editorDiscardMessage =>
      'You have unsaved changes. Leaving now will discard them.';

  @override
  String get editorDiscardBtn => 'Discard';

  @override
  String get settingsAutofillOpenFailed =>
      'Could not open system Autofill settings. Please enable VaultPass manually in System Settings.';

  @override
  String importSkippedSuffix(Object count) {
    return ' (skipped $count invalid or deleted records)';
  }

  @override
  String get feedbackLogTooLarge => 'File exceeds 5 MB limit';

  @override
  String get exportFormatVpxLabel => 'Encrypted Backup (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Argon2id + AES-256-GCM end-to-end encryption with full data fidelity. Recommended for backups and cross-device migration.';

  @override
  String get exportFormatJsonLabel => 'JSON File (.json)';

  @override
  String get exportFormatJsonDesc =>
      'Structured plaintext preserving categories, custom fields, tags, and favorites.';

  @override
  String get exportFormatCsvLabel => 'CSV Spreadsheet (.csv)';

  @override
  String get exportFormatCsvDesc =>
      'Standard plaintext table (UTF-8 with BOM for Excel compatibility), works with major password managers.';

  @override
  String get exportFormatTxtLabel => 'Plain Text (.txt)';

  @override
  String get exportFormatTxtDesc =>
      'Readable item blocks for manual review, printing, or re-importing into VaultPass.';

  @override
  String get templateGroupTechAndCloud => 'Tech & Cloud';

  @override
  String get templateGroupSocial => 'Social';

  @override
  String get templateGroupShoppingAndPay => 'Shopping & Pay';

  @override
  String get templateGroupGaming => 'Gaming';

  @override
  String get templateGroupMedia => 'Media';

  @override
  String get templateGroupDevAndWork => 'Dev & Work';

  @override
  String get pwdWarn1 => 'Straight rows of keys are easy to guess';

  @override
  String get pwdWarn2 => 'Short keyboard patterns are easy to guess';

  @override
  String get pwdWarn3 => 'Repeated characters like \"aaa\" are easy to crack';

  @override
  String get pwdWarn4 => 'Repeated patterns are only slightly harder to guess';

  @override
  String get pwdWarn5 => 'This is a top-10 common password';

  @override
  String get pwdWarn6 => 'This is a top-100 common password';

  @override
  String get pwdWarn7 => 'This is a very common password';

  @override
  String get pwdWarn8 => 'This is similar to a commonly used password';

  @override
  String get pwdWarn9 => 'Sequences like \"abc\" or \"1234\" are easy to guess';

  @override
  String get pwdWarn10 => 'Recent years are easy to guess';

  @override
  String get pwdWarn11 => 'A single common word is easy to crack';

  @override
  String get pwdWarn12 => 'Dates are often easy to guess';

  @override
  String get pwdWarn13 => 'Names and surnames by themselves are easy to guess';

  @override
  String get pwdWarn14 => 'Contains a common name or surname';

  @override
  String get pwdWarn15 => 'This is a commonly used weak password';

  @override
  String get pwdWarn16 =>
      'Contains weak word stems, keyboard paths, or year patterns';

  @override
  String get settingsCheckUpdateTitle => 'Check for Updates';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return 'Current version v$version · Check GitHub Releases for updates';
  }

  @override
  String get settingsCheckUpdateChecking => 'Checking for updates...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return 'You are up to date (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return 'New version v$version available. Tap to view details and download';
  }

  @override
  String get settingsCheckUpdateBadgeNew => 'New';

  @override
  String get settingsCheckUpdateActionRetry => 'Retry';

  @override
  String get menuHelpCheckUpdate => 'Check for Updates...';

  @override
  String get updateDialogTitle => 'Check for Updates';

  @override
  String get updateDialogAvailableTitle => 'Update Available';

  @override
  String get updateDialogUpToDateTitle => 'Up to Date';

  @override
  String get updateDialogFailedTitle => 'Update Check Failed';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return 'Current v$current → Latest v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return 'Released: $date';
  }

  @override
  String get updateDialogReleaseNotesLabel => 'Release Notes';

  @override
  String get updateDialogNoReleaseNotes =>
      'No release notes provided for this version.';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return 'Download ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => 'Open GitHub Releases';

  @override
  String get updateDialogRecheckBtn => 'Check Again';

  @override
  String updateUpToDateToast(String version) {
    return 'You are already on the latest version (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast =>
      'Could not open browser. Download link copied to clipboard';

  @override
  String get updateErrorNetwork =>
      'Network error: unable to reach GitHub update service';

  @override
  String get updateErrorTimeout =>
      'Update check timed out. Please try again later';

  @override
  String get updateErrorRateLimited =>
      'GitHub API rate limit reached. Please try again later';

  @override
  String get updateErrorNoRelease => 'No published release found yet';

  @override
  String updateErrorHttp(int code) {
    return 'Update service returned an error (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse =>
      'Could not parse release update information';
}
