-- The minimap button and the addon menu (Minimap).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

-- the minimap button and the addon menu
RouteInk_OnAddonCompartmentClick()
local mb = _G.RouteInkMinimapButton
ok(mb, "minimap button")
Stub.Click(mb, "RightButton")
Stub.Click(mb, "RightButton")
Stub.Click(mb, "LeftButton")
Stub.Click(mb, "MiddleButton")
ok(ns.IsFarming(), "middle-click: farm mode")
Stub.Click(mb, "MiddleButton")
Stub.Run(mb, "OnDragStart")
runUpdates()
Stub.Run(mb, "OnDragStop")

T.Done("minimap")
