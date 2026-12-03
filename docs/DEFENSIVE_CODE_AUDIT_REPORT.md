# VaultPass 无效防御性代码逻辑专项审计报告

> **状态**：Stage 0–4 只读审计已完成（**尚未执行 Stage 5 清理代码修改**）  
> **审计基线**：Commit `44637a7c6d5f73d5ed6111b9bbc943acdee9847b`（`v2.2.1+10`）  
> **审计依据**：[`docs/DEFENSIVE_CODE_AUDIT_PLAN.md`](DEFENSIVE_CODE_AUDIT_PLAN.md)（v2.1 已确认口径：Q1–Q9，含 Q6 仅保证 `>= v2.0.0` 数据格式兼容）

---

## 一、基线信息

| 项目 | 实测基线 |
| --- | --- |
| **Git 基线 Commit** | `44637a7c6d5f73d5ed6111b9bbc943acdee9847b` |
| **Flutter / Dart 工具链** | `Flutter 3.50.1`（channel stable，`2026-11-18`） |
| **Rust 工具链** | `rustc 1.100.1 (20ddd0171 2026-11-25)`；本机离线未安装 `clippy`，降级执行 `cargo check --all-targets --offline`（双 crate 均 0 错误） |
| **Dart 基线静态分析** | `flutter analyze`：43 条 `deprecated_member_use`（`material.dart` 迁移信息，0 error） |
| **Dart 临时加严扫描** | 临时追加 7 条 lint 后执行 `flutter analyze`（随后已恢复 `analysis_options.yaml` 并经 `git diff --quiet` 校验）：命中 `avoid_catches_without_on_clauses` **125**、`discarded_futures` **59**、`deprecated_member_use` **43**、`unawaited_futures` **6**、`unnecessary_null_checks` **1** |
| **Flutter 测试与覆盖率** | `flutter test --coverage`：**116 / 116** 全部通过；与扫描线索交叉比对出 **93 处**未测试覆盖的 Dart 防御模式线索（`coverage/` 已清理） |
| **Android Lint（非阻塞可选项）** | `./gradlew.bat :app:lintDebug --offline` 在 `:mobile_scanner:generateDebugUnitTestLintModel` 阶段因 Windows 跨盘符根路径冲突（工程 `E:\` vs Pub 缓存 `C:\`）退出码 1 |
| **模式扫描脚本与产物** | `docs/audit/scan_defensive_patterns.ps1` → `docs/audit/defensive_patterns.csv`（共 **623** 条命中） |

---

## 二、全局统计摘要

### 2.1 按模块 × 主类别（D1–D8）分布

本次共完成 **97** 个生产源码/配置/清单文件的 100% 审阅（含 Batch A–G，已按 Q2 跳过生成的 `app_localizations*.dart` 与 `test/`，按 Q8 跳过 Batch H），共识别 **80** 条发现（`DEF-001` ~ `DEF-080`）：

| 批次 / 模块 | 审阅文件数 | D1 | D2 | D3 | D4 | D5 | D6 | D7 | D8 | 小计 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **Batch A**：加密核心、存储与启动认证 | 7 | 5 | 3 | 0 | 1 | 3 | 0 | 0 | 4 | **16** |
| **Batch B**：同步、导入导出与数据模型 | 8 | 5 | 2 | 1 | 1 | 4 | 0 | 0 | 1 | **14** |
| **Batch C**：全局状态机、安全工具与 TOTP | 9 | 6 | 0 | 1 | 0 | 1 | 0 | 0 | 1 | **9** |
| **Batch D**：Dart 平台桥与 IPC | 6 | 9 | 1 | 0 | 0 | 1 | 0 | 0 | 0 | **11** |
| **Batch E**：Win32 Runner、NMH 与浏览器扩展 | 21 | 12 | 0 | 0 | 1 | 0 | 0 | 0 | 2 | **15** |
| **Batch F**：Android / Apple / Linux 原生层 | 19 | 4 | 1 | 0 | 1 | 0 | 0 | 1 | 1 | **8** |
| **Batch G**：UI 页面、组件、主题与 L10n | 27 | 3 | 1 | 1 | 0 | 0 | 2 | 0 | 0 | **7** |
| **合计** | **97** *(注)* | **44** | **8** | **3** | **4** | **10** | **2** | **1** | **8** | **80** |

> *注*：15（Batch A+B）+ 15（Batch C+D）+ 21（Batch E）+ 46（Batch F+G）= **97** 个独立生产文件，100% 审阅覆盖（见第九章）。

### 2.2 按三轴评级与处置动作分布

| 维度 | 分档统计（合计均 = 80） |
| --- | --- |
| **当前危害** | `High`: **16** · `Medium`: **29** · `Low`: **35** |
| **移除风险** | `High`: **9** · `Medium`: **18** · `Low`: **53** |
| **置信度** | `Confirmed`: **75** · `Likely`: **4** · `Suspected`: **1** |
| **处置动作** | `EXPLICIT_ERROR`: **40** · `FIX`: **14** · `REMOVE`: **14**（R1 占 11，R5 占 3）· `KEEP_WITH_COMMENT`: **8** · `CONSOLIDATE`: **3** · `NEEDS_RUNTIME_VERIFICATION`: **1** |

---

## 三、高危优先清单（Top Findings）

按“**当前危害 High × 移除风险低/中 × Confirmed**”优先排序，重点聚焦破坏 Fail-Closed、掩盖数据损坏与安全静默降级的条目：

| 排序 | ID | 位置 | 类别 | 三轴评级 (危害/风险/置信) | 核心风险摘要 | 处置 |
| :---: | --- | --- | :---: | :---: | --- | :---: |
| 1 | `DEF-052` | `browser_extension/background.js:236-240` | `D1-a` | `High / Low / Confirmed` | `port.onMessage` 吞掉握手/解密异常，导致 `connectWaiters`/`pairConfirmWaiters` 永久挂起或 RPC 15 秒误报超时 | `FIX` |
| 2 | `DEF-053` | `browser_extension/background.js:44, 68`、`popup.js:43` | `D1-a` | `High / Low / Confirmed` | `storageGet`/`tabsQuery` 漏检 `chrome.runtime.lastError`；存储读异常会静默返回 `{}` 并覆盖销毁已配对 `clientConfig` | `FIX` |
| 3 | `DEF-006` | `lib/core/storage/vault_repository.dart:371-384` | `D1-a` / `D5` | `High / Medium / Confirmed` | `listVaults()` 裸 `catch (_) => []`，索引读取异常后再新建库将覆盖清空 `vaults_index.json` 导致现有库孤立丢失 | `EXPLICIT_ERROR` |
| 4 | `DEF-011` | `lib/core/storage/sqlcipher_vault_store.dart:169-174` | `D4` | `High / Medium / Confirmed` | `verifyHeaderAadHash` 在 `header_aad_sha256` 缺失/为空时静默放行（Fail-Open），绕过 `.vph` 头部防篡改校验 | `FIX` |
| 5 | `DEF-012` | `lib/core/storage/sqlcipher_vault_store.dart:179-180, 373-419` | `D5` | `High / Medium / Confirmed` | `_rowToItem` 静默把坏 `id` 填 `''`、坏时间戳填 `DateTime.now()`，损坏行可通过同步污染其他端 | `EXPLICIT_ERROR` |
| 6 | `DEF-020` | `lib/core/sync/webdav_sync_service.dart:1351-1353` | `D5` / `D8` | `High / Medium / Confirmed` | `syncVault` 遇 HTTP 200 空响应体跳过解密合并，直接 `PUT` 本地数据覆盖远端保险库 | `EXPLICIT_ERROR` |
| 7 | `DEF-035` | `lib/state/app_providers.dart:201, 987, 1053, 2195-2214, 2495`、`main.dart:81` | `D1-a` | `High / Medium / Confirmed` | `_init()` 无保护致启动异常永久卡在 `loading`；`future.whenComplete` 产生未处理异步拒绝对话报错 | `EXPLICIT_ERROR` |
| 8 | `DEF-040` | `lib/core/platform/platform_bridge.dart:381-399` | `D8` / `D1-b` | `High / Medium / Confirmed` | Android `copySensitive` 通道异常后静默回退到无 `EXTRA_IS_SENSITIVE` 的普通剪贴板，且因跳过 Dart 计时器导致密码永不清除 | `FIX` |
| 9 | `DEF-041` | `lib/core/platform/platform_bridge.dart:148, 156, 378, 408, 423, 469, 671` | `D1-a` | `High / Medium / Confirmed` | 7 处安全/IPC/锁屏清理通道空 `catch (_) {}`（影响 `FLAG_SECURE`、IPC 回包、锁屏清理剪贴板与 Autofill 缓存） | `EXPLICIT_ERROR` |
| 10 | `DEF-072` | `android/.../autofill/AutofillSessionStore.kt:64-124` | `D7` / `D3` | `High / Medium / Confirmed` | 缺少 `github.io`/`vercel.app` 等 19+ 公共后缀且无 IP 拦截；3 字符包名子串匹配可直接下发无认证明文 `Dataset` | `FIX` |
| 11 | `DEF-051` | `windows/runner/windows_tpm_keystore.cpp:237-250, 271-288, 318-321` | `D8` / `D1-b` | `High / High / Confirmed` | TPM `SealWithProvider` 失败后丢弃状态码静默降级为纯软件 CNG (`software_cng`) 且无任何用户提示 | `FIX` |
| 12 | `DEF-001` | `lib/core/crypto/native_crypto.dart:160-259, 291-292` | `D8` / `D1-a` | `High / High / Confirmed` | Rust `vaultpass_crypto` 动态库加载/ABI 错配被吞后静默降级至无 `mlock`/`VirtualLock` 的纯 Dart 路径 | `FIX` |
| 13 | `DEF-004` | `lib/core/crypto/vault_crypto.dart:78-85, 106-110, 178-189` | `D5` / `D8` | `High / High / Confirmed` | `VaultHeader.fromJson` 缺失 `formatVersion` 时静默默认为 `1`，可将 v2 容器头部降级到不认证 KDF 参数的 v1 AAD | `EXPLICIT_ERROR` |
| 14 | `DEF-019` | `lib/core/sync/webdav_sync_service.dart:219-224, 244-249, 279-308` | `D5` | `High / High / Confirmed` | `RemoteSyncManifest.fromJson` 对坏 `updatedAt` 捏造 `DateTime.now()`、缺失 `protocolVersion` 默认 `2`、静默丢弃坏条目 | `EXPLICIT_ERROR` |
| 15 | `DEF-030` | `lib/core/models/vault_models.dart:103-110, 128-135, 170-183, 361-396, 434-443, 520-541` | `D5` | `High / High / Confirmed` | `VaultItem`/`VaultData`/`VaultSummary`/`ItemField` `fromJson` 对必填 ID 与时间戳静默填 `''` / `DateTime.now()`，损坏条目可在 HLC 合并中覆盖正常数据 | `EXPLICIT_ERROR` |
| 16 | `DEF-003` | `lib/core/crypto/vault_crypto.dart:118, 136-139, 459-461, 476, 494` | `D8` | `High / High / Confirmed` | 保留 v1.x 弱 AAD 分支（仅绑定 `vaultId`，不绑定 `kdfParams` 与 `wrappedDek`），超出 Q6 `>= v2.0.0` 支持矩阵 | `REMOVE` (R5) |

---

## 四、全量发现明细（Batch A–G）

### Batch A：加密核心、持久化存储与启动认证（`DEF-001` ~ `DEF-016`）

#### `DEF-001` — NativeCrypto 加载/ABI 失败静默降级至纯 Dart 加密
- **ID**: `DEF-001`
- **位置**: `lib/core/crypto/native_crypto.dart:160-259, 291-292`（联动 `lib/core/crypto/vault_crypto.dart:250-286, 345-359, 381-396`）
- **主类别 / 副标签**: `D8` / `D1-a`
- **当前危害 / 移除风险 / 置信度**: `High` / `High` / `Confirmed`
- **信任边界**: 内部（Dart ↔ 内置 `vaultpass_crypto` FFI 库）
- **涉及红线**: 第四章第 1 条（`zeroize` / `mlock` / `VirtualLock`）
- **现状代码摘要**: `_loadBindings()` 在 `abiFn() != expectedAbiVersion` 时返回 `null`（`:169`）并以裸 `catch (_) { return null; }` 吞错（`:197`）；`_openPlatformLibrary()` 含 5 处裸 `catch`（`:206, 213, 219, 238, 255`）；`deriveKekArgon2id()` 在 `outPtr == nullptr` 时返回 `null`（`:292`），与 `_allocCopy` 抛 `StateError` 不一致；`VaultCrypto` 无提示回退纯 Dart。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 动态库缺失、损坏或 ABI 不匹配时零提示降级到纯 Dart（`vault_crypto.dart:285` 将口令字节解码为不可清零的 `String`，且无 `VirtualLock`/`mlock` 锁页），用户以为运行在原生安全核心上实则已降级。
- **处置动作**: `FIX`（收窄 FFI/文件异常并写入 `AppDiagnostics`，在桌面/移动生产包加载失败时暴露安全降级状态；统一 `outPtr == nullptr` 抛 `StateError`）
- **Stage 5 所需测试**: 模拟 ABI 版本不匹配与 DLL 缺失时的诊断记录与状态上报测试。

#### `DEF-002` — `native_crypto.dart` 中不可达的 `kIsWeb` 守卫
- **ID**: `DEF-002`
- **位置**: `lib/core/crypto/native_crypto.dart:161`
- **主类别 / 副标签**: `D2` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `_loadBindings()` 首行 `if (kIsWeb) return null;`。
- **证据类型**: 平台常量 / 类型系统（文件第 2–3 行已强导入 `dart:ffi` 与 `dart:io`，且无 `web/` 目标）
- **无效或有害的因果证明**: 编译期 `kIsWeb` 恒为 `false`，分支永久不可达。
- **处置动作**: `REMOVE`
- **Stage 5 所需测试**: `flutter test test/vault_crypto_test.dart`。

#### `DEF-003` — 保留 `v1.x` 弱 AAD 容器分支（超出 `>= v2.0.0` 支持矩阵）
- **ID**: `DEF-003`
- **位置**: `lib/core/crypto/vault_crypto.dart:118, 136-139, 459-461, 476, 494`
- **主类别 / 副标签**: `D8` / —
- **当前危害 / 移除风险 / 置信度**: `High` / `High` / `Confirmed`
- **信任边界**: `T5` / `T6` / `T11`
- **涉及红线**: 第四章第 1 条（AEAD AAD 绑定校验）
- **现状代码摘要**: `VaultHeader` 与 `wrapDek`/`unwrapDek` 默认 `formatVersion = 1`，`toAadBytes()` 与 `_dekWrapAadBytes()` 对 `formatVersion <= 1` 仍保留不绑定 `kdfParams` 和 `wrappedDek` 的旧 AAD 格式。
- **证据类型**: 故障场景 / 支持矩阵（Q6）
- **无效或有害的因果证明**: 按 Q6 仅保证 `>= v2.0.0` 兼容（`currentFormatVersion = 2`）；保留 v1 弱 AAD 允许被篡改降级为 `formatVersion: 1` 的容器绕过 KDF 参数认证。
- **处置动作**: `REMOVE`（纳入 Stage 5 R5，须配合迁移说明/测试决定并拒绝 `formatVersion < 2`）
- **Stage 5 所需测试**: v2 `.vpx` 加解密测试及拒绝 `formatVersion: 1` 回归测试。

#### `DEF-004` — `VaultHeader.fromJson` 等缺失字段静默降级为 v1 与 `DateTime.now()`
- **ID**: `DEF-004`
- **位置**: `lib/core/crypto/vault_crypto.dart:78-85, 106-110, 178-189`
- **主类别 / 副标签**: `D5` / `D8`
- **当前危害 / 移除风险 / 置信度**: `High` / `High` / `Confirmed`
- **信任边界**: `T5` / `T6` / `T11`
- **涉及红线**: 第四章第 1 条（AEAD AAD 绑定）
- **现状代码摘要**: `VaultHeader.fromJson` 将缺失的 `formatVersion` 静默设为 `1`（`:179`）、`vaultId` 设为 `''`（`:180`）、`updatedAt` 设为 `DateTime.now().toUtc()`（`:186-188`）；`KdfParams.fromJson` 与 `EncryptedBlob.fromJson` 同样以默认值填充缺失字段。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 若外部/损坏头部 JSON 剥离 `formatVersion` 字段，`fromJson` 静默赋值 `1` 使后续 `toAadBytes()` 使用 v1 弱 AAD 验证；坏时间戳则伪造为当前时间。
- **处置动作**: `EXPLICIT_ERROR`（严格校验必填键存在与类型合法，缺失即抛 `VaultDecryptionException`）
- **Stage 5 所需测试**: 构造缺 `formatVersion`/`vaultId`/`updatedAt`/`saltBase64` 的头部 JSON 异常测试。

#### `DEF-005` — `vault_crypto.dart` 裸 `catch` 把内部 `Error` 伪装成 `VaultDecryptionException`
- **ID**: `DEF-005`
- **位置**: `lib/core/crypto/vault_crypto.dart:60, 413, 449, 626, 640, 680`
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: `T5` / `T6` / `T11`（`:626, 640, 680`）与内部（`:413`）
- **涉及红线**: 无
- **现状代码摘要**: 多处 `catch (e)` / `catch (_)` 无差别把 `StateError`（来自 FFI 参数校验）或 `TypeError`/`RangeError` 转译为 `VaultDecryptionException`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 代码缺陷引发的 `StateError` 被吞并提示为“解密失败/数据格式损坏”，且无诊断记录。
- **处置动作**: `EXPLICIT_ERROR`（`:60` 收窄 `on FormatException`；`:626, 640, 680` 收窄 `on FormatException, TypeError` 并写 `AppDiagnostics`）
- **Stage 5 所需测试**: 验证 FFI `StateError` 不被误报为主密码错误，损坏 JSON 仍正常抛 `VaultDecryptionException`。

#### `DEF-006` — `VaultRepository.listVaults()` 吞错返回 `[]` 致后续创建覆盖索引文件
- **ID**: `DEF-006`
- **位置**: `lib/core/storage/vault_repository.dart:371-384`
- **主类别 / 副标签**: `D1`（D1-a） / `D5`
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: `T11`
- **涉及红线**: 无
- **现状代码摘要**: `listVaults()` 使用 `} catch (_) { return []; }`（`:381-383`）并用 `File(v.filePath).existsSync()` 过滤（`:379`）。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: `vaults_index.json` 一旦遇到临时权限/IO 失败或局部损坏，`listVaults()` 返回空列表；上层误判进入引导页并调用 `createVault()`（`:476-477`），随后 `_saveVaultIndex([...existing, summary])` 直接覆盖原索引文件，令既有全部保险库失联。
- **处置动作**: `EXPLICIT_ERROR`（收窄异常类型、写入 `AppDiagnostics` 并显式抛出索引损坏异常，避免覆盖原有索引）
- **Stage 5 所需测试**: 注入损坏的 `vaults_index.json`，断言 `listVaults()` 显式抛错而非返回 `[]`。

#### `DEF-007` — `PinKeyEnvelope` 失败计数归零兜底及安全存储读取空列表/null 吞错
- **ID**: `DEF-007`
- **位置**: `lib/core/storage/vault_repository.dart:41-56, 83-105, 130-142, 229-237`
- **主类别 / 副标签**: `D5` / `D1-a`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: `T11`
- **涉及红线**: 无
- **现状代码摘要**: `PinKeyEnvelope.fromJson` 对 `failedAttempts` 使用 `?? 0`（`:88`）；`HardwareKeyEnvelope.fromJsonString`、`PinKeyEnvelope.fromJsonString`、`listPairedBrowsers()`（`:139`）与 `readWebDavConfig()`（`:234`）均使用裸 `catch (_) { return null / const []; }`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: `failedAttempts` 损坏时静默清零，绕过 5 次 PIN 错误锁定计数；`listPairedBrowsers()` 吞错返回 `[]` 后下一次 `savePairedBrowsers()` 会清空全部已配对浏览器扩展记录。
- **处置动作**: `EXPLICIT_ERROR`（严格校验必填字段，收窄 `on FormatException, TypeError` 并记录 `AppDiagnostics`）
- **Stage 5 所需测试**: 针对上述 4 处 JSON 损坏场景补齐异常路径单测。

#### `DEF-008` — `_readHeaderFile` 裸 `catch` 混淆 IO 与格式错误及 `.bak` 删除吞错
- **ID**: `DEF-008`
- **位置**: `lib/core/storage/vault_repository.dart:348-364, 413-417`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: `T11`（`:361`）/ 内部（`:416`）
- **涉及红线**: 第四章第 2 条（原子写入）
- **现状代码摘要**: `_readHeaderFile` 在 `try` 中执行 `headerFile.readAsString()` 后使用裸 `catch (_)` 统一报错“密钥头格式已损坏”；`_atomicWriteString` 删除 `.bak` 使用空 `catch (_) {}`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 权限不足等 `FileSystemException` 被误报为“格式已损坏”；`.bak` 删除失败无任何诊断轨迹。
- **处置动作**: `EXPLICIT_ERROR`（分离 `FileSystemException` 与 `FormatException`/`TypeError`，`.bak` 清理记录 `AppDiagnostics`）
- **Stage 5 所需测试**: 区分 `.vph` 不可读与 JSON 损坏的错误信息测试。

#### `DEF-009` — `vault_repository.dart` 中 10 处 `useIsolate: !kIsWeb` 死守卫
- **ID**: `DEF-009`
- **位置**: `lib/core/storage/vault_repository.dart:436, 535, 608, 779, 812, 831, 884, 937, 993, 1073`
- **主类别 / 副标签**: `D2` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: 10 处调用/默认参数写成 `useIsolate: !kIsWeb`。
- **证据类型**: 平台常量（文件第 2 行已导入 `dart:io`，`kIsWeb` 恒为 `false`）
- **无效或有害的因果证明**: `!kIsWeb` 恒为 `true`，制造维护噪音。
- **处置动作**: `REMOVE`（统一简化为 `true`）
- **Stage 5 所需测试**: 现有 `VaultRepository` 全套单测。

#### `DEF-010` — `v1.x` 本地 `.vpx` 引擎兼容分支（超出 `>= v2.0.0` 支持矩阵）
- **ID**: `DEF-010`
- **位置**: `lib/core/storage/vault_repository.dart:322-323, 332-334, 494, 513, 594-656, 658-713, 747-752, 767`、`lib/core/models/vault_models.dart:456, 469`
- **主类别 / 副标签**: `D8` / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `High` / `Confirmed`
- **信任边界**: `T11`
- **涉及红线**: 第四章第 2 条（SQLCipher 存储与迁移）
- **现状代码摘要**: 保留 `storageEngine == 'vpx'` 本地运行与 `_unlockAndMigrateLegacyVpx`、`.vpx` 降级写盘分支。
- **证据类型**: 支持矩阵（Q6）/ 调用图
- **无效或有害的因果证明**: v2.x 全部新建与恢复均使用 `'sqlcipher'`，按 Q6 仅保 `>= v2.0.0` 兼容；v1.x `.vpx` 本地引擎分支已超出支持矩阵，且让 `saveItem`/`saveUnlockedVault` 保留未测试的备用写路径（注：`importEncryptedBackup` `.vpx` 导入功能仍属 v2.x 正常能力，保留）。
- **处置动作**: `REMOVE`（纳入 R5 评估并附迁移说明与旧 fixture 测试）
- **Stage 5 所需测试**: R5 移除前后 SQLCipher 与 `.vpx` 备份导入测试。

#### `DEF-011` — `SqlcipherVaultStore.verifyHeaderAadHash` 在缺失哈希时 Fail-Open
- **ID**: `DEF-011`
- **位置**: `lib/core/storage/sqlcipher_vault_store.dart:169-174`
- **主类别 / 副标签**: `D4` / —
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: `T11`
- **涉及红线**: 第四章第 1、2 条（header AAD 防篡改绑定）
- **现状代码摘要**: `if (stored != null && stored.isNotEmpty && stored != expectedSha256Hex) throw ...`。
- **证据类型**: 故障场景 / 调用图
- **无效或有害的因果证明**: v2.x 所有建库与写库路径均写入 `header_aad_sha256`；一旦数据库 `vault_meta` 中该键被删除或置空，校验直接静默通过，使 `.vph` 防篡改绑定失效（安慰剂防御）。
- **处置动作**: `FIX`（改为 Fail-Closed：`if (stored == null || stored.isEmpty || stored != expectedSha256Hex) throw VaultDecryptionException(...)`）
- **Stage 5 所需测试**: 删除 `vault_meta` 中 `header_aad_sha256` 后验证打开保险库抛出 `VaultDecryptionException`。

#### `DEF-012` — `SqlcipherVaultStore._rowToItem` 对损坏 ID / 时间戳静默兜底
- **ID**: `DEF-012`
- **位置**: `lib/core/storage/sqlcipher_vault_store.dart:179-180, 373-419`
- **主类别 / 副标签**: `D5` / —
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: `T11`
- **涉及红线**: 无
- **现状代码摘要**: `_rowToItem` 对坏 `id`/`vault_id` 填 `''`、坏 `created_at`/`updated_at` 填 `DateTime.now().toUtc()`；`loadVaultData` 对坏 `schema_version` 默认 `1`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 损坏的数据库行变成带当前墙钟时间的新条目，进入 WebDAV HLC 合并后可污染远端及其他设备。
- **处置动作**: `EXPLICIT_ERROR`（强制校验关键列非空与 ISO-8601 时间解析成功，异常即抛 `VaultDecryptionException`）
- **Stage 5 所需测试**: 构造空 `id` 或损坏时间列的 DB 行，断言读取失败。

#### `DEF-013` — `SqlcipherVaultStore` 中 `ROLLBACK`、FTS5 `MATCH` 与 `wal_checkpoint` 空 `catch`
- **ID**: `DEF-013`
- **位置**: `lib/core/storage/sqlcipher_vault_store.dart:142, 293-295, 426`
- **主类别 / 副标签**: `D1`（D1-b `293` / D1-a `142, 426`） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部 / `T11`
- **涉及红线**: 无
- **现状代码摘要**: `ROLLBACK`、FTS5 `MATCH` 查询（第 279 行已用 `_ftsWordRegex` 限制安全词元并加引号）和 `close()` 时 `PRAGMA wal_checkpoint(TRUNCATE)` 均使用空 `catch (_) {}`。
- **证据类型**: 支配条件 / 故障场景
- **无效或有害的因果证明**: FTS5 词元已被严格白名单转义，此处失败只能来自 `items_fts` 损坏或连接关闭，空 `catch` 掩盖索引损坏并默默降级到全表扫描。
- **处置动作**: `EXPLICIT_ERROR`（收窄为 `on SqliteException` 并记录 `AppDiagnostics`）
- **Stage 5 所需测试**: 模拟 `items_fts` 异常时验证诊断日志记录。

#### `DEF-014` — `AttachmentStore` 4 处 `.tmp` 清理空 `catch`（含明文临时输出）
- **ID**: `DEF-014`
- **位置**: `lib/core/storage/attachment_store.dart:262, 372, 500, 534`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 2 条（临时文件清理）
- **现状代码摘要**: `encryptFile`/`:262`、`encryptBytes`/`:372`、`reEncryptAttachment`/`:500`、`decryptToFile`/`:534` 在删除 `.tmp` 失败时全部使用空 `catch (_) {}`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 尤其 `:534` (`decryptToFile`) 中 `tmpOut` 含**解密后的明文附件字节**，删除失败被完全静默吞掉而无任何告警。
- **处置动作**: `EXPLICIT_ERROR`（收窄 `on FileSystemException` 并写入 `AppDiagnostics`，保留外层 `rethrow`）
- **Stage 5 所需测试**: 验证清理失败时主异常仍正确抛出且诊断缓冲记录清理失败。

#### `DEF-015` — `BootSessionService` 中不可达的 `kIsWeb` 守卫
- **ID**: `DEF-015`
- **位置**: `lib/core/security/boot_session_service.dart:105`
- **主类别 / 副标签**: `D2` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `if (kIsWeb) return null;`。
- **证据类型**: 平台常量（文件第 1–2 行导入 `dart:ffi` 与 `dart:io`）
- **无效或有害的因果证明**: `kIsWeb` 恒为 `false`。
- **处置动作**: `REMOVE`
- **Stage 5 所需测试**: `flutter test test/boot_session_test.dart`。

#### `DEF-016` — `BootSessionService.getCurrentBootId()` 裸 `catch`（Fail-Closed 有效但缺少诊断）
- **ID**: `DEF-016`
- **位置**: `lib/core/security/boot_session_service.dart:130-132`
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Medium` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1 条（`BootSessionService` Fail-Closed）
- **现状代码摘要**: `} catch (_) { return null; }`，所有调用方在 `null` 时均强制要求主密码解锁。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: Fail-Closed 语义完全正确且必须保留，但裸 `catch` 缺少异常诊断记录。
- **处置动作**: `KEEP_WITH_COMMENT`（严格保留 `return null` 的 Fail-Closed 语义，仅补充 `AppDiagnostics` 计数/记录与注释）
- **Stage 5 所需测试**: 模拟 BootId 获取失败验证仍强制主密码并产生诊断记录。

