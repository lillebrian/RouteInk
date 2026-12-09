-- RouteInk: draws the best farming routes on your map, ranked by gold per hour.
-- Core: saved settings, the routes (built in from Routes.lua, plus the ones you imported),
-- a small message bus between the parts, and map helpers they share.

local ADDON, ns = ...
_G.RouteInk = ns            -- (for other addons and /dump; nothing outside relies on it)

ns.NAME = "RouteInk"
local PREFIX = "|cff4da8ffRouteInk:|r "
function ns.Say(msg, ...) print(PREFIX .. (select("#", ...) > 0 and msg:format(...) or msg)) end

--------------------------------------------------------------------------------
-- Saved settings (RouteInkDB, per account)
--------------------------------------------------------------------------------

ns.DEFAULTS = {
	shown = {},              -- routes drawn: [name] = true
	colors = {},             -- your colour per route: [name] = { r, g, b, a }
	custom = {},             -- imported routes: [name] = { map, closed, line, pins, stats, ... }
	worldmap = true,         -- draw on the world map
	continent = true,        -- ... also on the continent's map
	mapPins = true,          -- waypoint markers on the world map
	mapLabels = true,        -- the route's name at its start on the world map
	minimap = true,          -- the line on the minimap
	width = 3,               -- line width
	color = { 0.35, 0.95, 0.35, 0.9 },   -- colour of routes without one of their own
	openmapNotes = false,    -- also write the route into OpenMap's quill and pins (needs /reload)
	hud = true,              -- the small run window while measuring
	farm = { size = 0.55, alpha = 0.7, y = -30 },   -- farm mode: share of the screen height, see-through, up/down
	button = { hide = false, angle = 200 },   -- the minimap button
	ui = { tab = 1, sort = "gen", desc = true, search = "", zoneOnly = false, hideEmpty = false },
	est = {
		active = 0.15,       -- share of spawn points that have a herb when you ride past
		yield = 2,           -- herbs per node
		respawn = 300,       -- seconds before a picked herb is back somewhere (caps short loops)
		gatherMount = 6,     -- seconds per node mounted: dismount, gather, loot, mount up
		gatherWalk = 3,      -- seconds per node on foot
		priceNow = "DBMinBuyout",   -- TSM price source for "now"
		priceGeneral = "DBMarket",  -- TSM price source for "general"
		speed = "60",        -- speed the list and /ri top use
	},
	items = {},              -- herb name -> item id, for herbs not in the built-in list
	runs = {},               -- measured runs per route
	herbPick = {},           -- your own choice per herb: true = always pick it, false = never (nil: RouteInk decides)
	picks = {},              -- every herb picked: where, which and when (for respawn)
}

