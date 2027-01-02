<div align="center">

  <img src="../assets/vaultpass-logo.svg" width="112" height="112" alt="VaultPass Logo" />

  # VaultPass

  **Flutter と Rust で構築された、オフラインファースト・ゼロ知識のクロスプラットフォーム パスワードマネージャー。**

  <p>
    🌐
    <a href="../../README.md">English</a> ·
    <a href="./README.zh-CN.md">简体中文</a> ·
    <a href="./README.zh-TW.md">繁體中文</a> ·
    <b>日本語</b> ·
    <a href="./README.ko.md">한국어</a>
  </p>

  <p>
    <a href="https://github.com/s1150574460-hue/VaultPass/releases/latest">
      <img src="https://img.shields.io/github/v/release/s1150574460-hue/VaultPass?style=flat-square&logo=github&color=2563EB" alt="Latest Release" />
    </a>
    <a href="https://github.com/s1150574460-hue/VaultPass/releases">
      <img src="https://img.shields.io/github/downloads/s1150574460-hue/VaultPass/total?style=flat-square&color=10B981" alt="Total Downloads" />
    </a>
    <a href="https://github.com/s1150574460-hue/VaultPass/actions/workflows/apple-build.yml">
      <img src="https://img.shields.io/github/actions/workflow/status/s1150574460-hue/VaultPass/apple-build.yml?style=flat-square&label=Apple%20CI" alt="Apple CI Status" />
    </a>
    <img src="https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Android%20%7C%20iOS%20%7C%20Linux-1E40AF?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/Built%20with-Flutter%20%2B%20Rust-0EA5E9?style=flat-square" alt="Built with Flutter and Rust" />
    <a href="../../LICENSE">
      <img src="https://img.shields.io/github/license/s1150574460-hue/VaultPass?style=flat-square&color=6366F1" alt="License" />
    </a>
    <a href="https://github.com/s1150574460-hue/VaultPass/stargazers">
      <img src="https://img.shields.io/github/stars/s1150574460-hue/VaultPass?style=flat-square" alt="GitHub Stars" />
    </a>
  </p>

  <p>
    <a href="#-ダウンロード">ダウンロード</a> ·
    <a href="#-主な機能">主な機能</a> ·
    <a href="#-アーキテクチャとセキュリティ">アーキテクチャ</a> ·
    <a href="#-クイックセットアップ">拡張機能と自動入力</a> ·
    <a href="#-ソースからのビルド">ビルド</a> ·
    <a href="../../SECURITY.md">セキュリティ</a>
  </p>

</div>

---

<p align="center">
  <img src="../assets/vaultpass-preview.png" alt="VaultPass マルチプラットフォーム プレビュー" width="900" />
</p>

## ✨ VaultPass の特徴

**VaultPass** は Enpass のローカルファースト思想に着想を得たパスワードマネージャーです。ベンダー専用クラウドやトラッキング、サブスクリプションに縛られず、すべての認証情報を手元で安全に管理できます。

- **100% オフラインファースト＆ゼロ知識暗号化**: ネイティブ **Rust 暗号コア**（`Argon2id` + `AES-256-GCM`）でローカル暗号化し、**SQLCipher**（`SQLite3MultipleCiphers`）および `.vpx` v2 コンテナに保存します。
- **自由なクラウド同期**: エンドツーエンド暗号化された **WebDAV**（Nutstore / Synology NAS / Nextcloud / 任意の HTTPS サーバー）で、**ハイブリッド論理クロック（HLC）** による項目単位マージ同期が可能です。
- **ネイティブ＆ブラウザ自動入力**: E2EE IPC（`X25519 + HKDF-SHA256 + AES-256-GCM`）対応の **Manifest V3 ブラウザ拡張機能**（Chrome / Edge / Firefox）、Windows フローティング アシスタント（`Ctrl+Alt+V`）、Android ネイティブ `AutofillService` を搭載しています。
- **ハードウェア保護とバイパス対策**: Windows Hello / TPM CNG、Android Keystore / StrongBox、Apple Keychain / Touch ID / Face ID に対応。OS 再起動を検知してマスターパスワードの再入力を強制します。
- **実用的なセキュリティ機能**: **TOTP 2FA**（カメラ読み取り、`Win+Shift+S` スクリーンショット QR デコード、Google Authenticator 一括移行）、**zxcvbn** パスワード監査、**k-匿名**漏洩チェック、**8 言語 UI**、多様な形式のインポート／エクスポートを備えています。

---

## 📥 ダウンロード

