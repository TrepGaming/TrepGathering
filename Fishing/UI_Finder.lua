local _, ns = ...
if ns.fishingOff then return end
local UI = ns.UI
local C = UI.COLORS

-- Fishing pages in the main window: session and lifetime stats, your spots, where to fish, and the
-- Fishing settings tab. Not secure, so they can open and close at any time, including in combat.

local Finder = {}
ns.Finder = Finder

local WIDTH, NAV_W = 860, 170 -- the main window's size (UI_Main.lua)
local ROWS = 15
local ROW_H = 26

-- The fishing pages live in the main TrepGathering window, under FISHING; fishing settings are a tab of
-- its Settings page. Page keys there are "fish_" .. key.
local Main = ns.Main
local f = Main.frame
Finder.frame = f
local pages, current = {}, nil
local function addPage(key, label, icon, section)
	local page = Main.AddPage(section or "fishing", "fish_" .. key, label, icon)
	pages[key] = page
	return page
end

local sessionPage = addPage("session", "This session", "Interface\\Icons\\INV_Misc_PocketWatch_01")
local lifetimePage = addPage("lifetime", "Lifetime", "Interface\\Icons\\INV_Misc_Coin_02")
local minePage = addPage("mine", "Your spots", "Interface\\Icons\\INV_Misc_Map_01")
local wherePage = addPage("where", "Where to fish", "Interface\\Icons\\INV_Misc_Fish_02", "guide")
Main.AddBottomButton("Fishing HUD", function() ns.Card.Toggle() end)
local settingsPage = Main.AddSettingsTab("fishing", "Fishing", 2)
local pageOrder = { "session", "lifetime", "mine", "where" }

function Finder.ShowPage(key)
	if key == "settings" then Main.ShowSettingsTab("fishing"); return end
	Main.Open("fish_" .. key)
end

ns:Listen("MAIN_PAGE", function(key)
	current = key and key:match("^fish_(.+)$") or nil
end)

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
local function pageTitle(page, text)
	local t = UI.Text(page, "GameFontNormalLarge", C.gold .. text .. "|r", "LEFT")
	t:SetPoint("TOPLEFT", 0, -2)
	return t
end

local function fishIcons(row, count)
	row.fish = {}
	for i = 1, count do
		local ic = row:CreateTexture(nil, "ARTWORK")
		ic:SetSize(18, 18)
		local pct = UI.Text(row, "GameFontHighlightSmall", "", "LEFT")
		pct:SetPoint("LEFT", ic, "RIGHT", 3, 0)
		row.fish[i] = { icon = ic, pct = pct }
	end
end

local function itemCountsTotal(map)
	local total = 0
	for k, v in pairs(map or {}) do
		if type(k) == "number" then total = total + v end
	end
	return total
end

local function zoneVisible(w)
	local filter = ns.db.finderFaction
	if filter == "all" then return true end
	local side = (filter == "mine") and ns.PlayerSide() or filter
	if not side then return true end
	return w.s:find(side, 1, true) ~= nil
end

local function lootTooltip(owner, mapID)
	local w = ns.Waters[mapID]
	if not w then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(ns.MapName(mapID), 1, 0.82, 0.2)
	for _, entry in ipairs(w.loot) do
		GameTooltip:AddDoubleLine(ns.ItemName(entry[1]), entry[2] .. "%", 1, 1, 1, 0.7, 0.85, 0.9)
	end
	local mine = itemCountsTotal(ns.db.fishLog[mapID])
	GameTooltip:AddLine(" ")
	if w.src == "rec" then
		GameTooltip:AddLine(("Rates from %d catches recorded by Polestar players (no game data yet)."):format(w.rec), 0.6, 0.7, 0.75, true)
	else
		GameTooltip:AddLine(("Rates from the game's fishing loot table. %d catches recorded here by Polestar players."):format(w.rec), 0.6, 0.7, 0.75, true)
	end
	if mine > 0 then GameTooltip:AddLine(("You have caught %d here."):format(mine), 0.4, 0.9, 0.5) end
	if w.full then GameTooltip:AddLine(("No fish get away from skill %d."):format(w.full), 0.6, 0.7, 0.75) end
	GameTooltip:AddLine("Click: this zone in detail", 0.37, 0.83, 0.9)
	GameTooltip:Show()