local function Fill(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then dst[k] = {}; Fill(dst[k], v) else dst[k] = v end
		elseif type(v) == "table" and type(dst[k]) == "table" and next(v) ~= nil and #v == 0 then
			Fill(dst[k], v)
		end
	end
end
ns.Fill = Fill

local filled
function ns.DB()
	local db = RouteInkDB
	if type(db) ~= "table" then db = {}; RouteInkDB = db end
	if filled ~= db then
		-- 0.1.0 had one TSM source ("source"): it was the general price
		if type(db.est) == "table" and db.est.source then
			db.est.priceGeneral = db.est.priceGeneral or db.est.source
			db.est.source = nil
		end
		Fill(db, ns.DEFAULTS)
		filled = db
	end
	return db
end

function ns.Est() return ns.DB().est end

--------------------------------------------------------------------------------
-- Messages between the parts: ns.On(name, fn), ns.Fire(name, ...)
--   game events go through the same: ns.On("PLAYER_LOGIN", fn)
--   ROUTES_CHANGED   routes added or deleted
--   SHOWN_CHANGED    a route was drawn or taken off, or a route's colour changed
--   DRAW_CHANGED     a drawing setting changed (world map, minimap, width, ...)
--   EST_CHANGED      an estimate setting or price source changed
--------------------------------------------------------------------------------

local handlers = {}
local eventFrame = CreateFrame("Frame")
local INTERNAL = { FARM_CHANGED = true, ROUTES_CHANGED = true, SHOWN_CHANGED = true, DRAW_CHANGED = true, EST_CHANGED = true,
	RUN_CHANGED = true, RI_READY = true }

function ns.On(name, fn)
	if not handlers[name] then
		handlers[name] = {}
		if not INTERNAL[name] then pcall(eventFrame.RegisterEvent, eventFrame, name) end
	end
	table.insert(handlers[name], fn)
end

function ns.Fire(name, ...)
	for _, fn in ipairs(handlers[name] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then geterrorhandler()(err) end
	end
end

eventFrame:SetScript("OnEvent", function(_, event, ...) ns.Fire(event, ...) end)

--------------------------------------------------------------------------------
-- Routes: built in (RouteInkRoutes / RouteInkStats from Routes.lua) and imported (RouteInkDB.custom)
--------------------------------------------------------------------------------

local merged

function ns.Routes()
	if merged then return merged end
	merged = {}
	for key, r in pairs(RouteInkRoutes or {}) do merged[key] = r end
	for key, r in pairs(ns.DB().custom) do merged[key] = r end
	return merged
end

ns.On("ROUTES_CHANGED", function() merged = nil end)

function ns.IsCustom(key) return ns.DB().custom[key] ~= nil end

-- a route's numbers (spawn points along it), or nil
function ns.Stats(key)
	local c = ns.DB().custom[key]
	if c then return c.stats end
	return RouteInkStats and RouteInkStats[key]
end

-- (case doesn't matter) -> key, route
function ns.Find(name)
	if not name or name == "" then return end
	local routes = ns.Routes()
	if routes[name] then return name, routes[name] end
	local want = name:lower()
	for key, r in pairs(routes) do
		if key:lower() == want then return key, r end
	end
end

function ns.ZoneName(mapID)
	local info = mapID and C_Map.GetMapInfo(mapID)
	return info and info.name or tostring(mapID)
end

-- the levels of the classic zones (their monsters), by map
local ZONE_LEVELS = {
	[1411] = { 1, 10 },  [1412] = { 1, 10 },  [1413] = { 10, 25 }, [1416] = { 30, 40 }, [1417] = { 30, 40 },
	[1418] = { 35, 45 }, [1419] = { 45, 55 }, [1420] = { 1, 10 },  [1421] = { 10, 20 }, [1422] = { 51, 58 },
	[1423] = { 53, 60 }, [1424] = { 20, 30 }, [1425] = { 40, 50 }, [1426] = { 1, 10 },  [1427] = { 43, 50 },
	[1428] = { 50, 58 }, [1429] = { 1, 10 },  [1430] = { 55, 60 }, [1431] = { 18, 30 }, [1432] = { 10, 20 },
	[1433] = { 15, 25 }, [1434] = { 30, 45 }, [1435] = { 35, 45 }, [1436] = { 10, 20 }, [1437] = { 20, 30 },
	[1438] = { 1, 10 },  [1439] = { 10, 20 }, [1440] = { 18, 30 }, [1441] = { 25, 35 }, [1442] = { 15, 27 },
	[1443] = { 30, 40 }, [1444] = { 40, 50 }, [1445] = { 35, 45 }, [1446] = { 40, 50 }, [1447] = { 45, 55 },
	[1448] = { 48, 55 }, [1449] = { 48, 55 }, [1451] = { 55, 60 }, [1452] = { 55, 60 },
}

-- the level to farm a route at: the top of its zone's levels, so its monsters don't keep stopping you
-- (a route's own "level" wins); returns recommended, zone low, zone high, or nil when the zone isn't known
function ns.RouteLevel(key)
	local _, r = ns.Find(key)
	if not r then return end
	local z = ZONE_LEVELS[r.map]
	local rec = tonumber(r.level) or (z and z[2])
	if not rec then return end
	return rec, z and z[1] or rec, z and z[2] or rec
end

-- the colour for a level, against yours: red below the zone, orange below the recommended level
function ns.LevelColor(rec, lo)
	local me = UnitLevel and UnitLevel("player") or 60
	if type(me) ~= "number" then return "|cffdddddd" end
	if me < lo then return "|cffff5544" elseif me < rec then return "|cffffaa33" end
	return "|cffdddddd"
end

-- OpenMap's colour numbers (Routes.lua's "color"), as colours
local PALETTE = {
	[1] = { 1.00, 0.82, 0.20, 0.9 },   -- gold
	[2] = { 1.00, 0.30, 0.25, 0.9 },   -- red
	[3] = { 0.35, 0.95, 0.35, 0.9 },   -- green
	[4] = { 0.35, 0.65, 1.00, 0.9 },   -- blue
	[5] = { 0.80, 0.45, 1.00, 0.9 },   -- purple
}

function ns.RouteColor(key)
	local c = ns.DB().colors[key]
	if type(c) == "table" and c[1] then return c[1], c[2], c[3], c[4] or 0.9 end
	local _, r = ns.Find(key)
	local p = r and PALETTE[r.color]
	if p and r.color ~= 3 then return p[1], p[2], p[3], p[4] end
	c = ns.DB().color
	return c[1], c[2], c[3], c[4] or 0.9
end

function ns.SetShown(key, on)
	local db = ns.DB()
	db.shown[key] = on and true or nil
	ns.Fire("SHOWN_CHANGED", key, on and true or false)
end

function ns.IsShown(key) return ns.DB().shown[key] == true end

--------------------------------------------------------------------------------
-- Map helpers
--------------------------------------------------------------------------------

local yards = {}

-- a uiMap's width and height in yards
function ns.MapYards(mapID)
	local c = yards[mapID]
	if c then return c[1], c[2] end
	local w, h = 1000, 1000
	if C_Map.GetWorldPosFromMapPos and CreateVector2D then
		local _, p00 = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 0))
		local _, p10 = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(1, 0))
		local _, p01 = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 1))
		if p00 and p10 and p01 then
			local ax, ay = p00:GetXY()
			local bx, by = p10:GetXY()
			local cx, cy = p01:GetXY()
			w = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
			h = math.sqrt((cx - ax) ^ 2 + (cy - ay) ^ 2)
			if w < 1 or h < 1 then w, h = 1000, 1000 end
		end
	end
	yards[mapID] = { w, h }
	return w, h
