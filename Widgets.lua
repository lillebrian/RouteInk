-- RouteInk: the look (dark flat panels, 1-pixel edges, one accent colour) and the controls built in it
--   every control has :Refresh(), which reads its value from the settings again
--   the accent is blue (green and red mean a price up or down); change ns.ACCENT to recolour everything

local _, ns = ...
local W = {}
ns.W = W

local A = { 0.30, 0.66, 1.00 }            -- accent: blue, so it is never read as the green of a price going up
ns.ACCENT = A
local C = {
	frame   = { 0.09, 0.09, 0.12, 0.97 },
	nav     = { 0.07, 0.07, 0.09, 0.98 },
	content = { 0.11, 0.11, 0.14, 0.97 },
	card    = { 0.15, 0.15, 0.19, 1 },
	control = { 0.08, 0.08, 0.10, 1 },
	hover   = { 0.13, 0.13, 0.16, 1 },
	border  = { 0.24, 0.24, 0.29, 0.7 },
	head    = { 0.95, 0.95, 0.95 },
	label   = { 0.86, 0.86, 0.88 },
	desc    = { 0.52, 0.52, 0.57 },
	muted   = { 0.38, 0.38, 0.42 },
	good    = { 0.40, 0.85, 0.45 },
	bad     = { 1.00, 0.42, 0.36 },
	gold    = { 1.00, 0.82, 0.25 },
}
ns.COLORS = C
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROUND = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
W.BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }

function W.Hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end

-- a backdrop on any frame made with "BackdropTemplate"
function W.Skin(f, bg, border)
	if not f.SetBackdrop then return f end
	f:SetBackdrop(W.BACKDROP)
	bg, border = bg or C.content, border or C.border
	f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
	f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
	return f
end

function W.Text(parent, font, text, color)
	local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	t:SetJustifyH("LEFT")
	if text then t:SetText(text) end
	if color then t:SetTextColor(color[1], color[2], color[3]) end
	return t
end

function W.Tip(frame, title, text)
	if not text then return end
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title or "", 1, 1, 1)
		GameTooltip:AddLine(text, C.desc[1] + 0.2, C.desc[2] + 0.2, C.desc[3] + 0.2, true)
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- a soft shadow around a window
function W.Shadow(frame, size)
	size = size or 8
	for i = 1, 3 do
		local a, o = 0.22 * (1 - (i - 1) / 3), math.floor(size * i / 3)
		local function edge(p1, p2, w, h, x1, y1, x2, y2)
			local t = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
			t:SetColorTexture(0, 0, 0, a)
			t:SetPoint(p1, frame, p1, x1, y1)
			t:SetPoint(p2, frame, p2, x2, y2)
			if w then t:SetWidth(w) else t:SetHeight(h) end
		end
		edge("TOPLEFT", "TOPRIGHT", nil, o, -o, o, o, o)
		edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, o, -o, -o, o, -o)
		edge("TOPLEFT", "BOTTOMLEFT", o, nil, -o, 0, -o, 0)
		edge("TOPRIGHT", "BOTTOMRIGHT", o, nil, o, 0, o, 0)
	end
end

-- a card: a lighter panel that groups controls, with a heading
function W.Card(parent, title, desc)
	local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	W.Skin(card, C.card, C.border)
	if title then
		card.title = W.Text(card, "GameFontNormalLarge", title, C.head)
		card.title:SetPoint("TOPLEFT", 14, -12)
	end
	if desc then
		card.desc = W.Text(card, "GameFontHighlightSmall", desc, C.desc)
		card.desc:SetPoint("TOPLEFT", 14, -34)
		card.desc:SetPoint("RIGHT", -14, 0)
	end
	return card
end

