# Bedste urteruter i WoW Forever

Undersøgt 9. december 2026, for en Horde-karakter på level 44 på PvP-Horde-realmen.

## Hurtigt svar

1. **Firebloom: farm i Searing Gorge, ikke i Tanaris.** Tanaris og Searing Gorge har lige mange spawn-punkter (111 hver), men Searing Gorge er cirka en niendedel så stor. En rute der giver Searing Gorge cirka 2,5 gange så mange Firebloom pr. ridt strækning.
2. **Burning Steppes har ingen Firebloom i WoW Forever eller Classic.**
   - Der er 0 spawn-punkter i dine GatherMate2-data.
   - Wowhead viser kun Searing Gorge, Tanaris, Blasted Lands og Badlands.
   - Guiden der nævner Burning Steppes (wow-professions), gælder ifølge siden selv retail og MoP Classic, ikke WoW Forever.
3. **Flest urter i alt lige nu: Swamp of Sorrows.** Zonen har 33 spawn-punkter pr. 1000 yards rute. Det er næsten dobbelt så mange som nummer to.
   - Zonen er level 35–45, og Horde har Stonard midt i zonen.
   - Urter: Blindweed, Liferoot, Goldthorn, Khadgar's Whisker, Fadeleaf (plus Kingsblood).
4. **Mest guld pr. strækning: Blasted Lands**, med Gromsblood, Firebloom og Sungrass. Zonen ligger lige syd for Swamp of Sorrows, så de to kan køres som én tur.

## Sådan er det målt

- **Data:** Dine egne GatherMate2-data, som du ser dem i spillet (importeret fra GatherMate2_Data). Til hver zone og urt har jeg lagt den korteste rundtur gennem alle spawn-punkter. Bagefter har jeg fjernet de punkter, der koster mest vej, indtil 60 % er tilbage. Det giver "kerneruten". Tallet er **spawn-punkter pr. 1000 yards kernerute**.
- **Afstande:** I yards, ud fra Classic-zonernes størrelse, så små og store zoner kan sammenlignes.
- **Priser:** Fra TSM's AuctionDB for din realm (PvP-Horde), hentet 9. december kl. 10.18. Det er market value i silver pr. stk.
- **Tid:** Ridetid er beregnet med 60 % mount (11,2 yards/s) og uden stop.
- Analysen er gemt i [zone-analysis.ps1](../tools/zone-analysis.ps1), og alle tal ligger i [zone-counts-all.csv](data/zone-counts-all.csv).

**Vigtigt forbehold:** Et spawn-punkt er et sted, hvor urten *kan* stå. Der er ikke en urt på hvert punkt på samme tid. En Wowhead-kommentar fra Classic har talt efter i Desolace: 15 punkter med Gromsblood, højst 3 oppe ad gangen, og 15–20 minutter før en plukket urt kommer igen. Tallene her rangerer zonerne mod hinanden, men de er ikke urter i timen.

## Firebloom (skill 205, 22 s pr. stk.)

| Zone | Zonens level | Spawn-punkter | Pr. 1000 yd | Kernerute | Ridetid |
|---|---|---|---|---|---|
| **Searing Gorge** | 45–50 | 111 | **14,8** | 86 punkter på 5.800 yd | ca. 9 min |
| Blasted Lands | 45–55 | 30 | 12,8 | 18 punkter på 1.400 yd | ca. 2 min |
| Tanaris | 40–50 | 111 | 6,0 | 82 punkter på 13.700 yd | ca. 20 min |
| Badlands | 35–45 | 25 | 6,0 | 18 punkter på 3.000 yd | ca. 5 min |
| Burning Steppes | 50–58 | **0** | – | – | – |

Det siger kommentarer og guides:
- På Wowhead (Classic) skriver én om Searing Gorge: "much better than either Blasted Lands or Burning Steppes". En anden skriver, at Firebloom ofte står 2–3 sammen der.
- Wowhead for Forever tæller 120 i Searing Gorge, 116 i Tanaris, 30 i Blasted Lands og 26 i Badlands.
- I Forever giver 8 % af Firebloom-plukkene også en **Rosecap**, en af de nye sjældne urter. Det er en ekstra bonus.
- Ifølge wow-professions er Searing Gorge så lille, at man kommer til at vente på respawn, mens Tanaris er stor nok til, at man ikke gør. Siden skriver, at Firebloom kommer igen efter 5–8 minutter, men den side gælder retail.
- Metabot regner med 83 Firebloom i timen i Searing Gorge. Siden har dog modstridende tal, så tag det med et gran salt.

