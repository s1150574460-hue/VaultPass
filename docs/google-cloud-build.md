# VaultPass Google Cloud Build 自动化测试、构建与打包指南

本仓库已配置好 **Google Cloud Build** 流水线（[`cloudbuild.yaml`](../cloudbuild.yaml)）及专用工具链镜像（[`cloudbuild/Dockerfile.builder`](../cloudbuild/Dockerfile.builder)），用于自动完成**质量测试 + Android 原生 Rust 加密库交叉编译 + Android APK/AAB 打包 + 浏览器扩展双版本打包 + SHA-256 校验**。

---

## 平台分工说明

| 平台 / 任务 | 执行位置 | 说明 |
| --- | --- | --- |
| **版本号一致性 + 扩展 JS 校验 + Rust `vaultpass_crypto` 测试 + `flutter analyze` + `flutter test`** | Google Cloud Build | 运行于 Linux Docker 容器，自动执行全部测试门禁 |
| **Android 3 ABI (`arm64-v8a` / `armeabi-v7a` / `x86_64`) `libvaultpass_crypto.so` + APK / AAB** | Google Cloud Build | 容器内预装 NDK `28.2.13676358` 与 Flutter `3.50.1` |
| **Chromium/Edge & Firefox 浏览器扩展打包 + `SHA256SUMS-cloud.txt`** | Google Cloud Build | 输出到 `dist/cloud/` 并可自动上传到 GCS 存储桶 |
| **按需高配 Linux 远程编译 / 开发机（`vaultpass-dev`）** | Compute Engine (`us-central1-a`) | `c3-standard-8`（8 vCPU / 32 GB），复用 `vaultpass-builder:flutter-3.50.1-ndk28` 进行高速交互编译、Rust/Android 构建与 Remote SSH 开发 |
| **iOS (`.ipa`) & macOS (`.dmg`)** | GitHub Actions（[apple-build.yml](../.github/workflows/apple-build.yml)） | 详见 [apple-cloud-build.md](./apple-cloud-build.md)（GCP Cloud Build 无 macOS 构建池） |
| **Windows x64 安装包 & 便携版 / `vaultpass-nmh`** | 本机 Windows（或后续接 GitHub Actions `windows-latest`） | 依赖 MSVC 与 Inno Setup；Linux 容器中自动跳过 `rust/vaultpass_nmh` |

---

## 1. 一次性 GCP 环境准备

在本地或 Cloud Shell 登录 `gcloud` 并设置项目后，启用所需 API 并创建 Artifact Registry Docker 仓库（以及可选的产物存储桶）：

```bash
export PROJECT_ID="<你的-GCP-Project-ID>"
export REGION="us-central1"
export AR_REPO="vaultpass"
export ARTIFACTS_BUCKET="<你的产物存储桶名称>"

gcloud config set project "$PROJECT_ID"

# 1) 启用 Cloud Build、Artifact Registry（及可选 Secret Manager）
gcloud services enable \
  cloudbuild.googleapis.com \
  artifactregistry.googleapis.com \
  secretmanager.googleapis.com

# 2) 创建存放 builder 镜像的 Artifact Registry Docker 仓库
gcloud artifacts repositories create "$AR_REPO" \
  --repository-format=docker \
  --location="$REGION" \
  --description="VaultPass Cloud Build toolchain images"

# 3) （可选）创建保存 APK/AAB/扩展产物的 GCS 存储桶
gcloud storage buckets create "gs://$ARTIFACTS_BUCKET" \
  --location="$REGION" \
  --uniform-bucket-level-access
```

---

## 2. 构建并缓存 Builder 工具链镜像

首次运行前（或升级 Flutter / Android NDK 版本时），先在 Cloud Build 上构建并推送 `vaultpass-builder` 镜像（预装 Ubuntu 24.04、Java 17、Android SDK 36 + NDK 28.2、Flutter 3.50.1、Rust stable + 3 个 Android Target、Node.js）：

```bash
gcloud builds submit \
  --config=cloudbuild/cloudbuild.builder.yaml \
  --substitutions=_REGION=us-central1,_AR_REPO=vaultpass \
  .
```

