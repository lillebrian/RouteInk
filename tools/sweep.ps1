<#
  sweep.ps1: tries image-to-route.ps1 -Optimize with many settings for one route and shows the best.

  Each route gets a score: herbs an hour at 60 % mount speed (the same model RouteInk uses in the game: 15 % of the
  spawn points active, 2 herbs a node, 6 s a node, 5 min respawn) for the herbs the route is made for, and how many
  yards of the route lie over "dry" land: more than 60 yards from any herb found in the zone, i.e. water or mountains.
  A route with more than -MaxDry such yards does not count.

    .\sweep.ps1 -MapID 1435 -Herb Blindweed -Name "Blindweed Opt"
    .\sweep.ps1 -MapID 1435 -Herb Blindweed -Name "Blindweed Opt" -Apply     (writes the best one into RouteInk)
#>
param(
  [Parameter(Mandatory)] [int] $MapID,
  [Parameter(Mandatory)] [string] $Herb,          # GatherMate2 names, separated by commas
  [string] $Name = "",
  [string] $WoW = 'D:\World of Warcraft\_forever_',
  [double] $MaxDry = 150,                          # at most this many yards over water or mountains
  [double[]] $Radius = @(0.015, 0.02, 0.025, 0.03),
  [double[]] $Far = @(1.5, 2, 3),
  [double[]] $LandFar = @(0, 1, 1.5, 2),
  [double[]] $Penalty = @(3, 6, 12),
  [int[]] $Smooth = @(1, 2),
  [double[]] $Keep = @(0.5, 0.6, 0.7),             # at least this share of the spawn points must be on the route
  [switch] $Apply
)
$ErrorActionPreference = 'Stop'
if (-not $Name) { $Name = ($Herb -split '\s*,\s*')[0] + ' Opt' }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("routeink-sweep-" + $MapID)
New-Item -ItemType Directory -Force $tmp | Out-Null
$size = @{1416=@(2800,1866.67);1417=@(3600,2400);1418=@(2487.5,1658.33);1419=@(3350,2233.33);1421=@(4200,2800);1422=@(4300,2866.67);1423=@(4031.25,2687.5);1424=@(3200,2133.33);1425=@(3850,2566.67);1426=@(4925,3283.33);1427=@(2231.25,1487.5);1428=@(3152.08,2102.08);1429=@(3470.83,2314.58);1431=@(2700,1800);1432=@(2758.33,1839.58);1433=@(2170.83,1447.92);1434=@(6381.25,4254.17);1435=@(2293.75,1529.17);1436=@(3500,2333.33);1437=@(4135.42,2756.25);1440=@(5766.67,3843.75);1441=@(4400,2933.33);1443=@(4495.83,2997.92);1444=@(6950,4633.33);1445=@(5250,3500);1446=@(6900,4600);1447=@(5070.83,3381.25);1448=@(5750,3833.33);1449=@(3700,2466.67);1451=@(3483.33,2322.92);1452=@(7100,4733.33)}
if (-not $size[$MapID]) { throw "Unknown size for map $MapID." }
$ZW = $size[$MapID][0]; $ZH = $size[$MapID][1]

Add-Type -TypeDefinition @'
using System; using System.Collections.Generic;
public static class Sweep {
  // line (zone coordinates, closed) -> { yards, target spawn points within 50 yd, their way out and back in all, yards over dry land }
  public static double[] Score(double[] lx, double[] ly, double[] tx, double[] ty, double[] ax, double[] ay, double W, double H) {
    int n = lx.Length; double len = 0, dry = 0;
    for (int i = 0; i < n; i++) { int j = (i + 1) % n; double dx = (lx[j]-lx[i])*W, dy = (ly[j]-ly[i])*H, d = Math.Sqrt(dx*dx+dy*dy);
      len += d; double mx = (lx[i]+lx[j])/2, my = (ly[i]+ly[j])/2, best = 1e18;
      for (int k = 0; k < ax.Length; k++) { double ex = (ax[k]-mx)*W, ey = (ay[k]-my)*H, e = ex*ex+ey*ey; if (e < best) best = e; }
      if (best > 60*60) dry += d; }
    int near = 0; double detour = 0;
    for (int k = 0; k < tx.Length; k++) { double best = 1e18;
      for (int i = 0; i < n; i++) { int j = (i + 1) % n;
        double x1 = lx[i]*W, y1 = ly[i]*H, x2 = lx[j]*W, y2 = ly[j]*H, px = tx[k]*W, py = ty[k]*H;
        double vx = x2-x1, vy = y2-y1, L = vx*vx+vy*vy, t = L > 0 ? ((px-x1)*vx+(py-y1)*vy)/L : 0; t = Math.Max(0, Math.Min(1, t));
        double qx = x1+t*vx-px, qy = y1+t*vy-py, e = qx*qx+qy*qy; if (e < best) best = e; }
      if (best <= 50*50) { near++; detour += 2*Math.Sqrt(best); } }
    return new double[] { len, near, detour, dry }; }
}
'@