**Anbefaling:** Brug Searing Gorge som fast rute. Hvis zonen er tom eller fuld af andre spillere, så tag Tanaris, som er sikrere ved level 44 og har færre konkurrenter.

## Flest urter i alt (alle urter fra skill 150 og op)

| Zone | Level | Urter | Pr. 1000 yd | Silver pr. 1000 yd | Snitpris |
|---|---|---|---|---|---|
| **Swamp of Sorrows** | 35–45 | Blindweed, Liferoot, Goldthorn, Khadgar's, Fadeleaf | **32,8** | 553 | 19 s |
| **Blasted Lands** | 45–55 | Gromsblood, Firebloom, Sungrass | 20,8 | **656** | 36 s |
| Hinterlands | 40–50 | Purple Lotus, Sungrass, Ghost Mushroom, Goldthorn m.fl. | 19,4 | 358 | 22 s |
| Alterac | 30–40 | Goldthorn, Khadgar's, Wintersbite m.fl. | 19,3 | 184 | 12 s |
| Western Plaguelands | 51–58 | Plaguebloom, Arthas' Tears, Dreamfoil m.fl. | 17,7 | 523 | 31 s |
| Badlands | 35–45 | Firebloom, Goldthorn, Khadgar's m.fl. | 16,5 | 145 | 12 s |
| Stranglethorn | 30–45 | Goldthorn, Khadgar's, Liferoot m.fl. | 16,2 | under 115 | 9 s |
| Felwood | 48–55 | Gromsblood, Dreamfoil, Plaguebloom m.fl. | 15,9 | 531 | 35 s |
| Eastern Plaguelands | 53–60 | Plaguebloom, Dreamfoil m.fl. | 15,6 | 384 | 28 s |
| Searing Gorge | 45–50 | kun Firebloom | 14,8 | 304 | 22 s |
| Burning Steppes | 50–58 | Dreamfoil, Silversage, Sansam, Black Lotus | 13,6 | 245 | 21 s |
| Tanaris | 40–50 | Firebloom, Purple Lotus | 7,6 | 120 | 18 s |

Det siger kommentarerne om Swamp of Sorrows:
- "120 blindweed … 60 liferoot … 30 kingblood … 40 whiskers" på cirka halvanden time. Det svarer til omkring 170 urter i timen.
- Andre kalder Blindweed "ridiculously common" der.
- Én klager over, at der kun kom 2–3 nye urter hver 20. minut. Det viser, at konkurrence betyder meget.

Det siger kommentarerne om Blasted Lands:
- "about 30 an hour" Gromsblood med en god rute, plus Firebloom og Sungrass.
- På Wowhead har en spiller lagt koordinater ud til alle 26 Gromsblood-punkter.

**Enkelturter med højst værdi pr. strækning:** Ghost Mushroom i Hinterlands (70 s pr. stk., hulen Skulk Rock) og Blindweed i Swamp of Sorrows. Derefter kommer Gromsblood i Blasted Lands.

## Hvad level 44 betyder

- **Gå i gang nu:** Swamp of Sorrows (35–45) er lige til dit level. Zonen har Horde-byen Stonard og giver flest urter. Hinterlands (40–50, Revantusk Village) og Tanaris (40–50) er også sikre.
- **Med forsigtighed:** Searing Gorge (45–50) har mange Dark Iron-dværge og elementaler tæt på urterne. Blasted Lands (45–55) er lavest i den nordlige del, og Alliance holder til ved Nethergarde Keep. Begge zoner er "contested" på en PvP-realm.
- **Fra cirka level 50:** Felwood, Western Plaguelands, Un'Goro, Azshara og Eastern Plaguelands. Her er snitprisen højest (28–35 s), men mobs er 48–60.
- **Herbalism-skill sætter grænsen for, hvad du kan plukke:** Firebloom kræver 205, Purple Lotus 210, Sungrass 230, Blindweed 235, Ghost Mushroom 245 og Gromsblood 250. Indtil du har 235, giver Swamp of Sorrows mest Liferoot, Goldthorn og Khadgar's.

