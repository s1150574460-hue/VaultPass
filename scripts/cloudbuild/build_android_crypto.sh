#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CRATE_DIR="$REPO_ROOT/rust/vaultpass_crypto"
JNILIBS_DIR="$REPO_ROOT/android/app/src/main/jniLibs"

NDK_DIR="${ANDROID_NDK_HOME:-${ANDROID_HOME:-/opt/android-sdk}/ndk/28.2.13676358}"
NDK_BIN="$NDK_DIR/toolchains/llvm/prebuilt/linux-x86_64/bin"

if [[ ! -d "$NDK_BIN" ]]; then
  echo "Android NDK LLVM bin directory not found: $NDK_BIN" >&2
  exit 1
fi

export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="${NDK_BIN}/aarch64-linux-android26-clang"
export CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER="${NDK_BIN}/armv7a-linux-androideabi26-clang"
export CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER="${NDK_BIN}/x86_64-linux-android26-clang"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_RUSTFLAGS="--cfg aes_armv8 --cfg polyval_armv8 -C link-arg=-Wl,-z,max-page-size=16384 -C link-arg=-Wl,--gc-sections -C link-arg=-Wl,--as-needed"
export CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384 -C link-arg=-Wl,--gc-sections -C link-arg=-Wl,--as-needed"
export CARGO_TARGET_X86_64_LINUX_ANDROID_RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384 -C link-arg=-Wl,--gc-sections -C link-arg=-Wl,--as-needed"

TARGETS=(
  "aarch64-linux-android:arm64-v8a"
  "armv7-linux-androideabi:armeabi-v7a"
  "x86_64-linux-android:x86_64"
)

pushd "$CRATE_DIR" >/dev/null
for entry in "${TARGETS[@]}"; do
  triple="${entry%%:*}"
  abi="${entry##*:}"
  echo "=== Building Android $abi ($triple) ==="
  cargo build --release --locked --target "$triple"

  src_so="$CRATE_DIR/target/$triple/release/libvaultpass_crypto.so"
  dst_dir="$JNILIBS_DIR/$abi"
  dst_so="$dst_dir/libvaultpass_crypto.so"
  if [[ ! -f "$src_so" ]]; then
    echo "Missing built shared library: $src_so" >&2
    exit 1
  fi
  mkdir -p "$dst_dir"
  cp -f "$src_so" "$dst_so"
  size_bytes="$(wc -c < "$dst_so")"
  echo "Copied: $dst_so (${size_bytes} bytes)"
done
popd >/dev/null