# spawn points: of the herbs the route is made for, and of all herbs (land)
$gm = Join-Path $WoW 'Interface\AddOns\GatherMate2'
$const = Get-Content (Join-Path $gm 'Constants.lua') -Raw
$ids = @{}
foreach ($h in ($Herb -split '\s*,\s*')) { $m = [regex]::Match($const, '\["' + [regex]::Escape($h) + '"\]\s*=\s*(?:\{\s*id\s*=\s*)?(\d+)')
  if (-not $m.Success) { throw "GatherMate2 does not know '$h'." }; $ids[$m.Groups[1].Value] = 1 }
$files = @((Join-Path $WoW 'Interface\AddOns\GatherMate2_Data\Forever\HerbalismData.lua'))
$files += Get-ChildItem (Join-Path $WoW 'WTF\Account\*\SavedVariables\GatherMate2.lua') -ErrorAction SilentlyContinue | ForEach-Object FullName
$tx = New-Object System.Collections.Generic.List[double]; $ty = New-Object System.Collections.Generic.List[double]
$ax = New-Object System.Collections.Generic.List[double]; $ay = New-Object System.Collections.Generic.List[double]
$seen = @{}
foreach ($f in $files) { if (-not (Test-Path $f)) { continue }; $inDb = $false; $inZone = $false
  foreach ($l in [IO.File]::ReadLines($f)) {
    if ($l -match '^\w*HerbDB = \{') { $inDb = $true; continue }
    if ($inDb -and $l -match '^\}\s*$') { $inDb = $false; continue }
    if (-not $inDb) { continue }
    if ($l -match "^\s*\[$MapID\] = \{") { $inZone = $true; continue }
    if ($inZone -and $l -match '^\s*\},?\s*$') { $inZone = $false; continue }
    if ($inZone -and $l -match '\[(\d+)\] = (\d+),') { $c = [int64]$matches[1]; $id = $matches[2]
      $key = [math]::Floor($c / 100); if ($seen[$key]) { continue }; $seen[$key] = 1
      $x = [math]::Floor($c / 1e6) / 1e4; $y = [math]::Floor(($c % 1e6) / 100) / 1e4
      $ax.Add($x); $ay.Add($y); if ($ids[$id]) { $tx.Add($x); $ty.Add($y) } } } }
"{0}: {1} spawn points of {2}, {3} herb spawn points in all (land)" -f $Name, $tx.Count, $Herb, $ax.Count

function Score-Line([string]$file) {
  $txt = (Get-Content $file -Raw).Trim(); $pts = ($txt -split '\|', 2)[1] -split ';'
  $lx = New-Object double[] $pts.Count; $ly = New-Object double[] $pts.Count; $inv = [Globalization.CultureInfo]::InvariantCulture
  for ($i = 0; $i -lt $pts.Count; $i++) { $p = $pts[$i] -split ','; $lx[$i] = [double]::Parse($p[0], $inv); $ly[$i] = [double]::Parse($p[1], $inv) }
  $s = [Sweep]::Score($lx, $ly, $tx.ToArray(), $ty.ToArray(), $ax.ToArray(), $ay.ToArray(), $ZW, $ZH)
  # herbs an hour at 60 % mount speed, the way RouteInk counts
  $yd, $n, $det, $dry = $s; $picks = $n * 0.15
  $loop = $yd / 11.2 + $picks * (6 + $(if ($n -gt 0) { $det / $n } else { 0 }) / 11.2)
  $perHour = 3600 / [math]::Max($loop, 300)
  [pscustomobject]@{ yd = [int]$yd; near = [int]$n; dry = [int]$dry; lap = [math]::Round($loop / 60, 1); herbs = [int]($picks * $perHour * 2) }
}

