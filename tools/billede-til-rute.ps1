<#
  billede-til-rute.ps1
  Laver en farmrute-tegning (fx fra goldgoblin) om til en OpenMap-pin-kode (OMPINS1:)
  der kan indsaettes i spillet: OpenMap > Pins > Import > "Add the pins".

  Placering paa kortet (vaelg en):
    -Herb / -Ore  automatisk: ruten tilpasses GatherMate2's fundsteder for den urt/det erz
    -Ref          to referencepunkter "px,py=zx,zy" (billedpixel = koordinat i spillet)
    -Crop         billedet er et kendt udsnit af zonekortet

  Eksempel:
    .\billede-til-rute.ps1 -Image firebloom.webp -MapID 1446 -Herb Firebloom -Pins 30
    .\billede-til-rute.ps1 -Image firebloom.webp -MapID 1446 -Herb Firebloom -Optimize    (gemmes som "Firebloom Opt")

  Uden billede (ruten laegges kun ud fra GatherMate2-fundene, gerne flere urter paa een gang):
    .\billede-til-rute.ps1 -MapID 1427 -Herb Firebloom                                   (gemmes som "Firebloom Opt")
    .\billede-til-rute.ps1 -MapID 1435 -Herb "Blindweed,Liferoot,Goldthorn" -Name "Swamp Mix"
#>
param(
  [string] $Image = "",                            # tom = ingen billede: ruten laegges kun ud fra fundene
  [Parameter(Mandatory)] [int]    $MapID,          # uiMapID, fx Tanaris = 1446
  [string] $Herb = "",                             # GatherMate2-navn, fx Firebloom (flere adskilt med komma)
  [string] $Ore = "",                              # GatherMate2-navn, fx "Mithril Deposit"
  [string] $WoW = "D:\World of Warcraft\_forever_",
  [string] $Name = "",
  [int]    $Pins = 30,                             # antal waypoints langs ruten
  [int]    $Color = 3,                             # OpenMap-farve: 1 guld, 2 roed, 3 groen, 4 blaa, 5 lilla
  [string[]] $Ref = @(),                           # 2 referencepunkter: "px,py=zx,zy" (billedpixel = koordinat i spillet)
  [int[]]  $Crop = @(),                            # x0,y0,x1,y1 i billedpixels for selve kortet (tom = hele billedet)
  [int]    $IgnoreAboveY = 0,                      # (valgfri) ignorer omraadet over denne linje i stedet for det fundne banner
  [int]    $HeaderRight = 530,                     # ... og til venstre for denne x (overskriftens bredde)
  [switch] $Optimize,                              # ny rute direkte gennem GatherMate2-fundene (kraever -Herb/-Ore)
  [int]    $MinNodes = 0,                          # -Optimize: mindst saa mange fund paa ruten (0 = som billedets rute)
  [string] $Out = "",                              # mappe til resultater (standard: ved siden af billedet)
  [double] $Radius = 0.02,                         # -Optimize: klyngeradius, andel af kortets bredde
  [double] $Far = 3,                               # -Optimize: stykker over Far*Radius fra fund (og billedets rute) koster ekstra
  [double] $Penalty = 3,                           # -Optimize: ... saa mange gange deres laengde
  [double] $LandFar = 0,                           # -Optimize: stykker over LandFar*Radius fra ALLE urter i zonen (vand, bjerg) koster ogsaa ekstra; 0 = fra
  [int]    $Smooth = 2,                            # -Optimize: runder hjoerne-afrunding (Chaikin)
  [switch] $NoWrite                                # skriv ikke ruten ind i RouteInk (til sweep.ps1)
)

