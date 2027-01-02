// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => 'Abbrechen';

  @override
  String get actionConfirm => 'OK';

  @override
  String get actionSave => 'Speichern';

  @override
  String get actionSaving => 'Speichern...';

  @override
  String get actionClose => 'Schließen';

  @override
  String get actionDelete => 'Löschen';

  @override
  String get actionCreate => 'Erstellen';

  @override
  String get actionEdit => 'Bearbeiten';

  @override
  String get actionCopy => 'Kopieren';

  @override
  String get actionGotIt => 'Verstanden';

  @override
  String get actionNewItem => 'Neuer Eintrag';

  @override
  String get actionFill => 'Ausfüllen';

  @override
  String get actionSearch => 'Suchen';

  @override
  String get actionAll => 'Alle';

  @override
  String get actionPopular => 'Beliebt';

  @override
  String get actionClear => 'Leeren';

  @override
  String get trayShowMainWindow => 'VaultPass-Hauptfenster öffnen';

  @override
  String get trayFloatingAssistant => 'Schwebender Assistent (Strg+Alt+V)';

  @override
  String get trayLockNow => 'Tresor jetzt sperren';

  @override
  String get trayExitApp => 'VaultPass beenden';

  @override
  String get browserPairingTitle => 'Browser-Erweiterung sicher koppeln';

  @override
  String browserPairingClient(String clientName) {
    return 'Client: $clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return 'Herkunft: $origin';
  }

  @override
  String get browserPairingInstruction =>
      'Gib den folgenden 6-stelligen Kopplungscode im Popup der Browser-Erweiterung ein, um den X25519-Schlüsselaustausch abzuschließen:';

  @override
  String browserPairingAttempts(int attempts) {
    return 'Verbleibende Versuche: $attempts (2 Minuten gültig)';
  }

  @override
  String get browserPairingReject => 'Ablehnen / Abbrechen';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsTitleSync => 'Einstellungen & Sync';

  @override
  String get settingsCloseTooltip => 'Einstellungen schließen';

  @override
  String get settingsSectionSecurity => 'Sicherheit & Autofill';

  @override
  String get settingsSectionVaults => 'Tresorverwaltung';

  @override
  String get settingsSectionBrowserIpc => 'Browser-Erweiterung & IPC';

  @override
  String get settingsSectionBackup => 'Backup & Migration';

  @override
  String get settingsSectionAppearance => 'Darstellung & Über';

  @override
  String get settingsSwitchOn => 'Ein';

  @override
  String get settingsSwitchOff => 'Aus';

  @override
  String get settingsGroupDesktopRuntime => 'Desktop & Betrieb';

  @override
  String get settingsGroupSecurityLock => 'Sicherheit & Sperre';

  @override
  String get settingsGroupAppearanceTools => 'Darstellung & Werkzeuge';

  @override
  String get settingsGroupAbout => 'Über';

  @override
  String get settingsAndroidAutofillTitle => 'Android-System-Autofill-Dienst';

  @override
  String get settingsAndroidAutofillEnabled => 'Aktiviert';

  @override
  String get settingsAndroidAutofillDisabled =>
      'Deaktiviert (tippen für Systemeinstellungen)';

  @override
  String get settingsAndroidAutofillRefresh => 'Aktualisieren';

  @override
  String get settingsAndroidAutofillGoEnable => 'Aktivieren';

  @override
  String get settingsLaunchAtStartup => 'Bei Systemstart ausführen';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      'VaultPass beim Windows-Start minimiert im Infobereich starten';

  @override
  String get settingsLaunchAtStartupFailed =>
      'Autostart konnte nicht konfiguriert werden. Berechtigungen oder Schutzsoftware prüfen.';

  @override
  String get settingsMinimizeToTray =>
      'Beim Schließen in den Infobereich minimieren';

  @override
  String get settingsMinimizeToTraySubtitle =>
      'Im Hintergrund aktiv bleiben; per Tray-Symbol oder Strg+Alt+V öffnen';

  @override
  String get settingsGlobalHotkey => 'Globaler Assistenten-Hotkey (Strg+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      'In jeder App Strg+Alt+V drücken, um Zugangsdaten und 2FA schnell zu kopieren';

  @override
  String get settingsGlobalHotkeyFailed =>
      'Strg+Alt+V konnte nicht registriert werden (evtl. belegt)';

  @override
  String get settingsOpenFloatingAssistant => 'Schwebenden Assistenten öffnen';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      'Kompaktes Fenster im Vordergrund (Esc blendet es wieder aus)';

  @override
  String get settingsLockOnSystemLock =>
      'Bei Bildschirmsperre oder Ruhezustand sperren';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      'Tresor sofort sperren bei Win+L, Desktopwechsel oder Energiesparmodus';

  @override
  String get settingsFlagSecureAndroid => 'Screenshots & Vorschau blockieren';

  @override
  String get settingsFlagSecureWindows => 'Bildschirmaufnahmeschutz';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      'Android FLAG_SECURE aktivieren, um sensible Ansichten zu schützen';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      'Windows-Fensterschutz vor Aufnahmen (bei Remotedesktop deaktiviert lassen)';

  @override
  String get settingsRequireMasterOnStart =>
      'Master-Passwort beim App-Start verlangen';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      'PIN/Biometrie beim Kaltstart sperren (nach OS-Neustart immer erforderlich)';

  @override
  String get settingsAutoLockTitle => 'Automatisch sperren nach';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes Min.';
  }

  @override
  String get settingsNever => 'Nie';

  @override
  String get settingsClipboardClearTitle => 'Zwischenablage automatisch leeren';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds Sek.';
  }

  @override
  String settingsCurrentVault(String name) {
    return 'Aktueller Tresor ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return 'Alle Tresore ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle =>
      'Windows Hello Schnellsperre (inkl. Geräte-PIN)';

  @override
  String get settingsBiometricMobileTitle =>
      'Fingerabdruck / Gesichtserkennung';

  @override
  String get settingsBackingDisabledAndroid =>
      'Schlüssel über Keystore + Biometrie binden (Master-Passwort nach Neustart)';

  @override
  String get settingsBackingDisabledDesktop =>
      'Über nicht exportierbaren TPM-/CNG-Schlüssel sichern (Master-Passwort nach Neustart)';

  @override
  String get settingsBackingStrongbox =>
      'StrongBox-Sicherheitschip (Master-Passwort nach Neustart)';

  @override
  String get settingsBackingTee =>
      'Android TEE Hardware-Keystore (Master-Passwort nach Neustart)';

  @override
  String get settingsBackingTpmCng =>
      'Windows TPM 2.0 Hardware-Schutz (Master-Passwort nach Neustart)';

  @override
  String get settingsBackingSoftwareCng =>
      'Windows CNG nicht exportierbarer Schlüssel (kein TPM; Master-Passwort nach Neustart)';

  @override
  String get settingsBackingLegacy =>
      'Legacy-Modus (aus- und wieder einschalten für Hardware-Verschlüsselung)';

  @override
  String get settingsBackingDefault =>
      'Nach einem Systemneustart ist immer das Master-Passwort erforderlich';

  @override
  String get settingsQuickPinTitle => 'Schnell-PIN-Entsperrung';

  @override
  String get settingsQuickPinEnabledSubtitle =>
      'Aktiviert (direkte PIN-Entsperrung nach automatischer Sperre)';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      '4–16-stellige App-PIN festlegen, um ohne Systemdialog zu entsperren';

  @override
  String get settingsQuickPinDisabledToast => 'Schnell-PIN deaktiviert';

  @override
  String get settingsQuickPinChange => 'Schnell-PIN ändern';

  @override
  String get settingsQuickPinSetupTitle => 'Schnell-PIN einrichten';

  @override
  String get settingsQuickPinChangeTitle => 'Schnell-PIN ändern';

  @override
  String get settingsQuickPinInputLabel => 'Neue PIN (4–16 Zeichen)';

  @override
  String get settingsQuickPinConfirmLabel => 'PIN bestätigen';

  @override
  String get settingsQuickPinLengthError =>
      'PIN muss 4–16 Zeichen lang und darf nicht leer sein';

  @override
  String get settingsQuickPinMismatchError => 'PINs stimmen nicht überein';

  @override
  String get settingsQuickPinSavedToast => 'Schnell-PIN gespeichert';

  @override
  String get settingsChangeMasterPassword => 'Master-Passwort ändern';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return 'Master-Passwort für „$name“ ändern';
  }

  @override
  String get settingsCurrentMasterPassword => 'Aktuelles Master-Passwort';

  @override
  String get settingsNewMasterPassword =>
      'Neues Master-Passwort (mind. 8 Zeichen)';

  @override
  String get settingsConfirmNewMasterPassword =>
      'Neues Master-Passwort bestätigen';

  @override
  String get settingsConfirmChange => 'Aktualisieren';

  @override
  String get settingsNewPasswordMismatchError =>
      'Neues Passwort muss mind. 8 Zeichen haben und übereinstimmen';

  @override
  String get settingsMasterPasswordUpdated => 'Master-Passwort aktualisiert';

  @override
  String get settingsWebDavConfig => 'WebDAV-Cloud-Synchronisierung';

  @override
  String get settingsWebDavNeverSynced => 'Noch nie synchronisiert';

  @override
  String settingsWebDavLastSynced(String time) {
    return 'Zuletzt synchronisiert: $time';
  }

  @override
  String get settingsSyncNow => 'Diesen Tresor jetzt synchronisieren';

  @override
  String get settingsSyncIncrementalDone => 'Inkrementelle Sync abgeschlossen';

  @override
  String get settingsSyncDone => 'Synchronisierung abgeschlossen';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return ', Anhänge ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix: $downloaded heruntergeladen, $uploaded hochgeladen$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return 'Sync fehlgeschlagen: $error';
  }

  @override
  String get settingsCreateVaultMulti =>
      'Neuen Tresor erstellen (Multi-Tresor)';

  @override
  String get settingsCreateVaultTitle => 'Neuer Tresor';

  @override
  String get settingsCreateVaultNameHint => 'Name (z. B. Arbeit, Familie)';

  @override
  String get settingsMasterPwdMin8 => 'Master-Passwort (mind. 8 Zeichen)';

  @override
  String get settingsMasterPwdMin8Error =>
      'Master-Passwort muss mindestens 8 Zeichen lang sein';

  @override
  String get settingsRestoreFromWebDav =>
      'Tresor über WebDAV suchen & wiederherstellen';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return 'Entsperrt ($count Einträge)';
  }

  @override
  String get settingsVaultLockedStatus => 'Gesperrt';

  @override
  String get settingsVaultUnlockTooltip => 'Tresor entsperren';

  @override
  String get settingsVaultSetPrimaryTooltip => 'Als Hauptansicht festlegen';

  @override
  String get settingsVaultRenameTooltip => 'Umbenennen';

  @override
  String get settingsVaultDeleteTooltip => 'Tresor löschen';

  @override
  String get settingsRenameVaultTitle => 'Tresor umbenennen';

  @override
  String get settingsRenameVaultLabel => 'Neuer Tresorname';

  @override
  String get settingsVaultNameEmptyError => 'Tresorname darf nicht leer sein';

  @override
  String settingsVaultRenamedToast(String name) {
    return 'Umbenannt in „$name“';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return 'Tresor „$name“ löschen';
  }

  @override
  String get settingsDeleteVaultWarning =>
      'Löscht die lokale Tresordatei sowie lokale Biometrie-/WebDAV-Zugangsdaten unwiderruflich von diesem Gerät (WebDAV-Cloud-Kopien bleiben erhalten).';

  @override
  String get settingsDeleteVaultEnterPwd =>
      'Master-Passwort zur Bestätigung eingeben';

  @override
  String get settingsDeleteVaultEnterPwdRequired =>
      'Bitte Master-Passwort eingeben';

  @override
  String get settingsDeleteVaultVerifyFailed =>
      'Master-Passwort-Prüfung fehlgeschlagen';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return 'Zur Bestätigung „$name“ eingeben';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return 'Bitte exakt „$name“ eingeben';
  }

  @override
  String get settingsDeleteVaultVerifying => 'Prüfen...';

  @override
  String get settingsDeleteVaultConfirm => 'Endgültig löschen';

  @override
  String settingsVaultDeletedToast(String name) {
    return 'Tresor „$name“ gelöscht';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle =>
      'Chrome / Edge / Firefox Erweiterungs-IPC konfigurieren';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM bereit';

  @override
  String get settingsNmhMissing =>
      'vaultpass-nmh.exe nicht gefunden (vor Registrierung bauen)';

  @override
  String get settingsNmhButton => 'Host registrieren';

  @override
  String get settingsNmhDialogTitle =>
      'Browser Native Messaging Host registrieren';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox (vaultpass@vaultpass.app) wird automatisch registriert.\n• Für Chrome / Edge browser_extension laden und die 32-stellige Erweiterungs-ID unten eintragen (kommagetrennt für mehrere).';

  @override
  String get settingsNmhDialogFieldLabel =>
      'Chrome / Edge Erweiterungs-ID (32 Zeichen, optional)';

  @override
  String get settingsNmhDialogFieldHint =>
      'z. B. abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => 'Speichern & registrieren';

  @override
  String get settingsPairedBrowsersGroup => 'Gekoppelte Browser';

  @override
  String get settingsNoPairedBrowsers => 'Keine gekoppelten Browser';

  @override
  String get settingsNoPairedBrowsersSubtitle =>
      'Beim Verbinden der Erweiterung erscheint ein 6-stelliger Code';

  @override
  String get settingsRevokeAuth => 'Widerrufen';

  @override
  String get settingsImportExportGroup => 'Import & Export';

  @override
  String get settingsImportPasswords =>
      'Passwörter importieren (CSV / JSON / TXT)';

  @override
  String get settingsImportPasswordsSubtitle =>
      'Unterstützt Enpass, Chrome, Bitwarden und VaultPass';

  @override
  String get settingsExportPasswords =>
      'Passwörter exportieren (Format wählen)';

  @override
  String get settingsExportPasswordsSubtitle =>
      'Verschlüsseltes .vpx-Backup sowie .json / .csv / .txt (Master-Passwort erforderlich)';

  @override
  String get settingsThemeTitle => 'Design';

  @override
  String get settingsThemeSystem => 'Systemstandard';

  @override
  String get settingsThemeLight => 'Hell';

  @override
  String get settingsThemeDark => 'Dunkel';

  @override
  String get settingsAccentTitle => 'Akzentfarbe';

  @override
  String get settingsAccentBlue => 'Vault-Blau';

  @override
  String get settingsAccentIndigo => 'Indigo';

  @override
  String get settingsAccentEmerald => 'Smaragd';

  @override
  String get settingsAccentTeal => 'Petrol';

  @override
  String get settingsLanguage => 'Sprache';

  @override
  String get settingsLanguageSubtitle => 'Anzeigesprache sofort umschalten';

  @override
  String get languageFollowSystem => 'Systemstandard';

  @override
  String get settingsPasswordGeneratorTitle => 'Passwort-Generator';

  @override
  String get settingsPasswordGeneratorSubtitle =>
      'Sichere Zufallspasswörter und Passphrasen erstellen';

  @override
  String get settingsAboutTitle =>
      'VaultPass Plattformübergreifender Passwort-Manager';

  @override
  String get settingsAboutEngineNative =>
      'Native Rust-Krypto-Engine (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart => 'Dart-kompatible Krypto-Engine';

  @override
  String get categoryLogin => 'Anmeldung';

  @override
  String get categoryCreditCard => 'Kreditkarte';

  @override
  String get categoryIdentity => 'Identität';

  @override
  String get categorySecureNote => 'Sichere Notiz';

  @override
  String get categoryPassword => 'Passwort';

  @override
  String get categoryBankAccount => 'Finanzen';

  @override
  String get categoryLicense => 'Lizenz';

  @override
  String get categoryPassport => 'Reise / Reisepass';

  @override
  String get categoryComputer => 'Computer';

  @override
  String get categoryWifi => 'WLAN';

  @override
  String get categoryMisc => 'Sonstiges';

  @override
  String get categoryPasskey => 'Passkey';

  @override
  String get auditStrongLabel => 'Stark';

  @override
  String get auditStrongDesc =>
      'Starke Passwörter ohne Wiederverwendung oder Alterung';

  @override
  String get auditBreachedLabel => 'Kompromittiert';

  @override
  String get auditBreachedDesc =>
      'Passwörter aus bekannten öffentlichen Datenlecks';

  @override
  String get auditWeakLabel => 'Schwach';

  @override
  String get auditWeakDesc => 'Weniger als 10 Zeichen oder geringe Entropie';

  @override
  String get auditSimilarLabel => 'Ähnlich';

  @override
  String get auditSimilarDesc =>
      'Wiederverwendete oder sehr ähnliche Passwörter';

  @override
  String get auditOldLabel => 'Veraltet';

  @override
  String get auditOldDesc => 'Seit über 180 Tagen nicht geändert';

  @override
  String get auditMissing2faLabel => 'Ohne 2FA';

  @override
  String get auditMissing2faDesc =>
      'Anmeldungen ohne hinterlegten TOTP-Schlüssel';

  @override
  String get auditExpiringLabel => 'Läuft ab';

  @override
  String get auditExpiringDesc =>
      'Karten/Ausweise abgelaufen oder innerhalb von 60 Tagen ablaufend';

  @override
  String get sortTitle => 'Titel';

  @override
  String get sortChineseFirstChar => 'Chinesisches Anfangszeichen';

  @override
  String get sortUpdatedAt => 'Änderungsdatum';

  @override
  String get sortCreatedAt => 'Erstellungsdatum';

  @override
  String get browseAllItems => 'Alle Einträge';

  @override
  String get browseFavorites => 'Favoriten';

  @override
  String get browseCategory => 'Kategorie';

  @override
  String get browseAudit => 'Sicherheitsaudit';

  @override
  String get sidebarOther => 'Sonstiges';

  @override
  String get sidebarTotp => 'Einmalcodes';

  @override
  String get sidebarAttachments => 'Anhänge';

  @override
  String get sidebarArchived => 'Archiviert';

  @override
  String get sidebarTrash => 'Papierkorb';

  @override
  String get sidebarHome => 'Start';

  @override
  String get sidebarCategories => 'Kategorien';

  @override
  String get sidebarTags => 'Schlagwörter';

  @override
  String get sidebarNoTags => 'Keine Schlagwörter';

  @override
  String get sidebarAudit => 'Audit';

  @override
  String get sidebarSwitchVaultTooltip => 'Tresor wechseln oder entsperren';

  @override
  String get sidebarAllUnlockedVaults => 'Alle entsperrten Tresore';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name (Gesperrt)';
  }

  @override
  String get sidebarNewVault => 'Neuer Tresor';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return 'Alle entsperrt ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => 'Haupttresor';

  @override
  String get sidebarLocalOffline => 'Offline';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return '„$name“ entsperren';
  }

  @override
  String get sidebarPinWrong => 'Falsche PIN';

  @override
  String get sidebarMasterWrong => 'Falsches Master-Passwort';

  @override
  String get sidebarQuickUnlockFailed => 'Schnellentsperrung fehlgeschlagen';

  @override
  String get sidebarSwitchToMaster => 'Master-Passwort verwenden';

  @override
  String get sidebarSwitchToPin => 'Schnell-PIN verwenden';

  @override
  String get sidebarUnlockWithWindowsHello => 'Mit Windows Hello entsperren';

  @override
  String get sidebarUnlockWithBiometric => 'Biometrisch entsperren';

  @override
  String get sidebarUnlocking => 'Entsperren...';

  @override
  String get sidebarUnlock => 'Entsperren';

  @override
  String get labelPinCode => 'PIN';

  @override
  String get labelMasterPassword => 'Master-Passwort';

  @override
  String get tooltipShowContent => 'Anzeigen';

  @override
  String get tooltipHideContent => 'Verbergen';

  @override
  String get unlockUseMasterPassword => 'Mit Master-Passwort entsperren';

  @override
  String get unlockUsePin => 'Mit PIN entsperren';

  @override
  String get unlockWithWindowsHello => 'Mit Windows Hello entsperren';

  @override
  String get unlockWithFingerprintOrFace => 'Fingerabdruck / Gesicht';

  @override
  String get unlockBiometricGeneric => 'Biometrisch entsperren';

  @override
  String get unlockRestoreFromWebDav =>
      'Anderen Tresor über WebDAV wiederherstellen';

  @override
  String unlockPendingAutofillBanner(String target) {
    return 'Automatisches Ausfüllen für $target';
  }

  @override
  String get unlockSwitchVaultTooltip => 'Tresor wechseln';

  @override
  String get unlockBlockLoadingSettings =>
      'Sicherheitseinstellungen werden geladen...';

  @override
  String get unlockBlockOsRebooted =>
      'Systemneustart erkannt. Master-Passwort zum Entsperren eingeben.';

  @override
  String get unlockBlockAppRestarted =>
      'Nach App-Neustart bitte Master-Passwort eingeben.';

  @override
  String get onboardingDefaultVaultName => 'Persönlicher Tresor';

  @override
  String get onboardingSubtitle => 'Offline-First · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro =>
      'Alle Passwörter werden lokal ohne zentralen Server verschlüsselt. Vergessene Master-Passwörter können nicht wiederhergestellt werden.';

  @override
  String get onboardingVaultNameLabel => 'Tresorname';

  @override
  String get onboardingMasterPwdLabel => 'Master-Passwort festlegen';

  @override
  String get onboardingConfirmPwdLabel => 'Master-Passwort bestätigen';

  @override
  String get onboardingPwdTooShort =>
      'Master-Passwort sollte mind. 8 Zeichen haben';

  @override
  String get onboardingPwdMismatch => 'Passwörter stimmen nicht überein';

  @override
  String get onboardingEnableWinHello => 'Windows Hello aktivieren (optional)';

  @override
  String get onboardingEnableBiometric =>
      'Fingerabdruck / Gesichtserkennung aktivieren';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      'Kann System-PIN erlauben; nach PC-/App-Neustart weiter Master-Passwort nötig';

  @override
  String get onboardingEnableBiometricSubtitle =>
      'Speichert Schlüssel im Hardware-Keystore (Master-Passwort nach Neustart erforderlich)';

  @override
  String get onboardingCreatingBtn => 'Schlüssel wird abgeleitet...';

  @override
  String get onboardingCreateBtn => 'Tresor erstellen & starten';

  @override
  String get onboardingRestoreVpxBtn =>
      'Aus verschlüsseltem .vpx-Backup wiederherstellen';

  @override
  String get onboardingRestoreWebDavBtn => 'Aus WebDAV-Cloud wiederherstellen';

  @override
  String get onboardingPickVpxTitle => 'Verschlüsselte .vpx-Datei auswählen';

  @override
  String get onboardingBackupPwdDialogTitle => 'Backup-Master-Passwort';

  @override
  String get onboardingBackupPwdHint =>
      'Master-Passwort dieses .vpx-Tresors eingeben';

  @override
  String get onboardingRestoreAction => 'Wiederherstellen';

  @override
  String onboardingRestoreFailed(String error) {
    return 'Wiederherstellung fehlgeschlagen: $error';
  }

  @override
  String get menuFile => 'Datei';

  @override
  String get menuFileNewVault => 'Neuer Tresor...';

  @override
  String get menuFileImport => 'Passwörter importieren (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => 'Passwörter exportieren...';

  @override
  String get menuFileLockNow => 'Jetzt sperren';

  @override
  String get menuView => 'Ansicht';

  @override
  String get menuViewLight => 'Heller Modus';

  @override
  String get menuViewDark => 'Dunkler Modus';

  @override
  String get menuViewSystemTheme => 'Systemdesign';

  @override
  String get menuViewSortTitle => 'Nach Titel sortieren';

  @override
  String get menuViewSortChinese => 'Nach chin. Anfangszeichen';

  @override
  String get menuViewSortUpdated => 'Nach Änderungsdatum';

  @override
  String get menuViewSortCreated => 'Nach Erstellungsdatum';

  @override
  String get menuViewShowItemCount => 'Elementanzahl anzeigen';

  @override
  String get menuViewHideSensitive => 'Sensible Daten ausblenden';

  @override
  String get menuViewCategories => 'Kategorien';

  @override
  String get menuViewTags => 'Tags';

  @override
  String get menuViewAuditInSidebar => 'Audit in Seitenleiste';

  @override
  String get menuViewShowOldPasswords => 'Alte Passwörter anzeigen';

  @override
  String get menuViewOthers => 'Sonstiges';

  @override
  String get menuViewPrevGroup => 'Vorherige Gruppe';

  @override
  String get menuViewNextGroup => 'Nächste Gruppe';

  @override
  String get menuItem => 'Eintrag';

  @override
  String get menuItemDuplicate => 'Duplizieren';

  @override
  String get menuItemArchive => 'Archivieren';

  @override
  String get menuItemUnarchive => 'Dearchivieren';

  @override
  String get menuItemTrash => 'In Papierkorb verschieben';

  @override
  String get menuItemCopyUsername => 'Benutzername kopieren';

  @override
  String get menuItemCopyEmail => 'E-Mail kopieren';

  @override
  String get menuItemCopyPassword => 'Passwort kopieren';

  @override
  String get menuItemShowPassword => 'Passwort anzeigen';

  @override
  String get menuItemHidePassword => 'Passwort verbergen';

  @override
  String get menuItemCopyUrl => 'URL kopieren';

  @override
  String get menuItemCopyOtp => 'OTP kopieren';

  @override
  String get menuItemLaunchUrl => 'URL öffnen';

  @override
  String get menuItemChangeCategory => 'Kategorie ändern';

  @override
  String get menuItemAddToVault => 'Zu Tresor hinzufügen';

  @override
  String get menuTools => 'Werkzeuge';

  @override
  String get menuToolsBreachCheck => 'Online-Leckprüfung (k-Anonymität)';

  @override
  String get menuHelp => 'Hilfe';

  @override
  String get menuHelpAbout => 'Über VaultPass';

  @override
  String get homeCreateVaultHint => 'Tresorname (z. B. Arbeit)';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• Offline-First-Passwort-Manager (Argon2id + AES-256-GCM · $engine)\n• Multi-Tresor-Trennung, TOTP 2FA, $templateCount Vorlagen, E2EE-WebDAV-Sync und k-anonyme Leckprüfung.';
  }

  @override
  String get homeAboutEngineNative => 'Native Rust-Krypto-Engine';

  @override
  String get homeAboutEngineDart => 'Dart-kompatible Krypto-Engine';

  @override
  String get homeSaveCredUnknownApp => 'Unbekannte App';

  @override
  String get homeSaveCredUpdateTitle =>
      'Zugangsdaten aktualisieren oder speichern';

  @override
  String get homeSaveCredNewTitle => 'Neue Zugangsdaten in VaultPass speichern';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return ' (Konto: $username)';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return 'Anmeldedaten von „$target“$account erkannt.\n\nEintrag „$existingTitle“ existiert bereits. Passwort aktualisieren oder neu speichern?';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return 'Anmeldedaten von „$target“$account erkannt.\n\nIm aktuellen Tresor speichern?';
  }

  @override
  String get homeSaveCredIgnore => 'Ignorieren';

  @override
  String get homeSaveCredSaveNew => 'Als neu speichern';

  @override
  String get homeSaveCredUpdateBtn => 'Passwort aktualisieren';

  @override
  String get homeSaveCredSaveBtn => 'Speichern';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return 'Passwort für „$title“ aktualisiert';
  }

  @override
  String get homeToolbarGeneratePwd => 'Generieren';

  @override
  String get homeToolbarLockTooltip => 'Jetzt sperren';

  @override
  String get homeToolbarNavTooltip => 'Navigation öffnen';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return 'Kategorie von „$title“ zu „$category“ geändert';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count Einträge';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return '„$title“ zu „$vaultName“ hinzugefügt';
  }

  @override
  String homeDuplicatedToast(String title) {
    return '„$title“ dupliziert';
  }

  @override
  String homeUnarchivedToast(String title) {
    return '„$title“ dearchiviert';
  }

  @override
  String homeArchivedToast(String title) {
    return '„$title“ archiviert';
  }

  @override
  String homeTrashedToast(String title) {
    return '„$title“ in den Papierkorb verschoben';
  }

  @override
  String get homeInvalidUrlToast => 'Ungültige URL kann nicht geöffnet werden';

  @override
  String get homeTabItems => 'Einträge';

  @override
  String get homeTabTotp => '2FA-Codes';

  @override
  String homeClipboardBanner(int seconds) {
    return 'Zwischenablage wird in $seconds Sek. geleert';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return '„$label“ kopiert (wird in ${seconds}s geleert)';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return '„$label“ kopiert';
  }

  @override
  String get dashboardBadge => 'VaultPass Lokal Verschlüsselt';

  @override
  String get dashboardSecurityScore => 'Sicherheitswert';

  @override
  String get dashboardScoreExcellent => 'Top';

  @override
  String get dashboardScoreGood => 'Gut';

  @override
  String get dashboardScoreFair => 'Mittel';

  @override
  String get dashboardScoreLow => 'Niedrig';

  @override
  String get dashboardScoreExplainLink => 'Was bedeutet dieser Wert?';

  @override
  String get dashboardScoreDialogTitle => 'Berechnung des Sicherheitswerts';

  @override
  String get dashboardScoreDialogBody =>
      'Der Wert bewertet die Sicherheit aller aktiven Passworteinträge:\n\n• Schwache, doppelte, über 180 Tage alte Passwörter oder fehlende 2FA senken den Wert.\n• Tippen Sie auf „Kompromittiert“ für die k-anonyme Prüfung via HaveIBeenPwned (nur die ersten 5 Zeichen des SHA-1-Hashs werden gesendet).';

  @override
  String get dashboardTotalItems => 'Einträge gesamt';

  @override
  String dashboardBreachCheckedAt(String time) {
    return 'Geprüft: $time';
  }

  @override
  String get dashboardCardSuffix => 'Einträge';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return 'Prüfe $completed/$total';
  }

  @override
  String get dashboardChecking => 'Prüfe...';

  @override
  String get dashboardCheckOnline => 'Online prüfen';

  @override
  String get dashboardRecheck => 'Erneut prüfen';

  @override
  String get dashboardStrongDialogTitle => 'Starke Einträge';

  @override
  String get dashboardBreachedDialogTitle =>
      'Kompromittierte Einträge (k-Anonymität)';

  @override
  String get dashboardBreachedDialogPrivacy =>
      'Datenschutz: Nur die ersten 5 Hex-Zeichen des SHA-1-Hashs werden an HaveIBeenPwned gesendet.';

  @override
  String dashboardLastCheckTime(String time) {
    return 'Letzte Prüfung: $time';
  }

  @override
  String get dashboardWeakDialogTitle => 'Schwache Passwörter';

  @override
  String get dashboardSimilarDialogTitle => 'Ähnliche / doppelte Passwörter';

  @override
  String get dashboardMissing2faDialogTitle => 'Fehlende 2FA';

  @override
  String get dashboardOldDialogTitle => 'Alte Passwörter';

  @override
  String get dashboardExpiringDialogTitle =>
      'Bald ablaufende Karten & Ausweise';

  @override
  String get dashboardTotpCardLabel => '2FA-Codes';

  @override
  String get dashboardTotpDialogTitle => 'TOTP 2FA aktiviert';

  @override
  String get dashboardTotpDialogBody =>
      'Einträge mit RFC 6238 TOTP-Schlüssel; tippen für Live-Codes.';

  @override
  String get listEmptyTrashTitle => 'Papierkorb leeren?';

  @override
  String get listEmptyTrashBody =>
      'Alle Einträge im Papierkorb werden unwiderruflich gelöscht.';

  @override
  String get listEmptyTrashConfirm => 'Endgültig löschen';

  @override
  String listAutofillBanner(String target) {
    return 'Autofill: $target';
  }

  @override
  String get listSortTooltip => 'Sortierung ändern';

  @override
  String get listSortPrefix => 'Sortieren: ';

  @override
  String get listEmptyTrashState => 'Papierkorb ist leer';

  @override
  String get listEmptyArchivedState => 'Keine archivierten Einträge';

  @override
  String get listEmptyAttachmentsState => 'Keine Einträge mit Anhängen';

  @override
  String get listEmptyPasskeyState => 'Keine Passkey-Einträge';

  @override
  String get listEmptyTotpState => 'Keine Einträge mit Einmalcode';

  @override
  String get listEmptyGenericState => 'Keine passenden Einträge';

  @override
  String itemAttachmentCount(int count) {
    return '$count Anhang/Anhänge';
  }

  @override
  String get listCopyPasswordTooltip => 'Passwort kopieren';

  @override
  String get listCopiedPasswordToast => 'Passwort in Zwischenablage kopiert';

  @override
  String get detailPreviewCopyContent => 'Inhalt kopieren';

  @override
  String detailPreviewFailed(String error) {
    return 'Vorschau fehlgeschlagen: $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return 'Verschlüsselten Anhang „$fileName“ exportieren';
  }

  @override
  String detailExportAttDone(String path) {
    return 'Entschlüsselt exportiert nach: $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return 'Export fehlgeschlagen: $error';
  }

  @override
  String get detailAddAttPickerTitle =>
      'Datei zum Verschlüsseln & Anhängen wählen (Max. 50 MB)';

  @override
  String get detailAttTooLarge => 'Ein Anhang darf maximal 50 MB groß sein';

  @override
  String detailAttAddedToast(String fileName) {
    return '„$fileName“ verschlüsselt angehängt';
  }

  @override
  String detailAttAddFailed(String error) {
    return 'Anhängen fehlgeschlagen: $error';
  }

  @override
  String get detailDeleteAttTitle => 'Anhang löschen';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return '„$fileName“ löschen? Lokale verschlüsselte Blöcke werden entfernt.';
  }

  @override
  String detailHistoryTitle(int count) {
    return 'Passwortverlauf ($count)';
  }

  @override
  String get detailHistoryEmpty => 'Kein Passwortverlauf vorhanden';

  @override
  String get detailHistoryCopyLabel => 'Früheres Passwort';

  @override
  String get detailFavoriteTooltip => 'Favorit';

  @override
  String get detailUnfavoriteTooltip => 'Aus Favoriten entfernen';

  @override
  String get detailMenuHistory => 'Passwortverlauf anzeigen';

  @override
  String get detailMenuRestore => 'Eintrag wiederherstellen';

  @override
  String get detailMenuDeletePerm => 'Endgültig löschen';

  @override
  String get detailMenuMoveTrash => 'In Papierkorb';

  @override
  String get detailBackHomeTooltip => 'Zurück zur Übersicht';

  @override
  String get detailNotFound => 'Eintrag nicht gefunden oder entfernt';

  @override
  String get detailBackHomeBtn => 'Zur Startseite';

  @override
  String get detailArchivedBanner => 'Dieser Eintrag ist archiviert';

  @override
  String detailBreachWarning(int count) {
    return 'Sicherheitswarnung: Dieses Passwort wurde $count-mal in öffentlichen Datenlecks gefunden. Sofort ändern!';
  }

  @override
  String detailAutofillTo(String target) {
    return 'In $target ausfüllen';
  }

  @override
  String get detailTotpSubtitle => 'Zwei-Faktor-Code (TOTP)';

  @override
  String get detailTotpCopyLabel => '2FA-Code';

  @override
  String detailAttHeader(int count) {
    return 'Verschlüsselte Anhänge ($count)';
  }

  @override
  String get detailAttAddBtn => 'Anhang hinzufügen';

  @override
  String get detailAttEmptyHint =>
      'Keine Anhänge. Reisepass, SSH-Schlüssel oder Recovery-Codes als 64-KB-AES-256-GCM-Blöcke speichern.';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks AES-GCM-Blöcke · ';
  }

  @override
  String get detailAttPreviewTooltip => 'Vorschau im Arbeitsspeicher';

  @override
  String get detailAttExportTooltip => 'Entschlüsseln & exportieren';

  @override
  String get detailAttDeleteTooltip => 'Anhang löschen';

  @override
  String detailLastUpdated(String time) {
    return 'Aktualisiert: $time';
  }

  @override
  String get assistantTitle => 'VaultPass Assistent';

  @override
  String get assistantLockTooltip => 'Tresor sperren';

  @override
  String get assistantExpandMainTooltip => 'Hauptfenster öffnen';

  @override
  String get assistantHideToTrayTooltip => 'Ausblenden (Esc)';

  @override
  String get assistantSearchHint => 'Website / Benutzer / Tag suchen...';

  @override
  String get assistantEmptyVault => 'Keine Einträge verfügbar';

  @override
  String get assistantNoMatches => 'Keine passenden Einträge';

  @override
  String get assistantCopyAccountTooltip => 'Konto kopieren (Strg+U)';

  @override
  String get assistantCopyPasswordTooltip => 'Passwort kopieren (Enter)';

  @override
  String get assistantCopyTotpTooltip => '2FA-Code kopieren (Strg+T)';

  @override
  String get assistantFooterHint =>
      'Enter Passwort · Strg+U Konto · Strg+T 2FA · Esc Ausblenden';

  @override
  String get assistantCopiedLabelPassword => 'Passwort';

  @override
  String get assistantCopiedLabelAccount => 'Konto';

  @override
  String get assistantCopiedLabelTotp => '2FA-Code';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return '$label kopiert (in ${seconds}s geleert)';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return '$label kopiert';
  }

  @override
  String get addItemTitle => 'Eintrag hinzufügen';

  @override
  String get addItemSearchHint => 'In allen Kategorien suchen...';

  @override
  String get addItemDefault => 'Standard';

  @override
  String get addItemFromClipboard => 'Aus Zwischenablage hinzufügen';

  @override
  String get addItemClipboardEmpty => 'Zwischenablage ist leer';

  @override
  String get addItemClipboardNoteTitle => 'Zwischenablage-Notiz';

  @override
  String get addItemNoMatch => 'Keine passende Vorlage oder Kategorie';

  @override
  String get addItemCreateDefaultLogin => 'Standard-Anmeldung erstellen';

  @override
  String editorNewTitle(String category) {
    return 'Neu: $category';
  }

  @override
  String get editorEditTitle => 'Eintrag bearbeiten';

  @override
  String get editorTitleLabel => 'Titel *';

  @override
  String get editorTitleHint => 'z. B. GitHub, Visa-Karte';

  @override
  String get editorTitleRequired => 'Bitte Titel eingeben';

  @override
  String editorSaveFailed(String error) {
    return 'Speichern fehlgeschlagen: $error';
  }

  @override
  String get editorDefaultLoginBadge => 'Standard-Anmeldung';

  @override
  String get editorChangeTemplate => 'Vorlage wechseln';

  @override
  String get editorTargetVaultLabel => 'In Tresor speichern';

  @override
  String get editorSectionFields => 'Felder';

  @override
  String get editorGeneratePasswordTooltip => 'Starkes Passwort generieren';

  @override
  String get editorImportTotpTooltip => '2FA scannen / importieren';

  @override
  String get editorDeleteFieldTooltip => 'Feld löschen';

  @override
  String get editorTotpHint =>
      'Base32-Schlüssel oder otpauth://totp/... einfügen';

  @override
  String get editorAddCustomField => 'Benutzerdefiniertes Feld';

  @override
  String get editorCustomFieldName => 'Feldname';

  @override
  String get editorCustomFieldType => 'Feldtyp';

  @override
  String get editorCustomFieldSensitive => 'Als vertraulich maskieren';

  @override
  String get editorAddBtn => 'Hinzufügen';

  @override
  String get editorSectionTagsAttachments => 'Schlagwörter & Anhänge';

  @override
  String get editorTagsLabel =>
      'Schlagwörter (durch Komma oder Semikolon getrennt)';

  @override
  String get editorTagsHint => 'z. B. arbeit, finanzen; häufig';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · Wird beim Speichern verschlüsselt';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · $chunks verschlüsselte Blöcke';
  }

  @override
  String get editorAttHint =>
      'Speichert Ausweise, SSH-Schlüssel oder Recovery-Codes in 64-KB-AES-256-GCM-Blöcken';

  @override
  String get editorTotpInvalid =>
      'Kein gültiger TOTP-Schlüssel oder QR-Code erkannt';

  @override
  String get editorTotpSelectTitle => '2FA-Konto auswählen';

  @override
  String editorTotpAccountFallback(int index) {
    return 'Konto #$index';
  }

  @override
  String get editorTotpFilledToast => '2FA-Konfiguration übernommen';

  @override
  String get fieldTypeText => 'Text';

  @override
  String get fieldTypeEmail => 'E-Mail';

  @override
  String get fieldTypePhone => 'Telefon';

  @override
  String get fieldTypePassword => 'Passwort / Geheim';

  @override
  String get fieldTypeUrl => 'URL';

  @override
  String get fieldTypeTotp => 'TOTP-Schlüssel';

  @override
  String get fieldTypePasskey => 'Passkey';

  @override
  String get fieldTypeNote => 'Mehrzeilige Notiz';

  @override
  String get fieldLabelUsername => 'Benutzername / Konto';

  @override
  String get fieldLabelUsernameShort => 'Benutzername';

  @override
  String get fieldLabelEmail => 'E-Mail';

  @override
  String get fieldLabelEmailFull => 'E-Mail-Adresse';

  @override
  String get fieldLabelPhone => 'Telefon';

  @override
  String get fieldLabelPassword => 'Passwort';

  @override
  String get fieldLabelUrl => 'Webseite (URL)';

  @override
  String get fieldLabelTotp => 'Einmalcode (TOTP)';

  @override
  String get fieldLabelNote => 'Notizen';

  @override
  String get fieldLabelHolder => 'Karteninhaber';

  @override
  String get fieldLabelCardNumber => 'Kartennummer';

  @override
  String get fieldLabelCardExpiry => 'Gültig bis (MM/JJ)';

  @override
  String get fieldLabelCvv => 'Sicherheitscode (CVV)';

  @override
  String get fieldLabelCardPin => 'PIN';

  @override
  String get fieldLabelBank => 'Ausgebende Bank';

  @override
  String get fieldLabelBankName => 'Bankname';

  @override
  String get fieldLabelBankOwner => 'Kontoinhaber';

  @override
  String get fieldLabelAccountNo => 'Kontonummer';

  @override
  String get fieldLabelBranch => 'Filiale / Swift';

  @override
  String get fieldLabelBankPin => 'Online-Banking-PIN';

  @override
  String get fieldLabelReservedPhone => 'Hinterlegtes Telefon';

  @override
  String get fieldLabelFullName => 'Vollständiger Name';

  @override
  String get fieldLabelIdNumber => 'Ausweisnummer';

  @override
  String get fieldLabelContactPhone => 'Kontakttelefon';

  @override
  String get fieldLabelAddress => 'Adresse';

  @override
  String get fieldLabelBirthday => 'Geburtsdatum';

  @override
  String get fieldLabelSecureNoteContent => 'Verschlüsselter Inhalt';

  @override
  String get fieldLabelProduct => 'Softwarename';

  @override
  String get fieldLabelLicenseKey => 'Lizenzschlüssel';

  @override
  String get fieldLabelLicenseEmail => 'Lizenz-E-Mail';

  @override
  String get fieldLabelLicenseUrl => 'Website / Download-URL';

  @override
  String get fieldLabelExpiryDate => 'Ablaufdatum';

  @override
  String get fieldLabelSsid => 'Netzwerkname (SSID)';

  @override
  String get fieldLabelWifiPassword => 'WLAN-Passwort';

  @override
  String get fieldLabelWifiSecurity => 'Verschlüsselung';

  @override
  String get fieldLabelRouterUrl => 'Router-Admin-URL';

  @override
  String get fieldLabelAdminPassword => 'Admin-Passwort';

  @override
  String get fieldLabelPassportHolder => 'Inhabername';

  @override
  String get fieldLabelPassportNo => 'Reisepassnummer';

  @override
  String get fieldLabelCountry => 'Ausstellungsland / -region';

  @override
  String get fieldLabelIssuedAt => 'Ausstellungsdatum';

  @override
  String get fieldLabelPassportExpiry => 'Gültig bis (JJJJ-MM-TT)';

  @override
  String get fieldLabelRelatedUrl => 'Verknüpfte URL';

  @override
  String get fieldLabelHost => 'Host / IP';

  @override
  String get fieldLabelOs => 'Betriebssystem';

  @override
  String get fieldLabelLoginPassword => 'Anmeldepasswort';

  @override
  String get fieldLabelPort => 'Port / SSH';

  @override
  String get fieldLabelMiscAccount => 'ID / Konto';

  @override
  String get fieldLabelMiscSecret => 'Geheimer Wert';

  @override
  String get fieldLabelMiscUrl => 'Verknüpfter Link';

  @override
  String get fieldLabelPasskeyRpId => 'Website / Domain (RP ID)';

  @override
  String get fieldLabelPasskeyId => 'Passkey / Öffentlicher Schlüssel';

  @override
  String get fieldLabelPasskeyPrivateKey => 'Privater / Anmelde-Schlüssel';

  @override
  String get fieldLabelPasskeyRecovery => 'Wiederherstellungscode';

  @override
  String get strengthEnterPassword => 'Passwort eingeben';

  @override
  String strengthPrefix(String level) {
    return 'Stärke: $level';
  }

  @override
  String get strengthVeryWeak => 'Sehr schwach';

  @override
  String get strengthWeak => 'Schwach';

  @override
  String get strengthFair => 'Mittel';

  @override
  String get strengthStrong => 'Stark';

  @override
  String get strengthVeryStrong => 'Sehr stark';

  @override
  String get templatePickerTitle => 'Anmeldevorlage wählen';

  @override
  String get templatePickerSearchHint =>
      'Website oder URL suchen (z. B. Google, Steam)...';

  @override
  String get templatePickerEmpty => 'Keine passende Vorlage gefunden';

  @override
  String get templatePickerNotFound => 'Keine Standardvorlage gefunden';

  @override
  String templatePickerCreateNamed(String name) {
    return 'Benutzerdefiniert für „$name“ erstellen';
  }

  @override
  String get templatePickerCustomTitle => 'Benutzerdefinierte Anmeldung (leer)';

  @override
  String get templatePickerCustomSubtitle => 'Website und URL manuell eingeben';

  @override
  String get auditTitle => 'Sicherheitsaudit';

  @override
  String get auditGoodEmpty => 'Alles gut! Keine Risiken in dieser Kategorie';

  @override
  String get auditScoreTitle => 'Passwort-Gesundheit';

  @override
  String auditTotalChecked(int count) {
    return '$count Einträge mit Passwort geprüft';
  }

  @override
  String get auditCardWeakTitle => 'Schwache Passwörter';

  @override
  String get auditCardWeakSubtitle => 'Unter 10 Zeichen oder geringe Entropie';

  @override
  String get auditCardWeakGroup => 'Schwache Passwörter';

  @override
  String get auditCardReusedTitle => 'Wiederverwendete Passwörter';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count Gruppe(n) auf mehreren Websites genutzt';
  }

  @override
  String get auditCardReusedGroup => 'Wiederverwendete Passwörter';

  @override
  String get auditCardOldTitle => 'Alte Passwörter';

  @override
  String get auditCardOldSubtitle => 'Über 180 Tage unverändert';

  @override
  String get auditCardMissing2faTitle => '2FA nicht aktiviert';

  @override
  String get auditCardMissing2faSubtitle => 'Anmeldungen ohne TOTP-Schlüssel';

  @override
  String get auditCardMissing2faGroup => 'Anmeldungen ohne 2FA';

  @override
  String get auditCardExpiringTitle => 'Ablaufende Karten / Ausweise';

  @override
  String get auditCardExpiringSubtitle => 'Ablauf innerhalb von 60 Tagen';

  @override
  String get auditCardExpiringGroup => 'Bald ablaufende Karten & Ausweise';

  @override
  String get browseOpenMenuTooltip => 'Kategorien öffnen';

  @override
  String get pwdGenTitle => 'Passwort-Generator';

  @override
  String get pwdGenRegenerate => 'Neu generieren';

  @override
  String get pwdGenUseThis => 'Übernehmen';

  @override
  String get pwdGenCopy => 'Kopieren';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return 'Kopiert (wird in ${seconds}s geleert)';
  }

  @override
  String get pwdGenCopied => 'Passwort kopiert';

  @override
  String get pwdGenModeRandom => 'Zufallspasswort';

  @override
  String get pwdGenModePassphrase => 'Passphrase';

  @override
  String get pwdGenLengthLabel => 'Länge';

  @override
  String pwdGenLengthValue(int length) {
    return '$length Zeichen';
  }

  @override
  String get pwdGenUppercase => 'Großbuchstaben (A-Z)';

  @override
  String get pwdGenLowercase => 'Kleinbuchstaben (a-z)';

  @override
  String get pwdGenDigits => 'Ziffern (0-9)';

  @override
  String get pwdGenSymbols => 'Sonderzeichen (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous =>
      'Verwechselbare ausschließen (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => 'Wortanzahl';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count Wörter';
  }

  @override
  String get pwdGenSeparatorLabel => 'Trennzeichen';

  @override
  String get pwdGenSpace => 'Leerzeichen';

  @override
  String get pwdGenCapitalize => 'Großschreibung';

  @override
  String get pwdGenIncludeNumber => 'Zufallszahl anhängen';

  @override
  String get pwdGenWordlistHint =>
      'Wortliste: EFF 7.776 Wörter (~12,9 Bit/Wort)';

  @override
  String get totpScreenTitle => 'Einmalcodes (2FA)';

  @override
  String get totpImportTooltip => '2FA scannen / importieren';

  @override
  String get totpManualAddTooltip => 'Anmeldung mit TOTP manuell hinzufügen';

  @override
  String get totpEmptyHint =>
      'Noch keine TOTP-Einträge.\nQR-Code scannen, Screenshot auslesen oder otpauth://-Link einfügen.';

  @override
  String totpCopiedToast(String title) {
    return '2FA-Code für $title kopiert';
  }

  @override
  String get totpSheetTitle => '2FA-Code scannen / importieren';

  @override
  String get totpSheetCameraTitle => 'Mit Kamera scannen';

  @override
  String get totpSheetCameraSubtitle =>
      'Web-2FA-QR-Code oder Google-Authenticator-Export scannen';

  @override
  String get totpSheetClipboardTitle => 'Screenshot aus Zwischenablage';

  @override
  String get totpSheetClipboardSubtitle =>
      'Screenshot (Win+Shift+S) erstellen und hier tippen';

  @override
  String get totpSheetFileTitle => 'QR-Code aus Bilddatei lesen';

  @override
  String get totpSheetFileSubtitle => 'Unterstützt PNG, JPG, BMP, WebP';

  @override
  String get totpSheetManualTitle => 'otpauth://-Link oder Base32-Key einfügen';

  @override
  String get totpSheetManualSubtitle =>
      'Unterstützt auch Google-Authenticator-Migrationslinks';

  @override
  String get totpClipboardNoImage => 'Kein Bild in der Zwischenablage gefunden';

  @override
  String get totpClipboardNoQr => 'Kein QR-Code im Screenshot erkannt';

  @override
  String get totpPickImageTitle => 'Bild mit 2FA-QR-Code auswählen';

  @override
  String get totpFileNoQr => 'Kein QR-Code im ausgewählten Bild erkannt';

  @override
  String get totpManualDialogTitle => '2FA-Schlüssel oder QR-Link einfügen';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/..., otpauth-migration://... oder Base32';

  @override
  String get totpManualParseBtn => 'Analysieren';

  @override
  String get totpDefaultLoginTitle => '2FA-Anmeldung';

  @override
  String get totpInvalidData =>
      'Kein gültiger 2FA-QR-Code oder Migrationsdaten';

  @override
  String get totpHotpUnsupported =>
      'Zählerbasierte HOTP-Tokens werden nicht unterstützt (nur TOTP)';

  @override
  String get totpRecognizedTitle => '2FA-Code erkannt';

  @override
  String get totpUnspecifiedIssuer => 'Anbieter nicht angegeben';

  @override
  String get totpBindExistingBtn => 'Mit Eintrag verknüpfen';

  @override
  String get totpCreateNewBtn => 'Neue Anmeldung erstellen';

  @override
  String totpCreatedWith2fa(String title) {
    return '„$title“ mit 2FA erstellt';
  }

  @override
  String get totpNoBindableItems => 'Keine verknüpfbaren Einträge vorhanden';

  @override
  String get totpSelectBindTitle => 'Eintrag zum Verknüpfen wählen';

  @override
  String totpBoundToItem(String title) {
    return '2FA-Code mit „$title“ verknüpft';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Google Authenticator Sammelimport ($count)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return 'Hinweis: $count HOTP-Eintrag/Einträge übersprungen.';
  }

  @override
  String totpBatchImportBtn(int count) {
    return 'Auswahl importieren ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return '$count 2FA-Einträge importiert';
  }

  @override
  String get qrScannerTitle => '2FA-QR-Code scannen';

  @override
  String get qrFlashOffTooltip => 'Blitz aus';

  @override
  String get qrFlashOnTooltip => 'Blitz ein';

  @override
  String get qrGalleryBtn => 'Galerie';

  @override
  String get qrScannerHint =>
      '2FA- oder Migrations-QR-Code im Rahmen ausrichten';

  @override
  String webdavConfigTitle(String name) {
    return 'WebDAV-Sync · $name';
  }

  @override
  String get webdavConfigInfo =>
      'Alle Daten werden lokal mit AES-256-GCM verschlüsselt, bevor sie auf deinen WebDAV-Server hochgeladen werden.';

  @override
  String get webdavPresetJianguoyun => 'Jianguoyun-Vorlage';

  @override
  String get webdavPresetNextcloud => 'Nextcloud-Beispiel';

  @override
  String get webdavServerUrlLabel => 'WebDAV-Server-URL';

  @override
  String get webdavUsernameLabel => 'Benutzername / E-Mail';

  @override
  String get webdavPasswordLabel => 'App-Passwort / WebDAV-Passwort';

  @override
  String get webdavRemoteDirLabel => 'Remote-Verzeichnispfad';

  @override
  String get webdavAutoSyncTitle => 'Automatisch bei Änderungen syncen';

  @override
  String get webdavAutoSyncSubtitle =>
      'Nach Erstellen, Bearbeiten oder Löschen automatisch hochladen';

  @override
  String get webdavTestBtn => 'Verbindung testen';

  @override
  String get webdavTestSuccess => 'WebDAV-Verbindung erfolgreich!';

  @override
  String get webdavSaveAndSyncBtn => 'Speichern & jetzt syncen';

  @override
  String get webdavRequireUrlAndUser =>
      'Bitte WebDAV-Server-URL und Benutzername eingeben';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return 'Gespeichert & synchronisiert: $downloaded geladen, $uploaded hochgeladen';
  }

  @override
  String get webdavRestoreTitle => 'Tresor über WebDAV wiederherstellen';

  @override
  String get webdavRestoreScanBtn =>
      'Remote-Tresore suchen (.vpx / inkrementell)';

  @override
  String get webdavRestoreScanningBtn => 'Suche läuft...';

  @override
  String webdavRestoreFoundCount(int count) {
    return '$count Remote-Tresor(e) gefunden:';
  }

  @override
  String get webdavRestoreNoFiles =>
      'Keine .vpx-Dateien gefunden; Dateinamen unten eingeben';

  @override
  String get webdavRestoreManualIdLabel => 'Remote-Dateiname oder Tresor-ID';

  @override
  String get webdavRestoreManualIdHint => 'z. B. 6f1a2b3c-... oder tresor.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => 'Tresor-Master-Passwort';

  @override
  String get webdavRestoreMissingId =>
      'Remote-Tresor-ID auswählen oder eingeben';

  @override
  String get webdavRestoreMissingPwd =>
      'Master-Passwort zum Entschlüsseln eingeben';

  @override
  String get webdavRestoreAction => 'Abrufen & entsperren';

  @override
  String get webdavRestoreActionBusy => 'Wiederherstellen...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return '„$name“ von WebDAV wiederhergestellt und verknüpft';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return 'Tresor-ID existiert lokal bereits; als „$name“ importiert';
  }

  @override
  String get exportVerifyTitle => 'Identität für Export bestätigen';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return 'Tresor: $vaultName\nFormat: $formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return 'Sicherheitswarnung: $ext ist unverschlüsselter Klartext. Alle Passwörter und TOTP-Schlüssel sind lesbar. Sicher aufbewahren und nach Migration löschen!';
  }

  @override
  String get exportVerifyEncryptedDesc =>
      'Master-Passwort vor dem Export der verschlüsselten Sicherung erneut eingeben.';

  @override
  String get exportVerifyPwdLabel => 'Master-Passwort zum Fortfahren';

  @override
  String get exportVerifyPwdWrong => 'Falsches Master-Passwort';

  @override
  String get exportVerifyBtn => 'Prüfen & exportieren';

  @override
  String get exportVerifyingBtn => 'Prüfen...';

  @override
  String get exportFormatTitle => 'Passwörter exportieren — Format wählen';

  @override
  String exportFormatSubtitle(String name, int count) {
    return 'Tresor „$name“ enthält $count aktive(n) Eintrag/Einträge:';
  }

  @override
  String get exportBadgeEncrypted => 'Verschlüsselt';

  @override
  String get exportBadgePlaintext => 'Klartext';

  @override
  String get exportNextVerifyBtn => 'Weiter (Passwort prüfen)';

  @override
  String get exportLockedCancelled => 'Tresor gesperrt; Export abgebrochen';

  @override
  String exportDialogTitleEncrypted(String label) {
    return '$label exportieren';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return '$label exportieren (Klartext!)';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return '$label exportiert nach: $path';
  }

  @override
  String exportFailedToast(String error) {
    return 'Export fehlgeschlagen: $error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'VaultPass Verschlüsseltes Backup ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'VaultPass $label Export (Klartext)';
  }

  @override
  String get importPickTitle => 'Passwortdatei wählen (CSV / JSON / TXT)';

  @override
  String get importVpxRedirect =>
      'Dies ist ein verschlüsselter Tresor (.vpx). Nutze „Aus .vpx-Backup wiederherstellen“ auf dem Startbildschirm.';

  @override
  String importUnsupportedExt(Object ext) {
    return '.$ext kann nicht importiert werden. Bitte CSV, JSON oder TXT wählen.';
  }

  @override
  String get importTooLarge => 'Datei zu groß (über 50 MB)';

  @override
  String get importNoRecords => 'Keine importierbaren Passwortdaten gefunden';

  @override
  String importSuccessToast(int count, String format) {
    return '$count Einträge importiert (Format: $format)';
  }

  @override
  String importFailedToast(String error) {
    return 'Import fehlgeschlagen: $error';
  }

  @override
  String get totpLiveCodeLabel => 'Aktueller Einmalcode';

  @override
  String get totpInvalidConfigHint =>
      'Ungültige TOTP-Konfiguration; Schlüssel prüfen oder QR-Code erneut scannen';

  @override
  String get totpMultiMigrationHint =>
      'Mehrere Konten im Migrations-QR erkannt; Scan-Symbol rechts tippen zur Einzelauswahl oder über die TOTP-Ansicht gesammelt importieren';

  @override
  String get detailTotpSecretLabel => 'TOTP-Schlüsselkonfiguration';

  @override
  String get totpComputingPlaceholder => 'Wird berechnet...';

  @override
  String get settingsGroupDiagnostics => 'Diagnose & Feedback';

  @override
  String get settingsDiagnosticLoggingTitle =>
      'Lokale Diagnoseprotokollierung aktivieren';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      'Speichert Laufzeitfehler und Diagnoseereignisse in bereinigten Logdateien (ohne Passwörter, Schlüssel oder URLs)';

  @override
  String get settingsViewDiagnosticsTitle =>
      'Diagnoseprotokolle anzeigen & exportieren';

  @override
  String get settingsViewDiagnosticsSubtitle =>
      'Bereinigte Protokolle prüfen, als Datei exportieren oder Verlauf löschen';

  @override
  String get settingsGithubFeedbackTitle => 'Feedback direkt auf GitHub senden';

  @override
  String get settingsGithubFeedbackSubtitle =>
      'Bereinigte Protokolle und Systeminfos automatisch in ein GitHub-Issue übernehmen';

  @override
  String get menuHelpDiagnostics => 'Diagnoseprotokolle anzeigen';

  @override
  String get menuHelpFeedback => 'GitHub-Feedback senden...';

  @override
  String get diagLogViewerTitle => 'Diagnoseprotokolle';

  @override
  String get diagLogStatusEnabled => 'Protokollierung aktiviert';

  @override
  String get diagLogStatusDisabled =>
      'Protokollierung deaktiviert (nur Speicher)';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count Einträge · $size';
  }

  @override
  String get diagLogEmptyHint =>
      'Noch keine Diagnoseprotokolle vorhanden. Aktivieren Sie die Protokollierung und reproduzieren Sie das Problem.';

  @override
  String get diagCopyLogs => 'Protokolle kopieren';

  @override
  String get diagLogsCopiedToast =>
      'Bereinigte Diagnoseprotokolle in die Zwischenablage kopiert';

  @override
  String get diagExportLogs => 'Protokolle exportieren';

  @override
  String get diagExportLogsDialogTitle => 'Diagnoseprotokolle exportieren';

  @override
  String diagExportSuccessToast(String path) {
    return 'Diagnoseprotokolle exportiert nach $path';
  }

  @override
  String diagExportFailedToast(String error) {
    return 'Export der Diagnoseprotokolle fehlgeschlagen: $error';
  }

  @override
  String get diagClearLogs => 'Protokolle löschen';

  @override
  String get diagLogsClearedToast => 'Diagnoseprotokolle gelöscht';

  @override
  String get diagSubmitToGithub => 'An GitHub senden';

  @override
  String get feedbackGithubTitle => 'GitHub-Feedback senden';

  @override
  String get feedbackTypeBug => 'Fehlerbericht';

  @override
  String get feedbackTypeFeature => 'Funktionswunsch';

  @override
  String get feedbackTitleLabel => 'Titel (optional)';

  @override
  String get feedbackTitleHint =>
      'Kurze Zusammenfassung des Problems oder Vorschlags';

  @override
  String get feedbackDescLabel => 'Beschreibung / Schritte zur Reproduktion';

  @override
  String get feedbackDescHint =>
      'Beschreiben Sie das Problem, Reproduktionsschritte oder Ihren Vorschlag...';

  @override
  String get feedbackIncludeLogsTitle =>
      'Diagnoseprotokolle automatisch anhängen (bereinigt)';

  @override
  String get feedbackIncludeLogsSubtitle =>
      'Entfernt Passwörter, Schlüssel, TOTP, E-Mails, URLs und Benutzerpfade vor dem Anhängen';

  @override
  String get feedbackImportLogFile => 'Externe Logdatei importieren...';

  @override
  String get feedbackImportLogFileDialogTitle =>
      'Logdatei zum Importieren auswählen';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return '$name importiert ($lines Zeilen)';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return 'Logdatei konnte nicht gelesen werden: $error';
  }

  @override
  String get feedbackLoggingOffBanner =>
      'Die lokale Protokollierung ist aus und es sind keine Logs gepuffert. Bitte vor dem Reproduzieren aktivieren.';

  @override
  String get feedbackEnableLoggingNow => 'Jetzt aktivieren';

  @override
  String feedbackLogsLineCount(int lines) {
    return '$lines bereinigte Logzeilen werden angehängt';
  }

  @override
  String get feedbackNoLogsWillAttach =>
      'Keine Protokolle verfügbar; nur Umgebungsdaten werden angehängt';

  @override
  String get feedbackOpenGithubBtn => 'Importieren & GitHub öffnen';

  @override
  String get feedbackOpenedToast =>
      'GitHub-Feedbackseite geöffnet und vollständiger Bericht in die Zwischenablage kopiert';

  @override
  String get feedbackOpenedTruncatedToast =>
      'GitHub-Feedbackseite geöffnet (Logs in URL gekürzt; vollständiger Bericht in Zwischenablage kopiert)';

  @override
  String get feedbackLaunchFailedToast =>
      'Browser konnte nicht geöffnet werden. Vollständiger Bericht wurde für GitHub Issues in die Zwischenablage kopiert';

  @override
  String get editorVaultLockedError => 'Tresor ist gesperrt';

  @override
  String get editorDiscardTitle => 'Ungespeicherte Änderungen verwerfen?';

  @override
  String get editorDiscardMessage =>
      'Sie haben ungespeicherte Änderungen. Wenn Sie jetzt gehen, gehen diese verloren.';

  @override
  String get editorDiscardBtn => 'Verwerfen';

  @override
  String get settingsAutofillOpenFailed =>
      'Systemeinstellungen für Autofill konnten nicht geöffnet werden. Bitte aktivieren Sie VaultPass manuell in den Systemeinstellungen.';

  @override
  String importSkippedSuffix(Object count) {
    return ' ($count ungültige oder gelöschte Einträge übersprungen)';
  }

  @override
  String get feedbackLogTooLarge => 'Datei überschreitet das Limit von 5 MB';

  @override
  String get exportFormatVpxLabel => 'Verschlüsselte Sicherung (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Ende-zu-Ende-verschlüsselt mit Argon2id + AES-256-GCM und vollständiger Datentreue. Empfohlen für Backups und Gerätewechsel.';

  @override
  String get exportFormatJsonLabel => 'JSON-Datei (.json)';

  @override
  String get exportFormatJsonDesc =>
      'Strukturierter Klartext mit Kategorien, benutzerdefinierten Feldern, Tags und Favoriten.';

  @override
  String get exportFormatCsvLabel => 'CSV-Tabelle (.csv)';

  @override
  String get exportFormatCsvDesc =>
      'Standard-Klartexttabelle (UTF-8 mit BOM für Excel), kompatibel mit gängigen Passwort-Managern.';

  @override
  String get exportFormatTxtLabel => 'Klartext (.txt)';

  @override
  String get exportFormatTxtDesc =>
      'Lesbare Eintragsblöcke zur Prüfung, zum Drucken oder zum erneuten Import in VaultPass.';

  @override
  String get templateGroupTechAndCloud => 'Tech & Cloud';

  @override
  String get templateGroupSocial => 'Soziales';

  @override
  String get templateGroupShoppingAndPay => 'Shopping & Zahlen';

  @override
  String get templateGroupGaming => 'Gaming';

  @override
  String get templateGroupMedia => 'Medien';

  @override
  String get templateGroupDevAndWork => 'Entwicklung & Arbeit';

  @override
  String get pwdWarn1 =>
      'Aufeinanderfolgende Tastaturreihen sind leicht zu erraten';

  @override
  String get pwdWarn2 => 'Kurze Tastaturmuster sind leicht zu erraten';

  @override
  String get pwdWarn3 => 'Wiederholte Zeichen wie „aaa“ sind leicht zu knacken';

  @override
  String get pwdWarn4 => 'Wiederholte Muster sind kaum schwerer zu erraten';

  @override
  String get pwdWarn5 => 'Dies ist eines der 10 häufigsten Passwörter';

  @override
  String get pwdWarn6 => 'Dies ist eines der 100 häufigsten Passwörter';

  @override
  String get pwdWarn7 => 'Dies ist ein sehr häufiges Passwort';

  @override
  String get pwdWarn8 => 'Dies ähnelt einem häufig verwendeten Passwort';

  @override
  String get pwdWarn9 => 'Folgen wie „abc“ oder „1234“ sind leicht zu erraten';

  @override
  String get pwdWarn10 => 'Aktuelle Jahreszahlen sind leicht zu erraten';

  @override
  String get pwdWarn11 => 'Ein einzelnes geläufiges Wort ist leicht zu knacken';

  @override
  String get pwdWarn12 => 'Datumsangaben sind oft leicht zu erraten';

  @override
  String get pwdWarn13 => 'Vor- und Nachnamen allein sind leicht zu erraten';

  @override
  String get pwdWarn14 => 'Enthält einen häufigen Vor- oder Nachnamen';

  @override
  String get pwdWarn15 => 'Häufig verwendetes schwaches Passwort';

  @override
  String get pwdWarn16 =>
      'Enthält schwache Wortstämme, Tastaturpfade oder Jahreszahlen';

  @override
  String get settingsCheckUpdateTitle => 'Nach Updates suchen';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return 'Aktuelle Version v$version · GitHub Releases prüfen';
  }

  @override
  String get settingsCheckUpdateChecking => 'Suche nach Updates...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return 'Sie sind auf dem neuesten Stand (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return 'Neue Version v$version verfügbar. Tippen für Details und Download';
  }

  @override
  String get settingsCheckUpdateBadgeNew => 'Neu';

  @override
  String get settingsCheckUpdateActionRetry => 'Erneut versuchen';

  @override
  String get menuHelpCheckUpdate => 'Nach Updates suchen...';

  @override
  String get updateDialogTitle => 'Nach Updates suchen';

  @override
  String get updateDialogAvailableTitle => 'Update verfügbar';

  @override
  String get updateDialogUpToDateTitle => 'Auf dem neuesten Stand';

  @override
  String get updateDialogFailedTitle => 'Update-Prüfung fehlgeschlagen';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return 'Aktuell v$current → Neu v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return 'Veröffentlicht: $date';
  }

  @override
  String get updateDialogReleaseNotesLabel => 'Versionshinweise';

  @override
  String get updateDialogNoReleaseNotes =>
      'Keine Versionshinweise für diese Version vorhanden.';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return 'Herunterladen ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => 'GitHub Releases öffnen';

  @override
  String get updateDialogRecheckBtn => 'Erneut prüfen';

  @override
  String updateUpToDateToast(String version) {
    return 'Sie nutzen bereits die neueste Version (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast =>
      'Browser konnte nicht geöffnet werden. Download-Link kopiert';

  @override
  String get updateErrorNetwork =>
      'Netzwerkfehler: GitHub-Update-Dienst nicht erreichbar';

  @override
  String get updateErrorTimeout =>
      'Zeitüberschreitung bei der Update-Prüfung. Bitte später erneut versuchen';

  @override
  String get updateErrorRateLimited =>
      'GitHub-API-Limit erreicht. Bitte später erneut versuchen';

  @override
  String get updateErrorNoRelease =>
      'Noch keine veröffentlichte Version gefunden';

  @override
  String updateErrorHttp(int code) {
    return 'Update-Dienst meldete einen Fehler (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse =>
      'Update-Informationen konnten nicht gelesen werden';
}
