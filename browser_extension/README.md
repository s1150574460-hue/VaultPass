# VaultPass 浏览器助手扩展 (Manifest V3)

本扩展随 Windows 版 VaultPass 同步打包在程序同级 `browser_extension/` 目录中，通过同用户权限隔离的 Win32 命名管道（经原生 Rust `vaultpass-nmh.exe` Native Messaging Host 桥接）与 VaultPass 桌面端安全协同：

- 全程采用 **X25519 密钥交换 + HKDF-SHA256 + AES-256-GCM** 端到端加密通信；
- 支持 **Apple / Google 等两步登录流程**、跨域登录 `iframe`、Shadow DOM，以及 **账号 / 邮箱 / 手机号 / 密码** 自动识别填充；
- 支持在桌面端已锁定时直接于扩展弹窗中输入主密码（或已启用的快捷 PIN）安全解锁保险库；
- 支持一键填充、复制密码、弹窗实时显示并点击复制一次性代码（2FA 动态验证码及倒计时自动刷新）、自动带出 2FA、快速生成 20 位强密码，以及网页新提交凭据自动保存提示。

---

## 支持浏览器与安装步骤

### 1. Google Chrome / Microsoft Edge
1. 打开扩展管理页：
   - Chrome 地址栏输入：`chrome://extensions/`
   - Edge 地址栏输入：`edge://extensions/`
2. 打开右上角 **“开发人员模式”**。
3. 点击 **“加载解压缩的扩展”**，选择 VaultPass 程序同级目录中的 `browser_extension/` 文件夹。
4. 复制扩展卡片上显示的 **32 位扩展 ID**（仅含字母 `a-p`）。
5. 每次更新软件版本后，若扩展脚本有更新，可在扩展管理页点击扩展卡片上的 **刷新（重新加载）** 按钮生效。

### 2. Mozilla Firefox（109+）
1. 将本目录中的 `manifest.firefox.json` 复制并重命名为 `manifest.json`（保留其中的 `gecko.id = "vaultpass@vaultpass.app"`）。
2. 打开 `about:debugging#/runtime/this-firefox` -> 点击 **“临时载入附加组件”** -> 选择 `manifest.json`。

---

## 桌面端 Host 注册与 6 位安全配对流程

1. 启动 Windows 版 VaultPass 并解锁保险库，进入 **设置 -> 浏览器扩展与安全 IPC**。
2. 点击 **“注册浏览器 Host”**：
   - 将 Chrome / Edge 的 32 位扩展 ID 填入文本框（多个 ID 用逗号、分号或换行分隔）。
   - Firefox 已自动预置允许 ID `vaultpass@vaultpass.app`。
   - 点击确认后，VaultPass 会将 Native Messaging Host 清单写入 `%LOCALAPPDATA%\VaultPass\nmh\` 并注册当前用户 `HKCU` 注册表。
3. 在浏览器工具栏点击 **VaultPass 助手** 图标：
   - 首次连接时，VaultPass 桌面端会自动弹出 **6 位数字配对码**（有效期 2 分钟，最多尝试 3 次）。
   - 在扩展弹窗中输入该 6 位数字并确认，即可完成安全绑定。
4. 如需吊销授权，可在扩展底部点击 **“解除配对”**，或在 VaultPass 桌面端设置中移除已配对浏览器。
