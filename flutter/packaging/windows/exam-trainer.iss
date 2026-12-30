; Inno Setup script for the Exam Trainer Windows installer.
; Build from flutter/: ISCC.exe /DMyVersion=3.0.0-rc1 /DMyAppVersion=3.0.0 packaging\windows\exam-trainer.iss
#ifndef MyVersion
  #define MyVersion "3.0.0-rc1"
#endif
#ifndef MyAppVersion
  #define MyAppVersion "3.0.0"
#endif
#define MyAppName "Exam Trainer"
#define MyAppPublisher "Exam Trainer"
#define MyAppExeName "exam_trainer.exe"

[Setup]
; SourceDir is relative to this script (flutter/packaging/windows) and points at flutter/.
; SetupIconFile and OutputDir are resolved relative to SourceDir by Inno Setup.
SourceDir=..\..
AppId={{8D6B3C8E-5F4A-4B9D-9C2E-3F7A1B6C4D21}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL=https://github.com/themusdi/ExamTrainerUNEC
AppSupportURL=https://github.com/themusdi/ExamTrainerUNEC/issues
DefaultDirName={autopf}\Exam Trainer
DefaultGroupName=Exam Trainer
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=dist\windows
OutputBaseFilename=exam-trainer-{#MyVersion}-windows-x64-setup
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; When MySignTool is supplied by CI, sign setup.exe and the generated uninstaller.
#ifdef MySignTool
SignTool={#MySignTool}
SignedUninstaller=yes
#endif
VersionInfoVersion={#MyAppVersion}.0
VersionInfoProductVersion={#MyAppVersion}
VersionInfoProductName=Exam Trainer
VersionInfoCompany=Exam Trainer
VersionInfoDescription=Exam Trainer installer
; User data lives in %APPDATA%\ExamTrainer. Setup updates and uninstall never
; touch that folder, so updates and uninstall preserve library/history/settings.

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "THIRD_PARTY_NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Exam Trainer"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\Exam Trainer"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