Add-Type -AssemblyName PresentationCore, WindowsBase, System.Drawing
Add-Type -TypeDefinition @"
using System; using System.Collections.Generic;
public static class RouteTrace {
  // groen streg: tydeligt groen, ikke gul/brun sand
  public static bool Hidden(int x, int y, int by0, int by1, int bx1, int lp) { return by0 >= 0 && ((y >= by0 && y <= by1 && x <= bx1) || (lp > 0 && x <= 115 && y >= by0 - lp && y <= by1 + lp)); }
  public static bool[,] Mask(byte[] bgr, int w, int h, int stride, int by0, int by1, int bx1, int lp) {
    var m = new bool[w, h];
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { if (Hidden(x, y, by0, by1, bx1, lp)) continue;
      int i = y * stride + x * 4; int b = bgr[i], g = bgr[i+1], r = bgr[i+2];
      m[x, y] = g > 120 && g - r > 30 && g - b > 70;
    }
    return m;
  }
  static int N(bool[,] m, int x, int y) { int w = m.GetLength(0), h = m.GetLength(1);
    return (x < 0 || y < 0 || x >= w || y >= h) ? 0 : (m[x, y] ? 1 : 0); }
  // Zhang-Suen udtynding til 1 pixel bred linje
  public static void Thin(bool[,] m) {
    int w = m.GetLength(0), h = m.GetLength(1); bool changed = true; var del = new List<int>();
    while (changed) { changed = false;
      for (int pass = 0; pass < 2; pass++) { del.Clear();
        for (int y = 1; y < h - 1; y++) for (int x = 1; x < w - 1; x++) { if (!m[x, y]) continue;
          int p2=N(m,x,y-1),p3=N(m,x+1,y-1),p4=N(m,x+1,y),p5=N(m,x+1,y+1),p6=N(m,x,y+1),p7=N(m,x-1,y+1),p8=N(m,x-1,y),p9=N(m,x-1,y-1);
          int B = p2+p3+p4+p5+p6+p7+p8+p9; if (B < 2 || B > 6) continue;
          int A = (p2==0&&p3==1?1:0)+(p3==0&&p4==1?1:0)+(p4==0&&p5==1?1:0)+(p5==0&&p6==1?1:0)+(p6==0&&p7==1?1:0)+(p7==0&&p8==1?1:0)+(p8==0&&p9==1?1:0)+(p9==0&&p2==1?1:0);
          if (A != 1) continue;
          if (pass == 0 ? (p2*p4*p6 == 0 && p4*p6*p8 == 0) : (p2*p4*p8 == 0 && p2*p6*p8 == 0)) del.Add(y * w + x); }
        foreach (int k in del) m[k % w, k / w] = false; if (del.Count > 0) changed = true; } }
  }
  static readonly int[] DX = {1,0,-1,0,1,-1,-1,1}, DY = {0,1,0,-1,1,1,-1,-1};
  static int Deg(bool[,] m, int x, int y) { int d = 0; for (int k = 0; k < 8; k++) d += N(m, x+DX[k], y+DY[k]); return d; }
  // fjern smaa udloebere (spurs) fra udtyndingen
  public static void Prune(bool[,] m, int rounds) { int w = m.GetLength(0), h = m.GetLength(1);
    for (int r = 0; r < rounds; r++) { var ends = new List<int>();
      for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) if (m[x, y] && Deg(m, x, y) <= 1) ends.Add(y * w + x);
      if (ends.Count == 0) break; foreach (int k in ends) m[k % w, k / w] = false; } }
  // goldgoblins banner: et 42 px hoejt moerkt baand (med logo over og under); { y0, y1, x1 } eller null
  public static int[] Banner(byte[] p, int w, int h, int stride) {
    var dark = new double[h];
    for (int y = 0; y < h; y++) { int n = 0; for (int x = 330; x < 520 && x < w; x++) { int i = y*stride + x*4;
      if (Math.Max(p[i], Math.Max(p[i+1], p[i+2])) < 70) n++; } dark[y] = n / 190.0; }
    int bestY = -1; double best = 0;
    for (int y = 0; y + 42 <= h; y++) { double s = 0; for (int k = 0; k < 42; k++) s += dark[y+k]; s /= 42; if (s > best) { best = s; bestY = y; } }
    if (best < 0.55) return null;
    // hvor langt til hoejre baandet gaar
    int x1 = 520;
    for (int x = 520; x < w; x++) { int n = 0; for (int k = 0; k < 42; k++) { int i = (bestY+k)*stride + x*4;
      if (Math.Max(p[i], Math.Max(p[i+1], p[i+2])) < 70) n++; } if (n > 25) x1 = x; else if (x - x1 > 12) break; }
    return new[]{ Math.Max(0, bestY - 12), Math.Min(h - 1, bestY + 42 + 12), Math.Min(w - 1, x1 + 6), 28 };
  }
  // et stykke fulgt helt: dybde-foerst, med tilbagegang ad samme vej ved forgreninger, til alle pixels er besoegt
  static List<int[]> Walk(bool[,] m, int[,] comp, int id, int size, int sx, int sy) {
    int w = m.GetLength(0), h = m.GetLength(1); var seen = new bool[w, h]; var path = new List<int[]>();
    var st = new Stack<int[]>(); st.Push(new[]{sx, sy}); seen[sx, sy] = true; path.Add(new[]{sx, sy}); int left = size - 1;
    while (st.Count > 0 && left > 0) { var c = st.Peek(); int nx = -1, ny = -1;
      for (int d = 0; d < 8; d++) { int qx = c[0]+DX[d], qy = c[1]+DY[d];
        if (qx >= 0 && qy >= 0 && qx < w && qy < h && comp[qx, qy] == id && !seen[qx, qy]) { nx = qx; ny = qy; break; } }
      if (nx >= 0) { seen[nx, ny] = true; left--; var q = new[]{nx, ny}; st.Push(q); path.Add(q); }
      else { st.Pop(); if (st.Count > 0) path.Add(st.Peek()); } }
    return path; }
  static double D(int[] a, int[] b) { return Math.Sqrt((a[0]-b[0])*(a[0]-b[0]) + (a[1]-b[1])*(a[1]-b[1])); }
  static void Bridge(List<int[]> path, int[] a, int[] b) { int n = (int)Math.Ceiling(D(a, b));
    for (int k = 1; k < n; k++) path.Add(new[]{ (int)Math.Round(a[0] + (b[0]-a[0]) * (double)k / n), (int)Math.Round(a[1] + (b[1]-a[1]) * (double)k / n) }); }
  // hele ruten: alle stykker (fx klippet af banneret) fulgt og sat sammen med rette linjer over hullerne
  public static List<int[]> Trace(bool[,] m, int maxGap, out bool closed) { int w = m.GetLength(0), h = m.GetLength(1);
    var comp = new int[w, h]; int id = 0; var pieces = new List<List<int[]>>(); var loops = new List<bool>();
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { if (!m[x, y] || comp[x, y] != 0) continue;
      id++; int size = 0, ex = -1, ey = -1; var st = new Stack<int>(); st.Push(y * w + x); comp[x, y] = id;
      while (st.Count > 0) { int k = st.Pop(), cx = k % w, cy = k / w; size++;
        if (ex < 0 && Deg(m, cx, cy) == 1) { ex = cx; ey = cy; }
        for (int d = 0; d < 8; d++) { int nx = cx+DX[d], ny = cy+DY[d];
          if (N(m, nx, ny) == 1 && comp[nx, ny] == 0) { comp[nx, ny] = id; st.Push(ny * w + nx); } } }
      if (size < 30) continue;
      var p = Walk(m, comp, id, size, ex >= 0 ? ex : x, ex >= 0 ? ey : y);
      pieces.Add(p); loops.Add(ex < 0 && D(p[0], p[p.Count-1]) < 2); }
    closed = false; var path = new List<int[]>(); if (pieces.Count == 0) return path;
    int bi = 0; for (int i = 1; i < pieces.Count; i++) if (pieces[i].Count > pieces[bi].Count) bi = i;
    path.AddRange(pieces[bi]); bool loop = loops[bi]; pieces.RemoveAt(bi); int joined = 0;
    while (pieces.Count > 0) { int pick = -1, mode = 0; double best = maxGap;
      for (int i = 0; i < pieces.Count; i++) { var q = pieces[i];
        double[] ds = { D(path[path.Count-1], q[0]), D(path[path.Count-1], q[q.Count-1]), D(path[0], q[q.Count-1]), D(path[0], q[0]) };
        for (int k = 0; k < 4; k++) if (ds[k] < best) { best = ds[k]; pick = i; mode = k; } }
      if (pick < 0) break;
      var r = new List<int[]>(pieces[pick]); pieces.RemoveAt(pick);
      if (mode == 1 || mode == 3) r.Reverse();
      if (mode <= 1) { Bridge(path, path[path.Count-1], r[0]); path.AddRange(r); }
      else { var nw = new List<int[]>(r); Bridge(nw, r[r.Count-1], path[0]); nw.AddRange(path); path = nw; }
      joined++; loop = false; }
    double ends = D(path[0], path[path.Count-1]);
    double len = 0; for (int i = 1; i < path.Count; i++) len += D(path[i-1], path[i]);
    closed = loop || ends < 6 || ends < Math.Min(maxGap, 0.06 * len);
    if (closed && ends >= 2) Bridge(path, path[path.Count-1], path[0]);
    return path; }
}
"@

