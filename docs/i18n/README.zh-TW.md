<div align="center">

  <img src="../assets/vaultpass-logo.svg" width="112" height="112" alt="VaultPass Logo" />

  # VaultPass

  **以 Flutter 與 Rust 打造的離線優先、零知識跨平台密碼管理器。**

  <p>
    🌐
    <a href="../../README.md">English</a> ·
    <a href="./README.zh-CN.md">简体中文</a> ·
    <b>繁體中文</b> ·
    <a href="./README.ja.md">日本語</a> ·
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
    <a href="#-下載安裝">下載</a> ·
    <a href="#-核心特色">核心特色</a> ·
    <a href="#-架構與安全性">架構與安全性</a> ·
    <a href="#-快速設定指南">擴充功能與自動填入</a> ·
    <a href="#-從原始碼建置">原始碼建置</a> ·
    <a href="../../SECURITY.md">安全策略</a>
  </p>

</div>

---

<p align="center">
  <img src="../assets/vaultpass-preview.png" alt="VaultPass 跨平台介面預覽" width="900" />
</p>

## ✨ 為什麼選擇 VaultPass？

**VaultPass** 參考 Enpass 的本地優先設計理念，讓你完全掌握自己的機密資料——無需綁定特定雲端廠商、無追蹤分析、無訂閱鎖定。

- **100% 離線優先與零知識加密**：透過原生 **Rust 密碼學引擎**（`Argon2id` + `AES-256-GCM`）進行本機加密，並以 **SQLCipher**（`SQLite3MultipleCiphers`）資料庫與 `.vpx` v2 容器儲存。
- **自主掌控雲端同步**：支援端對端加密 **WebDAV**（堅果雲、Synology NAS、Nextcloud 或自架 HTTPS 伺服器）跨裝置同步，並使用 **混合邏輯時鐘（HLC）** 進行項目層級衝突合併。
- **系統級與瀏覽器原生自動填入**：提供 **Manifest V3 瀏覽器擴充功能**（Chrome / Edge / Firefox，採用 `X25519 + HKDF-SHA256 + AES-256-GCM` 端對端加密 IPC）、Windows 懸浮快捷助手（`Ctrl+Alt+V`）及 Android 原生 `AutofillService`。
- **硬體級防護與防繞過機制**：整合 Windows Hello / TPM CNG、Android Keystore / StrongBox 與 Apple Keychain / Touch ID / Face ID，並透過系統開機工作階段檢查防止重啟後繞過主密碼。
- **日常高效工具一應俱全**：內建 **TOTP 2FA**（鏡頭掃碼、`Win+Shift+S` 截圖辨識、Google Authenticator 批次遷移）、**zxcvbn** 密碼稽核、**k-匿名**外洩檢測、**8 種介面語言**與多格式資料移轉。

---

## 📥 下載安裝