---

### Batch B：同步引擎、导入导出与数据模型契约（`DEF-017` ~ `DEF-030`）

#### `DEF-017` — `WebDavSyncService.downloadRemoteVaultBundle` 中的 `kIsWeb` 默认参数
- **ID**: `DEF-017`
- **位置**: `lib/core/sync/webdav_sync_service.dart:609`
- **主类别 / 副标签**: `D2` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `bool useIsolate = !kIsWeb`。
- **证据类型**: 平台常量（文件第 3 行导入 `dart:io`）
- **无效或有害的因果证明**: `!kIsWeb` 恒为 `true`。
- **处置动作**: `REMOVE`（改为 `bool useIsolate = true`）
- **Stage 5 所需测试**: WebDAV 相关单元测试。

#### `DEF-018` — `WebDavSyncService.testConnection` 中的无副作用 XML 解析（安慰剂校验）
- **ID**: `DEF-018`
- **位置**: `lib/core/sync/webdav_sync_service.dart:410-417`
- **主类别 / 副标签**: `D4` / `D1-a`
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: `T5`
- **涉及红线**: 无
- **现状代码摘要**: `try { XmlDocument.parse(bodyText); } catch (_) { // ... }`，既不检查解析结果也不抛错或记日志。
- **证据类型**: 支配条件
- **无效或有害的因果证明**: 无论 XML 解析成功与否，函数行为完全相同，属于零作用的安慰剂代码。
- **处置动作**: `REMOVE`（若无需校验 XML 结构则删去；若需校验 multistatus 结构则改用 `FIX`）
- **Stage 5 所需测试**: `testConnection` 207 XML 与 HTML 200 响应单测。

