#!/usr/bin/env bash
# Production Flutter build for zcode_remote.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

read_version() {
  grep '^version:' pubspec.yaml | awk '{print $2}' | cut -d'+' -f1
}

verify_changelog_version() {
  local version="$1"
  local changelog="${ROOT}/CHANGELOG.md"

  if [ ! -f "${changelog}" ]; then
    echo "ERROR: CHANGELOG.md not found at ${changelog}" >&2
    exit 1
  fi

  if ! grep -qE "^##[[:space:]]+${version//./\\.}([[:space:]]|$)" "${changelog}"; then
    echo "ERROR: CHANGELOG.md has no section for version ${version}" >&2
    exit 1
  fi
}

print_changelog_version() {
  local version="$1"
  local changelog="${ROOT}/CHANGELOG.md"
  awk "
    BEGIN { found=0 }
    /^##[[:space:]]+${version//./\\.}([[:space:]]|$)/ { found=1; next }
    /^##[[:space:]]+/ { if (found) exit }
    found { print }
  " "${changelog}"
}

reject_debug_args() {
  for arg in "$@"; do
    case "$arg" in
      --debug|debug)
        echo "ERROR: Debug build is not allowed. Remove --debug and use this script." >&2
        exit 1
        ;;
      --profile|profile)
        echo "ERROR: Profile build is not allowed for release artifacts." >&2
        exit 1
        ;;
    esac
  done
}

warn_release_signing() {
  if [ ! -f "${ROOT}/android/key.properties" ]; then
    echo "WARNING: android/key.properties not found — Flutter builds in --release mode,"
    echo "         but APK/AppBundle will be signed with the debug keystore (not for store publish)."
  fi
}

verify_android_release_output() {
  local dir="${ROOT}/build/app/outputs/flutter-apk"
  shopt -s nullglob
  local release_apks=("${dir}"/*-release*.apk)

  if [ "${#release_apks[@]}" -eq 0 ]; then
    echo "ERROR: No *-release*.apk in ${dir}. Build may have run in debug mode." >&2
    ls -la "${dir}" 2>/dev/null || true
    exit 1
  fi

  local debug_apk
  for debug_apk in "${dir}"/*-debug.apk; do
    echo "Removing leftover debug APK: $(basename "${debug_apk}")"
    rm -f "${debug_apk}" "${debug_apk}.sha1"
  done

  echo "OK: Flutter release APK(s):"
  for apk in "${release_apks[@]}"; do
    echo "  - $(basename "${apk}")"
  done
}

APP_VERSION="$(read_version)"
verify_changelog_version "${APP_VERSION}"
echo "Building ZCode Remote ${APP_VERSION} in --release mode"
echo ""
echo "Changelog for ${APP_VERSION}:"
print_changelog_version "${APP_VERSION}"
echo ""

PLATFORM="${1:?Usage: $0 <apk|android-split|appbundle|ios|macos|windows> [extra flutter build args...]}"
shift || true
reject_debug_args "$@"

case "$PLATFORM" in
  android|apk)
    warn_release_signing
    flutter pub get
    flutter build apk --release "$@"
    verify_android_release_output
    ;;
  android-split)
    warn_release_signing
    flutter pub get
    flutter build apk --release --split-per-abi "$@"
    verify_android_release_output
    ;;
  appbundle)
    warn_release_signing
    flutter pub get
    flutter build appbundle --release "$@"
    ;;
  ios)
    flutter pub get
    flutter build ios --release --no-codesign "$@"
    ;;
  macos)
    flutter pub get
    flutter build macos --release "$@"
    ;;
  windows)
    flutter pub get
    flutter build windows --release "$@"
    ;;
  *)
    echo "Unknown platform: $PLATFORM" >&2
    exit 1
    ;;
esac

echo "Done: ${PLATFORM} built with flutter build --release"
