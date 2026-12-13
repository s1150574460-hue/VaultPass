#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$REPO_ROOT/dist/apple"

PUBSPEC_VERSION="$(grep -E '^version:' "$REPO_ROOT/pubspec.yaml" | head -n1 | sed -E 's/^version:[[:space:]]*//; s/\r$//')"
if [[ -z "$PUBSPEC_VERSION" ]]; then
  echo "Failed to parse version from pubspec.yaml" >&2
  exit 1
fi
APP_VERSION="${PUBSPEC_VERSION%%+*}"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/vaultpass-ios.XXXXXX")"
KEYCHAIN_PATH=""

cleanup() {
  if [[ -n "$KEYCHAIN_PATH" && -f "$KEYCHAIN_PATH" ]]; then
    security delete-keychain "$KEYCHAIN_PATH" >/dev/null 2>&1 || true
  fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

bash "$SCRIPT_DIR/build_apple_crypto.sh" ios

pushd "$REPO_ROOT" >/dev/null
flutter pub get
flutter build ios --release --no-codesign --split-debug-info="$WORK_DIR/symbols-ios"
popd >/dev/null

BUILT_APP="$REPO_ROOT/build/ios/iphoneos/Runner.app"
if [[ ! -d "$BUILT_APP" ]]; then
  echo "Missing built iOS app bundle at $BUILT_APP" >&2
  exit 1
fi

PAYLOAD_DIR="$WORK_DIR/Payload"
APP_DIR="$PAYLOAD_DIR/Runner.app"
mkdir -p "$PAYLOAD_DIR"
ditto "$BUILT_APP" "$APP_DIR"

mkdir -p "$APP_DIR/Frameworks"
rm -rf "$APP_DIR/Frameworks/VaultPassCrypto.framework"
ditto "$REPO_ROOT/build/apple_crypto/ios/VaultPassCrypto.framework" \
  "$APP_DIR/Frameworks/VaultPassCrypto.framework"

mkdir -p "$DIST_DIR"

HAS_P12="${APPLE_IOS_P12_BASE64:-}"
HAS_PASS="${APPLE_IOS_P12_PASSWORD:-}"
HAS_PROV="${APPLE_IOS_PROVISIONING_PROFILE_BASE64:-}"

if [[ -n "$HAS_P12" && -n "$HAS_PASS" && -n "$HAS_PROV" ]]; then
  echo "=== Signing iOS .ipa with provided Apple Distribution/Development credentials ==="
  P12_FILE="$WORK_DIR/cert.p12"
  PROV_FILE="$WORK_DIR/profile.mobileprovision"
  PROV_PLIST="$WORK_DIR/profile.plist"
  ENTITLEMENTS_PLIST="$WORK_DIR/entitlements.plist"

  printf '%s' "$HAS_P12" | base64 --decode > "$P12_FILE"
  printf '%s' "$HAS_PROV" | base64 --decode > "$PROV_FILE"

  KEYCHAIN_PATH="$WORK_DIR/signing.keychain-db"
  KEYCHAIN_PASS="vp_$(date +%s)_$$"
  security create-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  security set-keychain-settings -lut 21600 "$KEYCHAIN_PATH"
  security unlock-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  security import "$P12_FILE" -k "$KEYCHAIN_PATH" -P "$HAS_PASS" -T /usr/bin/codesign
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  security list-keychains -d user -s "$KEYCHAIN_PATH" login.keychain-db || true

  IDENTITY="$(security find-identity -v -p codesigning "$KEYCHAIN_PATH" | grep -E 'Apple Distribution:|iPhone Distribution:|Apple Development:|iPhone Developer:' | head -n1 | sed -E 's/^[[:space:]]*[0-9]+\) [0-9A-Fa-f]+ "(.*)"$/\1/')"
  if [[ -z "$IDENTITY" ]]; then
    echo "No valid iOS codesigning identity found in imported P12" >&2
    exit 1
  fi
  echo "Using iOS signing identity: $IDENTITY"

  security cms -D -i "$PROV_FILE" > "$PROV_PLIST"
  /usr/libexec/PlistBuddy -x -c 'Print :Entitlements' "$PROV_PLIST" > "$ENTITLEMENTS_PLIST"
  cp "$PROV_FILE" "$APP_DIR/embedded.mobileprovision"

  if [[ -n "${APPLE_IOS_BUNDLE_ID:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${APPLE_IOS_BUNDLE_ID}" "$APP_DIR/Info.plist"
  fi

  if [[ -d "$APP_DIR/Frameworks" ]]; then
    while IFS= read -r -d '' dylib; do
      codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN_PATH" "$dylib"
    done < <(find "$APP_DIR/Frameworks" -type f -name '*.dylib' -print0)

    while IFS= read -r -d '' fw; do
      codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN_PATH" "$fw"
    done < <(find "$APP_DIR/Frameworks" -maxdepth 1 -type d -name '*.framework' -print0)
  fi

  codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN_PATH" \
    --entitlements "$ENTITLEMENTS_PLIST" "$APP_DIR"
  codesign --verify --deep --strict --verbose=2 "$APP_DIR"

  OUT_IPA="$DIST_DIR/VaultPass-v${APP_VERSION}-ios-signed.ipa"
else
  echo "=== Building unsigned iOS .ipa (for TrollStore / sideloading) ==="
  rm -rf "$APP_DIR/_CodeSignature"
  OUT_IPA="$DIST_DIR/VaultPass-v${APP_VERSION}-ios-unsigned.ipa"
fi

rm -f "$OUT_IPA" "${OUT_IPA}.sha256"
pushd "$WORK_DIR" >/dev/null
zip -9 -r -y -q "$OUT_IPA" Payload
popd >/dev/null

(cd "$DIST_DIR" && shasum -a 256 "$(basename "$OUT_IPA")" > "$(basename "$OUT_IPA").sha256")
echo "Created iOS IPA: $OUT_IPA"
cat "${OUT_IPA}.sha256"