#### `DEF-019` — `RemoteSyncManifest.fromJson` 对协议版本、时间与条目的过宽兜底
- **ID**: `DEF-019`
- **位置**: `lib/core/sync/webdav_sync_service.dart:219-224, 244-249, 279-308`
- **主类别 / 副标签**: `D5` / —
- **当前危害 / 移除风险 / 置信度**: `High` / `High` / `Confirmed`
- **信任边界**: `T5`
- **涉及红线**: 无
- **现状代码摘要**: `RemoteSyncManifest.fromJson` 对坏 `updatedAt` 填 `DateTime.now().toUtc()`（`:302-304`）、缺 `protocolVersion` 默认 `2`（`:299`）、静默跳过非 Map 条目（`:282-296`），子条目同样以 `''`/`0` 兜底。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 远端截断或未知未来协议版本（如 v3）的 `manifest.json` 不会报错，而是静默丢弃损坏条目并覆盖本地时间基线，造成静默数据丢失。
- **处置动作**: `EXPLICIT_ERROR`（强制校验 `protocolVersion == 2`、必填键与时间戳，不合法即抛 `WebDavSyncException`）
- **Stage 5 所需测试**: 构造坏 `updatedAt`、v3 协议号、非 Map 条目的 `manifest.json` 异常单测。

#### `DEF-020` — `syncVault` 遇 HTTP 200 空响应体直接覆写远端保险库
- **ID**: `DEF-020`
- **位置**: `lib/core/sync/webdav_sync_service.dart:1351-1353`
- **主类别 / 副标签**: `D5` / `D8`
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: `T5`
- **涉及红线**: 无
- **现状代码摘要**: 第 1333 行要求 `statusCode == 200 && getBody.trim().isNotEmpty`；当代理/异常服务端返回 `200` 且响应体为空时，落入 `:1351` `else if (getResp.statusCode == 200)` 跳过拉取合并直接上传本地覆盖远端（对比 `:597` 已拒绝空响应体）。
- **证据类型**: 支配条件 / 故障场景
- **无效或有害的因果证明**: 服务器短暂故障返回 `200 OK` 空体将导致本地数据直接覆盖远端其他设备的变更，造成静默数据覆盖。
- **处置动作**: `EXPLICIT_ERROR`（HTTP 200 但响应体为空时抛出 `WebDavSyncException`）
- **Stage 5 所需测试**: 模拟 `GET` 返回 200 空体，断言抛出 `WebDavSyncException` 且不发起 `PUT`。

#### `DEF-021` — `downloadRemoteVaultBundle` 冗余二次 `jsonDecode` + 空 `catch`
- **ID**: `DEF-021`
- **位置**: `lib/core/sync/webdav_sync_service.dart:744-753`
- **主类别 / 副标签**: `D1`（D1-a） / `D2`
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: `T5`
- **涉及红线**: 无
- **现状代码摘要**: 在 `VaultCrypto.decryptVaultContainer(envelope)`（`:739`）已解码验证后，再次用 `jsonDecode(envelope)` 读取 `header.vaultName` 并套空 `catch (_) {}`。
- **证据类型**: 支配条件
- **无效或有害的因果证明**: `decryptVaultContainer` 已完成 JSON 解码；二次解码及其空 `catch` 完全冗余。
- **处置动作**: `CONSOLIDATE`（直接复用已解析头或透出原始字段，消除冗余解码与空 `catch`）
- **Stage 5 所需测试**: 现有乱码修复恢复测试。

