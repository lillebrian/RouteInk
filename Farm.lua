-- RouteInk: farm mode, a big see-through minimap in the middle of the screen, under your character, with the
-- drawn routes on it (Minimap.lua draws them at any minimap size). Like FarmHud: it moves Blizzard's own minimap,
-- so it shows only what the minimap shows (your tracking of herbs and ore); nothing is automated.
-- /ri farm, a key (Options > Keybindings > RouteInk), or the window's Settings.

local _, ns = ...

local hud, saved

local function Cfg() return ns.DB().farm end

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
	Place()
end

local function Leave()
	if not saved then return end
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
	ns.Fire("FARM_CHANGED", saved ~= nil)
end

-- size, see-through or height changed in the settings
function ns.UpdateFarm() if saved then Place() end end

-- the key in Options > Keybindings (Bindings.xml)
BINDING_HEADER_ROUTEINK = "RouteInk"
BINDING_NAME_ROUTEINK_FARM = "Farm mode on/off"
BINDING_NAME_ROUTEINK_WINDOW = "Open RouteInk"
function RouteInk_ToggleFarm() ns.FarmMode() end
function RouteInk_ToggleWindow() ns.ToggleWindow() end

-- the minimap goes back where it was before logging out or reloading
ns.On("PLAYER_LOGOUT", Leave)