-- a flat close button: a thin X that turns white on a red square under the mouse
function W.Close(parent, onClick, size)
	size = size or 22
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.80, 0.22, 0.22, 0)
	local lines, d = {}, math.floor(size * 0.22)
	for i, s in ipairs({ { -d, d, d, -d }, { -d, -d, d, d } }) do
		local l = b:CreateLine(nil, "ARTWORK")
		l:SetThickness(1.5)
		l:SetStartPoint("CENTER", b, s[1], s[2])
		l:SetEndPoint("CENTER", b, s[3], s[4])
		l:SetColorTexture(C.desc[1], C.desc[2], C.desc[3], 1)
		lines[i] = l
	end
	b:SetScript("OnEnter", function()
		bg:SetColorTexture(0.80, 0.22, 0.22, 0.9)
		for _, l in ipairs(lines) do l:SetColorTexture(1, 1, 1, 1) end
	end)
	b:SetScript("OnLeave", function()
		bg:SetColorTexture(0.80, 0.22, 0.22, 0)
		for _, l in ipairs(lines) do l:SetColorTexture(C.desc[1], C.desc[2], C.desc[3], 1) end
	end)
	b:SetScript("OnClick", onClick)
	return b
end

--------------------------------------------------------------------------------
-- Buttons: "primary" (accent), "secondary" (grey), "danger" (red), "chip" (a toggle: accent when on)
--------------------------------------------------------------------------------

local STYLES = {
	primary   = { bg = { A[1] * 0.16, A[2] * 0.16, A[3] * 0.16, 1 }, edge = { A[1], A[2], A[3], 0.45 }, text = { A[1], A[2], A[3] },
	              hbg = { A[1] * 0.24, A[2] * 0.24, A[3] * 0.24, 1 }, hedge = { A[1], A[2], A[3], 0.75 }, htext = { 1, 1, 1 } },
	secondary = { bg = { 0.14, 0.14, 0.17, 1 }, edge = { 0.26, 0.26, 0.31, 0.6 }, text = C.label,
	              hbg = { 0.18, 0.18, 0.22, 1 }, hedge = { 0.34, 0.34, 0.40, 0.8 }, htext = A },
	danger    = { bg = { 0.18, 0.06, 0.06, 1 }, edge = { 0.55, 0.16, 0.16, 0.5 }, text = { 0.92, 0.42, 0.42 },
	              hbg = { 0.26, 0.08, 0.08, 1 }, hedge = { 0.75, 0.22, 0.22, 0.75 }, htext = { 1, 0.55, 0.55 } },
}

local function Paint(b)
	local s = STYLES[b.style] or STYLES.secondary
	local hov = b.hovered and b:IsEnabled()
	local bg, edge, text = hov and s.hbg or s.bg, hov and s.hedge or s.edge, hov and s.htext or s.text
	b:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
	b:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
	b.label:SetTextColor(text[1], text[2], text[3])
end

function W.Button(parent, text, width, onClick, tip, style)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(width or 110, 24)
	b:SetBackdrop(W.BACKDROP)
	b.label = W.Text(b, "GameFontHighlightSmall", text)
	b.label:SetPoint("CENTER")
	b.label:SetJustifyH("CENTER")
	b.style = style or "secondary"
	b:SetScript("OnEnter", function(self) self.hovered = true Paint(self) end)
	b:SetScript("OnLeave", function(self) self.hovered = false Paint(self) end)
	if onClick then b:SetScript("OnClick", onClick) end
	function b:SetText(t) self.label:SetText(t) end
	function b:GetText() return self.label:GetText() end
	function b:SetStyle(s) self.style = s Paint(self) end
	local enable = b.SetEnabled
	function b:SetEnabled(v)
		enable(self, v and true or false)
		self:SetAlpha(v and 1 or 0.45)
		Paint(self)
	end
	Paint(b)
	W.Tip(b, text, tip)
	return b
end

-- a toggle chip: get() -> bool, set(bool)
function W.Chip(parent, text, width, get, set, tip)
	local b = W.Button(parent, text, width, nil, tip)
	b:SetHeight(22)
	b:SetScript("OnClick", function(self) set(not get()) self:Refresh() end)
	function b:Refresh() self:SetStyle(get() and "primary" or "secondary") end
	return b
