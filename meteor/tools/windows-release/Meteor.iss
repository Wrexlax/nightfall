; Built by tools/build_windows_installer.ps1 from the verified release folder.
; Steam Frame port: "Nightfall Frame Meteor", a name, install ID and folders of
; its own, so it never takes out or shares settings with upstream's "Nightfall
; Meteor" on the same PC. Installed for the whole PC in Program Files, with
; Windows' administrator prompt (upstream installs per user in
; AppData\Local\Programs). Each Windows account keeps its own settings, key,
; downloads and host pairings in its own AppData.
#ifndef Stage
  #error Stage must point to the Windows release folder
#endif
#ifndef AppVersion
  #error AppVersion must match Cargo.toml
#endif
#ifndef RepoRoot
  #error RepoRoot must point to the Nightfall repository
#endif
#ifndef Output
  #error Output must point to the installer output folder
#endif
; A build that isn't upstream's own names itself and where to ask about it
; (the Steam Frame port's installer: tools/build_frame_installer.ps1).
; Such a build passes Publisher, and gets upstream's links only if it passes
; them too.
#ifndef Publisher
  #define Publisher "Nightfall"
  #define PublisherURL "https://github.com/tB0nE/nightfall"
  #define SupportURL "https://github.com/tB0nE/nightfall/issues"
#endif
#ifndef OutputName
  #define OutputName "Nightfall-Meteor-" + AppVersion + "-Setup-x64"
#endif

; Steam Frame port: the scheduled task that starts Meteor with administrator
; rights (the "runasadmin" task below).
#define AdminTask "Nightfall Frame Meteor (administrator)"
; This port's names up to 0.9.0-sf31 (the install ID and name are upstream's too).
#define OldAppId "Nightfall.Meteor"
#define OldName "Nightfall Meteor"
#define NewName "Nightfall Frame Meteor"

