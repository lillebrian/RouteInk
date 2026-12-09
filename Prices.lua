-- RouteInk: auction house prices, "now" (TSM DBMinBuyout, else Auctionator's last scan) and "general"
-- (TSM DBMarket, else Auctionator), and money as the game shows it.

local _, ns = ...

local function TSMPrice(source, item)
	if not (TSM_API and TSM_API.GetCustomPriceValue) or not source or source == "" then return end
	local ok, v = pcall(TSM_API.GetCustomPriceValue, source, "i:" .. item)
	if ok and type(v) == "number" and v > 0 then return v end
end

local function AuctionatorPrice(item)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemID) then return end
	local ok, v = pcall(api.GetAuctionPriceByItemID, "RouteInk", item)
	if ok and type(v) == "number" and v > 0 then return v end
end

-- copper per item "now" and "in general", and where each came from
function ns.Prices(item)
	if not item then return end
	local e = ns.Est()
	local now, nowSrc = TSMPrice(e.priceNow, item), "TSM " .. tostring(e.priceNow)
	local gen, genSrc = TSMPrice(e.priceGeneral, item), "TSM " .. tostring(e.priceGeneral)
	if not now or not gen then
		local a = AuctionatorPrice(item)
		if not now and a then now, nowSrc = a, "Auctionator" end
		if not gen and a then gen, genSrc = a, "Auctionator" end
	end
	if not now and gen then now, nowSrc = gen, genSrc end
	if not gen and now then gen, genSrc = now, nowSrc end
	return now, gen, now and nowSrc, gen and genSrc
end

-- which price addons are there: "TSM", "Auctionator", "TSM + Auctionator" or nil
function ns.PriceAddons()
	local t = {}
	if TSM_API and TSM_API.GetCustomPriceValue then t[#t + 1] = "TSM" end
	if Auctionator and Auctionator.API and Auctionator.API.v1 then t[#t + 1] = "Auctionator" end
	return #t > 0 and table.concat(t, " + ") or nil
end

function ns.ValidPriceSource(src)
	if not (TSM_API and TSM_API.IsCustomPriceValid) then return true end
	local ok, valid, err = pcall(TSM_API.IsCustomPriceValid, src)
	if ok and not valid then return false, err end
	return true
end

-- copper as gold, silver and copper with the coin icons (as the game shows money); short: fewer parts
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
function ns.Money(c, short)
	c = math.floor((c or 0) + 0.5)
	local g, s, cu = math.floor(c / 10000), math.floor(c % 10000 / 100), c % 100
	if short then
		if g >= 100 then return g .. GOLD end
		if g > 0 then return ("%d%s %02d%s"):format(g, GOLD, s, SILVER) end
		return s .. SILVER
	end
	if g > 0 then return ("%d%s %02d%s"):format(g, GOLD, s, SILVER) end
	return ("%d%s %02d%s"):format(s, SILVER, cu, COPPER)
end

-- copper (now, general) of looted items { [item] = count }
function ns.ItemsWorth(items)
	local now, gen = 0, 0
	for item, count in pairs(items or {}) do
		local pn, pg = ns.Prices(item)
		now, gen = now + count * (pn or 0), gen + count * (pg or 0)
	end
	return now, gen
end
