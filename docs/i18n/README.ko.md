<div align="center">

  <img src="../assets/vaultpass-logo.svg" width="112" height="112" alt="VaultPass Logo" />

  # VaultPass

  **Flutter와 Rust로 구축된 오프라인 우선, 영지식 크로스 플랫폼 비밀번호 관리자.**

  <p>
    🌐
    <a href="../../README.md">English</a> ·
    <a href="./README.zh-CN.md">简体中文</a> ·
    <a href="./README.zh-TW.md">繁體中文</a> ·
    <a href="./README.ja.md">日本語</a> ·
    <b>한국어</b>
  </p>

  <p>
    <a href="https://github.com/s1150574460-hue/VaultPass/releases/latest">
      <img src="https://img.shields.io/github/v/release/s1150574460-hue/VaultPass?style=flat-square&logo=github&color=2563EB" alt="Latest Release" />
    </a>
    <a href="https://github.com/s1150574460-hue/VaultPass/releases">
      <img src="https://img.shields.io/github/downloads/s1150574460-hue/VaultPass/total?style=flat-square&color=10B981" alt="Total Downloads" />
    </a>
    <a href="https://github.com/s1150574460-hue/VaultPass/actions/workflows/apple-build.yml">
      <img src="https://img.shields.io/github/actions/workflow/status/s1150574460-hue/VaultPass/apple-build.yml?style=flat-square&label=Apple%20CI" alt="Apple CI Status" />
    </a>
    <img src="https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Android%20%7C%20iOS%20%7C%20Linux-1E40AF?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/Built%20with-Flutter%20%2B%20Rust-0EA5E9?style=flat-square" alt="Built with Flutter and Rust" />
    <a href="../../LICENSE">
      <img src="https://img.shields.io/github/license/s1150574460-hue/VaultPass?style=flat-square&color=6366F1" alt="License" />
    </a>
    <a href="https://github.com/s1150574460-hue/VaultPass/stargazers">
      <img src="https://img.shields.io/github/stars/s1150574460-hue/VaultPass?style=flat-square" alt="GitHub Stars" />
    </a>
  </p>

  <p>
    <a href="#-다운로드">다운로드</a> ·
    <a href="#-핵심-기능">핵심 기능</a> ·
    <a href="#-아키텍처-및-보안">아키텍처</a> ·
    <a href="#-빠른-설정-가이드">확장 프로그램 및 자동 완성</a> ·
    <a href="#-소스에서-빌드">빌드</a> ·
    <a href="../../SECURITY.md">보안 정책</a>
  </p>

</div>

---

<p align="center">
  <img src="../assets/vaultpass-preview.png" alt="VaultPass 멀티 플랫폼 미리보기" width="900" />
</p>

## ✨ 왜 VaultPass인가요?

Enpass의 로컬 우선 철학에서 영감을 받은 **VaultPass**는 공급업체 클라우드 강제, 추적 분석, 구독 종속 없이 사용자가 모든 자격 증명을 직접 소유하고 보호할 수 있도록 설계되었습니다.

- **100% 오프라인 우선 & 영지식 암호화**: 네이티브 **Rust 암호화 엔진**(`Argon2id` + `AES-256-GCM`)으로 로컬 암호화하며, **SQLCipher**(`SQLite3MultipleCiphers`) 및 `.vpx` v2 컨테이너에 저장합니다.
- **내 클라우드로 자유로운 동기화**: 종단간 암호화된 **WebDAV**(Nutstore, Synology NAS, Nextcloud, 개인 HTTPS 서버)를 통해 **하이브리드 논리 시계(HLC)** 기반 항목 단위 병합 동기화를 제공합니다.
- **네이티브 및 브라우저 자동 완성**: E2EE IPC(`X25519 + HKDF-SHA256 + AES-256-GCM`) 기반 **Manifest V3 브라우저 확장 프로그램**(Chrome / Edge / Firefox), Windows 플로팅 어시스턴트(`Ctrl+Alt+V`), Android 네이티브 `AutofillService`를 지원합니다.
- **하드웨어 기반 보호 및 우회 방지**: Windows Hello / TPM CNG, Android Keystore / StrongBox, Apple Keychain / Touch ID / Face ID를 연동하며 OS 재부팅 세션을 검증해 재부팅 후 빠른 잠금 해제 우회를 차단합니다.
- **올인원 보안 유틸리티**: **TOTP 2FA**(카메라 스캔, `Win+Shift+S` 스크린샷 QR 디코딩, Google Authenticator 일괄 마이그레이션), **zxcvbn** 보안 감사, **k-익명성** 유출 확인, **8개 UI 언어**, 다양한 형식의 가져오기/내보내기를 지원합니다.

