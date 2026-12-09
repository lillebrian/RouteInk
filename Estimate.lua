-- RouteInk: gold per hour for each route, priced at the auction house "now" and "in general"
--   RouteInkStats (written into Routes.lua by tools\route-stats.ps1, or carried by an imported route): per
--   route its length in yards and, per herb, the GatherMate2 spawn points within r yards of the line and
--   the yards out and back to them. Not every spawn point has a herb when you pass: the share that has
--   one (active), the herbs per node (yield) and the respawn are guesses you can change, or measure.

local _, ns = ...
local Say = ns.Say

local EST_CHANGED = ns.Event("EST_CHANGED")   -- an estimate setting (field, value), a price source or a herb choice changed
ns.Event("RUN_CHANGED")      -- a measured run started, stopped or picked something

-- the guesses behind gold per hour and the price sources; change them with ns.EstSettings.Set(field, v)
ns.EstSettings = ns.Settings({ key = "est", event = EST_CHANGED, optional = { skill = true }, defaults = {
	active = 0.15,       -- share of spawn points that have a herb when you ride past
	yield = 2,           -- herbs per node
	respawn = 300,       -- seconds before a picked herb is back somewhere (caps short loops)
	gatherMount = 6,     -- seconds per node mounted: dismount, gather, loot, mount up
	gatherWalk = 3,      -- seconds per node on foot
	priceNow = "DBMinBuyout",   -- TSM price source for "now"
	priceGeneral = "DBMarket",  -- TSM price source for "general"
	speed = "60",        -- speed the list and /ri top use
	skill = nil,         -- your Herbalism skill set by hand (nil: read from the game)
} })
ns.Defaults("items", {})      -- herb name -> item id, for herbs not in the built-in list
ns.Defaults("runs", {})       -- measured runs per route
ns.Defaults("herbPick", {})   -- your own choice per herb: true = always pick it, false = never (nil: RouteInk decides)
ns.Defaults("picks", {})      -- every herb picked: where, which and when (for respawn)

-- 0.1.0 had one TSM source ("source"): it was the general price
ns.Upgrade(function(db)
	if type(db.est) == "table" and db.est.source then
		db.est.priceGeneral = db.est.priceGeneral or db.est.source
		db.est.source = nil
	end
end)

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
ns.HERBS = HERBS
local EXTRA = { [2452] = "Swiftthistle", [8153] = "Wildvine" }   -- bonus herbs from other nodes (tracked, not estimated)

ns.SPEEDS = {
	{ key = "run", label = "On foot",    yds = 7,    walk = true },
	{ key = "60",  label = "Mount 60%",  yds = 11.2 },
	{ key = "100", label = "Mount 100%", yds = 14 },
}

function ns.Speed(key)
	for _, s in ipairs(ns.SPEEDS) do if s.key == key then return s end end
	return ns.SPEEDS[2]
end

local function HerbItem(h)
	if h[2] then return h[2] end
	local id = ns.DB().items[h[1]]
	if not id and GetItemInfoInstant then id = GetItemInfoInstant(h[1]) end
	return id
end
ns.HerbItem = HerbItem

--------------------------------------------------------------------------------
-- Prices: "now" (TSM DBMinBuyout, else Auctionator's last scan) and "general" (TSM DBMarket, else Auctionator)
--------------------------------------------------------------------------------

local function TSMPrice(source, item)
	if not (TSM_API and TSM_API.GetCustomPriceValue) or not source or source == "" then return end
	local ok, v = pcall(TSM_API.GetCustomPriceValue, source, "i:" .. item)
	if ok and type(v) == "number" and v > 0 then return v end
end

local function AuctionatorPrice(item)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemID) then return end
	local ok, v = pcall(api.GetAuctionPriceByItemID, "RouteInk", item)
	if ok and type(v) == "number" and v > 0 then return v end
end

