// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'VaultPass';

  @override
  String get actionCancel => 'キャンセル';

  @override
  String get actionConfirm => 'OK';

  @override
  String get actionSave => '保存';

  @override
  String get actionSaving => '保存中...';

  @override
  String get actionClose => '閉じる';

  @override
  String get actionDelete => '削除';

  @override
  String get actionCreate => '作成';

  @override
  String get actionEdit => '編集';

  @override
  String get actionCopy => 'コピー';

  @override
  String get actionGotIt => '了解';

  @override
  String get actionNewItem => '新規項目';

  @override
  String get actionFill => '入力';

  @override
  String get actionSearch => '検索';

  @override
  String get actionAll => 'すべて';

  @override
  String get actionPopular => '人気';

  @override
  String get actionClear => '空にする';

  @override
  String get trayShowMainWindow => 'VaultPass メインウィンドウを開く';

  @override
  String get trayFloatingAssistant => 'フローティングアシスタント (Ctrl+Alt+V)';

  @override
  String get trayLockNow => '今すぐ保管庫をロック';

  @override
  String get trayExitApp => 'VaultPass を終了';

  @override
  String get browserPairingTitle => 'ブラウザ拡張機能セキュリティペアリング';

  @override
  String browserPairingClient(String clientName) {
    return 'クライアント: $clientName';
  }

  @override
  String browserPairingOrigin(String origin) {
    return '送信元: $origin';
  }

  @override
  String get browserPairingInstruction =>
      'ブラウザ拡張機能のポップアップに次の 6 桁のペアリングコードを入力し、X25519 鍵交換を完了してください：';

  @override
  String browserPairingAttempts(int attempts) {
    return '残り試行回数: $attempts（2分間有効）';
  }

  @override
  String get browserPairingReject => '拒否 / ペアリングをキャンセル';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsTitleSync => '設定と同期';

  @override
  String get settingsCloseTooltip => '設定を閉じる';

  @override
  String get settingsSectionSecurity => 'セキュリティと自動入力';

  @override
  String get settingsSectionVaults => '保管庫の管理';

  @override
  String get settingsSectionBrowserIpc => 'ブラウザ拡張機能と安全な IPC';

  @override
  String get settingsSectionBackup => 'バックアップと移行';

  @override
  String get settingsSectionAppearance => '外観とこのアプリについて';

  @override
  String get settingsSwitchOn => 'オン';

  @override
  String get settingsSwitchOff => 'オフ';

  @override
  String get settingsGroupDesktopRuntime => 'デスクトップと動作';

  @override
  String get settingsGroupSecurityLock => 'セキュリティとロック';

  @override
  String get settingsGroupAppearanceTools => '外観とツール';

  @override
  String get settingsGroupAbout => 'このアプリについて';

  @override
  String get settingsAndroidAutofillTitle => 'Android システム自動入力サービス';

  @override
  String get settingsAndroidAutofillEnabled => '有効';

  @override
  String get settingsAndroidAutofillDisabled => '無効（タップしてシステム設定を開く）';

  @override
  String get settingsAndroidAutofillRefresh => '状態を更新';

  @override
  String get settingsAndroidAutofillGoEnable => '有効にする';

  @override
  String get settingsLaunchAtStartup => 'Windows 起動時に自動起動';

  @override
  String get settingsLaunchAtStartupSubtitle =>
      'Windows ログイン時にシステムトレイへ最小化して VaultPass を自動起動します';

  @override
  String get settingsLaunchAtStartupFailed =>
      '自動起動の設定に失敗しました。権限またはセキュリティソフトを確認してください';

  @override
  String get settingsMinimizeToTray => 'ウィンドウを閉じるときシステムトレイに最小化';

  @override
  String get settingsMinimizeToTraySubtitle =>
      'バックグラウンドで常駐し、トレイアイコンまたは Ctrl+Alt+V でいつでも開けます';

  @override
  String get settingsGlobalHotkey => 'フローティングアシスタントのホットキー (Ctrl+Alt+V)';

  @override
  String get settingsGlobalHotkeySubtitle =>
      'どのアプリからでも Ctrl+Alt+V でアカウント・パスワード・2FA を素早く検索してコピー';

  @override
  String get settingsGlobalHotkeyFailed =>
      'グローバルホットキー Ctrl+Alt+V の登録に失敗しました（他アプリと競合している可能性があります）';

  @override
  String get settingsOpenFloatingAssistant => 'デスクトップフローティングアシスタントを開く';

  @override
  String get settingsOpenFloatingAssistantSubtitle =>
      '最前面のコンパクトウィンドウに切り替え（Esc でトレイへ隠す）';

  @override
  String get settingsLockOnSystemLock => '画面ロックまたはスリープ時に自動ロック';

  @override
  String get settingsLockOnSystemLockSubtitle =>
      'Win+L ロック、デスクトップ切替、スリープ/休止時に即座に保管庫をロックします';

  @override
  String get settingsFlagSecureAndroid => 'スクリーンショットと履歴プレビューを禁止';

  @override
  String get settingsFlagSecureWindows => '画面キャプチャ保護';

  @override
  String get settingsFlagSecureAndroidSubtitle =>
      'Android FLAG_SECURE を有効にして機密画面を保護します';

  @override
  String get settingsFlagSecureWindowsSubtitle =>
      'Windows ウィンドウのキャプチャ防止を有効にします（リモートデスクトップ等ではオフにしてください）';

  @override
  String get settingsRequireMasterOnStart => 'アプリ起動時に毎回マスターパスワードを要求';

  @override
  String get settingsRequireMasterOnStartSubtitle =>
      'アプリ再起動時の PIN / 生体認証ロック解除を禁止します（OS 再起動後は常に必須）';

  @override
  String get settingsAutoLockTitle => '無操作で自動ロック';

  @override
  String settingsMinutesCount(int minutes) {
    return '$minutes 分';
  }

  @override
  String get settingsNever => 'しない';

  @override
  String get settingsClipboardClearTitle => 'クリップボードの自動消去';

  @override
  String settingsSecondsCount(int seconds) {
    return '$seconds 秒';
  }

  @override
  String settingsCurrentVault(String name) {
    return '現在の保管庫 ($name)';
  }

  @override
  String settingsAllVaults(int count) {
    return 'すべての保管庫 ($count)';
  }

  @override
  String get settingsBiometricDesktopTitle =>
      'Windows Hello クイックロック解除（デバイス PIN 含む）';

  @override
  String get settingsBiometricMobileTitle => '指紋 / 顔認証ロック解除';

  @override
  String get settingsBackingDisabledAndroid =>
      'Keystore + 生体認証ハードウェアで鍵を保護（OS 再起動後はマスターパスワード必須）';

  @override
  String get settingsBackingDisabledDesktop =>
      'TPM / CNG エクスポート不可鍵で資格情報を保護（OS 再起動後はマスターパスワード必須）';

  @override
  String get settingsBackingStrongbox =>
      'StrongBox セキュアチップで保護（OS 再起動後はマスターパスワード必須）';

  @override
  String get settingsBackingTee =>
      'Android TEE ハードウェアキーストアで保護（OS 再起動後はマスターパスワード必須）';

  @override
  String get settingsBackingTpmCng =>
      'Windows TPM 2.0 ハードウェア保護（OS 再起動後はマスターパスワード必須）';

  @override
  String get settingsBackingSoftwareCng =>
      'Windows CNG エクスポート不可鍵（TPM 非搭載；再起動後はマスターパスワード必須）';

  @override
  String get settingsBackingLegacy => 'レガシー互換モード（無効→再有効化でハードウェア暗号化へアップグレード推奨）';

  @override
  String get settingsBackingDefault => 'OS 再起動後は常にマスターパスワードの検証が必要です';

  @override
  String get settingsQuickPinTitle => 'クイック PIN ロック解除';

  @override
  String get settingsQuickPinEnabledSubtitle => '有効（自動ロック後に PIN で直接ロック解除できます）';

  @override
  String get settingsQuickPinDisabledSubtitle =>
      '4〜16 桁のアプリ内 PIN を設定し、システムダイアログなしでロック解除';

  @override
  String get settingsQuickPinDisabledToast => 'クイック PIN ロック解除を無効にしました';

  @override
  String get settingsQuickPinChange => 'クイック PIN を変更';

  @override
  String get settingsQuickPinSetupTitle => 'クイック PIN の設定';

  @override
  String get settingsQuickPinChangeTitle => 'クイック PIN の変更';

  @override
  String get settingsQuickPinInputLabel => '新しい PIN（4〜16 桁）';

  @override
  String get settingsQuickPinConfirmLabel => 'PIN の確認';

  @override
  String get settingsQuickPinLengthError => 'PIN は空白以外の 4〜16 文字で入力してください';

  @override
  String get settingsQuickPinMismatchError => '入力された PIN が一致しません';

  @override
  String get settingsQuickPinSavedToast => 'クイック PIN を保存しました';

  @override
  String get settingsChangeMasterPassword => 'マスターパスワードを変更';

  @override
  String settingsChangeMasterPasswordTitle(String name) {
    return '「$name」のマスターパスワードを変更';
  }

  @override
  String get settingsCurrentMasterPassword => '現在のマスターパスワード';

  @override
  String get settingsNewMasterPassword => '新しいマスターパスワード（8文字以上）';

  @override
  String get settingsConfirmNewMasterPassword => '新しいマスターパスワード（確認）';

  @override
  String get settingsConfirmChange => '変更を確定';

  @override
  String get settingsNewPasswordMismatchError => '新しいパスワードは 8 文字以上で一致する必要があります';

  @override
  String get settingsMasterPasswordUpdated => 'マスターパスワードを更新しました';

  @override
  String get settingsWebDavConfig => 'WebDAV クラウド同期設定';

  @override
  String get settingsWebDavNeverSynced => '未同期';

  @override
  String settingsWebDavLastSynced(String time) {
    return '前回の同期: $time';
  }

  @override
  String get settingsSyncNow => 'この保管庫を今すぐ同期';

  @override
  String get settingsSyncIncrementalDone => '差分同期が完了しました';

  @override
  String get settingsSyncDone => '同期が完了しました';

  @override
  String settingsSyncAttachmentDelta(int down, int up) {
    return '、添付 ↓$down/↑$up';
  }

  @override
  String settingsSyncResult(
    String prefix,
    int downloaded,
    int uploaded,
    String att,
  ) {
    return '$prefix：ダウンロード $downloaded 件、アップロード $uploaded 件$att';
  }

  @override
  String settingsSyncFailed(String error) {
    return '同期に失敗しました: $error';
  }

  @override
  String get settingsCreateVaultMulti => '新しい保管庫を作成（マルチ保管庫分離）';

  @override
  String get settingsCreateVaultTitle => '新しい保管庫を作成';

  @override
  String get settingsCreateVaultNameHint => '保管庫名（例：仕事、家族）';

  @override
  String get settingsMasterPwdMin8 => 'マスターパスワード（8文字以上）';

  @override
  String get settingsMasterPwdMin8Error => 'マスターパスワードは 8 文字以上必要です';

  @override
  String get settingsRestoreFromWebDav => 'WebDAV から保管庫を検出して復元';

  @override
  String settingsVaultUnlockedStatus(int count) {
    return 'ロック解除済み ($count 件)';
  }

  @override
  String get settingsVaultLockedStatus => 'ロック中';

  @override
  String get settingsVaultUnlockTooltip => '保管庫をロック解除';

  @override
  String get settingsVaultSetPrimaryTooltip => 'メインビューに切り替え';

  @override
  String get settingsVaultRenameTooltip => '名前を変更';

  @override
  String get settingsVaultDeleteTooltip => '保管庫を削除';

  @override
  String get settingsRenameVaultTitle => '保管庫の名前を変更';

  @override
  String get settingsRenameVaultLabel => '新しい保管庫名';

  @override
  String get settingsVaultNameEmptyError => '保管庫名を入力してください';

  @override
  String settingsVaultRenamedToast(String name) {
    return '「$name」に名前を変更しました';
  }

  @override
  String settingsDeleteVaultTitle(String name) {
    return '保管庫「$name」を削除';
  }

  @override
  String get settingsDeleteVaultWarning =>
      'このデバイス上の保管庫ファイルとローカルの生体認証/WebDAV 資格情報が完全に削除され、復元できません（WebDAV クラウド上のコピーは削除されません）。';

  @override
  String get settingsDeleteVaultEnterPwd => '削除を確認するためマスターパスワードを入力';

  @override
  String get settingsDeleteVaultEnterPwdRequired => '確認のためマスターパスワードを入力してください';

  @override
  String get settingsDeleteVaultVerifyFailed => 'マスターパスワードの検証に失敗しました';

  @override
  String settingsDeleteVaultEnterName(String name) {
    return '確認のため「$name」と入力してください';
  }

  @override
  String settingsDeleteVaultNameRequired(String name) {
    return '保管庫名「$name」を正確に入力してください';
  }

  @override
  String get settingsDeleteVaultVerifying => '検証中...';

  @override
  String get settingsDeleteVaultConfirm => '削除を確定';

  @override
  String settingsVaultDeletedToast(String name) {
    return '保管庫「$name」を削除しました';
  }

  @override
  String get settingsNmhGroup => 'Native Messaging Host';

  @override
  String get settingsNmhTitle => 'Chrome / Edge / Firefox 拡張機能との通信設定';

  @override
  String get settingsNmhReady =>
      'Same-SID Named Pipe + X25519 + AES-256-GCM 準備完了';

  @override
  String get settingsNmhMissing => 'vaultpass-nmh.exe が見つかりません（ビルド後に登録してください）';

  @override
  String get settingsNmhButton => 'Host を登録';

  @override
  String get settingsNmhDialogTitle => 'ブラウザ Native Messaging Host の登録';

  @override
  String get settingsNmhDialogDesc =>
      '• Firefox 拡張機能 (vaultpass@vaultpass.app) は追加 ID なしで自動登録されます。\n• Chrome / Edge は拡張機能管理ページで browser_extension を読み込み、32 文字の拡張機能 ID を下に入力してください（カンマ区切りで複数可）。';

  @override
  String get settingsNmhDialogFieldLabel => 'Chrome / Edge 拡張機能 ID（32文字・任意）';

  @override
  String get settingsNmhDialogFieldHint => '例：abcdefghijklmnopqrstuvwxyzabcdef';

  @override
  String get settingsNmhDialogSubmit => '設定を書き込んで登録';

  @override
  String get settingsPairedBrowsersGroup => 'ペアリング済みブラウザ';

  @override
  String get settingsNoPairedBrowsers => 'ペアリング済みブラウザはありません';

  @override
  String get settingsNoPairedBrowsersSubtitle =>
      'ブラウザ拡張機能から接続すると 6 桁のペアリングコードが表示されます';

  @override
  String get settingsRevokeAuth => '許可を取り消す';

  @override
  String get settingsImportExportGroup => 'インポートとエクスポート';

  @override
  String get settingsImportPasswords => 'パスワードファイルをインポート（CSV / JSON / TXT）';

  @override
  String get settingsImportPasswordsSubtitle =>
      'Enpass、Chrome、Bitwarden、VaultPass エクスポートに対応';

  @override
  String get settingsExportPasswords => 'パスワードをエクスポート（形式を選択）';

  @override
  String get settingsExportPasswordsSubtitle =>
      '暗号化 .vpx バックアップおよび .json / .csv / .txt に対応（マスターパスワード必須）';

  @override
  String get settingsThemeTitle => 'テーマ';

  @override
  String get settingsThemeSystem => 'システムに従う';

  @override
  String get settingsThemeLight => 'ライト';

  @override
  String get settingsThemeDark => 'ダーク';

  @override
  String get settingsAccentTitle => 'アクセントカラー';

  @override
  String get settingsAccentBlue => 'ブルー';

  @override
  String get settingsAccentIndigo => 'インディゴ';

  @override
  String get settingsAccentEmerald => 'エメラルド';

  @override
  String get settingsAccentTeal => 'ティール';

  @override
  String get settingsLanguage => '表示言語';

  @override
  String get settingsLanguageSubtitle => 'アプリの表示言語を即座に切り替えます';

  @override
  String get languageFollowSystem => 'システムに従う';

  @override
  String get settingsPasswordGeneratorTitle => 'パスワードジェネレーター';

  @override
  String get settingsPasswordGeneratorSubtitle => '高エントロピーのランダムパスワードとパスフレーズを生成';

  @override
  String get settingsAboutTitle => 'VaultPass クロスプラットフォームパスワードマネージャー';

  @override
  String get settingsAboutEngineNative => 'Rust ネイティブ暗号エンジン (mlock + zxcvbn)';

  @override
  String get settingsAboutEngineDart => 'Dart 互換暗号エンジン';

  @override
  String get categoryLogin => 'ログイン';

  @override
  String get categoryCreditCard => 'クレジットカード';

  @override
  String get categoryIdentity => '個人情報';

  @override
  String get categorySecureNote => 'セキュアメモ';

  @override
  String get categoryPassword => 'パスワード';

  @override
  String get categoryBankAccount => '金融 / 銀行口座';

  @override
  String get categoryLicense => 'ライセンス';

  @override
  String get categoryPassport => '旅行 / パスポート';

  @override
  String get categoryComputer => 'コンピューター';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get categoryMisc => 'その他';

  @override
  String get categoryPasskey => 'パスキー';

  @override
  String get auditStrongLabel => '安全';

  @override
  String get auditStrongDesc => '重複や老朽化のリスクがない強力なパスワード';

  @override
  String get auditBreachedLabel => '漏洩済み';

  @override
  String get auditBreachedDesc => '公開データ漏洩データベースで確認されたパスワード';

  @override
  String get auditWeakLabel => '脆弱';

  @override
  String get auditWeakDesc => '10文字未満またはエントロピーが低いパスワード';

  @override
  String get auditSimilarLabel => '類似 / 重複';

  @override
  String get auditSimilarDesc => '他の項目と重複または酷似しているパスワード';

  @override
  String get auditOldLabel => '長期未変更';

  @override
  String get auditOldDesc => '180日以上変更されていないパスワード';

  @override
  String get auditMissing2faLabel => '2FA 未設定';

  @override
  String get auditMissing2faDesc => 'ワンタイムコードが未設定のログイン項目';

  @override
  String get auditExpiringLabel => '期限切れ間近';

  @override
  String get auditExpiringDesc => '60日以内に期限切れになるカード・証明書';

  @override
  String get sortTitle => 'タイトル';

  @override
  String get sortChineseFirstChar => '中国語頭文字';

  @override
  String get sortUpdatedAt => '更新日時';

  @override
  String get sortCreatedAt => '作成日時';

  @override
  String get browseAllItems => 'すべての項目';

  @override
  String get browseFavorites => 'お気に入り';

  @override
  String get browseCategory => 'カテゴリ';

  @override
  String get browseAudit => 'セキュリティ監査';

  @override
  String get sidebarOther => 'その他';

  @override
  String get sidebarTotp => 'ワンタイムコード';

  @override
  String get sidebarAttachments => '添付ファイル';

  @override
  String get sidebarArchived => 'アーカイブ済み';

  @override
  String get sidebarTrash => 'ゴミ箱';

  @override
  String get sidebarHome => 'ホーム';

  @override
  String get sidebarCategories => 'カテゴリ';

  @override
  String get sidebarTags => 'タグ';

  @override
  String get sidebarNoTags => 'タグなし';

  @override
  String get sidebarAudit => '監査';

  @override
  String get sidebarSwitchVaultTooltip => '保管庫の切替またはロック解除';

  @override
  String get sidebarAllUnlockedVaults => 'ロック解除済みの全保管庫';

  @override
  String sidebarVaultLockedSuffix(String name) {
    return '$name（ロック中）';
  }

  @override
  String get sidebarNewVault => '新しい保管庫';

  @override
  String sidebarAllUnlockedTitle(int count) {
    return 'すべて解除済み ($count)';
  }

  @override
  String get sidebarPrimaryVaultDefault => 'メイン保管庫';

  @override
  String get sidebarLocalOffline => 'オフライン';

  @override
  String sidebarUnlockVaultTitle(String name) {
    return '「$name」をロック解除';
  }

  @override
  String get sidebarPinWrong => 'PIN が正しくありません';

  @override
  String get sidebarMasterWrong => 'マスターパスワードが正しくありません';

  @override
  String get sidebarQuickUnlockFailed => 'クイックロック解除に失敗しました';

  @override
  String get sidebarSwitchToMaster => 'マスターパスワードで解除';

  @override
  String get sidebarSwitchToPin => 'クイック PIN で解除';

  @override
  String get sidebarUnlockWithWindowsHello => 'Windows Hello で解除';

  @override
  String get sidebarUnlockWithBiometric => '生体認証で解除';

  @override
  String get sidebarUnlocking => '解除中...';

  @override
  String get sidebarUnlock => 'ロック解除';

  @override
  String get labelPinCode => 'PIN コード';

  @override
  String get labelMasterPassword => 'マスターパスワード';

  @override
  String get tooltipShowContent => '表示';

  @override
  String get tooltipHideContent => '非表示';

  @override
  String get unlockUseMasterPassword => 'マスターパスワードで解除';

  @override
  String get unlockUsePin => 'PIN で解除';

  @override
  String get unlockWithWindowsHello => 'Windows Hello で解除';

  @override
  String get unlockWithFingerprintOrFace => '指紋 / 顔認証で解除';

  @override
  String get unlockBiometricGeneric => '生体認証で解除';

  @override
  String get unlockRestoreFromWebDav => 'WebDAV から他の保管庫を復元';

  @override
  String unlockPendingAutofillBanner(String target) {
    return '$target への自動入力を待機中';
  }

  @override
  String get unlockSwitchVaultTooltip => '保管庫を切り替え';

  @override
  String get unlockBlockLoadingSettings => 'セキュリティ設定を読み込み中...';

  @override
  String get unlockBlockOsRebooted =>
      'OS の再起動が検出されました。安全のためマスターパスワードでロック解除してください';

  @override
  String get unlockBlockAppRestarted => 'アプリの再起動後はマスターパスワードでロック解除してください';

  @override
  String get onboardingDefaultVaultName => '個人用保管庫';

  @override
  String get onboardingSubtitle => 'オフライン優先 · Argon2id + AES-256-GCM';

  @override
  String get onboardingIntro =>
      'すべてのパスワードは中央サーバーに依存せずローカルで暗号化されます。マスターパスワードを設定してください（紛失すると復元できません）。';

  @override
  String get onboardingVaultNameLabel => '保管庫名';

  @override
  String get onboardingMasterPwdLabel => 'マスターパスワードを設定';

  @override
  String get onboardingConfirmPwdLabel => 'マスターパスワードを確認';

  @override
  String get onboardingPwdTooShort => 'マスターパスワードは 8 文字以上を推奨します';

  @override
  String get onboardingPwdMismatch => 'マスターパスワードが一致しません';

  @override
  String get onboardingEnableWinHello => 'Windows Hello クイックロック解除を有効にする（任意）';

  @override
  String get onboardingEnableBiometric => '指紋 / 顔認証ロック解除を有効にする';

  @override
  String get onboardingEnableWinHelloSubtitle =>
      'システム PIN が許可される場合があります。PC やアプリの再起動後はマスターパスワードが必要です';

  @override
  String get onboardingEnableBiometricSubtitle =>
      'システムのハードウェアキーストアで鍵を保護します（再起動後はマスターパスワード必須）';

  @override
  String get onboardingCreatingBtn => '鍵を導出中...';

  @override
  String get onboardingCreateBtn => '保管庫を作成して開始';

  @override
  String get onboardingRestoreVpxBtn => '.vpx 暗号化バックアップから復元';

  @override
  String get onboardingRestoreWebDavBtn => 'WebDAV クラウドから復元';

  @override
  String get onboardingPickVpxTitle => '.vpx 暗号化バックアップファイルを選択';

  @override
  String get onboardingBackupPwdDialogTitle => 'バックアップのマスターパスワードを入力';

  @override
  String get onboardingBackupPwdHint => 'この .vpx 保管庫のマスターパスワードを入力';

  @override
  String get onboardingRestoreAction => '復元';

  @override
  String onboardingRestoreFailed(String error) {
    return '復元に失敗しました: $error';
  }

  @override
  String get menuFile => 'ファイル';

  @override
  String get menuFileNewVault => '新しい保管庫...';

  @override
  String get menuFileImport => 'パスワードをインポート (CSV / JSON / TXT)...';

  @override
  String get menuFileExport => 'パスワードをエクスポート...';

  @override
  String get menuFileLockNow => '今すぐロック';

  @override
  String get menuView => '表示';

  @override
  String get menuViewLight => 'ライトモード';

  @override
  String get menuViewDark => 'ダークモード';

  @override
  String get menuViewSystemTheme => 'システムテーマに従う';

  @override
  String get menuViewSortTitle => 'タイトル順';

  @override
  String get menuViewSortChinese => '中国語頭文字順';

  @override
  String get menuViewSortUpdated => '更新日時順';

  @override
  String get menuViewSortCreated => '作成日時順';

  @override
  String get menuViewShowItemCount => 'アイテム数を表示';

  @override
  String get menuViewHideSensitive => '機密情報を隠す';

  @override
  String get menuViewCategories => 'カテゴリ';

  @override
  String get menuViewTags => 'タグ';

  @override
  String get menuViewAuditInSidebar => 'サイドバーに監査を表示';

  @override
  String get menuViewShowOldPasswords => '古いパスワードを表示';

  @override
  String get menuViewOthers => 'その他';

  @override
  String get menuViewPrevGroup => '前のグループ';

  @override
  String get menuViewNextGroup => '次のグループ';

  @override
  String get menuItem => '項目';

  @override
  String get menuItemDuplicate => '複製';

  @override
  String get menuItemArchive => 'アーカイブ';

  @override
  String get menuItemUnarchive => 'アーカイブ解除';

  @override
  String get menuItemTrash => 'ゴミ箱へ移動';

  @override
  String get menuItemCopyUsername => 'ユーザー名をコピー';

  @override
  String get menuItemCopyEmail => 'メールをコピー';

  @override
  String get menuItemCopyPassword => 'パスワードをコピー';

  @override
  String get menuItemShowPassword => 'パスワードを表示';

  @override
  String get menuItemHidePassword => 'パスワードを隠す';

  @override
  String get menuItemCopyUrl => 'URL をコピー';

  @override
  String get menuItemCopyOtp => 'OTP をコピー';

  @override
  String get menuItemLaunchUrl => 'URL を開く';

  @override
  String get menuItemChangeCategory => 'カテゴリを変更';

  @override
  String get menuItemAddToVault => '保管庫に追加';

  @override
  String get menuTools => 'ツール';

  @override
  String get menuToolsBreachCheck => 'オンライン漏洩チェック (k-匿名)';

  @override
  String get menuHelp => 'ヘルプ';

  @override
  String get menuHelpAbout => 'VaultPass について';

  @override
  String get homeCreateVaultHint => '保管庫名（例：仕事）';

  @override
  String homeAboutBody(String version, String engine, int templateCount) {
    return 'VaultPass v$version\n\n• オフライン優先クロスプラットフォームパスワードマネージャー（Argon2id + AES-256-GCM · $engine）\n• マルチ保管庫分離、TOTP 2FA、$templateCount 種類のログインテンプレート、WebDAV E2E 暗号化同期、k-匿名漏洩チェックに対応。';
  }

  @override
  String get homeAboutEngineNative => 'Rust ネイティブ暗号エンジン';

  @override
  String get homeAboutEngineDart => 'Dart 互換暗号エンジン';

  @override
  String get homeSaveCredUnknownApp => '不明なアプリ';

  @override
  String get homeSaveCredUpdateTitle => '資格情報の更新または保存';

  @override
  String get homeSaveCredNewTitle => '新しい資格情報を VaultPass に保存';

  @override
  String homeSaveCredAccountSuffix(String username) {
    return '（アカウント: $username）';
  }

  @override
  String homeSaveCredUpdateBody(
    String target,
    String account,
    String existingTitle,
  ) {
    return '「$target」からのログイン情報$accountを検出しました。\n\n既存の項目「$existingTitle」が見つかりました。パスワードを更新しますか？';
  }

  @override
  String homeSaveCredNewBody(String target, String account) {
    return '「$target」からのログイン情報$accountを検出しました。\n\n現在の保管庫に保存しますか？';
  }

  @override
  String get homeSaveCredIgnore => '無視';

  @override
  String get homeSaveCredSaveNew => '新規項目として保存';

  @override
  String get homeSaveCredUpdateBtn => 'パスワードを更新';

  @override
  String get homeSaveCredSaveBtn => '保存';

  @override
  String homeSaveCredUpdatedToast(String title) {
    return '「$title」のパスワードを更新しました';
  }

  @override
  String get homeToolbarGeneratePwd => 'パスワード生成';

  @override
  String get homeToolbarLockTooltip => '今すぐロック';

  @override
  String get homeToolbarNavTooltip => 'ナビゲーションを開く';

  @override
  String homeCategoryChangedToast(String title, String category) {
    return '「$title」のカテゴリを「$category」に変更しました';
  }

  @override
  String homeVaultItemCount(int count) {
    return '$count 件の項目';
  }

  @override
  String homeAddedToVaultToast(String title, String vaultName) {
    return '「$title」を保管庫「$vaultName」に追加しました';
  }

  @override
  String homeDuplicatedToast(String title) {
    return '「$title」を複製しました';
  }

  @override
  String homeUnarchivedToast(String title) {
    return '「$title」のアーカイブを解除しました';
  }

  @override
  String homeArchivedToast(String title) {
    return '「$title」をアーカイブしました';
  }

  @override
  String homeTrashedToast(String title) {
    return '「$title」をゴミ箱に移動しました';
  }

  @override
  String get homeInvalidUrlToast => '無効な URL を開けません';

  @override
  String get homeTabItems => '項目';

  @override
  String get homeTabTotp => '認証コード';

  @override
  String homeClipboardBanner(int seconds) {
    return 'クリップボードの機密データは $seconds 秒後に消去されます';
  }

  @override
  String copiedWithAutoClear(String label, int seconds) {
    return '「$label」をコピーしました（$seconds 秒後に自動消去）';
  }

  @override
  String copiedWithoutAutoClear(String label) {
    return '「$label」をコピーしました';
  }

  @override
  String get dashboardBadge => 'VaultPass オフライン暗号版';

  @override
  String get dashboardSecurityScore => 'セキュリティスコア';

  @override
  String get dashboardScoreExcellent => '優';

  @override
  String get dashboardScoreGood => '良';

  @override
  String get dashboardScoreFair => '可';

  @override
  String get dashboardScoreLow => '低';

  @override
  String get dashboardScoreExplainLink => 'このスコアの意味は？';

  @override
  String get dashboardScoreDialogTitle => 'セキュリティスコアの算出方法';

  @override
  String get dashboardScoreDialogBody =>
      'セキュリティスコアはすべての有効なパスワード項目の総合的な安全性を評価します：\n\n• 脆弱なパスワード、重複/類似パスワード、180日以上未更新、2FA 未設定の項目があるとスコアが下がります。\n• 「漏洩済み」カードをタップすると HaveIBeenPwned k-匿名プロトコルで確認できます（SHA-1 ハッシュの先頭 5 文字のみ送信され、平文は端末外へ送信されません）。';

  @override
  String get dashboardTotalItems => '総項目数';

  @override
  String dashboardBreachCheckedAt(String time) {
    return '漏洩チェック: $time';
  }

  @override
  String get dashboardCardSuffix => '件';

  @override
  String dashboardCheckProgress(int completed, int total) {
    return '確認中 $completed/$total';
  }

  @override
  String get dashboardChecking => '確認中...';

  @override
  String get dashboardCheckOnline => 'オンライン確認';

  @override
  String get dashboardRecheck => '再確認';

  @override
  String get dashboardStrongDialogTitle => '安全な項目';

  @override
  String get dashboardBreachedDialogTitle => '漏洩済み項目（k-匿名確認）';

  @override
  String get dashboardBreachedDialogPrivacy =>
      'プライバシー保護：SHA-1 ハッシュの先頭 5 文字のみを送信し、ローカルで照合します。';

  @override
  String dashboardLastCheckTime(String time) {
    return '最終確認：$time';
  }

  @override
  String get dashboardWeakDialogTitle => '脆弱なパスワード';

  @override
  String get dashboardSimilarDialogTitle => '類似 / 重複パスワード';

  @override
  String get dashboardMissing2faDialogTitle => '2FA 未設定';

  @override
  String get dashboardOldDialogTitle => '長期未変更パスワード';

  @override
  String get dashboardExpiringDialogTitle => '期限切れ間近のカード・証明書';

  @override
  String get dashboardTotpCardLabel => '2FA コード';

  @override
  String get dashboardTotpDialogTitle => 'TOTP 2FA 対応';

  @override
  String get dashboardTotpDialogBody =>
      'RFC 6238 ワンタイムコードが設定されており、リアルタイムで 6/8 桁のコードを確認できます。';

  @override
  String get listEmptyTrashTitle => 'ゴミ箱を空にしますか？';

  @override
  String get listEmptyTrashBody => 'ゴミ箱内のすべての項目が完全に削除され、復元できなくなります。';

  @override
  String get listEmptyTrashConfirm => '完全に削除';

  @override
  String listAutofillBanner(String target) {
    return '自動入力：$target';
  }

  @override
  String get listSortTooltip => '並び順を変更';

  @override
  String get listSortPrefix => '並び順: ';

  @override
  String get listEmptyTrashState => 'ゴミ箱は空です';

  @override
  String get listEmptyArchivedState => 'アーカイブされた項目はありません';

  @override
  String get listEmptyAttachmentsState => '添付ファイルを含む項目はありません';

  @override
  String get listEmptyPasskeyState => 'パスキー項目はありません';

  @override
  String get listEmptyTotpState => 'ワンタイムコード項目はありません';

  @override
  String get listEmptyGenericState => '一致する項目はありません';

  @override
  String itemAttachmentCount(int count) {
    return '$count 件の添付';
  }

  @override
  String get listCopyPasswordTooltip => 'パスワードをコピー';

  @override
  String get listCopiedPasswordToast => 'パスワードをクリップボードにコピーしました';

  @override
  String get detailPreviewCopyContent => '内容をコピー';

  @override
  String detailPreviewFailed(String error) {
    return '添付ファイルのプレビューに失敗しました: $error';
  }

  @override
  String detailExportAttTitle(String fileName) {
    return '暗号化添付ファイル「$fileName」をエクスポート';
  }

  @override
  String detailExportAttDone(String path) {
    return '復号してエクスポートしました: $path';
  }

  @override
  String detailExportAttFailed(String error) {
    return 'エクスポートに失敗しました: $error';
  }

  @override
  String get detailAddAttPickerTitle => '暗号化して添付するファイルを選択（最大 50 MB）';

  @override
  String get detailAttTooLarge => '1 つの添付ファイルは 50 MB を超えられません';

  @override
  String detailAttAddedToast(String fileName) {
    return '「$fileName」を暗号化して添付しました';
  }

  @override
  String detailAttAddFailed(String error) {
    return '添付に失敗しました: $error';
  }

  @override
  String get detailDeleteAttTitle => '暗号化添付ファイルを削除';

  @override
  String detailDeleteAttConfirm(String fileName) {
    return '「$fileName」を削除しますか？ローカルの暗号化チャンクは完全に消去されます。';
  }

  @override
  String detailHistoryTitle(int count) {
    return 'パスワード履歴 ($count)';
  }

  @override
  String get detailHistoryEmpty => 'パスワード変更履歴はありません';

  @override
  String get detailHistoryCopyLabel => '履歴パスワード';

  @override
  String get detailFavoriteTooltip => 'お気に入り';

  @override
  String get detailUnfavoriteTooltip => 'お気に入り解除';

  @override
  String get detailMenuHistory => 'パスワード履歴を表示';

  @override
  String get detailMenuRestore => '項目を復元';

  @override
  String get detailMenuDeletePerm => '完全に削除';

  @override
  String get detailMenuMoveTrash => 'ゴミ箱へ移動';

  @override
  String get detailBackHomeTooltip => 'ホームへ戻る';

  @override
  String get detailNotFound => '項目が見つからないか削除されました';

  @override
  String get detailBackHomeBtn => 'ホームへ戻る';

  @override
  String get detailArchivedBanner => 'この項目はアーカイブ済みです';

  @override
  String detailBreachWarning(int count) {
    return '警告：このパスワードは公開データ漏洩で $count 回検出されています。直ちに変更してください！';
  }

  @override
  String detailAutofillTo(String target) {
    return '$target へ自動入力';
  }

  @override
  String get detailTotpSubtitle => '動的 2 段階認証コード (TOTP)';

  @override
  String get detailTotpCopyLabel => '認証コード';

  @override
  String detailAttHeader(int count) {
    return '暗号化添付ファイル ($count)';
  }

  @override
  String get detailAttAddBtn => 'ファイルを追加';

  @override
  String get detailAttEmptyHint =>
      '添付ファイルはありません。パスポートや秘密鍵などを 64KB チャンクで暗号化保存できます';

  @override
  String detailAttChunkMeta(String size, int chunks) {
    return '$size · $chunks ブロック AES-GCM · ';
  }

  @override
  String get detailAttPreviewTooltip => 'メモリ上で復号プレビュー';

  @override
  String get detailAttExportTooltip => '復号してエクスポート';

  @override
  String get detailAttDeleteTooltip => '添付を削除';

  @override
  String detailLastUpdated(String time) {
    return '最終更新：$time';
  }

  @override
  String get assistantTitle => 'VaultPass アシスタント';

  @override
  String get assistantLockTooltip => '保管庫をロック';

  @override
  String get assistantExpandMainTooltip => 'メインウィンドウを展開';

  @override
  String get assistantHideToTrayTooltip => 'トレイに隠す (Esc)';

  @override
  String get assistantSearchHint => 'サイト / ユーザー名 / タグを検索...';

  @override
  String get assistantEmptyVault => 'この保管庫に項目がありません';

  @override
  String get assistantNoMatches => '一致する項目がありません';

  @override
  String get assistantCopyAccountTooltip => 'アカウントをコピー (Ctrl+U)';

  @override
  String get assistantCopyPasswordTooltip => 'パスワードをコピー (Enter)';

  @override
  String get assistantCopyTotpTooltip => '2FA コードをコピー (Ctrl+T)';

  @override
  String get assistantFooterHint =>
      'Enter パスワード · Ctrl+U アカウント · Ctrl+T 2FA · Esc 隠す';

  @override
  String get assistantCopiedLabelPassword => 'パスワード';

  @override
  String get assistantCopiedLabelAccount => 'アカウント';

  @override
  String get assistantCopiedLabelTotp => '認証コード';

  @override
  String assistantCopiedToast(String label, int seconds) {
    return '$labelをコピーしました（$seconds 秒後に消去）';
  }

  @override
  String assistantCopiedToastPlain(String label) {
    return '$labelをコピーしました';
  }

  @override
  String get addItemTitle => '項目を追加';

  @override
  String get addItemSearchHint => 'すべてのカテゴリから検索...';

  @override
  String get addItemDefault => 'デフォルト';

  @override
  String get addItemFromClipboard => 'クリップボードから追加';

  @override
  String get addItemClipboardEmpty => 'クリップボードが空です';

  @override
  String get addItemClipboardNoteTitle => 'クリップボードメモ';

  @override
  String get addItemNoMatch => '一致するテンプレートまたはカテゴリがありません';

  @override
  String get addItemCreateDefaultLogin => 'デフォルトログインを作成';

  @override
  String editorNewTitle(String category) {
    return '新規$category';
  }

  @override
  String get editorEditTitle => '項目を編集';

  @override
  String get editorTitleLabel => 'タイトル *';

  @override
  String get editorTitleHint => '例：GitHub、クレジットカード';

  @override
  String get editorTitleRequired => 'タイトルを入力してください';

  @override
  String editorSaveFailed(String error) {
    return '保存に失敗しました: $error';
  }

  @override
  String get editorDefaultLoginBadge => 'デフォルトログイン';

  @override
  String get editorChangeTemplate => 'テンプレートを変更';

  @override
  String get editorTargetVaultLabel => '保存先の保管庫';

  @override
  String get editorSectionFields => 'フィールド情報';

  @override
  String get editorGeneratePasswordTooltip => '強力なパスワードを生成';

  @override
  String get editorImportTotpTooltip => 'QR スキャン / 2FA インポート';

  @override
  String get editorDeleteFieldTooltip => 'フィールドを削除';

  @override
  String get editorTotpHint => 'Base32 シークレットまたは otpauth://totp/... を貼り付け';

  @override
  String get editorAddCustomField => 'カスタムフィールドを追加';

  @override
  String get editorCustomFieldName => 'フィールド名';

  @override
  String get editorCustomFieldType => 'フィールドタイプ';

  @override
  String get editorCustomFieldSensitive => '機密情報としてマスク表示';

  @override
  String get editorAddBtn => '追加';

  @override
  String get editorSectionTagsAttachments => 'タグと添付ファイル';

  @override
  String get editorTagsLabel => 'タグ（カンマまたはセミコロン区切り）';

  @override
  String get editorTagsHint => '例：仕事, 金融; よく使う';

  @override
  String editorAttPendingMeta(String size) {
    return '$size · 保存時に暗号化';
  }

  @override
  String editorAttSavedMeta(String size, int chunks) {
    return '$size · $chunks ブロック暗号化済み';
  }

  @override
  String get editorAttHint =>
      '証明書写真・SSH 秘密鍵・リカバリコードなどを 64KB AES-256-GCM で暗号化保存';

  @override
  String get editorTotpInvalid => '有効な TOTP シークレットまたは QR コードが検出されませんでした';

  @override
  String get editorTotpSelectTitle => '入力する 2FA アカウントを選択';

  @override
  String editorTotpAccountFallback(int index) {
    return 'アカウント #$index';
  }

  @override
  String get editorTotpFilledToast => '2FA 設定を入力しました';

  @override
  String get fieldTypeText => 'テキスト';

  @override
  String get fieldTypeEmail => 'メール';

  @override
  String get fieldTypePhone => '電話番号';

  @override
  String get fieldTypePassword => 'パスワード / 機密';

  @override
  String get fieldTypeUrl => 'URL';

  @override
  String get fieldTypeTotp => 'TOTP シークレット';

  @override
  String get fieldTypePasskey => 'パスキー';

  @override
  String get fieldTypeNote => '複数行メモ';

  @override
  String get fieldLabelUsername => 'ユーザー名 / アカウント';

  @override
  String get fieldLabelUsernameShort => 'ユーザー名';

  @override
  String get fieldLabelEmail => 'メール';

  @override
  String get fieldLabelEmailFull => 'メールアドレス';

  @override
  String get fieldLabelPhone => '電話番号';

  @override
  String get fieldLabelPassword => 'パスワード';

  @override
  String get fieldLabelUrl => 'ウェブサイト (URL)';

  @override
  String get fieldLabelTotp => 'ワンタイムコード (TOTP)';

  @override
  String get fieldLabelNote => 'メモ';

  @override
  String get fieldLabelHolder => 'カード名義人';

  @override
  String get fieldLabelCardNumber => 'カード番号';

  @override
  String get fieldLabelCardExpiry => '有効期限 (MM/YY)';

  @override
  String get fieldLabelCvv => 'セキュリティコード (CVV)';

  @override
  String get fieldLabelCardPin => '暗証番号 (PIN)';

  @override
  String get fieldLabelBank => '発行銀行';

  @override
  String get fieldLabelBankName => '銀行名';

  @override
  String get fieldLabelBankOwner => '口座名義';

  @override
  String get fieldLabelAccountNo => '口座番号';

  @override
  String get fieldLabelBranch => '支店 / Swift';

  @override
  String get fieldLabelBankPin => 'オンラインバンキング PIN';

  @override
  String get fieldLabelReservedPhone => '登録電話番号';

  @override
  String get fieldLabelFullName => '氏名';

  @override
  String get fieldLabelIdNumber => '身分証明書番号';

  @override
  String get fieldLabelContactPhone => '連絡先電話番号';

  @override
  String get fieldLabelAddress => '住所';

  @override
  String get fieldLabelBirthday => '生年月日';

  @override
  String get fieldLabelSecureNoteContent => '暗号化メモ内容';

  @override
  String get fieldLabelProduct => 'ソフトウェア名';

  @override
  String get fieldLabelLicenseKey => 'ライセンスキー';

  @override
  String get fieldLabelLicenseEmail => '登録メール';

  @override
  String get fieldLabelLicenseUrl => '公式サイト / ダウンロード';

  @override
  String get fieldLabelExpiryDate => '有効期限';

  @override
  String get fieldLabelSsid => 'ネットワーク名 (SSID)';

  @override
  String get fieldLabelWifiPassword => 'Wi-Fi パスワード';

  @override
  String get fieldLabelWifiSecurity => '暗号化方式';

  @override
  String get fieldLabelRouterUrl => 'ルーター管理 URL';

  @override
  String get fieldLabelAdminPassword => '管理者パスワード';

  @override
  String get fieldLabelPassportHolder => '名義人氏名';

  @override
  String get fieldLabelPassportNo => 'パスポート番号';

  @override
  String get fieldLabelCountry => '発行国 / 地域';

  @override
  String get fieldLabelIssuedAt => '発行日';

  @override
  String get fieldLabelPassportExpiry => '有効期限 (YYYY-MM-DD)';

  @override
  String get fieldLabelRelatedUrl => '関連 URL';

  @override
  String get fieldLabelHost => 'ホスト名 / IP';

  @override
  String get fieldLabelOs => 'OS';

  @override
  String get fieldLabelLoginPassword => 'ログインパスワード';

  @override
  String get fieldLabelPort => 'ポート / SSH';

  @override
  String get fieldLabelMiscAccount => 'ID / アカウント';

  @override
  String get fieldLabelMiscSecret => '機密内容';

  @override
  String get fieldLabelMiscUrl => '関連リンク';

  @override
  String get fieldLabelPasskeyRpId => 'ウェブサイト / ドメイン (RP ID)';

  @override
  String get fieldLabelPasskeyId => 'パスキー / 公開鍵';

  @override
  String get fieldLabelPasskeyPrivateKey => '秘密鍵 / 資格情報鍵';

  @override
  String get fieldLabelPasskeyRecovery => 'リカバリコード';

  @override
  String get strengthEnterPassword => 'パスワードを入力してください';

  @override
  String strengthPrefix(String level) {
    return '強度：$level';
  }

  @override
  String get strengthVeryWeak => '非常に弱い';

  @override
  String get strengthWeak => '弱い';

  @override
  String get strengthFair => '普通';

  @override
  String get strengthStrong => '強い';

  @override
  String get strengthVeryStrong => '非常に強い';

  @override
  String get templatePickerTitle => 'ログインテンプレートを選択';

  @override
  String get templatePickerSearchHint => 'サイト名または URL を検索（例：Google、Steam）...';

  @override
  String get templatePickerEmpty => '一致するテンプレートが見つかりません';

  @override
  String get templatePickerNotFound => 'プリセットのサイトテンプレートがありません';

  @override
  String templatePickerCreateNamed(String name) {
    return '「$name」でカスタムログインを作成';
  }

  @override
  String get templatePickerCustomTitle => 'カスタムログイン（空テンプレート）';

  @override
  String get templatePickerCustomSubtitle => 'サイト名と URL を手動で入力';

  @override
  String get auditTitle => 'セキュリティ監査';

  @override
  String get auditGoodEmpty => '良好です！該当するリスク項目はありません';

  @override
  String get auditScoreTitle => 'パスワード健全性スコア';

  @override
  String auditTotalChecked(int count) {
    return 'パスワードを含む $count 項目を確認済み';
  }

  @override
  String get auditCardWeakTitle => '脆弱なパスワード';

  @override
  String get auditCardWeakSubtitle => '10文字未満またはエントロピー不足';

  @override
  String get auditCardWeakGroup => '脆弱なパスワード項目';

  @override
  String get auditCardReusedTitle => '使い回されたパスワード';

  @override
  String auditCardReusedSubtitle(int count) {
    return '$count グループのパスワードが複数サイトで共用';
  }

  @override
  String get auditCardReusedGroup => '重複パスワード項目';

  @override
  String get auditCardOldTitle => '長期間未変更のパスワード';

  @override
  String get auditCardOldSubtitle => '180日以上未更新';

  @override
  String get auditCardMissing2faTitle => '2FA 未設定';

  @override
  String get auditCardMissing2faSubtitle => 'TOTP シークレットが未設定のログイン';

  @override
  String get auditCardMissing2faGroup => '2FA 未設定のログイン';

  @override
  String get auditCardExpiringTitle => '期限切れ間近・期限切れのカード/証明書';

  @override
  String get auditCardExpiringSubtitle => '60日以内に期限切れ';

  @override
  String get auditCardExpiringGroup => '期限切れ間近のカード/証明書';

  @override
  String get browseOpenMenuTooltip => 'カテゴリメニューを開く';

  @override
  String get pwdGenTitle => 'パスワードジェネレーター';

  @override
  String get pwdGenRegenerate => '再生成';

  @override
  String get pwdGenUseThis => 'このパスワードを使用';

  @override
  String get pwdGenCopy => 'パスワードをコピー';

  @override
  String pwdGenCopiedAutoClear(int seconds) {
    return 'コピーしました（$seconds 秒後に自動消去）';
  }

  @override
  String get pwdGenCopied => 'パスワードをクリップボードにコピーしました';

  @override
  String get pwdGenModeRandom => 'ランダムパスワード';

  @override
  String get pwdGenModePassphrase => 'パスフレーズ';

  @override
  String get pwdGenLengthLabel => '文字数';

  @override
  String pwdGenLengthValue(int length) {
    return '$length 文字';
  }

  @override
  String get pwdGenUppercase => '大文字 (A-Z)';

  @override
  String get pwdGenLowercase => '小文字 (a-z)';

  @override
  String get pwdGenDigits => '数字 (0-9)';

  @override
  String get pwdGenSymbols => '記号 (!@#\\\$...)';

  @override
  String get pwdGenExcludeAmbiguous => '紛らわしい文字を除外 (0/O, 1/l/I)';

  @override
  String get pwdGenWordCountLabel => '単語数';

  @override
  String pwdGenWordCountValue(int count) {
    return '$count 語';
  }

  @override
  String get pwdGenSeparatorLabel => '区切り文字';

  @override
  String get pwdGenSpace => 'スペース';

  @override
  String get pwdGenCapitalize => '頭文字を大文字';

  @override
  String get pwdGenIncludeNumber => 'ランダムな数字を追加';

  @override
  String get pwdGenWordlistHint => '単語リスト：EFF 7,776語標準リスト（約 12.9 bits/語）';

  @override
  String get totpScreenTitle => 'ワンタイムコード (2FA)';

  @override
  String get totpImportTooltip => 'スキャン / 画像から 2FA をインポート';

  @override
  String get totpManualAddTooltip => 'TOTP 付きログインを手動追加';

  @override
  String get totpEmptyHint =>
      'TOTP が設定された項目はありません。\nQR スキャン、画像認識、または otpauth:// リンクからインポートできます。';

  @override
  String totpCopiedToast(String title) {
    return '$title の認証コードをコピーしました';
  }

  @override
  String get totpSheetTitle => '2FA コードのスキャン / インポート';

  @override
  String get totpSheetCameraTitle => 'カメラでスキャン';

  @override
  String get totpSheetCameraSubtitle => 'Web の 2FA QR コードや移行用 QR コードを読み取ります';

  @override
  String get totpSheetClipboardTitle => 'クリップボードの画像を認識';

  @override
  String get totpSheetClipboardSubtitle => 'Win+Shift+S 等でスクショ後にタップして読み取ります';

  @override
  String get totpSheetFileTitle => '画像ファイルから QR コードを認識';

  @override
  String get totpSheetFileSubtitle => 'PNG / JPG / BMP / WebP に対応';

  @override
  String get totpSheetManualTitle => 'otpauth:// または Base32 鍵を貼り付け';

  @override
  String get totpSheetManualSubtitle => 'Google Authenticator 移行リンクにも対応';

  @override
  String get totpClipboardNoImage => 'クリップボードに画像がありません。先にスクリーンショットを撮ってください';

  @override
  String get totpClipboardNoQr => 'クリップボード画像から QR コードを検出できませんでした';

  @override
  String get totpPickImageTitle => '2FA QR コードを含む画像を選択';

  @override
  String get totpFileNoQr => '選択した画像から QR コードを検出できませんでした';

  @override
  String get totpManualDialogTitle => '2FA キーまたは QR リンクを貼り付け';

  @override
  String get totpManualDialogHint =>
      'otpauth://totp/...、otpauth-migration://... または Base32';

  @override
  String get totpManualParseBtn => '解析';

  @override
  String get totpDefaultLoginTitle => '2FA ログイン';

  @override
  String get totpInvalidData => '有効な 2FA QR コードまたは移行データが見つかりません';

  @override
  String get totpHotpUnsupported => 'カウンター方式の HOTP は未対応です（TOTP のみ対応）';

  @override
  String get totpRecognizedTitle => '2FA 認証コードを認識しました';

  @override
  String get totpUnspecifiedIssuer => '発行元未指定';

  @override
  String get totpBindExistingBtn => '既存項目に紐付け';

  @override
  String get totpCreateNewBtn => '新規ログイン作成';

  @override
  String totpCreatedWith2fa(String title) {
    return '「$title」を作成し 2FA を有効にしました';
  }

  @override
  String get totpNoBindableItems => '紐付け可能な項目がありません。先に作成してください';

  @override
  String get totpSelectBindTitle => '紐付ける項目を選択';

  @override
  String totpBoundToItem(String title) {
    return '「$title」に 2FA コードを紐付けました';
  }

  @override
  String totpBatchMigrateTitle(int count) {
    return 'Google Authenticator 一括移行 ($count 件)';
  }

  @override
  String totpBatchHotpSkipped(int count) {
    return '注：HOTP 項目 $count 件は自動的にスキップされました。';
  }

  @override
  String totpBatchImportBtn(int count) {
    return '選択項目をインポート ($count)';
  }

  @override
  String totpBatchImportedToast(int count) {
    return '$count 件の 2FA ログインをインポートしました';
  }

  @override
  String get qrScannerTitle => '2FA QR コードをスキャン';

  @override
  String get qrFlashOffTooltip => 'ライトをオフ';

  @override
  String get qrFlashOnTooltip => 'ライトをオン';

  @override
  String get qrGalleryBtn => 'アルバムから';

  @override
  String get qrScannerHint => '2FA QR コードまたは移行用 QR コードを枠内に合わせてください';

  @override
  String webdavConfigTitle(String name) {
    return 'WebDAV クラウド同期 · $name';
  }

  @override
  String get webdavConfigInfo =>
      'すべてのデータはローカルで AES-256-GCM 暗号化されてから WebDAV サーバーへアップロードされます。';

  @override
  String get webdavPresetJianguoyun => '堅果雲プリセット';

  @override
  String get webdavPresetNextcloud => 'Nextcloud 例';

  @override
  String get webdavServerUrlLabel => 'WebDAV サーバー URL';

  @override
  String get webdavUsernameLabel => 'ユーザー名 / メール';

  @override
  String get webdavPasswordLabel => 'アプリパスワード / WebDAV パスワード';

  @override
  String get webdavRemoteDirLabel => 'リモートディレクトリパス';

  @override
  String get webdavAutoSyncTitle => '変更時に自動同期';

  @override
  String get webdavAutoSyncSubtitle => '項目の追加・編集・削除後に自動でアップロードして統合します（推奨）';

  @override
  String get webdavTestBtn => '接続テスト';

  @override
  String get webdavTestSuccess => 'WebDAV 接続テストに成功しました！';

  @override
  String get webdavSaveAndSyncBtn => '保存して今すぐ同期';

  @override
  String get webdavRequireUrlAndUser => 'WebDAV サーバー URL とユーザー名を入力してください';

  @override
  String webdavSaveAndSyncDone(int downloaded, int uploaded) {
    return '保存・同期完了：取得 $downloaded 件、送信 $uploaded 件';
  }

  @override
  String get webdavRestoreTitle => 'WebDAV から保管庫を復元';

  @override
  String get webdavRestoreScanBtn => 'リモート保管庫をスキャン (.vpx / 差分ディレクトリ)';

  @override
  String get webdavRestoreScanningBtn => 'スキャン中...';

  @override
  String webdavRestoreFoundCount(int count) {
    return '$count 件のリモート保管庫が見つかりました：';
  }

  @override
  String get webdavRestoreNoFiles => '.vpx ファイルが見つかりません。下にファイル名を直接入力できます';

  @override
  String get webdavRestoreManualIdLabel => 'リモートファイル名または保管庫 ID';

  @override
  String get webdavRestoreManualIdHint => '例：6f1a2b3c-... または myvault.vpx';

  @override
  String get webdavRestoreVaultPwdLabel => '保管庫マスターパスワード';

  @override
  String get webdavRestoreMissingId => '復元する保管庫ファイル ID を選択または入力してください';

  @override
  String get webdavRestoreMissingPwd => '復号のためマスターパスワードを入力してください';

  @override
  String get webdavRestoreAction => '取得してロック解除';

  @override
  String get webdavRestoreActionBusy => '復元中...';

  @override
  String webdavRestoreLinkedToast(String name) {
    return 'WebDAV から「$name」を復元し同期 ID を関連付けました';
  }

  @override
  String webdavRestoreClonedToast(String name) {
    return '同一 ID の保管庫が既に存在するため、新しいコピー「$name」としてインポートしました';
  }

  @override
  String get exportVerifyTitle => 'エクスポート前の本人確認';

  @override
  String exportVerifyHeader(String vaultName, String formatLabel) {
    return '保管庫：$vaultName\n形式：$formatLabel';
  }

  @override
  String exportVerifyPlaintextWarn(String ext) {
    return 'セキュリティ警告：$ext は暗号化されない平文形式です。すべてのパスワードと TOTP 鍵が閲覧可能になります。取り扱いと移行後の削除にご注意ください！';
  }

  @override
  String get exportVerifyEncryptedDesc => '暗号化バックアップのエクスポート前にマスターパスワードを再確認します。';

  @override
  String get exportVerifyPwdLabel => '続行するにはマスターパスワードを入力';

  @override
  String get exportVerifyPwdWrong => 'マスターパスワードが正しくありません';

  @override
  String get exportVerifyBtn => '確認してエクスポート';

  @override
  String get exportVerifyingBtn => '確認中...';

  @override
  String get exportFormatTitle => 'パスワードのエクスポート — 形式を選択';

  @override
  String exportFormatSubtitle(String name, int count) {
    return '保管庫「$name」には $count 件の有効な項目があります：';
  }

  @override
  String get exportBadgeEncrypted => '暗号化';

  @override
  String get exportBadgePlaintext => '平文';

  @override
  String get exportNextVerifyBtn => '次へ（パスワード確認）';

  @override
  String get exportLockedCancelled => '保管庫がロックされたためキャンセルしました';

  @override
  String exportDialogTitleEncrypted(String label) {
    return '$label をエクスポート';
  }

  @override
  String exportDialogTitlePlaintext(String label) {
    return '$label をエクスポート（平文・取扱注意）';
  }

  @override
  String exportSuccessToast(String label, String path) {
    return '$label をエクスポートしました: $path';
  }

  @override
  String exportFailedToast(String error) {
    return 'エクスポート失敗：$error';
  }

  @override
  String exportShareSubjectEncrypted(String name) {
    return 'VaultPass 暗号化バックアップ ($name)';
  }

  @override
  String exportShareSubjectPlaintext(String label) {
    return 'VaultPass $label エクスポート（平文・取扱注意）';
  }

  @override
  String get importPickTitle => 'インポートするファイルを選択 (CSV / JSON / TXT)';

  @override
  String get importVpxRedirect =>
      'これは暗号化保管庫 (.vpx) です。ロック画面の「.vpx 暗号化バックアップから復元」を使用してください';

  @override
  String importUnsupportedExt(Object ext) {
    return '.$ext バイナリファイルは非対応です。CSV、JSON、または TXT を選択してください';
  }

  @override
  String get importTooLarge => 'ファイルサイズが大きすぎます（50 MB 超）';

  @override
  String get importNoRecords => 'インポート可能なパスワード記録が見つかりませんでした';

  @override
  String importSuccessToast(int count, String format) {
    return '$count 件インポートしました（形式：$format）';
  }

  @override
  String importFailedToast(String error) {
    return 'インポート失敗：$error';
  }

  @override
  String get totpLiveCodeLabel => '現在のワンタイムコード';

  @override
  String get totpInvalidConfigHint =>
      '有効な TOTP 設定として解析できません。シークレットを確認するか再度スキャンしてください';

  @override
  String get totpMultiMigrationHint =>
      '複数アカウントの移行 QR コードを検出しました。右側のスキャンボタンから1件選択するか、ワンタイムコード画面で一括インポートしてください';

  @override
  String get detailTotpSecretLabel => 'TOTP シークレット設定';

  @override
  String get totpComputingPlaceholder => '計算中...';

  @override
  String get settingsGroupDiagnostics => '診断とフィードバック';

  @override
  String get settingsDiagnosticLoggingTitle => 'ローカル診断ログを有効にする';

  @override
  String get settingsDiagnosticLoggingSubtitle =>
      '実行時エラーと診断イベントをマスク済みログファイルに記録します（パスワード・鍵・URL は含まれません）';

  @override
  String get settingsViewDiagnosticsTitle => '診断ログの表示とエクスポート';

  @override
  String get settingsViewDiagnosticsSubtitle => 'マスク済み実行ログの確認、ファイル出力、または履歴の消去';

  @override
  String get settingsGithubFeedbackTitle => 'GitHub にワンクリックでフィードバック';

  @override
  String get settingsGithubFeedbackSubtitle =>
      'マスク済みログと環境情報を自動添付して GitHub Issue ページを開きます';

  @override
  String get menuHelpDiagnostics => '診断ログを表示';

  @override
  String get menuHelpFeedback => 'GitHub フィードバックを送信...';

  @override
  String get diagLogViewerTitle => '診断ログ';

  @override
  String get diagLogStatusEnabled => 'ログ記録有効';

  @override
  String get diagLogStatusDisabled => 'ログ記録無効（メモリのみ）';

  @override
  String diagLogStatsSummary(int count, String size) {
    return '$count 件 · $size';
  }

  @override
  String get diagLogEmptyHint => '診断ログはまだありません。調査する場合は診断ログを有効にして問題を再現してください。';

  @override
  String get diagCopyLogs => 'ログをコピー';

  @override
  String get diagLogsCopiedToast => 'マスク済み診断ログをクリップボードにコピーしました';

  @override
  String get diagExportLogs => 'ログをエクスポート';

  @override
  String get diagExportLogsDialogTitle => '診断ログをエクスポート';

  @override
  String diagExportSuccessToast(String path) {
    return '診断ログを $path にエクスポートしました';
  }

  @override
  String diagExportFailedToast(String error) {
    return '診断ログのエクスポートに失敗しました: $error';
  }

  @override
  String get diagClearLogs => 'ログを消去';

  @override
  String get diagLogsClearedToast => '診断ログを消去しました';

  @override
  String get diagSubmitToGithub => 'GitHub に送信';

  @override
  String get feedbackGithubTitle => 'GitHub フィードバック送信';

  @override
  String get feedbackTypeBug => 'バグ報告';

  @override
  String get feedbackTypeFeature => '機能リクエスト';

  @override
  String get feedbackTitleLabel => 'タイトル（任意）';

  @override
  String get feedbackTitleHint => '問題や提案の概要を入力';

  @override
  String get feedbackDescLabel => '問題の詳細 / 再現手順';

  @override
  String get feedbackDescHint => '発生した現象や再現手順、ご要望を入力してください...';

  @override
  String get feedbackIncludeLogsTitle => '診断ログを自動インポート（マスク済み）';

  @override
  String get feedbackIncludeLogsSubtitle =>
      'パスワード・鍵・TOTP・メール・URL・ユーザーパスを自動でマスクして添付します';

  @override
  String get feedbackImportLogFile => '外部ログファイルをインポート...';

  @override
  String get feedbackImportLogFileDialogTitle => 'インポートするログファイルを選択';

  @override
  String feedbackImportedFileChip(String name, int lines) {
    return '$name をインポート済み（$lines 行）';
  }

  @override
  String feedbackImportFailedToast(String error) {
    return 'ログファイルの読み込みに失敗しました: $error';
  }

  @override
  String get feedbackLoggingOffBanner =>
      '診断ログが無効でキャッシュもありません。問題を再現する前に有効にすることをおすすめします。';

  @override
  String get feedbackEnableLoggingNow => '今すぐ有効化';

  @override
  String feedbackLogsLineCount(int lines) {
    return 'マスク済みログ $lines 行が添付されます';
  }

  @override
  String get feedbackNoLogsWillAttach => 'ログがないため環境情報のみが添付されます';

  @override
  String get feedbackOpenGithubBtn => 'ログを取り込んで GitHub を開く';

  @override
  String get feedbackOpenedToast => 'GitHub フィードバックページを開き、全文をクリップボードにコピーしました';

  @override
  String get feedbackOpenedTruncatedToast =>
      'GitHub フィードバックページを開きました（URL 長制限のため一部省略。全文はクリップボードにコピー済みです）';

  @override
  String get feedbackLaunchFailedToast =>
      'ブラウザを開けませんでした。全文をクリップボードにコピーしたため GitHub Issues に貼り付けて送信してください';

  @override
  String get editorVaultLockedError => '保管庫はロックされています';

  @override
  String get editorDiscardTitle => '未保存の変更を破棄しますか？';

  @override
  String get editorDiscardMessage => '未保存の変更があります。このまま離れると変更は失われます。';

  @override
  String get editorDiscardBtn => '破棄';

  @override
  String get settingsAutofillOpenFailed =>
      'システムの自動入力設定を開けませんでした。システム設定から VaultPass を手動で有効にしてください。';

  @override
  String importSkippedSuffix(Object count) {
    return '（無効または削除済みの $count 件をスキップ）';
  }

  @override
  String get feedbackLogTooLarge => 'ファイルサイズが 5 MB の上限を超えています';

  @override
  String get exportFormatVpxLabel => '暗号化バックアップ (.vpx)';

  @override
  String get exportFormatVpxDesc =>
      'Argon2id + AES-256-GCM のエンドツーエンド暗号化で全データを保持します。バックアップと移行に推奨されます。';

  @override
  String get exportFormatJsonLabel => 'JSON ファイル (.json)';

  @override
  String get exportFormatJsonDesc => 'カテゴリ・カスタムフィールド・タグ・お気に入りを保持した構造化プレーンテキスト。';

  @override
  String get exportFormatCsvLabel => 'CSV 表形式 (.csv)';

  @override
  String get exportFormatCsvDesc =>
      '汎用プレーンテキスト表（Excel 対応 UTF-8 BOM 付き）。主要パスワード管理ツール互換。';

  @override
  String get exportFormatTxtLabel => 'プレーンテキスト (.txt)';

  @override
  String get exportFormatTxtDesc => '項目ごとの読みやすい形式で、確認・印刷・再インポートに便利です。';

  @override
  String get templateGroupTechAndCloud => 'テック・クラウド';

  @override
  String get templateGroupSocial => 'SNS・コミュニティ';

  @override
  String get templateGroupShoppingAndPay => 'ショッピング・決済';

  @override
  String get templateGroupGaming => 'ゲーム';

  @override
  String get templateGroupMedia => 'メディア・娯楽';

  @override
  String get templateGroupDevAndWork => '開発・仕事';

  @override
  String get pwdWarn1 => 'キーボードの連続配列は推測されやすいです';

  @override
  String get pwdWarn2 => '短いキーボードパターンは推測されやすいです';

  @override
  String get pwdWarn3 => '同じ文字の繰り返し（aaa など）は簡単に破られます';

  @override
  String get pwdWarn4 => 'パターンの繰り返しは単純な繰り返しより少し強いだけです';

  @override
  String get pwdWarn5 => '世界の Top-10 に含まれる非常に危険なパスワードです';

  @override
  String get pwdWarn6 => '世界の Top-100 に含まれるよくある弱いパスワードです';

  @override
  String get pwdWarn7 => '非常によく使われる弱いパスワードです';

  @override
  String get pwdWarn8 => 'よくある弱いパスワードに酷似しています';

  @override
  String get pwdWarn9 => 'abc や 1234 のような連続文字は推測されやすいです';

  @override
  String get pwdWarn10 => '最近の西暦は推測されやすいです';

  @override
  String get pwdWarn11 => '一般的な単語1つだけでは辞書攻撃に弱いです';

  @override
  String get pwdWarn12 => '日付パターンは推測されやすいです';

  @override
  String get pwdWarn13 => '名前や姓だけの組み合わせは推測されやすいです';

  @override
  String get pwdWarn14 => 'よくある人名や姓が含まれています';

  @override
  String get pwdWarn15 => 'よくある弱いパスワードで、辞書攻撃で簡単に破られます';

  @override
  String get pwdWarn16 => '弱い語根、キーボード配列、または西暦の組み合わせが含まれています';

  @override
  String get settingsCheckUpdateTitle => 'アップデートを確認';

  @override
  String settingsCheckUpdateSubtitle(String version) {
    return '現在のバージョン v$version · GitHub Releases から最新情報を取得';
  }

  @override
  String get settingsCheckUpdateChecking => 'アップデートを確認中...';

  @override
  String settingsCheckUpdateUpToDate(String version) {
    return '最新バージョンです (v$version)';
  }

  @override
  String settingsCheckUpdateAvailable(String version) {
    return '新バージョン v$version が利用可能です。タップして詳細とダウンロードを表示';
  }

  @override
  String get settingsCheckUpdateBadgeNew => '新着';

  @override
  String get settingsCheckUpdateActionRetry => '再試行';

  @override
  String get menuHelpCheckUpdate => 'アップデートを確認...';

  @override
  String get updateDialogTitle => 'アップデートを確認';

  @override
  String get updateDialogAvailableTitle => 'アップデートがあります';

  @override
  String get updateDialogUpToDateTitle => '最新バージョンです';

  @override
  String get updateDialogFailedTitle => 'アップデートの確認に失敗しました';

  @override
  String updateDialogVersionCompare(String current, String latest) {
    return '現在 v$current → 最新 v$latest';
  }

  @override
  String updateDialogPublishedAt(String date) {
    return '公開日：$date';
  }

  @override
  String get updateDialogReleaseNotesLabel => 'リリースノート';

  @override
  String get updateDialogNoReleaseNotes => 'このバージョンのリリースノートはありません。';

  @override
  String updateDialogDownloadAssetBtn(String name) {
    return 'ダウンロード ($name)';
  }

  @override
  String get updateDialogOpenReleaseBtn => 'GitHub リリースページを開く';

  @override
  String get updateDialogRecheckBtn => '再確認';

  @override
  String updateUpToDateToast(String version) {
    return '最新バージョンを使用しています (v$version)';
  }

  @override
  String get updateOpenUrlFailedToast =>
      'ブラウザを開けませんでした。ダウンロードリンクをクリップボードにコピーしました';

  @override
  String get updateErrorNetwork => 'ネットワークエラーにより GitHub に接続できませんでした';

  @override
  String get updateErrorTimeout => '確認がタイムアウトしました。しばらくしてから再試行してください';

  @override
  String get updateErrorRateLimited =>
      'GitHub API のレート制限に達しました。しばらくしてから再試行してください';

  @override
  String get updateErrorNoRelease => '公開済みのリリースが見つかりませんでした';

  @override
  String updateErrorHttp(int code) {
    return '更新サーバーからエラーが返されました (HTTP $code)';
  }

  @override
  String get updateErrorInvalidResponse => '更新情報を解析できませんでした';
}
