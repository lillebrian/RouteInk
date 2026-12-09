-- RouteInk: the run window, a small live panel while you measure a lap (drag it where you want it).

local _, ns = ...
local W = ns.W
local C = ns.COLORS
local A = ns.ACCENT
local UI = ns.UI
local UIDB, Tile, GREY = UI.DB, UI.Tile, UI.GREY

ns.Defaults("hud", true)      -- show the run window while measuring

local hud

local function CreateRunWindow()
	hud = CreateFrame("Frame", "RouteInkRunWindow", UIParent, "BackdropTemplate")
	hud:SetSize(320, 176)
	W.Skin(hud, C.frame, C.border)
	W.Shadow(hud, 8)
	hud:SetFrameStrata("MEDIUM")
	hud:SetClampedToScreen(true)
	hud:SetMovable(true)
	hud:EnableMouse(true)
	hud:RegisterForDrag("LeftButton")
	hud:SetScript("OnDragStart", hud.StartMoving)
	hud:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		UIDB().hudPoint = { p, rp, x, y }
	end)
	local pt = UIDB().hudPoint
	if type(pt) == "table" and pt[1] then hud:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else hud:SetPoint("LEFT", 40, 0) end
	local accent = hud:CreateTexture(nil, "OVERLAY")
	accent:SetPoint("TOPLEFT", 1, -1)
	accent:SetPoint("TOPRIGHT", -1, -1)
	accent:SetHeight(2)
	accent:SetColorTexture(A[1], A[2], A[3], 0.85)
	local icon = hud:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetPoint("TOPLEFT", 10, -9)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Herb_07")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	hud.title = W.Text(hud, "GameFontNormal", nil, A)
	hud.title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	hud.title:SetPoint("RIGHT", -96, 0)
	hud.title:SetWordWrap(false)
	local close = W.Close(hud, function() hud:Hide() end, 22)
	close:SetPoint("TOPRIGHT", -6, -6)
	hud.farm = W.Chip(hud, "Farm", 50, ns.IsFarming, ns.FarmMode, "Farm mode: the minimap, big and see-through, mid-screen.")
	hud.farm:SetPoint("RIGHT", close, "LEFT", -6, 0)
	hud.farm:Refresh()
	ns.On("FARM_CHANGED", function() hud.farm:Refresh() end)
	local bar = W.Divider(hud)
	bar:SetPoint("TOPLEFT", 1, -34)
	bar:SetPoint("TOPRIGHT", -1, -34)
	W.Tip(close, "Hide", "The run goes on. The Measure page shows it, and stops it.")
	-- the two numbers that matter: how long, and what it's all worth at the auction house
	local HW, MAX_ROWS, ROW, P = 300, 8, 20, 12
	hud:SetWidth(HW)
	local tw = math.floor((HW - 2 * P - 8) / 2)
	hud.tTime = Tile(hud, "Time", tw)
	hud.tTime:SetPoint("TOPLEFT", P, -46)
	hud.tTotal = Tile(hud, "Total (auction house now)", tw)
	hud.tTotal:SetPoint("LEFT", hud.tTime, "RIGHT", 8, 0)
	hud.line = W.Text(hud, "GameFontHighlightSmall", nil, C.desc)
	hud.line:SetPoint("TOPLEFT", hud.tTime, "BOTTOMLEFT", 0, -10)
	hud.line:SetPoint("RIGHT", -P, 0)
	hud.line:SetHeight(12)
	-- what you've looted, most worth first
	hud.rows = {}
	for i = 1, MAX_ROWS do
		local r = CreateFrame("Frame", nil, hud)
		r:SetSize(HW - 2 * P, ROW)
		r:SetPoint("TOPLEFT", hud.line, "BOTTOMLEFT", 0, -8 - (i - 1) * ROW)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(16, 16)
		r.icon:SetPoint("LEFT")
		r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.value = W.Text(r, "GameFontHighlightSmall", nil, C.head)
		r.value:SetPoint("RIGHT")
		r.value:SetJustifyH("RIGHT")
		r.name = W.Text(r, "GameFontHighlightSmall", nil, C.label)
		r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
		r.name:SetPoint("RIGHT", r.value, "LEFT", -6, 0)
		r.name:SetWordWrap(false)
		r:Hide()
		hud.rows[i] = r
	end
	hud.more = W.Text(hud, "GameFontHighlightSmall", nil, C.muted)
	local stop = W.Button(hud, "Stop", 90, function() ns.StopRun() end, nil, "danger")
	stop:SetPoint("BOTTOMRIGHT", -P, P)
	local open = W.Button(hud, "RouteInk", 90, function() ns.OpenWindow("measure") end)
	open:SetPoint("RIGHT", stop, "LEFT", -8, 0)
	local acc = 1
	hud:SetScript("OnUpdate", function(_, e)
		acc = acc + e
		if acc < 1 then return end
		acc = 0
		local run = ns.CurrentRun()
		if not run then return end
		local secs, nodes, herbs = ns.RunNumbers(run)
		local loot, totalNow, totalGen = ns.RunLoot(run)
		hud.title:SetText(run.key)
		hud.tTime.value:SetText(ns.Clock(secs))
		hud.tTotal.value:SetText(ns.Money(totalNow))
		hud.line:SetText(("%d nodes  ·  %d herbs  ·  market price %s"):format(nodes, herbs, ns.Money(totalGen, true)))
		local shown = math.min(#loot, MAX_ROWS)
		for i = 1, MAX_ROWS do
			local r, it = hud.rows[i], loot[i]
			if i <= shown then
				r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
				r.name:SetText(("%s %sx%d|r"):format(it.name, GREY, it.count))
				r.value:SetText(it.now and ns.Money(it.now) or (GREY .. "no price|r"))
				r:Show()
			else
				r:Hide()
			end
		end
		local listH = shown * ROW
		hud.more:ClearAllPoints()
		hud.more:SetPoint("TOPLEFT", hud.line, "BOTTOMLEFT", 0, -8 - shown * ROW - 3)
		if #loot == 0 then hud.more:SetText("Nothing looted yet.")
		elseif #loot > MAX_ROWS then hud.more:SetText(("and %d more"):format(#loot - MAX_ROWS))
		else hud.more:SetText("") end
		hud:SetHeight(46 + 46 + 10 + 12 + 8 + listH + ((#loot == 0 or #loot > MAX_ROWS) and 18 or 0) + P + 24 + P)
	end)
	hud:Hide()
end

function ns.UpdateRunWindow()
	local run = ns.CurrentRun()
	if run and ns.DB().hud then
		if not hud then CreateRunWindow() end
		hud:Show()
	elseif hud then
		hud:Hide()
	end
end

-- whether the run window shows while you measure
function ns.RunWindowOn() return ns.DB().hud end
function ns.SetRunWindow(on)
	ns.DB().hud = on and true or false
	ns.UpdateRunWindow()
end

ns.On("RUN_CHANGED", function() ns.UpdateRunWindow() end)
