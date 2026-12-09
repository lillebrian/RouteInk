-- RouteInk: other addons, all optional
--   OpenMap  a switch in its menu for RouteInk's lines; and (if you want it) the route also written into
--            OpenMap's own quill and pins, as 0.1.0 did (OpenMapDB.worldmap.sketch / .pins, tagged
--            routeInk = name; OpenMap reads them at load, so that part needs a /reload)
--   TomTom   a route's waypoints as TomTom waypoints, for its arrow

local _, ns = ...
local Say = ns.Say

ns.Defaults("openmapNotes", false)   -- also write the route into OpenMap's quill and pins (needs /reload)

--------------------------------------------------------------------------------
-- OpenMap notes (quill + pins)
--------------------------------------------------------------------------------

local function OpenMapData()
	local wm = OpenMapDB and OpenMapDB.worldmap
	if type(wm) ~= "table" or type(wm.sketch) ~= "table" or type(wm.pins) ~= "table" then return end
	wm.sketch.strokes = wm.sketch.strokes or {}
	wm.sketch.nextId = wm.sketch.nextId or 1
	wm.pins.list = wm.pins.list or {}
	wm.pins.nextId = wm.pins.nextId or 1
	return wm
end

-- a route's strokes and pins taken off (key nil: all of RouteInk's; also the earlier Danish addon's, tagged "rute")
local function Remove(wm, key)
	local n = 0
	for _, list in ipairs({ wm.sketch.strokes, wm.pins.list }) do
		for i = #list, 1, -1 do
			local tag = list[i].routeInk or list[i].rute
			if tag and (key == nil or tag == key) then table.remove(list, i) n = n + 1 end
		end
	end
	return n
end

-- how many strokes and pins RouteInk has in OpenMap's data
function ns.OpenMapNoteCount()
	local wm = OpenMapData()
	if not wm then return 0 end
	local n = 0
	for _, list in ipairs({ wm.sketch.strokes, wm.pins.list }) do
		for _, it in ipairs(list) do if it.routeInk or it.rute then n = n + 1 end end
	end
	return n
end

local function Round(v) return math.floor(v * 1e5 + 0.5) / 1e5 end

