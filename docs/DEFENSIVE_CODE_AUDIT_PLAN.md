# VaultPass 无效防御性代码逻辑专项复查计划（v2 修订稿）

> **目标代码库**：VaultPass（`v2.2.1+10`）
> **文档用途**：独立、自包含的技术审查方案，用于指导人工或 Agent 开展全库只读审计，并为后续经审批的清理提供判定依据。
> **核心原则**：先只读复查；**严禁以牺牲密码学安全、Fail-Closed 语义、信任边界校验或跨平台稳定性为代价做盲目精简**。
> **v2 修订要点**：新增 Stage 0 基线冻结、信任边界地图、D8 分类与归类规则、严重度/置信度/移除风险三轴定义、`FIX` 与 `NEEDS_RUNTIME_VERIFICATION` 两种处置动作、端到端链路追踪、Stage 5 前置决策（错误可观测性、数据格式支持矩阵）、故障注入与平台构建验证，并补齐了覆盖缺口。详见附录 A。

---

## 一、背景与代码库基线

VaultPass 是一套离线优先（Offline-First）的密码管理器，代码横跨多种语言和多个端。生产源码分布如下：

| 技术栈 / 目录 | 文件规模 | 说明 |
| --- | --- | --- |
| **Dart / Flutter**（`lib/`） | 56 个非生成 `.dart` 文件（约 2.7 万行；加上生成的 `l10n` 共 73 个文件、46,914 行） | 加密包装、SQLCipher 存储、WebDAV/HLC 同步、导入导出、IPC 协议、Riverpod 状态管理、桌面/移动 UI |
| **Rust 原生核心与 NMH**（`rust/`） | `vaultpass_crypto/src/lib.rs`（714 行）、`vaultpass_nmh/src/main.rs`（377 行） | Argon2id、AES-256-GCM、TOTP、zxcvbn、`zeroize`/`mlock`/`VirtualLock`、浏览器 Native Messaging Host |
| **Windows Win32 C++ Runner**（`windows/`） | `windows/CMakeLists.txt`（129 行，定义 `/W4 /WX /wd4100`、`_HAS_EXCEPTIONS=0`）+ `windows/runner/` 12 个 `.h`/`.cpp` 文件（2,186 行）+ `windows/runner/CMakeLists.txt`（42 行） | 托盘、全局热键、悬浮助手、Named Pipe IPC、TPM/CNG 密钥存储、单实例互斥、锁屏监听 |
| **Android Kotlin**（`android/app/src/main/kotlin/`） | 9 个 `.kt` 文件（1,414 行）+ `AndroidManifest.xml`（66 行）+ `res/xml/autofill_service_config.xml` | `MainActivity`、`HardwareKeystoreManager`、系统 `AutofillService`、内联建议与 TOTP 桥接；**`minSdk = 26`** |
| **Apple 原生壳**（`ios/Runner/`、`macos/Runner/`） | 4 个 Swift 文件（`AppDelegate` ×2、`SceneDelegate`、`MainFlutterWindow`） | 应用生命周期与窗口承载 |
| **Linux Runner**（`linux/runner/`） | 3 个源码文件（`main.cc` 5 行、`my_application.cc` 100 行、`my_application.h` 17 行，共 122 行）+ `CMakeLists.txt`（21 行） | GTK 窗口承载（接近 Flutter 模板） |
| **浏览器扩展 MV3**（`browser_extension/`） | 4 个 `.js` 文件（1,567 行）+ `manifest.json` / `manifest.firefox.json` | `background.js`、`content.js`、`crypto_ipc.js`、`popup.js`；同时支持 Chrome 和 Firefox |

### 1.1 预扫描热点（仅作线索，Stage 1 会按第 6.3 节的正则重新精确采集）

- **Dart（56 个非生成文件）**
  - `catch (` 共 150 处，其中**约 144 处是不带 `on` 子句的裸 `catch`**，会把 `Error`（`TypeError`、`StateError` 等编程错误）一起吞掉；
  - 空 `catch` 43 处（v1 口径，需按 6.3 的定义重新统计）；
  - `on X {` / `on X catch` 29 处；`catchError` / `onError:` / `unawaited(` 18 处；
  - `kIsWeb` 31 处，分布在 11 个文件里，这 11 个文件**全部** import 了 `dart:io`；
  - `mounted` 133 处；`?? DateTime.now()` 6 处；
  - `debugPrint` 0 处、`print` 0 处、`log(` 1 处，即**目前没有日志设施**；
  - `.vpx` 引用 24 处，legacy/兼容/migrat 66 处，fallback/降级 28 处（兼容层和降级路径的线索）。
- **Dart `catch` 最密集的前 10 个文件**：
  1. `lib/core/platform/platform_bridge.dart`：32 处（空 19）
  2. `lib/state/app_providers.dart`：26 处（空 8）
  3. `lib/core/storage/vault_repository.dart`：15 处（空 1）
  4. `lib/core/sync/webdav_sync_service.dart`：9 处（空 1）
  5. `lib/core/storage/attachment_store.dart`：9 处（空 4）
  6. `lib/core/crypto/vault_crypto.dart`：8 处（空 0）
  7. `lib/core/crypto/native_crypto.dart`：6 处（空 4）
  8. `lib/core/ipc/browser_ipc_protocol.dart`：6 处（空 0）
  9. `lib/ui/widgets/import_export_dialogs.dart`：5 处（空 1）
  10. `lib/core/storage/sqlcipher_vault_store.dart`：5 处（空 2）
- **浏览器扩展**：`background.js` 11 处 `catch`（空 3）、`content.js` 3 处（空 1）、`popup.js` 3 处（空 0）、`crypto_ipc.js` 0 处；三个文件都有 `isFirefox` 跨浏览器分支。
- **Rust**
  - `vaultpass_crypto/src/lib.rs`：`unwrap/ok/unwrap_or` 0 处，但 `extern "C"` 入口有约 10 处空指针和长度检查（这些是信任边界校验）；
  - `vaultpass_nmh/src/main.rs`：`unwrap/ok/unwrap_or` 6 处，**`let _ =` 5 处**（第 276、286、288、316、340 行，`write_frame` / `read_frame` / `flush` / `join` 的返回值被丢弃）。
  - 工具链为 rustc 1.100，`extern "C"` 中发生 panic 会直接 abort，而不是未定义行为。
