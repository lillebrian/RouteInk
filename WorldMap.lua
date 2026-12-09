-- RouteInk: the drawn routes on the world map, drawn by RouteInk itself (no map addon needed)
--   on Blizzard's map: on the route's own zone and (if allowed) on its continent
--   on OpenMap's stitched map: through OpenMapAPI.CanvasFromWorldPos, which puts a point of the world
--   on the canvas the stitched view sits on (frames there move along when you pan and zoom)

local _, ns = ...

-- WorldMap knows no other part: a part that draws a route itself while it works on it (the editor) says so with
-- ns.WorldMapTakes, and asks for a redraw with ns.RedrawWorldMap. See docs/architecture.md, step 4.
local takers = {}

-- fn() returns the key of a route the caller draws itself right now (or nil); the world map leaves it out
function ns.WorldMapTakes(fn) takers[#takers + 1] = fn end

local function Taken(key)
	for _, fn in ipairs(takers) do if fn() == key then return true end end
end

local overlay
local lines, marks, labels = {}, {}, {}
local MARK = "Interface\\Buttons\\WHITE8x8"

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

-- OpenMap's API, when its stitched map is up and can place world points on the canvas
local function Stitched()
	local api = _G.OpenMapAPI
	if not api or type(api.CanvasFromWorldPos) ~= "function" or (api.version or 0) < 2 then return end
	local ok, on = pcall(api.IsStitched)
	if ok and on then return api end
end
ns.MapStitched = Stitched

local function GetLine(i)
	local l = lines[i]
	if not l then
		l = overlay:CreateLine(nil, "OVERLAY")
		l:SetTexture(MARK)
		lines[i] = l
	end
	return l
end

local function GetMark(i)
	local m = marks[i]
	if not m then
		m = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
		m:SetTexture(MARK)
		m:SetRotation(math.pi / 4)
		marks[i] = m
	end
	return m
end

local function GetLabel(i)
	local t = labels[i]
	if not t then
		t = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		t:SetShadowOffset(1, -1)
		labels[i] = t
	end
	return t
end

local function HideAll()
	for _, l in ipairs(lines) do l:Hide() end
	for _, m in ipairs(marks) do m:Hide() end
	for _, t in ipairs(labels) do t:Hide() end
end

-- route points (0..1 on its own map) -> points on the canvas (0..1), for the map shown now
local function Projector(r, mapID, api)
	if api then
		return function(x, y)
			local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, r.map, CreateVector2D(x, y))
			if not ok or not cont or not pos then return end
			local ok2, cx, cy = pcall(api.CanvasFromWorldPos, cont, pos:GetXY())
			if ok2 and type(cx) == "number" and type(cy) == "number" then return cx, cy end
		end
	end
	if mapID == r.map then return function(x, y) return x, y end end
	if not ns.Draw.Get("continent") or not C_Map.GetMapRectOnMap then return end
	-- only on maps the route's zone is part of (its continent, the world), not on a neighbouring zone
	local up, guard = r.map, 0
	repeat
		local info = C_Map.GetMapInfo(up)
		up = info and info.parentMapID
		guard = guard + 1
	until not up or up == 0 or up == mapID or guard > 10
	if up ~= mapID then return end
	local ok, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, r.map, mapID)
	if not ok or not minX or maxX <= minX or maxY <= minY then return end
	return function(x, y) return minX + x * (maxX - minX), minY + y * (maxY - minY) end
end

local shownMap

