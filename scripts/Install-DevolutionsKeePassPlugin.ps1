<#
.SYNOPSIS
    Installs/updates the Devolutions KeePass plugin into a (Scoop) KeePass installation.

.DESCRIPTION
    Locates Devolutions.KeePassPlugin.<version>.zip automatically, picks the highest version
    and extracts its content directly into <KeePass>\Plugins (no subfolder).
    The installed items are tracked in Plugins\.devolutions-plugin.json, so an update
    removes exactly the files of the previous version first.
    Re-run after every 'scoop update keepass'.

    KeePass detection:
      1. -KeePassDir (optional)
      2. scoop prefix keepass
      3. KeePass.exe search below the search roots (must be unambiguous)

    ZIP search locations:
      - Remote Desktop Manager folders (installed or portable, any folder name), detected via
        running process, uninstall registry, PATH, Program Files and a RemoteDesktopManager*.exe search
      - Search roots: <SystemDrive>\User, \Users, \UserData (or -SourceDir)

.EXAMPLE
    .\Install-DevolutionsKeePassPlugin.ps1
.EXAMPLE
    .\Install-DevolutionsKeePassPlugin.ps1 -Force
.EXAMPLE
    .\Install-DevolutionsKeePassPlugin.ps1 -Uninstall
.EXAMPLE
    .\Install-DevolutionsKeePassPlugin.ps1 -RdmDir 'D:\Tools\drdm' -KeePassDir 'D:\Tools\KeePass'
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$SourceDir = @(
        (Join-Path $env:SystemDrive 'User'),
        (Join-Path $env:SystemDrive 'Users'),
        (Join-Path $env:SystemDrive 'UserData')
    ),
    [string[]]$RdmDir,
    [string]  $KeePassDir,
    [string]  $Pattern = 'Devolutions.KeePassPlugin.*.zip',
    [switch]  $Force,
    [switch]  $Uninstall
)

$ErrorActionPreference = 'Stop'
$MarkerName = '.devolutions-plugin.json'
$LegacyDir = 'Devolutions'   # old subfolder layout, cleaned up automatically

# --- Helpers -----------------------------------------------------------------
function Get-FilesRecursive {
    param([string]$Root, [string]$Filter)

    if (-not $Root -or -not (Test-Path -LiteralPath $Root -PathType Container)) { return }

    if ($PSVersionTable.PSVersion.Major -ge 7) {
        # Fast, skips inaccessible folders and junctions/symlinks
        $opt = [System.IO.EnumerationOptions]::new()
        $opt.RecurseSubdirectories = $true
        $opt.IgnoreInaccessible = $true
        $opt.AttributesToSkip = [System.IO.FileAttributes]::ReparsePoint
        [System.IO.Directory]::EnumerateFiles($Root, $Filter, $opt) |
        ForEach-Object { Get-Item -LiteralPath $_ }
    }
    else {
        Get-ChildItem -LiteralPath $Root -Filter $Filter -File -Recurse -ErrorAction SilentlyContinue
    }
}

