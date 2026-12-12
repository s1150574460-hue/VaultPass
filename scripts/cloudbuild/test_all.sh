#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

cd "$REPO_ROOT"

echo "=== [1/4] Checking version consistency across all 6 files ==="
node "$SCRIPT_DIR/check_versions.mjs"

echo "=== [2/4] Syntax-checking browser_extension JS files ==="
for js_file in \
  browser_extension/crypto_ipc.js \
  browser_extension/background.js \
  browser_extension/content.js \
  browser_extension/popup.js; do
  node --check "$js_file"
  echo "[PASS] node --check $js_file"
done

echo "=== [3/4] Running Rust tests and building native crypto for Flutter tests ==="
pushd "$REPO_ROOT/rust/vaultpass_crypto" >/dev/null
cargo test --locked
cargo build --release --locked
popd >/dev/null
echo "[NOTE] Skipping rust/vaultpass_nmh on Linux Cloud Build (Windows-only windows-sys crate)."

echo "=== [4/4] Running Flutter pub get, static analysis, and tests ==="
flutter pub get
flutter analyze --no-fatal-infos
flutter test
