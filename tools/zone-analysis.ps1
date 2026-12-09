<#
  zone-analysis.ps1: for every zone and herb (and the "ALL 150+" / "ALL 205+" mixes), clusters the spawn points within
  -R yards, finds a short loop through them, then drops the clusters that cost the most yards per spawn point until
  only -Frac of them are left. Writes one row per zone and herb to a CSV (docs\data\zone-counts-all.csv).

    .\zone-analysis.ps1 -Db "<HerbalismData.lua>;<GatherMate2.lua>" -Out ..\docs\data\zone-counts-all.csv
#>
param([string]$Db, [string]$Out, [double]$R = 30, [double]$Frac = 0.6)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic;
public static class ZA {
  static double D(double[] x,double[] y,int a,int b){double dx=x[a]-x[b],dy=y[a]-y[b];return Math.Sqrt(dx*dx+dy*dy);}
  static double Len(List<int> t,double[] x,double[] y){double s=0;for(int i=0;i<t.Count;i++)s+=D(x,y,t[i],t[(i+1)%t.Count]);return s;}
  static void TwoOpt(List<int> t,double[] x,double[] y){
    int n=t.Count; if(n<4)return; bool imp=true; int guard=0;
    while(imp && guard++<200){ imp=false;
      for(int i=0;i<n-1;i++) for(int j=i+2;j<n;j++){ if(i==0&&j==n-1)continue;
        int a=t[i],b=t[i+1],c=t[j],d=t[(j+1)%n];
        double delta=D(x,y,a,c)+D(x,y,b,d)-D(x,y,a,b)-D(x,y,c,d);
        if(delta< -1e-6){ t.Reverse(i+1,j-i); imp=true; } } }
  }
  static void OrOpt(List<int> t,double[] x,double[] y){
    bool imp=true; int guard=0;
    while(imp && guard++<50){ imp=false;
      for(int seg=1;seg<=3;seg++) for(int i=0;i+seg<=t.Count && t.Count>seg+2;i++){
        double before=Len(t,x,y); var s=t.GetRange(i,seg); t.RemoveRange(i,seg);
        int best=-1; double bestL=before-1e-6;
        for(int k=0;k<=t.Count;k++){ t.InsertRange(k,s); double L=Len(t,x,y); if(L<bestL){bestL=L;best=k;} t.RemoveRange(k,seg);}
        if(best>=0){ t.InsertRange(best,s); imp=true; } else t.InsertRange(i,s); } }
  }
  // returns {clusters, fullLen, coreNodes, coreLen}
  public static double[] Route(double[] px,double[] py,double R,double frac){
    int n=px.Length; var used=new bool[n]; var cx=new List<double>(); var cy=new List<double>(); var cw=new List<int>();
    for(int i=0;i<n;i++){ if(used[i])continue; double sx=0,sy=0; int c=0;
      for(int j=i;j<n;j++){ if(used[j])continue; double dx=px[i]-px[j],dy=py[i]-py[j]; if(dx*dx+dy*dy<=R*R){used[j]=true;sx+=px[j];sy+=py[j];c++;} }
      cx.Add(sx/c); cy.Add(sy/c); cw.Add(c); }
    double[] x=cx.ToArray(), y=cy.ToArray(); int K=x.Length;
    var t=new List<int>(); var vis=new bool[K]; int cur=0; t.Add(0); vis[0]=true;
    for(int s=1;s<K;s++){ int b=-1; double bd=1e18; for(int j=0;j<K;j++) if(!vis[j]){double d=D(x,y,cur,j); if(d<bd){bd=d;b=j;}} t.Add(b); vis[b]=true; cur=b; }
    TwoOpt(t,x,y); if(K<=250) OrOpt(t,x,y); TwoOpt(t,x,y);
    double full=Len(t,x,y); int total=n, kept=n;
    double bestDen=total/Math.Max(full,1), bestN=total, bestL=full;
    while(t.Count>3){
      int m=t.Count, bi=-1; double br=1e18;
      for(int i=0;i<m;i++){ int a=t[(i-1+m)%m], c=t[i], d=t[(i+1)%m];
        double save=D(x,y,a,c)+D(x,y,c,d)-D(x,y,a,d); double r=cw[c]/Math.Max(save,1e-3); if(r<br){br=r;bi=i;} }
      if(kept-cw[t[bi]] < frac*total) break;
      kept-=cw[t[bi]]; t.RemoveAt(bi); TwoOpt(t,x,y);
      double L=Len(t,x,y); if(kept/L>bestDen){bestDen=kept/L;bestN=kept;bestL=L;}
    }
    return new double[]{K,full,bestN,bestL};
  }
}
'@
$names = @{401='Peacebloom';402='Silverleaf';403='Earthroot';404='Mageroyal';405='Briarthorn';407='Stranglekelp';408='Bruiseweed';409='Wild Steelbloom';410='Grave Moss';411='Kingsblood';412='Liferoot';413='Fadeleaf';414='Goldthorn';415="Khadgar's Whisker";416='Wintersbite';417='Firebloom';418='Purple Lotus';420="Arthas' Tears";421='Sungrass';422='Blindweed';423='Ghost Mushroom';424='Gromsblood';425='Golden Sansam';426='Dreamfoil';427='Mountain Silversage';428='Plaguebloom';429='Icecap';431='Black Lotus';4401='Demonsage';4402='Marefoil'}
$skill = @{401=1;402=1;403=15;404=50;405=70;407=85;408=100;409=115;410=120;411=125;412=150;413=160;414=170;415=185;416=195;417=205;418=210;420=220;421=230;422=235;423=245;424=250;425=260;426=270;427=280;428=285;429=290;431=300;4401=300;4402=300}
# Classic zone sizes in yards (width, height), uiMapID
$size = @{1411=@(5287.5,3525);1412=@(5137.5,3425);1413=@(10133.3,6756.25);1416=@(2800,1866.67);1417=@(3600,2400);1418=@(2487.5,1658.33);1419=@(3350,2233.33);1420=@(4518.75,3012.5);1421=@(4200,2800);1422=@(4300,2866.67);1423=@(4031.25,2687.5);1424=@(3200,2133.33);1425=@(3850,2566.67);1426=@(4925,3283.33);1427=@(2231.25,1487.5);1428=@(3152.08,2102.08);1429=@(3470.83,2314.58);1430=@(2500,1666.67);1431=@(2700,1800);1432=@(2758.33,1839.58);1433=@(2170.83,1447.92);1434=@(6381.25,4254.17);1435=@(2293.75,1529.17);1436=@(3500,2333.33);1437=@(4135.42,2756.25);1438=@(5091.67,3393.75);1439=@(6550,4366.67);1440=@(5766.67,3843.75);1441=@(4400,2933.33);1442=@(4883.33,3256.25);1443=@(4495.83,2997.92);1444=@(6950,4633.33);1445=@(5250,3500);1446=@(6900,4600);1447=@(5070.83,3381.25);1448=@(5750,3833.33);1449=@(3700,2466.67);1450=@(2308.33,1539.58);1451=@(3483.33,2322.92);1452=@(7100,4733.33)}
$zname = @{1411='Durotar';1412='Mulgore';1413='Barrens';1416='Alterac';1417='Arathi';1418='Badlands';1419='Blasted Lands';1420='Tirisfal';1421='Silverpine';1422='WPL';1423='EPL';1424='Hillsbrad';1425='Hinterlands';1426='Dun Morogh';1427='Searing Gorge';1428='Burning Steppes';1429='Elwynn';1430='Deadwind';1431='Duskwood';1432='Loch Modan';1433='Redridge';1434='STV';1435='Swamp of Sorrows';1436='Westfall';1437='Wetlands';1438='Teldrassil';1439='Darkshore';1440='Ashenvale';1441='Thousand Needles';1442='Stonetalon';1443='Desolace';1444='Feralas';1445='Dustwallow';1446='Tanaris';1447='Azshara';1448='Felwood';1449="Un'Goro";1450='Moonglade';1451='Silithus';1452='Winterspring';2482='Mount Hyjal'}

