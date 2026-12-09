# Changelog

## 0.2.0 (not released yet)

RouteInk now draws the routes itself and has a window. Not yet tested in game.

- Routes drawn by RouteInk itself on the world map (zone and continent), with waypoint markers and names, and on OpenMap's stitched map when OpenMap is on. No map addon needed, no `/reload`.
- Gold per hour at two prices: now (TSM `DBMinBuyout`, or Auctionator's last scan) and market (TSM `DBMarket`), and how far apart they are.
- The window (`/ri`): a sortable route list with search and filters; a route's spawn points, prices, colour, measuring, export and TomTom; a Measure tab with runs and respawn times; an Import / Export tab; Settings, also in Options › AddOns.
- A flat, dark look in the style of SKEasyFishing: a menu down the left side, switches with a line of help, steppers, stat tiles, and a small live window while you measure a lap.
- Picking RouteInk in Options › AddOns opens the window on its Settings page. The settings there scroll instead of running off the edge.
- Your Herbalism skill is read from the game again (it showed "?").
- Money shows with the game's gold, silver and copper icons instead of g, s and c.
- A recommended level for every route: the top of its zone's levels. In the list (sortable), on the route's card and in `/ri top`; red when you're below the zone, orange when below the recommended level.
- The accent colour is blue, so it's never mistaken for the green of a price going up.
- The run window shows a timer, the total value of everything you've looted at the auction house's price now, and a short list of the items with their value. No live gold per hour: it kept dropping between nodes, as the time ran on and the value stood still.
- Which herbs pay: on each route a tick or a cross per herb. A herb is picked when the time it takes earns more than the route does on average (at the price now); one that earns less is ridden past, and gold per hour counts only the herbs worth it. Click a herb to decide yourself (always, never, or RouteInk's pick again).
- Farm mode (`/ri farm`, a key, or a middle-click on the minimap button): Blizzard's minimap, big and see-through in the middle of the screen with the routes on it, like FarmHud. Size, see-through and height in Settings.
- Farm mode shows only the map: the minimap's ring and buttons and other addons' minimap buttons are hidden while farming and come back as they were (map pins and the routes stay). It can also be switched on from the window's menu and from the run window.
- Edit a route on the world map: *Edit route* on a route's card, then drag a point, click a + between two points to add one, right-click a point to delete it, and undo. Save keeps it as your own copy, "<route> (mine)", drawn instead of the built-in route, which stays as it is. Save and Cancel sit in a small bar on the map and on the route's card. The copy's spawn points are counted in GatherMate2's data when it's there, and otherwise guessed from the route it came from (marked as a guess).
- Glint on herbs: during farm mode or a measured run, the herb your Interact key would pick (within 15 yards) glints. Blue when it is worth picking on the route, grey when RouteInk rides past it, red when your Herbalism skill is too low. It uses the game's soft targeting (the same way as [Lueur](https://www.curseforge.com/wow/addons/lueur)), but only while farming, never in combat, gives only herbs a nameplate (no empty plates over dead mobs), and puts your own settings back afterwards, also after a crash. Switch, size and height in Settings.
- Under the hood: each part now adds its own saved defaults, events, settings section and slash commands through small registries in Core, so a new feature is a new file and leaves Core, Settings and the slash commands alone (docs/architecture.md). The tools in `tools` and their output are in English, with English file names (`check.ps1`, `image-to-route.ps1`, `routes` ...).
- Under the hood: every saved setting has one owner. Other parts change it through the owner's setters, which refresh what depends on it, so a forgotten refresh can no longer leave the map showing old settings. The drawing settings moved into one `draw` table; your old ones are moved over.
- Under the hood: the big files are split up. The gold-per-hour maths is in a file of its own with no game calls, tested on its own; the window's pages are one file each and add themselves to the menu. The world map no longer knows about the route editor; the editor tells it which route it draws itself.
- Tools: the scripts share one module (`tools/lib/RouteInk.Tools.psm1`). Fixed: `route-stats.ps1` and `zone-analysis.ps1` only read your own GatherMate2 finds in the first zone; `image-to-route.ps1` and `sweep.ps1` counted a few spots twice.
- Under the hood: the test is split into one file per module (`tools/test/*_test.lua`), each loading the addon fresh, so a test can no longer pass or fail because of an earlier one. The slash commands, the minimap and the world map are now checked by what they do, not only run.
- Fixed: the line on the minimap stayed away after a map with no drawn route (a cave, say) until the next zone.
- Flat close buttons, even margins in the run window, and item icons in its list.
- `tools\sweep.ps1` and `tools\sweep-all.ps1`: try many optimizer settings for a route and keep the best; the optimizer now also avoids water and mountains, where no herb grows.
- Re-optimized routes: Blindweed Opt goes round the lake by the Temple of Atal'Hakkar instead of across it (247 to 269 herbs an hour, lap 11.9 to 9.3 min). Mountain Silversage, Icecap, Plaguebloom, Firebloom and Dreamfoil Opt got a little better too.
- Import and export routes as `RINK1:` text, spawn-point numbers included. Imported routes can be deleted again.
- A colour per route, line width, minimap button, addon-menu icon and a switch in OpenMap's menu.
- TomTom: a route's waypoints as TomTom waypoints.
- OpenMap is no longer required. Writing routes into OpenMap's quill and pins (the 0.1.0 way) is now a setting, off by default, with a button to remove the old ones.
- New commands: `/ri help`, `/ri map`, `/ri export`, `/ri import`, `/ri config`; `/ri set now` and `/ri set market` for the price sources.
- `tools\check.ps1`: syntax check and a test that loads the addon outside the game.

## 0.1.0 (2026-12-09)

First version. Not yet tested in game.

- Routes drawn on the world map with OpenMap's quill and pins, and on the minimap.
- 48 herb routes, among them the best zone for each herb.
- `/ri top` and `/ri stats`: herbs and gold per hour on foot, at 60 % and at 100 % mount speed, priced through TSM or Auctionator.
- `/ri set`: change the guesses behind the numbers.
- `/ri start` and `/ri stop`: measure a real run.
- `/ri respawn`: how long a spot takes to give a herb again, from every herb you pick.
