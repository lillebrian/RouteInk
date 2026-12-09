<#
  zone-analysis.ps1: for every zone and herb (and the "ALL 150+" / "ALL 205+" mixes), clusters the spawn points within
  -R yards, finds a short loop through them, then drops the clusters that cost the most yards per spawn point until
  only -Frac of them are left. Writes one row per zone and herb to a CSV (docs\data\zone-counts-all.csv).

    .\zone-analysis.ps1 -Out ..\docs\data\zone-counts-all.csv
  (reads GatherMate2's files under -WoW; -Db "<file>;<file>" reads those instead)
#>
param([string]$Out, [string]$Db = "", [string]$WoW = 'D:\World of Warcraft\_forever_', [double]$R = 30, [double]$Frac = 0.6)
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
Import-Module (Join-Path $PSScriptRoot 'lib\RouteInk.Tools.psm1') -Force
# the herbs, from the addon's Herbs.lua (a herb whose skill isn't known counts as 300)
$names = @{}; $skill = @{}
foreach ($kv in (Get-Herbs).GetEnumerator()) {
  $names[$kv.Key] = $kv.Value.Name
  $skill[$kv.Key] = if ($null -ne $kv.Value.Skill) { $kv.Value.Skill } else { 300 } }
$size = @{}; $zname = @{}

# spawn points per zone (Forever data + SavedVariables, deduped), as @(herb id, x, y)
$files = if ($Db) { $Db -split ';' } else { Get-GatherMateFiles $WoW }
$data = @{}
foreach ($kv in (Get-SpawnPoints -Files $files).GetEnumerator()) {
  $z = $kv.Key
  if (Test-ZoneSize $z) { $size[$z] = Get-ZoneSize $z }
  $zname[$z] = Get-ZoneName $z
  $data[$z] = New-Object System.Collections.ArrayList
  foreach ($p in $kv.Value) { [void]$data[$z].Add(@([int]$p[2], $p[0], $p[1])) } }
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