[Setup]
AppId=Nightfall.Frame.Meteor
AppName={#NewName}
AppVersion={#AppVersion}
AppPublisher={#Publisher}
#ifdef PublisherURL
AppPublisherURL={#PublisherURL}
#endif
#ifdef SupportURL
AppSupportURL={#SupportURL}
#endif
DefaultDirName={autopf}\{#NewName}
DefaultGroupName={#NewName}
DisableProgramGroupPage=yes
SetupArchitecture=x64
PrivilegesRequired=admin
UsePreviousAppDir=no
LicenseFile={#RepoRoot}\LICENSE
OutputDir={#Output}
OutputBaseFilename={#OutputName}
Compression=lzma2
SolidCompression=yes
CloseApplications=yes
RestartApplications=no
UninstallDisplayIcon={app}\nightfall-meteor.exe
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked
Name: "builtinhost"; Description: "Use Meteor's built-in desktop streaming host"
Name: "pcvr"; Description: "Set up PC VR games (Quest only: the Steam Frame doesn't use this)"; Flags: unchecked; Check: not PcvrStartsTicked
Name: "pcvr"; Description: "Set up PC VR games (Quest only: the Steam Frame doesn't use this)"; Check: PcvrStartsTicked
Name: "vda"; Description: "Download a larger 3D depth model: steadier, more detailed 3D, and more work for the graphics card. About 500 MB in the background, then Meteor uses it. Needs an NVIDIA RTX or GTX 16 card."; Flags: unchecked; Check: not VdaStartsTicked
Name: "vda"; Description: "Download a larger 3D depth model: steadier, more detailed 3D, and more work for the graphics card. About 500 MB in the background, then Meteor uses it. Needs an NVIDIA RTX or GTX 16 card."; Check: VdaStartsTicked
Name: "virtualmonitors"; Description: "Install virtual display driver for virtual monitors in VR (requires admin, ~1 MB)"
Name: "runasadmin"; Description: "Run Meteor as administrator. Without it, a window that runs as administrator (Task Manager, some installers) stops the headset's pointer and keys until it is closed at the PC."; GroupDescription: "Windows that run as administrator:"; Flags: unchecked

[Files]
Source: "{#Stage}\nightfall-meteor.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\ncnn.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\avcodec-62.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\avutil-60.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\swscale-9.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\swresample-6.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\meteor_vda_vulkan.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\msvcp*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\vcruntime*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\vccorlib*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\concrt*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\vcomp*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\README.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\Setup-Meteor.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\Meteor-Cli.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\Pair-Headset.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\Install-SteamVR.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\SteamVR-Driver.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\Install-VirtualDisplay.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\Firewall-Meteor.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\Admin-Copy.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Stage}\runtime\*"; DestDir: "{app}\runtime"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Stage}\share\doc\nightfall-meteor\runtime\*"; DestDir: "{app}\share\doc\nightfall-meteor\runtime"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Stage}\share\nightfall-meteor\models\*"; DestDir: "{app}\share\nightfall-meteor\models"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Stage}\share\doc\nightfall-meteor\LICENSE"; DestDir: "{app}\share\doc\nightfall-meteor"; Flags: ignoreversion
Source: "{#Stage}\share\doc\nightfall-meteor\FFmpeg-LICENSE.txt"; DestDir: "{app}\share\doc\nightfall-meteor"; Flags: ignoreversion
Source: "{#Stage}\share\doc\nightfall-meteor\THIRD_PARTY_NOTICES.txt"; DestDir: "{app}\share\doc\nightfall-meteor"; Flags: ignoreversion

[Dirs]
; The bundled host's own folder beside its exe. Meteor keeps the host's
; settings, pairings and logs in each account's AppData; the host still
; writes game covers and a display cache here.
Name: "{app}\runtime\host\config"; Permissions: users-modify

[Icons]
Name: "{group}\{#NewName}"; Filename: "{app}\nightfall-meteor.exe"; WorkingDir: "{app}"; Check: not AdminStart
Name: "{group}\{#NewName}"; Filename: "{sys}\schtasks.exe"; Parameters: "/run /tn ""{#AdminTask}"""; IconFilename: "{app}\nightfall-meteor.exe"; Flags: runminimized; Check: AdminStart
Name: "{group}\Pair a Nightfall headset"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\Pair-Headset.ps1"""; WorkingDir: "{app}"
Name: "{group}\Set up {#NewName}"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\Setup-Meteor.ps1"" -EnableHost -EnablePCVR"; WorkingDir: "{app}"
Name: "{group}\Uninstall {#NewName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#NewName}"; Filename: "{app}\nightfall-meteor.exe"; WorkingDir: "{app}"; Tasks: desktopicon; Check: not AdminStart
Name: "{autodesktop}\{#NewName}"; Filename: "{sys}\schtasks.exe"; Parameters: "/run /tn ""{#AdminTask}"""; IconFilename: "{app}\nightfall-meteor.exe"; Flags: runminimized; Tasks: desktopicon; Check: AdminStart

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\Setup-Meteor.ps1"" {code:SetupFlags}"; Flags: runhidden waituntilterminated runasoriginaluser; Check: HasSetupTasks
Filename: "{app}\nightfall-meteor.exe"; Description: "Launch {#NewName}"; Flags: nowait postinstall skipifsilent runasoriginaluser; Check: not AdminStart
Filename: "{sys}\schtasks.exe"; Parameters: "/run /tn ""{#AdminTask}"""; Description: "Launch {#NewName}"; Flags: nowait postinstall skipifsilent runhidden; Check: AdminStart

[Code]
function HasSetupTasks: Boolean;
begin
  Result := WizardIsTaskSelected('builtinhost') or WizardIsTaskSelected('pcvr') or WizardIsTaskSelected('vda');
end;

function SetupFlags(Param: String): String;
begin
  Result := '';
  if WizardIsTaskSelected('builtinhost') then Result := Result + ' -EnableHost';
  if WizardIsTaskSelected('pcvr') then Result := Result + ' -EnablePCVR';
  if WizardIsTaskSelected('vda') then Result := Result + ' -EnableVDA';
  Result := Result + ' -FromSetup';
end;

// One statement for an elevated PowerShell -Command: runs a script in {app},
// and a failure in it doesn't stop the scripts after it.
function AppScript(Name, Args: String): String;
var
  Path: String;
begin
  Path := ExpandConstant('{app}\' + Name);
  StringChangeEx(Path, '''', '''''', True);
  Result := 'try { & ''' + Path + '''' + Args + ' } catch { Write-Warning $_ }; ';
end;

// Steam Frame port: where the administrator copy goes (AdminTaskCommands).
function AdminCopyDir: String;
begin
  Result := ExpandConstant('{app}\administrator');
end;


function PsQuote(Value: String): String;
begin
  Result := Value;
  StringChangeEx(Result, '''', '''''', True);
  Result := '''' + Result + '''';
end;

// Up to 0.9.0-sf35 the administrator copy was a folder of its own beside
// {app}. MoveSf35AdminCopy brings its settings, key and pairings into
// AdminCopyDir and takes it out.
function Sf35AdminCopyDir: String;
begin
  Result := ExpandConstant('{commonpf64}\{#NewName} (administrator)');
end;

function MoveSf35AdminCopy: String;
begin
  Result := 'try { $old = ' + PsQuote(Sf35AdminCopyDir) + '; $dst = ' + PsQuote(AdminCopyDir) + '; ' +
    'if (Test-Path -LiteralPath (Join-Path $old ''protected-copy'')) { ' +
      '$p = @(Get-Process | Where-Object { $_.Path -and $_.Path.StartsWith($old + ''\'', [StringComparison]::OrdinalIgnoreCase) }); ' +
      'if ($p.Count) { $p | Stop-Process -Force; $p | Wait-Process -Timeout 15 -ErrorAction SilentlyContinue }; ' +
      'New-Item -ItemType Directory -Force $dst | Out-Null; ' +
      'if (-not (Test-Path -LiteralPath (Join-Path $dst ''userdata'')) -and (Test-Path -LiteralPath (Join-Path $old ''userdata''))) { robocopy (Join-Path $old ''userdata'') (Join-Path $dst ''userdata'') /E /NFL /NDL /NJH /NJS /NP | Out-Null }; ' +
      '$hostConfig = Join-Path $dst ''runtime\host\config''; ' +
      'if (-not (Test-Path -LiteralPath (Join-Path $hostConfig ''sunshine_state.json'')) -and (Test-Path -LiteralPath (Join-Path $old ''runtime\host\config\sunshine_state.json''))) { robocopy (Join-Path $old ''runtime\host\config'') $hostConfig /E /NFL /NDL /NJH /NJS /NP | Out-Null }; ' +
      'if (Test-Path -LiteralPath (Join-Path $old ''run-as-administrator'')) { Set-Content -LiteralPath (Join-Path $dst ''run-as-administrator'') -Value ''Moved from the earlier folder.'' }; ' +
      'Set-Content -LiteralPath (Join-Path $dst ''protected-copy'') -Value ''Meteor run with administrator rights: keeps its files in userdata here, not in AppData.''; ' +
      'Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue ' +
    '} } catch { Write-Warning $_ }; ';
end;

// Quits every program running from {app}: Meteor, its host and helpers. The
// host holds the virtual display open, and Windows then refuses to remove or
// restart the driver's device until the PC restarts.
procedure StopMeteor;
var
  App, Stop: String;
  ResultCode: Integer;
begin
  App := ExpandConstant('{app}');
  if not DirExists(App) then Exit;
  StringChangeEx(App, '''', '''''', True);
  Stop := '$app = ''' + App + '\''; ' +
    '$copy = ' + PsQuote(AdminCopyDir + '\') + '; ' +
    '$p = @(Get-Process | Where-Object { $_.Path -and ($_.Path.StartsWith($app, [StringComparison]::OrdinalIgnoreCase) -or $_.Path.StartsWith($copy, [StringComparison]::OrdinalIgnoreCase)) }); ' +
    'if ($p.Count) { $p | Stop-Process -Force; $p | Wait-Process -Timeout 15 -ErrorAction SilentlyContinue }';
  // Steam Frame port: a Meteor started with administrator rights (the
  // "runasadmin" task) can only be seen and stopped with them.
  if FileExists(ExpandConstant('{app}\run-as-administrator')) then
    ShellExec('runas', ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -Command "' + Stop + '"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode)
  else
    Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -Command "' + Stop + '"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

// Steam Frame port: SteamVR keeps Meteor's SteamVR driver (in {app}) open,
// and Setup's own "close applications" step can't close it: it offers to
// close "VR Server", fails, and asks again and again. So Setup asks first,
// in plain words, and waits until SteamVR has been closed.
function SteamVRRunning: Boolean;
var
  ResultCode: Integer;
begin
  Result := False;
  if Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -Command "if (Get-Process -Name vrserver,vrmonitor,vrcompositor -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Result := ResultCode = 1;
end;

// Steam Frame port: up to 0.9.0-sf31 this port installed under upstream's
// install ID and name ("Nightfall Meteor"): per user in AppData\Local\Programs,
// and in sf31 in Program Files. Such an install (its version has "-sf") is
// taken out first, by its own uninstaller, quietly: settings, key and
// downloads in AppData stay (Meteor takes them over under its new folder
// name), and its host settings and pairings are kept for the new folder.
// Its virtual display and firewall scripts are removed before, so its
// uninstaller leaves the driver and rules in place (this install sets them
// up again). An install of upstream's own Meteor is left alone.
var
  OldHostConfig: String;
  OldAutostart: Boolean;
  // Whether Meteor started with the computer before this Setup (ReadStartChoice):
  // 10 yes, 11 no, 0 nothing to go by. StartTask: the scheduled task said so.
  StartChoice: Integer;
  StartTask: Boolean;

procedure TakeOutOldInstall(Root: Integer);
var
  Key, Version, Old, Uninstaller, Keep, Command, RunKey: String;
  ResultCode, I: Integer;
begin
  Key := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#OldAppId}_is1';
  if not RegQueryStringValue(Root, Key, 'DisplayVersion', Version) then Exit;
  if Pos('-sf', Version) = 0 then
  begin
    Log('Upstream''s Meteor ' + Version + ' is installed; left alone.');
    Exit;
  end;
  if not RegQueryStringValue(Root, Key, 'InstallLocation', Old) then Old := '';
  Old := RemoveBackslashUnlessRoot(Old);
  if (Old <> '') and (CompareText(Old, ExpandConstant('{app}')) = 0) then Old := '';
  RunKey := 'Software\Microsoft\Windows\CurrentVersion\Run';
  if (Old <> '') and RegQueryStringValue(HKCU, RunKey, '{#OldName}', Command) and
     (Pos(Lowercase(Old + '\'), Lowercase(Command)) > 0) then
  begin
    OldAutostart := True;
    RegDeleteValue(HKCU, RunKey, '{#OldName}');
  end;
  if Old <> '' then
  begin
    DeleteFile(Old + '\Install-VirtualDisplay.ps1');
    DeleteFile(Old + '\Firewall-Meteor.ps1');
  end;
  if RegQueryStringValue(Root, Key, 'UninstallString', Uninstaller) then
  begin
    Uninstaller := RemoveQuotes(Uninstaller);
    if FileExists(Uninstaller) then
    begin
      Log('Taking out this port''s earlier install (' + Version + '): ' + Uninstaller);
      Exec(Uninstaller, '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
      // The uninstaller hands over to a copy of itself; wait for it to finish.
      for I := 1 to 120 do
      begin
        if not FileExists(Uninstaller) then Break;
        Sleep(500);
      end;
    end;
  end;
  RegDeleteKeyIncludingSubkeys(Root, Key);
  if Old = '' then Exit;
  if (OldHostConfig = '') and FileExists(Old + '\runtime\host\config\sunshine_state.json') then
  begin
    Keep := ExpandConstant('{tmp}\old-host-config');
    Exec(ExpandConstant('{sys}\robocopy.exe'), '"' + Old + '\runtime\host\config" "' + Keep + '" /E /NFL /NDL /NJH /NJS /NP',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
    if DirExists(Keep) then OldHostConfig := Keep;
  end;
  if DirExists(Old) then
    DelTree(Old, True, True, True);
end;

// An earlier install of this port that ran Meteor as administrator (its
// run-as-administrator file): the same option starts ticked here, since a
// new install ID means Setup doesn't remember the earlier choice.
function OldInstallRanAsAdmin(Root: Integer): Boolean;
var
  Key, Version, Old: String;
begin
  Result := False;
  Key := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#OldAppId}_is1';
  if not RegQueryStringValue(Root, Key, 'DisplayVersion', Version) or (Pos('-sf', Version) = 0) then Exit;
  if not RegQueryStringValue(Root, Key, 'InstallLocation', Old) then Exit;
  Result := FileExists(AddBackslash(Old) + 'run-as-administrator');
end;

// Whether this PC has an NVIDIA card TensorRT 10 runs on, in use and with its
// driver. NVIDIA's device numbers rise with each generation: 1E00 is the first
// of Turing (RTX 20, GTX 16), the oldest with a download (download.rs, BUILDERS).
function HasCardForLargerModel: Boolean;
var
  Locator, Services, Cards, Card: Variant;
  I, At, Number: Integer;
  Id: String;
begin
  Result := False;
  if not FileExists(ExpandConstant('{sys}\nvcuda.dll')) then Exit;
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Services := Locator.ConnectServer('.', 'root\CIMV2');
    Cards := Services.ExecQuery('SELECT PNPDeviceID FROM Win32_VideoController WHERE ConfigManagerErrorCode = 0');
    for I := 0 to Cards.Count - 1 do
    begin
      Card := Cards.ItemIndex(I);
      if VarIsNull(Card.PNPDeviceID) then Continue;
      Id := Uppercase(Card.PNPDeviceID);
      At := Pos('VEN_10DE&DEV_', Id);
      if At = 0 then Continue;
      Number := StrToIntDef('$' + Copy(Id, At + 13, 4), 0);
      Log(Format('NVIDIA card, device number %x', [Number]));
      if Number >= $1E00 then Result := True;
    end;
  except
    Log('The graphics cards were not read: ' + GetExceptionMessage);
  end;
end;

// "pcvr" and "vda" are each listed twice in [Tasks], ticked and not, and one
// of the two is shown: which one can only be known here, and ticking a box from
// InitializeWizard is too early to last. An update keeps what was ticked last
// time (UsePreviousTasks). A new install ticks "vda" for a card that can run
// it, and "pcvr" only where it was set up before (settings kept after an
// uninstall, or this port's install from before 0.9.0-sf32).
var
  CardLookedFor, CardFound: Boolean;

function VdaStartsTicked: Boolean;
begin
  if not CardLookedFor then CardFound := HasCardForLargerModel;
  CardLookedFor := True;
  Result := CardFound;
end;

function OldPortInstall(Root: Integer): Boolean;
var
  Version: String;
begin
  Result := RegQueryStringValue(Root, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#OldAppId}_is1', 'DisplayVersion', Version) and (Pos('-sf', Version) > 0);
end;

function PcvrStartsTicked: Boolean;
begin
  Result := FileExists(ExpandConstant('{localappdata}\{#NewName}\xr\windows\xr-windows.json')) or
    ((OldPortInstall(HKCU) or OldPortInstall(HKLM)) and FileExists(ExpandConstant('{localappdata}\{#OldName}\xr\windows\xr-windows.json')));
end;

procedure InitializeWizard;
begin
  if OldInstallRanAsAdmin(HKCU) or OldInstallRanAsAdmin(HKLM) then
    WizardSelectTasks('runasadmin');
end;

// Steam Frame port: "Start with my computer" as it is now, so that an update,
// or a change between running as administrator and not, keeps it. As
// administrator it is the scheduled task: on if the task and one of its
// triggers are, also when that was changed in Windows' Task Scheduler.
// Otherwise it is the Run entry. The tray menu changes the same things
// (admin_start.rs, desktop_windows.rs).
procedure ReadStartChoice;
var
  Command: String;
  ResultCode: Integer;
begin
  StartChoice := 0;
  StartTask := False;
  if Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -Command "' +
      '$t = @(Get-ScheduledTask -TaskPath ''\'' -TaskName ''{#AdminTask}'' -ErrorAction SilentlyContinue)[0]; ' +
      'if (-not $t) { exit 12 }; ' +
      'if ($t.Settings.Enabled -and @($t.Triggers | Where-Object { $_ -and $_.Enabled }).Count) { exit 10 } else { exit 11 }"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and ((ResultCode = 10) or (ResultCode = 11)) then
  begin
    StartChoice := ResultCode;
    StartTask := True;
  end
  else if RegQueryStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#NewName}', Command) then
    StartChoice := 10
  else if FileExists(ExpandConstant('{app}\nightfall-meteor.exe')) and (ResultCode = 12) then
    StartChoice := 11;
  Log(Format('Start with my computer before this Setup: %d (10 on, 11 off, 0 not known), task: %d', [StartChoice, Ord(StartTask)]));
end;

procedure MoveOldInstall;
begin
  TakeOutOldInstall(HKCU);
  TakeOutOldInstall(HKLM);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  while SteamVRRunning do
  begin
    if SuppressibleMsgBox('SteamVR is running, and it has Meteor''s SteamVR driver open, so Setup can''t replace it.' + #13#10#13#10 +
        'Close SteamVR (its window, or SteamVR''s entry in Steam), then choose OK.',
        mbInformation, MB_OKCANCEL, IDCANCEL) = IDCANCEL then
    begin
      Result := 'SteamVR is still running. Close SteamVR, then run Setup again.';
      Exit;
    end;
  end;
  StopMeteor;
  ReadStartChoice;
  MoveOldInstall;
end;

procedure RunElevated(Commands: String);
var
  ResultCode: Integer;
begin
  if Commands = '' then Exit;
  ShellExec('runas', ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
    '-NoProfile -ExecutionPolicy Bypass -Command "' + Commands + '"',
    ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

// Everything that needs administrator rights, in one elevated PowerShell so
// Setup asks once. The firewall rules always: Windows' own "Allow access"
// prompt is easy to miss, never returns once a rule names the program, and
// without the rules the Quest can't find Meteor.
function AdminStart: Boolean;
begin
  Result := WizardIsTaskSelected('runasadmin');
end;

// Steam Frame port: "Run Meteor with administrator rights". Windows passes
// nothing a program without those rights sends (the host's pointer and
// keys) to a window that has them, such as Task Manager. Windows also
// doesn't start a program that needs them from the sign-in Run key, so a
// scheduled task starts Meteor at sign-in with the highest rights, without
// asking each time; the shortcuts start that task. Chosen again without it,
// the task is removed.
//
// The task runs a copy of Meteor in {app}\administrator (AdminCopyDir; up to
// 0.9.0-sf35 a folder of its own beside {app}), marked "protected-copy". That
// copy keeps its settings, key, downloads and logs in its own userdata folder
// (config.rs, protected_root). Every install writes the copy's program files
// again (robocopy /IS /IT). Its userdata is taken over from AppData the first
// time only (Admin-Copy.ps1), and copied back when the option is turned off,
// so pairings carry over both ways.
// For an administrator copy from before Admin-Copy.ps1, Setup shows the
// commands and program paths in it once and asks. Taken out, the old files
// stay in the copy (taken-out).
var
  RemoveAdminCommands: Boolean;

procedure AskAboutAdminCommands;
var
  Userdata, Found, Shown: String;
  Lines: TArrayOfString;
  ResultCode, I: Integer;
begin
  RemoveAdminCommands := False;
  Userdata := AdminCopyDir + '\userdata';
  if not DirExists(Userdata) then Userdata := Sf35AdminCopyDir + '\userdata';
  if not DirExists(Userdata) then Exit;
  Found := ExpandConstant('{tmp}\administrator-commands.txt');
  if not Exec(ExpandConstant('{app}\nightfall-meteor.exe'), '--admin-copy list "' + Userdata + '" "' + Found + '"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode) or (ResultCode <> 0) then
  begin
    Log(Format('The administrator copy was not looked through (%d)', [ResultCode]));
    Exit;
  end;
  if not LoadStringsFromFile(Found, Lines) then Exit;
  Shown := '';
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    if Trim(Lines[I]) = '' then Continue;
    if I < 8 then Shown := Shown + '- ' + Lines[I] + #13#10
    else if I = 8 then Shown := Shown + Format('and %d more', [GetArrayLength(Lines) - 8]) + #13#10;
  end;
  if Shown = '' then Exit;
  RemoveAdminCommands := SuppressibleMsgBox('Meteor runs as administrator here, and its settings name these commands or programs. They run with administrator rights:' + #13#10#13#10 +
    Shown + #13#10 +
    'Did you add them yourself?' + #13#10#13#10 +
    'Yes keeps them. No takes them out; the old files are kept in ' + AdminCopyDir + '\userdata\Roaming.',
    mbConfirmation, MB_YESNO, IDNO) = IDNO;
end;

function AdminTaskCommands(Install: Boolean): String;
var
  App, Dst, User, Local, Roaming, Trigger, Answer: String;
begin
  Answer := '';
  if RemoveAdminCommands then Answer := ' -RemoveCommands';
  // Kept off if it was off: the task is still there for the shortcuts.
  Trigger := '';
  if StartChoice = 11 then Trigger := '$t.Enabled = $false; ';
  App := PsQuote(ExpandConstant('{app}'));
  Dst := PsQuote(AdminCopyDir);
  User := PsQuote(ExpandConstant('{username}'));
  Local := PsQuote(ExpandConstant('{localappdata}\{#NewName}'));
  Roaming := PsQuote(ExpandConstant('{userappdata}\{#NewName}'));
  if Install then
    Result := 'try { ' +
      '$app = ' + App + '; $dst = ' + Dst + '; ' +
      'New-Item -ItemType Directory -Force $dst | Out-Null; ' +
      'robocopy $app $dst /E /XD (Join-Path $app ''runtime\host\config'') $dst (Join-Path $app ''virtual display'') /XF run-as-administrator /IS /IT /NFL /NDL /NJH /NJS /NP | Out-Null; ' +
      'try { & (Join-Path $app ''Admin-Copy.ps1'') -Local ' + Local + ' -Roaming ' + Roaming + Answer + ' } catch { Write-Warning $_ }; ' +
      'Set-Content -LiteralPath (Join-Path $dst ''protected-copy'') -Value ''Meteor run with administrator rights: keeps its files in userdata here, not in AppData.''; ' +
      'Set-Content -LiteralPath (Join-Path $dst ''run-as-administrator'') -Value ''Meteor starts through the scheduled task {#AdminTask}, with administrator rights.''; ' +
      '& (Join-Path $app ''Firewall-Meteor.ps1''); ' +
      '$exe = Join-Path $dst ''nightfall-meteor.exe''; ' +
      '$a = New-ScheduledTaskAction -Execute $exe -WorkingDirectory $dst; ' +
      '$t = New-ScheduledTaskTrigger -AtLogOn -User ' + User + '; ' + Trigger +
      '$p = New-ScheduledTaskPrincipal -UserId ' + User + ' -LogonType Interactive -RunLevel Highest; ' +
      '$s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero); ' +
      'Register-ScheduledTask -TaskName ''{#AdminTask}'' -Action $a -Trigger $t -Principal $p -Settings $s -Force | Out-Null ' +
      '} catch { Write-Warning $_ }; '
  else
    Result := 'Unregister-ScheduledTask -TaskName ''{#AdminTask}'' -Confirm:$false -ErrorAction SilentlyContinue; ' +
      'try { $app = ' + App + '; $dst = ' + Dst + '; ' +
      'if (Test-Path -LiteralPath (Join-Path $dst ''protected-copy'')) { ' +
        'Get-Process | Where-Object { $_.Path -and $_.Path.StartsWith($dst + ''\'', [StringComparison]::OrdinalIgnoreCase) } | Stop-Process -Force -ErrorAction SilentlyContinue; ' +
        'try { & (Join-Path $app ''Admin-Copy.ps1'') -Local ' + Local + ' -Roaming ' + Roaming + ' -Back } catch { Write-Warning $_ }; ' +
        // PCVR's list of games is AppData's own; the copy had one of its own.
        'if (Test-Path -LiteralPath (Join-Path $dst ''userdata\Local'')) { robocopy (Join-Path $dst ''userdata\Local'') ' + Local + ' /E /XD (Join-Path $dst ''userdata\Local\xr'') /NFL /NDL /NJH /NJS /NP | Out-Null }; ' +
        'if (Test-Path -LiteralPath (Join-Path $dst ''userdata\Roaming'')) { robocopy (Join-Path $dst ''userdata\Roaming'') ' + Roaming + ' /E /XD taken-out-* /NFL /NDL /NJH /NJS /NP | Out-Null }; ' +
        'Remove-Item -LiteralPath $dst -Recurse -Force -ErrorAction SilentlyContinue ' +
      '} } catch { Write-Warning $_ }; ';
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Commands, Marker: String;
begin
  if CurStep <> ssPostInstall then Exit;
  // The earlier install's host settings and pairings (MoveOldInstall): the
  // first account that starts Meteor moves them to its own AppData.
  Commands := '';
  if OldHostConfig <> '' then
    Commands := 'robocopy ' + PsQuote(OldHostConfig) + ' ' + PsQuote(ExpandConstant('{app}\runtime\host\config')) + ' /E /NFL /NDL /NJH /NJS /NP | Out-Null; ';
  Commands := Commands + MoveSf35AdminCopy;
  Commands := Commands + AppScript('Firewall-Meteor.ps1', '');
  if WizardIsTaskSelected('virtualmonitors') then
    Commands := Commands + AppScript('Install-VirtualDisplay.ps1', '');
  if AdminStart then AskAboutAdminCommands;
  Commands := Commands + AdminTaskCommands(AdminStart);
  Marker := ExpandConstant('{app}\run-as-administrator');
  if AdminStart then
  begin
    SaveStringToFile(Marker, 'Meteor starts through the scheduled task "{#AdminTask}", with administrator rights.' + #13#10, False);
    // The task starts Meteor at sign-in; a Run entry as well would start a second copy.
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#NewName}');
  end
  else
  begin
    DeleteFile(Marker);
    // The earlier install started at sign-in, or the administrator one did
    // until now; this one does too.
    if OldAutostart or (StartTask and (StartChoice = 10)) then
      RegWriteStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#NewName}',
        '"' + ExpandConstant('{app}\nightfall-meteor.exe') + '"');
  end;
  RunElevated(Commands);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  RunKey, Command, InstalledCommand, Commands, Local, Roaming: String;
  DriverResult: Integer;
begin
  // Steam Frame port: Meteor's own files outside {app} (settings, its key,
  // the built-in host's login, logs, downloaded libraries and models, often
  // several GB) are only removed when asked, so a reinstall can keep them.
  if CurUninstallStep = usPostUninstall then
  begin
    Local := ExpandConstant('{localappdata}\{#NewName}');
    Roaming := ExpandConstant('{userappdata}\{#NewName}');
    if (not UninstallSilent) and (DirExists(Local) or DirExists(Roaming) or DirExists(ExpandConstant('{app}'))) then
      if MsgBox('Also remove Meteor''s settings, its key, its logs and the libraries and models it downloaded?' + #13#10#13#10 +
          Local + #13#10 + Roaming + #13#10 + ExpandConstant('{app}') + #13#10#13#10 +
          'Choose No if you may install Meteor again: the downloads (often several GB) would have to be made again, and each headset would have to accept Meteor''s new key.',
          mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      begin
        DelTree(Local, True, True, True);
        DelTree(Roaming, True, True, True);
        // Whatever Meteor made in its install folder while it ran (Setup
        // only takes out the files it put there), so the folder goes too.
        DelTree(ExpandConstant('{app}'), True, True, True);
      end;
    Exit;
  end;
  if CurUninstallStep <> usUninstall then Exit;
  StopMeteor;
  if FileExists(ExpandConstant('{app}\SteamVR-Driver.ps1')) and
     FileExists(ExpandConstant('{localappdata}\{#NewName}\steamvr-driver-registration.json')) then
    Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\SteamVR-Driver.ps1') + '" -Action Unregister',
      '', SW_HIDE, ewWaitUntilTerminated, DriverResult);
  Commands := '';
  if FileExists(ExpandConstant('{app}\Firewall-Meteor.ps1')) then
    Commands := AppScript('Firewall-Meteor.ps1', ' -Remove');
  if FileExists(ExpandConstant('{app}\Install-VirtualDisplay.ps1')) then
    Commands := Commands + AppScript('Install-VirtualDisplay.ps1', ' -Uninstall');
  if FileExists(ExpandConstant('{app}\run-as-administrator')) then
  begin
    Commands := Commands + AdminTaskCommands(False);
    DeleteFile(ExpandConstant('{app}\run-as-administrator'));
  end;
  RunElevated(Commands);
  RunKey := 'Software\Microsoft\Windows\CurrentVersion\Run';
  InstalledCommand := '"' + ExpandConstant('{app}\nightfall-meteor.exe') + '"';
  if RegQueryStringValue(HKCU, RunKey, '{#NewName}', Command) and
     (CompareText(Command, InstalledCommand) = 0) then
    RegDeleteValue(HKCU, RunKey, '{#NewName}');
end;
