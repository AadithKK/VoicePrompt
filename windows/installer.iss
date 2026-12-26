[Setup]
AppId=VoicePrompt-Windows
AppName=VoicePrompt
AppVersion={#AppVersion}
AppPublisher=Aadith Kannoth
DefaultDirName={localappdata}\Programs\VoicePrompt
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=no
DisableFinishedPage=yes
WizardStyle=modern
UninstallDisplayIcon={app}\VoicePrompt.exe
OutputDir=Releases
OutputBaseFilename=VoicePrompt-win-Setup
Compression=lzma2/fast
SolidCompression=yes
RestartApplications=no
CloseApplicationsFilter=VoicePrompt.exe

[Files]
Source: "obj\installer-payload\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion recursesubdirs
Source: ".tools\vc_redist.x64.exe"; Flags: dontcopy nocompression

[Icons]
Name: "{userprograms}\VoicePrompt"; Filename: "{app}\VoicePrompt.exe"
Name: "{userdesktop}\VoicePrompt"; Filename: "{app}\VoicePrompt.exe"

[UninstallDelete]
Type: files; Name: "{localappdata}\VoicePromptData\key.dpapi"
Type: files; Name: "{localappdata}\VoicePromptData\key.dpapi.tmp"
Type: dirifempty; Name: "{localappdata}\VoicePromptData"

[Code]
function UpdateReadyMemo(Space, NewLine, UserInfo, DirInfo, TypeInfo, Components, GroupInfo, Tasks: String): String;
begin
  Result := 'VoicePrompt will install for your account and add Desktop and Start menu shortcuts.' + NewLine + NewLine +
    'Setup includes the speech model and .NET. Windows may request approval for Microsoft Visual C++.' + NewLine + NewLine +
    'The app stays closed after setup. Recordings start only by button or shortcut. Windows may save or sync clipboard results.' + NewLine + NewLine +
    'Optional rewriting sends text to DeepSeek and may cost money. It starts off.' + NewLine + NewLine + DirInfo;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Installed, Major, Minor, Build: Cardinal;
  Code: Integer;
  Key: String;
begin
  Result := '';
  Key := 'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64';
  if RegQueryDWordValue(HKLM64, Key, 'Installed', Installed) and (Installed = 1) and
     RegQueryDWordValue(HKLM64, Key, 'Major', Major) and
     RegQueryDWordValue(HKLM64, Key, 'Minor', Minor) and
     RegQueryDWordValue(HKLM64, Key, 'Bld', Build) and
     ((Major > 14) or ((Major = 14) and ((Minor > 44) or ((Minor = 44) and (Build >= 35211))))) then exit;
  ExtractTemporaryFile('vc_redist.x64.exe');
  if not Exec(ExpandConstant('{tmp}\vc_redist.x64.exe'), '/install /passive /norestart', '', SW_SHOW, ewWaitUntilTerminated, Code) then
    Result := 'Microsoft Visual C++ setup was cancelled or could not start. Approve it to continue.'
  else if Code = 3010 then begin
    NeedsRestart := True;
    Result := 'Restart Windows to finish installing Microsoft Visual C++.';
  end
  else if Code <> 0 then Result := 'Microsoft Visual C++ setup failed. Error ' + IntToStr(Code) + '.';
end;
