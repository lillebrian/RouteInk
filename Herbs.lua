-- RouteInk: the herbs. Which GatherMate2 node is which herb, its item and the Herbalism skill it needs,
-- the riding speeds, and which looted items are herbs.

local _, ns = ...

ns.Defaults("items", {})      -- herb name -> item id, for herbs not in the built-in list (learned when you loot one)

-- GatherMate2 node id -> herb, its item and the Herbalism skill it needs
local HERBS = {
	[401] = { "Peacebloom", 2447, 1 },        [402] = { "Silverleaf", 765, 1 },
	[403] = { "Earthroot", 2449, 15 },        [404] = { "Mageroyal", 785, 50 },
	[405] = { "Briarthorn", 2450, 70 },       [407] = { "Stranglekelp", 3820, 85 },
	[408] = { "Bruiseweed", 2453, 100 },      [409] = { "Wild Steelbloom", 3355, 115 },
	[410] = { "Grave Moss", 3369, 120 },      [411] = { "Kingsblood", 3356, 125 },
	[412] = { "Liferoot", 3357, 150 },        [413] = { "Fadeleaf", 3818, 160 },
	[414] = { "Goldthorn", 3821, 170 },       [415] = { "Khadgar's Whisker", 3358, 185 },
	[416] = { "Wintersbite", 3819, 195 },     [417] = { "Firebloom", 4625, 205 },
	[418] = { "Purple Lotus", 8831, 210 },    [420] = { "Arthas' Tears", 8836, 220 },
	[421] = { "Sungrass", 8838, 230 },        [422] = { "Blindweed", 8839, 235 },
	[423] = { "Ghost Mushroom", 8845, 245 },  [424] = { "Gromsblood", 8846, 250 },
	[425] = { "Golden Sansam", 13464, 260 },  [426] = { "Dreamfoil", 13463, 270 },
	[427] = { "Mountain Silversage", 13465, 280 }, [428] = { "Plaguebloom", 13466, 285 },
	[429] = { "Icecap", 13467, 290 },
	[431] = { "Black Lotus", 13468, 300, rare = true },   -- one at a time, long respawn: left out of the sums
	[4401] = { "Demonsage" },                 [4402] = { "Marefoil" },   -- item learned when you loot one
}
ns.HERBS = HERBS
local EXTRA = { [2452] = "Swiftthistle", [8153] = "Wildvine" }   -- bonus herbs from other nodes (tracked, not estimated)

ns.SPEEDS = {
	{ key = "run", label = "On foot",    yds = 7,    walk = true },
	{ key = "60",  label = "Mount 60%",  yds = 11.2 },
	{ key = "100", label = "Mount 100%", yds = 14 },
}

function ns.Speed(key)
	for _, s in ipairs(ns.SPEEDS) do if s.key == key then return s end end
	return ns.SPEEDS[2]
end

-- a herb's item id (a herb that isn't in the built-in list is learned when you loot one)
function ns.HerbItem(h)
	if h[2] then return h[2] end
	local id = ns.DB().items[h[1]]
	if not id and GetItemInfoInstant then id = GetItemInfoInstant(h[1]) end
	return id
end

-- is a looted item a herb, and is it the node's own herb (not a bonus one)? -> herb, primary
local herbNames
function ns.IsHerb(item, name)
	if not herbNames then
		herbNames = {}
		for _, h in pairs(HERBS) do herbNames[h[1]] = h end
	end
	if EXTRA[item] then return true, false end
	local h = name and herbNames[name]
	if h then
		if not h[2] then ns.DB().items[h[1]] = item end
		return true, true
	end
	for _, hh in pairs(HERBS) do if hh[2] == item then return true, true end end
end
