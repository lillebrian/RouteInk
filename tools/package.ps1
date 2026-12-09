<#
  package.ps1: builds dist\RouteInk-<version>.zip locally, ready to upload (CurseForge, Wago, GitHub).
  The same content the BigWigs packager makes in .github\workflows\release.yml: only the toc and the files
  it lists, with @project-version@ replaced by the version.

  The version comes from the latest git tag (v1.2.0 -> 1.2.0). Without a tag on HEAD it gets git describe's
  form, e.g. 1.2.0-3-gabc1234, so a test package can never be mistaken for a release.

    .\tools\package.ps1
    .\tools\package.ps1 -Version 1.2.0-beta1
#>
param([string] $Version = "")
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
$name = 'RouteInk'
$toc  = Join-Path $root "$name.toc"

if (-not $Version) {
  $Version = (git -C $root describe --tags --always --dirty 2>$null)
  if (-not $Version) { throw "No version: make a tag (git tag v1.0.0) or pass -Version." }
  $Version = $Version -replace '^v', ''
}

# the files the toc loads (every line that is not empty and does not start with #)
$files = @(Get-Content $toc | Where-Object { $_ -match '\S' -and $_ -notmatch '^\s*#' } | ForEach-Object { $_.Trim() })

$dist  = Join-Path $root 'dist'
$stage = Join-Path $dist "stage\$name"
if (Test-Path (Join-Path $dist 'stage')) { Remove-Item (Join-Path $dist 'stage') -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null

$utf8 = New-Object System.Text.UTF8Encoding($false)
$extra = @(if (Test-Path (Join-Path $root "Bindings.xml")) { "Bindings.xml" })   # WoW loads it by itself
foreach ($f in @("$name.toc") + $files + $extra) {
  $from = Join-Path $root $f
  if (-not (Test-Path $from)) { throw "The toc lists $f, but the file does not exist." }
  $to = Join-Path $stage $f
  New-Item -ItemType Directory -Force (Split-Path $to -Parent) | Out-Null
  $text = [IO.File]::ReadAllText($from)
  [IO.File]::WriteAllText($to, $text.Replace('@project-version@', $Version), $utf8)
}
Copy-Item (Join-Path $root 'CHANGELOG.md') $stage

$zip = Join-Path $dist "$name-$Version.zip"
if (Test-Path $zip) { Remove-Item $zip }
# by hand instead of Compress-Archive, which in PowerShell 5.1 writes paths with \ (not every unzipper reads those)
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
try {
  foreach ($file in Get-ChildItem $stage -Recurse -File) {
    $entry = "$name/" + $file.FullName.Substring($stage.Length + 1).Replace('\', '/')
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $entry)
  }
} finally { $archive.Dispose() }
Remove-Item (Join-Path $dist 'stage') -Recurse -Force
Write-Host "Built: $zip"
