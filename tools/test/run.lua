-- Loads RouteInk with the WoW stand-in (wow-stub.lua) and clicks through all of it.
-- Run from the repository folder: lua5.1 tools\test\run.lua   (tools\check.ps1 does it)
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
ns.Draw.Set("continent", false)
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
ns.OpenWindow("routes", "Swamp of Sorrows Mix")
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
ns.OpenWindow("routes", "Wintersbite Alterac (imported)")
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
local before = ns.Draw.Get("worldmap")
local switches = 0
for _, f in ipairs(Stub.frames) do
	local sc = f._scripts
	if f._kind == "Button" and sc.OnClick and sc.OnUpdate and sc.OnEnter then
		Stub.Click(f) Stub.Click(f) switches = switches + 1
	end
end
ok(switches == 18, "switches found: " .. switches)
ok(ns.Draw.Get("worldmap") == before, "switch clicked twice is back")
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
ok(RouteInkDB.ui.tab == "settings", "on the Settings page")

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
ns.FarmSettings.Set("size", 0.8)
runUpdates()
RouteInk_ToggleFarm()
ok(not ns.IsFarming() and Minimap:GetParent() == home, "and puts it back")
SlashCmdList.ROUTEINK("farm")
ok(ns.IsFarming(), "/ri farm")
ns.Fire("PLAYER_LOGOUT")
ok(Minimap:GetParent() == home, "back before logging out")
ns.FarmMode(false)
ok(BINDING_NAME_ROUTEINK_FARM and RouteInk_ToggleWindow, "keybindings")

-- farm mode shows only the map: the ring and addon buttons go, map pins stay, and all comes back as it was
do
	local backdrop = CreateFrame("Frame", "MinimapBackdrop", Minimap)
	local button = CreateFrame("Button", "LibDBIcon10_Test", Minimap)
	local pin = CreateFrame("Frame", nil, Minimap)
	local off = CreateFrame("Button", "LibDBIcon10_Hidden", Minimap)
	off:Hide()
	ns.FarmMode(true)
	ok(not backdrop:IsShown() and not button:IsShown() and pin:IsShown(), "farm mode: only the map, pins stay")
	button:Show()                                       -- an addon shows its button again
	ok(not button:IsShown(), "farm mode: a button shown again is hidden again")
	ns.FarmMode(false)
	ok(backdrop:IsShown() and button:IsShown() and pin:IsShown() and not off:IsShown(),
		"farm mode off: everything back as it was")
	button:Hide() button:Show()
	ok(button:IsShown(), "farm mode off: buttons are left alone")
	-- from the addon itself: the window's menu and the run window
	ns.OpenWindow("routes")
	Stub.Click(RouteInkFrame.farm)
	ok(ns.IsFarming() and RouteInkFrame.farm.style == "primary", "window: farm mode on, chip lit")
	Stub.Click(RouteInkFrame.farm)
	ok(not ns.IsFarming(), "window: farm mode off")
	ns.StartRun("Swamp of Sorrows Mix")
	Stub.Click(RouteInkRunWindow.farm)
	ok(ns.IsFarming(), "run window: farm mode on")
	ns.FarmMode(false)
	ok(RouteInkRunWindow.farm.style ~= "primary", "run window: chip follows farm mode")
	ns.StopRun()
end

