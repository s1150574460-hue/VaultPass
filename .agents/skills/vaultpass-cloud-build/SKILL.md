---
name: vaultpass-cloud-build
description: >-
  Runs, debugs, and updates VaultPass Google Cloud Build pipelines (CI checks,
  Linux Rust/Flutter tests, Android 3-ABI libvaultpass_crypto.so cross-compilation,
  Android APK/AAB packaging, Chromium/Firefox browser extension ZIPs, and GCS
  artifact retrieval/SHA-256 verification) and the on-demand GCP remote build/dev
  VM (vaultpass-dev, scripts/gcp/dev-vm.ps1, scripts/gcp/vm-startup.sh, vp-builder).
  Use when working with cloudbuild.yaml, vaultpass-builder, Cloud Build logs,
  Linux CI test compatibility, or vaultpass-dev remote builds.
---

# VaultPass Google Cloud Build Runbook

## Goal, Deliverables & Verification Gate
- **Goal & Deliverables**: Complete a green Google Cloud Build or `vaultpass-dev` remote build run, delivering SHA-256-verified artifacts to `dist\cloud\` when packaging is enabled.
- **Autonomous Error Recovery**: If a Cloud Build fails, automatically fetch the tail of Cloud Logging (Section 2), diagnose the root cause (quota/OOM, `CR` line endings, missing Linux `.so`, platform test guard, or cache config), apply the minimal fix within scope, and re-run verification.
- **Acceptance Criteria**: Build status is `SUCCESS`; when downloading deliverables, every entry in `SHA256SUMS-cloud.txt` reports `match=True`; modified shell/YAML/Dockerfile scripts satisfy `CR_BYTES=0`; and `vaultpass-dev` is confirmed `TERMINATED` after automated remote runs.

## 1. GCP Coordinates & Local CLI Setup
- **GCP Project**: `ceshi-517007` (project number `1047213601623`), **Region**: `us-central1`
- **Artifact Registry**: `us-central1-docker.pkg.dev/ceshi-517007/vaultpass`
  - Builder image: `vaultpass-builder:flutter-3.50.1-ndk28`
- **GCS Artifacts Bucket**: `gs://vaultpass-artifacts-ceshi-517007`
- **Cloud Build Service Account**: `1047213601623-compute@developer.gserviceaccount.com`
  - Required roles: project `roles/logging.logWriter` and `roles/artifactregistry.writer`, plus bucket `roles/storage.objectAdmin` on `gs://vaultpass-artifacts-ceshi-517007`.
- **On-Demand Remote Dev/Build VM**: `vaultpass-dev` in `us-central1-a` (`c3-standard-8`, 8 vCPU / 32 GB RAM, 100 GB `pd-balanced`, Ubuntu 24.04 LTS, `nic-type=GVNIC`, ephemeral external IP)
  - Project Compute Engine quota: `CPUS_ALL_REGIONS = 12` (`C3_CPUS = 8`).
  - Daily stop schedule: `vaultpass-daily-stop-0300` (`0 3 * * *`, `Asia/Shanghai`), backed by Compute Engine system SA `service-1047213601623@compute-system.iam.gserviceaccount.com` (`roles/compute.instanceAdmin.v1`).
- **Windows `gcloud` CLI**: `E:\DevTools\google-cloud-sdk\bin\gcloud.cmd`
  - Always clear `$env:CLOUDSDK_PYTHON = $null` before invoking so `gcloud` uses its bundled Python instead of the Windows Store `python` alias.
- **Platform Split**: Cloud Build handles CI checks, Linux tests, Android APK/AAB, and browser extensions; iOS/macOS use `.github/workflows/apple-build.yml`; Windows installer/portable & `rust/vaultpass_nmh` run on Windows.

## 2. Common Cloud Build Commands (PowerShell 5.1)

```powershell
$env:CLOUDSDK_PYTHON = $null
$gcloud = 'E:\DevTools\google-cloud-sdk\bin\gcloud.cmd'

# Full pipeline: Test + Android Rust Crypto + APK + Extensions + GCS upload
& $gcloud builds submit `
  --project=ceshi-517007 `
  --region=us-central1 `
  --config=cloudbuild.yaml `
  --substitutions=_REGION=us-central1,_AR_REPO=vaultpass,_ARTIFACTS_BUCKET=vaultpass-artifacts-ceshi-517007 .

# CI-only checks & tests (skip Android Rust rebuild and packaging)
& $gcloud builds submit `
  --project=ceshi-517007 `
  --region=us-central1 `
  --config=cloudbuild.yaml `
  --substitutions=_REBUILD_RUST_CRYPTO=false,_PACKAGE=false .

# Rebuild builder image (only needed when Flutter, Android SDK/NDK, or Rust base changes)
& $gcloud builds submit `
  --project=ceshi-517007 `
  --region=us-central1 `
  --config=cloudbuild/cloudbuild.builder.yaml `
  --substitutions=_REGION=us-central1,_AR_REPO=vaultpass .
```

### Fetching Failure Logs & Downloading Artifacts
```powershell
$env:CLOUDSDK_PYTHON = $null
$gcloud = 'E:\DevTools\google-cloud-sdk\bin\gcloud.cmd'
$buildId = '<BUILD_ID>'

# Tail Cloud Logging for a failed build (use --order=desc + reverse)
$lines = & $gcloud logging read "resource.type=`"build`" AND resource.labels.build_id=`"$buildId`"" `
  --project=ceshi-517007 --limit=150 --order=desc --format='value(textPayload)'
[array]::Reverse($lines)
$lines -join "`n"

