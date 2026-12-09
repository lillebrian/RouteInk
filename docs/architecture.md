# RouteInk architecture

How the addon is put together, the rules new code follows, and the refactoring plan that gets the current code there.

## Principles

1. **One owner per piece of state.** Each saved setting and each runtime state belongs to one module. Other modules read it through that module's functions and change it by calling them, never by writing `ns.DB().x` themselves.
2. **Open for extension, closed for modification.** A new feature is a new file that *registers* itself: its defaults, its settings section, its slash command, its events. Adding a feature must not mean editing Core, Settings, Slash and UI.
3. **Events between modules, calls into lower layers.** A module may call down the layer list below. Upward or sideways it only fires or listens to events. No cycles.
4. **Pure logic apart from the WoW API.** Maths (gold per hour, herb choice, route geometry) lives in functions that take plain tables and return plain tables, so they can be tested without the game.
5. **Every module has a contract test.** `tools/test` checks each module through its public functions and events, independently of the others' order.
6. **English only** in code, comments, messages and file names.

## Layers

Lower layers never call higher ones.

| Layer | Modules | May use |
| --- | --- | --- |
| 0 Kernel | `Core.lua`: namespace, event bus, saved variables, registries | WoW API |
| 1 Data | `Routes.lua`, `Herbs.lua` | Kernel |
| 2 Model (pure) | `Model.lua`: gold per hour, herb choice | nothing: plain Lua only (its test loads it without the game) |
| 3 Services | `Prices.lua`, `Estimate.lua`, `Runs.lua`, map drawing (`WorldMap`, `Minimap`), `Farm`, `Glint`, `Integrations`, `Share`, `Editor` | Model, Data, Kernel |
| 4 Views | `Widgets`, `UI/Window.lua` and its pages (`UI/Routes.lua`, `UI/Measure.lua`, `UI/Share.lua`), `UI/RunWindow.lua`, settings sections, slash commands | everything below, through public functions and events |

## What the code does today (2026-12-09)

What is good already:

- `Core.lua` is a real kernel: no module depends upward on it, and everything goes through `ns.On` / `ns.Fire`.
- Features such as `Farm.lua` and `Glint.lua` are small and self-contained, and talk through events (`FARM_CHANGED`, `RUN_CHANGED`).
- `Widgets.lua` gives one place for the look (`W.Close`, steppers, switches, the accent colour).
- There is a test harness (`tools/check.ps1`) that loads every file and clicks through the UI.

Where a change today touches more than it should:

| # | Problem | Why it breaks things | Where |
| --- | --- | --- | --- |
| A | ~~Core must list every internal event name (`INTERNAL`) and every default (`DEFAULTS`).~~ Fixed in step 1. | Each new feature edits Core; a missing name silently registers a WoW event instead. | `Core.lua` |
| B | ~~Settings, slash commands and UI write other modules' saved fields directly (`DB().farm.size = ...`, `db.worldmap, db.minimap = on, on`) and then remember to call the right refresh.~~ Fixed in step 2. | Forgetting the refresh leaves the game showing old state; renaming a field breaks four files. | `Settings.lua`, `Slash.lua`, `UI.lua`, `Integrations.lua` |
| C | ~~`DB().shown` (which routes are drawn) is written by six modules.~~ Fixed in step 2. | No single place decides what "shown" means or fires `SHOWN_CHANGED`. | Core, Estimate, Integrations, Minimap, UI, WorldMap |
| D | ~~`Settings.lua` hard-codes every section; `Slash.lua` hard-codes every command.~~ Fixed in step 1. | Every feature edits both. | `Settings.lua`, `Slash.lua` |
| E | ~~`UI.lua` (970 lines) holds four pages, the details card and the run window; `Estimate.lua` (565 lines) mixes price addons, the maths and run tracking.~~ Fixed in step 3. | Hard to change one part without reading all of it; the maths can't be tested apart from the WoW calls. | `UI.lua`, `Estimate.lua` |
| F | ~~`Editor` and `WorldMap` call each other.~~ Fixed in step 4. | A cycle: neither can change its API alone. | `Editor.lua`, `WorldMap.lua` |
| G | ~~The tools repeat the zone size table, the herb table and the GatherMate2 parser in 3 to 4 scripts.~~ Fixed in step 5. | A new zone or a parser fix must be made in every copy. | `tools/*.ps1` |
| H | ~~`tools/test/run.lua` is one 500-line script with shared state.~~ Fixed in step 6. | A test can pass or fail because of an earlier one. | `tools/test` |

## Refactoring plan

Each step keeps `tools/check.ps1` green and can ship on its own. The order puts the cheapest, most protective steps first.

