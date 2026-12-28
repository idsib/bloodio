[Setup]
AppId=io.github.idsib.bloodio
AppName=Bloodio
AppVersion=0.3.0
AppPublisher=Bloodio contributors
AppPublisherURL=https://github.com/idsib/bloodio
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\Bloodio
DefaultGroupName=Bloodio
AllowNoIcons=yes
OutputDir=..\..\dist
OutputBaseFilename=Bloodio-Windows-x86_64-Setup
SetupIconFile=..\..\assets\branding\Bloodio.ico
UninstallDisplayIcon={app}\Bloodio.ico
WizardStyle=modern
Compression=lzma2
SolidCompression=yes

[Files]
Source: "..\..\.build\portable\Bloodio\*"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\Bloodio"; Filename: "{app}\Bloodio.exe"; IconFilename: "{app}\Bloodio.ico"
