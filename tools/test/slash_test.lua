-- Every slash command (Slash).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

-- slash commands
for _, cmd in ipairs({ "help", "top", "stats swamp of sorrows mix", "set", "set active 20", "set now DBRecent",
	"set market nonsense", "set speed 100", "set reset", "respawn", "respawn swamp", "start Swamp of Sorrows Mix", "session",
	"stop", "map", "map", "minimap", "minimap", "draw firebloom", "clear firebloom", "export Firebloom", "import",
	"config", "Firebloom", "nonsense" }) do
	SlashCmdList.ROUTEINK(cmd)
	Stub.RunTimers()
end
ok(RouteInkDB.est.active == 0.15, "set reset")

T.Done("slash")
