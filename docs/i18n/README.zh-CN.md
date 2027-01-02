<div align="center">

  <img src="../assets/vaultpass-logo.svg" width="112" height="112" alt="VaultPass Logo" />

  # VaultPass

  **基于 Flutter 与 Rust 构建的离线优先、零知识跨平台密码管理器。**

  <p>
    🌐
    <a href="../../README.md">English</a> ·
    <b>简体中文</b> ·
    <a href="./README.zh-TW.md">繁體中文</a> ·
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
    <a href="#-下载安装">下载</a> ·
    <a href="#-核心特性">核心特性</a> ·
    <a href="#-架构与安全">架构与安全</a> ·
    <a href="#-快速配置指南">扩展与自动填充</a> ·
    <a href="#-从源码构建">源码构建</a> ·
    <a href="../../SECURITY.md">安全策略</a>
  </p>

</div>

---

<p align="center">
  <img src="../assets/vaultpass-preview.png" alt="VaultPass 多端界面预览" width="900" />
</p>

## ✨ 为什么选择 VaultPass？

**VaultPass** 参考 Enpass 的本地优先理念设计，让你完全掌控自己的密码数据——无需绑定厂商云服务、无追踪统计、无订阅锁死。

- **100% 离线优先与零知识加密**：本地采用原生 **Rust 密码学引擎**（`Argon2id` + `AES-256-GCM`）加密，基于 **SQLCipher**（`SQLite3MultipleCiphers`）数据库与 `.vpx` v2 容器存储。
- **自主掌控云端同步**：支持通过端到端加密 **WebDAV**（坚果云、群晖 NAS、Nextcloud 或自建 HTTPS 服务器）进行多端同步，采用 **混合逻辑时钟（HLC）** 条目级冲突合并。
- **系统级与浏览器原生自动填充**：配套 **Manifest V3 浏览器扩展**（Chrome / Edge / Firefox，支持 `X25519 + HKDF-SHA256 + AES-256-GCM` 端到端加密 IPC）、Windows 悬浮快捷助手（`Ctrl+Alt+V`）及 Android 原生 `AutofillService`。
- **硬件级安全与防绕过**：接入 Windows Hello / TPM CNG、Android Keystore / StrongBox 与 Apple Keychain / Touch ID / Face ID，并结合系统开机会话检测防止重启后快捷解锁绕过。
- **开箱即用的效率工具**：内置 **TOTP 2FA**（摄像头扫码、`Win+Shift+S` 截图识码、Google 验证器批量迁移）、**zxcvbn** 密码审计、**k-匿名**泄露检测、**8 种界面语言**与主流格式迁移。

---

## 📥 下载安装

