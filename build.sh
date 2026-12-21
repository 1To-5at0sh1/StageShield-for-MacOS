#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="StageShield"
BUNDLE_ID="com.stageshield.app"
GITHUB_REPO_DEFAULT="${GITHUB_REPO:-1To-5at0sh1/StageShield-for-MacOS}"
APP_VERSION_OVERRIDE="${APP_VERSION:-1.2.0}"
BUILD_DIR="dist"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "================================================================="
echo "  Building ${APP_NAME}.app v1.2.0 (Modern Control Center UI)"
echo "================================================================="

if ! command -v swiftc >/dev/null 2>&1; then
    echo "⚠️ 未检测到 swiftc 编译器，正在调用系统安装 Command Line Tools..."
    xcode-select --install || true
    echo "请在弹出的系统窗口完成安装后，重新运行本脚本。"
    exit 1
fi

ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macos13.0"

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

ICONSET_TMP="$(mktemp -d)/AppIcon.iconset"
if swift scripts/generate_icon.swift "${ICONSET_TMP}" >/dev/null 2>&1; then
    iconutil -c icns "${ICONSET_TMP}" -o "${RESOURCES_DIR}/AppIcon.icns" || true
fi
rm -rf "$(dirname "${ICONSET_TMP}")"

mkdir -p "${RESOURCES_DIR}/en.lproj" "${RESOURCES_DIR}/zh-Hans.lproj" "${RESOURCES_DIR}/zh-Hant.lproj"

cat > "${RESOURCES_DIR}/en.lproj/InfoPlist.strings" <<EOF
"NSAppleEventsUsageDescription" = "StageShield controls Finder and system audio to shield your recent files and manage audio during presentations.";
EOF

cat > "${RESOURCES_DIR}/zh-Hans.lproj/InfoPlist.strings" <<EOF
"NSAppleEventsUsageDescription" = "StageShield 需要控制访达与系统音量，以便在演示模式下屏蔽“最近使用”记录并切换静音。";
EOF

cat > "${RESOURCES_DIR}/zh-Hant.lproj/InfoPlist.strings" <<EOF
"NSAppleEventsUsageDescription" = "StageShield 需要控制 Finder 與系統音量，以便在簡報模式下屏蔽「最近項目」紀錄並切換靜音。";
EOF

cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>zh-Hans</string>
        <string>zh-Hant</string>
    </array>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION_OVERRIDE}</string>
    <key>CFBundleVersion</key>
    <string>120</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <string>1</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>StageShieldGitHubRepo</key>
    <string>${GITHUB_REPO_DEFAULT}</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>StageShield controls Finder and system audio to shield your recent files and manage audio during presentations.</string>
</dict>
</plist>
EOF

echo "→ Target: ${TARGET}"
if [[ "${1:-}" == "--universal" ]]; then
    swiftc -O -swift-version 5 -target "arm64-apple-macos13.0" \
        Sources/*.swift \
        -framework Cocoa -framework SwiftUI -framework Combine -framework CoreAudio \
        -framework Carbon -framework CoreGraphics -framework ServiceManagement \
        -o "${MACOS_DIR}/${APP_NAME}_arm64"
    swiftc -O -swift-version 5 -target "x86_64-apple-macos13.0" \
        Sources/*.swift \
        -framework Cocoa -framework SwiftUI -framework Combine -framework CoreAudio \
        -framework Carbon -framework CoreGraphics -framework ServiceManagement \
        -o "${MACOS_DIR}/${APP_NAME}_x86_64"
    lipo -create -output "${MACOS_DIR}/${APP_NAME}" \
        "${MACOS_DIR}/${APP_NAME}_arm64" "${MACOS_DIR}/${APP_NAME}_x86_64"
    rm -f "${MACOS_DIR}/${APP_NAME}_arm64" "${MACOS_DIR}/${APP_NAME}_x86_64"
else
    swiftc -O -swift-version 5 -target "${TARGET}" \
        Sources/*.swift \
        -framework Cocoa -framework SwiftUI -framework Combine -framework CoreAudio \
        -framework Carbon -framework CoreGraphics -framework ServiceManagement \
        -o "${MACOS_DIR}/${APP_NAME}"
fi

xattr -cr "${APP_BUNDLE}" || true
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "✅ Build complete: $(pwd)/${APP_BUNDLE}"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x "PliimNext" >/dev/null 2>&1 || true
    rm -rf "/Applications/PliimNext.app"

    pkill -x "${APP_NAME}" >/dev/null 2>&1 || true
    rm -rf "/Applications/${APP_NAME}.app"
    cp -R "${APP_BUNDLE}" "/Applications/${APP_NAME}.app"
    xattr -cr "/Applications/${APP_NAME}.app" || true
    echo "🚀 Installed to /Applications/${APP_NAME}.app and launching..."
    open -n "/Applications/${APP_NAME}.app" --args --open-settings
else
    echo "💡 Tip: Run 'bash build.sh --install' to install, or 'bash scripts/package_release.sh' to build .dmg/.zip/.tar.gz."
fi
