# VaultPass 苹果端（iOS / macOS）云端构建与安装指南

本仓库已配置好 **iOS (`.ipa`)** 与 **macOS (`.dmg` 通用双架构)** 的原生适配及 GitHub Actions 云端自动打包流水线（运行于 GitHub 官方 `macos-latest` 云主机，无需本地 Mac 电脑）。

---

## 1. 首次上传代码到 GitHub

当前工作区尚未初始化 Git 仓库（`dist/` 与 Rust `target/` 已在 `.gitignore` 中排除，不会上传本地大文件）。在项目根目录 `e:\AI\Enpass` 打开 PowerShell 执行：

```powershell
git init
git add .
git commit -m "feat: add iOS/macOS adaptation and Apple cloud build workflow"
git branch -M main
git remote add origin https://github.com/<你的用户名>/<你的仓库名>.git
git push -u origin main
```

> 建议使用 **Private（私有）仓库** 存放个人构建与证书配置。`.gitattributes` 已强制 `.sh` 与 `.yml` 在提交时保持 Unix `LF` 换行符。

---

## 2. 触发云端打包（仅手动触发）

> 工作流已配置为**仅手动触发（`workflow_dispatch`）**，推送代码或创建 Release / `v*` 标签不会自动启动苹果云端构建。

1. 打开 GitHub 仓库页面 → **Actions** → 左侧选择 **Build Apple Packages (iOS & macOS)**。
2. 点击右侧 **Run workflow**：
   - `target`：选择 `both`（同时打 iOS + macOS）、`ios` 或 `macos`。
   - `macos_runner`：默认 `macos-15-intel`（Intel 机器池更稳定，也可按需切换 `macos-26-intel` / `macos-15` 等）。
   - `flutter_version`：默认 `3.50.1`（与当前工程一致）。
   - `create_release`：勾选后会在构建成功时自动生成 Release 并附带 `SHA256SUMS-apple.txt`。
3. 等待构建完成后，在工作流详情页底部 **Artifacts** 中下载 `vaultpass-ios` / `vaultpass-macos`。

---

## 3. 下载后的安装说明（无开发者账号模式）

未配置苹果付费开发者签名 Secrets 时，流水线默认输出：
- `VaultPass-v<版本>-ios-unsigned.ipa`（未签名 iOS 包）
- `VaultPass-v<版本>-macos-universal-adhoc.dmg`（Ad-hoc 本地签名 macOS 通用包，同时兼容 Apple Silicon 与 Intel）

### iOS 安装
- **TrollStore（巨魔）设备**：直接导入 `.ipa` 即可永久安装运行。
- **普通未越狱 iPhone/iPad**：使用电脑端 **Sideloadly** 或 **AltStore / SideStore** 配合免费 Apple ID 自签安装（免费账号需每 7 天续签一次）。

### macOS 安装
1. 双击打开 `.dmg`，将 `VaultPass.app` 拖入 `Applications`（应用程序）文件夹。
2. 由于未经过 Apple 公证，首次打开若提示“已损坏”或“无法验证开发者”，在终端执行一次以下命令移除隔离属性后即可正常打开：
   ```bash
   xattr -cr /Applications/VaultPass.app
   ```

---

## 4. 后续升级为正式 Apple Developer 签名（可选）

如果未来购买了 Apple Developer 账号（\$99/年），只需在 GitHub 仓库 **Settings → Secrets and variables → Actions** 中添加以下 Secrets，流水线会自动切换为正式签名与公证，无需修改代码：

| Secret 名称 | 适用平台 | 说明 |
| --- | --- | --- |
| `APPLE_IOS_P12_BASE64` | iOS | iOS Distribution / Development 证书 `.p12` 的 Base64 编码 |
| `APPLE_IOS_P12_PASSWORD` | iOS | `.p12` 证书导出密码 |
| `APPLE_IOS_PROVISIONING_PROFILE_BASE64` | iOS | 对应 App ID 的 `.mobileprovision` 描述文件 Base64 编码 |
| `APPLE_IOS_BUNDLE_ID` | iOS | 可选；若描述文件使用自定义 Bundle ID，可在此覆盖 `Info.plist` |
| `APPLE_MACOS_P12_BASE64` | macOS | `Developer ID Application` 证书 `.p12` 的 Base64 编码 |
| `APPLE_MACOS_P12_PASSWORD` | macOS | `.p12` 证书导出密码 |
| `APPLE_NOTARY_APPLE_ID` | macOS | 可选（公证）：Apple ID 邮箱 |
| `APPLE_NOTARY_TEAM_ID` | macOS | 可选（公证）：10 位 Team ID |
| `APPLE_NOTARY_APP_PASSWORD` | macOS | 可选（公证）：App 专用密码（App-Specific Password） |
