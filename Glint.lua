-- RouteInk: a glint on the herb in front of you while you farm.
--
-- An addon can't see objects in the 3D world. Blizzard's soft targeting can: it picks the one object your
-- Interact key would act on (within 15 yards) and can give it a nameplate. RouteInk draws its glint on that
-- nameplate, the way Lueur does (https://www.curseforge.com/wow/addons/lueur, MIT); the code here is RouteInk's own.
--
-- Soft targeting has side effects (ForeverLootSparkles hit them: friendly spells landing on someone else, empty
-- nameplates over dead mobs, icons over chairs). So RouteInk:
--   * only switches it on during farm mode or a measured run, never in combat;
--   * gives only herbs a nameplate (not corpses or NPCs), and leaves the icons on NPCs as you set them;
--   * puts every setting back afterwards, on logout, and after a crash at the next login,
--     except one you changed yourself in the meantime.
-- Blue: worth picking on this route. Grey: RouteInk rides past it. Red: your Herbalism skill is too low.

local _, ns = ...

-- what RouteInk sets while the glint is on
local OURS = {
	SoftTargetInteract = "3",              -- always pick the nearest thing to interact with
	SoftTargetIconGameObject = "1",        -- world objects (herbs) get a nameplate
	SoftTargetInteractRange = "15",        -- the most the game allows
	SoftTargetNameplateInteract = "0",     -- set to 1 only while the soft target is a herb
}

local function GetVar(k)
	if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(k) end
	return GetCVar(k)
end
local function SetVar(k, v)
	if GetVar(k) == v then return end
	if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, k, v) else pcall(SetCVar, k, v) end
end

local glow, active

-- on: wanted at all; size, y: the look; saved: the player's own game settings while RouteInk's are on
ns.GlintSettings = ns.Settings({ key = "glint", defaults = { on = true, size = 1, y = 0 }, optional = { saved = true },
	changed = function(field) if field == "on" then ns.UpdateGlint() else ns.GlintRefresh() end end })
local function Cfg() return ns.GlintSettings.Table() end

-- before 0.2.0 was released the glint's settings were four loose fields
ns.Upgrade(function(db)
	if type(db.glint) == "table" then return end
	db.glint = { on = db.glint ~= false, size = db.glintSize, y = db.glintY, saved = db.glintSaved }
	db.glintSize, db.glintY, db.glintSaved = nil, nil, nil
end)

-- put the player's own values back; one they changed while the glint was on stays theirs
-- (a value the game refuses to change, in combat, stays saved and is tried again later)
local function Restore()
	local saved = Cfg().saved
	if not saved then return end
	for k, v in pairs(saved) do
		local now = GetVar(k)
		local ours = now == OURS[k] or (k == "SoftTargetNameplateInteract" and (now == "0" or now == "1"))
		if ours then SetVar(k, v) end
		if not ours or GetVar(k) == v then saved[k] = nil end
	end
	if next(saved) == nil then Cfg().saved = nil end
end

local function Apply()
	local c = Cfg()
	if not c.saved then
		local saved = {}
		for k in pairs(OURS) do saved[k] = GetVar(k) or "0" end
		c.saved = saved
	end
	for k, v in pairs(OURS) do SetVar(k, v) end
end

-- the herb by its name (the node and the item share it)
local byName
local function HerbByName(name)
	if not name then return end
	if not byName then
		byName = {}
		for id, h in pairs(ns.HERBS) do byName[h[1]] = id end
	end
	return byName[name]
end

-- "good", "skip" or "low" for a herb, on the route being measured or by your own choice
function ns.GlintKind(id)
	local h = ns.HERBS[id]
	if not h then return end
	local skill = ns.HerbSkill()
	if h[3] and skill and skill < h[3] then return "low" end
	local run = ns.CurrentRun()
	local ev = run and ns.Evaluate(run.key)
	local x = ev and ev.speed and ev.speed[ns.Est().speed]
	if x and x.pick then
		for _, row in ipairs(ev.rows or {}) do
			if row.id == id then return x.pick[id] and "good" or "skip" end
		end
	end
	return ns.HerbChoice(id) == false and "skip" or "good"
end

local COLORS = { good = { 0.30, 0.66, 1.00 }, skip = { 0.55, 0.55, 0.55 }, low = { 1.00, 0.33, 0.27 } }