#### `DEF-022` — `webdav_sync_service.dart` 6 处 T5 解析裸 `catch`
- **ID**: `DEF-022`
- **位置**: `lib/core/sync/webdav_sync_service.dart:477, 527, 574, 632, 843, 952`
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Medium` / `Confirmed`
- **信任边界**: `T5`
- **涉及红线**: 无
- **现状代码摘要**: 对 `XmlDocument.parse`、`Uri.decodeComponent`、`HttpDate.parse`、`jsonDecode` 使用裸 `catch (_)`，其中 `:527, 574` 静默回退默认值且无诊断。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 掩盖编程 `Error` 且在解析降级时无诊断记录。
- **处置动作**: `EXPLICIT_ERROR`（收窄具体 `on` 异常并记录 `AppDiagnostics`）
- **Stage 5 所需测试**: 畸形 XML / 非法 `%` 编码 / 坏 HTTP 日期 / 坏 JSON 单测。

#### `DEF-023` — `HlcClock.ensurePersistentNodeId` 吞掉持久化异常静默退回随机节点 ID
- **ID**: `DEF-023`
- **位置**: `lib/core/sync/hlc.dart:130-132`
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: `T11`
- **涉及红线**: 无
- **现状代码摘要**: `} catch (_) {}` 静默忽略 `SharedPreferences` 读写失败，使用临时随机 `_nodeId`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 生产环境中持久化失败会导致每次重启生成新节点 ID，破坏 HLC 因果平局判定且无日志。
- **处置动作**: `EXPLICIT_ERROR`（收窄异常并记录 `AppDiagnostics`）
- **Stage 5 所需测试**: `HlcClock` 存储失败诊断记录测试。

#### `DEF-024` — `HlcMergeEngine` 对远端非法非空 HLC 静默降级生成时间戳
- **ID**: `DEF-024`
- **位置**: `lib/core/sync/hlc_merge.dart:22-29`
- **主类别 / 副标签**: `D5` / `D8`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `High` / `Confirmed`
- **信任边界**: `T5`
- **涉及红线**: 第四章第 2 条（合并时拒绝远端非法 HLC）
- **现状代码摘要**: `effectiveItemHlc` 与 `effectiveFieldHlc` 在 `HlcTimestamp.tryParse` 失败时直接降级为 `HlcTimestamp.fromLegacyDateTime(item.updatedAt)`。
- **证据类型**: 故障场景 / 白名单第四章第 2 条
- **无效或有害的因果证明**: 远端 `.vpi` 携带非空垃圾 `itemHlc` 或 `fieldHlcs` 时本应按红线拒绝，此处却静默用 `updatedAt` 替代，掩盖远端数据损坏。
- **处置动作**: `FIX`（区分“空 HLC”与“非空但格式非法 HLC”，在 T5 远端解密入口对非空非法 HLC 显式拒绝）
- **Stage 5 所需测试**: 注入非空非法 `itemHlc` / `fieldHlcs` 的同步单测，验证拒绝而非降级。

#### `DEF-025` — 零调用方的死函数 `HlcMergeEngine.compareHlcStrings`
- **ID**: `DEF-025`
- **位置**: `lib/core/sync/hlc_merge.dart:31-38`
- **主类别 / 副标签**: `D2` / `D5`
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `compareHlcStrings` 在全库及 `test/` 均无调用方，且解析失败时退回字典序 `a.compareTo(b)`。
- **证据类型**: 调用图
- **无效或有害的因果证明**: 死代码，且其回退逻辑破坏 HLC 因果序。
- **处置动作**: `REMOVE`
- **Stage 5 所需测试**: `flutter analyze` 与 `flutter test`。

#### `DEF-026` — 无生产调用方的兼容包装类 `BackupCsvService`
- **ID**: `DEF-026`
- **位置**: `lib/core/import_export/backup_service.dart:79-91`
- **主类别 / 副标签**: `D8` / `D2`
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: 仅用于向后兼容旧 `BackupCsvService` API 的包装类，全 `lib/` 零调用（仅 `test/sync_merge_test.dart:108-109` 使用）。
- **证据类型**: 调用图
- **无效或有害的因果证明**: 生产代码已全部迁移至 `VaultImportExportService`，属历史兼容残余。
- **处置动作**: `REMOVE`（同步将 `test/sync_merge_test.dart` 迁至 `VaultImportExportService`）
- **Stage 5 所需测试**: 更新并运行 `test/sync_merge_test.dart`。

#### `DEF-027` — `decodeTextBytes` 对非法 UTF-8 静默启用 `allowMalformed: true`
- **ID**: `DEF-027`
- **位置**: `lib/core/import_export/backup_service.dart:124-128, 146-150`
- **主类别 / 副标签**: `D5` / `D1-d`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: `T6`
- **涉及红线**: 无
- **现状代码摘要**: UTF-8 解码抛 `FormatException` 后静默改用 `utf8.decode(..., allowMalformed: true)`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 中文 Windows 常见的 GBK/GB18030 CSV 被静默替换为乱码字符 `\uFFFD` 并直接导入密码库（甚至损坏密码本身），无任何警告。
- **处置动作**: `EXPLICIT_ERROR`（抛出明确的 `FormatException` 提示请转为 UTF-8，或在导入结果中显式告警）
- **Stage 5 所需测试**: 传入 GBK 字节测试 `decodeTextBytes` 显式报错。

#### `DEF-028` — `importAuto` 与 `importFromTxt` 重复探测 JSON
- **ID**: `DEF-028`
- **位置**: `lib/core/import_export/backup_service.dart:332-338`（vs `1770-1776`）
- **主类别 / 副标签**: `D3` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部（模块内重复）
- **涉及红线**: 无
- **现状代码摘要**: `ext == 'txt'` 时 `importAuto` 先尝试 `importFromJson` 捕获 `FormatException` 后再调 `importFromTxt`，后者又执行一遍完全相同的 `looksJson` → `importFromJson` 探测。
- **证据类型**: 支配条件
- **无效或有害的因果证明**: 当 JSON 解析失败时同一份输入被重复解析两遍。
- **处置动作**: `CONSOLIDATE`（移除 `:332-338` 重复代码块，直接交由 `importFromTxt`）
- **Stage 5 所需测试**: 现有 TXT/JSON-in-TXT 导入单测。

#### `DEF-029` — `backup_service.dart` JSON 导入裸 `catch` 静默跳过条目
- **ID**: `DEF-029`
- **位置**: `lib/core/import_export/backup_service.dart:1071, 1186`
- **主类别 / 副标签**: `D1`（D1-b） / `D5`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: `T6`
- **涉及红线**: 无
- **现状代码摘要**: `importFromJson`（`:1071`）与 `_parseVaultPassJsonItems`（`:1186`）使用裸 `catch (_)`，`:1186` 仅 `skipped++` 且 UI 未展示 `skippedCount`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 叠加 `DEF-030` 后，部分缺字段损坏项既不跳过也不报错，类型错误项被静默跳过且用户无感知。
- **处置动作**: `EXPLICIT_ERROR`（收窄异常类型，并将 `skippedCount` 与失败原因反馈给调用方 UI）
- **Stage 5 所需测试**: 畸形 VaultPass JSON 局部损坏导入单测。

#### `DEF-030` — `vault_models.dart` 核心模型 `fromJson` 静默捏造空 ID 与 `DateTime.now()`
- **ID**: `DEF-030`
- **位置**: `lib/core/models/vault_models.dart:103-110, 128-135, 170-183, 361-396, 434-443, 520-541`
- **主类别 / 副标签**: `D5` / —
- **当前危害 / 移除风险 / 置信度**: `High` / `High` / `Confirmed`
- **信任边界**: `T5` / `T6` / `T11`
- **涉及红线**: 无
- **现状代码摘要**: `VaultItem.fromJson`、`VaultData.fromJson`、`VaultSummary.fromJson`、`ItemField.fromJson`、`PasswordHistoryEntry.fromJson`、`VaultAttachment.fromJson` 对缺失/损坏的核心 `id`、`vaultId`、`filePath` 填 `''`，对损坏时间填 `DateTime.now().toUtc()`（或 epoch 0）。
- **证据类型**: 故障场景 / 调用图
- **无效或有害的因果证明**: 损坏 JSON 静默变为 `id: ''` 且 `updatedAt: now` 的“最新条目”，在多端 HLC 合并时可能覆盖正常条目或碰撞覆盖 `field:` 键。
- **处置动作**: `EXPLICIT_ERROR`（引入严格校验：必填 ID 非空、必填时间戳可解析，损坏即抛 `FormatException`）
- **Stage 5 所需测试**: 为 6 个模型的 `fromJson` 补充缺字段/坏时间戳异常单测。

---

### Batch C：全局状态机、安全工具与 TOTP（`DEF-031` ~ `DEF-039`）

#### `DEF-031` — `createInitialVault` 硬件绑定失败裸空 `catch` 掩盖加密/存储错误
- **ID**: `DEF-031`
- **位置**: `lib/state/app_providers.dart:1287-1307`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无（涉及硬件密钥绑定可观测性）
- **现状代码摘要**: 初始化向导绑定硬件生物识别时 `try { sealDekHardware ... saveHardwareBiometricDek ... } catch (_) { // User may cancel... }`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 把 `HardwareKeyException('CRYPTO_ERROR')`、安全存储写盘失败与 Dart `Error` 当成“用户取消”静默吞掉，保险库创建成功但生物识别无声失效。
- **处置动作**: `EXPLICIT_ERROR`（仅 `AUTH_CANCELLED` 静默忽略，其余错误写入 `AppDiagnostics` 并给出非阻塞提示）
- **Stage 5 所需测试**: 注入 `AUTH_CANCELLED` vs `CRYPTO_ERROR` 对比单测。

#### `DEF-032` — `app_providers.dart` 4 处附件删除/回滚空 `catch`
- **ID**: `DEF-032`
- **位置**: `lib/state/app_providers.dart:1900-1902, 2018-2022, 2045-2049, 2102-2104`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: 永久删除条目、清空回收站、移除附件及克隆回滚时 4 处 `try { deleteAttachment(...); } catch (_) {}`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 文件被占用或权限失败时磁盘长期残留孤儿 `.vpa` 密文附件且无任何诊断记录。
- **处置动作**: `EXPLICIT_ERROR`（收窄 `on FileSystemException` 并记录 `AppDiagnostics`，不阻断 DB 主流程）
- **Stage 5 所需测试**: 模拟 `deleteAttachment` 抛 `FileSystemException` 验证诊断记录。

#### `DEF-033` — `app_providers.dart` 4 处配置/升级/缓存清理空 `catch`
- **ID**: `DEF-033`
- **位置**: `lib/state/app_providers.dart:1084-1093, 1548-1569, 1656-1661, 2696-2699`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: 读写 `sortOrder`、解锁后静默升级 Windows 旧 DEK 到 CNG/TPM、`imageCache.clear()` 4 处空 `catch (_) {}`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: 吞掉预期之外的 `Error` 以及 Windows 旧凭据升级到硬件保护失败的故障线索。
- **处置动作**: `EXPLICIT_ERROR`（收窄异常并写 `AppDiagnostics`）
- **Stage 5 所需测试**: 模拟升级与 `SharedPreferences` 失败时的诊断记录测试。

#### `DEF-034` — `isBiometricAvailable` 裸 `catch` 掩盖插件错误
- **ID**: `DEF-034`
- **位置**: `lib/state/app_providers.dart:1258-1266`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无（§6.2 平台桥接规则）
- **现状代码摘要**: `try { ... return supported || canCheck; } catch (_) { return false; }`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: 将 `MissingPluginException`/`PlatformException` 甚至 `TypeError` 无日志地伪装成“设备不支持生物识别”。
- **处置动作**: `EXPLICIT_ERROR`（收窄 `on MissingPluginException, PlatformException` 并写 `AppDiagnostics`，保留 `false` Fail-Closed 返回）
- **Stage 5 所需测试**: 模拟 `local_auth` 抛 `PlatformException` 与 `StateError`。

#### `DEF-035` — `app_providers.dart` 与 `main.dart` Future 层吞错与未处理异常
- **ID**: `DEF-035`
- **位置**: `lib/state/app_providers.dart:201, 987, 1053-1054, 2195-2214, 2495`、`lib/main.dart:81`
- **主类别 / 副标签**: `D1`（D1-a Future 层） / —
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: 内部（`:1053` 涉及 `T1` 回调）
- **涉及红线**: 无
- **现状代码摘要**: ① `_init()` (`:987`) 与 `_load()` (`:201`) 无 `try/catch` 异步触发；② `unawaited(server.handleIncomingMessage(...))` (`:1053`) 无异常兜底；③ `_runAutoSyncIfEligible` 第 2203 行 `readWebDavConfig` 位于 `try` 块外；④ `:2495` `future.whenComplete(...)` 返回一个未被捕获的派生 Future（`syncVaultWithWebDav` 抛错必触发未处理 Zone 异常）；⑤ `main.dart:81` `lockAll()` 未 await/catch。
- **证据类型**: 故障场景 / `analyze_strict.txt`（`discarded_futures`）
- **无效或有害的因果证明**: 启动读取索引/节点 ID 抛错会让界面永久停留在 `VaultScreenPhase.loading`；同步失败则直接泄漏未捕获异步异常。
- **处置动作**: `EXPLICIT_ERROR`（为 `_init`/`_load` 加顶层容错与错误态；`:2495` 改用 `try/finally`；守护 `unawaited` 回调）
- **Stage 5 所需测试**: 模拟 `_init` 失败与 WebDAV 同步抛错时无未处理 Zone 异常。

#### `DEF-036` — `toggleBiometric` 在硬件能力声明可用但封装返回 `null` 时静默降级为明文托管 DEK
- **ID**: `DEF-036`
- **位置**: `lib/state/app_providers.dart:2322-2324`
- **主类别 / 副标签**: `D8` / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1 条（Fail-Closed，硬件安全不静默降级）
- **现状代码摘要**: 在 `if (cap.supported)` 分支内，当 `sealDekHardware` 返回 `null` 时进入 `else` 调用 `_repo.setBiometricEnabled(vault, true)` 直接将裸 DEK 存入 `FlutterSecureStorage`（而 Android 分支 `:2271-2273` 已正确报错拒绝）。
- **证据类型**: 支配条件 / 故障场景
- **无效或有害的因果证明**: 明明平台声明支持硬件密钥，封装失败返回 `null` 后却悄然降级为非硬件托管的裸 DEK 存储且不提示用户。
- **处置动作**: `FIX`（当 `cap.supported == true` 而 `sealed == null` 时返回错误提示 `'硬件密钥绑定不可用'`，禁止静默调用 `_repo.setBiometricEnabled(vault, true)`）
- **Stage 5 所需测试**: 单测模拟 `cap.supported == true` 且 `sealDekHardware == null`，断言返回错误且未调用 `saveDek`。

#### `DEF-037` — `_persistUnlockedVault` 异步前的冗余锁态检查
- **ID**: `DEF-037`
- **位置**: `lib/state/app_providers.dart:2149-2152`
- **主类别 / 副标签**: `D3` / `D6`
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无（注：`:2168-2171` 处 `await` 之后的二次锁态检查属于第四章第 1 条防竞态红线，必须保留）
- **现状代码摘要**: 5 个调用方已在无 `await` 间隙下从 `state.unlockedVaults` 取得 `vault`，`_persistUnlockedVault` 开头又同步检查一次 `phase == unlocked && unlockedVaults.containsKey(...)`。
- **证据类型**: 调用图
- **无效或有害的因果证明**: 若出现 `unlockedVaults` 非空但 `phase != unlocked` 的损坏状态，同步早退会静默丢弃保存操作；但作为防御前置保护，成本极低。
- **处置动作**: `KEEP_WITH_COMMENT`（或收敛至调用方；务必保留 `:2168-2171` 异步后的防锁屏竞态校验）
- **Stage 5 所需测试**: 并发 `lockAll()` 竞态测试确保 `:2168-2171` 持续有效。

#### `DEF-038` — `TotpConfig.parse` 对非法算法/位数/周期静默强转及迁移解码裸 `catch`
- **ID**: `DEF-038`
- **位置**: `lib/core/totp/totp_service.dart:85-89, 98-99, 292, 324`
- **主类别 / 副标签**: `D5` / `D1-a`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: `T7`
- **涉及红线**: 无
- **现状代码摘要**: `algorithm` 对未知值（如 `MD5`）静默回退为 `SHA1`，`digits` 用 `.clamp(6, 8)`、`period <= 0` 默认 `30`；`_parseGoogleMigrationUri` 使用裸 `catch (_)`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 导入不受支持参数（如 5 位或 MD5）的 `otpauth://` 时软件静默导入并生成错误 2FA 验证码，导致用户登录被锁死。
- **处置动作**: `FIX`（拒绝非 `SHA1/SHA256/SHA512`、非 `6/8` 位及 `period <= 0` 的 URI；`:292, 324` 收窄为 `on FormatException`）
- **Stage 5 所需测试**: `algorithm=MD5`、`digits=5`、`period=0` 拒绝单测。

#### `DEF-039` — `QrImageDecoder` 两处 T7 裸 `catch`
- **ID**: `DEF-039`
- **位置**: `lib/core/totp/qr_image_decoder.dart:27, 71`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: `T7`
- **涉及红线**: 无
- **现状代码摘要**: 图像解码与多二值化器尝试均使用 `catch (_) { ... }`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: T7 边界允许图片解析失败返回 `null`，但裸 `catch` 同时吞掉 `OutOfMemoryError` 等 Dart `Error`。
- **处置动作**: `KEEP_WITH_COMMENT`（建议顺手收窄为 `on Exception` 并写注释说明 T7 容错原因）
- **Stage 5 所需测试**: 现有 `qr_image_decoder` 坏图测试。

---

### Batch D：Dart 平台桥与 IPC（`DEF-040` ~ `DEF-050`）

#### `DEF-040` — Android `copySensitiveToClipboard` 异常后静默降级为不设敏且永不清除的普通剪贴板
- **ID**: `DEF-040`
- **位置**: `lib/core/platform/platform_bridge.dart:381-399`（重点 `:392`）
- **主类别 / 副标签**: `D8` / `D1-b`
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: 内部（Dart ↔ 自有 `MainActivity` MethodChannel）
- **涉及红线**: 第四章第 4 条（剪贴板敏感标记与自动清除）
- **现状代码摘要**: `if (isAndroid) { try { await _channel.invokeMethod('copySensitive', ...); return; } catch (_) {} } ... await Clipboard.setData(...)`。
- **证据类型**: 故障场景 / 调用链（`app_providers.dart:2239`）
- **无效或有害的因果证明**: 原生 `copySensitive` 一旦抛出 `PlatformException`，空 `catch` 直接回退 `Clipboard.setData`（既丢失 Android 13+ `EXTRA_IS_SENSITIVE` 标记，又因 `app_providers.dart:2239` 对 Android 跳过了 Dart 倒计时清理，导致密码**永久留在剪贴板**）。
- **处置动作**: `FIX`（收窄异常、写入 `AppDiagnostics`，若原生通道失败则必须启动 Dart 兜底清理计时器并提示/记录降级）
- **Stage 5 所需测试**: 模拟 Android `copySensitive` 抛 `PlatformException` 时仍能按时清除剪贴板并产生诊断。

#### `DEF-041` — `PlatformBridge` 7 处安全/IPC/锁屏清理关键调用空 `catch`
- **ID**: `DEF-041`
- **位置**: `lib/core/platform/platform_bridge.dart:148, 156, 378, 408, 423, 469, 671`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 4、6 条（`FLAG_SECURE`、剪贴板、Autofill 缓存清理）
- **现状代码摘要**: `setFlagSecure`（`:148, 156`）、`sendWindowsIpcMessage`（`:378`）、`clearSensitiveClipboardIfMatches`（`:408, 423`）、`clearAutofillSessionCache`（`:469`）、`deleteHardwareKey`（`:671`）全部使用空 `catch (_) {}`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: 原生方法名或参数漂移、权限拒绝甚至 `TypeError` 会导致防截屏失效、浏览器扩展收不到回复、锁屏后未清剪贴板/Autofill 缓存，却无任何日志或报错。
- **处置动作**: `EXPLICIT_ERROR`（按 §6.2 平台桥接细则收窄为 `on MissingPluginException, PlatformException` 并写入 `AppDiagnostics`）
- **Stage 5 所需测试**: Mock MethodChannel 抛出 `PlatformException`，验证 `AppDiagnostics` 捕获记录。

#### `DEF-042` — `getHardwareKeyCapability` 裸 `catch` 静默返回 `supported: false`
- **ID**: `DEF-042`
- **位置**: `lib/core/platform/platform_bridge.dart:599`
- **主类别 / 副标签**: `D1`（D1-a） / `D8`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1、6 条
- **现状代码摘要**: 同一类中 `sealDekHardware`（`:625-632`）与 `unsealDekHardware`（`:656-663`）已区分 `MissingPluginException` 与 `PlatformException`，但 `getHardwareKeyCapability` 仍用裸 `catch (_)` 返回 `supported: false`。
- **证据类型**: 故障场景 / 同文件模式对比
- **无效或有害的因果证明**: 原生 Keystore 查询报错时被当成“硬件不支持”，导致创建/开启生物识别默默改用非硬件 DEK 托管。
- **处置动作**: `EXPLICIT_ERROR`（对齐 `sealDekHardware`：`MissingPluginException` 返回 `supported: false` + 诊断，`PlatformException` 显式上报）
- **Stage 5 所需测试**: 对比测试 `MissingPluginException` 与 `PlatformException` 返回行为。

#### `DEF-043` — `PlatformBridge` 11 处桌面交互/IME/Autofill 空 `catch`
- **ID**: `DEF-043`
- **位置**: `lib/core/platform/platform_bridge.dart:132, 250, 276, 283, 290, 358, 365, 440, 462, 555, 575`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium`（`:358, 365, 440, 462, 575`）/ `Low`（其余 6 处） / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 5 条（`EnglishImeGuard`）、§6.2 平台桥接细则
- **现状代码摘要**: 托盘菜单/行为、悬浮助手显示隐藏、英文输入法切换（`:358, 365`）、请求系统自动填充设置（`:440`）、Autofill 缓存更新与完成选择（`:462, 555, 575`）均为裸空 `catch (_) {}`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: 掩盖通道签名漂移、Android 缺少系统 Autofill 设置页面导致的 `ActivityNotFoundException` 及 `Error`。
- **处置动作**: `EXPLICIT_ERROR`（收窄为 `on MissingPluginException, PlatformException` 并写 `AppDiagnostics`；`:440` 用户点击入口可向 UI 传错）
- **Stage 5 所需测试**: Mock MethodChannel 抛 `PlatformException` 验证诊断日志。

#### `DEF-044` — `PlatformBridge` 10 处近似空 `catch` 返回 `null`/`false`
- **ID**: `DEF-044`
- **位置**: `lib/core/platform/platform_bridge.dart:100, 113, 139, 261, 331, 339, 347, 431, 520, 546`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1 条（`:139` `getSystemBootId` Fail-Closed）、§6.2 平台桥接细则
- **现状代码摘要**: MethodChannel 与 `Process.start`（macOS/Linux 打开浏览器扩展地址 `:339, 347`）使用裸 `catch (_) { return null/false; }`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: 预期在无插件环境下安全降级（`:139` 必须保持 Fail-Closed），但裸 `catch` 吞掉 `TypeError` 且无任何诊断输出。
- **处置动作**: `EXPLICIT_ERROR`（按 §6.2 收窄异常类型并记录 `AppDiagnostics`，严格保持 Fail-Closed 返回值）
- **Stage 5 所需测试**: `getSystemBootId` 在异常下仍 Fail-Closed 且记录诊断。

#### `DEF-045` — `sealDekHardware` / `unsealDekHardware` 规范 `D1-c` 异常处理
- **ID**: `DEF-045`
- **位置**: `lib/core/platform/platform_bridge.dart:625-632, 656-663`
- **主类别 / 副标签**: `D1`（D1-c） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Medium` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1 条
- **现状代码摘要**: 分别捕获 `on MissingPluginException`（单测/无原生插件环境返回 `null`）与 `on PlatformException`（转换为 `HardwareKeyException` 向上传播）。
- **证据类型**: 类型系统 / 代码审阅
- **无效或有害的因果证明**: 经核实属于规范有效防线。
- **处置动作**: `KEEP_WITH_COMMENT`
- **Stage 5 所需测试**: 保持现有测试。

#### `DEF-046` — Batch D 文件中 15 处不可达 `kIsWeb` 守卫
- **ID**: `DEF-046`
- **位置**: `lib/core/platform/platform_bridge.dart:83, 85, 87, 89, 92`、`windows_clipboard.dart:47, 49, 99`、`windows_idle_monitor.dart:18, 20, 39`、`clipboard_image_reader.dart:30`、`browser_extension_registrar.dart:31, 56, 89`
- **主类别 / 副标签**: `D2` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无（Q3 已拍板）
- **现状代码摘要**: 上述 5 个文件均导入 `dart:io` 或 `dart:ffi`，却包含 15 处 `kIsWeb` 判断。
- **证据类型**: 平台常量 / Q3 口径
- **无效或有害的因果证明**: `kIsWeb` 编译期恒为 `false`。
- **处置动作**: `REMOVE`
- **Stage 5 所需测试**: `flutter analyze` 与 `flutter test`。

#### `DEF-047` — Windows FFI 剪贴板/空闲监测/截图读图 5 处裸 `catch`
- **ID**: `DEF-047`
- **位置**: `lib/core/platform/windows_clipboard.dart:187, 222, 239`、`windows_idle_monitor.dart:60`、`clipboard_image_reader.dart:83`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部（`clipboard_image_reader.dart` 含 `T7` DIB 解析）
- **涉及红线**: 第四章第 4 条（剪贴板）
- **现状代码摘要**: Win32 FFI 调用本身返回整型错误码而非抛 `Exception`，5 处 `catch (_)` 实际捕获的都是 `DynamicLibrary` 加载错误或 `RangeError` 等 `Error` 并静默返回 `false`/`null`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: 静默吞掉 DLL 符号加载或越界错误，无诊断可见性。
- **处置动作**: `EXPLICIT_ERROR`（写入 `AppDiagnostics`，保留 `finally { closeClipboard(); }`）
- **Stage 5 所需测试**: `windows_platform_test.dart` 与损坏 DIB 字节诊断测试。

#### `DEF-048` — `BrowserExtensionRegistrar` 注册读取与注册表写入裸 `catch`
- **ID**: `DEF-048`
- **位置**: `lib/core/ipc/browser_extension_registrar.dart:72, 193`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `readRegisteredChromeExtensionIds`（`:72`）裸 `catch (_) { return const []; }`；`_writeHkcuDefaultReg`（`:193`）裸 `catch (_) { return false; }`。
- **证据类型**: 故障场景 / `analyze_strict.txt`
- **无效或有害的因果证明**: 吞掉磁盘权限错误、JSON 损坏或 `ProcessException`，无法区分“未注册”与“注册表/清单读写失败”。
- **处置动作**: `EXPLICIT_ERROR`（收窄异常类型并写入 `AppDiagnostics`）
- **Stage 5 所需测试**: 损坏 Chrome NMH manifest 读取诊断测试。

#### `DEF-049` — `PairedBrowserClient.fromJson` 时间戳缺失静默填 `DateTime.now()`
- **ID**: `DEF-049`
- **位置**: `lib/core/ipc/browser_ipc_protocol.dart:45-46`
- **主类别 / 副标签**: `D5` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: `T11`
- **涉及红线**: 无
- **现状代码摘要**: `pairedAt` 解析失败静默回退 `DateTime.now().toUtc()`（核心 `clientId` 与 `pairingSecretBase64` 已在 `vault_repository.dart:137` 过滤拦截）。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 仅影响展示时间元数据，不参与认证逻辑。
- **处置动作**: `KEEP_WITH_COMMENT`
- **Stage 5 所需测试**: 现有 IPC 配对测试。

#### `DEF-050` — `BrowserIpcServer` T1 协议边界 6 处异常捕获（有效边界）
- **ID**: `DEF-050`
- **位置**: `lib/core/ipc/browser_ipc_protocol.dart:230, 286, 348, 486, 609, 622`
- **主类别 / 副标签**: `D1`（D1-d / D1-c） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `High` / `Confirmed`
- **信任边界**: `T1`
- **涉及红线**: 第四章第 3 条
- **现状代码摘要**: 对不可信 Named Pipe 报文解码/公钥/解密失败均立即返回显式错误码（`BAD_JSON`/`INVALID_PUBKEY`/`DECRYPT_FAILED`/`BAD_RPC`）。
- **证据类型**: 信任边界核验（T1）
- **无效或有害的因果证明**: 处于 T1 边界且正确 Fail-Closed，不能删除。
- **处置动作**: `KEEP_WITH_COMMENT`（可选仅收窄 `on FormatException, TypeError`）
- **Stage 5 所需测试**: 现有 `browser_ipc_protocol_test.dart`。

---

### Batch E：Win32 Runner、NMH 与浏览器扩展（`DEF-051` ~ `DEF-065`）

#### `DEF-051` — `WindowsTpmKeystore::SealDek` TPM 失败后静默降级至软件 CNG
- **ID**: `DEF-051`
- **位置**: `windows/runner/windows_tpm_keystore.cpp:237-250, 271-288, 318-321`
- **主类别 / 副标签**: `D8` / `D1-b`
- **当前危害 / 移除风险 / 置信度**: `High` / `High` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1 条（Fail-Closed 与硬件密钥降级边界）
- **现状代码摘要**: `SealDek` 调用 `SealWithProvider(MS_PLATFORM_CRYPTO_PROVIDER, ...)` 失败后丢弃 `SECURITY_STATUS` 错误码 `st`，直接静默调用 `MS_KEY_STORAGE_PROVIDER` 返回 `ok = true, backing = "software_cng"`；`GetHardwareCapability()` 也对 `software_cng` 返回 `supported = true`，而 Dart 侧只判 `cap.supported`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: TPM 被锁定、组策略禁用或密钥创建失败时，应用静默回退到无 TPM 保护的软件 CNG 并显示已开启硬件/生物识别加密，用户毫不知情。
- **处置动作**: `FIX`（TPM 存在或明确请求 TPM 时失败不得静默回退 `software_cng`；若允许软件模式需显式向 UI/用户报告降级状态与具体 `SECURITY_STATUS`）
- **Stage 5 所需测试**: 模拟 `MS_PLATFORM_CRYPTO_PROVIDER` 失败验证不静默返回成功或明确提示降级。

#### `DEF-052` — `background.js` `port.onMessage` 吞掉握手/解密异常致连接与配对永久挂起
- **ID**: `DEF-052`
- **位置**: `browser_extension/background.js:236-240`（关联 `:219-221, 271-379, 452-454`）
- **主类别 / 副标签**: `D1`（D1-a） / `D1-b`
- **当前危害 / 移除风险 / 置信度**: `High` / `Low` / `Confirmed`
- **信任边界**: `T2` / 内部
- **涉及红线**: 第四章第 1、3 条（X25519 全零公钥与 HMAC/AEAD 校验 Fail-Closed 传播）
- **现状代码摘要**: `handleNativeMessage(msg).catch((err) => { lastError = err.message || String(err); });` 未重置连接状态或拒绝等待器；且未序列化帧处理，并发 `enc` 响应在 `await decryptAesGcm` 期间可读同一 `rxSeq`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 一旦 `crypto_ipc.js` 检测到全零公钥、握手证明失败或序号异常抛出 `Error`，`.catch` 仅记录 `lastError` 不 reject 等待者，导致 `ensureConnected`/`confirmPairingCode` 永久挂起，`sendRpc` 干等 15 秒才报误导性“桌面端响应超时”。
- **处置动作**: `FIX`（`.catch` 中调用 `resetConnectionState('error', msg)` 并 reject 所有 `connectWaiters` / `pairConfirmWaiters` / `pendingRpc`；序列化 `handleNativeMessage` 并补超时）
- **Stage 5 所需测试**: Node 探针注入非法公钥/错误 HMAC/并发 RPC 响应验证立即 reject。

#### `DEF-053` — Chrome `storage.local.get` 与 `tabs.query` 漏检 `runtime.lastError`
- **ID**: `DEF-053`
- **位置**: `browser_extension/background.js:44, 68`、`browser_extension/popup.js:43`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `High` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `storageGet`（`:44`）与 `tabsQuery`（`background.js:68`、`popup.js:43`）在 Chrome 回调中未检查 `api.runtime.lastError`（对比 `storageSet:54` 已检查）。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: Chrome `storage.local.get` 报错设置 `lastError` 时，`storageGet` 静默返回 `{}`，`ensureClientConfig()`（`:109-119`）误以为首次运行而生成新 `clientId` 并覆写 `pairingSecretB64: null`，**永久销毁已配对凭据**。
- **处置动作**: `FIX`（Chrome 回调检查 `api.runtime.lastError` 并 `reject`）
- **Stage 5 所需测试**: Mock `chrome.storage.local.get` 设置 `lastError` 验证不覆盖已有 `clientConfig`。

#### `DEF-054` — `FlutterWindow::sendIpcMessage` 丢弃管道发送返回值
- **ID**: `DEF-054`
- **位置**: `windows/runner/flutter_window.cpp:649-659`
- **主类别 / 副标签**: `D1`（D1-a） / `D7`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `ipc_pipe_.SendMessageToClient(conn_id, payload); result->Success();` 忽略 `bool` 返回值。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 写管道超时（2s）、句柄已关或帧超限时，C++ 与 Dart（`DEF-041`）双层静默认为发送成功，无法及时清理失效会话。
- **处置动作**: `EXPLICIT_ERROR`（返回 `false` 时调用 `result->Error("IPC_SEND_FAILED", ...)`）
- **Stage 5 所需测试**: 模拟发送失效连接验证返回 MethodChannel 错误。

#### `DEF-055` — `vaultpass_nmh` 5 处 `let _ =` 及管道/事件/IO 错误静默退出
- **ID**: `DEF-055`
- **位置**: `rust/vaultpass_nmh/src/main.rs:276, 281-290, 294-296, 305-340`（`let _ =` 位于 `:276, 286, 288, 316, 340`）
- **主类别 / 副标签**: `D1`（D1-b） / `D7`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: `T2` / 内部
- **涉及红线**: 第四章第 3 条（保留 `read_frame` 1MB 上限与防挂死退出）
- **现状代码摘要**: `connect_desktop_pipe` `Err(_)` 一律伪装成 `APP_NOT_RUNNING`；`read_ev.is_null()` 时 reader 线程静默退出而写线程继续导致扩展全部超时；`while let Ok(Some(...))` 吞掉读写帧 `Err` 且 `let _ = reader_handle.join()` 吞掉线程 panic 并退出码 `0`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 权限拒接 `ERROR_ACCESS_DENIED` 被误报为“桌面端未运行”；事件句柄失败或子线程崩溃后扩展端只能干等 15 秒超时。
- **处置动作**: `EXPLICIT_ERROR`（区分管道 OS 错误码；事件/读帧/线程出错时输出结构化错误帧并非零退出；保留断连 `exit(0)` 防死锁）
- **Stage 5 所需测试**: Rust 故障注入测试 `ERROR_ACCESS_DENIED` 与损坏帧处理。

#### `DEF-056` — `GET_STATUS` 空 `catch` 在 `sendRpc('status')` 失败时误报“桌面端已锁定”
- **ID**: `DEF-056`
- **位置**: `browser_extension/background.js:538-545`（关联 `popup.js:201-203`）
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `GET_STATUS` 将 `ensureConnected()` 与 `sendRpc('status')` 共置于 `try { ... } catch (_) {}` 并返回 `{ ok: true, ...getPublicStatus() }`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 已连接状态下 `sendRpc('status')` 超时或报错时，`vault` 仍为空且返回 `ok: true`，导致 `popup.js` 误显示“桌面端已锁定”。
- **处置动作**: `EXPLICIT_ERROR`（若已连接但 `sendRpc('status')` 失败，显式返回 `{ ok: false, error, ... }`）
- **Stage 5 所需测试**: 模拟 `status === 'connected'` 时 `sendRpc('status')` 超时验证弹窗报错而非提示已锁定。

#### `DEF-057` — `FILL_ACTIVE_TAB` 吞掉脚本注入异常致误导提示“请先刷新网页”
- **ID**: `DEF-057`
- **位置**: `browser_extension/background.js:622-644`
- **主类别 / 副标签**: `D1`（D1-a） / `D1-b`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 6 条（保留 `allFrames: true` 按需注入）
- **现状代码摘要**: 降级顶帧注入空 `catch (_) {}`（`:629`），`executeScript` 执行填充 `catch (err)`（`:642`）丢弃错误并落入 `tabsSendMessage` 抛 `"Receiving end does not exist"`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 受限页面或权限错误被掩盖并引导用户无效地刷新网页。
- **处置动作**: `EXPLICIT_ERROR`（保留 `executeScript` 错误并在回退失败时一并透出真实原因）
- **Stage 5 所需测试**: Mock 拒绝 `executeScript` 时校验错误信息透出。

#### `DEF-058` — `popup.js` 吞掉剪贴板写入异常却提示复制成功
- **ID**: `DEF-058`
- **位置**: `browser_extension/popup.js:116-122, 265-266`（另 `:146, 164` 未捕获异常）
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `navigator.clipboard.writeText(...).catch(() => {})` 后无条件显示“已复制 2FA / 已复制生成密码”绿色横幅。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 剪贴板权限拒绝时提示已复制，导致用户丢失刚生成的随机密码或粘贴出旧内容。
- **处置动作**: `EXPLICIT_ERROR`（成功才提示已复制，失败提示错误；同步保护 `:146, 164`）
- **Stage 5 所需测试**: Mock `writeText` reject 时不展示成功横幅。

#### `DEF-059` — `FlutterWindow::OnCreate` 忽略热键与 Named Pipe 启动返回值
- **ID**: `DEF-059`
- **位置**: `windows/runner/flutter_window.cpp:773-774`
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 5 条（Win32 API 返回值校验）
- **现状代码摘要**: 忽略 `SetAssistantHotkeyEnabled(true)` 与 `ipc_pipe_.Start(...)` 返回的 `bool`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 热键被占或管道启动失败时应用无声继续运行，问题难排查。
- **处置动作**: `EXPLICIT_ERROR`（记录失败状态并透传给 Dart 诊断/设置页提示）
- **Stage 5 所需测试**: 热键冲突与管道 `Start()` 失败上报测试。

#### `DEF-060` — `GetMonitorInfoW` 未校验返回值且 `std::clamp` 存在 `lo > hi` UB 风险
- **ID**: `DEF-060`
- **位置**: `windows/runner/flutter_window.cpp:469-503`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Likely`
- **信任边界**: 内部
- **涉及红线**: 第四章第 5 条
- **现状代码摘要**: 两处 `::GetMonitorInfoW` 未检查返回值，且 `std::clamp(..., mi.rcWork.left, mi.rcWork.right - width)` 在 `GetMonitorInfoW` 失败（全 0 矩形）或极窄工作区（`< 316px`）下出现 `hi < lo`。
- **证据类型**: 支配条件 / 故障场景
- **无效或有害的因果证明**: `lo > hi` 违反 C++17 `std::clamp` 前置条件属于未定义行为。
- **处置动作**: `FIX`（检查 `GetMonitorInfoW` 返回值并约束 `width <= work_w`、`height <= work_h` 后再 clamp）
- **Stage 5 所需测试**: 极窄工作区/异常 `MONITORINFO` 边界单测。

#### `DEF-061` — `DeleteKey` / `deleteHardwareKey` 忽略 CNG 密钥删除错误
- **ID**: `DEF-061`
- **位置**: `windows/runner/windows_tpm_keystore.cpp:218-233, 340-345`、`windows/runner/flutter_window.cpp:706-708`
- **主类别 / 副标签**: `D1`（D1-a） / `D7`
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `DeleteFromProvider` 忽略非 `NTE_NOT_FOUND` 错误码并返回 `void`，`flutter_window.cpp:708` 固定 `result->Success()`。
- **证据类型**: 调用图
- **无效或有害的因果证明**: 删除失败时 TPM/KSP 遗留孤儿密钥且上层无感知。
- **处置动作**: `EXPLICIT_ERROR`（仅忽略 `NTE_NOT_FOUND`/`NTE_BAD_KEYSET`，其余错误上报 Dart 诊断）
- **Stage 5 所需测试**: 模拟 `NCryptDeleteKey` 返回权限错误时不上报 `Success`。

#### `DEF-062` — `VaultPassIpcPipeServer::PushEvent` 队列满时静默丢帧
- **ID**: `DEF-062`
- **位置**: `windows/runner/windows_ipc_pipe.cpp:104-115`（`:107-109`）
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Medium` / `Suspected`
- **信任边界**: `T1`
- **涉及红线**: 无
- **现状代码摘要**: 队列满 256 条时直接 `return` 丢弃已入帧的加密消息，连接保持打开。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 丢弃带严格递增序号的密文帧会导致后续帧在 `BrowserIpcServer` 触发 `REPLAY_OR_BAD_SEQ` 或会话失步。
- **处置动作**: `NEEDS_RUNTIME_VERIFICATION`（需实测高并发场景并评估改为断连/背压拒绝）
- **Stage 5 所需测试**: 并发 IPC 压力压测。

#### `DEF-063` — `SealWithProvider` 跨提供者吞掉 `NCRYPT_EXPORT_POLICY_PROPERTY` 设置错误
- **ID**: `DEF-063`
- **位置**: `windows/runner/windows_tpm_keystore.cpp:153-157`
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Likely`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1 条
- **现状代码摘要**: 为兼容 TPM 原生不支持该属性，无条件忽略 `NCryptSetProperty` 全部错误。
- **证据类型**: 调用图
- **无效或有害的因果证明**: 对 `MS_KEY_STORAGE_PROVIDER` 或非 `NTE_NOT_SUPPORTED` 错误也一并吞掉，可能隐藏不可导出策略未生效。
- **处置动作**: `FIX`（仅对 `MS_PLATFORM_CRYPTO_PROVIDER` 的 `NTE_NOT_SUPPORTED` 放行，其余报错中止）
- **Stage 5 所需测试**: 验证 KSP 设置不可导出属性校验。

#### `DEF-064` — `flutter_window.cpp` `sealDekHardware` 仅清零 `ReadStringArg` 局部拷贝
- **ID**: `DEF-064`
- **位置**: `windows/runner/flutter_window.cpp:669-675`
- **主类别 / 副标签**: `D4` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1 条
- **现状代码摘要**: `SecureZeroMemory` 清零了 `dek_base64` 局部 `std::string`，而 `MethodCall::arguments()` 中的原始编码字符串无法就地清零。
- **证据类型**: 类型系统 / 调用图
- **无效或有害的因果证明**: Flutter `EncodableValue` 参数在进入 handler 前已是不可变副本，局部清零虽非彻底消除但无害。
- **处置动作**: `KEEP_WITH_COMMENT`（补注释说明局限，后续可演进为可写字节缓冲）
- **Stage 5 所需测试**: 代码评审确认。

#### `DEF-065` — `content.js` 提交嗅探在 Chrome 回调中未读 `runtime.lastError`
- **ID**: `DEF-065`
- **位置**: `browser_extension/content.js:261-267`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: `T3` / `T4`
- **涉及红线**: 无
- **现状代码摘要**: `api.runtime.sendMessage(payload, () => {});` 忽略 `lastError` 且套空 `catch`。
- **证据类型**: 调用图
- **无效或有害的因果证明**: 不影响网页提交但会在 Chrome 控制台产生 `"Unchecked runtime.lastError"` 告警。
- **处置动作**: `KEEP_WITH_COMMENT`（在回调内读取 `void api.runtime.lastError` 消除告警，保留非阻塞容错并补注释）
- **Stage 5 所需测试**: 模拟后台离线时提交表单无未检查 `lastError` 报错。

---

### Batch F：Android、Apple 与 Linux 原生层（`DEF-066` ~ `DEF-073`）

#### `DEF-066` — `VaultPassAutofillService` 中低于 `minSdk = 26` 的死 `SDK_INT >= M` 判断
- **ID**: `DEF-066`
- **位置**: `android/app/src/main/kotlin/com/vaultpass/app/autofill/VaultPassAutofillService.kt:54-58, 280-284`
- **主类别 / 副标签**: `D2` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 6 条（普通 `PendingIntent` 保持 `FLAG_IMMUTABLE`；`:49-53` 的 `FLAG_MUTABLE` 属红线保留）
- **现状代码摘要**: `if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)` 判定后才加 `FLAG_IMMUTABLE`。
- **证据类型**: 平台常量（`android/app/build.gradle.kts:19` 为 `minSdk = 26`，`M = 23`）
- **无效或有害的因果证明**: `else` 分支永久不可达。
- **处置动作**: `REMOVE`（直接无条件设置 `PendingIntent.FLAG_IMMUTABLE`）
- **Stage 5 所需测试**: `flutter build apk --debug`。

#### `DEF-067` — `HardwareKeystoreManager.deleteKey` 空 `catch` 吞掉 Keystore 删除错误
- **ID**: `DEF-067`
- **位置**: `android/app/src/main/kotlin/com/vaultpass/app/security/HardwareKeystoreManager.kt:116-129`、`MainActivity.kt:305-309`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 6 条
- **现状代码摘要**: `safeAlias` 与 `ks.deleteEntry` 异常被静默吞掉，`MainActivity` 无条件 `result.success(null)`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 硬件密钥删除失败会造成硬件密钥残留或掩盖非法 `vaultId` 传参。
- **处置动作**: `EXPLICIT_ERROR`（向 MethodChannel 返回删除失败或写诊断）
- **Stage 5 所需测试**: 模拟 `KeyStoreException` 验证异常上报。

#### `DEF-068` — `HardwareKeystoreManager.generateHardwareKey` StrongBox → TEE 静默降级
- **ID**: `DEF-068`
- **位置**: `android/app/src/main/kotlin/com/vaultpass/app/security/HardwareKeystoreManager.kt:98-108`
- **主类别 / 副标签**: `D8` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Medium` / `Likely`
- **信任边界**: 内部
- **涉及红线**: 第四章第 6 条（硬件降级边界）
- **现状代码摘要**: 捕获宽泛 `ProviderException` 回退至 TEE（虽未降级到纯软件且返回 `backing: "tee"`，但绑定当场无诊断/用户提示）。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: StrongBox 故障被宽泛 `ProviderException` 掩盖并无声降级。
- **处置动作**: `FIX`（保留仅限硬件的 StrongBox→TEE 降级，但记录诊断原因并在返回体中显式告知降级）
- **Stage 5 所需测试**: 模拟 `StrongBoxUnavailableException` 校验返回 `backing == "tee"` 与诊断信息。

