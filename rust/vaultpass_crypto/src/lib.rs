use std::alloc::{alloc_zeroed, dealloc, Layout};
use std::slice;

use aes_gcm::aead::{AeadInPlace, KeyInit, Nonce, Tag};
use aes_gcm::Aes256Gcm;
use argon2::{Algorithm, Argon2, Params, Version};
use hmac::{Hmac, Mac};
use sha1::Sha1;
use sha2::{Sha256, Sha512};
use zeroize::Zeroize;
use zxcvbn::feedback::{Suggestion, Warning};
use zxcvbn::Score;

pub const ABI_VERSION: u32 = 2;

pub const VP_OK: i32 = 0;
pub const VP_ERR_INVALID_ARG: i32 = -1;
pub const VP_ERR_KDF_FAILED: i32 = -2;
pub const VP_ERR_AUTH_FAILED: i32 = -3;
pub const VP_ERR_CRYPTO_FAILED: i32 = -4;

type HmacSha1 = Hmac<Sha1>;
type HmacSha256 = Hmac<Sha256>;
type HmacSha512 = Hmac<Sha512>;

fn os_page_size() -> usize {
    static PAGE_SIZE: std::sync::OnceLock<usize> = std::sync::OnceLock::new();
    *PAGE_SIZE.get_or_init(|| {
        #[cfg(windows)]
        unsafe {
            let mut info: windows_sys::Win32::System::SystemInformation::SYSTEM_INFO =
                std::mem::zeroed();
            windows_sys::Win32::System::SystemInformation::GetSystemInfo(&mut info);
            let ps = info.dwPageSize as usize;
            if ps.is_power_of_two() && ps >= 4096 {
                return ps;
            }
        }
        #[cfg(unix)]
        unsafe {
            let ps = libc::sysconf(libc::_SC_PAGESIZE);
            if ps > 0 {
                let ps_usize = ps as usize;
                if ps_usize.is_power_of_two() && ps_usize >= 4096 {
                    return ps_usize;
                }
            }
        }
        4096
    })
}

#[inline]
fn checked_page_alloc_len(len: usize, page_size: usize) -> Option<usize> {
    if len == 0 || page_size == 0 || len > isize::MAX as usize {
        return None;
    }
    let pages = len.div_ceil(page_size);
    let alloc_len = pages.checked_mul(page_size)?;
    if alloc_len > isize::MAX as usize {
        return None;
    }
    Some(alloc_len)
}

/// Private page-aligned secret buffer whose backing pages are best-effort locked
/// in RAM (`VirtualLock` / `mlock`) BEFORE secrets are copied in, and zeroized +
/// released on drop without unlocking unrelated heap allocations sharing a page.
struct LockedSecretBuf {
    ptr: *mut u8,
    len: usize,
    alloc_len: usize,
    locked: bool,
    os_pages: bool,
}

impl LockedSecretBuf {
    fn from_slice(src: &[u8]) -> Self {
        let mut buf = Self::zeroed(src.len());
        if !src.is_empty() && buf.len == src.len() {
            buf.as_mut_slice().copy_from_slice(src);
        }
        buf
    }

    fn zeroed(len: usize) -> Self {
        if len == 0 || len > isize::MAX as usize {
            return Self {
                ptr: std::ptr::null_mut(),
                len: 0,
                alloc_len: 0,
                locked: false,
                os_pages: false,
            };
        }
        let page_size = os_page_size();
        if let Some(alloc_len) = checked_page_alloc_len(len, page_size) {
            #[cfg(windows)]
            {
                use windows_sys::Win32::System::Memory::{
                    VirtualAlloc, VirtualLock, MEM_COMMIT, MEM_RESERVE, PAGE_READWRITE,
                };
                let ptr = unsafe {
                    VirtualAlloc(
                        std::ptr::null(),
                        alloc_len,
                        MEM_COMMIT | MEM_RESERVE,
                        PAGE_READWRITE,
                    ) as *mut u8
                };
                if !ptr.is_null() {
                    let locked = unsafe { VirtualLock(ptr.cast(), alloc_len) != 0 };
                    return Self {
                        ptr,
                        len,
                        alloc_len,
                        locked,
                        os_pages: true,
                    };
                }
            }
            #[cfg(unix)]
            {
                let ptr = unsafe {
                    libc::mmap(
                        std::ptr::null_mut(),
                        alloc_len,
                        libc::PROT_READ | libc::PROT_WRITE,
                        libc::MAP_PRIVATE | libc::MAP_ANONYMOUS,
                        -1,
                        0,
                    )
                };
                if ptr != libc::MAP_FAILED && !ptr.is_null() {
                    let locked = unsafe { libc::mlock(ptr, alloc_len) == 0 };
                    return Self {
                        ptr: ptr.cast::<u8>(),
                        len,
                        alloc_len,
                        locked,
                        os_pages: true,
                    };
                }
            }
        }
        // Fallback when OS virtual page allocation fails or overflows page rounding:
        // plain zeroized heap allocation with OOM-safe reservation.
        let mut fallback_vec: Vec<u8> = Vec::new();
        if fallback_vec.try_reserve_exact(len).is_err() {
            return Self {
                ptr: std::ptr::null_mut(),
                len: 0,
                alloc_len: 0,
                locked: false,
                os_pages: false,
            };
        }
        fallback_vec.resize(len, 0u8);
        let mut fallback = fallback_vec.into_boxed_slice();
        let ptr = fallback.as_mut_ptr();
        std::mem::forget(fallback);
        Self {
            ptr,
            len,
            alloc_len: len,
            locked: false,
            os_pages: false,
        }
    }