end

-- buttons side by side, one of them picked: options = { { value, label }, ... }
function W.Segmented(parent, options, get, set, width)
	local f = CreateFrame("Frame", nil, parent)
	local each = math.floor((width or 240) / #options)
	f:SetSize(each * #options, 22)
	f.buttons = {}
	for i, o in ipairs(options) do
		local b = W.Button(f, o[2], each + (i < #options and 1 or 0), function() set(o[1]) f:Refresh() end)
		b:SetHeight(22)
		b:SetPoint("LEFT", (i - 1) * each, 0)
		b.value = o[1]
		f.buttons[i] = b
	end
	function f:Refresh()
		for _, b in ipairs(self.buttons) do b:SetStyle(get() == b.value and "primary" or "secondary") end
	end
	return f
end

--------------------------------------------------------------------------------
-- Switch: a pill toggle with its label, and a grey line under it saying what it does
--------------------------------------------------------------------------------

function W.Switch(parent, label, desc, get, set)
	local TW, TH, K = 40, 20, 16
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(360, desc and 40 or 24)
	local sw = CreateFrame("Button", nil, row)
	sw:SetSize(TW, TH)
	sw:SetPoint("TOPLEFT", 0, -2)
	local track = {}
	for i, spec in ipairs({ { "LEFT", TH }, { "RIGHT", TH }, { "CENTER", TW - TH } }) do
		local t = sw:CreateTexture(nil, "BACKGROUND")
		t:SetSize(spec[2], TH)
		t:SetPoint(spec[1])
		if i < 3 and sw.CreateMaskTexture then
			local m = sw:CreateMaskTexture()
			m:SetAllPoints(t)
			m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			t:AddMaskTexture(m)
		end
		track[i] = t
	end
	local knob = sw:CreateTexture(nil, "ARTWORK")
	knob:SetSize(K, K)
	if sw.CreateMaskTexture then
		local m = sw:CreateMaskTexture()
		m:SetAllPoints(knob)
		m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		knob:AddMaskTexture(m)
	end
	local x, target = 2, 2
	local function place() knob:ClearAllPoints() knob:SetPoint("LEFT", sw, "LEFT", x, 0) end
	local function paint()
		local on = get()
		local bg = on and { A[1] * 0.25, A[2] * 0.25, A[3] * 0.25, 1 } or (sw.hovered and C.hover or { 0.06, 0.06, 0.08, 1 })
		for _, t in ipairs(track) do t:SetColorTexture(bg[1], bg[2], bg[3], bg[4]) end
		if on then knob:SetColorTexture(A[1], A[2], A[3], 1) else knob:SetColorTexture(0.5, 0.5, 0.53, 1) end
		target = on and (TW - K - 2) or 2
	end
	sw:SetScript("OnUpdate", function(_, e)
		if x == target then return end
		local d = target - x
		if math.abs(d) < 0.5 then x = target else x = x + d * math.min(1, e * 18) end
		place()
	end)
	sw:SetScript("OnClick", function() set(not get()) paint() end)
	sw:SetScript("OnEnter", function() sw.hovered = true paint() end)
	sw:SetScript("OnLeave", function() sw.hovered = false paint() end)
	row.label = W.Text(row, "GameFontHighlight", label, C.label)
	row.label:SetPoint("LEFT", sw, "RIGHT", 10, 0)
	if desc then
		row.desc = W.Text(row, "GameFontHighlightSmall", desc, C.desc)
		row.desc:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -3)
		row.desc:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		row.desc:SetWordWrap(true)
	end
	-- the label is part of the switch too
	local hit = CreateFrame("Button", nil, row)
	hit:SetPoint("TOPLEFT", row.label, "TOPLEFT", -4, 4)
	hit:SetPoint("BOTTOMRIGHT", row.label, "BOTTOMRIGHT", 4, -4)
	hit:SetScript("OnClick", function() sw:Click() end)
	row.switch = sw
	function row:Refresh() paint() x = target place() end
	function row:SetEnabled(v) sw:EnableMouse(v) hit:EnableMouse(v) self:SetAlpha(v and 1 or 0.45) end
	paint() x = target place()
	return row
end

--------------------------------------------------------------------------------
-- Inputs
--------------------------------------------------------------------------------

-- a flat text field; placeholder shows when it's empty
function W.Input(parent, width, placeholder)
	local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	e:SetSize(width or 140, 24)
	W.Skin(e, C.control, C.border)
	e:SetFontObject(ChatFontNormal)
	e:SetTextInsets(8, 8, 0, 0)
	e:SetAutoFocus(false)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	e:HookScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(A[1], A[2], A[3], 0.7) end)
	e:HookScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], C.border[4]) end)
	if placeholder then
		local ph = W.Text(e, "GameFontDisableSmall", placeholder, C.muted)
		ph:SetPoint("LEFT", 9, 0)
		local function upd() ph:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
		e:HookScript("OnTextChanged", upd)
		e:HookScript("OnEditFocusGained", function() ph:Hide() end)
		e:HookScript("OnEditFocusLost", upd)
		e.placeholder = ph
	end
	return e
