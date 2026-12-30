; VaultPass Windows x64 Installer Script (Inno Setup 6)
#define MyAppName "VaultPass"
#define MyAppVersion "2.5.1"
#define MyAppPublisher "VaultPass"
#define MyAppExeName "vaultpass.exe"

[Setup]
AppId={{8C9E5B61-2B74-4A43-9C4D-7F3E9E2A6B11}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DisableDirPage=no
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\dist\windows
OutputBaseFilename=VaultPass-{#MyAppVersion}-Setup-x64
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
Compression=lzma2/ultra64
LZMAUseSeparateProcess=yes
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\{#MyAppExeName}
CloseApplications=yes
CloseApplicationsFilter=*.exe,*.dll
RestartApplications=no

[Languages]
Name: "chinesesimplified"; MessagesFile: "ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\x64\package_stage\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

[Code]
const
  WM_VAULTPASS_INSTALLER_EXIT = $8068; { WM_APP + 104 }
  VAULTPASS_MUTEX_NAME = 'Local\VaultPass_SingleInstance_Mutex_v1';

function FindWindowW(lpClassName, lpWindowName: string): HWND;
  external 'FindWindowW@user32.dll stdcall';

function IsVaultPassRunning(): Boolean;
begin
  Result := CheckForMutexes(VAULTPASS_MUTEX_NAME) or
            (FindWindowW('FLUTTER_RUNNER_WIN32_WINDOW', 'VaultPass') <> 0);
end;

function StopRunningVaultPass(): Boolean;
var
  Wnd: HWND;
  I: Integer;
  ResultCode: Integer;
begin
  Wnd := FindWindowW('FLUTTER_RUNNER_WIN32_WINDOW', 'VaultPass');
  if Wnd <> 0 then
  begin
    PostMessage(Wnd, WM_VAULTPASS_INSTALLER_EXIT, 0, 0);
    for I := 1 to 20 do
    begin
      if not IsVaultPassRunning() then
        break;
      Sleep(100);
    end;
  end;

  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /T /IM vaultpass-nmh.exe',
       '', SW_HIDE, ewWaitUntilTerminated, ResultCode);

  if IsVaultPassRunning() then
  begin
    Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /T /IM vaultpass.exe',
         '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
    for I := 1 to 20 do
    begin
      if not IsVaultPassRunning() then
        break;
      Sleep(100);
    end;
  end;

  Sleep(250);
  Result := not CheckForMutexes(VAULTPASS_MUTEX_NAME);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = wpReady then
  begin
    if not StopRunningVaultPass() then
    begin
      MsgBox('检测到 VaultPass 仍在运行且无法自动关闭（可能是由更高权限启动）。请先从系统托盘完全退出 VaultPass 后再重试安装。',
             mbError, MB_OK);
      Result := False;
    end;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if not StopRunningVaultPass() then
    Result := '无法自动关闭正在运行的 VaultPass 进程，请先从系统托盘完全退出 VaultPass 后再重试。';
end;

function InitializeUninstall(): Boolean;
begin
  Result := True;
  if not StopRunningVaultPass() then
  begin
    MsgBox('检测到 VaultPass 仍在运行且无法自动关闭（可能是由更高权限启动）。请先从系统托盘完全退出 VaultPass 后再继续卸载。',
           mbError, MB_OK);
    Result := False;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    RegDeleteValue(HKEY_CURRENT_USER,
                   'Software\Microsoft\Windows\CurrentVersion\Run',
                   'VaultPass');
    RegDeleteValue(HKEY_CURRENT_USER,
                   'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run',
                   'VaultPass');
    RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER,
                   'Software\Google\Chrome\NativeMessagingHosts\com.vaultpass.app');
    RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER,
                   'Software\Microsoft\Edge\NativeMessagingHosts\com.vaultpass.app');
    RegDeleteKeyIncludingSubkeys(HKEY_CURRENT_USER,
                   'Software\Mozilla\NativeMessagingHosts\com.vaultpass.app');
    DeleteFile(ExpandConstant('{localappdata}\VaultPass\nmh\com.vaultpass.app.chrome.json'));
    DeleteFile(ExpandConstant('{localappdata}\VaultPass\nmh\com.vaultpass.app.firefox.json'));
    RemoveDir(ExpandConstant('{localappdata}\VaultPass\nmh'));
  end;
end;
