# Packs .\mod into achievement_ui_tracker.kpf (a zip with forward-slash paths, like the game's own KPFs).
# Pass -Install to also copy it into the game's mods folder.
param([switch]$Install)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$src = Join-Path $PSScriptRoot 'mod'
$out = Join-Path $PSScriptRoot 'achievement_ui_tracker.kpf'
if (Test-Path $out) { Remove-Item $out }

$zip = [IO.Compression.ZipFile]::Open($out, 'Create')
try {
    Get-ChildItem $src -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($src.Length + 1).Replace('\', '/')
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel) | Out-Null
    }
} finally { $zip.Dispose() }
Write-Host "Built $out"

if ($Install) {
    $game = 'C:\Program Files (x86)\Steam\steamapps\common\Thief The Dark Project Remastered'
    Copy-Item $out (Join-Path $game 'mods\achievement_ui_tracker.kpf') -Force
    Write-Host "Installed to $game\mods"
}
