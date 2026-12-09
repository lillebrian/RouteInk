<#
  route-stats.ps1: counts the herb spawn points along every route in RouteInk and writes the numbers into Routes.lua,
  so RouteInk can work out "per hour" in the game (/ri stats <name>, /ri top).

  For each route: its length in yards and, per herb, how many GatherMate2 spawn points lie at most
  -Radius yards from the line, and how far you go out and back in all to pick them.
  Spawn points: GatherMate2_Data (Forever) + your own finds (SavedVariables), duplicates removed.

  Run automatically by image-to-route.ps1. By hand:
    .\route-stats.ps1                     (all routes, 50 yards)
    .\route-stats.ps1 -Radius 70
#>
param(
  [string] $WoW = 'D:\World of Warcraft\_forever_',
  [double] $Radius = 50
)
$ErrorActionPreference = 'Stop'
$rtFile = Join-Path $WoW 'Interface\AddOns\RouteInk\Routes.lua'
if (-not (Test-Path $rtFile)) { throw "Not found: $rtFile" }

Import-Module (Join-Path $PSScriptRoot 'lib\RouteInk.Tools.psm1') -Force

Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
public static class RStat {
  // distance (yards) from each spawn point to the line; all in yards
  public static double[] Dist(double[] lx, double[] ly, bool closed, List<double[]> nodes, double W, double H) {
    int n = lx.Length, segs = closed ? n : n - 1;
    var d = new double[nodes.Count];
    for (int k = 0; k < nodes.Count; k++) {
      double px = nodes[k][0] * W, py = nodes[k][1] * H, best = double.MaxValue;
      for (int i = 0; i < segs; i++) {
        double ax = lx[i], ay = ly[i], bx = lx[(i + 1) % n], by = ly[(i + 1) % n];
        double vx = bx - ax, vy = by - ay, len2 = vx * vx + vy * vy;
        double t = len2 > 0 ? ((px - ax) * vx + (py - ay) * vy) / len2 : 0;
        if (t < 0) t = 0; else if (t > 1) t = 1;
        double ex = ax + t * vx - px, ey = ay + t * vy - py, dd = ex * ex + ey * ey;
        if (dd < best) best = dd;
      }
      d[k] = Math.Sqrt(best);
    }
    return d;
  }
}
"@

$all = Get-SpawnPoints -WoW $WoW

$inv = [Globalization.CultureInfo]::InvariantCulture
$lines = @(Get-Content $rtFile)
$routeLines = @($lines | Where-Object { $_.StartsWith('R["') })
$stats = New-Object System.Collections.Generic.List[string]
foreach ($l in $routeLines) {
  $m = [regex]::Match($l, '^R\["(.*?)"\] = \{ map = (\d+), closed = (true|false)')
  $lm = [regex]::Match($l, 'line = \{([^}]*)\}')
  if (-not $m.Success -or -not $lm.Success) { continue }
  $name = $m.Groups[1].Value; $map = [int]$m.Groups[2].Value; $closed = $m.Groups[3].Value -eq 'true'
  if (-not (Test-ZoneSize $map)) { "  {0}: map {1} has no known size, skipped" -f $name, $map; continue }
  $W, $H = Get-ZoneSize $map
  $nums = [double[]]($lm.Groups[1].Value -split ',' | ForEach-Object { [double]::Parse($_, $inv) })
  $lx = New-Object double[] ($nums.Count / 2); $ly = New-Object double[] ($nums.Count / 2)
  for ($i = 0; $i -lt $lx.Count; $i++) { $lx[$i] = $nums[2 * $i] * $W; $ly[$i] = $nums[2 * $i + 1] * $H }
  $len = 0.0; $segs = if ($closed) { $lx.Count } else { $lx.Count - 1 }
  for ($i = 0; $i -lt $segs; $i++) { $j = ($i + 1) % $lx.Count; $len += [math]::Sqrt(($lx[$j] - $lx[$i]) * ($lx[$j] - $lx[$i]) + ($ly[$j] - $ly[$i]) * ($ly[$j] - $ly[$i])) }
  $nodes = $all[$map]
  $cnt = @{}; $det = @{}
  if ($nodes) {
    $d = [RStat]::Dist($lx, $ly, $closed, $nodes, $W, $H)
    for ($k = 0; $k -lt $nodes.Count; $k++) { if ($d[$k] -le $Radius) { $id = [int]$nodes[$k][2]
      $cnt[$id] = 1 + [int]$cnt[$id]; $det[$id] = [double]$det[$id] + 2 * [math]::Max(0, $d[$k] - 5) } }
  }
  $herbs = ($cnt.Keys | Sort-Object { -$cnt[$_] } | ForEach-Object { "[{0}] = {{{1}, {2}}}" -f $_, $cnt[$_], [int]$det[$_] }) -join ', '
  $total = 0; foreach ($v in $cnt.Values) { $total += $v }
  $stats.Add(('S["{0}"] = {{ yd = {1}, r = {2}, herbs = {{ {3} }} }}' -f $name, [int]$len, [int]$Radius, $herbs))
  "  {0,-28} {1,6} yd  {2,4} spawn points within {3} yd" -f $name, [int]$len, $total, [int]$Radius
}

$head = @('-- Written by image-to-route.ps1 and route-stats.ps1: one route per line. Do not edit by hand, run the scripts again.',
          'RouteInkRoutes = RouteInkRoutes or {}', 'local R = RouteInkRoutes',
          'RouteInkStats = RouteInkStats or {}', 'local S = RouteInkStats')
Set-Content -Path $rtFile -Value ($head + $routeLines + $stats) -Encoding ascii
"Numbers for {0} routes written into Routes.lua. In the game: /reload, then /ri stats <name> or /ri top" -f $stats.Count
