-- RouteInk: the window (/ri, the minimap button, the addon menu, or Options > AddOns > RouteInk): the title bar,
-- the menu down the left and the pages. Each page is a file of its own that adds itself with ns.WindowPage
-- (UI/Routes.lua, UI/Measure.lua, UI/Share.lua; Settings.lua adds the settings). ns.UI holds what the pages share.

local _, ns = ...
local W = ns.W
local C = ns.COLORS
local A = ns.ACCENT

-- tab: the page shown last (its id); the rest belong to the routes page; point, hudPoint: where you dragged
-- the window and the run window
ns.Defaults("ui", { tab = "routes", sort = "gen", desc = true, search = "", zoneOnly = false, hideEmpty = false })

-- before 0.2.0 was released the page shown last was a number
ns.Upgrade(function(db)
	local ui = db.ui
	if type(ui) == "table" and type(ui.tab) == "number" then
		ui.tab = ({ "routes", "measure", "share", "settings" })[ui.tab] or "routes"
	end
end)

local UI = {}
ns.UI = UI
function UI.DB() return ns.DB().ui end
UI.WIDTH, UI.HEIGHT, UI.NAV_W, UI.PAD = 1040, 600, 170, 16
UI.INNER_W = UI.WIDTH - UI.NAV_W - 2 * UI.PAD
UI.HEX_A, UI.GREY, UI.GOOD, UI.BAD = W.Hex(A), W.Hex(C.desc), W.Hex(C.good), W.Hex(C.bad)
local WIDTH, HEIGHT, NAV_W, PAD = UI.WIDTH, UI.HEIGHT, UI.NAV_W, UI.PAD
local BAD = UI.BAD

-- a change from b in percent, as "+12%"
function UI.Pct(a, b)
	if not a or not b or b <= 0 then return "" end
	local p = (a - b) / b * 100
	if math.abs(p) < 0.5 then return "0%" end
	return ("%+d%%"):format(p + (p > 0 and 0.5 or -0.5))
end

