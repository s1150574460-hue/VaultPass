# VaultPass Workspace Engineering Rules

## 1. Toolchain & Shell Environment (Windows)
- All SDKs live on Drive E (`E:\DevTools\`). Always configure before running Flutter/Cargo/Gradle commands:
  - `JAVA_HOME = E:\DevTools\jdk-17`
  - `ANDROID_HOME = E:\DevTools\android-sdk`, `ANDROID_SDK_ROOT = E:\DevTools\android-sdk`
  - `RUSTUP_HOME = E:\DevTools\rust\rustup`, `CARGO_HOME = E:\DevTools\rust\cargo`
  - Prepend `E:\DevTools\flutter\bin;E:\DevTools\jdk-17\bin;E:\DevTools\android-sdk\platform-tools;$env:CARGO_HOME\bin` to `PATH`.
- Never use `&&` in Windows PowerShell 5.1; use `; if ($LASTEXITCODE -eq 0) { ... }`.
- When running inline Node.js checks/probes from PowerShell, pipe source via stdin (`$script | node`) instead of `node -e "..."` to prevent Windows quote stripping.

## 2. Win32 Runner & Desktop UX Invariants
- `windows/runner/` compiles with `/W4 /WX`, `_HAS_EXCEPTIONS=0` on Chinese CP936 locale: keep all `.h` / `.cpp` files strictly pure ASCII and encode non-ASCII UI literals using `\uXXXX` escapes in `L"..."`.
- **No startup `WDA_EXCLUDEFROMCAPTURE`**: Never hardcode `ApplyScreenCaptureProtection(true)` in `FlutterWindow::OnCreate()`, and keep `AppSettingsState.defaultFlagSecure` `false` on Windows (`true` on Android). Forced capture exclusion blacks out windows under virtual/remote display adapters (e.g., GameViewer).
- **Single-instance mutex handoff**: `main.cpp` holds `Local\VaultPass_SingleInstance_Mutex_v1`. After running any automated `vaultpass.exe` test inside an agent sandbox desktop, terminate it (`REMAINING_VAULTPASS_COUNT=0`) before handing back so the user can double-click `vaultpass.exe` normally.
- **Independent window geometry**: Keep main window placement (`normal_placement_`) and floating assistant bounds (`assistant_rect_`) strictly decoupled across `Esc` hide, tray restore, and `Ctrl+Alt+V` toggles.
- **Background resource discipline**: Pause `Timer.periodic` TOTP/idle polling when the window is hidden/minimized/locked (`appWindowVisibleProvider`), reuse Win32 idle monitor buffers, and trim the working set on hide-to-tray.
- **Master password IME guard**: Wrap all master password inputs (`UnlockScreen`, onboarding, vault verify/change/delete, export, WebDAV restore) in `EnglishImeGuard` backed by `imm32.lib` push/pop so Windows IME switches to English alphanumeric mode and restores the user's prior IME state afterward.

## 3. Autofill, Browser Extension & IPC Security
- **Universal account autofill priority**: Always prioritize **Email > Phone > Username/Account** (`VaultItem.preferredAutofillAccount`; only explicit `phone`/`tel` inputs prioritize `Phone > Email > Username/Account`). Keep `content.js` form detection generic across all `http(s)` sites (never hardcode site-specific rules).
- **On-demand all-frame injection**: Browser extension `FILL_ACTIVE_TAB` must inject/invoke idempotent `content.js` via `chrome.scripting.executeScript(..., allFrames: true)` so tabs opened before extension reload and cross-origin login iframes fill reliably without `Receiving end does not exist`.
- **Entry & editor defaults**: Login items include a `FieldType.phone` (`手机号`) field; editing an existing item defaults password and single-line sensitive fields to `obscureText: true` with an eye toggle; support `ArrowUp`/`ArrowDown` navigation in both the main item list and floating assistant.
- **IPC & URL matching**: Use fault-tolerant host extraction (`BrowserIpcServer.extractHosts`) + official brand equivalent groups while strictly blocking multi-label public suffixes (`co.uk`, `com.cn`, `github.io`), cross-IP matches, all-zero X25519 keys, content-script RPC privilege escalation, and NMH/Named Pipe teardown deadlocks.

## 4. Workflow & Versioning Conventions
- Implement large multi-phase changes in batches and output concise stage summaries (completed items + next steps) between batches.
- Do not bump app version numbers or build release installers during intermediate debugging unless explicitly requested; align major architecture milestones cleanly on semantic major versions (e.g., `2.0.0+N`).
