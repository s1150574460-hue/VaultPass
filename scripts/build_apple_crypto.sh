#!/usr/bin/env bash
set -euo pipefail

TARGET_PLATFORM="${1:-all}"
case "$TARGET_PLATFORM" in
  ios|macos|all) ;;
  *)
    echo "Usage: $0 [ios|macos|all]" >&2
    exit 1
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CRATE_DIR="$REPO_ROOT/rust/vaultpass_crypto"
OUT_ROOT="$REPO_ROOT/build/apple_crypto"

PUBSPEC_VERSION="$(grep -E '^version:' "$REPO_ROOT/pubspec.yaml" | head -n1 | sed -E 's/^version:[[:space:]]*//; s/\r$//')"
if [[ -z "$PUBSPEC_VERSION" ]]; then
  echo "Failed to parse version from pubspec.yaml" >&2
  exit 1
fi
APP_VERSION="${PUBSPEC_VERSION%%+*}"
BUILD_NUMBER="${PUBSPEC_VERSION#*+}"
if [[ "$BUILD_NUMBER" == "$PUBSPEC_VERSION" ]]; then
  BUILD_NUMBER="1"
fi

ensure_rust_target() {
  local target="$1"
  if ! rustup target list --installed | grep -qx "$target"; then
    echo "Installing Rust target: $target"
    rustup target add "$target"
  fi
}

verify_abi_symbol() {
  local bin_path="$1"
  if ! nm -gU "$bin_path" | grep -q 'vp_crypto_abi_version'; then
    echo "Missing exported symbol vp_crypto_abi_version in $bin_path" >&2
    exit 1
  fi
}

build_ios_crypto() {
  echo "=== Building iOS arm64 Rust library (VaultPassCrypto.framework) ==="
  ensure_rust_target "aarch64-apple-ios"

  pushd "$CRATE_DIR" >/dev/null
  IPHONEOS_DEPLOYMENT_TARGET=15.0 \
    CARGO_TARGET_AARCH64_APPLE_IOS_RUSTFLAGS="--cfg aes_armv8 --cfg polyval_armv8" \
    cargo build --release --locked --target aarch64-apple-ios
  popd >/dev/null

  local src_dylib="$CRATE_DIR/target/aarch64-apple-ios/release/libvaultpass_crypto.dylib"
  if [[ ! -f "$src_dylib" ]]; then
    echo "Missing iOS Rust dylib: $src_dylib" >&2
    exit 1
  fi

  local fw_dir="$OUT_ROOT/ios/VaultPassCrypto.framework"
  rm -rf "$fw_dir"
  mkdir -p "$fw_dir"

  cp "$src_dylib" "$fw_dir/VaultPassCrypto"
  chmod 0755 "$fw_dir/VaultPassCrypto"
  install_name_tool -id "@rpath/VaultPassCrypto.framework/VaultPassCrypto" "$fw_dir/VaultPassCrypto"

  cat > "$fw_dir/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>VaultPassCrypto</string>
  <key>CFBundleIdentifier</key>
  <string>com.vaultpass.vaultpass.crypto</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>VaultPassCrypto</string>
  <key>CFBundlePackageType</key>
  <string>FMWK</string>
  <key>CFBundleShortVersionString</key>
  <string>${APP_VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${BUILD_NUMBER}</string>
  <key>MinimumOSVersion</key>
  <string>15.0</string>
  <key>CFBundleSupportedPlatforms</key>
  <array>
    <string>iPhoneOS</string>
  </array>
</dict>
</plist>
EOF

  local arch_info
  arch_info="$(lipo -info "$fw_dir/VaultPassCrypto")"
  echo "$arch_info"
  if [[ "$arch_info" != *"arm64"* ]]; then
    echo "Unexpected iOS architectures: $arch_info" >&2
    exit 1
  fi
  verify_abi_symbol "$fw_dir/VaultPassCrypto"
  echo "Built iOS framework: $fw_dir"
}

build_macos_crypto() {
  echo "=== Building macOS Universal Rust library (arm64 + x86_64) ==="
  ensure_rust_target "aarch64-apple-darwin"
  ensure_rust_target "x86_64-apple-darwin"

  pushd "$CRATE_DIR" >/dev/null
  MACOSX_DEPLOYMENT_TARGET=12.0 \
    CARGO_TARGET_AARCH64_APPLE_DARWIN_RUSTFLAGS="--cfg aes_armv8 --cfg polyval_armv8" \
    cargo build --release --locked --target aarch64-apple-darwin
  MACOSX_DEPLOYMENT_TARGET=12.0 cargo build --release --locked --target x86_64-apple-darwin
  popd >/dev/null

  local arm_dylib="$CRATE_DIR/target/aarch64-apple-darwin/release/libvaultpass_crypto.dylib"
  local x64_dylib="$CRATE_DIR/target/x86_64-apple-darwin/release/libvaultpass_crypto.dylib"
  if [[ ! -f "$arm_dylib" || ! -f "$x64_dylib" ]]; then
    echo "Missing macOS Rust dylib build output" >&2
    exit 1
  fi

  local out_dir="$OUT_ROOT/macos"
  local out_dylib="$out_dir/libvaultpass_crypto.dylib"
  rm -rf "$out_dir"
  mkdir -p "$out_dir"

  lipo -create "$arm_dylib" "$x64_dylib" -output "$out_dylib"
  chmod 0755 "$out_dylib"
  install_name_tool -id "@rpath/libvaultpass_crypto.dylib" "$out_dylib"

  local arch_info
  arch_info="$(lipo -info "$out_dylib")"
  echo "$arch_info"
  if [[ "$arch_info" != *"arm64"* || "$arch_info" != *"x86_64"* ]]; then
    echo "Universal dylib missing required architecture: $arch_info" >&2
    exit 1
  fi
  verify_abi_symbol "$out_dylib"
  echo "Built macOS universal dylib: $out_dylib"
}

if [[ "$TARGET_PLATFORM" == "ios" || "$TARGET_PLATFORM" == "all" ]]; then
  build_ios_crypto
fi

if [[ "$TARGET_PLATFORM" == "macos" || "$TARGET_PLATFORM" == "all" ]]; then
  build_macos_crypto
fi
