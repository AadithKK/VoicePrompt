#!/bin/bash
# VoicePrompt — one-command install
# Usage: curl -fsSL https://raw.githubusercontent.com/AadithKK/VoicePrompt/main/install.sh | bash
set -euo pipefail

echo "==> Installing VoicePrompt..."

# Check prerequisites
if ! command -v swift &>/dev/null; then
    echo "Error: Swift is required. Install Xcode command line tools:"
    echo "  xcode-select --install"
    exit 1
fi

ARCH=$(uname -m)
if [ "$ARCH" != "arm64" ]; then
    echo "Error: VoicePrompt requires Apple Silicon (M1+). Detected: $ARCH"
    exit 1
fi

# Clone or update
INSTALL_DIR="${HOME}/Desktop/workspaces/VoicePrompt"
if [ -d "$INSTALL_DIR/.git" ]; then
    echo "==> Updating existing installation..."
    cd "$INSTALL_DIR"
    git pull --ff-only
else
    echo "==> Cloning repository..."
    mkdir -p "$(dirname "$INSTALL_DIR")"
    git clone https://github.com/AadithKK/VoicePrompt.git "$INSTALL_DIR"
    cd "$INSTALL_DIR"
fi

# Build
echo "==> Building (this takes ~30s on first run, longer for dependency download)..."
bash build.sh

echo ""
echo "==> VoicePrompt installed to /Applications/VoicePrompt.app"
echo "==> Launching..."
open /Applications/VoicePrompt.app
echo ""
echo "Done. VoicePrompt is in your menu bar (mic icon)."
echo "Press Globe key to record. Use Cmd+Shift+Space as an alternative."
