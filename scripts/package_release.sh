#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

APP_NAME="StageShield"
BUILD_DIR="dist"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
RELEASE_DIR="${BUILD_DIR}/release"

if [[ ! -d "${APP_BUNDLE}" ]]; then
    echo "→ ${APP_BUNDLE} not found. Running universal build first..."
    bash build.sh --universal
fi

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${APP_BUNDLE}/Contents/Info.plist" 2>/dev/null || echo "1.2.0")"
VERSION="${1:-${VERSION}}"
VERSION="${VERSION#v}"

PREFIX="${APP_NAME}-${VERSION}-macOS-Universal"
DMG_PATH="${RELEASE_DIR}/${PREFIX}.dmg"
ZIP_PATH="${RELEASE_DIR}/${PREFIX}.zip"
TAR_PATH="${RELEASE_DIR}/${PREFIX}.tar.gz"
STAGING_DIR="$(mktemp -d)"

rm -rf "${RELEASE_DIR}"
mkdir -p "${RELEASE_DIR}"

echo "================================================================="
echo "  Packaging ${APP_NAME} v${VERSION} release artifacts"
echo "================================================================="

# 1. Copy .app bundle + Applications symlink into DMG staging folder
ditto "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGING_DIR}/Applications"

# 2. Build compressed .dmg installer
echo "→ Creating ${DMG_PATH}..."
hdiutil create \
    -volname "${APP_NAME} ${VERSION}" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    "${DMG_PATH}" >/dev/null

# 3. Build macOS-safe .zip (preserves bundle metadata & symlinks)
echo "→ Creating ${ZIP_PATH}..."
ditto -c -k --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"

# 4. Build .tar.gz bundle archive
echo "→ Creating ${TAR_PATH}..."
tar -czf "${TAR_PATH}" -C "${BUILD_DIR}" "${APP_NAME}.app"

# 5. Generate SHA256 checksums
echo "→ Generating SHA256SUMS.txt..."
(
    cd "${RELEASE_DIR}"
    shasum -a 256 "${PREFIX}.dmg" "${PREFIX}.zip" "${PREFIX}.tar.gz" > SHA256SUMS.txt
)

rm -rf "${STAGING_DIR}"

echo "✅ Release artifacts ready in ${RELEASE_DIR}/:"
ls -lh "${RELEASE_DIR}"