end

-- a text setting: get() -> string, set(string)
function W.TextBox(parent, width, get, set, placeholder)
	local e = W.Input(parent, width, placeholder)
	local function show() e:SetText(get() or "") e:SetCursorPosition(0) end
	e:HookScript("OnEscapePressed", show)
	e:HookScript("OnEditFocusLost", function()
		local v = strtrim and strtrim(e:GetText() or "") or (e:GetText() or "")
		if v ~= (get() or "") then set(v) end
		show()
	end)
	e.Refresh = show
	return e
end

-- [-] value [+]: get() -> number, set(number); lo, hi, step; fmt for the shown value
function W.Stepper(parent, get, set, lo, hi, step, fmt)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(112, 24)
	local minus = W.Button(f, "-", 24, nil)
	minus:SetPoint("LEFT")
	local plus = W.Button(f, "+", 24, nil)
	plus:SetPoint("RIGHT")
	local box = W.Input(f, 60)
	box:SetPoint("LEFT", minus, "RIGHT", 2, 0)
	box:SetPoint("RIGHT", plus, "LEFT", -2, 0)
	box:SetJustifyH("CENTER")
	box:SetTextInsets(2, 2, 0, 0)
	local function show()
		local v = get()
		box:SetText(v == nil and "" or (fmt and fmt:format(v) or tostring(v)))
	end
	local function put(v)
		v = math.max(lo, math.min(hi, v))
		v = math.floor(v / step + 0.5) * step
		set(v)
		show()
	end
	minus:SetScript("OnClick", function() put((get() or lo) - step) end)
	plus:SetScript("OnClick", function() put((get() or lo) + step) end)
	box:HookScript("OnEditFocusLost", function()
		local v = tonumber(((box:GetText() or ""):gsub(",", ".")))
		if v then put(v) else show() end
	end)
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, d) put((get() or lo) + d * step) end)
	function f:Refresh() show() end
	function f:SetEnabled(v)
		minus:SetEnabled(v) plus:SetEnabled(v) box:EnableMouse(v)
		box:SetAlpha(v and 1 or 0.45)
	end
	f.box = box
	return f
end

