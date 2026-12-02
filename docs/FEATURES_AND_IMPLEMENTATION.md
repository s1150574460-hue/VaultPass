# VaultPass 当前已完成功能与实现方法说明文档

> **当前版本**：`v1.3.1+5`  
> **应用定位**：参考 Enpass 设计的离线优先（Offline-First）跨平台密码管理器，核心支持 **Windows PC** 与 **Android**，架构面向跨平台扩展。  
> **技术栈**：Flutter `3.50.1` / Dart `3.14.0` + Riverpod 状态管理 + Android Kotlin 原生通道 + Windows Win32 FFI (`dart:ffi`) + Inno Setup 6。

---

## 一、总体架构与源码目录

```text
e:\AI\Enpass\
├── lib/
│   ├── main.dart                                  # 应用入口、前后台自动锁定监听、锁屏强制清栈
│   ├── core/
│   │   ├── app_info.dart                          # 统一版本号管理 (1.3.1+5)
│   │   ├── crypto/vault_crypto.dart               # Argon2id KDF + AES-256-GCM + KEK/DEK 密钥体系
│   │   ├── storage/vault_repository.dart          # .vpx 容器原子写入、多保险库索引、主密码二次校验
│   │   ├── models/
│   │   │   ├── vault_models.dart                  # 11 类条目模板、字段语义、历史密码与墓碑模型
│   │   │   └── login_templates.dart               # 74 个国内外热门网站登录模板库与搜索匹配
│   │   ├── security/
│   │   │   ├── boot_session_service.dart          # 跨平台开机会话识别（防重启后 PIN/生物识别绕过）
│   │   │   ├── breach_check_service.dart          # HIBP k-匿名（SHA-1 前 5 位前缀）在线泄露检测
│   │   │   ├── password_audit.dart                # 密码强度/重复/相似/老化/缺失 2FA/到期卡证审计
│   │   │   └── password_generator.dart            # CSPRNG 随机密码与 Diceware 易记短语生成器
│   │   ├── totp/
│   │   │   ├── totp_service.dart                  # RFC 6238 TOTP 与 Google 迁移链接 Protobuf 解码
│   │   │   └── qr_image_decoder.dart              # Isolate 离线图片二维码解码 (image + zxing2)
│   │   ├── sync/webdav_sync_service.dart          # WebDAV 端到端加密同步与 LWW 冲突合并
│   │   ├── import_export/backup_service.dart      # CSV/TSV/JSON/TXT 多格式解析与导出引擎
│   │   └── platform/
│   │       ├── clipboard_image_reader.dart        # Windows 剪贴板截图 (CF_DIB) Win32 FFI 读取
│   │       └── platform_bridge.dart               # Flutter 与 Android 原生通信桥接
│   ├── state/app_providers.dart                   # Riverpod 全局设置、多保险库会话、审计缓存与剪贴板计时
│   └── ui/
│       ├── theme/app_theme.dart                   # Enpass 风格浅色/深色主题配色与桌面控件样式
│       ├── screens/                               # HomeShell、引导页、解锁页、看板、编辑器、设置、扫码等
│       └── widgets/                               # 侧边栏、列表、详情面板、2FA 导入弹窗、导出/导入弹窗等
├── android/app/src/main/
│   ├── AndroidManifest.xml                        # allowBackup=false、权限声明、AutofillService 注册
│   └── kotlin/com/vaultpass/app/
│       ├── MainActivity.kt                        # FLAG_SECURE、敏感剪贴板、开机计数、自动填充调度
│       └── autofill/                              # AutofillService、视图树解析、严格域名匹配、授权页
├── packaging/windows/vaultpass.iss                # Windows x64 Inno Setup 6 安装包脚本
└── test/                                          # 7 个测试文件，共 37 项自动化单元测试
```

---

## 二、已完成核心功能与实现方法详解

