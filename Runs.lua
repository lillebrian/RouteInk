-- RouteInk: measuring a run (Herb Gathering casts and the herbs you loot, from Start to Stop), and the
-- respawn log: every herb you pick, always, so the time until the same spot gave one again can be read off.

local _, ns = ...
local Say = ns.Say

local RUN_CHANGED = ns.Event("RUN_CHANGED")   -- a measured run started, stopped or picked something

ns.Defaults("runs", {})       -- measured runs per route: { secs, nodes, items = { [item] = count }, count }
ns.Defaults("picks", {})      -- every herb picked: where, which and when (for respawn)

-- a route's measured runs, added up, or nil
function ns.Runs(key)
	local r = ns.DB().runs[key]
	if r and r.secs and r.secs > 0 then return r end
end

-- forget every measured run / the respawn log
function ns.ResetRuns()
	wipe(ns.DB().runs)
	ns.Fire(RUN_CHANGED)
end
function ns.ResetPicks()
	wipe(ns.DB().picks)
	ns.Fire(RUN_CHANGED)
end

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
	ns.Fire(RUN_CHANGED)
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
	ns.Fire(RUN_CHANGED)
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
	local herb, primary = ns.IsHerb(item, name)
	if not herb then return end
	if primary then LogPick(item) end
	if not run then return end
	run.items[item] = (run.items[item] or 0) + count
	if primary then run.loots = run.loots + 1 end
end)
