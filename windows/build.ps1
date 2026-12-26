param([string]$Version = "0.1.1", [string]$Dotnet = "dotnet")
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$env:DOTNET_ROOT = Split-Path (Get-Command $Dotnet).Source
$model = "ggml-tiny.bin"
if (!(Test-Path $model)) {
    Invoke-WebRequest "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.bin" -OutFile $model
}
if ((Get-FileHash $model).Hash -ne "BE07E048E1E599AD46341C8D2A135645097A538221678B7ACDD1B1919C6E1B21") {
    throw "Speech model checksum mismatch"
}
New-Item -ItemType Directory -Force .tools | Out-Null
if (!(Test-Path .tools/inno/tools/ISCC.exe)) {
    Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/tools.innosetup/6.7.3/tools.innosetup.6.7.3.nupkg" -OutFile .tools/inno.zip
    if ((Get-FileHash .tools/inno.zip).Hash -ne "F780898E402FF80612CC8D9FCB8C6E02932BD1CB4C900FFDAA31F9341CFB49F4") {
        throw "Compiler checksum mismatch"
    }
    Expand-Archive .tools/inno.zip .tools/inno -Force
}
$vc = ".tools/vc_redist.x64.exe"
if (!(Test-Path $vc)) {
    Invoke-WebRequest "https://aka.ms/vs/17/release/vc_redist.x64.exe" -OutFile $vc
}
$signature = Get-AuthenticodeSignature $vc
if ($signature.Status -ne "Valid" -or $signature.SignerCertificate.Subject -notlike "CN=Microsoft Corporation,*") {
    throw "Invalid Microsoft runtime signature"
}
& $Dotnet publish -c Release -p:Version=$Version -o obj/installer-payload
if ($LASTEXITCODE) { throw "Publish failed" }
Copy-Item ../LICENSE "obj/installer-payload/LICENSE.txt"
& .tools/inno/tools/ISCC.exe /Q "/DAppVersion=$Version" installer.iss
if ($LASTEXITCODE) { throw "Packaging failed" }
