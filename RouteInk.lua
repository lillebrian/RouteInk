-- RouteInk: farming routes from Routes.lua (written by billede-til-rute.ps1)
--   world map: the route as an OpenMap quill stroke, its waypoints as OpenMap pins (both kept in
--              OpenMap's own data, OpenMapDB.worldmap.sketch / .pins, tagged with the route's name)
--   minimap:   the routes you've drawn, as a line around you while you're in their zone
-- /routeink (or /ri)               list the routes
-- /routeink draw <name>            draw a route (quill + pins + minimap), then /reload
-- /routeink clear <name>           take a route off again, then /reload
-- /routeink minimap                minimap line on / off
-- /routeink top                    routes ranked by gold per hour (needs the numbers from rute-stats.ps1)
-- /routeink stats <name>           a route's spawn points, and per hour on foot, at 60% and 100% mount
-- /routeink set ...                the guesses behind it (active share, herbs per node, respawn, price source)
-- /routeink start <name> / stop    measure a real run; /routeink session shows it while you ride
-- /routeink respawn [zone|herb]    how long before the same spot gave a herb again (from every herb you pick)

local PREFIX = "|cff66dd55RouteInk:|r "
local function Say(msg, ...) print(PREFIX .. (select("#", ...) > 0 and msg:format(...) or msg)) end

local function Routes() return RouteInkRoutes or {} end

local function DB()
	RouteInkDB = RouteInkDB or {}
	RouteInkDB.shown = RouteInkDB.shown or {}
	if RouteInkDB.minimap == nil then RouteInkDB.minimap = true end
	return RouteInkDB
end

local function Find(name)
	if not name or name == "" then return end
	local want = name:lower()
	for key, r in pairs(Routes()) do
		if key:lower() == want then return key, r end
	end
end

--------------------------------------------------------------------------------
-- World map: OpenMap's quill and pins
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

-- a route's strokes and pins taken off (also those of the earlier Danish addon, tagged "rute")
local function Remove(wm, key)
	local n = 0
	for _, list in ipairs({ wm.sketch.strokes, wm.pins.list }) do
		for i = #list, 1, -1 do
			if list[i].routeInk == key or list[i].rute == key then table.remove(list, i) n = n + 1 end
		end
	end
	return n
end

local function Round(v) return math.floor(v * 1e5 + 0.5) / 1e5 end

local Rebuild   -- (minimap, below)

