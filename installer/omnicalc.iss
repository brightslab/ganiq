; Inno Setup 6 script. Build the app first, then:
;   ISCC.exe /DAppVersion=1.0.0 installer\omnicalc.iss
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\build\windows\x64\runner\Release"
#endif

[Setup]
; Never change AppId: Windows uses it to recognise upgrades.
AppId={{6C0E1B0E-5D0B-4B7C-9E57-2F6A3D1C8A44}
AppName=OmniCalc
AppVersion={#AppVersion}
AppPublisher=OmniCalc
DefaultDirName={autopf}\OmniCalc
DisableProgramGroupPage=yes
; Installs for the current user, so no administrator prompt.
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=OmniCalc-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\OmniCalc.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\OmniCalc"; Filename: "{app}\OmniCalc.exe"
Name: "{autodesktop}\OmniCalc"; Filename: "{app}\OmniCalc.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\OmniCalc.exe"; Description: "{cm:LaunchProgram,OmniCalc}"; Flags: nowait postinstall skipifsilent
