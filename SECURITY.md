# Security Policy / 安全策略

Thank you for helping keep **VaultPass** and its users safe.  
感谢您协助保障 **VaultPass** 及其用户的数据安全。

---

## Supported Versions / 支持版本

Security fixes are provided for the latest minor release of the active major branch:

| Version | Supported |
| --- | :---: |
| `2.x` (latest release) | :white_check_mark: Yes |
| `1.x` | :x: No (upgrade to `2.x`) |

---

## Security Architecture Summary / 安全架构概览

VaultPass is an offline-first, zero-knowledge password manager. Key security boundaries include:

- **Native Cryptographic Core (`rust/vaultpass_crypto`)**: Argon2id KDF (`memoryKiB: 19456`, `iterations: 2`, `parallelism: 1`, 16-byte random salt) + AES-256-GCM with AAD binding in a KEK/DEK key hierarchy, OS-locked RAM buffers (`VirtualLock` / `mlock`), and explicit `zeroize` on lock/drop.
- **Encrypted Storage**: `SQLite3MultipleCiphers` (SQLCipher mode) with FTS5 metadata search, `.vpx` v2 encrypted containers, and encrypted attachments.
- **Hardware-Backed Quick Unlock & Anti-Bypass**: Windows Hello / TPM CNG, Android Keystore / StrongBox, Apple Keychain / Touch ID / Face ID, plus OS boot-session checks that require master password re-entry after reboot.
- **Browser Extension IPC (`rust/vaultpass_nmh`)**: Per-user Win32 Named Pipe bridge with end-to-end encrypted messaging (`X25519 + HKDF-SHA256 + AES-256-GCM`) and 6-digit pairing verification.
- **Network Privacy**: No telemetry or analytics. Optional HaveIBeenPwned checks use strict **k-anonymity** (5-char SHA-1 prefix + `Add-Padding`). WebDAV sync encrypts data locally before upload and enforces HTTPS outside LAN/loopback addresses.

---

## Reporting a Vulnerability / 报告安全漏洞

Please **do not** disclose unpatched security vulnerabilities in public issues, discussions, or pull requests.

1. **GitHub Private Vulnerability Reporting (Recommended)**:  
   If enabled on this repository, open a private report via **Security → Advisories → Report a vulnerability**:  
   <https://github.com/s1150574460-hue/VaultPass/security/advisories/new>
2. **If private reporting is unavailable**:  
   Open a minimal GitHub issue asking for a private contact channel **without** including exploit details, secrets, master passwords, `.vpx` files, or unsanitized logs.

### What to include in a report / 报告建议包含
- Affected VaultPass version and platform (Windows / macOS / Android / iOS / Linux / Browser Extension)
- Affected component (e.g., `vaultpass_crypto`, `sqlcipher_vault_store`, `vaultpass_nmh`, `browser_extension`, `AutofillService`, `WebDAV sync`)
- Clear reproduction steps or proof of concept
- Potential security impact and suggested remediation (if available)

Please sanitize all logs and sample vaults before sharing. Never attach real credentials or signing keys.