local function Glow()
	if glow then return glow end
	glow = CreateFrame("Frame", "RouteInkGlint", UIParent)
	glow:SetSize(72, 72)
	glow:Hide()
	local ring = glow:CreateTexture(nil, "ARTWORK")
	ring:SetTexture("Interface\\Cooldown\\star4")
	ring:SetBlendMode("ADD")
	ring:SetAllPoints()
	local core = glow:CreateTexture(nil, "OVERLAY")
	core:SetTexture("Interface\\Cooldown\\star4")
	core:SetBlendMode("ADD")
	core:SetPoint("CENTER")
	core:SetSize(36, 36)
	glow.ring, glow.core = ring, core
	local spin = ring:CreateAnimationGroup()      -- only textures can turn
	local r = spin:CreateAnimation("Rotation")
	r:SetDegrees(-360)
	r:SetDuration(6)
	spin:SetLooping("REPEAT")
	local pulse = glow:CreateAnimationGroup()
	local a = pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.45)
	a:SetDuration(0.8)
	pulse:SetLooping("BOUNCE")
	glow.spin, glow.pulse = spin, pulse
	return glow
end

local function Hide()
	if not glow then return end
	glow:Hide()
	glow:SetParent(UIParent)
	glow.spin:Stop()
	glow.pulse:Stop()
	glow.plate = nil
end

-- draw on the soft target's nameplate, if it has one
local function Attach(unit)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
	if not plate then return end
	local id = HerbByName(UnitName(unit))
	if not id then Hide() return end
	local g = Glow()
	local c = COLORS[ns.GlintKind(id)] or COLORS.good
	g.ring:SetVertexColor(c[1], c[2], c[3], 0.9)
	g.core:SetVertexColor(c[1], c[2], c[3], 1)
	g:SetParent(plate)
	g:ClearAllPoints()
	g:SetPoint("CENTER", plate, "BOTTOM", 0, Cfg().y or 0)
	g:SetScale(Cfg().size or 1)
	g:Show()
	g.spin:Play()
	g.pulse:Play()
	g.plate = plate
end

-- the soft target changed: a nameplate only for herbs (so corpses get none), and the glint on it
local function Target()
	if not active then return end
	local guid = UnitGUID and UnitGUID("softinteract")
	local herb = guid and guid:match("^GameObject") and HerbByName(UnitName("softinteract"))
	SetVar("SoftTargetNameplateInteract", herb and "1" or "0")
	if herb then Attach("softinteract") else Hide() end
end

-- on while the glint is wanted, farm mode or a run is on, and not in combat
function ns.GlintWanted()
	return Cfg().on and (ns.IsFarming() or ns.CurrentRun() ~= nil) and not InCombatLockdown()
end
function ns.GlintActive() return active == true end

function ns.UpdateGlint()
	local want = ns.GlintWanted() and true or false
	if want ~= active then
		active = want
		if want then Apply() Target() else Hide() end
	end
	if not active then Restore() end
end

ns.On("RI_READY", function()
	Restore()                    -- left over from a crash or a lost logout
	active = nil
	ns.UpdateGlint()
end)
ns.On("FARM_CHANGED", ns.UpdateGlint)
ns.On("RUN_CHANGED", ns.UpdateGlint)
ns.On("PLAYER_REGEN_DISABLED", function()
	-- in combat the game's own settings count; InCombatLockdown() is not yet true when this event fires
	if active then active = false Hide() Restore() end
end)
ns.On("PLAYER_REGEN_ENABLED", ns.UpdateGlint)
ns.On("PLAYER_SOFT_INTERACT_CHANGED", Target)
ns.On("NAME_PLATE_UNIT_ADDED", function(unit)
	if active and unit and UnitIsUnit(unit, "softinteract") then Attach(unit) end
end)
ns.On("NAME_PLATE_UNIT_REMOVED", function(unit)
	local plate = glow and glow.plate and unit and C_NamePlate.GetNamePlateForUnit(unit)
	if plate and plate == glow.plate then Hide() end
end)
function ns.GlintRefresh() if active then Target() end end
ns.On("EST_CHANGED", ns.GlintRefresh)
ns.On("PLAYER_LOGOUT", function() Hide() Restore() end)

ns.SettingsSection(50, "Glint on herbs", function(b)
	local W = ns.W
	b.Switch("Glint on the herb in front of you", "During farm mode or a measured run, the herb your Interact key would "
		.. "pick (within 15 yards) glints. Blue: worth picking. Grey: RouteInk rides past it. Red: your skill is too "
		.. "low. Uses the game's soft targeting, only while farming and never in combat; your own settings come back after.",
		function() return Cfg().on end, function(v) ns.GlintSettings.Set("on", v) end)
	b.Row("Glint size (%)", nil, W.Stepper(b.parent, function() return math.floor(Cfg().size * 100 + 0.5) end,
		function(v) ns.GlintSettings.Set("size", v / 100) end, 50, 200, 10))
	b.Row("Glint up or down (pixels)", "From the bottom of the herb's nameplate.", W.Stepper(b.parent,
		function() return Cfg().y end, function(v) ns.GlintSettings.Set("y", v) end, -100, 100, 5))
end)
