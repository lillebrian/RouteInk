<#
  sweep-alle.ps1: koerer sweep.ps1 -Apply paa alle "Opt"-ruterne (dem billede-til-rute.ps1 -Optimize har lagt).
  En rute skiftes kun ud, naar sweepet finder en med flere urter i timen, eller den nuvaerende gaar over vand/bjerg.
#>
param([string] $WoW = 'D:\World of Warcraft\_forever_')
$routes = @(
  @{ Map = 1435; Herb = 'Blindweed' },
  @{ Map = 1423; Herb = 'Plaguebloom' },
  @{ Map = 1452; Herb = 'Icecap' },
  @{ Map = 1452; Herb = 'Mountain Silversage' },
  @{ Map = 1447; Herb = 'Dreamfoil' },
  @{ Map = 1448; Herb = 'Gromsblood' },
  @{ Map = 1425; Herb = 'Sungrass' },
  @{ Map = 1434; Herb = "Khadgar's Whisker" },
  @{ Map = 1446; Herb = 'Firebloom' }
)
foreach ($r in $routes) {
  "=== {0} Opt ===" -f $r.Herb
  & (Join-Path $PSScriptRoot 'sweep.ps1') -MapID $r.Map -Herb $r.Herb -Name ($r.Herb + ' Opt') -WoW $WoW -Apply `
    -Radius 0.02, 0.025, 0.03, 0.035 -Far 2, 3 -LandFar 0, 1, 1.25 -Penalty 3, 6 -Smooth 2 -Keep 0.5 2>&1 |
    Where-Object { "$_" -match '^Nu:|^Bedste|^Skrevet|^Ingen|^\s+\d+\s' } | Select-Object -First 6
}