-- copper per item "now" and "in general", and where each came from
function ns.Prices(item)
	if not item then return end
	local e = ns.Est()
	local now, nowSrc = TSMPrice(e.priceNow, item), "TSM " .. tostring(e.priceNow)
	local gen, genSrc = TSMPrice(e.priceGeneral, item), "TSM " .. tostring(e.priceGeneral)
	if not now or not gen then
		local a = AuctionatorPrice(item)
		if not now and a then now, nowSrc = a, "Auctionator" end
		if not gen and a then gen, genSrc = a, "Auctionator" end
	end
	if not now and gen then now, nowSrc = gen, genSrc end
	if not gen and now then gen, genSrc = now, nowSrc end
	return now, gen, now and nowSrc, gen and genSrc
end

-- which price addons are there: "TSM", "Auctionator", "TSM + Auctionator" or nil
function ns.PriceAddons()
	local t = {}
	if TSM_API and TSM_API.GetCustomPriceValue then t[#t + 1] = "TSM" end
	if Auctionator and Auctionator.API and Auctionator.API.v1 then t[#t + 1] = "Auctionator" end
	return #t > 0 and table.concat(t, " + ") or nil
end

function ns.ValidPriceSource(src)
	if not (TSM_API and TSM_API.IsCustomPriceValid) then return true end
	local ok, valid, err = pcall(TSM_API.IsCustomPriceValid, src)
	if ok and not valid then return false, err end
	return true
end

-- copper as gold, silver and copper with the coin icons (as the game shows money); short: fewer parts
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
function ns.Money(c, short)
	c = math.floor((c or 0) + 0.5)
	local g, s, cu = math.floor(c / 10000), math.floor(c % 10000 / 100), c % 100
	if short then
		if g >= 100 then return g .. GOLD end
		if g > 0 then return ("%d%s %02d%s"):format(g, GOLD, s, SILVER) end
		return s .. SILVER
	end
	if g > 0 then return ("%d%s %02d%s"):format(g, GOLD, s, SILVER) end
	return ("%d%s %02d%s"):format(s, SILVER, cu, COPPER)
end

--------------------------------------------------------------------------------
-- Skill
--------------------------------------------------------------------------------

local SKILL_NAMES = { Herbalism = true, ["Kräuterkunde"] = true, Herboristerie = true, ["Herboristería"] = true,
	Erbalismo = true, Herborismo = true, ["Травничество"] = true }

-- your Herbalism skill (nil when it can't be read; est.skill overrides), and whether it was set by hand
local HERBALISM = 182      -- the skill line

function ns.HerbSkill()
	local set = ns.Est().skill
	if type(set) == "number" then return set, true end
	-- WoW: Forever (as SKEasyFishing reads it): GetProfessions, with a gap (nil) for each one not learned,
	-- and the professions book's own numbers when they're there
	if GetProfessions and GetProfessionInfo then
		local list = { pcall(GetProfessions) }
		if list[1] then
			for k = 2, 11 do
				local idx = list[k]
				if idx then
					local ok, name, _, rank, _, _, _, line = pcall(GetProfessionInfo, idx)
					if ok and (line == HERBALISM or (name and SKILL_NAMES[name])) and tonumber(rank) then
						local info = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
						if info then
							local ok2, pi = pcall(info, HERBALISM)
							local cur = ok2 and type(pi) == "table" and tonumber(pi.skillLevel)
							if cur and cur > 0 then return cur end
						end
						return tonumber(rank)
					end
				end
			end
		end
	end
	if GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, header, _, rank = GetSkillLineInfo(i)
			if not header and name and SKILL_NAMES[name] then return rank end
		end
	end
end

--------------------------------------------------------------------------------
-- The estimate
--------------------------------------------------------------------------------

-- the herbs of a route: one row each, with whether your skill can pick it, its spawn points, the yards out and
-- back to them, and its prices
local function Herbs(s)
	local skill = ns.HerbSkill()
	local rows, priced = {}, nil
	for id, c in pairs(s.herbs or {}) do
		local h = HERBS[id]
		if h then
			local item = HerbItem(h)
			local now, gen, src = ns.Prices(item)
			local ok = not h.rare and (not skill or not h[3] or skill >= h[3])
			rows[#rows + 1] = { id = id, item = item, name = h[1], n = c[1], detour = c[2] or 0, now = now, gen = gen,
				need = h[3], ok = ok, rare = h.rare }
			if ok and now then priced = priced or src end
		end
	end
	table.sort(rows, function(a, b) return a.n > b.n end)
	return rows, priced, skill
end

-- your own choice for a herb: true = always pick it, false = never, nil = RouteInk decides
function ns.HerbChoice(id) return ns.DB().herbPick[id] end
function ns.SetHerbChoice(id, v)
	ns.DB().herbPick[id] = v
	ns.Fire("EST_CHANGED")
end

-- seconds one pick of a herb takes at a speed: dismount, gather, mount, and the way out to it and back
local function PickSecs(r, speed)
	local e = ns.Est()
	return (speed.walk and e.gatherWalk or e.gatherMount) + (r.n > 0 and r.detour / r.n or 0) / speed.yds
end

-- one loop of the route at a speed, picking the herbs in `pick`: seconds, and nodes, herbs and copper (now,
-- general) per hour
local function Loop(s, rows, pick, speed, active)
	local e = ns.Est()
	local loop, picks, wNow, wGen = (s.yd or 0) / speed.yds, 0, 0, 0
	for _, r in ipairs(rows) do
		if pick[r.id] then
			local p = r.n * active
			picks = picks + p
			loop = loop + p * PickSecs(r, speed)
			wNow, wGen = wNow + p * e.yield * (r.now or 0), wGen + p * e.yield * (r.gen or 0)
		end
	end
	local perHour = 3600 / math.max(loop, e.respawn, 1)
	return { loop = loop, nodes = picks * perHour, herbs = picks * perHour * e.yield, now = wNow * perHour, gen = wGen * perHour }
end

-- which herbs pay: a herb is worth picking when the time it takes earns more than the route does on average,
-- since then it lifts the gold per hour; one that earns less pulls it down (at the price now). Your own choices
-- win; a herb without a price is picked (nothing to judge it by).
local function Choose(s, rows, speed, active)
	local pick, auto = {}, {}
	for _, r in ipairs(rows) do
		if r.ok and r.n > 0 then
			local c = ns.HerbChoice(r.id)
			if c == true or (c == nil and not r.now) then pick[r.id] = true
			elseif c == nil then auto[#auto + 1] = r end
		end
	end
	local e = ns.Est()
	local function perSec(r) return e.yield * r.now / PickSecs(r, speed) end
	table.sort(auto, function(a, b) return perSec(a) > perSec(b) end)
	local best = Loop(s, rows, pick, speed, active).now
	for _, r in ipairs(auto) do
		pick[r.id] = true
		local x = Loop(s, rows, pick, speed, active).now
		if x > best then best = x else pick[r.id] = nil end
	end
	return pick
end

function ns.Runs(key)
	local r = ns.DB().runs[key]
	if r and r.secs and r.secs > 0 then return r end
end

-- copper (now, general) of looted items { [item] = count }
function ns.ItemsWorth(items)
	local now, gen = 0, 0
	for item, count in pairs(items or {}) do
		local pn, pg = ns.Prices(item)
		now, gen = now + count * (pn or 0), gen + count * (pg or 0)
	end
	return now, gen
end

-- the share of active spawn points that fits what you measured (at the chosen speed and herbs)
local function FitActive(s, rows, pick, nodesPerHour)
	local speed = ns.Speed(ns.Est().speed)
	if Loop(s, rows, pick, speed, 1).nodes <= nodesPerHour then return 1 end
	local lo, hi = 0, 1
	for _ = 1, 30 do
		local mid = (lo + hi) / 2
		if Loop(s, rows, pick, speed, mid).nodes < nodesPerHour then lo = mid else hi = mid end
	end
	return (lo + hi) / 2
end

-- everything about one route: nil when there's no such route
--   { key, route, zone, level, stats, spots, n (spots you can pick), priced, rows (herbs), skill,
--     speed = { [key] = { loop, nodes, herbs, now, gen, pick = { [herb] = true }, perHour = { [herb] = copper },
--     picked = spots } }, measured, fit }
function ns.Evaluate(key)
	local k, r = ns.Find(key)
	if not k then return end
	local s = ns.Stats(k)
	local ev = { key = k, route = r, zone = ns.ZoneName(r.map), stats = s, custom = ns.IsCustom(k) }
	ev.level, ev.levelLo, ev.levelHi = ns.RouteLevel(k)
	if not s then return ev end
	local rows, priced, skill = Herbs(s)
	local spots, n = 0, 0
	for _, row in ipairs(rows) do
		spots = spots + row.n
		if row.ok then n = n + row.n end
	end
	ev.spots, ev.n, ev.priced, ev.rows, ev.skill = spots, n, priced, rows, skill
	ev.speed = {}
	local e = ns.Est()
	for _, sp in ipairs(ns.SPEEDS) do
		local pick = Choose(s, rows, sp, e.active)
		local x = Loop(s, rows, pick, sp, e.active)
		x.pick, x.perHour, x.picked = pick, {}, 0
		for _, row in ipairs(rows) do
			if row.ok and row.n > 0 and row.now then x.perHour[row.id] = e.yield * row.now / PickSecs(row, sp) * 3600 end
			if pick[row.id] then x.picked = x.picked + row.n end
		end
		ev.speed[sp.key] = x
	end
	local run = ns.Runs(k)
	if run then
		local h = run.secs / 3600
		local herbs = 0
		for _, c in pairs(run.items or {}) do herbs = herbs + c end
		local now, gen = ns.ItemsWorth(run.items)
		ev.measured = { count = run.count or 1, secs = run.secs, nodes = run.nodes / h, herbs = herbs / h,
			perNode = run.nodes > 0 and herbs / run.nodes or 0, now = now / h, gen = gen / h }
		ev.fit = FitActive(s, rows, ev.speed[e.speed] and ev.speed[e.speed].pick or {}, run.nodes / h)
	end
	return ev
end

-- all routes with numbers, best first by `sort` ("gen", "now", "herbs", "loop", "name", "zone")
--   filter = { search = text (route, zone or herb), mapID = only this zone, hideEmpty = skip routes with nothing to pick }
function ns.Rank(sort, desc, filter)
	filter = filter or {}
	local speed = ns.Est().speed
	local want = filter.search and filter.search ~= "" and filter.search:lower()
	local list = {}
	for key, r in pairs(ns.Routes()) do
		if not filter.mapID or r.map == filter.mapID then
			local ev = ns.Evaluate(key)
			local x = ev.speed and ev.speed[speed]
			local keep = true
			if filter.hideEmpty and (not ev.n or ev.n == 0) then keep = false end
			if keep and want then
				keep = key:lower():find(want, 1, true) or ev.zone:lower():find(want, 1, true)
				if not keep and ev.rows then
					for _, row in ipairs(ev.rows) do
						if row.name:lower():find(want, 1, true) then keep = true break end
					end
				end
			end
			if keep then
				ev.x = x or { loop = 0, nodes = 0, herbs = 0, now = 0, gen = 0 }
				ev.hasNumbers = x ~= nil
				list[#list + 1] = ev
			end
		end
	end
	sort = sort or "gen"
	local function val(ev)
		if sort == "name" then return ev.key:lower()
		elseif sort == "zone" then return ev.zone:lower() .. " " .. ev.key:lower()
		elseif sort == "loop" then return ev.x.loop
		elseif sort == "level" then return ev.level or 0
		elseif sort == "herbs" then return ev.x.herbs
		elseif sort == "now" then return ev.x.now
		else return ev.x.gen end
	end
	table.sort(list, function(a, b)
		if a.hasNumbers ~= b.hasNumbers then return a.hasNumbers end
		local va, vb = val(a), val(b)
		if va == vb then return a.key < b.key end
		if desc then return va > vb else return va < vb end
	end)
	return list
end

--------------------------------------------------------------------------------
-- Measuring a run: Herb Gathering casts and the herbs you loot, from Start to Stop
--------------------------------------------------------------------------------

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
		if not h[2] then ns.DB().items[h[1]] = item end
		return true, true
	end
	for _, hh in pairs(HERBS) do if hh[2] == item then return true, true end end
end

-- the run being measured, or nil: { key, start, casts, loots, items (herbs), loot (everything looted), names }
function ns.CurrentRun() return ns.run end

-- secs, nodes, herbs, copper now, copper general of a run's herbs so far
function ns.RunNumbers(r)
	local secs = GetTime() - r.start
	local herbs = 0
	for _, c in pairs(r.items) do herbs = herbs + c end
	local nodes = r.casts > 0 and r.casts or r.loots
	local now, gen = ns.ItemsWorth(r.items)
	return secs, nodes, herbs, now, gen
end

-- everything looted on a run, most worth first: rows { item, name, icon, count, now, gen (copper, all of them) },
-- and the totals at the price now and at market price
function ns.RunLoot(r)
	local rows, totalNow, totalGen = {}, 0, 0
	for item, count in pairs(r.loot or r.items) do
		local pn, pg = ns.Prices(item)
		local name, icon
		if C_Item and C_Item.GetItemInfo then name = C_Item.GetItemInfo(item) end
		if not name and GetItemInfo then name = GetItemInfo(item) end
		if C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(item) end
		if not icon and GetItemIcon then icon = GetItemIcon(item) end
		if not icon and GetItemInfoInstant then icon = select(5, GetItemInfoInstant(item)) end
		local row = { item = item, name = name or (r.names and r.names[item]) or ("item " .. item), icon = icon,
			count = count, now = pn and pn * count, gen = pg and pg * count }
		totalNow, totalGen = totalNow + (row.now or 0), totalGen + (row.gen or 0)
		rows[#rows + 1] = row
	end
	table.sort(rows, function(a, b)
		local va, vb = a.now or -1, b.now or -1
		if va == vb then return a.name < b.name end
		return va > vb
	end)
	return rows, totalNow, totalGen
end

function ns.Clock(secs)
	secs = math.max(0, math.floor(secs))
	if secs >= 3600 then return ("%d:%02d:%02d"):format(secs / 3600, secs % 3600 / 60, secs % 60) end
	return ("%d:%02d"):format(secs / 60, secs % 60)
end

-- a run so far: time, nodes, herbs and what it's all worth at the auction house now
function ns.RunLine(r)
	local secs, nodes, herbs = ns.RunNumbers(r)
	local _, total = ns.RunLoot(r)
	return ("%s, %d nodes, %d herbs, worth %s in all"):format(ns.Clock(secs), nodes, herbs, ns.Money(total))
end

-- start measuring a route (or the first drawn route in this zone); returns its name or nil
function ns.StartRun(name)
	local key = ns.Find(name)
	if not key then
		local here = ns.PlayerPos()
		for _, k in ipairs(ns.ShownRoutes()) do
			local _, r = ns.Find(k)
			if r and r.map == here then key = k break end
		end
	end
	if not key then Say("Which route? Pick one in the list (/ri), or draw one in this zone first.") return end
	ns.run = { key = key, start = GetTime(), casts = 0, loots = 0, items = {}, loot = {}, names = {} }
	Say("Measuring '%s'. Ride the route, then stop. The Measure tab (or /ri session) shows how it's going.", key)
	ns.Fire("RUN_CHANGED")
	return key
end

function ns.StopRun()
	local run = ns.run
	if not run then Say("Not measuring.") return end
	local secs, nodes = ns.RunNumbers(run)
	if secs >= 60 then
		local all = ns.DB().runs
		local r = all[run.key] or { secs = 0, nodes = 0, items = {}, count = 0 }
		r.secs, r.nodes, r.count = r.secs + secs, r.nodes + nodes, (r.count or 0) + 1
		for item, c in pairs(run.items) do r.items[item] = (r.items[item] or 0) + c end
		all[run.key] = r
		Say("'%s': %s. Saved.", run.key, ns.RunLine(run))
	else
		Say("Stopped after less than a minute; not saved.")
	end
	ns.run = nil
	ns.Fire("RUN_CHANGED")
end

--------------------------------------------------------------------------------
-- Respawn: every herb you pick (always, not only while measuring), where, which and when, so the time
-- until the same spot gave a herb again can be read off later. No official timers exist for Forever.
--------------------------------------------------------------------------------

local MAX_PICKS = 5000
local lastGather            -- { at = GetTime(), map, x, y } of the last Herb Gathering cast

local function LogPick(item)
	if not lastGather or GetTime() - lastGather.at > 15 then return end
	local p = ns.DB().picks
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
--   -> { { zone, herb, count, fastest, median (seconds) }, ... }, picks logged in all
function ns.RespawnTable(filter)
	local picks = ns.DB().picks
	local want = filter and filter ~= "" and filter:lower()
	local groups, order = {}, {}
	for k = 1, #picks do
		local a = picks[k]
		local W, H = ns.MapYards(a.m)
		for j = k - 1, 1, -1 do
			local b = picks[j]
			local dt = a.t - b.t
			if dt > 3 * 3600 then break end         -- hours apart: separate visits, not a respawn
			if b.m == a.m and b.i == a.i and ((a.x - b.x) * W) ^ 2 + ((a.y - b.y) * H) ^ 2 <= 100 then
				local key = a.m .. ":" .. a.i
				local g = groups[key]
				if not g then
					local name = GetItemInfo and GetItemInfo(a.i)
					g = { zone = ns.ZoneName(a.m), herb = name or ("item " .. a.i), dts = {} }
					groups[key] = g
					order[#order + 1] = key
				end
				g.dts[#g.dts + 1] = dt
				break
			end
		end
	end
	local rows = {}
	for _, key in ipairs(order) do
		local g = groups[key]
		if not want or g.zone:lower():find(want, 1, true) or g.herb:lower():find(want, 1, true) then
			local mn = math.huge
			for _, d in ipairs(g.dts) do if d < mn then mn = d end end
			rows[#rows + 1] = { zone = g.zone, herb = g.herb, count = #g.dts, fastest = mn, median = Median(g.dts) }
		end
	end
	table.sort(rows, function(a, b) if a.zone ~= b.zone then return a.zone < b.zone end return a.herb < b.herb end)
	return rows, #picks
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
	if unit ~= "player" then return end
	local name = (C_Spell and C_Spell.GetSpellInfo and (C_Spell.GetSpellInfo(spellID) or {}).name)
		or (GetSpellInfo and GetSpellInfo(spellID))
	if name ~= GATHER then return end
	local map, x, y = ns.PlayerPos()
	if map then lastGather = { at = GetTime(), map = map, x = x, y = y } end
	if ns.run then ns.run.casts = ns.run.casts + 1 end
end)

ns.On("CHAT_MSG_LOOT", function(msg)
	if type(msg) ~= "string" then return end
	local link, count = msg:match(LOOT_MULTI)
	if not link then link = msg:match(LOOT_ONE) count = 1 end
	if not link then return end
	local item = tonumber(link:match("item:(%d+)"))
	local name = link:match("%[(.-)%]")
	if not item then return end
	local run = ns.run
	count = tonumber(count) or 1
	if run then                                     -- everything you loot counts towards the run's total
		run.loot[item] = (run.loot[item] or 0) + count
		if name then run.names[item] = name end
	end
	local herb, primary = IsHerb(item, name)
	if not herb then return end
	if primary then LogPick(item) end
	if not run then return end
	run.items[item] = (run.items[item] or 0) + count
	if primary then run.loots = run.loots + 1 end
end)