# the route as it is now (if there is one), to compare with
$builder = Join-Path $PSScriptRoot 'image-to-route.ps1'
$rt = Join-Path $WoW 'Interface\AddOns\RouteInk\Routes.lua'
$cur = Select-String -Path $rt -Pattern ('^R\["' + [regex]::Escape($Name) + '"\]') -ErrorAction SilentlyContinue | Select-Object -First 1
if ($cur) { $m = [regex]::Match($cur.Line, 'line = \{([^}]*)\}'); $nums = $m.Groups[1].Value -split ','
  $pairs = for ($i = 0; $i + 1 -lt $nums.Count; $i += 2) { $nums[$i] + ',' + $nums[$i + 1] }
  Set-Content (Join-Path $tmp 'now-line.txt') ("$MapID|" + ($pairs -join ';')) -Encoding ascii
  $now = Score-Line (Join-Path $tmp 'now-line.txt')
  "Now:  {0} herbs/h, lap {1} min, {2} yd, {3} spawn points near, {4} yd over water/mountains" -f $now.herbs, $now.lap, $now.yd, $now.near, $now.dry }

$all = @(); $i = 0
$total = $Radius.Count * $Far.Count * $LandFar.Count * $Penalty.Count * $Smooth.Count * $Keep.Count
foreach ($r in $Radius) { foreach ($f in $Far) { foreach ($lf in $LandFar) { foreach ($p in $Penalty) { foreach ($s in $Smooth) { foreach ($k in $Keep) {
  $i++; $nm = "s$i"; $min = [int][math]::Ceiling($k * $tx.Count)
  & $builder -MapID $MapID -Herb $Herb -NoWrite -Out $tmp -Name $nm -Radius $r -Far $f -LandFar $lf -Penalty $p -Smooth $s -MinNodes $min -Pins 30 | Out-Null
  $sc = Score-Line (Join-Path $tmp "$nm-line.txt")
  $all += [pscustomobject]@{ i = $i; Radius = $r; Far = $f; LandFar = $lf; Penalty = $p; Smooth = $s; Keep = $k
    herbs = $sc.herbs; lap = $sc.lap; yd = $sc.yd; near = $sc.near; dry = $sc.dry }
  if ($i % 50 -eq 0) { Write-Host ("  {0}/{1}" -f $i, $total) } } } } } } }

# at most MaxDry yards over dry land, or no more than the route has now (in zones with few herbs, everything is "dry")
$limit = if ($now) { [math]::Max($MaxDry, $now.dry) } else { $MaxDry }
$ok = @($all | Where-Object { $_.dry -le $limit } | Sort-Object herbs -Descending)
"Best (at most $limit yd over water/mountains), of ${total}:"
$ok | Select-Object -First 10 | Format-Table -AutoSize | Out-String | Write-Host
$all | Export-Csv (Join-Path $tmp 'sweep.csv') -NoTypeInformation
$better = $ok.Count -and (-not $now -or $ok[0].herbs -gt $now.herbs)
if ($Apply -and -not $better) { "No better route than the one there is now: '$Name' is unchanged." }
if ($Apply -and $better) { $b = $ok[0]
  & $builder -MapID $MapID -Herb $Herb -Name $Name -Out $tmp -Radius $b.Radius -Far $b.Far -LandFar $b.LandFar -Penalty $b.Penalty `
    -Smooth $b.Smooth -MinNodes ([int][math]::Ceiling($b.Keep * $tx.Count)) -Pins 30
  "Written into RouteInk: '$Name' (sweep $($b.i))" }
