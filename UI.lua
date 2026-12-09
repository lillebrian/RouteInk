-- RouteInk: the window (/ri, the minimap button, the addon menu, or Options > AddOns > RouteInk)
--   Routes           every route ranked by gold per hour (now and at market price); draw, colour, measure them
--   Measure          measuring a run, the runs measured, and how fast herbs came back (respawn)
--   Import / Export  routes as text
--   Settings         the same rows as in Options > AddOns > RouteInk
-- and the run window: a small live panel while you measure a lap

local _, ns = ...
local W = ns.W
local C = ns.COLORS
local A = ns.ACCENT

local frame, pages, navs = nil, {}, {}
local selected                       -- the route picked in the list
local Refresh                        -- (the routes page, below)

ns.Defaults("ui", { tab = 1, sort = "gen", desc = true, search = "", zoneOnly = false, hideEmpty = false })
ns.Defaults("hud", true)      -- the small run window while measuring

local function UIDB() return ns.DB().ui end
local HEX_A, GREY, GOOD, BAD = W.Hex(A), W.Hex(C.desc), W.Hex(C.good), W.Hex(C.bad)

local function Pct(a, b)
	if not a or not b or b <= 0 then return "" end
	local p = (a - b) / b * 100
	if math.abs(p) < 0.5 then return "0%" end
	return ("%+d%%"):format(p + (p > 0 and 0.5 or -0.5))
end

local WIDTH, HEIGHT, NAV_W, PAD = 1040, 600, 170, 16
local INNER_W = WIDTH - NAV_W - 2 * PAD

