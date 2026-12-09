-- The window: every page, tab, button, switch and stepper; measuring from it; the AddOns entry; the run window (UI/*, Settings, Runs).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

local imported = ns.Import(ns.Export("Wintersbite Alterac"))
ok(imported[1] == "Wintersbite Alterac (imported)", "an imported route to delete later")
ns.SetShown("Swamp of Sorrows Mix", true)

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

T.Done("window")