if (-not $Image) { if (-not ($Herb -or $Ore)) { throw "Uden -Image skal der vaere -Herb eller -Ore." }; $Optimize = [switch]$true }
if (-not $Name) { $Name = if ($Herb) { ($Herb -split '\s*,\s*') -join ' + ' } elseif ($Ore) { $Ore } else { "Rute" }; if ($Optimize) { $Name += " Opt" } }
$GMFIT = @'
using System; using System.Collections.Generic;
public static class GmFit {
  // afstand (px) fra hver billedpixel til naermeste rutepixel (BFS-afstandskort, 8-naboer ~ chamfer)
  public static float[] DistMap(List<int[]> path, int w, int h) {
    var d = new float[w * h]; for (int i = 0; i < d.Length; i++) d[i] = 1e9f;
    var q = new Queue<int>();
    foreach (var p in path) { int k = p[1] * w + p[0]; d[k] = 0; q.Enqueue(k); }
    int[] dx = {1,-1,0,0,1,1,-1,-1}, dy = {0,0,1,-1,1,-1,1,-1}; float[] c = {1,1,1,1,1.414f,1.414f,1.414f,1.414f};
    // to gennemloeb (chamfer) giver god tilnaermelse
    for (int pass = 0; pass < 2; pass++) {
      for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { int k = y*w+x;
        if (x > 0) d[k] = Math.Min(d[k], d[k-1] + 1); if (y > 0) d[k] = Math.Min(d[k], d[k-w] + 1);
        if (x > 0 && y > 0) d[k] = Math.Min(d[k], d[k-w-1] + 1.414f); if (x < w-1 && y > 0) d[k] = Math.Min(d[k], d[k-w+1] + 1.414f); }
      for (int y = h-1; y >= 0; y--) for (int x = w-1; x >= 0; x--) { int k = y*w+x;
        if (x < w-1) d[k] = Math.Min(d[k], d[k+1] + 1); if (y < h-1) d[k] = Math.Min(d[k], d[k+w] + 1);
        if (x < w-1 && y < h-1) d[k] = Math.Min(d[k], d[k+w+1] + 1.414f); if (x > 0 && y < h-1) d[k] = Math.Min(d[k], d[k+w-1] + 1.414f); } }
    return d; }

  // score for en placering: px = ox + u*sx, py = oy + v*sy
  // sigma i zone-enheder (fx 0.012 ~ 1.2 % af zonen), saa scoren ikke beloenner at krympe ruten
  public static float[] Land; public static int BY0 = -1, BY1 = -1, BX1 = -1;
  public static double Score(float[] dist, int w, int h, double[] nu, double[] nv, double[] ru, double[] rv,
                             double ox, double oy, double sx, double sy, double sigma) {
    double sNodes = 0, s2 = 2 * sigma * sigma, pxPerZone = sx;
    for (int i = 0; i < nu.Length; i++) {
      int x = (int)(ox + nu[i] * sx), y = (int)(oy + nv[i] * sy);
      if (x < 0 || y < 0 || x >= w || y >= h) continue;
      double dz = dist[y * w + x] / pxPerZone; sNodes += Math.Exp(-dz * dz / s2); if (Land != null) sNodes += 0.6 * (Land[y * w + x] - 0.5); }
    for (int i = 0; i < nu.Length; i++) { int x = (int)(ox + nu[i] * sx), y = (int)(oy + nv[i] * sy); if (x < 0 || y < 0 || x >= w || y >= h) sNodes -= 0.3; }
    // ruten skal ogsaa ligge ved fund: for hvert rutepunkt, afstand til naermeste fund (i zone-enheder)
    double sRoute = 0;
    for (int j = 0; j < ru.Length; j++) {
      double u = (ru[j] - ox) / sx, v = (rv[j] - oy) / sy, best = 1e9;
      for (int i = 0; i < nu.Length; i++) { double a = (nu[i] - u) * 1.5, b = nv[i] - v; double dd = a*a + b*b; if (dd < best) best = dd; }
      sRoute += Math.Exp(-best / (2 * s2)); }
    return sNodes / nu.Length + sRoute / ru.Length; }

  // groft gitter, saa finere omkring det bedste
  public static double[] Search(float[] dist, int w, int h, double[] nu, double[] nv, double[] ru, double[] rv,
                                double sMin, double sMax, double aspect, double sigma) {
    double best = -1; double[] r = new double[5];
    for (double sx = sMin; sx <= sMax; sx += 15)
      for (double ox = -sx; ox <= w; ox += 8)
        for (double oy = -sx * aspect; oy <= h; oy += 8) {
          double sy = sx * aspect;
          double v = Score(dist, w, h, nu, nv, ru, rv, ox, oy, sx, sy, sigma);
          if (v > best) { best = v; r = new[]{ ox, oy, sx, sy, v }; } }
    for (int round = 0; round < 3; round++) {
      double st = round == 0 ? 4 : round == 1 ? 2 : 1; var c = (double[])r.Clone();
      for (double sx = c[2] - 4*st; sx <= c[2] + 4*st; sx += st)
        for (double ar = 0.94; ar <= 1.061; ar += 0.02)
          for (double ox = c[0] - 4*st; ox <= c[0] + 4*st; ox += st)
            for (double oy = c[1] - 4*st; oy <= c[1] + 4*st; oy += st) {
              double sy = sx * aspect * ar;
              double v = Score(dist, w, h, nu, nv, ru, rv, ox, oy, sx, sy, sigma);
              if (v > best) { best = v; r = new[]{ ox, oy, sx, sy, v }; } } }
    return r; }
}

