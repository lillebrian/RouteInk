-- Simplified lines, export and import (Share).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

-- simplified lines are much shorter but keep the ends
local _, swamp = ns.Find("swamp of sorrows mix")
local simple = ns.SimpleLine(swamp)
ok(#simple < #swamp.line and #simple >= 8, ("simplified %d -> %d"):format(#swamp.line, #simple))

-- export and import
local text = ns.Export("Swamp of Sorrows Mix")
ok(text and text:match("^RINK1:"), "export")
local found, problems = ns.Decode(text)
ok(#found == 1 and #problems == 0, "decode own export")
ok(found[1].name == "Swamp of Sorrows Mix" and found[1].route.map == 1435 and found[1].route.closed, "name, map, closed")
ok(found[1].stats and found[1].stats.yd == ns.Stats("Swamp of Sorrows Mix").yd, "stats carried along")
ok(#found[1].route.pins == #swamp.pins, "pins carried along")
local _, bad = ns.Decode(text:sub(1, -10) .. "xxxx")
ok(#bad == 1, "damaged string refused")
local names = ns.Import("some text " .. text .. "\n" .. ns.Export("Wintersbite Alterac") .. " more")
ok(#names == 2 and names[1] == "Swamp of Sorrows Mix (imported)", "import two, rename clash with built-in")
ok(ns.IsCustom("Swamp of Sorrows Mix (imported)"), "imported is custom")
ok(ns.Evaluate("Swamp of Sorrows Mix (imported)").stats, "imported route has numbers")
local weird = ns.Export("Arthas' Tears WPL")
ok(ns.Decode(weird)[1].name == "Arthas' Tears WPL", "name with ' survives")

T.Done("share")
