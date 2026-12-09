-- Routes, ranking, recommended levels, which herbs pay, money (Estimate, Model, Prices, Herbs).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

-- 0.1.0 saved data is taken over
ok(RouteInkDB.est.priceGeneral == "DBMarket", "default market source")

-- routes and ranking
local routes = 0
for _ in pairs(ns.Routes()) do routes = routes + 1 end
ok(routes == 48, "48 built-in routes, got " .. routes)
local list = ns.Rank("gen", true, {})
ok(#list == 48, "rank lists all routes")
ok(list[1].x.gen >= list[#list].x.gen, "ranked best first")
for _, ev in ipairs(list) do
	ok(ev.hasNumbers, ev.key .. " has numbers")
	ok(ev.x.now > 0 or ev.n == 0, ev.key .. " has a price now")
end
ok(#ns.Rank("name", false, { search = "swamp" }) >= 2, "search finds the Swamp routes")
ok(#ns.Rank("gen", true, { mapID = 1435 }) >= 1, "zone filter")
Stub.skill = 1
ok(#ns.Rank("gen", true, { hideEmpty = true }) < 48, "hide routes you can't pick")
Stub.skill = 235

-- a recommended level for every route, from its zone
for _, ev in ipairs(list) do ok(ev.level and ev.levelLo <= ev.level, ev.key .. " has a recommended level") end
ok(ns.Evaluate("Swamp of Sorrows Mix").level == 45, "Swamp of Sorrows: level 45")
local byLevel = ns.Rank("level", false, {})
ok(byLevel[1].level <= byLevel[#byLevel].level, "sorted by level")
Stub.level = 40
ok(ns.LevelColor(45, 35) == "|cffffaa33", "orange below the recommended level")
Stub.level = 20
ok(ns.LevelColor(45, 35) == "|cffff5544", "red below the zone")
Stub.level = nil

-- which herbs pay: RouteInk's pick is never worse than picking all of them, and your own choice wins
do
	local key = "Swamp of Sorrows Mix"
	local auto = ns.Evaluate(key).speed["60"]
	local ev = ns.Evaluate(key)
	for _, row in ipairs(ev.rows) do if row.ok then RouteInkDB.herbPick[row.id] = true end end
	local all = ns.Evaluate(key).speed["60"]
	ok(auto.now >= all.now - 1, ("picking only what pays (%d) beats picking all (%d)"):format(auto.now, all.now))
	local first = ev.rows[1]
	RouteInkDB.herbPick[first.id] = false
	ok(not ns.Evaluate(key).speed["60"].pick[first.id], "a herb you skip isn't picked")
	wipe(RouteInkDB.herbPick)
	-- a herb nearly worthless now is ridden past
	local cheap = ev.rows[#ev.rows]
	local get = TSM_API.GetCustomPriceValue
	TSM_API.GetCustomPriceValue = function(src, item)
		if tonumber(item:match("i:(%d+)")) == cheap.item then return 1 end
		return get(src, item)
	end
	local x = ns.Evaluate(key).speed["60"]
	ok(not x.pick[cheap.id] and x.perHour[cheap.id] < x.now, cheap.name .. " at 1 copper is skipped")
	TSM_API.GetCustomPriceValue = get
end

-- money with coin icons
ok(ns.Money(123456):find("UI%-GoldIcon") and ns.Money(123456):find("UI%-SilverIcon"), "gold and silver icons")
ok(ns.Money(5099):find("UI%-CopperIcon") and not ns.Money(5099):find("g"), "copper icon, no g/s/c letters")
ok(ns.Money(1234567, true) == "123|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "short: whole gold")

T.Done("estimate")
