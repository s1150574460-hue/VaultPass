// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => 'Annuler';

  @override
  String get actionConfirm => 'OK';

  @override
  String get actionSave => 'Enregistrer';

  @override
  String get actionSaving => 'Enregistrement...';

  @override
  String get actionClose => 'Fermer';

  @override
  String get actionDelete => 'Supprimer';

  @override
  String get actionCreate => 'Créer';

  @override
  String get actionEdit => 'Modifier';

  @override
  String get actionCopy => 'Copier';

  @override
  String get actionGotIt => 'Compris';

  @override
  String get actionNewItem => 'Nouvel élément';

  @override
  String get actionFill => 'Remplir';

  @override
  String get actionSearch => 'Rechercher';

  @override
  String get actionAll => 'Tout';

  @override
  String get actionPopular => 'Populaires';

  @override
  String get actionClear => 'Vider';

  @override
  String get trayShowMainWindow => 'Ouvrir la fenêtre principale VaultPass';

  @override
  String get trayFloatingAssistant => 'Assistant flottant (Ctrl+Alt+V)';

  @override
  String get trayLockNow => 'Verrouiller le coffre';

  @override
  String get trayExitApp => 'Quitter VaultPass';

  @override
  String get browserPairingTitle => 'Jumelage sécurisé d\'extension';

  @override
  String browserPairingClient(String clientName) {
    return 'Client : $clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return 'Origine : $origin';
  }

  @override
  String get browserPairingInstruction =>
      'Saisissez le code à 6 chiffres suivant dans la fenêtre de l\'extension pour finaliser l\'échange de clés X25519 :';

  @override
  String browserPairingAttempts(int attempts) {
    return 'Tentatives restantes : $attempts (valable 2 minutes)';
  }

  @override
  String get browserPairingReject => 'Refuser / Annuler';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get settingsTitleSync => 'Paramètres et synchro';

  @override
  String get settingsCloseTooltip => 'Fermer les paramètres';

  @override
  String get settingsSectionSecurity => 'Sécurité et saisie auto';

  @override
  String get settingsSectionVaults => 'Gestion des coffres';

  @override
  String get settingsSectionBrowserIpc => 'Extension navigateur et IPC';

  @override
  String get settingsSectionBackup => 'Sauvegarde et migration';

  @override
  String get settingsSectionAppearance => 'Apparence et à propos';

  @override
  String get settingsSwitchOn => 'Activé';

  @override
  String get settingsSwitchOff => 'Désactivé';

  @override
  String get settingsGroupDesktopRuntime => 'Bureau et exécution';

  @override
  String get settingsGroupSecurityLock => 'Sécurité et verrouillage';

  @override
  String get settingsGroupAppearanceTools => 'Apparence et outils';

  @override
  String get settingsGroupAbout => 'À propos';

  @override
  String get settingsAndroidAutofillTitle =>
      'Service de saisie automatique Android';

  @override
  String get settingsAndroidAutofillEnabled => 'Activé';

  @override
  String get settingsAndroidAutofillDisabled =>
      'Désactivé (appuyer pour ouvrir les réglages)';

  @override
  String get settingsAndroidAutofillRefresh => 'Actualiser';

  @override
  String get settingsAndroidAutofillGoEnable => 'Activer';

  @override
  String get settingsLaunchAtStartup => 'Lancer au démarrage';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      'Démarrer VaultPass réduit dans la zone de notification à l\'ouverture de Windows';

  @override
  String get settingsLaunchAtStartupFailed =>
      'Échec de l\'activation du lancement au démarrage. Vérifiez vos droits ou antivirus.';

  @override
  String get settingsMinimizeToTray =>
      'Réduire dans la barre des tâches à la fermeture';

  @override
  String get settingsMinimizeToTraySubtitle =>
      'Rester actif en arrière-plan ; rouvrir via l\'icône ou Ctrl+Alt+V';

  @override
  String get settingsGlobalHotkey =>
      'Raccourci global de l\'assistant (Ctrl+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      'Appuyez sur Ctrl+Alt+V partout pour rechercher et copier identifiants, mots de passe et 2FA';

  @override
  String get settingsGlobalHotkeyFailed =>
      'Échec de l\'enregistrement de Ctrl+Alt+V (peut-être déjà utilisé)';

  @override
  String get settingsOpenFloatingAssistant => 'Ouvrir l\'assistant flottant';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      'Mode fenêtre compacte au premier plan (Échap pour masquer)';

  @override
  String get settingsLockOnSystemLock =>
      'Verrouiller au verrouillage ou mise en veille';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      'Verrouille aussitôt lors de Win+L, changement de bureau ou mise en veille';

  @override
  String get settingsFlagSecureAndroid => 'Bloquer captures et aperçu récent';

  @override
  String get settingsFlagSecureWindows =>
      'Protection contre la capture d\'écran';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      'Active Android FLAG_SECURE pour protéger les écrans sensibles';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      'Empêche la capture de fenêtre Windows (désactiver pour bureau à distance)';

  @override
  String get settingsRequireMasterOnStart => 'Mot de passe maître au démarrage';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      'Désactiver PIN/biométrie au lancement (toujours exigé après redémarrage du PC)';

  @override
  String get settingsAutoLockTitle => 'Verrouillage automatique';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes min';
  }

  @override
  String get settingsNever => 'Jamais';

  @override
  String get settingsClipboardClearTitle => 'Effacement du presse-papiers';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds s';
  }

  @override
  String settingsCurrentVault(String name) {
    return 'Coffre actuel ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return 'Tous les coffres ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle =>
      'Déverrouillage rapide Windows Hello (avec PIN)';

  @override
  String get settingsBiometricMobileTitle =>
      'Empreinte / Reconnaissance faciale';

  @override
  String get settingsBackingDisabledAndroid =>
      'Lier la clé via Keystore + biométrie (mot de passe maître après redémarrage)';

  @override
  String get settingsBackingDisabledDesktop =>
      'Sceller via TPM / CNG non exportable (mot de passe maître après redémarrage)';

  @override
  String get settingsBackingStrongbox =>
      'Puce de sécurité StrongBox (mot de passe maître après redémarrage)';

  @override
  String get settingsBackingTee =>
      'Trousseau matériel Android TEE (mot de passe maître après redémarrage)';

  @override
  String get settingsBackingTpmCng =>
      'Matériel Windows TPM 2.0 (mot de passe maître après redémarrage)';

  @override
  String get settingsBackingSoftwareCng =>
      'Clé CNG non exportable Windows (sans TPM ; mot de passe maître après redémarrage)';

  @override
  String get settingsBackingLegacy =>
      'Mode hérité (désactiver puis réactiver pour passer au chiffrement matériel)';

  @override
  String get settingsBackingDefault =>
      'Le mot de passe maître est toujours requis après redémarrage';

  @override
  String get settingsQuickPinTitle => 'Déverrouillage par code PIN';

  @override
  String get settingsQuickPinEnabledSubtitle =>
      'Activé (déverrouillage direct par PIN après verrouillage auto)';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      'Définir un PIN de 4 à 16 caractères pour déverrouiller sans boîte de dialogue système';

  @override
  String get settingsQuickPinDisabledToast => 'Code PIN rapide désactivé';

  @override
  String get settingsQuickPinChange => 'Modifier le PIN rapide';

  @override
  String get settingsQuickPinSetupTitle => 'Configurer le PIN rapide';

  @override
  String get settingsQuickPinChangeTitle => 'Modifier le PIN rapide';

  @override
  String get settingsQuickPinInputLabel => 'Nouveau PIN (4–16 caractères)';

  @override
  String get settingsQuickPinConfirmLabel => 'Confirmer le PIN';

  @override
  String get settingsQuickPinLengthError =>
      'Le PIN doit contenir 4 à 16 caractères non vides';

  @override
  String get settingsQuickPinMismatchError =>
      'Les codes PIN ne correspondent pas';

  @override
  String get settingsQuickPinSavedToast => 'PIN rapide enregistré';

  @override
  String get settingsChangeMasterPassword => 'Modifier le mot de passe maître';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return 'Modifier le mot de passe de « $name »';
  }

  @override
  String get settingsCurrentMasterPassword => 'Mot de passe maître actuel';

  @override
  String get settingsNewMasterPassword =>
      'Nouveau mot de passe maître (8 car. min.)';

  @override
  String get settingsConfirmNewMasterPassword =>
      'Confirmer le nouveau mot de passe';

  @override
  String get settingsConfirmChange => 'Mettre à jour';

  @override
  String get settingsNewPasswordMismatchError =>
      'Le mot de passe doit comporter au moins 8 caractères et correspondre';

  @override
  String get settingsMasterPasswordUpdated => 'Mot de passe maître mis à jour';

  @override
  String get settingsWebDavConfig => 'Synchronisation cloud WebDAV';

  @override
  String get settingsWebDavNeverSynced => 'Jamais synchronisé';

  @override
  String settingsWebDavLastSynced(String time) {
    return 'Dernière synchro : $time';
  }

  @override
  String get settingsSyncNow => 'Synchroniser ce coffre maintenant';

  @override
  String get settingsSyncIncrementalDone => 'Synchro incrémentale terminée';

  @override
  String get settingsSyncDone => 'Synchronisation terminée';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return ', pièces jointes ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix : $downloaded téléchargé(s), $uploaded envoyé(s)$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return 'Échec de synchronisation : $error';
  }

  @override
  String get settingsCreateVaultMulti =>
      'Créer un nouveau coffre (multi-coffres)';

  @override
  String get settingsCreateVaultTitle => 'Nouveau coffre';

  @override
  String get settingsCreateVaultNameHint => 'Nom (ex. Travail, Famille)';

  @override
  String get settingsMasterPwdMin8 => 'Mot de passe maître (8 car. min.)';

  @override
  String get settingsMasterPwdMin8Error =>
      'Le mot de passe maître doit comporter au moins 8 caractères';

  @override
  String get settingsRestoreFromWebDav =>
      'Découvrir et restaurer depuis WebDAV';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return 'Déverrouillé ($count éléments)';
  }

  @override
  String get settingsVaultLockedStatus => 'Verrouillé';

  @override
  String get settingsVaultUnlockTooltip => 'Déverrouiller le coffre';

  @override
  String get settingsVaultSetPrimaryTooltip => 'Définir comme vue principale';

  @override
  String get settingsVaultRenameTooltip => 'Renommer';

  @override
  String get settingsVaultDeleteTooltip => 'Supprimer le coffre';

  @override
  String get settingsRenameVaultTitle => 'Renommer le coffre';

  @override
  String get settingsRenameVaultLabel => 'Nouveau nom du coffre';

  @override
  String get settingsVaultNameEmptyError =>
      'Le nom du coffre ne peut pas être vide';

  @override
  String settingsVaultRenamedToast(String name) {
    return 'Renommé en « $name »';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return 'Supprimer le coffre « $name »';
  }

  @override
  String get settingsDeleteVaultWarning =>
      'Cette action supprime définitivement le coffre local et ses identifiants biométriques/WebDAV sur cet appareil (les copies cloud WebDAV restent intactes).';

  @override
  String get settingsDeleteVaultEnterPwd =>
      'Saisissez le mot de passe maître pour confirmer';

  @override
  String get settingsDeleteVaultEnterPwdRequired =>
      'Veuillez saisir le mot de passe maître';

  @override
  String get settingsDeleteVaultVerifyFailed =>
      'Échec de vérification du mot de passe maître';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return 'Tapez « $name » pour confirmer';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return 'Saisissez exactement « $name »';
  }

  @override
  String get settingsDeleteVaultVerifying => 'Vérification...';

  @override
  String get settingsDeleteVaultConfirm => 'Confirmer la suppression';

  @override
  String settingsVaultDeletedToast(String name) {
    return 'Coffre « $name » supprimé';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle => 'Configurer l\'IPC Chrome / Edge / Firefox';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM prêt';

  @override
  String get settingsNmhMissing =>
      'vaultpass-nmh.exe introuvable (compilez avant d\'enregistrer)';

  @override
  String get settingsNmhButton => 'Enregistrer l\'hôte';

  @override
  String get settingsNmhDialogTitle => 'Enregistrer le Native Messaging Host';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox (vaultpass@vaultpass.app) est enregistré automatiquement.\n• Pour Chrome / Edge, chargez browser_extension puis collez l\'ID à 32 lettres ci-dessous (séparés par des virgules).';

  @override
  String get settingsNmhDialogFieldLabel =>
      'ID d\'extension Chrome / Edge (32 lettres, optionnel)';

  @override
  String get settingsNmhDialogFieldHint =>
      'ex. abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => 'Enregistrer la configuration';

  @override
  String get settingsPairedBrowsersGroup => 'Navigateurs jumelés';

  @override
  String get settingsNoPairedBrowsers => 'Aucun navigateur jumelé';

  @override
  String get settingsNoPairedBrowsersSubtitle =>
      'La connexion depuis l\'extension affichera un code à 6 chiffres';

  @override
  String get settingsRevokeAuth => 'Révoquer';

  @override
  String get settingsImportExportGroup => 'Importer et exporter';

  @override
  String get settingsImportPasswords =>
      'Importer des mots de passe (CSV / JSON / TXT)';

  @override
  String get settingsImportPasswordsSubtitle =>
      'Compatible Enpass, Chrome, Bitwarden et VaultPass';

  @override
  String get settingsExportPasswords =>
      'Exporter les mots de passe (choisir le format)';

  @override
  String get settingsExportPasswordsSubtitle =>
      'Sauvegarde chiffrée .vpx et .json / .csv / .txt (mot de passe maître requis)';

  @override
  String get settingsThemeTitle => 'Thème';

  @override
  String get settingsThemeSystem => 'Suivre le système';

  @override
  String get settingsThemeLight => 'Clair';

  @override
  String get settingsThemeDark => 'Sombre';

  @override
  String get settingsAccentTitle => 'Couleur d’accentuation';

  @override
  String get settingsAccentBlue => 'Bleu Vault';

  @override
  String get settingsAccentIndigo => 'Indigo';

  @override
  String get settingsAccentEmerald => 'Émeraude';

  @override
  String get settingsAccentTeal => 'Sarcelle';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get settingsLanguageSubtitle =>
      'Changer immédiatement la langue d\'affichage';

  @override
  String get languageFollowSystem => 'Suivre le système';

  @override
  String get settingsPasswordGeneratorTitle => 'Générateur de mots de passe';

  @override
  String get settingsPasswordGeneratorSubtitle =>
      'Générer des mots de passe et phrases secrètes robustes';

  @override
  String get settingsAboutTitle => 'VaultPass Gestionnaire de mots de passe';

  @override
  String get settingsAboutEngineNative =>
      'Moteur cryptographique natif Rust (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart =>
      'Moteur cryptographique compatible Dart';

  @override
  String get categoryLogin => 'Connexion';

  @override
  String get categoryCreditCard => 'Carte bancaire';

  @override
  String get categoryIdentity => 'Identité';

  @override
  String get categorySecureNote => 'Note sécurisée';

  @override
  String get categoryPassword => 'Mot de passe';

  @override
  String get categoryBankAccount => 'Finances';

  @override
  String get categoryLicense => 'Licence';

  @override
  String get categoryPassport => 'Voyage / Passeport';

  @override
  String get categoryComputer => 'Ordinateur';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get categoryMisc => 'Divers';

  @override
  String get categoryPasskey => 'Clé d\'accès';

  @override
  String get auditStrongLabel => 'Fort';

  @override
  String get auditStrongDesc =>
      'Mots de passe robustes sans réutilisation ni ancienneté';

  @override
  String get auditBreachedLabel => 'Compromis';

  @override
  String get auditBreachedDesc =>
      'Mots de passe trouvés dans des fuites publiques';

  @override
  String get auditWeakLabel => 'Faible';

  @override
  String get auditWeakDesc => 'Moins de 10 caractères ou entropie insuffisante';

  @override
  String get auditSimilarLabel => 'Similaire';

  @override
  String get auditSimilarDesc => 'Mots de passe dupliqués ou très proches';

  @override
  String get auditOldLabel => 'Ancien';

  @override
  String get auditOldDesc => 'Inchangé depuis plus de 180 jours';

  @override
  String get auditMissing2faLabel => 'Sans 2FA';

  @override
  String get auditMissing2faDesc => 'Connexions sans code TOTP associé';

  @override
  String get auditExpiringLabel => 'Expire bientôt';

  @override
  String get auditExpiringDesc =>
      'Cartes ou pièces expirées ou expirant sous 60 jours';

  @override
  String get sortTitle => 'Titre';

  @override
  String get sortChineseFirstChar => 'Premier caractère chinois';

  @override
  String get sortUpdatedAt => 'Date de modification';

  @override
  String get sortCreatedAt => 'Date de création';

  @override
  String get browseAllItems => 'Tous les éléments';

  @override
  String get browseFavorites => 'Favoris';

  @override
  String get browseCategory => 'Catégorie';

  @override
  String get browseAudit => 'Audit de sécurité';

  @override
  String get sidebarOther => 'Autre';

  @override
  String get sidebarTotp => 'Codes à usage unique';

  @override
  String get sidebarAttachments => 'Pièces jointes';

  @override
  String get sidebarArchived => 'Archivés';

  @override
  String get sidebarTrash => 'Corbeille';

  @override
  String get sidebarHome => 'Accueil';

  @override
  String get sidebarCategories => 'Catégories';

  @override
  String get sidebarTags => 'Étiquettes';

  @override
  String get sidebarNoTags => 'Aucune étiquette';

  @override
  String get sidebarAudit => 'Audit';

  @override
  String get sidebarSwitchVaultTooltip => 'Changer ou déverrouiller un coffre';

  @override
  String get sidebarAllUnlockedVaults => 'Tous les coffres déverrouillés';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name (Verrouillé)';
  }

  @override
  String get sidebarNewVault => 'Nouveau coffre';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return 'Tous déverrouillés ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => 'Coffre principal';

  @override
  String get sidebarLocalOffline => 'Hors ligne';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return 'Déverrouiller « $name »';
  }

  @override
  String get sidebarPinWrong => 'Code PIN incorrect';

  @override
  String get sidebarMasterWrong => 'Mot de passe maître incorrect';

  @override
  String get sidebarQuickUnlockFailed => 'Échec du déverrouillage rapide';

  @override
  String get sidebarSwitchToMaster => 'Utiliser le mot de passe maître';

  @override
  String get sidebarSwitchToPin => 'Utiliser le PIN rapide';

  @override
  String get sidebarUnlockWithWindowsHello =>
      'Déverrouiller avec Windows Hello';

  @override
  String get sidebarUnlockWithBiometric => 'Déverrouillage biométrique';

  @override
  String get sidebarUnlocking => 'Déverrouillage...';

  @override
  String get sidebarUnlock => 'Déverrouiller';

  @override
  String get labelPinCode => 'Code PIN';

  @override
  String get labelMasterPassword => 'Mot de passe maître';

  @override
  String get tooltipShowContent => 'Afficher';

  @override
  String get tooltipHideContent => 'Masquer';

  @override
  String get unlockUseMasterPassword => 'Déverrouiller par mot de passe';

  @override
  String get unlockUsePin => 'Déverrouiller par PIN';

  @override
  String get unlockWithWindowsHello => 'Déverrouiller avec Windows Hello';

  @override
  String get unlockWithFingerprintOrFace => 'Empreinte / Visage';

  @override
  String get unlockBiometricGeneric => 'Déverrouillage biométrique';

  @override
  String get unlockRestoreFromWebDav => 'Restaurer un autre coffre via WebDAV';

  @override
  String unlockPendingAutofillBanner(String target) {
    return 'Saisie automatique pour $target';
  }

  @override
  String get unlockSwitchVaultTooltip => 'Changer de coffre';

  @override
  String get unlockBlockLoadingSettings =>
      'Chargement des paramètres de sécurité...';

  @override
  String get unlockBlockOsRebooted =>
      'Redémarrage système détecté. Saisissez le mot de passe maître.';

  @override
  String get unlockBlockAppRestarted =>
      'Saisissez le mot de passe maître après le redémarrage de l\'app.';

  @override
  String get onboardingDefaultVaultName => 'Coffre personnel';

  @override
  String get onboardingSubtitle =>
      'Hors ligne d\'abord · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro =>
      'Vos mots de passe sont chiffrés localement sans serveur central. Définissez un mot de passe maître (irrécupérable en cas d\'oubli).';

  @override
  String get onboardingVaultNameLabel => 'Nom du coffre';

  @override
  String get onboardingMasterPwdLabel => 'Mot de passe maître';

  @override
  String get onboardingConfirmPwdLabel => 'Confirmer le mot de passe maître';

  @override
  String get onboardingPwdTooShort =>
      'Le mot de passe maître doit contenir au moins 8 caractères';

  @override
  String get onboardingPwdMismatch => 'Les mots de passe ne correspondent pas';

  @override
  String get onboardingEnableWinHello => 'Activer Windows Hello (optionnel)';

  @override
  String get onboardingEnableBiometric =>
      'Activer le déverrouillage biométrique';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      'Peut autoriser le PIN système ; mot de passe maître exigé après redémarrage';

  @override
  String get onboardingEnableBiometricSubtitle =>
      'Stocke la clé dans le matériel sécurisé du système (mot de passe maître après redémarrage)';

  @override
  String get onboardingCreatingBtn => 'Dérivation de la clé...';

  @override
  String get onboardingCreateBtn => 'Créer le coffre et démarrer';

  @override
  String get onboardingRestoreVpxBtn => 'Restaurer depuis une sauvegarde .vpx';

  @override
  String get onboardingRestoreWebDavBtn => 'Restaurer depuis le cloud WebDAV';

  @override
  String get onboardingPickVpxTitle =>
      'Sélectionner une sauvegarde chiffrée .vpx';

  @override
  String get onboardingBackupPwdDialogTitle =>
      'Mot de passe maître de la sauvegarde';

  @override
  String get onboardingBackupPwdHint =>
      'Saisissez le mot de passe maître de ce coffre .vpx';

  @override
  String get onboardingRestoreAction => 'Restaurer';

  @override
  String onboardingRestoreFailed(String error) {
    return 'Échec de restauration : $error';
  }

  @override
  String get menuFile => 'Fichier';

  @override
  String get menuFileNewVault => 'Nouveau coffre...';

  @override
  String get menuFileImport =>
      'Importer des mots de passe (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => 'Exporter les mots de passe...';

  @override
  String get menuFileLockNow => 'Verrouiller maintenant';

  @override
  String get menuView => 'Affichage';

  @override
  String get menuViewLight => 'Mode clair';

  @override
  String get menuViewDark => 'Mode sombre';

  @override
  String get menuViewSystemTheme => 'Thème du système';

  @override
  String get menuViewSortTitle => 'Trier par titre';

  @override
  String get menuViewSortChinese => 'Trier par caractère chinois';

  @override
  String get menuViewSortUpdated => 'Trier par date de modification';

  @override
  String get menuViewSortCreated => 'Trier par date de création';

  @override
  String get menuViewShowItemCount => 'Afficher le nombre d\'éléments';

  @override
  String get menuViewHideSensitive => 'Masquer les données sensibles';

  @override
  String get menuViewCategories => 'Catégories';

  @override
  String get menuViewTags => 'Étiquettes';

  @override
  String get menuViewAuditInSidebar => 'Audit dans la barre latérale';

  @override
  String get menuViewShowOldPasswords => 'Afficher les anciens mots de passe';

  @override
  String get menuViewOthers => 'Autres';

  @override
  String get menuViewPrevGroup => 'Groupe précédent';

  @override
  String get menuViewNextGroup => 'Groupe suivant';

  @override
  String get menuItem => 'Élément';

  @override
  String get menuItemDuplicate => 'Dupliquer';

  @override
  String get menuItemArchive => 'Archiver';

  @override
  String get menuItemUnarchive => 'Désarchiver';

  @override
  String get menuItemTrash => 'Mettre à la corbeille';

  @override
  String get menuItemCopyUsername => 'Copier le nom d\'utilisateur';

  @override
  String get menuItemCopyEmail => 'Copier l\'e-mail';

  @override
  String get menuItemCopyPassword => 'Copier le mot de passe';

  @override
  String get menuItemShowPassword => 'Afficher le mot de passe';

  @override
  String get menuItemHidePassword => 'Masquer le mot de passe';

  @override
  String get menuItemCopyUrl => 'Copier l\'URL';

  @override
  String get menuItemCopyOtp => 'Copier l\'OTP';

  @override
  String get menuItemLaunchUrl => 'Ouvrir l\'URL';

  @override
  String get menuItemChangeCategory => 'Changer de catégorie';

  @override
  String get menuItemAddToVault => 'Ajouter au coffre';

  @override
  String get menuTools => 'Outils';

  @override
  String get menuToolsBreachCheck => 'Vérification des fuites (k-anonymat)';

  @override
  String get menuHelp => 'Aide';

  @override
  String get menuHelpAbout => 'À propos de VaultPass';

  @override
  String get homeCreateVaultHint => 'Nom du coffre (ex. Travail)';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• Gestionnaire de mots de passe local multiplateforme (Argon2id + AES-256-GCM · $engine)\n• Isolation multi-coffres, TOTP 2FA, $templateCount modèles de connexion, synchro WebDAV E2EE et contrôle k-anonyme de fuites.';
  }

  @override
  String get homeAboutEngineNative => 'Moteur cryptographique natif Rust';

  @override
  String get homeAboutEngineDart => 'Moteur cryptographique compatible Dart';

  @override
  String get homeSaveCredUnknownApp => 'Application inconnue';

  @override
  String get homeSaveCredUpdateTitle => 'Mettre à jour ou enregistrer';

  @override
  String get homeSaveCredNewTitle => 'Enregistrer dans VaultPass';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return ' (Compte : $username)';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return 'Identifiants détectés depuis « $target »$account.\n\nL\'élément « $existingTitle » existe déjà. Mettre à jour ou créer un nouvel élément ?';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return 'Identifiants détectés depuis « $target »$account.\n\nEnregistrer dans le coffre actuel ?';
  }

  @override
  String get homeSaveCredIgnore => 'Ignorer';

  @override
  String get homeSaveCredSaveNew => 'Enregistrer comme nouveau';

  @override
  String get homeSaveCredUpdateBtn => 'Mettre à jour';

  @override
  String get homeSaveCredSaveBtn => 'Enregistrer';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return 'Mot de passe mis à jour pour « $title »';
  }

  @override
  String get homeToolbarGeneratePwd => 'Générer';

  @override
  String get homeToolbarLockTooltip => 'Verrouiller';

  @override
  String get homeToolbarNavTooltip => 'Ouvrir le menu';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return 'Catégorie de « $title » changée en « $category »';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count éléments';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return '« $title » ajouté au coffre « $vaultName »';
  }

  @override
  String homeDuplicatedToast(String title) {
    return '« $title » dupliqué';
  }

  @override
  String homeUnarchivedToast(String title) {
    return '« $title » désarchivé';
  }

  @override
  String homeArchivedToast(String title) {
    return '« $title » archivé';
  }

  @override
  String homeTrashedToast(String title) {
    return '« $title » placé dans la corbeille';
  }

  @override
  String get homeInvalidUrlToast => 'Impossible d\'ouvrir une URL invalide';

  @override
  String get homeTabItems => 'Éléments';

  @override
  String get homeTabTotp => 'Codes 2FA';

  @override
  String homeClipboardBanner(int seconds) {
    return 'Presse-papiers effacé dans ${seconds}s';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return '« $label » copié (effacement dans ${seconds}s)';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return '« $label » copié';
  }

  @override
  String get dashboardBadge => 'VaultPass Chiffrement Local';

  @override
  String get dashboardSecurityScore => 'Score de sécurité';

  @override
  String get dashboardScoreExcellent => 'Optimal';

  @override
  String get dashboardScoreGood => 'Bon';

  @override
  String get dashboardScoreFair => 'Moyen';

  @override
  String get dashboardScoreLow => 'Faible';

  @override
  String get dashboardScoreExplainLink => 'Que signifie ce score ?';

  @override
  String get dashboardScoreDialogTitle => 'Calcul du score de sécurité';

  @override
  String get dashboardScoreDialogBody =>
      'Le score reflète la sécurité globale de tous vos mots de passe actifs :\n\n• Les mots de passe faibles, réutilisés, vieux de plus de 180 jours ou sans 2FA font baisser le score.\n• Touchez « Compromis » pour vérifier en ligne via HaveIBeenPwned (seuls les 5 premiers caractères du hash SHA-1 sont envoyés).';

  @override
  String get dashboardTotalItems => 'Total des éléments';

  @override
  String dashboardBreachCheckedAt(String time) {
    return 'Vérification : $time';
  }

  @override
  String get dashboardCardSuffix => 'éléments';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return 'Analyse $completed/$total';
  }

  @override
  String get dashboardChecking => 'Analyse...';

  @override
  String get dashboardCheckOnline => 'Vérifier';

  @override
  String get dashboardRecheck => 'Revérifier';

  @override
  String get dashboardStrongDialogTitle => 'Éléments robustes';

  @override
  String get dashboardBreachedDialogTitle => 'Éléments compromis (k-anonymat)';

  @override
  String get dashboardBreachedDialogPrivacy =>
      'Confidentialité : Seuls les 5 premiers caractères hex du hash SHA-1 sont envoyés.';

  @override
  String dashboardLastCheckTime(String time) {
    return 'Dernière vérification : $time';
  }

  @override
  String get dashboardWeakDialogTitle => 'Mots de passe faibles';

  @override
  String get dashboardSimilarDialogTitle =>
      'Mots de passe similaires / réutilisés';

  @override
  String get dashboardMissing2faDialogTitle => '2FA manquant';

  @override
  String get dashboardOldDialogTitle => 'Anciens mots de passe';

  @override
  String get dashboardExpiringDialogTitle =>
      'Cartes et pièces expirant bientôt';

  @override
  String get dashboardTotpCardLabel => 'Codes 2FA';

  @override
  String get dashboardTotpDialogTitle => 'TOTP 2FA activé';

  @override
  String get dashboardTotpDialogBody =>
      'Éléments liés à des secrets TOTP RFC 6238 ; touchez pour afficher les codes en direct.';

  @override
  String get listEmptyTrashTitle => 'Vider la corbeille ?';

  @override
  String get listEmptyTrashBody =>
      'Tous les éléments de la corbeille seront supprimés définitivement.';

  @override
  String get listEmptyTrashConfirm => 'Supprimer définitivement';

  @override
  String listAutofillBanner(String target) {
    return 'Saisie auto : $target';
  }

  @override
  String get listSortTooltip => 'Changer le tri';

  @override
  String get listSortPrefix => 'Trier par : ';

  @override
  String get listEmptyTrashState => 'La corbeille est vide';

  @override
  String get listEmptyArchivedState => 'Aucun élément archivé';

  @override
  String get listEmptyAttachmentsState => 'Aucun élément avec pièce jointe';

  @override
  String get listEmptyPasskeyState => 'Aucune clé d\'accès';

  @override
  String get listEmptyTotpState => 'Aucun élément avec code à usage unique';

  @override
  String get listEmptyGenericState => 'Aucun élément correspondant';

  @override
  String itemAttachmentCount(int count) {
    return '$count pièce(s) jointe(s)';
  }

  @override
  String get listCopyPasswordTooltip => 'Copier le mot de passe';

  @override
  String get listCopiedPasswordToast => 'Mot de passe copié';

  @override
  String get detailPreviewCopyContent => 'Copier le contenu';

  @override
  String detailPreviewFailed(String error) {
    return 'Échec de l\'aperçu : $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return 'Exporter la pièce jointe « $fileName »';
  }

  @override
  String detailExportAttDone(String path) {
    return 'Déchiffré et exporté vers : $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return 'Échec de l\'export : $error';
  }

  @override
  String get detailAddAttPickerTitle =>
      'Choisir un fichier à chiffrer et joindre (Max 50 Mo)';

  @override
  String get detailAttTooLarge => 'Une pièce jointe ne peut pas dépasser 50 Mo';

  @override
  String detailAttAddedToast(String fileName) {
    return '« $fileName » chiffré et joint';
  }

  @override
  String detailAttAddFailed(String error) {
    return 'Échec de l\'ajout : $error';
  }

  @override
  String get detailDeleteAttTitle => 'Supprimer la pièce jointe';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return 'Supprimer « $fileName » ? Les fragments chiffrés locaux seront effacés.';
  }

  @override
  String detailHistoryTitle(int count) {
    return 'Historique des mots de passe ($count)';
  }

  @override
  String get detailHistoryEmpty => 'Aucun historique de mot de passe';

  @override
  String get detailHistoryCopyLabel => 'Ancien mot de passe';

  @override
  String get detailFavoriteTooltip => 'Favori';

  @override
  String get detailUnfavoriteTooltip => 'Retirer des favoris';

  @override
  String get detailMenuHistory => 'Voir l\'historique';

  @override
  String get detailMenuRestore => 'Restaurer l\'élément';

  @override
  String get detailMenuDeletePerm => 'Supprimer définitivement';

  @override
  String get detailMenuMoveTrash => 'Mettre à la corbeille';

  @override
  String get detailBackHomeTooltip => 'Retour à l\'accueil';

  @override
  String get detailNotFound => 'Élément introuvable ou supprimé';

  @override
  String get detailBackHomeBtn => 'Retour à l\'accueil';

  @override
  String get detailArchivedBanner => 'Cet élément est archivé';

  @override
  String detailBreachWarning(int count) {
    return 'Alerte : ce mot de passe est apparu $count fois dans des fuites publiques. Changez-le immédiatement !';
  }

  @override
  String detailAutofillTo(String target) {
    return 'Remplir dans $target';
  }

  @override
  String get detailTotpSubtitle => 'Code à usage unique (TOTP)';

  @override
  String get detailTotpCopyLabel => 'Code 2FA';

  @override
  String detailAttHeader(int count) {
    return 'Pièces jointes chiffrées ($count)';
  }

  @override
  String get detailAttAddBtn => 'Joindre';

  @override
  String get detailAttEmptyHint =>
      'Aucune pièce jointe. Ajoutez passeport, clés SSH ou codes de récupération (blocs AES-256-GCM 64 Ko).';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks blocs AES-GCM · ';
  }

  @override
  String get detailAttPreviewTooltip => 'Aperçu en mémoire';

  @override
  String get detailAttExportTooltip => 'Déchiffrer et exporter';

  @override
  String get detailAttDeleteTooltip => 'Supprimer';

  @override
  String detailLastUpdated(String time) {
    return 'Mis à jour : $time';
  }

  @override
  String get assistantTitle => 'Assistant VaultPass';

  @override
  String get assistantLockTooltip => 'Verrouiller';

  @override
  String get assistantExpandMainTooltip => 'Agrandir la fenêtre';

  @override
  String get assistantHideToTrayTooltip => 'Masquer (Échap)';

  @override
  String get assistantSearchHint => 'Rechercher site / utilisateur / tag...';

  @override
  String get assistantEmptyVault => 'Aucun élément disponible';

  @override
  String get assistantNoMatches => 'Aucun résultat';

  @override
  String get assistantCopyAccountTooltip => 'Copier le compte (Ctrl+U)';

  @override
  String get assistantCopyPasswordTooltip => 'Copier le mot de passe (Entrée)';

  @override
  String get assistantCopyTotpTooltip => 'Copier le code 2FA (Ctrl+T)';

  @override
  String get assistantFooterHint =>
      'Entrée Mot de passe · Ctrl+U Compte · Ctrl+T 2FA · Échap Masquer';

  @override
  String get assistantCopiedLabelPassword => 'Mot de passe';

  @override
  String get assistantCopiedLabelAccount => 'Compte';

  @override
  String get assistantCopiedLabelTotp => 'Code 2FA';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return '$label copié (effacé dans ${seconds}s)';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return '$label copié';
  }

  @override
  String get addItemTitle => 'Ajouter un élément';

  @override
  String get addItemSearchHint => 'Rechercher dans toutes les catégories...';

  @override
  String get addItemDefault => 'Par défaut';

  @override
  String get addItemFromClipboard => 'Ajouter depuis le presse-papiers';

  @override
  String get addItemClipboardEmpty => 'Le presse-papiers est vide';

  @override
  String get addItemClipboardNoteTitle => 'Note du presse-papiers';

  @override
  String get addItemNoMatch => 'Aucun modèle ou catégorie trouvé';

  @override
  String get addItemCreateDefaultLogin => 'Créer une connexion par défaut';

  @override
  String editorNewTitle(String category) {
    return 'Nouveau : $category';
  }

  @override
  String get editorEditTitle => 'Modifier l\'élément';

  @override
  String get editorTitleLabel => 'Titre *';

  @override
  String get editorTitleHint => 'ex. GitHub, Carte Visa';

  @override
  String get editorTitleRequired => 'Veuillez saisir un titre';

  @override
  String editorSaveFailed(String error) {
    return 'Échec d\'enregistrement : $error';
  }

  @override
  String get editorDefaultLoginBadge => 'Connexion par défaut';

  @override
  String get editorChangeTemplate => 'Changer de modèle';

  @override
  String get editorTargetVaultLabel => 'Enregistrer dans le coffre';

  @override
  String get editorSectionFields => 'Champs';

  @override
  String get editorGeneratePasswordTooltip => 'Générer un mot de passe fort';

  @override
  String get editorImportTotpTooltip => 'Scanner / Importer 2FA';

  @override
  String get editorDeleteFieldTooltip => 'Supprimer le champ';

  @override
  String get editorTotpHint =>
      'Coller la clé Base32 ou le lien otpauth://totp/...';

  @override
  String get editorAddCustomField => 'Ajouter un champ personnalisé';

  @override
  String get editorCustomFieldName => 'Nom du champ';

  @override
  String get editorCustomFieldType => 'Type de champ';

  @override
  String get editorCustomFieldSensitive => 'Masquer comme donnée sensible';

  @override
  String get editorAddBtn => 'Ajouter';

  @override
  String get editorSectionTagsAttachments => 'Étiquettes et pièces jointes';

  @override
  String get editorTagsLabel =>
      'Étiquettes (séparées par virgule ou point-virgule)';

  @override
  String get editorTagsHint => 'ex. travail, finance; fréquent';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · Chiffrement à l\'enregistrement';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · $chunks blocs chiffrés';
  }

  @override
  String get editorAttHint =>
      'Chiffre photos, clés SSH ou codes de secours par blocs AES-256-GCM de 64 Ko';

  @override
  String get editorTotpInvalid => 'Aucun secret TOTP ou QR code valide détecté';

  @override
  String get editorTotpSelectTitle => 'Choisir le compte 2FA';

  @override
  String editorTotpAccountFallback(int index) {
    return 'Compte #$index';
  }

  @override
  String get editorTotpFilledToast => 'Configuration 2FA remplie';

  @override
  String get fieldTypeText => 'Texte';

  @override
  String get fieldTypeEmail => 'E-mail';

  @override
  String get fieldTypePhone => 'Téléphone';

  @override
  String get fieldTypePassword => 'Mot de passe / Secret';

  @override
  String get fieldTypeUrl => 'URL';

  @override
  String get fieldTypeTotp => 'Secret TOTP';

  @override
  String get fieldTypePasskey => 'Clé d\'accès';

  @override
  String get fieldTypeNote => 'Note multiligne';

  @override
  String get fieldLabelUsername => 'Nom d\'utilisateur / Compte';

  @override
  String get fieldLabelUsernameShort => 'Nom d\'utilisateur';

  @override
  String get fieldLabelEmail => 'E-mail';

  @override
  String get fieldLabelEmailFull => 'Adresse e-mail';

  @override
  String get fieldLabelPhone => 'Téléphone';

  @override
  String get fieldLabelPassword => 'Mot de passe';

  @override
  String get fieldLabelUrl => 'Site web (URL)';

  @override
  String get fieldLabelTotp => 'Code dynamique (TOTP)';

  @override
  String get fieldLabelNote => 'Notes';

  @override
  String get fieldLabelHolder => 'Titulaire de la carte';

  @override
  String get fieldLabelCardNumber => 'Numéro de carte';

  @override
  String get fieldLabelCardExpiry => 'Expiration (MM/AA)';

  @override
  String get fieldLabelCvv => 'Code de sécurité (CVV)';

  @override
  String get fieldLabelCardPin => 'Code PIN';

  @override
  String get fieldLabelBank => 'Banque émettrice';

  @override
  String get fieldLabelBankName => 'Nom de la banque';

  @override
  String get fieldLabelBankOwner => 'Titulaire du compte';

  @override
  String get fieldLabelAccountNo => 'Numéro de compte';

  @override
  String get fieldLabelBranch => 'Agence / Swift';

  @override
  String get fieldLabelBankPin => 'PIN banque en ligne';

  @override
  String get fieldLabelReservedPhone => 'Téléphone associé';

  @override
  String get fieldLabelFullName => 'Nom complet';

  @override
  String get fieldLabelIdNumber => 'Numéro de pièce';

  @override
  String get fieldLabelContactPhone => 'Téléphone de contact';

  @override
  String get fieldLabelAddress => 'Adresse';

  @override
  String get fieldLabelBirthday => 'Date de naissance';

  @override
  String get fieldLabelSecureNoteContent => 'Contenu chiffré';

  @override
  String get fieldLabelProduct => 'Nom du logiciel';

  @override
  String get fieldLabelLicenseKey => 'Clé de licence';

  @override
  String get fieldLabelLicenseEmail => 'E-mail de licence';

  @override
  String get fieldLabelLicenseUrl => 'Site / URL de téléchargement';

  @override
  String get fieldLabelExpiryDate => 'Date d\'expiration';

  @override
  String get fieldLabelSsid => 'Nom du réseau (SSID)';

  @override
  String get fieldLabelWifiPassword => 'Mot de passe Wi-Fi';

  @override
  String get fieldLabelWifiSecurity => 'Type de sécurité';

  @override
  String get fieldLabelRouterUrl => 'URL d\'administration';

  @override
  String get fieldLabelAdminPassword => 'Mot de passe admin';

  @override
  String get fieldLabelPassportHolder => 'Nom du titulaire';

  @override
  String get fieldLabelPassportNo => 'Numéro de passeport';

  @override
  String get fieldLabelCountry => 'Pays / Région d\'émission';

  @override
  String get fieldLabelIssuedAt => 'Date d\'émission';

  @override
  String get fieldLabelPassportExpiry => 'Valide jusqu\'au (AAAA-MM-JJ)';

  @override
  String get fieldLabelRelatedUrl => 'URL associée';

  @override
  String get fieldLabelHost => 'Hôte / IP';

  @override
  String get fieldLabelOs => 'Système d\'exploitation';

  @override
  String get fieldLabelLoginPassword => 'Mot de passe de session';

  @override
  String get fieldLabelPort => 'Port / SSH';

  @override
  String get fieldLabelMiscAccount => 'ID / Compte';

  @override
  String get fieldLabelMiscSecret => 'Valeur secrète';

  @override
  String get fieldLabelMiscUrl => 'Lien associé';

  @override
  String get fieldLabelPasskeyRpId => 'Site / Domaine (RP ID)';

  @override
  String get fieldLabelPasskeyId => 'Passkey / Clé publique';

  @override
  String get fieldLabelPasskeyPrivateKey => 'Clé privée / d\'identification';

  @override
  String get fieldLabelPasskeyRecovery => 'Code de récupération';

  @override
  String get strengthEnterPassword => 'Saisissez un mot de passe';

  @override
  String strengthPrefix(String level) {
    return 'Robustesse : $level';
  }

  @override
  String get strengthVeryWeak => 'Très faible';

  @override
  String get strengthWeak => 'Faible';

  @override
  String get strengthFair => 'Moyen';

  @override
  String get strengthStrong => 'Fort';

  @override
  String get strengthVeryStrong => 'Très fort';

  @override
  String get templatePickerTitle => 'Choisir un modèle';

  @override
  String get templatePickerSearchHint =>
      'Rechercher un site ou une URL (ex. Google, Steam)...';

  @override
  String get templatePickerEmpty => 'Aucun modèle trouvé';

  @override
  String get templatePickerNotFound => 'Aucun modèle prédéfini trouvé';

  @override
  String templatePickerCreateNamed(String name) {
    return 'Créer une connexion personnalisée pour « $name »';
  }

  @override
  String get templatePickerCustomTitle => 'Connexion personnalisée (vide)';

  @override
  String get templatePickerCustomSubtitle =>
      'Saisir le nom et l\'URL manuellement';

  @override
  String get auditTitle => 'Audit de sécurité';

  @override
  String get auditGoodEmpty => 'Tout est bon ! Aucun élément à risque';

  @override
  String get auditScoreTitle => 'Score de santé';

  @override
  String auditTotalChecked(int count) {
    return '$count élément(s) avec mot de passe analysés';
  }

  @override
  String get auditCardWeakTitle => 'Mots de passe faibles';

  @override
  String get auditCardWeakSubtitle =>
      'Moins de 10 caractères ou faible entropie';

  @override
  String get auditCardWeakGroup => 'Mots de passe faibles';

  @override
  String get auditCardReusedTitle => 'Mots de passe réutilisés';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count groupe(s) partagés sur plusieurs sites';
  }

  @override
  String get auditCardReusedGroup => 'Mots de passe réutilisés';

  @override
  String get auditCardOldTitle => 'Anciens mots de passe';

  @override
  String get auditCardOldSubtitle => 'Inchangés depuis plus de 180 jours';

  @override
  String get auditCardMissing2faTitle => '2FA désactivée';

  @override
  String get auditCardMissing2faSubtitle => 'Connexions sans secret TOTP';

  @override
  String get auditCardMissing2faGroup => 'Connexions sans 2FA';

  @override
  String get auditCardExpiringTitle => 'Cartes ou pièces expirant bientôt';

  @override
  String get auditCardExpiringSubtitle => 'Expire sous 60 jours';

  @override
  String get auditCardExpiringGroup => 'Cartes et pièces expirant bientôt';

  @override
  String get browseOpenMenuTooltip => 'Ouvrir les catégories';

  @override
  String get pwdGenTitle => 'Générateur de mots de passe';

  @override
  String get pwdGenRegenerate => 'Régénérer';

  @override
  String get pwdGenUseThis => 'Utiliser';

  @override
  String get pwdGenCopy => 'Copier';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return 'Copié (effacement dans ${seconds}s)';
  }

  @override
  String get pwdGenCopied => 'Mot de passe copié';

  @override
  String get pwdGenModeRandom => 'Aléatoire';

  @override
  String get pwdGenModePassphrase => 'Phrase secrète';

  @override
  String get pwdGenLengthLabel => 'Longueur';

  @override
  String pwdGenLengthValue(int length) {
    return '$length car.';
  }

  @override
  String get pwdGenUppercase => 'Majuscules (A-Z)';

  @override
  String get pwdGenLowercase => 'Minuscules (a-z)';

  @override
  String get pwdGenDigits => 'Chiffres (0-9)';

  @override
  String get pwdGenSymbols => 'Symboles (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous => 'Exclure ambigus (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => 'Nombre de mots';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count mots';
  }

  @override
  String get pwdGenSeparatorLabel => 'Séparateur';

  @override
  String get pwdGenSpace => 'Espace';

  @override
  String get pwdGenCapitalize => 'Majuscule initiale';

  @override
  String get pwdGenIncludeNumber => 'Ajouter un chiffre aléatoire';

  @override
  String get pwdGenWordlistHint => 'Liste : EFF 7 776 mots (~12,9 bits/mot)';

  @override
  String get totpScreenTitle => 'Codes à usage unique (2FA)';

  @override
  String get totpImportTooltip => 'Scanner / Importer 2FA';

  @override
  String get totpManualAddTooltip => 'Ajouter manuellement avec TOTP';

  @override
  String get totpEmptyHint =>
      'Aucun élément avec TOTP.\nScannez un QR code, une capture ou collez un lien otpauth://.';

  @override
  String totpCopiedToast(String title) {
    return 'Code 2FA de $title copié';
  }

  @override
  String get totpSheetTitle => 'Scanner / Importer un code 2FA';

  @override
  String get totpSheetCameraTitle => 'Scanner avec la caméra';

  @override
  String get totpSheetCameraSubtitle =>
      'Scanner un QR 2FA ou une migration Google Authenticator';

  @override
  String get totpSheetClipboardTitle => 'Lire la capture du presse-papiers';

  @override
  String get totpSheetClipboardSubtitle =>
      'Prenez une capture (Win+Shift+S) puis touchez pour lire';

  @override
  String get totpSheetFileTitle => 'Lire un QR depuis une image';

  @override
  String get totpSheetFileSubtitle => 'Compatible PNG, JPG, BMP, WebP';

  @override
  String get totpSheetManualTitle => 'Coller un lien otpauth:// ou clé Base32';

  @override
  String get totpSheetManualSubtitle =>
      'Compatible avec les liens de migration Google Authenticator';

  @override
  String get totpClipboardNoImage => 'Aucune image dans le presse-papiers';

  @override
  String get totpClipboardNoQr => 'Aucun QR code détecté dans la capture';

  @override
  String get totpPickImageTitle => 'Sélectionner une image contenant un QR 2FA';

  @override
  String get totpFileNoQr => 'Aucun QR code détecté dans l\'image';

  @override
  String get totpManualDialogTitle => 'Coller une clé 2FA ou un lien QR';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/..., otpauth-migration://... ou Base32';

  @override
  String get totpManualParseBtn => 'Analyser';

  @override
  String get totpDefaultLoginTitle => 'Connexion 2FA';

  @override
  String get totpInvalidData =>
      'Aucun QR code ou donnée de migration 2FA valide';

  @override
  String get totpHotpUnsupported =>
      'Jeton HOTP à compteur non pris en charge (TOTP uniquement)';

  @override
  String get totpRecognizedTitle => 'Code 2FA reconnu';

  @override
  String get totpUnspecifiedIssuer => 'Émetteur non spécifié';

  @override
  String get totpBindExistingBtn => 'Lier à un élément';

  @override
  String get totpCreateNewBtn => 'Créer une connexion';

  @override
  String totpCreatedWith2fa(String title) {
    return '« $title » créé avec 2FA';
  }

  @override
  String get totpNoBindableItems => 'Aucun élément disponible à lier';

  @override
  String get totpSelectBindTitle => 'Sélectionner un élément';

  @override
  String totpBoundToItem(String title) {
    return 'Code 2FA lié à « $title »';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Import Google Authenticator ($count)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return 'Note : $count élément(s) HOTP ignoré(s).';
  }

  @override
  String totpBatchImportBtn(int count) {
    return 'Importer la sélection ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return '$count connexion(s) 2FA importée(s)';
  }

  @override
  String get qrScannerTitle => 'Scanner un QR 2FA';

  @override
  String get qrFlashOffTooltip => 'Éteindre le flash';

  @override
  String get qrFlashOnTooltip => 'Allumer le flash';

  @override
  String get qrGalleryBtn => 'Galerie';

  @override
  String get qrScannerHint =>
      'Alignez le QR code 2FA ou de migration dans le cadre';

  @override
  String webdavConfigTitle(String name) {
    return 'Synchro WebDAV · $name';
  }

  @override
  String get webdavConfigInfo =>
      'Toutes les données sont chiffrées localement en AES-256-GCM avant l\'envoi vers votre serveur WebDAV.';

  @override
  String get webdavPresetJianguoyun => 'Préréglage Jianguoyun';

  @override
  String get webdavPresetNextcloud => 'Exemple Nextcloud';

  @override
  String get webdavServerUrlLabel => 'URL du serveur WebDAV';

  @override
  String get webdavUsernameLabel => 'Identifiant / E-mail';

  @override
  String get webdavPasswordLabel => 'Mot de passe d\'application / WebDAV';

  @override
  String get webdavRemoteDirLabel => 'Chemin du dossier distant';

  @override
  String get webdavAutoSyncTitle => 'Synchro automatique après modification';

  @override
  String get webdavAutoSyncSubtitle =>
      'Envoie et fusionne automatiquement après ajout, édition ou suppression';

  @override
  String get webdavTestBtn => 'Tester la connexion';

  @override
  String get webdavTestSuccess => 'Test de connexion WebDAV réussi !';

  @override
  String get webdavSaveAndSyncBtn => 'Enregistrer et synchroniser';

  @override
  String get webdavRequireUrlAndUser =>
      'Saisissez l\'URL du serveur WebDAV et l\'identifiant';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return 'Enregistré et synchronisé : $downloaded reçu(s), $uploaded envoyé(s)';
  }

  @override
  String get webdavRestoreTitle => 'Restaurer depuis WebDAV';

  @override
  String get webdavRestoreScanBtn =>
      'Analyser les coffres distants (.vpx / incrémental)';

  @override
  String get webdavRestoreScanningBtn => 'Analyse...';

  @override
  String webdavRestoreFoundCount(int count) {
    return '$count coffre(s) distant(s) trouvé(s) :';
  }

  @override
  String get webdavRestoreNoFiles =>
      'Aucun fichier .vpx trouvé ; saisissez le nom ci-dessous';

  @override
  String get webdavRestoreManualIdLabel =>
      'Nom de fichier distant ou ID de coffre';

  @override
  String get webdavRestoreManualIdHint => 'ex. 6f1a2b3c-... ou moncoffre.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => 'Mot de passe maître du coffre';

  @override
  String get webdavRestoreMissingId =>
      'Sélectionnez ou saisissez un ID de coffre distant';

  @override
  String get webdavRestoreMissingPwd =>
      'Saisissez le mot de passe maître pour déchiffrer';

  @override
  String get webdavRestoreAction => 'Télécharger et ouvrir';

  @override
  String get webdavRestoreActionBusy => 'Restauration...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return '« $name » restauré depuis WebDAV et lié';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return 'Un coffre avec cet ID existe déjà ; importé en tant que « $name »';
  }

  @override
  String get exportVerifyTitle => 'Vérification avant export';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return 'Coffre : $vaultName\nFormat : $formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return 'Avertissement : $ext est en texte brut sans chiffrement. Tous les mots de passe et secrets TOTP seront lisibles. Conservez-le en lieu sûr et supprimez-le après migration !';
  }

  @override
  String get exportVerifyEncryptedDesc =>
      'Saisissez à nouveau votre mot de passe maître avant d\'exporter la sauvegarde chiffrée.';

  @override
  String get exportVerifyPwdLabel => 'Mot de passe maître pour continuer';

  @override
  String get exportVerifyPwdWrong => 'Mot de passe maître incorrect';

  @override
  String get exportVerifyBtn => 'Vérifier et exporter';

  @override
  String get exportVerifyingBtn => 'Vérification...';

  @override
  String get exportFormatTitle => 'Exporter — Choisir le format';

  @override
  String exportFormatSubtitle(String name, int count) {
    return 'Le coffre « $name » contient $count élément(s) actif(s) :';
  }

  @override
  String get exportBadgeEncrypted => 'Chiffré';

  @override
  String get exportBadgePlaintext => 'Texte brut';

  @override
  String get exportNextVerifyBtn => 'Suivant (Vérifier le mot de passe)';

  @override
  String get exportLockedCancelled => 'Coffre verrouillé ; export annulé';

  @override
  String exportDialogTitleEncrypted(String label) {
    return 'Exporter $label';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return 'Exporter $label (Texte brut)';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return '$label exporté vers : $path';
  }

  @override
  String exportFailedToast(String error) {
    return 'Échec d\'export : $error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'Sauvegarde chiffrée VaultPass ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'Export $label VaultPass (Texte brut)';
  }

  @override
  String get importPickTitle => 'Sélectionner un fichier (CSV / JSON / TXT)';

  @override
  String get importVpxRedirect =>
      'Ceci est un coffre chiffré (.vpx). Utilisez « Restaurer depuis une sauvegarde .vpx » sur l\'écran d\'accueil.';

  @override
  String importUnsupportedExt(Object ext) {
    return 'Impossible d\'importer .$ext. Choisissez un fichier CSV, JSON ou TXT.';
  }

  @override
  String get importTooLarge => 'Fichier trop volumineux (plus de 50 Mo)';

  @override
  String get importNoRecords =>
      'Aucun enregistrement importable détecté dans le fichier';

  @override
  String importSuccessToast(int count, String format) {
    return '$count élément(s) importé(s) (format : $format)';
  }

  @override
  String importFailedToast(String error) {
    return 'Échec d\'import : $error';
  }

  @override
  String get totpLiveCodeLabel => 'Code à usage unique actuel';

  @override
  String get totpInvalidConfigHint =>
      'Configuration TOTP invalide ; vérifiez la clé ou scannez à nouveau le code QR';

  @override
  String get totpMultiMigrationHint =>
      'Plusieurs comptes détectés dans le QR de migration ; appuyez sur l\'icône de scan à droite pour en choisir un ou importez-les en lot depuis l\'écran TOTP';

  @override
  String get detailTotpSecretLabel => 'Configuration secrète TOTP';

  @override
  String get totpComputingPlaceholder => 'Génération...';

  @override
  String get settingsGroupDiagnostics => 'Diagnostics et commentaires';

  @override
  String get settingsDiagnosticLoggingTitle =>
      'Activer la journalisation locale';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      'Enregistre les erreurs et diagnostics dans des fichiers expurgés (sans mots de passe, clés ni URL)';

  @override
  String get settingsViewDiagnosticsTitle =>
      'Afficher et exporter les journaux';

  @override
  String get settingsViewDiagnosticsSubtitle =>
      'Consulter les journaux expurgés, exporter un fichier ou vider l\'historique';

  @override
  String get settingsGithubFeedbackTitle => 'Envoyer un retour sur GitHub';

  @override
  String get settingsGithubFeedbackSubtitle =>
      'Joindre automatiquement les journaux expurgés et l\'environnement sur GitHub Issues';

  @override
  String get menuHelpDiagnostics => 'Afficher les journaux de diagnostic';

  @override
  String get menuHelpFeedback => 'Envoyer un retour GitHub...';

  @override
  String get diagLogViewerTitle => 'Journaux de diagnostic';

  @override
  String get diagLogStatusEnabled => 'Journalisation activée';

  @override
  String get diagLogStatusDisabled =>
      'Journalisation désactivée (mémoire seule)';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count entrées · $size';
  }

  @override
  String get diagLogEmptyHint =>
      'Aucun journal pour le moment. Activez la journalisation locale puis reproduisez le problème.';

  @override
  String get diagCopyLogs => 'Copier les journaux';

  @override
  String get diagLogsCopiedToast =>
      'Journaux expurgés copiés dans le presse-papiers';

  @override
  String get diagExportLogs => 'Exporter les journaux';

  @override
  String get diagExportLogsDialogTitle => 'Exporter les journaux de diagnostic';

  @override
  String diagExportSuccessToast(String path) {
    return 'Journaux exportés vers $path';
  }

  @override
  String diagExportFailedToast(String error) {
    return 'Échec de l\'exportation des journaux : $error';
  }

  @override
  String get diagClearLogs => 'Effacer les journaux';

  @override
  String get diagLogsClearedToast => 'Journaux de diagnostic effacés';

  @override
  String get diagSubmitToGithub => 'Envoyer sur GitHub';

  @override
  String get feedbackGithubTitle => 'Envoyer un retour sur GitHub';

  @override
  String get feedbackTypeBug => 'Signaler un bug';

  @override
  String get feedbackTypeFeature => 'Suggestion';

  @override
  String get feedbackTitleLabel => 'Titre (facultatif)';

  @override
  String get feedbackTitleHint => 'Bref résumé du problème ou de la suggestion';

  @override
  String get feedbackDescLabel => 'Description / Étapes pour reproduire';

  @override
  String get feedbackDescHint =>
      'Décrivez le problème, les étapes de reproduction ou votre suggestion...';

  @override
  String get feedbackIncludeLogsTitle =>
      'Importer automatiquement les journaux (expurgés)';

  @override
  String get feedbackIncludeLogsSubtitle =>
      'Masque mots de passe, clés, TOTP, e-mails, URL et chemins utilisateur avant l\'envoi';

  @override
  String get feedbackImportLogFile => 'Importer un fichier journal externe...';

  @override
  String get feedbackImportLogFileDialogTitle =>
      'Sélectionner un fichier journal';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return '$name importé ($lines lignes)';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return 'Échec de la lecture du fichier journal : $error';
  }

  @override
  String get feedbackLoggingOffBanner =>
      'La journalisation locale est désactivée et aucun journal n\'est en mémoire. Activez-la avant de reproduire le bug.';

  @override
  String get feedbackEnableLoggingNow => 'Activer maintenant';

  @override
  String feedbackLogsLineCount(int lines) {
    return '$lines lignes de journal expurgées seront jointes';
  }

  @override
  String get feedbackNoLogsWillAttach =>
      'Aucun journal disponible ; seules les informations d\'environnement seront jointes';

  @override
  String get feedbackOpenGithubBtn => 'Importer et ouvrir GitHub';

  @override
  String get feedbackOpenedToast =>
      'Page GitHub ouverte et rapport complet copié dans le presse-papiers';

  @override
  String get feedbackOpenedTruncatedToast =>
      'Page GitHub ouverte (journaux tronqués dans l\'URL ; rapport complet copié dans le presse-papiers)';

  @override
  String get feedbackLaunchFailedToast =>
      'Impossible d\'ouvrir le navigateur. Le rapport complet a été copié dans le presse-papiers pour GitHub Issues';

  @override
  String get editorVaultLockedError => 'Le coffre est verrouillé';

  @override
  String get editorDiscardTitle =>
      'Ignorer les modifications non enregistrées ?';

  @override
  String get editorDiscardMessage =>
      'Vous avez des modifications non enregistrées. Quitter maintenant les supprimera.';

  @override
  String get editorDiscardBtn => 'Ignorer';

  @override
  String get settingsAutofillOpenFailed =>
      'Impossible d’ouvrir les paramètres de saisie automatique du système. Veuillez activer VaultPass manuellement dans les réglages.';

  @override
  String importSkippedSuffix(Object count) {
    return ' ($count enregistrements invalides ou supprimés ignorés)';
  }

  @override
  String get feedbackLogTooLarge => 'Le fichier dépasse la limite de 5 Mo';

  @override
  String get exportFormatVpxLabel => 'Sauvegarde chiffrée (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Chiffrement de bout en bout Argon2id + AES-256-GCM conservant toutes les données. Recommandé pour les sauvegardes et la migration.';

  @override
  String get exportFormatJsonLabel => 'Fichier JSON (.json)';

  @override
  String get exportFormatJsonDesc =>
      'Texte clair structuré conservant les catégories, champs personnalisés, étiquettes et favoris.';

  @override
  String get exportFormatCsvLabel => 'Tableur CSV (.csv)';

  @override
  String get exportFormatCsvDesc =>
      'Tableau en texte clair standard (UTF-8 avec BOM pour Excel), compatible avec les principaux gestionnaires.';

  @override
  String get exportFormatTxtLabel => 'Texte brut (.txt)';

  @override
  String get exportFormatTxtDesc =>
      'Blocs lisibles pour la consultation, l’impression ou le réimport dans VaultPass.';

  @override
  String get templateGroupTechAndCloud => 'Tech et Cloud';

  @override
  String get templateGroupSocial => 'Social';

  @override
  String get templateGroupShoppingAndPay => 'Achats et Paiement';

  @override
  String get templateGroupGaming => 'Jeux vidéo';

  @override
  String get templateGroupMedia => 'Médias';

  @override
  String get templateGroupDevAndWork => 'Dev et Travail';

  @override
  String get pwdWarn1 =>
      'Les suites de touches alignées sont faciles à deviner';

  @override
  String get pwdWarn2 => 'Les motifs de clavier courts sont faciles à deviner';

  @override
  String get pwdWarn3 =>
      'Les caractères répétés comme « aaa » sont faciles à casser';

  @override
  String get pwdWarn4 => 'Les motifs répétés sont à peine plus sûrs';

  @override
  String get pwdWarn5 =>
      'Ce mot de passe fait partie du top 10 des plus courants';

  @override
  String get pwdWarn6 =>
      'Ce mot de passe fait partie du top 100 des plus courants';

  @override
  String get pwdWarn7 => 'Ce mot de passe est très courant';

  @override
  String get pwdWarn8 => 'Similaire à un mot de passe couramment utilisé';

  @override
  String get pwdWarn9 =>
      'Les séquences comme « abc » ou « 1234 » sont faciles à deviner';

  @override
  String get pwdWarn10 => 'Les années récentes sont faciles à deviner';

  @override
  String get pwdWarn11 =>
      'Un seul mot courant est facile à casser par dictionnaire';

  @override
  String get pwdWarn12 => 'Les dates sont souvent faciles à deviner';

  @override
  String get pwdWarn13 => 'Les noms et prénoms seuls sont faciles à deviner';

  @override
  String get pwdWarn14 => 'Contient un prénom ou nom de famille courant';

  @override
  String get pwdWarn15 => 'Mot de passe faible très courant';

  @override
  String get pwdWarn16 =>
      'Contient des racines faibles, motifs de clavier ou années';

  @override
  String get settingsCheckUpdateTitle => 'Rechercher des mises à jour';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return 'Version actuelle v$version · Vérifier GitHub Releases';
  }

  @override
  String get settingsCheckUpdateChecking => 'Recherche de mises à jour...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return 'Vous utilisez la dernière version (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return 'Nouvelle version v$version disponible. Appuyez pour voir et télécharger';
  }

  @override
  String get settingsCheckUpdateBadgeNew => 'Nouveau';

  @override
  String get settingsCheckUpdateActionRetry => 'Réessayer';

  @override
  String get menuHelpCheckUpdate => 'Rechercher des mises à jour...';

  @override
  String get updateDialogTitle => 'Rechercher des mises à jour';

  @override
  String get updateDialogAvailableTitle => 'Mise à jour disponible';

  @override
  String get updateDialogUpToDateTitle => 'À jour';

  @override
  String get updateDialogFailedTitle => 'Échec de la vérification';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return 'Actuelle v$current → Dernière v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return 'Publiée le : $date';
  }

  @override
  String get updateDialogReleaseNotesLabel => 'Notes de version';

  @override
  String get updateDialogNoReleaseNotes =>
      'Aucune note de version fournie pour cette édition.';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return 'Télécharger ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => 'Ouvrir GitHub Releases';

  @override
  String get updateDialogRecheckBtn => 'Revérifier';

  @override
  String updateUpToDateToast(String version) {
    return 'Vous disposez déjà de la dernière version (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast =>
      'Impossible d\'ouvrir le navigateur. Lien copié dans le presse-papiers';

  @override
  String get updateErrorNetwork =>
      'Erreur réseau : impossible de joindre GitHub';

  @override
  String get updateErrorTimeout =>
      'Délai dépassé. Veuillez réessayer plus tard';

  @override
  String get updateErrorRateLimited =>
      'Limite de l\'API GitHub atteinte. Réessayez plus tard';

  @override
  String get updateErrorNoRelease => 'Aucune version publiée trouvée';

  @override
  String updateErrorHttp(int code) {
    return 'Le service a renvoyé une erreur (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse =>
      'Impossible d\'analyser les informations de mise à jour';
}
