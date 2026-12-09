<#
  check.ps1: checks the addon outside the game, before you start WoW.
    1. luac -p on every Lua file: syntax errors
    2. tools\test\run.lua: loads the addon against a WoW stand-in and clicks through everything (nil calls, typos)
  Needs Lua 5.1 (LuaBinaries), by default in %USERPROFILE%\.local\lua-5.1.5.

    .\tools\check.ps1
#>
param([string] $Lua = "$env:USERPROFILE\.local\lua-5.1.5")
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$luac = Join-Path $Lua 'luac5.1.exe'
$lua  = Join-Path $Lua 'lua5.1.exe'
if (-not (Test-Path $luac)) { throw "Lua 5.1 not found in $Lua (get LuaBinaries 5.1.5 Win64, or pass -Lua)." }

$bad = 0
$files = @(Get-ChildItem $root -Filter *.lua) + @(Get-ChildItem (Join-Path $root 'UI') -Filter *.lua) + @(Get-ChildItem (Join-Path $root 'tools\test') -Filter *.lua)
foreach ($f in $files) {
  & $luac -p $f.FullName
  if ($LASTEXITCODE -ne 0) { $bad++ }
}
if ($bad) { Write-Host "$bad file(s) with syntax errors." -ForegroundColor Red; exit 1 }
Write-Host "Syntax: $($files.Count) files OK"

Push-Location $root
try {
  & $lua tools/test/run.lua ./
  if ($LASTEXITCODE -ne 0) { Write-Host "The tests failed." -ForegroundColor Red; exit 1 }
  # each module test in a fresh Lua of its own
  foreach ($t in Get-ChildItem (Join-Path $root "tools/test") -Filter *_test.lua) {
    & $lua $t.FullName ./
    if ($LASTEXITCODE -ne 0) { Write-Host "$($t.Name) failed." -ForegroundColor Red; exit 1 }
  }
  foreach ($t in Get-ChildItem (Join-Path $root "tools/test") -Filter *_test.ps1) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $t.FullName
    if ($LASTEXITCODE -ne 0) { Write-Host "$($t.Name) failed." -ForegroundColor Red; exit 1 }
  }
} finally { Pop-Location }
