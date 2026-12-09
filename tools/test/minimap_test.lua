-- The minimap: the drawn routes as a line around you (Minimap), its button and the addon menu (Settings, UI/Window).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, runUpdates = T.ns, T.Stub, T.ok, T.runUpdates

-- the minimap's lines shown now (the world map is closed, so every shown line is the minimap's)
local function shownLines()
	local n = 0
	for _, f in ipairs(Stub.frames) do
		if f._kind == "Line" and f._shown then n = n + 1 end
	end
	return n
end

-- the line around you: the routes drawn in the zone you're in, only near you, and gone when switched off
do
	WorldMapFrame:Hide()
	local key = "Swamp of Sorrows Mix"
	local _, r = ns.Find(key)
	local x, y = r.line[1], r.line[2]
	C_Map.GetPlayerMapPosition = function() return CreateVector2D(x, y) end   -- standing on the route's start
	runUpdates()
	ok(shownLines() == 0, "no route drawn: no line")
	ns.SetShown(key, true)
	runUpdates()
	local near = shownLines()
	ok(near > 0, "a drawn route in your zone: a line around you")
	ns.SetShown("Wintersbite Alterac", true)
	runUpdates()
	ok(shownLines() == near, "a route in another zone isn't on your minimap")
	x, y = 0.99, 0.01                                                    -- a corner of the zone, far from the route
	runUpdates()
	ok(shownLines() < near, ("only the part near you (%d -> %d)"):format(near, shownLines()))
	x, y = r.line[1], r.line[2]
	runUpdates()
	ok(shownLines() == near, "back on the route")
	Stub.playerMap = 1417                                                -- into a zone with no drawn route, no event
	runUpdates()
	ok(shownLines() == 0, "another zone: the route stays behind")
	Stub.playerMap = nil
	runUpdates()
	ok(shownLines() == near, "back in the zone: the route again")
	ns.Draw.Set("minimap", false)
	runUpdates()
	ok(shownLines() == 0, "switched off: no line")
	ns.Draw.Set("minimap", true)
	runUpdates()
	ok(shownLines() == near, "switched on again")
	UnitOnTaxi = function() return true end
	runUpdates()
	ok(shownLines() == 0, "on a flight: no line")
	UnitOnTaxi = function() return false end
	ns.SetShown(key, false)
	runUpdates()
	ok(shownLines() == 0, "taken off the map: no line")
	ns.SetShown("Wintersbite Alterac", false)
end

-- the addon menu's entry opens and closes the window
RouteInk_OnAddonCompartmentClick()
ok(RouteInkFrame and RouteInkFrame:IsShown(), "addon menu: opens the window")
RouteInk_OnAddonCompartmentClick()
ok(not RouteInkFrame:IsShown(), "addon menu: again closes it")

-- the button: left opens the window, right switches the drawn routes, middle farm mode, drag moves it
local mb = _G.RouteInkMinimapButton
ok(mb and mb:GetParent() == Minimap, "a button on the minimap")
Stub.Click(mb, "LeftButton")
ok(RouteInkFrame:IsShown(), "left-click: the window")
Stub.Click(mb, "LeftButton")
ok(not RouteInkFrame:IsShown(), "left-click again: closed")
Stub.Click(mb, "RightButton")
ok(not ns.Draw.Get("worldmap") and not ns.Draw.Get("minimap"), "right-click: routes off the maps")
Stub.Click(mb, "RightButton")
ok(ns.Draw.Get("worldmap") and ns.Draw.Get("minimap"), "right-click again: back on")
ns.Draw.Set("minimap", false)
Stub.Click(mb, "RightButton")
ok(not ns.Draw.Get("worldmap") and not ns.Draw.Get("minimap"), "right-click with one on: both off")
Stub.Click(mb, "RightButton")
Stub.Click(mb, "MiddleButton")
ok(ns.IsFarming(), "middle-click: farm mode")
Stub.Click(mb, "MiddleButton")
ok(not ns.IsFarming(), "middle-click again: farm mode off")
GetCursorPosition = function() return 100, 200 end                     -- straight above the minimap's middle
Stub.Run(mb, "OnDragStart")
runUpdates()
Stub.Run(mb, "OnDragStop")
ok(math.abs(ns.DB().button.angle - 90) < 0.01, "drag: the button goes where you drop it, got " .. ns.DB().button.angle)
ok(mb:GetScript("OnUpdate") == nil, "drag: stops following the mouse when dropped")
Stub.Run(mb, "OnEnter")
Stub.Run(mb, "OnLeave")

T.Done("minimap")
