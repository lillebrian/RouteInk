-- RouteInk: the drawn routes of the zone you're in, as a line around you on the minimap

local _, ns = ...

local STEP_YARDS = 8                         -- the line's points, this far apart
local SIZE = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }   -- (outdoor, diameter)

local holder = CreateFrame("Frame", nil, Minimap)
holder:SetAllPoints(Minimap)
holder:SetFrameLevel(Minimap:GetFrameLevel() + 5)
local lines, marks = {}, {}
local active = {}                            -- { { pts = { yx, yy, ... } (yards), wps = { ... }, color = { r, g, b, a } } }
local activeMap, W, H

local function HideAll()
	for i = 1, #lines do lines[i]:Hide() end
	for i = 1, #marks do marks[i]:Hide() end
end

local function ViewRadius(zoom)
	local r
	if C_Minimap and C_Minimap.GetViewRadius then
		local ok, v = pcall(C_Minimap.GetViewRadius); if ok then r = v end
	end
	if type(r) == "number" and r > 0 then return r end
	return (SIZE[zoom or 0] or 466) / 2
end

-- the routes to show here, resampled every STEP_YARDS (in yards on the zone)
local function Rebuild()
	wipe(active)
	activeMap = nil
	HideAll()
	if not ns.Draw.Get("minimap") then return end
	local mapID = ns.PlayerPos()
	if not mapID then return end
	activeMap = mapID
	W, H = ns.MapYards(mapID)
	for _, key in ipairs(ns.ShownRoutes()) do
		local _, r = ns.Find(key)
		if r and r.map == mapID and r.line and #r.line >= 4 then
			local src, pts = ns.SimpleLine(r), {}
			local function add(x, y) pts[#pts + 1], pts[#pts + 2] = x * W, y * H end
			add(src[1], src[2])
			local n = #src / 2
			local last = r.closed and n + 1 or n
			for k = 2, last do
				local i = ((k - 1) % n) * 2 + 1
				local x0, y0 = pts[#pts - 1], pts[#pts]
				local x1, y1 = src[i] * W, src[i + 1] * H
				local d = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
				local steps = math.max(1, math.floor(d / STEP_YARDS))
				for s = 1, steps do
					local t = s / steps
					pts[#pts + 1], pts[#pts + 2] = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
				end
			end
			local wps = {}
			for _, p in ipairs(r.pins or {}) do wps[#wps + 1], wps[#wps + 2] = p[1] * W, p[2] * H end
			active[#active + 1] = { pts = pts, wps = wps, color = { ns.RouteColor(key) } }
		end
	end
end
ns.RebuildMinimap = Rebuild

local function Line(i)
	local l = lines[i]
	if not l then
		l = holder:CreateLine(nil, "OVERLAY")
		l:SetTexture("Interface\\Buttons\\WHITE8x8")
		lines[i] = l
	end
	return l
end

local function Mark(i)
	local m = marks[i]
	if not m then
		m = holder:CreateTexture(nil, "OVERLAY", nil, 2)
		m:SetTexture("Interface\\Buttons\\WHITE8x8")
		m:SetSize(6, 6)
		m:SetRotation(math.pi / 4)
		marks[i] = m
	end
	return m
end

local function Update()
	if not ns.Draw.Get("minimap") then return end
	local mapID, px, py = ns.PlayerPos()
	if not mapID or (UnitOnTaxi and UnitOnTaxi("player")) then HideAll() return end
	-- a new map without the game saying so (a cave, and out again): its routes, also after a map with none
	if mapID ~= activeMap then Rebuild() end
	if #active == 0 then return end
	local radius = ViewRadius(Minimap:GetZoom())
	local pix = Minimap:GetWidth() / 2
	local k = pix / radius
	local rotate = GetCVar("rotateMinimap") == "1"
	local facing = 0
	if rotate and GetPlayerFacing then
		local ok, f = pcall(GetPlayerFacing)
		if ok and type(f) == "number" then facing = f end
	end
	local cosF, sinF = math.cos(facing), math.sin(facing)
	local ox, oy = px * W, py * H
	local function screen(x, y)
		local east, north = x - ox, -(y - oy)
		if rotate then east, north = east * cosF + north * sinF, -east * sinF + north * cosF end
		return east, north, east * east + north * north
	end
	local lim = (radius * 0.97) ^ 2
	local width = math.max(1, (ns.Draw.Get("width") or 3) * 0.8)
	local nl, nm = 0, 0
	for _, route in ipairs(active) do
		local c = route.color
		local pts = route.pts
		local pe, pn, pd = screen(pts[1], pts[2])
		for i = 3, #pts - 1, 2 do
			local e, n, d = screen(pts[i], pts[i + 1])
			if d <= lim and pd <= lim then
				nl = nl + 1
				local l = Line(nl)
				l:SetStartPoint("CENTER", holder, pe * k, pn * k)
				l:SetEndPoint("CENTER", holder, e * k, n * k)
				l:SetThickness(width)
				l:SetVertexColor(c[1], c[2], c[3], c[4])
				l:Show()
			end
			pe, pn, pd = e, n, d
		end
		local wps = route.wps
		for i = 1, #wps - 1, 2 do
			local e, n, d = screen(wps[i], wps[i + 1])
			if d <= lim then
				nm = nm + 1
				local m = Mark(nm)
				m:SetPoint("CENTER", holder, "CENTER", e * k, n * k)
				m:SetVertexColor(c[1] * 0.35, c[2] * 0.35, c[3] * 0.35, 1)
				m:Show()
			end
		end
	end
	for i = nl + 1, #lines do lines[i]:Hide() end
	for i = nm + 1, #marks do marks[i]:Hide() end
end

local acc = 0
holder:SetScript("OnUpdate", function(_, e)
	acc = acc + e
	if acc < 0.05 then return end
	acc = 0
	Update()
end)

local function Soon() C_Timer.After(0.5, Rebuild) end
ns.On("PLAYER_ENTERING_WORLD", Soon)
ns.On("ZONE_CHANGED_NEW_AREA", Soon)
ns.On("SHOWN_CHANGED", Rebuild)
ns.On("DRAW_CHANGED", Rebuild)
ns.On("ROUTES_CHANGED", Rebuild)