前往 [**Releases 發佈頁面**](https://github.com/s1150574460-hue/VaultPass/releases/latest) 取得最新全平台安裝檔。

| 平台 | 檔案名稱 | 說明 |
| --- | --- | --- |
| **Windows (x64)** | `VaultPass-*-Setup-x64.exe` | 推薦安裝版（內含桌面端、`vaultpass-nmh.exe` 與瀏覽器擴充功能） |
| **Windows (x64)** | `VaultPass-*-Windows-x64-Portable.zip` | 免安裝可攜版，解壓縮即可使用 |
| **Android** | `VaultPass-*-arm64-v8a-release.apk` | 推薦現代 64 位元 ARM 裝置安裝 |
| **Android** | `VaultPass-*-armeabi-v7a-release.apk` | 相容舊款 32 位元 ARM 裝置 |
| **Android** | `VaultPass-*-release.aab` | Android App Bundle |
| **macOS (Universal)** | `VaultPass-*-macos-universal-adhoc.dmg` | 同時支援 Apple Silicon 與 Intel，ad-hoc 簽章*（如遇提示可按右鍵開啟或移除隔離屬性）* |
| **iOS** | `VaultPass-*-ios-unsigned.ipa` | 未簽章 IPA，供自行簽章 / 側載安裝 |
| **Chrome / Edge / Chromium** | `VaultPass-*-Browser-Extension.zip` | Manifest V3 擴充功能套件（附中文安裝指南 `Browser-Extension-Install-Guide-zh.md`） |
| **Firefox (109+)** | `VaultPass-*-Browser-Extension-Firefox.zip` | Firefox Manifest V3 擴充功能套件 |
| **Linux** | 從原始碼建置 | 請參閱[從原始碼建置](#-從原始碼建置) |

<details>
<summary><b>🔐 使用 <code>SHA256SUMS.txt</code> 進行雜湊驗證</b></summary>

每個正式版本皆附帶記錄所有檔案雜湊值的 `SHA256SUMS.txt`（Apple 建置產物亦附帶獨立 `.sha256` 檔案）。

```powershell
# Windows (PowerShell)
Get-FileHash .\VaultPass-*-Setup-x64.exe -Algorithm SHA256
```

```bash
# macOS / Linux
sha256sum -c SHA256SUMS.txt --ignore-missing
# 或於 macOS 執行：
shasum -a 256 VaultPass-*-macos-universal-adhoc.dmg
```

</details>

---

## 🚀 核心特色

### 1. 零知識密碼學與加密儲存
- **原生 Rust 加密核心（`rust/vaultpass_crypto`）**：透過 **Argon2id**（`memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`，16 位元組隨機鹽）衍生 KEK，並以全新 12 位元組隨機 Nonce 的 **AES-256-GCM**（含 AAD 繫結）加密資料。
- **KEK / DEK 分層金鑰架構**：變更主密碼時僅需重新封裝 DEK，無須重新加密全部項目。
- **SQLCipher 與 FTS5 全文搜尋**：本地採用 `SQLite3MultipleCiphers`（SQLCipher 模式），支援對非敏感中繼資料進行 FTS5 搜尋，並支援 `.vpx` v2 加密容器與加密附件。
- **記憶體安全強化**：機密金鑰優先置於作業系統鎖定頁面（`VirtualLock` / `mlock`），鎖定與釋放時以 `zeroize` 明確清零。

### 2. 硬體級驗證與防繞過保護
- **系統安全儲存**：支援 **Windows Hello / TPM CNG**、**Android Keystore / StrongBox** 及 **Apple Keychain / Touch ID / Face ID** 快速解鎖。
- **開機工作階段檢查**：偵測作業系統重開機（`GetTickCount64`、Android `BOOT_COUNT`、Linux `boot_id`），重啟後強制要求輸入主密碼，防止 PIN 或生物辨識繞過。
- **工作階段與剪貼簿防護**：閒置或切換至背景逾時即自動鎖定並清除導覽堆疊；敏感剪貼簿定時或鎖定時立即清除（Android 13+ 標記 `EXTRA_IS_SENSITIVE`）；Windows 主密碼輸入框整合 **`EnglishImeGuard`**（`imm32.lib`），自動切換為英文輸入並在離開後還原原本輸入法狀態。

### 3. 瀏覽器擴充功能（MV3）與系統自動填入
- **端對端加密桌面通訊**：Chrome、Edge 與 Firefox 擴充功能經由 Rust Native Messaging Host（`vaultpass-nmh`）透過同使用者 Win32 具名管道連線至桌面端，全程使用 **X25519 + HKDF-SHA256 + AES-256-GCM** 加密並透過 **6 位數配對碼**驗證。
- **流暢網頁自動填入**：桌面端鎖定時可直接在彈出視窗輸入主密碼（或已啟用的 PIN）解鎖；支援 Google / Apple 兩步驟登入、跨來源 `iframe` 與 Shadow DOM；即時顯示並複製/帶入 2FA；支援網頁新提交憑證自動儲存提示。
- **帳號優先順序規則**：自動識別並優先填入 **電子郵件 → 手機號碼 → 使用者名稱**（明確的 `tel`/手機欄位則優先 **手機號碼 → 電子郵件 → 使用者名稱**）。
- **原生快捷入口**：Windows **懸浮快捷助手**（`Ctrl+Alt+V`）支援鍵盤上下鍵操作；Android 原生 **`AutofillService`** 與內嵌建議嚴格檢查公共多層尾碼（防止 `co.uk`、`com.cn`、`github.io` 誤比對）。

### 4. 豐富範本庫與內建 TOTP 2FA
- **結構化保險庫**：內建 **11 種項目分類**、**75 個熱門網站登入範本**與 **40 個項目預設集**，支援自訂欄位、加密附件、歷史密碼紀錄、最愛、標籤、資源回收筒與多保險庫隔離。
- **RFC 6238 動態驗證碼**：支援 SHA-1 / SHA-256 / SHA-512 演算法與 6/8 位數動態碼及即時倒數環。
- **多元 QR 碼匯入**：支援 Android 即時鏡頭掃描、Windows **`Win+Shift+S` 剪貼簿截圖辨識**、跨平台離線圖片解碼，以及 **Google Authenticator 批次遷移匯入**（`otpauth-migration://` Protobuf 解析）。

### 5. 強密碼產生器與安全稽核
- **CSPRNG 密碼產生器**：可自訂高熵隨機密碼（選擇排除易混淆字元 `0O1lI`）與 **EFF Diceware 易記片語**，搭配 **`zxcvbn`** 即時計算強度。
- **7 維本機稽核儀表板**：檢查強度極佳、已外洩、弱密碼、重複/相似密碼、超過 180 天未更換、缺少 2FA 與即將到期證件卡片。
- **隱私優先的外洩檢測**：僅在使用者主動點擊時執行 **HaveIBeenPwned k-匿名檢測**，只傳送 SHA-1 雜湊 **前 5 位十六進位字元**（並啟用 `Add-Padding: true`），於本機完成比對，明文密碼永不離開裝置。

### 6. 去中心化 WebDAV 同步與多格式移轉
- **端對端加密 WebDAV**：相容堅果雲、Synology NAS、Nextcloud 及自架 HTTPS WebDAV 伺服器（公網強制 HTTPS）。透過 **HLC 混合邏輯時鐘**與墓碑紀錄進行項目層級衝突合併，並支援節省流量的啟動拉取。
- **多格式匯入匯出**：支援 `.vpx`、JSON、CSV/TSV、TXT，相容 **Chrome、Edge、Firefox、Safari、Bitwarden、1Password、KeePass 與 Enpass**（含無標頭 Enpass 鍵值成對 CSV/TSV）；匯出前一律強制驗證主密碼。

### 7. 現代化跨平台介面體驗
- **自適應排版**：桌面端三欄工作台（`>= 960px`）含頂部功能表與快捷鍵；行動端自動切換側邊抽屜與底部導覽列。
- **個人化與工具**：支援淺色 / 深色 / 跟隨系統主題與 **4 種強調色預設**、Lucide 圖示、應用程式內 GitHub 版本更新檢查及診斷紀錄。
- **8 種內建介面語言**：English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch。

---

## 🏗️ 架構與安全性

```mermaid
flowchart LR
    subgraph Client["VaultPass 應用層 (Flutter / Dart + Riverpod)"]
        UI["自適應 UI (桌面端 / 行動端 / 懸浮助手)"]
        State["工作階段與同步引擎 (HLC / WebDAV / 稽核 / TOTP)"]
    end

    subgraph Native["原生安全與儲存層"]
        Crypto["Rust 加密 FFI (vaultpass_crypto: Argon2id / AES-256-GCM / zxcvbn)"]
        DB["SQLCipher 儲存 (SQLite3MultipleCiphers + FTS5 + .vpx v2)"]
        HW["系統安全 (TPM CNG / Keystore / Keychain / AutofillService)"]
    end

    subgraph Browser["瀏覽器整合 (Manifest V3)"]
        Ext["Chrome / Edge / Firefox 擴充功能"]
        NMH["Rust NMH 橋接 (vaultpass-nmh)"]
    end

    UI --> State
    State --> Crypto
    State --> DB
    State --> HW
    Ext <-->|"Native Messaging"| NMH
    NMH <-->|"具名管道 (X25519 + HKDF-SHA256 + AES-256-GCM)"| State
    State -.->|"選用 E2EE 同步 (HTTPS)"| Cloud["個人 WebDAV 伺服器"]
    State -.->|"主動觸發 k-匿名 (5 位 SHA-1 前綴)"| HIBP["HaveIBeenPwned API"]
```

### 專案目錄結構

| 路徑 | 職責 |
| --- | --- |
| `lib/` | Flutter UI、Riverpod 狀態管理、資料模型、TOTP、HLC 同步、匯入匯出及 8 語系 `l10n` |
| `rust/vaultpass_crypto/` | 原生 Rust FFI 加密核心（`Argon2id`、`AES-256-GCM`、`HMAC`、`zxcvbn`、`LockedSecretBuf`） |
| `rust/vaultpass_nmh/` | Native Messaging Host，透過具名管道橋接 Manifest V3 擴充功能與桌面端 |
| `browser_extension/` | Chrome / Edge / Firefox Manifest V3 擴充功能（`crypto_ipc.js`、`background.js`、`content.js`、`popup.*`） |
| `android/` | Kotlin 原生橋接、`FLAG_SECURE`、敏感剪貼簿與 `VaultPassAutofillService` |
| `windows/` | Win32 執行環境（`imm32` 輸入法防護、系統匣/全域快速鍵、單一執行個體喚醒） |
| `macos/` & `ios/` | Apple 平台執行環境與 Keychain / 生物辨識整合 |
| `packaging/windows/` | Inno Setup 6 安裝程式腳本 |
| `docs/` | 多語言 README、建置指南與技術/稽核文件 |

---

## 🔧 快速設定指南

<details>
<summary><b>🧩 安裝並配對瀏覽器擴充功能（Chrome / Edge / Firefox）</b></summary>

1. 下載並解壓縮 Windows 安裝版（內含 `browser_extension/`）或 `VaultPass-*-Browser-Extension.zip` / `VaultPass-*-Browser-Extension-Firefox.zip`。
2. **Chrome / Edge**：開啟 `chrome://extensions/`（或 `edge://extensions/`），啟用**開發人員模式**，點擊**載入未封裝項目**，選擇 `browser_extension/` 資料夾，複製卡片上的 **32 位元擴充功能 ID**。
3. **Firefox（109+）**：將 `manifest.firefox.json` 複製覆蓋為 `manifest.json`，再於 `about:debugging#/runtime/this-firefox` 暫時載入。
4. 開啟 VaultPass 桌面端，前往 **設定 → 瀏覽器擴充功能與安全 IPC → 註冊瀏覽器 Host**，貼上擴充功能 ID 並確認。
5. 點擊瀏覽器工具列 **VaultPass** 圖示，輸入桌面端顯示的 **6 位數配對碼**（2 分鐘內有效）完成綁定。

完整說明請參閱：[`browser_extension/README.md`](../../browser_extension/README.md)（簡體中文）

</details>

<details>
<summary><b>🤖 啟用 Android 系統自動填入服務</b></summary>

1. 安裝 `VaultPass-*-arm64-v8a-release.apk` 並建立或還原保險庫。
2. 前往 **系統設定 → 密碼與自動填入**，或於應用程式內 **設定 → Android 系統自動填入服務** 開啟。
3. 選擇 **VaultPass 自動填入** 作為預設自動填入服務。

</details>

---

## 🛠️ 從原始碼建置

### 環境需求
- **Flutter SDK**（Dart `>= 3.14`）
- **Rust 工具鏈**（`cargo` 及交叉編譯 `vaultpass_crypto` / `vaultpass_nmh` 所需目標）
- **平台 SDK**：Visual Studio Build Tools 2022 + C++（Windows）、Android SDK + JDK 17 + NDK（Android）或 Xcode（macOS / iOS）
- **Node.js**（用於瀏覽器擴充功能語法檢查）

### 常用指令

```bash
# 1. 取得 Dart / Flutter 相依套件
flutter pub get

# 2. 執行 Rust 單元測試
cd rust/vaultpass_crypto && cargo test
cd ../vaultpass_nmh && cargo test
cd ../..

# 3. 檢查瀏覽器擴充功能腳本語法
node --check browser_extension/crypto_ipc.js
node --check browser_extension/background.js
node --check browser_extension/content.js
node --check browser_extension/popup.js

# 4. 執行靜態分析與 Flutter 測試
flutter analyze --no-fatal-infos
flutter test

# 5. 建置各平台 Release 執行檔
flutter build windows --release   # Windows x64
flutter build apk --release       # Android APK
flutter build linux --release     # Linux
```

雲端與 Apple 建置流程請參閱：
- [Apple 雲端建置指南（`apple-build.yml`）](../apple-cloud-build.md)
- [Google Cloud Build 指南（`cloudbuild.yaml`）](../google-cloud-build.md)

---

## 🤝 回饋與安全

- **回報錯誤或提出建議**：請至 [GitHub Issues](https://github.com/s1150574460-hue/VaultPass/issues/new/choose) 選擇合適的範本提交。
- **回報安全漏洞**：請**勿**公開揭露未修補的漏洞，請依 [`SECURITY.md`](../../SECURITY.md) 的負責任揭露流程通報。
- **歡迎貢獻**：歡迎提交問題修正、文件改進與多語言翻譯 PR。

---

## 📄 授權條款

VaultPass 依據 [**GNU General Public License v3.0 (GPL-3.0)**](../../LICENSE) 開源授權條款發佈。

---

<div align="center">
  <sub>VaultPass · 離線優先的零知識跨平台密碼管理器</sub>
</div>