- **Android**：`VaultPassAutofillService.kt:54`、`:280` 判断 `SDK_INT >= M(23)`，在 `minSdk = 26` 下恒为真。
- **Windows C++ 判空/条件守卫密度**：`flutter_window.cpp` 160 处、`windows_ipc_pipe.cpp` 67 处、`windows_tpm_keystore.cpp` 45 处、`win32_window.cpp` 24 处。

---

## 二、目标与执行原则

1. **核心目标**：系统性排查全库中无效、冗余、安慰剂式或掩盖真实故障的防御性代码，每条发现都要附**可复核的因果证明**，最终输出分级的清理方案。
2. **门禁流程**：
   - **Stage 0**：冻结基线（见第五章）。
   - **Stage 1–4（只读）**：静态扫描、逐文件审阅、链路追踪、因果证明，产出 `docs/DEFENSIVE_CODE_AUDIT_REPORT.md`。
   - **Stage 5（清理，需人工审批）**：前置决策（第九章）确认后，按批次清理并做全栈回归。
3. **只读阶段允许的例外**（都不得进入提交）：
   - 临时追加更严格的 lint 规则，跑完后从备份还原 `analysis_options.yaml`，并用 `git diff --quiet -- analysis_options.yaml` 确认已还原；
   - 生成 `coverage/` 覆盖率产物（跑完删除，或确认已被 `.gitignore` 忽略）；
   - 在 `docs/audit/` 下新增扫描脚本和审计产物。
4. **“缺失防御”单独记录**：审计中发现**本该有却没有**的防御（例如缺少路径穿越校验），不属于本次“无效防御”范围，但必须记入报告附录“缺失防御清单”，不能因为不在范围内就忽略。
5. **版本纪律**：整个流程**不升级版本号、不打包安装包**（AGENTS.md §4）。

---

## 三、信任边界地图（D3 / D7 判定的前提）

> [!IMPORTANT]
> **处在信任边界入口上的校验，一律不能判为 D3/D7 冗余。** D3/D7 只适用于信任边界**内部**的重复校验，处置方式只能是 `CONSOLIDATE`（收敛到边界那一层），不能 `REMOVE`。协议文档约束不了恶意或出错的对端，不能作为删除校验的理由。

### 3.1 不可信输入入口（外部边界）

| # | 入口 | 不可信来源 | 边界所在代码 |
| --- | --- | --- | --- |
| T1 | Windows Named Pipe | 本机任意进程 | `windows_ipc_pipe.cpp`（ACL / SID / 客户端校验）→ `browser_ipc_protocol.dart`（报文解析、密钥协商、授权） |
| T2 | NMH 标准输入 | 浏览器 / manifest 允许的扩展 | `vaultpass_nmh/src/main.rs`（`read_frame` 帧长度上限校验，`main.rs:24-41`；`main.rs:89` 为获取当前进程自身 SID 以拼接 Pipe 名，客户端 SID 的 DACL 校验在 `windows_ipc_pipe.cpp`） |
| T3 | 扩展内部消息 | `content.js` 运行在敌意页面中，其他扩展也可能发消息 | `background.js` 的 `onMessage`（`sender.tab` / `sender.id` / RPC 白名单） |
| T4 | 网页 DOM | 页面脚本完全可控 | `content.js` 表单探测与填充 |
| T5 | WebDAV 响应 | 远端服务器或中间人；旧版客户端上传的数据 | `webdav_sync_service.dart` → `vault_crypto.dart`（AEAD）→ `hlc_merge.dart` |
| T6 | 导入文件 / 备份恢复 | 用户选择的任意文件 | `backup_service.dart`、`attachment_store.dart`、`text_encoding_repair.dart` |
| T7 | 剪贴板 / 二维码图片 / `otpauth://` | 任意来源 | `clipboard_image_reader.dart`、`qr_image_decoder.dart`、`totp_service.dart` |
| T8 | Rust FFI 入口 | Dart 侧传入的指针和长度（ABI 层没有类型保证） | `lib.rs` 中所有 `vp_*` `extern "C"` 函数 |
| T9 | Android `AssistStructure` | 任意第三方 App 的视图树 | `AssistStructureParser.kt`、包名 / `webDomain` 匹配 |
| T10 | Android 导出组件 | 其他 App 发来的 Intent | `AndroidManifest.xml` 中 2 处 `exported="true"` 的组件 |
| T11 | 本地磁盘上的 vault / 设置文件 | 磁盘篡改或损坏 | `sqlcipher_vault_store.dart`、`vault_repository.dart`、设置反序列化（D5 重点） |
| T12 | 泄露检查（HIBP）响应 | 远端服务 | `breach_check_service.dart` |

### 3.2 信任边界内部（D3 / D7 的候选区）

- UI → Provider → Repository → Store 的多层业务校验（同一进程，同一信任域）；
- Dart ↔ 本应用自己的 MethodChannel 原生实现（双方都是本应用代码）；
- Rust → Dart 的**返回值**（Rust 侧已校验过的输出）；
- 同一模块中被前序分支完全支配的重复判断。

---

## 四、安全红线白名单（严禁误删的有效防御）

> [!WARNING]
> 以下逻辑属于安全不变量或平台兼容性红线。复查时**只检查实现是否真正有效、是否能被绕过**，不能判为“冗余”而建议删除。**白名单条目可以产出 `FIX` 类发现**（意图正确但实现无效），处置动作只能是 `FIX` 或 `KEEP_WITH_COMMENT`。若某条红线在代码中**不存在**，记入“缺失防御清单”。

1. **密码学与 Fail-Closed**
   - `KdfParams.validate()` 对算法、内存、迭代次数、并行度、输出长度、盐长度的边界校验；
   - AEAD 的 AAD 对容器头、DEK、附件分块的绑定校验；
   - X25519 全零公钥和弱公钥拒绝；
   - `zeroize` / `mlock` / `VirtualLock` 对敏感缓冲区的覆写和内存锁定；
   - 主密码、MAC 等秘密数据的**常量时间比较**；
   - `BootSessionService` 在未知平台或异常状态下 **Fail-Closed**（宁可强制输入主密码，也不静默放行快捷解锁）；
   - 导出前的主密码二次校验（`verifyMasterPassword`），以及写盘前对解锁态的再次确认（防止与后台自动锁定竞态）；
   - Rust FFI 入口的空指针、长度、参数范围检查（T8）。
