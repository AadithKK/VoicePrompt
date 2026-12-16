# VoicePrompt

A system-wide voice-to-prompt compiler for macOS. Press Fn, speak naturally, and get an optimized AI prompt pasted into whatever app you're working in. VoicePrompt records your speech, transcribes it locally on-device using WhisperKit, then sends the text to DeepSeek to reconstruct it into a clear, structured prompt -- stripping filler words, fixing speech-recognition errors, and organizing your intent for AI consumption.

## Requirements

- macOS 14 (Sonoma) or later
- Apple Silicon Mac (M1 or newer)
- Xcode 15 or later (for building)
- DeepSeek API key ([get one here](https://platform.deepseek.com))

## Quick Start

1. Clone or download the project
2. Open in Xcode:
   ```
   open Package.swift
   ```
   Or: File > Open and select `Package.swift`
3. Wait for SPM to resolve dependencies (WhisperKit -- this may take a minute)
4. Select **My Mac** as the run destination
5. Set your signing team (your personal team works for local dev)
6. Build and Run (`Cmd+R`)

**CLI build** (produces an executable, not a .app bundle):
```
swift build
```

To create a proper .app bundle, use the included build script:
```
chmod +x build.sh
./build.sh
```

## First Launch Setup

1. **Microphone**: Grant access when the system prompt appears
2. **Input Monitoring**: System Settings > Privacy & Security > Input Monitoring > add VoicePrompt (required for the Fn key shortcut)
3. **Accessibility**: System Settings > Privacy & Security > Accessibility > add VoicePrompt (required for auto-paste)
4. **API Key**: Click the menu bar icon > open settings > AI Settings > enter your DeepSeek API key
5. **Speech Model**: The WhisperKit model downloads automatically on first launch (base model, ~50 MB). Wait for it to finish before recording.

## Usage

1. **Hold Fn** (Globe key) and speak naturally
2. **Release** to process
3. The optimized prompt is automatically pasted into the frontmost app (or copied to clipboard, depending on your settings)

**Alternative shortcut**: Option+Space (enable in Recording settings)

## Features

- **Prompt Profiles**: Claude Code, Codex, General AI, and Custom -- each optimizes prompts differently for the target AI
- **Custom Vocabulary**: Correct common speech-recognition mistakes (e.g., "cloud flare" -> "Cloudflare")
- **Prompt History**: Browse, search, and re-use past prompts
- **Token Tracking**: Monitor cumulative DeepSeek API usage and estimated cost
- **Optimization Levels**: Concise, Balanced, or Detailed output
- **Insertion Modes**: Auto Paste, Copy Only, or Preview
- **Floating HUD**: Shows recording status, waveform, and processing state

## Architecture

```
Sources/VoicePrompt/
  App/            VoicePromptApp (menu bar), AppState (pipeline coordinator)
  Models.swift    Data types: settings, profiles, history records, token usage
  Services/       Independent managers -- each owns one concern:
                    RecordingManager       AVAudioRecorder wrapper
                    SpeechRecognitionService  WhisperKit transcription
                    PromptReconstructionService  DeepSeek API client
                    VocabularyManager      Custom word corrections
                    PromptHistoryManager   JSON-backed history
                    TokenUsageManager      UserDefaults-backed usage stats
                    SettingsManager        UserDefaults-backed settings
                    KeychainService        Secure API key storage
                    GlobalShortcutManager  Fn / Option+Space listener
                    ClipboardManager       NSPasteboard + accessibility paste
  Views/          SwiftUI: MenuBarView, ContentView, SettingsView, HUD
```

The pipeline flow: **Record** (AVAudioRecorder) -> **Transcribe** (WhisperKit, local) -> **Vocabulary corrections** -> **Reconstruct** (DeepSeek API) -> **Paste/Copy**

## Configuration

| Setting | Location | Description |
|---------|----------|-------------|
| API Key | AI Settings | DeepSeek API key (stored in Keychain) |
| Model | AI Settings | DeepSeek model name (default: `deepseek-chat`) |
| Whisper Model | AI Settings | WhisperKit model variant (default: `base`) |
| Optimization Level | AI Settings | Concise / Balanced / Detailed |
| Profile | AI Settings | Claude Code / Codex / General AI / Custom |
| Recording Mode | Recording | Hold-to-record or toggle |
| Alternative Shortcut | Recording | Enable Option+Space |
| Insertion Mode | Recording | Auto Paste / Copy Only / Preview |
| History | General | Enable/disable prompt history |

## Troubleshooting

**Fn key not working**
Check that VoicePrompt is listed in System Settings > Privacy & Security > Input Monitoring. If it is listed but still not working, remove and re-add it. As a workaround, enable the Option+Space shortcut in Recording settings.

**No transcription**
Verify microphone permission in System Settings > Privacy & Security > Microphone. Check the menu bar icon -- if the model is still downloading, wait for it to finish. If download failed, try switching to a smaller model (e.g., `base`) in AI Settings.

**API error**
Open Settings > AI and verify your DeepSeek API key is entered correctly. Check your internet connection. If you see "rate limited," wait a moment and try again.

**Auto-paste not working**
VoicePrompt needs Accessibility permission to simulate Cmd+V. Add it in System Settings > Privacy & Security > Accessibility. As a workaround, switch to Copy Only mode in Recording settings and paste manually.

**App not in menu bar**
Make sure the app built and launched successfully. VoicePrompt is a menu-bar-only app (no Dock icon). Look for the microphone icon in the menu bar.

**WhisperKit model download fails**
Check your internet connection. Try switching to a smaller model variant (`base`) in AI Settings. The model files are cached in Application Support, so a successful download only happens once.

## Privacy

- **Audio**: Recorded and transcribed entirely on-device using WhisperKit. Audio files are deleted after processing.
- **Text**: Only the transcribed text is sent to the DeepSeek API for prompt reconstruction. No audio leaves your Mac.
- **API Key**: Stored in the macOS Keychain, not in plain text.
- **History**: Stored locally in Application Support. Never uploaded anywhere.
