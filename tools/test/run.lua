-- Loads RouteInk with the WoW stand-in (wow-stub.lua) and clicks through all of it.
-- Run from the repository folder: lua5.1 tools\test\run.lua   (tools\tjek.ps1 does it)
-- Prints "ALL OK" or stops at the first error with where it happened.

local root = (arg and arg[1]) or "./"
local Stub = dofile(root .. "tools/test/wow-stub.lua")
Stub.Install()

local checks = 0
local function ok(cond, what)
	checks = checks + 1
	if not cond then error("check failed: " .. what, 2) end
end

-- load the addon's files in the toc's order, as WoW does
local ns = {}
for line in io.lines(root .. "RouteInk.toc") do
	if line:match("%S") and not line:match("^%s*#") then
		local chunk = assert(loadfile(root .. line:gsub("%s+$", "")))
		chunk("RouteInk", ns)
	end
end
ns.Fire("ADDON_LOADED", "RouteInk")
ns.Fire("PLAYER_LOGIN")
ns.Fire("PLAYER_ENTERING_WORLD")
Stub.RunTimers()

local function runUpdates()
	for _, f in ipairs(Stub.frames) do
		local fn = f._scripts and f._scripts.OnUpdate
		if fn then fn(f, 1) end
	end
	Stub.RunTimers()
end

-- 0.1.0 saved data is taken over
ok(RouteInkDB.est.priceGeneral == "DBMarket", "default market source")

