# RouteInk

A World of Warcraft addon for WoW Forever that draws farming routes on the map and ranks herb routes by gold per hour.

- **World map:** a route is drawn as an OpenMap quill stroke, with its waypoints as OpenMap pins.
- **Minimap:** the routes you have drawn show as a line around you while you are in their zone.
- **Gold per hour:** each route knows how many herb spawn points lie along it. RouteInk turns that into herbs and gold per hour on foot, at 60 % and at 100 % mount speed. Prices come from TSM (`DBMarket`) or, failing that, Auctionator.
- **Measuring:** time a real run, and log how long a spot takes to give a herb again (respawn).

48 herb routes come with it, among them the best zone for each herb in the game.

## Requirements

- OpenMap (required)
- TradeSkillMaster or Auctionator (optional, for prices)

## Commands

`/routeink` or `/ri`:

| Command | What it does |
|---|---|
| `/ri` | list the routes |
| `/ri draw <name>` | draw a route (quill, pins, minimap), then `/reload` |
| `/ri clear <name>` | take a route off again, then `/reload` |
| `/ri minimap` | minimap line on or off |
| `/ri top` | routes ranked by gold per hour at your Herbalism skill |
| `/ri stats <name>` | a route's spawn points, and per hour at each speed |
| `/ri set ...` | the guesses behind the numbers: active share, herbs per node, respawn, price source, skill, speed |
| `/ri start <name>`, `/ri stop` | measure a real run; `/ri session` shows it while you ride |
| `/ri respawn [zone or herb]` | how long the same spot took to give a herb again |

The per-hour numbers are estimates. They assume 15 % of the spawn points carry a herb, 2 herbs per pick and a 5-minute respawn. Measure a run with `/ri start` and `/ri stop` to replace the guess with your own figures.

## Repository layout

| Path | Contents |
|---|---|
| `RouteInk.toc`, `RouteInk.lua`, `Routes.lua` | the addon (the only files that ship) |
| `tools/` | PowerShell scripts that build `Routes.lua` from GatherMate2 data (Danish comments) |
| `docs/` | the herb route research behind the routes (Danish) |
| `ruter/` | each route as a line, as OpenMap pins and as a control image |

### Tools

Run from the repository folder. They read GatherMate2's data from the WoW install (`-WoW`, default `D:\World of Warcraft\_forever_`) and write `Routes.lua` in the addon folder of that install. Develop with the addon folder linked to this repository, so the scripts write straight into it:

```powershell
New-Item -ItemType Junction -Path 'D:\World of Warcraft\_forever_\Interface\AddOns\RouteInk' -Target (Get-Location)
```

- `tools\billede-til-rute.ps1`: a new route, from a route picture or from the spawn points alone.
- `tools\rute-stats.ps1`: counts the spawn points along every route and writes the numbers `/ri top` uses. Runs by itself after `billede-til-rute.ps1`.
- `tools\zone-analyse.ps1`: spawn points per zone and herb.
- `tools\pakke.ps1`: builds `dist\RouteInk-<version>.zip`.

## Releasing

1. Write the changes under a new version in `CHANGELOG.md` and commit.
2. Tag the commit: `git tag v1.2.0`.
3. Either push the tag (`git push origin v1.2.0`), and the GitHub workflow builds the zip and makes a release, or build it locally with `tools\pakke.ps1` and upload `dist\RouteInk-1.2.0.zip` by hand.

`## Version: @project-version@` in the toc is replaced by the tag in the zip. Played straight from the repository, the addon list shows the placeholder.
