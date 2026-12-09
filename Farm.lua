-- RouteInk: farm mode, a big see-through minimap in the middle of the screen, under your character, with the
-- drawn routes on it (Minimap.lua draws them at any minimap size). Like FarmHud: it moves Blizzard's own minimap,
-- so it shows only what the minimap shows (your tracking of herbs and ore); nothing is automated.
-- /ri farm, a key (Options > Keybindings > RouteInk), or the window's Settings.

local _, ns = ...

local FARM_CHANGED = ns.Event("FARM_CHANGED")   -- farm mode went on or off (true / false)
-- the look of farm mode: share of the screen height, see-through, up/down
ns.FarmSettings = ns.Settings({ key = "farm", defaults = { size = 0.55, alpha = 0.7, y = -30 },
	changed = function() ns.UpdateFarm() end })

local hud, saved

local function Cfg() return ns.FarmSettings.Table() end

--------------------------------------------------------------------------------
-- Only the map: while farming, the minimap's ring, its buttons and other addons' minimap buttons are hidden, and
-- each gets back exactly the shown state it had. Map pins (GatherMate2, HandyNotes) and RouteInk's lines stay.

-- Blizzard's frames around the minimap (any this client doesn't have are skipped); add one name per line
local DECORATIONS = {
	"MinimapBackdrop", "MinimapBorder", "MinimapBorderTop", "MinimapCompassTexture", "MinimapNorthTag",
	"MinimapZoomIn", "MinimapZoomOut", "MinimapToggleButton", "MiniMapTracking", "MiniMapTrackingFrame",
	"MiniMapWorldMapButton", "MinimapZoneTextButton", "MiniMapMailFrame", "GameTimeFrame", "TimeManagerClockButton",
	"MiniMapBattlefieldFrame", "MiniMapLFGFrame", "MiniMapInstanceDifficulty", "AddonCompartmentFrame",
}

-- an addon's minimap button, as opposed to a map pin (pins have no name)
local BUTTON_PATTERNS = { "^LibDBIcon10_", "MinimapButton", "MiniMapButton", "Minimap_Button", "MinimapIcon" }
local function IsButton(f)
	local name = f.GetName and f:GetName()
	if type(name) ~= "string" then return false end
	for _, p in ipairs(BUTTON_PATTERNS) do if name:find(p) then return true end end
	return false
end

-- the frames whose buttons are looked for
local BUTTON_PARENTS = { "Minimap", "MinimapBackdrop", "MinimapCluster" }

local hidden = {}     -- frame -> was it shown before farm mode (only while farming)
local hooked = {}