public static class LandMap {
  // sand (lav maetning, lys, varm) + selve ruten = 1, ellers 0; ukendt (overskrift) = 0.5; udglattet
  public static float[] Build(byte[] p, int w, int h, int stride, int by0, int by1, int bx1, int lp) {
    var m = new float[w * h];
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { int i = y * stride + x * 4; int b = p[i], g = p[i+1], r = p[i+2];
      int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
      bool sand = mx > 150 && (mx - mn) * 100 < 48 * mx && r - b > 25;
      bool green = g > 120 && g - r > 30 && g - b > 70;
      m[y * w + x] = (by0 >= 0 && ((y >= by0 && y <= by1 && x <= bx1) || (lp > 0 && x <= 115 && y >= by0 - lp && y <= by1 + lp))) ? 0.5f : ((sand || green) ? 1f : 0f); }
    var o = new float[w * h]; int R = 5;
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) { double s = 0; int n = 0;
      for (int yy = Math.Max(0, y - R); yy <= Math.Min(h - 1, y + R); yy++) for (int xx = Math.Max(0, x - R); xx <= Math.Min(w - 1, x + R); xx++) { s += m[yy * w + xx]; n++; }
      o[y * w + x] = (float)(s / n); }
    return o; } }

public static class OptRoute {
  // ny rute direkte gennem fundene: klynger -> rundtur (2-opt) -> fjern klynger der koster mere vej end de giver fund
  // alt i billedpixels (ensartet skala). seedDist = afstand til billedets rute, nodeDist = afstand til naermeste fund:
  // stykker der er langt fra begge (fx bjerge/hav uden fund) koster ekstra, saa ruten holder sig hvor man kan gaa
  public static int Clusters, Kept, Weight;
  // Far: stykker laengere end Far*R fra baade fund og billedets rute koster ekstra (Penalty gange deres laengde).
  // LandDist/LandFar: afstand til naermeste fund af ALLE urter i zonen; stykker laengere end LandFar*R derfra er
  // naesten altid vand eller bjerg (der vokser intet), og koster ogsaa ekstra. LandFar = 0: slaaet fra.
  public static double Far = 3, Penalty = 3, LandFar = 0; public static int Smooth = 2; public static float[] LandDist;
  static double[] cx, cy; static int[] cw; static double[,] C;
  static double Edge(float[] seedDist, float[] nodeDist, int w, int h, double x0, double y0, double x1, double y1, double R) {
    double len = Math.Sqrt((x1-x0)*(x1-x0) + (y1-y0)*(y1-y0)), bad = 0; int n = Math.Max(1, (int)(len / 3));
    for (int k = 0; k <= n; k++) { int x = (int)(x0 + (x1-x0)*k/n), y = (int)(y0 + (y1-y0)*k/n);
      if (x < 0 || y < 0 || x >= w || y >= h) continue; int i = y*w + x;
      bool far = nodeDist[i] > Far*R && seedDist[i] > Far*R;
      bool dry = LandFar > 0 && LandDist != null && LandDist[i] > LandFar*R && seedDist[i] > Far*R;
      if (far || dry) bad += len / (n + 1); }
    return len + Penalty * bad; }
  static double Len(List<int> t) { double s = 0; for (int i = 0; i < t.Count; i++) s += C[t[i], t[(i+1) % t.Count]]; return s; }
  static int W(List<int> t) { int s = 0; foreach (int i in t) s += cw[i]; return s; }
  static void TwoOpt(List<int> t) { int n = t.Count; bool imp = true;
    while (imp) { imp = false;
      for (int i = 0; i < n - 1; i++) for (int j = i + 2; j < n; j++) { if (i == 0 && j == n - 1) continue;
        int a = t[i], b = t[i+1], c = t[j], d = t[(j+1) % n];
        if (C[a,c] + C[b,d] < C[a,b] + C[c,d] - 1e-6) { t.Reverse(i + 1, j - i); imp = true; } } }
    // or-opt: flyt en enkelt klynge til et bedre sted
    imp = true; while (imp && n > 3) { imp = false;
      for (int i = 0; i < n; i++) { int p = t[(i-1+n)%n], c = t[i], q = t[(i+1)%n]; double gain = C[p,c] + C[c,q] - C[p,q];
        int bj = -1; double bc = gain - 1e-6;
        for (int j = 0; j < n; j++) { int a = t[j], b = t[(j+1)%n]; if (a == c || b == c) continue;
          double cost = C[a,c] + C[c,b] - C[a,b]; if (cost < bc) { bc = cost; bj = j; } }
        if (bj >= 0) { int a = t[bj]; t.RemoveAt(i); t.Insert(t.IndexOf(a) + 1, c); imp = true; break; } } } }
  public static List<int[]> Run(double[] nx, double[] ny, float[] seedDist, float[] nodeDist, int w, int h, double R, int minNodes) {
    int N = nx.Length; var used = new bool[N]; var lx = new List<double>(); var ly = new List<double>(); var lw = new List<int>();
    // klynger: gentag "punktet med flest ubrugte naboer inden for R" -> klyngens midte
    while (true) { int bi = -1, bc = 0;
      for (int i = 0; i < N; i++) { if (used[i]) continue; int c = 0;
        for (int j = 0; j < N; j++) if (!used[j] && (nx[i]-nx[j])*(nx[i]-nx[j]) + (ny[i]-ny[j])*(ny[i]-ny[j]) <= R*R) c++;
        if (c > bc) { bc = c; bi = i; } }
      if (bi < 0) break; double sx = 0, sy = 0; int m = 0;
      for (int j = 0; j < N; j++) if (!used[j] && (nx[bi]-nx[j])*(nx[bi]-nx[j]) + (ny[bi]-ny[j])*(ny[bi]-ny[j]) <= R*R) { used[j] = true; sx += nx[j]; sy += ny[j]; m++; }
      lx.Add(sx / m); ly.Add(sy / m); lw.Add(m); }
    cx = lx.ToArray(); cy = ly.ToArray(); cw = lw.ToArray(); int K = cx.Length; Clusters = K;
    C = new double[K, K];
    for (int i = 0; i < K; i++) for (int j = i + 1; j < K; j++) C[i,j] = C[j,i] = Edge(seedDist, nodeDist, w, h, cx[i], cy[i], cx[j], cy[j], R);
    // rundtur gennem alle klynger: naermeste nabo fra den tungeste, saa 2-opt
    var t = new List<int>(); var inT = new bool[K]; int cur = 0; for (int i = 1; i < K; i++) if (cw[i] > cw[cur]) cur = i;
    t.Add(cur); inT[cur] = true;
    while (t.Count < K) { int nb = -1; for (int j = 0; j < K; j++) if (!inT[j] && (nb < 0 || C[cur,j] < C[cur,nb])) nb = j; t.Add(nb); inT[nb] = true; cur = nb; }
    TwoOpt(t);
    // skiftevis: fjern den klynge hvor vej-besparelse pr. fund er stoerst, og saet fjernede klynger ind igen hvis de betaler sig
    for (int round = 0; round < 50; round++) { bool changed = false;
      while (t.Count > 3) { double L = Len(t); int Wt = W(t); int bi = -1; double br = 0;
        for (int i = 0; i < t.Count; i++) { int n = t.Count, p = t[(i-1+n)%n], c = t[i], q = t[(i+1)%n];
          double save = C[p,c] + C[c,q] - C[p,q]; if (Wt - cw[c] < minNodes) continue;
          // kun hvis ruten bliver mere effektiv (flere fund pr. laengde)
          if ((Wt - cw[c]) / (L - save) <= Wt / L) continue; double r = save / cw[c]; if (r > br) { br = r; bi = i; } }
        if (bi < 0) break; inT[t[bi]] = false; t.RemoveAt(bi); changed = true; }
      { double L = Len(t); int Wt = W(t);
        for (int c = 0; c < K; c++) { if (inT[c]) continue; int bj = -1; double bc = 1e18;
          for (int j = 0; j < t.Count; j++) { int a = t[j], b = t[(j+1)%t.Count]; double cost = C[a,c] + C[c,b] - C[a,b]; if (cost < bc) { bc = cost; bj = j; } }
          if (bj >= 0 && (Wt + cw[c]) / (L + bc) > Wt / L * 1.0001) { t.Insert(bj + 1, c); inT[c] = true; L += bc; Wt += cw[c]; changed = true; } } }
      TwoOpt(t); if (!changed) break; }
    Kept = t.Count; Weight = W(t);
    // taet linje i hele pixels, lukket
    var px = new List<double>(); var py = new List<double>(); foreach (int i in t) { px.Add(cx[i]); py.Add(cy[i]); }
    // to runder Chaikin: runde hjoerner i stedet for savtakker (ruten gaar stadig taet forbi hver klynge)
    for (int it = 0; it < Smooth; it++) { var qx = new List<double>(); var qy = new List<double>(); int n = px.Count;
      for (int i = 0; i < n; i++) { int j = (i+1) % n;
        qx.Add(0.75*px[i] + 0.25*px[j]); qy.Add(0.75*py[i] + 0.25*py[j]); qx.Add(0.25*px[i] + 0.75*px[j]); qy.Add(0.25*py[i] + 0.75*py[j]); }
      px = qx; py = qy; }
    var path = new List<int[]>();
    for (int i = 0; i < px.Count; i++) { int j = (i+1) % px.Count; double d = Math.Sqrt((px[j]-px[i])*(px[j]-px[i]) + (py[j]-py[i])*(py[j]-py[i])); int n = Math.Max(1, (int)Math.Ceiling(d));
      for (int k = 0; k < n; k++) { int x = (int)Math.Round(px[i] + (px[j]-px[i]) * k / n), y = (int)Math.Round(py[i] + (py[j]-py[i]) * k / n);
        path.Add(new[]{ Math.Max(0, Math.Min(w-1, x)), Math.Max(0, Math.Min(h-1, y)) }); } }
    return path; } }