    fn as_slice(&self) -> &[u8] {
        if self.len == 0 {
            return &[];
        }
        unsafe { slice::from_raw_parts(self.ptr, self.len) }
    }

    fn as_mut_slice(&mut self) -> &mut [u8] {
        if self.len == 0 {
            return &mut [];
        }
        unsafe { slice::from_raw_parts_mut(self.ptr, self.len) }
    }
}

impl Drop for LockedSecretBuf {
    fn drop(&mut self) {
        if self.len == 0 || self.ptr.is_null() {
            return;
        }
        unsafe {
            slice::from_raw_parts_mut(self.ptr, self.alloc_len).zeroize();
        }
        if self.os_pages {
            #[cfg(windows)]
            unsafe {
                use windows_sys::Win32::System::Memory::{VirtualFree, VirtualUnlock, MEM_RELEASE};
                if self.locked {
                    VirtualUnlock(self.ptr.cast(), self.alloc_len);
                }
                VirtualFree(self.ptr.cast(), 0, MEM_RELEASE);
            }
            #[cfg(unix)]
            unsafe {
                if self.locked {
                    libc::munlock(self.ptr.cast(), self.alloc_len);
                }
                libc::munmap(self.ptr.cast(), self.alloc_len);
            }
        } else {
            unsafe {
                drop(Box::from_raw(slice::from_raw_parts_mut(self.ptr, self.alloc_len)));
            }
        }
        self.ptr = std::ptr::null_mut();
        self.len = 0;
        self.alloc_len = 0;
        self.locked = false;
    }
}

#[inline]
unsafe fn slice_from_raw<'a>(ptr: *const u8, len: usize) -> Result<&'a [u8], i32> {
    if len == 0 {
        return Ok(&[]);
    }
    if ptr.is_null() || len > isize::MAX as usize {
        return Err(VP_ERR_INVALID_ARG);
    }
    Ok(slice::from_raw_parts(ptr, len))
}

#[inline]
unsafe fn mut_slice_from_raw<'a>(ptr: *mut u8, len: usize) -> Result<&'a mut [u8], i32> {
    if len == 0 {
        return Ok(&mut []);
    }
    if ptr.is_null() || len > isize::MAX as usize {
        return Err(VP_ERR_INVALID_ARG);
    }
    Ok(slice::from_raw_parts_mut(ptr, len))
}

#[inline]
fn ranges_overlap(a: *const u8, a_len: usize, b: *const u8, b_len: usize) -> bool {
    if a_len == 0 || b_len == 0 {
        return false;
    }
    let a_start = a as usize;
    let b_start = b as usize;
    let a_end = a_start.saturating_add(a_len);
    let b_end = b_start.saturating_add(b_len);
    a_start < b_end && b_start < a_end
}

#[no_mangle]
pub extern "C" fn vp_crypto_abi_version() -> u32 {
    ABI_VERSION
}

const VP_ALLOC_ALIGN: usize = std::mem::align_of::<u64>();

/// Allocates [len] zeroed bytes for FFI transfers with 8-byte alignment.
/// Must be released with [vp_free_zeroize].
#[no_mangle]
pub extern "C" fn vp_alloc(len: usize) -> *mut u8 {
    if len == 0 || len > (isize::MAX as usize) - VP_ALLOC_ALIGN {
        return std::ptr::null_mut();
    }
    let Ok(layout) = Layout::from_size_align(len, VP_ALLOC_ALIGN) else {
        return std::ptr::null_mut();
    };
    unsafe { alloc_zeroed(layout) }
}