#### `DEF-069` — `HardwareKeystoreManager` 认证结果 `cryptoObject?.cipher ?: cipher` 回退
- **ID**: `DEF-069`
- **位置**: `android/app/src/main/kotlin/com/vaultpass/app/security/HardwareKeystoreManager.kt:189, 277`
- **主类别 / 副标签**: `D4` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Likely`
- **信任边界**: 内部
- **涉及红线**: 第四章第 1、6 条
- **现状代码摘要**: `val authCipher = result.cryptoObject?.cipher ?: cipher`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 若异常 ROM 回调未携带 `cryptoObject`，回退使用未解锁的原 `cipher` 不仅无效还会掩盖 `cryptoObject` 丢失的真正原因。
- **处置动作**: `FIX`（`result.cryptoObject?.cipher` 为空时直接 Fail-Closed 回调 `CRYPTO_ERROR`）
- **Stage 5 所需测试**: 模拟 `cryptoObject == null` 时返回 `CRYPTO_ERROR`。

#### `DEF-070` — `InlineSuggestionHelper` 捕获 `Throwable` 且静默返回 `null`
- **ID**: `DEF-070`
- **位置**: `android/app/src/main/kotlin/com/vaultpass/app/autofill/InlineSuggestionHelper.kt:57-59`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `catch (_: Throwable) { null }`。
- **证据类型**: 类型系统 / 故障场景
- **无效或有害的因果证明**: 吞掉 `OutOfMemoryError`/`NoClassDefFoundError` 等 JVM `Error` 且无日志，致内联填充在特定机型静默失效。
- **处置动作**: `EXPLICIT_ERROR`（收窄为 `Exception` 并记录诊断）
- **Stage 5 所需测试**: 异常路径测试确认 `Error` 不被吞且 `Exception` 降级有记录。

#### `DEF-071` — `TotpGenerator` / `AutofillTotpBridgeActivity` TOTP 生成失败静默跳过复制
- **ID**: `DEF-071`
- **位置**: `android/.../autofill/TotpGenerator.kt:60-61`、`AutofillTotpBridgeActivity.kt:57-67`
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `TotpGenerator.generateCode` 捕获 `Exception` 返回 `null`，`AutofillTotpBridgeActivity` 在 `code == null` 时静默跳过剪贴板写入与 Toast（且 `TotpGenerator` 未校验 `uri.host == "totp"`，`period` 区间与 Dart 不一致）。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 用户点击“含 2FA”填充建议后未收到验证码也无任何错误提示。
- **处置动作**: `EXPLICIT_ERROR`（`code == null` 时展示失败 Toast 并记录诊断，对齐 URI 校验）
- **Stage 5 所需测试**: 损坏 `totpUri` 下触发提示不崩溃。

#### `DEF-072` — Android `AutofillSessionStore` 与 Dart `BrowserIpcServer` 域名校验口径分裂且含弱包名匹配
- **ID**: `DEF-072`
- **位置**: `android/app/src/main/kotlin/com/vaultpass/app/autofill/AutofillSessionStore.kt:64-124`
- **主类别 / 副标签**: `D7` / `D3`（白名单实现缺陷，按 §4 应 `FIX`）
- **当前危害 / 移除风险 / 置信度**: `High` / `Medium` / `Confirmed`
- **信任边界**: `T9`
- **涉及红线**: 第四章第 3、6 条（公共多级后缀、跨 IP 拦截与 Autofill 防钓鱼校验）
- **现状代码摘要**: ① `publicMultiLevelSuffixes` 仅有 17 个后缀，缺少 `github.io`/`pages.dev`/`vercel.app`/`netlify.app`/`herokuapp.com`/`amazonaws.com`/`gov.uk`/`gov.cn` 等 19+ 个已在 Dart 侧拦截的公共后缀；② 未拦截 IP 字面量；③ `domain` 为空时对任意 `>= 3` 字符包名片段做 `eTitle.contains(it) || eDomain.contains(it)` 子串匹配，且 `VaultPassAutofillService:159-187` 对无 TOTP 项直接下发**无需认证**的明文 `Dataset`。
- **证据类型**: 故障场景 / 跨端对照
- **无效或有害的因果证明**: 恶意 App 如 `com.web.evil`（`"web"` 不在忽略表且长度 `>= 3`）可命中标题含 `web` 的条目直接获取明文填充；`evil.github.io` 与 `user.github.io` 可因缺失后缀而误匹配。
- **处置动作**: `FIX`（补齐公共后缀集与 IP 拦截；禁止仅靠包名弱子串直接下发无认证凭据，应要求用户二次确认或严格域名匹配）
- **Stage 5 所需测试**: Kotlin 单元测试验证 `github.io`、`vercel.app`、IP 字面量及 `com.web.evil` 拦截。

#### `DEF-073` — `MainActivity.requestAutofillSettings` 异常被 Dart 空 `catch` 静默吞掉
- **ID**: `DEF-073`
- **位置**: `android/app/src/main/kotlin/com/vaultpass/app/MainActivity.kt:117-123`（联动 `platform_bridge.dart:440`）
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: 未捕获 `ActivityNotFoundException`，异常穿过 MethodChannel 后在 `platform_bridge.dart:440` 被空 `catch` 吞掉。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 精简 ROM 上点击“去开启系统自动填充”毫无响应。
- **处置动作**: `EXPLICIT_ERROR`（Kotlin 捕获并返回 `UNAVAILABLE` 错误码，设置页展示提示）
- **Stage 5 所需测试**: 模拟无对应系统设置页时弹窗提示。

---

### Batch G：UI 页面、组件、主题与 L10n（`DEF-074` ~ `DEF-080`）

#### `DEF-074` — UI 组件中 3 处不可达 `kIsWeb` 守卫及重复 `_isDesktop`
- **ID**: `DEF-074`
- **位置**: `lib/ui/widgets/import_export_dialogs.dart:18-19`、`lib/ui/widgets/totp_import_sheet.dart:20-23`
- **主类别 / 副标签**: `D2` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无（Q3 已拍板）
- **现状代码摘要**: 两文件均已直接导入 `dart:io`，却各含 `!kIsWeb && ...`；`import_export_dialogs.dart` 还重复定义了 `PlatformBridge.isDesktop`。
- **证据类型**: 平台常量 / 类型系统
- **无效或有害的因果证明**: `!kIsWeb` 恒为 `true`。
- **处置动作**: `REMOVE`（移除 `!kIsWeb` 并复用 `PlatformBridge.isDesktop`）
- **Stage 5 所需测试**: `flutter analyze` 与 `flutter test`。

#### `DEF-075` — 移动端延迟清理明文导出/解密附件临时文件空 `catch`
- **ID**: `DEF-075`
- **位置**: `lib/ui/widgets/import_export_dialogs.dart:482-484`、`lib/ui/widgets/item_detail_pane.dart:321-323`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 4 条（敏感临时文件清理）
- **现状代码摘要**: 分享明文导出或解密附件后 60/120 秒清理临时文件时使用空 `catch (_) {}`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 权限/锁定导致删除失败时明文敏感文件长期遗留临时目录且无任何诊断。
- **处置动作**: `EXPLICIT_ERROR`（收窄为 `on FileSystemException` 并写 `AppDiagnostics`）
- **Stage 5 所需测试**: 模拟删除临时文件失败记录诊断测试。

#### `DEF-076` — `ItemEditorScreen` 附件清理与回滚 2 处空 `catch`
- **ID**: `DEF-076`
- **位置**: `lib/ui/screens/item_editor_screen.dart:436-439, 447-451`
- **主类别 / 副标签**: `D1`（D1-a） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: 删除被移除附件与保存失败回滚清理新建附件均使用空 `catch (_) {}`。
- **证据类型**: 故障场景
- **无效或有害的因果证明**: 磁盘残留孤立 `.vpa` 文件无迹可查。
- **处置动作**: `EXPLICIT_ERROR`（收窄 `on Exception` 并写 `AppDiagnostics`）
- **Stage 5 所需测试**: 回滚删除失败诊断测试。

#### `DEF-077` — `createAdditionalVault` 失败时 UI 静默无反馈
- **ID**: `DEF-077`
- **位置**: `lib/ui/screens/home_shell.dart:281-284`、`lib/ui/screens/settings_screen.dart:148-151`（联动 `app_providers.dart:1364-1366`）
- **主类别 / 副标签**: `D1`（D1-b） / —
- **当前危害 / 移除风险 / 置信度**: `Medium` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: `createAdditionalVault` 捕获全部异常写入 `state.errorMessage` 后返回，而 `HomeShell` 与 `SettingsScreen` 均既不检查返回值也不监听 `session.errorMessage`。
- **证据类型**: 调用图 / 故障场景
- **无效或有害的因果证明**: 新建第二保险库失败时弹窗直接关闭，用户看到“无事发生”。
- **处置动作**: `EXPLICIT_ERROR`（让 `createAdditionalVault` 返回错误字符串并在 UI 弹 SnackBar/错误提示）
- **Stage 5 所需测试**: Widget 测试验证新建保险库失败时弹出错误提示。

#### `DEF-078` — 快速 PIN 长度/空白校验在 `SettingsScreen` 与 `VaultRepository` 双层重复
- **ID**: `DEF-078`
- **位置**: `lib/ui/screens/settings_screen.dart:274-277`（vs `lib/core/storage/vault_repository.dart:874-877`）
- **主类别 / 副标签**: `D3` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 无
- **现状代码摘要**: 两处硬编码相同的 `pin.length < 4 || pin.length > 16 || pin.trim().isEmpty` 规则，且设置页已消费 `enableQuickPin` 返回错误。
- **证据类型**: 调用图 / 支配条件
- **无效或有害的因果证明**: 同一校验规则跨层重复，后续修改易产生口径分裂。
- **处置动作**: `CONSOLIDATE`（抽取共享校验器或统一由 Repository 返回本地化错误）
- **Stage 5 所需测试**: 3 位或全空白 PIN 拒绝对话框单测。

#### `DEF-079` — `totp_import_sheet.dart` 无 `await` 间隙的冗余 `context.mounted` 检查
- **ID**: `DEF-079`
- **位置**: `lib/ui/widgets/totp_import_sheet.dart:254, 262, 385`
- **主类别 / 副标签**: `D6` / `D2`
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 7 条（仅 `await` 后为红线；此处均在同步路径或被 `:360` 支配）
- **现状代码摘要**: `:254, 262` 前面仅执行同步 `TotpService.parseImportPayload` 且 `:250` 已使用 `context`；`:385` 前面 `:360` 已刚校验过 `!context.mounted` 且中间无 `await`。
- **证据类型**: 支配条件
- **无效或有害的因果证明**: 冗余生命周期补丁，`:385` 绝对不可达。
- **处置动作**: `REMOVE`
- **Stage 5 所需测试**: `flutter analyze` 与 TOTP 导入测试。

#### `DEF-080` — 同步回调中 4 处无 `await` 的冗余 `mounted` 检查
- **ID**: `DEF-080`
- **位置**: `lib/ui/widgets/new_item_picker.dart:62`、`lib/ui/screens/unlock_screen.dart:86`、`lib/ui/screens/home_shell.dart:326`、`lib/ui/widgets/item_list_pane.dart:70`
- **主类别 / 副标签**: `D6` / —
- **当前危害 / 移除风险 / 置信度**: `Low` / `Low` / `Confirmed`
- **信任边界**: 内部
- **涉及红线**: 第四章第 7 条
- **现状代码摘要**: `new_item_picker.dart:62` 在同步 `pop` 后且后面无继续使用 `context`；`unlock_screen.dart:86` 在同步 `ref.listen` 回调内（保留 `:89` 回调内异步帧后检查）；`home_shell.dart:326` 与 `item_list_pane.dart:70` 在已正确 `dispose` 解绑的同步按键回调首行。
- **证据类型**: 调用图 / 控制流
- **无效或有害的因果证明**: 无异步挂起点，属冗余守卫。
- **处置动作**: `REMOVE`
- **Stage 5 所需测试**: `flutter analyze` 与桌面快捷键/解锁/新建弹窗测试。

---

## 五、端到端链路追踪表（L1–L5）

### L1：启动 → 解锁 → 自动锁定 → 清理内存

| 层级 | 文件与位置 | 校验与保护 | 吞错 / 静默降级 / 隐患 |
| --- | --- | --- | --- |
| 1. 入口 | `main.dart:16-98` | 生命周期监听、`HardwareKeyboard`、Windows 可见性监听、锁屏 `popUntil` 清栈 | `:81` `lockAll()` 未 await/catch；`:76, 79` 使用墙钟 `DateTime.now()` 而非单调 `Stopwatch` |
| 2. 设置与会话初始化 | `app_providers.dart:200-251, 968-1107`；`boot_session_service.dart:101-181` | 加载偏好、同步自启/`flagSecure`、比对 OS Boot ID（Fail-Closed） | `:987` `_init()` 与 `:201` `_load()` 无 `try/catch`（异常卡死 `loading`）；`:1093` 空 catch；`boot_session_service:130` 裸 catch 缺诊断 |
| 3. 密码 / PIN / 生物识别解锁 | `app_providers.dart:1369-1599`；`vault_repository.dart:487-982`；`native_crypto.dart`；`windows_tpm_keystore.cpp`；`HardwareKeystoreManager.kt` | `KdfParams.validate()`、AEAD AAD、`verifyHeaderAadHash`、5 次 PIN 锁定、`BootSession` 重启拦截、`CryptoObject` 强生物认证 | `native_crypto:197` 静默回退纯 Dart；`sqlcipher:171` 缺 `header_aad_sha256` 放行；`windows_tpm_keystore:280` 静默降级 `software_cng`；`app_providers:2322` 回退裸 DEK；`:1287`、`1569` 空 catch |
| 4. 自动锁定触发 | `main.dart:56-86`；`app_providers.dart:1109-1197`；`windows_idle_monitor.dart`；`flutter_window.cpp:916-927` | 操作计时 + Windows 15s 全系统键鼠空闲 + `WTS_SESSION_LOCK` + `PBT_APMSUSPEND` | `windows_idle_monitor:60` 裸 catch 回退 `appIdle`；`app_providers:998, 1007, 1141` `unawaited(lockAll())` |
| 5. 锁屏内存清理 | `app_providers.dart:1199-1256`；`platform_bridge.dart:401-424, 469` | 关闭 SQLCipher、`VaultCrypto.zeroize(dek)`、清空列表与缓存、清剪贴板与 Autofill 缓存 | `platform_bridge:408, 423, 469` 空 catch；`lockAll()` 未清空 `pendingAutofillSave`（含明文密码）与 `pendingBrowserPairing` |

### L2：网页表单 → 返回凭据

| 层级 | 文件与位置 | 校验与保护 | 吞错 / 静默降级 / 隐患 |
| --- | --- | --- | --- |
| 1. 网页 DOM (T4) | `browser_extension/content.js` | 可见性过滤、排除验证码/搜索框、`Email > Phone > Username` 优先、5s 提交冷却 | `maybeCaptureSubmit` (`:263-267`) Chrome 回调未读 `lastError` |
| 2. Popup UI | `browser_extension/popup.js` | `sendMessage` 检查 `lastError`、检查锁定态与 `res.ok` | `:43` `tabsQuery` 漏检 `lastError`；`:116, 265` 吞掉剪贴板失败却报成功；`:146, 164` 无异常保护 |
| 3. 扩展后台 (T3) | `browser_extension/background.js` | `sender.tab` 拦截越权、`^https?://` 校验、15s RPC 超时、`allFrames: true` 注入 | `:44, 68` 漏检 `lastError`；`:237` `port.onMessage` 吞异常致挂起；`:544` `GET_STATUS` 吞错；`:629, 642` 吞注入错 |
| 4. 扩展加密层 | `browser_extension/crypto_ipc.js` | X25519 全零拦截、常量时间比较、严格递增 `seq` 与双向 AAD | 0 处吞错（但在 `background.js:237` 被上层吞掉） |
| 5. NMH 桥 (T2) | `rust/vaultpass_nmh/src/main.rs` | 同用户 SID 管道定位、`1..=1MB` 帧长限制、管道断连主动 `exit(0)` | `connect_desktop_pipe` 吞 OS 错误；5 处 `let _ =`；`read_ev.is_null()` 致只写不读无限超时；帧错误退出码为 `0` |
| 6. Named Pipe & 桥 (T1) | `windows_ipc_pipe.cpp`、`flutter_window.cpp`、`platform_bridge.dart` | SDDL 当前用户隔离、`PIPE_REJECT_REMOTE_CLIENTS`、1MB 上限、防死锁 `Stop()` | `AcceptLoop:342` 失权降级无首实例标志；`PushEvent:107` 满 256 丢包；`flutter_window:658` 忽略写结果；`platform_bridge:378` 空 catch |
| 7. IPC 服务端 (T1) | `browser_ipc_protocol.dart` | X25519 全零拦截、常量时间 HMAC、防重放序号、严格公共后缀与跨 IP 拦截 | `get_credential:712` 空 URL 跳过域名校验；`app_providers:1053` `unawaited` 无报错兜底 |