'@
if ($Image) {
$Image = (Resolve-Path $Image).Path
if (-not $Out) { $Out = Split-Path $Image }
$dec = [System.Windows.Media.Imaging.BitmapDecoder]::Create([Uri]$Image, 'None', 'OnLoad')
$src = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($dec.Frames[0], [System.Windows.Media.PixelFormats]::Bgr32, $null, 0)
$w = $src.PixelWidth; $h = $src.PixelHeight; $stride = $w * 4
$px = New-Object byte[] ($stride * $h); $src.CopyPixels($px, $stride, 0)

# banneret (logo + overskrift) findes selv; -IgnoreAboveY/-HeaderRight tvinger et omraade oeverst til venstre i stedet
if ($IgnoreAboveY -gt 0) { $banner = @(0, $IgnoreAboveY, $HeaderRight, 0) } else { $banner = [RouteTrace]::Banner($px, $w, $h, $stride) }
if (-not $banner) { $banner = @(-1, -1, -1, 0) } else { "Banner ignoreret: y {0}-{1}, x 0-{2}" -f $banner[0], $banner[1], $banner[2] }
$mask = [RouteTrace]::Mask($px, $w, $h, $stride, $banner[0], $banner[1], $banner[2], $banner[3])
[RouteTrace]::Thin($mask)
[RouteTrace]::Prune($mask, 12)
$closed = $false
$path = [RouteTrace]::Trace($mask, 160, [ref]$closed)
if ($path.Count -lt 20) { throw "Fandt ingen groen rute i billedet ($($path.Count) punkter)." }
} else {
  # intet billede: et tomt "kort" i zonekortets format (1002 x 668, samme skala paa begge leder)
  if (-not $Out) { $Out = (Get-Location).Path }
  $w = 1002; $h = 668; $closed = $true; $path = $null
}

# fundsteder fra GatherMate2 (data-addon + egne fund), zonekoordinater 0..1
function Get-Nodes([string]$kind, [string]$nodeName) {
  $gm = Join-Path $WoW 'Interface\AddOns\GatherMate2'
  $const = Get-Content (Join-Path $gm 'Constants.lua') -Raw
  $m = [regex]::Match($const, '\["' + [regex]::Escape($nodeName) + '"\]\s*=\s*(?:\{\s*id\s*=\s*)?(\d+)')
  if (-not $m.Success) { throw "GatherMate2 kender ikke '$nodeName' (se navnene i GatherMate2\Constants.lua)." }
  $id = $m.Groups[1].Value
  $files = @((Join-Path $WoW "Interface\AddOns\GatherMate2_Data\Forever\$(if ($kind -eq 'herb') {'HerbalismData'} else {'MiningData'}).lua"))
  $files += Get-ChildItem (Join-Path $WoW 'WTF\Account\*\SavedVariables\GatherMate2.lua') -ErrorAction SilentlyContinue | ForEach-Object FullName
  $dbName = if ($kind -eq 'herb') { 'HerbDB' } else { 'MineDB' }
  $seen = @{}; $nodes = New-Object System.Collections.Generic.List[double[]]
  foreach ($f in $files) { if (-not (Test-Path $f)) { continue }
    $inDb = $false; $inZone = $false
    foreach ($l in [IO.File]::ReadLines($f)) {
      if ($l -match "^\w*$dbName = \{") { $inDb = $true; continue }
      if ($inDb -and $l -match '^\}\s*$') { $inDb = $false; continue }
      if (-not $inDb) { continue }
      if ($l -match "^\s*\[$MapID\] = \{") { $inZone = $true; continue }
      if ($inZone -and $l -match '^\s*\},?\s*$') { $inZone = $false; continue }
      if ($inZone -and $l -match "\[(\d+)\] = $id,") { $c = [int64]$matches[1]
        $key = [math]::Floor($c / 100); if ($seen[$key]) { continue }; $seen[$key] = 1
        $nodes.Add(@(([math]::Floor($c / 1e6) / 1e4), ([math]::Floor(($c % 1e6) / 100) / 1e4))) } } }
  if ($nodes.Count -lt 10) { throw "For faa fundsteder for '$nodeName' paa kort $MapID ($($nodes.Count))." }
  return ,$nodes
}