## Min anbefaling

1. **Fast tur nu:** Swamp of Sorrows hele vejen rundt, og fortsæt sydpå ind i Blasted Lands, når du har 250 skill (eller 205 for Firebloom og 230 for Sungrass).
2. **Firebloom alene:** Searing Gorge, med Tanaris som reserve.
3. **Fra level 50:** Felwood og Western Plaguelands, senere Eastern Plaguelands.

## Pr. time (RouteInk: `/ri top` og `/ri stats`)

Tallene er gæt, indtil du har målt en runde selv. Modellen antager følgende:
- 15 % af fundstederne har en urt, når du kommer forbi.
- Hver urt giver 2 stk.
- Hver urt koster 6 sekunder, når du er på mount: du sidder af, plukker, looter og sidder op igen. Til fods koster den 3 sekunder.
- Respawn er 5 minutter. Det sætter loft over, hvor meget en meget kort rute kan give.
- Priserne er TSM's market value på PvP-Horde.

Kun fundsteder højst 50 yards fra linjen er talt med. Black Lotus er udeladt.

Tabellen gælder for skill 235. Til sammenligning ligger Blasted Lands Mix øverst med 83 g/t ved skill 300, fordi Gromsblood så tæller med.

| Rute | Fundsteder du kan plukke | Til fods g/t | 60 % mount: omgang | 60 % urter/t | 60 % g/t | 100 % g/t |
|---|---|---|---|---|---|---|
| Blindweed Opt (Swamp) | 269 | 58 | 14 min | 338 | 74 | 87 |
| Blindweed (Swamp) | 222 | 49 | 13 min | 305 | 64 | 76 |
| Swamp of Sorrows Mix | 406 | 46 | 22 min | 337 | 60 | 70 |
| Firebloom Searing Gorge | 101 | 30 | 9 min | 194 | 43 | 52 |
| Sungrass Opt (Hinterlands) | 126 | 30 | 11 min | 200 | 42 | 51 |
| Hinterlands Mix | 121 | 24 | 11 min | 191 | 34 | 41 |
| Blasted Lands Mix | 43 | 21 | 6 min | 134 | 32 | 36 |

Det mest usikre tal er andelen af fundsteder, der har en urt. Kør `/ri start <rute>` og `/ri stop` en gang. Så viser `/ri stats`, hvilken andel der passer med det, du faktisk plukkede, og du kan rette den med `/ri set active <procent>`.

## Alle urter, én for én

Målingen er lavet på samme måde som for Firebloom:
- Fundsteder fra GatherMate2's Forever-data og dine egne fund.
- Ruten er den bedste kerne-rute gennem fundstederne, og zonerne er sorteret efter fundsteder pr. 1000 yards af den rute.
- **Pris:** TSM's market value på PvP-Horde.
- **Rute i RouteInk:** Ruten til den bedste zone, som du kan tegne med `/ri draw <navn>`.

ByteTavern sorterer i stedet efter hvor mange fundsteder, der er i alt. Derfor vinder store zoner som Barrens, Stranglethorn og Feralas hos dem, men de er tyndere at ride i.

