-- RouteInk: the window's Import / Export page. Routes as text, to share or keep.

local _, ns = ...
local W = ns.W
local C = ns.COLORS
local UI = ns.UI
local GOOD, BAD = UI.GOOD, UI.BAD
local INNER_W, HEIGHT, PAD = UI.INNER_W, UI.HEIGHT, UI.PAD

local function Build(page)
	local card = W.Card(page, "Import / Export",
		"Paste one or more routes (RINK1:...) and press Import. To share a route: export it, then Ctrl+C.")
	card:SetAllPoints()
	local area = W.EditArea(card, INNER_W - 28, HEIGHT - 43 - 2 * PAD - 150)
	area:SetPoint("TOPLEFT", 14, -58)
	local edit = area.edit
	page.status = W.Text(card, "GameFontHighlightSmall", nil, C.label)
	page.status:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, -10)
	page.status:SetPoint("RIGHT", -14, 0)
	local function status(s) page.status:SetText(s) end
	local import = W.Button(card, "Import", 110, function()
		local names, problems = ns.Import(edit:GetText())
		if #names == 0 and #problems == 0 then status(BAD .. "No RINK1: route in the text.|r") return end
		local s = #names > 0 and (GOOD .. ("Imported %d: %s.|r"):format(#names, table.concat(names, ", "))) or ""
		if #problems > 0 then s = s .. " " .. BAD .. ("%d not imported: %s.|r"):format(#problems, table.concat(problems, "; ")) end
		status(s)
		if #names > 0 then ns.SelectRoute(names[1]) end
	end, nil, "primary")
	import:SetHeight(28)
	import:SetPoint("BOTTOMLEFT", 14, 14)
	local function export(keys, none)
		table.sort(keys)
		if #keys == 0 then status(BAD .. none .. "|r") return end
		ns.ShowExport(keys)
	end
	local exSel = W.Button(card, "Export picked", 120, function() export({ ns.SelectedRoute() }, "Pick a route on the Routes page first.") end)
	exSel:SetPoint("LEFT", import, "RIGHT", 12, 0)
	local exDrawn = W.Button(card, "Export drawn", 120, function()
		export(ns.ShownRoutes(), "No routes drawn.")
	end)
	exDrawn:SetPoint("LEFT", exSel, "RIGHT", 6, 0)
	local exMine = W.Button(card, "Export imported", 130, function()
		local keys = {}
		for k in pairs(ns.DB().custom) do keys[#keys + 1] = k end
		export(keys, "No imported routes.")
	end)
	exMine:SetPoint("LEFT", exDrawn, "RIGHT", 6, 0)
	local clear = W.Button(card, "Clear", 80, function() edit:SetText("") status("") edit:SetFocus() end)
	clear:SetPoint("BOTTOMRIGHT", -14, 14)
	page.SetExport = function(text, n)
		edit:SetText(text)
		edit:SetFocus()
		edit:HighlightText()
		status(("%d route%s as text (%d characters). Ctrl+C copies it."):format(n, n == 1 and "" or "s", #text))
	end
end

ns.WindowPage({ id = "share", order = 30, label = "Import / Export", icon = "Interface\Icons\INV_Letter_15", build = Build })

-- routes as text on the Import / Export page
function ns.ShowExport(keys)
	local out = {}
	for _, k in ipairs(keys) do
		local s = ns.Export(k)
		if s then out[#out + 1] = s end
	end
	ns.OpenWindow("share")
	ns.WindowPageFrame("share").SetExport(table.concat(out, "\n"), #out)
end
