-- RouteInk: the window's Measure page. Measuring a run, the runs measured, and how fast herbs came back.

local _, ns = ...
local W = ns.W
local C = ns.COLORS
local UI = ns.UI
local HEX_A, GREY = UI.HEX_A, UI.GREY
local INNER_W, HEIGHT, PAD = UI.INNER_W, UI.HEIGHT, UI.PAD

local page

local function Refresh()

	if not page or not page:IsShown() then return end
	local run = ns.CurrentRun()
	local key = run and run.key or ns.SelectedRoute()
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

local function Build(p)
	page = p
	local top = W.Card(page, "Measure a lap")
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetHeight(96)
	page.route = W.Text(top, "GameFontHighlight")
	page.route:SetPoint("LEFT", top.title, "RIGHT", 12, 0)
	page.toggle = W.Button(top, "Start", 110, function()
		if ns.CurrentRun() then ns.StopRun() else ns.StartRun(ns.SelectedRoute()) end
	end, nil, "primary")
	page.toggle:SetHeight(28)
	page.toggle:SetPoint("TOPRIGHT", -14, -12)
	page.session = W.Text(top, "GameFontHighlightSmall", nil, C.label)
	page.session:SetPoint("TOPLEFT", 14, -44)
	page.session:SetPoint("RIGHT", -14, 0)
	page.hud = W.Chip(top, "Run window", 110, ns.RunWindowOn,
		ns.SetRunWindow, "A small live window while you measure a lap.")
	page.hud:SetPoint("BOTTOMRIGHT", -14, 12)
	local half = math.floor((INNER_W - 12) / 2)
	local cardH = HEIGHT - 43 - 2 * PAD - 96 - 12
	local runs = W.Card(page, "Measured runs")
	runs:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -12)
	runs:SetSize(half, cardH)
	page.runs = W.TextArea(runs, half - 40, cardH - 42 - 50)
	page.runs:SetPoint("TOPLEFT", 14, -42)
	local r1 = W.Button(runs, "Reset runs", 110, function()
		W.Confirm("Delete all measured runs? This can't be undone.", ns.ResetRuns)
	end, nil, "danger")
	r1:SetPoint("BOTTOMLEFT", 14, 14)
	local resp = W.Card(page, "Respawn", "The same spot picked again, by zone and herb.")
	resp:SetPoint("TOPLEFT", runs, "TOPRIGHT", 12, 0)
	resp:SetSize(half, cardH)
	page.filter = W.Input(resp, 150, "Zone or herb")
	page.filter:SetPoint("TOPRIGHT", -14, -10)
	page.filter:HookScript("OnTextChanged", function() Refresh() end)
	page.respawn = W.TextArea(resp, half - 40, cardH - 56 - 50)
	page.respawn:SetPoint("TOPLEFT", 14, -56)
	local r2 = W.Button(resp, "Reset respawn log", 140, function()
		W.Confirm("Delete the respawn log (every herb picked)? This can't be undone.", ns.ResetPicks)
	end, nil, "danger")
	r2:SetPoint("BOTTOMLEFT", 14, 14)
	page:SetScript("OnShow", Refresh)
	local acc = 0
	page:SetScript("OnUpdate", function(_, e)
		acc = acc + e
		if acc < 1 then return end
		acc = 0
		local run = ns.CurrentRun()
		if run then page.session:SetText(ns.RunLine(run)) end
	end)
end

ns.WindowPage({ id = "measure", order = 20, label = "Measure", icon = "Interface\Icons\INV_Misc_PocketWatch_01",
	build = Build, refresh = function() Refresh() end })
