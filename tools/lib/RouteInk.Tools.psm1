<#
  What the RouteInk tools share: the zone sizes and names, the herbs (read from the addon's own Herbs.lua, so
  there is one list), and GatherMate2's spawn points. The scripts import it with
    Import-Module (Join-Path $PSScriptRoot 'lib\RouteInk.Tools.psm1') -Force
#>

$ErrorActionPreference = 'Stop'

# Classic zone sizes in yards (width, height), by uiMapID
$ZoneSizes = @{1411=@(5287.5,3525);1412=@(5137.5,3425);1413=@(10133.3,6756.25);1416=@(2800,1866.67);1417=@(3600,2400);1418=@(2487.5,1658.33);1419=@(3350,2233.33);1420=@(4518.75,3012.5);1421=@(4200,2800);1422=@(4300,2866.67);1423=@(4031.25,2687.5);1424=@(3200,2133.33);1425=@(3850,2566.67);1426=@(4925,3283.33);1427=@(2231.25,1487.5);1428=@(3152.08,2102.08);1429=@(3470.83,2314.58);1430=@(2500,1666.67);1431=@(2700,1800);1432=@(2758.33,1839.58);1433=@(2170.83,1447.92);1434=@(6381.25,4254.17);1435=@(2293.75,1529.17);1436=@(3500,2333.33);1437=@(4135.42,2756.25);1438=@(5091.67,3393.75);1439=@(6550,4366.67);1440=@(5766.67,3843.75);1441=@(4400,2933.33);1442=@(4883.33,3256.25);1443=@(4495.83,2997.92);1444=@(6950,4633.33);1445=@(5250,3500);1446=@(6900,4600);1447=@(5070.83,3381.25);1448=@(5750,3833.33);1449=@(3700,2466.67);1450=@(2308.33,1539.58);1451=@(3483.33,2322.92);1452=@(7100,4733.33)}

# short zone names, by uiMapID
$ZoneNames = @{1411='Durotar';1412='Mulgore';1413='Barrens';1416='Alterac';1417='Arathi';1418='Badlands';1419='Blasted Lands';1420='Tirisfal';1421='Silverpine';1422='WPL';1423='EPL';1424='Hillsbrad';1425='Hinterlands';1426='Dun Morogh';1427='Searing Gorge';1428='Burning Steppes';1429='Elwynn';1430='Deadwind';1431='Duskwood';1432='Loch Modan';1433='Redridge';1434='STV';1435='Swamp of Sorrows';1436='Westfall';1437='Wetlands';1438='Teldrassil';1439='Darkshore';1440='Ashenvale';1441='Thousand Needles';1442='Stonetalon';1443='Desolace';1444='Feralas';1445='Dustwallow';1446='Tanaris';1447='Azshara';1448='Felwood';1449="Un'Goro";1450='Moonglade';1451='Silithus';1452='Winterspring';2482='Mount Hyjal'}

# a zone's size in yards: width, height ($w, $h = Get-ZoneSize 1435); throws for a zone without a known size
function Get-ZoneSize([int] $MapID) {
  $s = $ZoneSizes[$MapID]
  if (-not $s) { throw "Unknown size for map $MapID." }
  return $s[0], $s[1]
}

function Test-ZoneSize([int] $MapID) { return $ZoneSizes.ContainsKey($MapID) }

function Get-ZoneName([int] $MapID) { if ($ZoneNames.ContainsKey($MapID)) { $ZoneNames[$MapID] } else { "map $MapID" } }

# the herbs, from the addon's Herbs.lua: node id -> @{ Name; Item; Skill } (Item and Skill may be $null)
$script:herbs = $null
function Get-Herbs {
  if ($script:herbs) { return $script:herbs }
  $file = Join-Path $PSScriptRoot '..\..\Herbs.lua'
  $h = @{}
  foreach ($m in [regex]::Matches([IO.File]::ReadAllText($file), '\[(\d+)\] = \{ "([^"]+)"(?:, (\d+), (\d+))?')) {
    $h[[int]$m.Groups[1].Value] = @{
      Name = $m.Groups[2].Value
      Item = if ($m.Groups[3].Success) { [int]$m.Groups[3].Value } else { $null }
      Skill = if ($m.Groups[4].Success) { [int]$m.Groups[4].Value } else { $null }
    }
  }
  if ($h.Count -lt 20) { throw "Could not read the herbs from $file." }
  $script:herbs = $h
  return $h
}

