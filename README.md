<div align="center">

# VoicePrompt

**Turn a spoken thought into a prompt you can paste.**

[Download for Windows](https://github.com/AadithKK/VoicePrompt/releases/download/v0.1.1/VoicePrompt-win-Setup.exe) · [Download for Mac](https://github.com/AadithKK/VoicePrompt/releases/download/v0.1.1/VoicePrompt-Mac.pkg) · [Privacy](#privacy) · [Release notes](https://github.com/AadithKK/VoicePrompt/releases/tag/v0.1.1)

</div>

![Illustrated Mac workflow with field notes beside a chat and VoicePrompt pasting the finished prompt](media/workflow.jpg)

> “Um, take my notes and, uh, turn them into a five-minute talk.”

With optional rewriting enabled, that can become **“Turn my attached field notes into a five-minute talk. Keep the examples and give it a clear opening and closing.”**

Attach your notes in the chat first. VoicePrompt handles the words you speak. It does not read your screen or upload your files.

## Install

**Windows users can [download the single EXE](https://github.com/AadithKK/VoicePrompt/releases/download/v0.1.1/VoicePrompt-win-Setup.exe)** and select **Install**. The preview is unsigned. Setup includes .NET, the local speech model and the Microsoft Visual C++ runtime. Windows may ask for approval. Launch VoicePrompt from Start when setup finishes.

**Mac users can [download the Apple silicon package](https://github.com/AadithKK/VoicePrompt/releases/download/v0.1.1/VoicePrompt-Mac.pkg)**. Open it in Installer, then launch VoicePrompt from Applications. The speech model downloads on first use. This preview is not notarized. If macOS blocks the installer, you can review and build the source below.

**Windows PowerShell or Command Prompt** with Node.js 20+

~~~powershell
npx.cmd --yes https://github.com/AadithKK/VoicePrompt/releases/download/v0.1.1/setup.tgz
~~~

If PowerShell reports that scripts are disabled, include the `.cmd` extension as shown. No execution policy change is needed.

**Mac Terminal** with Node.js 20+

~~~sh
npx --yes https://github.com/AadithKK/VoicePrompt/releases/download/v0.1.1/setup.tgz
~~~

The launcher detects the operating system and CPU, verifies the installer’s SHA-256 checksum and opens the native setup screen. Confirm the installation there. Neither package needs a development environment.

| | Windows preview | Mac |
|---|---|---|
| System | Windows 10 build 19041+ or 11, x64 | macOS 14+, Apple silicon |
| Record | Press Ctrl + Alt + Space to start and again to stop | Hold Globe or Cmd + Shift + Space and release to finish |
| Result | Copied automatically. Press Ctrl + V | Auto-paste or copy only |
| Speech engine | Local Whisper Tiny, English | Local WhisperKit |
| Optional rewriting | Enable DeepSeek in the main window | Add a DeepSeek key in Settings → AI |

On Mac, allow Microphone and Accessibility when prompted. If Globe opens the emoji picker, change **System Settings → Keyboard → Press Globe key to → Do Nothing** or use the alternate shortcut.

<details>
<summary>Windows app preview and troubleshooting</summary>

<img src="media/windows.png" width="460" alt="VoicePrompt on Windows with local dictation ready and cloud rewriting off">

Keep VoicePrompt open or minimized. If the shortcut is already taken, use the recording button. Recording stops after three minutes. For microphone problems check Windows Settings → Privacy & security → Microphone. Remove VoicePrompt from Installed apps.

</details>

## Privacy

- Dictation runs locally without an API key. Windows captures audio in memory. Mac uses a temporary audio file during processing.
- AI rewriting sends transcript text to DeepSeek with your own key. API fees may apply. Windows starts with rewriting off. On Mac, saving a key enables rewriting.
- Windows encrypts the key for your Windows account using DPAPI. Mac uses Keychain. Upgrading from the older Mac file-based version? Save your key again or use **Remove key** to clear the old file.
- Clipboard history and sync can retain copied text. Mac prompt history can be disabled in settings.

## Development

[Windows build guide](windows/README.md) · [Installer source](install.cjs) · [MIT license](LICENSE)

Run the platform selection and download checks with `node --test install.test.cjs`. To build from a Mac checkout with current Swift tools, run `bash build.sh`. The default ad hoc signature may require granting permissions again after updates. Set `VOICEPROMPT_SIGN_ID` to use your own signing identity.
