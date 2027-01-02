[Setup]
AppId=io.github.idsib.bloodio
AppName=Bloodio
AppVersion=5.0.0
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
SetupIconFile=..\..\Core\Bloodio.ico
UninstallDisplayIcon={app}\Bloodio.exe
WizardStyle=modern
Compression=lzma2
SolidCompression=yes

[Files]
Source: "..\..\.build\portable\Bloodio\*"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\.build\portable\Bloodio\CaptionFonts\*.ttf"; DestDir: "{app}\CaptionFonts"; Flags: ignoreversion

[Icons]
Name: "{group}\Bloodio"; Filename: "{app}\Bloodio.exe"
