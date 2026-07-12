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

collect_android_apk() {
  local src_dir="${ROOT}/build/app/outputs/flutter-apk"
  local dist_dir="${ROOT}/dist/android"
  rm -rf "${dist_dir}"
  mkdir -p "${dist_dir}"
  shopt -s nullglob
  local copied=0

  for apk in "${src_dir}"/*.apk; do
    local base
    base="$(basename "${apk}")"
    case "${base}" in
      *-debug.apk)
        continue
        ;;
      app-release.apk)
        cp "${apk}" "${dist_dir}/${APP_NAME}-android-${APP_RELEASE_LABEL}-universal.apk"
        copied=1
        ;;
      app-armeabi-v7a-release.apk)
        cp "${apk}" "${dist_dir}/${APP_NAME}-android-${APP_RELEASE_LABEL}-armeabi-v7a.apk"
        copied=1
        ;;
      app-arm64-v8a-release.apk)
        cp "${apk}" "${dist_dir}/${APP_NAME}-android-${APP_RELEASE_LABEL}-arm64-v8a.apk"
        copied=1
        ;;
      app-x86_64-release.apk)
        cp "${apk}" "${dist_dir}/${APP_NAME}-android-${APP_RELEASE_LABEL}-x86_64.apk"
        copied=1
        ;;
    esac
  done

  if [ "${copied}" -eq 0 ]; then
    echo "ERROR: No release APK copied to ${dist_dir}" >&2
    return 1
  fi

  echo "APK artifacts in ${dist_dir}:"
  ls -1 "${dist_dir}"
}

collect_android_appbundle() {
  local src="${ROOT}/build/app/outputs/bundle/release/app-release.aab"
  local dist_dir="${ROOT}/dist/android"
  rm -rf "${dist_dir}"
  mkdir -p "${dist_dir}"
  if [ ! -f "${src}" ]; then
    echo "ERROR: AppBundle not found at ${src}" >&2
    return 1
  fi
  cp "${src}" "${dist_dir}/${APP_NAME}-android-${APP_RELEASE_LABEL}.aab"
  echo "AppBundle artifact: ${dist_dir}/${APP_NAME}-android-${APP_RELEASE_LABEL}.aab"
}

collect_ios() {
  local src="${ROOT}/build/ios/Release-iphoneos/Runner.app"
  local dist_dir="${ROOT}/dist/ios"
  rm -rf "${dist_dir}"
  mkdir -p "${dist_dir}"
  if [ ! -d "${src}" ]; then
    echo "ERROR: iOS app not found at ${src}" >&2
    return 1
  fi
  cp -R "${src}" "${dist_dir}/${APP_NAME}-ios-${APP_RELEASE_LABEL}.app"
  echo "iOS artifact: ${dist_dir}/${APP_NAME}-ios-${APP_RELEASE_LABEL}.app"
}

collect_macos() {
  local src="${ROOT}/build/macos/Build/Products/Release/zcode_remote.app"
  local dist_dir="${ROOT}/dist/macos"
  rm -rf "${dist_dir}"
  mkdir -p "${dist_dir}"
  if [ ! -d "${src}" ]; then
    echo "ERROR: macOS app not found at ${src}" >&2
    return 1
  fi
  cp -R "${src}" "${dist_dir}/${APP_NAME}-macos-${APP_RELEASE_LABEL}.app"
  echo "macOS artifact: ${dist_dir}/${APP_NAME}-macos-${APP_RELEASE_LABEL}.app"
}

collect_windows() {
  local src="${ROOT}/build/windows/x64/runner/Release"
  local dist_dir="${ROOT}/dist/windows"
  rm -rf "${dist_dir}"
  mkdir -p "${dist_dir}"
  if [ ! -d "${src}" ]; then
    echo "ERROR: Windows release not found at ${src}" >&2
    return 1
  fi
  if command -v zip >/dev/null 2>&1; then
    rm -f "${dist_dir}/${APP_NAME}-windows-${APP_RELEASE_LABEL}.zip"
    (cd "${src}" && zip -r "${dist_dir}/${APP_NAME}-windows-${APP_RELEASE_LABEL}.zip" .)
    echo "Windows artifact: ${dist_dir}/${APP_NAME}-windows-${APP_RELEASE_LABEL}.zip"
  else
    cp -R "${src}" "${dist_dir}/${APP_NAME}-windows-${APP_RELEASE_LABEL}"
    echo "Windows artifact: ${dist_dir}/${APP_NAME}-windows-${APP_RELEASE_LABEL}"
  fi
}

collect_artifacts() {
  local platform="$1"
  case "$platform" in
    android|apk|android-split)
      collect_android_apk
      ;;
    appbundle)
      collect_android_appbundle
      ;;
    ios)
      collect_ios
      ;;
    macos)
      collect_macos
      ;;
    windows)
      collect_windows
      ;;
  esac
}

APP_VERSION="$(read_version)"
APP_NAME="${ARTIFACT_PREFIX:-ZcodeRemote}"
APP_RELEASE_LABEL="${APP_RELEASE_LABEL:-v${APP_VERSION}}"
verify_changelog_version "${APP_VERSION}"
echo "Building ${APP_NAME} ${APP_VERSION} (${APP_RELEASE_LABEL}) in --release mode"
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

collect_artifacts "$PLATFORM"

echo "Done: ${PLATFORM} built with flutter build --release"
echo "Artifacts collected in ${ROOT}/dist"
