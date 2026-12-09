# RouteInk: funktioner

## Formål

RouteInk **tegner de bedste farmruter ind på dit kort**. Det gælder Blizzards verdenskort og minimap, uden at du behøver et kort-addon. Ruterne **rangeres efter guld pr. time**: de items, ruten giver i timen, ganget med prisen i auktionshuset. Prisen findes både som den **nuværende** og den **generelle**, så du kan se, om det betaler sig at farme lige nu.

Alt andet støtter de to ting. Det gælder målinger, import og eksport og integrationer med andre addons.

Status:
- ✅ findes og virker som før
- 🆕 ny i 0.2.0
- 🔜 planlagt
- 💡 idé, ikke besluttet

## 1. Tegning på kortet

| | Funktion |
|---|---|
| 🆕 | **Egen tegning på verdenskortet.** RouteInk tegner selv ruten som en linje med waypoint-markører på Blizzards kort. Kræver intet kort-addon. |
| 🆕 | Ruten vises også på kontinentkortet (kan slås fra). |
| 🆕 | **OpenMap:** ruten tegnes også på OpenMaps samlede kort, når OpenMap er slået til (via OpenMapAPI). |
| 🆕 | Rutens navn ved startpunktet på verdenskortet (kan slås fra). |
| ✅ | Minimap: ruterne i den zone, du er i, som en linje omkring dig. Tager højde for roterende minimap. |
| 🆕 | Farve pr. rute med farvevælger, standardfarve og linjetykkelse. |
| 🆕 | Vis eller skjul en rute med ét klik i rutelisten. Slår igennem med det samme, uden `/reload`. |
| 🆕 | Valgfrit: skriv også ruten ind som OpenMap-pen og -pins, som før. Det kræver `/reload`. |
| 🆕 | Knap i OpenMaps menu, der viser eller skjuler RouteInks linjer. |
| 🆕 | **TomTom:** send rutens waypoints til TomTom, så du får en pil at følge. |
| 🔜 | Pile på linjen, der viser kørselsretningen. Nummererede waypoints. |
| 🔜 | Linjen også synlig på OpenMaps kampvisning. I dag forsvinder den i kamp, når OpenMap viser kortet. |
| 💡 | Fremhæv det stykke af ruten, du er på, og det næste waypoint. |

## 2. Rangering: guld pr. time