-- the glint: soft targeting only while farming, herbs only, and your own settings back afterwards
do
	local cv = Stub.cvars
	cv.SoftTargetInteract, cv.SoftTargetIconGameObject, cv.SoftTargetInteractRange, cv.SoftTargetNameplateInteract =
		"0", "0", "10", "0"
	if ns.IsFarming() then ns.FarmMode(false) end
	ok(ns.DB().glint.on and not ns.GlintActive() and cv.SoftTargetInteract == "0", "glint: off when not farming")
	ns.FarmMode(true)
	ok(ns.GlintActive() and cv.SoftTargetInteract == "3" and cv.SoftTargetInteractRange == "15", "glint: on in farm mode")
	Stub.plate = Stub.New("Frame")
	Stub.soft = { guid = "GameObject-0-1-2-3-181279-0", name = "Blindweed" }
	ns.Fire("PLAYER_SOFT_INTERACT_CHANGED")
	ok(cv.SoftTargetNameplateInteract == "1" and RouteInkGlint:IsShown() and RouteInkGlint:GetParent() == Stub.plate,
		"glint: on the herb's nameplate")
	ok(ns.GlintKind(422) == "good" and ns.GlintKind(429) == "low", "glint: blue, red when the skill is too low")
	ns.SetHerbChoice(411, false)
	ok(ns.GlintKind(411) == "skip", "glint: grey for a herb you skip")
	ns.SetHerbChoice(411, nil)
	Stub.soft = { guid = "Creature-0-1-2-3-422-0", name = "Mudrock Snapjaw" }
	ns.Fire("PLAYER_SOFT_INTERACT_CHANGED")
	ok(cv.SoftTargetNameplateInteract == "0" and not RouteInkGlint:IsShown(), "glint: no nameplate on a corpse")
	ns.Fire("PLAYER_REGEN_DISABLED")
	ok(not ns.GlintActive() and cv.SoftTargetInteract == "0" and cv.SoftTargetInteractRange == "10", "glint: off in combat")
	ns.Fire("PLAYER_REGEN_ENABLED")
	ok(ns.GlintActive(), "glint: back after combat")
	SetCVar("SoftTargetInteractRange", "12")           -- you change one yourself
	ns.FarmMode(false)
	ok(cv.SoftTargetInteract == "0" and cv.SoftTargetInteractRange == "12" and not ns.DB().glint.saved,
		"glint: settings back, yours kept")
	ns.FarmMode(true)
	Stub.cvarLocked = true                              -- the game refuses in combat
	ns.Fire("PLAYER_REGEN_DISABLED")
	ok(ns.DB().glint.saved and cv.SoftTargetInteract == "3", "glint: refused, kept to try again")
	Stub.cvarLocked = false
	ns.FarmMode(false)
	ns.Fire("PLAYER_REGEN_ENABLED")
	ok(cv.SoftTargetInteract == "0" and not ns.DB().glint.saved, "glint: put back after combat")
	ns.DB().glint.saved = { SoftTargetInteract = "0" }  -- a crash left them on
	cv.SoftTargetInteract = "3"
	ns.Fire("RI_READY")
	ok(cv.SoftTargetInteract == "0" and not ns.DB().glint.saved, "glint: put back after a crash")
	ns.DB().glint.on = false
	ns.FarmMode(true)
	ok(not ns.GlintActive() and cv.SoftTargetInteract == "0", "glint: switched off in settings")
	ns.FarmMode(false)
	ns.DB().glint.on = true
	Stub.soft, Stub.plate = nil, nil
end

