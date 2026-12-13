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

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/vaultpass-macos.XXXXXX")"
KEYCHAIN_PATH=""

cleanup() {
  if [[ -n "$KEYCHAIN_PATH" && -f "$KEYCHAIN_PATH" ]]; then
    security delete-keychain "$KEYCHAIN_PATH" >/dev/null 2>&1 || true
  fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

bash "$SCRIPT_DIR/build_apple_crypto.sh" macos

pushd "$REPO_ROOT" >/dev/null
flutter pub get
flutter build macos --release --split-debug-info="$WORK_DIR/symbols-macos"
popd >/dev/null

RELEASE_DIR="$REPO_ROOT/build/macos/Build/Products/Release"
BUILT_APP="$RELEASE_DIR/vaultpass.app"
if [[ ! -d "$BUILT_APP" && -d "$RELEASE_DIR/VaultPass.app" ]]; then
  BUILT_APP="$RELEASE_DIR/VaultPass.app"
fi
if [[ ! -d "$BUILT_APP" ]]; then
  echo "Missing built macOS app bundle in $RELEASE_DIR" >&2
  exit 1
fi

DMG_ROOT="$WORK_DIR/dmg_root"
APP_DIR="$DMG_ROOT/VaultPass.app"
mkdir -p "$DMG_ROOT"
ditto "$BUILT_APP" "$APP_DIR"
ln -s /Applications "$DMG_ROOT/Applications"

mkdir -p "$APP_DIR/Contents/Frameworks"
cp "$REPO_ROOT/build/apple_crypto/macos/libvaultpass_crypto.dylib" \
  "$APP_DIR/Contents/Frameworks/libvaultpass_crypto.dylib"
chmod 0755 "$APP_DIR/Contents/Frameworks/libvaultpass_crypto.dylib"

ENTITLEMENTS_FILE="$REPO_ROOT/macos/Runner/Release.entitlements"
mkdir -p "$DIST_DIR"

create_dmg_with_retry() {
  local src_dir="$1"
  local out_dmg="$2"
  local attempt
  for attempt in 1 2 3; do
    rm -f "$out_dmg"
    if hdiutil create -volname "VaultPass" -srcfolder "$src_dir" -ov -format ULFO "$out_dmg"; then
      return 0
    fi
    echo "hdiutil create attempt $attempt failed, retrying in 3s..." >&2
    sleep 3
  done
  echo "hdiutil create failed after 3 attempts" >&2
  return 1
}

HAS_P12="${APPLE_MACOS_P12_BASE64:-}"
HAS_PASS="${APPLE_MACOS_P12_PASSWORD:-}"

if [[ -n "$HAS_P12" && -n "$HAS_PASS" ]]; then
  echo "=== Signing macOS .app with Developer ID certificate ==="
  P12_FILE="$WORK_DIR/macos_cert.p12"
  printf '%s' "$HAS_P12" | base64 --decode > "$P12_FILE"

  KEYCHAIN_PATH="$WORK_DIR/macos-signing.keychain-db"
  KEYCHAIN_PASS="vp_$(date +%s)_$$"
  security create-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  security set-keychain-settings -lut 21600 "$KEYCHAIN_PATH"
  security unlock-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  security import "$P12_FILE" -k "$KEYCHAIN_PATH" -P "$HAS_PASS" -T /usr/bin/codesign
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  security list-keychains -d user -s "$KEYCHAIN_PATH" login.keychain-db || true

  IDENTITY="$(security find-identity -v -p codesigning "$KEYCHAIN_PATH" | grep -E 'Developer ID Application:|Apple Development:' | head -n1 | sed -E 's/^[[:space:]]*[0-9]+\) [0-9A-Fa-f]+ "(.*)"$/\1/')"
  if [[ -z "$IDENTITY" ]]; then
    echo "No valid macOS codesigning identity found in imported P12" >&2
    exit 1
  fi
  echo "Using macOS signing identity: $IDENTITY"

  while IFS= read -r -d '' dylib; do
    codesign --force --options runtime --timestamp --sign "$IDENTITY" --keychain "$KEYCHAIN_PATH" "$dylib"
  done < <(find "$APP_DIR/Contents/Frameworks" -type f -name '*.dylib' -print0)

  while IFS= read -r -d '' fw; do
    codesign --force --options runtime --timestamp --sign "$IDENTITY" --keychain "$KEYCHAIN_PATH" "$fw"
  done < <(find "$APP_DIR/Contents/Frameworks" -maxdepth 1 -type d -name '*.framework' -print0)

  codesign --force --options runtime --timestamp --sign "$IDENTITY" --keychain "$KEYCHAIN_PATH" \
    --entitlements "$ENTITLEMENTS_FILE" "$APP_DIR"
  codesign --verify --deep --strict --verbose=2 "$APP_DIR"

  OUT_DMG="$DIST_DIR/VaultPass-v${APP_VERSION}-macos-universal-signed.dmg"
  create_dmg_with_retry "$DMG_ROOT" "$OUT_DMG"
  codesign --force --timestamp --sign "$IDENTITY" --keychain "$KEYCHAIN_PATH" "$OUT_DMG"

  if [[ -n "${APPLE_NOTARY_APPLE_ID:-}" && -n "${APPLE_NOTARY_TEAM_ID:-}" && -n "${APPLE_NOTARY_APP_PASSWORD:-}" ]]; then
    echo "=== Notarizing macOS .dmg ==="
    xcrun notarytool submit "$OUT_DMG" \
      --apple-id "$APPLE_NOTARY_APPLE_ID" \
      --team-id "$APPLE_NOTARY_TEAM_ID" \
      --password "$APPLE_NOTARY_APP_PASSWORD" \
      --wait
    xcrun stapler staple "$OUT_DMG"
  fi
else
  echo "=== Ad-hoc signing macOS .app ==="
  while IFS= read -r -d '' dylib; do
    codesign --force --sign - "$dylib"
  done < <(find "$APP_DIR/Contents/Frameworks" -type f -name '*.dylib' -print0)

  while IFS= read -r -d '' fw; do
    codesign --force --sign - "$fw"
  done < <(find "$APP_DIR/Contents/Frameworks" -maxdepth 1 -type d -name '*.framework' -print0)

  codesign --force --sign - --entitlements "$ENTITLEMENTS_FILE" "$APP_DIR"
  codesign --verify --deep --strict "$APP_DIR"

  OUT_DMG="$DIST_DIR/VaultPass-v${APP_VERSION}-macos-universal-adhoc.dmg"
  create_dmg_with_retry "$DMG_ROOT" "$OUT_DMG"
fi

rm -f "${OUT_DMG}.sha256"
(cd "$DIST_DIR" && shasum -a 256 "$(basename "$OUT_DMG")" > "$(basename "$OUT_DMG").sha256")
echo "Created macOS DMG: $OUT_DMG"
cat "${OUT_DMG}.sha256"
