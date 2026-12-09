<#
  Tests tools\lib\RouteInk.Tools.psm1 on small made-up GatherMate2 files (no game needed). Run by tools\check.ps1.
#>
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\lib\RouteInk.Tools.psm1') -Force

$checks = 0
function Ok($cond, [string] $what) { $script:checks++; if (-not $cond) { throw "check failed: $what" } }

$dir = Join-Path ([IO.Path]::GetTempPath()) ('routeink-tools-test-' + [guid]::NewGuid())
New-Item -ItemType Directory $dir | Out-Null
try {
  # the data addon: indented; one spot listed twice, one coordinate divisible by 100 and its twin that isn't
  $data = Join-Path $dir 'HerbalismData.lua'
  Set-Content $data -Encoding ascii -Value @(
    'GatherMateData2HerbDB = {',
    "`t[1434] = {", "`t`t[99999999999] = 422,", "`t},",
    "`t[1435] = {",
    "`t`t[920286000] = 414,", "`t`t[980329000] = 422,", "`t`t[980329000] = 422,",
    "`t`t[1010364000] = 422,", "`t`t[1010364012] = 422,",
    "`t},",
    '}',
    'GatherMateData2MineDB = {', "`t[1435] = {", "`t`t[500050000] = 1234,", "`t},", '}')
  # your own finds (SavedVariables): not indented, so a zone ends with "}," at the start of a line
  $sv = Join-Path $dir 'GatherMate2.lua'
  Set-Content $sv -Encoding ascii -Value @(
    'GatherMate2HerbDB = {',
    '[1443] = {', '[4930394000] = 411,', '},',
    '[1435] = {', '[980329000] = 422,', '[3000300000] = 421,', '},',
    '}')

  $one = Get-SpawnPoints -Files @($data) -MapID 1435
  Ok ($one.Count -eq 3) "a spot listed twice, or as 1010364000 and 1010364012, counts once (got $($one.Count))"
  Ok ($one[1][0] -eq 0.0980 -and $one[1][1] -eq 0.3290 -and $one[1][2] -eq 422) "coordinates and herb id"
  Ok ((Get-SpawnPoints -Files @($data) -MapID 1434).Count -eq 1) "a long coordinate stays on its own map"
  Ok ((Get-SpawnPoints -Files @($sv) -MapID 1435).Count -eq 2) "your own finds after the first zone are read"
  $both = Get-SpawnPoints -Files @($data, $sv) -MapID 1435
  Ok ($both.Count -eq 4) "the same spot in both files counts once (got $($both.Count))"
  Ok ((Get-SpawnPoints -Files @($data) -MapID 1435 -Kind ore).Count -eq 1) "ore is read from its own table"
  Ok ((Get-SpawnPoints -Files @($data) -MapID 9999).Count -eq 0) "a map without spawn points: an empty list"
  $all = Get-SpawnPoints -Files @($data, $sv)
  Ok ($all.Keys.Count -eq 3) "all maps at once"

  $w, $h = Get-ZoneSize 1435
  Ok ($w -eq 2293.75 -and $h -eq 1529.17) "zone size as two values"
  Ok ((Test-ZoneSize 1435) -and -not (Test-ZoneSize 9999)) "Test-ZoneSize"
  $threw = $false; try { Get-ZoneSize 9999 | Out-Null } catch { $threw = $true }
  Ok $threw "an unknown zone size is an error"
  Ok ((Get-ZoneName 1435) -eq 'Swamp of Sorrows' -and (Get-ZoneName 9999) -eq 'map 9999') "zone names"

  $herbs = Get-Herbs
  Ok ($herbs[422].Name -eq 'Blindweed' -and $herbs[422].Skill -eq 235 -and $herbs[422].Item -eq 8839) "herbs from Herbs.lua"
  Ok ($herbs[415].Name -eq "Khadgar's Whisker" -and $null -eq $herbs[4401].Skill) "names with ' and herbs without a skill"
} finally { Remove-Item $dir -Recurse -Force }

"tools: ALL OK ($checks checks)"
