-- The world map (WorldMap): which routes are drawn on which map, with what, and the layer rule.
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, ok, root = T.ns, T.ok, T.root

local swampKey, altKey = "Swamp of Sorrows Mix", "Wintersbite Alterac"   -- in Swamp of Sorrows (1435) and Alterac
local _, swamp = ns.Find(swampKey)
local _, alt = ns.Find(altKey)
local function pieces(r) return math.floor(#ns.SimpleLine(r) / 2) end    -- a loop: as many pieces as points
local function show(map) WorldMapFrame:Show() WorldMapFrame:SetMapID(map) return ns.RefreshWorldMap() end

-- nothing drawn: nothing on the map
ok(show(1435) == 0, "no route drawn: nothing on the map")

-- a zone's map: only its own routes, with a marker per waypoint and the name at the start
ns.SetShown(swampKey, true)
ns.SetShown(altKey, true)
local nl, nm, nt = show(1435)
ok(nl == pieces(swamp) and nm == #swamp.pins and nt == 1,
	("the zone's own route: line, waypoints, name (%d, %d, %d)"):format(nl, nm, nt))
ns.Draw.Set("mapPins", false)
ns.Draw.Set("mapLabels", false)
nl, nm, nt = show(1435)
ok(nl == pieces(swamp) and nm == 0 and nt == 0, "waypoints and names switched off: the line alone")
ns.Draw.Set("mapPins", true)
ns.Draw.Set("mapLabels", true)

-- the continent: every route on it; switched off, none
nl = show(1415)
ok(nl == pieces(swamp) + pieces(alt), "the continent: both routes")
ns.Draw.Set("continent", false)
ok(show(1415) == 0 and show(1435) == pieces(swamp), "continent off: none there, the zone still drawn")
ns.Draw.Set("continent", true)

-- off, or the map closed: nothing drawn
ns.Draw.Set("worldmap", false)
ok(show(1435) == nil, "world map switched off: nothing drawn")
ns.Draw.Set("worldmap", true)
WorldMapFrame:Hide()
ok(ns.RefreshWorldMap() == nil, "map closed: nothing drawn")

-- a route taken off the map, or deleted, goes at the next redraw
ns.SetShown(altKey, false)
ok(show(1415) == pieces(swamp), "taken off: gone from the continent")

-- OpenMap's stitched map: every drawn route, placed by world position
_G.OpenMapAPI = { version = 6, IsStitched = function() return true end,
	CanvasFromWorldPos = function(_, x, y) return x / 10000, y / 10000 end, ArtTopLevel = function() return 3000 end }
ns.SetShown(altKey, true)
ok(show(1435) == pieces(swamp) + pieces(alt), "OpenMap's stitched map: every drawn route")
_G.OpenMapAPI = nil
ns.SetShown(altKey, false)

-- open the map on a route's zone
WorldMapFrame:Hide()
ns.OpenMapAt(altKey)
ok(WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() == alt.map, "open map: on the route's zone")
ns.OpenMapAt("nonsense")
ok(WorldMapFrame:GetMapID() == alt.map, "open map: an unknown route changes nothing")

-- layers: the world map knows no other part; a part that draws a route itself says so (the editor does)
do
	local f = assert(io.open(root .. "WorldMap.lua"))
	local src = f:read("*a")
	f:close()
	ok(not src:find("Edit", 1, true) and not src:find("EDIT", 1, true), "layers: WorldMap.lua doesn't know the editor")
	local key = "Blindweed Opt"
	ns.SetShown(key, true)
	local all = show(1435)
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
