# Builds the release zip from the committed files (git archive, nothing uncommitted):
#   LightroomPresetProof.lrdevplugin\   the plug-in folder
#   README.md, README.fr.md, LICENSE     for people who download the zip without visiting GitHub
# Usage, from the repository root (PowerShell 7):
#   pwsh tools\make-release.ps1 -OutDir <folder>
param(
    [Parameter(Mandatory)] [string] $OutDir,
    [string] $Ref = 'HEAD'
)
$ErrorActionPreference = 'Stop'
$root = git rev-parse --show-toplevel
$version = (Select-String -Path "$root\plugin\LightroomPresetProof.lrdevplugin\About.lua" -Pattern "VERSION = '([^']+)'").Matches[0].Groups[1].Value
$stage = Join-Path ([IO.Path]::GetTempPath()) "lpp-release-$version"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage, $OutDir | Out-Null

$tar = Join-Path $stage 'src.tar'
git -C $root archive --format=tar -o $tar $Ref plugin/LightroomPresetProof.lrdevplugin README.md README.fr.md LICENSE
tar -xf $tar -C $stage
Remove-Item $tar
Move-Item "$stage\plugin\LightroomPresetProof.lrdevplugin" "$stage\LightroomPresetProof.lrdevplugin"
Remove-Item "$stage\plugin"

$zip = Join-Path (Resolve-Path $OutDir) "LightroomPresetProof-$version.zip"
if (Test-Path $zip) { Remove-Item $zip }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip, [IO.Compression.CompressionLevel]::Optimal, $false)
Remove-Item $stage -Recurse -Force
$z = [IO.Compression.ZipFile]::OpenRead($zip)
"$zip : $($z.Entries.Count) entries, $((Get-Item $zip).Length) bytes"
$z.Entries | Where-Object { $_.FullName -notmatch '/.+/' -and $_.FullName -notmatch '\.lua$' } | ForEach-Object FullName
$z.Dispose()
