param(
    # Meteor's install folder; the script normally sits in it.
    [string]$App = $PSScriptRoot,
    # The user's own Meteor folders in AppData.
    [Parameter(Mandatory)][string]$Local,
    [Parameter(Mandatory)][string]$Roaming,
    # The answer to Setup's question about commands in an existing copy.
    [switch]$RemoveCommands,
    # The copy is about to be taken out: get its files ready for AppData.
    [switch]$Back
)
# Steam Frame port: the settings of Meteor's administrator copy ("Run Meteor
# as administrator"), in administrator\userdata. Setup runs this in its one
# elevated step; "Set up Nightfall Frame Meteor" in Start runs it again for
# newly installed VR games.
#
# src\admin_copy.rs has the list of what is taken over. meteor.log, the host's
# logs (host-logs) and the PCVR files stay readable.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Meteor-Cli.ps1')
$exe = Join-Path $App 'nightfall-meteor.exe'
$userdata = Join-Path $App 'administrator\userdata'
$data = Join-Path $userdata 'Local'
$settings = Join-Path $userdata 'Roaming'

if ($Back) {
    if (Test-Path -LiteralPath $userdata) {
        Invoke-MeteorCli -Executable $exe -Options @('--admin-copy', 'back', $userdata, $Local, $Roaming)
    }
    return
}

$icacls = Join-Path $env:SystemRoot 'System32\icacls.exe'
function New-Rule([string]$sid, [string]$rights, [string]$inherit, [string]$propagate = 'None') {
    [Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid), $rights, $inherit, $propagate, 'Allow')
}

# Full control for administrators and Windows itself, nothing for anyone else.
# What is inside takes the folder's rights, and has none of its own.
# -FilesReadable: every account may read the files directly in the folder.
function CloseToOthers([string]$folder, [switch]$FilesReadable) {
    & $icacls $folder /setowner '*S-1-5-32-544' /T /C /Q | Out-Null
    $rights = [Security.AccessControl.DirectorySecurity]::new()
    $rights.SetAccessRuleProtection($true, $false)
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') {
        $rights.AddAccessRule((New-Rule $sid 'FullControl' 'ContainerInherit, ObjectInherit'))
    }
    if ($FilesReadable) {
        $rights.AddAccessRule((New-Rule 'S-1-5-32-545' 'ReadAndExecute' 'ObjectInherit' 'NoPropagateInherit'))
    }
    if (Get-ChildItem -LiteralPath $folder -Force | Select-Object -First 1) {
        & $icacls (Join-Path $folder '*') /reset /T /C /Q | Out-Null
    }
    [IO.Directory]::SetAccessControl($folder, $rights)
}

function Copy-Folder([string]$from, [string]$to, [string[]]$more = @('/E')) {
    if (Test-Path -LiteralPath $from) {
        & (Join-Path $env:SystemRoot 'System32\robocopy.exe') $from $to @more /XJ /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "Copying $from did not finish ($LASTEXITCODE)" }
    }
}

$first = -not (Test-Path -LiteralPath $userdata)
$options = @('--admin-copy', 'prepare', $userdata, $App, $Local)
try {
    if ($first) {
        New-Item -ItemType Directory -Force $data, $settings | Out-Null
        # Only what Meteor uses, by name.
        Copy-Folder $Roaming $settings @('/LEV:1')
        Copy-Folder $Local $data @('meteor.key', 'pending-vda-download', '/LEV:1')
        foreach ($folder in 'host-config', 'models', 'runtime') {
            Copy-Folder (Join-Path $Local $folder) (Join-Path $data $folder)
        }
        $options += '--first'
    } elseif ($RemoveCommands) {
        $options += '--remove-commands'
    }
    Invoke-MeteorCli -Executable $exe -Options $options
} catch {
    # A first copy that couldn't be gone through isn't used at all: Meteor
    # then starts with fresh settings there.
    if ($first) { Remove-Item -LiteralPath $userdata -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Warning $_
} finally {
    New-Item -ItemType Directory -Force $settings, (Join-Path $data 'host-config'), (Join-Path $data 'host-logs') | Out-Null
    CloseToOthers $settings
    # The host's config folder takes the rights of the folder around it.
    CloseToOthers $data -FilesReadable
    foreach ($folder in 'host-logs', 'models', 'runtime', 'xr') {
        $path = Join-Path $data $folder
        if (Test-Path -LiteralPath $path) {
            $rights = [IO.Directory]::GetAccessControl($path)
            $rights.AddAccessRule((New-Rule 'S-1-5-32-545' 'ReadAndExecute' 'ContainerInherit, ObjectInherit'))
            [IO.Directory]::SetAccessControl($path, $rights)
        }
    }
    $key = Join-Path $data 'meteor.key'
    if (Test-Path -LiteralPath $key) {
        $rights = [Security.AccessControl.FileSecurity]::new()
        $rights.SetAccessRuleProtection($true, $false)
        foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') { $rights.AddAccessRule((New-Rule $sid 'FullControl' 'None')) }
        [IO.File]::SetAccessControl($key, $rights)
    }
}
