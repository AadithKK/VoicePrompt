#!/bin/bash
# VoicePrompt — one-command install
# Usage: curl -fsSL https://raw.githubusercontent.com/AadithKK/VoicePrompt/main/install.sh | bash
#    or: bash install.sh   (from a checkout; builds that checkout as is)
set -euo pipefail

die() { echo "Error: $*" >&2; exit 1; }

TEMP_DIR=""
cleanup() {
    if [ -n "$TEMP_DIR" ]; then rm -rf "$TEMP_DIR"; fi
}

# Wrapped in a function so a partially downloaded script never runs
main() {
    local script="${BASH_SOURCE[0]:-}" source_dir

    echo "==> Installing VoicePrompt..."

    # Check the basics before downloading; build.sh checks exact versions
    [ "$(uname -s)" = "Darwin" ] || die "VoicePrompt requires macOS."
    [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" = "1" ] || die "VoicePrompt requires Apple Silicon (M1+)."
    swift --version &>/dev/null || die "Swift tools not working. Run: xcode-select --install"

    if [ -f "$script" ]; then
        source_dir=$(cd "$(dirname "$script")" && pwd)
        [ -f "$source_dir/build.sh" ] && [ -f "$source_dir/Package.swift" ] ||
            die "$source_dir is not a VoicePrompt checkout."
        echo "==> Using local checkout: $source_dir"
    else
        trap cleanup EXIT
        trap 'exit 1' HUP INT TERM
        TEMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/voiceprompt.XXXXXX")
        source_dir="$TEMP_DIR/VoicePrompt"
        echo "==> Downloading source..."
        git clone --depth 1 https://github.com/AadithKK/VoicePrompt.git "$source_dir"
        # SwiftPM compiles absolute resource paths into the app, so build output
        # must outlive the temporary checkout
        export VOICEPROMPT_SCRATCH_PATH="${HOME}/Library/Application Support/VoicePrompt/build"
    fi

    echo "==> Building (the first run also downloads dependencies)..."
    bash "$source_dir/build.sh"

    echo ""
    if pgrep -x VoicePrompt >/dev/null; then
        echo "VoicePrompt is already running. Quit and reopen it to use the new version."
    else
        echo "==> Launching..."
        open /Applications/VoicePrompt.app
        echo "Done. VoicePrompt is in your menu bar (mic icon)."
    fi
    echo "Press Globe key to record. Use Cmd+Shift+Space as an alternative."
}

main "$@"