### L3：Android 系统自动填充

| 层级 | 文件与位置 | 校验与保护 | 吞错 / 静默降级 / 隐患 |
| --- | --- | --- | --- |
| 1. 缓存同步 | `app_providers.dart:2217`、`platform_bridge.dart:443-470` | 仅同步非删除/归档且有密码条目、`AutofillSessionStore` 仅驻留内存 | `platform_bridge:462, 469` 吞通道错；仅提取主 URL 单域名 |
| 2. 视图解析 (T9) | `AssistStructureParser.kt` | `autofillType`、输入类型/提示启发式识别 | 盲信任意原生 App 的 `node.webDomain` |
| 3. 匹配与填充 (T9) | `VaultPassAutofillService.kt`、`AutofillSessionStore.kt`、`InlineSuggestionHelper.kt` | 未解锁强制 `setAuthentication`；`FLAG_MUTABLE`（认证）/ `FLAG_IMMUTABLE`（归属/保存）；内联建议 | `DEF-072` 缺 19+ 公共后缀/无 IP 拦截/弱包名子串直发；`DEF-066` 死 `SDK_INT >= M`；`InlineSuggestionHelper:57` 吞 `Throwable` |
| 4. TOTP / 选择回传 (T10) | `AutofillTotpBridgeActivity.kt`、`TotpGenerator.kt`、`AutofillAuthActivity.kt`、`MainActivity.kt` | 非导出 Bridge Activity、`FLAG_SECURE`、`EXTRA_IS_SENSITIVE` | `TotpGenerator:60` 吞错跳过复制；**`MainActivity` (`exported="true"`) 未校验调用方即响应 `EXTRA_AUTOFILL_MODE` 并回传明文密码** |
| 5. 保存流程 | `VaultPassAutofillService.kt:255-297`、`MainActivity.kt:156`、`home_shell.dart:119` | `AutofillSessionStore.getPendingSave()` 防外部 Intent 伪造凭据注入 | `platform_bridge:546, 555` 吞通道错 |

