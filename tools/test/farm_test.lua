-- Farm mode: the minimap in the middle of the screen, only the map, and back as it was (Farm).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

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

T.Done("farm")
