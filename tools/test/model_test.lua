-- Tests Model.lua on its own: loaded with nothing but Lua's own math and tables (no game, no stub, no other
-- part of RouteInk), which also proves the maths stays pure. Run by tools\check.ps1.

local root = (arg and arg[1]) or "./"

local checks = 0
local function ok(cond, what)
	checks = checks + 1
	if not cond then error("check failed: " .. what, 2) end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end

local chunk = assert(loadfile(root .. "Model.lua"))
setfenv(chunk, { math = math, table = table, ipairs = ipairs, pairs = pairs })
local ns = {}
chunk("RouteInk", ns)
local M = ns.Model
ok(M, "Model.lua loads without the game")

-- a route 1000 yards round with two herbs; guesses as RouteInk's defaults
local e = { gatherMount = 6, gatherWalk = 3, yield = 2, respawn = 300 }
local speed = { yds = 10 }
local foot = { yds = 5, walk = true }
local s = { yd = 1000 }
local cheap = { id = 1, n = 10, detour = 100, now = 100, gen = 100, ok = true }
local dear = { id = 2, n = 10, detour = 100, now = 10000, gen = 8000, ok = true }
local rows = { cheap, dear }

-- one pick: gather time plus the way out and back per spawn point
ok(near(M.PickSecs(cheap, speed, e), 6 + 10 / 10), "pick: mounted gather + detour")
ok(near(M.PickSecs(cheap, foot, e), 3 + 10 / 5), "pick: on foot gather + detour")

-- a loop: riding plus picks; a loop under the respawn waits for it
local x = M.Loop(s, rows, { [2] = true }, speed, 0.5, e)
ok(near(x.loop, 100 + 5 * 7), "loop: riding plus five picks")
ok(near(x.nodes, 5 * 3600 / 300), "loop: short laps wait for the respawn")
ok(near(x.herbs, x.nodes * 2) and near(x.now, x.herbs * 10000) and near(x.gen, x.herbs * 8000), "loop: herbs and copper")
local long = M.Loop({ yd = 10000 }, rows, { [2] = true }, speed, 0.5, e)
ok(near(long.nodes, 5 * 3600 / (1000 + 35)), "loop: a long lap sets the pace")
ok(M.Loop(s, rows, {}, speed, 0.5, e).nodes == 0, "loop: nothing picked, nothing earned")

-- choosing: the dear herb pays; the cheap one costs more time than it earns on a long route
local pick = M.Choose({ yd = 10000 }, rows, speed, 0.5, e)
ok(pick[2] and not pick[1], "choose: only the herb that lifts the gold per hour")
ok(M.Choose({ yd = 10000 }, rows, speed, 0.5, e, { [1] = true })[1], "choose: your 'always' wins")
ok(not M.Choose({ yd = 10000 }, rows, speed, 0.5, e, { [2] = false })[2], "choose: your 'never' wins")
local unpriced = { id = 3, n = 4, detour = 0, ok = true }
ok(M.Choose(s, { unpriced }, speed, 0.5, e)[3], "choose: a herb without a price is picked")
ok(not M.Choose(s, { { id = 4, n = 4, detour = 0, now = 1, ok = false } }, speed, 0.5, e)[4], "choose: not above your skill")

-- at a speed: per-herb earnings and the spawn points picked
local at = M.AtSpeed({ yd = 10000 }, rows, speed, 0.5, e)
ok(at.picked == 10 and at.pick[2] and near(at.perHour[2], 2 * 10000 / 7 * 3600), "at speed: picked and per hour")

-- fitting the share of active spawn points to a measured run
local target = M.Loop({ yd = 10000 }, rows, { [2] = true }, speed, 0.3, e).nodes
ok(math.abs(M.FitActive({ yd = 10000 }, rows, { [2] = true }, speed, e, target) - 0.3) < 1e-4, "fit: finds the share")
ok(M.FitActive({ yd = 10000 }, rows, { [2] = true }, speed, e, 1e9) == 1, "fit: capped at all of them")

-- measured runs per hour
local m = M.Measured({ secs = 1800, nodes = 30, items = { [1] = 50, [2] = 10 }, count = 2 }, 1000, 2000)
ok(m.count == 2 and near(m.nodes, 60) and near(m.herbs, 120) and near(m.perNode, 2) and near(m.now, 2000)
	and near(m.gen, 4000), "measured: per hour")

print(("model: ALL OK (%d checks)"):format(checks))
