-- RouteInk: gold per hour for each route, priced at the auction house "now" and "in general"
--   RouteInkStats (written into Routes.lua by tools\route-stats.ps1, or carried by an imported route): per
--   route its length in yards and, per herb, the GatherMate2 spawn points within r yards of the line and
--   the yards out and back to them. Not every spawn point has a herb when you pass: the share that has
--   one (active), the herbs per node (yield) and the respawn are guesses you can change, or measure.

local _, ns = ...
local Say = ns.Say

local EST_CHANGED = ns.Event("EST_CHANGED")   -- an estimate setting (field, value), a price source or a herb choice changed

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
ns.Defaults("herbPick", {})   -- your own choice per herb: true = always pick it, false = never (nil: RouteInk decides)

-- 0.1.0 had one TSM source ("source"): it was the general price
ns.Upgrade(function(db)
	if type(db.est) == "table" and db.est.source then
		db.est.priceGeneral = db.est.priceGeneral or db.est.source
		db.est.source = nil
	end
end)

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
-- The estimate: gathers a route's numbers, prices, your skill and choices, and hands them to the pure
-- maths in Model.lua
--------------------------------------------------------------------------------

-- the herbs of a route: one row each, with whether your skill can pick it, its spawn points, the yards out and
-- back to them, and its prices
local function Herbs(s)
	local skill = ns.HerbSkill()
	local rows, priced = {}, nil
	for id, c in pairs(s.herbs or {}) do
		local h = ns.HERBS[id]
		if h then
			local item = ns.HerbItem(h)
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
	ns.Fire(EST_CHANGED)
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
	local e, M, choice = ns.Est(), ns.Model, ns.DB().herbPick
	for _, sp in ipairs(ns.SPEEDS) do ev.speed[sp.key] = M.AtSpeed(s, rows, sp, e.active, e, choice) end
	local run = ns.Runs(k)
	if run then
		ev.measured = M.Measured(run, ns.ItemsWorth(run.items))
		local x = ev.speed[e.speed]
		ev.fit = M.FitActive(s, rows, x and x.pick or {}, ns.Speed(e.speed), e, ev.measured.nodes)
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
