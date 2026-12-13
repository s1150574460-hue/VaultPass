---
name: vaultpass-release-packaging
description: >-
  Releases and packages VaultPass for Windows x64 (Release executable, CRT staging,
  Inno Setup installer, Portable ZIP, and bundled browser extension with Chinese
  guide) and Android Release APK with consistent versioning and SHA-256 verification.
  Use when the user asks to bump versions, build release artifacts, or package VaultPass.
---

# VaultPass Release Packaging Workflow

## 1. Synchronize Version Across All 6 Locations
Before building any release, align `<version>+<buildNumber>` (strictly increment `buildNumber` for Android `versionCode`):
1. `pubspec.yaml` -> `version: <version>+<buildNumber>`
2. `lib/core/app_info.dart` -> `version = '<version>'`, `buildNumber = <buildNumber>`
3. `packaging/windows/vaultpass.iss` -> `#define MyAppVersion "<version>"`
4. `test/boot_session_test.dart` -> update `AppInfo` test expectations (`'<version>'`, `<buildNumber>`, `'<version>+<buildNumber>'`)
5. `browser_extension/manifest.json` -> `"version": "<version>"`
6. `browser_extension/manifest.firefox.json` -> `"version": "<version>"`

Remove stale transitional artifacts from `dist\windows\` and `dist\android\` if replacing a superseded build.

## 2. Pre-Release Checks (Drive E Env, No `&&` in PowerShell 5.1)
Stop any running `vaultpass.exe` first so binaries are unlocked (`Stop-Process -Name "vaultpass" -Force -ErrorAction SilentlyContinue`), then verify:
- `node --check` on `browser_extension\crypto_ipc.js`, `background.js`, `content.js`, `popup.js` + JSON parse check on both manifests.
- `cargo test` inside `rust\vaultpass_crypto` and `rust\vaultpass_nmh` (rebuild `scripts\build_windows_nmh.ps1` / `scripts\build_rust_crypto.ps1` if Rust sources changed).
- `flutter analyze --no-fatal-infos` (must exit 0).
- `flutter test` (all tests must pass).

## 3. Windows x64 Release + Installer + Portable + Browser Extension
1. Run `flutter build windows --release --split-debug-info=build\windows\x64\symbols`. (`windows\CMakeLists.txt` automatically copies `vaultpass_crypto.dll`, `vaultpass-nmh.exe`, and `browser_extension/` into `build\windows\x64\runner\Release\`.)
2. Recreate `build\windows\x64\package_stage\`, copy `build\windows\x64\runner\Release\*` and only the 3 verified x64 VC++ CRT DLLs (`msvcp140.dll`, `vcruntime140.dll`, `vcruntime140_1.dll`) from `E:\DevTools\VisualStudioBuildTools\VC\Redist\MSVC\14.44.35112\x64\Microsoft.VC143.CRT\`.
3. Verify `package_stage\` contains `vaultpass.exe`, `vaultpass-nmh.exe`, `vaultpass_crypto.dll`, `sqlite3mc.dll`, `browser_extension\manifest.json`, and `browser_extension\README.md`.
4. Compress `package_stage\*` cleanly from inside `package_stage\` (e.g., 7-Zip `-tzip -mx=9` or `SmallestSize`) to `dist\windows\VaultPass-<version>-Windows-x64-Portable.zip`.
5. Run `"E:\DevTools\InnoSetup\ISCC.exe" "e:\AI\Enpass\packaging\windows\vaultpass.iss"` to output `dist\windows\VaultPass-<version>-Setup-x64.exe`.
6. **Mandatory extension deliverables alongside Windows outputs**:
   - Sync `browser_extension\*` to `dist\windows\browser_extension\`.
   - Archive `dist\windows\browser_extension\*` to `dist\windows\VaultPass-<version>-Browser-Extension.zip`.
   - Copy `browser_extension\README.md` to `dist\windows\浏览器助手扩展安装说明.md`.

## 4. Android Release APK & Final Verification
1. Set `$env:VP_COMPRESS_NATIVE_LIBS = 'true'`, run `flutter build apk --release --split-per-abi --split-debug-info=build\app\symbols`, clear `$env:VP_COMPRESS_NATIVE_LIBS`, and copy `build\app\outputs\flutter-apk\app-arm64-v8a-release.apk` to `dist\android\VaultPass-<version>-arm64-v8a-release.apk` (+ `app-armeabi-v7a-release.apk` if needed).
2. Verify all distribution files exist, confirm `VaultPass-<version>-Windows-x64-Portable.zip` contains `vaultpass.exe`, `vaultpass-nmh.exe`, `vaultpass_crypto.dll`, `sqlite3mc.dll`, and `browser_extension\README.md`, print byte sizes + `Get-FileHash -Algorithm SHA256`, and verify `vaultpass` residual process count is `0`.