2. **存储与数据完整性**
   - SQLCipher 的 `PRAGMA key` 和 cipher 参数设置；数据库 schema 版本检查与迁移；
   - 原子写入（临时文件 + rename）和写前备份；
   - 导入/恢复时的路径穿越（Zip Slip）、文件大小、解压炸弹限制；
   - HLC 时钟偏移上限，以及合并时对远端非法 HLC 的拒绝。
3. **IPC 与域名匹配**
   - 多级公共后缀拦截（`co.uk`、`com.cn`、`github.io` 等）和跨 IP 匹配拦截（`BrowserIpcServer.extractHosts`）；
   - `content.js` → `background.js` 的 RPC 防越权校验，`sender.tab` / `sender.id` 校验；
   - NMH 帧长度上限（4 字节长度前缀）；Named Pipe 的安全描述符和客户端 SID 校验；
   - NMH 与 Named Pipe 析构时的防死锁守卫；
   - WebDAV 的 TLS 校验和远端路径拼接校验。
4. **会话与剪贴板**
   - 剪贴板自动清除计时；自动锁定计时；锁定时清理内存中的敏感状态和导航栈。
5. **Win32 Runner 与桌面 UX**
   - `windows/runner/` 在 `/W4 /WX`、`_HAS_EXCEPTIONS=0`（CP936 下纯 ASCII + `\uXXXX`）约束下的 Win32 API 返回值和句柄空检查；
   - 不在 `FlutterWindow::OnCreate()` 中硬编码 `WDA_EXCLUDEFROMCAPTURE`；
   - 单实例互斥锁 `Local\VaultPass_SingleInstance_Mutex_v1`；
   - 主窗口几何（`normal_placement_`）与悬浮助手几何（`assistant_rect_`）严格解耦；
   - 主密码输入框的 `EnglishImeGuard`（`imm32.lib` 输入法状态 push/pop）。
6. **移动端与浏览器扩展**
   - Android `FLAG_SECURE`、`android:allowBackup="false"`、`HardwareKeystoreManager` 的硬件降级边界检测；
   - Android Autofill 的包名 / `webDomain` 防钓鱼校验；普通 / 保存 / 归属 `PendingIntent` 保持 `FLAG_IMMUTABLE`，而 Autofill `setAuthentication` 使用的显式 `PendingIntent`（`sender` / `totpSender`）在 Android 12+ 必须保留 `FLAG_MUTABLE` 以供系统框架回填 `EXTRA_AUTHENTICATION_RESULT`；
   - `FILL_ACTIVE_TAB` 通过 `chrome.scripting.executeScript(..., allFrames: true)` 按需幂等注入 `content.js`；
   - 扩展的 **`isFirefox` 跨浏览器分支**（有 `manifest.firefox.json`，不是死代码）。
7. **Flutter 生命周期**
   - 在 `await` 之后、使用 `BuildContext` 或 `setState` 之前的 `mounted` 检查（`use_build_context_synchronously` 要求的）。

---

## 五、Stage 0：基线冻结（前置条件）

> [!CAUTION]
> 编写本计划时，工作区有 **38 个已修改文件**（约 +3,258 / −1,750 行，包括 `lib/`、`windows/runner/`、`pubspec.yaml`、`packaging/`），以及多个未跟踪文件（`lib/l10n/`、`lib/core/utils/text_encoding_repair.dart`、新增的测试文件等）。在这样的工作区上审计，报告里的行号会随后续提交漂移，Stage 5 也无法干净回滚。

1. 由用户决定：先提交当前改动（建议），或以 stash 后的 `HEAD` 为准。
2. 记录 `git rev-parse HEAD` 作为**审计基线 commit**，写入报告头部；报告中所有 `路径:行号` 都以该 commit 为准。
3. 确认 `git status --short` 为空（`docs/audit/` 与 `docs/DEFENSIVE_CODE_AUDIT_REPORT.md` 审计产物除外）。

---

## 六、无效防御判定标准

### 6.1 八类判定标准（D1–D8）

| 类别 | 名称 | 判定特征 | 潜在危害 |
| :---: | --- | --- | --- |
| **D1** | **静默吞异常** | 见 6.2 的分档；包括 Future 和 Stream 层面的吞错（`catchError((_){})`、`onError:` 空实现、`unawaited` 后不处理失败、`listen` 未传 `onError`），Rust 的 `let _ =` / `.ok();`，JS 中只有 `console.*` 就继续执行 | 掩盖 Bug、权限拒绝、磁盘或加密异常、MethodChannel 方法名或参数漂移 |
| **D2** | **不可达 / 死守卫** | 强依赖 `dart:io`/`dart:ffi` 的模块判断 `kIsWeb`；类型系统已保证非空却仍用 `?.`/`!= null`；低于 `minSdk = 26` 的 `SDK_INT` 判断；低于部署目标的 `#available`；被前序分支完全支配的 `if` | 增加认知负担，制造测试盲区，误导开发者以为存在这条路径 |
| **D3** | **跨层重复校验**（仅限信任边界内部） | 同一业务约束（`vaultId`、解锁态、密码长度、URL 格式）在 UI → Provider → Repository → Store 多层重复检查，甚至各层口径不一致 | 规则分裂、改一处漏三处、出现不可达的错误分支 |
| **D4** | **安慰剂防御** | 表面有保护，实际挡不住风险：对已拷贝的不可变 `String` 或临时切片清零；保护标志在下一行被覆盖；兜底默认值反而破坏 Fail-Closed | 制造虚假安全感，比没有防御更危险 |
| **D5** | **过宽兜底掩盖数据损坏** | `fromJson`、反序列化、配置读取对关键字段（`id`、`vaultId`、`wrappedDek`、`hlc` 等）静默回退为 `''`、`0`、`DateTime.now()`，然后继续参与业务和同步 | 损坏数据混入本地库，并经同步污染其他设备 |
| **D6** | **冗余生命周期 / 状态补丁** | 同一调用链里叠加 `mounted`（前面并没有 `await`）、重复的 `isBusy`、重复的锁态检查或兜底定时器，用来掩盖异步状态机竞态 | 状态流转不可预测，真正的生命周期 Bug 被掩盖 |
| **D7** | **跨语言边界冗余守卫**（仅限信任边界内部） | Dart / Rust / C++ / Kotlin / JS 之间，对**本应用自己一侧已经校验过**的数据重复防御；或在 C++ / JS 边界吞掉句柄错误、消息错误 | 降低原生与 IPC 边界的可观测性，可能伴随句柄泄漏或静默失灵 |
| **D8** | **静默安全降级 / 过时兼容层** | Native 加密失败后**不提示**就回退纯 Dart；TPM 不可用时回退软件密钥；StrongBox 回退 TEE；快捷解锁回退；数据格式支持矩阵以外的旧格式分支 | 用户不知道安全等级已经下降；旧路径无人测试、逐渐腐化 |

