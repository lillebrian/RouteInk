-- Every slash command (Slash): what each one changes, opens or says.
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok = T.ns, T.Stub, T.ok

-- run a command; returns what it printed, as one text
local function ri(cmd)
	local out, oldPrint = {}, print
	print = function(s) out[#out + 1] = tostring(s) end
	local fine, err = pcall(SlashCmdList.ROUTEINK, cmd)
	print = oldPrint
	Stub.RunTimers()
	if not fine then error(err, 0) end
	return table.concat(out, "\n")
end
local function has(text, part) return text:find(part, 1, true) ~= nil end

-- /ri help lists every command that has a usage
do
	local help = ri("help")
	for _, c in ipairs(ns.Commands()) do
		if c.usage then ok(has(help, c.usage), "help lists " .. c.usage) end
	end
	ok(ri("?") == help, "/ri ? is /ri help")
end

-- /ri top and /ri stats print numbers in chat
do
	local top = ri("top")
	ok(has(top, " 1. ") and has(top, "12. ") and not has(top, "13. "), "top: the best 12 routes")
	local stats = ri("stats swamp of sorrows mix")
	ok(has(stats, "Swamp of Sorrows Mix") and has(stats, "yards"), "stats: the route's numbers")
	for _, sp in ipairs(ns.SPEEDS) do ok(has(stats, sp.label .. ":"), "stats: a line at " .. sp.label) end
	ok(has(ri("stats nonsense"), "No route called"), "stats: an unknown route says so")
end

-- /ri set changes the guesses through their owner, and refuses what it doesn't understand
do
	local E = ns.EstSettings
	ri("set active 20")
	ok(E.Get("active") == 0.2, "set active: a percent")
	ri("set active 0.3")
	ok(E.Get("active") == 0.3, "set active: a fraction")
	ri("set yield 3")
	ok(E.Get("yield") == 3, "set yield")
	ri("set respawn 5")
	ok(E.Get("respawn") == 300, "set respawn: minutes")
	ri("set gather 4")
	ok(E.Get("gatherMount") == 4, "set gather")
	ri("set now DBRecent")
	ok(E.Get("priceNow") == "DBRecent", "set now: a TSM price")
	local market = E.Get("priceGeneral")
	ok(has(ri("set market nonsense"), "TSM doesn't know") and E.Get("priceGeneral") == market, "set market: a bad source is refused")
	ri("set speed 100")
	ok(E.Get("speed") == "100", "set speed")
	ok(not has(ri("set speed 70"), "Saved") and E.Get("speed") == "100", "set speed: only run, 60 or 100")
	ri("set skill 250")
	ok(E.Get("skill") == 250 and ns.HerbSkill() == 250, "set skill: your own")
	ri("set skill auto")
	ok(E.Get("skill") == nil and ns.HerbSkill() == 235, "set skill auto: the game's again")
	ok(has(ri("set"), "Now: active"), "set: shows the guesses")
	ri("set reset")
	ok(E.Get("active") == 0.15 and E.Get("yield") == 2 and E.Get("speed") == "60" and E.Get("priceNow") ~= "DBRecent",
		"set reset: the defaults back")
end

-- /ri draw, /ri clear, /ri map, /ri minimap
do
	local key = ns.Find("firebloom")
	ri("draw firebloom")
	ok(ns.IsShown(key), "draw: on the map")
	ri("clear firebloom")
	ok(not ns.IsShown(key), "clear: off the map")
	ri("show firebloom") ri("hide firebloom")
	ok(not ns.IsShown(key), "show and hide are the same")
	ok(has(ri("draw nonsense"), "No route called"), "draw: an unknown route says so")
	for _, what in ipairs({ "map", "minimap" }) do
		local field = what == "map" and "worldmap" or "minimap"
		local before = ns.Draw.Get(field)
		ri(what)
		ok(ns.Draw.Get(field) == not before, what .. ": switches")
		ri(what)
		ok(ns.Draw.Get(field) == before, what .. ": twice is back")
	end
end

-- /ri start, /ri session, /ri stop; /ri respawn
do
	ri("start Swamp of Sorrows Mix")
	ok(ns.CurrentRun() and ns.CurrentRun().key == "Swamp of Sorrows Mix", "start: measuring the route")
	ok(has(ri("session"), "Swamp of Sorrows Mix"), "session: the run")
	ri("stop")
	ok(not ns.CurrentRun() and has(ri("session"), "Not measuring"), "stop")
	ok(has(ri("respawn"), "No picks logged"), "respawn: nothing yet")
end

-- the window: /ri, a route's name, /ri import, /ri config, /ri export
do
	ri("")
	ok(RouteInkFrame and RouteInkFrame:IsShown(), "/ri opens the window")
	ri("")
	ok(not RouteInkFrame:IsShown(), "/ri again closes it")
	ri("Firebloom")
	ok(RouteInkFrame:IsShown() and ns.SelectedRoute() == ns.Find("Firebloom"), "a route's name opens it on that route")
	ri("import")
	ok(RouteInkDB.ui.tab == "share", "import: the Import / Export page")
	ri("config")
	ok(RouteInkDB.ui.tab == "settings", "config: the Settings page")
	ri("export Firebloom")
	local exported
	for _, f in ipairs(Stub.frames) do
		if type(rawget(f, "_text")) == "string" and f._text:match("^RINK1:") then exported = true end
	end
	ok(RouteInkDB.ui.tab == "share" and exported, "export: the route as text on the Import / Export page")
	ok(has(ri("export nonsense"), "Which route?"), "export: an unknown route says so")
end

ok(has(ri("nonsense"), "Unknown command"), "an unknown command says so")

T.Done("slash")
