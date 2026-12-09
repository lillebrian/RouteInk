-- The glint on herbs: soft targeting only while farming (Glint).
local T = dofile((arg and arg[1] or "./") .. "tools/test/harness.lua")
local ns, Stub, ok, click, runUpdates, root = T.ns, T.Stub, T.ok, T.click, T.runUpdates, T.root

-- the glint: soft targeting only while farming, herbs only, and your own settings back afterwards
do
	local cv = Stub.cvars
	cv.SoftTargetInteract, cv.SoftTargetIconGameObject, cv.SoftTargetInteractRange, cv.SoftTargetNameplateInteract =
		"0", "0", "10", "0"
	if ns.IsFarming() then ns.FarmMode(false) end
	ok(ns.DB().glint.on and not ns.GlintActive() and cv.SoftTargetInteract == "0", "glint: off when not farming")
	ns.FarmMode(true)
	ok(ns.GlintActive() and cv.SoftTargetInteract == "3" and cv.SoftTargetInteractRange == "15", "glint: on in farm mode")
	Stub.plate = Stub.New("Frame")
	Stub.soft = { guid = "GameObject-0-1-2-3-181279-0", name = "Blindweed" }
	ns.Fire("PLAYER_SOFT_INTERACT_CHANGED")
	ok(cv.SoftTargetNameplateInteract == "1" and RouteInkGlint:IsShown() and RouteInkGlint:GetParent() == Stub.plate,
		"glint: on the herb's nameplate")
	ok(ns.GlintKind(422) == "good" and ns.GlintKind(429) == "low", "glint: blue, red when the skill is too low")
	ns.SetHerbChoice(411, false)
	ok(ns.GlintKind(411) == "skip", "glint: grey for a herb you skip")
	ns.SetHerbChoice(411, nil)
	Stub.soft = { guid = "Creature-0-1-2-3-422-0", name = "Mudrock Snapjaw" }
	ns.Fire("PLAYER_SOFT_INTERACT_CHANGED")
	ok(cv.SoftTargetNameplateInteract == "0" and not RouteInkGlint:IsShown(), "glint: no nameplate on a corpse")
	ns.Fire("PLAYER_REGEN_DISABLED")
	ok(not ns.GlintActive() and cv.SoftTargetInteract == "0" and cv.SoftTargetInteractRange == "10", "glint: off in combat")
	ns.Fire("PLAYER_REGEN_ENABLED")
	ok(ns.GlintActive(), "glint: back after combat")
	SetCVar("SoftTargetInteractRange", "12")           -- you change one yourself
	ns.FarmMode(false)
	ok(cv.SoftTargetInteract == "0" and cv.SoftTargetInteractRange == "12" and not ns.DB().glint.saved,
		"glint: settings back, yours kept")
	ns.FarmMode(true)
	Stub.cvarLocked = true                              -- the game refuses in combat
	ns.Fire("PLAYER_REGEN_DISABLED")
	ok(ns.DB().glint.saved and cv.SoftTargetInteract == "3", "glint: refused, kept to try again")
	Stub.cvarLocked = false
	ns.FarmMode(false)
	ns.Fire("PLAYER_REGEN_ENABLED")
	ok(cv.SoftTargetInteract == "0" and not ns.DB().glint.saved, "glint: put back after combat")
	ns.DB().glint.saved = { SoftTargetInteract = "0" }  -- a crash left them on
	cv.SoftTargetInteract = "3"
	ns.Fire("RI_READY")
	ok(cv.SoftTargetInteract == "0" and not ns.DB().glint.saved, "glint: put back after a crash")
	ns.DB().glint.on = false
	ns.FarmMode(true)
	ok(not ns.GlintActive() and cv.SoftTargetInteract == "0", "glint: switched off in settings")
	ns.FarmMode(false)
	ns.DB().glint.on = true
	Stub.soft, Stub.plate = nil, nil
end

T.Done("glint")
