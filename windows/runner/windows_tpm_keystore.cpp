#include "windows_tpm_keystore.h"

#include <windows.h>
#include <ncrypt.h>

#include <cstdint>
#include <cstdio>
#include <cwchar>
#include <vector>

namespace VaultPassTpmKeystore {
namespace {

struct ScopedProv {
  NCRYPT_PROV_HANDLE handle = 0;
  ~ScopedProv() {
    if (handle != 0) {
      ::NCryptFreeObject(handle);
    }
  }
};

struct ScopedKey {
  NCRYPT_KEY_HANDLE handle = 0;
  ~ScopedKey() {
    if (handle != 0) {
      ::NCryptFreeObject(handle);
    }
  }
};

struct ScopedSecretBytes {
  std::vector<uint8_t> bytes;
  ~ScopedSecretBytes() {
    if (!bytes.empty()) {
      ::SecureZeroMemory(bytes.data(), bytes.size());
    }
  }
};

bool IsSafeVaultId(const std::string& id) {
  if (id.empty() || id.size() > 128) return false;
  for (char c : id) {
    const bool is_alpha =
        (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
    const bool is_digit = (c >= '0' && c <= '9');
    if (!is_alpha && !is_digit && c != '_' && c != '-') {
      return false;
    }
  }
  return true;
}

std::wstring BuildKeyName(const std::string& vault_id) {
  std::wstring out = L"VaultPass_HW_DEK_";
  for (char c : vault_id) {
    out.push_back(static_cast<wchar_t>(static_cast<unsigned char>(c)));
  }
  return out;
}

std::string FormatNtStatus(const char* prefix, SECURITY_STATUS status) {
  char buf[128] = {0};
  std::snprintf(buf, sizeof(buf), "%s (0x%08lX)", prefix,
                static_cast<unsigned long>(status));
  return std::string(buf);
}

std::string Base64Encode(const uint8_t* data, size_t len) {
  static constexpr char kAlphabet[] =
      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  std::string out;
  out.reserve(((len + 2) / 3) * 4);
  size_t i = 0;
  while (i + 2 < len) {
    const uint32_t v = (static_cast<uint32_t>(data[i]) << 16) |
                       (static_cast<uint32_t>(data[i + 1]) << 8) |
                       static_cast<uint32_t>(data[i + 2]);
    out.push_back(kAlphabet[(v >> 18) & 0x3F]);
    out.push_back(kAlphabet[(v >> 12) & 0x3F]);
    out.push_back(kAlphabet[(v >> 6) & 0x3F]);
    out.push_back(kAlphabet[v & 0x3F]);
    i += 3;
  }
  const size_t rem = len - i;
  if (rem == 1) {
    const uint32_t v = static_cast<uint32_t>(data[i]) << 16;
    out.push_back(kAlphabet[(v >> 18) & 0x3F]);
    out.push_back(kAlphabet[(v >> 12) & 0x3F]);
    out.push_back('=');
    out.push_back('=');
  } else if (rem == 2) {
    const uint32_t v = (static_cast<uint32_t>(data[i]) << 16) |
                       (static_cast<uint32_t>(data[i + 1]) << 8);
    out.push_back(kAlphabet[(v >> 18) & 0x3F]);
    out.push_back(kAlphabet[(v >> 12) & 0x3F]);
    out.push_back(kAlphabet[(v >> 6) & 0x3F]);
    out.push_back('=');
  }
  return out;
}

bool Base64Decode(const std::string& input, std::vector<uint8_t>* out) {
  out->clear();
  out->reserve((input.size() * 3) / 4 + 3);
  uint32_t val = 0;
  int valb = -8;
  for (unsigned char c : input) {
    if (c == ' ' || c == '\r' || c == '\n' || c == '\t') continue;
    if (c == '=') break;
    int d = -1;
    if (c >= 'A' && c <= 'Z') {
      d = c - 'A';
    } else if (c >= 'a' && c <= 'z') {
      d = c - 'a' + 26;
    } else if (c >= '0' && c <= '9') {
      d = c - '0' + 52;
    } else if (c == '+') {
      d = 62;
    } else if (c == '/') {
      d = 63;
    } else {
      return false;
    }
    val = (val << 6) + static_cast<uint32_t>(d);
    valb += 6;
    if (valb >= 0) {
      out->push_back(static_cast<uint8_t>((val >> valb) & 0xFF));
      valb -= 8;
    }
  }
  return !out->empty();
}

SECURITY_STATUS SealWithProviderHandle(NCRYPT_PROV_HANDLE prov_handle,
                                       bool is_tpm_provider,
                                       const std::wstring& key_name,
                                       std::vector<uint8_t>* dek_bytes,
                                       std::vector<uint8_t>* out_cipher) {
  ScopedKey key;
  SECURITY_STATUS st = ::NCryptCreatePersistedKey(
      prov_handle, &key.handle, BCRYPT_RSA_ALGORITHM, key_name.c_str(), 0,
      NCRYPT_OVERWRITE_KEY_FLAG);
  if (st != ERROR_SUCCESS) return st;

  DWORD key_bits = 2048;
  st = ::NCryptSetProperty(
      key.handle, NCRYPT_LENGTH_PROPERTY, reinterpret_cast<PBYTE>(&key_bits),
      sizeof(key_bits), 0);
  if (st != ERROR_SUCCESS) return st;

  DWORD export_policy = 0;
  st = ::NCryptSetProperty(key.handle, NCRYPT_EXPORT_POLICY_PROPERTY,
                           reinterpret_cast<PBYTE>(&export_policy),
                           sizeof(export_policy), 0);
  if (st != ERROR_SUCCESS && !(is_tpm_provider && st == NTE_NOT_SUPPORTED)) {
    return st;
  }

  st = ::NCryptFinalizeKey(key.handle, 0);
  if (st != ERROR_SUCCESS) return st;

  BCRYPT_OAEP_PADDING_INFO padding = {BCRYPT_SHA256_ALGORITHM, nullptr, 0};
  DWORD cipher_len = 0;
  st = ::NCryptEncrypt(key.handle, dek_bytes->data(),
                       static_cast<DWORD>(dek_bytes->size()), &padding, nullptr,
                       0, &cipher_len, NCRYPT_PAD_OAEP_FLAG);
  if (st != ERROR_SUCCESS || cipher_len == 0) {
    const SECURITY_STATUS err = st != ERROR_SUCCESS ? st : NTE_FAIL;
    ::NCryptDeleteKey(key.handle, 0);
    key.handle = 0;
    return err;
  }

  out_cipher->assign(cipher_len, 0);
  DWORD written = 0;
  st = ::NCryptEncrypt(
      key.handle, dek_bytes->data(), static_cast<DWORD>(dek_bytes->size()),
      &padding, out_cipher->data(), cipher_len, &written, NCRYPT_PAD_OAEP_FLAG);
  if (st != ERROR_SUCCESS || written == 0) {
    out_cipher->clear();
    const SECURITY_STATUS err = st != ERROR_SUCCESS ? st : NTE_FAIL;
    ::NCryptDeleteKey(key.handle, 0);
    key.handle = 0;
    return err;
  }
  out_cipher->resize(written);
  return ERROR_SUCCESS;
}

SECURITY_STATUS UnsealWithProvider(LPCWSTR provider_name,
                                   const std::wstring& key_name,
                                   std::vector<uint8_t>* cipher_bytes,
                                   std::vector<uint8_t>* out_plain) {
  ScopedProv prov;
  SECURITY_STATUS st = ::NCryptOpenStorageProvider(&prov.handle, provider_name, 0);
  if (st != ERROR_SUCCESS) return st;

  ScopedKey key;
  st = ::NCryptOpenKey(prov.handle, &key.handle, key_name.c_str(), 0, 0);
  if (st != ERROR_SUCCESS) return st;

  BCRYPT_OAEP_PADDING_INFO padding = {BCRYPT_SHA256_ALGORITHM, nullptr, 0};
  DWORD plain_len = 0;
  st = ::NCryptDecrypt(key.handle, cipher_bytes->data(),
                       static_cast<DWORD>(cipher_bytes->size()), &padding,
                       nullptr, 0, &plain_len, NCRYPT_PAD_OAEP_FLAG);
  if (st != ERROR_SUCCESS) return st;
  if (plain_len == 0) return NTE_FAIL;

  out_plain->assign(plain_len, 0);
  DWORD written = 0;
  st = ::NCryptDecrypt(key.handle, cipher_bytes->data(),
                       static_cast<DWORD>(cipher_bytes->size()), &padding,
                       out_plain->data(), plain_len, &written,
                       NCRYPT_PAD_OAEP_FLAG);
  if (st != ERROR_SUCCESS) {
    if (!out_plain->empty()) {
      ::SecureZeroMemory(out_plain->data(), out_plain->size());
    }
    out_plain->clear();
    return st;
  }
  out_plain->resize(written);
  return ERROR_SUCCESS;
}

SECURITY_STATUS DeleteFromProvider(LPCWSTR provider_name,
                                   const std::wstring& key_name) {
  ScopedProv prov;
  SECURITY_STATUS st =
      ::NCryptOpenStorageProvider(&prov.handle, provider_name, 0);
  if (st != ERROR_SUCCESS) {
    if (st == NTE_NOT_FOUND || st == NTE_BAD_KEYSET ||
        st == NTE_PROV_TYPE_NOT_DEF || st == NTE_KEYSET_NOT_DEF ||
        st == NTE_BAD_PROVIDER) {
      return ERROR_SUCCESS;
    }
    return st;
  }
  ScopedKey key;
  st = ::NCryptOpenKey(prov.handle, &key.handle, key_name.c_str(), 0, 0);
  if (st != ERROR_SUCCESS) {
    if (st == NTE_NOT_FOUND || st == NTE_BAD_KEYSET) {
      return ERROR_SUCCESS;
    }
    return st;
  }
  st = ::NCryptDeleteKey(key.handle, 0);
  if (st == ERROR_SUCCESS) {
    // NCryptDeleteKey releases the key handle upon success.
    key.handle = 0;
    return ERROR_SUCCESS;
  }
  if (st == NTE_NOT_FOUND || st == NTE_BAD_KEYSET) {
    return ERROR_SUCCESS;
  }
  return st;
}

}  // namespace

CapabilityResult GetHardwareCapability() {
  ScopedProv tpm_prov;
  if (::NCryptOpenStorageProvider(&tpm_prov.handle,
                                  MS_PLATFORM_CRYPTO_PROVIDER, 0) ==
      ERROR_SUCCESS) {
    return {true, "tpm_cng"};
  }
  ScopedProv ksp_prov;
  if (::NCryptOpenStorageProvider(&ksp_prov.handle, MS_KEY_STORAGE_PROVIDER,
                                  0) == ERROR_SUCCESS) {
    return {true, "software_cng"};
  }
  return {false, "none"};
}

SealResult SealDek(const std::string& vault_id, const std::string& dek_base64) {
  SealResult res;
  if (!IsSafeVaultId(vault_id)) {
    res.error_code = "INVALID_ARG";
    res.error_message = "Invalid vaultId";
    return res;
  }

  ScopedSecretBytes dek_secret;
  if (!Base64Decode(dek_base64, &dek_secret.bytes) ||
      dek_secret.bytes.size() != 32) {
    res.error_code = "INVALID_ARG";
    res.error_message = "Invalid DEK payload";
    return res;
  }

  const std::wstring key_name = BuildKeyName(vault_id);
  std::vector<uint8_t> cipher_bytes;

  ScopedProv tpm_prov;
  const SECURITY_STATUS tpm_open_st = ::NCryptOpenStorageProvider(
      &tpm_prov.handle, MS_PLATFORM_CRYPTO_PROVIDER, 0);
  if (tpm_open_st == ERROR_SUCCESS) {
    const SECURITY_STATUS st = SealWithProviderHandle(
        tpm_prov.handle, true, key_name, &dek_secret.bytes, &cipher_bytes);
    if (st == ERROR_SUCCESS) {
      res.ok = true;
      res.backing = "tpm_cng";
      res.wrapped_base64 =
          Base64Encode(cipher_bytes.data(), cipher_bytes.size());
      return res;
    }
    res.error_code = "TPM_SEAL_FAILED";
    res.error_message = FormatNtStatus("Windows TPM CNG seal failed", st);
    return res;
  }

  ::OutputDebugStringA(
      FormatNtStatus("VaultPass: TPM provider unavailable; using software CNG",
                     tpm_open_st)
          .c_str());
  ScopedProv ksp_prov;
  SECURITY_STATUS st = ::NCryptOpenStorageProvider(
      &ksp_prov.handle, MS_KEY_STORAGE_PROVIDER, 0);
  if (st == ERROR_SUCCESS) {
    st = SealWithProviderHandle(ksp_prov.handle, false, key_name,
                                &dek_secret.bytes, &cipher_bytes);
  }
  if (st == ERROR_SUCCESS) {
    res.ok = true;
    res.backing = "software_cng";
    res.wrapped_base64 = Base64Encode(cipher_bytes.data(), cipher_bytes.size());
    return res;
  }

  res.error_code = "CRYPTO_ERROR";
  res.error_message = FormatNtStatus("Windows CNG seal failed", st);
  return res;
}

UnsealResult UnsealDek(const std::string& vault_id,
                       const std::string& wrapped_base64,
                       const std::string& backing) {
  UnsealResult res;
  if (!IsSafeVaultId(vault_id)) {
    res.error_code = "INVALID_ARG";
    res.error_message = "Invalid vaultId";
    return res;
  }

  std::vector<uint8_t> cipher_bytes;
  if (!Base64Decode(wrapped_base64, &cipher_bytes)) {
    res.error_code = "INVALID_ARG";
    res.error_message = "Invalid wrapped key encoding";
    return res;
  }

  LPCWSTR provider = nullptr;
  if (backing == "tpm_cng") {
    provider = MS_PLATFORM_CRYPTO_PROVIDER;
  } else if (backing == "software_cng") {
    provider = MS_KEY_STORAGE_PROVIDER;
  } else {
    res.error_code = "INVALID_ARG";
    res.error_message = "Unsupported Windows CNG backing mode";
    return res;
  }

  const std::wstring key_name = BuildKeyName(vault_id);
  ScopedSecretBytes plain_secret;
  const SECURITY_STATUS st =
      UnsealWithProvider(provider, key_name, &cipher_bytes, &plain_secret.bytes);

  if (st == NTE_BAD_KEYSET || st == NTE_NOT_FOUND) {
    res.error_code = "KEY_MISSING";
    res.error_message = "Windows CNG hardware key missing";
    return res;
  }
  if (st != ERROR_SUCCESS || plain_secret.bytes.size() != 32) {
    res.error_code = "CRYPTO_ERROR";
    res.error_message = FormatNtStatus("Windows CNG unseal failed", st);
    return res;
  }

  res.ok = true;
  res.dek_base64 =
      Base64Encode(plain_secret.bytes.data(), plain_secret.bytes.size());
  return res;
}

DeleteResult DeleteKey(const std::string& vault_id) {
  DeleteResult res;
  if (!IsSafeVaultId(vault_id)) {
    res.error_code = "INVALID_ARG";
    res.error_message = "Invalid vaultId";
    return res;
  }
  const std::wstring key_name = BuildKeyName(vault_id);
  const SECURITY_STATUS tpm_st =
      DeleteFromProvider(MS_PLATFORM_CRYPTO_PROVIDER, key_name);
  const SECURITY_STATUS ksp_st =
      DeleteFromProvider(MS_KEY_STORAGE_PROVIDER, key_name);
  if (tpm_st != ERROR_SUCCESS) {
    res.error_code = "DELETE_KEY_FAILED";
    res.error_message = FormatNtStatus("Windows CNG key delete failed", tpm_st);
    return res;
  }
  if (ksp_st != ERROR_SUCCESS) {
    res.error_code = "DELETE_KEY_FAILED";
    res.error_message = FormatNtStatus("Windows CNG key delete failed", ksp_st);
    return res;
  }
  res.ok = true;
  return res;
}

}  // namespace VaultPassTpmKeystore
