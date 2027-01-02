<div align="center">

  <img src="docs/assets/vaultpass-logo.svg" width="112" height="112" alt="VaultPass Logo" />

  # VaultPass

  **An offline-first, zero-knowledge cross-platform password manager powered by Flutter & Rust.**

  <p>
    🌐
    <b>English</b> ·
    <a href="docs/i18n/README.zh-CN.md">简体中文</a> ·
    <a href="docs/i18n/README.zh-TW.md">繁體中文</a> ·
    <a href="docs/i18n/README.ja.md">日本語</a> ·
    <a href="docs/i18n/README.ko.md">한국어</a>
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
    <a href="LICENSE">
      <img src="https://img.shields.io/github/license/s1150574460-hue/VaultPass?style=flat-square&color=6366F1" alt="License" />
    </a>
    <a href="https://github.com/s1150574460-hue/VaultPass/stargazers">
      <img src="https://img.shields.io/github/stars/s1150574460-hue/VaultPass?style=flat-square" alt="GitHub Stars" />
    </a>
  </p>

  <p>
    <a href="#-download">Download</a> ·
    <a href="#-core-features">Features</a> ·
    <a href="#-architecture--security">Architecture</a> ·
    <a href="#-quick-setup-guides">Extension & Autofill</a> ·
    <a href="#-build-from-source">Build from Source</a> ·
    <a href="SECURITY.md">Security</a>
  </p>

</div>

---

<p align="center">
  <img src="docs/assets/vaultpass-preview.png" alt="VaultPass Multi-Platform Preview" width="900" />
</p>

## ✨ Why VaultPass?

Inspired by Enpass's local-first workflow, **VaultPass** keeps your secrets under your exclusive control—no mandatory vendor cloud, no tracking, and no subscription lock-in.

- **100% Offline-First & Zero-Knowledge**: Vaults are encrypted locally via a native **Rust cryptographic engine** (`Argon2id` + `AES-256-GCM`) and stored in **SQLCipher** (`SQLite3MultipleCiphers`) databases or `.vpx` v2 containers.
- **Bring Your Own Cloud**: Sync across desktop and mobile with end-to-end encrypted **WebDAV** (Nutstore, Synology NAS, Nextcloud, or any HTTPS server) using **Hybrid Logical Clock (HLC)** item-level merging.
- **Native System & Browser Autofill**: Companion **Manifest V3 browser extension** (Chrome, Edge, Firefox) with E2EE IPC (`X25519 + HKDF-SHA256 + AES-256-GCM`), a Windows floating quick assistant (`Ctrl+Alt+V`), and Android native `AutofillService`.
- **Hardware-Backed Protection**: Integrates Windows Hello / TPM CNG, Android Keystore / StrongBox, and Apple Keychain / Touch ID / Face ID, plus OS boot-session checks to prevent post-reboot quick-unlock bypass.
- **Built for Everyday Use**: Built-in **TOTP 2FA** (camera scan, `Win+Shift+S` screenshot QR decode, Google Authenticator migration), **zxcvbn** password auditing, **k-anonymity** breach checks, **8 UI languages**, and multi-format migration.

---

## 📥 Download