> 构建完成后镜像会推送到 `us-central1-docker.pkg.dev/$PROJECT_ID/vaultpass/vaultpass-builder:flutter-3.50.1-ndk28`。后续业务构建直接复用该镜像，无需每次重复下载 SDK。

---

## 3. 手动触发测试 + 构建 + 打包

### 完整流程（测试 + 编译 Rust Android `.so` + APK + 浏览器扩展 + 上传 GCS）

```bash
gcloud builds submit \
  --config=cloudbuild.yaml \
  --substitutions=_ARTIFACTS_BUCKET=<你的产物存储桶名称> \
  .
```

构建成功后，在 `gs://<你的产物存储桶名称>/vaultpass/<BUILD_ID>/` 下会产出：
- `VaultPass-<version>-release.apk`
- `VaultPass-<version>-Browser-Extension.zip`（Chromium / Edge）
- `VaultPass-<version>-Browser-Extension-Firefox.zip`（Firefox，自动以 `manifest.firefox.json` 替换 `manifest.json`）
- `浏览器助手扩展安装说明.md`
- `SHA256SUMS-cloud.txt`

### 常用按需开关（Substitutions）

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `_REGION` | `us-central1` | Artifact Registry 所在区域 |
| `_AR_REPO` | `vaultpass` | Artifact Registry 仓库名 |
| `_BUILDER_TAG` | `flutter-3.50.1-ndk28` | Builder 镜像标签 |
| `_SKIP_TESTS` | `false` | 设为 `true` 可跳过测试步骤 |
| `_REBUILD_RUST_CRYPTO` | `true` | 是否重新交叉编译 Android 3 ABI `libvaultpass_crypto.so` |
| `_PACKAGE` | `true` | 是否执行 APK/AAB 与浏览器扩展打包 |
| `_BUILD_APK` | `true` | 是否输出 `.apk` |
| `_BUILD_AAB` | `false` | 设为 `true` 时额外构建 `.aab`（Google Play App Bundle） |
| `_GRADLE_MAX_HEAP` | `2G` | 临时限制 Gradle `-Xmx`，适配免费额度默认构建机（约 4GB 内存）；有高配配额时可取消 `E2_HIGHCPU_8` 注释并改大 |
| `_ARTIFACTS_BUCKET` | `''` | 留空时不上传 GCS；填入桶名即自动上传到 `gs://<bucket>/<_ARTIFACTS_PREFIX>/<BUILD_ID>/` |
| `_ARTIFACTS_PREFIX` | `vaultpass` | GCS 路径前缀 |

示例：
- **仅跑 CI 测试门禁（不打包）**：
  ```bash
  gcloud builds submit --config=cloudbuild.yaml \
    --substitutions=_REBUILD_RUST_CRYPTO=false,_PACKAGE=false .
  ```
- **同时构建 APK 与 AAB**：
  ```bash
  gcloud builds submit --config=cloudbuild.yaml \
    --substitutions=_BUILD_APK=true,_BUILD_AAB=true,_ARTIFACTS_BUCKET=<你的桶名> .
  ```

---

## 4. 配置 GitHub 自动触发器（Cloud Build Triggers）

在 GCP 控制台 **Cloud Build → Triggers** 中连接 GitHub 仓库后，推荐配置两条触发器：

1. **PR / 分支快速质检触发器**
   - 事件：Pull Request 或 Push 到 `main`
   - 配置文件：`cloudbuild.yaml`
   - 替换变量：`_REBUILD_RUST_CRYPTO=false`, `_PACKAGE=false`
2. **Tag 发版构建打包触发器**
   - 事件：Push tag 匹配 `^v.*`
   - 配置文件：`cloudbuild.yaml`
   - 替换变量：`_ARTIFACTS_BUCKET=<你的产物存储桶名称>`, `_BUILD_APK=true`, `_BUILD_AAB=true`（按需）

---

## 5. 可选：通过 Secret Manager 配置 Android Release 正式签名

当未配置签名密钥时，[`android/app/build.gradle.kts`](../android/app/build.gradle.kts) 会自动回退到 `debug` 签名，确保流水线可开箱即用。如需正式 Release 签名：

