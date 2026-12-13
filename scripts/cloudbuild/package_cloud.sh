#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DIST_DIR="$REPO_ROOT/dist/cloud"
GRADLE_PROPS="$REPO_ROOT/android/gradle.properties"
KEY_PROPS="$REPO_ROOT/android/key.properties"
KEYSTORE_FILE="$REPO_ROOT/android/release-keystore.jks"

PUBSPEC_VERSION="$(grep -E '^version:' "$REPO_ROOT/pubspec.yaml" | head -n1 | sed -E 's/^version:[[:space:]]*//; s/\r$//')"
if [[ -z "$PUBSPEC_VERSION" ]]; then
  echo "Failed to parse version from pubspec.yaml" >&2
  exit 1
fi
APP_VERSION="${PUBSPEC_VERSION%%+*}"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/vaultpass-cloud-pkg.XXXXXX")"
GRADLE_PROPS_BACKUP=""
CREATED_SIGNING_FILES=false

cleanup() {
  if [[ -n "$GRADLE_PROPS_BACKUP" && -f "$GRADLE_PROPS_BACKUP" ]]; then
    cp -f "$GRADLE_PROPS_BACKUP" "$GRADLE_PROPS" || true
  fi
  if [[ "$CREATED_SIGNING_FILES" == "true" ]]; then
    rm -f "$KEY_PROPS" "$KEYSTORE_FILE" || true
  fi
  rm -rf "$WORK_DIR" || true
}
trap cleanup EXIT

cd "$REPO_ROOT"

if [[ -n "${CI_GRADLE_MAX_HEAP:-}" && -f "$GRADLE_PROPS" ]]; then
  GRADLE_PROPS_BACKUP="$WORK_DIR/gradle.properties.bak"
  cp "$GRADLE_PROPS" "$GRADLE_PROPS_BACKUP"
  echo "=== Applying CI Gradle heap cap: -Xmx${CI_GRADLE_MAX_HEAP} ==="
  sed -i -E "s|^org\.gradle\.jvmargs=.*$|org.gradle.jvmargs=-Xmx${CI_GRADLE_MAX_HEAP} -XX:MaxMetaspaceSize=${CI_GRADLE_MAX_METASPACE:-768m} -XX:ReservedCodeCacheSize=256m -XX:+HeapDumpOnOutOfMemoryError|" "$GRADLE_PROPS"
fi

if [[ -n "${ANDROID_KEYSTORE_BASE64:-}" && -n "${ANDROID_KEYSTORE_PASSWORD:-}" && -n "${ANDROID_KEY_ALIAS:-}" && -n "${ANDROID_KEY_PASSWORD:-}" ]]; then
  echo "=== Configuring Android release keystore from CI environment ==="
  CREATED_SIGNING_FILES=true
  printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode > "$KEYSTORE_FILE"
  cat > "$KEY_PROPS" <<EOF
storePassword=${ANDROID_KEYSTORE_PASSWORD}
keyPassword=${ANDROID_KEY_PASSWORD}
keyAlias=${ANDROID_KEY_ALIAS}
storeFile=release-keystore.jks
EOF
else
  echo "[INFO] Release keystore env vars not set; Android build will use debug signing fallback."
fi

echo "=== Ensuring Flutter dependencies ==="
flutter pub get

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"

if [[ "${BUILD_APK:-true}" == "true" ]]; then
  echo "=== Building Android Release APKs (split-per-abi, compressed jniLibs) ==="
  VP_COMPRESS_NATIVE_LIBS=true flutter build apk --release \
    --split-per-abi \
    --split-debug-info="$WORK_DIR/symbols-android"
  ARM64_APK="$REPO_ROOT/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk"
  ARMV7_APK="$REPO_ROOT/build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk"
  if [[ ! -f "$ARM64_APK" ]]; then
    echo "Missing built arm64-v8a APK at $ARM64_APK" >&2
    exit 1
  fi
  cp -f "$ARM64_APK" "$DIST_DIR/VaultPass-${APP_VERSION}-arm64-v8a-release.apk"
  if [[ -f "$ARMV7_APK" ]]; then
    cp -f "$ARMV7_APK" "$DIST_DIR/VaultPass-${APP_VERSION}-armeabi-v7a-release.apk"
  fi
fi

if [[ "${BUILD_AAB:-false}" == "true" ]]; then
  echo "=== Building Android Release AAB ==="
  VP_COMPRESS_NATIVE_LIBS=false flutter build appbundle --release \
    --split-debug-info="$WORK_DIR/symbols-android"
  AAB_SRC="$REPO_ROOT/build/app/outputs/bundle/release/app-release.aab"
  if [[ ! -f "$AAB_SRC" ]]; then
    echo "Missing built AAB at $AAB_SRC" >&2
    exit 1
  fi
  cp -f "$AAB_SRC" "$DIST_DIR/VaultPass-${APP_VERSION}-release.aab"
fi

echo "=== Packaging Chromium/Edge Browser Extension ==="
CHROMIUM_ZIP="$DIST_DIR/VaultPass-${APP_VERSION}-Browser-Extension.zip"
pushd "$REPO_ROOT/browser_extension" >/dev/null
zip -r -q "$CHROMIUM_ZIP" .
popd >/dev/null

echo "=== Packaging Firefox Browser Extension ==="
FIREFOX_STAGE="$WORK_DIR/firefox_extension"
mkdir -p "$FIREFOX_STAGE"
cp -a "$REPO_ROOT/browser_extension/." "$FIREFOX_STAGE/"
cp -f "$FIREFOX_STAGE/manifest.firefox.json" "$FIREFOX_STAGE/manifest.json"
rm -f "$FIREFOX_STAGE/manifest.firefox.json"
FIREFOX_ZIP="$DIST_DIR/VaultPass-${APP_VERSION}-Browser-Extension-Firefox.zip"
pushd "$FIREFOX_STAGE" >/dev/null
zip -r -q "$FIREFOX_ZIP" .
popd >/dev/null

cp -f "$REPO_ROOT/browser_extension/README.md" "$DIST_DIR/浏览器助手扩展安装说明.md"

echo "=== Generating SHA256SUMS-cloud.txt ==="
pushd "$DIST_DIR" >/dev/null
rm -f SHA256SUMS-cloud.txt
find . -maxdepth 1 -type f ! -name 'SHA256SUMS-cloud.txt' -printf '%P\n' | LC_ALL=C sort | xargs -r sha256sum > SHA256SUMS-cloud.txt
echo "--- Packaged Artifacts ---"
ls -lh
echo "--- SHA-256 Checksums ---"
cat SHA256SUMS-cloud.txt
popd >/dev/null
