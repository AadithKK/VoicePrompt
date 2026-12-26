param([string]$Dotnet = "dotnet")
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech
$wav = Join-Path $PSScriptRoot "obj/test.wav"
$speaker = New-Object System.Speech.Synthesis.SpeechSynthesizer
try {
    $speaker.SetOutputToWaveFile($wav,[System.Speech.AudioFormat.SpeechAudioFormatInfo]::new(16000,16,1))
    $speaker.Speak("Hello world. Hello from the new voice prompt application.")
} finally { $speaker.Dispose() }
& $Dotnet "$PSScriptRoot/obj/installer-payload/VoicePrompt.dll" --test-speech $wav
if ($LASTEXITCODE) { throw "Speech recognition failed" }
"Local speech recognition passed."