end

-- ---------------------------------------------------------------------------
-- Where to fish
-- ---------------------------------------------------------------------------
pageTitle(wherePage, "Where to fish")

local search = UI.EditBox(CreateFrame("EditBox", nil, wherePage, "InputBoxTemplate"))
search:SetSize(240, 22)
search:SetPoint("TOPRIGHT", -4, 0)
search:SetAutoFocus(false)
local searchHint = UI.Text(search, "GameFontDisableSmall", "Search a fish or a zone...", "LEFT")
searchHint:SetPoint("LEFT", 2, 0)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

local factionButtons = {}
local function factionButton(key, label, x)
	local b = UI.Button(wherePage, label, 84, 22)
	b:SetPoint("TOPLEFT", x, -30)
	b:SetScript("OnClick", function()
		ns.db.finderFaction = key
		wherePage:Refresh()
	end)
	factionButtons[key] = b
end
factionButton("mine", "My faction", 0)
factionButton("H", "Horde", 90)
factionButton("A", "Alliance", 180)
factionButton("all", "All", 270)

local whereInfo = UI.Text(wherePage, "GameFontDisableSmall", "", "LEFT")
whereInfo:SetPoint("LEFT", factionButtons.all, "RIGHT", 12, 0)
whereInfo:SetPoint("RIGHT", wherePage, "RIGHT", -4, 0)

local header = CreateFrame("Frame", nil, wherePage)
header:SetPoint("TOPLEFT", 0, -60)
header:SetPoint("RIGHT", wherePage, "RIGHT", 0, 0)
header:SetHeight(18)
local hZone = UI.Text(header, "GameFontNormalSmall", C.accent .. "ZONE|r", "LEFT"); hZone:SetPoint("LEFT", 6, 0)
local hCatch = UI.Text(header, "GameFontNormalSmall", C.accent .. "RECORDED|r", "RIGHT"); hCatch:SetPoint("LEFT", 190, 0); hCatch:SetWidth(70)
local hYou = UI.Text(header, "GameFontNormalSmall", C.accent .. "YOU|r", "RIGHT"); hYou:SetPoint("LEFT", 262, 0); hYou:SetWidth(44)
local hFish = UI.Text(header, "GameFontNormalSmall", C.accent .. "FISH (CHANCE PER CATCH)|r", "LEFT"); hFish:SetPoint("LEFT", 322, 0)

local whereBox = UI.Inset(wherePage)
whereBox:SetPoint("TOPLEFT", 0, -80)
whereBox:SetPoint("BOTTOMRIGHT", 0, 22)

local whereList = UI.List(whereBox, ROW_H, ROWS, function(row)
	row.zone = UI.Text(row, "GameFontHighlight", "", "LEFT")
	row.zone:SetPoint("LEFT", 6, 0)
	row.zone:SetWidth(180)
	row.catches = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT")
	row.catches:SetPoint("LEFT", 190, 0)
	row.catches:SetWidth(70)
	row.you = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT")
	row.you:SetPoint("LEFT", 262, 0)
	row.you:SetWidth(44)
	fishIcons(row, 4)
	for i, fi in ipairs(row.fish) do fi.icon:SetPoint("LEFT", 322 + (i - 1) * 76, 0) end
	row:SetScript("OnEnter", function(self) if self.mapID then lootTooltip(self, self.mapID) end end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self) if self.mapID then Finder.ShowZone(self.mapID) end end)
end)
whereList:SetPoint("TOPLEFT", 3, -3)
whereList:SetPoint("BOTTOMRIGHT", -3, 3)

local whereFoot = UI.Text(wherePage, "GameFontDisableSmall",
	"Chances come from WoW Forever's fishing loot tables as compiled by the open-source Polestar project; \"recorded\" is how many catches its players logged there. \"You\" counts your own catches.", "LEFT")
whereFoot:SetPoint("BOTTOMLEFT", 2, 2)
whereFoot:SetPoint("RIGHT", wherePage, "RIGHT", -2, 0)
whereFoot:SetWordWrap(true)