function Test-IsUnder {
    param([string]$Path, [string[]]$Roots)
    foreach ($r in $Roots) {
        if ($Path -like ($r.TrimEnd('\') + '\*')) { return $true }   # case-insensitive
    }
    return $false
}

# --- Resolve KeePass ---------------------------------------------------------
function Resolve-KeePassDir {
    param([string]$Preferred, [string[]]$SearchRoots)

    # 1. Explicit
    if ($Preferred) {
        if (Test-Path (Join-Path $Preferred 'KeePass.exe')) { return (Resolve-Path $Preferred).Path }
        throw "KeePass.exe not found in '$Preferred'."
    }

    # 2. Scoop
    if (Get-Command scoop -ErrorAction SilentlyContinue) {
        $p = "$(scoop prefix keepass 2>$null | Select-Object -First 1)".Trim()
        if ($p -and (Test-Path (Join-Path $p 'KeePass.exe'))) {
            Write-Host 'KeePass found via Scoop.' -ForegroundColor DarkGray
            return $p
        }
    }

    # 3. Search
    Write-Host 'KeePass not installed via Scoop, searching ...' -ForegroundColor DarkGray
    $found = foreach ($root in $SearchRoots) { Get-FilesRecursive -Root $root -Filter 'KeePass.exe' }
    $dirs = @($found | ForEach-Object DirectoryName | Sort-Object -Unique)

    switch ($dirs.Count) {
        0 { return $null }
        1 { return $dirs[0] }
        default {
            $list = ($dirs | ForEach-Object { "  $_" }) -join "`n"
            throw "Multiple KeePass installations found, specify one with -KeePassDir:`n$list"
        }
    }
}

# --- Resolve Remote Desktop Manager folders ----------------------------------
function Find-RdmDirs {
    param([string[]]$Preferred, [string[]]$SearchRoots)

    $dirs = @{}   # hashtable keys are case-insensitive
    $add = {
        param($d)
        if ($d -and (Test-Path -LiteralPath $d -PathType Container)) {
            $dirs[(Resolve-Path -LiteralPath $d).Path.TrimEnd('\')] = $true
        }
    }

    # 1. Explicit
    $Preferred | Where-Object { $_ } | ForEach-Object { & $add $_ }

    # 2. Running RDM process (portable installs anywhere)
    Get-Process -Name 'RemoteDesktopManager*' -ErrorAction SilentlyContinue |
    Where-Object Path | ForEach-Object { & $add (Split-Path $_.Path) }

    # 3. Installed RDM (uninstall registry)
    @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    ) | ForEach-Object {
        Get-ItemProperty $_ -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -like 'Remote Desktop Manager*' -and $_.InstallLocation } |
        ForEach-Object { & $add $_.InstallLocation }
    }

    # 4. PATH and default install location
    Get-Command 'RemoteDesktopManager*.exe' -ErrorAction SilentlyContinue |
    ForEach-Object { & $add (Split-Path $_.Source) }
    @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ } |
    ForEach-Object { & $add (Join-Path $_ 'Devolutions') }

    # 5. Portable RDM in custom folders below the search roots (e.g. ...\drdm)
    foreach ($root in $SearchRoots) {
        Get-FilesRecursive -Root $root -Filter 'RemoteDesktopManager*.exe' |
        ForEach-Object { & $add $_.DirectoryName }
    }

    return @($dirs.Keys)
}

# --- Remove previously installed items ---------------------------------------
function Remove-PreviousInstall {
    param([string]$PluginRoot, $Marker)

    foreach ($item in @($Marker.Items)) {
        if (-not $item) { continue }
        $p = Join-Path $PluginRoot $item
        if (Test-Path -LiteralPath $p) {
            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    # Legacy subfolder layout
    $legacy = Join-Path $PluginRoot $LegacyDir
    if (Test-Path -LiteralPath $legacy) { Remove-Item -LiteralPath $legacy -Recurse -Force }
}

# --- Main --------------------------------------------------------------------
$SourceDir = @($SourceDir | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) })

$KeePassDir = Resolve-KeePassDir -Preferred $KeePassDir -SearchRoots $SourceDir
if (-not $KeePassDir) { throw 'KeePass.exe not found. Install it via Scoop or specify -KeePassDir.' }

$pluginRoot = Join-Path $KeePassDir 'Plugins'
$markerFile = Join-Path $pluginRoot $MarkerName
$marker = if (Test-Path $markerFile) { Get-Content $markerFile -Raw | ConvertFrom-Json }
$installed = $marker.Version

Write-Host "KeePass : $KeePassDir" -ForegroundColor Cyan
Write-Host "Plugins : $pluginRoot" -ForegroundColor Cyan
Write-Host "Current : $(if ($installed) { $installed } else { '-' })" -ForegroundColor Cyan

if (Get-Process KeePass -ErrorAction SilentlyContinue) { throw 'KeePass is running. Please close it first.' }

# --- Uninstall ---------------------------------------------------------------
if ($Uninstall) {
    if ($PSCmdlet.ShouldProcess($pluginRoot, 'Uninstall Devolutions plugin')) {
        Remove-PreviousInstall -PluginRoot $pluginRoot -Marker $marker
        Remove-Item $markerFile -Force -ErrorAction SilentlyContinue
        Write-Host 'Devolutions plugin removed.' -ForegroundColor Green
    }
    return
}

# --- Find ZIP ----------------------------------------------------------------
Write-Host 'Looking for Remote Desktop Manager installations ...' -ForegroundColor DarkGray
$rdmDirs = Find-RdmDirs -Preferred $RdmDir -SearchRoots $SourceDir
if ($rdmDirs) {
    Write-Host 'Remote Desktop Manager found in:' -ForegroundColor Cyan
    $rdmDirs | ForEach-Object { Write-Host "  $_" }
}
else {
    Write-Host 'No Remote Desktop Manager installation found, searching roots only.' -ForegroundColor Yellow
}

# RDM folders first; skip those already covered by a search root
$roots = @($rdmDirs | Where-Object { -not (Test-IsUnder -Path "$_\" -Roots $SourceDir) }) + $SourceDir

$zipFiles = foreach ($root in $roots) {
    Write-Host "Searching $root ..." -ForegroundColor DarkGray
    Get-FilesRecursive -Root $root -Filter $Pattern
}

$candidates = $zipFiles |
Sort-Object FullName -Unique |
ForEach-Object {
    $v = $null
    if ($_.Name -match '^Devolutions\.KeePassPlugin\.(?<v>\d+(\.\d+){1,3})\.zip$') { $v = [version]$Matches.v }
    [PSCustomObject]@{ Version = $v; LastWriteTime = $_.LastWriteTime; File = $_ }
} |
Sort-Object @{ e = { $_.Version }; Descending = $true }, @{ e = { $_.LastWriteTime }; Descending = $true }

if (-not $candidates) { throw "No '$Pattern' found in: $($roots -join ', ')" }

Write-Host "`nZIP files found:" -ForegroundColor Cyan
$candidates | Select-Object Version, LastWriteTime, @{ n = 'Path'; e = { $_.File.FullName } } |
Format-Table -AutoSize

$zip = $candidates | Select-Object -First 1
$newVersion = if ($zip.Version) { $zip.Version.ToString() } else { $zip.File.Name }

Write-Host "Source  : $($zip.File.FullName)" -ForegroundColor Cyan
Write-Host "New     : $newVersion" -ForegroundColor Cyan

# --- Already up to date? -----------------------------------------------------
if ($installed -eq $newVersion -and -not $Force) {
    Write-Host "Version $newVersion is already installed. (Use -Force to reinstall)" -ForegroundColor Green
    return
}

# --- Extract & install flat into Plugins\ ------------------------------------
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('devo-kp-' + (New-Guid).Guid)
try {
    Expand-Archive -LiteralPath $zip.File.FullName -DestinationPath $tmp -Force

    $mainDll = Get-ChildItem $tmp -Recurse -Filter 'DevolutionsKeePassPlugin.dll' | Select-Object -First 1
    if (-not $mainDll) { throw 'DevolutionsKeePassPlugin.dll not found in ZIP.' }
    $payload = $mainDll.DirectoryName

    if ($PSCmdlet.ShouldProcess($pluginRoot, "Install Devolutions plugin $newVersion")) {
        New-Item -ItemType Directory -Path $pluginRoot -Force | Out-Null

        Remove-PreviousInstall -PluginRoot $pluginRoot -Marker $marker

        # Top-level items of the payload (files directly, subfolders as a whole)
        $items = Get-ChildItem -LiteralPath $payload
        $items | Copy-Item -Destination $pluginRoot -Recurse -Force

        $items | ForEach-Object { Join-Path $pluginRoot $_.Name } |
        Get-ChildItem -Recurse -File -ErrorAction SilentlyContinue |
        Unblock-File

        [PSCustomObject]@{
            Version     = $newVersion
            Source      = $zip.File.FullName
            InstalledAt = (Get-Date).ToString('s')
            Items       = @($items.Name)
        } | ConvertTo-Json | Set-Content $markerFile -Encoding utf8

        Write-Host "Installed: $(if ($installed) { $installed } else { '-' }) -> $newVersion" -ForegroundColor Green
        $items | Where-Object Extension -eq '.dll' |
        Select-Object Name, @{ n = 'Version'; e = { $_.VersionInfo.ProductVersion } } |
        Format-Table -AutoSize
    }
}
finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

# --- Clear PLGX cache so KeePass recompiles cleanly --------------------------
$cache = Join-Path $env:LOCALAPPDATA 'KeePass\PluginCache'
if (Test-Path $cache) { Remove-Item $cache -Recurse -Force -ErrorAction SilentlyContinue }