local function AddNotes(key)
	local _, r = ns.Find(key)
	local wm = OpenMapData()
	if not r or not wm or not OpenMapAPI or not OpenMapAPI.WorldFromMap then return false end
	local pts, line = {}, ns.SimpleLine(r)
	for i = 1, #line - 1, 2 do
		local u, v = OpenMapAPI.WorldFromMap(r.map, line[i], line[i + 1])
		if u and v then pts[#pts + 1], pts[#pts + 2] = Round(u), Round(v) end
	end
	if #pts < 4 then return false end
	if r.closed then pts[#pts + 1], pts[#pts + 2] = pts[1], pts[2] end
	Remove(wm, key)
	table.insert(wm.sketch.strokes, { id = wm.sketch.nextId, tool = "quill", ink = r.ink or 4, size = r.size or 2,
		pts = pts, routeInk = key })
	wm.sketch.nextId = wm.sketch.nextId + 1
	local pins = r.pins or {}
	for k, p in ipairs(pins) do
		table.insert(wm.pins.list, { id = wm.pins.nextId, map = r.map, x = p[1], y = p[2],
			note = ("%s %d/%d"):format(key, k, #pins), color = r.color or 3, at = time(), routeInk = key })
		wm.pins.nextId = wm.pins.nextId + 1
	end
	return true
end

-- all of RouteInk's OpenMap notes taken off; returns how many
function ns.RemoveOpenMapNotes()
	local wm = OpenMapData()
	if not wm then return 0 end
	return Remove(wm, nil)
end

-- the OpenMap notes made to match the drawn routes (when the setting is on)
function ns.SyncOpenMapNotes()
	local wm = OpenMapData()
	if not wm then return end
	Remove(wm, nil)
	if not ns.DB().openmapNotes then return end
	for key in pairs(ns.DB().shown) do AddNotes(key) end
end

ns.On("SHOWN_CHANGED", function(key, on)
	if not ns.DB().openmapNotes then return end
	local wm = OpenMapData()
	if not wm then return end
	if on then AddNotes(key) else Remove(wm, key) end
end)

--------------------------------------------------------------------------------
-- OpenMap menu switch
--------------------------------------------------------------------------------

ns.On("PLAYER_LOGIN", function()
	-- once: 0.1.0 drew the routes as OpenMap quill lines; now RouteInk draws them itself, so they'd show twice
	local db = ns.DB()
	if not db.openmapNotes and not db.toldOpenMap and ns.OpenMapNoteCount() > 0 then
		db.toldOpenMap = true
		C_Timer.After(5, function()
			Say("Routes are now drawn by RouteInk itself. OpenMap still has %d lines and pins from the old way, so "
				.. "routes may show twice: /ri config, then 'Remove them' (and /reload).", ns.OpenMapNoteCount())
		end)
	end
	local api = _G.OpenMapAPI
	if not api or type(api.RegisterMenuToggle) ~= "function" then return end
	pcall(api.RegisterMenuToggle, "RouteInk", {
		id = "lines",
		label = "RouteInk routes",
		icon = "Interface\\Icons\\INV_Misc_Map_01",
		get = function() return ns.DB().worldmap end,
		set = function(v)
			ns.DB().worldmap = v and true or false
			ns.Fire("DRAW_CHANGED")
		end,
		onRightClick = function() ns.ToggleWindow() end,
		rightClickTip = "Open RouteInk",
	})
end)

ns.On("DRAW_CHANGED", function()
	local api = _G.OpenMapAPI
	if api and type(api.RefreshMenuToggles) == "function" then pcall(api.RefreshMenuToggles) end
end)

--------------------------------------------------------------------------------
-- TomTom
--------------------------------------------------------------------------------

local tomtom = {}          -- [route] = { uid, ... }

function ns.HasTomTom() return TomTom and type(TomTom.AddWaypoint) == "function" end

-- a route's waypoints into TomTom (again: the old ones go first); returns how many
function ns.SendToTomTom(key)
	local k, r = ns.Find(key)
	if not k then return 0 end
	if not ns.HasTomTom() then Say("TomTom isn't loaded.") return 0 end
	ns.ClearTomTom(k)
	local uids, pins = {}, r.pins or {}
	for i, p in ipairs(pins) do
		local ok, uid = pcall(TomTom.AddWaypoint, TomTom, r.map, p[1], p[2],
			{ title = ("%s %d/%d"):format(k, i, #pins), persistent = false, minimap = true, world = true, from = "RouteInk" })
		if ok and uid then uids[#uids + 1] = uid end
	end
	tomtom[k] = uids
	Say("%d waypoints of '%s' sent to TomTom.", #uids, k)
	return #uids
end

function ns.ClearTomTom(key)
	local uids = tomtom[key]
	if not uids or not ns.HasTomTom() then return end
	for _, uid in ipairs(uids) do pcall(TomTom.RemoveWaypoint, TomTom, uid) end
	tomtom[key] = nil
end

ns.SettingsSection(60, "OpenMap", function(b)
	local W, C, Say = ns.W, ns.COLORS, ns.Say
	b.RefreshOn("DRAW_CHANGED")
	b.Switch("Also write routes into OpenMap's quill and pins",
		"The way 0.1.0 drew routes. Not needed any more: RouteInk draws on OpenMap's map itself. Shows after /reload.",
		function() return ns.DB().openmapNotes end,
		function(v)
			ns.DB().openmapNotes = v
			ns.SyncOpenMapNotes()
			Say("OpenMap's quill and pins %s. Type /reload to see it.", v and "now carry your drawn routes" or "no longer carry RouteInk's routes")
		end)
	local status = W.Text(b.parent, "GameFontHighlightSmall", nil, C.desc)
	local remove = W.Button(b.parent, "Remove them", 120, function()
		local n = ns.RemoveOpenMapNotes()
		ns.DB().openmapNotes = false
		Say("%d RouteInk lines and pins taken out of OpenMap. Type /reload.", n)
		ns.Fire("DRAW_CHANGED")
	end, "Take every line and pin RouteInk wrote into OpenMap out again (needs /reload).", "danger")
	function status:Refresh()
		local n = ns.OpenMapNoteCount()
		self:SetText(n > 0 and ("OpenMap has %d lines and pins from RouteInk."):format(n) or "OpenMap has no lines or pins from RouteInk.")
		remove:SetEnabled(n > 0)
	end
	b.Place(status, 20)
	b.Place(remove, 36)
end)