# alle urte-fundsteder paa kortet, uanset urt: hvor der vokser noget, er der land (til -LandFar)
function Get-AllNodes {
  $files = @((Join-Path $WoW 'Interface\AddOns\GatherMate2_Data\Forever\HerbalismData.lua'))
  $files += Get-ChildItem (Join-Path $WoW 'WTF\Account\*\SavedVariables\GatherMate2.lua') -ErrorAction SilentlyContinue | ForEach-Object FullName
  $seen = @{}; $all = New-Object System.Collections.Generic.List[double[]]
  foreach ($f in $files) { if (-not (Test-Path $f)) { continue }
    $inDb = $false; $inZone = $false
    foreach ($l in [IO.File]::ReadLines($f)) {
      if ($l -match '^\w*HerbDB = \{') { $inDb = $true; continue }
      if ($inDb -and $l -match '^\}\s*$') { $inDb = $false; continue }
      if (-not $inDb) { continue }
      if ($l -match "^\s*\[$MapID\] = \{") { $inZone = $true; continue }
      if ($inZone -and $l -match '^\s*\},?\s*$') { $inZone = $false; continue }
      if ($inZone -and $l -match '\[(\d+)\] = \d+,') { $c = [int64]$matches[1]
        $key = [math]::Floor($c / 100); if ($seen[$key]) { continue }; $seen[$key] = 1
        $all.Add(@(([math]::Floor($c / 1e6) / 1e4), ([math]::Floor(($c % 1e6) / 100) / 1e4))) } } }
  return ,$all
}

# billedpixel -> zonekoordinat (0..1)
$nodes = $null; $nodeKind = New-Object System.Collections.Generic.List[int]
$kinds = @(if ($Herb) { $Herb -split '\s*,\s*' | Where-Object { $_ } } elseif ($Ore) { $Ore -split '\s*,\s*' | Where-Object { $_ } })
if ($kinds.Count) {
  $nodes = New-Object System.Collections.Generic.List[double[]]
  for ($ki = 0; $ki -lt $kinds.Count; $ki++) { $got = Get-Nodes $(if ($Herb) {'herb'} else {'ore'}) $kinds[$ki]
    foreach ($nd in $got) { $nodes.Add($nd); $nodeKind.Add($ki) }
    if ($kinds.Count -gt 1) { "  {0}: {1} fundsteder" -f $kinds[$ki], $got.Count } }
  Add-Type -TypeDefinition @"
$GMFIT
"@
}
if ($nodes -and -not $Image) {
  $fox = 0.0; $foy = 0.0; $fsx = [double]$w; $fsy = [double]$h
  function ToZone($p) { [pscustomobject]@{ x = ($p[0] - $fox) / $fsx; y = ($p[1] - $foy) / $fsy } }
  $dist = [GmFit]::DistMap((New-Object 'System.Collections.Generic.List[int[]]'), $w, $h)   # ingen billedrute
  $calibrated = $true
} elseif ($nodes) {
  $nu = [double[]]($nodes | ForEach-Object { $_[0] }); $nv = [double[]]($nodes | ForEach-Object { $_[1] })
  $ru = New-Object System.Collections.Generic.List[double]; $rv = New-Object System.Collections.Generic.List[double]
  for ($i = 0; $i -lt $path.Count; $i += [math]::Max(1, [int]($path.Count / 50))) { $ru.Add($path[$i][0]); $rv.Add($path[$i][1]) }
  $dist = [GmFit]::DistMap($path, $w, $h)
  [GmFit]::Land = [LandMap]::Build($px, $w, $h, $stride, $banner[0], $banner[1], $banner[2], $banner[3])
  [GmFit]::BY0 = $banner[0]; [GmFit]::BY1 = $banner[1]; [GmFit]::BX1 = $banner[2]
  "Tilpasser ruten til $($nodes.Count) fundsteder fra GatherMate2 ..."
  $fit = [GmFit]::Search($dist, $w, $h, $nu, $nv, $ru.ToArray(), $rv.ToArray(), 300, 1400, (668.0 / 1002.0), 0.012)
  $fox, $foy, $fsx, $fsy = $fit[0], $fit[1], $fit[2], $fit[3]
  function ToZone($p) { [pscustomobject]@{ x = ($p[0] - $fox) / $fsx; y = ($p[1] - $foy) / $fsy } }
  $near = 0; foreach ($nd in $nodes) { $x = [int]($fox + $nd[0] * $fsx); $y = [int]($foy + $nd[1] * $fsy)
    if ($x -ge 0 -and $y -ge 0 -and $x -lt $w -and $y -lt $h -and $dist[$y * $w + $x] / $fsx -lt 0.02) { $near++ } }
  "Billedet -> zone: x = (px - {3:0.0}) / {4:0.0}, y = (py - {5:0.0}) / {6:0.0}" -f 0,0,0,$fox,$fsx,$foy,$fsy
  "Placering: {0} af {1} fundsteder ligger inden for 2 % af zonen fra ruten (score {2:0.000})" -f $near, $nodes.Count, $fit[4]
  $calibrated = $true
} elseif ($Ref.Count -eq 2) {
  # to referencepunkter "px,py=zx,zy" (zx,zy som i spillet, fx 51.5,28.0)
  $r = @()
  foreach ($s in $Ref) {
    $n = @($s -split '[=,]' | ForEach-Object { [double]::Parse($_.Trim(), [Globalization.CultureInfo]::InvariantCulture) })
    if ($n.Count -ne 4) { throw "Referencepunkt skal se ud som 'px,py=zx,zy', fik: $s" }
    $r += ,@($n[0], $n[1], ($n[2] / 100), ($n[3] / 100)) }
  $kx = ($r[1][2] - $r[0][2]) / ($r[1][0] - $r[0][0]); $ky = ($r[1][3] - $r[0][3]) / ($r[1][1] - $r[0][1])
  function ToZone($p) { [pscustomobject]@{ x = $r[0][2] + ($p[0] - $r[0][0]) * $kx; y = $r[0][3] + ($p[1] - $r[0][1]) * $ky } }
  $calibrated = $true
} else {
  if ($Crop.Count -eq 4) { $x0,$y0,$x1,$y1 = $Crop } else { $x0,$y0,$x1,$y1 = 0,0,$w,$h }
  function ToZone($p) { [pscustomobject]@{ x = ($p[0] - $x0) / ($x1 - $x0); y = ($p[1] - $y0) / ($y1 - $y0) } }
  $calibrated = $Crop.Count -eq 4
}