### 6.2 D1 分档规则

| 档位 | 形态 | 默认危害 |
| --- | --- | --- |
| D1-a | 裸 `catch`（不带 `on`），块为空，或只有 `return null/false/[]/{}` | **High**：编程错误和运行时故障都被掩盖 |
| D1-b | 裸 `catch` 后有降级逻辑，但没有任何用户提示或状态记录 | Medium |
| D1-c | `on PlatformException` / `MissingPluginException` / `FileSystemException` 等具体异常后降级 | 通常合理，只需确认降级 Fail-Closed、有提示 → 多数为 `KEEP_WITH_COMMENT` |
| D1-d | `on FormatException` 等解析异常后返回默认值 | 判断是否构成 D5 |

> **平台桥接补充细则**：对于 `platform_bridge.dart` 等平台通道封装中本意是捕获 `MissingPluginException` / `PlatformException` 做“平台不可用优雅降级”的裸 `catch (_) { return false/null; }`，处置动作应为**收窄 `on` 异常类型 + 写入诊断门面**，避免盲目向用户弹出干扰性错误提示。

### 6.3 统一扫描口径（保证数字可复现）

- **空 `catch`**：块内除空白和注释外没有任何语句。
- **近似空 `catch`**：块内只有一条 `return <字面量>` 或给默认值赋值。
- **裸 `catch`**：`catch (` 前面没有 `on <Type>`。
- 扫描脚本固化到 `docs/audit/scan_defensive_patterns.ps1`，正则定义写在脚本注释里。输出 CSV（文件、行号、模式、代码片段）作为报告附件。

### 6.4 归类规则

- 每条发现只有**一个主类别**，可以带若干**副标签**。主类别按危害取最高：D4 / D8 > D5 > D1 > D7 > D3 > D6 > D2。
- 示例：`fromJson` 里 `catch (_) { return Item(id: '') }`，主类别 D5，副标签 D1-a。

---

## 七、分阶段执行流程

```mermaid
flowchart TD
    S0["Stage 0: 基线冻结<br/>(提交/记录 commit)"] --> S1["Stage 1: 自动化扫描与线索采集"]
    S1 --> S2A["Stage 2A: 8 个批次逐文件审阅"]
    S1 --> S2B["Stage 2B: 5 条关键链路端到端追踪"]
    S2A --> S3["Stage 3: 因果证明 + 信任边界/白名单核验"]
    S2B --> S3
    S3 --> S4["Stage 4: 输出分级审计报告"]
    S4 --> Gate{"人工审阅<br/>批准清理项 + 确认前置决策"}
    Gate -->|"批准指定项"| S5["Stage 5: 分批清理 + 全栈回归"]
    Gate -->|"仅留档"| End["审计结束"]
```

### 7.1 Stage 1：自动化扫描与线索采集（只读）

在 Windows PowerShell 5.1 中配置工具链（不使用 `&&`）：

```powershell
$env:JAVA_HOME = 'E:\DevTools\jdk-17'
$env:ANDROID_HOME = 'E:\DevTools\android-sdk'
$env:ANDROID_SDK_ROOT = 'E:\DevTools\android-sdk'
$env:RUSTUP_HOME = 'E:\DevTools\rust\rustup'
$env:CARGO_HOME = 'E:\DevTools\rust\cargo'
$env:PATH = "E:\DevTools\flutter\bin;E:\DevTools\jdk-17\bin;E:\DevTools\android-sdk\platform-tools;$env:CARGO_HOME\bin;$env:PATH"

# 0. 基线确认
git rev-parse HEAD
git status --short

# 1. Dart 基线分析（按现有规则）
flutter analyze

# 2. Dart 加严分析（临时，不提交）
Copy-Item analysis_options.yaml analysis_options.yaml.audit-bak
# 在 linter.rules 下临时追加：
#   avoid_catches_without_on_clauses, avoid_catching_errors,
#   unawaited_futures, discarded_futures, unnecessary_null_checks,
#   cancel_subscriptions, close_sinks
flutter analyze > docs\audit\analyze_strict.txt
Move-Item -Force analysis_options.yaml.audit-bak analysis_options.yaml
git diff --quiet -- analysis_options.yaml
if ($LASTEXITCODE -ne 0) { Write-Error 'analysis_options.yaml 未还原' }

# 3. Rust：常规 clippy + 吞错相关 lint（若本机未安装 clippy，先尝试 rustup component add clippy；离线无法安装时降级为 cargo check + 正则扫描）
rustup component add clippy 2>$null
cargo clippy --manifest-path rust\vaultpass_crypto\Cargo.toml --all-targets -- -W clippy::let_underscore_must_use -W clippy::map_err_ignore -W clippy::unwrap_used -W clippy::expect_used
cargo clippy --manifest-path rust\vaultpass_nmh\Cargo.toml --all-targets -- -W clippy::let_underscore_must_use -W clippy::map_err_ignore -W clippy::unwrap_used -W clippy::expect_used

# 4. Android Lint（可选，构建环境可用时执行；重点关注 ObsoleteSdkInt）
Push-Location android
.\gradlew.bat :app:lintDebug
Pop-Location

# 5. 覆盖率线索：从未执行过的防御分支
flutter test --coverage
# 分析 coverage/lcov.info 后，删除 coverage/ 或确认它已被 .gitignore 忽略

# 6. 模式扫描（第 6.3 节口径）
powershell -ExecutionPolicy Bypass -File docs\audit\scan_defensive_patterns.ps1
```

扫描清单（输出精确坐标）：