# Download packaged deliverables to dist\cloud\ and verify SHA-256
$distDir = 'e:\AI\Enpass\dist\cloud'
Remove-Item -Recurse -Force $distDir -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
& $gcloud storage cp "gs://vaultpass-artifacts-ceshi-517007/vaultpass/$buildId/*" "$distDir\"
Get-Content (Join-Path $distDir 'SHA256SUMS-cloud.txt') -Encoding UTF8 | ForEach-Object {
  if ($_ -match '^([0-9a-fA-F]{64})\s+\*?(.+)$') {
    $actual = (Get-FileHash -Path (Join-Path $distDir $matches[2].Trim()) -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host "$($matches[2].Trim()) => match=$($actual -eq $matches[1].ToLowerInvariant())"
  }
}
```

## 3. On-Demand Remote Build/Dev VM Workflow (`vaultpass-dev`)

Manage `vaultpass-dev` from Windows via `scripts/gcp/dev-vm.ps1` (keep `-ExecutionPolicy Bypass` unless PowerShell `RemoteSigned` is enabled for `CurrentUser`):

```powershell
# Inspect VM status, IP, and attached schedule
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 status

# Start VM, wait for SSH, and update `Host vaultpass-dev` in %USERPROFILE%\.ssh\config
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 start

# Sync local workspace to ~/workspace/vaultpass (excludes .git, build, dist, target, ephemeral, secrets)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 sync

# Open interactive SSH session (also usable via `ssh vaultpass-dev` or IDE Remote-SSH host `vaultpass-dev`)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 ssh

# Pull ~/workspace/vaultpass/dist/cloud/* back to local dist\cloud\
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 pull-dist

# Stop VM immediately when done (TERMINATED = $0 compute cost)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 stop

# Temporarily pause / re-enable idle & 03:00 auto-shutdown (/etc/vaultpass-no-autoshutdown)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 keep-awake
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 auto-shutdown

# Inspect VM startup log (/var/log/vaultpass-startup.log)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gcp\dev-vm.ps1 init-log
```

Inside `~/workspace/vaultpass` on `vaultpass-dev`, run `vp-builder` (Docker wrapper around `vaultpass-builder:latest` with persistent `/opt/vp-cache/{pub-cache,gradle,cargo-registry,cargo-git}` mounts):

```bash
vp-builder bash scripts/cloudbuild/test_all.sh
vp-builder bash scripts/cloudbuild/build_android_crypto.sh
vp-builder bash scripts/cloudbuild/package_cloud.sh
```

If `scripts/gcp/vm-startup.sh` changes, verify `CR_BYTES=0` and refresh the VM metadata before reboot/start:

```powershell
$env:CLOUDSDK_PYTHON = $null
& 'E:\DevTools\google-cloud-sdk\bin\gcloud.cmd' compute instances add-metadata vaultpass-dev `
  --project=ceshi-517007 --zone=us-central1-a `
  --metadata-from-file=startup-script=e:\AI\Enpass\scripts\gcp\vm-startup.sh
```

## 4. Key Pitfalls & Design Invariants
- **Quota & OOM**: `ceshi-517007` has 0 quota for Cloud Build `E2_HIGHCPU_8` in `us-central1` (Compute Engine has `CPUS_ALL_REGIONS = 12` / `C3_CPUS = 8`). Keep `machineType` commented out in `cloudbuild.yaml` to use the default ~4 GB Cloud Build worker, and keep `_GRADLE_MAX_HEAP: '2G'` (Metaspace `768m` in `scripts/cloudbuild/package_cloud.sh`) so Gradle does not OOM.
- **Upload Size**: `.gcloudignore` must keep `**/ephemeral/` excluded so `windows/flutter/ephemeral` and `linux/flutter/ephemeral` do not inflate uploads (~11.6 MiB vs ~259 MiB).
- **Cross-Step Pub Cache**: Cloud Build only persists `/workspace` across steps. Keep the `pub-cache` volume (`/opt/pub-cache`) mounted on both `check-and-test` and `build-and-package`, and keep unconditional `flutter pub get` in `package_cloud.sh`.
- **Linux Native Crypto & Platform Guards**: `scripts/cloudbuild/test_all.sh` runs `cargo build --release --locked` in `rust/vaultpass_crypto` before `flutter test` (loaded via `Platform.isLinux` in `lib/core/crypto/native_crypto.dart`), skips Windows-only `rust/vaultpass_nmh`, and Windows-only `PlatformBridge`/Settings assertions in tests stay guarded by `Platform.isWindows`.
- **Line Endings & Locale**: Keep Unix `LF` (`CR_BYTES=0`) on `cloudbuild.yaml`, `cloudbuild/cloudbuild.builder.yaml`, `cloudbuild/Dockerfile.builder`, `.gcloudignore`, `scripts/cloudbuild/*`, and `scripts/gcp/vm-startup.sh`. Keep `LANG=C.UTF-8` and `LC_ALL=C.UTF-8` on `upload-artifacts` for Chinese filenames (`浏览器助手扩展安装说明.md`).
- **Remote VM Invariants**: `c3-standard-8` requires `nic-type=GVNIC` and `pd-balanced` or `hyperdisk-balanced` (not `pd-standard`/`pd-ssd`). `scripts/gcp/vm-startup.sh` must pre-create `/opt/vp-cache/*` with `0777` as root so non-root SSH users can run `vp-builder` cleanly. `scripts/gcp/dev-vm.ps1` must keep `$ErrorActionPreference = 'Continue'` with explicit `$LASTEXITCODE` checks because `gcloud.cmd` stderr warnings throw terminating `NativeCommandError` under `'Stop'`. Always stop `vaultpass-dev` (`TERMINATED`) after automated sessions.
- **Signing & Secrets**: Never store OAuth codes, tokens, `android/key.properties`, or `*.jks` in git. `android/app/build.gradle.kts` uses `key.properties` when present (e.g. via Secret Manager) and falls back to `debug` signing otherwise.
