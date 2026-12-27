---
name: vaultpass-release-packaging
description: >-
  Executes the end-to-end VaultPass release workflow: synchronizes `<version>+<build>`
  across all 6 files, runs pre-release checks, commits/tags/pushes to GitHub,
  packages local Windows x64 (Setup installer, Portable ZIP, Chromium/Firefox
  browser extensions + Chinese guide) and Android (arm64-v8a/armeabi-v7a APKs + AAB),
  triggers and fetches iOS/macOS builds from GitHub Actions (`apple-build.yml`),
  generates `SHA256SUMS.txt`, and publishes all 13 verified assets to GitHub Release.
  Use when the user asks to bump versions, build release artifacts, package all
  platforms, submit/tag a release, or upload packages to GitHub (更新版本号、提交GitHub、打包全平台包、上传GitHub Release、发布新版本).
---

# VaultPass Full-Platform Release & GitHub Release Workflow

## Goal, Deliverables & Hard Constraints
- **Goal**: Produce and publish a verified, consistent VaultPass release (`v<version>+<buildNumber>`) across Windows, browser extensions, Android, iOS, and macOS.
- **13 GitHub Release Assets**:
  - Windows & Extensions (`dist\windows\`): `VaultPass-<ver>-Setup-x64.exe`, `VaultPass-<ver>-Windows-x64-Portable.zip`, `VaultPass-<ver>-Browser-Extension.zip`, `VaultPass-<ver>-Browser-Extension-Firefox.zip`, `Browser-Extension-Install-Guide-zh.md` (uploaded from `浏览器助手扩展安装说明.md`).
  - Android (`dist\android\`): `VaultPass-<ver>-arm64-v8a-release.apk`, `VaultPass-<ver>-armeabi-v7a-release.apk`, `VaultPass-<ver>-release.aab`.
  - Apple (`dist\apple\`, built remotely via `.github/workflows/apple-build.yml`): `VaultPass-v<ver>-ios-unsigned.ipa` (+ `.sha256`), `VaultPass-v<ver>-macos-universal-adhoc.dmg` (+ `.sha256`).
  - Checksums: `SHA256SUMS.txt` (UTF-8 no BOM, LF, lowercase SHA-256 of the 12 deliverables).
- **Hard Constraints**:
  - All 6 version files must match identically (strictly increment `buildNumber` for Android `versionCode`).
  - Never stage, commit, or print secrets (`android/key.properties`, `*.jks`, `*.keystore`, GitHub tokens).
  - Do not terminate a user's running installed `E:\VaultPass\vaultpass.exe` unless a file lock occurs; if tests spawn the debug binary, confirm `REMAINING_VAULTPASS_COUNT=0`.
  - Always use Drive E toolchains and PowerShell 5.1 syntax (no `&&`, `[CompressionLevel]::Optimal`).
- **Autonomous Fix Loop & Exit Gate**: If any pre-release check fails, diagnose and fix before building. Done only when `check_versions.mjs` passes all 6 locations, Portable ZIP contains required binaries/guide, Apple `.sha256` files report `match=True`, and GitHub Release `v<ver>` reports `TOTAL_ASSETS=13`, every asset `state=uploaded` with exact matching byte size.

## Helper Scripts
- Local checks & Windows/Extension/Android packaging: [package_local_release.ps1](./scripts/package_local_release.ps1)
- Apple CI dispatch/retrieval & GitHub Release upload: [publish_github_release.ps1](./scripts/publish_github_release.ps1)

## End-to-End Steps (Parallelized)

### 1. Synchronize Version `<version>+<buildNumber>` Across All 6 Locations
1. `pubspec.yaml` -> `version: <version>+<buildNumber>`
2. `lib/core/app_info.dart` -> `version = '<version>'`, `buildNumber = <buildNumber>`
3. `packaging/windows/vaultpass.iss` -> `#define MyAppVersion "<version>"`
4. `test/boot_session_test.dart` -> test title + `AppInfo.version`, `AppInfo.buildNumber`, `AppInfo.fullVersion`
5. `browser_extension/manifest.json` -> `"version": "<version>"`
6. `browser_extension/manifest.firefox.json` -> `"version": "<version>"`

Verify with: `node scripts/cloudbuild/check_versions.mjs` (all 6 must report `[PASS]`).

### 2. Run Pre-Release Checks
Run the checks via [package_local_release.ps1](./scripts/package_local_release.ps1) (or run checks first so you don't commit broken code):
- `node scripts/cloudbuild/check_versions.mjs`
- `node --check` on `crypto_ipc.js`, `background.js`, `content.js`, `popup.js` + JSON parse check on both manifests (pipe JS via stdin, never `node -e "..."`)
- `cargo test` in `rust\vaultpass_crypto` and `rust\vaultpass_nmh`
- `flutter analyze --no-fatal-infos` (exit 0)
- `flutter test` (all pass)

*(If rebuilding Rust crates after Rust edits, run `scripts\build_rust_crypto.ps1` / `scripts\build_windows_nmh.ps1` first.)*

### 3. Commit, Tag `v<ver>`, Push & Dispatch Apple CI
Stage only intended release changes + the 6 version files (inspect `git status --short` and `git diff --cached --name-only` to leave unrelated workspace edits unstaged and block signing files):

```powershell
git commit -m "feat(...): ..., release v<ver>+<build>"
git tag -a v<ver> -m "VaultPass v<ver>"
git push origin main
git push origin v<ver>
powershell -NoProfile -ExecutionPolicy Bypass -File .\.agents\skills\vaultpass-release-packaging\scripts\publish_github_release.ps1 -Action dispatch-apple
```

Record the printed `APPLE_RUN_ID`. Apple CI (`macos-15-intel`, `target=both`, `create_release=false`) now builds in parallel with Step 4.

### 4. Build Local Windows, Browser Extensions & Android Packages
```powershell
# Add -SkipPreChecks if Step 2 already passed on the exact committed tree
powershell -NoProfile -ExecutionPolicy Bypass -File .\.agents\skills\vaultpass-release-packaging\scripts\package_local_release.ps1 -SkipPreChecks
```

Produces `dist\windows\*` (5 deliverables + `browser_extension\`) and `dist\android\*` (3 deliverables), verifies Portable ZIP entries (`vaultpass.exe`, `vaultpass-nmh.exe`, `vaultpass_crypto.dll`, `sqlite3mc.dll`, `browser_extension/README.md`), and prints sizes + SHA-256 hashes.

### 5. Fetch & Verify Apple Artifacts
Check the Apple run until `RUN_STATUS=completed CONCLUSION=success`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\.agents\skills\vaultpass-release-packaging\scripts\publish_github_release.ps1 -Action fetch-apple -RunId <APPLE_RUN_ID>
```

If still `in_progress`, use the `schedule` tool (e.g., 120–180s one-shot timer; never shell `sleep` loops). On completion, `fetch-apple` extracts `dist\apple\*` and verifies all `*.sha256` hashes report `match=True`.

### 6. Publish & Verify GitHub Release (13 Assets)
Write concise UTF-8 release notes (include Chinese summary of changes + asset guide) to a scratch file using single-quoted here-string `@'...'@` (prevents PowerShell escaping markdown backticks), then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\.agents\skills\vaultpass-release-packaging\scripts\publish_github_release.ps1 -Action publish -NotesFile <path-to-notes.md>
```

Outputs `RELEASE_URL`, `TOTAL_ASSETS=13`, and verified byte sizes + SHA-256 hashes for every asset. Present this table in the final response.

## PowerShell 5.1 & Release Pitfalls
- **No `SmallestSize` enum in .NET 4.x**: Use `[System.IO.Compression.CompressionLevel]::Optimal` for `ZipFile::CreateFromDirectory`.
- **Keep `.ps1` scripts pure ASCII**: Encode non-ASCII filenames (like `浏览器助手扩展安装说明.md`) via `[regex]::Unescape('\uXXXX...')` to avoid CP936/BOM issues in PowerShell 5.1.
- **Markdown backticks in release notes**: Never use double-quoted `@"..."@` with markdown backticks; use single-quoted `@'...'@` or `-NotesFile`.
- **GitHub auth**: Both `dispatch-apple`, `fetch-apple`, and `publish` read the GitHub token silently from `git credential fill` (`host=github.com`, scopes `repo` + `workflow`). If missing or 401/403, ask the user to refresh credentials.
- **Remote vs local split**: Only iOS/macOS require GitHub Actions (`apple-build.yml`); Windows, extensions, and Android build locally when toolchains are on Drive E (use `vaultpass-cloud-build` only when GCP Cloud Build / Linux CI is needed).
