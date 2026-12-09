-- The route editor: move, add and delete points on the world map, saved as your own copy (Editor).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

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

T.Done("editor")