# lukket rute? (enderne moedes)
# ($closed: fra Trace)

# -Optimize: billedets rute bruges kun til at finde zonen og som "her kan man gaa"; selve ruten laegges gennem fundene
if ($Optimize) {
  if (-not $nodes) { throw "-Optimize kraever -Herb eller -Ore (fundene fra GatherMate2)." }
  $imgLen = 0.0; if ($path) { for ($i = 1; $i -lt $path.Count; $i++) { $imgLen += [math]::Sqrt([math]::Pow($path[$i][0]-$path[$i-1][0],2) + [math]::Pow($path[$i][1]-$path[$i-1][1],2)) } }
  # uden billede: mindst 60 % af fundene skal med (de fjerneste/dyreste udelades)
  $imgNear = if ($Image) { $near } else { [int][math]::Ceiling(0.6 * $nodes.Count) }
  $ox = New-Object System.Collections.Generic.List[double]; $oy = New-Object System.Collections.Generic.List[double]
  $nodePts = New-Object 'System.Collections.Generic.List[int[]]'
  foreach ($nd in $nodes) { $x = $fox + $nd[0] * $fsx; $y = $foy + $nd[1] * $fsy
    if ($x -ge 0 -and $y -ge 0 -and $x -lt $w -and $y -lt $h) { $ox.Add($x); $oy.Add($y); $nodePts.Add([int[]]@([int]$x, [int]$y)) } }
  $ndist = [GmFit]::DistMap($nodePts, $w, $h)
  $min = if ($MinNodes -gt 0) { $MinNodes } else { $imgNear }
  [OptRoute]::Far = $Far; [OptRoute]::Penalty = $Penalty; [OptRoute]::LandFar = $LandFar; [OptRoute]::Smooth = $Smooth
  if ($LandFar -gt 0) {
    $landPts = New-Object 'System.Collections.Generic.List[int[]]'
    foreach ($nd in (Get-AllNodes)) { $x = $fox + $nd[0] * $fsx; $y = $foy + $nd[1] * $fsy
      if ($x -ge 0 -and $y -ge 0 -and $x -lt $w -and $y -lt $h) { $landPts.Add([int[]]@([int]$x, [int]$y)) } }
    [OptRoute]::LandDist = [GmFit]::DistMap($landPts, $w, $h)
  }
  $path = [OptRoute]::Run($ox.ToArray(), $oy.ToArray(), $dist, $ndist, $w, $h, ($Radius * $fsx), $min)
  $closed = $true
  $dist = [GmFit]::DistMap($path, $w, $h)
  $near = 0; foreach ($nd in $nodes) { $x = [int]($fox + $nd[0] * $fsx); $y = [int]($foy + $nd[1] * $fsy)
    if ($x -ge 0 -and $y -ge 0 -and $x -lt $w -and $y -lt $h -and $dist[$y * $w + $x] / $fsx -lt 0.02) { $near++ } }
  $optLen = 0.0; for ($i = 1; $i -lt $path.Count; $i++) { $optLen += [math]::Sqrt([math]::Pow($path[$i][0]-$path[$i-1][0],2) + [math]::Pow($path[$i][1]-$path[$i-1][1],2)) }
  "Optimeret: {0} klynger af fund, {1} med paa ruten" -f [OptRoute]::Clusters, [OptRoute]::Kept
  if ($Image) { "  Billedets rute:  {0,4} fund paa {1,5:0} px  = {2:0.0} fund pr. 100 px" -f $imgNear, $imgLen, (100 * $imgNear / $imgLen) }
  else { "  Alle fund:       {0,4}  (mindst {1} skal med)" -f $nodes.Count, $imgNear }
  "  Optimeret rute:  {0,4} fund paa {1,5:0} px  = {2:0.0} fund pr. 100 px" -f $near, $optLen, (100 * $near / $optLen)
}

# jaevnt fordelte waypoints langs ruten
$cum = @(0.0); for ($i = 1; $i -lt $path.Count; $i++) {
  $cum += $cum[-1] + [math]::Sqrt([math]::Pow($path[$i][0]-$path[$i-1][0],2) + [math]::Pow($path[$i][1]-$path[$i-1][1],2)) }
$total = $cum[-1]; $n = [math]::Max(2, $Pins); $step = if ($closed) { $total / $n } else { $total / ($n - 1) }
$wp = @(); $j = 0
for ($k = 0; $k -lt $n; $k++) { $t = $k * $step; while ($j -lt $cum.Count - 1 -and $cum[$j] -lt $t) { $j++ }; $wp += ,$path[$j] }

# begynd ved punktet naermest Gadgetzan-hjoernet? Nej: generelt ved det oeverste punkt (nemt at finde)
$top = 0; for ($k = 1; $k -lt $wp.Count; $k++) { if ($wp[$k][1] -lt $wp[$top][1]) { $top = $k } }
if ($closed) { $wp = @($wp[$top..($wp.Count-1)]) + @(if ($top -gt 0) { $wp[0..($top-1)] }) }