### L4：WebDAV 增量同步

| 层级 | 文件与位置 | 校验与保护 | 吞错 / 静默降级 / 隐患 |
| --- | --- | --- | --- |
| 1. 状态与拉取 | `app_providers.dart:2484-2564`、`webdav_sync_service.dart:902-983` | 单飞锁、并发锁屏校验、DEK 复制与 `zeroize`、HTTPS 强制、目录穿越校验 | `RemoteSyncManifest.fromJson` 静默兜底 (`DEF-019`)；`syncVault` 200 空体覆写 (`DEF-020`) |
| 2. 解密与合并 | `vault_crypto.dart`、`hlc.dart`、`hlc_merge.dart` | `.vpi` AEAD AAD、字段级 HLC LWW、SHA-256 变更比对 | `HlcClock.receive` 缺时钟偏移上限；`effectiveItemHlc` 对非空坏 HLC 降级 (`DEF-024`)；`VaultItem.fromJson` 静默兜底 (`DEF-030`) |
| 3. 附件与落盘 | `webdav_sync_service.dart:1089-1301`、`sqlcipher_vault_store.dart` | `_validateSafeId`、`PRAGMA key`、事务与乐观锁 `If-Match`/412 重试 | 下载 `.vpa` 无大小上限且写盘前未校验 AEAD/SHA-256；`ROLLBACK`/`.bak` 空 catch；`_rowToItem` 静默兜底 (`DEF-012`) |

### L5：导入 / 导出 / 恢复（含附件）

| 层级 | 文件与位置 | 校验与保护 | 吞错 / 静默降级 / 隐患 |
| --- | --- | --- | --- |
| 1. UI 与备份解析 | `import_export_dialogs.dart`、`backup_service.dart` | 导出重验主密码与锁屏复核、二进制后缀拦截、50 MB 限制、加密 JSON 拒绝 | `decodeTextBytes` 静默乱码替换 (`DEF-027`)；`_parseVaultPassJsonItems` 裸 catch；`.vpx` 导出未含 `.vpa` 附件；服务层缺大小/条数上限 |
| 2. 附件加密存储 | `attachment_store.dart` | `_validateSafeId`、50 MB 上限、`VPATT001`、64KB 分块 AAD、全文件 SHA-256、无尾随未认证字节 | 4 处 `.tmp` 清理空 catch (`DEF-014`)；`encryptBytes` 漏检 `chunkSize` |
| 3. 恢复持久化 | `vault_repository.dart:984-1159` | ID 冲突检测、重加密附件绑定新 `vaultId` AAD | `shouldPreserveId: true` 写 `.vpa` 未校验；`!shouldPreserveId` 暂存路径冲突可覆盖同 `att.id` 附件；`listVaults` 吞错风险 (`DEF-006`) |

---

## 六、已验证有效并予以保留的防线清单（白名单核验）

1. **Rust FFI 边界与锁页清零**（`rust/vaultpass_crypto/src/lib.rs:28-538`）：全部 `extern "C"` 入口严格校验空指针、长度与 KDF 参数；`LockedSecretBuf` 实现 `VirtualLock`/`mlock` + `Drop` 自动 `zeroize`；0 处 `unwrap` / `let _ =`。
2. **`KdfParams.validate()` 与密码学清零**（`vault_crypto.dart:40-64, 536-694`）：严格限定 Argon2id 参数区间；`finally`/`catch` 块在抛错前覆写 `kek`、`dek`、`plainBytes`。
3. **SQLCipher 启动与密文校验**（`sqlcipher_vault_store.dart:45-66`）：强制 32B 密钥、`PRAGMA cipher = 'sqlcipher'`、`PRAGMA legacy = 4` 并立即验证 `sqlite_master`。
4. **附件分块 AEAD 与路径穿越校验**（`attachment_store.dart:27-31, 118-132, 582-704`）：严格正则校验 ID、Aad 绑定分块序号/总数/末块标记与头哈希、检测未认证尾随字节及全文件 SHA-256。
5. **`BootSessionService` 重启防绕过**（`boot_session_service.dart:137-193`、`app_providers.dart:404-420`）：未知平台、时钟漂移 >120s、设置未加载均 Fail-Closed 拦截快捷解锁。
6. **WebDAV TLS 与路径安全**（`webdav_sync_service.dart:64-103`）：公网强 HTTPS、私有网段白名单、`..` 拦截与 `_validateSafeId` URI 校验。
7. **IPC T1 密码学与严格域名匹配**（`browser_ipc_protocol.dart:226-1112`、`crypto_ipc.js`）：拒绝全零 X25519 公钥、常量时间校验、严格递增序号防重放、双向 AAD 与公共后缀/跨 IP 拦截。
8. **Win32 Runner 红线不变量**：`windows/CMakeLists.txt:42-44` 开启 `/W4 /WX /wd4100` 与 `_HAS_EXCEPTIONS=0`；纯 ASCII + `\uXXXX`；不在 `OnCreate()` 强开 `WDA_EXCLUDEFROMCAPTURE`；`Local\VaultPass_SingleInstance_Mutex_v1` 互斥；`normal_placement_` 与 `assistant_rect_` 解耦；`EnglishImeGuard`（`imm32.lib`）覆盖全部主密码框；`windows_ipc_pipe.cpp` SDDL 隔离与无死锁 `Stop()`。
9. **Android 安全与扩展防线**：`FLAG_SECURE`、`allowBackup="false"`、`BIOMETRIC_STRONG` + `CryptoObject` + 生物特征变更失效；`AutofillService` 认证 `FLAG_MUTABLE` 与归属/保存 `FLAG_IMMUTABLE` 正确区分；`isFirefox` 跨浏览器分支、`allFrames: true` 幂等注入与扩展最小化 Manifest 权限。
10. **异步生命周期 `mounted` 检查**：除 `DEF-079`/`DEF-080` 之外的 `await` 后 `mounted` 检查及窗口隐藏暂停 TOTP `Timer.periodic` 均有效保留。

---

## 七、缺失防御清单（不在 D1–D8 清理范围，供单独立项）