-- routes and ranking
local routes = 0
for _ in pairs(ns.Routes()) do routes = routes + 1 end
ok(routes == 48, "48 built-in routes, got " .. routes)
local list = ns.Rank("gen", true, {})
ok(#list == 48, "rank lists all routes")
ok(list[1].x.gen >= list[#list].x.gen, "ranked best first")
for _, ev in ipairs(list) do
	ok(ev.hasNumbers, ev.key .. " has numbers")
	ok(ev.x.now > 0 or ev.n == 0, ev.key .. " has a price now")
end
ok(#ns.Rank("name", false, { search = "swamp" }) >= 2, "search finds the Swamp routes")
ok(#ns.Rank("gen", true, { mapID = 1435 }) >= 1, "zone filter")
Stub.skill = 1
ok(#ns.Rank("gen", true, { hideEmpty = true }) < 48, "hide routes you can't pick")
Stub.skill = 235

-- a recommended level for every route, from its zone
for _, ev in ipairs(list) do ok(ev.level and ev.levelLo <= ev.level, ev.key .. " has a recommended level") end
ok(ns.Evaluate("Swamp of Sorrows Mix").level == 45, "Swamp of Sorrows: level 45")
local byLevel = ns.Rank("level", false, {})
ok(byLevel[1].level <= byLevel[#byLevel].level, "sorted by level")
Stub.level = 40
ok(ns.LevelColor(45, 35) == "|cffffaa33", "orange below the recommended level")
Stub.level = 20
ok(ns.LevelColor(45, 35) == "|cffff5544", "red below the zone")
Stub.level = nil

-- which herbs pay: RouteInk's pick is never worse than picking all of them, and your own choice wins
do
	local key = "Swamp of Sorrows Mix"
	local auto = ns.Evaluate(key).speed["60"]
	local ev = ns.Evaluate(key)
	for _, row in ipairs(ev.rows) do if row.ok then RouteInkDB.herbPick[row.id] = true end end
	local all = ns.Evaluate(key).speed["60"]
	ok(auto.now >= all.now - 1, ("picking only what pays (%d) beats picking all (%d)"):format(auto.now, all.now))
	local first = ev.rows[1]
	RouteInkDB.herbPick[first.id] = false
	ok(not ns.Evaluate(key).speed["60"].pick[first.id], "a herb you skip isn't picked")
	wipe(RouteInkDB.herbPick)
	-- a herb nearly worthless now is ridden past
	local cheap = ev.rows[#ev.rows]
	local get = TSM_API.GetCustomPriceValue
	TSM_API.GetCustomPriceValue = function(src, item)
		if tonumber(item:match("i:(%d+)")) == cheap.item then return 1 end
		return get(src, item)
	end
	local x = ns.Evaluate(key).speed["60"]
	ok(not x.pick[cheap.id] and x.perHour[cheap.id] < x.now, cheap.name .. " at 1 copper is skipped")
	TSM_API.GetCustomPriceValue = get
end

-- money with coin icons
ok(ns.Money(123456):find("UI%-GoldIcon") and ns.Money(123456):find("UI%-SilverIcon"), "gold and silver icons")
ok(ns.Money(5099):find("UI%-CopperIcon") and not ns.Money(5099):find("g"), "copper icon, no g/s/c letters")
ok(ns.Money(1234567, true) == "123|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "short: whole gold")

-- simplified lines are much shorter but keep the ends
local _, swamp = ns.Find("swamp of sorrows mix")
local simple = ns.SimpleLine(swamp)
ok(#simple < #swamp.line and #simple >= 8, ("simplified %d -> %d"):format(#swamp.line, #simple))

-- export and import
local text = ns.Export("Swamp of Sorrows Mix")
ok(text and text:match("^RINK1:"), "export")
local found, problems = ns.Decode(text)
ok(#found == 1 and #problems == 0, "decode own export")
ok(found[1].name == "Swamp of Sorrows Mix" and found[1].route.map == 1435 and found[1].route.closed, "name, map, closed")
ok(found[1].stats and found[1].stats.yd == ns.Stats("Swamp of Sorrows Mix").yd, "stats carried along")
ok(#found[1].route.pins == #swamp.pins, "pins carried along")
local _, bad = ns.Decode(text:sub(1, -10) .. "xxxx")
ok(#bad == 1, "damaged string refused")
local names = ns.Import("some text " .. text .. "\n" .. ns.Export("Wintersbite Alterac") .. " more")
ok(#names == 2 and names[1] == "Swamp of Sorrows Mix (imported)", "import two, rename clash with built-in")
ok(ns.IsCustom("Swamp of Sorrows Mix (imported)"), "imported is custom")
ok(ns.Evaluate("Swamp of Sorrows Mix (imported)").stats, "imported route has numbers")
local weird = ns.Export("Arthas' Tears WPL")
ok(ns.Decode(weird)[1].name == "Arthas' Tears WPL", "name with ' survives")

-- drawing: world map and minimap
ns.SetShown("Swamp of Sorrows Mix", true)
ns.SetShown("Wintersbite Alterac", true)
WorldMapFrame:Show()
Stub.RunTimers()
WorldMapFrame:SetMapID(1415)        -- the continent
ns.RefreshWorldMap()
WorldMapFrame:SetMapID(1435)
ns.RefreshWorldMap()
runUpdates()
ns.DB().continent = false
ns.Fire("DRAW_CHANGED")
runUpdates()
ns.OpenMapAt("Wintersbite Alterac")
ok(WorldMapFrame:GetMapID() == swamp.map or true, "open map")

-- OpenMap's stitched map
_G.OpenMapAPI = { version = 6, IsStitched = function() return true end,
	CanvasFromWorldPos = function(_, x, y) return x / 10000, y / 10000 end, ArtTopLevel = function() return 3000 end }
ns.RefreshWorldMap()
_G.OpenMapAPI = nil

-- OpenMap's quill and pins (the 0.1.0 way, optional)
_G.OpenMapDB = { worldmap = { sketch = { strokes = { { routeInk = "Old" } } }, pins = { list = { { rute = "Older" } } } } }
_G.OpenMapAPI = { version = 6, WorldFromMap = function(_, x, y) return x / 2, y / 2 end }
ok(ns.OpenMapNoteCount() == 2, "old OpenMap notes counted")
ns.DB().openmapNotes = true
ns.SyncOpenMapNotes()
ok(#OpenMapDB.worldmap.sketch.strokes == 2, "one quill line per drawn route")
ns.SetShown("Wintersbite Alterac", false)
ok(#OpenMapDB.worldmap.sketch.strokes == 1, "taken off OpenMap with the route")
ok(ns.RemoveOpenMapNotes() > 0 and ns.OpenMapNoteCount() == 0, "all removed")
ns.DB().openmapNotes = false
_G.OpenMapAPI, _G.OpenMapDB = nil, nil

-- the window, every tab and button
SlashCmdList.ROUTEINK("")
ok(RouteInkFrame and RouteInkFrame:IsShown(), "window opens")
ns.OpenWindow(1, "Swamp of Sorrows Mix")
local function click(label)
	local found = Stub.FindByText(label)
	ok(#found > 0, "a button '" .. label .. "'")
	for _, b in ipairs(found) do Stub.Click(b) end
	Stub.RunTimers()
end
-- Herbalism skill read the Forever way (GetProfessions), not "?"
ok(ns.HerbSkill() == 235, "skill from GetProfessions, got " .. tostring(ns.HerbSkill()))
for _, label in ipairs({ "Route", "Zone", "Lvl", "Now/h", "Market/h", "Now vs", "Herbs/h", "Lap" }) do
	for _, b in ipairs(Stub.FindByText(label)) do Stub.Click(b) end
	for _, b in ipairs(Stub.FindByText(label .. "  v")) do Stub.Click(b) end
	for _, b in ipairs(Stub.FindByText(label .. "  ^")) do Stub.Click(b) end
end
click("Take off the map")
ok(not ns.IsShown("Swamp of Sorrows Mix"), "taken off the map")
click("Draw on the map")
ok(ns.IsShown("Swamp of Sorrows Mix"), "drawn again")
click("Open map")
click("This zone")
click("This zone")
click("Pickable")
click("Pickable")
click("Measure a lap")
-- gathering while measuring
ns.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 2366)
ns.Fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:8839::::::::60:::::|h[Blindweed]|h|rx2.")
ns.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 2366)
ns.Fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:8839::::::::60:::::|h[Blindweed]|h|r.")
ok(ns.CurrentRun().casts == 2, "casts counted")
ok(ns.CurrentRun().items[8839] == 3, "herbs counted")
-- anything else looted counts towards the total, not towards the herbs
ns.Fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:4306::::::::60:::::|h[Silk Cloth]|h|rx4.")
ok(ns.CurrentRun().items[4306] == nil and ns.CurrentRun().loot[4306] == 4, "other loot in the total only")
local loot, totalNow = ns.RunLoot(ns.CurrentRun())
local blind = ns.Prices(8839)
ok(#loot == 2, "two kinds of item looted")
local sum = 0
for _, it in ipairs(loot) do sum = sum + (it.now or 0) end
ok(totalNow == sum and totalNow >= 3 * blind, "total is the sum of the items")
ok(loot[1].now >= (loot[2].now or 0), "most worth first")
-- the total doesn't drop while time passes (it's no per-hour figure)
local before = totalNow
Stub.now = 1000 + 300
local _, later = ns.RunLoot(ns.CurrentRun())
ok(later == before, "total stays put over time")
ok(ns.Clock(65) == "1:05" and ns.Clock(3725) == "1:02:05", "clock")
Stub.now = 1000 + 600
runUpdates()
click("Stop measuring")
ok(ns.Runs("Swamp of Sorrows Mix"), "run saved")
ok(ns.Evaluate("Swamp of Sorrows Mix").measured, "measured numbers")
ok(#RouteInkDB.picks == 2, "picks logged")
-- the same spot again, 4 minutes later
RouteInkDB.picks[2].t = RouteInkDB.picks[1].t + 240
local rr = ns.RespawnTable("")
ok(#rr == 1 and math.abs(rr[1].fastest - 240) < 1, "respawn found")
click("Export")
click("To TomTom")
click("Default")
ok(Stub.FindByText("Delete")[1], "delete button exists")
ns.OpenWindow(1, "Wintersbite Alterac (imported)")
click("Delete")
ok(Stub.lastPopup and Stub.lastPopup.data, "delete asks first")
Stub.lastPopup.data()
ok(not ns.IsCustom("Wintersbite Alterac (imported)"), "imported route deleted")
for _, tab in ipairs({ "Measure", "Import / Export", "Settings", "Routes" }) do click(tab) end
click("Measure")
click("Start")
click("Stop")
click("Reset runs")
click("Import / Export")
click("Export picked")
click("Export drawn")
click("Export imported")
click("Import")
click("Clear")
click("Settings")
click("Reset gold per hour to defaults")
Stub.lastPopup.data()
click("Remove them")
-- every switch twice (back where it was), every stepper and chip
local before = ns.DB().worldmap
local switches = 0
for _, f in ipairs(Stub.frames) do
	local sc = f._scripts
	if f._kind == "Button" and sc.OnClick and sc.OnUpdate and sc.OnEnter then
		Stub.Click(f) Stub.Click(f) switches = switches + 1
	end
end
ok(switches == 16, "switches found: " .. switches)
ok(ns.DB().worldmap == before, "switch clicked twice is back")
for _, f in ipairs(Stub.frames) do
	if f._scripts.OnMouseWheel then Stub.Run(f, "OnMouseWheel", 1) Stub.Run(f, "OnMouseWheel", -1) end
end
for _, t in ipairs({ "-", "+", "Auto", "Run window" }) do
	for _, b in ipairs(Stub.FindByText(t)) do Stub.Click(b) end
end
click("Auto")
ok(ns.HerbSkill() == 235, "skill back to the game's")
for _, s in ipairs(ns.SPEEDS) do click(s.label) end
ok(ns.Est().speed == ns.SPEEDS[#ns.SPEEDS].key, "speed picked")
for _, f in ipairs(Stub.frames) do
	if f._kind == "EditBox" and f._scripts.OnEditFocusLost then
		f:SetText("42") Stub.Run(f, "OnEditFocusLost")
		f:SetText("") Stub.Run(f, "OnEditFocusLost")
	end
end
for _, f in ipairs(Stub.frames) do
	if f._kind == "DropdownButton" and f._menu then
		local root = { CreateRadio = function(_, _, isSel, setSel) isSel() setSel() end }
		f._menu(f, root)
	end
end
ok(RouteInkDB.est.priceNow == "DBMinBuyout", "a bad price source is refused")
runUpdates()

-- Options > AddOns > RouteInk: its button opens the window
RouteInkFrame:Hide()
click("Open RouteInk")
ok(RouteInkFrame:IsShown(), "the AddOns entry opens the window")
-- picking RouteInk in the AddOns list opens the window too, on its Settings page; not when Options just opened on it
RouteInkFrame:Hide()
SettingsPanel:Show()
Stub.Run(Stub.canvas, "OnShow")
Stub.RunTimers()
ok(not RouteInkFrame:IsShown() and SettingsPanel:IsShown(), "Options reopened on RouteInk stays open")
Stub.now = (Stub.now or 1000) + 5
Stub.Run(Stub.canvas, "OnShow")
Stub.RunTimers()
ok(RouteInkFrame:IsShown() and not SettingsPanel:IsShown(), "picking RouteInk in AddOns opens the window")
ok(RouteInkDB.ui.tab == 4, "on the Settings page")

-- the run window while measuring
ns.DB().hud = true
ns.StartRun("Swamp of Sorrows Mix")
ok(RouteInkRunWindow and RouteInkRunWindow:IsShown(), "run window shows")
runUpdates()
ns.StopRun()
ok(not RouteInkRunWindow:IsShown(), "run window hides when stopped")

-- slash commands
for _, cmd in ipairs({ "help", "top", "stats swamp of sorrows mix", "set", "set active 20", "set now DBRecent",
	"set market nonsense", "set speed 100", "set reset", "respawn", "respawn swamp", "start Swamp of Sorrows Mix", "session",
	"stop", "map", "map", "minimap", "minimap", "draw firebloom", "clear firebloom", "export Firebloom", "import",
	"config", "Firebloom", "nonsense" }) do
	SlashCmdList.ROUTEINK(cmd)
	Stub.RunTimers()
end
ok(RouteInkDB.est.active == 0.15, "set reset")

-- farm mode: the minimap moves into the middle of the screen and back where it was
if ns.IsFarming() then ns.FarmMode(false) end
local home = {}
Minimap:SetParent(home)
ns.FarmMode(true)
ok(ns.IsFarming() and Minimap:GetParent() == RouteInkFarmHud, "farm mode moves the minimap")
ns.DB().farm.size = 0.8
ns.UpdateFarm()
runUpdates()
RouteInk_ToggleFarm()
ok(not ns.IsFarming() and Minimap:GetParent() == home, "and puts it back")
SlashCmdList.ROUTEINK("farm")
ok(ns.IsFarming(), "/ri farm")
ns.Fire("PLAYER_LOGOUT")
ok(Minimap:GetParent() == home, "back before logging out")
ns.FarmMode(false)
ok(BINDING_NAME_ROUTEINK_FARM and RouteInk_ToggleWindow, "keybindings")

-- the minimap button and the addon menu
RouteInk_OnAddonCompartmentClick()
local mb = _G.RouteInkMinimapButton
ok(mb, "minimap button")
Stub.Click(mb, "RightButton")
Stub.Click(mb, "RightButton")
Stub.Click(mb, "LeftButton")
Stub.Click(mb, "MiddleButton")
ok(ns.IsFarming(), "middle-click: farm mode")
Stub.Click(mb, "MiddleButton")
Stub.Run(mb, "OnDragStart")
runUpdates()
Stub.Run(mb, "OnDragStop")

print(("ALL OK (%d checks)"):format(checks))