/// Volatile-zeroizes [len] bytes at [ptr] and frees the allocation created by [vp_alloc].
#[no_mangle]
pub extern "C" fn vp_free_zeroize(ptr: *mut u8, len: usize) {
    if ptr.is_null() || len == 0 || len > (isize::MAX as usize) - VP_ALLOC_ALIGN {
        return;
    }
    unsafe {
        slice::from_raw_parts_mut(ptr, len).zeroize();
        if let Ok(layout) = Layout::from_size_align(len, VP_ALLOC_ALIGN) {
            dealloc(ptr, layout);
        }
    }
}

/// Volatile-zeroizes an arbitrary caller-owned buffer.
#[no_mangle]
pub extern "C" fn vp_secure_zeroize(ptr: *mut u8, len: usize) -> i32 {
    if len == 0 {
        return VP_OK;
    }
    if ptr.is_null() || len > isize::MAX as usize {
        return VP_ERR_INVALID_ARG;
    }
    unsafe {
        slice::from_raw_parts_mut(ptr, len).zeroize();
    }
    VP_OK
}

/// Derives a KEK using Argon2id (Version 0x13) matching RFC 9106 and VaultPass KDF bounds.
#[no_mangle]
pub extern "C" fn vp_derive_kek_argon2id(
    password_ptr: *const u8,
    password_len: usize,
    salt_ptr: *const u8,
    salt_len: usize,
    memory_kib: u32,
    iterations: u32,
    parallelism: u32,
    out_ptr: *mut u8,
    out_len: usize,
) -> i32 {
    if !(4096..=262_144).contains(&memory_kib)
        || !(1..=20).contains(&iterations)
        || !(1..=8).contains(&parallelism)
        || salt_len < 16
        || out_len != 32
    {
        return VP_ERR_INVALID_ARG;
    }

    let password_raw = match unsafe { slice_from_raw(password_ptr, password_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let salt_raw = match unsafe { slice_from_raw(salt_ptr, salt_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let out_buf = match unsafe { mut_slice_from_raw(out_ptr, out_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };

    let password = LockedSecretBuf::from_slice(password_raw);
    if password_len > 0 && password.len != password_len {
        return VP_ERR_KDF_FAILED;
    }
    let mut derived = LockedSecretBuf::zeroed(out_len);
    if derived.len != out_len {
        return VP_ERR_KDF_FAILED;
    }

    let Ok(params) = Params::new(memory_kib, iterations, parallelism, Some(out_len)) else {
        return VP_ERR_INVALID_ARG;
    };
    let block_count = params.block_count();
    let argon2 = Argon2::new(Algorithm::Argon2id, Version::V0x13, params);
    let mut blocks: Vec<argon2::Block> = Vec::new();
    if blocks.try_reserve_exact(block_count).is_err() {
        return VP_ERR_KDF_FAILED;
    }
    blocks.resize(block_count, argon2::Block::new());
    let res = argon2.hash_password_into_with_memory(
        password.as_slice(),
        salt_raw,
        derived.as_mut_slice(),
        &mut blocks,
    );
    for block in &mut blocks {
        block.zeroize();
    }
    if res.is_err() {
        return VP_ERR_KDF_FAILED;
    }

    out_buf.copy_from_slice(derived.as_slice());
    VP_OK
}

/// Encrypts [plaintext] using AES-256-GCM with 12-byte [nonce] and optional [aad],
/// writing ciphertext to [out_ciphertext_ptr] (same length as plaintext) and 16-byte tag to [out_tag_ptr].
#[no_mangle]
pub extern "C" fn vp_aes256_gcm_encrypt(
    key_ptr: *const u8,
    key_len: usize,
    nonce_ptr: *const u8,
    nonce_len: usize,
    aad_ptr: *const u8,
    aad_len: usize,
    plaintext_ptr: *const u8,
    plaintext_len: usize,
    out_ciphertext_ptr: *mut u8,
    out_tag_ptr: *mut u8,
) -> i32 {
    if key_len != 32 || nonce_len != 12 || out_tag_ptr.is_null() {
        return VP_ERR_INVALID_ARG;
    }

    let key_raw = match unsafe { slice_from_raw(key_ptr, key_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let nonce_raw = match unsafe { slice_from_raw(nonce_ptr, nonce_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let aad = match unsafe { slice_from_raw(aad_ptr, aad_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    if ranges_overlap(plaintext_ptr, plaintext_len, out_ciphertext_ptr, plaintext_len)
        && plaintext_ptr as *const u8 != out_ciphertext_ptr as *const u8
    {
        return VP_ERR_INVALID_ARG;
    }
    if plaintext_len > 0
        && (plaintext_ptr.is_null()
            || out_ciphertext_ptr.is_null()
            || plaintext_len > isize::MAX as usize)
    {
        return VP_ERR_INVALID_ARG;
    }
    let out_tag = match unsafe { mut_slice_from_raw(out_tag_ptr, 16) } {
        Ok(s) => s,
        Err(e) => return e,
    };

    let Ok(cipher) = Aes256Gcm::new_from_slice(key_raw) else {
        return VP_ERR_INVALID_ARG;
    };
    let nonce = Nonce::<Aes256Gcm>::from_slice(nonce_raw);
    let out_buf = if plaintext_len == 0 {
        &mut [][..]
    } else {
        unsafe {
            if plaintext_ptr as *const u8 != out_ciphertext_ptr as *const u8 {
                std::ptr::copy_nonoverlapping(plaintext_ptr, out_ciphertext_ptr, plaintext_len);
            }
            slice::from_raw_parts_mut(out_ciphertext_ptr, plaintext_len)
        }
    };
    let tag = match cipher.encrypt_in_place_detached(nonce, aad, out_buf) {
        Ok(t) => t,
        Err(_) => {
            out_buf.zeroize();
            return VP_ERR_CRYPTO_FAILED;
        }
    };
    out_tag.copy_from_slice(tag.as_slice());
    VP_OK
}

/// Decrypts [ciphertext] using AES-256-GCM and verifies the 16-byte [tag].
/// Returns [VP_ERR_AUTH_FAILED] if MAC verification fails without leaking plaintext.
#[no_mangle]
pub extern "C" fn vp_aes256_gcm_decrypt(
    key_ptr: *const u8,
    key_len: usize,
    nonce_ptr: *const u8,
    nonce_len: usize,
    aad_ptr: *const u8,
    aad_len: usize,
    ciphertext_ptr: *const u8,
    ciphertext_len: usize,
    tag_ptr: *const u8,
    tag_len: usize,
    out_plaintext_ptr: *mut u8,
) -> i32 {
    if key_len != 32 || nonce_len != 12 || tag_len != 16 {
        return VP_ERR_INVALID_ARG;
    }

    let key_raw = match unsafe { slice_from_raw(key_ptr, key_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let nonce_raw = match unsafe { slice_from_raw(nonce_ptr, nonce_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let aad = match unsafe { slice_from_raw(aad_ptr, aad_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    if ranges_overlap(ciphertext_ptr, ciphertext_len, out_plaintext_ptr, ciphertext_len)
        && ciphertext_ptr != out_plaintext_ptr
    {
        return VP_ERR_INVALID_ARG;
    }
    let tag_raw = match unsafe { slice_from_raw(tag_ptr, tag_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    if ciphertext_len > 0 && (ciphertext_ptr.is_null() || out_plaintext_ptr.is_null() || ciphertext_len > isize::MAX as usize) {
        return VP_ERR_INVALID_ARG;
    }

    let Ok(cipher) = Aes256Gcm::new_from_slice(key_raw) else {
        return VP_ERR_INVALID_ARG;
    };
    let nonce = Nonce::<Aes256Gcm>::from_slice(nonce_raw);
    let tag = Tag::<Aes256Gcm>::from_slice(tag_raw);

    // Fast zero-copy path when caller supplies a single in-place work buffer.
    if ciphertext_len == 0 || ciphertext_ptr as *const u8 == out_plaintext_ptr as *const u8 {
        let in_place_buf = if ciphertext_len == 0 {
            &mut [][..]
        } else {
            unsafe { slice::from_raw_parts_mut(out_plaintext_ptr, ciphertext_len) }
        };
        if cipher
            .decrypt_in_place_detached(nonce, aad, in_place_buf, tag)
            .is_err()
        {
            in_place_buf.zeroize();
            return VP_ERR_AUTH_FAILED;
        }
        return VP_OK;
    }

    let mut work_buf: Vec<u8> = Vec::new();
    if work_buf.try_reserve_exact(ciphertext_len).is_err() {
        return VP_ERR_CRYPTO_FAILED;
    }
    work_buf.resize(ciphertext_len, 0u8);
    unsafe {
        std::ptr::copy_nonoverlapping(ciphertext_ptr, work_buf.as_mut_ptr(), ciphertext_len);
    }

    if cipher
        .decrypt_in_place_detached(nonce, aad, &mut work_buf, tag)
        .is_err()
    {
        work_buf.zeroize();
        return VP_ERR_AUTH_FAILED;
    }

    unsafe {
        std::ptr::copy_nonoverlapping(work_buf.as_ptr(), out_plaintext_ptr, ciphertext_len);
    }
    work_buf.zeroize();
    VP_OK
}

/// Computes an RFC 6238 / 4226 TOTP integer code for [counter].
/// [algorithm]: `1` = SHA-1, `256` = SHA-256, `512` = SHA-512. [digits]: 6..=8.
#[no_mangle]
pub extern "C" fn vp_totp_generate(
    secret_ptr: *const u8,
    secret_len: usize,
    counter: u64,
    algorithm: u32,
    digits: u32,
    out_code: *mut u32,
) -> i32 {
    if secret_len == 0 || !(6..=8).contains(&digits) || out_code.is_null() {
        return VP_ERR_INVALID_ARG;
    }
    let secret_raw = match unsafe { slice_from_raw(secret_ptr, secret_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let msg = counter.to_be_bytes();

    let code = match algorithm {
        1 => {
            let Ok(mut mac) = <HmacSha1 as Mac>::new_from_slice(secret_raw) else {
                return VP_ERR_CRYPTO_FAILED;
            };
            mac.update(&msg);
            let mut hash = mac.finalize().into_bytes();
            let c = truncate_hotp(hash.as_slice(), digits);
            hash.zeroize();
            c
        }
        256 => {
            let Ok(mut mac) = <HmacSha256 as Mac>::new_from_slice(secret_raw) else {
                return VP_ERR_CRYPTO_FAILED;
            };
            mac.update(&msg);
            let mut hash = mac.finalize().into_bytes();
            let c = truncate_hotp(hash.as_slice(), digits);
            hash.zeroize();
            c
        }
        512 => {
            let Ok(mut mac) = <HmacSha512 as Mac>::new_from_slice(secret_raw) else {
                return VP_ERR_CRYPTO_FAILED;
            };
            mac.update(&msg);
            let mut hash = mac.finalize().into_bytes();
            let c = truncate_hotp(hash.as_slice(), digits);
            hash.zeroize();
            c
        }
        _ => return VP_ERR_INVALID_ARG,
    };

    unsafe {
        *out_code = code;
    }
    VP_OK
}

fn truncate_hotp(hash: &[u8], digits: u32) -> u32 {
    let offset = (hash[hash.len() - 1] & 0x0f) as usize;
    let binary: u32 = ((u32::from(hash[offset]) & 0x7f) << 24)
        | (u32::from(hash[offset + 1]) << 16)
        | (u32::from(hash[offset + 2]) << 8)
        | u32::from(hash[offset + 3]);
    let modulo = 10u32.pow(digits);
    binary % modulo
}

fn warning_to_code(w: Warning) -> u32 {
    match w {
        Warning::StraightRowsOfKeysAreEasyToGuess => 1,
        Warning::ShortKeyboardPatternsAreEasyToGuess => 2,
        Warning::RepeatsLikeAaaAreEasyToGuess => 3,
        Warning::RepeatsLikeAbcAbcAreOnlySlightlyHarderToGuess => 4,
        Warning::ThisIsATop10Password => 5,
        Warning::ThisIsATop100Password => 6,
        Warning::ThisIsACommonPassword => 7,
        Warning::ThisIsSimilarToACommonlyUsedPassword => 8,
        Warning::SequencesLikeAbcAreEasyToGuess => 9,
        Warning::RecentYearsAreEasyToGuess => 10,
        Warning::AWordByItselfIsEasyToGuess => 11,
        Warning::DatesAreOftenEasyToGuess => 12,
        Warning::NamesAndSurnamesByThemselvesAreEasyToGuess => 13,
        Warning::CommonNamesAndSurnamesAreEasyToGuess => 14,
    }
}

fn suggestion_to_bit(s: Suggestion) -> u32 {
    match s {
        Suggestion::UseAFewWordsAvoidCommonPhrases => 1 << 0,
        Suggestion::NoNeedForSymbolsDigitsOrUppercaseLetters => 1 << 1,
        Suggestion::AddAnotherWordOrTwo => 1 << 2,
        Suggestion::CapitalizationDoesntHelpVeryMuch => 1 << 3,
        Suggestion::AllUppercaseIsAlmostAsEasyToGuessAsAllLowercase => 1 << 4,
        Suggestion::ReversedWordsArentMuchHarderToGuess => 1 << 5,
        Suggestion::PredictableSubstitutionsDontHelpVeryMuch => 1 << 6,
        Suggestion::UseALongerKeyboardPatternWithMoreTurns => 1 << 7,
        Suggestion::AvoidRepeatedWordsAndCharacters => 1 << 8,
        Suggestion::AvoidSequences => 1 << 9,
        Suggestion::AvoidRecentYears => 1 << 10,
        Suggestion::AvoidYearsThatAreAssociatedWithYou => 1 << 11,
        Suggestion::AvoidDatesAndYearsThatAreAssociatedWithYou => 1 << 12,
    }
}

fn score_to_u8(score: Score) -> u8 {
    match score {
        Score::Zero => 0,
        Score::One => 1,
        Score::Two => 2,
        Score::Three => 3,
        Score::Four => 4,
        _ => 4,
    }
}

/// Evaluates password strength using `zxcvbn` with optional `\0`-separated UTF-8 [user_inputs].
#[no_mangle]
pub extern "C" fn vp_zxcvbn_evaluate(
    password_ptr: *const u8,
    password_len: usize,
    user_inputs_ptr: *const u8,
    user_inputs_len: usize,
    out_score: *mut u8,
    out_guesses_log10: *mut f64,
    out_warning_code: *mut u32,
    out_suggestion_mask: *mut u32,
) -> i32 {
    if out_score.is_null()
        || out_guesses_log10.is_null()
        || out_warning_code.is_null()
        || out_suggestion_mask.is_null()
    {
        return VP_ERR_INVALID_ARG;
    }

    let password_raw = match unsafe { slice_from_raw(password_ptr, password_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };
    let user_inputs_raw = match unsafe { slice_from_raw(user_inputs_ptr, user_inputs_len) } {
        Ok(s) => s,
        Err(e) => return e,
    };

    let Ok(password_str_full) = std::str::from_utf8(password_raw) else {
        return VP_ERR_INVALID_ARG;
    };
    // Cap evaluated length on a UTF-8 char boundary to avoid O(n^2-n^3) zxcvbn UI freezes.
    let password_str = match password_str_full.char_indices().nth(256) {
        Some((idx, _)) => &password_str_full[..idx],
        None => password_str_full,
    };

    let mut owned_inputs: Vec<&str> = Vec::new();
    if !user_inputs_raw.is_empty() {
        for part in user_inputs_raw.split(|&b| b == 0) {
            if owned_inputs.len() >= 16 {
                break;
            }
            if part.is_empty() {
                continue;
            }
            if let Ok(s) = std::str::from_utf8(part) {
                if !s.trim().is_empty() {
                    let capped = match s.char_indices().nth(128) {
                        Some((idx, _)) => &s[..idx],
                        None => s,
                    };
                    owned_inputs.push(capped);
                }
            }
        }
    }

    let entropy = zxcvbn::zxcvbn(password_str, &owned_inputs);
    let score = score_to_u8(entropy.score());
    let log10 = entropy.guesses_log10();
    let finite_log10 = if log10.is_finite() { log10 } else { 0.0 };

    let mut warning_code = 0u32;
    let mut suggestion_mask = 0u32;
    if let Some(feedback) = entropy.feedback() {
        if let Some(w) = feedback.warning() {
            warning_code = warning_to_code(w);
        }
        for &s in feedback.suggestions() {
            suggestion_mask |= suggestion_to_bit(s);
        }
    }

    unsafe {
        *out_score = score;
        *out_guesses_log10 = finite_log10;
        *out_warning_code = warning_code;
        *out_suggestion_mask = suggestion_mask;
    }
    VP_OK
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn abi_version_and_zeroize_alloc() {
        assert_eq!(vp_crypto_abi_version(), ABI_VERSION);
        let ptr1 = vp_alloc(1);
        assert!(!ptr1.is_null());
        assert_eq!((ptr1 as usize) % std::mem::align_of::<u64>(), 0);
        vp_free_zeroize(ptr1, 1);

        let ptr = vp_alloc(64);
        assert!(!ptr.is_null());
        assert_eq!((ptr as usize) % std::mem::align_of::<u64>(), 0);
        unsafe {
            let s = slice::from_raw_parts_mut(ptr, 64);
            s.fill(0xAB);
            assert_eq!(vp_secure_zeroize(ptr, 64), VP_OK);
            assert!(s.iter().all(|&b| b == 0));
        }
        vp_free_zeroize(ptr, 64);
    }

    #[test]
    fn argon2id_deterministic_and_bounds_checked() {
        let pwd = b"CorrectHorseBatteryStaple!2026";
        let salt = b"0123456789abcdef";
        let mut out1 = [0u8; 32];
        let mut out2 = [0u8; 32];

        assert_eq!(
            vp_derive_kek_argon2id(
                pwd.as_ptr(),
                pwd.len(),
                salt.as_ptr(),
                salt.len(),
                4096,
                1,
                1,
                out1.as_mut_ptr(),
                32,
            ),
            VP_OK
        );
        assert_eq!(
            vp_derive_kek_argon2id(
                pwd.as_ptr(),
                pwd.len(),
                salt.as_ptr(),
                salt.len(),
                4096,
                1,
                1,
                out2.as_mut_ptr(),
                32,
            ),
            VP_OK
        );
        assert_eq!(out1, out2);

        // Reject memory below safety floor
        assert_eq!(
            vp_derive_kek_argon2id(
                pwd.as_ptr(),
                pwd.len(),
                salt.as_ptr(),
                salt.len(),
                1024,
                1,
                1,
                out2.as_mut_ptr(),
                32,
            ),
            VP_ERR_INVALID_ARG
        );
    }

    #[test]
    fn aes256_gcm_round_trip_empty_and_tamper_detection() {
        let key = [0x42u8; 32];
        let nonce = [0x11u8; 12];
        let aad = b"vpx:2|vault-1";
        let plaintext = b"{\"items\":[]}";
        let mut ciphertext = vec![0u8; plaintext.len()];
        let mut tag = [0u8; 16];

        assert_eq!(
            vp_aes256_gcm_encrypt(
                key.as_ptr(),
                key.len(),
                nonce.as_ptr(),
                nonce.len(),
                aad.as_ptr(),
                aad.len(),
                plaintext.as_ptr(),
                plaintext.len(),
                ciphertext.as_mut_ptr(),
                tag.as_mut_ptr(),
            ),
            VP_OK
        );

        let mut decrypted = vec![0u8; plaintext.len()];
        assert_eq!(
            vp_aes256_gcm_decrypt(
                key.as_ptr(),
                key.len(),
                nonce.as_ptr(),
                nonce.len(),
                aad.as_ptr(),
                aad.len(),
                ciphertext.as_ptr(),
                ciphertext.len(),
                tag.as_ptr(),
                tag.len(),
                decrypted.as_mut_ptr(),
            ),
            VP_OK
        );
        assert_eq!(decrypted.as_slice(), plaintext);

        // Tamper AAD -> auth failure and output untouched
        let mut bad_out = vec![0x77u8; plaintext.len()];
        assert_eq!(
            vp_aes256_gcm_decrypt(
                key.as_ptr(),
                key.len(),
                nonce.as_ptr(),
                nonce.len(),
                b"vpx:2|tampered".as_ptr(),
                14,
                ciphertext.as_ptr(),
                ciphertext.len(),
                tag.as_ptr(),
                tag.len(),
                bad_out.as_mut_ptr(),
            ),
            VP_ERR_AUTH_FAILED
        );
        assert!(bad_out.iter().all(|&b| b == 0x77));

        // Empty plaintext encrypt/decrypt with null plaintext pointer
        let mut empty_tag = [0u8; 16];
        assert_eq!(
            vp_aes256_gcm_encrypt(
                key.as_ptr(),
                32,
                nonce.as_ptr(),
                12,
                std::ptr::null(),
                0,
                std::ptr::null(),
                0,
                std::ptr::null_mut(),
                empty_tag.as_mut_ptr(),
            ),
            VP_OK
        );
        assert_eq!(
            vp_aes256_gcm_decrypt(
                key.as_ptr(),
                32,
                nonce.as_ptr(),
                12,
                std::ptr::null(),
                0,
                std::ptr::null(),
                0,
                empty_tag.as_ptr(),
                16,
                std::ptr::null_mut(),
            ),
            VP_OK
        );
    }

    #[test]
    fn rfc6238_totp_test_vectors() {
        // RFC 6238 Appendix B test vector at time = 59s -> counter = 1 (period 30s), 8 digits
        let secret_sha1 = b"12345678901234567890";
        let secret_sha256 = b"12345678901234567890123456789012";
        let secret_sha512 = b"1234567890123456789012345678901234567890123456789012345678901234";

        let mut code = 0u32;
        assert_eq!(
            vp_totp_generate(secret_sha1.as_ptr(), secret_sha1.len(), 1, 1, 8, &mut code),
            VP_OK
        );
        assert_eq!(code, 94287082);

        assert_eq!(
            vp_totp_generate(secret_sha256.as_ptr(), secret_sha256.len(), 1, 256, 8, &mut code),
            VP_OK
        );
        assert_eq!(code, 46119246);

        assert_eq!(
            vp_totp_generate(secret_sha512.as_ptr(), secret_sha512.len(), 1, 512, 8, &mut code),
            VP_OK
        );
        assert_eq!(code, 90693936);
    }

    #[test]
    fn page_size_and_overflow_bounds() {
        let ps = os_page_size();
        assert!(ps >= 4096 && ps.is_power_of_two());
        assert_eq!(checked_page_alloc_len(0, 16384), None);
        assert_eq!(checked_page_alloc_len(32, 16384), Some(16384));
        assert_eq!(checked_page_alloc_len(16385, 16384), Some(32768));
        assert_eq!(checked_page_alloc_len(isize::MAX as usize, 16384), None);
        assert_eq!(checked_page_alloc_len(usize::MAX, 4096), None);

        let secret = LockedSecretBuf::from_slice(b"32-byte-secret-material-test-key");
        assert_eq!(secret.as_slice(), b"32-byte-secret-material-test-key");
        assert!(secret.alloc_len >= secret.len);
    }

    #[test]
    fn aes256_gcm_in_place_zero_copy_and_auth_wipe() {
        let key = [0x55u8; 32];
        let nonce = [0x22u8; 12];
        let aad = b"vpx:2|in-place";
        let mut work = b"super-secret-payload".to_vec();
        let mut tag = [0u8; 16];

        assert_eq!(
            vp_aes256_gcm_encrypt(
                key.as_ptr(),
                key.len(),
                nonce.as_ptr(),
                nonce.len(),
                aad.as_ptr(),
                aad.len(),
                work.as_ptr(),
                work.len(),
                work.as_mut_ptr(),
                tag.as_mut_ptr(),
            ),
            VP_OK
        );
        assert_ne!(work.as_slice(), b"super-secret-payload");

        assert_eq!(
            vp_aes256_gcm_decrypt(
                key.as_ptr(),
                key.len(),
                nonce.as_ptr(),
                nonce.len(),
                aad.as_ptr(),
                aad.len(),
                work.as_ptr(),
                work.len(),
                tag.as_ptr(),
                tag.len(),
                work.as_mut_ptr(),
            ),
            VP_OK
        );
        assert_eq!(work.as_slice(), b"super-secret-payload");

        // In-place auth failure must zeroize the work buffer.
        assert_eq!(
            vp_aes256_gcm_decrypt(
                key.as_ptr(),
                key.len(),
                nonce.as_ptr(),
                nonce.len(),
                b"wrong-aad".as_ptr(),
                9,
                work.as_ptr(),
                work.len(),
                tag.as_ptr(),
                tag.len(),
                work.as_mut_ptr(),
            ),
            VP_ERR_AUTH_FAILED
        );
        assert!(work.iter().all(|&b| b == 0));
    }

    #[test]
    fn zxcvbn_scores_weak_contextual_and_strong_passwords() {
        fn eval(pwd: &str, inputs: &[u8]) -> (u8, f64, u32, u32) {
            let mut score = 0u8;
            let mut log10 = 0.0f64;
            let mut warn = 0u32;
            let mut sugg = 0u32;
            let rc = vp_zxcvbn_evaluate(
                pwd.as_ptr(),
                pwd.len(),
                inputs.as_ptr(),
                inputs.len(),
                &mut score,
                &mut log10,
                &mut warn,
                &mut sugg,
            );
            assert_eq!(rc, VP_OK);
            (score, log10, warn, sugg)
        }

        let (s1, _, w1, _) = eval("123456", &[]);
        assert_eq!(s1, 0);
        assert_ne!(w1, 0);

        let (s2, _, _, _) = eval("Qwerty2026!", &[]);
        assert!(s2 <= 2, "expected Qwerty2026! <= 2, got {}", s2);

        let (s3, log3, _, _) = eval("correct-horse-battery-staple", &[]);
        assert_eq!(s3, 4);
        assert!(log3 > 10.0);

        let (s_without, _, _, _) = eval("VaultPass2026!", &[]);
        let (s_with, log_with, _, _) = eval("VaultPass2026!", b"VaultPass\0alice@example.com");
        assert!(s_with <= s_without);
        assert!(s_with <= 2);
        assert!(log_with < 9.0);

        let (s5, log5, w5, _) = eval("K9#mQx!7Lp2@Vr8z", &[]);
        assert_eq!(s5, 4);
        assert!(log5 >= 10.0);
        assert_eq!(w5, 0);
    }
}
