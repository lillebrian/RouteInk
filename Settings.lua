-- RouteInk: settings, in one scrolling column (Options > AddOns > RouteInk, and the window's Settings page
-- show the same rows), and the minimap button

local _, ns = ...
local W = ns.W
local C = ns.COLORS
local A = ns.ACCENT
local Say = ns.Say

local function DB() return ns.DB() end
local function Est() return ns.Est() end
local function Draw() ns.Fire("DRAW_CHANGED") end
local function Changed() ns.Fire("EST_CHANGED") end

local LABEL_W, CONTROL_X = 330, 350

-- the rows, top down on `parent` (a scroll child); returns { Refresh = fn, height = n }
function ns.BuildSettings(parent)
	local controls, y = {}, -8
	local function add(c) controls[#controls + 1] = c return c end

	local function section(text)
		y = y - (y < -10 and 22 or 4)
		local t = W.Text(parent, "GameFontNormalLarge", text, C.head)
		t:SetPoint("TOPLEFT", 0, y)
		local line = W.Divider(parent)
		line:SetPoint("TOPLEFT", 0, y - 24)
		line:SetPoint("RIGHT", parent, "RIGHT", -8, 0)
		y = y - 36
	end

	local function switch(label, desc, get, set, indent)
		local s = add(W.Switch(parent, label, desc, get, set))
		s:SetPoint("TOPLEFT", indent or 0, y)
		s:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
		local h = 24
		if desc then h = 22 + math.max(14, s.desc:GetStringHeight() or 14) end
		y = y - h - 10
		return s
	end

	-- a label (and a grey line under it) on the left, a control on the right
	local function row(label, desc, control, extraH)
		local t = W.Text(parent, "GameFontHighlight", label, C.label)
		t:SetPoint("TOPLEFT", 0, y - 4)
		t:SetWidth(LABEL_W)
		local h = 26
		if desc then
			local d = W.Text(parent, "GameFontHighlightSmall", desc, C.desc)
			d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
			d:SetWidth(LABEL_W)
			d:SetWordWrap(true)
			h = 26 + math.max(14, d:GetStringHeight() or 14)
		end
		control:SetPoint("TOPLEFT", CONTROL_X, y)
		add(control)
		y = y - math.max(h, extraH or 0) - 10
		return control
	end

	------------------------------------------------------------------ drawing
	section("Drawing")
	switch("Routes on the world map", "RouteInk draws the routes itself: on Blizzard's map, and on OpenMap's when it's on.",
		function() return DB().worldmap end, function(v) DB().worldmap = v Draw() end)
	switch("Also on the continent's map", nil, function() return DB().continent end, function(v) DB().continent = v Draw() end, 50)
	switch("Waypoint markers", nil, function() return DB().mapPins end, function(v) DB().mapPins = v Draw() end, 50)
	switch("Route names", "The route's name at its start.", function() return DB().mapLabels end,
		function(v) DB().mapLabels = v Draw() end, 50)
	switch("Routes on the minimap", "The drawn routes of the zone you're in, as a line around you.",
		function() return DB().minimap end, function(v) DB().minimap = v Draw() end)
	row("Line width", nil, W.Stepper(parent, function() return DB().width end,
		function(v) DB().width = v Draw() end, 1, 10, 1))
	row("Colour of routes without their own", "Each route can have its own colour: pick a route, then its colour.",
		W.Swatch(parent, function() local c = DB().color return c[1], c[2], c[3], c[4] end,
			function(r, g, b, a) DB().color = { r, g, b, a } ns.Fire("SHOWN_CHANGED") end))
	switch("Minimap button", "Left-click opens RouteInk, right-click turns the drawn routes on and off. Drag to move it.",
		function() return not DB().button.hide end, function(v) DB().button.hide = not v ns.UpdateMinimapButton() end)

	------------------------------------------------------------------ gold per hour
	section("Gold per hour")
	local speeds = {}
	for _, s in ipairs(ns.SPEEDS) do speeds[#speeds + 1] = { s.key, s.label } end
	row("Speed", "How fast you ride the routes. The list ranks them at this speed.",
		W.Segmented(parent, speeds, function() return Est().speed end, function(v) Est().speed = v Changed() end, 270))
	row("Spawn points with a herb (%)", "The share that has a herb when you ride past. Measure a run to see what fits.",
		W.Stepper(parent, function() return math.floor(Est().active * 100 + 0.5) end,
			function(v) Est().active = v / 100 Changed() end, 1, 100, 1))
	row("Herbs per node", nil, W.Stepper(parent, function() return Est().yield end,
		function(v) Est().yield = v Changed() end, 0.5, 10, 0.5, "%.1f"))
	row("Respawn (minutes)", "A lap shorter than this waits for the herbs to come back. The Measure page shows what you've seen.",
		W.Stepper(parent, function() return Est().respawn / 60 end,
			function(v) Est().respawn = v * 60 Changed() end, 0.5, 60, 0.5, "%.1f"))
	row("Seconds per node, mounted", "Dismount, gather, loot, mount up.", W.Stepper(parent, function() return Est().gatherMount end,
		function(v) Est().gatherMount = v Changed() end, 1, 30, 1))
	row("Seconds per node, on foot", nil, W.Stepper(parent, function() return Est().gatherWalk end,
		function(v) Est().gatherWalk = v Changed() end, 1, 30, 1))
	-- skill: read from the game, or set by hand
	local skillBox = CreateFrame("Frame", nil, parent)
	skillBox:SetSize(260, 24)
	local auto = W.Chip(skillBox, "Auto", 56, function() return type(Est().skill) ~= "number" end, function(v)
		if v then Est().skill = nil else Est().skill = ns.HerbSkill() or 300 end
		Changed()
	end, "Read your Herbalism skill from the game.")
	auto:SetPoint("LEFT")
	local skill = W.Stepper(skillBox, function() return ns.HerbSkill() end,
		function(v) Est().skill = v Changed() end, 1, 300, 5)
	skill:SetPoint("LEFT", auto, "RIGHT", 8, 0)
	local seen = W.Text(skillBox, "GameFontHighlightSmall", nil, C.desc)
	seen:SetPoint("LEFT", skill, "RIGHT", 8, 0)
	function skillBox:Refresh()
		auto:Refresh()
		skill:Refresh()
		local byHand = type(Est().skill) == "number"
		skill:SetEnabled(byHand)
		seen:SetText(byHand and "" or (ns.HerbSkill() and "from the game" or "|cffff6655not found|r"))
	end
	row("Herbalism skill", "Routes count only the herbs you can pick.", skillBox)

	------------------------------------------------------------------ prices
	section("Auction house prices")
	local function source(field, label, desc)
		row(label, desc, W.TextBox(parent, 200, function() return Est()[field] end, function(v)
			if v == "" then return end
			local ok, err = ns.ValidPriceSource(v)
			if not ok then Say("TSM doesn't know '%s': %s", v, tostring(err)) return end
			Est()[field] = v
			Changed()
		end))
	end
	source("priceNow", "Price now", "A TSM price source for today's price: DBMinBuyout or DBRecent. Without TSM: Auctionator's last scan.")
	source("priceGeneral", "Market price", "A TSM price source for the usual price: DBMarket or DBRegionMarketAvg. Without TSM: Auctionator's last scan.")
	local found = W.Text(parent, "GameFontHighlightSmall", nil, C.desc)
	found:SetPoint("TOPLEFT", 0, y)
	add({ Refresh = function()
		local a = ns.PriceAddons()
		found:SetText(a and ("Prices from " .. W.Hex(A) .. a .. "|r.") or "|cffff6655No TSM or Auctionator: no prices, so no gold per hour.|r")
	end })
	y = y - 28
	local reset = W.Button(parent, "Reset gold per hour to defaults", 220, function()
		W.Confirm("Put the gold-per-hour guesses and price sources back to their defaults?", function()
			DB().est = {}
			ns.Fill(DB().est, ns.DEFAULTS.est)
			Changed()
		end)
	end, nil, "danger")
	reset:SetPoint("TOPLEFT", 0, y)
	y = y - 34

	------------------------------------------------------------------ farm mode
	section("Farm mode")
	switch("Farm mode", "A big see-through minimap mid-screen, under your character, with the routes on it. Also /ri farm, a key "
		.. "(Options > Keybindings > AddOns) or a middle-click on the minimap button.",
		function() return ns.IsFarming() end, function(v) ns.FarmMode(v) end)
	local function farm(field, scale)
		return function() return math.floor(ns.DB().farm[field] * scale + 0.5) end,
			function(v) ns.DB().farm[field] = v / scale ns.UpdateFarm() end
	end
	local g, s = farm("size", 100)
	row("Size (% of the screen's height)", nil, W.Stepper(parent, g, s, 20, 100, 5))
	g, s = farm("alpha", 100)
	row("See-through (% shown)", "Lower shows more of the world through the map.", W.Stepper(parent, g, s, 10, 100, 5))
	g, s = farm("y", 1)
	row("Up or down (pixels)", "Below zero: lower than the middle of the screen.", W.Stepper(parent, g, s, -400, 400, 10))

	------------------------------------------------------------------ OpenMap
	section("OpenMap")
	switch("Also write routes into OpenMap's quill and pins",
		"The way 0.1.0 drew routes. Not needed any more: RouteInk draws on OpenMap's map itself. Shows after /reload.",
		function() return DB().openmapNotes end,
		function(v)
			DB().openmapNotes = v
			ns.SyncOpenMapNotes()
			Say("OpenMap's quill and pins %s. Type /reload to see it.", v and "now carry your drawn routes" or "no longer carry RouteInk's routes")
		end)
	local omStatus = W.Text(parent, "GameFontHighlightSmall", nil, C.desc)
	omStatus:SetPoint("TOPLEFT", 0, y)
	local omRemove = W.Button(parent, "Remove them", 120, function()
		local n = ns.RemoveOpenMapNotes()
		DB().openmapNotes = false
		Say("%d RouteInk lines and pins taken out of OpenMap. Type /reload.", n)
		ns.Fire("DRAW_CHANGED")
	end, "Take every line and pin RouteInk wrote into OpenMap out again (needs /reload).", "danger")
	omRemove:SetPoint("TOPLEFT", 0, y - 20)
	add({ Refresh = function()
		local n = ns.OpenMapNoteCount()
		omStatus:SetText(n > 0 and ("OpenMap has %d lines and pins from RouteInk."):format(n) or "OpenMap has no lines or pins from RouteInk.")
		omRemove:SetEnabled(n > 0)
	end })
	y = y - 56

	local api = { height = -y + 12 }
	function api.Refresh() for _, c in ipairs(controls) do if c.Refresh then c:Refresh() end end end
	ns.On("EST_CHANGED", function() if parent:IsVisible() then api.Refresh() end end)
	ns.On("DRAW_CHANGED", function() if parent:IsVisible() then api.Refresh() end end)
	ns.On("SKILL_LINES_CHANGED", function() if parent:IsVisible() then api.Refresh() end end)
	ns.On("FARM_CHANGED", function() if parent:IsVisible() then api.Refresh() end end)
	return api
end

-- the settings in a scrolling column on a frame: returns the Refresh function
function ns.SettingsColumn(host, inset)
	local scroll = W.Scroll(host, 600, 300)
	scroll:SetPoint("TOPLEFT", inset or 0, 0)
	scroll:SetPoint("BOTTOMRIGHT", -22, 0)
	local child = scroll.child
	local s = ns.BuildSettings(child)
	child:SetHeight(s.height)
	scroll:SetScript("OnSizeChanged", function(_, w) child:SetWidth(w) end)
	host:HookScript("OnShow", s.Refresh)
	return s.Refresh
end

--------------------------------------------------------------------------------
-- Options > AddOns > RouteInk: the button that opens the window, and the settings under it
--------------------------------------------------------------------------------

ns.On("PLAYER_LOGIN", function()
	local canvas = CreateFrame("Frame")
	canvas.name = "RouteInk"
	local title = W.Text(canvas, "GameFontNormalHuge", "RouteInk", A)
	title:SetPoint("TOPLEFT", 16, -14)
	local sub = W.Text(canvas, "GameFontHighlightSmall", "The best farming routes, drawn on your map and ranked by gold per hour.", C.desc)
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	local function openWindow(page)
		if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel and not (InCombatLockdown and InCombatLockdown()) then
			pcall(HideUIPanel, SettingsPanel)
		end
		ns.OpenWindow(page)
	end
	local open = W.Button(canvas, "Open RouteInk", 180, function() openWindow(1) end,
		"The routes, ranked by gold per hour. Also /ri.", "primary")
	open:SetHeight(28)
	open:SetPoint("TOPRIGHT", -24, -16)
	local body = CreateFrame("Frame", nil, canvas)
	body:SetPoint("TOPLEFT", 16, -64)
	body:SetPoint("BOTTOMRIGHT", -4, 8)
	ns.SettingsColumn(body)
	-- clicking RouteInk in the AddOns list opens the window on its Settings page. Not when Options itself just
	-- opened on RouteInk (the page it showed last): then Options would close again at once; the button is there.
	local panelShown = 0
	if SettingsPanel and SettingsPanel.HookScript then
		SettingsPanel:HookScript("OnShow", function() panelShown = GetTime() end)
	end
	canvas:HookScript("OnShow", function()
		body:Show()
		if GetTime() - panelShown < 0.5 or (InCombatLockdown and InCombatLockdown()) then return end
		C_Timer.After(0, function() openWindow(4) end)
	end)
	if Settings and Settings.RegisterCanvasLayoutCategory then
		local cat = Settings.RegisterCanvasLayoutCategory(canvas, "RouteInk")
		Settings.RegisterAddOnCategory(cat)
		ns.settingsCategory = cat
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(canvas)
	end
end)

-- /ri config: the window's settings page
function ns.OpenSettings() ns.OpenWindow(4) end

--------------------------------------------------------------------------------
-- Minimap button: left-click opens the window, right-click turns the drawn routes on and off, drag moves it
--------------------------------------------------------------------------------

local button

local function Place()
	local a = math.rad(DB().button.angle or 200)
	local r = (Minimap:GetWidth() / 2) + 10
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function CreateButton()
	button = CreateFrame("Button", "RouteInkMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(20, 20)
	bg:SetPoint("TOPLEFT", 7, -5)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)
	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	button:SetScript("OnClick", function(_, which)
		if which == "RightButton" then
			local db = DB()
			local on = not (db.worldmap or db.minimap)
			db.worldmap, db.minimap = on, on
			Draw()
			Say("Routes on the map %s.", on and "on" or "off")
		elseif which == "MiddleButton" then
			ns.FarmMode()
		else
			ns.ToggleWindow()
		end
	end)
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local px, py = GetCursorPosition()
			local s = Minimap:GetEffectiveScale()
			DB().button.angle = math.deg(math.atan2(py / s - my, px / s - mx))
			Place()
		end)
	end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("RouteInk", A[1], A[2], A[3])
		GameTooltip:AddLine("Left-click: the routes, ranked by gold per hour", 1, 1, 1, true)
		GameTooltip:AddLine("Right-click: drawn routes on or off", 1, 1, 1, true)
		GameTooltip:AddLine("Middle-click: farm mode on or off", 1, 1, 1, true)
		GameTooltip:AddLine("Drag: move this button", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.UpdateMinimapButton()
	if DB().button.hide then
		if button then button:Hide() end
		return
	end
	if not button then CreateButton() end
	Place()
	button:Show()
end

ns.On("PLAYER_LOGIN", ns.UpdateMinimapButton)