-- a colour swatch: get() -> r, g, b, a; set(r, g, b, a)
function W.Swatch(parent, get, set, size)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(size or 22, size or 22)
	W.Skin(b, C.control, { 0.5, 0.5, 0.55, 0.9 })
	local fill = b:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", 3, -3)
	fill:SetPoint("BOTTOMRIGHT", -3, 3)
	function b:Refresh()
		local r, g, bl, a = get()
		fill:SetColorTexture(r, g, bl, a or 1)
	end
	b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(A[1], A[2], A[3], 1) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.5, 0.5, 0.55, 0.9) end)
	b:SetScript("OnClick", function()
		if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then
			ns.Say("This client has no colour picker.") return
		end
		local r, g, bl, a = get()
		local function apply()
			local nr, ng, nb = ColorPickerFrame:GetColorRGB()
			local na = ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or a
			set(nr, ng, nb, na)
			b:Refresh()
		end
		ColorPickerFrame:SetupColorPickerAndShow({
			r = r, g = g, b = bl, opacity = a, hasOpacity = true,
			swatchFunc = apply, opacityFunc = apply,
			cancelFunc = function() set(r, g, bl, a) b:Refresh() end,
		})
	end)
	return b
end

--------------------------------------------------------------------------------
-- Scrolling
--------------------------------------------------------------------------------

-- the scroll bar thin and quiet, its thumb in the accent
local function StyleBar(scroll)
	local bar = scroll.ScrollBar
	if not bar then return end
	if bar.SetWidth then bar:SetWidth(10) end
	for _, k in ipairs({ "Background", "NineSlice", "Track" }) do if bar[k] and bar[k].SetAlpha then bar[k]:SetAlpha(0) end end
	local thumb = bar.ThumbTexture or bar.thumbTexture or (bar.GetThumbTexture and bar:GetThumbTexture())
	if thumb and thumb.SetColorTexture then
		thumb:SetColorTexture(A[1], A[2], A[3], 0.35)
		thumb:SetWidth(6)
	end
	for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
		if bar[k] then bar[k]:SetAlpha(0) bar[k]:SetHeight(1) end
	end
end

-- a scrolling area with a child frame of the given width
function W.Scroll(parent, width, height)
	local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	scroll:SetSize(width, height)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(width, 1)
	scroll:SetScrollChild(child)
	scroll.child = child
	StyleBar(scroll)
	return scroll
end

-- a scrolling block of read-only text
function W.TextArea(parent, width, height)
	local scroll = W.Scroll(parent, width, height)
	local t = W.Text(scroll.child, "GameFontHighlightSmall", nil, C.label)
	t:SetPoint("TOPLEFT")
	t:SetWidth(width - 4)
	t:SetJustifyV("TOP")
	t:SetSpacing(3)
	function scroll:SetText(s)
		t:SetText(s)
		self.child:SetHeight(math.max(1, t:GetStringHeight() + 4))
	end
	return scroll
end

-- a scrolling box of text you can edit and copy
function W.EditArea(parent, width, height)
	local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	holder:SetSize(width, height)
	W.Skin(holder, C.control, C.border)
	local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -8)
	scroll:SetPoint("BOTTOMRIGHT", -24, 8)
	StyleBar(scroll)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(ChatFontNormal)
	edit:SetWidth(width - 36)
	edit:SetMaxLetters(0)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	if ScrollingEdit_OnCursorChanged then edit:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged) end
	if ScrollingEdit_OnUpdate then edit:SetScript("OnUpdate", function(self, e) ScrollingEdit_OnUpdate(self, e, scroll) end) end
	scroll:SetScrollChild(edit)
	holder:EnableMouse(true)
	holder:SetScript("OnMouseDown", function() edit:SetFocus() end)
	holder.edit = edit
	return holder
end

-- a thin line
function W.Divider(parent)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetColorTexture(1, 1, 1, 0.07)
	t:SetHeight(1)
	return t
end

-- "are you sure?" before doing something that can't be undone
StaticPopupDialogs["ROUTEINK_CONFIRM"] = {
	text = "%s",
	button1 = YES or "Yes",
	button2 = NO or "No",
	OnAccept = function(_, data) if type(data) == "function" then data() end end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function W.Confirm(text, fn) StaticPopup_Show("ROUTEINK_CONFIRM", text, nil, fn) end