local function HideOne(f)
	if not f or hidden[f] ~= nil or not f.Hide then return end
	hidden[f] = f:IsShown() and true or false
	f:Hide()
	-- something showing it again while farming (new mail, an addon's refresh) is undone at once
	if not hooked[f] and f.HookScript then
		hooked[f] = true
		pcall(f.HookScript, f, "OnShow", function(self) if hidden[self] ~= nil then self:Hide() end end)
	end
end

local function HideDecorations()
	for _, name in ipairs(DECORATIONS) do HideOne(_G[name]) end
	for _, pname in ipairs(BUTTON_PARENTS) do
		local parent = _G[pname]
		if parent and parent.GetChildren then
			for _, child in ipairs({ parent:GetChildren() }) do
				if IsButton(child) then HideOne(child) end
			end
		end
	end
end

local function ShowDecorations()
	local was = hidden
	hidden = {}
	for f, shown in pairs(was) do if shown then f:Show() end end
end

local function Place()
	local c = Cfg()
	local size = math.floor(UIParent:GetHeight() * c.size + 0.5)
	Minimap:ClearAllPoints()
	Minimap:SetPoint("CENTER", UIParent, "CENTER", 0, c.y)
	Minimap:SetSize(size, size)
	Minimap:SetAlpha(c.alpha)
end

function ns.IsFarming() return saved ~= nil end

local function Enter()
	if saved or not Minimap then return end
	hud = hud or CreateFrame("Frame", "RouteInkFarmHud", UIParent)
	hud:SetAllPoints(UIParent)
	hud:SetFrameStrata("BACKGROUND")
	hud:Show()
	local points = {}
	for i = 1, Minimap:GetNumPoints() do points[i] = { Minimap:GetPoint(i) } end
	saved = {
		parent = Minimap:GetParent(), points = points, w = Minimap:GetWidth(), h = Minimap:GetHeight(),
		scale = Minimap:GetScale(), alpha = Minimap:GetAlpha(), strata = Minimap:GetFrameStrata(),
		mouse = Minimap:IsMouseEnabled(), wheel = Minimap:IsMouseWheelEnabled(),
	}
	Minimap:SetParent(hud)
	Minimap:SetScale(1)
	Minimap:SetFrameStrata("BACKGROUND")
	Minimap:EnableMouse(false)              -- clicks go through to the world
	Minimap:EnableMouseWheel(false)
	HideDecorations()
	Place()
end

local function Leave()
	if not saved then return end
	ShowDecorations()
	Minimap:SetParent(saved.parent)
	Minimap:ClearAllPoints()
	for _, p in ipairs(saved.points) do Minimap:SetPoint(unpack(p)) end
	Minimap:SetSize(saved.w, saved.h)
	Minimap:SetScale(saved.scale)
	Minimap:SetAlpha(saved.alpha)
	Minimap:SetFrameStrata(saved.strata)
	Minimap:EnableMouse(saved.mouse)
	Minimap:EnableMouseWheel(saved.wheel)
	saved = nil
	if hud then hud:Hide() end
end

-- on, off, or (nil) the other way round
function ns.FarmMode(on)
	if on == nil then on = not saved end
	if on then Enter() else Leave() end
	ns.Fire(FARM_CHANGED, saved ~= nil)
end

-- size, see-through or height changed in the settings
function ns.UpdateFarm() if saved then Place() end end

ns.Command({ names = { "farm", "hud" }, usage = "/ri farm", order = 40,
	help = "farm mode: a big see-through minimap with the routes, mid-screen", run = function() ns.FarmMode() end })

ns.SettingsSection(40, "Farm mode", function(b)
	local W = ns.W
	b.RefreshOn(FARM_CHANGED)
	b.Switch("Farm mode", "A big see-through minimap mid-screen, under your character, with the routes on it. Also /ri farm, a key "
		.. "(Options > Keybindings > AddOns) or a middle-click on the minimap button.",
		function() return ns.IsFarming() end, function(v) ns.FarmMode(v) end)
	local function field(name, scale)
		return function() return math.floor(Cfg()[name] * scale + 0.5) end,
			function(v) ns.FarmSettings.Set(name, v / scale) end
	end
	local g, s = field("size", 100)
	b.Row("Size (% of the screen's height)", nil, W.Stepper(b.parent, g, s, 20, 100, 5))
	g, s = field("alpha", 100)
	b.Row("See-through (% shown)", "Lower shows more of the world through the map.", W.Stepper(b.parent, g, s, 10, 100, 5))
	g, s = field("y", 1)
	b.Row("Up or down (pixels)", "Below zero: lower than the middle of the screen.", W.Stepper(b.parent, g, s, -400, 400, 10))
end)

-- the key in Options > Keybindings (Bindings.xml)
BINDING_HEADER_ROUTEINK = "RouteInk"
BINDING_NAME_ROUTEINK_FARM = "Farm mode on/off"
BINDING_NAME_ROUTEINK_WINDOW = "Open RouteInk"
function RouteInk_ToggleFarm() ns.FarmMode() end
function RouteInk_ToggleWindow() ns.ToggleWindow() end

-- the minimap goes back where it was before logging out or reloading
ns.On("PLAYER_LOGOUT", Leave)