最新リリースは [**Releases ページ**](https://github.com/s1150574460-hue/VaultPass/releases/latest) から入手できます。

| プラットフォーム | ファイル | 備考 |
| --- | --- | --- |
| **Windows (x64)** | `VaultPass-*-Setup-x64.exe` | 推奨インストーラー（デスクトップ本体、`vaultpass-nmh.exe`、拡張機能を同梱） |
| **Windows (x64)** | `VaultPass-*-Windows-x64-Portable.zip` | インストール不要のポータブル版 |
| **Android** | `VaultPass-*-arm64-v8a-release.apk` | 64-bit ARM 端末向け推奨版 |
| **Android** | `VaultPass-*-armeabi-v7a-release.apk` | 旧型 32-bit ARM 端末向け |
| **Android** | `VaultPass-*-release.aab` | Android App Bundle |
| **macOS (Universal)** | `VaultPass-*-macos-universal-adhoc.dmg` | Apple Silicon / Intel 両対応（ad-hoc 署名。*警告時は右クリックから開くか検疫属性を解除*） |
| **iOS** | `VaultPass-*-ios-unsigned.ipa` | 自己署名／サイドロード向け未署名 IPA |
| **Chrome / Edge / Chromium** | `VaultPass-*-Browser-Extension.zip` | Manifest V3 拡張機能（中国語ガイド `Browser-Extension-Install-Guide-zh.md` 同梱） |
| **Firefox (109+)** | `VaultPass-*-Browser-Extension-Firefox.zip` | Firefox 向け Manifest V3 拡張機能 |
| **Linux** | ソースからビルド | [ソースからのビルド](#-ソースからのビルド) を参照 |

<details>
<summary><b>🔐 <code>SHA256SUMS.txt</code> でファイルの整合性を検証する</b></summary>

各リリースには全配布物のハッシュを記載した `SHA256SUMS.txt`（および Apple 配布物向けの `.sha256` ファイル）が添付されます。

```powershell
# Windows (PowerShell)
Get-FileHash .\VaultPass-*-Setup-x64.exe -Algorithm SHA256
```

```bash
# macOS / Linux
sha256sum -c SHA256SUMS.txt --ignore-missing
# macOS の場合:
shasum -a 256 VaultPass-*-macos-universal-adhoc.dmg
```

</details>

---

## 🚀 主な機能

### 1. ゼロ知識暗号化と暗号化ストレージ
- **Rust 暗号コア（`rust/vaultpass_crypto`）**: **Argon2id**（`memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`、16 バイトのランダムソルト）で KEK を導出し、毎回新しい 12 バイト Nonce と AAD バインディングを用いた **AES-256-GCM** で暗号化します。
- **KEK / DEK 階層鍵構造**: マスターパスワード変更時は DEK の再ラップのみで完了し、全エントリの再暗号化は不要です。
- **SQLCipher & FTS5 検索**: ローカル保存には `SQLite3MultipleCiphers`（SQLCipher モード）と非機密メタデータ向け FTS5 全文検索を採用し、`.vpx` v2 コンテナと暗号化添付ファイルもサポートします。
- **メモリ保護**: 機密鍵は OS のロック済みメモリページ（`VirtualLock` / `mlock`）に保持し、ロック・破棄時に `zeroize` で明示的に消去します。

### 2. ハードウェア認証とバイパス防止
- **OS セキュアストア連携**: **Windows Hello / TPM CNG**、**Android Keystore / StrongBox**、**Apple Keychain / Touch ID / Face ID** によるクイックロック解除に対応。
- **起動セッション検証**: OS 再起動（`GetTickCount64`、Android `BOOT_COUNT`、Linux `boot_id`）を検知し、再起動後の PIN／生体認証バイパスを防ぎます。
- **クリップボード＆IME 保護**: アイドル／バックグラウンド時に自動ロックしてナビゲーションスタックをクリア。コピーした機密データは自動消去（Android 13+ では `EXTRA_IS_SENSITIVE` を付与）し、Windows のマスターパスワード欄では **`EnglishImeGuard`**（`imm32.lib`）により自動で英数字入力に切り替えます。

### 3. ブラウザ拡張機能（MV3）とシステム自動入力
- **E2EE デスクトップ IPC**: Chrome / Edge / Firefox 拡張機能は Rust 製 Native Messaging Host（`vaultpass-nmh`）とユーザー分離型 Win32 名前付きパイプを介し、**X25519 + HKDF-SHA256 + AES-256-GCM** 暗号化と **6 桁ペアリングコード**で安全に通信します。
- **快適な Web 自動入力**: 拡張機能ポップアップからロック中のデスクトップ保管庫を直接解除（マスターパスワード／有効な PIN）可能。Google / Apple の 2 段階ログイン、クロスオリジン `iframe`、Shadow DOM、ライブ TOTP 表示・コピー、新規認証情報の自動保存プロンプトに対応します。
- **アカウント優先順位**: **メール → 電話番号 → ユーザー名** を自動優先（明示的な `tel` 入力欄では **電話番号 → メール → ユーザー名**）。
- **ネイティブ高速アクセス**: Windows **フローティング アシスタント**（`Ctrl+Alt+V`）および Android **`AutofillService`**（`co.uk` / `com.cn` / `github.io` などのパブリックサフィックス誤一致を遮断）を搭載。

### 4. テンプレート＆内蔵 TOTP 2FA
- **構造化された保管庫**: **11 カテゴリ**、**75 の人気サイト ログインテンプレート**、**40 のプリセット**を内蔵。カスタムフィールド、暗号化添付ファイル、パスワード履歴、お気に入り、タグ、ゴミ箱、複数保管庫の分離に対応します。
- **RFC 6238 ワンタイムパスワード**: SHA-1 / SHA-256 / SHA-512 および 6/8 桁コードのライブカウントダウン表示。
- **多彩な QR インポート**: Android カメラスキャン、Windows **`Win+Shift+S` クリップボード画像 QR デコード**、オフライン画像デコード、**Google Authenticator 一括移行**（`otpauth-migration://` Protobuf）をサポート。

### 5. パスワード生成とセキュリティ監査
- **CSPRNG 生成**: 高エントロピーのランダムパスワード（紛らわしい文字 `0O1lI` の除外可）および **EFF Diceware パスフレーズ**を **`zxcvbn`** スコア付きで生成。
- **7 軸のローカル監査**: 強力・漏洩済み・脆弱・重複／類似・180 日以上未更新・2FA 未設定・有効期限間近のカード／書類を検出。
- **k-匿名漏洩チェック**: ユーザーが明示的に実行した場合のみ、**HaveIBeenPwned API** に SHA-1 ハッシュの**先頭 5 文字のみ**（`Add-Padding: true`）を送信し、ローカルで照合します。

### 6. 分散 WebDAV 同期とマルチ形式インポート／エクスポート
- **E2EE WebDAV 同期**: Nutstore、Synology NAS、Nextcloud、独自 HTTPS WebDAV に対応（LAN 以外は HTTPS 必須）。**HLC** とトゥームストーンによる項目単位マージとデータ効率の高い起動時プルを実行します。
- **幅広い互換性**: `.vpx`、JSON、CSV/TSV、TXT に対応し、**Chrome / Edge / Firefox / Safari / Bitwarden / 1Password / KeePass / Enpass** から移行可能（エクスポート前はマスターパスワード再認証を必須化）。

### 7. モダンなクロスプラットフォーム UI
- **レスポンシブ設計**: デスクトップでは 3 ペイン構成（`>= 960px`）とメニューバー、モバイルではドロワー＆ボトムナビゲーションを採用。
- **カスタマイズとユーティリティ**: ライト／ダーク／システムテーマ、**4 種のアクセントカラー**、Lucide アイコン、アプリ内更新チェック、診断ログ機能。
- **8 言語 UI 対応**: English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch。

---

## 🏗️ アーキテクチャとセキュリティ

```mermaid
flowchart LR
    subgraph Client["VaultPass アプリ層 (Flutter / Dart + Riverpod)"]
        UI["レスポンシブ UI (Desktop / Mobile / Floating Assistant)"]
        State["セッション & 同期エンジン (HLC / WebDAV / Audit / TOTP)"]
    end

    subgraph Native["ネイティブ セキュリティ & ストレージ層"]
        Crypto["Rust 暗号 FFI (vaultpass_crypto: Argon2id / AES-256-GCM / zxcvbn)"]
        DB["SQLCipher ストア (SQLite3MultipleCiphers + FTS5 + .vpx v2)"]
        HW["OS セキュリティ (TPM CNG / Keystore / Keychain / AutofillService)"]
    end

    subgraph Browser["ブラウザ連携 (Manifest V3)"]
        Ext["Chrome / Edge / Firefox 拡張機能"]
        NMH["Rust NMH ブリッジ (vaultpass-nmh)"]
    end

    UI --> State
    State --> Crypto
    State --> DB
    State --> HW
    Ext <-->|"Native Messaging"| NMH
    NMH <-->|"名前付きパイプ (X25519 + HKDF-SHA256 + AES-256-GCM)"| State
    State -.->|"任意の E2EE 同期 (HTTPS)"| Cloud["個人用 WebDAV サーバー"]
    State -.->|"任意 k-匿名 (SHA-1 先頭 5 文字)"| HIBP["HaveIBeenPwned API"]
```

### ディレクトリ構成

| パス | 役割 |
| --- | --- |
| `lib/` | Flutter UI、Riverpod 状態管理、モデル、TOTP、HLC 同期、インポート／エクスポート、8 言語 `l10n` |
| `rust/vaultpass_crypto/` | ネイティブ Rust FFI 暗号コア（`Argon2id`、`AES-256-GCM`、`HMAC`、`zxcvbn`、`LockedSecretBuf`） |
| `rust/vaultpass_nmh/` | Manifest V3 拡張機能とデスクトップアプリを名前付きパイプで接続する Native Messaging Host |
| `browser_extension/` | Chrome / Edge / Firefox 向け Manifest V3 拡張機能 |
| `android/` | Kotlin ネイティブブリッジ、`FLAG_SECURE`、機密クリップボード、`VaultPassAutofillService` |
| `windows/` | Win32 ランナー（`imm32` IME 制御、トレイ／ホットキー、単一インスタンス起動） |
| `macos/` & `ios/` | Apple プラットフォーム ランナーおよび Keychain / 生体認証連携 |
| `packaging/windows/` | Inno Setup 6 インストーラー定義 |
| `docs/` | 多言語 README、ビルド手順、技術／監査ドキュメント |

---

## 🔧 クイックセットアップ

<details>
<summary><b>🧩 ブラウザ拡張機能のインストールとペアリング（Chrome / Edge / Firefox）</b></summary>

1. Windows インストーラー版（`browser_extension/` 同梱）または `VaultPass-*-Browser-Extension.zip` / `VaultPass-*-Browser-Extension-Firefox.zip` を展開します。
2. **Chrome / Edge**: `chrome://extensions/`（または `edge://extensions/`）を開き、**デベロッパー モード**を有効にして **パッケージ化されていない拡張機能を読み込む** から `browser_extension/` を選択し、**32 文字の拡張機能 ID** をコピーします。
3. **Firefox (109+)**: `manifest.firefox.json` を `manifest.json` に上書きコピーし、`about:debugging#/runtime/this-firefox` から一時的に読み込みます。
4. VaultPass デスクトップ版の **設定 → ブラウザ拡張機能と安全な IPC → ブラウザ Host を登録** に拡張機能 ID を入力して登録します。
5. ブラウザの **VaultPass** アイコンをクリックし、デスクトップに表示された **6 桁のペアリングコード**（有効期限 2 分）を入力します。

詳細ガイド: [`browser_extension/README.md`](../../browser_extension/README.md)（中国語）

</details>

<details>
<summary><b>🤖 Android システム自動入力の有効化</b></summary>

1. `VaultPass-*-arm64-v8a-release.apk` をインストールし、保管庫を作成または復元します。
2. **システム設定 → パスワードと自動入力**（またはアプリ内の **設定 → Android システム自動入力サービス**）を開きます。
3. **VaultPass 自動入力** を既定サービスとして選択します。

</details>

---

## 🛠️ ソースからのビルド

### 前提条件
- **Flutter SDK**（Dart `>= 3.14`）
- **Rust ツールチェーン**（`cargo` およびクロスコンパイル対象ターゲット）
- **プラットフォーム SDK**: Visual Studio Build Tools 2022 + C++（Windows）、Android SDK + JDK 17 + NDK（Android）、または Xcode（macOS / iOS）
- **Node.js**（ブラウザ拡張機能の構文検証用）

### 主なコマンド

```bash
# 1. 依存関係の取得
flutter pub get

# 2. Rust 単体テスト
cd rust/vaultpass_crypto && cargo test
cd ../vaultpass_nmh && cargo test
cd ../..

# 3. ブラウザ拡張機能スクリプト検証
node --check browser_extension/crypto_ipc.js
node --check browser_extension/background.js
node --check browser_extension/content.js
node --check browser_extension/popup.js

# 4. 静的解析＆Flutter テスト
flutter analyze --no-fatal-infos
flutter test

# 5. リリースビルド
flutter build windows --release   # Windows x64
flutter build apk --release       # Android APK
flutter build linux --release     # Linux
```

クラウド／Apple ビルド手順:
- [Apple クラウドビルドガイド（`apple-build.yml`）](../apple-cloud-build.md)
- [Google Cloud Build ガイド（`cloudbuild.yaml`）](../google-cloud-build.md)

---

## 🤝 コントリビュート＆セキュリティ

- **不具合報告・機能要望**: [GitHub Issues](https://github.com/s1150574460-hue/VaultPass/issues/new/choose) のテンプレートからご報告ください。
- **脆弱性の報告**: 未修正のセキュリティ問題は公開 Issue に投稿せず、[`SECURITY.md`](../../SECURITY.md) の手順に従ってご報告ください。
- **PR 歓迎**: バグ修正、ドキュメント改善、翻訳のコントリビューションを歓迎します。

---

## 📄 ライセンス

VaultPass は [**GNU General Public License v3.0 (GPL-3.0)**](../../LICENSE) の下で公開されているオープンソースソフトウェアです。

---

<div align="center">
  <sub>VaultPass · オフラインファーストのゼロ知識パスワードマネージャー</sub>
</div>
