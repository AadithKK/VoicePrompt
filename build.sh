#!/bin/bash
set -euo pipefail

PRODUCT="VoicePrompt"
BUILD_DIR=".build/release"
APP_BUNDLE="${PRODUCT}.app"
CONTENTS="${APP_BUNDLE}/Contents"
SIGN_ID="Apple Development: kannothaadith@gmail.com (HJ2KCX2ZXV)"
EXPECTED_TEAM="PFKD373T3K"

echo "==> Building ${PRODUCT} (release)..."
swift build -c release

echo "==> Creating app bundle..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${CONTENTS}/MacOS"
mkdir -p "${CONTENTS}/Resources"

cp "${BUILD_DIR}/${PRODUCT}" "${CONTENTS}/MacOS/${PRODUCT}"

cat > "${CONTENTS}/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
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

echo "==> Signing with ${SIGN_ID}..."
find "${APP_BUNDLE}" -exec xattr -c {} \; 2>/dev/null
codesign --force --deep --sign "${SIGN_ID}" "${APP_BUNDLE}"

# Verify the signing is correct — fail loudly if it's not
ACTUAL_TEAM=$(codesign -dvvv "${APP_BUNDLE}" 2>&1 | grep TeamIdentifier= | cut -d= -f2)
if [ "${ACTUAL_TEAM}" != "${EXPECTED_TEAM}" ]; then
    echo "ERROR: Signing verification failed. Expected TeamIdentifier=${EXPECTED_TEAM}, got ${ACTUAL_TEAM}"
    echo "Do NOT use ad-hoc signing — it breaks TCC permissions on every rebuild."
    exit 1
fi

# Install to /Applications (update in place — preserves TCC permissions)
rm -rf /Applications/${APP_BUNDLE}
cp -R "${APP_BUNDLE}" /Applications/${APP_BUNDLE}

echo ""
echo "Done. Installed to /Applications/${APP_BUNDLE}"
echo "Signed with TeamIdentifier=${ACTUAL_TEAM}"
echo "Run:  open /Applications/${APP_BUNDLE}"
