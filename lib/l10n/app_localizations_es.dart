// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => 'Cancelar';

  @override
  String get actionConfirm => 'Aceptar';

  @override
  String get actionSave => 'Guardar';

  @override
  String get actionSaving => 'Guardando...';

  @override
  String get actionClose => 'Cerrar';

  @override
  String get actionDelete => 'Eliminar';

  @override
  String get actionCreate => 'Crear';

  @override
  String get actionEdit => 'Editar';

  @override
  String get actionCopy => 'Copiar';

  @override
  String get actionGotIt => 'Entendido';

  @override
  String get actionNewItem => 'Nuevo elemento';

  @override
  String get actionFill => 'Rellenar';

  @override
  String get actionSearch => 'Buscar';

  @override
  String get actionAll => 'Todos';

  @override
  String get actionPopular => 'Populares';

  @override
  String get actionClear => 'Vaciar';

  @override
  String get trayShowMainWindow => 'Abrir ventana principal de VaultPass';

  @override
  String get trayFloatingAssistant => 'Asistente flotante (Ctrl+Alt+V)';

  @override
  String get trayLockNow => 'Bloquear bóveda ahora';

  @override
  String get trayExitApp => 'Salir de VaultPass';

  @override
  String get browserPairingTitle => 'Emparejamiento seguro de extensión';

  @override
  String browserPairingClient(String clientName) {
    return 'Cliente: $clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return 'Origen: $origin';
  }

  @override
  String get browserPairingInstruction =>
      'Introduce el siguiente código de 6 dígitos en la ventana emergente de la extensión para completar el intercambio de claves X25519:';

  @override
  String browserPairingAttempts(int attempts) {
    return 'Intentos restantes: $attempts (válido 2 minutos)';
  }

  @override
  String get browserPairingReject => 'Rechazar / Cancelar';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsTitleSync => 'Ajustes y sincronización';

  @override
  String get settingsCloseTooltip => 'Cerrar ajustes';

  @override
  String get settingsSectionSecurity => 'Seguridad y autocompletado';

  @override
  String get settingsSectionVaults => 'Gestión de bóvedas';

  @override
  String get settingsSectionBrowserIpc => 'Extensión de navegador e IPC';

  @override
  String get settingsSectionBackup => 'Copia y migración';

  @override
  String get settingsSectionAppearance => 'Apariencia y acerca de';

  @override
  String get settingsSwitchOn => 'Activado';

  @override
  String get settingsSwitchOff => 'Desactivado';

  @override
  String get settingsGroupDesktopRuntime => 'Escritorio y ejecución';

  @override
  String get settingsGroupSecurityLock => 'Seguridad y bloqueo';

  @override
  String get settingsGroupAppearanceTools => 'Apariencia y herramientas';

  @override
  String get settingsGroupAbout => 'Acerca de';

  @override
  String get settingsAndroidAutofillTitle =>
      'Servicio de autocompletado de Android';

  @override
  String get settingsAndroidAutofillEnabled => 'Activado';

  @override
  String get settingsAndroidAutofillDisabled =>
      'Desactivado (toca para abrir ajustes del sistema)';

  @override
  String get settingsAndroidAutofillRefresh => 'Actualizar';

  @override
  String get settingsAndroidAutofillGoEnable => 'Activar';

  @override
  String get settingsLaunchAtStartup => 'Iniciar con Windows';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      'Iniciar VaultPass automáticamente minimizado en la bandeja del sistema al iniciar sesión';

  @override
  String get settingsLaunchAtStartupFailed =>
      'No se pudo configurar el inicio automático. Revisa los permisos o el antivirus.';

  @override
  String get settingsMinimizeToTray => 'Minimizar a la bandeja al cerrar';

  @override
  String get settingsMinimizeToTraySubtitle =>
      'Mantener en segundo plano; abrir desde la bandeja o con Ctrl+Alt+V';

  @override
  String get settingsGlobalHotkey => 'Atajo global del asistente (Ctrl+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      'Pulsa Ctrl+Alt+V en cualquier app para buscar y copiar usuarios, contraseñas y 2FA';

  @override
  String get settingsGlobalHotkeyFailed =>
      'No se pudo registrar Ctrl+Alt+V; puede estar ocupado por otra aplicación';

  @override
  String get settingsOpenFloatingAssistant =>
      'Abrir asistente flotante de escritorio';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      'Cambiar a ventana compacta siempre visible (Esc oculta a la bandeja)';

  @override
  String get settingsLockOnSystemLock =>
      'Bloquear al bloquear pantalla o suspender';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      'Bloquear inmediatamente con Win+L, cambio de escritorio o suspensión/hibernación';

  @override
  String get settingsFlagSecureAndroid => 'Bloquear capturas y vista previa';

  @override
  String get settingsFlagSecureWindows =>
      'Protección contra captura de pantalla';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      'Activar Android FLAG_SECURE para proteger pantallas sensibles';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      'Activar protección de ventana en Windows (desactivar en escritorio remoto)';

  @override
  String get settingsRequireMasterOnStart =>
      'Pedir contraseña maestra al iniciar';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      'Deshabilitar PIN/biometría al iniciar la app (siempre obligatoria tras reiniciar el sistema)';

  @override
  String get settingsAutoLockTitle => 'Bloqueo automático por inactividad';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes min';
  }

  @override
  String get settingsNever => 'Nunca';

  @override
  String get settingsClipboardClearTitle =>
      'Limpiar portapapeles automáticamente';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds s';
  }

  @override
  String settingsCurrentVault(String name) {
    return 'Bóveda actual ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return 'Todas las bóvedas ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle =>
      'Desbloqueo rápido Windows Hello (incl. PIN)';

  @override
  String get settingsBiometricMobileTitle => 'Desbloqueo por huella / rostro';

  @override
  String get settingsBackingDisabledAndroid =>
      'Vincular clave con Keystore + biometría (contraseña maestra tras reiniciar)';

  @override
  String get settingsBackingDisabledDesktop =>
      'Sellar clave con TPM / CNG no exportable (contraseña maestra tras reiniciar)';

  @override
  String get settingsBackingStrongbox =>
      'Chip de seguridad StrongBox (contraseña maestra tras reiniciar)';

  @override
  String get settingsBackingTee =>
      'Almacén de claves TEE de Android (contraseña maestra tras reiniciar)';

  @override
  String get settingsBackingTpmCng =>
      'Hardware TPM 2.0 de Windows (contraseña maestra tras reiniciar)';

  @override
  String get settingsBackingSoftwareCng =>
      'Clave no exportable CNG de Windows (sin TPM; contraseña maestra tras reiniciar)';

  @override
  String get settingsBackingLegacy =>
      'Modo heredado (desactiva y reactiva para actualizar a cifrado por hardware)';

  @override
  String get settingsBackingDefault =>
      'La contraseña maestra siempre es obligatoria tras reiniciar el equipo';

  @override
  String get settingsQuickPinTitle => 'Desbloqueo rápido con PIN';

  @override
  String get settingsQuickPinEnabledSubtitle =>
      'Activado (desbloquea directamente con PIN tras bloqueo automático)';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      'Configura un PIN de 4 a 16 caracteres para desbloquear sin diálogos del sistema';

  @override
  String get settingsQuickPinDisabledToast => 'PIN rápido desactivado';

  @override
  String get settingsQuickPinChange => 'Cambiar PIN rápido';

  @override
  String get settingsQuickPinSetupTitle => 'Configurar PIN rápido';

  @override
  String get settingsQuickPinChangeTitle => 'Cambiar PIN rápido';

  @override
  String get settingsQuickPinInputLabel => 'Nuevo PIN (4–16 caracteres)';

  @override
  String get settingsQuickPinConfirmLabel => 'Confirmar PIN';

  @override
  String get settingsQuickPinLengthError =>
      'El PIN debe tener entre 4 y 16 caracteres y no estar en blanco';

  @override
  String get settingsQuickPinMismatchError => 'Los PIN no coinciden';

  @override
  String get settingsQuickPinSavedToast => 'PIN rápido guardado';

  @override
  String get settingsChangeMasterPassword => 'Cambiar contraseña maestra';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return 'Cambiar contraseña maestra de \"$name\"';
  }

  @override
  String get settingsCurrentMasterPassword => 'Contraseña maestra actual';

  @override
  String get settingsNewMasterPassword =>
      'Nueva contraseña maestra (mín. 8 car.)';

  @override
  String get settingsConfirmNewMasterPassword =>
      'Confirmar nueva contraseña maestra';

  @override
  String get settingsConfirmChange => 'Actualizar';

  @override
  String get settingsNewPasswordMismatchError =>
      'La nueva contraseña debe tener al menos 8 caracteres y coincidir';

  @override
  String get settingsMasterPasswordUpdated => 'Contraseña maestra actualizada';

  @override
  String get settingsWebDavConfig => 'Sincronización en nube WebDAV';

  @override
  String get settingsWebDavNeverSynced => 'Nunca sincronizado';

  @override
  String settingsWebDavLastSynced(String time) {
    return 'Última sincronización: $time';
  }

  @override
  String get settingsSyncNow => 'Sincronizar esta bóveda ahora';

  @override
  String get settingsSyncIncrementalDone =>
      'Sincronización incremental completada';

  @override
  String get settingsSyncDone => 'Sincronización completada';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return ', adjuntos ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix: descargados $downloaded, subidos $uploaded$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return 'Error de sincronización: $error';
  }

  @override
  String get settingsCreateVaultMulti =>
      'Crear nueva bóveda (aislamiento multibóveda)';

  @override
  String get settingsCreateVaultTitle => 'Crear nueva bóveda';

  @override
  String get settingsCreateVaultNameHint => 'Nombre (ej. Trabajo, Familia)';

  @override
  String get settingsMasterPwdMin8 => 'Contraseña maestra (mín. 8 caracteres)';

  @override
  String get settingsMasterPwdMin8Error =>
      'La contraseña maestra debe tener al menos 8 caracteres';

  @override
  String get settingsRestoreFromWebDav =>
      'Buscar y restaurar bóveda desde WebDAV';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return 'Desbloqueada ($count elementos)';
  }

  @override
  String get settingsVaultLockedStatus => 'Bloqueada';

  @override
  String get settingsVaultUnlockTooltip => 'Desbloquear bóveda';

  @override
  String get settingsVaultSetPrimaryTooltip =>
      'Establecer como vista principal';

  @override
  String get settingsVaultRenameTooltip => 'Renombrar';

  @override
  String get settingsVaultDeleteTooltip => 'Eliminar bóveda';

  @override
  String get settingsRenameVaultTitle => 'Renombrar bóveda';

  @override
  String get settingsRenameVaultLabel => 'Nuevo nombre de bóveda';

  @override
  String get settingsVaultNameEmptyError =>
      'El nombre de la bóveda no puede estar vacío';

  @override
  String settingsVaultRenamedToast(String name) {
    return 'Renombrada a \"$name\"';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return 'Eliminar bóveda \"$name\"';
  }

  @override
  String get settingsDeleteVaultWarning =>
      'Esta acción eliminará permanentemente la bóveda local y las credenciales biométricas/WebDAV de este dispositivo (no elimina copias en la nube WebDAV).';

  @override
  String get settingsDeleteVaultEnterPwd =>
      'Introduce la contraseña maestra para confirmar';

  @override
  String get settingsDeleteVaultEnterPwdRequired =>
      'Introduce la contraseña maestra para confirmar';

  @override
  String get settingsDeleteVaultVerifyFailed =>
      'Error al verificar la contraseña maestra';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return 'Escribe \"$name\" para confirmar';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return 'Escribe exactamente \"$name\"';
  }

  @override
  String get settingsDeleteVaultVerifying => 'Verificando...';

  @override
  String get settingsDeleteVaultConfirm => 'Confirmar eliminación';

  @override
  String settingsVaultDeletedToast(String name) {
    return 'Bóveda \"$name\" eliminada';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle =>
      'Configurar IPC de extensión Chrome / Edge / Firefox';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM listo';

  @override
  String get settingsNmhMissing =>
      'vaultpass-nmh.exe no encontrado (compílalo antes de registrar)';

  @override
  String get settingsNmhButton => 'Registrar Host';

  @override
  String get settingsNmhDialogTitle =>
      'Registrar Native Messaging Host del navegador';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox (vaultpass@vaultpass.app) se registra automáticamente.\n• Para Chrome / Edge, carga browser_extension y pega el ID de 32 caracteres abajo (separados por comas si hay varios).';

  @override
  String get settingsNmhDialogFieldLabel =>
      'ID de extensión Chrome / Edge (32 letras, opcional)';

  @override
  String get settingsNmhDialogFieldHint =>
      'ej. abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => 'Guardar y registrar';

  @override
  String get settingsPairedBrowsersGroup => 'Navegadores emparejados';

  @override
  String get settingsNoPairedBrowsers => 'Sin navegadores emparejados';

  @override
  String get settingsNoPairedBrowsersSubtitle =>
      'Al conectar desde la extensión se mostrará un código de 6 dígitos';

  @override
  String get settingsRevokeAuth => 'Revocar';

  @override
  String get settingsImportExportGroup => 'Importar y exportar';

  @override
  String get settingsImportPasswords =>
      'Importar contraseñas (CSV / JSON / TXT)';

  @override
  String get settingsImportPasswordsSubtitle =>
      'Compatible con Enpass, Chrome, Bitwarden y VaultPass';

  @override
  String get settingsExportPasswords => 'Exportar contraseñas (elegir formato)';

  @override
  String get settingsExportPasswordsSubtitle =>
      'Copia cifrada .vpx y .json / .csv / .txt (requiere contraseña maestra)';

  @override
  String get settingsThemeTitle => 'Tema';

  @override
  String get settingsThemeSystem => 'Según el sistema';

  @override
  String get settingsThemeLight => 'Claro';

  @override
  String get settingsThemeDark => 'Oscuro';

  @override
  String get settingsAccentTitle => 'Color de énfasis';

  @override
  String get settingsAccentBlue => 'Azul Vault';

  @override
  String get settingsAccentIndigo => 'Índigo';

  @override
  String get settingsAccentEmerald => 'Esmeralda';

  @override
  String get settingsAccentTeal => 'Verde azulado';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSubtitle =>
      'Cambia el idioma de la interfaz al instante';

  @override
  String get languageFollowSystem => 'Según el sistema';

  @override
  String get settingsPasswordGeneratorTitle => 'Generador de contraseñas';

  @override
  String get settingsPasswordGeneratorSubtitle =>
      'Genera contraseñas aleatorias y frases de paso seguras';

  @override
  String get settingsAboutTitle =>
      'VaultPass Gestor de Contraseñas Multiplataforma';

  @override
  String get settingsAboutEngineNative =>
      'Motor criptográfico nativo Rust (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart => 'Motor criptográfico compatible Dart';

  @override
  String get categoryLogin => 'Inicio de sesión';

  @override
  String get categoryCreditCard => 'Tarjeta de crédito';

  @override
  String get categoryIdentity => 'Identidad';

  @override
  String get categorySecureNote => 'Nota segura';

  @override
  String get categoryPassword => 'Contraseña';

  @override
  String get categoryBankAccount => 'Finanzas';

  @override
  String get categoryLicense => 'Licencia';

  @override
  String get categoryPassport => 'Viajes / Pasaporte';

  @override
  String get categoryComputer => 'Ordenador';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get categoryMisc => 'Varios';

  @override
  String get categoryPasskey => 'Clave de acceso';

  @override
  String get auditStrongLabel => 'Segura';

  @override
  String get auditStrongDesc =>
      'Contraseñas robustas sin reutilización ni antigüedad';

  @override
  String get auditBreachedLabel => 'Filtrada';

  @override
  String get auditBreachedDesc =>
      'Contraseñas encontradas en brechas de datos públicas';

  @override
  String get auditWeakLabel => 'Débil';

  @override
  String get auditWeakDesc => 'Menos de 10 caracteres o baja entropía';

  @override
  String get auditSimilarLabel => 'Similar';

  @override
  String get auditSimilarDesc => 'Contraseñas repetidas o muy parecidas';

  @override
  String get auditOldLabel => 'Antigua';

  @override
  String get auditOldDesc => 'Sin cambiar durante más de 180 días';

  @override
  String get auditMissing2faLabel => 'Sin 2FA';

  @override
  String get auditMissing2faDesc =>
      'Inicios de sesión sin código de verificación TOTP';

  @override
  String get auditExpiringLabel => 'Por caducar';

  @override
  String get auditExpiringDesc =>
      'Tarjetas o documentos caducados o que caducan en 60 días';

  @override
  String get sortTitle => 'Título';

  @override
  String get sortChineseFirstChar => 'Carácter inicial chino';

  @override
  String get sortUpdatedAt => 'Fecha de modificación';

  @override
  String get sortCreatedAt => 'Fecha de creación';

  @override
  String get browseAllItems => 'Todos los elementos';

  @override
  String get browseFavorites => 'Favoritos';

  @override
  String get browseCategory => 'Categoría';

  @override
  String get browseAudit => 'Auditoría de seguridad';

  @override
  String get sidebarOther => 'Otros';

  @override
  String get sidebarTotp => 'Códigos de un uso';

  @override
  String get sidebarAttachments => 'Adjuntos';

  @override
  String get sidebarArchived => 'Archivados';

  @override
  String get sidebarTrash => 'Papelera';

  @override
  String get sidebarHome => 'Inicio';

  @override
  String get sidebarCategories => 'Categorías';

  @override
  String get sidebarTags => 'Etiquetas';

  @override
  String get sidebarNoTags => 'Sin etiquetas';

  @override
  String get sidebarAudit => 'Auditoría';

  @override
  String get sidebarSwitchVaultTooltip => 'Cambiar o desbloquear bóveda';

  @override
  String get sidebarAllUnlockedVaults => 'Todas las bóvedas desbloqueadas';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name (Bloqueada)';
  }

  @override
  String get sidebarNewVault => 'Nueva bóveda';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return 'Desbloqueadas ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => 'Bóveda principal';

  @override
  String get sidebarLocalOffline => 'Sin conexión';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return 'Desbloquear \"$name\"';
  }

  @override
  String get sidebarPinWrong => 'PIN incorrecto';

  @override
  String get sidebarMasterWrong => 'Contraseña maestra incorrecta';

  @override
  String get sidebarQuickUnlockFailed => 'Error en desbloqueo rápido';

  @override
  String get sidebarSwitchToMaster => 'Usar contraseña maestra';

  @override
  String get sidebarSwitchToPin => 'Usar PIN rápido';

  @override
  String get sidebarUnlockWithWindowsHello => 'Desbloquear con Windows Hello';

  @override
  String get sidebarUnlockWithBiometric => 'Desbloqueo biométrico';

  @override
  String get sidebarUnlocking => 'Desbloqueando...';

  @override
  String get sidebarUnlock => 'Desbloquear';

  @override
  String get labelPinCode => 'PIN';

  @override
  String get labelMasterPassword => 'Contraseña maestra';

  @override
  String get tooltipShowContent => 'Mostrar';

  @override
  String get tooltipHideContent => 'Ocultar';

  @override
  String get unlockUseMasterPassword => 'Usar contraseña maestra';

  @override
  String get unlockUsePin => 'Usar PIN';

  @override
  String get unlockWithWindowsHello => 'Desbloquear con Windows Hello';

  @override
  String get unlockWithFingerprintOrFace => 'Desbloquear con huella / rostro';

  @override
  String get unlockBiometricGeneric => 'Desbloqueo biométrico';

  @override
  String get unlockRestoreFromWebDav => 'Restaurar otra bóveda desde WebDAV';

  @override
  String unlockPendingAutofillBanner(String target) {
    return 'Autocompletando credenciales para $target';
  }

  @override
  String get unlockSwitchVaultTooltip => 'Cambiar de bóveda';

  @override
  String get unlockBlockLoadingSettings => 'Cargando ajustes de seguridad...';

  @override
  String get unlockBlockOsRebooted =>
      'Se detectó un reinicio del sistema. Introduce tu contraseña maestra.';

  @override
  String get unlockBlockAppRestarted =>
      'Introduce tu contraseña maestra tras reiniciar la aplicación.';

  @override
  String get onboardingDefaultVaultName => 'Bóveda personal';

  @override
  String get onboardingSubtitle =>
      'Sin conexión primero · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro =>
      'Todas tus contraseñas se cifran localmente sin servidor central. Configura una contraseña maestra (no se puede recuperar si la olvidas).';

  @override
  String get onboardingVaultNameLabel => 'Nombre de la bóveda';

  @override
  String get onboardingMasterPwdLabel => 'Contraseña maestra';

  @override
  String get onboardingConfirmPwdLabel => 'Confirmar contraseña maestra';

  @override
  String get onboardingPwdTooShort =>
      'La contraseña maestra debe tener al menos 8 caracteres';

  @override
  String get onboardingPwdMismatch => 'Las contraseñas no coinciden';

  @override
  String get onboardingEnableWinHello => 'Activar Windows Hello (opcional)';

  @override
  String get onboardingEnableBiometric =>
      'Activar desbloqueo por huella / rostro';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      'Puede permitir PIN del sistema; tras reiniciar el PC o la app se pedirá contraseña maestra';

  @override
  String get onboardingEnableBiometricSubtitle =>
      'Guarda la clave en el almacén de hardware del sistema (contraseña maestra tras reiniciar)';

  @override
  String get onboardingCreatingBtn => 'Derivando clave...';

  @override
  String get onboardingCreateBtn => 'Crear bóveda y comenzar';

  @override
  String get onboardingRestoreVpxBtn => 'Restaurar desde copia cifrada .vpx';

  @override
  String get onboardingRestoreWebDavBtn => 'Restaurar desde WebDAV';

  @override
  String get onboardingPickVpxTitle => 'Seleccionar copia cifrada .vpx';

  @override
  String get onboardingBackupPwdDialogTitle => 'Contraseña maestra de la copia';

  @override
  String get onboardingBackupPwdHint =>
      'Introduce la contraseña maestra de este archivo .vpx';

  @override
  String get onboardingRestoreAction => 'Restaurar';

  @override
  String onboardingRestoreFailed(String error) {
    return 'Error al restaurar: $error';
  }

  @override
  String get menuFile => 'Archivo';

  @override
  String get menuFileNewVault => 'Nueva bóveda...';

  @override
  String get menuFileImport => 'Importar contraseñas (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => 'Exportar contraseñas...';

  @override
  String get menuFileLockNow => 'Bloquear ahora';

  @override
  String get menuView => 'Ver';

  @override
  String get menuViewLight => 'Modo claro';

  @override
  String get menuViewDark => 'Modo oscuro';

  @override
  String get menuViewSystemTheme => 'Tema del sistema';

  @override
  String get menuViewSortTitle => 'Ordenar por título';

  @override
  String get menuViewSortChinese => 'Ordenar por carácter inicial chino';

  @override
  String get menuViewSortUpdated => 'Ordenar por actualización';

  @override
  String get menuViewSortCreated => 'Ordenar por creación';

  @override
  String get menuViewShowItemCount => 'Mostrar recuento de elementos';

  @override
  String get menuViewHideSensitive => 'Ocultar datos confidenciales';

  @override
  String get menuViewCategories => 'Categorías';

  @override
  String get menuViewTags => 'Etiquetas';

  @override
  String get menuViewAuditInSidebar => 'Auditoría en la barra lateral';

  @override
  String get menuViewShowOldPasswords => 'Mostrar contraseñas antiguas';

  @override
  String get menuViewOthers => 'Otros';

  @override
  String get menuViewPrevGroup => 'Grupo anterior';

  @override
  String get menuViewNextGroup => 'Siguiente grupo';

  @override
  String get menuItem => 'Elemento';

  @override
  String get menuItemDuplicate => 'Duplicar';

  @override
  String get menuItemArchive => 'Archivar';

  @override
  String get menuItemUnarchive => 'Desarchivar';

  @override
  String get menuItemTrash => 'Mover a la papelera';

  @override
  String get menuItemCopyUsername => 'Copiar usuario';

  @override
  String get menuItemCopyEmail => 'Copiar correo';

  @override
  String get menuItemCopyPassword => 'Copiar contraseña';

  @override
  String get menuItemShowPassword => 'Mostrar contraseña';

  @override
  String get menuItemHidePassword => 'Ocultar contraseña';

  @override
  String get menuItemCopyUrl => 'Copiar URL';

  @override
  String get menuItemCopyOtp => 'Copiar OTP';

  @override
  String get menuItemLaunchUrl => 'Abrir URL';

  @override
  String get menuItemChangeCategory => 'Cambiar categoría';

  @override
  String get menuItemAddToVault => 'Añadir a bóveda';

  @override
  String get menuTools => 'Herramientas';

  @override
  String get menuToolsBreachCheck => 'Comprobar filtraciones (k-anonimato)';

  @override
  String get menuHelp => 'Ayuda';

  @override
  String get menuHelpAbout => 'Acerca de VaultPass';

  @override
  String get homeCreateVaultHint => 'Nombre de bóveda (ej. Trabajo)';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• Gestor de contraseñas multiplataforma local (Argon2id + AES-256-GCM · $engine)\n• Aislamiento multibóveda, TOTP 2FA, $templateCount plantillas, sincronización WebDAV E2E y detección k-anónima de filtraciones.';
  }

  @override
  String get homeAboutEngineNative => 'Motor criptográfico nativo Rust';

  @override
  String get homeAboutEngineDart => 'Motor criptográfico compatible Dart';

  @override
  String get homeSaveCredUnknownApp => 'Aplicación desconocida';

  @override
  String get homeSaveCredUpdateTitle => 'Actualizar o guardar credenciales';

  @override
  String get homeSaveCredNewTitle => 'Guardar nuevas credenciales en VaultPass';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return ' (Cuenta: $username)';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return 'Se detectaron credenciales de \"$target\"$account.\n\nExiste el elemento \"$existingTitle\". ¿Actualizar contraseña o guardar como nuevo?';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return 'Se detectaron credenciales de \"$target\"$account.\n\n¿Guardar en la bóveda actual?';
  }

  @override
  String get homeSaveCredIgnore => 'Ignorar';

  @override
  String get homeSaveCredSaveNew => 'Guardar como nuevo';

  @override
  String get homeSaveCredUpdateBtn => 'Actualizar contraseña';

  @override
  String get homeSaveCredSaveBtn => 'Guardar';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return 'Contraseña actualizada para \"$title\"';
  }

  @override
  String get homeToolbarGeneratePwd => 'Generar';

  @override
  String get homeToolbarLockTooltip => 'Bloquear ahora';

  @override
  String get homeToolbarNavTooltip => 'Abrir navegación';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return 'Categoría de \"$title\" cambiada a \"$category\"';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count elementos';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return '\"$title\" añadido a \"$vaultName\"';
  }

  @override
  String homeDuplicatedToast(String title) {
    return '\"$title\" duplicado';
  }

  @override
  String homeUnarchivedToast(String title) {
    return '\"$title\" desarchivado';
  }

  @override
  String homeArchivedToast(String title) {
    return '\"$title\" archivado';
  }

  @override
  String homeTrashedToast(String title) {
    return '\"$title\" movido a la papelera';
  }

  @override
  String get homeInvalidUrlToast => 'No se puede abrir una URL no válida';

  @override
  String get homeTabItems => 'Elementos';

  @override
  String get homeTabTotp => 'Códigos';

  @override
  String homeClipboardBanner(int seconds) {
    return 'El portapapeles se limpiará en ${seconds}s';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return '\"$label\" copiado (se borra en ${seconds}s)';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return '\"$label\" copiado';
  }

  @override
  String get dashboardBadge => 'VaultPass Cifrado Local';

  @override
  String get dashboardSecurityScore => 'Puntuación de seguridad';

  @override
  String get dashboardScoreExcellent => 'Óptima';

  @override
  String get dashboardScoreGood => 'Buena';

  @override
  String get dashboardScoreFair => 'Media';

  @override
  String get dashboardScoreLow => 'Baja';

  @override
  String get dashboardScoreExplainLink => '¿Qué significa esta puntuación?';

  @override
  String get dashboardScoreDialogTitle =>
      'Cálculo de la puntuación de seguridad';

  @override
  String get dashboardScoreDialogBody =>
      'La puntuación evalúa la salud general de todas tus contraseñas activas:\n\n• Las contraseñas débiles, repetidas, con más de 180 días o sin 2FA reducen la puntuación.\n• Toca «Filtrada» para comprobar en línea mediante HaveIBeenPwned k-anonimato (solo se envían los primeros 5 caracteres del hash SHA-1).';

  @override
  String get dashboardTotalItems => 'Total de elementos';

  @override
  String dashboardBreachCheckedAt(String time) {
    return 'Comprobado: $time';
  }

  @override
  String get dashboardCardSuffix => 'elementos';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return 'Comprobando $completed/$total';
  }

  @override
  String get dashboardChecking => 'Comprobando...';

  @override
  String get dashboardCheckOnline => 'Comprobar';

  @override
  String get dashboardRecheck => 'Recomprobar';

  @override
  String get dashboardStrongDialogTitle => 'Elementos seguros';

  @override
  String get dashboardBreachedDialogTitle =>
      'Elementos filtrados (k-anonimato)';

  @override
  String get dashboardBreachedDialogPrivacy =>
      'Privacidad: Solo se envían los 5 primeros caracteres hex del hash SHA-1 a HaveIBeenPwned.';

  @override
  String dashboardLastCheckTime(String time) {
    return 'Última comprobación: $time';
  }

  @override
  String get dashboardWeakDialogTitle => 'Contraseñas débiles';

  @override
  String get dashboardSimilarDialogTitle => 'Contraseñas similares / repetidas';

  @override
  String get dashboardMissing2faDialogTitle => 'Sin 2FA activado';

  @override
  String get dashboardOldDialogTitle => 'Contraseñas antiguas';

  @override
  String get dashboardExpiringDialogTitle =>
      'Tarjetas y documentos por caducar';

  @override
  String get dashboardTotpCardLabel => 'Códigos 2FA';

  @override
  String get dashboardTotpDialogTitle => 'Con TOTP 2FA';

  @override
  String get dashboardTotpDialogBody =>
      'Elementos vinculados con secretos TOTP RFC 6238; pulsa para ver códigos en tiempo real.';

  @override
  String get listEmptyTrashTitle => '¿Vaciar la papelera?';

  @override
  String get listEmptyTrashBody =>
      'Todos los elementos de la papelera se eliminarán permanentemente sin posibilidad de recuperación.';

  @override
  String get listEmptyTrashConfirm => 'Eliminar para siempre';

  @override
  String listAutofillBanner(String target) {
    return 'Autocompletar: $target';
  }

  @override
  String get listSortTooltip => 'Cambiar orden';

  @override
  String get listSortPrefix => 'Ordenar por: ';

  @override
  String get listEmptyTrashState => 'La papelera está vacía';

  @override
  String get listEmptyArchivedState => 'No hay elementos archivados';

  @override
  String get listEmptyAttachmentsState => 'No hay elementos con adjuntos';

  @override
  String get listEmptyPasskeyState => 'No hay claves de acceso';

  @override
  String get listEmptyTotpState => 'No hay elementos con código de un uso';

  @override
  String get listEmptyGenericState => 'No hay elementos coincidentes';

  @override
  String itemAttachmentCount(int count) {
    return '$count adjunto(s)';
  }

  @override
  String get listCopyPasswordTooltip => 'Copiar contraseña';

  @override
  String get listCopiedPasswordToast => 'Contraseña copiada al portapapeles';

  @override
  String get detailPreviewCopyContent => 'Copiar contenido';

  @override
  String detailPreviewFailed(String error) {
    return 'Error al previsualizar adjunto: $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return 'Exportar adjunto cifrado \"$fileName\"';
  }

  @override
  String detailExportAttDone(String path) {
    return 'Descifrado y exportado en: $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return 'Error al exportar adjunto: $error';
  }

  @override
  String get detailAddAttPickerTitle =>
      'Seleccionar archivo para cifrar y adjuntar (Máx. 50 MB)';

  @override
  String get detailAttTooLarge =>
      'Un adjunto cifrado no puede superar los 50 MB';

  @override
  String detailAttAddedToast(String fileName) {
    return '\"$fileName\" cifrado y adjuntado';
  }

  @override
  String detailAttAddFailed(String error) {
    return 'Error al adjuntar: $error';
  }

  @override
  String get detailDeleteAttTitle => 'Eliminar adjunto cifrado';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return '¿Eliminar \"$fileName\"? Se borrarán sus fragmentos cifrados locales.';
  }

  @override
  String detailHistoryTitle(int count) {
    return 'Historial de contraseñas ($count)';
  }

  @override
  String get detailHistoryEmpty => 'No hay historial de cambios de contraseña';

  @override
  String get detailHistoryCopyLabel => 'Contraseña anterior';

  @override
  String get detailFavoriteTooltip => 'Favorito';

  @override
  String get detailUnfavoriteTooltip => 'Quitar de favoritos';

  @override
  String get detailMenuHistory => 'Ver historial de contraseñas';

  @override
  String get detailMenuRestore => 'Restaurar elemento';

  @override
  String get detailMenuDeletePerm => 'Eliminar permanentemente';

  @override
  String get detailMenuMoveTrash => 'Mover a la papelera';

  @override
  String get detailBackHomeTooltip => 'Volver al panel principal';

  @override
  String get detailNotFound => 'El elemento no existe o fue eliminado';

  @override
  String get detailBackHomeBtn => 'Volver al inicio';

  @override
  String get detailArchivedBanner => 'Este elemento está archivado';

  @override
  String detailBreachWarning(int count) {
    return 'Alerta de seguridad: Esta contraseña apareció $count vez/veces en brechas de datos públicas. ¡Cámbiala de inmediato!';
  }

  @override
  String detailAutofillTo(String target) {
    return 'Rellenar en $target';
  }

  @override
  String get detailTotpSubtitle => 'Código de verificación (TOTP)';

  @override
  String get detailTotpCopyLabel => 'Código 2FA';

  @override
  String detailAttHeader(int count) {
    return 'Adjuntos cifrados ($count)';
  }

  @override
  String get detailAttAddBtn => 'Añadir adjunto';

  @override
  String get detailAttEmptyHint =>
      'Sin archivos adjuntos. Añade fotos de pasaporte, claves SSH o códigos de recuperación en bloques AES-256-GCM de 64KB.';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks bloques AES-GCM · ';
  }

  @override
  String get detailAttPreviewTooltip => 'Vista previa descifrada en memoria';

  @override
  String get detailAttExportTooltip => 'Descifrar y exportar';

  @override
  String get detailAttDeleteTooltip => 'Eliminar adjunto';

  @override
  String detailLastUpdated(String time) {
    return 'Última actualización: $time';
  }

  @override
  String get assistantTitle => 'Asistente VaultPass';

  @override
  String get assistantLockTooltip => 'Bloquear bóveda';

  @override
  String get assistantExpandMainTooltip => 'Expandir ventana principal';

  @override
  String get assistantHideToTrayTooltip => 'Ocultar en bandeja (Esc)';

  @override
  String get assistantSearchHint => 'Buscar sitio / usuario / etiqueta...';

  @override
  String get assistantEmptyVault => 'No hay elementos disponibles';

  @override
  String get assistantNoMatches => 'No se encontraron coincidencias';

  @override
  String get assistantCopyAccountTooltip => 'Copiar cuenta (Ctrl+U)';

  @override
  String get assistantCopyPasswordTooltip => 'Copiar contraseña (Enter)';

  @override
  String get assistantCopyTotpTooltip => 'Copiar código 2FA (Ctrl+T)';

  @override
  String get assistantFooterHint =>
      'Enter Contraseña · Ctrl+U Cuenta · Ctrl+T 2FA · Esc Ocultar';

  @override
  String get assistantCopiedLabelPassword => 'Contraseña';

  @override
  String get assistantCopiedLabelAccount => 'Cuenta';

  @override
  String get assistantCopiedLabelTotp => 'Código 2FA';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return '$label copiado (se borra en ${seconds}s)';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return '$label copiado';
  }

  @override
  String get addItemTitle => 'Añadir elemento';

  @override
  String get addItemSearchHint => 'Buscar en todas las categorías...';

  @override
  String get addItemDefault => 'Predeterminado';

  @override
  String get addItemFromClipboard => 'Añadir desde portapapeles';

  @override
  String get addItemClipboardEmpty => 'El portapapeles está vacío';

  @override
  String get addItemClipboardNoteTitle => 'Nota del portapapeles';

  @override
  String get addItemNoMatch => 'No hay plantillas ni categorías coincidentes';

  @override
  String get addItemCreateDefaultLogin =>
      'Crear inicio de sesión predeterminado';

  @override
  String editorNewTitle(String category) {
    return 'Nuevo: $category';
  }

  @override
  String get editorEditTitle => 'Editar elemento';

  @override
  String get editorTitleLabel => 'Título *';

  @override
  String get editorTitleHint => 'ej. GitHub, Tarjeta Visa';

  @override
  String get editorTitleRequired => 'Introduce un título';

  @override
  String editorSaveFailed(String error) {
    return 'Error al guardar: $error';
  }

  @override
  String get editorDefaultLoginBadge => 'Inicio predeterminado';

  @override
  String get editorChangeTemplate => 'Cambiar plantilla';

  @override
  String get editorTargetVaultLabel => 'Guardar en bóveda';

  @override
  String get editorSectionFields => 'Campos';

  @override
  String get editorGeneratePasswordTooltip => 'Generar contraseña segura';

  @override
  String get editorImportTotpTooltip => 'Escanear / Importar 2FA';

  @override
  String get editorDeleteFieldTooltip => 'Eliminar campo';

  @override
  String get editorTotpHint =>
      'Pega secreto Base32 o enlace otpauth://totp/...';

  @override
  String get editorAddCustomField => 'Añadir campo personalizado';

  @override
  String get editorCustomFieldName => 'Nombre del campo';

  @override
  String get editorCustomFieldType => 'Tipo de campo';

  @override
  String get editorCustomFieldSensitive => 'Ocultar como dato sensible';

  @override
  String get editorAddBtn => 'Añadir';

  @override
  String get editorSectionTagsAttachments => 'Etiquetas y adjuntos';

  @override
  String get editorTagsLabel => 'Etiquetas (separadas por coma o punto y coma)';

  @override
  String get editorTagsHint => 'ej. trabajo, finanzas; frecuente';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · Pendiente de cifrar al guardar';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · $chunks bloques cifrados';
  }

  @override
  String get editorAttHint =>
      'Almacena documentos, claves SSH o códigos de recuperación en bloques AES-256-GCM de 64KB';

  @override
  String get editorTotpInvalid => 'No se detectó un secreto TOTP o QR válido';

  @override
  String get editorTotpSelectTitle => 'Seleccionar cuenta 2FA';

  @override
  String editorTotpAccountFallback(int index) {
    return 'Cuenta #$index';
  }

  @override
  String get editorTotpFilledToast => 'Configuración 2FA aplicada';

  @override
  String get fieldTypeText => 'Texto';

  @override
  String get fieldTypeEmail => 'Correo electrónico';

  @override
  String get fieldTypePhone => 'Teléfono';

  @override
  String get fieldTypePassword => 'Contraseña / Secreto';

  @override
  String get fieldTypeUrl => 'URL';

  @override
  String get fieldTypeTotp => 'Secreto TOTP';

  @override
  String get fieldTypePasskey => 'Clave de acceso';

  @override
  String get fieldTypeNote => 'Nota multilínea';

  @override
  String get fieldLabelUsername => 'Usuario / Cuenta';

  @override
  String get fieldLabelUsernameShort => 'Usuario';

  @override
  String get fieldLabelEmail => 'Correo';

  @override
  String get fieldLabelEmailFull => 'Correo electrónico';

  @override
  String get fieldLabelPhone => 'Teléfono';

  @override
  String get fieldLabelPassword => 'Contraseña';

  @override
  String get fieldLabelUrl => 'Sitio web (URL)';

  @override
  String get fieldLabelTotp => 'Código dinámico (TOTP)';

  @override
  String get fieldLabelNote => 'Notas';

  @override
  String get fieldLabelHolder => 'Titular de la tarjeta';

  @override
  String get fieldLabelCardNumber => 'Número de tarjeta';

  @override
  String get fieldLabelCardExpiry => 'Caducidad (MM/AA)';

  @override
  String get fieldLabelCvv => 'Código de seguridad (CVV)';

  @override
  String get fieldLabelCardPin => 'PIN';

  @override
  String get fieldLabelBank => 'Banco emisor';

  @override
  String get fieldLabelBankName => 'Nombre del banco';

  @override
  String get fieldLabelBankOwner => 'Titular de la cuenta';

  @override
  String get fieldLabelAccountNo => 'Número de cuenta';

  @override
  String get fieldLabelBranch => 'Sucursal / Swift';

  @override
  String get fieldLabelBankPin => 'PIN de banca en línea';

  @override
  String get fieldLabelReservedPhone => 'Teléfono registrado';

  @override
  String get fieldLabelFullName => 'Nombre completo';

  @override
  String get fieldLabelIdNumber => 'Número de documento';

  @override
  String get fieldLabelContactPhone => 'Teléfono de contacto';

  @override
  String get fieldLabelAddress => 'Dirección';

  @override
  String get fieldLabelBirthday => 'Fecha de nacimiento';

  @override
  String get fieldLabelSecureNoteContent => 'Contenido cifrado';

  @override
  String get fieldLabelProduct => 'Nombre del software';

  @override
  String get fieldLabelLicenseKey => 'Clave de licencia';

  @override
  String get fieldLabelLicenseEmail => 'Correo de licencia';

  @override
  String get fieldLabelLicenseUrl => 'Web / URL de descarga';

  @override
  String get fieldLabelExpiryDate => 'Fecha de caducidad';

  @override
  String get fieldLabelSsid => 'Nombre de red (SSID)';

  @override
  String get fieldLabelWifiPassword => 'Contraseña Wi-Fi';

  @override
  String get fieldLabelWifiSecurity => 'Tipo de cifrado';

  @override
  String get fieldLabelRouterUrl => 'URL del router';

  @override
  String get fieldLabelAdminPassword => 'Contraseña de administrador';

  @override
  String get fieldLabelPassportHolder => 'Nombre del titular';

  @override
  String get fieldLabelPassportNo => 'Número de pasaporte';

  @override
  String get fieldLabelCountry => 'País / Región emisor';

  @override
  String get fieldLabelIssuedAt => 'Fecha de emisión';

  @override
  String get fieldLabelPassportExpiry => 'Válido hasta (AAAA-MM-DD)';

  @override
  String get fieldLabelRelatedUrl => 'URL relacionada';

  @override
  String get fieldLabelHost => 'Host / IP';

  @override
  String get fieldLabelOs => 'Sistema operativo';

  @override
  String get fieldLabelLoginPassword => 'Contraseña de acceso';

  @override
  String get fieldLabelPort => 'Puerto / SSH';

  @override
  String get fieldLabelMiscAccount => 'ID / Cuenta';

  @override
  String get fieldLabelMiscSecret => 'Dato secreto';

  @override
  String get fieldLabelMiscUrl => 'Enlace relacionado';

  @override
  String get fieldLabelPasskeyRpId => 'Sitio / Dominio (RP ID)';

  @override
  String get fieldLabelPasskeyId => 'Passkey / Clave pública';

  @override
  String get fieldLabelPasskeyPrivateKey => 'Clave privada / credencial';

  @override
  String get fieldLabelPasskeyRecovery => 'Código de recuperación';

  @override
  String get strengthEnterPassword => 'Introduce una contraseña';

  @override
  String strengthPrefix(String level) {
    return 'Seguridad: $level';
  }

  @override
  String get strengthVeryWeak => 'Muy débil';

  @override
  String get strengthWeak => 'Débil';

  @override
  String get strengthFair => 'Aceptable';

  @override
  String get strengthStrong => 'Fuerte';

  @override
  String get strengthVeryStrong => 'Muy fuerte';

  @override
  String get templatePickerTitle => 'Elegir plantilla de inicio';

  @override
  String get templatePickerSearchHint =>
      'Buscar sitio o URL (ej. Google, Steam)...';

  @override
  String get templatePickerEmpty => 'No hay plantillas coincidentes';

  @override
  String get templatePickerNotFound => 'No se encontró plantilla predefinida';

  @override
  String templatePickerCreateNamed(String name) {
    return 'Crear acceso personalizado para \"$name\"';
  }

  @override
  String get templatePickerCustomTitle => 'Acceso personalizado (en blanco)';

  @override
  String get templatePickerCustomSubtitle =>
      'Introducir nombre del sitio y URL manualmente';

  @override
  String get auditTitle => 'Auditoría de seguridad';

  @override
  String get auditGoodEmpty => '¡Todo en orden! No hay elementos de riesgo';

  @override
  String get auditScoreTitle => 'Salud de contraseñas';

  @override
  String auditTotalChecked(int count) {
    return 'Analizados $count elementos con contraseña';
  }

  @override
  String get auditCardWeakTitle => 'Contraseñas débiles';

  @override
  String get auditCardWeakSubtitle => 'Menos de 10 caracteres o baja entropía';

  @override
  String get auditCardWeakGroup => 'Elementos con contraseña débil';

  @override
  String get auditCardReusedTitle => 'Contraseñas reutilizadas';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count grupo(s) compartidos entre sitios';
  }

  @override
  String get auditCardReusedGroup => 'Elementos con contraseña repetida';

  @override
  String get auditCardOldTitle => 'Contraseñas antiguas';

  @override
  String get auditCardOldSubtitle => 'Más de 180 días sin cambios';

  @override
  String get auditCardMissing2faTitle => '2FA no activado';

  @override
  String get auditCardMissing2faSubtitle =>
      'Inicios de sesión sin secreto TOTP';

  @override
  String get auditCardMissing2faGroup => 'Accesos sin 2FA';

  @override
  String get auditCardExpiringTitle => 'Tarjetas o documentos por caducar';

  @override
  String get auditCardExpiringSubtitle => 'Caducan en menos de 60 días';

  @override
  String get auditCardExpiringGroup => 'Tarjetas y documentos por caducar';

  @override
  String get browseOpenMenuTooltip => 'Abrir categorías';

  @override
  String get pwdGenTitle => 'Generador de contraseñas';

  @override
  String get pwdGenRegenerate => 'Regenerar';

  @override
  String get pwdGenUseThis => 'Usar contraseña';

  @override
  String get pwdGenCopy => 'Copiar contraseña';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return 'Copiada al portapapeles (se borra en ${seconds}s)';
  }

  @override
  String get pwdGenCopied => 'Contraseña copiada al portapapeles';

  @override
  String get pwdGenModeRandom => 'Contraseña aleatoria';

  @override
  String get pwdGenModePassphrase => 'Frase de paso';

  @override
  String get pwdGenLengthLabel => 'Longitud';

  @override
  String pwdGenLengthValue(int length) {
    return '$length car.';
  }

  @override
  String get pwdGenUppercase => 'Mayúsculas (A-Z)';

  @override
  String get pwdGenLowercase => 'Minúsculas (a-z)';

  @override
  String get pwdGenDigits => 'Números (0-9)';

  @override
  String get pwdGenSymbols => 'Símbolos (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous => 'Excluir ambiguos (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => 'Número de palabras';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count palabras';
  }

  @override
  String get pwdGenSeparatorLabel => 'Separador';

  @override
  String get pwdGenSpace => 'Espacio';

  @override
  String get pwdGenCapitalize => 'Inicial en mayúscula';

  @override
  String get pwdGenIncludeNumber => 'Añadir número aleatorio';

  @override
  String get pwdGenWordlistHint =>
      'Diccionario: EFF de 7.776 palabras (~12,9 bits/palabra)';

  @override
  String get totpScreenTitle => 'Códigos de un uso (2FA)';

  @override
  String get totpImportTooltip => 'Escanear / Importar 2FA';

  @override
  String get totpManualAddTooltip => 'Añadir acceso con TOTP manualmente';

  @override
  String get totpEmptyHint =>
      'No hay elementos con TOTP.\nEscanea un QR, captura de pantalla o pega un enlace otpauth://.';

  @override
  String totpCopiedToast(String title) {
    return 'Código 2FA de $title copiado';
  }

  @override
  String get totpSheetTitle => 'Escanear / Importar código 2FA';

  @override
  String get totpSheetCameraTitle => 'Escanear con cámara';

  @override
  String get totpSheetCameraSubtitle =>
      'Lee un QR 2FA web o migración de Google Authenticator';

  @override
  String get totpSheetClipboardTitle => 'Reconocer captura del portapapeles';

  @override
  String get totpSheetClipboardSubtitle =>
      'Haz una captura (Win+Shift+S) y toca para leer';

  @override
  String get totpSheetFileTitle => 'Leer QR desde archivo de imagen';

  @override
  String get totpSheetFileSubtitle => 'Compatible con PNG, JPG, BMP, WebP';

  @override
  String get totpSheetManualTitle => 'Pegar enlace otpauth:// o clave Base32';

  @override
  String get totpSheetManualSubtitle =>
      'También admite enlaces de migración de Google Authenticator';

  @override
  String get totpClipboardNoImage => 'No hay ninguna imagen en el portapapeles';

  @override
  String get totpClipboardNoQr => 'No se detectó ningún QR en la captura';

  @override
  String get totpPickImageTitle => 'Seleccionar imagen con QR 2FA';

  @override
  String get totpFileNoQr => 'No se detectó ningún QR en la imagen';

  @override
  String get totpManualDialogTitle => 'Pegar clave 2FA o enlace QR';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/..., otpauth-migration://... o Base32';

  @override
  String get totpManualParseBtn => 'Analizar';

  @override
  String get totpDefaultLoginTitle => 'Acceso 2FA';

  @override
  String get totpInvalidData =>
      'No se reconoció un código QR o migración 2FA válidos';

  @override
  String get totpHotpUnsupported =>
      'Token HOTP basado en contador no compatible (solo TOTP)';

  @override
  String get totpRecognizedTitle => 'Código 2FA reconocido';

  @override
  String get totpUnspecifiedIssuer => 'Proveedor no especificado';

  @override
  String get totpBindExistingBtn => 'Vincular a existente';

  @override
  String get totpCreateNewBtn => 'Crear nuevo acceso';

  @override
  String totpCreatedWith2fa(String title) {
    return '\"$title\" creado con 2FA activado';
  }

  @override
  String get totpNoBindableItems =>
      'No hay elementos disponibles para vincular';

  @override
  String get totpSelectBindTitle => 'Seleccionar elemento a vincular';

  @override
  String totpBoundToItem(String title) {
    return 'Código 2FA vinculado a \"$title\"';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Importación múltiple Google Authenticator ($count)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return 'Nota: se omitieron $count elemento(s) HOTP.';
  }

  @override
  String totpBatchImportBtn(int count) {
    return 'Importar seleccionados ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return 'Se importaron $count acceso(s) 2FA';
  }

  @override
  String get qrScannerTitle => 'Escanear QR 2FA';

  @override
  String get qrFlashOffTooltip => 'Apagar flash';

  @override
  String get qrFlashOnTooltip => 'Encender flash';

  @override
  String get qrGalleryBtn => 'Galería';

  @override
  String get qrScannerHint =>
      'Alinea el código QR 2FA o de migración dentro del marco';

  @override
  String webdavConfigTitle(String name) {
    return 'Sincronización WebDAV · $name';
  }

  @override
  String get webdavConfigInfo =>
      'Todos los datos se cifran localmente con AES-256-GCM antes de subirse a tu servidor WebDAV.';

  @override
  String get webdavPresetJianguoyun => 'Preajuste Jianguoyun';

  @override
  String get webdavPresetNextcloud => 'Ejemplo Nextcloud';

  @override
  String get webdavServerUrlLabel => 'URL del servidor WebDAV';

  @override
  String get webdavUsernameLabel => 'Usuario / Correo';

  @override
  String get webdavPasswordLabel => 'Contraseña de aplicación / WebDAV';

  @override
  String get webdavRemoteDirLabel => 'Ruta remota';

  @override
  String get webdavAutoSyncTitle => 'Sincronización automática tras cambios';

  @override
  String get webdavAutoSyncSubtitle =>
      'Sube y combina cambios automáticamente al añadir, editar o borrar';

  @override
  String get webdavTestBtn => 'Probar conexión';

  @override
  String get webdavTestSuccess => '¡Conexión WebDAV correcta!';

  @override
  String get webdavSaveAndSyncBtn => 'Guardar y sincronizar';

  @override
  String get webdavRequireUrlAndUser =>
      'Introduce la URL del servidor WebDAV y el usuario';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return 'Guardado y sincronizado: $downloaded descargados, $uploaded subidos';
  }

  @override
  String get webdavRestoreTitle => 'Restaurar bóveda desde WebDAV';

  @override
  String get webdavRestoreScanBtn =>
      'Buscar bóvedas remotas (.vpx / incremental)';

  @override
  String get webdavRestoreScanningBtn => 'Buscando...';

  @override
  String webdavRestoreFoundCount(int count) {
    return 'Se encontraron $count bóveda(s) remota(s):';
  }

  @override
  String get webdavRestoreNoFiles =>
      'No se hallaron archivos .vpx; escribe el nombre manualmente abajo';

  @override
  String get webdavRestoreManualIdLabel => 'Nombre de archivo o ID de bóveda';

  @override
  String get webdavRestoreManualIdHint => 'ej. 6f1a2b3c-... o miboveda.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => 'Contraseña maestra de la bóveda';

  @override
  String get webdavRestoreMissingId =>
      'Selecciona o escribe un ID de bóveda remoto';

  @override
  String get webdavRestoreMissingPwd =>
      'Introduce la contraseña maestra para descifrar';

  @override
  String get webdavRestoreAction => 'Descargar y abrir';

  @override
  String get webdavRestoreActionBusy => 'Restaurando...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return '\"$name\" restaurada desde WebDAV y vinculada';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return 'Ya existe ese ID localmente; importada como copia \"$name\"';
  }

  @override
  String get exportVerifyTitle => 'Verificar identidad para exportar';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return 'Bóveda: $vaultName\nFormato: $formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return 'Advertencia: $ext es texto plano sin cifrar. Todas las contraseñas y secretos TOTP serán legibles. ¡Guárdalo de forma segura y elimínalo tras migrar!';
  }

  @override
  String get exportVerifyEncryptedDesc =>
      'Vuelve a introducir la contraseña maestra antes de exportar la copia cifrada.';

  @override
  String get exportVerifyPwdLabel => 'Contraseña maestra para continuar';

  @override
  String get exportVerifyPwdWrong => 'Contraseña maestra incorrecta';

  @override
  String get exportVerifyBtn => 'Verificar y exportar';

  @override
  String get exportVerifyingBtn => 'Verificando...';

  @override
  String get exportFormatTitle => 'Exportar contraseñas — Elegir formato';

  @override
  String exportFormatSubtitle(String name, int count) {
    return 'La bóveda \"$name\" contiene $count elemento(s) activo(s):';
  }

  @override
  String get exportBadgeEncrypted => 'Cifrado';

  @override
  String get exportBadgePlaintext => 'Texto plano';

  @override
  String get exportNextVerifyBtn => 'Siguiente (Verificar contraseña)';

  @override
  String get exportLockedCancelled => 'Bóveda bloqueada; exportación cancelada';

  @override
  String exportDialogTitleEncrypted(String label) {
    return 'Exportar $label';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return 'Exportar $label (Texto plano)';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return '$label exportado en: $path';
  }

  @override
  String exportFailedToast(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'Copia cifrada VaultPass ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'Exportación $label VaultPass (Texto plano)';
  }

  @override
  String get importPickTitle => 'Seleccionar archivo (CSV / JSON / TXT)';

  @override
  String get importVpxRedirect =>
      'Es una bóveda cifrada (.vpx). Usa «Restaurar desde copia cifrada .vpx» en la pantalla de inicio.';

  @override
  String importUnsupportedExt(Object ext) {
    return 'No se puede importar .$ext. Elige un archivo CSV, JSON o TXT.';
  }

  @override
  String get importTooLarge => 'El archivo supera los 50 MB';

  @override
  String get importNoRecords =>
      'No se encontraron registros importables en el archivo';

  @override
  String importSuccessToast(int count, String format) {
    return 'Se importaron $count elemento(s) (formato: $format)';
  }

  @override
  String importFailedToast(String error) {
    return 'Error al importar: $error';
  }

  @override
  String get totpLiveCodeLabel => 'Código de un uso actual';

  @override
  String get totpInvalidConfigHint =>
      'Configuración TOTP no válida; comprueba la clave o vuelve a escanear el QR';

  @override
  String get totpMultiMigrationHint =>
      'Se detectaron varias cuentas en el QR de migración; pulsa el icono de escaneo a la derecha para elegir una o usa la pantalla TOTP para importar en lote';

  @override
  String get detailTotpSecretLabel => 'Configuración secreta TOTP';

  @override
  String get totpComputingPlaceholder => 'Generando...';

  @override
  String get settingsGroupDiagnostics => 'Diagnóstico y comentarios';

  @override
  String get settingsDiagnosticLoggingTitle =>
      'Habilitar registro de diagnóstico local';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      'Guarda errores y eventos de diagnóstico en archivos censurados (sin contraseñas, claves ni URLs)';

  @override
  String get settingsViewDiagnosticsTitle =>
      'Ver y exportar registros de diagnóstico';

  @override
  String get settingsViewDiagnosticsSubtitle =>
      'Revisa los registros censurados, expórtalos o limpia el historial';

  @override
  String get settingsGithubFeedbackTitle => 'Enviar comentarios a GitHub';

  @override
  String get settingsGithubFeedbackSubtitle =>
      'Adjunta automáticamente registros censurados e info del entorno en GitHub Issues';

  @override
  String get menuHelpDiagnostics => 'Ver registros de diagnóstico';

  @override
  String get menuHelpFeedback => 'Enviar comentarios a GitHub...';

  @override
  String get diagLogViewerTitle => 'Registros de diagnóstico';

  @override
  String get diagLogStatusEnabled => 'Registro activado';

  @override
  String get diagLogStatusDisabled => 'Registro desactivado (solo memoria)';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count entradas · $size';
  }

  @override
  String get diagLogEmptyHint =>
      'Aún no hay registros de diagnóstico. Activa el registro local y reproduce el problema para investigarlo.';

  @override
  String get diagCopyLogs => 'Copiar registros';

  @override
  String get diagLogsCopiedToast =>
      'Registros de diagnóstico censurados copiados al portapapeles';

  @override
  String get diagExportLogs => 'Exportar registros';

  @override
  String get diagExportLogsDialogTitle => 'Exportar registros de diagnóstico';

  @override
  String diagExportSuccessToast(String path) {
    return 'Registros exportados a $path';
  }

  @override
  String diagExportFailedToast(String error) {
    return 'Error al exportar registros: $error';
  }

  @override
  String get diagClearLogs => 'Limpiar registros';

  @override
  String get diagLogsClearedToast => 'Registros de diagnóstico limpiados';

  @override
  String get diagSubmitToGithub => 'Enviar a GitHub';

  @override
  String get feedbackGithubTitle => 'Enviar comentarios a GitHub';

  @override
  String get feedbackTypeBug => 'Reporte de error';

  @override
  String get feedbackTypeFeature => 'Sugerencia';

  @override
  String get feedbackTitleLabel => 'Título (opcional)';

  @override
  String get feedbackTitleHint => 'Resumen breve del problema o sugerencia';

  @override
  String get feedbackDescLabel => 'Descripción / Pasos para reproducir';

  @override
  String get feedbackDescHint =>
      'Describe lo sucedido, los pasos para reproducirlo o tu sugerencia...';

  @override
  String get feedbackIncludeLogsTitle =>
      'Importar registros automáticamente (censurados)';

  @override
  String get feedbackIncludeLogsSubtitle =>
      'Oculta contraseñas, claves, TOTP, correos, URLs y rutas de usuario antes de adjuntar';

  @override
  String get feedbackImportLogFile => 'Importar archivo de registro externo...';

  @override
  String get feedbackImportLogFileDialogTitle =>
      'Selecciona un archivo de registro';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return 'Importado $name ($lines líneas)';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return 'Error al leer el archivo de registro: $error';
  }

  @override
  String get feedbackLoggingOffBanner =>
      'El registro local está desactivado y no hay registros en memoria. Actívalo antes de reproducir el problema.';

  @override
  String get feedbackEnableLoggingNow => 'Activar ahora';

  @override
  String feedbackLogsLineCount(int lines) {
    return 'Se adjuntarán $lines líneas de registro censuradas';
  }

  @override
  String get feedbackNoLogsWillAttach =>
      'No hay registros disponibles; solo se adjuntará información del entorno';

  @override
  String get feedbackOpenGithubBtn => 'Importar y abrir GitHub';

  @override
  String get feedbackOpenedToast =>
      'Se abrió la página de GitHub y se copió el informe completo al portapapeles';

  @override
  String get feedbackOpenedTruncatedToast =>
      'Se abrió GitHub (registros truncados en la URL; el informe completo se copió al portapapeles)';

  @override
  String get feedbackLaunchFailedToast =>
      'No se pudo abrir el navegador. El informe completo se copió al portapapeles para pegarlo en GitHub Issues';

  @override
  String get editorVaultLockedError => 'La bóveda está bloqueada';

  @override
  String get editorDiscardTitle => '¿Descartar los cambios sin guardar?';

  @override
  String get editorDiscardMessage =>
      'Tienes cambios sin guardar. Si sales ahora se perderán.';

  @override
  String get editorDiscardBtn => 'Descartar';

  @override
  String get settingsAutofillOpenFailed =>
      'No se pudo abrir la configuración de autocompletado del sistema. Activa VaultPass manualmente en Ajustes del sistema.';

  @override
  String importSkippedSuffix(Object count) {
    return ' (se omitieron $count registros no válidos o eliminados)';
  }

  @override
  String get feedbackLogTooLarge => 'El archivo supera el límite de 5 MB';

  @override
  String get exportFormatVpxLabel => 'Copia cifrada (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Cifrado de extremo a extremo Argon2id + AES-256-GCM con todos los datos intactos. Recomendado para copias y migración.';

  @override
  String get exportFormatJsonLabel => 'Archivo JSON (.json)';

  @override
  String get exportFormatJsonDesc =>
      'Texto plano estructurado que conserva categorías, campos personalizados, etiquetas y favoritos.';

  @override
  String get exportFormatCsvLabel => 'Tabla CSV (.csv)';

  @override
  String get exportFormatCsvDesc =>
      'Tabla en texto plano estándar (UTF-8 con BOM para Excel), compatible con los principales gestores.';

  @override
  String get exportFormatTxtLabel => 'Texto plano (.txt)';

  @override
  String get exportFormatTxtDesc =>
      'Bloques legibles para revisión manual, impresión o reimportación en VaultPass.';

  @override
  String get templateGroupTechAndCloud => 'Tecnología y Nube';

  @override
  String get templateGroupSocial => 'Social';

  @override
  String get templateGroupShoppingAndPay => 'Compras y Pago';

  @override
  String get templateGroupGaming => 'Juegos';

  @override
  String get templateGroupMedia => 'Medios';

  @override
  String get templateGroupDevAndWork => 'Desarrollo y Trabajo';

  @override
  String get pwdWarn1 =>
      'Las filas consecutivas del teclado son fáciles de adivinar';

  @override
  String get pwdWarn2 =>
      'Los patrones cortos de teclado son fáciles de adivinar';

  @override
  String get pwdWarn3 =>
      'Los caracteres repetidos como \"aaa\" son fáciles de descifrar';

  @override
  String get pwdWarn4 => 'Los patrones repetidos son solo un poco más seguros';

  @override
  String get pwdWarn5 => 'Esta es una de las 10 contraseñas más comunes';

  @override
  String get pwdWarn6 => 'Esta es una de las 100 contraseñas más comunes';

  @override
  String get pwdWarn7 => 'Esta es una contraseña muy común';

  @override
  String get pwdWarn8 => 'Se parece a una contraseña muy utilizada';

  @override
  String get pwdWarn9 =>
      'Las secuencias como \"abc\" o \"1234\" son fáciles de adivinar';

  @override
  String get pwdWarn10 => 'Los años recientes son fáciles de adivinar';

  @override
  String get pwdWarn11 => 'Una sola palabra común es fácil de descifrar';

  @override
  String get pwdWarn12 => 'Las fechas suelen ser fáciles de adivinar';

  @override
  String get pwdWarn13 =>
      'Los nombres y apellidos solos son fáciles de adivinar';

  @override
  String get pwdWarn14 => 'Contiene un nombre o apellido común';

  @override
  String get pwdWarn15 => 'Contraseña débil de uso común';

  @override
  String get pwdWarn16 =>
      'Contiene palabras débiles, patrones de teclado o años';

  @override
  String get settingsCheckUpdateTitle => 'Buscar actualizaciones';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return 'Versión actual v$version · Comprobar GitHub Releases';
  }

  @override
  String get settingsCheckUpdateChecking => 'Buscando actualizaciones...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return 'Ya tienes la última versión (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return 'Nueva versión v$version disponible. Toca para ver detalles y descargar';
  }

  @override
  String get settingsCheckUpdateBadgeNew => 'Nueva';

  @override
  String get settingsCheckUpdateActionRetry => 'Reintentar';

  @override
  String get menuHelpCheckUpdate => 'Buscar actualizaciones...';

  @override
  String get updateDialogTitle => 'Buscar actualizaciones';

  @override
  String get updateDialogAvailableTitle => 'Actualización disponible';

  @override
  String get updateDialogUpToDateTitle => 'Actualizado';

  @override
  String get updateDialogFailedTitle => 'Error al buscar actualizaciones';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return 'Actual v$current → Última v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return 'Publicado: $date';
  }

  @override
  String get updateDialogReleaseNotesLabel => 'Notas de la versión';

  @override
  String get updateDialogNoReleaseNotes =>
      'No hay notas de la versión para este lanzamiento.';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return 'Descargar ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => 'Abrir GitHub Releases';

  @override
  String get updateDialogRecheckBtn => 'Volver a comprobar';

  @override
  String updateUpToDateToast(String version) {
    return 'Ya tienes la versión más reciente (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast =>
      'No se pudo abrir el navegador. Enlace de descarga copiado al portapapeles';

  @override
  String get updateErrorNetwork =>
      'Error de red: no se puede conectar con GitHub';

  @override
  String get updateErrorTimeout =>
      'Se agotó el tiempo de espera. Inténtalo de nuevo más tarde';

  @override
  String get updateErrorRateLimited =>
      'Se alcanzó el límite de la API de GitHub. Inténtalo más tarde';

  @override
  String get updateErrorNoRelease => 'Aún no hay versiones publicadas';

  @override
  String updateErrorHttp(int code) {
    return 'El servicio devolvió un error (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse =>
      'No se pudo procesar la información de actualización';
}