$parts = for ($k = 0; $k -lt $wp.Count; $k++) {
  $z = ToZone $wp[$k]
  "{0},{1},{2},{3},{4} {5}/{6}" -f $MapID, $z.x.ToString('0.0000', [Globalization.CultureInfo]::InvariantCulture),
    $z.y.ToString('0.0000', [Globalization.CultureInfo]::InvariantCulture), $Color, $Name, ($k+1), $wp.Count }
$code = "OMPINS1:" + ($parts -join ";")
$base = Join-Path $Out ($Name -replace '[^\w-]', '_')
Set-Content -Path "$base-openmap-pins.txt" -Value $code -Encoding ascii

# hele linjen (til en senere tegne-addon): hver ~4. pixel som zonekoordinater
$inv = [Globalization.CultureInfo]::InvariantCulture
$line = for ($i = 0; $i -lt $path.Count; $i += 4) { $z = ToZone $path[$i]
  $z.x.ToString('0.0000', $inv) + "," + $z.y.ToString('0.0000', $inv) }
Set-Content -Path "$base-linje.txt" -Value ("$MapID|" + ($line -join ";")) -Encoding ascii

# ruten skrevet ind i addon'en RouteInk (Interface\AddOns\RouteInk\Routes.lua): /routeink draw <navn> i spillet
$rtDir = Join-Path $WoW 'Interface\AddOns\RouteInk'
if (-not $NoWrite -and (Test-Path $rtDir)) {
  $rtFile = Join-Path $rtDir 'Routes.lua'
  $luaName = $Name -replace '[\\"]', ''
  $lineNums = for ($i = 0; $i -lt $path.Count; $i += 3) { $z = ToZone $path[$i]; $z.x.ToString('0.0000', $inv); $z.y.ToString('0.0000', $inv) }
  $pinNums = for ($k = 0; $k -lt $wp.Count; $k++) { $z = ToZone $wp[$k]; "{" + $z.x.ToString('0.0000', $inv) + "," + $z.y.ToString('0.0000', $inv) + "}" }
  $entry = 'R["' + $luaName + '"] = { map = ' + $MapID + ', closed = ' + $(if ($closed) {'true'} else {'false'}) +
    ', color = ' + $Color + ', ink = 4, size = 2, line = {' + ($lineNums -join ',') + '}, pins = {' + ($pinNums -join ',') + '} }'
  $head = @('-- Written by billede-til-rute.ps1: one route per line. Do not edit by hand, run the script again.',
            'RouteInkRoutes = RouteInkRoutes or {}', 'local R = RouteInkRoutes')
  $keep = @(); if (Test-Path $rtFile) { $keep = @(Get-Content $rtFile | Where-Object { $_.StartsWith('R["') -and -not $_.StartsWith('R["' + $luaName + '"]') }) }
  Set-Content -Path $rtFile -Value ($head + $keep + $entry) -Encoding ascii
  $statsScript = Join-Path $PSScriptRoot 'rute-stats.ps1'
  if (Test-Path $statsScript) { & $statsScript -WoW $WoW | Out-Null }   # urter langs ruterne, til /ri stats og /ri top
  $rtNote ="RouteInk:     '$luaName' gemt i addon'en. I spillet: /reload, derefter /routeink draw $luaName og /reload"
} else { $rtNote = "RouteInk:     addon'en findes ikke i $rtDir (springes over)" }

# kontrolbillede: fundet linje (roed) og waypoints (blaa med nummer)
$bmp = New-Object System.Drawing.Bitmap($w, $h)
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
if ($Image) {
  $ms = New-Object System.IO.MemoryStream; $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
  $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($src)); $enc.Save($ms); $ms.Position = 0
  $gfx.DrawImage([System.Drawing.Image]::FromStream($ms), 0, 0, $w, $h)
} else { $gfx.Clear([System.Drawing.Color]::FromArgb(40, 40, 40)) }
foreach ($p in $path) { $bmp.SetPixel($p[0], $p[1], [System.Drawing.Color]::Red) }
if ($nodes) {
  # GatherMate2's fundsteder og zonens kant (stiplet), som de ligger efter tilpasningen; en farve pr. urt
  $pal = @('Cyan','Yellow','Magenta','Lime','Orange','White','DeepSkyBlue','Pink')
  for ($i = 0; $i -lt $nodes.Count; $i++) { $nd = $nodes[$i]; $x = $fox + $nd[0] * $fsx; $y = $foy + $nd[1] * $fsy
    $br = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromName($pal[$nodeKind[$i] % $pal.Count]))
    $gfx.FillEllipse($br, [float]($x - 2.5), [float]($y - 2.5), 5, 5) }
  if ($kinds.Count -gt 1 -or -not $Image) { $lf = New-Object System.Drawing.Font('Arial', 10, [System.Drawing.FontStyle]::Bold)
    $gfx.DrawString("$Name  (kort $MapID)", $lf, [System.Drawing.Brushes]::White, 8, 6)
    for ($ki = 0; $ki -lt $kinds.Count; $ki++) { $br = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromName($pal[$ki % $pal.Count]))
      $gfx.DrawString($kinds[$ki], $lf, $br, 8, 26 + 18 * $ki) } }
  $dash = New-Object System.Drawing.Pen([System.Drawing.Color]::Cyan, 1); $dash.DashStyle = 'Dash'
  $gfx.DrawRectangle($dash, [float]$fox, [float]$foy, [float]$fsx, [float]$fsy)
}
$font = New-Object System.Drawing.Font('Arial', 8, [System.Drawing.FontStyle]::Bold)
for ($k = 0; $k -lt $wp.Count; $k++) { $p = $wp[$k]
  $gfx.FillEllipse([System.Drawing.Brushes]::Blue, $p[0]-4, $p[1]-4, 8, 8)
  $gfx.DrawString("$($k+1)", $font, [System.Drawing.Brushes]::White, $p[0]+4, $p[1]-6) }
$bmp.Save("$base-kontrol.png", [System.Drawing.Imaging.ImageFormat]::Png)

if (-not $calibrated) { "ADVARSEL: ikke kalibreret - koordinaterne antager at billedet er hele zonekortet. Brug -Ref." }
"Rute: {0} pixels lang, {1}, {2} waypoints" -f [int]$total, $(if ($closed) {'lukket loop'} else {'aaben'}), $wp.Count
"Pin-kode:     $base-openmap-pins.txt"
"Linje:        $base-linje.txt"
"Kontrolbillede: $base-kontrol.png"
$rtNote








