# VoicePrompt for Windows · preview

Open VoicePrompt-win-Setup.exe on Windows 10 build 19041 or newer (x64). Review the notice and select Install. Setup includes .NET, Whisper Tiny and the Microsoft Visual C++ runtime. Windows may request administrator approval for the runtime. This preview is unsigned. Open VoicePrompt from the Desktop or Start menu after installation. Remove it through Installed apps in Windows Settings.

Press **Ctrl + Alt + Space** once to record and again to stop. Use **Ctrl + V** to paste. Recording ends at three minutes. This preview recognizes English. Keep it open or minimized for the shortcut.

Audio is processed in memory. Results go to the Windows clipboard, where history or sync may retain them.

To rewrite transcripts, save your DeepSeek key and enable rewriting. This sends transcript text to DeepSeek and may incur API charges. Windows DPAPI encrypts the saved key for your account. Software running as you may still access it. Use Remove key before uninstalling. Rewriting starts disabled each launch.

## Build and test

Run ./build.ps1 with a .NET 10 SDK. The installer appears under Releases. Run ./test.ps1 from this folder to check local transcription. Test microphone permissions, shortcut conflicts, cloud failures and installation on a clean machine before public release.
