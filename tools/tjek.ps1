<#
  tjek.ps1: tjekker addon'en uden for spillet, foer du starter WoW.
    1. luac -p paa alle Lua-filer: syntaksfejl
    2. tools\test\run.lua: indlaeser addon'en med en WoW-attrap og klikker alt igennem (nil-kald, stavefejl)
  Kraever Lua 5.1 (LuaBinaries), som standard i C:\Users\Admin\.local\lua-5.1.5.

    .\tools\tjek.ps1
#>
param([string] $Lua = "$env:USERPROFILE\.local\lua-5.1.5")
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$luac = Join-Path $Lua 'luac5.1.exe'
$lua  = Join-Path $Lua 'lua5.1.exe'
if (-not (Test-Path $luac)) { throw "Lua 5.1 findes ikke i $Lua (hent LuaBinaries 5.1.5 Win64, eller brug -Lua)." }

$bad = 0
$files = @(Get-ChildItem $root -Filter *.lua) + @(Get-ChildItem (Join-Path $root 'tools\test') -Filter *.lua)
foreach ($f in $files) {
  & $luac -p $f.FullName
  if ($LASTEXITCODE -ne 0) { $bad++ }
}
if ($bad) { Write-Host "$bad fil(er) med syntaksfejl." -ForegroundColor Red; exit 1 }
Write-Host "Syntaks: $($files.Count) filer OK"

Push-Location $root
try {
  & $lua tools/test/run.lua ./
  if ($LASTEXITCODE -ne 0) { Write-Host "Testen fejlede." -ForegroundColor Red; exit 1 }
} finally { Pop-Location }