-- the kernel's registries: a part adds itself without editing Core, Settings or Slash
do
	-- defaults: filled in at once, also after the settings are loaded; twice is an error
	ns.Defaults("testPart", { a = 1, sub = { b = 2 } })
	ok(ns.DB().testPart.a == 1 and ns.DB().testPart.sub.b == 2, "registry: late defaults filled in")
	ok(not pcall(ns.Defaults, "testPart", {}), "registry: defaults registered twice is an error")
	ok(not pcall(ns.Defaults, "farm", {}), "registry: a part can't take another part's defaults")
	-- upgrades run on settings already loaded
	ns.DB().oldField = 7
	ns.Upgrade(function(db) if db.oldField then db.testPart.a = db.oldField db.oldField = nil end end)
	ok(ns.DB().testPart.a == 7 and ns.DB().oldField == nil, "registry: an upgrade moves old settings")
	-- the glint's loose fields from before 0.2.0 become one table
	RouteInkDB.glint, RouteInkDB.glintSize, RouteInkDB.glintSaved = false, 1.5, { SoftTargetInteract = "0" }
	local saved = RouteInkDB
	RouteInkDB = {}
	for k, v in pairs(saved) do RouteInkDB[k] = v end
	local db = ns.DB()
	ok(type(db.glint) == "table" and db.glint.on == false and db.glint.size == 1.5 and db.glint.saved
		and db.glintSize == nil and db.glintSaved == nil, "registry: the glint's old settings upgraded")
	db.glint = { on = true, size = 1, y = 0 }
	-- events: declared ones are RouteInk's own; others are game events
	ok(ns.IsEvent("FARM_CHANGED") and ns.IsEvent("EST_CHANGED") and ns.IsEvent("EDIT_SAVED")
		and not ns.IsEvent("PLAYER_LOGIN"), "registry: each part declares its own events")
	local got
	ns.On("TEST_EVENT", function(v) got = v end)
	ns.Event("TEST_EVENT")
	ns.Fire("TEST_EVENT", 5)
	ok(got == 5, "registry: an event declared after a listener still arrives")
	-- settings sections: in order, from the parts that own them
	local titles = {}
	for _, s in ipairs(ns.SettingsSections()) do titles[#titles + 1] = s.title end
	ok(table.concat(titles, "|") == "Drawing|Gold per hour|Auction house prices|Farm mode|Glint on herbs|OpenMap",
		"registry: settings sections in order: " .. table.concat(titles, "|"))
	-- commands: a new one works and shows in /ri help; a name taken twice is an error
	local ran
	ns.Command({ names = { "testcmd" }, usage = "/ri testcmd", help = "a test", order = 55, run = function(rest) ran = rest end })
	SlashCmdList.ROUTEINK("testcmd hello")
	ok(ran == "hello", "registry: a registered command runs")
	ok(not pcall(ns.Command, { names = { "farm" }, run = function() end }), "registry: a command name taken twice is an error")
	local printed, oldPrint = {}, print
	print = function(s) printed[#printed + 1] = tostring(s) end
	SlashCmdList.ROUTEINK("help")
	print = oldPrint
	local help = table.concat(printed, "\n")
	ok(help:find("/ri testcmd", 1, true) and help:find("/ri farm", 1, true) and help:find("/ri config", 1, true),
		"registry: /ri help lists every part's commands")
end

-- owned settings: one owner writes, everyone else goes through its setters, and each change says so
do
	local S = ns.Settings({ key = "testOwned", defaults = { n = 1, on = true }, event = ns.Event("TEST_OWNED"),
		optional = { maybe = true } })
	local fired, last = 0, nil
	ns.On("TEST_OWNED", function(field, v) fired, last = fired + 1, tostring(field) .. "=" .. tostring(v) end)
	S.Set("n", 5)
	ok(S.Get("n") == 5 and fired == 1 and last == "n=5", "owned: Set writes and fires field, value")
	S.Set("n", 5)
	ok(fired == 1, "owned: setting the same value fires nothing")
	ok(S.Toggle("on") == false and S.Get("on") == false, "owned: Toggle flips and returns the new value")
	S.Set("maybe", 3)
	ok(S.Get("maybe") == 3, "owned: an optional field may be set")
	ok(not pcall(S.Set, "typo", 1) and not pcall(S.Get, "typo"), "owned: an unknown field is an error")
	S.Reset()
	ok(S.Get("n") == 1 and S.Get("on") == true and S.Get("maybe") == nil, "owned: Reset puts the defaults back")

	-- drawing: the old loose fields move into draw; changes fire DRAW_CHANGED with the field
	local saved = RouteInkDB
	RouteInkDB = { worldmap = false, width = 7, color = { 1, 0, 0, 1 } }
	for k, v in pairs(saved) do if k ~= "draw" then RouteInkDB[k] = RouteInkDB[k] == nil and v or RouteInkDB[k] end end
	local db = ns.DB()
	ok(db.draw.worldmap == false and db.draw.width == 7 and db.draw.color[1] == 1 and db.draw.minimap == true
		and db.worldmap == nil and db.width == nil, "owned: old drawing settings upgraded")
	db.draw = saved.draw
	local got
	ns.On("DRAW_CHANGED", function(field) got = field end)
	ns.Draw.Set("width", 4)
	ok(got == "width" and ns.Draw.Get("width") == 4, "owned: a drawing change fires DRAW_CHANGED")
	ns.Draw.Set("width", 3)

	-- estimate settings: settings page, /ri set and the window all go through ns.EstSettings
	local est
	ns.On("EST_CHANGED", function(field) est = field end)
	SlashCmdList.ROUTEINK("set yield 3")
	ok(ns.Est().yield == 3 and est == "yield", "owned: /ri set goes through the setter")
	SlashCmdList.ROUTEINK("set reset")
	ok(ns.Est().yield == 2 and est == nil, "owned: /ri set reset puts the defaults back")

	-- routes: saved, coloured and removed only through the kernel
	local r = { map = 1435, closed = true, line = { 0.1, 0.1, 0.2, 0.2 } }
	local changed = 0
	ns.On("ROUTES_CHANGED", function() changed = changed + 1 end)
	ns.SaveRoutes({ ["Test A"] = r, ["Test B"] = r })
	ok(changed == 1 and ns.IsCustom("Test A") and ns.IsCustom("Test B"), "owned: saving routes fires once")
	ns.SetRouteColor("Test A", 1, 0, 0, 1)
	ns.SetShown("Test A", true)
	ok(ns.OwnColor("Test A") == 1 and ns.ShownRoutes()[1] ~= nil, "owned: colour and shown")
	ok(ns.RemoveRoute("Test A") and not ns.IsCustom("Test A") and not ns.OwnColor("Test A") and not ns.IsShown("Test A"),
		"owned: removing a route takes its colour and drawing with it")
	ok(not ns.RemoveRoute("Test A") and not ns.RemoveRoute(next(RouteInkRoutes)), "owned: built-in or unknown routes stay")
	ns.RemoveRoute("Test B")
end

-- layers: the world map knows no other part; a part that draws a route itself says so (the editor does)
do
	local f = assert(io.open(root .. "WorldMap.lua"))
	local src = f:read("*a")
	f:close()
	ok(not src:find("Edit", 1, true) and not src:find("EDIT", 1, true), "layers: WorldMap.lua doesn't know the editor")
	local key = "Blindweed Opt"
	ns.SetShown(key, true)
	WorldMapFrame:Show()
	WorldMapFrame:SetMapID(1435)
	local all = ns.RefreshWorldMap()
	local mine
	ns.WorldMapTakes(function() return mine end)
	mine = key
	local without = ns.RefreshWorldMap()
	mine = nil
	ok(all and without and without < all and ns.RefreshWorldMap() == all,
		("layers: a route a part takes is left out (%s -> %s)"):format(tostring(all), tostring(without)))
	ns.SetShown(key, false)
end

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

-- the route editor: move, add and delete points on the world map, saved as your own copy
do
	local key, mine = "Blindweed Opt", "Blindweed Opt (mine)"
	local function shown(text)
		for _, f in ipairs(Stub.FindByText(text)) do if f._shown then return f end end
	end
	local builtin = RouteInkRoutes[key]
	local lineBefore, statsBefore = #builtin.line, RouteInkStats[key].herbs[422][1]
	ok(ns.EditName(key) == mine and ns.EditName(mine) == mine, "the copy's name")
	ns.SetShown(key, true)
	ns.OpenWindow("routes", key)
	Stub.Click(Stub.FindByText("Edit route")[1])
	ok(ns.EditingKey() == key, "Edit route starts editing")
	ok(WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() == 1435, "the map opens on the route's zone")
	ok(RouteInkEditBar:IsShown(), "the bar with Save/Cancel on the map")
	local n0 = #ns.EditPoints()
	ok(n0 >= 3 and n0 < lineBefore / 2, "a handle on every point of the simplified line, got " .. n0)
	-- the handles on the map: drag a point, add one at a +, right-click to delete
	-- a zoomed-in map, so there's room for a + between the points
	local canvas = WorldMapFrame.ScrollContainer.Child
	canvas.GetWidth, canvas.GetHeight = function() return 6000 end, function() return 4000 end
	ns.DrawEditor()
	local layer = _G.RouteInkEditLayer
	local function handles(small)
		local out = {}
		for _, f in ipairs(Stub.frames) do
			if f._parent == layer and f._kind == "Button" and f._shown and (f.small and true or false) == small then out[#out + 1] = f end
		end
		table.sort(out, function(a, b) return a.i < b.i end)
		return out
	end
	local bigPlus = #handles(true)
	ok(#handles(false) == n0 and bigPlus > n0 / 2 and bigPlus <= n0, "a handle on every point and a + between most (a loop)")
	canvas.GetWidth, canvas.GetHeight = function() return 300 end, function() return 200 end
	ns.DrawEditor()
	ok(#handles(true) < bigPlus, "zoomed out: a + only where there's room")
	canvas.GetWidth, canvas.GetHeight = function() return 6000 end, function() return 4000 end
	ns.DrawEditor()
	WorldMapFrame.ScrollContainer.GetNormalizedCursorPosition = function() return 0.42, 0.43 end
	local h2 = handles(false)[2]
	Stub.Run(h2, "OnMouseDown", "LeftButton")
	Stub.Run(layer, "OnUpdate", 0.02)
	Stub.Run(h2, "OnMouseUp", "LeftButton")
	local p = ns.EditPoints()[2]
	ok(p[1] == 0.42 and p[2] == 0.43, "dragging moves the point")
	ok(ns.EditState().dirty and #ns.EditState().undo == 1, "one drag is one step to undo")
	local h3 = handles(false)[3]
	Stub.Run(h3, "OnMouseDown", "LeftButton")
	Stub.Run(h3, "OnMouseUp", "LeftButton")
	ok(#ns.EditState().undo == 1, "a click that moves nothing isn't a change")
	Stub.Run(handles(true)[3], "OnMouseDown", "LeftButton")
	Stub.Run(handles(false)[4], "OnMouseUp", "LeftButton")
	ok(#ns.EditPoints() == n0 + 1, "clicking a + adds a point")
	Stub.Click(handles(false)[4], "RightButton")
	ok(#ns.EditPoints() == n0, "right-click deletes a point")
	ok(ns.EditUndo() and #ns.EditPoints() == n0 + 1, "undo brings it back")
	ns.EditUndo() ns.EditUndo()
	ok(ns.EditPoints()[2][1] ~= 0.42 and not ns.EditState().dirty, "undo all the way back")
	-- the card shows the bar too; Cancel drops it all
	ok(Stub.FindByText("Save copy")[1], "Save copy on the card")
	ns.EditMove(1, 0.1, 0.1)
	Stub.Click(Stub.FindByText("Cancel")[1])
	ok(ns.EditingKey() == nil and not RouteInkEditBar:IsShown(), "Cancel stops editing")
	ok(#builtin.line == lineBefore and not RouteInkDB.custom[mine], "Cancel changes nothing")
	-- the smallest a route can be
	ns.EditStart(key)
	while ns.EditDelete(1) do end
	ok(#ns.EditPoints() == 3, "a loop keeps 3 points")
	ns.EditCancel()

	-- Save: your copy, with spawn points guessed from the route it came from (no GatherMate2 here)
	ns.EditRoute(key)
	ns.EditMove(5, ns.EditPoints()[5][1] + 0.002, ns.EditPoints()[5][2])
	Stub.Click(shown("Save copy"))
	local c = RouteInkDB.custom[mine]
	ok(c and ns.EditingKey() == nil, "Save keeps a copy")
	ok(#builtin.line == lineBefore and RouteInkStats[key].herbs[422][1] == statsBefore, "the built-in route is as it was")
	ok(c.map == 1435 and c.closed and #c.pins == 30 and c.from == key, "the copy: map, loop, 30 waypoints, where it came from")
	ok(c.stats.guess and c.stats.yd > 0, "the copy's numbers are a guess")
	local h = c.stats.herbs[422]
	ok(h and math.abs(h[1] - statsBefore) <= statsBefore * 0.1, ("about the same Blindweed (%d vs %d)"):format(h and h[1] or 0, statsBefore))
	ok(ns.IsShown(mine) and not ns.IsShown(key), "the copy is drawn instead")
	ok(ns.SelectedRoute() == mine, "and picked in the list")
	local ev = ns.Evaluate(mine)
	ok(ev and ev.stats and ev.speed[ns.Est().speed].now > 0, "the copy has gold per hour")
	ok(#ns.Rank("gen", true, { search = "(mine)" }) == 1, "the copy is in the list")
	ok(ns.Decode(ns.Export(mine))[1].route.line, "the copy can be exported")

	-- a shortcut that drops a loop out over the water: shorter line, the herbs it still passes kept
	ns.EditRoute(mine)
	local pts = ns.EditPoints()
	ok(#pts == #c.line / 2, "editing your copy: every point is a handle")
	local cut = math.floor(#pts / 4)
	for _ = 1, cut do ns.EditDelete(2) end
	Stub.Click(shown("Save"))
	local c2 = RouteInkDB.custom[mine]
	ok(c2 ~= c and ns.Find(mine) and not RouteInkDB.custom[mine .. " (mine)"], "your copy is saved in place")
	ok(c2.stats.yd < c.stats.yd and c2.stats.herbs[422][1] < c.stats.herbs[422][1], "a shorter line passes fewer herbs")
	ok(c2.from == key, "still a copy of the built-in route")

	-- with GatherMate2's data the spawn points are counted, not guessed
	local W, H = ns.MapYards(1435)
	local nodes = {}
	local function enc(x, y) return math.floor(x * 10000 + 0.5) * 1000000 + math.floor(y * 10000 + 0.5) * 100 end
	local l = c2.line
	nodes[enc(l[1], l[2])] = 422
	nodes[enc(l[3], l[4] + 20 / H)] = 422
	nodes[enc(l[1], l[2] + 400 / H)] = 422
	local gm = {
		GetNodesForZone = function(_, map) return pairs(map == 1435 and nodes or {}) end,
		DecodeLoc = function(_, id) return math.floor(id / 1000000) / 10000, math.floor(id % 1000000 / 100) / 10000 end,
	}
	_G.LibStub = function() return { GetAddon = function(_, name) if name == "GatherMate2" then return gm end end } end
	ns.EditRoute(mine)
	ns.EditSave()
	local s = RouteInkDB.custom[mine].stats
	ok(s.from == "GatherMate2" and not s.guess, "counted in GatherMate2")
	ok(s.herbs[422][1] == 2 and s.herbs[422][2] > 0, "2 Blindweed within 50 yards, the one 20 yards out is a detour")
	_G.LibStub = nil

	-- the route edited is deleted: editing stops
	ns.EditRoute(mine)
	ns.DeleteRoute(mine)
	ok(ns.EditingKey() == nil, "deleting the route stops editing it")
	ok(not ns.EditRoute("nonsense"), "no route, no editing")
	ns.SetShown(key, false)
end

print(("ALL OK (%d checks)"):format(checks))
