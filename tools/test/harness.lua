-- What every module test starts with: the WoW stand-in (wow-stub.lua) and the whole addon loaded in the toc's
-- order, as WoW does, with a fresh namespace and fresh saved variables. Each *_test.lua runs in a Lua of its own
-- (tools\check.ps1), so no test leans on what another one left behind.
--
--   local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
--   local ns, Stub, ok = T.ns, T.Stub, T.ok
--   ...
--   T.Done("kernel")

local root = (arg and arg[1]) or "./"
local Stub = dofile(root .. "tools/test/wow-stub.lua")
Stub.Install()

local T = { root = root, Stub = Stub, checks = 0 }

-- a check: stops the test at the first one that fails, with the line it is on
function T.ok(cond, what)
	T.checks = T.checks + 1
	if not cond then error("check failed: " .. what, 2) end
end

local ns = {}
for line in io.lines(root .. "RouteInk.toc") do
	if line:match("%S") and not line:match("^%s*#") then
		local chunk = assert(loadfile(root .. line:gsub("%s+$", "")))
		chunk("RouteInk", ns)
	end
end
ns.Fire("ADDON_LOADED", "RouteInk")
ns.Fire("PLAYER_LOGIN")
ns.Fire("PLAYER_ENTERING_WORLD")
Stub.RunTimers()
T.ns = ns

-- one frame of the game: every OnUpdate, then the timers that came due
function T.runUpdates()
	for _, f in ipairs(Stub.frames) do
		local fn = f._scripts and f._scripts.OnUpdate
		if fn then fn(f, 1) end
	end
	Stub.RunTimers()
end

-- click every button with this text (there must be at least one)
function T.click(label)
	local found = Stub.FindByText(label)
	T.ok(#found > 0, "a button '" .. label .. "'")
	for _, b in ipairs(found) do Stub.Click(b) end
	Stub.RunTimers()
end

function T.Done(name)
	print(("%s: ALL OK (%d checks)"):format(name, T.checks))
end

return T
