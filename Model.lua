-- RouteInk: the gold-per-hour maths, pure. Every function takes plain tables and returns plain tables; nothing
-- here reads the game, the saved settings or another part, so it can be tested on its own (tools/test).
--
--   s      a route's numbers: { yd = length in yards, herbs = { [herb id] = { spawn points, yards out and back } } }
--   rows   its herbs: { { id, n (spawn points), detour (yards), now, gen (copper per herb), ok (you can pick it) } }
--   e      the guesses: { gatherMount, gatherWalk (seconds per node), yield (herbs per node), respawn (seconds) }
--   speed  { yds (yards per second), walk (on foot) }
--   choice your own choice per herb id: true = always, false = never, nil = the model decides

local _, ns = ...
local M = {}
ns.Model = M

-- seconds one pick of a herb takes at a speed: dismount, gather, mount, and the way out to it and back
function M.PickSecs(row, speed, e)
	return (speed.walk and e.gatherWalk or e.gatherMount) + (row.n > 0 and row.detour / row.n or 0) / speed.yds
end

-- one loop of the route at a speed, picking the herbs in `pick` with a share `active` of spawn points holding one:
-- { loop (seconds), nodes, herbs, now, gen (copper) per hour }
function M.Loop(s, rows, pick, speed, active, e)
	local loop, picks, wNow, wGen = (s.yd or 0) / speed.yds, 0, 0, 0
	for _, r in ipairs(rows) do
		if pick[r.id] then
			local p = r.n * active
			picks = picks + p
			loop = loop + p * M.PickSecs(r, speed, e)
			wNow, wGen = wNow + p * e.yield * (r.now or 0), wGen + p * e.yield * (r.gen or 0)
		end
	end
	local perHour = 3600 / math.max(loop, e.respawn, 1)
	return { loop = loop, nodes = picks * perHour, herbs = picks * perHour * e.yield, now = wNow * perHour, gen = wGen * perHour }
end

-- which herbs pay: a herb is worth picking when the time it takes earns more than the route does on average,
-- since then it lifts the gold per hour; one that earns less pulls it down (at the price now). Your own choices
-- win; a herb without a price is picked (nothing to judge it by). -> { [herb id] = true }
function M.Choose(s, rows, speed, active, e, choice)
	local pick, auto = {}, {}
	for _, r in ipairs(rows) do
		if r.ok and r.n > 0 then
			local c = choice and choice[r.id]
			if c == true or (c == nil and not r.now) then pick[r.id] = true
			elseif c == nil then auto[#auto + 1] = r end
		end
	end
	local function perSec(r) return e.yield * r.now / M.PickSecs(r, speed, e) end
	table.sort(auto, function(a, b) return perSec(a) > perSec(b) end)
	local best = M.Loop(s, rows, pick, speed, active, e).now
	for _, r in ipairs(auto) do
		pick[r.id] = true
		local x = M.Loop(s, rows, pick, speed, active, e).now
		if x > best then best = x else pick[r.id] = nil end
	end
	return pick
end

-- a route at one speed: the loop with the herbs that pay, plus
--   pick = { [id] = true }, perHour = { [id] = copper an hour spent on that herb earns }, picked = spawn points picked
function M.AtSpeed(s, rows, speed, active, e, choice)
	local pick = M.Choose(s, rows, speed, active, e, choice)
	local x = M.Loop(s, rows, pick, speed, active, e)
	x.pick, x.perHour, x.picked = pick, {}, 0
	for _, row in ipairs(rows) do
		if row.ok and row.n > 0 and row.now then x.perHour[row.id] = e.yield * row.now / M.PickSecs(row, speed, e) * 3600 end
		if pick[row.id] then x.picked = x.picked + row.n end
	end
	return x
end

-- the share of active spawn points that fits a measured number of nodes per hour (0..1)
function M.FitActive(s, rows, pick, speed, e, nodesPerHour)
	if M.Loop(s, rows, pick, speed, 1, e).nodes <= nodesPerHour then return 1 end
	local lo, hi = 0, 1
	for _ = 1, 30 do
		local mid = (lo + hi) / 2
		if M.Loop(s, rows, pick, speed, mid, e).nodes < nodesPerHour then lo = mid else hi = mid end
	end
	return (lo + hi) / 2
end

-- measured runs of a route { secs, nodes, items = { [item] = count }, count } as per-hour numbers;
-- now and gen are the copper the items are worth
function M.Measured(run, now, gen)
	local h = run.secs / 3600
	local herbs = 0
	for _, c in pairs(run.items or {}) do herbs = herbs + c end
	return { count = run.count or 1, secs = run.secs, nodes = run.nodes / h, herbs = herbs / h,
		perNode = run.nodes > 0 and herbs / run.nodes or 0, now = now / h, gen = gen / h }
end
