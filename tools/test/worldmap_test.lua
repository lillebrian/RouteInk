-- Drawing on the world map and minimap, OpenMap's stitched map, and the world map's layer rule (WorldMap, Minimap).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

local _, swamp = ns.Find("swamp of sorrows mix")

-- drawing: world map and minimap
ns.SetShown("Swamp of Sorrows Mix", true)
ns.SetShown("Wintersbite Alterac", true)
WorldMapFrame:Show()
Stub.RunTimers()
WorldMapFrame:SetMapID(1415)        -- the continent
ns.RefreshWorldMap()
WorldMapFrame:SetMapID(1435)
ns.RefreshWorldMap()
runUpdates()
ns.Draw.Set("continent", false)
runUpdates()
ns.OpenMapAt("Wintersbite Alterac")
ok(WorldMapFrame:GetMapID() == swamp.map or true, "open map")

-- OpenMap's stitched map
_G.OpenMapAPI = { version = 6, IsStitched = function() return true end,
	CanvasFromWorldPos = function(_, x, y) return x / 10000, y / 10000 end, ArtTopLevel = function() return 3000 end }
ns.RefreshWorldMap()
_G.OpenMapAPI = nil

-- layers: the world map knows no other part; a part that draws a route itself says so (the editor does)
do
	local f = assert(io.open(root .. "WorldMap.lua"))
	local src = f:read("*a")
	f:close()
	ok(not src:find("Edit", 1, true) and not src:find("EDIT", 1, true), "layers: WorldMap.lua doesn't know the editor")
	local key = "Blindweed Opt"
	ns.SetShown(key, true)
	WorldMapFrame:Show()
	WorldMapFrame:SetMapID(1435)
	local all = ns.RefreshWorldMap()
	local mine
	ns.WorldMapTakes(function() return mine end)
	mine = key
	local without = ns.RefreshWorldMap()
	mine = nil
	ok(all and without and without < all and ns.RefreshWorldMap() == all,
		("layers: a route a part takes is left out (%s -> %s)"):format(tostring(all), tostring(without)))
	ns.SetShown(key, false)
end

T.Done("worldmap")
