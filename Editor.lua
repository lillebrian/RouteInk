-- RouteInk: change a route on the world map to your own liking
--   drag a point to move it, click a + between two points to add one there, right-click a point to
--   delete it; Save keeps the result as your own copy, "<route> (mine)" in RouteInkDB.custom, so the
--   built-in route stays as it is
--   the copy's spawn-point numbers are counted in GatherMate2's herb data when it's there, and
--   otherwise guessed from the route it came from (marked as a guess)

local _, ns = ...

ns.Event("EDIT_CHANGED")     -- the route being edited changed (a point moved, added or deleted)
ns.Event("EDIT_SAVED")       -- an edited route was saved as your own copy

local MINE = " (mine)"
local PINS = 30            -- waypoints along a saved copy, as the built-in routes have
local EDIT_TOL = 8         -- yards: points closer than this to the line between their neighbours aren't handles

local E                    -- what's being edited, or nil: { key, base, map, closed, pts = { {x,y}, ... }, undo, dirty }

local function Copy(pts)
	local out = {}
	for i, p in ipairs(pts) do out[i] = { p[1], p[2] } end
	return out
end

local function Flat(pts)
	local out = {}
	for _, p in ipairs(pts) do out[#out + 1], out[#out + 2] = p[1], p[2] end
	return out
end

local function Clamp(v) return v < 0 and 0 or v > 1 and 1 or v end

--------------------------------------------------------------------------------
-- Lines: length, even waypoints, distance (all in yards, on a W x H yard map)
--------------------------------------------------------------------------------

local function Length(line, closed, W, H)
	local n, len = math.floor(#line / 2), 0
	local segs = closed and n or n - 1
	for i = 1, segs do
		local j = i % n + 1
		local dx, dy = (line[j * 2 - 1] - line[i * 2 - 1]) * W, (line[j * 2] - line[i * 2]) * H
		len = len + math.sqrt(dx * dx + dy * dy)
	end
	return len
end

-- points every `step` yards along a line: { {x, y, len}, ... } (x, y in yards; len = the yards it stands for)
local function Samples(line, closed, W, H, step)
	local n, out = math.floor(#line / 2), {}
	local segs = closed and n or n - 1
	for i = 1, segs do
		local j = i % n + 1
		local ax, ay = line[i * 2 - 1] * W, line[i * 2] * H
		local bx, by = line[j * 2 - 1] * W, line[j * 2] * H
		local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
		local k = math.max(1, math.ceil(len / step))
		for s = 0, k - 1 do
			local t = (s + 0.5) / k
			out[#out + 1] = { ax + (bx - ax) * t, ay + (by - ay) * t, len / k }
		end
	end
	return out
end

-- yards from (px, py) to the nearest point of a line
local function Dist(px, py, line, closed, W, H)
	local n, best = math.floor(#line / 2), math.huge
	local segs = closed and n or n - 1
	if n == 1 then return math.sqrt((line[1] * W - px) ^ 2 + (line[2] * H - py) ^ 2) end
	for i = 1, segs do
		local j = i % n + 1
		local ax, ay = line[i * 2 - 1] * W, line[i * 2] * H
		local vx, vy = line[j * 2 - 1] * W - ax, line[j * 2] * H - ay
		local len2 = vx * vx + vy * vy
		local t = len2 > 0 and ((px - ax) * vx + (py - ay) * vy) / len2 or 0
		if t < 0 then t = 0 elseif t > 1 then t = 1 end
		local ex, ey = ax + t * vx - px, ay + t * vy - py
		local d = ex * ex + ey * ey
		if d < best then best = d end
	end
	return math.sqrt(best)
end

-- `count` waypoints spread evenly along a line, as { {x, y}, ... }
local function EvenPins(line, closed, W, H, count)
	local total = Length(line, closed, W, H)
	local n = math.floor(#line / 2)
	local pins = { { line[1], line[2] } }
	if total <= 0 or n < 2 then return pins end
	local step, want, walked = total / count, total / count, 0
	local segs = closed and n or n - 1
	for i = 1, segs do
		local j = i % n + 1
		local ax, ay, bx, by = line[i * 2 - 1], line[i * 2], line[j * 2 - 1], line[j * 2]
		local len = math.sqrt(((bx - ax) * W) ^ 2 + ((by - ay) * H) ^ 2)
		while len > 0 and walked + len >= want and #pins < count do
			local t = (want - walked) / len
			pins[#pins + 1] = { ax + (bx - ax) * t, ay + (by - ay) * t }
			want = want + step
		end
		walked = walked + len
	end
	return pins
end

--------------------------------------------------------------------------------
-- A line's spawn-point numbers: { yd, r, herbs = { [id] = { count, detour } }, guess, from }
--------------------------------------------------------------------------------

-- the herb spawn points GatherMate2 knows on a map: { {x, y, id}, ... } or nil
local function GatherMateNodes(map)
	local ace = LibStub and LibStub("AceAddon-3.0", true)
	local gm = ace and ace:GetAddon("GatherMate2", true)
	if not gm or type(gm.GetNodesForZone) ~= "function" then return end
	local out = {}
	local ok = pcall(function()
		for coord, id in gm:GetNodesForZone(map, "Herb Gathering", true) do
			if ns.HERBS[id] then
				local x, y = gm:DecodeLoc(coord)
				out[#out + 1] = { x, y, id }
			end
		end
	end)
	if ok and #out > 0 then return out end
end

-- counted as tools\route-stats.ps1 does: spawn points within r yards of the line, and the yards out
-- and back to fetch them (less the 5 yards you can reach from the line)
local function Counted(nodes, line, closed, W, H, r)
	local herbs = {}
	for _, p in ipairs(nodes) do
		local d = Dist(p[1] * W, p[2] * H, line, closed, W, H)
		if d <= r then
			local h = herbs[p[3]] or { 0, 0 }
			h[1], h[2] = h[1] + 1, h[2] + 2 * math.max(0, d - 5)
			herbs[p[3]] = h
		end
	end
	for _, h in pairs(herbs) do h[2] = math.floor(h[2] + 0.5) end
	return herbs
end

-- a guess from the route it came from: the herbs of the part of the old line the new one still runs
-- along, plus the old line's herbs per yard on the new line's parts away from it
local function Guessed(old, oldLine, line, closed, W, H, r)
	local near = r / 2
	local oldYd = math.max(1, old.yd or Length(oldLine, closed, W, H))
	local kept, all = 0, 0
	for _, s in ipairs(Samples(oldLine, closed, W, H, 10)) do
		all = all + s[3]
		if Dist(s[1], s[2], line, closed, W, H) <= near then kept = kept + s[3] end
	end
	local away = 0
	for _, s in ipairs(Samples(line, closed, W, H, 10)) do
		if Dist(s[1], s[2], oldLine, closed, W, H) > near then away = away + s[3] end
	end
	local f = (all > 0 and kept / all or 0) + away / oldYd
	local herbs = {}
	for id, c in pairs(old.herbs or {}) do
		local n = math.floor(c[1] * f + 0.5)
		if n > 0 then herbs[id] = { n, math.floor((c[2] or 0) * f + 0.5) } end
	end
	return herbs
end

-- the numbers for `line` (flat, 0..1) on route r's map; old = the numbers it came from (or nil)
function ns.LineStats(r, line, closed, old)
	local W, H = ns.MapYards(r.map)
	local rad = old and old.r or 50
	local s = { yd = math.floor(Length(line, closed, W, H) + 0.5), r = rad }
	local nodes = GatherMateNodes(r.map)
	if nodes then
		s.herbs, s.from = Counted(nodes, line, closed, W, H, rad), "GatherMate2"
	elseif old then
		s.herbs, s.guess = Guessed(old, r.line or line, line, closed, W, H, rad), true
	else
		return
	end
	return s
end

--------------------------------------------------------------------------------
-- Editing
--------------------------------------------------------------------------------

-- the name your copy of a route is saved as
function ns.EditName(key)
	if key:sub(-#MINE) == MINE then return key end
	return key .. MINE
end

function ns.EditingKey() return E and E.key end
function ns.EditState() return E end
function ns.EditPoints() return E and E.pts end

local function Changed() ns.Fire("EDIT_CHANGED") end

local function Push()
	local u = E.undo
	u[#u + 1] = Copy(E.pts)
	if #u > 50 then table.remove(u, 1) end
	E.dirty = true
end

-- start editing a route (anything not saved in the one being edited is dropped)
function ns.EditStart(key)
	local k, r = ns.Find(key)
	if not r or not r.line or #r.line < 4 then return false end
	local W, H = ns.MapYards(r.map)
	local line = ns.Simplify(r.line, EDIT_TOL, W, H)
	local pts = {}
	for i = 1, #line - 1, 2 do pts[#pts + 1] = { line[i], line[i + 1] } end
	-- a loop that ends where it starts: one point is enough
	if r.closed and #pts > 3 then
		local a, b = pts[1], pts[#pts]
		if math.abs(a[1] - b[1]) * W < 1 and math.abs(a[2] - b[2]) * H < 1 then pts[#pts] = nil end
	end
	E = { key = k, map = r.map, closed = r.closed and true or false, pts = pts, undo = {}, dirty = false }
	Changed()
	return true
end

function ns.EditMove(i, x, y, sameStep)
	if not E or not E.pts[i] then return false end
	if not sameStep then Push() end
	E.pts[i][1], E.pts[i][2] = Clamp(x), Clamp(y)
	E.dirty = true
	if not sameStep then Changed() end
	return true
end

-- a new point after point i (between it and the next one); returns its number
function ns.EditInsert(i, x, y)
	if not E or i < 1 or i > #E.pts then return end
	Push()
	table.insert(E.pts, i + 1, { Clamp(x), Clamp(y) })
	Changed()
	return i + 1
end

function ns.EditDelete(i)
	if not E or not E.pts[i] or #E.pts <= (E.closed and 3 or 2) then return false end
	Push()
	table.remove(E.pts, i)
	Changed()
	return true
end

function ns.EditUndo()
	if not E or #E.undo == 0 then return false end
	E.pts = table.remove(E.undo)
	E.dirty = #E.undo > 0
	Changed()
	return true
end

function ns.EditCancel()
	if not E then return end
	E = nil
	Changed()
end

-- keep the edited line as your copy; returns its name
function ns.EditSave()
	if not E then return end
	local _, r = ns.Find(E.key)
	if not r then ns.EditCancel() return end
	local name = ns.EditName(E.key)
	local W, H = ns.MapYards(E.map)
	local line = Flat(E.pts)
	local stats = ns.LineStats(r, line, E.closed, ns.Stats(E.key))
	local from = (r.from or E.key):gsub(MINE .. "$", "")
	local route = {
		map = E.map, closed = E.closed, color = r.color, ink = r.ink, size = r.size,
		line = line, pins = EvenPins(line, E.closed, W, H, PINS),
		stats = stats, edited = time(), from = from,
	}
	if name ~= E.key then
		if not ns.OwnColor(name) and ns.OwnColor(E.key) then ns.SetRouteColor(name, ns.OwnColor(E.key)) end
		if ns.IsShown(E.key) then ns.SetShown(E.key, false) end
	end
	E = nil
	ns.SaveRoutes({ [name] = route })
	if not ns.IsShown(name) then ns.SetShown(name, true) end
	Changed()
	ns.Fire("EDIT_SAVED", name)
	ns.Say(("Saved your route as '%s'."):format(name))
	return name
end

--------------------------------------------------------------------------------
-- On the world map: the line, a handle on every point, a + between them, and a bar with Save/Cancel
--------------------------------------------------------------------------------

local W = ns.W
local MARK = "Interface\\Buttons\\WHITE8x8"
local layer, bar
local lines, handles, plus = {}, {}, {}
local drag                 -- the point being dragged
local from                 -- where it was, to forget a click that didn't move it: { x, y, dirty }

local function EndDrag()
	if not drag then return end
	local p = E and E.pts[drag]
	if p and from and p[1] == from[1] and p[2] == from[2] then
		table.remove(E.undo)
		E.dirty = from[3]
	end
	drag, from = nil, nil
	Changed()
end

local function Canvas()
	if not WorldMapFrame then return end
	if WorldMapFrame.GetCanvas then return WorldMapFrame:GetCanvas() end
	return WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
end

local function CanvasScale()
	local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
	if sc and sc.GetCanvasScale then
		local ok, s = pcall(sc.GetCanvasScale, sc)
		if ok and type(s) == "number" and s > 0 then return s end
	end
	return 1
end

-- where the mouse is on the map shown, 0..1
local function Cursor()
	local sc = WorldMapFrame.ScrollContainer
	if sc and sc.GetNormalizedCursorPosition then
		local ok, x, y = pcall(sc.GetNormalizedCursorPosition, sc)
		if ok and type(x) == "number" and type(y) == "number" then return x, y end
	end
	local c = Canvas()
	local left, top, w, h = c:GetLeft(), c:GetTop(), c:GetWidth(), c:GetHeight()
	if not left or not top or not w or w == 0 or h == 0 then return end
	local cx, cy = GetCursorPosition()
	local s = c:GetEffectiveScale()
	return (cx / s - left) / w, (top - cy / s) / h
end

-- editing happens on Blizzard's map of the route's own zone
local function OnItsMap()
	return E and WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() == E.map and not (ns.MapStitched and ns.MapStitched())
end

local function Handle(list, i, small)
	local h = list[i]
	if h then return h end
	h = CreateFrame("Button", nil, layer)
	h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	h.edge = h:CreateTexture(nil, "ARTWORK")
	h.edge:SetAllPoints()
	h.edge:SetTexture(MARK)
	h.fill = h:CreateTexture(nil, "ARTWORK", nil, 1)
	h.fill:SetTexture(MARK)
	h.small = small
	local A = ns.ACCENT
	if small then
		h.edge:SetVertexColor(0, 0, 0, 0.6)
		h.fill:SetVertexColor(A[1], A[2], A[3], 0.55)
	else
		h.edge:SetVertexColor(0, 0, 0, 0.9)
		h.fill:SetVertexColor(1, 1, 1, 1)
	end
	h:SetScript("OnEnter", function(self)
		self.fill:SetVertexColor(A[1], A[2], A[3], 1)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.small then
			GameTooltip:AddLine("Add a point here", 1, 1, 1)
			GameTooltip:AddLine("Click or drag.", 0.6, 0.6, 0.65)
		else
			GameTooltip:AddLine(("Point %d of %d"):format(self.i, #E.pts), 1, 1, 1)
			GameTooltip:AddLine("Drag to move it. Right-click to delete it.", 0.6, 0.6, 0.65)
		end
		GameTooltip:Show()
	end)
	h:SetScript("OnLeave", function(self)
		if self.small then self.fill:SetVertexColor(A[1], A[2], A[3], 0.55) else self.fill:SetVertexColor(1, 1, 1, 1) end
		GameTooltip:Hide()
	end)
	h:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" or not E then return end
		local x, y = Cursor()
		if self.small then
			local at = ns.EditInsert(self.i, x or self.x, y or self.y)
			if at then drag = at end
		else
			local p = E.pts[self.i]
			from = { p[1], p[2], E.dirty }
			Push()
			drag = self.i
		end
	end)
	h:SetScript("OnMouseUp", EndDrag)
	h:SetScript("OnClick", function(self, button)
		if button == "RightButton" and not self.small then
			GameTooltip:Hide()
			if not ns.EditDelete(self.i) then ns.Say("A route needs at least " .. (E.closed and 3 or 2) .. " points.") end
		end
	end)
	list[i] = h
	return h
end

local function HideAll()
	for _, l in ipairs(lines) do l:Hide() end
	for _, h in ipairs(handles) do h:Hide() end
	for _, h in ipairs(plus) do h:Hide() end
end

local function Draw()
	if not layer then return end
	HideAll()
	if not OnItsMap() then return end
	local canvas = Canvas()
	layer:SetAllPoints(canvas)
	layer:SetFrameLevel(math.min(9500, canvas:GetFrameLevel() + 1700))
	local w, h = canvas:GetWidth(), canvas:GetHeight()
	local scale = CanvasScale()
	local cr, cg, cb = ns.RouteColor(E.key)
	local pts, n = E.pts, #E.pts
	local size, small = 9 / scale, 7 / scale
	local segs = E.closed and n or n - 1
	for i = 1, segs do
		local a, b = pts[i], pts[i % n + 1]
		local l = lines[i]
		if not l then
			l = layer:CreateLine(nil, "OVERLAY")
			l:SetTexture(MARK)
			lines[i] = l
		end
		l:SetStartPoint("TOPLEFT", layer, a[1] * w, -a[2] * h)
		l:SetEndPoint("TOPLEFT", layer, b[1] * w, -b[2] * h)
		l:SetThickness(2.5 / scale)
		l:SetVertexColor(cr, cg, cb, 0.95)
		l:Show()
		-- a + only where there's room for it between the two points (zoom in for more)
		local room = math.sqrt(((b[1] - a[1]) * w) ^ 2 + ((b[2] - a[2]) * h) ^ 2) * scale
		local m = Handle(plus, i, true)
		m.i, m.x, m.y = i, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		m:SetSize(small, small)
		m.fill:ClearAllPoints()
		m.fill:SetPoint("TOPLEFT", 1 / scale, -1 / scale)
		m.fill:SetPoint("BOTTOMRIGHT", -1 / scale, 1 / scale)
		m:ClearAllPoints()
		m:SetPoint("CENTER", layer, "TOPLEFT", m.x * w, -m.y * h)
		m:SetShown(room >= 30)
	end
	for i, p in ipairs(pts) do
		local hd = Handle(handles, i, false)
		hd.i = i
		hd:SetSize(size, size)
		hd.fill:ClearAllPoints()
		hd.fill:SetPoint("TOPLEFT", 1.5 / scale, -1.5 / scale)
		hd.fill:SetPoint("BOTTOMRIGHT", -1.5 / scale, 1.5 / scale)
		hd:ClearAllPoints()
		hd:SetPoint("CENTER", layer, "TOPLEFT", p[1] * w, -p[2] * h)
		hd:SetFrameLevel(layer:GetFrameLevel() + 2)
		hd:Show()
	end
end
ns.DrawEditor = Draw

local function UpdateBar()
	if not bar then return end
	bar:SetShown(E ~= nil and WorldMapFrame:IsShown())
	if not E then return end
	bar.title:SetText(("Editing %s"):format(E.key))
	if OnItsMap() then
		bar.hint:SetText(("%d points  ·  drag a point, click a + to add one, right-click a point to delete it"):format(#E.pts))
		bar.go:Hide()
	else
		bar.hint:SetText(("Open %s on Blizzard's map to edit the route."):format(ns.ZoneName(E.map)))
		bar.go:Show()
	end
	bar.undo:SetEnabled(#E.undo > 0)
	bar.save:SetText(ns.EditName(E.key) == E.key and "Save" or "Save copy")
end

local function Init()
	if layer or not WorldMapFrame then return end
	local canvas = Canvas()
	if not canvas then return end
	layer = CreateFrame("Frame", "RouteInkEditLayer", canvas)
	layer:SetAllPoints(canvas)
	layer:EnableMouse(false)
	layer:SetScript("OnUpdate", function()
		if not drag or not E then return end
		if not IsMouseButtonDown or IsMouseButtonDown("LeftButton") then
			local x, y = Cursor()
			if x then ns.EditMove(drag, x, y, true) Draw() end
		else
			EndDrag()
		end
	end)

	bar = CreateFrame("Frame", "RouteInkEditBar", WorldMapFrame, "BackdropTemplate")
	W.Skin(bar, ns.COLORS.frame)
	bar:SetSize(470, 52)
	bar:SetPoint("TOP", WorldMapFrame.ScrollContainer or WorldMapFrame, "TOP", 0, -8)
	bar:SetFrameStrata("HIGH")
	bar:EnableMouse(true)
	local edge = bar:CreateTexture(nil, "ARTWORK")
	edge:SetPoint("TOPLEFT", 1, -1)
	edge:SetPoint("BOTTOMLEFT", 1, 1)
	edge:SetWidth(3)
	edge:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1)
	bar.title = W.Text(bar, "GameFontNormal", nil, ns.COLORS.head)
	bar.title:SetPoint("TOPLEFT", 14, -9)
	bar.title:SetPoint("RIGHT", -200, 0)
	bar.title:SetWordWrap(false)
	bar.hint = W.Text(bar, "GameFontHighlightSmall", nil, ns.COLORS.desc)
	bar.hint:SetPoint("TOPLEFT", bar.title, "BOTTOMLEFT", 0, -4)
	bar.hint:SetPoint("RIGHT", -200, 0)
	bar.hint:SetWordWrap(false)
	bar.save = W.Button(bar, "Save copy", 76, function() ns.EditSave() end,
		"Keeps the line as your own route, '<route> (mine)'. The built-in route stays as it is.", "primary")
	bar.save:SetPoint("RIGHT", -12, 0)
	bar.cancel = W.Button(bar, "Cancel", 60, function() ns.EditCancel() end, "Stop editing and drop the changes.")
	bar.cancel:SetPoint("RIGHT", bar.save, "LEFT", -6, 0)
	bar.undo = W.Button(bar, "Undo", 50, function() ns.EditUndo() end, "Take back the last change.")
	bar.undo:SetPoint("RIGHT", bar.cancel, "LEFT", -6, 0)
	bar.go = W.Button(bar, "Go there", 70, function() if E then WorldMapFrame:SetMapID(E.map) end end)
	bar.go:SetPoint("TOPRIGHT", bar.undo, "TOPLEFT", -6, 0)
	bar.go:Hide()
	bar:Hide()

	WorldMapFrame:HookScript("OnShow", function() Draw() UpdateBar() end)
	WorldMapFrame:HookScript("OnHide", function() EndDrag() UpdateBar() end)
	if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() Draw() UpdateBar() end) end
	local sc = WorldMapFrame.ScrollContainer
	if sc and sc.SetCanvasScale then hooksecurefunc(sc, "SetCanvasScale", Draw) end
end

ns.On("PLAYER_LOGIN", function()
	Init()
	if not layer then C_Timer.After(2, Init) end
end)
ns.On("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then Init() end end)
-- the route being edited is drawn here, so the world map leaves it out and draws again when it changes
ns.WorldMapTakes(function() return E and E.key end)
ns.On("EDIT_CHANGED", function() Draw() UpdateBar() ns.RedrawWorldMap() end)
ns.On("ROUTES_CHANGED", function()
	-- the route being edited is gone (deleted, or an import replaced it): stop
	if E and not ns.Find(E.key) then E = nil HideAll() UpdateBar() end
end)

-- start editing and show the route's zone on the map
function ns.EditRoute(key)
	if not ns.EditStart(key) then return false end
	Init()
	ns.OpenMapAt(E.key)
	Draw()
	UpdateBar()
	return true
end