| 语言 | 模式 |
| --- | --- |
| Dart | 裸 `catch` / 空 `catch` / 近似空 `catch`、`on X {`、`.catchError(`、`onError:`、`unawaited(`、`.ignore()`、没有 `onError` 的 `.listen(` |
| Dart | `kIsWeb`、`?? ''`、`?? 0`、`?? DateTime.now()`、`tryParse(...) ?? `、`firstWhere(... orElse:` |
| Dart | `.vpx`、`legacy`、`fallback`、`migrat`、`降级`、`兼容` |
| Rust | `let _ =`、`.ok();`、`unwrap_or_default()`、`is_null()` |
| C++ | 忽略返回值的 Win32 调用、`catch` 之外的错误码丢弃（`(void)` 转型、未检查的 `HRESULT` / `BOOL`） |
| Kotlin | `SDK_INT` 判断（对照 `minSdk = 26`）、`catch (e: Exception)` / `Throwable` 后静默返回、`runCatching { }.getOrNull()` |
| JS | 空 `catch`、只有 `console.*` 的 `catch`、未检查 `chrome.runtime.lastError` 的回调、`.catch(() => {})` |

> 覆盖率结果**只是线索，不能当作“不可达”的证明**。没覆盖到的防御分支同时也是 Stage 5 需要补测试的清单。

### 7.2 Stage 2A：8 个批次逐文件审阅

审阅顺序为“核心安全与数据层 → 跨端通信层 → 表现层”。跳过自动生成的 `lib/l10n/app_localizations*.dart` 和 `test/`（但 `test/` 可以作为证据来源）。报告须附**文件 × 审阅状态覆盖矩阵**，用来核验 100% 覆盖。

#### Batch A：加密核心、持久化存储与启动认证（最高优先级）
- `lib/core/crypto/vault_crypto.dart`（643 行）
- `lib/core/crypto/native_crypto.dart`（510 行，4 处空 `catch`）
- `rust/vaultpass_crypto/src/lib.rs`（714 行）
- `lib/core/storage/vault_repository.dart`（1,115 行，15 处 `catch`，10 处 `kIsWeb`）
- `lib/core/storage/sqlcipher_vault_store.dart`（388 行，5 处 `catch`）
- `lib/core/storage/attachment_store.dart`（642 行，9 处 `catch`，其中 4 处空）
- `lib/core/security/boot_session_service.dart`（178 行）

**审查重点**：
1. `NativeCrypto` 加载失败或回退纯 Dart 时，是否吞掉了 ABI 错配或内存错误？回退时是否提示用户（D8）？
2. `sqlcipher_vault_store.dart` 与旧 `.vpx` 存储路径之间的兼容分支，是否都在数据格式支持矩阵内（D8，第九章）？
3. `attachment_store.dart` 的空 `catch` 是否掩盖了加密分块写入失败、临时文件清理失败或磁盘权限错误？
4. `zeroize` 是否只清理了拷贝而没有清理源缓冲区（D4）？
5. `lib.rs` 的 FFI 入口检查属于 T8 信任边界，只核验其有效性；`extern "C"` 中的 panic 会 abort，确认这种行为可以接受即可，**不要为此新增 `catch_unwind`**。

#### Batch B：同步引擎、导入导出与数据模型
- `lib/core/sync/webdav_sync_service.dart`（1,376 行）
- `lib/core/sync/hlc.dart`（159 行）、`lib/core/sync/hlc_merge.dart`（312 行）
- `lib/core/import_export/backup_service.dart`（2,473 行）
- `lib/core/models/vault_models.dart`（953 行）、`lib/core/models/login_templates.dart`（757 行）
- `lib/core/utils/text_encoding_repair.dart`（110 行）、`lib/core/utils/chinese_sort.dart`（943 行）

**审查重点**：
1. `fromJson` 对必填字段（`id`、`vaultId`、`hlc`、`wrappedDek`）使用 `?? ''` / `?? DateTime.now()`，是否掩盖了数据损坏（D5）？
2. WebDAV 同步和 HLC 合并对远端数据（T5）的校验是否完整？是否有吞掉 HTTP / XML 异常的 `catch`？
3. `backup_service.dart` 的多格式嗅探中，是否有被前序分支遮蔽的死分支？旧格式分支是否在支持矩阵内？
4. 导入路径（T6）是否有路径穿越和大小限制？缺失的记入“缺失防御清单”。

#### Batch C：全局状态机、安全工具与 TOTP
- `lib/state/app_providers.dart`（2,526 行，26 处 `catch`，其中 8 处空）
- `lib/main.dart`（249 行）、`lib/core/app_info.dart`（6 行）
- `lib/core/security/password_audit.dart`（328 行）、`password_generator.dart`（407 行）、`breach_check_service.dart`（124 行）、`eff_wordlist.dart`（493 行）
- `lib/core/totp/totp_service.dart`（411 行）、`lib/core/totp/qr_image_decoder.dart`（68 行）

**审查重点**：
1. `VaultSessionNotifier` / `SettingsNotifier` 的 26 处 `catch` 是否吞掉了持久化、WebDAV 同步或剪贴板清除的异常？
2. 解锁态、当前保险库的检查是否与 Repository / UI 重复（D3）？
3. 锁屏清栈、自动锁定、剪贴板倒计时之间，是否有相互冲突或冗余的补丁（D6）？
4. `otpauth://` 解析（T7）对 `digits` / `period` / `algorithm` 的边界校验是否有效？

#### Batch D：Dart 平台桥与 IPC
- `lib/core/platform/platform_bridge.dart`（605 行，**32 处 `catch`，其中 19 处空，是全库密度最高的文件**）
- `lib/core/platform/windows_clipboard.dart`（230 行）、`windows_idle_monitor.dart`（56 行）、`clipboard_image_reader.dart`（105 行）
- `lib/core/ipc/browser_ipc_protocol.dart`（1,025 行）、`browser_extension_registrar.dart`（178 行）

**审查重点**：
1. 逐条区分 `platform_bridge.dart` 的 19 处空 `catch`：哪些是预期的平台不可用降级（D1-c），哪些掩盖了 MethodChannel 方法名、参数签名错误或权限失败（D1-a / D1-b）？
2. `kIsWeb` 死守卫（D2）的分布；化简时注意逻辑（`!kIsWeb && X` → `X`，`kIsWeb ? a : b` → `b`）。
3. `BrowserIpcServer` 位于 T1 边界，对报文的校验一律保留；只看边界内部是否有重复。