前往 [**Releases 发布页**](https://github.com/s1150574460-hue/VaultPass/releases/latest) 获取最新全平台安装包。

| 平台 | 文件名 | 说明 |
| --- | --- | --- |
| **Windows (x64)** | `VaultPass-*-Setup-x64.exe` | 推荐安装版（内含桌面端、`vaultpass-nmh.exe` 与浏览器扩展） |
| **Windows (x64)** | `VaultPass-*-Windows-x64-Portable.zip` | 绿色便携版，解压即用 |
| **Android** | `VaultPass-*-arm64-v8a-release.apk` | 推荐现代 64 位 ARM 手机安装 |
| **Android** | `VaultPass-*-armeabi-v7a-release.apk` | 兼容旧款 32 位 ARM 设备 |
| **Android** | `VaultPass-*-release.aab` | Android App Bundle |
| **macOS (Universal)** | `VaultPass-*-macos-universal-adhoc.dmg` | 同时支持 Apple Silicon 与 Intel，ad-hoc 签名*（首次打开如遇拦截可右键打开或移除隔离属性）* |
| **iOS** | `VaultPass-*-ios-unsigned.ipa` | 未签名 IPA，可供自签名 / 侧载安装 |
| **Chrome / Edge / Chromium** | `VaultPass-*-Browser-Extension.zip` | Manifest V3 扩展包（含中文安装指南 `Browser-Extension-Install-Guide-zh.md`） |
| **Firefox (109+)** | `VaultPass-*-Browser-Extension-Firefox.zip` | Firefox Manifest V3 扩展包 |
| **Linux** | 从源码构建 | 请参阅[从源码构建](#-从源码构建) |

<details>
<summary><b>🔐 使用 <code>SHA256SUMS.txt</code> 校验下载完整性</b></summary>

每个正式版本均附带包含全部产物校验值的 `SHA256SUMS.txt`（Apple 产物同时附带独立 `.sha256` 文件）。

```powershell
# Windows (PowerShell)
Get-FileHash .\VaultPass-*-Setup-x64.exe -Algorithm SHA256
```

```bash
# macOS / Linux
sha256sum -c SHA256SUMS.txt --ignore-missing
# 或在 macOS 上：
shasum -a 256 VaultPass-*-macos-universal-adhoc.dmg
```

</details>

---

## 🚀 核心特性

### 1. 零知识密码学与加密存储
- **原生 Rust 加密核心（`rust/vaultpass_crypto`）**：使用 **Argon2id**（`memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`，16 字节随机盐）派生 KEK，并使用全新 12 字节随机 Nonce 的 **AES-256-GCM**（带 AAD 绑定）加密数据。
- **KEK / DEK 分层密钥体系**：修改主密码仅需重新封装 DEK，无需重加密全部条目。
- **SQLCipher 与 FTS5 全文检索**：本地采用 `SQLite3MultipleCiphers`（SQLCipher 模式），支持对非敏感元数据进行 FTS5 快速检索，同时兼容 `.vpx` v2 加密容器与加密附件存储。
- **内存安全加固**：敏感密钥优先存放在系统锁定内存页（`VirtualLock` / `mlock`）中，并在锁定与释放时通过 `zeroize` 显式清零。

### 2. 硬件级认证与防绕过机制
- **系统级安全存储**：支持 **Windows Hello / TPM CNG**、**Android Keystore / StrongBox** 以及 **Apple Keychain / Touch ID / Face ID** 快捷解锁。
- **开机会话校验**：检测系统重启（`GetTickCount64`、Android `BOOT_COUNT`、Linux `boot_id`），重启后强制要求输入主密码，防止 PIN/生物识别绕过。
- **会话与剪贴板防护**：空闲/后台超时自动锁定并强制清空路由栈；敏感剪贴板定时或锁屏立即清除（Android 13+ 写入 `EXTRA_IS_SENSITIVE`）；Windows 主密码输入框内置 **`EnglishImeGuard`**（`imm32.lib`），自动切换英文输入并在离开后恢复原输入法状态。

### 3. 浏览器扩展（MV3）与系统自动填充
- **端到端加密桌面通信**：Chrome、Edge 与 Firefox 扩展通过 Rust Native Messaging Host（`vaultpass-nmh`）经同用户 Win32 命名管道与桌面端通信，全程采用 **X25519 + HKDF-SHA256 + AES-256-GCM** 加密并辅以 **6 位配对码**校验。
- **流畅网页填充体验**：支持桌面端锁定时直接在扩展弹窗内输入主密码（或已启用的 PIN）解锁；兼容 Google / Apple 两步登录、跨域 `iframe` 与 Shadow DOM；弹窗实时显示并一键复制/带出 2FA；支持网页新提交凭据自动保存提示。
- **账号优先级规则**：自动识别并优先填充 **邮箱 → 手机号 → 用户名**（显式 `tel`/手机号输入框优先 **手机号 → 邮箱 → 用户名**）。
- **原生快捷入口**：Windows **悬浮快捷助手**（`Ctrl+Alt+V`）支持键盘上下键导航；Android 原生 **`AutofillService`** 与内联填充严格校验公共多级后缀（拦截 `co.uk`、`com.cn`、`github.io` 误匹配）。

### 4. 丰富模板库与内置 TOTP 2FA
- **结构化保险库**：内置 **11 类条目分类**、**75 个热门网站登录模板**与 **40 个常用条目预设**，支持自定义字段、加密附件、历史密码记录、收藏、标签、回收站与多保险库隔离。
- **RFC 6238 动态验证码**：支持 SHA-1 / SHA-256 / SHA-512 算法及 6/8 位动态口令与实时倒计时环。
- **多种二维码导入方式**：支持 Android 实时摄像头扫码、Windows **`Win+Shift+S` 剪贴板截图识码**、跨平台离线图片解码，以及 **Google Authenticator 批量迁移导入**（`otpauth-migration://` Protobuf 解析）。

### 5. 强密码生成器与安全审计
- **CSPRNG 密码生成**：支持高熵随机密码（可排除易混淆字符 `0O1lI`）与 **EFF Diceware 易记短语**，结合 **`zxcvbn`** 实时评估强度。
- **7 维本地审计看板**：全面检测非常好、已外泄、弱密码、重复/相似密码、超过 180 天未换、缺失 2FA 与即将到期卡证。
- **隐私保护型泄露检测**：仅在用户主动触发时执行 **HaveIBeenPwned k-匿名检测**，仅上传 SHA-1 哈希 **前 5 位十六进制前缀**（附带 `Add-Padding: true`），在本地完成比对，明文密码永不离端。

### 6. 去中心化 WebDAV 同步与多格式迁移
- **端到端加密 WebDAV**：兼容坚果云、群晖 NAS、Nextcloud 及自建 HTTPS WebDAV 服务器（公网强制 HTTPS）。采用 **HLC 混合逻辑时钟**与墓碑机制实现条目级冲突合并，支持省流量启动拉取。
- **多格式导入导出**：支持 `.vpx`、JSON、CSV/TSV、TXT，兼容 **Chrome、Edge、Firefox、Safari、Bitwarden、1Password、KeePass 与 Enpass**（含无表头 Enpass 键值成对 CSV/TSV）；导出前强制验证主密码。

### 7. 现代跨平台界面体验
- **响应式布局**：桌面端三栏工作台（`>= 960px`）配备顶部菜单栏与快捷键；移动端自适应侧滑抽屉与底部导航栏。
- **个性化与实用功能**：支持浅色 / 深色 / 跟随系统主题与 **4 套强调色预设**、Lucide 图标、应用内检查 GitHub 更新及诊断日志。
- **8 种内置界面语言**：English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch。

---

## 🏗️ 架构与安全

```mermaid
flowchart LR
    subgraph Client["VaultPass 应用层 (Flutter / Dart + Riverpod)"]
        UI["响应式 UI (桌面端 / 移动端 / 悬浮助手)"]
        State["会话与同步引擎 (HLC / WebDAV / 审计 / TOTP)"]
    end

    subgraph Native["原生安全与存储层"]
        Crypto["Rust 加密 FFI (vaultpass_crypto: Argon2id / AES-256-GCM / zxcvbn)"]
        DB["SQLCipher 存储 (SQLite3MultipleCiphers + FTS5 + .vpx v2)"]
        HW["系统安全 (TPM CNG / Keystore / Keychain / AutofillService)"]
    end

    subgraph Browser["浏览器协同 (Manifest V3)"]
        Ext["Chrome / Edge / Firefox 扩展"]
        NMH["Rust NMH 桥接 (vaultpass-nmh)"]
    end

    UI --> State
    State --> Crypto
    State --> DB
    State --> HW
    Ext <-->|"Native Messaging"| NMH
    NMH <-->|"命名管道 (X25519 + HKDF-SHA256 + AES-256-GCM)"| State
    State -.->|"可选 E2EE 同步 (HTTPS)"| Cloud["个人 WebDAV 服务器"]
    State -.->|"主动触发 k-匿名 (5 位 SHA-1 前缀)"| HIBP["HaveIBeenPwned API"]
```

### 目录结构

| 路径 | 职责 |
| --- | --- |
| `lib/` | Flutter UI、Riverpod 状态管理、数据模型、TOTP、HLC 同步、导入导出及 8 语言 `l10n` |
| `rust/vaultpass_crypto/` | 原生 Rust FFI 加密核心（`Argon2id`、`AES-256-GCM`、`HMAC`、`zxcvbn`、`LockedSecretBuf`） |
| `rust/vaultpass_nmh/` | Native Messaging Host，通过命名管道桥接 Manifest V3 扩展与桌面端 |
| `browser_extension/` | Chrome / Edge / Firefox Manifest V3 扩展（`crypto_ipc.js`、`background.js`、`content.js`、`popup.*`） |
| `android/` | Kotlin 原生通道、`FLAG_SECURE`、敏感剪贴板及 `VaultPassAutofillService` |
| `windows/` | Win32 运行器（`imm32` 输入法守护、托盘/全局热键、单实例唤醒） |
| `macos/` & `ios/` | Apple 平台运行器与 Keychain / 生物识别集成 |
| `packaging/windows/` | Inno Setup 6 安装包脚本 |
| `docs/` | 多语言 README、构建指南与技术/审计文档 |

---

## 🔧 快速配置指南

<details>
<summary><b>🧩 安装并配对浏览器扩展（Chrome / Edge / Firefox）</b></summary>

1. 下载并解压 Windows 安装版（内置 `browser_extension/`）或 `VaultPass-*-Browser-Extension.zip` / `VaultPass-*-Browser-Extension-Firefox.zip`。
2. **Chrome / Edge**：打开 `chrome://extensions/`（或 `edge://extensions/`），开启**开发人员模式**，点击**加载解压缩的扩展**，选择 `browser_extension/` 目录，复制卡片上的 **32 位扩展 ID**。
3. **Firefox（109+）**：将 `manifest.firefox.json` 复制覆盖为 `manifest.json`，并在 `about:debugging#/runtime/this-firefox` 临时载入。
4. 打开 VaultPass 桌面端，进入 **设置 → 浏览器扩展与安全 IPC → 注册浏览器 Host**，填入扩展 ID 并确认。
5. 点击浏览器工具栏 **VaultPass** 图标，输入桌面端弹出的 **6 位数字配对码**（2 分钟内有效）完成绑定。

完整说明请参阅：[`browser_extension/README.md`](../../browser_extension/README.md)

</details>

<details>
<summary><b>🤖 开启 Android 系统自动填充服务</b></summary>

1. 安装 `VaultPass-*-arm64-v8a-release.apk` 并创建或恢复保险库。
2. 前往 **系统设置 → 密码与自动填充**，或在应用内 **设置 → Android 系统自动填充服务** 中跳转。
3. 选择 **VaultPass 自动填充** 作为默认自动填充服务。

</details>

---

## 🛠️ 从源码构建

### 环境要求
- **Flutter SDK**（Dart `>= 3.14`）
- **Rust 工具链**（`cargo` 及交叉编译 `vaultpass_crypto` / `vaultpass_nmh` 所需目标）
- **平台 SDK**：Visual Studio Build Tools 2022 + C++（Windows）、Android SDK + JDK 17 + NDK（Android）或 Xcode（macOS / iOS）
- **Node.js**（用于浏览器扩展语法校验）

### 常用命令

```bash
# 1. 拉取 Dart / Flutter 依赖
flutter pub get

# 2. 运行 Rust 单元测试
cd rust/vaultpass_crypto && cargo test
cd ../vaultpass_nmh && cargo test
cd ../..

# 3. 校验浏览器扩展脚本语法
node --check browser_extension/crypto_ipc.js
node --check browser_extension/background.js
node --check browser_extension/content.js
node --check browser_extension/popup.js

# 4. 运行静态分析与 Flutter 测试
flutter analyze --no-fatal-infos
flutter test

# 5. 构建各平台 Release 产物
flutter build windows --release   # Windows x64
flutter build apk --release       # Android APK
flutter build linux --release     # Linux
```

云端与 Apple 构建流程请参阅：
- [Apple 云端构建指南（`apple-build.yml`）](../apple-cloud-build.md)
- [Google Cloud Build 指南（`cloudbuild.yaml`）](../google-cloud-build.md)

---

## 🤝 反馈与安全

- **提交问题或功能建议**：请前往 [GitHub Issues](https://github.com/s1150574460-hue/VaultPass/issues/new/choose) 选择对应模板提交。
- **报告安全漏洞**：请**不要**公开披露未修复漏洞，请参阅 [`SECURITY.md`](../../SECURITY.md) 的负责任披露流程。
- **欢迎贡献**：欢迎提交 Bug 修复、文档优化及多语言翻译 PR。

---

## 📄 开源协议

VaultPass 基于 [**GNU General Public License v3.0 (GPL-3.0)**](../../LICENSE) 开源许可协议发布。

---

<div align="center">
  <sub>VaultPass · 离线优先的零知识跨平台密码管理器</sub>
</div>
