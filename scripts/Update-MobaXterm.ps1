#Requires -Version 7.0
<#
.SYNOPSIS
    Updates bucket/mobaxterm-portable.json to the current MobaXterm Portable release.
.DESCRIPTION
    Reads the MobaXterm home edition download page, finds the Portable ZIP link,
    downloads the ZIP, computes its SHA256 hash and writes version, url and hash
    into the manifest. Nothing is changed when the manifest already has this version.
    The manifest has no autoupdate block on purpose: the MobaXterm download URL
    contains a random path segment that Scoop cannot derive from the version.
.EXAMPLE
    pwsh -NoProfile -File .\scripts\Update-MobaXterm.ps1
.EXAMPLE
    pwsh -NoProfile -File .\scripts\Update-MobaXterm.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $ManifestPath = (Join-Path $PSScriptRoot '..\bucket\mobaxterm-portable.json')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$pageUrl = 'https://mobaxterm.mobatek.net/download-home-edition.html'
$linkPattern = 'href="(?<url>https://download\.mobatek\.net/[^"/]+/MobaXterm_Portable_v(?<version>\d+(?:\.\d+)+)\.zip)"'

$manifestFullPath = (Resolve-Path -LiteralPath $ManifestPath -ErrorAction Stop).Path

# 1. Find the Portable ZIP link on the download page.
$page = Invoke-WebRequest -Uri $pageUrl -UseBasicParsing
# The page lists the current and the previous Portable release. Take the highest version.
$candidates = @(
    [regex]::Matches($page.Content, $linkPattern) |
        ForEach-Object { [pscustomobject]@{ Url = $_.Groups['url'].Value; Version = [version]$_.Groups['version'].Value } } |
        Sort-Object Url -Unique
)
if ($candidates.Count -eq 0) {
    throw "No MobaXterm Portable ZIP link found on $pageUrl. The page layout may have changed."
}
$latest = $candidates | Sort-Object Version -Descending | Select-Object -First 1
$url = $latest.Url
$version = $latest.Version.ToString()

# 2. Compare with the current manifest.
$manifest = Get-Content -LiteralPath $manifestFullPath -Raw | ConvertFrom-Json
if ($manifest.version -eq $version -and $manifest.url -eq $url) {
    Write-Output "Manifest already at MobaXterm Portable $version."
    return
}

# 3. Download the ZIP and check that it is a ZIP archive of plausible size.
$tmpZip = Join-Path ([IO.Path]::GetTempPath()) "mobaxterm-portable-$version.zip"
try {
    Invoke-WebRequest -Uri $url -OutFile $tmpZip -UseBasicParsing
    $bytes = [IO.File]::ReadAllBytes($tmpZip)
    if ($bytes.Length -lt 1MB -or $bytes[0] -ne 0x50 -or $bytes[1] -ne 0x4B) {
        throw "Downloaded file is not a valid ZIP archive: $url"
    }
    $hash = (Get-FileHash -LiteralPath $tmpZip -Algorithm SHA256).Hash.ToLowerInvariant()
}
finally {
    Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue
}

# 4. Write the new values. Other fields stay as they are.
$manifest.version = $version
$manifest.url = $url
$manifest.hash = $hash

if ($PSCmdlet.ShouldProcess($manifestFullPath, "Update to MobaXterm Portable $version")) {
    $json = ($manifest | ConvertTo-Json -Depth 10) -replace "`r?`n", "`r`n"
    [IO.File]::WriteAllText($manifestFullPath, $json + "`r`n", (New-Object Text.UTF8Encoding($false)))
    Write-Output "Updated manifest to MobaXterm Portable $version (sha256 $hash)."
}