#### Batch E：Win32 Runner、NMH 与浏览器扩展
- `windows/CMakeLists.txt`（129 行，定义 `/W4 /WX /wd4100`、`_HAS_EXCEPTIONS=0` 及 Rust/扩展构建拷贝）、`windows/runner/CMakeLists.txt`（42 行）及 `windows/runner/*.h`、`*.cpp`（12 个文件；重点 `flutter_window.cpp`、`windows_ipc_pipe.cpp`、`windows_tpm_keystore.cpp`、`main.cpp`）
- `rust/vaultpass_nmh/src/main.rs`（377 行，5 处 `let _ =`）
- `browser_extension/`：`background.js`、`content.js`、`crypto_ipc.js`、`popup.js`、`manifest.json`、`manifest.firefox.json`

**审查重点**：
1. NMH 中 5 处 `let _ =`：丢弃 `write_frame` / `flush` 的错误时，浏览器端能否感知断连？是否会让扩展无限等待（D1 / D7）？
2. `windows_tpm_keystore.cpp` 的错误码处理是否导致静默降级到软件密钥（D8）？
3. Named Pipe（T1）、NMH（T2）、扩展消息（T3）位于边界上的校验一律保留；只审查四端之间**边界内部**的重复校验和吞错。
4. `background.js` 中 3 处空 `catch`，以及未检查 `runtime.lastError` 的回调。
5. 两份 manifest 的权限和 `host_permissions` 是否是最小集；`isFirefox` 分支属于红线，不是死代码。
6. `windows/CMakeLists.txt` 与 `windows/runner/CMakeLists.txt` 中 `/W4 /WX`、`_HAS_EXCEPTIONS=0` 等红线配置是否完整。

#### Batch F：Android、Apple 与 Linux 原生层
- `android/app/src/main/kotlin/com/vaultpass/app/MainActivity.kt`（300 行）
- `android/.../security/HardwareKeystoreManager.kt`（271 行）
- `android/.../autofill/*.kt`（7 个文件）
- `android/app/src/main/AndroidManifest.xml`、`res/xml/autofill_service_config.xml`
- `ios/Runner/*.swift`、`macos/Runner/*.swift`（不含生成的 `GeneratedPluginRegistrant.swift` 和 `RunnerTests`）
- `linux/runner/*`（3 个文件，低优先级）

**审查重点**：
1. 对照 `minSdk = 26`，列出所有恒为真或恒为假的 `SDK_INT` 判断（已知 `VaultPassAutofillService.kt:54`、`:280`）（D2）。
2. `HardwareKeystoreManager` / `AutofillService` 是否吞掉了 Keystore 异常，或者静默返回成功或空值（D1 / D4 / D8）？
3. Autofill 的包名 / `webDomain` 防钓鱼校验（T9）是否有效；与 Dart 侧的域名匹配口径是否一致（D3 / D7）？
4. 2 处 `exported="true"` 组件（T10）对传入 Intent 的校验是否完整。

#### Batch G：UI 与页面层
- `lib/ui/screens/*.dart`（13 个文件；重点 `settings_screen.dart` 2,109 行、`home_shell.dart` 1,358 行、`item_editor_screen.dart` 1,081 行、`unlock_screen.dart` 683 行）
- `lib/ui/widgets/*.dart`（11 个文件；重点 `item_detail_pane.dart` 1,010 行、`sidebar_nav.dart` 711 行、`new_item_picker.dart` 643 行、`floating_assistant_view.dart` 548 行、`import_export_dialogs.dart` 537 行、`english_ime_guard.dart` 57 行）
- `lib/ui/theme/app_theme.dart`、`lib/l10n/app_language.dart`、`lib/l10n/l10n.dart`

**审查重点**：
1. UI 层是否重复校验了 Provider / Repository 已经负责的业务规则（D3）？
2. 保存、导入、导出、扫码、生物识别开关等异步操作，是否有静默 `catch` 而不提示用户（D1）？
3. `mounted` 只有在**前面没有 `await`**、或与同一链路的其他检查重复时才算 D6；`await` 之后的 `mounted` 属于红线。

#### Batch H（可选，默认不执行）：构建脚本、打包与 CI
- `scripts/*.ps1`、`scripts/*.sh`、`packaging/windows/vaultpass.iss`、`.github/workflows/apple-build.yml`
- 重点：`-ErrorAction SilentlyContinue`、`|| true`、没有检查 `$LASTEXITCODE`，这些可能让构建失败时仍静默产出坏的安装包。

### 7.3 Stage 2B：5 条关键链路端到端追踪

跨层（D3）和跨语言（D7）的问题，逐文件审阅很难发现。以下每条链路都要从入口一直追到落盘或响应，画出“每一层做了哪些校验、吞了哪些错误”的表格：

| # | 链路 | 涉及层 |
| --- | --- | --- |
| L1 | 启动 → 解锁（主密码 / 快捷解锁 / TPM / Keystore）→ 自动锁定 → 清理内存 | `main.dart` → `boot_session_service` → `app_providers` → `vault_repository` → `native_crypto` / `lib.rs` → `windows_tpm_keystore.cpp` / `HardwareKeystoreManager.kt` |
| L2 | 网页表单 → 返回凭据 | `content.js` → `background.js` → `crypto_ipc.js` → NMH → Named Pipe → `browser_ipc_protocol.dart` → `vault_repository` |
| L3 | Android 系统 Autofill | `AssistStructureParser` → `VaultPassAutofillService` → `AutofillAuthActivity` → `MainActivity` / MethodChannel → Dart |
| L4 | WebDAV 同步 | `webdav_sync_service` → `vault_crypto`（解密）→ `hlc_merge` → `sqlcipher_vault_store` → 推送 |
| L5 | 导入 / 导出 / 备份恢复（含附件） | `import_export_dialogs` / `webdav_restore_dialog` → `backup_service` → `attachment_store` → `vault_repository` |

### 7.4 Stage 3：因果证明与核验

每条发现在进入报告前，必须通过以下检查：

1. **证据类型**至少满足一项：类型系统保证 / 支配条件（前序分支）/ 调用图（无调用方）/ 平台常量（`minSdk`、部署目标、无 `web/` 目标）/ 现有测试 / 可描述的具体故障场景（触发条件 → 现状表现 → 用户可见后果）。
2. **信任边界核验**：该位置是否在第三章 T1–T12 的入口上？是的话，不能判为 D3 / D7。
3. **白名单核验**：是否触及第四章的红线？是的话，只能 `FIX` 或 `KEEP_WITH_COMMENT`。
4. **兼容性核验**：是否属于旧数据格式分支？是的话，按第九章支持矩阵判断。
5. 静态阅读无法证明的，标记为 `NEEDS_RUNTIME_VERIFICATION`，不进入清理批次。

