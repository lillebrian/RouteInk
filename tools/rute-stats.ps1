<#
  rute-stats.ps1: taeller urte-fundsteder langs hver rute i RouteInk og skriver tallene ind i Routes.lua,
  saa RouteInk kan regne "pr. time" ud i spillet (/ri stats <navn>, /ri top).

  For hver rute: rutens laengde i yards og, pr. urt, hvor mange GatherMate2-fundsteder der ligger hoejst
  -Radius yards fra linjen, og hvor langt man i alt skal ud og tilbage for at hente dem.
  Fundsteder: GatherMate2_Data (Forever) + dine egne fund (SavedVariables), dubletter fjernet.

  Koeres automatisk af billede-til-rute.ps1. Selv:
    .\rute-stats.ps1                      (alle ruter, 50 yards)
    .\rute-stats.ps1 -Radius 70
#>
param(
  [string] $WoW = 'D:\World of Warcraft\_forever_',
  [double] $Radius = 50
)
$ErrorActionPreference = 'Stop'
$rtFile = Join-Path $WoW 'Interface\AddOns\RouteInk\Routes.lua'
if (-not (Test-Path $rtFile)) { throw "Fandt ikke $rtFile" }

# Classic-zoners stoerrelse i yards (bredde, hoejde), efter uiMapID
$size = @{1411=@(5287.5,3525);1412=@(5137.5,3425);1413=@(10133.3,6756.25);1416=@(2800,1866.67);1417=@(3600,2400);1418=@(2487.5,1658.33);1419=@(3350,2233.33);1420=@(4518.75,3012.5);1421=@(4200,2800);1422=@(4300,2866.67);1423=@(4031.25,2687.5);1424=@(3200,2133.33);1425=@(3850,2566.67);1426=@(4925,3283.33);1427=@(2231.25,1487.5);1428=@(3152.08,2102.08);1429=@(3470.83,2314.58);1430=@(2500,1666.67);1431=@(2700,1800);1432=@(2758.33,1839.58);1433=@(2170.83,1447.92);1434=@(6381.25,4254.17);1435=@(2293.75,1529.17);1436=@(3500,2333.33);1437=@(4135.42,2756.25);1438=@(5091.67,3393.75);1439=@(6550,4366.67);1440=@(5766.67,3843.75);1441=@(4400,2933.33);1442=@(4883.33,3256.25);1443=@(4495.83,2997.92);1444=@(6950,4633.33);1445=@(5250,3500);1446=@(6900,4600);1447=@(5070.83,3381.25);1448=@(5750,3833.33);1449=@(3700,2466.67);1450=@(2308.33,1539.58);1451=@(3483.33,2322.92);1452=@(7100,4733.33)}

Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;
public static class RStat {
  // alle urte-fundsteder pr. kort: map -> liste af { x, y, nodeID } (zonekoordinater 0..1)
  public static Dictionary<int, List<double[]>> Load(string[] files) {
    var res = new Dictionary<int, List<double[]>>();
    var seen = new HashSet<long>();
    var dbRe = new Regex(@"^\w*HerbDB = \{");
    var mapRe = new Regex(@"^\s*\[(\d+)\] = \{");
    var nodeRe = new Regex(@"\[(\d+)\] = (\d+),");
    foreach (var f in files) {
      if (!File.Exists(f)) continue;
      bool inDb = false; int map = -1;
      foreach (var l in File.ReadLines(f)) {
        if (!inDb) { if (dbRe.IsMatch(l)) inDb = true; continue; }
        if (l.StartsWith("}")) { inDb = false; map = -1; continue; }
        var m = mapRe.Match(l);
        if (m.Success) { map = int.Parse(m.Groups[1].Value); continue; }
        if (map < 0) continue;
        if (Regex.IsMatch(l, @"^\s*\},?\s*$")) { map = -1; continue; }
        var n = nodeRe.Match(l);
        if (!n.Success) continue;
        long c = long.Parse(n.Groups[1].Value);
        if (!seen.Add((long)map * 100000000L + c / 100)) continue;
        List<double[]> list;
        if (!res.TryGetValue(map, out list)) { list = new List<double[]>(); res[map] = list; }
        list.Add(new double[] { Math.Floor(c / 1e6) / 1e4, Math.Floor((c % 1000000) / 100.0) / 1e4, double.Parse(n.Groups[2].Value) });
      }
    }
    return res;
  }
  // afstand (yards) fra hvert fundsted til linjen; alt i yards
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

$files = @((Join-Path $WoW 'Interface\AddOns\GatherMate2_Data\Forever\HerbalismData.lua'))
$files += @(Get-ChildItem (Join-Path $WoW 'WTF\Account\*\SavedVariables\GatherMate2.lua') -ErrorAction SilentlyContinue | ForEach-Object FullName)
$all = [RStat]::Load([string[]]$files)

$inv = [Globalization.CultureInfo]::InvariantCulture
$lines = @(Get-Content $rtFile)
$routeLines = @($lines | Where-Object { $_.StartsWith('R["') })
$stats = New-Object System.Collections.Generic.List[string]
foreach ($l in $routeLines) {
  $m = [regex]::Match($l, '^R\["(.*?)"\] = \{ map = (\d+), closed = (true|false)')
  $lm = [regex]::Match($l, 'line = \{([^}]*)\}')
  if (-not $m.Success -or -not $lm.Success) { continue }
  $name = $m.Groups[1].Value; $map = [int]$m.Groups[2].Value; $closed = $m.Groups[3].Value -eq 'true'
  if (-not $size.ContainsKey($map)) { "  {0}: kort {1} har ingen kendt stoerrelse, springes over" -f $name, $map; continue }
  $W = $size[$map][0]; $H = $size[$map][1]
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
  "  {0,-28} {1,6} yd  {2,4} fundsteder inden for {3} yd" -f $name, [int]$len, $total, [int]$Radius
}

$head = @('-- Written by billede-til-rute.ps1 and rute-stats.ps1: one route per line. Do not edit by hand, run the scripts again.',
          'RouteInkRoutes = RouteInkRoutes or {}', 'local R = RouteInkRoutes',
          'RouteInkStats = RouteInkStats or {}', 'local S = RouteInkStats')
Set-Content -Path $rtFile -Value ($head + $routeLines + $stats) -Encoding ascii
"Tal for {0} ruter skrevet i Routes.lua. I spillet: /reload, derefter /ri stats <navn> eller /ri top" -f $stats.Count