| Urt (skill) | Pris | Bedste zone (mob-level) | Pr. 1000 yd | Også gode | ByteTavern | Rute i RouteInk |
|---|---|---|---|---|---|---|
| Peacebloom (1) | 2 s | Elwynn (1–10) | 17,5 | Mulgore, Durotar | Teldrassil, Tirisfal | Peacebloom Elwynn |
| Silverleaf (1) | 1 s | Loch Modan (10–20) | 21,6 | Silverpine, Tirisfal | Tirisfal, Teldrassil | Silverleaf Loch Modan |
| Earthroot (15) | 2 s | Dun Morogh (1–10) | 18,5 | Redridge, Mulgore | Tirisfal, Teldrassil | Earthroot Dun Morogh |
| Mageroyal (50) | 3 s | Loch Modan (10–20) | 17,2 | Silverpine, Redridge | Barrens | Mageroyal Loch Modan |
| Briarthorn (70) | 3 s | Silverpine (10–20) | 20,6 | Redridge, Loch Modan | Barrens (Silverpine bedre at ride) | Briarthorn Silverpine |
| Stranglekelp (85) | 5 s | Wetlands (20–30) | 16,7 | Hillsbrad, Desolace | Stranglethorn-kysten | Stranglekelp Wetlands |
| Bruiseweed (100) | 1 s | Redridge (15–25) | 14,6 | Silverpine, Loch Modan | Barrens, Stonetalon | Bruiseweed Redridge |
| Wild Steelbloom (115) | 1 s | Arathi (30–40) | 11,5 | Hillsbrad, Wetlands | Stranglethorn, Arathi | Wild Steelbloom Arathi |
| Grave Moss (120) | 18 s | Desolace (30–40) | 11,4 | Duskwood | Desolace | Grave Moss Desolace |
| Kingsblood (125) | 5 s | Alterac (30–40) | 16,6 | Arathi, Hillsbrad | Stranglethorn, Ashenvale | Kingsblood Alterac |
| Liferoot (150) | 5 s | Desolace (30–40) | 15,8 | Swamp of Sorrows | Stranglethorn, Dustwallow | Liferoot Desolace |
| Fadeleaf (160) | 10 s | Swamp of Sorrows (35–45) | 17,2 | Badlands, Stranglethorn | Dustwallow | Fadeleaf Swamp |
| Goldthorn (170) | 10 s | Alterac (30–40) | 16,0 | Badlands, Swamp | Stranglethorn, Feralas | Goldthorn Alterac |
| Khadgar's Whisker (185) | 8 s | Arathi (30–40) | 15,3 | Swamp, Alterac | Stranglethorn, Feralas | Khadgar's Whisker Arathi |
| Wintersbite (195) | 27 s | Alterac (30–40) | 23,4 | (kun Alterac) | Alterac | Wintersbite Alterac |
| Firebloom (205) | 22 s | Searing Gorge (45–50) | 18,1 | Blasted Lands, Badlands | Tanaris | Firebloom Searing Gorge |
| Purple Lotus (210) | 10 s | Hinterlands (40–50) | 17,2 | Azshara, Feralas | Feralas | Purple Lotus Hinterlands |
| Arthas' Tears (220) | 32 s | WPL (51–58) | 7,3 | EPL, Felwood | EPL, WPL | Arthas' Tears WPL |
| Sungrass (230) | 25 s | Hinterlands (40–50) | 14,5 | Blasted Lands, WPL | Feralas, Azshara | Sungrass Opt |
| Blindweed (235) | 34 s | Swamp of Sorrows (35–45) | 24,1 | Un'Goro | Swamp of Sorrows | Blindweed Opt |
| Ghost Mushroom (245) | 71 s | Hinterlands (40–50) | 20,2 | (kun Hinterlands) | Hinterlands, Skulk Rock-hulen | Ghost Mushroom Hinterlands |
| Gromsblood (250) | 52 s | Desolace (30–40) | 16,3 | Blasted Lands, Felwood | Felwood, Blasted Lands | Gromsblood Desolace |
| Golden Sansam (260) | 22 s | Un'Goro (48–55) | 7,5 | Azshara, Burning Steppes | Azshara, Un'Goro | Golden Sansam Ungoro |
| Dreamfoil (270) | 47 s | EPL (53–60) | 7,9 | Un'Goro, Burning Steppes | Azshara, EPL | Dreamfoil EPL og Dreamfoil Opt (Azshara) |
| Mountain Silversage (280) | 18 s | Winterspring (55–60) | 6,1 | Burning Steppes, EPL | Winterspring | Mountain Silversage Opt |
| Plaguebloom (285) | 30 s | WPL (51–58) | 13,9 | EPL, Felwood | EPL | Plaguebloom WPL og Plaguebloom Opt (EPL) |
| Icecap (290) | 18 s | Winterspring (55–60) | 9,4 | (kun Winterspring) | Winterspring | Icecap Opt |
| Black Lotus (300) | 15,55 g | Burning Steppes (50–58) | 7,0 | Silithus, Winterspring | Den roligste af fire zoner | Black Lotus Burning Steppes |

