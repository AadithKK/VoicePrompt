# VoicePrompt

System-wide voice-to-prompt compiler for macOS. Press Globe key, speak, release — your speech is transcribed locally, reconstructed into an optimized AI prompt, and auto-pasted.

## How it works

1. **Press and hold** the Globe key (or Cmd+Shift+Space)
2. **Speak** your request naturally
3. **Release** — VoicePrompt transcribes your speech locally with WhisperKit, sends the text to DeepSeek to reconstruct it into a precise AI prompt, and pastes the result

All speech recognition happens on-device. Only the transcribed text is sent to DeepSeek for prompt optimization.

## Features

- **Local transcription** — WhisperKit runs entirely on your Mac (Apple Silicon)
- **AI prompt reconstruction** — transforms casual speech into expert-level prompts with technical vocabulary, process steps, constraints, and success criteria
- **Auto-paste** — reconstructed prompt is automatically pasted into whatever app has focus
- **Multiple profiles** — optimized prompts for Claude Code, Codex, General AI, or custom instructions
- **Menu bar app** — lives in your menu bar, never steals focus
- **Floating HUD** — minimal overlay shows recording state and waveform
- **Vocabulary learning** — auto-learns corrections from DeepSeek's output
- **Privacy first** — speech never leaves your Mac; only text goes to the API

## Requirements

- macOS 14.0+
- Apple Silicon Mac (M1+)
- DeepSeek API key (optional — works without one, but only copies raw transcripts)

## Install

One command:

```bash
curl -fsSL https://raw.githubusercontent.com/AadithKK/VoicePrompt/main/install.sh | bash
```

This clones the repo, builds, signs, installs to `/Applications/`, and launches.

Or manually:

```bash
git clone https://github.com/AadithKK/VoicePrompt.git
cd VoicePrompt
bash build.sh
open /Applications/VoicePrompt.app
```

### First run

1. Grant **Accessibility** permission when prompted (System Settings opens automatically)
2. Grant **Microphone** access when prompted
3. Optionally enter your DeepSeek API key
4. Done — press Globe key to start recording

### Globe key setup

For the Globe key to trigger VoicePrompt instead of the emoji picker:

**System Settings → Keyboard → "Press Globe key to" → "Do Nothing"**

Alternatively, use **Cmd+Shift+Space** as a shortcut.

## Configuration

Click the menu bar icon → Open VoicePrompt to access settings:

| Setting | Options | Default |
|---------|---------|---------|
| Recording mode | Hold to Record / Toggle | Hold |
| Whisper model | base / small / large-v3 | small |
| Profile | Claude Code / Codex / General AI / Custom | General AI |
| Optimization | Concise / Balanced / Detailed | Balanced |
| Insertion mode | Auto Paste / Copy Only / Preview | Auto Paste |

## API Key

VoicePrompt uses the DeepSeek API for prompt reconstruction. Without a key, it still records and transcribes — the raw transcript is copied to your clipboard.

Your API key is stored locally in `~/Library/Application Support/VoicePrompt/secrets/` with `chmod 600` permissions. It never appears in logs or console output.

Get a key at [platform.deepseek.com](https://platform.deepseek.com)

## Privacy

- Speech audio is processed locally by WhisperKit and deleted immediately after transcription
- Only the transcribed text is sent to DeepSeek's API (never audio)
- API key is stored in a local file with owner-only permissions
- No telemetry, no analytics, no data collection
- Prompt history is stored locally and can be cleared from Settings → Privacy

## Architecture

```
Sources/VoicePrompt/
  App/            VoicePromptApp (menu bar), AppState (pipeline coordinator)
  Models.swift    Data types: settings, profiles, history records, token usage
  Services/       Independent managers — each owns one concern:
                    RecordingManager          AVAudioRecorder wrapper
                    SpeechRecognitionService  WhisperKit transcription
                    PromptReconstructionService  DeepSeek API client
                    VocabularyManager         Custom word corrections
                    GlobalShortcutManager     Globe key / Cmd+Shift+Space listener
                    KeychainService           File-based secret storage
                    ClipboardManager          NSPasteboard + accessibility paste
                    SettingsManager           UserDefaults-backed settings
                    PromptHistoryManager      JSON-backed history
                    TokenUsageManager         Usage statistics
  Views/          SwiftUI: MenuBarView, ContentView, SettingsView, HUD, Onboarding
```

Pipeline: **Record** → **Transcribe** (WhisperKit, local) → **Vocabulary corrections** → **Reconstruct** (DeepSeek API) → **Paste/Copy**

## Building from source

Requires Xcode command line tools and an Apple Development certificate for stable code signing.

```bash
xcode-select --install
bash build.sh
```

## License

MIT
