-- RouteInk: routes as text, to share and to import
--   RINK1:<fields>:<check>   fields joined by ";", each "x=value":
--     n  name (escaped: %XX for anything but letters, digits and - _ ' ( ) . ,)
--     m  uiMapID       c  1 = closed loop       k  colour number (OpenMap's 1-5)
--     l  the line, p  the waypoints: x, y (0..1) as 0..10000 in 3 base-36 digits each, no separators
--     y  length in yards, r  radius the spawn points were counted in
--     h  spawn points: nodeID.count.detour, ... (GatherMate2 node ids)
--   check: 4 base-36 digits over the fields, so a string cut short when copied is caught
--   Any number of routes in one text: each starts with RINK1: and ends at a space or line break.

local _, ns = ...
local Say = ns.Say

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

local function B36(v, width)
	v = math.floor(v)
	local s = ""
	for _ = 1, width do
		local d = v % 36
		s = DIGITS:sub(d + 1, d + 1) .. s
		v = math.floor(v / 36)
	end
	return s
end

local function Coords(list)
	local t = {}
	for i = 1, #list do
		local v = math.floor(math.max(0, math.min(1, list[i])) * 1e4 + 0.5)
		t[#t + 1] = B36(v, 3)
	end
	return table.concat(t)
end

local function UnCoords(s)
	if not s or #s % 6 ~= 0 then return end
	local t = {}
	for i = 1, #s, 3 do
		local v = tonumber(s:sub(i, i + 2), 36)
		if not v or v > 1e4 then return end
		t[#t + 1] = v / 1e4
	end
	return t
end

local function Escape(s) return (s:gsub("[^%w%-_'%(%)%.,]", function(c) return ("%%%02X"):format(c:byte()) end)) end
local function Unescape(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end

local function Check(s)
	local sum = 0
	for i = 1, #s do sum = (sum * 31 + s:byte(i)) % 1679616 end
	return B36(sum, 4)
end

-- a route as one line of text, or nil
function ns.Export(key)
	local k, r = ns.Find(key)
	if not k then return end
	local f = { "n=" .. Escape(k), "m=" .. r.map }
	if r.closed then f[#f + 1] = "c=1" end
	if r.color then f[#f + 1] = "k=" .. r.color end
	f[#f + 1] = "l=" .. Coords(ns.SimpleLine(r))
	local pins = {}
	for _, p in ipairs(r.pins or {}) do pins[#pins + 1], pins[#pins + 2] = p[1], p[2] end
	if #pins > 0 then f[#f + 1] = "p=" .. Coords(pins) end
	local s = ns.Stats(k)
	if s then
		f[#f + 1] = "y=" .. math.floor((s.yd or 0) + 0.5)
		f[#f + 1] = "r=" .. math.floor((s.r or 50) + 0.5)
		local h = {}
		for id, c in pairs(s.herbs or {}) do
			h[#h + 1] = ("%d.%d.%d"):format(id, c[1] or 0, math.floor((c[2] or 0) + 0.5))
		end
		table.sort(h)
		if #h > 0 then f[#f + 1] = "h=" .. table.concat(h, ",") end
	end
	local body = table.concat(f, ";")
	return "RINK1:" .. body .. ":" .. Check(body)
end

-- one RINK1 string -> { name, route = { map, closed, color, line, pins }, stats } or nil, why not
local function DecodeOne(token)
	local body, check = token:match("^RINK1:(.+):(%w%w%w%w)$")
	if not body then return nil, "not a RouteInk route" end
	if Check(body) ~= check then return nil, "damaged or cut short (copy it again)" end
	local f = {}
	for part in body:gmatch("[^;]+") do
		local k, v = part:match("^(%a)=(.*)$")
		if k then f[k] = v end
	end
	local name = f.n and Unescape(f.n)
	local map = tonumber(f.m)
	local line = UnCoords(f.l)
	if not name or name == "" or not map then return nil, "no name or map" end
	if not line or #line < 4 then return nil, "no line" end
	local route = { map = map, closed = f.c == "1", color = tonumber(f.k), line = line, pins = {} }
	local pins = f.p and UnCoords(f.p)
	if pins then for i = 1, #pins - 1, 2 do route.pins[#route.pins + 1] = { pins[i], pins[i + 1] } end end
	local stats
	if f.y then
		stats = { yd = tonumber(f.y) or 0, r = tonumber(f.r) or 50, herbs = {} }
		for id, count, detour in (f.h or ""):gmatch("(%d+)%.(%d+)%.(%d+)") do
			stats.herbs[tonumber(id)] = { tonumber(count), tonumber(detour) }
		end
	end
	return { name = name, route = route, stats = stats }
end

-- every RINK1 string in a text -> list of decoded routes, list of problems
function ns.Decode(text)
	local found, problems = {}, {}
	for token in (text or ""):gmatch("RINK1:[^%s]+") do
		local d, why = DecodeOne(token)
		if d then found[#found + 1] = d else problems[#problems + 1] = why end
	end
	return found, problems
end

-- import every route in a text; returns names imported, problems
--   an imported route with the name of one you imported before replaces it; one with the name of a
--   built-in route gets " (imported)" added
function ns.Import(text)
	local found, problems = ns.Decode(text)
	local db, names = ns.DB(), {}
	for _, d in ipairs(found) do
		local name = d.name
		if RouteInkRoutes and RouteInkRoutes[name] then name = name .. " (imported)" end
		local r = d.route
		r.stats, r.imported = d.stats, time()
		db.custom[name] = r
		names[#names + 1] = name
	end
	if #names > 0 then ns.Fire("ROUTES_CHANGED") end
	return names, problems
end

-- delete a route you imported (built-in routes can't be deleted)
function ns.DeleteRoute(key)
	local k = ns.Find(key)
	if not k or not ns.IsCustom(k) then return false end
	if ns.IsShown(k) then ns.SetShown(k, false) end
	local db = ns.DB()
	db.custom[k], db.colors[k] = nil, nil
	ns.Fire("ROUTES_CHANGED")
	Say("'%s' deleted.", k)
	return true
end