1. **Registries in the kernel (A, D). Done.** `Core.lua` has:
   - `ns.Defaults(key, table)` and `ns.Upgrade(fn)` for a part's saved settings and their old shapes.
   - `ns.Event(name)` to declare an internal message. Undeclared names are game events, and declaring late is fine.
   - `ns.SettingsSection(order, title, build)`. `build(b)` gets a builder with `Switch`, `Row`, `Place`, `Watch` and `RefreshOn`.
   - `ns.Command({ names, usage, help, order, run })`. `/ri help` is built from these.

   Each part now registers itself:
   - Farm (defaults, `FARM_CHANGED`, its section, `/ri farm`)
   - Glint (defaults in one `glint` table, its section)
   - Integrations (the OpenMap section)
   - Estimate (defaults, `EST_CHANGED`, `RUN_CHANGED`)
   - UI (defaults)
   - Editor (its events)

   Section orders in use are 10, 20, 30 (Settings.lua), 40 (Farm), 50 (Glint) and 60 (OpenMap).
2. **Owned state with setters (B, C). Done.** `ns.Settings({ key, defaults, event, changed, optional })` makes a part's saved settings and returns `Get`, `Set`, `Toggle`, `Reset` and `Table` (read only). `Set` refuses unknown fields, does nothing when the value is the same, and otherwise runs `changed` and fires `event` with the field and value.
   - Owners: `ns.Draw` (Core; the drawing settings, now in `RouteInkDB.draw`), `ns.EstSettings` (Estimate), `ns.FarmSettings` (Farm), `ns.GlintSettings` (Glint).
   - The routes are the kernel's: `ns.SetShown` / `ns.ShownRoutes`, `ns.SetRouteColor` / `ns.OwnColor`, `ns.SaveRoutes`, `ns.RemoveRoute`. No other file writes `shown`, `colors` or `custom`.
   - Settings, `/ri set`, the minimap button, OpenMap's toggle, the editor, import and the window call these only.
3. **Split the big files (E). Done.**
   - `Estimate.lua` became `Herbs.lua` (data), `Model.lua` (the maths, pure), `Prices.lua`, `Estimate.lua` (gathers a route's inputs and hands them to the model; the ranking) and `Runs.lua` (measuring, the respawn log, `ns.ResetRuns`, `ns.ResetPicks`).
   - `UI.lua` became `UI/Window.lua` and one file per page. Pages add themselves with `ns.WindowPage({ id, order, label, icon, build, refresh })` (a registry in Core), and are opened by id (`ns.OpenWindow("measure")`). The routes page owns the picked route (`ns.SelectedRoute`, `ns.SelectRoute`); the run window owns its switch (`ns.RunWindowOn`, `ns.SetRunWindow`).
   - `tools/test/model_test.lua` tests the maths with nothing but plain Lua. `check.ps1` runs every `tools/test/*_test.lua` in a fresh Lua of its own.
4. **Break the Editor/WorldMap cycle (F). Done.** `WorldMap.lua` knows no other part. A part that draws a route itself while it works on it registers `ns.WorldMapTakes(fn)` (fn returns that route's key, or nil) and asks for a redraw with `ns.RedrawWorldMap()`. The editor does both, so the calls go one way only: Editor uses WorldMap. A test checks that `WorldMap.lua` never names the editor, and that a taken route is left out.
5. **One tools library (G). Done.** `tools/lib/RouteInk.Tools.psm1` has the zone sizes and names, the herbs (read from the addon's own `Herbs.lua`, so addon and tools share one list) and the GatherMate2 parser (`Get-SpawnPoints`, `Get-GatherMateId`, `Get-GatherMateFiles`). The four scripts import it; their own maths (route tracing, sweep scoring, zone loops) stays in them.
   - Making the parser one exposed two bugs in the copies. `route-stats.ps1` and `zone-analysis.ps1` stopped reading your own GatherMate2 finds after the first zone (a zone there ends with `},` at the start of a line). `image-to-route.ps1` and `sweep.ps1` counted a few spots twice (the same key stored once as a whole number and once as a decimal). Both are fixed and covered by `tools/test/tools_test.ps1`, which `check.ps1` runs.
6. **Tests per module (H). Done.** `tools/test/<module>_test.lua`, one per module (kernel, estimate, share, worldmap, integrations, window, slash, farm, glint, minimap, editor; model is pure Lua). Each starts from `tools/test/harness.lua`: the WoW stand-in and the whole addon, freshly loaded with fresh saved variables, in a Lua of its own. A test sets up what it needs itself (the window test imports the route it deletes, for one) instead of leaning on an earlier one. `check.ps1` runs every `*_test.lua` and `*_test.ps1` and stops at the first that fails.

## Adding a feature

1. New file `Feature.lua`, listed in `RouteInk.toc`.
2. In it: `ns.FeatureSettings = ns.Settings({ key = "feature", defaults = {...}, changed = ... })`, its logic, `ns.SettingsSection(order, build)` if it has settings, `ns.Command(...)` if it has a command, `ns.WindowPage(...)` if it has a page in the window, and `ns.On(...)` for the events it reacts to.
3. A test file `tools/test/feature_test.lua`.
4. A line in `CHANGELOG.md`.

No other file changes.