# parse herb DBs (Forever data + SavedVariables), deduped
$data = @{}; $seen = @{}
foreach ($f in ($Db -split ';')) { $inHerb = $false; $zone = 0
foreach ($line in [IO.File]::ReadLines($f)) {
  if ($line -match '^\w*HerbDB = \{') { $inHerb = $true; continue }
  if (-not $inHerb) { continue }
  if ($line -match '^\}') { $inHerb = $false; continue }
  if ($line -match '^\s*\[(\d+)\] = \{') { $zone = [int]$matches[1]; if (-not $data[$zone]) { $data[$zone] = New-Object System.Collections.ArrayList }; continue }
  if ($line -match '^\s*\[(\d+)\] = (\d+),') { $c = [double]$matches[1]; $id = [int]$matches[2]
    $k = "$zone/" + [math]::Floor($c/100); if ($seen[$k]) { continue }; $seen[$k] = 1
    $x = [math]::Floor($c/1e6)/1e4; $y = [math]::Floor(($c%1e6)/100)/1e4
    [void]$data[$zone].Add(@($id,$x,$y)) }
} }
$rows = New-Object System.Collections.ArrayList
function Analyse($z, $label, $pts, $minSkill, $maxSkill) {
  if (-not $size.ContainsKey($z) -or $pts.Count -lt 15) { return }
  $w = $size[$z][0]; $h = $size[$z][1]
  $X = [double[]]($pts | ForEach-Object { $_[1]*$w }); $Y = [double[]]($pts | ForEach-Object { $_[2]*$h })
  $r = [ZA]::Route($X, $Y, $R, $Frac)
  [void]$rows.Add([pscustomobject]@{ Zone=$zname[$z]; Map=$z; Herb=$label; Skill=$minSkill; MaxSkill=$maxSkill; Points=$pts.Count; Stops=[int]$r[0];
    FullYd=[int]$r[1]; FullPer1k=[math]::Round($pts.Count/$r[1]*1000,1); CoreN=[int]$r[2]; CoreYd=[int]$r[3];
    CorePer1k=[math]::Round($r[2]/$r[3]*1000,1); CoreMin=[math]::Round(($r[3]/11.2 + 6*$r[2])/60,1) })
}
foreach ($z in $data.Keys) {
  $byHerb = $data[$z] | Group-Object { $_[0] }
  foreach ($g in $byHerb) { $id = [int]$g.Name; if (-not $names.ContainsKey($id)) { continue }
    Analyse $z $names[$id] @($g.Group) $skill[$id] $skill[$id] }
  foreach ($band in @(@(150,300,'ALL 150+'),@(205,300,'ALL 205+'))) {
    $sel = @($data[$z] | Where-Object { $skill.ContainsKey([int]$_[0]) -and $skill[[int]$_[0]] -ge $band[0] -and $skill[[int]$_[0]] -le $band[1] })
    $kinds = ($sel | ForEach-Object { $names[[int]$_[0]] } | Sort-Object -Unique) -join ', '
    if ($sel.Count -ge 15) { Analyse $z "$($band[2]) ($kinds)" $sel $band[0] $band[1] }
  }
}
$rows | Sort-Object Herb, CorePer1k -Descending | Export-Csv -NoTypeInformation -Encoding UTF8 $Out
"{0} rows" -f $rows.Count