Grab the latest pre-built packages from the [**Releases Page**](https://github.com/s1150574460-hue/VaultPass/releases/latest).

| Platform | Package | Notes |
| --- | --- | --- |
| **Windows (x64)** | `VaultPass-*-Setup-x64.exe` | Recommended installer (bundles desktop app, `vaultpass-nmh.exe`, and browser extension) |
| **Windows (x64)** | `VaultPass-*-Windows-x64-Portable.zip` | Portable archive with no installation required |
| **Android** | `VaultPass-*-arm64-v8a-release.apk` | Recommended for modern 64-bit Android devices |
| **Android** | `VaultPass-*-armeabi-v7a-release.apk` | For older 32-bit ARM Android devices |
| **Android** | `VaultPass-*-release.aab` | Android App Bundle |
| **macOS (Universal)** | `VaultPass-*-macos-universal-adhoc.dmg` | Apple Silicon & Intel, ad-hoc signed *(right-click → Open or clear quarantine if prompted)* |
| **iOS** | `VaultPass-*-ios-unsigned.ipa` | Unsigned IPA for sideloading / self-signing |
| **Chrome / Edge / Chromium** | `VaultPass-*-Browser-Extension.zip` | Manifest V3 extension + Chinese setup guide (`Browser-Extension-Install-Guide-zh.md`) |
| **Firefox (109+)** | `VaultPass-*-Browser-Extension-Firefox.zip` | Manifest V3 extension for Firefox |
| **Linux** | Build from source | See [Build from Source](#-build-from-source) |

<details>
<summary><b>🔐 Verify download integrity with <code>SHA256SUMS.txt</code></b></summary>

Every release includes `SHA256SUMS.txt` covering all deliverables (plus `.sha256` files for Apple artifacts).

```powershell
# Windows (PowerShell)
Get-FileHash .\VaultPass-*-Setup-x64.exe -Algorithm SHA256
```

```bash
# macOS / Linux
sha256sum -c SHA256SUMS.txt --ignore-missing
# or on macOS:
shasum -a 256 VaultPass-*-macos-universal-adhoc.dmg
```

</details>

---

## 🚀 Core Features

### 1. Zero-Knowledge Cryptography & Encrypted Storage
- **Native Rust Crypto Core (`rust/vaultpass_crypto`)**: Derives KEKs via **Argon2id** (`memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`, 16-byte random salt) and encrypts payloads with **AES-256-GCM** using fresh 12-byte nonces and AAD binding.
- **KEK / DEK Key Hierarchy**: Changing your master password re-wraps only the DEK instead of re-encrypting every item.
- **SQLCipher Storage & FTS5 Search**: Local vaults use `SQLite3MultipleCiphers` (SQLCipher mode) with FTS5 full-text search over non-sensitive metadata, alongside `.vpx` v2 encrypted containers and encrypted file attachments.
- **Memory Hardening**: Sensitive key material lives in OS-locked pages (`VirtualLock` / `mlock`) where supported and is explicitly wiped with `zeroize` on lock and drop.

### 2. Hardware-Backed Auth & Anti-Bypass Protection
- **Platform Secure Stores**: Supports **Windows Hello / TPM CNG**, **Android Keystore / StrongBox**, and **Apple Keychain / Touch ID / Face ID** for optional quick unlock.
- **Boot-Session Guard**: Detects OS reboots (`GetTickCount64`, Android `BOOT_COUNT`, Linux `boot_id`) and enforces master password entry after restart, blocking post-reboot PIN/biometric bypass.
- **Session & Clipboard Hygiene**: Idle/background auto-lock clears the navigation stack; copied secrets auto-clear on timer or lock (with Android 13+ `EXTRA_IS_SENSITIVE` masking); **Windows `EnglishImeGuard`** (`imm32.lib`) switches master password fields to English alphanumeric input and restores the prior IME state afterward.

### 3. Browser Extension (MV3) & System Autofill
- **Encrypted Desktop IPC**: Chrome, Edge, and Firefox extensions connect to the desktop app through the Rust Native Messaging Host (`vaultpass-nmh`) over a per-user Win32 Named Pipe encrypted with **X25519 + HKDF-SHA256 + AES-256-GCM** and verified by a **6-digit pairing code**.
- **Seamless Web Autofill**: Supports unlocking a locked desktop vault directly from the popup (master password or enabled PIN), two-step logins (Google/Apple), cross-origin `iframe`s, Shadow DOM, live TOTP copy/autofill, and credential auto-save prompts.
- **Account Priority Rule**: Intelligently prioritizes **Email → Phone → Username** (switching to **Phone → Email → Username** for explicit `tel`/phone inputs).
- **Desktop & Mobile Native Access**: Windows **Floating Quick Assistant** (`Ctrl+Alt+V`) with keyboard navigation, and Android native **`AutofillService`** + inline suggestions with strict public-suffix domain matching (`co.uk`, `com.cn`, `github.io` blocked from wildcard matching).

### 4. Rich Templates & Built-in TOTP 2FA
- **Structured Vaults**: **11 item categories**, **75 popular website login templates**, and **40 item presets**, plus custom fields, encrypted attachments, password history, favorites, tags, trash, and multi-vault isolation.
- **RFC 6238 Dynamic Codes**: Supports SHA-1 / SHA-256 / SHA-512 and 6/8-digit tokens with live countdown rings.
- **Versatile QR Import**: Android live camera scanner, Windows **`Win+Shift+S` clipboard screenshot QR decode**, cross-platform offline image QR decode, and **Google Authenticator batch migration** (`otpauth-migration://` Protobuf parser).

### 5. Password Generator & Security Audit
- **CSPRNG Generator**: High-entropy random passwords (custom length & character sets, optional exclusion of ambiguous `0O1lI`) and **EFF Diceware passphrases** with real-time **`zxcvbn`** strength scoring.
- **7-Dimension Local Audit**: Evaluates vault health across strong, breached, weak, reused/similar, aged (≥ 180 days), missing 2FA, and expiring cards.
- **Privacy-Preserving Breach Check**: Opt-in **HaveIBeenPwned k-anonymity** check sends only the first **5 hex chars of the SHA-1 hash** (with `Add-Padding: true`) and matches suffixes locally—plaintext passwords never leave your device.

### 6. Decentralized WebDAV Sync & Multi-Format Migration
- **E2EE WebDAV Sync**: Compatible with Nutstore, Synology NAS, Nextcloud, and custom HTTPS WebDAV servers (HTTPS enforced outside private LAN/loopback). Merges changes per item using **Hybrid Logical Clocks (HLC)** and deletion tombstones with data-efficient startup pulls.
- **Broad Import / Export**: Supports `.vpx`, JSON, CSV/TSV, and TXT—compatible with **Chrome, Edge, Firefox, Safari, Bitwarden, 1Password, KeePass, and Enpass** (including headerless Enpass key-value CSV/TSV). Exporting always requires master password re-authentication.

### 7. Modern Cross-Platform UX
- **Adaptive Layout**: 3-pane desktop workbench (`>= 960px`) with keyboard shortcuts and top menu bar; clean drawer + bottom navigation on mobile.
- **Customization & Utilities**: Light / Dark / System themes, **4 accent presets**, Lucide icons, in-app GitHub release update checker, and diagnostic logs.
- **8 Built-in UI Languages**: English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, and Deutsch.

---

## 🏗️ Architecture & Security

```mermaid
flowchart LR
    subgraph Client["VaultPass App (Flutter / Dart + Riverpod)"]
        UI["Adaptive UI (Desktop / Mobile / Floating Assistant)"]
        State["Session & Sync Engine (HLC / WebDAV / Audit / TOTP)"]
    end

    subgraph Native["Native Security & Storage Layer"]
        Crypto["Rust Crypto FFI (vaultpass_crypto: Argon2id / AES-256-GCM / zxcvbn)"]
        DB["SQLCipher Store (SQLite3MultipleCiphers + FTS5 + .vpx v2)"]
        HW["OS Security (TPM CNG / Keystore / Keychain / AutofillService)"]
    end

    subgraph Browser["Browser Integration (Manifest V3)"]
        Ext["Chrome / Edge / Firefox Extension"]
        NMH["Rust NMH Bridge (vaultpass-nmh)"]
    end

    UI --> State
    State --> Crypto
    State --> DB
    State --> HW
    Ext <-->|"Native Messaging"| NMH
    NMH <-->|"Named Pipe (X25519 + HKDF-SHA256 + AES-256-GCM)"| State
    State -.->|"Optional E2EE Sync (HTTPS)"| Cloud["Personal WebDAV Server"]
    State -.->|"Opt-in k-Anonymity (5-char SHA-1 Prefix)"| HIBP["HaveIBeenPwned API"]
```

### Repository Structure

| Path | Responsibility |
| --- | --- |
| `lib/` | Flutter UI, Riverpod state management, vault models, TOTP, HLC sync, import/export, 8-language `l10n` |
| `rust/vaultpass_crypto/` | Native Rust FFI crypto core (`Argon2id`, `AES-256-GCM`, `HMAC`, `zxcvbn`, `LockedSecretBuf`) |
| `rust/vaultpass_nmh/` | Native Messaging Host bridging Manifest V3 extensions to the desktop app via Named Pipes |
| `browser_extension/` | Chrome / Edge / Firefox Manifest V3 extension (`crypto_ipc.js`, `background.js`, `content.js`, `popup.*`) |
| `android/` | Kotlin native bridge, `FLAG_SECURE`, sensitive clipboard, and `VaultPassAutofillService` |
| `windows/` | Win32 runner (`imm32` IME guard, tray/hotkey integration, single-instance handoff) |
| `macos/` & `ios/` | Apple platform runners & Keychain / biometric integration |
| `packaging/windows/` | Inno Setup 6 installer script |
| `docs/` | Localized READMEs, build guides, and technical/audit documentation |

---

## 🔧 Quick Setup Guides

<details>
<summary><b>🧩 Install & Pair the Browser Extension (Chrome / Edge / Firefox)</b></summary>

1. Download and extract the Windows installer (includes `browser_extension/`) or `VaultPass-*-Browser-Extension.zip` / `VaultPass-*-Browser-Extension-Firefox.zip`.
2. **Chrome / Edge**: Open `chrome://extensions/` (or `edge://extensions/`), enable **Developer mode**, click **Load unpacked**, select the `browser_extension/` folder, and copy the **32-character Extension ID**.
3. **Firefox (109+)**: Copy `manifest.firefox.json` over `manifest.json`, then load it from `about:debugging#/runtime/this-firefox`.
4. In VaultPass Desktop, open **Settings → Browser Extension & Secure IPC → Register Browser Host**, paste your Extension ID(s), and confirm.
5. Click the **VaultPass** toolbar icon in your browser and enter the **6-digit pairing code** shown on the desktop window (valid for 2 minutes).

Full guide: [`browser_extension/README.md`](browser_extension/README.md) (中文)

</details>

<details>
<summary><b>🤖 Enable Android System Autofill</b></summary>

1. Install `VaultPass-*-arm64-v8a-release.apk` and create or restore your vault.
2. Open **System Settings → Passwords & autofill** (or **Settings → Android System Autofill Service** inside VaultPass).
3. Select **VaultPass Autofill** as your default autofill service.

</details>

---

## 🛠️ Build from Source

### Prerequisites
- **Flutter SDK** (`>= 3.14` Dart)
- **Rust toolchain** (`cargo` + target toolchains for cross-compiling `vaultpass_crypto` / `vaultpass_nmh`)
- **Platform SDKs**: Visual Studio Build Tools 2022 + C++ (Windows), Android SDK + JDK 17 + NDK (Android), or Xcode (macOS / iOS)
- **Node.js** (for browser extension syntax checks)

### Common Commands

```bash
# 1. Fetch Dart / Flutter dependencies
flutter pub get

# 2. Run Rust unit tests
cd rust/vaultpass_crypto && cargo test
cd ../vaultpass_nmh && cargo test
cd ../..

# 3. Validate browser extension scripts & manifests
node --check browser_extension/crypto_ipc.js
node --check browser_extension/background.js
node --check browser_extension/content.js
node --check browser_extension/popup.js

# 4. Run static analysis & Flutter tests
flutter analyze --no-fatal-infos
flutter test

# 5. Build release binaries
flutter build windows --release   # Windows x64
flutter build apk --release       # Android APK
flutter build linux --release     # Linux
```

For cloud and Apple build pipelines, see:
- [Apple Cloud Build Guide (`apple-build.yml`)](docs/apple-cloud-build.md)
- [Google Cloud Build Guide (`cloudbuild.yaml`)](docs/google-cloud-build.md)

---

## 🤝 Contributing & Security

- **Found a bug or have an idea?** Open an issue using our structured templates on [GitHub Issues](https://github.com/s1150574460-hue/VaultPass/issues/new/choose).
- **Found a security vulnerability?** Please **do not** open a public issue—follow our responsible disclosure instructions in [`SECURITY.md`](SECURITY.md).
- **Contributions**: Pull requests for bug fixes, documentation improvements, and translations are welcome.

---

## 📄 License

VaultPass is open-source software licensed under the [**GNU General Public License v3.0 (GPL-3.0)**](LICENSE).

---

<div align="center">
  <sub>VaultPass · Offline-First Zero-Knowledge Password Manager</sub>
</div>
