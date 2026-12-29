; Inno Setup 6 script for the per-user Mosix installer.
;
; Built by scripts/package_windows.ps1, which passes:
;   /DAppVersion=5.3.0          display version (release tag without "v")
;   /DNumericVersion=5.3.0.0    file version (digits only)
;   /DBundleDir=<path>          the flutter build windows Release folder
;   /DArch=x64 or arm64
;   /DOutputDir=<path> /DOutputBaseName=<file name without .exe>
;
; Installs to %LOCALAPPDATA%\Programs\Mosix without elevation, adds a Start
; Menu shortcut (desktop shortcut optional), registers the mornye:// URL
; protocol under HKCU\Software\Classes and closes a running Mosix before
; replacing files. The in-app updater runs the installer with
;   /SILENT /SP- /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /RELAUNCH=1
; and /RELAUNCH=1 starts Mosix again once a silent install finishes.

#ifndef AppVersion
  #error AppVersion is required
#endif
#ifndef NumericVersion
  #error NumericVersion is required
#endif
#ifndef BundleDir
  #error BundleDir is required
#endif
#ifndef Arch
  #define Arch "x64"
#endif
#ifndef OutputDir
  #define OutputDir "."
#endif
#ifndef OutputBaseName
  #define OutputBaseName "Mosix-setup"
#endif

#define AppName "Mosix"
#define AppExe "mosix.exe"
#define AppUserModelId "com.zuancrisp.mosix"
#define AppUrl "https://github.com/ZuanCrisp/Mosix-Music-Player"

#if Arch == "arm64"
  #define AllowedArchitectures "arm64"
#else
  #define AllowedArchitectures "x64compatible"
#endif

[Setup]
; Mosix's own id. Installs up to 5.5.1 used the upstream id, which the
; [Code] section below removes when it finds one named Mosix.
AppId={{161CFA76-E04E-4C06-ADEC-C755046A6274}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=ZuanCrisp
AppPublisherURL={#AppUrl}
AppSupportURL={#AppUrl}/issues
AppUpdatesURL=https://github.com/ZuanCrisp/Mosix-Music-Player/releases
VersionInfoVersion={#NumericVersion}
VersionInfoProductName={#AppName}
VersionInfoDescription={#AppName} Setup
PrivilegesRequired=lowest
DefaultDirName={userpf}\{#AppName}
DisableDirPage=yes
DisableProgramGroupPage=yes
ChangesAssociations=yes
DefaultGroupName={#AppName}
UsePreviousAppDir=yes
ArchitecturesAllowed={#AllowedArchitectures}
ArchitecturesInstallIn64BitMode={#AllowedArchitectures}
MinVersion=10.0.17763
CloseApplications=force
RestartApplications=no
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
WizardStyle=modern
Compression=lzma2/ultra64
LZMAUseSeparateProcess=yes
SolidCompression=yes
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseName}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[InstallDelete]
; Remove files of the previous version so stale plugins and assets do not
; linger next to the new ones.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Excludes: "*.pdb,*.lib,*.exp,*.ilk"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; AppUserModelID: "{#AppUserModelId}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; AppUserModelID: "{#AppUserModelId}"; Tasks: desktopicon

[Registry]
; Register an optional player. Never change the user's default or UserChoice.
Root: HKCU; Subkey: "Software\Classes\Mosix.Audio"; ValueType: string; ValueName: ""; ValueData: "Mosix audio"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Mosix.Audio\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"",0"
Root: HKCU; Subkey: "Software\Classes\Mosix.Audio\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKCU; Subkey: "Software\Classes\Applications\{#AppExe}"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "{#AppName}"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Applications\{#AppExe}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKCU; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "Mosix"; ValueData: "Software\Mosix\Capabilities"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Mosix\Capabilities"; ValueType: string; ValueName: "ApplicationName"; ValueData: "{#AppName}"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Mosix\Capabilities"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "Play audio files with Mosix"
#sub RegisterAudioExtension
Root: HKCU; Subkey: "Software\Classes\.{#AudioExt}\OpenWithProgids"; ValueType: string; ValueName: "Mosix.Audio"; ValueData: ""; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\Applications\{#AppExe}\SupportedTypes"; ValueType: string; ValueName: ".{#AudioExt}"; ValueData: ""
Root: HKCU; Subkey: "Software\Mosix\Capabilities\FileAssociations"; ValueType: string; ValueName: ".{#AudioExt}"; ValueData: "Mosix.Audio"
#endsub
#define AudioExt "mp3"
#call RegisterAudioExtension
#define AudioExt "flac"
#call RegisterAudioExtension
#define AudioExt "alac"
#call RegisterAudioExtension
#define AudioExt "wav"
#call RegisterAudioExtension
#define AudioExt "aiff"
#call RegisterAudioExtension
#define AudioExt "aif"
#call RegisterAudioExtension
#define AudioExt "opus"
#call RegisterAudioExtension
#define AudioExt "ogg"
#call RegisterAudioExtension
#define AudioExt "aac"
#call RegisterAudioExtension
#define AudioExt "m4a"
#call RegisterAudioExtension
Root: HKCU; Subkey: "Software\Classes\mosix"; ValueType: string; ValueName: ""; ValueData: "URL:{#AppName} Protocol"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\mosix"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\mosix\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"",0"
Root: HKCU; Subkey: "Software\Classes\mosix\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKCU; Subkey: "Software\Classes\mornye"; ValueType: string; ValueName: ""; ValueData: "URL:{#AppName} Protocol"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\mornye"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\mornye\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"",0"
Root: HKCU; Subkey: "Software\Classes\mornye\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\{#AppExe}"; Flags: nowait; Check: ShouldRelaunch

[UninstallRun]
; Windows keeps the Jump List of the taskbar button after the program is gone.
Filename: "{app}\{#AppExe}"; Parameters: "--remove-jump-list"; Flags: runhidden skipifdoesntexist; RunOnceId: "RemoveJumpList"

[Code]
function ShouldRelaunch: Boolean;
begin
  Result := WizardSilent and (ExpandConstant('{param:RELAUNCH|0}') = '1');
end;

const
  LegacyUninstallKey =
    'Software\Microsoft\Windows\CurrentVersion\Uninstall\{0FFEA5B8-69C1-423B-B38E-1E521494A286}_is1';

// The uninstall command of a Mosix installed under the upstream id, or ''.
// Another app that uses that id is left alone.
function LegacyMosixUninstaller(RootKey: Integer): String;
var
  DisplayName: String;
begin
  Result := '';
  if not RegQueryStringValue(RootKey, LegacyUninstallKey, 'DisplayName', DisplayName) then
    exit;
  if CompareText(Copy(DisplayName, 1, 5), 'Mosix') <> 0 then
    exit;
  if not RegQueryStringValue(RootKey, LegacyUninstallKey, 'UninstallString', Result) then
    Result := '';
end;

// Removes the old registration silently before the new files go in. The
// library, settings and downloads in AppData stay where they are.
procedure RemoveLegacyMosix(RootKey: Integer);
var
  Command: String;
  ResultCode: Integer;
begin
  Command := RemoveQuotes(LegacyMosixUninstaller(RootKey));
  if (Command = '') or not FileExists(Command) then
    exit;
  Log('Removing the earlier Mosix registration: ' + Command);
  if not Exec(Command, '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '',
              SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Log('The earlier Mosix uninstaller did not start: ' + IntToStr(ResultCode));
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssInstall then
  begin
    RemoveLegacyMosix(HKEY_CURRENT_USER);
    if IsAdminInstallMode then
      RemoveLegacyMosix(HKEY_LOCAL_MACHINE);
  end;
end;
