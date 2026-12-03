#ifndef RUNNER_WINDOWS_TPM_KEYSTORE_H_
#define RUNNER_WINDOWS_TPM_KEYSTORE_H_

#include <string>

namespace VaultPassTpmKeystore {

struct CapabilityResult {
  bool supported = false;
  std::string backing = "none";  // "tpm_cng", "software_cng", or "none"
};

struct SealResult {
  bool ok = false;
  std::string wrapped_base64;
  std::string backing;
  std::string error_code;
  std::string error_message;
};

struct UnsealResult {
  bool ok = false;
  std::string dek_base64;
  std::string error_code;
  std::string error_message;
};

struct DeleteResult {
  bool ok = false;
  std::string error_code;
  std::string error_message;
};

CapabilityResult GetHardwareCapability();
SealResult SealDek(const std::string& vault_id, const std::string& dek_base64);
UnsealResult UnsealDek(const std::string& vault_id,
                       const std::string& wrapped_base64,
                       const std::string& backing);
DeleteResult DeleteKey(const std::string& vault_id);

}  // namespace VaultPassTpmKeystore

#endif  // RUNNER_WINDOWS_TPM_KEYSTORE_H_
