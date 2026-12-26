; Instalador de Windows (Inno Setup). Lo compila .github/workflows/release.yml:
;   flutter build windows --release
;   ISCC /DMyAppVersion=1.0.12 windows\installer\miplata.iss
; No pide permisos de administrador. Al desinstalar, los datos se conservan.

#define MyAppName "Mi Plata"
#define MyAppExeName "MiPlata.exe"
#ifndef MyAppVersion
  #define MyAppVersion "1.0.12"
#endif

[Setup]
; Identificador fijo para que una versión nueva actualice la instalada.
AppId={{37F50D9A-D936-4601-949E-C10D511A0A00}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=rmc03
AppPublisherURL=https://github.com/rmc03
DefaultDirName={localappdata}\Programs\{#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=Output
OutputBaseFilename=MiPlata-Setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/ultra64
LZMAUseSeparateProcess=yes
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "Crear un acceso directo en el escritorio"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; AppUserModelID: "rmc03.MiPlata"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon; AppUserModelID: "rmc03.MiPlata"

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Abrir {#MyAppName}"; Flags: nowait postinstall skipifsilent
