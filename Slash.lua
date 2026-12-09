-- RouteInk: slash commands (/routeink or /ri; /ri help lists them)

local _, ns = ...
local Say = ns.Say

local HELP = {
	"/ri                          open the window (routes ranked by gold per hour)",
	"/ri draw <name>              draw a route on the map; /ri clear <name> takes it off",
	"/ri map, /ri minimap         drawn routes on the world map / minimap on or off",
	"/ri farm                     farm mode: a big see-through minimap with the routes, mid-screen",
	"/ri top                      the best routes per hour, in chat",
	"/ri stats <name>             a route's numbers, in chat",
	"/ri set ...                  the guesses behind the numbers (/ri set shows them)",
	"/ri start [name], /ri stop   measure a real run; /ri session shows it",
	"/ri respawn [zone or herb]   how long the same spot took to give a herb again",
	"/ri export <name>, /ri import   routes as text",
	"/ri config                   settings",
}

local function Draw(name, on)
	local key = ns.Find(name)
	if not key then Say("No route called '%s'. /ri opens the list.", tostring(name)) return end
	ns.SetShown(key, on)
	Say("'%s' %s.", key, on and "drawn on the map" or "taken off the map")
end

local function Top()
	local e = ns.Est()
	local list = ns.Rank("gen", true, { hideEmpty = true })
	if #list == 0 then Say("No routes with numbers you can pick.") return end
	Say("Best routes per hour at %s, %d%% active (market price; now in brackets):", ns.Speed(e.speed).label, e.active * 100 + 0.5)
	for i = 1, math.min(12, #list) do
		local ev = list[i]
		print(("   %2d. %s (%s%s): |cffffd700%s/h|r (%s), %d herbs/h, lap %d min"):format(i, ev.key, ev.zone,
			ev.level and (", level %d"):format(ev.level) or "",
			ns.Money(ev.x.gen), ns.Money(ev.x.now), ev.x.herbs + 0.5, ev.x.loop / 60 + 0.5))
	end
end

local function Stats(name)
	local ev = ns.Evaluate(name)
	if not ev then Say("No route called '%s'.", tostring(name)) return end
	if not ev.stats then Say("No numbers for '%s'.", ev.key) return end
	Say("|cffffff00%s|r (%s): %d yards, %d spawn points within %d yards; %d you can pick%s.", ev.key, ev.zone,
		ev.stats.yd or 0, ev.spots, ev.stats.r or 50, ev.n, ev.skill and (" at skill %d"):format(ev.skill) or "")
	for _, sp in ipairs(ns.SPEEDS) do
		local x = ev.speed[sp.key]
		print(("   %-11s lap %d min, %d nodes/h, %d herbs/h, |cffffd700%s/h|r market, %s/h now"):format(sp.label .. ":",
			x.loop / 60 + 0.5, x.nodes + 0.5, x.herbs + 0.5, ns.Money(x.gen), ns.Money(x.now)))
	end
	local m = ev.measured
	if m then
		print(("   |cff4da8ffMeasured|r (%d runs, %d min): %d nodes/h, %d herbs/h, %s/h market. Fits about %d%% active.")
			:format(m.count, m.secs / 60 + 0.5, m.nodes + 0.5, m.herbs + 0.5, ns.Money(m.gen), (ev.fit or 0) * 100 + 0.5))
	end
end

local function Set(rest)
	local e = ns.Est()
	local k, v = (rest or ""):match("^(%S*)%s*(.-)$")
	k = (k or ""):lower()
	local num = tonumber(v)
	if k == "active" and num then e.active = num > 1 and num / 100 or num
	elseif k == "yield" and num then e.yield = num
	elseif k == "respawn" and num then e.respawn = num * 60
	elseif k == "gather" and num then e.gatherMount = num
	elseif (k == "now" or k == "market" or k == "source") and v ~= "" then
		local ok, err = ns.ValidPriceSource(v)
		if not ok then Say("TSM doesn't know '%s': %s", v, tostring(err)) return end
		if k == "now" then e.priceNow = v else e.priceGeneral = v end
	elseif k == "skill" then e.skill = num   -- "auto" (not a number) reads it from the game again
	elseif k == "speed" and (v == "run" or v == "60" or v == "100") then e.speed = v
	elseif k == "reset" then
		ns.DB().est = {}
		ns.Fill(ns.DB().est, ns.DEFAULTS.est)
	else
		Say("/ri set active <percent> | yield <herbs> | respawn <min> | gather <sec> | now <TSM price> | market <TSM price> | skill <n|auto> | speed <run|60|100> | reset")
		Say("Now: active %d%%, yield %.1f, respawn %.1f min, gather %ds, now %s, market %s, skill %s, speed %s.",
			e.active * 100 + 0.5, e.yield, e.respawn / 60, e.gatherMount, e.priceNow, e.priceGeneral,
			e.skill and tostring(e.skill) or ("auto (" .. tostring(ns.HerbSkill() or "?") .. ")"), ns.Speed(e.speed).label)
		return
	end
	ns.Fire("EST_CHANGED")
	Say("Saved.")
end

local function Respawn(filter)
	local rows, total = ns.RespawnTable(filter)
	if total == 0 then Say("No picks logged yet. Pick some herbs (a route twice or more), then /ri respawn.") return end
	Say("Same spot picked again (within 10 yards, same herb). Upper limits: the herb may have been back sooner.")
	for _, r in ipairs(rows) do
		print(("   %s, %s: %d times, fastest %.1f min, median %.1f min"):format(r.zone, r.herb, r.count, r.fastest / 60, r.median / 60))
	end
	if #rows == 0 then print("   None yet. Ride the same route at least twice; the more laps, the better.") end
	print(("   %d picks logged in all."):format(total))
end

SLASH_ROUTEINK1, SLASH_ROUTEINK2 = "/routeink", "/ri"
SlashCmdList.ROUTEINK = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "" then ns.ToggleWindow()
	elseif cmd == "help" or cmd == "?" then
		Say("Commands:")
		for _, l in ipairs(HELP) do print("   " .. l) end
	elseif cmd == "draw" or cmd == "show" then Draw(rest, true)
	elseif cmd == "clear" or cmd == "hide" then Draw(rest, false)
	elseif cmd == "map" then
		ns.DB().worldmap = not ns.DB().worldmap
		ns.Fire("DRAW_CHANGED")
		Say("Routes on the world map %s.", ns.DB().worldmap and "on" or "off")
	elseif cmd == "minimap" then
		ns.DB().minimap = not ns.DB().minimap
		ns.Fire("DRAW_CHANGED")
		Say("Routes on the minimap %s.", ns.DB().minimap and "on" or "off")
	elseif cmd == "stats" then Stats(rest)
	elseif cmd == "top" then Top()
	elseif cmd == "set" then Set(rest)
	elseif cmd == "start" then ns.StartRun(rest ~= "" and rest or ns.SelectedRoute())
	elseif cmd == "stop" then ns.StopRun()
	elseif cmd == "session" then
		local run = ns.CurrentRun()
		if run then Say("'%s': %s", run.key, ns.RunLine(run)) else Say("Not measuring.") end
	elseif cmd == "respawn" then Respawn(rest)
	elseif cmd == "export" then
		local key = ns.Find(rest)
		if not key then Say("Which route? /ri export <name>") return end
		ns.ShowExport({ key })
	elseif cmd == "import" then ns.OpenWindow(3)
	elseif cmd == "farm" or cmd == "hud" then ns.FarmMode()
	elseif cmd == "config" or cmd == "settings" then ns.OpenSettings()
	else
		local key = ns.Find(msg)
		if key then ns.OpenWindow(1, key) else Say("Unknown command. /ri help lists them.") end
	end
end
