-- The kernel: registries and owned settings, so a part adds itself without editing Core, Settings or Slash (Core).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

-- the kernel's registries: a part adds itself without editing Core, Settings or Slash
do
	-- defaults: filled in at once, also after the settings are loaded; twice is an error
	ns.Defaults("testPart", { a = 1, sub = { b = 2 } })
	ok(ns.DB().testPart.a == 1 and ns.DB().testPart.sub.b == 2, "registry: late defaults filled in")
	ok(not pcall(ns.Defaults, "testPart", {}), "registry: defaults registered twice is an error")
	ok(not pcall(ns.Defaults, "farm", {}), "registry: a part can't take another part's defaults")
	-- upgrades run on settings already loaded
	ns.DB().oldField = 7
	ns.Upgrade(function(db) if db.oldField then db.testPart.a = db.oldField db.oldField = nil end end)
	ok(ns.DB().testPart.a == 7 and ns.DB().oldField == nil, "registry: an upgrade moves old settings")
	-- the glint's loose fields from before 0.2.0 become one table
	RouteInkDB.glint, RouteInkDB.glintSize, RouteInkDB.glintSaved = false, 1.5, { SoftTargetInteract = "0" }
	local saved = RouteInkDB
	RouteInkDB = {}
	for k, v in pairs(saved) do RouteInkDB[k] = v end
	local db = ns.DB()
	ok(type(db.glint) == "table" and db.glint.on == false and db.glint.size == 1.5 and db.glint.saved
		and db.glintSize == nil and db.glintSaved == nil, "registry: the glint's old settings upgraded")
	db.glint = { on = true, size = 1, y = 0 }
	-- events: declared ones are RouteInk's own; others are game events
	ok(ns.IsEvent("FARM_CHANGED") and ns.IsEvent("EST_CHANGED") and ns.IsEvent("EDIT_SAVED")
		and not ns.IsEvent("PLAYER_LOGIN"), "registry: each part declares its own events")
	local got
	ns.On("TEST_EVENT", function(v) got = v end)
	ns.Event("TEST_EVENT")
	ns.Fire("TEST_EVENT", 5)
	ok(got == 5, "registry: an event declared after a listener still arrives")
	-- settings sections: in order, from the parts that own them
	local titles = {}
	for _, s in ipairs(ns.SettingsSections()) do titles[#titles + 1] = s.title end
	ok(table.concat(titles, "|") == "Drawing|Gold per hour|Auction house prices|Farm mode|Glint on herbs|OpenMap",
		"registry: settings sections in order: " .. table.concat(titles, "|"))
	-- commands: a new one works and shows in /ri help; a name taken twice is an error
	local ran
	ns.Command({ names = { "testcmd" }, usage = "/ri testcmd", help = "a test", order = 55, run = function(rest) ran = rest end })
	SlashCmdList.ROUTEINK("testcmd hello")
	ok(ran == "hello", "registry: a registered command runs")
	ok(not pcall(ns.Command, { names = { "farm" }, run = function() end }), "registry: a command name taken twice is an error")
	local printed, oldPrint = {}, print
	print = function(s) printed[#printed + 1] = tostring(s) end
	SlashCmdList.ROUTEINK("help")
	print = oldPrint
	local help = table.concat(printed, "\n")
	ok(help:find("/ri testcmd", 1, true) and help:find("/ri farm", 1, true) and help:find("/ri config", 1, true),
		"registry: /ri help lists every part's commands")
end

-- owned settings: one owner writes, everyone else goes through its setters, and each change says so
do
	local S = ns.Settings({ key = "testOwned", defaults = { n = 1, on = true }, event = ns.Event("TEST_OWNED"),
		optional = { maybe = true } })
	local fired, last = 0, nil
	ns.On("TEST_OWNED", function(field, v) fired, last = fired + 1, tostring(field) .. "=" .. tostring(v) end)
	S.Set("n", 5)
	ok(S.Get("n") == 5 and fired == 1 and last == "n=5", "owned: Set writes and fires field, value")
	S.Set("n", 5)
	ok(fired == 1, "owned: setting the same value fires nothing")
	ok(S.Toggle("on") == false and S.Get("on") == false, "owned: Toggle flips and returns the new value")
	S.Set("maybe", 3)
	ok(S.Get("maybe") == 3, "owned: an optional field may be set")
	ok(not pcall(S.Set, "typo", 1) and not pcall(S.Get, "typo"), "owned: an unknown field is an error")
	S.Reset()
	ok(S.Get("n") == 1 and S.Get("on") == true and S.Get("maybe") == nil, "owned: Reset puts the defaults back")

	-- drawing: the old loose fields move into draw; changes fire DRAW_CHANGED with the field
	local saved = RouteInkDB
	RouteInkDB = { worldmap = false, width = 7, color = { 1, 0, 0, 1 } }
	for k, v in pairs(saved) do if k ~= "draw" then RouteInkDB[k] = RouteInkDB[k] == nil and v or RouteInkDB[k] end end
	local db = ns.DB()
	ok(db.draw.worldmap == false and db.draw.width == 7 and db.draw.color[1] == 1 and db.draw.minimap == true
		and db.worldmap == nil and db.width == nil, "owned: old drawing settings upgraded")
	db.draw = saved.draw
	local got
	ns.On("DRAW_CHANGED", function(field) got = field end)
	ns.Draw.Set("width", 4)
	ok(got == "width" and ns.Draw.Get("width") == 4, "owned: a drawing change fires DRAW_CHANGED")
	ns.Draw.Set("width", 3)

	-- estimate settings: settings page, /ri set and the window all go through ns.EstSettings
	local est
	ns.On("EST_CHANGED", function(field) est = field end)
	SlashCmdList.ROUTEINK("set yield 3")
	ok(ns.Est().yield == 3 and est == "yield", "owned: /ri set goes through the setter")
	SlashCmdList.ROUTEINK("set reset")
	ok(ns.Est().yield == 2 and est == nil, "owned: /ri set reset puts the defaults back")

	-- routes: saved, coloured and removed only through the kernel
	local r = { map = 1435, closed = true, line = { 0.1, 0.1, 0.2, 0.2 } }
	local changed = 0
	ns.On("ROUTES_CHANGED", function() changed = changed + 1 end)
	ns.SaveRoutes({ ["Test A"] = r, ["Test B"] = r })
	ok(changed == 1 and ns.IsCustom("Test A") and ns.IsCustom("Test B"), "owned: saving routes fires once")
	ns.SetRouteColor("Test A", 1, 0, 0, 1)
	ns.SetShown("Test A", true)
	ok(ns.OwnColor("Test A") == 1 and ns.ShownRoutes()[1] ~= nil, "owned: colour and shown")
	ok(ns.RemoveRoute("Test A") and not ns.IsCustom("Test A") and not ns.OwnColor("Test A") and not ns.IsShown("Test A"),
		"owned: removing a route takes its colour and drawing with it")
	ok(not ns.RemoveRoute("Test A") and not ns.RemoveRoute(next(RouteInkRoutes)), "owned: built-in or unknown routes stay")
	ns.RemoveRoute("Test B")
end

T.Done("kernel")