**Fleks-ruter:** Tre nye ruter samler alle urter i en zone på 30–40: Alterac Mix, Arathi Mix og Desolace Mix. De passer til dit level.

**Forever-urter:** Demonsage og Marefoil kræver 300 skill og vokser efter alt at dømme kun i Mount Hyjal. Zonens størrelse kendes ikke, så de er ikke målt her.

**Pr. time med RouteInk's antagelser** (60 % mount, 15 % aktive fundsteder, 2 urter pr. plukning):

| Din skill | De bedste ruter (g/t) |
|---|---|
| 200 | Wintersbite Alterac 46, Alterac Mix 26, Goldthorn Alterac 24, Fadeleaf Swamp 19, Kingsblood Alterac 19 |
| 235 | Blindweed Opt 74, Blindweed 64, Fadeleaf Swamp 60, Swamp of Sorrows Mix 60, Wintersbite Alterac 46, Firebloom Searing Gorge 43 |
| 300 | Ghost Mushroom Hinterlands 102, Blasted Lands Mix 83, Hinterlands Mix 76, Blindweed Opt 74, Sungrass Opt 63, Dreamfoil EPL 63 |

**Forbehold:**
- **Korte ruter:** Wintersbite Alterac, Fadeleaf Swamp og Ghost Mushroom Hinterlands tager under 5 minutter pr. omgang, så det er respawn-tiden, der sætter loftet for dem. Deres tal er de mest usikre. Mål dem med `/ri respawn` og `/ri start` / `/ri stop`.
- **Ghost Mushroom:** Den vokser i Skulk Rock-hulen, hvor den flade kortafstand ikke passer.
- **Fadeleaf Swamp:** Ruten går gennem den tætte del af Swamp of Sorrows og får derfor Blindweed og Liferoot med.

## Respawn i WoW Forever (undersøgt 9. december 2026)

**Kort sagt:** Blizzard har ikke oplyst nogen respawn-tider for urter i Forever, og ingen har målt dem ordentligt. Spillerne er dog enige om, at almindelige urter kommer hurtigere tilbage end i Classic, især i lave zoner.

**Det officielle:**
- **1. oktober (beta):** Respawn blev sat op for "creatures and objects" i Hillsbrad, Ashenvale, Wetlands, Duskwood og Thousand Needles. Urter er ikke nævnt direkte.
- **2. november (op til lanceringen):** Respawn blev justeret i "many different areas". Den er hurtigst i startzonerne og bliver langsommere, jo højere zonen er. Blizzard skriver, at de lave zoner sættes ned til "more typical rates", når lanceringsrushet er overstået. Der er ikke givet nogen dato.
- **Hotfixes indtil 8. december:** Spawn-raten for Spectral Iron Ore er sat op, og nogle mobs respawner hurtigere. Der er intet om urter.
- **Ingen tider:** Ingen af noterne giver tider i minutter.

**Det spillerne siger (EU- og US-forum, 30. nov. til 5. dec.):**
- **Lave zoner:** I Wetlands kommer Grave Moss igen "like a minute after" (cirka et minut efter), den er plukket. Den samme spiller skriver, at der i Classic typisk var 0–1 plante oppe pr. område.
- **Almindelige urter generelt:** De kommer igen "on relatively short intervals in pre-defined spots" (med ret korte mellemrum på faste steder).
- **Felwood:** En spiller tjener 45–50 g/t på at ride runder.
- **Black Lotus:** Højst én eller to pr. zone ad gangen. Spillerne gætter på alt fra 10–15 minutter til 40–60 minutter mellem spawns. Ingen af gættene er målt.
- **Pris:** Fordi urterne er så rigelige, er priserne faldet. En tråd hedder ligefrem "Herbs are worthless".

**Hvad det betyder for ruterne:**
- **Respawn-loftet:** Ruterne her tager 6–22 minutter pr. omgang med 60 % mount. Hvis urterne i niveau 35–55-zoner kommer igen på nogle få minutter, bremser respawn ikke en hel omgang. Standardværdien på 5 minutter i RouteInk betyder derfor kun noget for meget korte ruter.
- **Det der faktisk betyder noget:** Andelen af fundsteder med en urt, når du kommer forbi. Hurtig respawn gør den højere, men andre spillere trækker den ned igen. Den kan kun måles i spillet.
- **Prisen:** Hvis Blizzard sætter respawn ned, vil priserne sandsynligvis stige igen.