### 模块 1：零知识加密保险库（`.vpx`）与本地持久化

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **KEK / DEK 分层加密容器** | 每个保险库随机生成 256-bit DEK 加密全量数据；主密码通过 `Argon2id`（`memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`, `16B` 随机盐）在独立 `Isolate` 中派生 KEK 用于包裹 DEK（修改主密码仅重包 DEK，无需重加密全部条目）。 | [`vault_crypto.dart`](file:///e:/AI/Enpass/lib/core/crypto/vault_crypto.dart) |
| **AES-256-GCM 与 AAD 认证绑定** | 每次加密生成全新 `12B` 随机 Nonce，通过 AEAD AAD（`vpx:$formatVersion:$vaultId` / `dek:$vaultId`）绑定容器头与载荷，任何密文或头部篡改都会触发 `SecretBoxAuthenticationError`；`KdfParams.validate()` 拦截非法内存/迭代参数。 | [`vault_crypto.dart`](file:///e:/AI/Enpass/lib/core/crypto/vault_crypto.dart) |
| **内存密钥清零 (`zeroize`)** | 锁定时 (`lockAll`)、主密码验证后与同步结束 `finally` 块中，均调用 `bytes.fillRange(0, bytes.length, 0)` 覆写 DEK 与临时 KEK。 | [`vault_crypto.dart`](file:///e:/AI/Enpass/lib/core/crypto/vault_crypto.dart), [`app_providers.dart`](file:///e:/AI/Enpass/lib/state/app_providers.dart) |
| **防损坏原子写入与多保险库隔离** | 写盘采用 `.tmp` 落盘刷新 -> 原文件备份为 `.bak` -> `.tmp` 重命名替换目标 -> 失败自动回滚 `.bak`；支持同时创建并切换多个独立 `.vpx` 保险库（如个人/工作），各自拥有独立主密码与密钥。 | [`vault_repository.dart`](file:///e:/AI/Enpass/lib/core/storage/vault_repository.dart) |
| **硬件级生物识别凭据托管** | 通过 `BiometricKeyStore` 封装 `flutter_secure_storage`（Android 使用 `EncryptedSharedPreferences`），仅在用户启用快捷解锁后由系统安全存储托管 DEK。 | [`vault_repository.dart`](file:///e:/AI/Enpass/lib/core/storage/vault_repository.dart) |

---

### 模块 2：身份认证安全、重启/冷启动策略与防绕过机制

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **重启后强制主密码解锁（防 Windows PIN 绕过）** | 针对 Windows Hello 默认允许设备 PIN 且 OS 重启不应直接快捷解锁的风险，通过 `BootSessionService` 按 `vaultId` 持久化每次系统开机会话标识：<br>• **Windows**：`dart:ffi` 调用 `kernel32.dll!GetTickCount64` 推算本次开机 Unix 时间戳，允许 `<= 120s` 时钟漂移；<br>• **Android**：读取原生 `Settings.Global.BOOT_COUNT`；<br>• **Linux**：读取 `/proc/sys/kernel/random/boot_id`；<br>• 未知平台采取 **Fail-Closed**（一律返回无效，强制主密码）。 | [`boot_session_service.dart`](file:///e:/AI/Enpass/lib/core/security/boot_session_service.dart), [`MainActivity.kt`](file:///e:/AI/Enpass/android/app/src/main/kotlin/com/vaultpass/app/MainActivity.kt) |
| **桌面端冷启动策略 & 防设置竞态** | 桌面端默认开启 `requireMasterPasswordOnAppStart = true` 且引导页 Windows Hello 默认关闭。`AppSettingsState.loaded` 确保在 `SharedPreferences` 读取完成前彻底禁止自动/手动快捷解锁；`VaultSessionNotifier` 按每个 `vaultId` 独立维护 `masterUnlockedVaultIdsThisOsBoot` 与 `masterUnlockedVaultIdsThisAppRun`。 | [`app_providers.dart`](file:///e:/AI/Enpass/lib/state/app_providers.dart), [`unlock_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/unlock_screen.dart), [`onboarding_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/onboarding_screen.dart) |
| **锁屏清栈与后台超时自动锁定** | `VaultPassApp` 注册 `WidgetsBindingObserver` 监测应用切后台/隐藏时长并在恢复时对比 `autoLockMinutes`；通过全局 `_navigatorKey` 监听 `phase`，一旦锁定立即执行 `popUntil((r) => r.isFirst)` 强制关闭所有二级弹窗/编辑页，防止绕过锁屏。 | [`main.dart`](file:///e:/AI/Enpass/lib/main.dart) |
| **锁屏即时清理敏感剪贴板** | 复制密码/验证码后开启倒计时清除；若用户提前手动或自动锁定 (`lockAll`)，立即终止计时器并校验清空刚刚复制的敏感剪贴板内容。 | [`app_providers.dart`](file:///e:/AI/Enpass/lib/state/app_providers.dart) |

---

### 模块 3：多类别条目管理、历史密码与热门网站模板

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **11 种条目分类模板** | 完整保留全部 8 个历史类别 ID（`login` 登录、`creditCard` 信用卡、`identity` 身份、`secureNote` 备注、`bankAccount` 财务、`license` 许可证、`passport` 旅游/护照、`wifi` Wi-Fi），并扩展 3 个桌面分类（`password` 密码、`computer` 电脑、`misc` 杂项），每种分类均在 `ItemTemplates.defaultFieldsFor` 预置结构化字段。 | [`vault_models.dart`](file:///e:/AI/Enpass/lib/core/models/vault_models.dart) |
| **74 个热门网站登录模板** | `LoginTemplates` 内置 74 个常用平台（Google、Apple、Microsoft、GitHub、ChatGPT、Steam、淘宝、支付宝、微信、QQ、B站、12306、阿里云、Cloudflare 等，分 6 大分组），预设官方登录 URL、品牌色与图标标识；支持中文、英文、拼音与域名关键词检索，并在编辑与导入时自动按域名匹配图标。 | [`login_templates.dart`](file:///e:/AI/Enpass/lib/core/models/login_templates.dart), [`login_template_picker_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/login_template_picker_screen.dart) |
| **自定义字段、标签、收藏与回收站** | 支持按条目自由增删自定义字段（文本/密码/网址/TOTP/多行备注及敏感标记）、逗号/分号标签管理、置顶收藏、软删除至回收站（带 `deletedAt` 墓碑）及永久删除/清空回收站。 | [`item_editor_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/item_editor_screen.dart), [`item_list_pane.dart`](file:///e:/AI/Enpass/lib/ui/widgets/item_list_pane.dart) |
| **历史密码变更追踪与脱敏查看** | 编辑保存时若 `primaryPassword` 发生变化，自动将旧密码与 UTC 时间戳追加到 `passwordHistory`；详情页历史记录弹窗支持滚动浏览，默认以掩码隐藏历史密码，按需点击切换明文显示或复制。 | [`app_providers.dart`](file:///e:/AI/Enpass/lib/state/app_providers.dart), [`item_detail_pane.dart`](file:///e:/AI/Enpass/lib/ui/widgets/item_detail_pane.dart) |

---

### 模块 4：动态两步验证码（TOTP 2FA）与扫码 / 识图导入

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **RFC 6238 动态口令生成** | 纯 Dart 实现基于 HMAC-SHA1 / SHA256 / SHA512 的动态验证码生成（支持 6/8 位、自定义周期及 Base32 空白/大小写/`-`/`=` 容错归一化），支持 `otpauth://totp/...` URI 双向编解码，每秒自动刷新倒计时环。 | [`totp_service.dart`](file:///e:/AI/Enpass/lib/core/totp/totp_service.dart), [`totp_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/totp_screen.dart) |
| **Google Authenticator 批量迁移导入** | 内置零依赖纯 Dart `_ProtoReader` 二进制 Protobuf 解析器，直接解析谷歌验证器导出的 `otpauth-migration://offline?data=...` 载荷；支持勾选列表批量建项，并自动识别跳过 HOTP 计数器令牌同时给出跳过数量提示。 | [`totp_service.dart`](file:///e:/AI/Enpass/lib/core/totp/totp_service.dart), [`totp_import_sheet.dart`](file:///e:/AI/Enpass/lib/ui/widgets/totp_import_sheet.dart) |
| **Android 实时摄像头扫码** | 使用 `mobile_scanner`（仅在 Android/iOS/macOS 编译启用，与 Windows 隔离）提供全屏实时 QR 扫码、闪光灯开关及相册选图兜底。 | [`qr_scanner_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/qr_scanner_screen.dart) |
| **Windows 剪贴板截图识图（`Win+Shift+S`）** | Windows 下通过 `dart:ffi` 调用 `user32.dll`（`OpenClipboard`/`GetClipboardData`）与 `kernel32.dll`（`GlobalLock`/`GlobalSize`）读取剪贴板 `CF_DIB`，按 40 字节头与 `BI_BITFIELDS` 12 字节掩码偏移拼接为完整 BMP 字节流。 | [`clipboard_image_reader.dart`](file:///e:/AI/Enpass/lib/core/platform/clipboard_image_reader.dart) |
| **跨平台离线图片文件二维码识别** | 在 `Isolate.run` 中利用 `image` 解码 PNG/JPG/BMP/WebP（超 1400px 等比缩放、透明底铺白），并通过 `zxing2` 依次尝试 `HybridBinarizer`、`GlobalHistogramBinarizer` 与反色 `InvertedLuminanceSource` 解码。 | [`qr_image_decoder.dart`](file:///e:/AI/Enpass/lib/core/totp/qr_image_decoder.dart) |
| **单条绑定 / 新建 & 编辑器直填** | 单条扫码后可实时预览 6 位验证码，选择“绑定到已有条目”或“新建登录条目”（自动匹配品牌模板并填充网址/账号）；也可在条目编辑页 TOTP 输入框右侧直接扫码/识图填入。 | [`totp_import_sheet.dart`](file:///e:/AI/Enpass/lib/ui/widgets/totp_import_sheet.dart), [`item_editor_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/item_editor_screen.dart) |

---

### 模块 5：强密码生成器、安全审计看板与在线泄露检测

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **随机密码与易记短语生成** | 基于 `Random.secure()` 生成可配置长度（8–64）、大小写/数字/符号及排除易混淆字符（`0O1lI`）的高熵密码；另提供内置词表（Diceware 风格）多词短语模式与实时香农熵比特评估。 | [`password_generator.dart`](file:///e:/AI/Enpass/lib/core/security/password_generator.dart), [`password_generator_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/password_generator_screen.dart) |
| **本地多维密码审计** | 分析 7 个维度：**非常好**、**已外泄**、**弱密码**（<10 位或评分过低）、**相似/重复**（先按唯一密码去重，再做归一化基串与长度 <=128 的 Levenshtein `<= 2` 相似检测）、**长期未换**（>=180 天，无历史时回退 `createdAt`）、**缺失 2FA**、**即将过期卡证**（60 天内）；利用 `Expando<PasswordAuditReport>` 在状态实例级别缓存报告，避免重复计算。 | [`password_audit.dart`](file:///e:/AI/Enpass/lib/core/security/password_audit.dart), [`app_providers.dart`](file:///e:/AI/Enpass/lib/state/app_providers.dart) |
| **HaveIBeenPwned k-匿名在线泄露检测** | 仅在用户主动点击「联网检测」或「已外泄」卡片时触发网络请求：本地计算密码 SHA-1（`package:cryptography`），只截取前 **5 位大写十六进制前缀** 请求 `api.pwnedpasswords.com/range/`（附带 `Add-Padding: true` 防流量侧信道），返回哈希后缀在本地比对，**明文密码与完整哈希永不离端**。 | [`breach_check_service.dart`](file:///e:/AI/Enpass/lib/core/security/breach_check_service.dart), [`dashboard_pane.dart`](file:///e:/AI/Enpass/lib/ui/widgets/dashboard_pane.dart) |

---

### 模块 6：多格式导入导出与导出主密码二次验证

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **导出前强制主密码二次验证** | 在设置页与桌面端「文件 → 导出密码」入口触发统一的 `showExportVaultFlow`：先选择导出格式，随后弹出 `showMasterPasswordReauthDialog`，调用 `VaultRepository.verifyMasterPassword` 重新派生 KEK 校验 `wrappedDek`（验证完毕即刻 `zeroize` 临时密钥）；对明文格式展示红色安全警告，且在写盘前二次检查保险库是否被中途锁定。 | [`import_export_dialogs.dart`](file:///e:/AI/Enpass/lib/ui/widgets/import_export_dialogs.dart), [`vault_repository.dart`](file:///e:/AI/Enpass/lib/core/storage/vault_repository.dart) |
| **4 种格式导出** | • **`.vpx` 加密备份**：直接导出原端到端加密容器；<br>• **`.json` 结构化明文**：保留全字段、类别、标签、收藏，导出格式标识 `vaultpass_json`；<br>• **`.csv` 通用表格**：带 UTF-8 BOM 防 Excel 中文乱码，非登录类别额外字段自动归并至备注避免丢失；<br>• **`.txt` 分块纯文本**：采用专用分隔符 `========== [VaultPass Entry] ==========`，可完整导回 VaultPass。<br>桌面端呼出原生保存框，移动端调用系统分享并在 `finally` 中 60s/120s 自动销毁临时文件。 | [`backup_service.dart`](file:///e:/AI/Enpass/lib/core/import_export/backup_service.dart), [`import_export_dialogs.dart`](file:///e:/AI/Enpass/lib/ui/widgets/import_export_dialogs.dart) |
| **CSV / TSV / JSON / TXT 智能识别导入** | • **编码兼容**：`decodeTextBytes` 自动剥离 UTF-8 BOM 及解码 UTF-16 LE/BE BOM；<br>• **Enpass 键值成对 CSV/TSV**：自动检测分隔符（`,` / `\t` / `;`），精准识别无表头单行或多行 `Title, Field1, Value1...`（支持 `*密码` 等 `*` 敏感前缀、多出备注与嵌套自定义字段）；<br>• **主流表格 CSV**：兼容 Chrome、Edge、Firefox、Safari、Bitwarden、1Password、KeePass 及 VaultPass，忽略无关非密码表格，且邮箱登录名自动去重；<br>• **多源 JSON**：支持 VaultPass JSON、Enpass JSON（文件夹转标签、跳过废纸篓/已删字段）、Bitwarden JSON（登录/信用卡/身份/笔记）及通用 JSON 数组，拒绝加密 JSON 与损坏单条容错跳过；<br>• **TXT 解析**：支持结构化分块（保留备注中的 `10:30` 等冒号及 `----` 文本）、Enpass 纯文本标题块及 `.txt` 扩展名内的 TSV/CSV 兜底识别。 | [`backup_service.dart`](file:///e:/AI/Enpass/lib/core/import_export/backup_service.dart) |

---

### 模块 7：WebDAV 去中心化端到端加密同步

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **安全传输约束** | `WebDavConfig.validate()` 强制公网服务器使用 HTTPS，仅允许 `localhost` / `127.0.0.1` / `10.x` / `192.168.x` / `172.16-31.x` / `.local` 局域网使用 HTTP；拦截 `..` 目录穿越与非法 `vaultId`，凭据由 `BiometricKeyStore` 加密存储。 | [`webdav_sync_service.dart`](file:///e:/AI/Enpass/lib/core/sync/webdav_sync_service.dart), [`webdav_config_screen.dart`](file:///e:/AI/Enpass/lib/ui/screens/webdav_config_screen.dart) |
| **LWW 双向冲突合并与并发锁保护** | 通过 `PROPFIND` / `MKCOL` / `GET` / `PUT` 拉取远端 `.vpx` 解密并校验 `vaultId` 一致后，按条目 `updatedAt` 执行 Last-Write-Wins 合并并保留 `deletedAt` 墓碑。同步期间拷贝 DEK 并在 `finally` 清零，写盘与更新状态前检查未锁定，防止同步完成瞬间已锁屏导致数据重现。 | [`webdav_sync_service.dart`](file:///e:/AI/Enpass/lib/core/sync/webdav_sync_service.dart), [`app_providers.dart`](file:///e:/AI/Enpass/lib/state/app_providers.dart) |

---

### 模块 8：Android 系统级安全与自动填充服务

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **系统 AutofillService 集成** | 注册 `VaultPassAutofillService` 并配置 `autofill_service_config.xml`，由 `AssistStructureParser` 遍历视图树提取用户名/密码框、域名与包名；已解锁时直接展示匹配项与“选择其他凭据…”入口，未解锁时通过 `AutofillAuthActivity` 拉起主界面验证。 | [`VaultPassAutofillService.kt`](file:///e:/AI/Enpass/android/app/src/main/kotlin/com/vaultpass/app/autofill/VaultPassAutofillService.kt), [`AssistStructureParser.kt`](file:///e:/AI/Enpass/android/app/src/main/kotlin/com/vaultpass/app/autofill/AssistStructureParser.kt), [`AutofillAuthActivity.kt`](file:///e:/AI/Enpass/android/app/src/main/kotlin/com/vaultpass/app/autofill/AutofillAuthActivity.kt) |
| **内存缓存与严格域名匹配** | `AutofillSessionStore` 仅在内存中保存解锁凭据，锁定时通过 `clearAutofillCache` 清空；强制域名精确或严格子域匹配（拦截 `com.cn` / `co.uk` 等公共多级后缀，请求域名和包名全空时返回空列表），避免错误匹配泄漏凭据；普通启动清除残留自动填充引导状态。 | [`AutofillSessionStore.kt`](file:///e:/AI/Enpass/android/app/src/main/kotlin/com/vaultpass/app/autofill/AutofillSessionStore.kt), [`MainActivity.kt`](file:///e:/AI/Enpass/android/app/src/main/kotlin/com/vaultpass/app/MainActivity.kt) |
| **防截屏、禁止云备份与敏感剪贴板** | Manifest 设置 `android:allowBackup="false"`；`MainActivity`（继承 `FlutterFragmentActivity`）与 `AutofillAuthActivity` 均在 `onCreate` 启用 `FLAG_SECURE`；Android 13+ 复制时写入 `ClipDescription.EXTRA_IS_SENSITIVE` 防止输入法与系统浮窗明文展示，并在定时结束后安全清理。 | [`AndroidManifest.xml`](file:///e:/AI/Enpass/android/app/src/main/AndroidManifest.xml), [`MainActivity.kt`](file:///e:/AI/Enpass/android/app/src/main/kotlin/com/vaultpass/app/MainActivity.kt) |

---

### 模块 9：Enpass 风格响应式双端界面

| 功能 | 实现方法与关键设计 | 核心文件 |
| --- | --- | --- |
| **桌面端三栏工作台与顶部菜单** | 宽度 `>= 960px` 时渲染顶部菜单栏（文件/查看/项目/工具/帮助 + 新项目/生成密码/锁定/设置）+ 左侧 `226px` 导航栏（保险库切换、主页、收藏夹、2FA、回收站、11 个分类、标签、7 项审计）+ 中间 `300px` 搜索/排序/字母分组列表 + 右侧安全看板或条目详情。 | [`home_shell.dart`](file:///e:/AI/Enpass/lib/ui/screens/home_shell.dart), [`sidebar_nav.dart`](file:///e:/AI/Enpass/lib/ui/widgets/sidebar_nav.dart), [`dashboard_pane.dart`](file:///e:/AI/Enpass/lib/ui/widgets/dashboard_pane.dart) |
| **移动端适配与主题切换** | 宽度 `< 960px` 时自动切换为侧滑抽屉 (`Drawer`) + 4 标签底部导航（主页 / 项目 / 验证码 / 设置）；支持浅色、深色与跟随系统三种主题即时切换。 | [`home_shell.dart`](file:///e:/AI/Enpass/lib/ui/screens/home_shell.dart), [`app_theme.dart`](file:///e:/AI/Enpass/lib/ui/theme/app_theme.dart) |

---

## 三、自动化测试与双端构建发布体系

### 1. 自动化测试覆盖（`flutter test`：37 / 37 通过）
- [`vault_crypto_test.dart`](file:///e:/AI/Enpass/test/vault_crypto_test.dart)：Argon2id + AES-256-GCM 加解密、错密拦截、篡改检测、主密码轮换、KDF 参数校验、缓冲区清零及 `VaultRepository.verifyMasterPassword` 验证。
- [`boot_session_test.dart`](file:///e:/AI/Enpass/test/boot_session_test.dart)：版本号校验、Windows/Android 开机比对策略、按保险库 ID 隔离的重启/冷启动锁定与 `settingsLoaded` 防竞态校验。
- [`import_export_test.dart`](file:///e:/AI/Enpass/test/import_export_test.dart)：Enpass 无表头 CSV/TSV（含 `*密码`）、Chrome/Bitwarden CSV、VaultPass/Enpass/Bitwarden JSON、TXT 多行备注（冒号与横线保留）、UTF-8/UTF-16 BOM 解码、无关表格拒识与坏数据容错。
- [`totp_service_test.dart`](file:///e:/AI/Enpass/test/totp_service_test.dart)：RFC 6238 标准向量校验、`otpauth://` 编解码、Google 迁移 Protobuf 批量解析与 HOTP 跳过、离线二维码解码异常兜底。
- [`password_security_test.dart`](file:///e:/AI/Enpass/test/password_security_test.dart)：密码强度/短语生成、11 分类保留、相似密码与泄露扣分、HIBP 5 位前缀 k-匿名协议验证。
- [`sync_merge_test.dart`](file:///e:/AI/Enpass/test/sync_merge_test.dart)：WebDAV LWW 合并与墓碑保留、HTTPS/内网 HTTP/路径穿越拦截。
- [`login_templates_test.dart`](file:///e:/AI/Enpass/test/login_templates_test.dart)：74 个网站模板 ID 唯一性、HTTPS 合法性与多语种搜索校验。

### 2. 发布构建流程与当前最新产物（`v1.3.1+5`）
- **Windows x64**：`flutter build windows --release` 编译生成 `vaultpass.exe` 后，连同 VC++ 2022 运行库 DLL 归集至 `build\windows\x64\package_stage`，通过 Inno Setup 6 编译 [`vaultpass.iss`](file:///e:/AI/Enpass/packaging/windows/vaultpass.iss) 生成安装包并压缩便携包，执行 3 秒启动冒烟校验后清理旧版包体。
  - 安装包：[`VaultPass-1.3.1-Setup-x64.exe`](file:///e:/AI/Enpass/dist/windows/VaultPass-1.3.1-Setup-x64.exe)
  - 便携版：[`VaultPass-1.3.1-Windows-x64-Portable.zip`](file:///e:/AI/Enpass/dist/windows/VaultPass-1.3.1-Windows-x64-Portable.zip)
- **Android Release**：`flutter build apk --release` 构建发布签名版 APK。
  - 安装包：[`app-release.apk`](file:///e:/AI/Enpass/build/app/outputs/flutter-apk/app-release.apk)