-- draw the shown routes on the world map now; returns the lines, markers and labels drawn
function ns.RefreshWorldMap()
	if not overlay then return end
	HideAll()
	if not WorldMapFrame:IsShown() then return end
	local draw = ns.Draw.Table()
	if not draw.worldmap then return end
	local canvas = Canvas()
	local mapID = WorldMapFrame:GetMapID()
	if not canvas or not mapID then return end
	shownMap = mapID
	overlay:SetAllPoints(canvas)
	local api = Stitched()
	local artTop = api and api.ArtTopLevel and tonumber((select(2, pcall(api.ArtTopLevel))))
	overlay:SetFrameLevel(math.min(9000, math.max(canvas:GetFrameLevel() + 1500, (artTop or 0) + 10)))
	local w, h = canvas:GetWidth(), canvas:GetHeight()
	local scale = CanvasScale()
	local width = (draw.width or 3) / scale
	local nl, nm, nt = 0, 0, 0
	for _, key in ipairs(ns.ShownRoutes()) do
		local _, r = ns.Find(key)
		-- a route another part draws itself (the one being edited) is left out
		local P = not Taken(key) and r and r.line and Projector(r, mapID, api)
		if P then
			local cr, cg, cb, ca = ns.RouteColor(key)
			local pts = ns.SimpleLine(r)
			local n = math.floor(#pts / 2)
			local last = r.closed and n + 1 or n
			local px, py
			for k = 1, last do
				local i = ((k - 1) % n) * 2 + 1
				local x, y = P(pts[i], pts[i + 1])
				if x and px then
					nl = nl + 1
					local l = GetLine(nl)
					l:SetStartPoint("TOPLEFT", overlay, px * w, -py * h)
					l:SetEndPoint("TOPLEFT", overlay, x * w, -y * h)
					l:SetThickness(width)
					l:SetVertexColor(cr, cg, cb, ca)
					l:Show()
				end
				px, py = x, y
			end
			if draw.mapPins then
				for _, p in ipairs(r.pins or {}) do
					local x, y = P(p[1], p[2])
					if x then
						nm = nm + 1
						local m = GetMark(nm)
						local size = (width * 2.4) + 2 / scale
						m:SetSize(size, size)
						m:ClearAllPoints()
						m:SetPoint("CENTER", overlay, "TOPLEFT", x * w, -y * h)
						m:SetVertexColor(cr * 0.35, cg * 0.35, cb * 0.35, 1)
						m:Show()
					end
				end
			end
			if draw.mapLabels then
				local sx, sy = P(pts[1], pts[2])
				if sx then
					nt = nt + 1
					local t = GetLabel(nt)
					t:SetText(key)
					t:SetTextColor(cr, cg, cb, 1)
					-- the same size on screen at any zoom (offsets are in the label's own scale)
					local k = 1
					if t.SetScale then t:SetScale(1 / scale); k = scale end
					t:ClearAllPoints()
					t:SetPoint("BOTTOMLEFT", overlay, "TOPLEFT", sx * w * k + 4, -sy * h * k + 4)
					t:Show()
				end
			end
		end
	end
	return nl, nm, nt
end

local pending
local function Queue()
	if pending then return end
	pending = true
	C_Timer.After(0, function() pending = false; ns.RefreshWorldMap() end)
end

local function Init()
	if overlay or not WorldMapFrame then return end
	local canvas = Canvas()
	if not canvas then return end
	overlay = CreateFrame("Frame", "RouteInkMapOverlay", canvas)
	overlay:SetAllPoints(canvas)
	overlay:EnableMouse(false)
	WorldMapFrame:HookScript("OnShow", Queue)
	if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", Queue) end
	local sc = WorldMapFrame.ScrollContainer
	if sc and sc.SetCanvasScale then hooksecurefunc(sc, "SetCanvasScale", Queue) end
	overlay:SetScript("OnSizeChanged", Queue)
	-- safety net: the map under the view changed without telling (OpenMap moves it as you pan)
	local acc = 0
	overlay:SetScript("OnUpdate", function(_, e)
		acc = acc + e
		if acc < 0.5 then return end
		acc = 0
		if WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() ~= shownMap then Queue() end
	end)
	local api = _G.OpenMapAPI
	if api and type(api.RegisterCallback) == "function" then
		pcall(api.RegisterCallback, ns, "OpenMap_StitchedChanged", function() Queue() end)
	end
	Queue()
end

ns.On("PLAYER_LOGIN", function()
	Init()
	if not overlay then C_Timer.After(2, Init) end
end)
ns.On("ADDON_LOADED", function(name) if name == "Blizzard_WorldMap" then Init() end end)
ns.On("SHOWN_CHANGED", Queue)
ns.On("DRAW_CHANGED", Queue)
ns.On("ROUTES_CHANGED", Queue)

-- draw again soon (once, however often it is asked in one frame)
ns.RedrawWorldMap = Queue

-- open the world map on a route's zone
function ns.OpenMapAt(key)
	local _, r = ns.Find(key)
	if not r then return end
	if not WorldMapFrame:IsShown() then
		if ToggleWorldMap then ToggleWorldMap() else ShowUIPanel(WorldMapFrame) end
	end
	WorldMapFrame:SetMapID(r.map)
end