**Mål det selv:** RouteInk gemmer nu hver urt, du plukker: sted, urt og tidspunkt. Det sker altid, også uden `/ri start`. `/ri respawn` viser for hver zone og urt, hvor lang tid der gik, før det samme sted (inden for 10 yards) gav den samme urt igen. Det er en øvre grænse, fordi urten kan have stået klar før du kom forbi. Tallet bliver mere præcist, jo oftere du rider samme rute: kør en kort rute 3–4 gange i træk. Sammen med `/ri start` og `/ri stop` giver det de to tal, modellen mangler.

## Usikkerheder

- Ingen kilde har faste respawn-tider for urter i Forever. Se afsnittet ovenfor.
- Afstandene er målt i lige linjer. Klipper, lavakløfter og vand er ikke regnet med, så de små bjergzoner (Searing Gorge og Blasted Lands) er lidt længere at ride i virkeligheden.
- I små zoner når man hurtigere rundt, end urterne kommer igen. Hvis du venter, så skift zone: Swamp of Sorrows og Blasted Lands ligger side om side.
- Priserne svinger. For eksempel er Dreamfoil sat til 47 s i market value, men den laveste buyout er 11 s.

## Kilder

- Wowhead, kommentarer til [Firebloom](https://www.wowhead.com/classic/item=4625/firebloom), [Gromsblood](https://www.wowhead.com/classic/item=8846/gromsblood) og [Blindweed](https://www.wowhead.com/classic/item=8839/blindweed)
- Wowhead, spawn-zoner for Firebloom i [Classic](https://www.wowhead.com/classic/object=2866/firebloom) og [Forever](https://www.wowhead.com/forever/object=2866/firebloom)
- [wow-professions: Firebloom](https://www.wow-professions.com/farming/firebloom-farming) (retail)
- [ByteTavern: Forever herb farming](https://bytetavern.com/wow-forever-herb-farming/) og [leveling guide](https://bytetavern.com/wow-forever-herbalism-leveling-guide/)
- [wowforevertierlist: Herbalism](https://wowforevertierlist.com/professions/herbalism)
- [method.gg: Forever Herbalism](https://www.method.gg/wow-forever/herbalism-in-wow-forever-leveling-guide-herbalism-items-enchants-trainers)
- metabot.gg: [Firebloom](https://metabot.gg/en/wow-forever/items/firebloom) og [Searing Gorge](https://metabot.gg/en/wow-forever/gold-farming/searing-gorge)
- [TheGamer: level 60 herb routes](https://www.thegamer.com/world-of-warcraft-classic-best-level-60-herbing-routes/)
- Blizzard: [WoW Forever Beta Development Notes (1. okt. og 2. nov.)](https://us.forums.blizzard.com/en/wow/t/wow-forever-beta-development-notes-%E2%80%93-updated-november-2/2360696) og [hotfixes til 8. december](https://worldofwarcraft.blizzard.com/en-us/news/24315281)
- Blizzard-forum: [Herbs are worthless (EU)](https://eu.forums.blizzard.com/en/wow/t/herbs-are-worthless/647020), [Herbalism and Black Lotus spawns (US)](https://us.forums.blizzard.com/en/wow/t/herbalism-and-black-lotus-spawns/2438946), [Respawn rates are way too high](https://us.forums.blizzard.com/en/wow/t/respawn-rates-are-way-too-high/2355345) (handler om mobs)
- [PewPewShop: Forever respawn rates](https://pewpewshop.pro/wow-boost/blog~wow-forever-respawn-rates-at-launch-fast-early-slower-later) og [The Forever Era blue tracker](https://theforeverera.com/en/blue/)
- [Blizzard-forum: Burning Steppes Black Lotus](https://us.forums.blizzard.com/en/wow/t/burning-steppes-is-the-best-black-lotus-farm-and-i-explain-why/633525)
