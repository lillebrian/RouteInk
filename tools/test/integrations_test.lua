-- OpenMap's quill and pins, the 0.1.0 way (Integrations).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

ns.SetShown("Swamp of Sorrows Mix", true)
ns.SetShown("Wintersbite Alterac", true)

-- OpenMap's quill and pins (the 0.1.0 way, optional)
_G.OpenMapDB = { worldmap = { sketch = { strokes = { { routeInk = "Old" } } }, pins = { list = { { rute = "Older" } } } } }
_G.OpenMapAPI = { version = 6, WorldFromMap = function(_, x, y) return x / 2, y / 2 end }
ok(ns.OpenMapNoteCount() == 2, "old OpenMap notes counted")
ns.DB().openmapNotes = true
ns.SyncOpenMapNotes()
ok(#OpenMapDB.worldmap.sketch.strokes == 2, "one quill line per drawn route")
ns.SetShown("Wintersbite Alterac", false)
ok(#OpenMapDB.worldmap.sketch.strokes == 1, "taken off OpenMap with the route")
ok(ns.RemoveOpenMapNotes() > 0 and ns.OpenMapNoteCount() == 0, "all removed")
ns.DB().openmapNotes = false
_G.OpenMapAPI, _G.OpenMapDB = nil, nil

T.Done("integrations")