---

## 八、Stage 4：报告格式

### 8.1 三轴评级

| 维度 | 等级定义 |
| --- | --- |
| **当前危害** | **High**：掩盖数据损坏、破坏 Fail-Closed、静默安全降级、掩盖安全校验失败 · **Medium**：掩盖功能故障，用户不知道操作失败 · **Low**：只增加认知负担或死代码（如 `kIsWeb`） |
| **移除风险** | **High**：涉及加密、存储格式、同步、跨语言协议 · **Medium**：涉及状态机、生命周期、平台通道 · **Low**：局部、纯死代码、有测试覆盖 |
| **置信度** | **Confirmed**：有类型、调用图、平台常量或测试证明 · **Likely**：代码阅读能推出，但依赖运行时行为 · **Suspected**：需要运行验证 |

清理路线图按“危害高 × 移除风险低 × 置信度 Confirmed”排序。

### 8.2 单条发现的字段

```markdown
- **ID**: `DEF-XXX`
- **位置**: `相对路径:行号范围`（以基线 commit 为准）
- **主类别 / 副标签**: `D5` / `D1-a`
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: `内部` 或 `T1–T12`
- **涉及红线**: 无 / 第四章第 N 条
- **现状代码摘要**:
- **证据类型**: 类型系统 / 支配条件 / 调用图 / 平台常量 / 测试 / 故障场景
- **无效或有害的因果证明**: （触发条件 → 现状表现 → 后果；或为何不可达、为何重复）
- **处置动作**:
  - `REMOVE`：纯死代码或无意义的重复，可直接删除（不得用于边界校验和红线条目）
  - `EXPLICIT_ERROR`：静默吞错改为显式传播、状态提示或诊断记录（依赖第九章 9.1 的策略）
  - `CONSOLIDATE`：多处重复校验收敛到单一信任边界
  - `FIX`：防御意图正确但实现无效，需要修复（D4 / D8 和红线条目的主要动作）
  - `KEEP_WITH_COMMENT`：核实确有必要，保留并补注释说明为什么需要
  - `NEEDS_RUNTIME_VERIFICATION`：静态无法证明，留档，不进入清理
- **Stage 5 所需测试**: （刻画测试 / 故障注入项 / 旧数据 fixture）
```

### 8.3 报告章节

1. **基线信息**：基线 commit、工具版本、扫描脚本版本。
2. **全局统计摘要**：按模块 × D1–D8 × 三轴评级统计。
3. **高危优先清单**：优先列出掩盖真实 Bug、破坏 Fail-Closed、静默安全降级的条目。
4. **全量发现明细**：按 Batch A–G 归档。
5. **链路追踪表**：L1–L5，每层的校验和吞错情况。
6. **已验证有效、予以保留的防线清单**：防止后续误删。
7. **缺失防御清单**（不在本次清理范围内，供后续单独立项）。
8. **`NEEDS_RUNTIME_VERIFICATION` 清单**。
9. **文件覆盖矩阵**。
10. **分批清理路线图**（见 9.3）。
11. **附件**：扫描 CSV、加严 lint 输出、覆盖率未命中的防御分支列表。

---

## 九、Stage 5：审批后的清理与回归

### 9.1 前置决策（Stage 5 开始前必须确认）

1. **错误可观测性策略**：目前全库几乎没有日志，`EXPLICIT_ERROR` 必须先有落点。
   - 分级：用户可见提示（SnackBar / 状态字段）/ 仅开发构建可见的诊断 / 静默但计数。
   - **脱敏规则**：主密码、DEK/KEK、条目字段值、TOTP secret、完整 URL、剪贴板内容，永远不进入日志或错误消息；只记录错误类型、模块、操作名。
   - Release 构建：建议只保留**内存环形缓冲**（不落盘），由用户在设置里手动导出。
   - 建议引入一个最小的诊断门面（例如 `AppDiagnostics.report(op, error)`），所有 `EXPLICIT_ERROR` 统一走它。
2. **数据格式支持矩阵**：已拍板仅保证 **`>= v2.0.0`** 版本的 vault、备份文件和 WebDAV 同步数据兼容性。`>= v2.0.0` 矩阵内的兼容分支一律 `KEEP_WITH_COMMENT`；仅面向 `v1.x` 的历史兼容分支列为 D8 候选，供 Stage 5 R5 审阅，删除前须确保已有迁移说明或 fixture 测试。

### 9.2 每个清理项的执行步骤

1. **先写刻画测试**（characterization test），锁住被修改路径现在的行为，包括边缘路径；
2. 修改代码；
3. 按 9.4 执行验证；
4. **每个发现（或每个很小的同类批次）单独提交**，提交信息引用 `DEF-XXX`，可以单独 revert；
5. 涉及第四章红线区域、信任边界或 D8 的改动，需要**二次审阅**。

### 9.3 清理批次顺序

| 批次 | 内容 | 依赖 |
| --- | --- | --- |
| R1 零风险移除 | `kIsWeb` 死守卫、低于 `minSdk` 的 `SDK_INT` 判断、调用图证明无调用方的死函数 | 无 |
| R2 显式化 | D1 / D5 的 `EXPLICIT_ERROR` | 9.1 第 1 条 |
| R3 修复 | D4 / D8 及红线条目的 `FIX` | 二次审阅 |
| R4 收敛 | D3 / D7 的 `CONSOLIDATE` | 链路追踪表 |
| R5 兼容层 | 支持矩阵以外的旧格式分支 | 9.1 第 2 条 + 旧数据 fixture |

### 9.4 回归验证标准