1. 将 `.jks` 签名文件转为 Base64 并存入 Secret Manager：
   ```bash
   # 生成 Base64（Linux/macOS）
   base64 -w 0 release.jks | gcloud secrets create VAULTPASS_ANDROID_KEYSTORE_BASE64 --data-file=-
   printf '%s' '<keystore密码>' | gcloud secrets create VAULTPASS_ANDROID_KEYSTORE_PASSWORD --data-file=-
   printf '%s' '<key别名>' | gcloud secrets create VAULTPASS_ANDROID_KEY_ALIAS --data-file=-
   printf '%s' '<key密码>' | gcloud secrets create VAULTPASS_ANDROID_KEY_PASSWORD --data-file=-
   ```
2. 授予 Cloud Build 服务账号 `roles/secretmanager.secretAccessor` 权限。
3. 取消 [`cloudbuild.yaml`](../cloudbuild.yaml) 中 `build-and-package` 步骤下的 `secretEnv` 与文件末尾 `availableSecrets` 的注释即可生效。[`scripts/cloudbuild/package_cloud.sh`](../scripts/cloudbuild/package_cloud.sh) 会在打包结束后自动清理临时生成的 `key.properties` 与 `.jks`。

---

## 6. 按需高配 Linux 远程编译 / 开发机（`vaultpass-dev`）

除 Cloud Build 自动流水线外，已在同一区域预置了按需启停的高配开发编译机 **`vaultpass-dev`**（与 Artifact Registry / GCS 同处 `us-central1`，跨服务零流量费）：

- **实例配置**：`us-central1-a` / `c3-standard-8`（8 vCPU、32 GB RAM）、100 GB `pd-balanced`、Ubuntu 24.04 LTS、`GVNIC` 网卡、临时公网 IP（关机释放无闲置 IP 费）。
- **环境复用**：通过 [`scripts/gcp/vm-startup.sh`](../scripts/gcp/vm-startup.sh) 预装 Docker 并拉取 `vaultpass-builder:flutter-3.50.1-ndk28`（本地 tag 为 `vaultpass-builder:latest`）。在 VM 内运行 `vp-builder` 即可使用与 Cloud Build 一致的工具链，同时挂载 `/opt/vp-cache/{pub-cache,gradle,cargo-registry,cargo-git}` 持久化缓存。
- **本地一键脚本**（[`scripts/gcp/dev-vm.ps1`](../scripts/gcp/dev-vm.ps1)）：

```powershell
# 查看状态、IP 与定时关机策略
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 status

# 开机并自动刷新 %USERPROFILE%\.ssh\config 中的 Host vaultpass-dev 别名
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 start

# 同步当前仓库代码到 VM 的 ~/workspace/vaultpass（自动排除 .git、build、dist、target、ephemeral 及密钥）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 sync

# 打开 SSH（也可直接在 VS Code / Antigravity Remote-SSH 连接 `vaultpass-dev`）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 ssh

# 拉取 ~/workspace/vaultpass/dist/cloud/* 到本地 dist\cloud\
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 pull-dist

# 用完立即关机（TERMINATED 仅保留磁盘存储费，无计算费用）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 stop
```

- **在 VM 的 `~/workspace/vaultpass` 中使用 `vp-builder`**：
  ```bash
  vp-builder bash scripts/cloudbuild/test_all.sh
  vp-builder bash scripts/cloudbuild/build_android_crypto.sh
  vp-builder bash scripts/cloudbuild/package_cloud.sh
  ```
- **三重防忘记关机保护**：
  1. **空闲自动关机**：`vaultpass-idle-shutdown.timer` 每 5 分钟巡检一次；开机 20 分钟后若无活跃 SSH 连接、`who` 登录、`vaultpass-builder` 容器且 1 分钟负载 `< 0.50`，连续空闲 30 分钟自动 `poweroff`。
  2. **VM 内定时兜底**：`/etc/cron.d/vaultpass-daily-stop` 每日 19:00 UTC（北京时间 03:00）关机。
  3. **GCP 平台级调度**：已绑定 `vaultpass-daily-stop-0300`（`0 3 * * *`，`Asia/Shanghai`）。如需跑超长任务，可执行 `dev-vm.ps1 keep-awake` 临时暂停自动关机，完成后再执行 `dev-vm.ps1 auto-shutdown` 恢复。
