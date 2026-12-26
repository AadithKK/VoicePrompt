#!/bin/bash
set -euo pipefail

PRODUCT="VoicePrompt"
DEST="/Applications/${PRODUCT}.app"
# Ad hoc ("-") by default. Set VOICEPROMPT_SIGN_ID to use your own certificate.
SIGN_ID="${VOICEPROMPT_SIGN_ID:--}"

die() { echo "Error: $*" >&2; exit 1; }

cd "$(dirname "${BASH_SOURCE[0]}")"
SCRATCH="${VOICEPROMPT_SCRATCH_PATH:-$PWD/.build}"

# Check prerequisites
[ "$(uname -s)" = "Darwin" ] || die "VoicePrompt requires macOS."
if [ "${VOICEPROMPT_CROSS_BUILD:-0}" != "1" ]; then
    [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" = "1" ] || die "VoicePrompt requires Apple Silicon (M1+)."
fi
OS_VERSION=$(sw_vers -productVersion)
[ "${OS_VERSION%%.*}" -ge 14 ] || die "VoicePrompt requires macOS 14+. Detected: ${OS_VERSION}"

# /usr/bin/swift exists as a stub without the tools, so check that it runs
SWIFT_INFO=$(swift --version 2>/dev/null) || die "Swift tools not working. Run: xcode-select --install"
SWIFT_VERSION=$(sed -n 's/.*Swift version \([0-9]*\.[0-9]*\).*/\1/p' <<<"${SWIFT_INFO}")
[ -n "${SWIFT_VERSION}" ] || die "Could not determine the Swift version."
SWIFT_MAJOR=${SWIFT_VERSION%%.*}
SWIFT_MINOR=${SWIFT_VERSION#*.}
if [ "${SWIFT_MAJOR}" -lt 5 ] || { [ "${SWIFT_MAJOR}" -eq 5 ] && [ "${SWIFT_MINOR}" -lt 9 ]; }; then
    die "Swift 5.9+ is required. Detected: ${SWIFT_VERSION}. Update Xcode or its command line tools."
fi

echo "==> Building ${PRODUCT} (release)..."
BUILD_ARGS=(-c release --arch arm64 --scratch-path "${SCRATCH}")
swift build "${BUILD_ARGS[@]}"
BUILD_DIR=$(swift build "${BUILD_ARGS[@]}" --show-bin-path)

# Stage on the same volume as the destination so the final swap is a rename
STAGE=$(mktemp -d "/Applications/.${PRODUCT}.XXXXXX") || die "Cannot write to /Applications."
APP_BUNDLE="${STAGE}/${PRODUCT}.app"
BACKUP="${STAGE}/previous.app"
CONTENTS="${APP_BUNDLE}/Contents"

cleanup() {
    # If interrupted mid-swap, put the previous installation back
    if [ -e "${BACKUP}" ] && [ ! -e "${DEST}" ]; then
        if ! mv "${BACKUP}" "${DEST}"; then
            echo "Error: Could not restore the previous app. It is saved at ${BACKUP}" >&2
            return
        fi
    fi
    rm -rf "${STAGE}"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

echo "==> Creating app bundle..."
mkdir -p "${CONTENTS}/MacOS"
mkdir -p "${CONTENTS}/Resources"

ICONSET="$STAGE/VoicePrompt.iconset"
mkdir "$ICONSET"
for SIZE in 16 32 128 256 512; do
    sips -z "$SIZE" "$SIZE" media/AppIcon.png --out "$ICONSET/icon_${SIZE}x${SIZE}.png" >/dev/null
    sips -z "$((SIZE * 2))" "$((SIZE * 2))" media/AppIcon.png --out "$ICONSET/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$CONTENTS/Resources/VoicePrompt.icns"

cp "${BUILD_DIR}/${PRODUCT}" "${CONTENTS}/MacOS/${PRODUCT}"

# Include resource bundles from the app and every SwiftPM dependency
for RESOURCE in "${BUILD_DIR}"/*.bundle; do
    [ -d "${RESOURCE}" ] || continue
    ditto "${RESOURCE}" "${CONTENTS}/Resources/$(basename "${RESOURCE}")"
done

cat > "${CONTENTS}/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIconFile</key>
    <string>VoicePrompt.icns</string>
    <key>CFBundleName</key>
    <string>VoicePrompt</string>
    <key>CFBundleDisplayName</key>
    <string>VoicePrompt</string>
    <key>CFBundleIdentifier</key>
    <string>com.voiceprompt.app</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleExecutable</key>
    <string>VoicePrompt</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>VoicePrompt needs microphone access to record your speech for transcription.</string>
</dict>
</plist>
PLIST

if [ "${SIGN_ID}" = "-" ]; then
    echo "==> Signing (ad hoc)..."
else
    echo "==> Signing with ${SIGN_ID}..."
fi
xattr -cr "${APP_BUNDLE}"
codesign --force --sign "${SIGN_ID}" "${APP_BUNDLE}"
codesign --verify --strict "${APP_BUNDLE}"

# The existing app is only touched now that the new one is built and verified
echo "==> Installing to ${DEST}..."
if [ -e "${DEST}" ]; then
    mv "${DEST}" "${BACKUP}"
fi
mv "${APP_BUNDLE}" "${DEST}"

echo ""
echo "Done. Installed to ${DEST}"
if [ "${SIGN_ID}" = "-" ]; then
    echo "Note: after an ad hoc signed update, macOS may ask for Accessibility and Microphone access again."
fi
echo "Run:  open ${DEST}"
