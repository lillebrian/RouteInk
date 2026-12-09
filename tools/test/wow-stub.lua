-- A stand-in for just enough of WoW's API to load RouteInk outside the game and click through it.
-- Frames are mocks: any method works; the ones RouteInk reads back (sizes, text, checked, shown, scripts)
-- keep what was set. Not a WoW emulator: it catches RouteInk's own mistakes (nil calls, typos, bad
-- arithmetic), not wrong uses of the real API.

local Stub = {}

local frames = {}
Stub.frames = frames
local Mock

-- an unknown field: works as a value (truthy, any field of it works too) and as a method (returns a new mock)
local function Callable()
	return setmetatable({}, { __call = function() return Stub.New("child") end, __index = function() return Callable() end })
end

local NUMBERS = {
	GetWidth = 200, GetHeight = 200, GetFrameLevel = 5, GetStringWidth = 60, GetStringHeight = 14,
	GetEffectiveScale = 1, GetScale = 1, GetZoom = 0, GetCanvasScale = 1, GetNumPoints = 1,
	GetCursorPosition = 0,
}

Mock = function(kind, name)
	local m = { _kind = kind, _scripts = {}, _hooks = {}, _shown = kind ~= "Frame-hidden", _text = "", _checked = false }
	if name then _G[name] = m end
	frames[#frames + 1] = m
	return setmetatable(m, { __index = function(t, k)
		if NUMBERS[k] then return function() return NUMBERS[k] end end
		if type(k) == "string" and k:match("^Get") then return function() return nil end end
		return Callable()
	end })
end

local base = {}
function base:Show() self._shown = true; Stub.Run(self, "OnShow") end
function base:Hide() self._shown = false; Stub.Run(self, "OnHide") end
function base:SetShown(v) if v then self:Show() else self:Hide() end end
function base:IsShown() return self._shown end
function base:IsVisible() return self._shown end
function base:SetScript(name, fn) self._scripts[name] = fn end
function base:GetScript(name) return self._scripts[name] end
function base:HookScript(name, fn) self._hooks[name] = self._hooks[name] or {}; table.insert(self._hooks[name], fn) end
function base:SetText(t) self._text = t == nil and "" or tostring(t) end
function base:GetText() return self._text end
function base:SetChecked(v) self._checked = v and true or false end
function base:GetChecked() return self._checked end
function base:SetEnabled(v) self._enabled = v end
function base:IsEnabled() return self._enabled ~= false end
function base:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function base:GetCenter() return 100, 100 end
function base:CreateTexture() return Stub.New("Texture") end
function base:CreateFontString() return Stub.New("FontString") end
function base:CreateLine() return Stub.New("Line") end
function base:GetMapID() return self._map or 1435 end
function base:SetMapID(id) self._map = id end
function base:SetupMenu(fn) self._menu = fn end
function base:GetChildren() return unpack(rawget(self, "_kids") or {}) end
function base:SetFocus() end
function base:SetParent(p) Stub.Adopt(self, p) end
function base:GetParent() return self._parent end
function base:GetName() return rawget(self, "_name") end
function base:Click(...) Stub.Run(self, "OnClick", ...) end
function base:HighlightText() end

function Stub.New(kind, name)
	local m = Mock(kind, name)
	rawset(m, "_name", name)
	for k, v in pairs(base) do rawset(m, k, v) end
	return m
end

-- a frame's parent, and the parent's list of children (GetChildren)
function Stub.Adopt(f, p)
	local old = rawget(f, "_parent")
	if old and rawget(old, "_kids") then
		for i, k in ipairs(old._kids) do if k == f then table.remove(old._kids, i) break end end
	end
	rawset(f, "_parent", p)
	if type(p) == "table" then
		if not rawget(p, "_kids") then rawset(p, "_kids", {}) end
		table.insert(p._kids, f)
	end
end

function Stub.Run(frame, script, ...)
	local fn = frame._scripts[script]
	if fn then fn(frame, ...) end
	for _, h in ipairs(frame._hooks[script] or {}) do h(frame, ...) end
end

function Stub.Click(frame, ...) Stub.Run(frame, "OnClick", ...) end

-- every frame made so far whose text is `text` (buttons, labels)
function Stub.FindByText(text)
	local out = {}
	local function has(x) return type(x) == "table" and rawget(x, "_text") == text end
	for _, f in ipairs(frames) do
		if f._text == text or has(rawget(f, "label")) or has(rawget(f, "text")) then out[#out + 1] = f end
	end
	return out
end

local timers = {}
function Stub.RunTimers()
	local list = timers
	timers = {}
	for _, fn in ipairs(list) do fn() end
end

function Stub.Install()
	_G.CreateFrame = function(kind, name, parent) local f = Stub.New(kind, name) Stub.Adopt(f, parent) return f end
	_G.UIParent = Stub.New("Frame", "UIParent")
	_G.Minimap = Stub.New("Frame", "Minimap")
	_G.GameTooltip = Stub.New("Frame", "GameTooltip")
	_G.WorldMapFrame = Stub.New("Frame", "WorldMapFrame")
	WorldMapFrame._shown = false
	WorldMapFrame.ScrollContainer = Stub.New("Frame")
	WorldMapFrame.ScrollContainer.Child = Stub.New("Frame")
	WorldMapFrame.GetCanvas = function() return WorldMapFrame.ScrollContainer.Child end
	WorldMapFrame.OnMapChanged = function() end
	WorldMapFrame.ScrollContainer.SetCanvasScale = function() end
	_G.ChatFontNormal = {}
	_G.UISpecialFrames = {}
	_G.StaticPopupDialogs = {}
	_G.StaticPopup_Show = function(name, text, _, data)
		Stub.lastPopup = { name = name, text = text, data = data }
	end
	_G.YES, _G.NO = "Yes", "No"
	_G.LOOT_ITEM_SELF = "You receive loot: %s."
	_G.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
	_G.C_Timer = { After = function(_, fn) table.insert(timers, fn) end }
	_G.GetTime = function() return Stub.now or 1000 end
	_G.time = os.time
	_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
	_G.tinsert = table.insert
	_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
	_G.hooksecurefunc = function(t, k, fn)
		if type(t) == "string" then t, k, fn = _G, t, k end
		local old = t[k]
		t[k] = function(...) local r = { old(...) } fn(...) return unpack(r) end
	end
	_G.geterrorhandler = function() return function(e) error(e, 0) end end
	Stub.cvars = {}
	_G.GetCVar = function(k) return Stub.cvars[k] or "0" end
	_G.SetCVar = function(k, v) if Stub.cvarLocked then error("locked") end Stub.cvars[k] = tostring(v) end
	_G.C_CVar = { GetCVar = function(k) return GetCVar(k) end, SetCVar = function(k, v) return SetCVar(k, v) end }
	_G.UnitGUID = function(u) return u == "softinteract" and Stub.soft and Stub.soft.guid or nil end
	_G.UnitName = function(u) return u == "softinteract" and Stub.soft and Stub.soft.name or nil end
	_G.UnitIsUnit = function(a, b) return a == b or (Stub.soft and a:match("^nameplate") and b == "softinteract") or false end
	_G.C_NamePlate = { GetNamePlateForUnit = function(u) return Stub.soft and Stub.plate or nil end }
	_G.GetCursorPosition = function() return 0, 0 end
	_G.GetPlayerFacing = function() return 0 end
	_G.UnitOnTaxi = function() return false end
	_G.InCombatLockdown = function() return Stub.combat or false end
	_G.UnitLevel = function() return Stub.level or 60 end
	_G.GetItemInfo = function(id) return "Item " .. tostring(id) end
	_G.GetItemInfoInstant = function() return nil end
	_G.GetProfessions = function() return nil, 3 end
	_G.GetProfessionInfo = function(i) if i == 3 then return "Herbalism", 1, Stub.skill or 235, 300, 0, 0, 182 end end
	_G.GetNumSkillLines = function() return 1 end
	_G.GetSkillLineInfo = function() return "Herbalism", false, false, Stub.skill or 235 end
	_G.C_Spell = { GetSpellInfo = function(id) return { name = id == 2366 and "Herb Gathering" or "Other" } end }
	_G.ToggleWorldMap = function() WorldMapFrame:Show() end
	_G.ShowUIPanel = function(f) f:Show() end
	_G.HideUIPanel = function(f) f:Hide() end
	Stub.New("Frame", "SettingsPanel")
	_G.CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
	local maps = {
		[1435] = { name = "Swamp of Sorrows", parentMapID = 1415 },
		[1415] = { name = "Eastern Kingdoms", parentMapID = 947 },
		[947] = { name = "Azeroth", parentMapID = 0 },
	}
	_G.C_Map = {
		GetMapInfo = function(id) return maps[id] or { name = "Zone " .. tostring(id), parentMapID = 1415 } end,
		GetBestMapForUnit = function() return Stub.playerMap or 1435 end,
		GetPlayerMapPosition = function() return CreateVector2D(0.5, 0.5) end,
		GetWorldPosFromMapPos = function(_, v) return 0, CreateVector2D(v.x * 3000, v.y * 2000) end,
		GetMapRectOnMap = function(id, on) if on == 1415 then return 0.6, 0.7, 0.7, 0.8 end end,
	}
	_G.Settings = {
		RegisterCanvasLayoutCategory = function(f) Stub.canvas = f return { GetID = function() return 1 end } end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function() end,
	}
	_G.ColorPickerFrame = Stub.New("Frame", "ColorPickerFrame")
	ColorPickerFrame.SetupColorPickerAndShow = function(_, info) Stub.lastColor = info end
	ColorPickerFrame.GetColorRGB = function() return 1, 0, 0 end
	ColorPickerFrame.GetColorAlpha = function() return 0.5 end
	-- prices: TSM with DBMinBuyout and DBMarket
	_G.TSM_API = {
		GetCustomPriceValue = function(src, item)
			local id = tonumber(item:match("i:(%d+)")) or 0
			if src == "DBMinBuyout" then return 1000 + id % 977 end
			if src == "DBMarket" then return 1200 + id % 541 end
		end,
		IsCustomPriceValid = function(src) return src:match("^DB") ~= nil, "unknown source" end,
	}
	_G.TomTom = { AddWaypoint = function() return {} end, RemoveWaypoint = function() end }
	_G.SlashCmdList = {}
	_G.math.atan2 = _G.math.atan2 or math.atan
end

function Stub.Fire(ns, event, ...) ns.Fire(event, ...) end

return Stub
