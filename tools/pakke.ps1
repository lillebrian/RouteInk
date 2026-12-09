<#
  pakke.ps1: bygger dist\RouteInk-<version>.zip lokalt, klar til at uploade (CurseForge, Wago, GitHub).
  Samme indhold som BigWigs-packageren laver i .github\workflows\release.yml: kun toc'en og de filer,
  den naevner, med @project-version@ skiftet ud med versionen.

  Versionen kommer fra seneste git-tag (v1.2.0 -> 1.2.0). Uden tag paa HEAD faar den git describe's
  form, fx 1.2.0-3-gabc1234, saa en testpakke aldrig kan forveksles med en udgivelse.

    .\tools\pakke.ps1
    .\tools\pakke.ps1 -Version 1.2.0-beta1
#>
param([string] $Version = "")
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
$name = 'RouteInk'
$toc  = Join-Path $root "$name.toc"

if (-not $Version) {
  $Version = (git -C $root describe --tags --always --dirty 2>$null)
  if (-not $Version) { throw "Ingen version: lav et tag (git tag v1.0.0) eller brug -Version." }
  $Version = $Version -replace '^v', ''
}

# filerne toc'en indlaeser (alt der ikke er tomt eller starter med #)
$files = @(Get-Content $toc | Where-Object { $_ -match '\S' -and $_ -notmatch '^\s*#' } | ForEach-Object { $_.Trim() })

$dist  = Join-Path $root 'dist'
$stage = Join-Path $dist "stage\$name"
if (Test-Path (Join-Path $dist 'stage')) { Remove-Item (Join-Path $dist 'stage') -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null

$utf8 = New-Object System.Text.UTF8Encoding($false)
$extra = @(if (Test-Path (Join-Path $root "Bindings.xml")) { "Bindings.xml" })   # WoW indlaeser den selv
foreach ($f in @("$name.toc") + $files + $extra) {
  $from = Join-Path $root $f
  if (-not (Test-Path $from)) { throw "toc'en naevner $f, men filen findes ikke." }
  $to = Join-Path $stage $f
  New-Item -ItemType Directory -Force (Split-Path $to -Parent) | Out-Null
  $text = [IO.File]::ReadAllText($from)
  [IO.File]::WriteAllText($to, $text.Replace('@project-version@', $Version), $utf8)
}
Copy-Item (Join-Path $root 'CHANGELOG.md') $stage

$zip = Join-Path $dist "$name-$Version.zip"
if (Test-Path $zip) { Remove-Item $zip }
# selv i stedet for Compress-Archive, som i PowerShell 5.1 skriver stierne med \ (ikke alle udpakkere forstaar det)
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
try {
  foreach ($file in Get-ChildItem $stage -Recurse -File) {
    $entry = "$name/" + $file.FullName.Substring($stage.Length + 1).Replace('\', '/')
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $entry)
  }
} finally { $archive.Dispose() }
Remove-Item (Join-Path $dist 'stage') -Recurse -Force
Write-Host "Lavet: $zip"
