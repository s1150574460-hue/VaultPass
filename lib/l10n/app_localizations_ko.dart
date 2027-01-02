// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => '취소';

  @override
  String get actionConfirm => '확인';

  @override
  String get actionSave => '저장';

  @override
  String get actionSaving => '저장 중...';

  @override
  String get actionClose => '닫기';

  @override
  String get actionDelete => '삭제';

  @override
  String get actionCreate => '만들기';

  @override
  String get actionEdit => '편집';

  @override
  String get actionCopy => '복사';

  @override
  String get actionGotIt => '확인';

  @override
  String get actionNewItem => '새 항목';

  @override
  String get actionFill => '채우기';

  @override
  String get actionSearch => '검색';

  @override
  String get actionAll => '전체';

  @override
  String get actionPopular => '인기';

  @override
  String get actionClear => '비우기';

  @override
  String get trayShowMainWindow => 'VaultPass 메인 창 열기';

  @override
  String get trayFloatingAssistant => '플로팅 빠른 도우미 (Ctrl+Alt+V)';

  @override
  String get trayLockNow => '지금 보관함 잠그기';

  @override
  String get trayExitApp => 'VaultPass 종료';

  @override
  String get browserPairingTitle => '브라우저 확장 프로그램 보안 페어링';

  @override
  String browserPairingClient(String clientName) {
    return '클라이언트: $clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return '출처: $origin';
  }

  @override
  String get browserPairingInstruction =>
      '브라우저 확장 프로그램 팝업에 아래 6자리 동적 페어링 코드를 입력하여 X25519 키 교환을 완료하세요:';

  @override
  String browserPairingAttempts(int attempts) {
    return '남은 시도 횟수: $attempts (2분간 유효)';
  }

  @override
  String get browserPairingReject => '거부 / 페어링 취소';

  @override
  String get settingsTitle => '설정';

  @override
  String get settingsTitleSync => '설정 및 동기화';

  @override
  String get settingsCloseTooltip => '설정 닫기';

  @override
  String get settingsSectionSecurity => '보안 및 자동 완성';

  @override
  String get settingsSectionVaults => '보관함 관리';

  @override
  String get settingsSectionBrowserIpc => '브라우저 확장 및 보안 IPC';

  @override
  String get settingsSectionBackup => '백업 및 마이그레이션';

  @override
  String get settingsSectionAppearance => '화면 및 정보';

  @override
  String get settingsSwitchOn => '켜짐';

  @override
  String get settingsSwitchOff => '꺼짐';

  @override
  String get settingsGroupDesktopRuntime => '데스크톱 및 실행';

  @override
  String get settingsGroupSecurityLock => '보안 및 잠금';

  @override
  String get settingsGroupAppearanceTools => '화면 및 도구';

  @override
  String get settingsGroupAbout => '정보';

  @override
  String get settingsAndroidAutofillTitle => 'Android 시스템 자동 완성 서비스';

  @override
  String get settingsAndroidAutofillEnabled => '사용 중';

  @override
  String get settingsAndroidAutofillDisabled => '비활성화됨 (눌러서 시스템 설정 열기)';

  @override
  String get settingsAndroidAutofillRefresh => '상태 새로고침';

  @override
  String get settingsAndroidAutofillGoEnable => '활성화하기';

  @override
  String get settingsLaunchAtStartup => 'Windows 시작 시 자동 실행';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      'Windows 로그인 시 백그라운드 트레이로 VaultPass 자동 시작';

  @override
  String get settingsLaunchAtStartupFailed =>
      '시작 프로그램 등록에 실패했습니다. 권한이나 보안 소프트웨어를 확인하세요.';

  @override
  String get settingsMinimizeToTray => '창 닫을 때 시스템 트레이로 최소화';

  @override
  String get settingsMinimizeToTraySubtitle =>
      '백그라운드 트레이에 상주하며 트레이 아이콘 또는 Ctrl+Alt+V로 언제든 호출';

  @override
  String get settingsGlobalHotkey => '전역 단축키로 빠른 도우미 호출 (Ctrl+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      '어느 앱에서나 Ctrl+Alt+V를 눌러 계정, 비밀번호, 2FA 코드를 빠르게 검색 및 복사';

  @override
  String get settingsGlobalHotkeyFailed =>
      '전역 단축키 Ctrl+Alt+V 등록에 실패했습니다. 다른 프로그램에서 사용 중일 수 있습니다.';

  @override
  String get settingsOpenFloatingAssistant => '데스크톱 플로팅 도우미 열기';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      '항상 위 컴팩트 창으로 전환 (Esc 키로 트레이에 숨기기)';

  @override
  String get settingsLockOnSystemLock => '시스템 잠금 또는 절전 시 자동 잠금';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      'Win+L 잠금, 데스크톱 전환 또는 절전/최대 절전 모드 시 즉시 보관함 잠금';

  @override
  String get settingsFlagSecureAndroid => '스크린샷 및 최근 앱 미리보기 차단';

  @override
  String get settingsFlagSecureWindows => '화면 캡처 및 녹화 방지';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      'Android FLAG_SECURE를 활성화하여 민감한 화면 보호';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      'Windows 창 캡처 방지 활성화 (원격 데스크톱/가상 디스플레이 사용 시 끄세요)';

  @override
  String get settingsRequireMasterOnStart => '앱 시작 시 매번 마스터 비밀번호 확인';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      '앱 재시작 시 PIN / 생체 인증 잠금 해제 금지 (OS 재부팅 후에는 항상 필수)';

  @override
  String get settingsAutoLockTitle => '비활성 시 자동 잠금';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes분';
  }

  @override
  String get settingsNever => '안 함';

  @override
  String get settingsClipboardClearTitle => '클립보드 자동 지우기';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds초';
  }

  @override
  String settingsCurrentVault(String name) {
    return '현재 보관함 ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return '전체 보관함 관리 ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle =>
      'Windows Hello 빠른 잠금 해제 (장치 PIN 포함)';

  @override
  String get settingsBiometricMobileTitle => '지문 / 얼굴 잠금 해제';

  @override
  String get settingsBackingDisabledAndroid =>
      'Keystore + 생체 인식 하드웨어로 키 보호 (재부팅 후 마스터 비밀번호 필수)';

  @override
  String get settingsBackingDisabledDesktop =>
      'TPM / CNG 내보내기 불가 키로 자격 증명 보호 (재부팅 후 마스터 비밀번호 필수)';

  @override
  String get settingsBackingStrongbox =>
      'StrongBox 보안 칩 바인딩 (OS 재부팅 후 마스터 비밀번호 필수)';

  @override
  String get settingsBackingTee =>
      'Android TEE 하드웨어 키스토어 바인딩 (OS 재부팅 후 마스터 비밀번호 필수)';

  @override
  String get settingsBackingTpmCng =>
      'Windows TPM 2.0 하드웨어 바인딩 (OS 재부팅 후 마스터 비밀번호 필수)';

  @override
  String get settingsBackingSoftwareCng =>
      'Windows CNG 내보내기 불가 키 (TPM 없음; 재부팅 후 마스터 비밀번호 필수)';

  @override
  String get settingsBackingLegacy =>
      '레거시 호환 모드 (껐다가 다시 켜서 하드웨어 암호화로 업그레이드 권장)';

  @override
  String get settingsBackingDefault => 'OS 재부팅 후에는 항상 마스터 비밀번호 확인이 필요합니다';

  @override
  String get settingsQuickPinTitle => '빠른 PIN 잠금 해제';

  @override
  String get settingsQuickPinEnabledSubtitle =>
      '사용 중 (자동 잠금 후 PIN으로 바로 잠금 해제 가능)';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      '4~16자리 앱 내 PIN을 설정하여 자동 잠금 후 시스템 창 없이 바로 해제';

  @override
  String get settingsQuickPinDisabledToast => '빠른 PIN 잠금 해제가 비활성화되었습니다';

  @override
  String get settingsQuickPinChange => '빠른 PIN 변경';

  @override
  String get settingsQuickPinSetupTitle => '빠른 PIN 설정';

  @override
  String get settingsQuickPinChangeTitle => '빠른 PIN 변경';

  @override
  String get settingsQuickPinInputLabel => '새 PIN 입력 (4~16자리)';

  @override
  String get settingsQuickPinConfirmLabel => 'PIN 확인';

  @override
  String get settingsQuickPinLengthError => 'PIN은 공백이 아닌 4~16자리여야 합니다';

  @override
  String get settingsQuickPinMismatchError => '입력한 PIN이 일치하지 않습니다';

  @override
  String get settingsQuickPinSavedToast => '빠른 PIN이 저장되었습니다';

  @override
  String get settingsChangeMasterPassword => '마스터 비밀번호 변경';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return '「$name」 마스터 비밀번호 변경';
  }

  @override
  String get settingsCurrentMasterPassword => '현재 마스터 비밀번호';

  @override
  String get settingsNewMasterPassword => '새 마스터 비밀번호 (8자 이상)';

  @override
  String get settingsConfirmNewMasterPassword => '새 마스터 비밀번호 확인';

  @override
  String get settingsConfirmChange => '변경 확인';

  @override
  String get settingsNewPasswordMismatchError => '새 비밀번호는 8자 이상이며 서로 일치해야 합니다';

  @override
  String get settingsMasterPasswordUpdated => '마스터 비밀번호가 업데이트되었습니다';

  @override
  String get settingsWebDavConfig => 'WebDAV 클라우드 동기화 설정';

  @override
  String get settingsWebDavNeverSynced => '동기화 기록 없음';

  @override
  String settingsWebDavLastSynced(String time) {
    return '마지막 동기화: $time';
  }

  @override
  String get settingsSyncNow => '지금 이 보관함 동기화';

  @override
  String get settingsSyncIncrementalDone => '증분 동기화 완료';

  @override
  String get settingsSyncDone => '동기화 완료';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return ', 첨부 ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix: 다운로드 $downloaded개, 업로드 $uploaded개$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return '동기화 실패: $error';
  }

  @override
  String get settingsCreateVaultMulti => '새 보관함 만들기 (다중 보관함 격리)';

  @override
  String get settingsCreateVaultTitle => '새 보관함 만들기';

  @override
  String get settingsCreateVaultNameHint => '보관함 이름 (예: 회사, 가족)';

  @override
  String get settingsMasterPwdMin8 => '마스터 비밀번호 (8자 이상)';

  @override
  String get settingsMasterPwdMin8Error => '마스터 비밀번호는 최소 8자 이상이어야 합니다';

  @override
  String get settingsRestoreFromWebDav => 'WebDAV에서 보관함 검색 및 복원';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return '잠금 해제됨 ($count개)';
  }

  @override
  String get settingsVaultLockedStatus => '잠김';

  @override
  String get settingsVaultUnlockTooltip => '보관함 잠금 해제';

  @override
  String get settingsVaultSetPrimaryTooltip => '기본 보기로 전환';

  @override
  String get settingsVaultRenameTooltip => '이름 바꾸기';

  @override
  String get settingsVaultDeleteTooltip => '보관함 삭제';

  @override
  String get settingsRenameVaultTitle => '보관함 이름 바꾸기';

  @override
  String get settingsRenameVaultLabel => '새 보관함 이름';

  @override
  String get settingsVaultNameEmptyError => '보관함 이름을 입력하세요';

  @override
  String settingsVaultRenamedToast(String name) {
    return '「$name」(으)로 이름이 변경되었습니다';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return '보관함「$name」삭제';
  }

  @override
  String get settingsDeleteVaultWarning =>
      '이 장치의 보관함 파일 및 로컬 생체 인식/WebDAV 자격 증명이 영구 삭제되며 복구할 수 없습니다(WebDAV 클라우드 백업은 삭제되지 않음).';

  @override
  String get settingsDeleteVaultEnterPwd => '삭제를 확인하려면 마스터 비밀번호를 입력하세요';

  @override
  String get settingsDeleteVaultEnterPwdRequired => '확인을 위해 마스터 비밀번호를 입력하세요';

  @override
  String get settingsDeleteVaultVerifyFailed => '마스터 비밀번호 확인 실패';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return '삭제를 확인하려면 「$name」을(를) 입력하세요';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return '보관함 이름 「$name」을(를) 정확히 입력하세요';
  }

  @override
  String get settingsDeleteVaultVerifying => '확인 중...';

  @override
  String get settingsDeleteVaultConfirm => '삭제 확인';

  @override
  String settingsVaultDeletedToast(String name) {
    return '보관함「$name」이(가) 삭제되었습니다';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle => 'Chrome / Edge / Firefox 확장 프로그램 통신 설정';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM 준비됨';

  @override
  String get settingsNmhMissing => 'vaultpass-nmh.exe를 찾을 수 없습니다 (빌드 후 등록하세요)';

  @override
  String get settingsNmhButton => 'Host 등록';

  @override
  String get settingsNmhDialogTitle => '브라우저 Native Messaging Host 등록';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox 확장(vaultpass@vaultpass.app)은 별도 ID 없이 자동 등록됩니다.\n• Chrome / Edge는 확장 관리 페이지에서 browser_extension 폴더를 로드한 뒤 32자리 확장 ID를 아래에 입력하세요(쉼표로 구분).';

  @override
  String get settingsNmhDialogFieldLabel => 'Chrome / Edge 확장 ID (32자리, 선택)';

  @override
  String get settingsNmhDialogFieldHint =>
      '예: abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => '설정 저장 및 등록';

  @override
  String get settingsPairedBrowsersGroup => '페어링된 브라우저';

  @override
  String get settingsNoPairedBrowsers => '페어링된 브라우저 없음';

  @override
  String get settingsNoPairedBrowsersSubtitle =>
      '브라우저 확장에서 연결하면 6자리 페어링 코드가 표시됩니다';

  @override
  String get settingsRevokeAuth => '권한 취소';

  @override
  String get settingsImportExportGroup => '가져오기 및 내보내기';

  @override
  String get settingsImportPasswords => '비밀번호 파일 가져오기 (CSV / JSON / TXT)';

  @override
  String get settingsImportPasswordsSubtitle =>
      'Enpass, Chrome, Bitwarden 및 VaultPass 내보내기 지원';

  @override
  String get settingsExportPasswords => '비밀번호 내보내기 (파일 형식 선택)';

  @override
  String get settingsExportPasswordsSubtitle =>
      '암호화 .vpx 백업 및 .json / .csv / .txt 지원 (마스터 비밀번호 필요)';

  @override
  String get settingsThemeTitle => '테마';

  @override
  String get settingsThemeSystem => '시스템 설정 따르기';

  @override
  String get settingsThemeLight => '라이트';

  @override
  String get settingsThemeDark => '다크';

  @override
  String get settingsAccentTitle => '강조 색상';

  @override
  String get settingsAccentBlue => '볼트 블루';

  @override
  String get settingsAccentIndigo => '인디고';

  @override
  String get settingsAccentEmerald => '에메랄드';

  @override
  String get settingsAccentTeal => '틸';

  @override
  String get settingsLanguage => '언어';

  @override
  String get settingsLanguageSubtitle => '앱 표시 언어를 즉시 전환합니다';

  @override
  String get languageFollowSystem => '시스템 설정 따르기';

  @override
  String get settingsPasswordGeneratorTitle => '강력한 비밀번호 생성기';

  @override
  String get settingsPasswordGeneratorSubtitle => '고엔트로피 무작위 비밀번호 및 암호문 생성';

  @override
  String get settingsAboutTitle => 'VaultPass 크로스 플랫폼 비밀번호 관리자';

  @override
  String get settingsAboutEngineNative => 'Rust 네이티브 암호화 엔진 (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart => 'Dart 호환 암호화 엔진';

  @override
  String get categoryLogin => '로그인';

  @override
  String get categoryCreditCard => '신용카드';

  @override
  String get categoryIdentity => '신원 정보';

  @override
  String get categorySecureNote => '보안 메모';

  @override
  String get categoryPassword => '비밀번호';

  @override
  String get categoryBankAccount => '금융 / 은행';

  @override
  String get categoryLicense => '라이선스';

  @override
  String get categoryPassport => '여행 / 여권';

  @override
  String get categoryComputer => '컴퓨터';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get categoryMisc => '기타';

  @override
  String get categoryPasskey => '패스키';

  @override
  String get auditStrongLabel => '매우 안전';

  @override
  String get auditStrongDesc => '중복이나 노후화 위험이 없는 강력한 비밀번호';

  @override
  String get auditBreachedLabel => '유출됨';

  @override
  String get auditBreachedDesc => '공개 데이터 유출 기록에서 발견된 비밀번호';

  @override
  String get auditWeakLabel => '취약';

  @override
  String get auditWeakDesc => '10자 미만이거나 엔트로피가 낮은 비밀번호';

  @override
  String get auditSimilarLabel => '유사 / 중복';

  @override
  String get auditSimilarDesc => '다른 항목과 중복되거나 매우 유사한 비밀번호';

  @override
  String get auditOldLabel => '오래됨';

  @override
  String get auditOldDesc => '180일 이상 변경하지 않은 비밀번호';

  @override
  String get auditMissing2faLabel => '2FA 미설정';

  @override
  String get auditMissing2faDesc => '일회용 인증 코드가 연결되지 않은 로그인';

  @override
  String get auditExpiringLabel => '만료 임박';

  @override
  String get auditExpiringDesc => '60일 이내 만료되거나 만료된 카드 및 신분증';

  @override
  String get sortTitle => '제목';

  @override
  String get sortChineseFirstChar => '중국어 첫 글자';

  @override
  String get sortUpdatedAt => '수정 시간';

  @override
  String get sortCreatedAt => '생성 시간';

  @override
  String get browseAllItems => '모든 항목';

  @override
  String get browseFavorites => '즐겨찾기';

  @override
  String get browseCategory => '카테고리';

  @override
  String get browseAudit => '보안 감사';

  @override
  String get sidebarOther => '기타';

  @override
  String get sidebarTotp => '일회용 코드';

  @override
  String get sidebarAttachments => '첨부 파일';

  @override
  String get sidebarArchived => '보관됨';

  @override
  String get sidebarTrash => '휴지통';

  @override
  String get sidebarHome => '홈';

  @override
  String get sidebarCategories => '카테고리';

  @override
  String get sidebarTags => '태그';

  @override
  String get sidebarNoTags => '태그 없음';

  @override
  String get sidebarAudit => '감사';

  @override
  String get sidebarSwitchVaultTooltip => '보관함 전환 또는 잠금 해제';

  @override
  String get sidebarAllUnlockedVaults => '잠금 해제된 모든 보관함';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name (잠김)';
  }

  @override
  String get sidebarNewVault => '새 보관함';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return '전체 해제됨 ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => '기본 보관함';

  @override
  String get sidebarLocalOffline => '오프라인';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return '「$name」 잠금 해제';
  }

  @override
  String get sidebarPinWrong => 'PIN이 올바르지 않습니다';

  @override
  String get sidebarMasterWrong => '마스터 비밀번호가 올바르지 않습니다';

  @override
  String get sidebarQuickUnlockFailed => '빠른 잠금 해제 실패';

  @override
  String get sidebarSwitchToMaster => '마스터 비밀번호로 해제';

  @override
  String get sidebarSwitchToPin => '빠른 PIN으로 해제';

  @override
  String get sidebarUnlockWithWindowsHello => 'Windows Hello로 해제';

  @override
  String get sidebarUnlockWithBiometric => '생체 인식으로 해제';

  @override
  String get sidebarUnlocking => '잠금 해제 중...';

  @override
  String get sidebarUnlock => '잠금 해제';

  @override
  String get labelPinCode => 'PIN 코드';

  @override
  String get labelMasterPassword => '마스터 비밀번호';

  @override
  String get tooltipShowContent => '표시';

  @override
  String get tooltipHideContent => '숨기기';

  @override
  String get unlockUseMasterPassword => '마스터 비밀번호로 잠금 해제';

  @override
  String get unlockUsePin => 'PIN으로 잠금 해제';

  @override
  String get unlockWithWindowsHello => 'Windows Hello로 잠금 해제';

  @override
  String get unlockWithFingerprintOrFace => '지문 / 얼굴 인식으로 잠금 해제';

  @override
  String get unlockBiometricGeneric => '생체 인식으로 잠금 해제';

  @override
  String get unlockRestoreFromWebDav => 'WebDAV에서 다른 보관함 복원';

  @override
  String unlockPendingAutofillBanner(String target) {
    return '$target 자동 완성 대기 중';
  }

  @override
  String get unlockSwitchVaultTooltip => '보관함 전환';

  @override
  String get unlockBlockLoadingSettings => '보안 설정 불러오는 중...';

  @override
  String get unlockBlockOsRebooted =>
      '시스템 재부팅이 감지되었습니다. 마스터 비밀번호를 입력해 잠금 해제하세요';

  @override
  String get unlockBlockAppRestarted => '앱 재시작 후 보안을 위해 마스터 비밀번호를 입력하세요';

  @override
  String get onboardingDefaultVaultName => '개인 보관함';

  @override
  String get onboardingSubtitle => '오프라인 우선 · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro =>
      '모든 비밀번호는 중앙 서버 없이 로컬에 암호화 저장됩니다. 마스터 비밀번호를 설정하세요(분실 시 복구 불가).';

  @override
  String get onboardingVaultNameLabel => '보관함 이름';

  @override
  String get onboardingMasterPwdLabel => '마스터 비밀번호 설정';

  @override
  String get onboardingConfirmPwdLabel => '마스터 비밀번호 확인';

  @override
  String get onboardingPwdTooShort => '마스터 비밀번호는 최소 8자 이상을 권장합니다';

  @override
  String get onboardingPwdMismatch => '비밀번호가 일치하지 않습니다';

  @override
  String get onboardingEnableWinHello => 'Windows Hello 빠른 잠금 해제 사용 (선택)';

  @override
  String get onboardingEnableBiometric => '지문 / 얼굴 인식 빠른 잠금 해제 사용';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      '시스템 PIN 해제가 허용될 수 있으며, PC나 앱 재시작 시 마스터 비밀번호가 필요합니다';

  @override
  String get onboardingEnableBiometricSubtitle =>
      '하드웨어 키스토어에 인증 정보 저장 (재부팅 후 마스터 비밀번호 필수)';

  @override
  String get onboardingCreatingBtn => '키 파생 중...';

  @override
  String get onboardingCreateBtn => '보관함 만들고 시작';

  @override
  String get onboardingRestoreVpxBtn => '.vpx 암호화 백업에서 복원';

  @override
  String get onboardingRestoreWebDavBtn => 'WebDAV 클라우드에서 복원';

  @override
  String get onboardingPickVpxTitle => '.vpx 암호화 백업 파일 선택';

  @override
  String get onboardingBackupPwdDialogTitle => '백업 마스터 비밀번호 입력';

  @override
  String get onboardingBackupPwdHint => '이 .vpx 보관함의 마스터 비밀번호 입력';

  @override
  String get onboardingRestoreAction => '복원';

  @override
  String onboardingRestoreFailed(String error) {
    return '복원 실패: $error';
  }

  @override
  String get menuFile => '파일';

  @override
  String get menuFileNewVault => '새 보관함...';

  @override
  String get menuFileImport => '비밀번호 가져오기 (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => '비밀번호 내보내기...';

  @override
  String get menuFileLockNow => '지금 잠그기';

  @override
  String get menuView => '보기';

  @override
  String get menuViewLight => '라이트 모드';

  @override
  String get menuViewDark => '다크 모드';

  @override
  String get menuViewSystemTheme => '시스템 테마 따르기';

  @override
  String get menuViewSortTitle => '제목순 정렬';

  @override
  String get menuViewSortChinese => '중국어 첫 글자순 정렬';

  @override
  String get menuViewSortUpdated => '수정 시간순 정렬';

  @override
  String get menuViewSortCreated => '생성 시간순 정렬';

  @override
  String get menuViewShowItemCount => '항목 수 표시';

  @override
  String get menuViewHideSensitive => '민감한 정보 숨기기';

  @override
  String get menuViewCategories => '카테고리';

  @override
  String get menuViewTags => '태그';

  @override
  String get menuViewAuditInSidebar => '사이드바에 감사 표시';

  @override
  String get menuViewShowOldPasswords => '오래된 비밀번호 표시';

  @override
  String get menuViewOthers => '기타';

  @override
  String get menuViewPrevGroup => '이전 그룹';

  @override
  String get menuViewNextGroup => '다음 그룹';

  @override
  String get menuItem => '항목';

  @override
  String get menuItemDuplicate => '복제';

  @override
  String get menuItemArchive => '보관';

  @override
  String get menuItemUnarchive => '보관 해제';

  @override
  String get menuItemTrash => '휴지통으로 이동';

  @override
  String get menuItemCopyUsername => '사용자 이름 복사';

  @override
  String get menuItemCopyEmail => '이메일 복사';

  @override
  String get menuItemCopyPassword => '비밀번호 복사';

  @override
  String get menuItemShowPassword => '비밀번호 표시';

  @override
  String get menuItemHidePassword => '비밀번호 숨기기';

  @override
  String get menuItemCopyUrl => 'URL 복사';

  @override
  String get menuItemCopyOtp => 'OTP 복사';

  @override
  String get menuItemLaunchUrl => 'URL 열기';

  @override
  String get menuItemChangeCategory => '카테고리 변경';

  @override
  String get menuItemAddToVault => '보관함에 추가';

  @override
  String get menuTools => '도구';

  @override
  String get menuToolsBreachCheck => '온라인 유출 검사 (k-익명)';

  @override
  String get menuHelp => '도움말';

  @override
  String get menuHelpAbout => 'VaultPass 정보';

  @override
  String get homeCreateVaultHint => '보관함 이름 (예: 회사)';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• 오프라인 우선 크로스 플랫폼 비밀번호 관리자 (Argon2id + AES-256-GCM · $engine)\n• 다중 보관함 격리, TOTP 2FA, $templateCount개 로그인 템플릿, WebDAV 종단간 암호화 동기화 및 k-익명 유출 검사 지원.';
  }

  @override
  String get homeAboutEngineNative => 'Rust 네이티브 암호화 엔진';

  @override
  String get homeAboutEngineDart => 'Dart 호환 암호화 엔진';

  @override
  String get homeSaveCredUnknownApp => '알 수 없는 앱';

  @override
  String get homeSaveCredUpdateTitle => '자격 증명 업데이트 또는 저장';

  @override
  String get homeSaveCredNewTitle => '새 자격 증명을 VaultPass에 저장';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return ' (계정: $username)';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return '「$target」에서 로그인 자격 증명$account이(가) 감지되었습니다.\n\n기존 항목 「$existingTitle」의 비밀번호를 업데이트하거나 새 항목으로 저장하시겠습니까?';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return '「$target」에서 로그인 자격 증명$account이(가) 감지되었습니다.\n\n현재 보관함에 저장하시겠습니까?';
  }

  @override
  String get homeSaveCredIgnore => '무시';

  @override
  String get homeSaveCredSaveNew => '새 항목으로 저장';

  @override
  String get homeSaveCredUpdateBtn => '비밀번호 업데이트';

  @override
  String get homeSaveCredSaveBtn => '저장';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return '「$title」의 비밀번호를 업데이트했습니다';
  }

  @override
  String get homeToolbarGeneratePwd => '생성';

  @override
  String get homeToolbarLockTooltip => '지금 잠그기';

  @override
  String get homeToolbarNavTooltip => '탐색 메뉴 열기';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return '「$title」의 카테고리를 「$category」(으)로 변경했습니다';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count개 항목';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return '「$title」을(를) 보관함「$vaultName」에 추가했습니다';
  }

  @override
  String homeDuplicatedToast(String title) {
    return '「$title」을(를) 복제했습니다';
  }

  @override
  String homeUnarchivedToast(String title) {
    return '「$title」의 보관을 해제했습니다';
  }

  @override
  String homeArchivedToast(String title) {
    return '「$title」을(를) 보관했습니다';
  }

  @override
  String homeTrashedToast(String title) {
    return '「$title」을(를) 휴지통으로 이동했습니다';
  }

  @override
  String get homeInvalidUrlToast => '유효하지 않은 URL을 열 수 없습니다';

  @override
  String get homeTabItems => '항목';

  @override
  String get homeTabTotp => '인증 코드';

  @override
  String homeClipboardBanner(int seconds) {
    return '클립보드의 민감한 데이터가 $seconds초 후 자동 삭제됩니다';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return '「$label」 복사됨 ($seconds초 후 자동 삭제)';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return '「$label」 복사됨';
  }

  @override
  String get dashboardBadge => 'VaultPass 오프라인 암호화 버전';

  @override
  String get dashboardSecurityScore => '보안 점수';

  @override
  String get dashboardScoreExcellent => '우수';

  @override
  String get dashboardScoreGood => '양호';

  @override
  String get dashboardScoreFair => '보통';

  @override
  String get dashboardScoreLow => '낮음';

  @override
  String get dashboardScoreExplainLink => '이 점수는 무엇을 의미하나요?';

  @override
  String get dashboardScoreDialogTitle => '보안 점수 계산 안내';

  @override
  String get dashboardScoreDialogBody =>
      '보안 점수는 활성 비밀번호 항목의 전반적인 안전성을 기반으로 계산됩니다:\n\n• 취약한 비밀번호, 중복/유사 비밀번호, 180일 이상 미변경, 2FA 미설정은 점수를 낮춥니다.\n• 「유출됨」 카드를 눌러 HaveIBeenPwned k-익명 프로토콜로 유출 여부를 확인할 수 있습니다(SHA-1 해시 앞 5자리만 전송됨).';

  @override
  String get dashboardTotalItems => '전체 항목';

  @override
  String dashboardBreachCheckedAt(String time) {
    return '유출 검사: $time';
  }

  @override
  String get dashboardCardSuffix => '항목';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return '검사 중 $completed/$total';
  }

  @override
  String get dashboardChecking => '검사 중...';

  @override
  String get dashboardCheckOnline => '온라인 검사';

  @override
  String get dashboardRecheck => '다시 검사';

  @override
  String get dashboardStrongDialogTitle => '매우 안전한 항목';

  @override
  String get dashboardBreachedDialogTitle => '유출된 항목 (k-익명 검사)';

  @override
  String get dashboardBreachedDialogPrivacy =>
      '개인정보 보호: SHA-1 해시 앞 5자리만 전송되며 전체 비교는 로컬에서 수행됩니다.';

  @override
  String dashboardLastCheckTime(String time) {
    return '마지막 검사: $time';
  }

  @override
  String get dashboardWeakDialogTitle => '취약한 비밀번호';

  @override
  String get dashboardSimilarDialogTitle => '유사 / 중복 비밀번호';

  @override
  String get dashboardMissing2faDialogTitle => '2FA 미설정';

  @override
  String get dashboardOldDialogTitle => '오래된 비밀번호';

  @override
  String get dashboardExpiringDialogTitle => '만료 임박 카드 및 신분증';

  @override
  String get dashboardTotpCardLabel => '동적 인증 코드';

  @override
  String get dashboardTotpDialogTitle => 'TOTP 2FA 지원';

  @override
  String get dashboardTotpDialogBody =>
      'RFC 6238 TOTP 시크릿이 연결된 항목입니다. 눌러서 실시간 6/8자리 일회용 코드를 확인하세요.';

  @override
  String get listEmptyTrashTitle => '휴지통을 비우시겠습니까?';

  @override
  String get listEmptyTrashBody => '휴지통의 모든 항목이 영구적으로 삭제되며 복구할 수 없습니다.';

  @override
  String get listEmptyTrashConfirm => '영구 삭제';

  @override
  String listAutofillBanner(String target) {
    return '자동 완성: $target';
  }

  @override
  String get listSortTooltip => '정렬 방식 변경';

  @override
  String get listSortPrefix => '정렬 기준: ';

  @override
  String get listEmptyTrashState => '휴지통이 비어 있습니다';

  @override
  String get listEmptyArchivedState => '보관된 항목이 없습니다';

  @override
  String get listEmptyAttachmentsState => '첨부 파일이 있는 항목이 없습니다';

  @override
  String get listEmptyPasskeyState => '패스키 항목이 없습니다';

  @override
  String get listEmptyTotpState => '일회용 코드 항목이 없습니다';

  @override
  String get listEmptyGenericState => '일치하는 항목이 없습니다';

  @override
  String itemAttachmentCount(int count) {
    return '첨부 파일 $count개';
  }

  @override
  String get listCopyPasswordTooltip => '비밀번호 복사';

  @override
  String get listCopiedPasswordToast => '비밀번호가 클립보드에 복사되었습니다';

  @override
  String get detailPreviewCopyContent => '내용 복사';

  @override
  String detailPreviewFailed(String error) {
    return '첨부 파일 미리보기 실패: $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return '암호화 첨부 파일「$fileName」내보내기';
  }

  @override
  String detailExportAttDone(String path) {
    return '복호화하여 내보냄: $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return '첨부 파일 내보내기 실패: $error';
  }

  @override
  String get detailAddAttPickerTitle => '암호화하여 첨부할 파일 선택 (최대 50 MB)';

  @override
  String get detailAttTooLarge => '단일 첨부 파일은 50 MB를 초과할 수 없습니다';

  @override
  String detailAttAddedToast(String fileName) {
    return '「$fileName」이(가) 암호화되어 첨부되었습니다';
  }

  @override
  String detailAttAddFailed(String error) {
    return '첨부 실패: $error';
  }

  @override
  String get detailDeleteAttTitle => '암호화 첨부 파일 삭제';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return '첨부 파일「$fileName」을(를) 삭제하시겠습니까? 로컬 암호화 청크가 완전히 지워집니다.';
  }

  @override
  String detailHistoryTitle(int count) {
    return '비밀번호 기록 ($count)';
  }

  @override
  String get detailHistoryEmpty => '비밀번호 변경 기록이 없습니다';

  @override
  String get detailHistoryCopyLabel => '이전 비밀번호';

  @override
  String get detailFavoriteTooltip => '즐겨찾기';

  @override
  String get detailUnfavoriteTooltip => '즐겨찾기 해제';

  @override
  String get detailMenuHistory => '비밀번호 기록 보기';

  @override
  String get detailMenuRestore => '항목 복원';

  @override
  String get detailMenuDeletePerm => '영구 삭제';

  @override
  String get detailMenuMoveTrash => '휴지통으로 이동';

  @override
  String get detailBackHomeTooltip => '홈 대시보드로 돌아가기';

  @override
  String get detailNotFound => '항목이 존재하지 않거나 삭제되었습니다';

  @override
  String get detailBackHomeBtn => '홈으로 돌아가기';

  @override
  String get detailArchivedBanner => '이 항목은 보관되었습니다';

  @override
  String detailBreachWarning(int count) {
    return '보안 경고: 이 비밀번호는 공개 데이터 유출에서 $count회 발견되었습니다. 즉시 변경하세요!';
  }

  @override
  String detailAutofillTo(String target) {
    return '$target(으)로 자동 채우기';
  }

  @override
  String get detailTotpSubtitle => '동적 2단계 인증 코드 (TOTP)';

  @override
  String get detailTotpCopyLabel => '인증 코드';

  @override
  String detailAttHeader(int count) {
    return '암호화 첨부 파일 ($count)';
  }

  @override
  String get detailAttAddBtn => '파일 추가';

  @override
  String get detailAttEmptyHint =>
      '첨부된 파일이 없습니다. 여권, 개인 키, 복구 코드 등을 64KB 청크로 암호화하여 추가할 수 있습니다';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks청크 AES-GCM · ';
  }

  @override
  String get detailAttPreviewTooltip => '메모리 복호화 미리보기';

  @override
  String get detailAttExportTooltip => '복호화 및 내보내기';

  @override
  String get detailAttDeleteTooltip => '첨부 파일 삭제';

  @override
  String detailLastUpdated(String time) {
    return '마지막 업데이트: $time';
  }

  @override
  String get assistantTitle => 'VaultPass 도우미';

  @override
  String get assistantLockTooltip => '보관함 잠그기';

  @override
  String get assistantExpandMainTooltip => '메인 창 펼치기';

  @override
  String get assistantHideToTrayTooltip => '트레이로 숨기기 (Esc)';

  @override
  String get assistantSearchHint => '사이트 / 사용자 이름 / 태그 검색...';

  @override
  String get assistantEmptyVault => '현재 보관함에 항목이 없습니다';

  @override
  String get assistantNoMatches => '일치하는 항목이 없습니다';

  @override
  String get assistantCopyAccountTooltip => '계정 복사 (Ctrl+U)';

  @override
  String get assistantCopyPasswordTooltip => '비밀번호 복사 (Enter)';

  @override
  String get assistantCopyTotpTooltip => '2FA 코드 복사 (Ctrl+T)';

  @override
  String get assistantFooterHint =>
      'Enter 비밀번호 · Ctrl+U 계정 · Ctrl+T 2FA · Esc 숨기기';

  @override
  String get assistantCopiedLabelPassword => '비밀번호';

  @override
  String get assistantCopiedLabelAccount => '계정';

  @override
  String get assistantCopiedLabelTotp => '인증 코드';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return '$label 복사됨 ($seconds초 후 삭제)';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return '$label 복사됨';
  }

  @override
  String get addItemTitle => '항목 추가';

  @override
  String get addItemSearchHint => '모든 카테고리에서 검색...';

  @override
  String get addItemDefault => '기본';

  @override
  String get addItemFromClipboard => '클립보드에서 항목 추가';

  @override
  String get addItemClipboardEmpty => '클립보드가 비어 있습니다';

  @override
  String get addItemClipboardNoteTitle => '클립보드 메모';

  @override
  String get addItemNoMatch => '일치하는 템플릿 또는 카테고리가 없습니다';

  @override
  String get addItemCreateDefaultLogin => '기본 로그인 만들기';

  @override
  String editorNewTitle(String category) {
    return '새 $category';
  }

  @override
  String get editorEditTitle => '항목 편집';

  @override
  String get editorTitleLabel => '항목 제목 *';

  @override
  String get editorTitleHint => '예: GitHub, 신용카드';

  @override
  String get editorTitleRequired => '항목 제목을 입력하세요';

  @override
  String editorSaveFailed(String error) {
    return '저장 실패: $error';
  }

  @override
  String get editorDefaultLoginBadge => '기본 로그인';

  @override
  String get editorChangeTemplate => '템플릿 변경';

  @override
  String get editorTargetVaultLabel => '저장할 보관함';

  @override
  String get editorSectionFields => '필드 정보';

  @override
  String get editorGeneratePasswordTooltip => '강력한 비밀번호 생성';

  @override
  String get editorImportTotpTooltip => '스캔 / 이미지로 2FA 가져오기';

  @override
  String get editorDeleteFieldTooltip => '필드 삭제';

  @override
  String get editorTotpHint => 'Base32 키 또는 otpauth://totp/... 링크 붙여넣기';

  @override
  String get editorAddCustomField => '사용자 지정 필드 추가';

  @override
  String get editorCustomFieldName => '필드 이름';

  @override
  String get editorCustomFieldType => '필드 유형';

  @override
  String get editorCustomFieldSensitive => '민감 정보로 가리기';

  @override
  String get editorAddBtn => '추가';

  @override
  String get editorSectionTagsAttachments => '태그 및 첨부 파일';

  @override
  String get editorTagsLabel => '태그 (쉼표 또는 세미콜론으로 구분)';

  @override
  String get editorTagsHint => '예: 업무, 금융; 자주사용';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · 저장 시 암호화';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · $chunks청크 암호화됨';
  }

  @override
  String get editorAttHint =>
      '신분증 사진, SSH 개인 키, 복구 코드 등을 64KB AES-256-GCM으로 암호화 저장';

  @override
  String get editorTotpInvalid => '유효한 TOTP 키 또는 QR 코드를 인식하지 못했습니다';

  @override
  String get editorTotpSelectTitle => '채울 2FA 계정 선택';

  @override
  String editorTotpAccountFallback(int index) {
    return '계정 #$index';
  }

  @override
  String get editorTotpFilledToast => '2FA 설정이 채워졌습니다';

  @override
  String get fieldTypeText => '텍스트';

  @override
  String get fieldTypeEmail => '이메일';

  @override
  String get fieldTypePhone => '휴대폰 번호';

  @override
  String get fieldTypePassword => '비밀번호 / 기밀';

  @override
  String get fieldTypeUrl => 'URL';

  @override
  String get fieldTypeTotp => 'TOTP 키';

  @override
  String get fieldTypePasskey => '패스키';

  @override
  String get fieldTypeNote => '여러 줄 메모';

  @override
  String get fieldLabelUsername => '사용자 이름 / 계정';

  @override
  String get fieldLabelUsernameShort => '사용자 이름';

  @override
  String get fieldLabelEmail => '이메일';

  @override
  String get fieldLabelEmailFull => '이메일 주소';

  @override
  String get fieldLabelPhone => '휴대폰 번호';

  @override
  String get fieldLabelPassword => '비밀번호';

  @override
  String get fieldLabelUrl => '웹사이트 (URL)';

  @override
  String get fieldLabelTotp => '동적 인증 코드 (TOTP)';

  @override
  String get fieldLabelNote => '메모';

  @override
  String get fieldLabelHolder => '카드 소유자 이름';

  @override
  String get fieldLabelCardNumber => '카드 번호';

  @override
  String get fieldLabelCardExpiry => '유효 기간 (MM/YY)';

  @override
  String get fieldLabelCvv => '보안 코드 (CVV)';

  @override
  String get fieldLabelCardPin => 'PIN 번호';

  @override
  String get fieldLabelBank => '발급 은행';

  @override
  String get fieldLabelBankName => '은행 이름';

  @override
  String get fieldLabelBankOwner => '예금주';

  @override
  String get fieldLabelAccountNo => '계좌 번호';

  @override
  String get fieldLabelBranch => '지점 / Swift';

  @override
  String get fieldLabelBankPin => '인터넷 뱅킹 PIN';

  @override
  String get fieldLabelReservedPhone => '등록 휴대폰 번호';

  @override
  String get fieldLabelFullName => '이름';

  @override
  String get fieldLabelIdNumber => '신분증 번호';

  @override
  String get fieldLabelContactPhone => '연락처';

  @override
  String get fieldLabelAddress => '주소';

  @override
  String get fieldLabelBirthday => '생년월일';

  @override
  String get fieldLabelSecureNoteContent => '암호화 메모 내용';

  @override
  String get fieldLabelProduct => '소프트웨어 이름';

  @override
  String get fieldLabelLicenseKey => '라이선스 키 / 시리얼';

  @override
  String get fieldLabelLicenseEmail => '등록 이메일';

  @override
  String get fieldLabelLicenseUrl => '공식 사이트 / 다운로드 URL';

  @override
  String get fieldLabelExpiryDate => '만료일';

  @override
  String get fieldLabelSsid => '네트워크 이름 (SSID)';

  @override
  String get fieldLabelWifiPassword => 'Wi-Fi 비밀번호';

  @override
  String get fieldLabelWifiSecurity => '암호화 유형';

  @override
  String get fieldLabelRouterUrl => '공유기 관리 URL';

  @override
  String get fieldLabelAdminPassword => '관리자 비밀번호';

  @override
  String get fieldLabelPassportHolder => '여권 소지자 이름';

  @override
  String get fieldLabelPassportNo => '여권 번호';

  @override
  String get fieldLabelCountry => '발급 국가 / 지역';

  @override
  String get fieldLabelIssuedAt => '발급일';

  @override
  String get fieldLabelPassportExpiry => '만료일 (YYYY-MM-DD)';

  @override
  String get fieldLabelRelatedUrl => '관련 URL';

  @override
  String get fieldLabelHost => '호스트 / IP';

  @override
  String get fieldLabelOs => '운영 체제';

  @override
  String get fieldLabelLoginPassword => '로그인 비밀번호';

  @override
  String get fieldLabelPort => '포트 / SSH';

  @override
  String get fieldLabelMiscAccount => '번호 / 계정';

  @override
  String get fieldLabelMiscSecret => '기밀 내용';

  @override
  String get fieldLabelMiscUrl => '관련 링크';

  @override
  String get fieldLabelPasskeyRpId => '웹사이트 / 도메인 (RP ID)';

  @override
  String get fieldLabelPasskeyId => '패스키 / 공개 키';

  @override
  String get fieldLabelPasskeyPrivateKey => '개인 키 / 자격 증명 키';

  @override
  String get fieldLabelPasskeyRecovery => '복구 코드';

  @override
  String get strengthEnterPassword => '비밀번호를 입력하세요';

  @override
  String strengthPrefix(String level) {
    return '비밀번호 강도: $level';
  }

  @override
  String get strengthVeryWeak => '매우 약함';

  @override
  String get strengthWeak => '약함';

  @override
  String get strengthFair => '보통';

  @override
  String get strengthStrong => '강함';

  @override
  String get strengthVeryStrong => '매우 강함';

  @override
  String get templatePickerTitle => '로그인 템플릿 선택';

  @override
  String get templatePickerSearchHint =>
      '사이트 이름 또는 URL 검색 (예: Google, Steam)...';

  @override
  String get templatePickerEmpty => '일치하는 로그인 템플릿이 없습니다';

  @override
  String get templatePickerNotFound => '기본 사이트 템플릿을 찾을 수 없습니다';

  @override
  String templatePickerCreateNamed(String name) {
    return '「$name」(으)로 사용자 지정 로그인 만들기';
  }

  @override
  String get templatePickerCustomTitle => '사용자 지정 로그인 (빈 템플릿)';

  @override
  String get templatePickerCustomSubtitle => '사이트 이름과 URL 직접 입력';

  @override
  String get auditTitle => '보안 감사';

  @override
  String get auditGoodEmpty => '양호합니다! 해당 위험 항목이 없습니다';

  @override
  String get auditScoreTitle => '비밀번호 보안 점수';

  @override
  String auditTotalChecked(int count) {
    return '비밀번호 포함 항목 $count개 검사됨';
  }

  @override
  String get auditCardWeakTitle => '취약한 비밀번호';

  @override
  String get auditCardWeakSubtitle => '10자 미만 또는 엔트로피 낮음';

  @override
  String get auditCardWeakGroup => '취약한 비밀번호 항목';

  @override
  String get auditCardReusedTitle => '중복 사용된 비밀번호';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count개 비밀번호 그룹이 여러 사이트에서 공유됨';
  }

  @override
  String get auditCardReusedGroup => '중복 비밀번호 항목';

  @override
  String get auditCardOldTitle => '오랫동안 변경하지 않은 비밀번호';

  @override
  String get auditCardOldSubtitle => '180일 이상 미변경';

  @override
  String get auditCardMissing2faTitle => '2단계 인증(2FA) 미사용';

  @override
  String get auditCardMissing2faSubtitle => 'TOTP 키가 연결되지 않은 로그인';

  @override
  String get auditCardMissing2faGroup => '2FA 미설정 로그인';

  @override
  String get auditCardExpiringTitle => '만료 임박 또는 만료된 카드/신분증';

  @override
  String get auditCardExpiringSubtitle => '60일 이내 만료';

  @override
  String get auditCardExpiringGroup => '만료 임박 카드/신분증';

  @override
  String get browseOpenMenuTooltip => '카테고리 메뉴 열기';

  @override
  String get pwdGenTitle => '강력한 비밀번호 생성기';

  @override
  String get pwdGenRegenerate => '다시 생성';

  @override
  String get pwdGenUseThis => '이 비밀번호 사용';

  @override
  String get pwdGenCopy => '비밀번호 복사';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return '클립보드에 복사됨 ($seconds초 후 자동 삭제)';
  }

  @override
  String get pwdGenCopied => '비밀번호가 클립보드에 복사되었습니다';

  @override
  String get pwdGenModeRandom => '무작위 비밀번호';

  @override
  String get pwdGenModePassphrase => '기억하기 쉬운 암호문';

  @override
  String get pwdGenLengthLabel => '비밀번호 길이';

  @override
  String pwdGenLengthValue(int length) {
    return '$length자';
  }

  @override
  String get pwdGenUppercase => '대문자 포함 (A-Z)';

  @override
  String get pwdGenLowercase => '소문자 포함 (a-z)';

  @override
  String get pwdGenDigits => '숫자 포함 (0-9)';

  @override
  String get pwdGenSymbols => '특수 기호 포함 (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous => '혼동되는 문자 제외 (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => '단어 수';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count개';
  }

  @override
  String get pwdGenSeparatorLabel => '구분 기호';

  @override
  String get pwdGenSpace => '공백';

  @override
  String get pwdGenCapitalize => '첫 글자 대문자';

  @override
  String get pwdGenIncludeNumber => '무작위 숫자 추가';

  @override
  String get pwdGenWordlistHint =>
      '단어 목록: EFF 7,776 단어 표준 목록 (단어당 약 12.9 bits)';

  @override
  String get totpScreenTitle => '동적 인증 코드 (2FA)';

  @override
  String get totpImportTooltip => '스캔 / 이미지로 2FA 가져오기';

  @override
  String get totpManualAddTooltip => 'TOTP 포함 로그인 수동 추가';

  @override
  String get totpEmptyHint =>
      'TOTP가 설정된 항목이 없습니다.\nQR 코드 스캔, 스크린샷 인식 또는 otpauth:// 링크 붙여넣기로 가져올 수 있습니다.';

  @override
  String totpCopiedToast(String title) {
    return '$title 인증 코드를 복사했습니다';
  }

  @override
  String get totpSheetTitle => '2FA 인증 코드 스캔 / 가져오기';

  @override
  String get totpSheetCameraTitle => '카메라 실시간 스캔';

  @override
  String get totpSheetCameraSubtitle =>
      '웹 2FA QR 코드 또는 Google Authenticator 내보내기 코드 스캔';

  @override
  String get totpSheetClipboardTitle => '클립보드 스크린샷 인식';

  @override
  String get totpSheetClipboardSubtitle => 'Win+Shift+S로 캡처 후 눌러서 원클릭 인식';

  @override
  String get totpSheetFileTitle => '이미지 파일에서 QR 코드 인식';

  @override
  String get totpSheetFileSubtitle => 'PNG / JPG / BMP / WebP 이미지 지원';

  @override
  String get totpSheetManualTitle => 'otpauth:// 링크 또는 Base32 키 붙여넣기';

  @override
  String get totpSheetManualSubtitle => 'Google Authenticator 일괄 이전 링크도 지원';

  @override
  String get totpClipboardNoImage => '클립보드에 이미지가 없습니다. 먼저 스크린샷을 찍으세요';

  @override
  String get totpClipboardNoQr => '클립보드 이미지에서 QR 코드를 인식하지 못했습니다';

  @override
  String get totpPickImageTitle => '2FA QR 코드가 포함된 이미지 선택';

  @override
  String get totpFileNoQr => '선택한 이미지에서 QR 코드를 인식하지 못했습니다';

  @override
  String get totpManualDialogTitle => '2FA 키 또는 QR 링크 붙여넣기';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/..., otpauth-migration://... 또는 Base32 키';

  @override
  String get totpManualParseBtn => '분석';

  @override
  String get totpDefaultLoginTitle => '2FA 로그인';

  @override
  String get totpInvalidData => '유효한 2FA QR 코드 또는 이전 데이터를 인식하지 못했습니다';

  @override
  String get totpHotpUnsupported => '카운터 방식 HOTP 토큰은 지원되지 않습니다 (TOTP만 지원)';

  @override
  String get totpRecognizedTitle => '2FA 인증 코드 인식됨';

  @override
  String get totpUnspecifiedIssuer => '발급자 미지정';

  @override
  String get totpBindExistingBtn => '기존 항목에 연결';

  @override
  String get totpCreateNewBtn => '새 로그인 항목 만들기';

  @override
  String totpCreatedWith2fa(String title) {
    return '「$title」을(를) 생성하고 2FA를 활성화했습니다';
  }

  @override
  String get totpNoBindableItems => '연결할 기존 항목이 없습니다. 먼저 새로 만드세요';

  @override
  String get totpSelectBindTitle => '연결할 항목 선택';

  @override
  String totpBoundToItem(String title) {
    return '「$title」에 2FA 코드를 연결했습니다';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Google Authenticator 일괄 가져오기 ($count개)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return '참고: 카운터 방식 HOTP 항목 $count개는 자동 건너뛰었습니다.';
  }

  @override
  String totpBatchImportBtn(int count) {
    return '선택 항목 가져오기 ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return '$count개의 2FA 로그인 항목을 가져왔습니다';
  }

  @override
  String get qrScannerTitle => '2FA QR 코드 스캔';

  @override
  String get qrFlashOffTooltip => '플래시 끄기';

  @override
  String get qrFlashOnTooltip => '플래시 켜기';

  @override
  String get qrGalleryBtn => '앨범에서';

  @override
  String get qrScannerHint =>
      '2FA QR 코드 또는 Google Authenticator 이전 QR 코드를 맞추세요';

  @override
  String webdavConfigTitle(String name) {
    return 'WebDAV 클라우드 동기화 · $name';
  }

  @override
  String get webdavConfigInfo =>
      '모든 데이터는 로컬에서 AES-256-GCM으로 암호화된 후 WebDAV 서버에 업로드됩니다.';

  @override
  String get webdavPresetJianguoyun => 'Jianguoyun 프리셋';

  @override
  String get webdavPresetNextcloud => 'Nextcloud 예시';

  @override
  String get webdavServerUrlLabel => 'WebDAV 서버 주소';

  @override
  String get webdavUsernameLabel => '사용자 이름 / 이메일';

  @override
  String get webdavPasswordLabel => '앱 비밀번호 / WebDAV 비밀번호';

  @override
  String get webdavRemoteDirLabel => '원격 디렉터리 경로';

  @override
  String get webdavAutoSyncTitle => '변경 시 자동 동기화';

  @override
  String get webdavAutoSyncSubtitle => '항목 추가, 편집, 삭제 후 자동으로 업로드 및 병합 (권장)';

  @override
  String get webdavTestBtn => '연결 테스트';

  @override
  String get webdavTestSuccess => 'WebDAV 연결 테스트 성공!';

  @override
  String get webdavSaveAndSyncBtn => '저장 후 지금 동기화';

  @override
  String get webdavRequireUrlAndUser => 'WebDAV 서버 주소와 사용자 이름을 입력하세요';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return '저장 및 동기화 완료: 다운로드 $downloaded개, 업로드 $uploaded개';
  }

  @override
  String get webdavRestoreTitle => 'WebDAV에서 보관함 복원';

  @override
  String get webdavRestoreScanBtn => '원격 보관함 스캔 (.vpx / 증분 디렉터리)';

  @override
  String get webdavRestoreScanningBtn => '스캔 중...';

  @override
  String webdavRestoreFoundCount(int count) {
    return '원격 보관함 $count개 발견:';
  }

  @override
  String get webdavRestoreNoFiles =>
      '.vpx 파일이 없습니다. 아래에 파일 이름을 직접 입력하여 복원할 수 있습니다';

  @override
  String get webdavRestoreManualIdLabel => '원격 파일명 또는 보관함 ID 직접 입력';

  @override
  String get webdavRestoreManualIdHint => '예: 6f1a2b3c-... 또는 myvault.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => '보관함 마스터 비밀번호';

  @override
  String get webdavRestoreMissingId => '복원할 원격 보관함 파일 ID를 선택하거나 입력하세요';

  @override
  String get webdavRestoreMissingPwd => '복호화 확인을 위해 마스터 비밀번호를 입력하세요';

  @override
  String get webdavRestoreAction => '가져오기 및 잠금 해제';

  @override
  String get webdavRestoreActionBusy => '복원 중...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return 'WebDAV에서 「$name」을(를) 복원하고 동기화 ID를 연결했습니다';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return '로컬에 동일 ID 보관함이 있어 새 사본 「$name」(으)로 가져왔습니다';
  }

  @override
  String get exportVerifyTitle => '내보내기 2차 인증';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return '보관함: $vaultName\n내보내기 형식: $formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return '보안 경고: $ext는 암호화되지 않은 일반 텍스트 형식입니다. 모든 비밀번호와 TOTP 키를 그대로 읽을 수 있으므로 안전하게 보관하고 이전 후 완전히 삭제하세요!';
  }

  @override
  String get exportVerifyEncryptedDesc =>
      '암호화 백업을 내보내기 전에 무단 복사를 방지하기 위해 마스터 비밀번호를 다시 확인합니다.';

  @override
  String get exportVerifyPwdLabel => '계속하려면 마스터 비밀번호를 입력하세요';

  @override
  String get exportVerifyPwdWrong => '마스터 비밀번호가 틀렸습니다. 다시 입력하세요';

  @override
  String get exportVerifyBtn => '확인 및 내보내기';

  @override
  String get exportVerifyingBtn => '확인 중...';

  @override
  String get exportFormatTitle => '비밀번호 내보내기 — 파일 형식 선택';

  @override
  String exportFormatSubtitle(String name, int count) {
    return '보관함「$name」에 $count개의 활성 항목이 있습니다:';
  }

  @override
  String get exportBadgeEncrypted => '암호화됨';

  @override
  String get exportBadgePlaintext => '일반 텍스트';

  @override
  String get exportNextVerifyBtn => '다음 (마스터 비밀번호 확인)';

  @override
  String get exportLockedCancelled => '보관함이 잠겨 내보내기가 취소되었습니다';

  @override
  String exportDialogTitleEncrypted(String label) {
    return '$label 내보내기';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return '$label 내보내기 (일반 텍스트 주의)';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return '$label 내보내기 완료: $path';
  }

  @override
  String exportFailedToast(String error) {
    return '내보내기 실패: $error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'VaultPass 암호화 보관함 백업 ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'VaultPass $label 내보내기 (일반 텍스트 주의)';
  }

  @override
  String get importPickTitle => '가져올 비밀번호 파일 선택 (CSV / JSON / TXT)';

  @override
  String get importVpxRedirect =>
      '암호화된 보관함(.vpx) 파일입니다. 잠금/시작 화면의 \'.vpx 암호화 백업에서 복원\'을 이용하세요';

  @override
  String importUnsupportedExt(Object ext) {
    return '.$ext 바이너리 파일은 가져올 수 없습니다. CSV, JSON 또는 TXT 파일을 선택하세요';
  }

  @override
  String get importTooLarge => '파일이 너무 큽니다 (50 MB 초과)';

  @override
  String get importNoRecords => '가져올 수 있는 비밀번호 기록을 찾지 못했습니다';

  @override
  String importSuccessToast(int count, String format) {
    return '$count개 항목 가져오기 성공 (형식: $format)';
  }

  @override
  String importFailedToast(String error) {
    return '가져오기 실패: $error';
  }

  @override
  String get totpLiveCodeLabel => '현재 동적 인증 코드';

  @override
  String get totpInvalidConfigHint =>
      '유효한 TOTP 설정으로 해석할 수 없습니다. 키를 확인하거나 다시 스캔하세요';

  @override
  String get totpMultiMigrationHint =>
      '다중 계정 마이그레이션 QR 코드가 감지되었습니다. 오른쪽 스캔 아이콘을 눌러 하나를 선택하거나 인증 코드 화면에서 일괄 가져오기를 진행하세요';

  @override
  String get detailTotpSecretLabel => 'TOTP 시크릿 설정';

  @override
  String get totpComputingPlaceholder => '생성 중...';

  @override
  String get settingsGroupDiagnostics => '진단 및 피드백';

  @override
  String get settingsDiagnosticLoggingTitle => '로컬 진단 로그 사용';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      '실행 오류와 진단 이벤트를 마스킹된 로그 파일에 기록합니다(비밀번호, 키, URL 제외)';

  @override
  String get settingsViewDiagnosticsTitle => '진단 로그 보기 및 내보내기';

  @override
  String get settingsViewDiagnosticsSubtitle =>
      '마스킹된 실행 로그 확인, 파일 내보내기 또는 기록 지우기';

  @override
  String get settingsGithubFeedbackTitle => 'GitHub에 원클릭 피드백 제출';

  @override
  String get settingsGithubFeedbackSubtitle =>
      '마스킹된 로그와 환경 정보를 자동으로 첨부해 GitHub Issue 페이지를 엽니다';

  @override
  String get menuHelpDiagnostics => '진단 로그 보기';

  @override
  String get menuHelpFeedback => 'GitHub 피드백 보내기...';

  @override
  String get diagLogViewerTitle => '진단 로그';

  @override
  String get diagLogStatusEnabled => '로그 기록 켜짐';

  @override
  String get diagLogStatusDisabled => '로그 기록 꺼짐(메모리 전용)';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count개 항목 · $size';
  }

  @override
  String get diagLogEmptyHint =>
      '진단 로그가 없습니다. 문제를 조사하려면 진단 로그를 켠 뒤 문제를 재현해 보세요.';

  @override
  String get diagCopyLogs => '로그 복사';

  @override
  String get diagLogsCopiedToast => '마스킹된 진단 로그를 클립보드에 복사했습니다';

  @override
  String get diagExportLogs => '로그 내보내기';

  @override
  String get diagExportLogsDialogTitle => '진단 로그 내보내기';

  @override
  String diagExportSuccessToast(String path) {
    return '진단 로그를 $path에 내보냈습니다';
  }

  @override
  String diagExportFailedToast(String error) {
    return '진단 로그 내보내기 실패: $error';
  }

  @override
  String get diagClearLogs => '로그 지우기';

  @override
  String get diagLogsClearedToast => '진단 로그를 지웠습니다';

  @override
  String get diagSubmitToGithub => 'GitHub로 제출';

  @override
  String get feedbackGithubTitle => 'GitHub 피드백 제출';

  @override
  String get feedbackTypeBug => '버그 신고';

  @override
  String get feedbackTypeFeature => '기능 제안';

  @override
  String get feedbackTitleLabel => '제목(선택 사항)';

  @override
  String get feedbackTitleHint => '문제 또는 제안을 간단히 요약하세요';

  @override
  String get feedbackDescLabel => '문제 설명 / 재현 단계';

  @override
  String get feedbackDescHint => '발생한 현상, 재현 단계 또는 개선 제안을 입력하세요...';

  @override
  String get feedbackIncludeLogsTitle => '진단 로그 자동 가져오기(마스킹됨)';

  @override
  String get feedbackIncludeLogsSubtitle =>
      '비밀번호, 키, TOTP, 이메일, URL 및 사용자 경로를 자동으로 가린 후 첨부합니다';

  @override
  String get feedbackImportLogFile => '외부 로그 파일 가져오기...';

  @override
  String get feedbackImportLogFileDialogTitle => '가져올 로그 파일 선택';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return '$name 가져옴($lines줄)';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return '로그 파일 읽기 실패: $error';
  }

  @override
  String get feedbackLoggingOffBanner =>
      '진단 로그가 꺼져 있고 캐시된 기록이 없습니다. 문제를 재현하기 전에 켜는 것이 좋습니다.';

  @override
  String get feedbackEnableLoggingNow => '지금 켜기';

  @override
  String feedbackLogsLineCount(int lines) {
    return '마스킹된 로그 $lines줄이 첨부됩니다';
  }

  @override
  String get feedbackNoLogsWillAttach => '사용 가능한 로그가 없어 환경 정보만 첨부됩니다';

  @override
  String get feedbackOpenGithubBtn => '로그 가져와서 GitHub 열기';

  @override
  String get feedbackOpenedToast => 'GitHub 피드백 페이지를 열었고 전체 내용을 클립보드에 복사했습니다';

  @override
  String get feedbackOpenedTruncatedToast =>
      'GitHub 피드백 페이지를 열었습니다(URL 길이 제한으로 일부 생략, 전체 내용은 클립보드에 복사됨)';

  @override
  String get feedbackLaunchFailedToast =>
      '브라우저를 열 수 없습니다. 전체 피드백 내용을 클립보드에 복사했으니 GitHub Issues에 붙여넣어 제출하세요';

  @override
  String get editorVaultLockedError => '보관함이 잠겨 있습니다';

  @override
  String get editorDiscardTitle => '저장하지 않은 변경 사항을 버릴까요?';

  @override
  String get editorDiscardMessage =>
      '저장하지 않은 변경 사항이 있습니다. 지금 나가면 변경 내용이 사라집니다.';

  @override
  String get editorDiscardBtn => '버리기';

  @override
  String get settingsAutofillOpenFailed =>
      '시스템 자동 완성 설정을 열 수 없습니다. 시스템 설정에서 VaultPass를 직접 활성화해 주세요.';

  @override
  String importSkippedSuffix(Object count) {
    return ' (유효하지 않거나 삭제된 항목 $count개 건너뜀)';
  }

  @override
  String get feedbackLogTooLarge => '파일 크기가 5 MB 제한을 초과했습니다';

  @override
  String get exportFormatVpxLabel => '암호화 백업 (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Argon2id + AES-256-GCM 종단 간 암호화로 모든 데이터를 보존합니다. 백업 및 기기 이전에 권장됩니다.';

  @override
  String get exportFormatJsonLabel => 'JSON 파일 (.json)';

  @override
  String get exportFormatJsonDesc =>
      '카테고리, 사용자 지정 필드, 태그 및 즐겨찾기를 보존하는 구조화된 평문 형식입니다.';

  @override
  String get exportFormatCsvLabel => 'CSV 표 (.csv)';

  @override
  String get exportFormatCsvDesc =>
      'Excel 호환 UTF-8 BOM이 포함된 일반 평문 표로 주요 비밀번호 관리자와 호환됩니다.';

  @override
  String get exportFormatTxtLabel => '일반 텍스트 (.txt)';

  @override
  String get exportFormatTxtDesc =>
      '항목별로 정리되어 직접 확인, 인쇄 또는 VaultPass 재가져오기에 적합합니다.';

  @override
  String get templateGroupTechAndCloud => '기술 및 클라우드';

  @override
  String get templateGroupSocial => '소셜';

  @override
  String get templateGroupShoppingAndPay => '쇼핑 및 결제';

  @override
  String get templateGroupGaming => '게임';

  @override
  String get templateGroupMedia => '미디어';

  @override
  String get templateGroupDevAndWork => '개발 및 업무';

  @override
  String get pwdWarn1 => '키보드 연속 배열은 추측하기 매우 쉽습니다';

  @override
  String get pwdWarn2 => '짧은 키보드 패턴은 추측하기 쉽습니다';

  @override
  String get pwdWarn3 => '문자 반복(예: aaa)은 쉽게 해독됩니다';

  @override
  String get pwdWarn4 => '반복 패턴은 단순 반복보다 약간만 안전합니다';

  @override
  String get pwdWarn5 => '전 세계 상위 10개 고위험 비밀번호에 속합니다';

  @override
  String get pwdWarn6 => '전 세계 상위 100개 취약 비밀번호에 속합니다';

  @override
  String get pwdWarn7 => '매우 흔히 쓰이는 취약 비밀번호입니다';

  @override
  String get pwdWarn8 => '흔히 쓰이는 취약 비밀번호와 매우 유사합니다';

  @override
  String get pwdWarn9 => 'abc나 1234 같은 연속 문자는 추측하기 쉽습니다';

  @override
  String get pwdWarn10 => '최근 연도는 추측하기 쉽습니다';

  @override
  String get pwdWarn11 => '단일 일반 단어는 사전 공격에 취약합니다';

  @override
  String get pwdWarn12 => '날짜 패턴은 자주 추측됩니다';

  @override
  String get pwdWarn13 => '이름이나 성만 사용한 조합은 추측하기 쉽습니다';

  @override
  String get pwdWarn14 => '흔한 이름이나 성이 포함되어 있습니다';

  @override
  String get pwdWarn15 => '흔히 쓰이는 취약 비밀번호로 사전 공격에 쉽게 해독됩니다';

  @override
  String get pwdWarn16 => '취약한 단어, 키보드 경로 또는 연도 조합이 포함되어 있습니다';

  @override
  String get settingsCheckUpdateTitle => '업데이트 확인';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return '현재 버전 v$version · GitHub Releases에서 최신 버전 확인';
  }

  @override
  String get settingsCheckUpdateChecking => '업데이트 확인 중...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return '최신 버전입니다 (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return '새 버전 v$version 사용 가능. 탭하여 상세 정보 및 다운로드 보기';
  }

  @override
  String get settingsCheckUpdateBadgeNew => '새 버전';

  @override
  String get settingsCheckUpdateActionRetry => '재시도';

  @override
  String get menuHelpCheckUpdate => '업데이트 확인...';

  @override
  String get updateDialogTitle => '업데이트 확인';

  @override
  String get updateDialogAvailableTitle => '새 업데이트 있음';

  @override
  String get updateDialogUpToDateTitle => '최신 버전입니다';

  @override
  String get updateDialogFailedTitle => '업데이트 확인 실패';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return '현재 v$current → 최신 v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return '출시일: $date';
  }

  @override
  String get updateDialogReleaseNotesLabel => '릴리스 노트';

  @override
  String get updateDialogNoReleaseNotes => '이 버전에 대한 릴리스 노트가 없습니다.';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return '다운로드 ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => 'GitHub 릴리스 페이지 열기';

  @override
  String get updateDialogRecheckBtn => '다시 확인';

  @override
  String updateUpToDateToast(String version) {
    return '이미 최신 버전입니다 (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast =>
      '브라우저를 열 수 없습니다. 다운로드 링크가 클립보드에 복사되었습니다';

  @override
  String get updateErrorNetwork => '네트워크 오류로 GitHub 업데이트 서비스에 연결할 수 없습니다';

  @override
  String get updateErrorTimeout => '업데이트 확인 시간이 초과되었습니다. 잠시 후 다시 시도하세요';

  @override
  String get updateErrorRateLimited =>
      'GitHub API 요청 한도에 도달했습니다. 잠시 후 다시 시도하세요';

  @override
  String get updateErrorNoRelease => '게시된 릴리스를 찾을 수 없습니다';

  @override
  String updateErrorHttp(int code) {
    return '업데이트 서비스에서 오류가 반환되었습니다 (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse => '업데이트 정보를 해석할 수 없습니다';
}
