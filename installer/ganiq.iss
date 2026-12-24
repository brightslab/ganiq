; Inno Setup 6 script. Build the app first, then:
;   ISCC.exe /DAppVersion=1.2.0 installer\ganiq.iss
#ifndef AppVersion
  #define AppVersion "1.2.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\build\windows\x64\runner\Release"
#endif

[Setup]
; Never change AppId: Windows uses it to recognise upgrades.
AppId={{6C0E1B0E-5D0B-4B7C-9E57-2F6A3D1C8A44}
AppName=Ganiq
AppVersion={#AppVersion}
AppPublisher=Ganiq
DefaultDirName={autopf}\Ganiq
DisableProgramGroupPage=yes
; Installs for the current user, so no administrator prompt.
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=Ganiq-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\Ganiq.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\Ganiq"; Filename: "{app}\Ganiq.exe"
Name: "{autodesktop}\Ganiq"; Filename: "{app}\Ganiq.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Ganiq.exe"; Description: "{cm:LaunchProgram,Ganiq}"; Flags: nowait postinstall skipifsilent