| 优先级 | 编号 | 位置 | 缺失防御描述 |
| :---: | --- | --- | --- |
| **CRITICAL** | `MISS-01` | `MainActivity.kt:69-82, 179-190`、`AndroidManifest.xml:15-16` | **T10**：`MainActivity` 为 `exported="true"` 且未校验调用方或一次性令牌即响应 `EXTRA_AUTOFILL_MODE`；恶意第三方 App 可直接 `startActivityForResult` 伪造 `vp_web_domain` 并在用户点击填充后通过 `setResult` 获取明文账密 |
| **HIGH** | `MISS-02` | `AssistStructureParser.kt:41-43` | **T9**：未区分可信浏览器与普通第三方 App，盲信任意原生 App 自声明的 `node.webDomain` |
| **HIGH** | `MISS-03` | `windows/runner/windows_ipc_pipe.cpp:342-345` | **T1**：`CreateNamedPipeW(FILE_FLAG_FIRST_PIPE_INSTANCE)` 返回 `ERROR_ACCESS_DENIED` 后降级重试打开非首实例，应 Fail-Closed 中止 |
| **HIGH** | `MISS-04` | `lib/core/sync/hlc.dart:156-180` | **§4.2.4**：`HlcClock.receive()` 缺少物理时钟超前上限（如 10 分钟），恶意/异常远端 HLC 可永久拉偏本地逻辑时钟 |
| **HIGH** | `MISS-05` | `webdav_sync_service.dart:695-716, 1111-1135`、`vault_repository.dart:1057-1063` | 下载 `.vpa` / HTTP 响应体前缺 50 MB 大小上限；且恢复/同步写盘 `.vpa` 前未校验 `VPATT001` 头部、分块 AEAD 与 SHA-256 |
| **HIGH** | `MISS-06` | `vault_repository.dart:1085-1111` | `shouldPreserveId == false` 时将新恢复附件暂存在 `safeOrigId` 路径并在 `finally` 删除，若本地已存在同 ID 保险库和同 `att.id` 附件会造成误覆盖与误删 |
| **MEDIUM** | `MISS-07` | `browser_extension/background.js:725-740` | **T3**：`SAVE_CREDENTIAL` 固定取 `sender.tab.url`（顶帧）而未校验 `sender.url`（实际提交表单的 iframe）及 `sender.id === api.runtime.id` |
| **MEDIUM** | `MISS-08` | `browser_extension/background.js:219-221, 452-454` | `ensureConnected` 与 `confirmPairingCode` 缺少超时守卫 |
| **MEDIUM** | `MISS-09` | `lib/core/ipc/browser_ipc_protocol.dart:712` | **T1**：`get_credential` 在 `params['url']` 为空字符串时跳过 `itemMatchesUrl` 校验直接返回密码 |
| **MEDIUM** | `MISS-10` | `lib/state/app_providers.dart:1217-1245` | `lockAll()` 未清理 `pendingAutofillSave`（含明文密码）与 `pendingBrowserPairing` |
| **MEDIUM** | `MISS-11` | `lib/core/platform/clipboard_image_reader.dart:98-119` | **T7**：`_wrapDibAsBmp` 未校验 `biClrUsed` 上界，恶意 DIB 头可导致 32 位 `bfOffBits` 整数溢出 |
| **MEDIUM** | `MISS-12` | `lib/core/storage/sqlcipher_vault_store.dart:176-201` | 缺少 `schema_version > currentSchemaVersion` 前向兼容拦截，旧端打开新库保存会静默降级版本号 |
| **MEDIUM** | `MISS-13` | `lib/core/storage/attachment_store.dart:287-303` | `encryptBytes` 缺少 `encryptFile` 同款 `1024 <= chunkSize <= 1MB` 校验 |
| **MEDIUM** | `MISS-14` | `TotpGenerator.kt:113`、`item_editor_screen.dart:806-808` | `TotpGenerator.kt:113` `getItemAt(0)` 未判 `itemCount > 0`；`item_editor_screen.dart:808` `await` 返回后操作 `field.controller` 前缺 `mounted` 检查 |
| **LOW** | `MISS-15` | `main.dart:76, 79`、`windows_clipboard.dart:183-185`、`main.cpp:17-30, 54-60`、`webdav_sync_service.dart:846-870`、`backup_service.dart`、`import_export_dialogs.dart:398-403` | 后台锁屏应用单调时钟；检查 Windows 剪贴板隐私标志注册返回值；`CreateMutexW` 失败处理与 `CoUninitialize`；`.vpi` `v == 2` 与内外部 `itemHlc` 一致性；服务层导入大小上限；`.vpx` 备份未打包 `.vpa` 附件；`qr_scanner_screen.dart:42` 读图权限异常未提示 |

---

## 八、`NEEDS_RUNTIME_VERIFICATION` 清单

| ID | 位置 | 待运行时验证事项 |
| --- | --- | --- |
| `DEF-062` | `windows/runner/windows_ipc_pipe.cpp:104-115` | 高并发 IPC 下 `pending_events_` 达 256 上限时的实际队列行为；需实测背压并决定改为断开连接或显式背压错误 |

---

## 九、100% 文件覆盖矩阵（97 个生产文件）

> 跳过自动生成的 `lib/l10n/app_localizations*.dart` 与 `test/`（Q2），跳过 Batch H（Q8）。

<details>
<summary>点击展开完整 97 个生产文件逐一审阅矩阵（100% Reviewed）</summary>

| 批次 | 文件 | 行数 | 状态 |
| :---: | --- | ---: | :---: |
| A | `lib/core/crypto/vault_crypto.dart` | 696 | Reviewed |
| A | `lib/core/crypto/native_crypto.dart` | 553 | Reviewed |
| A | `rust/vaultpass_crypto/src/lib.rs` | 781 | Reviewed |
| A | `lib/core/storage/vault_repository.dart` | 1,224 | Reviewed |
| A | `lib/core/storage/sqlcipher_vault_store.dart` | 429 | Reviewed |
| A | `lib/core/storage/attachment_store.dart` | 706 | Reviewed |
| A | `lib/core/security/boot_session_service.dart` | 200 | Reviewed |
| B | `lib/core/sync/webdav_sync_service.dart` | 1,503 | Reviewed |
| B | `lib/core/sync/hlc.dart` | 181 | Reviewed |
| B | `lib/core/sync/hlc_merge.dart` | 342 | Reviewed |
| B | `lib/core/import_export/backup_service.dart` | 2,671 | Reviewed |
| B | `lib/core/models/vault_models.dart` | 1,001 | Reviewed |
| B | `lib/core/models/login_templates.dart` | 769 | Reviewed |
| B | `lib/core/utils/text_encoding_repair.dart` | 141 | Reviewed |
| B | `lib/core/utils/chinese_sort.dart` | 963 | Reviewed |
| C | `lib/state/app_providers.dart` | 2,715 | Reviewed |
| C | `lib/main.dart` | 264 | Reviewed |
| C | `lib/core/app_info.dart` | 6 | Reviewed |
| C | `lib/core/security/password_audit.dart` | 359 | Reviewed |
| C | `lib/core/security/password_generator.dart` | 448 | Reviewed |
| C | `lib/core/security/breach_check_service.dart` | 145 | Reviewed |
| C | `lib/core/security/eff_wordlist.dart` | 495 | Reviewed |
| C | `lib/core/totp/totp_service.dart` | 464 | Reviewed |
| C | `lib/core/totp/qr_image_decoder.dart` | 77 | Reviewed |
| D | `lib/core/platform/platform_bridge.dart` | 673 | Reviewed |
| D | `lib/core/platform/windows_clipboard.dart` | 252 | Reviewed |
| D | `lib/core/platform/windows_idle_monitor.dart` | 64 | Reviewed |
| D | `lib/core/platform/clipboard_image_reader.dart` | 123 | Reviewed |
| D | `lib/core/ipc/browser_ipc_protocol.dart` | 1,113 | Reviewed |
| D | `lib/core/ipc/browser_extension_registrar.dart` | 197 | Reviewed |
| E | `windows/CMakeLists.txt` | 129 | Reviewed |
| E | `windows/runner/CMakeLists.txt` | 42 | Reviewed |
| E | `windows/runner/flutter_window.cpp` | 931 | Reviewed |
| E | `windows/runner/flutter_window.h` | 96 | Reviewed |
| E | `windows/runner/main.cpp` | 75 | Reviewed |
| E | `windows/runner/resource.h` | 16 | Reviewed |
| E | `windows/runner/utils.cpp` | 69 | Reviewed |
| E | `windows/runner/utils.h` | 19 | Reviewed |
| E | `windows/runner/win32_window.cpp` | 288 | Reviewed |
| E | `windows/runner/win32_window.h` | 102 | Reviewed |
| E | `windows/runner/windows_ipc_pipe.cpp` | 413 | Reviewed |
| E | `windows/runner/windows_ipc_pipe.h` | 83 | Reviewed |
| E | `windows/runner/windows_tpm_keystore.cpp` | 347 | Reviewed |
| E | `windows/runner/windows_tpm_keystore.h` | 37 | Reviewed |
| E | `rust/vaultpass_nmh/src/main.rs` | 377 | Reviewed |
| E | `browser_extension/background.js` | 754 | Reviewed |
| E | `browser_extension/content.js` | 313 | Reviewed |
| E | `browser_extension/crypto_ipc.js` | 408 | Reviewed |
| E | `browser_extension/popup.js` | 270 | Reviewed |
| E | `browser_extension/manifest.json` | 36 | Reviewed |
| E | `browser_extension/manifest.firefox.json` | 45 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/MainActivity.kt` | 325 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/security/HardwareKeystoreManager.kt` | 298 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/autofill/AssistStructureParser.kt` | 124 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/autofill/AutofillAuthActivity.kt` | 95 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/autofill/AutofillSessionStore.kt` | 125 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/autofill/AutofillTotpBridgeActivity.kt` | 93 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/autofill/InlineSuggestionHelper.kt` | 61 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/autofill/TotpGenerator.kt` | 131 | Reviewed |
| F | `android/app/src/main/kotlin/com/vaultpass/app/autofill/VaultPassAutofillService.kt` | 305 | Reviewed |
| F | `android/app/src/main/AndroidManifest.xml` | 66 | Reviewed |
| F | `android/app/src/main/res/xml/autofill_service_config.xml` | 4 | Reviewed |
| F | `ios/Runner/AppDelegate.swift` | 16 | Reviewed |
| F | `ios/Runner/SceneDelegate.swift` | 6 | Reviewed |
| F | `macos/Runner/AppDelegate.swift` | 13 | Reviewed |
| F | `macos/Runner/MainFlutterWindow.swift` | 19 | Reviewed |
| F | `linux/runner/main.cc` | 6 | Reviewed |
| F | `linux/runner/my_application.cc` | 129 | Reviewed |
| F | `linux/runner/my_application.h` | 21 | Reviewed |
| F | `linux/runner/CMakeLists.txt` | 26 | Reviewed |
| G | `lib/ui/screens/audit_screen.dart` | 220 | Reviewed |
| G | `lib/ui/screens/browse_screen.dart` | 74 | Reviewed |
| G | `lib/ui/screens/home_shell.dart` | 1,409 | Reviewed |
| G | `lib/ui/screens/item_detail_screen.dart` | 17 | Reviewed |
| G | `lib/ui/screens/item_editor_screen.dart` | 1,121 | Reviewed |
| G | `lib/ui/screens/login_template_picker_screen.dart` | 249 | Reviewed |
| G | `lib/ui/screens/onboarding_screen.dart` | 325 | Reviewed |
| G | `lib/ui/screens/password_generator_screen.dart` | 288 | Reviewed |
| G | `lib/ui/screens/qr_scanner_screen.dart` | 143 | Reviewed |
| G | `lib/ui/screens/settings_screen.dart` | 2,152 | Reviewed |
| G | `lib/ui/screens/totp_screen.dart` | 256 | Reviewed |
| G | `lib/ui/screens/unlock_screen.dart` | 701 | Reviewed |
| G | `lib/ui/screens/webdav_config_screen.dart` | 278 | Reviewed |
| G | `lib/ui/widgets/category_icon.dart` | 267 | Reviewed |
| G | `lib/ui/widgets/dashboard_pane.dart` | 573 | Reviewed |
| G | `lib/ui/widgets/english_ime_guard.dart` | 68 | Reviewed |
| G | `lib/ui/widgets/floating_assistant_view.dart` | 569 | Reviewed |
| G | `lib/ui/widgets/import_export_dialogs.dart` | 574 | Reviewed |
| G | `lib/ui/widgets/item_detail_pane.dart` | 1,045 | Reviewed |
| G | `lib/ui/widgets/item_list_pane.dart` | 603 | Reviewed |
| G | `lib/ui/widgets/new_item_picker.dart` | 673 | Reviewed |
| G | `lib/ui/widgets/sidebar_nav.dart` | 728 | Reviewed |
| G | `lib/ui/widgets/totp_import_sheet.dart` | 543 | Reviewed |
| G | `lib/ui/widgets/webdav_restore_dialog.dart` | 341 | Reviewed |
| G | `lib/ui/theme/app_theme.dart` | 118 | Reviewed |
| G | `lib/l10n/app_language.dart` | 60 | Reviewed |
| G | `lib/l10n/l10n.dart` | 169 | Reviewed |

</details>

---

## 十、分批清理路线图（Stage 5 审批后执行）

| 批次 | 目标与依赖 | 纳入条目（`DEF-XXX`） |
| --- | --- | --- |
| **R1：零风险移除** | 清理 `kIsWeb`、死 `SDK_INT >= M`、无调用函数、同步冗余 `mounted` 及无作用校验 | `DEF-002`, `DEF-009`, `DEF-015`, `DEF-017`, `DEF-018`, `DEF-025`, `DEF-046`, `DEF-066`, `DEF-074`, `DEF-079`, `DEF-080`（11 项） |
| **R2：错误显式化** | 先落地 `AppDiagnostics`（脱敏内存环形缓冲，Q5），再按模块推进 `EXPLICIT_ERROR` | `DEF-004`, `DEF-005`, `DEF-006`, `DEF-007`, `DEF-008`, `DEF-012`, `DEF-013`, `DEF-014`, `DEF-019`, `DEF-020`, `DEF-022`, `DEF-023`, `DEF-027`, `DEF-029`, `DEF-030`, `DEF-031`, `DEF-032`, `DEF-033`, `DEF-034`, `DEF-035`, `DEF-041`, `DEF-042`, `DEF-043`, `DEF-044`, `DEF-047`, `DEF-048`, `DEF-054`, `DEF-055`, `DEF-056`, `DEF-057`, `DEF-058`, `DEF-059`, `DEF-061`, `DEF-067`, `DEF-070`, `DEF-071`, `DEF-073`, `DEF-075`, `DEF-076`, `DEF-077`（40 项） |
| **R3：核心缺陷与降级修复** | 须二次审阅；优先修复扩展挂起/`lastError`、`verifyHeaderAadHash` Fail-Open、TPM/Android 剪贴板/生物识别降级、Autofill 后缀 | `DEF-001`, `DEF-011`, `DEF-024`, `DEF-036`, `DEF-038`, `DEF-040`, `DEF-051`, `DEF-052`, `DEF-053`, `DEF-060`, `DEF-063`, `DEF-068`, `DEF-069`, `DEF-072`（14 项） |
| **R4：跨层重复收敛** | 依据 L1–L5 链路表收口 | `DEF-021`, `DEF-028`, `DEF-078`（3 项） |
| **R5：v1.x 历史兼容清理** | 依据 Q6（仅保 `>= v2.0.0`），移除前先确认迁移公告与旧 fixture 测试 | `DEF-003`, `DEF-010`, `DEF-026`（3 项） |
| **留档不清理** | 确认有效保留 / 待运行时压测 | 保留：`DEF-016`, `DEF-037`, `DEF-039`, `DEF-045`, `DEF-049`, `DEF-050`, `DEF-064`, `DEF-065`（8 项）；待测：`DEF-062`（1 项） |

---

## 十一、附件索引

- 扫描脚本：[`docs/audit/scan_defensive_patterns.ps1`](audit/scan_defensive_patterns.ps1)
- 全库模式扫描明细 CSV（623 条）：[`docs/audit/defensive_patterns.csv`](audit/defensive_patterns.csv)
- Dart 基线 `flutter analyze` 输出：[`docs/audit/analyze_baseline.txt`](audit/analyze_baseline.txt)
- Dart 临时加严 lint 输出：[`docs/audit/analyze_strict.txt`](audit/analyze_strict.txt)
- Rust 静态检查输出：[`docs/audit/rust_clippy.txt`](audit/rust_clippy.txt)
- 测试与覆盖率摘要：[`docs/audit/flutter_test_coverage.txt`](audit/flutter_test_coverage.txt)
- 未覆盖的 Dart 防御模式线索（93 条）：[`docs/audit/uncovered_defensive_branches.txt`](audit/uncovered_defensive_branches.txt)
- Android Lint 执行日志：[`docs/audit/android_lint.txt`](audit/android_lint.txt)