| 检查项 | 标准 | 何时执行 |
| --- | --- | --- |
| Dart 静态分析 | `flutter analyze` 0 error / 0 warning | 每批 |
| Flutter 测试 | `flutter test` **全部**通过（不写死文件数量） | 每批 |
| 异常路径测试 | 每个 `EXPLICIT_ERROR` / `FIX` 至少一个异常路径单测 | 每项 |
| 故障注入 | 按改动范围覆盖：`MissingPluginException`、`PlatformException`、`FileSystemException`（权限 / 磁盘满）、损坏的 JSON / 密文 / HLC、WebDAV 401 / 412 / 5xx / 超时、TPM 不可用、Keystore 密钥失效 | 涉及相应模块时 |
| 兼容性 | 用旧版本 vault / 备份 / 同步数据 fixture 打开、合并 | 涉及存储、同步、导入时 |
| Rust | 两个 crate 都通过 `cargo test` 和 `cargo clippy --all-targets`（未安装 clippy 时需补装或至少 `cargo check`） | 改动 `rust/` 时 |
| Windows 原生 | `flutter build windows` 通过（真正验证 `/W4 /WX`、`_HAS_EXCEPTIONS=0`），`.h`/`.cpp` 保持纯 ASCII；自动化运行 `vaultpass.exe` 后确保 `REMAINING_VAULTPASS_COUNT=0` | 改动 `windows/runner/` 时 |
| Android | `flutter build apk --debug` + `gradlew :app:lintDebug` 通过 | 改动 `android/` 时 |
| 浏览器扩展 | `node --check <文件路径>` 语法检查；内联的 Node 探针通过 stdin 管道送入（`$script \| node`），避免 Windows 引号剥离 | 改动 `browser_extension/` 时 |
| 人工冒烟 | 主密码 / 快捷解锁、Chrome 与 Firefox 自动填充（含跨域 iframe）、Android Autofill、WebDAV 同步、导入导出、托盘 / 热键 / 悬浮助手 / `Esc` 隐藏、自动锁定与剪贴板清除 | 每个 R 批次结束时 |
| 版本纪律 | 不升级版本号、不打安装包 | 全程 |

---

## 十、已确认的执行口径（原开放问题）

| # | 问题 | 已确认决定 |
| --- | --- | --- |
| Q1 | 是否采用“只读报告 → 人工勾选 → 再清理”的两阶段门禁？ | **已确认：是** |
| Q2 | 是否跳过生成的 `lib/l10n/app_localizations*.dart` 和 `test/`？ | **已确认：是**（`test/` 仍可作为证据来源） |
| Q3 | 是否把 31 处 `kIsWeb` 判为 D2 并列入 R1？是否保留 `Platform.isIOS/isMacOS/isLinux` 适配分支？ | **已确认：是 / 是** |
| Q4 | 基线如何冻结：先提交当前 38 个已修改文件和未跟踪文件，还是以 stash 后的 `HEAD` 为准？ | **已确认：Stage 0 先提交全部现有改动再执行复查** |
| Q5 | 错误可观测性策略（9.1 第 1 条）：Release 版本是否保留脱敏诊断？存在哪里？ | **已确认：只用内存环形缓冲，手动导出** |
| Q6 | 数据格式支持矩阵（9.1 第 2 条）：最低支持读取哪个版本？ | **已确认：仅保证 `>= v2.0.0` 版本数据格式兼容**（`v1.x` 专属兼容分支可标为 D8 候选供 R5 评审） |
| Q7 | `linux/runner` 是否纳入范围？ | **已确认：纳入 Batch F，低优先级** |
| Q8 | 构建脚本、打包、CI（Batch H）是否纳入范围？ | **已确认：不纳入**，如需可单独立项 |
| Q9 | Stage 1 是否允许临时修改 `analysis_options.yaml`（不提交、跑完还原）？ | **已确认：允许** |

---

## 附录 A：v2 相对 v1 的修订记录

| 章节 | 修订内容 | 原因 |
| --- | --- | --- |
| 一 | 补充 Linux runner、两份扩展 manifest、`AndroidManifest.xml`、Windows `CMakeLists.txt`、`minSdk = 26`；补充裸 `catch`、`let _ =`、Future 层吞错、日志设施、兼容层等统计 | 核对仓库后发现 v1 有覆盖缺口，扫描模式也不全 |
| 二 | 明确只读阶段允许的例外；新增“缺失防御单独记录”和版本纪律 | 避免执行时边界不清 |
| 三（新增） | 信任边界地图 T1–T12；规定 D3/D7 只适用于边界内部 | v1 中 D7 “协议已保证”的写法可能导致删掉安全校验 |
| 四 | 白名单补充约 10 项（常量时间比较、迁移、原子写、Zip Slip、帧长度、`sender` 校验、`isFirefox`、Autofill 防钓鱼、FFI 入口检查、`await` 后的 `mounted`）；白名单条目可以产出 `FIX` | v1 有遗漏，且对白名单条目只能豁免、不能修复 |
| 五（新增） | Stage 0 基线冻结 | 工作区有 38 个未提交的修改文件 |
| 六 | 新增 D8；D1 分档；统一扫描口径；归类规则 | 分类有重叠，“空 catch”等数字无法复现 |
| 七 | Stage 1 加严 lint、clippy 吞错 lint、Android `ObsoleteSdkInt`、覆盖率线索；补 `app_info.dart`；Batch D 拆成 D（Dart）和 E（Win32 / NMH / 扩展）；新增 Batch H（可选）和 Stage 2B 链路追踪；新增 Stage 3 核验清单 | 只做逐文件审阅发现不了跨层问题，v1 的 Batch D 过大 |
| 八 | 三轴评级；新增 `FIX`、`NEEDS_RUNTIME_VERIFICATION`；报告新增链路表、缺失防御、覆盖矩阵 | v1 的严重度没有定义，处置动作覆盖不了 D4 |
| 九 | 新增前置决策（可观测性策略、支持矩阵）；先写刻画测试；单项提交可 revert；R1–R5 批次；故障注入、兼容 fixture、平台构建、人工冒烟 | v1 的 `EXPLICIT_ERROR` 没有落点，验证项兜不住边缘回归 |
| 十 | 开放问题从 3 个扩展到 9 个 | 补齐需要用户拍板的事项 |

## 附录 B：交叉评审提示（供其他模型复查本计划时使用，执行者可忽略）

1. 第三章的信任边界 T1–T12 是否有遗漏的不可信入口？
2. 第四章白名单是否有遗漏，或者是否有条目过宽、会掩盖安慰剂实现？
3. D1–D8 与第 6.4 节的归类规则，是否足以让不同审阅者得出一致的分类？
4. Batch A–H 加上链路 L1–L5，是否覆盖了全部关键运行路径？
5. 第九章的验证项，能否兜住“删掉看似冗余的守卫后在边缘场景回归”的风险？
