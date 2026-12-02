# VaultPass — 参考 Enpass 设计的跨平台离线密码管理器

VaultPass 是一款基于 **Flutter + Kotlin 原生能力** 开发的离线优先（Offline-First）跨平台密码管理器，支持 **Android** 为主端，同时架构完整面向 **Windows / macOS / Linux / iOS** 跨平台扩展。

---

## 核心特性

1. **零知识本地加密保险库 (`.vpx`)**
   - 密钥派生：`Argon2id`（默认 `memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`，16 字节随机盐）在独立 Isolate 中计算 KEK。
   - 认证加密：`AES-256-GCM`，每次写入生成全新 12 字节随机数（Nonce），并使用 AEAD AAD 绑定保险库版本与 `vaultId`。
   - KEK / DEK 分层密钥体系：主密码修改仅需重新封装 DEK，无需重加密全部条目；支持通过系统安全存储（Android Keystore / `EncryptedSharedPreferences`）实现指纹/面容快速解锁。
2. **多模板条目与多保险库隔离**
   - 内置 8 类模板：登录凭据、银行卡、银行账户、身份信息、安全笔记、软件许可、Wi-Fi 密码、护照证件。
   - 支持自定义字段、多保险库切换（如个人/工作）、收藏、标签、回收站与历史密码记录。
3. **动态验证码 (TOTP 2FA)**
   - 支持 RFC 6238 标准（SHA-1 / SHA-256 / SHA-512，6/8 位），支持直接粘贴 Base32 密钥或 `otpauth://totp/...` 链接。
   - 支持 **Android 摄像头实时扫码**、**Windows 剪贴板截图一键识别 (`Win+Shift+S`)**、从图片文件离线识别二维码，以及 **Google Authenticator 批量迁移二维码 (`otpauth-migration://`)** 导入。
4. **强密码生成器与密码安全审计**
   - 随机高熵密码（可选排除易混淆字符 `0O1lI`）与易记短语（Passphrase）双模式，实时计算熵值与强度。
   - 审计看板：综合健康评分、弱密码、重复密码分组、超过 180 天未更换密码、未开启 2FA、即将到期卡证。
5. **WebDAV 去中心化同步与备份迁移**
   - 数据在本地加密后上传至个人 WebDAV 服务器（支持坚果云、群晖 NAS、Nextcloud 等），通过条目级 `updatedAt` + `deletedAt` 墓碑时间戳实现多端冲突合并。
   - 支持 `.vpx` 加密备份导出/恢复，以及 Chrome / Bitwarden / Enpass 兼容格式 CSV（含 Enpass 键值成对 CSV/TSV）、JSON、TXT 多格式导入与导出（导出前强制验证主密码）。
6. **Android 系统级安全与自动填充**
   - 注册 `AutofillService`（`com.vaultpass.app.autofill.VaultPassAutofillService`），支持解锁后按域名/包名匹配并回填第三方 App 与浏览器登录表单；锁定时内存缓存立即清零。
   - 支持 `FLAG_SECURE` 防截屏/防最近任务预览，以及带敏感标记（Android 13+ `EXTRA_IS_SENSITIVE`）和定时自动清空的剪贴板。

---

## 本机开发环境路径

- **JDK 17**: `E:\DevTools\jdk-17`
- **Flutter SDK (3.50.1)**: `E:\DevTools\flutter`
- **Android SDK**: `E:\DevTools\android-sdk`
- **Visual Studio Build Tools 2022**: `E:\DevTools\VisualStudioBuildTools`
- **Inno Setup 6**: `E:\DevTools\InnoSetup`

---

## 常用构建与验证命令

```powershell
# 运行静态分析与单元测试
flutter analyze
flutter test

# 编译 Android Release APK
flutter build apk --release
# 输出路径: build\app\outputs\flutter-apk\app-release.apk

# 编译 Windows x64 Release 应用
flutter build windows --release
# 输出路径: build\windows\x64\runner\Release\vaultpass.exe

# 打包 Windows 安装程序与便携版（先将 Release 目录及 VC++ 运行库复制到 build\windows\x64\package_stage）
E:\DevTools\InnoSetup\ISCC.exe packaging\windows\vaultpass.iss
# 安装包输出: dist\windows\VaultPass-1.3.1-Setup-x64.exe
# 便携版输出: dist\windows\VaultPass-1.3.1-Windows-x64-Portable.zip
```

---

## Android 自动填充启用方式

1. 安装 `app-release.apk` 并创建保险库。
2. 前往手机 **系统设置 → 密码与自动填充（或语言与输入法 → 自动填充服务）**，或直接在应用「设置 → Android 系统自动填充服务」点击开启，选择 **VaultPass 自动填充**。