local function Draw(name)
	local key, r = Find(name)
	if not key then Say("No route called '%s'. Type /routeink to list them.", tostring(name)) return end
	local wm = OpenMapData()
	if not wm or not OpenMapAPI or not OpenMapAPI.WorldFromMap then
		Say("OpenMap isn't ready. Is it enabled?") return
	end
	-- the line on OpenMap's world (u, v)
	local pts, line = {}, r.line or {}
	for i = 1, #line - 1, 2 do
		local u, v = OpenMapAPI.WorldFromMap(r.map, line[i], line[i + 1])
		if u and v then pts[#pts + 1], pts[#pts + 2] = Round(u), Round(v) end
	end
	if #pts < 4 then
		Say("Couldn't place the route on map %d. Open the world map once and try again.", r.map) return
	end
	if r.closed then pts[#pts + 1], pts[#pts + 2] = pts[1], pts[2] end
	local removed = Remove(wm, key)
	table.insert(wm.sketch.strokes, { id = wm.sketch.nextId, tool = "quill", ink = r.ink or 4, size = r.size or 2,
		pts = pts, routeInk = key })
	wm.sketch.nextId = wm.sketch.nextId + 1
	local pins = r.pins or {}
	for k, p in ipairs(pins) do
		table.insert(wm.pins.list, { id = wm.pins.nextId, map = r.map, x = p[1], y = p[2],
			note = ("%s %d/%d"):format(key, k, #pins), color = r.color or 3, at = time(), routeInk = key })
		wm.pins.nextId = wm.pins.nextId + 1
	end
	DB().shown[key] = true
	Rebuild()
	Say("'%s' drawn: 1 quill line (%d points) and %d pins%s. Type /reload to see it on the world map.",
		key, #pts / 2, #pins, removed > 0 and " (the old one was replaced)" or "")
end

local function Clear(name)
	local key = Find(name) or name
	local wm = OpenMapData()
	if not wm then Say("OpenMap isn't ready.") return end
	local n = Remove(wm, key)
	DB().shown[key] = nil
	Rebuild()
	if n > 0 then Say("'%s' taken off (%d lines/pins). Type /reload.", key, n)
	else Say("Nothing of '%s' on the map.", key) end
end

local function List()
	local names = {}
	for key, r in pairs(Routes()) do
		local info = C_Map.GetMapInfo(r.map)
		names[#names + 1] = ("%s (%s, %d pins%s)"):format(key, info and info.name or r.map, #(r.pins or {}),
			DB().shown[key] and ", drawn" or "")
	end
	table.sort(names)
	if #names == 0 then Say("No routes in Routes.lua yet. Run billede-til-rute.ps1, then /reload.") return end
	Say("Routes: %s", table.concat(names, ", "))
	Say("/ri draw <name>, /ri clear <name>, /ri minimap (now %s)", DB().minimap and "on" or "off")
	Say("Per hour: /ri top, /ri stats <name>, /ri set (the guesses). Measure a run: /ri start <name>, /ri stop. Respawn: /ri respawn")
end

--------------------------------------------------------------------------------
-- Minimap: the drawn routes of the zone you're in, as a line around you
--------------------------------------------------------------------------------

local STEP_YARDS = 8                         -- the line's points, this far apart
local COLOR = { 0.35, 0.95, 0.35, 0.9 }
local SIZE = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }   -- (outdoor, diameter)

local holder = CreateFrame("Frame", nil, Minimap)
holder:SetAllPoints(Minimap)
holder:SetFrameLevel(Minimap:GetFrameLevel() + 5)
local lines, marks = {}, {}
local active = {}                            -- { { pts = { yx, yy, ... } (yards), wps = { ... } } }
local activeMap, W, H

local function MapYards(mapID)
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
	return w, h
end

local function PlayerPos()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not mapID then return end
	local pos = C_Map.GetPlayerMapPosition(mapID, "player")
	if not pos then return end
	local x, y = pos:GetXY()
	if type(x) ~= "number" or (x == 0 and y == 0) then return end
	return mapID, x, y
end

local function ViewRadius(zoom)
	local r
	if C_Minimap and C_Minimap.GetViewRadius then
		local ok, v = pcall(C_Minimap.GetViewRadius); if ok then r = v end
	end
	if type(r) == "number" and r > 0 then return r end
	return (SIZE[zoom or 0] or 466) / 2
end

local function HideAll()
	for i = 1, #lines do lines[i]:Hide() end
	for i = 1, #marks do marks[i]:Hide() end
end

-- the routes to show here, resampled every STEP_YARDS (in yards on the zone)
Rebuild = function()
	wipe(active)
	activeMap = nil
	HideAll()
	if not DB().minimap then return end
	local mapID = PlayerPos()
	if not mapID then return end
	activeMap = mapID
	W, H = MapYards(mapID)
	for key in pairs(DB().shown) do
		local _, r = Find(key)
		if r and r.map == mapID and r.line and #r.line >= 4 then
			local src, pts = r.line, {}
			local function add(x, y) pts[#pts + 1], pts[#pts + 2] = x * W, y * H end
			add(src[1], src[2])
			local n = #src / 2
			local last = r.closed and n + 1 or n
			for k = 2, last do
				local i = ((k - 1) % n) * 2 + 1
				local x0, y0 = pts[#pts - 1], pts[#pts]
				local x1, y1 = src[i] * W, src[i + 1] * H
				local d = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
				if d >= STEP_YARDS then
					local steps = math.floor(d / STEP_YARDS)
					for s = 1, steps do
						local t = s / steps
						pts[#pts + 1], pts[#pts + 2] = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
					end
				end
			end
			local wps = {}
			for _, p in ipairs(r.pins or {}) do wps[#wps + 1], wps[#wps + 2] = p[1] * W, p[2] * H end
			active[#active + 1] = { pts = pts, wps = wps }
		end
	end
end

local function Line(i)
	local l = lines[i]
	if not l then
		l = holder:CreateLine(nil, "OVERLAY")
		l:SetTexture("Interface\\Buttons\\WHITE8x8")
		l:SetThickness(2.5)
		l:SetVertexColor(COLOR[1], COLOR[2], COLOR[3], COLOR[4])
		lines[i] = l
	end
	return l
end

local function Mark(i)
	local m = marks[i]
	if not m then
		m = holder:CreateTexture(nil, "OVERLAY", nil, 2)
		m:SetTexture("Interface\\Buttons\\WHITE8x8")
		m:SetSize(6, 6)
		m:SetRotation(math.pi / 4)
		m:SetVertexColor(0.1, 0.35, 0.1, 1)
		marks[i] = m
	end
	return m
end

local function Update()
	if #active == 0 then return end
	local mapID, px, py = PlayerPos()
	if not mapID or (UnitOnTaxi and UnitOnTaxi("player")) then HideAll() return end
	if mapID ~= activeMap then Rebuild() if #active == 0 then return end end
	local radius = ViewRadius(Minimap:GetZoom())
	local pix = Minimap:GetWidth() / 2
	local k = pix / radius
	local rotate = GetCVar("rotateMinimap") == "1"
	local facing = 0
	if rotate and GetPlayerFacing then
		local ok, f = pcall(GetPlayerFacing)
		if ok and type(f) == "number" then facing = f end
	end
	local cosF, sinF = math.cos(facing), math.sin(facing)
	local ox, oy = px * W, py * H
	local function screen(x, y)
		local east, north = x - ox, -(y - oy)
		if rotate then east, north = east * cosF + north * sinF, -east * sinF + north * cosF end
		return east, north, east * east + north * north
	end
	local lim = (radius * 0.97) ^ 2
	local nl, nm = 0, 0
	for _, route in ipairs(active) do
		local pts = route.pts
		local pe, pn, pd = screen(pts[1], pts[2])
		for i = 3, #pts - 1, 2 do
			local e, n, d = screen(pts[i], pts[i + 1])
			if d <= lim and pd <= lim then
				nl = nl + 1
				local l = Line(nl)
				l:SetStartPoint("CENTER", holder, pe * k, pn * k)
				l:SetEndPoint("CENTER", holder, e * k, n * k)
				l:Show()
			end
			pe, pn, pd = e, n, d
		end
		local wps = route.wps
		for i = 1, #wps - 1, 2 do
			local e, n, d = screen(wps[i], wps[i + 1])
			if d <= lim then
				nm = nm + 1
				local m = Mark(nm)
				m:SetPoint("CENTER", holder, "CENTER", e * k, n * k)
				m:Show()
			end
		end
	end
	for i = nl + 1, #lines do lines[i]:Hide() end
	for i = nm + 1, #marks do marks[i]:Hide() end
end

local acc = 0
holder:SetScript("OnUpdate", function(_, e)
	acc = acc + e
	if acc < 0.05 then return end
	acc = 0
	Update()
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", function() C_Timer.After(0.5, Rebuild) end)

--------------------------------------------------------------------------------
-- Per hour: an estimate per route and mount speed, priced with TSM or Auctionator
--   RouteInkStats (written into Routes.lua by rute-stats.ps1): per route its length in yards and,
--   per herb, the GatherMate2 spawn points within r yards of the line and the yards out and back to them.
--   Not every spawn point has a herb when you pass; the share that has one (active), the herbs per
--   node (yield) and the respawn are guesses you can change, or measure with /ri start and /ri stop.
--------------------------------------------------------------------------------

-- GatherMate2 node id -> herb, its item and the Herbalism skill it needs
local HERBS = {
	[401] = { "Peacebloom", 2447, 1 },        [402] = { "Silverleaf", 765, 1 },
	[403] = { "Earthroot", 2449, 15 },        [404] = { "Mageroyal", 785, 50 },
	[405] = { "Briarthorn", 2450, 70 },       [407] = { "Stranglekelp", 3820, 85 },
	[408] = { "Bruiseweed", 2453, 100 },      [409] = { "Wild Steelbloom", 3355, 115 },
	[410] = { "Grave Moss", 3369, 120 },      [411] = { "Kingsblood", 3356, 125 },
	[412] = { "Liferoot", 3357, 150 },        [413] = { "Fadeleaf", 3818, 160 },
	[414] = { "Goldthorn", 3821, 170 },       [415] = { "Khadgar's Whisker", 3358, 185 },
	[416] = { "Wintersbite", 3819, 195 },     [417] = { "Firebloom", 4625, 205 },
	[418] = { "Purple Lotus", 8831, 210 },    [420] = { "Arthas' Tears", 8836, 220 },
	[421] = { "Sungrass", 8838, 230 },        [422] = { "Blindweed", 8839, 235 },
	[423] = { "Ghost Mushroom", 8845, 245 },  [424] = { "Gromsblood", 8846, 250 },
	[425] = { "Golden Sansam", 13464, 260 },  [426] = { "Dreamfoil", 13463, 270 },
	[427] = { "Mountain Silversage", 13465, 280 }, [428] = { "Plaguebloom", 13466, 285 },
	[429] = { "Icecap", 13467, 290 },
	[431] = { "Black Lotus", 13468, 300, rare = true },   -- one at a time, long respawn: left out of the sums
	[4401] = { "Demonsage" },                 [4402] = { "Marefoil" },   -- item learned when you loot one
}
local EXTRA = { [2452] = "Swiftthistle", [8153] = "Wildvine" }   -- bonus herbs from other nodes (tracked, not estimated)

local SPEEDS = {
	{ key = "run", label = "On foot", yds = 7,    walk = true },
	{ key = "60",  label = "Mount 60%",  yds = 11.2 },
	{ key = "100", label = "Mount 100%", yds = 14 },
}

local DEFAULTS = {
	active = 0.15,      -- share of spawn points that have a herb when you ride past
	yield = 2,          -- herbs per node
	respawn = 300,      -- seconds before a picked herb is back somewhere (caps short loops)
	gatherMount = 6,    -- seconds per node mounted: dismount, gather, loot, mount up
	gatherWalk = 3,     -- seconds per node on foot
	source = "DBMarket",-- TSM price source (Auctionator is used when TSM isn't there)
	speed = "60",       -- speed used by /ri top
}

local function Est()
	local db = DB()
	db.est = db.est or {}
	for k, v in pairs(DEFAULTS) do if db.est[k] == nil then db.est[k] = v end end
	db.items = db.items or {}     -- herb name -> item id, for herbs not in the list above
	db.runs = db.runs or {}       -- measured runs per route
	return db.est
end

local function Stats() return RouteInkStats or {} end

local function HerbItem(h)
	if h[2] then return h[2] end
	local id = DB().items and DB().items[h[1]]
	if not id and GetItemInfoInstant then id = GetItemInfoInstant(h[1]) end
	return id
end

-- copper per item, and where the price came from
local function Price(item)
	if not item then return end
	if TSM_API and TSM_API.GetCustomPriceValue then
		local ok, v = pcall(TSM_API.GetCustomPriceValue, Est().source, "i:" .. item)
		if ok and type(v) == "number" and v > 0 then return v, "TSM " .. Est().source end
	end
	if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.GetAuctionPriceByItemID then
		local ok, v = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, "RouteInk", item)
		if ok and type(v) == "number" and v > 0 then return v, "Auctionator" end
	end
end

local function Money(c)
	c = math.floor((c or 0) + 0.5)
	local g, s = math.floor(c / 10000), math.floor(c % 10000 / 100)
	if g > 0 then return ("%dg %02ds"):format(g, s) end
	return ("%ds %02dc"):format(s, c % 100)
end

local SKILL_NAMES = { Herbalism = true, ["Kräuterkunde"] = true, Herboristerie = true, ["Herboristería"] = true,
	Erbalismo = true, Herborismo = true, ["Травничество"] = true }

-- your Herbalism skill (nil when it can't be read; /ri set skill <n> overrides)
local function HerbSkill()
	local set = Est().skill
	if type(set) == "number" then return set, true end
	if GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, header, _, rank = GetSkillLineInfo(i)
			if not header and name and SKILL_NAMES[name] then return rank end
		end
	end
end

local function Speed(key)
	for _, s in ipairs(SPEEDS) do if s.key == key then return s end end
	return SPEEDS[2]
end

-- the herbs of a route you can pick: spawn points, yards out and back, and their worth per full pass
local function Pickable(s)
	local skill = HerbSkill()
	local e = Est()
	local n, detour, worth, priced = 0, 0, 0, nil
	local rows = {}
	for id, c in pairs(s.herbs or {}) do
		local h = HERBS[id]
		if h then
			local item = HerbItem(h)
			local p, src = Price(item)
			local ok = not h.rare and (not skill or not h[3] or skill >= h[3])
			rows[#rows + 1] = { name = h[1], n = c[1], price = p, need = h[3], ok = ok, rare = h.rare }
			if ok then
				n, detour = n + c[1], detour + (c[2] or 0)
				if p then worth = worth + c[1] * e.yield * p; priced = priced or src end
			end
		end
	end
	table.sort(rows, function(a, b) return a.n > b.n end)
	return n, detour, worth, priced, rows, skill
end

-- one loop of the route at a speed: seconds, nodes, herbs and copper per hour
local function Estimate(s, n, detour, worth, speed, active)
	local e = Est()
	active = active or e.active
	local g = speed.walk and e.gatherWalk or e.gatherMount
	local picks = n * active
	local loop = (s.yd or 0) / speed.yds + picks * (g + (n > 0 and detour / n or 0) / speed.yds)
	local perHour = 3600 / math.max(loop, e.respawn, 1)
	return { loop = loop, nodes = picks * perHour, herbs = picks * perHour * e.yield, copper = worth * active * perHour }
end

local function Runs(key)
	local r = DB().runs and DB().runs[key]
	if r and r.secs and r.secs > 0 then return r end
end

local function RunWorth(items)
	local c = 0
	for item, count in pairs(items or {}) do c = c + count * (Price(item) or 0) end
	return c
end

-- the share of active spawn points that fits what you measured (at the /ri top speed)
local function FitActive(s, n, detour, worth, nodesPerHour)
	local speed = Speed(Est().speed)
	local lo, hi = 0, 1
	if Estimate(s, n, detour, worth, speed, 1).nodes <= nodesPerHour then return 1 end
	for _ = 1, 30 do
		local mid = (lo + hi) / 2
		if Estimate(s, n, detour, worth, speed, mid).nodes < nodesPerHour then lo = mid else hi = mid end
	end
	return (lo + hi) / 2
end

local function ShowStats(name)
	local key, r = Find(name)
	if not key then Say("No route called '%s'. Type /routeink to list them.", tostring(name)) return end
	local s = Stats()[key]
	if not s then Say("No numbers for '%s' yet. Run rute-stats.ps1, then /reload.", key) return end
	local e = Est()
	local n, detour, worth, src, rows, skill = Pickable(s)
	local total = 0
	for _, row in ipairs(rows) do total = total + row.n end
	local info = C_Map.GetMapInfo(r.map)
	Say("|cffffff00%s|r (%s): %d yards, %d herb spots within %d yards of the line; %d you can pick%s.",
		key, info and info.name or r.map, s.yd or 0, total, s.r or 50, n,
		skill and (" at skill %d"):format(skill) or " (skill unknown, all counted)")
	local parts = {}
	for _, row in ipairs(rows) do
		local p = row.price and (" " .. Money(row.price)) or ""
		local tag = row.rare and " not counted" or (not row.ok and (" needs %d"):format(row.need)) or ""
		parts[#parts + 1] = ("%s %d%s%s"):format(row.ok and row.name or ("|cff999999" .. row.name), row.n, p, tag)
			.. (row.ok and "" or "|r")
	end
	print("   " .. table.concat(parts, ", "))
	print(("   Guess: %d%% of spots have a herb, %.1f herbs each, respawn %d min, %ds per node mounted. Prices: %s.")
		:format(e.active * 100 + 0.5, e.yield, e.respawn / 60 + 0.5, e.gatherMount, src or "none (no TSM or Auctionator price)"))
	for _, speed in ipairs(SPEEDS) do
		local x = Estimate(s, n, detour, worth, speed)
		print(("   %-11s loop %d min, %d nodes/h, %d herbs/h, |cffffd700%s/h|r"):format(speed.label .. ":",
			x.loop / 60 + 0.5, x.nodes + 0.5, x.herbs + 0.5, Money(x.copper)))
	end
	local run = Runs(key)
	if run then
		local h = run.secs / 3600
		local herbs = 0
		for _, c in pairs(run.items or {}) do herbs = herbs + c end
		print(("   |cff66dd55Measured|r (%d runs, %d min): %d nodes/h, %d herbs/h (%.1f per node), %s/h. That fits about %d%% active at %s.")
			:format(run.count or 1, run.secs / 60 + 0.5, run.nodes / h + 0.5, herbs / h + 0.5,
			run.nodes > 0 and herbs / run.nodes or 0, Money(RunWorth(run.items) / h),
			FitActive(s, n, detour, worth, run.nodes / h) * 100 + 0.5, Speed(e.speed).label))
	end
end

local function Top()
	local e = Est()
	local speed = Speed(e.speed)
	local list = {}
	for key, r in pairs(Routes()) do
		local s = Stats()[key]
		if s then
			local n, detour, worth = Pickable(s)
			local x = Estimate(s, n, detour, worth, speed)
			local info = C_Map.GetMapInfo(r.map)
			list[#list + 1] = { key = key, zone = info and info.name or r.map, x = x }
		end
	end
	if #list == 0 then Say("No route numbers yet. Run rute-stats.ps1, then /reload.") return end
	table.sort(list, function(a, b)
		if a.x.copper ~= b.x.copper then return a.x.copper > b.x.copper end
		return a.x.herbs > b.x.herbs
	end)
	Say("Best routes per hour at %s, %d%% active (your skill; /ri stats <name> for more):", speed.label, e.active * 100 + 0.5)
	for i = 1, math.min(12, #list) do
		local it = list[i]
		print(("   %2d. %s (%s): |cffffd700%s/h|r, %d herbs/h, loop %d min"):format(i, it.key, it.zone,
			Money(it.x.copper), it.x.herbs + 0.5, it.x.loop / 60 + 0.5))
	end
end

local function Set(rest)
	local e = Est()
	local k, v = (rest or ""):match("^(%S*)%s*(.-)$")
	k = (k or ""):lower()
	local num = tonumber(v)
	if k == "active" and num then e.active = num > 1 and num / 100 or num
	elseif k == "yield" and num then e.yield = num
	elseif k == "respawn" and num then e.respawn = num * 60
	elseif k == "gather" and num then e.gatherMount = num
	elseif k == "source" and v ~= "" then
		if TSM_API and TSM_API.IsCustomPriceValid then
			local ok, valid, err = pcall(TSM_API.IsCustomPriceValid, v)
			if ok and not valid then Say("TSM doesn't know '%s': %s", v, tostring(err)) return end
		end
		e.source = v
	elseif k == "skill" then e.skill = num   -- "auto" (not a number) reads it from the game again
	elseif k == "speed" and (v == "run" or v == "60" or v == "100") then e.speed = v
	elseif k == "reset" then DB().est = nil; Est()
	else
		Say("/ri set active <percent> | yield <herbs> | respawn <min> | gather <sec> | source <TSM price> | skill <n|auto> | speed <run|60|100> | reset")
		Say("Now: active %d%%, yield %.1f, respawn %d min, gather %ds, source %s, skill %s, speed %s.",
			e.active * 100 + 0.5, e.yield, e.respawn / 60 + 0.5, e.gatherMount, e.source,
			e.skill and tostring(e.skill) or ("auto (" .. tostring(HerbSkill() or "?") .. ")"), Speed(e.speed).label)
		return
	end
	Say("Saved.")
end

-- measuring a run: Herb Gathering casts and the herbs you loot, from /ri start to /ri stop
local run
local GATHER = (C_Spell and C_Spell.GetSpellInfo and (C_Spell.GetSpellInfo(2366) or {}).name)
	or (GetSpellInfo and GetSpellInfo(2366)) or "Herb Gathering"

local function ToPattern(fmt)
	fmt = fmt:gsub("[%.%-%+%*%?%[%]%^%$%(%)]", "%%%0")
	fmt = fmt:gsub("%%s", "(.+)")
	fmt = fmt:gsub("%%d", "(%%d+)")
	return "^" .. fmt .. "$"
end
local LOOT_MULTI = ToPattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
local LOOT_ONE = ToPattern(LOOT_ITEM_SELF or "You receive loot: %s.")

local herbNames
local function IsHerb(item, name)
	if not herbNames then
		herbNames = {}
		for _, h in pairs(HERBS) do herbNames[h[1]] = h end
	end
	if EXTRA[item] then return true, false end
	local h = name and herbNames[name]
	if h then
		if not h[2] then DB().items[h[1]] = item end
		return true, true
	end
	for _, hh in pairs(HERBS) do if hh[2] == item then return true, true end end
end

local function RunLine(r)
	local secs = GetTime() - r.start
	local herbs = 0
	for _, c in pairs(r.items) do herbs = herbs + c end
	local nodes = r.casts > 0 and r.casts or r.loots
	local h = math.max(secs, 1) / 3600
	return ("%d min, %d nodes, %d herbs worth %s: %d nodes/h, %d herbs/h, %s/h"):format(secs / 60 + 0.5, nodes, herbs,
		Money(RunWorth(r.items)), nodes / h + 0.5, herbs / h + 0.5, Money(RunWorth(r.items) / h)), secs, nodes
end

local function Start(name)
	local key = Find(name)
	if not key then
		local here = PlayerPos()
		for k in pairs(DB().shown) do
			local _, r = Find(k)
			if r and r.map == here then key = k break end
		end
	end
	if not key then Say("Which route? /ri start <name> (or draw one in this zone first).") return end
	Est()
	run = { key = key, start = GetTime(), casts = 0, loots = 0, items = {} }
	Say("Measuring '%s'. Ride the route, then /ri stop. /ri session shows how it's going.", key)
end

local function Stop()
	if not run then Say("Not measuring. /ri start <name> first.") return end
	local line, secs, nodes = RunLine(run)
	if secs >= 60 then
		local all = DB().runs
		local r = all[run.key] or { secs = 0, nodes = 0, items = {}, count = 0 }
		r.secs, r.nodes, r.count = r.secs + secs, r.nodes + nodes, (r.count or 0) + 1
		for item, c in pairs(run.items) do r.items[item] = (r.items[item] or 0) + c end
		all[run.key] = r
		Say("'%s': %s. Saved; /ri stats %s compares it with the guess.", run.key, line, run.key)
	else
		Say("Stopped after less than a minute; not saved.")
	end
	run = nil
end

-- every herb you pick (always, not only while measuring): where, which and when, so the time until the
-- same spot gave a herb again can be read off later (/ri respawn). No official timers exist for Forever.
local MAX_PICKS = 5000
local lastGather            -- { at = GetTime(), map, x, y } of the last Herb Gathering cast

local function LogPick(item)
	if not lastGather or GetTime() - lastGather.at > 15 then return end
	local db = DB()
	db.picks = db.picks or {}
	local p = db.picks
	p[#p + 1] = { m = lastGather.map, x = math.floor(lastGather.x * 1e4 + 0.5) / 1e4,
		y = math.floor(lastGather.y * 1e4 + 0.5) / 1e4, i = item, t = time() }
	while #p > MAX_PICKS do table.remove(p, 1) end
	lastGather = nil            -- one pick per cast (the bonus herb from the same node isn't a new spot)
end

local function Median(t)
	table.sort(t)
	local n = #t
	if n == 0 then return end
	if n % 2 == 1 then return t[(n + 1) / 2] end
	return (t[n / 2] + t[n / 2 + 1]) / 2
end

-- per zone and herb: how long before the same spot (within 10 yards) gave that herb again
local function Respawn(filter)
	local picks = DB().picks or {}
	if #picks == 0 then Say("No picks logged yet. Pick some herbs (a route twice or more), then /ri respawn.") return end
	local want = filter and filter ~= "" and filter:lower()
	local groups, order = {}, {}
	local sizes = {}
	for k = 1, #picks do
		local a = picks[k]
		local W, H = sizes[a.m] and sizes[a.m][1], sizes[a.m] and sizes[a.m][2]
		if not W then W, H = MapYards(a.m); sizes[a.m] = { W, H } end
		for j = k - 1, 1, -1 do
			local b = picks[j]
			local dt = a.t - b.t
			if dt > 3 * 3600 then break end         -- hours apart: separate visits, not a respawn
			if b.m == a.m and b.i == a.i and ((a.x - b.x) * W) ^ 2 + ((a.y - b.y) * H) ^ 2 <= 100 then
				local key = a.m .. ":" .. a.i
				local g = groups[key]
				if not g then
					local info = C_Map.GetMapInfo(a.m)
					local name = GetItemInfo and GetItemInfo(a.i)
					g = { zone = info and info.name or tostring(a.m), herb = name or ("item " .. a.i), dts = {} }
					groups[key] = g
					order[#order + 1] = key
				end
				g.dts[#g.dts + 1] = dt
				break
			end
		end
	end
	local shown = 0
	Say("Same spot picked again (within 10 yards, same herb). These are upper limits: the herb may have been back sooner.")
	for _, key in ipairs(order) do
		local g = groups[key]
		if not want or g.zone:lower():find(want, 1, true) or g.herb:lower():find(want, 1, true) then
			local mn = math.huge
			for _, d in ipairs(g.dts) do if d < mn then mn = d end end
			local n = #g.dts
			print(("   %s, %s: %d times, fastest %.1f min, median %.1f min"):format(g.zone, g.herb, n, mn / 60, Median(g.dts) / 60))
			shown = shown + 1
		end
	end
	if shown == 0 then print("   None yet. Ride the same route at least twice; the more laps, the better the numbers.") end
	print(("   %d picks logged in all. /ri respawn <zone or herb> to narrow it down."):format(#picks))
end

local tracker = CreateFrame("Frame")
tracker:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
tracker:RegisterEvent("CHAT_MSG_LOOT")
tracker:SetScript("OnEvent", function(_, event, a1, _, a3)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		if a1 ~= "player" then return end
		local name = (C_Spell and C_Spell.GetSpellInfo and (C_Spell.GetSpellInfo(a3) or {}).name)
			or (GetSpellInfo and GetSpellInfo(a3))
		if name ~= GATHER then return end
		local map, x, y = PlayerPos()
		if map then lastGather = { at = GetTime(), map = map, x = x, y = y } end
		if run then run.casts = run.casts + 1 end
	else
		if type(a1) ~= "string" then return end
		local link, count = a1:match(LOOT_MULTI)
		if not link then link = a1:match(LOOT_ONE) count = 1 end
		if not link then return end
		local item = tonumber(link:match("item:(%d+)"))
		local name = link:match("%[(.-)%]")
		if not item then return end
		Est()                           -- (DB().items, which IsHerb may fill)
		local herb, primary = IsHerb(item, name)
		if not herb then return end
		if primary then LogPick(item) end
		if not run then return end
		run.items[item] = (run.items[item] or 0) + (tonumber(count) or 1)
		if primary then run.loots = run.loots + 1 end
	end
end)

--------------------------------------------------------------------------------

SLASH_ROUTEINK1, SLASH_ROUTEINK2 = "/routeink", "/ri"
SlashCmdList.ROUTEINK = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "draw" then Draw(rest)
	elseif cmd == "clear" then Clear(rest)
	elseif cmd == "minimap" then
		DB().minimap = not DB().minimap
		Rebuild()
		Say("Minimap line %s.", DB().minimap and "on" or "off")
	elseif cmd == "stats" then ShowStats(rest)
	elseif cmd == "top" then Top()
	elseif cmd == "set" then Set(rest)
	elseif cmd == "start" then Start(rest)
	elseif cmd == "stop" then Stop()
	elseif cmd == "respawn" then Respawn(rest)
	elseif cmd == "session" then
		if run then Say("'%s': %s", run.key, (RunLine(run))) else Say("Not measuring. /ri start <name> first.") end
	else List() end
end