---

## 📥 다운로드

최신 설치 파일은 [**Releases 페이지**](https://github.com/s1150574460-hue/VaultPass/releases/latest)에서 다운로드할 수 있습니다.

| 플랫폼 | 파일명 | 비고 |
| --- | --- | --- |
| **Windows (x64)** | `VaultPass-*-Setup-x64.exe` | 권장 설치형(데스크톱 앱, `vaultpass-nmh.exe`, 브라우저 확장 포함) |
| **Windows (x64)** | `VaultPass-*-Windows-x64-Portable.zip` | 설치가 필요 없는 포터블 버전 |
| **Android** | `VaultPass-*-arm64-v8a-release.apk` | 최신 64비트 ARM 기기 권장 |
| **Android** | `VaultPass-*-armeabi-v7a-release.apk` | 구형 32비트 ARM 기기용 |
| **Android** | `VaultPass-*-release.aab` | Android App Bundle |
| **macOS (Universal)** | `VaultPass-*-macos-universal-adhoc.dmg` | Apple Silicon 및 Intel 통합, ad-hoc 서명 *(경고 시 우클릭 → 열기 또는 격리 속성 해제)* |
| **iOS** | `VaultPass-*-ios-unsigned.ipa` | 자체 서명 / 사이드로딩용 미서명 IPA |
| **Chrome / Edge / Chromium** | `VaultPass-*-Browser-Extension.zip` | Manifest V3 확장 프로그램(중국어 가이드 `Browser-Extension-Install-Guide-zh.md` 포함) |
| **Firefox (109+)** | `VaultPass-*-Browser-Extension-Firefox.zip` | Firefox용 Manifest V3 확장 프로그램 |
| **Linux** | 소스에서 빌드 | [소스에서 빌드](#-소스에서-빌드) 참고 |

<details>
<summary><b>🔐 <code>SHA256SUMS.txt</code>로 무결성 검증하기</b></summary>

모든 릴리스에는 전체 배포 파일의 해시가 포함된 `SHA256SUMS.txt`(및 Apple 파일용 `.sha256`)가 함께 제공됩니다.

```powershell
# Windows (PowerShell)
Get-FileHash .\VaultPass-*-Setup-x64.exe -Algorithm SHA256
```

```bash
# macOS / Linux
sha256sum -c SHA256SUMS.txt --ignore-missing
# 또는 macOS에서:
shasum -a 256 VaultPass-*-macos-universal-adhoc.dmg
```

</details>

---

## 🚀 핵심 기능

### 1. 영지식 암호화 및 암호화 저장소
- **Rust 암호화 코어(`rust/vaultpass_crypto`)**: **Argon2id**(`memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`, 16바이트 무작위 솔트)로 KEK를 파생하고, 매번 새로 생성한 12바이트 Nonce와 AAD 바인딩을 사용하는 **AES-256-GCM**으로 데이터를 암호화합니다.
- **KEK / DEK 계층형 키 구조**: 마스터 비밀번호 변경 시 전체 항목을 재암호화하지 않고 DEK만 다시 감쌉니다.
- **SQLCipher & FTS5 검색**: 로컬 저장소는 `SQLite3MultipleCiphers`(SQLCipher 모드)와 비민감 메타데이터 FTS5 전문 검색을 사용하며, `.vpx` v2 컨테이너와 암호화 첨부 파일을 지원합니다.
- **메모리 보안 강화**: 민감한 키는 OS 잠금 메모리 페이지(`VirtualLock` / `mlock`)에 저장하고 잠금 및 해제 시 `zeroize`로 명시적으로 초기화합니다.

### 2. 하드웨어 인증 및 우회 방지
- **플랫폼 보안 저장소**: **Windows Hello / TPM CNG**, **Android Keystore / StrongBox**, **Apple Keychain / Touch ID / Face ID** 빠른 잠금 해제를 지원합니다.
- **부팅 세션 검사**: OS 재부팅(`GetTickCount64`, Android `BOOT_COUNT`, Linux `boot_id`)을 감지하여 재시작 후에는 마스터 비밀번호 입력을 강제합니다.
- **세션 및 클립보드 보호**: 유휴/백그라운드 시간 초과 시 자동 잠금 및 내비게이션 스택 초기화; 복사한 비밀번호는 타이머 또는 잠금 시 즉시 삭제(Android 13+ `EXTRA_IS_SENSITIVE`); Windows 마스터 비밀번호 입력창은 **`EnglishImeGuard`**(`imm32.lib`)로 영문 입력으로 자동 전환 후 이전 IME 상태를 복원합니다.

### 3. 브라우저 확장 프로그램(MV3) 및 시스템 자동 완성
- **E2EE 데스크톱 IPC**: Chrome, Edge, Firefox 확장 프로그램은 Rust Native Messaging Host(`vaultpass-nmh`)와 사용자별 Win32 명명된 파이프를 통해 **X25519 + HKDF-SHA256 + AES-256-GCM**으로 암호화 통신하며 **6자리 페어링 코드**로 검증합니다.
- **매끄러운 웹 자동 완성**: 데스크톱이 잠긴 상태에서 확장 팝업으로 직접 마스터 비밀번호(또는 활성화된 PIN) 잠금 해제 가능; Google/Apple 2단계 로그인, 교차 출처 `iframe`, Shadow DOM, 실시간 TOTP 표시/복사, 새 자격 증명 저장 안내를 지원합니다.
- **계정 우선순위**: **이메일 → 전화번호 → 사용자 이름** 순으로 우선 입력(명시적 `tel`/전화 입력란은 **전화번호 → 이메일 → 사용자 이름**).
- **네이티브 빠른 접근**: Windows **플로팅 어시스턴트**(`Ctrl+Alt+V`)와 Android **`AutofillService`**(공용 접미사 `co.uk`, `com.cn`, `github.io` 오매칭 차단)를 지원합니다.

### 4. 풍부한 템플릿 및 내장 TOTP 2FA
- **구조화된 보관함**: **11개 항목 카테고리**, **75개 인기 사이트 로그인 템플릿**, **40개 항목 프리셋**, 사용자 정의 필드, 암호화 첨부 파일, 비밀번호 기록, 즐겨찾기, 태그, 휴지통, 다중 보관함 분리를 지원합니다.
- **RFC 6238 동적 코드**: SHA-1 / SHA-256 / SHA-512, 6/8자리 코드 및 실시간 카운트다운 링을 제공합니다.
- **다양한 QR 가져오기**: Android 실시간 카메라 스캔, Windows **`Win+Shift+S` 클립보드 스크린샷 QR 디코딩**, 오프라인 이미지 디코딩, **Google Authenticator 일괄 마이그레이션**(`otpauth-migration://` Protobuf)을 지원합니다.

### 5. 비밀번호 생성기 및 보안 감사
- **CSPRNG 생성기**: 고엔트로피 무작위 비밀번호(혼동 문자 `0O1lI` 제외 가능)와 **EFF Diceware 패스프레이즈**를 **`zxcvbn`** 점수 평가와 함께 제공합니다.
- **7차원 로컬 보안 감사**: 강력함, 유출됨, 취약함, 중복/유사, 180일 이상 미변경, 2FA 미설정, 만료 임박 카드를 점검합니다.
- **프라이버시 보호 유출 확인**: 사용자가 직접 실행할 때만 **HaveIBeenPwned k-익명성** 검사를 수행하여 SHA-1 해시 **앞 5자리 16진수**만 전송(`Add-Padding: true`)하고 로컬에서 비교합니다.

### 6. 탈중앙화 WebDAV 동기화 및 다중 형식 마이그레이션
- **E2EE WebDAV 동기화**: Nutstore, Synology NAS, Nextcloud, 사용자 HTTPS WebDAV 서버 지원(외부 네트워크 HTTPS 강제). **HLC 하이브리드 논리 시계**와 툼스톤으로 항목 단위 충돌을 병합하며 시작 시 데이터를 절약하는 풀(pull)을 수행합니다.
- **광범위한 호환성**: `.vpx`, JSON, CSV/TSV, TXT 지원 — **Chrome, Edge, Firefox, Safari, Bitwarden, 1Password, KeePass, Enpass** 호환(내보내기 전 마스터 비밀번호 재인증 필수).

### 7. 모던 크로스 플랫폼 UI
- **반응형 레이아웃**: 데스크톱 3패널 워크벤치(`>= 960px`) 및 모바일 드로어/하단 내비게이션을 제공합니다.
- **개인화 및 편의 기능**: 라이트 / 다크 / 시스템 테마, **4가지 강조 색상 프리셋**, Lucide 아이콘, 앱 내 업데이트 확인 및 진단 로그.
- **8개 내장 UI 언어**: English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch.

---

## 🏗️ 아키텍처 및 보안

```mermaid
flowchart LR
    subgraph Client["VaultPass 앱 계층 (Flutter / Dart + Riverpod)"]
        UI["반응형 UI (Desktop / Mobile / Floating Assistant)"]
        State["세션 & 동기화 엔진 (HLC / WebDAV / Audit / TOTP)"]
    end

    subgraph Native["네이티브 보안 및 저장소 계층"]
        Crypto["Rust 암호화 FFI (vaultpass_crypto: Argon2id / AES-256-GCM / zxcvbn)"]
        DB["SQLCipher 저장소 (SQLite3MultipleCiphers + FTS5 + .vpx v2)"]
        HW["OS 보안 (TPM CNG / Keystore / Keychain / AutofillService)"]
    end

    subgraph Browser["브라우저 연동 (Manifest V3)"]
        Ext["Chrome / Edge / Firefox 확장 프로그램"]
        NMH["Rust NMH 브리지 (vaultpass-nmh)"]
    end

    UI --> State
    State --> Crypto
    State --> DB
    State --> HW
    Ext <-->|"Native Messaging"| NMH
    NMH <-->|"명명된 파이프 (X25519 + HKDF-SHA256 + AES-256-GCM)"| State
    State -.->|"선택적 E2EE 동기화 (HTTPS)"| Cloud["개인 WebDAV 서버"]
    State -.->|"선택적 k-익명성 (SHA-1 앞 5자리)"| HIBP["HaveIBeenPwned API"]
```

### 저장소 구조

| 경로 | 역할 |
| --- | --- |
| `lib/` | Flutter UI, Riverpod 상태 관리, 모델, TOTP, HLC 동기화, 가져오기/내보내기, 8개 언어 `l10n` |
| `rust/vaultpass_crypto/` | 네이티브 Rust FFI 암호화 코어(`Argon2id`, `AES-256-GCM`, `HMAC`, `zxcvbn`, `LockedSecretBuf`) |
| `rust/vaultpass_nmh/` | Manifest V3 확장과 데스크톱 앱을 명명된 파이프로 연결하는 Native Messaging Host |
| `browser_extension/` | Chrome / Edge / Firefox Manifest V3 확장 프로그램 |
| `android/` | Kotlin 네이티브 브리지, `FLAG_SECURE`, 민감 클립보드, `VaultPassAutofillService` |
| `windows/` | Win32 러너(`imm32` IME 가드, 트레이/단축키, 단일 인스턴스 실행) |
| `macos/` & `ios/` | Apple 플랫폼 러너 및 Keychain / 생체 인증 연동 |
| `packaging/windows/` | Inno Setup 6 설치 스크립트 |
| `docs/` | 다국어 README, 빌드 가이드, 기술/감사 문서 |

---

## 🔧 빠른 설정 가이드

<details>
<summary><b>🧩 브라우저 확장 프로그램 설치 및 페어링(Chrome / Edge / Firefox)</b></summary>

1. Windows 설치 파일(`browser_extension/` 포함) 또는 `VaultPass-*-Browser-Extension.zip` / `VaultPass-*-Browser-Extension-Firefox.zip` 압축을 풉니다.
2. **Chrome / Edge**: `chrome://extensions/`(또는 `edge://extensions/`)에서 **개발자 모드**를 켜고 **압축해제된 확장 프로그램을 로드합니다**로 `browser_extension/` 폴더를 선택한 뒤 **32자리 확장 ID**를 복사합니다.
3. **Firefox (109+)**: `manifest.firefox.json`을 `manifest.json`으로 복사한 뒤 `about:debugging#/runtime/this-firefox`에서 임시 로드합니다.
4. VaultPass 데스크톱 **설정 → 브라우저 확장 및 보안 IPC → 브라우저 Host 등록**에서 확장 ID를 입력하고 확인합니다.
5. 브라우저 툴바의 **VaultPass** 아이콘을 클릭하고 데스크톱에 표시된 **6자리 페어링 코드**(2분 유효)를 입력합니다.

상세 안내: [`browser_extension/README.md`](../../browser_extension/README.md)(중국어)

</details>

<details>
<summary><b>🤖 Android 시스템 자동 완성 활성화</b></summary>

1. `VaultPass-*-arm64-v8a-release.apk`를 설치하고 보관함을 생성하거나 복원합니다.
2. **시스템 설정 → 비밀번호 및 자동 완성**(또는 앱 내 **설정 → Android 시스템 자동 완성 서비스**)을 엽니다.
3. **VaultPass 자동 완성**을 기본 서비스로 선택합니다.

</details>

---

## 🛠️ 소스에서 빌드

### 사전 요구 사항
- **Flutter SDK**(Dart `>= 3.14`)
- **Rust 툴체인**(`cargo` 및 크로스 컴파일 대상 타깃)
- **플랫폼 SDK**: Visual Studio Build Tools 2022 + C++(Windows), Android SDK + JDK 17 + NDK(Android), 또는 Xcode(macOS / iOS)
- **Node.js**(브라우저 확장 구문 검사)

### 주요 명령어

```bash
# 1. 의존성 설치
flutter pub get

# 2. Rust 단위 테스트
cd rust/vaultpass_crypto && cargo test
cd ../vaultpass_nmh && cargo test
cd ../..

# 3. 브라우저 확장 스크립트 구문 검사
node --check browser_extension/crypto_ipc.js
node --check browser_extension/background.js
node --check browser_extension/content.js
node --check browser_extension/popup.js

# 4. 정적 분석 및 Flutter 테스트
flutter analyze --no-fatal-infos
flutter test

# 5. 릴리스 빌드
flutter build windows --release   # Windows x64
flutter build apk --release       # Android APK
flutter build linux --release     # Linux
```

클라우드 및 Apple 빌드 가이드:
- [Apple 클라우드 빌드 가이드(`apple-build.yml`)](../apple-cloud-build.md)
- [Google Cloud Build 가이드(`cloudbuild.yaml`)](../google-cloud-build.md)

---

## 🤝 기여 및 보안

- **버그 제보 / 기능 제안**: [GitHub Issues](https://github.com/s1150574460-hue/VaultPass/issues/new/choose) 템플릿을 이용해 제출해 주세요.
- **보안 취약점 제보**: 공개 이슈에 올리지 말고 [`SECURITY.md`](../../SECURITY.md)의 책임 있는 공개 절차를 따라 주세요.
- **기여 환영**: 버그 수정, 문서 개선, 번역 PR을 언제든 환영합니다.

---

## 📄 라이선스

VaultPass는 [**GNU General Public License v3.0 (GPL-3.0)**](../../LICENSE) 라이선스로 배포되는 오픈소스 소프트웨어입니다.

---

<div align="center">
  <sub>VaultPass · 오프라인 우선 영지식 비밀번호 관리자</sub>
</div>