# GatherMate2's files with spawn points: the Forever data addon and your own finds (every account)
function Get-GatherMateFiles([string] $WoW, [ValidateSet('herb', 'ore')] [string] $Kind = 'herb') {
  $data = if ($Kind -eq 'herb') { 'HerbalismData' } else { 'MiningData' }
  $files = @(Join-Path $WoW "Interface\AddOns\GatherMate2_Data\Forever\$data.lua")
  $files += @(Get-ChildItem (Join-Path $WoW 'WTF\Account\*\SavedVariables\GatherMate2.lua') -ErrorAction SilentlyContinue | ForEach-Object FullName)
  return ,$files
}

# a node name as GatherMate2 knows it ("Blindweed", "Mithril Deposit") -> its node id
function Get-GatherMateId([string] $WoW, [string] $Name) {
  $const = Get-Content (Join-Path $WoW 'Interface\AddOns\GatherMate2\Constants.lua') -Raw
  $m = [regex]::Match($const, '\["' + [regex]::Escape($Name) + '"\]\s*=\s*(?:\{\s*id\s*=\s*)?(\d+)')
  if (-not $m.Success) { throw "GatherMate2 does not know '$Name' (see the names in GatherMate2\Constants.lua)." }
  return [int]$m.Groups[1].Value
}

if (-not ('RouteInkGatherMate' -as [type])) {
  Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;
public static class RouteInkGatherMate {
  // every spawn point in GatherMate2's files, per map: map -> list of { x, y, node id } (zone coordinates 0..1).
  // The same spot (to 1/100 of the coordinate) in several files counts once. Your own SavedVariables are not
  // indented, so a zone there ends with "}," at the start of a line and only a lone "}" ends the table.
  public static Dictionary<int, List<double[]>> Load(string[] files, string db) {
    var res = new Dictionary<int, List<double[]>>();
    var seen = new HashSet<string>();
    var dbRe = new Regex(@"^\w*" + db + @" = \{");
    var mapRe = new Regex(@"^\s*\[(\d+)\] = \{");
    var endRe = new Regex(@"^\s*\},?\s*$");
    var dbEndRe = new Regex(@"^\}\s*$");
    var nodeRe = new Regex(@"\[(\d+)\] = (\d+),");
    foreach (var f in files) {
      if (!File.Exists(f)) continue;
      bool inDb = false; int map = -1;
      foreach (var l in File.ReadLines(f)) {
        if (!inDb) { if (dbRe.IsMatch(l)) inDb = true; continue; }
        if (dbEndRe.IsMatch(l)) { inDb = false; map = -1; continue; }
        var m = mapRe.Match(l);
        if (m.Success) { map = int.Parse(m.Groups[1].Value); continue; }
        if (map < 0) continue;
        if (endRe.IsMatch(l)) { map = -1; continue; }
        var n = nodeRe.Match(l);
        if (!n.Success) continue;
        long c = long.Parse(n.Groups[1].Value);
        if (!seen.Add(map + ":" + (c / 100))) continue;   // (a number key ran into the next map for long coordinates)
        List<double[]> list;
        if (!res.TryGetValue(map, out list)) { list = new List<double[]>(); res[map] = list; }
        list.Add(new double[] { Math.Floor(c / 1e6) / 1e4, Math.Floor((c % 1000000) / 100.0) / 1e4, double.Parse(n.Groups[2].Value) });
      }
    }
    return res;
  }
}
'@
}

# spawn points from GatherMate2: map -> List of double[] { x, y, node id }; with -MapID only that map's list
# (empty when there are none). -Files reads those files instead of the ones under -WoW.
function Get-SpawnPoints([string] $WoW, [int] $MapID = 0, [ValidateSet('herb', 'ore')] [string] $Kind = 'herb', [string[]] $Files) {
  if (-not $Files) { $Files = Get-GatherMateFiles $WoW $Kind }
  $all = [RouteInkGatherMate]::Load($Files, $(if ($Kind -eq 'herb') { 'HerbDB' } else { 'MineDB' }))
  if ($MapID -eq 0) { return ,$all }
  $list = $null
  if (-not $all.TryGetValue($MapID, [ref]$list)) { $list = New-Object 'System.Collections.Generic.List[double[]]' }
  return ,$list
}

Export-ModuleMember -Function Get-ZoneSize, Test-ZoneSize, Get-ZoneName, Get-Herbs, Get-GatherMateFiles, Get-GatherMateId, Get-SpawnPoints