| | Funktion |
|---|---|
| ✅ | Estimat pr. rute: længde i yards, fundsteder pr. urt inden for 50 yards og omvejen ud til dem. |
| ✅ | Estimatet bygger på gæt, du kan ændre: andel aktive fundsteder (15 %), urter pr. plukning (2), respawn (5 min) og sekunder pr. plukning (6 s på mount, 3 s til fods). |
| ✅ | Tre hastigheder: til fods, 60 % mount og 100 % mount. |
| ✅ | Kun urter, din Herbalism-skill kan plukke, tæller med. Skill læses automatisk eller sættes i hånden. |
| 🆕 | Skill læses nu på Forever-måden (GetProfessions), så den ikke længere viser "?". |
| 🆕 | **Anbefalet level** for hver rute: toppen af zonens levels, så monstrene ikke stopper dig hele tiden. Står i listen (kan sorteres), på rutens kort og i `/ri top`. Rødt under zonens level, orange under det anbefalede. |
| 🆕 | Beløb vises med spillets guld-, sølv- og kobberikoner i stedet for g, s og c. |
| 🆕 | **Hvilke urter kan betale sig**: flueben eller kryds ved hver urt på ruten. En urt samles, når tiden den tager tjener mere end ruten i snit (pris nu); ellers køres forbi, og guld i timen regner kun med dem, der kan betale sig. Klik på en urt for selv at bestemme: altid, aldrig eller RouteInks valg. |
| 🆕 | **Farm mode** (`/ri farm`, en tast eller midterklik på minimap-knappen): Blizzards minimap stort og gennemsigtigt midt på skærmen med ruterne på, ligesom FarmHud. Størrelse, gennemsigtighed og højde under Settings. Kun kortet vises: minimap-ringen og andre addons' knapper skjules, mens du farmer. Kan også slås til fra vinduets menu og fra run-vinduet. |
| 🆕 | **Glimt på urterne** under farm mode eller en tur: den urt, din Interact-tast ville samle (inden for 15 yards), glimter. Blå: kan betale sig. Grå: RouteInk springer den over. Rød: din Herbalism er for lav. Bruger spillets soft targeting som [Lueur](https://www.curseforge.com/wow/addons/lueur), men kun mens du farmer, aldrig i kamp og kun navneplader på urter. Dine egne indstillinger sættes tilbage bagefter, også efter et crash. Problemet med self-cast fra ForeverLootSparkles er ikke prøvet. |
| 🆕 | **To priser:** *nu* og *generelt*. Nu er TSM `DBMinBuyout` (eller Auctionators seneste scan). Generelt er TSM `DBMarket`. Begge kilder kan ændres. |
| 🆕 | Ruteliste med g/t nu, g/t generelt, forskellen i procent, urter i timen og omgangstid. Sortér ved at klikke på kolonnerne. |
| 🆕 | Filtre: søg på navn eller urt, kun ruter i din zone, skjul ruter uden noget, du kan plukke. |
| ✅ | Målte runs vises ved siden af gættet, og RouteInk regner ud, hvilken aktiv-andel der passer til målingen. |
| 🔜 | **Mining:** malm-ruter med samme rangering ud fra GatherMate2's mining-data. |
| 🆕 | Fundsteder regnes ud i spillet for din egen kopi af en rute: talt i GatherMate2's data, når det er der, ellers et skøn ud fra ruten, den kom fra (står som skøn på kortet). |
| 🔜 | Regn fundsteder ud i spillet fra GatherMate2 for importerede og optagede ruter, så de kan rangeres uden PowerShell-scriptet. |
| 🔜 | Egen pris pr. item, der går forud for TSM og Auctionator. |
| 💡 | Advarsel, når zonens level ligger langt over dit eget. |
| 💡 | Brug målte runs til automatisk at justere gættene for hver zone. |

## 3. Måling

| | Funktion |
|---|---|
| ✅ | Mål et rigtigt run: plukninger, urter og guld i timen. |
| ✅ | Respawn-log: alle plukninger gemmes med sted og tid. RouteInk viser, hvor længe der gik, før samme sted gav en urt igen (pr. zone og urt). |
| 🆕 | Fanen **Måling**: start og stop for den valgte rute, live-tal, målte runs og respawn-tabel med filter. |
| 🆕 | Nulstil målinger og respawn-loggen (med bekræftelse). |
| 🔜 | Respawn-målinger brugt direkte i estimatet i stedet for gættet på 5 minutter. |

## 4. Ruter: lav, importér og del

| | Funktion |
|---|---|
| ✅ | 48 indbyggede urteruter, blandt dem den bedste zone for hver urt. |
| ✅ | PowerShell-scripts, der laver ruter ud fra billeder eller GatherMate2-data og regner fundsteder ud (`tools/`). |
| 🆕 | **Import og eksport som tekst** (`RINK1:`). En rute bliver til en kort streng med linje, waypoints og fundsteder, så den kan rangeres hos modtageren. Flere ruter kan sættes ind på én gang. |
| 🆕 | Importerede ruter gemmes pr. konto og kan slettes igen. |
| 🔜 | **Optag en rute i spillet:** rid den, og RouteInk gemmer linjen. |
| 🆕 | **Ret en rute på verdenskortet** (*Edit route* på rutens kort): træk et punkt, klik på et + mellem to punkter for at indsætte et, højreklik for at slette et, og fortryd. Gem lægger resultatet som din egen kopi, "<rute> (mine)", der tegnes i stedet for den indbyggede, som er uændret. Save og Cancel står i en lille bjælke både på kortet og på rutens kort. |
| 🔜 | Tegn en helt ny rute fra bunden på kortet. |
| 🔜 | Importér OpenMap-pinkoder (`OMPINS1:`) som rute. |

## 5. Brugerflade

| | Funktion |
|---|---|
| 🆕 | **Hovedvindue** (`/ri`, minimap-knappen eller addon-menuen) i SKEasyFishing-stil: mørkt og fladt, menu i venstre side med *Routes*, *Measure*, *Import / Export* og *Settings*, talfelter (now, market, lap) for den valgte rute. |
| 🆕 | Blå accentfarve, så den ikke forveksles med grøn for en stigende pris. |
| 🆕 | Indstillinger med skydeknapper og en grå hjælpelinje under hver, plus-minus-felter og valgknapper. |
| 🆕 | RouteInk under Options › AddOns åbner vinduet på *Settings*. Samme indstillinger står der også, og de ruller i stedet for at løbe ud over kanten. |
| 🆕 | Et lille live-vindue under måling af en runde: en timer, den samlede værdi af alt, du har lootet (auktionshusets pris nu), og en kort liste over tingene og deres værdi. Ingen live guld i timen, for det faldt hele tiden mellem urterne. Kan slås fra. |
| 🆕 | Minimap-knap, der kan flyttes og slås fra. Venstreklik åbner vinduet, højreklik slår linjerne til og fra. |
| 🆕 | Ikon i addon-menuen ved minimappet. |
| ✅ | Alle slash-kommandoer virker stadig (`/ri help`). |
| 🔜 | Tastaturgenvej, der åbner vinduet. |
| 💡 | Oversættelse til dansk og tysk. |

## Kendte begrænsninger

- Intet er afprøvet i spillet før 0.2.0. Fejl viser sig som Lua-fejl, og det er dem, testen skal fange.
- Estimatet bygger på gæt, indtil du har målt runs.
- Terræn er ikke regnet med i rutelængden.
- På OpenMaps kampvisning er RouteInks linje skjult.