local function nameMatches(text, query)
	return text and query ~= "" and text:lower():find(query, 1, true) ~= nil
end

function wherePage:Refresh()
	local query = strtrim(search:GetText() or ""):lower()
	searchHint:SetShown(query == "")
	for key, b in pairs(factionButtons) do
		if key == ns.db.finderFaction then b:LockHighlight() else b:UnlockHighlight() end
	end

	-- Which fish match the search?
	local fishMatch = {}
	local anyFish = false
	if query ~= "" then
		for mapID, w in pairs(ns.Waters) do
			for _, e in ipairs(w.loot) do
				if fishMatch[e[1]] == nil then
					fishMatch[e[1]] = nameMatches(ns.ItemName(e[1]), query) or false
					anyFish = anyFish or fishMatch[e[1]]
				end
			end
		end
	end

	local rows = {}
	for mapID, w in pairs(ns.Waters) do
		if zoneVisible(w) then
			local zoneHit = query == "" or nameMatches(ns.MapName(mapID), query)
			local best = 0
			local shown = {}
			for _, e in ipairs(w.loot) do
				if fishMatch[e[1]] then
					table.insert(shown, e)
					best = math.max(best, e[2])
				end
			end
			if zoneHit or #shown > 0 then
				if #shown == 0 then shown = w.loot end
				local mine = itemCountsTotal(ns.db.fishLog[mapID])
				table.insert(rows, { mapID = mapID, w = w, shown = shown, best = best, mine = mine })
			end
		end
	end
	table.sort(rows, function(a, b)
		if anyFish and a.best ~= b.best then return a.best > b.best end
		if a.w.rec ~= b.w.rec then return a.w.rec > b.w.rec end
		return a.mapID < b.mapID
	end)
	whereInfo:SetText(anyFish and ("Best zones for fish matching \"%s\""):format(query) or ("%d zones"):format(#rows))
	whereList:SetData(rows, function(row, r)
		row.mapID = r.mapID
		local lv = (r.w.lv ~= "" and (" " .. C.muted .. r.w.lv .. "|r")) or ""
		row.zone:SetText(ns.MapName(r.mapID) .. lv)
		row.catches:SetText(r.w.rec > 0 and r.w.rec or "-")
		row.you:SetText(r.mine > 0 and (C.good .. r.mine .. "|r") or "-")
		for i, fi in ipairs(row.fish) do
			local e = r.shown[i]
			if e then
				fi.icon:SetTexture(ns.ItemIcon(e[1]))
				fi.pct:SetText(e[2] < 0.1 and "<0.1%" or (e[2] .. "%"))
				fi.icon:Show(); fi.pct:Show()
			else
				fi.icon:Hide(); fi.pct:Hide()
			end
		end
	end)
end
search:SetScript("OnTextChanged", function() wherePage:Refresh() end)

-- Zone detail (overlays the list)
local detail = CreateFrame("Frame", nil, wherePage, "BackdropTemplate")
detail:SetPoint("TOPLEFT", 0, -26)
detail:SetPoint("BOTTOMRIGHT", 0, 0)
UI.Panel(detail)
detail:SetFrameLevel(wherePage:GetFrameLevel() + 20)
detail:EnableMouse(true)
detail:Hide()
local dTitle = UI.Text(detail, "GameFontNormalLarge", "", "LEFT")
dTitle:SetPoint("TOPLEFT", 14, -12)
local dSub = UI.Text(detail, "GameFontHighlightSmall", "", "LEFT")
dSub:SetPoint("TOPLEFT", dTitle, "BOTTOMLEFT", 0, -4)
dSub:SetPoint("RIGHT", detail, "RIGHT", -14, 0)
local dBack = UI.Button(detail, "Back", 80, 22)
dBack:SetPoint("TOPRIGHT", -12, -10)
dBack:SetScript("OnClick", function() detail:Hide() end)
-- While a zone is open the list underneath is hidden, so nothing shows through.
detail:SetScript("OnShow", function() whereBox:Hide(); header:Hide(); whereFoot:Hide() end)
detail:SetScript("OnHide", function() whereBox:Show(); header:Show(); whereFoot:Show() end)
local dHead1 = UI.Text(detail, "GameFontNormalSmall", C.accent .. "WHAT BITES HERE|r", "LEFT")
dHead1:SetPoint("TOPLEFT", 14, -58)
local dHead2 = UI.Text(detail, "GameFontNormalSmall", C.accent .. "YOUR BEST SPOTS HERE|r", "LEFT")
dHead2:SetPoint("TOPLEFT", 400, -58)

local dLeft = UI.List(detail, 22, 16, function(row)
	row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", 2, 0)
	row.name = UI.Text(row, "GameFontHighlightSmall", "", "LEFT"); row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0); row.name:SetWidth(190)
	row.pct = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT"); row.pct:SetPoint("RIGHT", -70, 0)
	row.mine = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT"); row.mine:SetPoint("RIGHT", -4, 0)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.itemID); GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end)
dLeft:SetPoint("TOPLEFT", 12, -76)
dLeft:SetSize(370, 16 * 22)

local dRight = UI.List(detail, 22, 16, function(row)
	row.name = UI.Text(row, "GameFontHighlightSmall", "", "LEFT"); row.name:SetPoint("LEFT", 2, 0); row.name:SetWidth(220)
	row.count = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT"); row.count:SetPoint("RIGHT", -4, 0)
end)
dRight:SetPoint("TOPLEFT", 398, -76)
dRight:SetSize(200, 16 * 22)
dRight:SetPoint("RIGHT", detail, "RIGHT", -12, 0)

function Finder.ShowZone(mapID)
	local w = ns.Waters[mapID]
	if not w then return end
	local log = ns.db.fishLog[mapID] or {}
	local mineTotal = itemCountsTotal(log)
	dTitle:SetText(C.gold .. ns.MapName(mapID) .. "|r")
	local parts = {}
	if w.lv ~= "" then table.insert(parts, "Levels " .. w.lv) end
	if w.full then table.insert(parts, ("no fish get away from skill %d"):format(w.full)) end
	table.insert(parts, ("%d catches recorded by Polestar players"):format(w.rec))
	if mineTotal > 0 then table.insert(parts, ("%d caught by you"):format(mineTotal)) end
	dSub:SetText(table.concat(parts, " · "))
	local left = {}
	for _, e in ipairs(w.loot) do table.insert(left, e) end
	-- Add fish you caught that the table doesn't list.
	local listed = {}
	for _, e in ipairs(w.loot) do listed[e[1]] = true end
	for id, n in pairs(log) do
		if type(id) == "number" and not listed[id] then table.insert(left, { id, 0 }) end
	end
	dLeft:SetData(left, function(row, e)
		row.itemID = e[1]
		row.icon:SetTexture(ns.ItemIcon(e[1]))
		row.name:SetText(ns.ItemQualityColor(e[1]) .. ns.ItemName(e[1]) .. "|r")
		row.pct:SetText(e[2] > 0 and (e[2] .. "%") or "-")
		local n = log[e[1]] or 0
		row.mine:SetText(n > 0 and (C.good .. n .. (mineTotal > 0 and (" (" .. math.floor(n / mineTotal * 1000 + 0.5) / 10 .. "%)") or "") .. "|r") or "")
	end)
	local spots = {}
	for sub, items in pairs(log._sub or {}) do
		table.insert(spots, { name = sub, n = itemCountsTotal(items) })
	end
	table.sort(spots, function(a, b) return a.n > b.n end)
	if #spots == 0 then spots = { { name = C.muted .. "Fish here and your spots will show up.|r", n = 0 } } end
	dRight:SetData(spots, function(row, s)
		row.name:SetText(s.name)
		row.count:SetText(s.n > 0 and s.n or "")
	end)
	detail:Show()
end

-- ---------------------------------------------------------------------------
-- This session / Lifetime / Your spots
-- ---------------------------------------------------------------------------
local function statBlock(page, y)
	local box = UI.Inset(page)
	box:SetPoint("TOPLEFT", 0, y)
	box:SetPoint("RIGHT", page, "RIGHT", 0, 0)
	box:SetHeight(56)
	box.cells = {}
	local labels = { "CATCHES", "VALUE", "PER HOUR", "TIME" }
	for i, label in ipairs(labels) do
		local l = UI.Text(box, "GameFontNormalSmall", C.accent .. label .. "|r")
		local v = UI.Text(box, "GameFontHighlightLarge", "-")
		l:SetPoint("TOP", box, "TOPLEFT", (WIDTH - NAV_W - 44) * (i - 0.5) / 4, -8)
		v:SetPoint("TOP", l, "BOTTOM", 0, -5)
		box.cells[i] = v
	end
	return box
end

local function itemTable(page, y)
	local box = UI.Inset(page)
	box:SetPoint("TOPLEFT", 0, y)
	box:SetPoint("BOTTOMRIGHT", 0, 0)
	local list = UI.List(box, 22, 15, function(row)
		row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", 4, 0)
		row.name = UI.Text(row, "GameFontHighlightSmall", "", "LEFT"); row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0); row.name:SetWidth(280)
		row.count = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT"); row.count:SetPoint("RIGHT", -170, 0)
		row.value = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT"); row.value:SetPoint("RIGHT", -6, 0)
		row:SetScript("OnEnter", function(self)
			if not self.itemID then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.itemID); GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
	end)
	list:SetPoint("TOPLEFT", 3, -3)
	list:SetPoint("BOTTOMRIGHT", -3, 3)
	return list
end

local function fillItems(list, items)
	local data = {}
	for id, n in pairs(items or {}) do
		local price = ns.Prices.Get(id) or 0
		table.insert(data, { id = id, n = n, value = price * n })
	end
	table.sort(data, function(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.n > b.n
	end)
	list:SetData(data, function(row, e)
		row.itemID = e.id
		row.icon:SetTexture(ns.ItemIcon(e.id))
		row.name:SetText(ns.ItemQualityColor(e.id) .. ns.ItemName(e.id) .. "|r")
		row.count:SetText("x" .. e.n)
		row.value:SetText(ns.FormatMoney(e.value))
	end)
end

pageTitle(sessionPage, "This session")
local sStats = statBlock(sessionPage, -30)
local sNote = UI.Text(sessionPage, "GameFontDisableSmall", "", "LEFT")
sNote:SetPoint("TOPLEFT", 0, -92)
local sItems = itemTable(sessionPage, -110)
function sessionPage:Refresh()
	local s = ns.FishSession.Get()
	if s then
		sStats.cells[1]:SetText(s.catches)
		sStats.cells[2]:SetText(ns.FormatMoney(ns.FishSession.Value(s)))
		sStats.cells[3]:SetText(ns.FormatMoney(ns.FishSession.PerHour(s)))
		sStats.cells[4]:SetText(ns.FormatDuration(ns.FishSession.Elapsed(s)))
		sNote:SetText(("Prices from %s. Items without an auction price use their vendor price.%s"):format(
			ns.Prices.LABELS[ns.Prices.ActiveSource()], (s.money or 0) > 0 and (" Includes " .. ns.FormatMoney(s.money) .. " in coins.") or ""))
		fillItems(sItems, s.items)
	else
		for i = 1, 4 do sStats.cells[i]:SetText("-") end
		sNote:SetText("No session running. Equip a fishing pole or cast to start one.")
		fillItems(sItems, {})
	end
end

pageTitle(lifetimePage, "Lifetime (this account)")
local lStats = statBlock(lifetimePage, -30)
local lNote = UI.Text(lifetimePage, "GameFontDisableSmall", "", "LEFT")
lNote:SetPoint("TOPLEFT", 0, -92)
local lItems = itemTable(lifetimePage, -110)
function lifetimePage:Refresh()
	local life = ns.db.fishLifetime
	lStats.cells[1]:SetText(life.catches)
	lStats.cells[2]:SetText(ns.FormatMoney(life.value))
	lStats.cells[3]:SetText(life.seconds > 60 and ns.FormatMoney(life.value / (life.seconds / 3600)) or "-")
	lStats.cells[4]:SetText(ns.FormatDuration(life.seconds))
	lNote:SetText(("%d finished sessions. Value is what each session was worth when it ended; the list below is priced now."):format(#ns.db.fishHistory))
	fillItems(lItems, life.items)
end

pageTitle(minePage, "Your spots")
local mNote = UI.Text(minePage, "GameFontDisableSmall", "Every fish you catch is logged by zone and sub-zone, shared by all your characters.", "LEFT")
mNote:SetPoint("TOPLEFT", 0, -30)
local mBox = UI.Inset(minePage)
mBox:SetPoint("TOPLEFT", 0, -50)
mBox:SetPoint("BOTTOMRIGHT", 0, 0)
local mList = UI.List(mBox, ROW_H, 17, function(row)
	row.zone = UI.Text(row, "GameFontHighlight", "", "LEFT"); row.zone:SetPoint("LEFT", 6, 0); row.zone:SetWidth(220)
	row.n = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT"); row.n:SetPoint("LEFT", 230, 0); row.n:SetWidth(50)
	fishIcons(row, 4)
	for i, fi in ipairs(row.fish) do fi.icon:SetPoint("LEFT", 300 + (i - 1) * 76, 0) end
	row:SetScript("OnClick", function(self) if self.mapID and ns.Waters[self.mapID] then Finder.ShowPage("where"); Finder.ShowZone(self.mapID) end end)
end)
mList:SetPoint("TOPLEFT", 3, -3)
mList:SetPoint("BOTTOMRIGHT", -3, 3)
function minePage:Refresh()
	local rows = {}
	for mapID, log in pairs(ns.db.fishLog) do
		local total = itemCountsTotal(log)
		if total > 0 then
			local fish = {}
			for id, n in pairs(log) do
				if type(id) == "number" then table.insert(fish, { id, math.floor(n / total * 1000 + 0.5) / 10 }) end
			end
			table.sort(fish, function(a, b) return a[2] > b[2] end)
			table.insert(rows, { mapID = mapID, n = total, fish = fish })
		end
	end
	table.sort(rows, function(a, b) return a.n > b.n end)
	mList:SetData(rows, function(row, r)
		row.mapID = r.mapID
		row.zone:SetText(ns.MapName(r.mapID))
		row.n:SetText(r.n)
		for i, fi in ipairs(row.fish) do
			local e = r.fish[i]
			if e then fi.icon:SetTexture(ns.ItemIcon(e[1])); fi.pct:SetText(e[2] .. "%"); fi.icon:Show(); fi.pct:Show()
			else fi.icon:Hide(); fi.pct:Hide() end
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------
-- Two columns that fit inside the page: labels wrap instead of running past the edge.
local COL_W = 290
local col1, col2 = 0, 312
local y1, y2 = 0, 0
local function place1(w, h) w:SetPoint("TOPLEFT", col1, y1); y1 = y1 - (h or 26) end
local function place2(w, h) w:SetPoint("TOPLEFT", col2, y2); y2 = y2 - (h or 26) end
local function sectionLabel(text, placer)
	local t = UI.Text(settingsPage, "GameFontNormal", C.accent .. text .. "|r", "LEFT", COL_W)
	placer(t, 20)
	return t
end
local function check(placer, label, key, onChange, tip)
	local c = UI.Check(settingsPage, label, key, onChange, tip, COL_W - 30)
	placer(c, 26)
	return c
end

sectionLabel("Fishing", place1)
check(place1, "Show the Fishing HUD when I equip a pole", "showCardOnEquip")
check(place1, "Lock the Fishing HUD", "cardLocked")
check(place1, "One key puts on my lure if it ran out", "autoLure", nil,
	"Your fishing key applies your selected lure before casting when the pole has none.")
check(place1, "One key equips my pole if needed", "autoEquipPole")
check(place1, "Loot everything I catch", "autoLoot", nil,
	"Takes every item from a fishing catch, even if the game's own auto loot is off.")
check(place1, "Turn on soft targeting while fishing", "softInteract", nil,
	"Reeling in with your fishing key uses the game's soft-target interact. This turns it on for keyboard and mouse while you fish and restores your setting afterwards.")
check(place1, "Controller: D-pad moves through lists", "gamepadNav", nil,
	"While this window is open: D-pad up/down moves, A opens, B goes back or closes, bumpers switch pages.")

local keyBtn = UI.Button(settingsPage, "Change fishing key", 150, 22)
place1(keyBtn, 28)
keyBtn:SetScript("OnClick", function() ns:Fire("SHOW_BIND_PROMPT") end)
local keyText = UI.Text(settingsPage, "GameFontHighlightSmall", "", "LEFT", COL_W - 160)
keyText:SetPoint("LEFT", keyBtn, "RIGHT", 8, 0)

local function stepper(label, get, set, minV, maxV, step, fmt, placer)
	local frame = CreateFrame("Frame", nil, settingsPage)
	frame:SetSize(COL_W, 24)
	local l = UI.Text(frame, "GameFontHighlight", label, "LEFT", COL_W - 112); l:SetPoint("LEFT", 0, 0)
	local plus = UI.Button(frame, "+", 24, 22); plus:SetPoint("RIGHT", 0, 0)
	local value = UI.Text(frame, "GameFontHighlight", "", "CENTER", 52); value:SetPoint("RIGHT", plus, "LEFT", -2, 0)
	local minus = UI.Button(frame, "-", 24, 22); minus:SetPoint("RIGHT", value, "LEFT", -2, 0)
	local function update() value:SetText(fmt(get())) end
	minus:SetScript("OnClick", function() set(math.max(minV, get() - step)); update(); ns:Fire("SETTINGS_CHANGED") end)
	plus:SetScript("OnClick", function() set(math.min(maxV, get() + step)); update(); ns:Fire("SETTINGS_CHANGED") end)
	frame:SetScript("OnShow", update)
	placer(frame, 28)
	return frame
end

-- 15 s steps up to 1 min, 1 min steps up to 5 min, 5 min steps up to 30 min.
local function autoEndStep(v, dir)
	local steps = {}
	for s = 15, 45, 15 do steps[#steps + 1] = s end
	for m = 1, 4 do steps[#steps + 1] = m * 60 end
	for m = 5, 30, 5 do steps[#steps + 1] = m * 60 end
	local idx = 1
	for i, s in ipairs(steps) do if s <= v then idx = i end end
	idx = math.min(#steps, math.max(1, idx + dir))
	return steps[idx]
end
local function fmtSeconds(v)
	if v < 60 then return v .. " sec" end
	return math.floor(v / 60) .. " min"
end
do
	local frame = CreateFrame("Frame", nil, settingsPage)
	frame:SetSize(COL_W, 24)
	local l = UI.Text(frame, "GameFontHighlight", "End session after unequip", "LEFT", COL_W - 112); l:SetPoint("LEFT", 0, 0)
	local plus = UI.Button(frame, "+", 24, 22); plus:SetPoint("RIGHT", 0, 0)
	local value = UI.Text(frame, "GameFontHighlight", "", "CENTER", 52); value:SetPoint("RIGHT", plus, "LEFT", -2, 0)
	local minus = UI.Button(frame, "-", 24, 22); minus:SetPoint("RIGHT", value, "LEFT", -2, 0)
	local function update() value:SetText(fmtSeconds(ns.db.autoEndSeconds or 15)) end
	minus:SetScript("OnClick", function() ns.db.autoEndSeconds = autoEndStep(ns.db.autoEndSeconds or 15, -1); update(); ns:Fire("SETTINGS_CHANGED") end)
	plus:SetScript("OnClick", function() ns.db.autoEndSeconds = autoEndStep(ns.db.autoEndSeconds or 15, 1); update(); ns:Fire("SETTINGS_CHANGED") end)
	frame:SetScript("OnShow", update)
	place1(frame, 28)
end
stepper("Fishing HUD size", function() return ns.db.cardScale end, function(v)
	ns.db.cardScale = math.floor(v * 10 + 0.5) / 10
	ns:OutOfCombat("cardscale", function() ns.Card.frame:SetScale(ns.db.cardScale) end)
end, 0.6, 1.6, 0.1, function(v) return math.floor(v * 100 + 0.5) .. "%" end, place1)

sectionLabel("Loud fishing", place2)
check(place2, "Loud fishing", "loud", nil,
	"While your line is in the water: sound effects at full volume, music and ambience muted, so the splash stands out. Your settings come back about 12 seconds after you stop.")
check(place2, "Mute music while fishing", "loudMuteMusic")
check(place2, "Mute ambience while fishing", "loudMuteAmbience")
check(place2, "Keep sound on in the background", "loudInBackground")
stepper("Master volume while fishing", function() return ns.db.loudMaster end, function(v) ns.db.loudMaster = math.floor(v * 10 + 0.5) / 10 end,
	0.1, 1, 0.1, function(v) return math.floor(v * 100 + 0.5) .. "%" end, place2)

function settingsPage:Refresh()
	local key = UI.KeyHint(ns.FISH_KEY_ACTION)
	keyText:SetText(key ~= "" and ("Now: " .. C.gold .. key .. "|r") or (C.warn .. "No key set|r"))
end

-- ---------------------------------------------------------------------------
-- Controller navigation (only while this window is open)
-- ---------------------------------------------------------------------------
local function activeList()
	if current == "where" then return detail:IsShown() and dLeft or whereList end
	if current == "session" then return sItems end
	if current == "lifetime" then return lItems end
	if current == "mine" then return mList end
end

local function gamepadOn()
	return ns.db.gamepadNav and C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
end

-- Controller: only while a fishing page is showing in the main window.
f:HookScript("OnGamePadButtonDown", function(self, button)
	if not current then return end
	local list = activeList()
	if button == "PADDUP" then
		if list then list:MoveSelection(-1) end
	elseif button == "PADDDOWN" then
		if list then list:MoveSelection(1) end
	elseif button == "PAD1" then
		local item = list and list:SelectedItem()
		if item and item.mapID and ns.Waters[item.mapID] then
			if current ~= "where" then Finder.ShowPage("where") end
			Finder.ShowZone(item.mapID)
		end
	elseif button == "PAD2" or button == "PADBACK" then
		if detail:IsShown() then detail:Hide() else self:Hide() end
	elseif button == "PADLSHOULDER" or button == "PADRSHOULDER" then
		local idx = 1
		for i, k in ipairs(pageOrder) do if k == current then idx = i end end
		idx = idx + (button == "PADRSHOULDER" and 1 or -1)
		if idx < 1 then idx = #pageOrder elseif idx > #pageOrder then idx = 1 end
		Finder.ShowPage(pageOrder[idx])
	end
end)

f:HookScript("OnShow", function(self)
	if self.EnableGamePadButton and not InCombatLockdown() then self:EnableGamePadButton(gamepadOn() and true or false) end
end)
f:HookScript("OnHide", function(self)
	if self.EnableGamePadButton and not InCombatLockdown() then self:EnableGamePadButton(false) end
	detail:Hide()
end)

local tick = 0
f:HookScript("OnUpdate", function(_, dt)
	tick = tick + dt
	if tick > 2 then
		tick = 0
		if current == "session" then sessionPage:Refresh() end
	end
end)

function Finder.Open(page)
	Finder.ShowPage(page or current or "where")
end
function Finder.Toggle()
	if f:IsShown() and current then f:Hide() else Finder.Open() end
end

ns:Listen("TOGGLE_FINDER", Finder.Toggle)
ns:Listen("OPEN_FINDER", Finder.Open)
ns:Listen("SETTINGS_CHANGED", function() if settingsPage:IsVisible() then settingsPage:Refresh() end end)
ns:On("UPDATE_BINDINGS", function() if settingsPage:IsVisible() then settingsPage:Refresh() end end)
-- Item names arrive from the server a moment after first use.
local namePending
ns:On("ITEM_DATA_LOAD_RESULT", function()
	if not f:IsShown() or namePending then return end
	namePending = true
	C_Timer.After(0.5, function()
		namePending = false
		if f:IsShown() and current and pages[current].Refresh then pages[current]:Refresh() end
	end)
end)

-- (The game menu entry is registered once, by the main TrepGathering window.)