end

function ns.PlayerPos()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not mapID then return end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return end
	local x, y = pos:GetXY()
	if type(x) ~= "number" or (x == 0 and y == 0) then return end
	return mapID, x, y
end

-- a line { x1, y1, x2, y2, ... } (0..1 on a map W x H yards) with points closer than tol yards to
-- the straight line between their neighbours left out (Douglas-Peucker), so drawing it takes fewer pieces
function ns.Simplify(line, tol, W, H)
	local n = math.floor(#line / 2)
	if n <= 2 then return line end
	W, H = W or 1, H or 1
	local keep = { [1] = true, [n] = true }
	local stack = { 1, n }
	while #stack > 0 do
		local b = table.remove(stack)
		local a = table.remove(stack)
		local ax, ay = line[a * 2 - 1] * W, line[a * 2] * H
		local bx, by = line[b * 2 - 1] * W, line[b * 2] * H
		local dx, dy = bx - ax, by - ay
		local len2 = dx * dx + dy * dy
		local worst, at = -1, nil
		for i = a + 1, b - 1 do
			local px, py = line[i * 2 - 1] * W, line[i * 2] * H
			local d
			if len2 == 0 then
				d = (px - ax) ^ 2 + (py - ay) ^ 2
			else
				local t = ((px - ax) * dx + (py - ay) * dy) / len2
				if t < 0 then t = 0 elseif t > 1 then t = 1 end
				d = (px - ax - t * dx) ^ 2 + (py - ay - t * dy) ^ 2
			end
			if d > worst then worst, at = d, i end
		end
		if at and worst > tol * tol then
			keep[at] = true
			stack[#stack + 1], stack[#stack + 2] = a, at
			stack[#stack + 1], stack[#stack + 2] = at, b
		end
	end
	local out = {}
	for i = 1, n do
		if keep[i] then out[#out + 1], out[#out + 2] = line[i * 2 - 1], line[i * 2] end
	end
	return out
end

-- a route's line, simplified to about 3 yards (cached)
local simple = setmetatable({}, { __mode = "k" })
function ns.SimpleLine(r)
	local s = simple[r]
	if s then return s end
	local W, H = ns.MapYards(r.map)
	s = ns.Simplify(r.line or {}, 3, W, H)
	simple[r] = s
	return s
end

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	ns.DB()
	ns.Fire("ROUTES_CHANGED")
	ns.Fire("RI_READY")
end)
