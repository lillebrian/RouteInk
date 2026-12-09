# RouteInk

A World of Warcraft addon for WoW Forever that **draws the best farming routes on your map**, ranked by **gold per hour**: the items a route gives you in an hour, priced at the auction house **now** and at the **market price**.

- **Drawn by RouteInk itself:** the route as a line with waypoint markers on Blizzard's world map, its continent map and the minimap. No map addon needed. When OpenMap is on, the routes show on its stitched map too.
- **Ranked by gold per hour:** each route knows how many herb spawn points lie along it. RouteInk turns that into herbs and gold per hour on foot, at 60 % and at 100 % mount speed. Gold per hour is shown twice: at today's price (TSM `DBMinBuyout`, or Auctionator's last scan) and at the market price (TSM `DBMarket`), with how far apart they are.
- **Measured, not just guessed:** time a real lap, and log how long a spot takes to give a herb again (respawn).
- **Shared as text:** export a route as a `RINK1:` string and import it elsewhere, with its spawn-point numbers.

48 herb routes come with it, among them the best zone for each herb in the game. The full list of features, planned ones included, is in [docs/funktioner.md](docs/funktioner.md) (Danish).

## Requirements

- Nothing. Optional: TradeSkillMaster or Auctionator (prices), OpenMap (its stitched map), TomTom (an arrow along the waypoints).

## The window

`/ri`, the minimap button, the addon menu by the minimap, or RouteInk in Options › AddOns. A dark, flat window with a menu down the left side, switches with a line of help under each, and stat tiles for the numbers.

| Tab | What's on it |
|---|---|
| Routes | every route ranked by gold per hour now and at market price; click a route's dot to draw it; its recommended level (the top of its zone's levels); tiles with gold per hour now, at market price and the lap time; its spawn points, prices, colour, measuring, export and TomTom; *Edit route* to move, add and delete its points on the world map and keep the result as your own copy, "<route> (mine)" |
| Measure | start and stop a measured lap (a small run window shows a timer, the total value at the auction house, and what you've looted), the runs measured, and the respawn times seen |
| Import / Export | paste routes to import them; export the picked, the drawn or your imported routes |
| Settings | drawing (world map, continent, markers, names, minimap, width, colour), the guesses behind gold per hour, TSM price sources, your Herbalism skill (read from the game, or set by hand). The same settings are in Options › AddOns › RouteInk, which also opens this window |

## Commands

`/routeink` or `/ri`, and `/ri help`:

| Command | What it does |
|---|---|
| `/ri` | open the window |
| `/ri draw <name>`, `/ri clear <name>` | draw a route on the map, or take it off |
| `/ri map`, `/ri minimap` | drawn routes on the world map / minimap on or off |
| `/ri top` | the best routes per hour, in chat |
| `/ri stats <name>` | a route's numbers, in chat |
| `/ri set ...` | the guesses behind the numbers: active share, herbs per node, respawn, price sources, skill, speed |
| `/ri start [name]`, `/ri stop`, `/ri session` | measure a real lap |
| `/ri respawn [zone or herb]` | how long the same spot took to give a herb again |
| `/ri export <name>`, `/ri import` | routes as text |
| `/ri config` | settings |
| `/ri farm` | farm mode on or off |

The per-hour numbers are estimates until you measure. They assume 15 % of the spawn points carry a herb, 2 herbs per pick and a 5-minute respawn.

## Repository layout

| Path | Contents |
|---|---|
| `RouteInk.toc` and the `.lua` files next to it | the addon (the only files that ship) |
| `tools/` | PowerShell scripts that build `Routes.lua` from GatherMate2 data, the release zip and the checks (Danish comments) |
| `tools/test/` | a stand-in for WoW's API, and a test that loads the addon and clicks through all of it |
| `docs/` | the herb route research behind the routes, and the feature list (Danish) |
| `routes/` | each route as a line, as OpenMap pins and as a check image |

| Addon file | Part |
|---|---|
| `Routes.lua` | the built-in routes and their spawn-point numbers (written by the tools) |
| `Core.lua` | the kernel: saved settings and their owners, the routes, messages between the parts, the registries (settings sections, slash commands, window pages), map helpers |
| `Herbs.lua` | the herbs, their items and skill, the riding speeds |
| `Model.lua` | the gold-per-hour maths, pure (no game calls) |
| `Prices.lua` | prices now and at market (TSM, Auctionator), money |
| `Estimate.lua` | gold per hour for each route, and the ranking |
| `Runs.lua` | measuring a run, and the respawn log |
| `WorldMap.lua`, `Minimap.lua` | the drawing |
| `Farm.lua`, `Glint.lua` | farm mode, and the glint on the herb in front of you |
| `Editor.lua` | editing a route on the world map, saved as your own copy |
| `Integrations.lua` | OpenMap and TomTom |
| `Share.lua` | `RINK1:` import and export |
| `Widgets.lua` | the controls and the look |
| `UI/Window.lua` | the window: title bar, menu, pages |
| `UI/Routes.lua`, `UI/Measure.lua`, `UI/Share.lua` | its pages |
| `UI/RunWindow.lua` | the small window while you measure |
| `Settings.lua` | the settings page and the minimap button |
| `Slash.lua` | the commands |

### Tools

Run from the repository folder.

- `tools\check.ps1`: syntax-checks every Lua file and runs the tests, one file per module (`tools\test\*_test.lua`). Needs Lua 5.1 ([LuaBinaries](https://sourceforge.net/projects/luabinaries/files/5.1.5/Tools%20Executables/), by default in `%USERPROFILE%\.local\lua-5.1.5`). Run it before starting the game.
- `tools\image-to-route.ps1`: a new route, from a route picture or from the spawn points alone.
- `tools\route-stats.ps1`: counts the spawn points along every route and writes the numbers the ranking uses. Runs by itself after `image-to-route.ps1`.
- `tools\zone-analysis.ps1`: spawn points per zone and herb.
- `tools\lib\RouteInk.Tools.psm1`: what the scripts share (zone sizes, the herbs from `Herbs.lua`, GatherMate2's spawn points).
- `tools\package.ps1`: builds `dist\RouteInk-<version>.zip`.

The route scripts read GatherMate2's data from the WoW install (`-WoW`, default `D:\World of Warcraft\_forever_`) and write `Routes.lua` in the addon folder there. Develop with that folder linked to this repository:

```powershell
New-Item -ItemType Junction -Path 'D:\World of Warcraft\_forever_\Interface\AddOns\RouteInk' -Target (Get-Location)
```

## Thanks

The glint on herbs works the way [Lueur](https://www.curseforge.com/wow/addons/lueur) by Armytille does (soft targeting and its nameplate). RouteInk's code is its own.

## Releasing

1. Write the changes under a new version in `CHANGELOG.md` and commit.
2. Tag the commit: `git tag -a v1.2.0 -m "RouteInk 1.2.0"`.
3. Push it: `git push origin main v1.2.0`. The GitHub workflow builds the zip and makes a release. Or build it locally with `tools\package.ps1`.

`## Version: @project-version@` in the toc is replaced by the tag in the zip. Played straight from the repository, the addon list shows the placeholder.