-- a stat tile: a small label over a big number (as in SKEasyFishing's windows)
function UI.Tile(parent, label, w, h)
	local t = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	t:SetSize(w, h or 46)
	W.Skin(t, C.control, C.border)
	t.label = W.Text(t, "GameFontHighlightSmall", label, C.desc)
	t.label:SetPoint("TOPLEFT", 8, -6)
	t.value = W.Text(t, "GameFontHighlightLarge", "-", C.head)
	t.value:SetPoint("BOTTOMLEFT", 8, 6)
	t.value:SetPoint("RIGHT", -6, 0)
	t.value:SetWordWrap(false)
	return t
end

local frame
local frames, navs = {}, {}            -- per page id: its frame and its menu button
local shown                            -- the id of the page shown

local function RefreshPage(id)
	for _, p in ipairs(ns.WindowPages()) do
		if p.id == id and p.refresh and frames[id] and frames[id]:IsShown() then p.refresh(frames[id]) end
	end
end

local function ShowPage(id)
	if not frames[id] then id = ns.WindowPages()[1].id end
	shown = id
	for k, f in pairs(frames) do f:SetShown(k == id) end
	for k, n in pairs(navs) do n:Paint(k == id) end
	UI.DB().tab = id
	RefreshPage(id)
end

local function NavButton(parent, i, id, label, icon)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(NAV_W - 2, 34)
	b:SetPoint("TOPLEFT", 1, -10 - (i - 1) * 36)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	local bar = b:CreateTexture(nil, "ARTWORK")
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("BOTTOMLEFT")
	bar:SetWidth(3)
	bar:SetColorTexture(A[1], A[2], A[3], 1)
	local ic = b:CreateTexture(nil, "ARTWORK")
	ic:SetSize(18, 18)
	ic:SetPoint("LEFT", 14, 0)
	ic:SetTexture(icon)
	ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local t = W.Text(b, "GameFontHighlight", label)
	t:SetPoint("LEFT", ic, "RIGHT", 10, 0)
	b.label = t
	function b:Paint(on)
		self.on = on
		bar:SetShown(on)
		if on then bg:SetColorTexture(A[1], A[2], A[3], 0.10) t:SetTextColor(A[1], A[2], A[3])
		elseif self.hovered then bg:SetColorTexture(1, 1, 1, 0.05) t:SetTextColor(C.head[1], C.head[2], C.head[3])
		else bg:SetColorTexture(0, 0, 0, 0) t:SetTextColor(C.label[1], C.label[2], C.label[3]) end
		ic:SetDesaturated(not on)
	end
	b:SetScript("OnEnter", function(self) self.hovered = true self:Paint(self.on) end)
	b:SetScript("OnLeave", function(self) self.hovered = false self:Paint(self.on) end)
	b:SetScript("OnClick", function() ShowPage(id) end)
	b:Paint(false)
	return b
end

local function Create()
	if frame then return end
	frame = CreateFrame("Frame", "RouteInkFrame", UIParent, "BackdropTemplate")
	frame:SetSize(WIDTH, HEIGHT)
	W.Skin(frame, C.frame, C.border)
	W.Shadow(frame, 10)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		UI.DB().point = { p, rp, x, y }
	end)
	local pt = UI.DB().point
	if type(pt) == "table" and pt[1] then frame:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else frame:SetPoint("CENTER") end
	frame:Hide()
	tinsert(UISpecialFrames, "RouteInkFrame")
	-- title bar
	local accent = frame:CreateTexture(nil, "OVERLAY")
	accent:SetPoint("TOPLEFT", 1, -1)
	accent:SetPoint("TOPRIGHT", -1, -1)
	accent:SetHeight(2)
	accent:SetColorTexture(A[1], A[2], A[3], 0.85)
	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("TOPLEFT", 14, -10)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local title = W.Text(frame, "GameFontNormalLarge", "RouteInk", A)
	title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	local sub = W.Text(frame, "GameFontHighlightSmall", "the best farming routes, on your map", C.desc)
	sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
	local close = W.Close(frame, function() frame:Hide() end, 26)
	close:SetPoint("TOPRIGHT", -8, -8)
	local top = W.Divider(frame)
	top:SetPoint("TOPLEFT", 1, -42)
	top:SetPoint("TOPRIGHT", -1, -42)
	-- the menu
	local nav = CreateFrame("Frame", nil, frame)
	nav:SetPoint("TOPLEFT", 1, -43)
	nav:SetPoint("BOTTOMLEFT", 1, 1)
	nav:SetWidth(NAV_W)
	local navBg = nav:CreateTexture(nil, "BACKGROUND")
	navBg:SetAllPoints()
	navBg:SetColorTexture(C.nav[1], C.nav[2], C.nav[3], C.nav[4])
	for i, p in ipairs(ns.WindowPages()) do navs[p.id] = NavButton(nav, i, p.id, p.label, p.icon) end
	local status = W.Text(nav, "GameFontHighlightSmall", nil, C.muted)
	status:SetPoint("BOTTOMLEFT", 14, 12)
	status:SetPoint("RIGHT", -10, 0)
	status:SetSpacing(3)
	frame.farm = W.Chip(nav, "Farm mode", NAV_W - 28, ns.IsFarming, ns.FarmMode,
		"The minimap, big and see-through in the middle of the screen, with the routes on it. Also /ri farm or a key.")
	frame.farm:SetPoint("BOTTOMLEFT", 14, 64)
	frame.farm:Refresh()
	ns.On("FARM_CHANGED", function() frame.farm:Refresh() end)
	function UI.UpdateStatus()
		local e = ns.Est()
		local skill = ns.HerbSkill()
		status:SetText(("Herbalism %s\nPrices: %s\n%s"):format(skill and tostring(skill) or (BAD .. "?|r"),
			ns.PriceAddons() or (BAD .. "none|r"), ns.Speed(e.speed).label))
	end
	-- the page
	local content = CreateFrame("Frame", nil, frame)
	content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 0, 0)
	content:SetPoint("BOTTOMRIGHT", -1, 1)
	local cbg = content:CreateTexture(nil, "BACKGROUND")
	cbg:SetAllPoints()
	cbg:SetColorTexture(C.content[1], C.content[2], C.content[3], C.content[4])
	for _, def in ipairs(ns.WindowPages()) do
		local p = CreateFrame("Frame", nil, content)
		p:SetPoint("TOPLEFT", PAD, -PAD)
		p:SetPoint("BOTTOMRIGHT", -PAD, PAD)
		p:Hide()
		frames[def.id] = p
		def.build(p)
	end
	frame:SetScript("OnShow", function() UI.UpdateStatus() end)
end

-- open the window on a page ("routes", "measure", "share", "settings"); with key: that route picked
function ns.OpenWindow(page, key)
	Create()
	if key then ns.SelectRoute(ns.Find(key) or ns.SelectedRoute()) end
	frame:Show()
	ShowPage(page or "routes")
	ns.RefreshWindow()
end

-- open or close the window (on the page shown last, or on `page`)
function ns.ToggleWindow(page)
	Create()
	if frame:IsShown() and not page then frame:Hide() return end
	frame:Show()
	ShowPage(page or UI.DB().tab)
end

-- a page's frame (after the window was opened once)
function ns.WindowPageFrame(id) return frames[id] end

-- refresh what the window shows (when it is open)
function ns.RefreshWindow()
	if not frame or not frame:IsShown() then return end
	RefreshPage(shown)
	UI.UpdateStatus()
end

ns.On("RUN_CHANGED", function() ns.RefreshWindow() end)
ns.On("ROUTES_CHANGED", function() ns.RefreshWindow() end)
ns.On("SHOWN_CHANGED", function() ns.RefreshWindow() end)
ns.On("DRAW_CHANGED", function() ns.RefreshWindow() end)        -- the default colour
ns.On("EDIT_CHANGED", function() ns.RefreshWindow() end)
ns.On("EST_CHANGED", function() ns.RefreshWindow() end)
ns.On("SKILL_LINES_CHANGED", function() ns.RefreshWindow() end)
ns.On("PLAYER_LEVEL_UP", function() C_Timer.After(0, ns.RefreshWindow) end)
ns.On("ZONE_CHANGED_NEW_AREA", function() if UI.DB().zoneOnly then ns.RefreshWindow() end end)

-- the addon menu by the minimap (## AddonCompartmentFunc in the toc)
function RouteInk_OnAddonCompartmentClick() ns.ToggleWindow() end