--------------------------------------------------------------------------------
-- Stat tiles: a small label over a big number (as in SKEasyFishing's windows)
--------------------------------------------------------------------------------

local function Tile(parent, label, w, h)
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

--------------------------------------------------------------------------------
-- Routes page
--------------------------------------------------------------------------------

local COLS = {
	{ key = "name",  label = "Route",    x = 26,  w = 140, justify = "LEFT" },
	{ key = "zone",  label = "Zone",     x = 170, w = 92,  justify = "LEFT" },
	{ key = "level", label = "Lvl",      x = 262, w = 26,  justify = "CENTER", tip = "The level to farm the route at: the top of its zone's levels, so its monsters don't keep stopping you. Red: you're below the zone. Orange: below the recommended level." },
	{ key = "now",   label = "Now/h",    x = 292, w = 64,  justify = "RIGHT", tip = "Gold per hour at the price now (TSM DBMinBuyout, or Auctionator's last scan)." },
	{ key = "gen",   label = "Market/h", x = 360, w = 64,  justify = "RIGHT", tip = "Gold per hour at the market price (TSM DBMarket)." },
	{ key = "diff",  label = "Now vs",   x = 426, w = 42,  justify = "RIGHT", tip = "How far the price now is above (+) or below (-) the market price. Plus: a good time to farm and sell." },
	{ key = "herbs", label = "Herbs/h",  x = 470, w = 42,  justify = "RIGHT" },
	{ key = "loop",  label = "Lap",      x = 514, w = 36,  justify = "RIGHT", tip = "Minutes for one lap of the route." },
}
local ROW_H, LIST_W = 24, 556
local CARD_W = INNER_W - LIST_W - 22         -- the details card
local CARD_IN = CARD_W - 28                  -- inside its padding

local rows, list, details = {}, {}, nil

-- the dot in front of a route: filled with its colour when it's drawn on the map; click it to draw it
local function Dot(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(18, 18)
	local function circle(size, layer)
		local t = b:CreateTexture(nil, layer)
		t:SetSize(size, size)
		t:SetPoint("CENTER")
		t:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
		return t
	end
	b.ring = circle(14, "ARTWORK")
	b.fill = circle(9, "OVERLAY")
	function b:Paint(on, r, g, bl)
		if on then
			self.ring:SetVertexColor(r, g, bl, 1)
			self.fill:SetVertexColor(r, g, bl, 1)
		else
			self.ring:SetVertexColor(0.35, 0.35, 0.40, 1)
			self.fill:SetVertexColor(C.content[1], C.content[2], C.content[3], 1)
		end
	end
	W.Tip(b, "Draw on the map", "Click to draw this route on the world map and minimap, or take it off.")
	return b
end

local function RowFor(parent, i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, parent)
	r:SetSize(LIST_W, ROW_H)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	if i % 2 == 0 then
		local stripe = r:CreateTexture(nil, "BACKGROUND", nil, -1)
		stripe:SetAllPoints()
		stripe:SetColorTexture(1, 1, 1, 0.025)
	end
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetAllPoints()
	r.sel:SetColorTexture(A[1], A[2], A[3], 0.12)
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetPoint("TOPLEFT")
	r.bar:SetPoint("BOTTOMLEFT")
	r.bar:SetWidth(2)
	r.bar:SetColorTexture(A[1], A[2], A[3], 1)
	r.dot = Dot(r)
	r.dot:SetPoint("LEFT", 5, 0)
	r.dot:SetScript("OnClick", function() ns.SetShown(r.key, not ns.IsShown(r.key)) end)
	r.cols = {}
	for _, c in ipairs(COLS) do
		local t = W.Text(r, "GameFontHighlightSmall", nil, C.label)
		t:SetPoint("LEFT", c.x, 0)
		t:SetWidth(c.w)
		t:SetJustifyH(c.justify)
		t:SetWordWrap(false)
		r.cols[c.key] = t
	end
	r:SetScript("OnClick", function(self) selected = self.key Refresh() end)
	r:SetScript("OnDoubleClick", function(self) ns.SetShown(self.key, not ns.IsShown(self.key)) end)
	rows[i] = r
	return r
end

-- one herb on the route's card: a tick when it pays to pick it, a cross when you'd better ride past it;
-- click it to decide yourself (always, never, back to RouteInk's pick)
local MARK = {
	pick = "Interface\\RaidFrame\\ReadyCheck-Ready",
	skip = "Interface\\RaidFrame\\ReadyCheck-NotReady",
	none = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}

local function HerbRow(parent, above, gap)
	local hr = CreateFrame("Button", nil, parent)
	hr:SetHeight(18)
	hr:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, gap or 0)
	hr:SetPoint("RIGHT", parent, "RIGHT", -14, 0)
	local hl = hr:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.05)
	hr.mark = hr:CreateTexture(nil, "ARTWORK")
	hr.mark:SetSize(13, 13)
	hr.mark:SetPoint("LEFT", 1, 0)
	hr.value = W.Text(hr, "GameFontHighlightSmall", nil, C.label)
	hr.value:SetPoint("RIGHT", -2, 0)
	hr.value:SetJustifyH("RIGHT")
	hr.name = W.Text(hr, "GameFontHighlightSmall", nil, C.label)
	hr.name:SetPoint("LEFT", hr.mark, "RIGHT", 6, 0)
	hr.name:SetPoint("RIGHT", hr.value, "LEFT", -6, 0)
	hr.name:SetWordWrap(false)
	function hr:Set(row, x, ev)
		self.row, self.x = row, x
		local choice = ns.HerbChoice(row.id)
		local picked = x and x.pick and x.pick[row.id]
		local you = choice ~= nil and (GREY .. " · you|r") or ""
		if not row.ok then
			self.mark:SetTexture(MARK.none)
			self.mark:SetDesaturated(true)
			self.name:SetText(("%s%s %d|r"):format(GREY, row.name, row.n))
			self.value:SetText(GREY .. (row.rare and "rare" or ("skill " .. tostring(row.need))) .. "|r")
		else
			self.mark:SetTexture(picked and MARK.pick or MARK.skip)
			self.mark:SetDesaturated(false)
			self.name:SetText(("%s%s %d|r%s"):format(picked and "" or GREY, row.name, row.n, you))
			self.value:SetText(row.now and ((picked and "" or GREY) .. ns.Money(row.now, true) .. "|r") or (GREY .. "no price|r"))
		end
	end
	hr:SetScript("OnClick", function(self)
		local row = self.row
		if not row or not row.ok then return end
		local c = ns.HerbChoice(row.id)
		if c == nil then c = not (self.x and self.x.pick[row.id]) elseif c then c = false else c = nil end
		ns.SetHerbChoice(row.id, c)
		if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
	end)
	hr:SetScript("OnEnter", function(self)
		local row, x = self.row, self.x
		if not row then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(row.name, 1, 1, 1)
		if not row.ok then
			GameTooltip:AddLine(row.rare and "Rare: not counted in the numbers." or ("Needs Herbalism %s."):format(tostring(row.need)), 1, 0.4, 0.35, true)
		else
			local per = x and x.perHour and x.perHour[row.id]
			if row.now then
				GameTooltip:AddDoubleLine("Price now", ns.Money(row.now), 0.7, 0.7, 0.75, 1, 1, 1)
				GameTooltip:AddDoubleLine("Market price", ns.Money(row.gen or row.now), 0.7, 0.7, 0.75, 1, 1, 1)
			end
			if per and x then
				GameTooltip:AddDoubleLine("Earns while you pick it", ns.Money(per, true) .. "/h", 0.7, 0.7, 0.75, 1, 1, 1)
				GameTooltip:AddDoubleLine("The route, on average", ns.Money(x.now, true) .. "/h", 0.7, 0.7, 0.75, 1, 1, 1)
			end
			local c = ns.HerbChoice(row.id)
			local picked = x and x.pick and x.pick[row.id]
			local why
			if c == true then why = "You pick it always."
			elseif c == false then why = "You ride past it always."
			elseif not row.now then why = "No price, so it's picked."
			elseif picked then why = "Pick it: it earns more than the route does on average, so it lifts the gold per hour."
			else why = "Ride past it: stopping for it earns less than the route does on average, so it lowers the gold per hour." end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(why, picked and 0.4 or 1, picked and 0.85 or 0.42, picked and 0.45 or 0.36, true)
			GameTooltip:AddLine("Click: " .. (c == nil and "decide yourself" or c and "ride past it always" or "let RouteInk decide again")
				.. ". Counts on every route.", 0.5, 0.5, 0.55, true)
		end
		GameTooltip:Show()
	end)
	hr:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return hr
end

local function UpdateDetails()
	local d = details
	local ev = selected and ns.Evaluate(selected)
	if not ev then
		selected = nil
		d.empty:Show()
		d.body:Hide()
		return
	end
	d.empty:Hide()
	d.body:Show()
	local e = ns.Est()
	local speed = ns.Speed(e.speed)
	d.title:SetText(ev.key)
	local lvl = ""
	if ev.level then
		lvl = ("  ·  %slevel %d|r%s"):format(ns.LevelColor(ev.level, ev.levelLo), ev.level,
			ev.levelLo < ev.level and (" (zone %d-%d)"):format(ev.levelLo, ev.levelHi) or "")
	end
	d.zone:SetText(ev.zone .. lvl .. (ev.route.edited and ("  ·  your copy of " .. (ev.route.from or "a route")) or ev.custom and "  ·  imported" or ""))
	local x = ev.speed and ev.speed[e.speed]
	if x and ev.n and ev.n > 0 then
		local up = x.now >= x.gen
		d.tNow.value:SetText((up and GOOD or BAD) .. ns.Money(x.now, true) .. "|r")
		d.tGen.value:SetText(HEX_A .. ns.Money(x.gen, true) .. "|r")
	else
		d.tNow.value:SetText(GREY .. "-|r")
		d.tGen.value:SetText(GREY .. "-|r")
	end
	d.tLap.value:SetText(x and ("%d min"):format(x.loop / 60 + 0.5) or "-")
	local out, foot = {}, {}
	if not ev.stats then
		out[1] = "No spawn-point numbers for this route, so no gold per hour."
		out[2] = GREY .. "Built-in routes get them from tools\\route-stats.ps1; an exported route carries them along.|r"
	else
		out[#out + 1] = ("%s  ·  %d herbs/h  ·  %d nodes/h"):format(speed.label, x.herbs + 0.5, x.nodes + 0.5)
		local p = Pct(x.now, x.gen)
		if p ~= "" then out[#out + 1] = ("Price now vs market: %s%s|r"):format(x.now >= x.gen and GOOD or BAD, p) end
		out[#out + 1] = ("%sPick %d of %d spawn points|r%s"):format(HEX_A, x.picked or 0, ev.spots or 0,
			ev.skill and (GREY .. ("  ·  skill %d"):format(ev.skill) .. "|r") or "")
		foot[#foot + 1] = ("%d yards, %d waypoints, %s"):format(ev.stats.yd or 0, #(ev.route.pins or {}), ev.route.closed and "a loop" or "one way")
		if ev.stats.guess then
			foot[#foot + 1] = GREY .. "Spawn points: a guess from the route it came from (GatherMate2 wasn't there to count them).|r"
		elseif ev.stats.from then
			foot[#foot + 1] = GREY .. ("Spawn points counted in %s."):format(ev.stats.from) .. "|r"
		end
		if ev.measured then
			local m = ev.measured
			foot[#foot + 1] = ("%sMeasured|r %d runs, %d min: %d herbs/h, %s/h market"):format(GOOD, m.count, m.secs / 60 + 0.5,
				m.herbs + 0.5, ns.Money(m.gen, true))
			foot[#foot + 1] = ("   fits %d%% active spawn points (the guess is %d%%)"):format((ev.fit or 0) * 100 + 0.5, e.active * 100 + 0.5)
		end
	end
	d.text:SetText(table.concat(out, "\n"))
	-- the herbs: which to pick (a tick) and which to ride past (a cross); click one to decide yourself
	local list = ev.rows or {}
	for i = 1, #d.herbs do
		local hr, row = d.herbs[i], list[i]
		if row then hr:Set(row, x, ev) hr:Show() else hr:Hide() end
	end
	d.more:SetText(#list > #d.herbs and (GREY .. ("and %d more herbs|r"):format(#list - #d.herbs)) or "")
	d.foot:SetText(table.concat(foot, "\n"))
	local shown = ns.IsShown(ev.key)
	d.show:SetText(shown and "Take off the map" or "Draw on the map")
	d.show:SetStyle(shown and "secondary" or "primary")
	local run = ns.CurrentRun()
	d.measure:SetText(run and run.key == ev.key and "Stop measuring" or "Measure a lap")
	d.tomtom:SetEnabled(ns.HasTomTom() and #(ev.route.pins or {}) > 0)
	local editing = ns.EditingKey() == ev.key
	d.editBar:SetShown(editing)
	if editing then
		local st = ns.EditState()
		d.editBar.text:SetText(("Editing on the map  ·  %d points%s"):format(#st.pts, st.dirty and (GREY .. "  ·  changed|r") or ""))
		d.editBar.save:SetText(ns.EditName(ev.key) == ev.key and "Save" or "Save copy")
	end
	for _, f in ipairs(d.colourRow) do f:SetShown(not editing) end
	d.edit:SetShown(not editing)
	d.delete:SetShown(ev.custom and not editing)
	d.swatch:Refresh()
end

Refresh = function()
	if not frame or not pages[1]:IsShown() then return end
	local ui = UIDB()
	local here = ui.zoneOnly and ns.PlayerPos() or nil
	list = ns.Rank(ui.sort == "diff" and "now" or ui.sort, ui.desc, { search = ui.search, mapID = here, hideEmpty = ui.hideEmpty })
	if ui.sort == "diff" then
		local function d(ev) return ev.x.gen > 0 and (ev.x.now - ev.x.gen) / ev.x.gen or -math.huge end
		table.sort(list, function(a, b)
			local da, db = d(a), d(b)
			if da == db then return a.key < b.key end
			if ui.desc then return da > db else return da < db end
		end)
	end
	local page = pages[1]
	for i, ev in ipairs(list) do
		local r = RowFor(page.scroll.child, i)
		r.key = ev.key
		r.dot:Paint(ns.IsShown(ev.key), ns.RouteColor(ev.key))
		r.sel:SetShown(ev.key == selected)
		r.bar:SetShown(ev.key == selected)
		local x = ev.x
		r.cols.name:SetText(ev.custom and (ev.key .. GREY .. " *|r") or ev.key)
		r.cols.zone:SetText(GREY .. ev.zone .. "|r")
		r.cols.level:SetText(ev.level and (ns.LevelColor(ev.level, ev.levelLo) .. ev.level .. "|r") or "")
		if ev.hasNumbers and ev.n and ev.n > 0 then
			local up = x.now >= x.gen
			r.cols.now:SetText((up and GOOD or BAD) .. ns.Money(x.now, true) .. "|r")
			r.cols.gen:SetText(HEX_A .. ns.Money(x.gen, true) .. "|r")
			r.cols.diff:SetText((up and GOOD or BAD) .. Pct(x.now, x.gen) .. "|r")
			r.cols.herbs:SetText(("%d"):format(x.herbs + 0.5))
			r.cols.loop:SetText(("%dm"):format(x.loop / 60 + 0.5))
		else
			r.cols.now:SetText(GREY .. (ev.hasNumbers and "-" or "no data") .. "|r")
			r.cols.gen:SetText("") r.cols.diff:SetText("") r.cols.herbs:SetText("")
			r.cols.loop:SetText(ev.hasNumbers and ("%dm"):format(x.loop / 60 + 0.5) or "")
		end
		r:Show()
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	page.scroll.child:SetHeight(math.max(1, #list * ROW_H))
	for _, h in ipairs(page.headers) do
		local on = ui.sort == h.col.key
		h.text:SetText(h.col.label .. (on and (ui.desc and "  v" or "  ^") or ""))
		local c = on and A or C.desc
		h.text:SetTextColor(c[1], c[2], c[3])
	end
	page.count:SetText(("%d routes"):format(#list))
	page.speed:Refresh() page.zone:Refresh() page.empty:Refresh()
	UpdateDetails()
	frame.UpdateStatus()
end

function ns.RefreshWindow()
	if not frame or not frame:IsShown() then return end
	Refresh()
	ns.RefreshMeasure()
	frame.UpdateStatus()
end

local function BuildRoutes(page)
	local ui = UIDB()
	-- the bar on top: search, speed, filters
	local search = W.Input(page, 220, "Search route, zone or herb")
	search:SetPoint("TOPLEFT", 0, 0)
	search:SetText(ui.search or "")
	search:HookScript("OnTextChanged", function(self) UIDB().search = self:GetText() or "" Refresh() end)
	local speeds = {}
	for _, s in ipairs(ns.SPEEDS) do speeds[#speeds + 1] = { s.key, s.label } end
	page.speed = W.Segmented(page, speeds, function() return ns.Est().speed end,
		function(v) ns.Est().speed = v ns.Fire("EST_CHANGED") end, 270)
	page.speed:SetPoint("LEFT", search, "RIGHT", 14, 0)
	page.zone = W.Chip(page, "This zone", 90, function() return UIDB().zoneOnly end,
		function(v) UIDB().zoneOnly = v Refresh() end, "Only routes in the zone you're in.")
	page.zone:SetPoint("LEFT", page.speed, "RIGHT", 14, 0)
	page.empty = W.Chip(page, "Pickable", 90, function() return UIDB().hideEmpty end,
		function(v) UIDB().hideEmpty = v Refresh() end, "Only routes with herbs your Herbalism skill can pick.")
	page.empty:SetPoint("LEFT", page.zone, "RIGHT", 6, 0)
	-- column headers
	page.headers = {}
	for _, c in ipairs(COLS) do
		local h = CreateFrame("Button", nil, page)
		h:SetSize(c.w, 18)
		h:SetPoint("TOPLEFT", c.x, -38)
		h.text = W.Text(h, "GameFontHighlightSmall", c.label, C.desc)
		h.text:SetAllPoints()
		h.text:SetJustifyH(c.justify)
		h.col = c
		h:SetScript("OnClick", function()
			local u = UIDB()
			if u.sort == c.key then u.desc = not u.desc
			else u.sort = c.key; u.desc = not (c.key == "name" or c.key == "zone" or c.key == "loop" or c.key == "level") end
			Refresh()
		end)
		W.Tip(h, c.label, (c.tip and (c.tip .. "\n\n") or "") .. "Click to sort.")
		page.headers[#page.headers + 1] = h
	end
	local line = W.Divider(page)
	line:SetPoint("TOPLEFT", 0, -58)
	line:SetWidth(LIST_W)
	-- the list
	local scroll = W.Scroll(page, LIST_W, HEIGHT - 43 - 2 * PAD - 62 - 22)
	scroll:SetPoint("TOPLEFT", 0, -62)
	page.scroll = scroll
	page.count = W.Text(page, "GameFontHighlightSmall", nil, C.muted)
	page.count:SetPoint("BOTTOMLEFT", 0, 0)
	local hint = W.Text(page, "GameFontHighlightSmall", "Click a route's dot to draw it on your map.", C.muted)
	hint:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LIST_W, 0)
	hint:SetJustifyH("RIGHT")

	-- the details card
	local d = W.Card(page)
	d:SetPoint("TOPLEFT", LIST_W + 22, -38)
	d:SetPoint("BOTTOMRIGHT", 0, 0)
	details = d
	d.empty = W.Text(d, "GameFontHighlight", "Pick a route in the list to see its numbers.\n\nClick its dot to draw it on your map.", C.desc)
	d.empty:SetPoint("TOPLEFT", 16, -20)
	d.empty:SetPoint("RIGHT", -16, 0)
	local b = CreateFrame("Frame", nil, d)
	b:SetAllPoints()
	d.body = b
	d.title = W.Text(b, "GameFontNormalLarge", nil, C.head)
	d.title:SetPoint("TOPLEFT", 14, -12)
	d.title:SetPoint("RIGHT", -14, 0)
	d.title:SetWordWrap(false)
	d.zone = W.Text(b, "GameFontHighlightSmall", nil, C.desc)
	d.zone:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -3)
	local tw = math.floor((CARD_IN - 12) / 3)
	d.tNow = Tile(b, "Now/h", tw)
	d.tNow:SetPoint("TOPLEFT", 14, -54)
	d.tGen = Tile(b, "Market/h", tw)
	d.tGen:SetPoint("LEFT", d.tNow, "RIGHT", 6, 0)
	d.tLap = Tile(b, "Lap", tw)
	d.tLap:SetPoint("LEFT", d.tGen, "RIGHT", 6, 0)
	d.text = W.Text(b, "GameFontHighlightSmall", nil, C.label)
	d.text:SetPoint("TOPLEFT", d.tNow, "BOTTOMLEFT", 0, -10)
	d.text:SetPoint("RIGHT", -14, 0)
	d.text:SetJustifyV("TOP")
	d.text:SetSpacing(3)
	d.herbs = {}
	for i = 1, 6 do d.herbs[i] = HerbRow(b, i == 1 and d.text or d.herbs[i - 1], i == 1 and -8 or 0) end
	d.more = W.Text(b, "GameFontHighlightSmall", nil, C.muted)
	d.more:SetPoint("TOPLEFT", d.herbs[#d.herbs], "BOTTOMLEFT", 20, -2)
	d.foot = W.Text(b, "GameFontHighlightSmall", nil, C.desc)
	d.foot:SetPoint("TOPLEFT", d.herbs[#d.herbs], "BOTTOMLEFT", 0, -18)
	d.foot:SetPoint("RIGHT", -14, 0)
	d.foot:SetJustifyV("TOP")
	d.foot:SetSpacing(3)
	local half = math.floor((CARD_IN - 6) / 2)
	d.show = W.Button(b, "Draw on the map", CARD_IN, function() ns.SetShown(selected, not ns.IsShown(selected)) end, nil, "primary")
	d.show:SetHeight(28)
	d.open = W.Button(b, "Open map", half, function() ns.OpenMapAt(selected) end, "Open the world map on the route's zone.")
	d.measure = W.Button(b, "Measure a lap", half, function()
		local run = ns.CurrentRun()
		if run and run.key == selected then ns.StopRun() else
			if run then ns.StopRun() end
			ns.StartRun(selected)
		end
	end, "Time a real lap: herbs, nodes and gold per hour.")
	d.export = W.Button(b, "Export", half, function() ns.ShowExport({ selected }) end, "The route as text, to share or keep.")
	d.tomtom = W.Button(b, "To TomTom", half, function() ns.SendToTomTom(selected) end, "The route's waypoints as TomTom waypoints, for its arrow.")
	local colourLabel = W.Text(b, "GameFontHighlightSmall", "Colour", C.desc)
	d.swatch = W.Swatch(b, function() return ns.RouteColor(selected) end, function(r, g, bl, a)
		ns.DB().colors[selected] = { r, g, bl, a }
		ns.Fire("SHOWN_CHANGED", selected, ns.IsShown(selected))
	end)
	local default = W.Button(b, "Default", 64, function()
		ns.DB().colors[selected] = nil
		ns.Fire("SHOWN_CHANGED", selected, ns.IsShown(selected))
	end, "Back to the route's own colour.")
	default:SetHeight(22)
	d.delete = W.Button(b, "Delete", 70, function()
		local key = selected
		W.Confirm(("Delete the imported route '%s'? This can't be undone."):format(key), function() ns.DeleteRoute(key) end)
	end, nil, "danger")
	d.delete:SetHeight(22)
	d.edit = W.Button(b, "Edit route", 80, function()
		local key, now = selected, ns.EditingKey()
		local st = ns.EditState()
		if now and now ~= key and st and st.dirty then
			W.Confirm(("Drop your changes to '%s' and edit '%s'?"):format(now, key), function() ns.EditRoute(key) end)
		else
			ns.EditRoute(key)
		end
	end, "Move, add and delete the route's points on the world map. Saving keeps it as your own copy, '<route> (mine)'.")
	d.edit:SetHeight(22)
	-- while the route is edited: a little bar instead of the colour row
	local eb = CreateFrame("Frame", nil, b, "BackdropTemplate")
	W.Skin(eb, C.control)
	eb:SetHeight(28)
	local edge = eb:CreateTexture(nil, "ARTWORK")
	edge:SetPoint("TOPLEFT", 1, -1)
	edge:SetPoint("BOTTOMLEFT", 1, 1)
	edge:SetWidth(3)
	edge:SetColorTexture(A[1], A[2], A[3], 1)
	eb.text = W.Text(eb, "GameFontHighlightSmall", nil, C.label)
	eb.text:SetPoint("LEFT", 12, 0)
	eb.save = W.Button(eb, "Save copy", 72, function() ns.EditSave() end,
		"Keeps the line as your own route, '<route> (mine)'. The built-in route stays as it is.", "primary")
	eb.save:SetHeight(20)
	eb.save:SetPoint("RIGHT", -4, 0)
	eb.cancel = W.Button(eb, "Cancel", 56, function() ns.EditCancel() end, "Stop editing and drop the changes.")
	eb.cancel:SetHeight(20)
	eb.cancel:SetPoint("RIGHT", eb.save, "LEFT", -4, 0)
	eb.text:SetPoint("RIGHT", eb.cancel, "LEFT", -6, 0)
	eb.text:SetWordWrap(false)
	eb:Hide()
	d.editBar = eb
	d.colourRow = { colourLabel, d.swatch, default }
	-- from the bottom up
	d.tomtom:SetPoint("BOTTOMRIGHT", -14, 14)
	d.export:SetPoint("RIGHT", d.tomtom, "LEFT", -6, 0)
	d.measure:SetPoint("BOTTOMRIGHT", d.tomtom, "TOPRIGHT", 0, 6)
	d.open:SetPoint("RIGHT", d.measure, "LEFT", -6, 0)
	d.show:SetPoint("BOTTOMRIGHT", d.measure, "TOPRIGHT", 0, 8)
	colourLabel:SetPoint("BOTTOMLEFT", d.show, "TOPLEFT", 0, 14)
	d.swatch:SetPoint("LEFT", colourLabel, "RIGHT", 8, 0)
	default:SetPoint("LEFT", d.swatch, "RIGHT", 8, 0)
	d.edit:SetPoint("BOTTOMRIGHT", d.show, "TOPRIGHT", 0, 10)
	d.delete:SetPoint("RIGHT", d.edit, "LEFT", -6, 0)
	eb:SetPoint("BOTTOMLEFT", d.show, "TOPLEFT", 0, 7)
	eb:SetPoint("BOTTOMRIGHT", d.show, "TOPRIGHT", 0, 7)
	page:SetScript("OnShow", Refresh)
end

--------------------------------------------------------------------------------
-- Measure page
--------------------------------------------------------------------------------

function ns.RefreshMeasure()
	local page = pages[2]
	if not page or not page:IsShown() then return end
	local run = ns.CurrentRun()
	local key = run and run.key or selected
	page.route:SetText(key and (HEX_A .. key .. "|r") or (GREY .. "No route picked: Start uses a route drawn in your zone.|r"))
	page.toggle:SetText(run and "Stop" or "Start")
	page.toggle:SetStyle(run and "danger" or "primary")
	page.session:SetText(run and ns.RunLine(run) or (GREY .. "Start, ride the route, then stop. Runs under a minute aren't saved.|r"))
	page.hud:Refresh()
	local out, names = {}, {}
	for k in pairs(ns.DB().runs) do names[#names + 1] = k end
	table.sort(names)
	for _, k in ipairs(names) do
		local ev = ns.Evaluate(k)
		local m = ev and ev.measured
		if m then
			out[#out + 1] = ("%s%s|r   %s%d runs, %d min|r"):format(HEX_A, k, GREY, m.count, m.secs / 60 + 0.5)
			out[#out + 1] = ("   %d herbs/h, %d nodes/h, %s/h now, %s/h market, fits %d%% active"):format(m.herbs + 0.5, m.nodes + 0.5,
				ns.Money(m.now, true), ns.Money(m.gen, true), (ev.fit or 0) * 100 + 0.5)
		end
	end
	page.runs:SetText(#out > 0 and table.concat(out, "\n") or (GREY .. "No runs measured yet.|r"))
	local rowsR, total = ns.RespawnTable(page.filter:GetText())
	out = {}
	local zone
	for _, r in ipairs(rowsR) do
		if r.zone ~= zone then out[#out + 1] = HEX_A .. r.zone .. "|r" zone = r.zone end
		out[#out + 1] = ("   %s: %d times, fastest %.1f min, median %.1f min"):format(r.herb, r.count, r.fastest / 60, r.median / 60)
	end
	if #out == 0 then out[1] = GREY .. "None yet. Ride the same route at least twice; the more laps, the better.|r" end
	out[#out + 1] = " "
	out[#out + 1] = GREY .. ("%d picks logged. Times are upper limits: the herb may have been back sooner."):format(total) .. "|r"
	page.respawn:SetText(table.concat(out, "\n"))
end

local function BuildMeasure(page)
	local top = W.Card(page, "Measure a lap")
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetHeight(96)
	page.route = W.Text(top, "GameFontHighlight")
	page.route:SetPoint("LEFT", top.title, "RIGHT", 12, 0)
	page.toggle = W.Button(top, "Start", 110, function()
		if ns.CurrentRun() then ns.StopRun() else ns.StartRun(selected) end
	end, nil, "primary")
	page.toggle:SetHeight(28)
	page.toggle:SetPoint("TOPRIGHT", -14, -12)
	page.session = W.Text(top, "GameFontHighlightSmall", nil, C.label)
	page.session:SetPoint("TOPLEFT", 14, -44)
	page.session:SetPoint("RIGHT", -14, 0)
	page.hud = W.Chip(top, "Run window", 110, function() return ns.DB().hud end,
		function(v) ns.DB().hud = v ns.UpdateRunWindow() end, "A small live window while you measure a lap.")
	page.hud:SetPoint("BOTTOMRIGHT", -14, 12)
	local half = math.floor((INNER_W - 12) / 2)
	local cardH = HEIGHT - 43 - 2 * PAD - 96 - 12
	local runs = W.Card(page, "Measured runs")
	runs:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -12)
	runs:SetSize(half, cardH)
	page.runs = W.TextArea(runs, half - 40, cardH - 42 - 50)
	page.runs:SetPoint("TOPLEFT", 14, -42)
	local r1 = W.Button(runs, "Reset runs", 110, function()
		W.Confirm("Delete all measured runs? This can't be undone.", function() wipe(ns.DB().runs) ns.RefreshWindow() end)
	end, nil, "danger")
	r1:SetPoint("BOTTOMLEFT", 14, 14)
	local resp = W.Card(page, "Respawn", "The same spot picked again, by zone and herb.")
	resp:SetPoint("TOPLEFT", runs, "TOPRIGHT", 12, 0)
	resp:SetSize(half, cardH)
	page.filter = W.Input(resp, 150, "Zone or herb")
	page.filter:SetPoint("TOPRIGHT", -14, -10)
	page.filter:HookScript("OnTextChanged", function() ns.RefreshMeasure() end)
	page.respawn = W.TextArea(resp, half - 40, cardH - 56 - 50)
	page.respawn:SetPoint("TOPLEFT", 14, -56)
	local r2 = W.Button(resp, "Reset respawn log", 140, function()
		W.Confirm("Delete the respawn log (every herb picked)? This can't be undone.", function() wipe(ns.DB().picks) ns.RefreshMeasure() end)
	end, nil, "danger")
	r2:SetPoint("BOTTOMLEFT", 14, 14)
	page:SetScript("OnShow", ns.RefreshMeasure)
	local acc = 0
	page:SetScript("OnUpdate", function(_, e)
		acc = acc + e
		if acc < 1 then return end
		acc = 0
		local run = ns.CurrentRun()
		if run then page.session:SetText(ns.RunLine(run)) end
	end)
end

--------------------------------------------------------------------------------
-- Import / Export page
--------------------------------------------------------------------------------

local function BuildShare(page)
	local card = W.Card(page, "Import / Export",
		"Paste one or more routes (RINK1:...) and press Import. To share a route: export it, then Ctrl+C.")
	card:SetAllPoints()
	local area = W.EditArea(card, INNER_W - 28, HEIGHT - 43 - 2 * PAD - 150)
	area:SetPoint("TOPLEFT", 14, -58)
	local edit = area.edit
	page.status = W.Text(card, "GameFontHighlightSmall", nil, C.label)
	page.status:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, -10)
	page.status:SetPoint("RIGHT", -14, 0)
	local function status(s) page.status:SetText(s) end
	local import = W.Button(card, "Import", 110, function()
		local names, problems = ns.Import(edit:GetText())
		if #names == 0 and #problems == 0 then status(BAD .. "No RINK1: route in the text.|r") return end
		local s = #names > 0 and (GOOD .. ("Imported %d: %s.|r"):format(#names, table.concat(names, ", "))) or ""
		if #problems > 0 then s = s .. " " .. BAD .. ("%d not imported: %s.|r"):format(#problems, table.concat(problems, "; ")) end
		status(s)
		if #names > 0 then selected = names[1] end
	end, nil, "primary")
	import:SetHeight(28)
	import:SetPoint("BOTTOMLEFT", 14, 14)
	local function export(keys, none)
		table.sort(keys)
		if #keys == 0 then status(BAD .. none .. "|r") return end
		ns.ShowExport(keys)
	end
	local exSel = W.Button(card, "Export picked", 120, function() export({ selected }, "Pick a route on the Routes page first.") end)
	exSel:SetPoint("LEFT", import, "RIGHT", 12, 0)
	local exDrawn = W.Button(card, "Export drawn", 120, function()
		local keys = {}
		for k in pairs(ns.DB().shown) do keys[#keys + 1] = k end
		export(keys, "No routes drawn.")
	end)
	exDrawn:SetPoint("LEFT", exSel, "RIGHT", 6, 0)
	local exMine = W.Button(card, "Export imported", 130, function()
		local keys = {}
		for k in pairs(ns.DB().custom) do keys[#keys + 1] = k end
		export(keys, "No imported routes.")
	end)
	exMine:SetPoint("LEFT", exDrawn, "RIGHT", 6, 0)
	local clear = W.Button(card, "Clear", 80, function() edit:SetText("") status("") edit:SetFocus() end)
	clear:SetPoint("BOTTOMRIGHT", -14, 14)
	page.SetExport = function(text, n)
		edit:SetText(text)
		edit:SetFocus()
		edit:HighlightText()
		status(("%d route%s as text (%d characters). Ctrl+C copies it."):format(n, n == 1 and "" or "s", #text))
	end
end

--------------------------------------------------------------------------------
-- The window: title bar, the menu down the left, the page
--------------------------------------------------------------------------------

local NAV = {
	{ "Routes", "Interface\\Icons\\INV_Misc_Map_01" },
	{ "Measure", "Interface\\Icons\\INV_Misc_PocketWatch_01" },
	{ "Import / Export", "Interface\\Icons\\INV_Letter_15" },
	{ "Settings", "Interface\\Icons\\INV_Misc_Gear_01" },
}

local function ShowPage(i)
	for k, p in ipairs(pages) do p:SetShown(k == i) end
	for k, n in ipairs(navs) do n:Paint(k == i) end
	UIDB().tab = i
end

local function NavButton(parent, i, label, icon)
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
	b:SetScript("OnClick", function() ShowPage(i) end)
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
		UIDB().point = { p, rp, x, y }
	end)
	local pt = UIDB().point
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
	for i, n in ipairs(NAV) do navs[i] = NavButton(nav, i, n[1], n[2]) end
	local status = W.Text(nav, "GameFontHighlightSmall", nil, C.muted)
	status:SetPoint("BOTTOMLEFT", 14, 12)
	status:SetPoint("RIGHT", -10, 0)
	status:SetSpacing(3)
	frame.farm = W.Chip(nav, "Farm mode", NAV_W - 28, ns.IsFarming, ns.FarmMode,
		"The minimap, big and see-through in the middle of the screen, with the routes on it. Also /ri farm or a key.")
	frame.farm:SetPoint("BOTTOMLEFT", 14, 64)
	frame.farm:Refresh()
	ns.On("FARM_CHANGED", function() frame.farm:Refresh() end)
	function frame.UpdateStatus()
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
	for i = 1, #NAV do
		local p = CreateFrame("Frame", nil, content)
		p:SetPoint("TOPLEFT", PAD, -PAD)
		p:SetPoint("BOTTOMRIGHT", -PAD, PAD)
		p:Hide()
		pages[i] = p
	end
	BuildRoutes(pages[1])
	BuildMeasure(pages[2])
	BuildShare(pages[3])
	ns.SettingsColumn(pages[4])
	frame:SetScript("OnShow", function() frame.UpdateStatus() end)
end

function ns.ToggleWindow(page)
	Create()
	if frame:IsShown() and not page then frame:Hide() return end
	frame:Show()
	ShowPage(page or UIDB().tab or 1)
end

function ns.OpenWindow(page, key)
	Create()
	if key then selected = ns.Find(key) or selected end
	frame:Show()
	ShowPage(page or 1)
	Refresh()
end

-- routes as text on the Import / Export page
function ns.ShowExport(keys)
	local out = {}
	for _, k in ipairs(keys) do
		local s = ns.Export(k)
		if s then out[#out + 1] = s end
	end
	ns.OpenWindow(3)
	pages[3].SetExport(table.concat(out, "\n"), #out)
end

function ns.SelectedRoute() return selected end

--------------------------------------------------------------------------------
-- The run window: a small live panel while you measure a lap
--------------------------------------------------------------------------------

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
	local open = W.Button(hud, "RouteInk", 90, function() ns.OpenWindow(2) end)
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

ns.On("RUN_CHANGED", function() ns.UpdateRunWindow() ns.RefreshWindow() end)
ns.On("ROUTES_CHANGED", function() ns.RefreshWindow() end)
ns.On("SHOWN_CHANGED", function() ns.RefreshWindow() end)
ns.On("EDIT_CHANGED", function() ns.RefreshWindow() end)
ns.On("EDIT_SAVED", function(key) selected = key ns.RefreshWindow() end)
ns.On("EST_CHANGED", function() ns.RefreshWindow() end)
ns.On("SKILL_LINES_CHANGED", function() ns.RefreshWindow() end)
ns.On("PLAYER_LEVEL_UP", function() C_Timer.After(0, ns.RefreshWindow) end)
ns.On("ZONE_CHANGED_NEW_AREA", function() if UIDB().zoneOnly then ns.RefreshWindow() end end)

-- the addon menu by the minimap (## AddonCompartmentFunc in the toc)
function RouteInk_OnAddonCompartmentClick() ns.ToggleWindow() end
