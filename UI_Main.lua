local _, ns = ...
local UI = ns.UI
local C = UI.COLORS
local P = ns.Prof
local Pl = ns.Planner

-- The main window: find where to farm a resource, sessions, lifetime and settings.

local Main = {}
ns.Main = Main

local WIDTH, HEIGHT = 860, 612
local NAV_W = 170
local CARDS_H = 50 -- profession cards along the top

local f = CreateFrame("Frame", "TrepGatheringMain", UIParent, "BackdropTemplate")
f:SetSize(WIDTH, HEIGHT)
f:SetFrameStrata("HIGH")
f:SetToplevel(true)
f:Hide()
UI.Window(f)
UI.Movable(f, "mainPos")
table.insert(UISpecialFrames, "TrepGatheringMain")
Main.frame = f

local titleIcon = f:CreateTexture(nil, "ARTWORK")
titleIcon:SetSize(24, 24)
titleIcon:SetTexture("Interface\\Icons\\Trade_Herbalism")
titleIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
local title = UI.Text(f, "GameFontNormalLarge", C.accent .. "TrepGathering|r", "LEFT")
local versionText = UI.Text(f, "GameFontDisableSmall", "v" .. ns.version, "LEFT")
local closeBtn = UI.Close(CreateFrame("Button", nil, f, "UIPanelCloseButton"))

local function layoutHeader()
	titleIcon:ClearAllPoints(); title:ClearAllPoints(); closeBtn:ClearAllPoints(); versionText:ClearAllPoints()
	if UI.SkinName() == "eui" then
		titleIcon:Hide()
		title:SetFontObject("GameFontNormal")
		title:SetPoint("LEFT", f, "TOPLEFT", 12, -12.5)
		closeBtn:SetSize(22, 22)
		closeBtn:SetPoint("TOPRIGHT", -2, -2)
	else
		titleIcon:Show()
		titleIcon:SetPoint("TOPLEFT", 14, -10)
		title:SetFontObject("GameFontNormalLarge")
		title:SetPoint("LEFT", titleIcon, "RIGHT", 8, 0)
		closeBtn:SetSize(32, 32)
		closeBtn:SetPoint("TOPRIGHT", -4, -4)
	end
	versionText:SetPoint("LEFT", title, "RIGHT", 8, -1)
end
layoutHeader()
ns:Listen("SKIN_CHANGED", layoutHeader)

-- ---------------------------------------------------------------------------
-- Profession cards: one per gathering profession you know (and Fishing), with your skill and a bar.
-- ---------------------------------------------------------------------------
local cardStrip = CreateFrame("Frame", nil, f)
cardStrip:SetPoint("TOPLEFT", 10, -42)
cardStrip:SetPoint("TOPRIGHT", -10, -42)
cardStrip:SetHeight(CARDS_H - 6)
local profCards = {}
local noProf = UI.Text(cardStrip, "GameFontDisable", "No gathering profession learned yet.", "LEFT")
noProf:SetPoint("LEFT", 8, 0)

local function profCard(i)
	if profCards[i] then return profCards[i] end
	local c = UI.Inset(cardStrip)
	c:SetHeight(CARDS_H - 6)
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(30, 30)
	c.icon:SetPoint("LEFT", 8, 0)
	c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	c.name = UI.Text(c, "GameFontNormal", "", "LEFT")
	c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 8, 1)
	c.level = UI.Text(c, "GameFontHighlight", "", "RIGHT")
	c.level:SetPoint("TOPRIGHT", -10, -7)
	c.bar = UI.Bar(CreateFrame("StatusBar", nil, c))
	c.bar:SetHeight(9)
	c.bar:SetPoint("BOTTOMLEFT", c.icon, "BOTTOMRIGHT", 8, 1)
	c.bar:SetPoint("RIGHT", c, "RIGHT", -10, 0)
	local bg = c.bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.6)
	c:EnableMouse(true)
	c:SetScript("OnEnter", function(self)
		local info = self.info
		if not info then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(info.label, 1, 0.82, 0)
		GameTooltip:AddLine(("Skill %d of %d"):format(info.rank, info.max), 1, 1, 1)
		if (info.bonus or 0) > 0 then GameTooltip:AddLine(("+%d from gear: %d in use"):format(info.bonus, info.rank + info.bonus), 0.4, 1, 0.4) end
		local nxt = ns.Trainers and ns.Trainers.Next(info.key, info.max)
		self.guideTo = nil
		if nxt then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(("Next: %s (up to %d)"):format(nxt.rank, nxt.cap), 1, 0.82, 0)
			if nxt.skill then
				local okSkill = info.rank >= nxt.skill
				local lvl = UnitLevel("player") or 1
				local okLevel = lvl >= nxt.level
				GameTooltip:AddLine(("Needs skill %s%d|r and level %s%d|r"):format(okSkill and C.good or C.warn, nxt.skill,
					okLevel and C.good or C.warn, nxt.level), 1, 1, 1)
			end
			if nxt.how then GameTooltip:AddLine(nxt.how, 1, 1, 1, true) end
			for i, e in ipairs(nxt.trainers) do
				local t = e.t
				local line = ns.Trainers.Describe(t)
				if e.d and e.d < math.huge then line = line .. (" %s(%d yd)|r"):format(C.muted, e.d) end
				GameTooltip:AddLine(line, i == 1 and 0.4 or 0.85, i == 1 and 1 or 0.85, i == 1 and 0.4 or 0.85, true)
			end
			self.guideTo = nxt.trainers[1] and nxt.trainers[1].t
			if self.guideTo then GameTooltip:AddLine("Click: arrow to " .. self.guideTo[1], 0.6, 0.6, 0.6) end
		elseif info.max >= 300 then
			GameTooltip:AddLine("Fully trained.", 0.6, 0.6, 0.6)
		end
		GameTooltip:Show()
	end)
	c:SetScript("OnLeave", GameTooltip_Hide)
	c:SetScript("OnMouseUp", function(self)
		if self.guideTo then ns.Trainers.Guide(self.guideTo) end
	end)
	profCards[i] = c
	return c
end

local FISH_ICON = "Interface\\Icons\\Trade_Fishing"
local function refreshProfCards()
	local list = {}
	for _, key in ipairs({ "h", "m", "s" }) do
		local _, s = P.Skill(key)
		if s then list[#list + 1] = { key = key, label = P.LABELS[key], icon = P.ICONS[key], rank = s.rank, max = s.max, bonus = s.mod } end
	end
	local fish = ns.Items and ns.Items.GetFishing and ns.Items.GetFishing()
	if fish then list[#list + 1] = { key = "f", label = "Fishing", icon = FISH_ICON, rank = fish.level, max = fish.max, bonus = fish.modifier } end
	noProf:SetShown(#list == 0)
	local gap = 8
	local w = (cardStrip:GetWidth() - gap * (math.max(#list, 1) - 1)) / math.max(#list, 1)
	if w <= 0 then w = 200 end
	for i, info in ipairs(list) do
		local c = profCard(i)
		c.info = info
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", (i - 1) * (w + gap), 0)
		c:SetWidth(w)
		c.icon:SetTexture(info.icon)
		c.name:SetText(info.label)
		c.level:SetText(("%d %s/ %d|r"):format(info.rank, C.muted, info.max))
		c.bar:SetMinMaxValues(0, math.max(1, info.max))
		c.bar:SetValue(math.min(info.rank, info.max))
		c:Show()
	end
	for i = #list + 1, #profCards do profCards[i]:Hide() end
end

-- ---------------------------------------------------------------------------
-- Navigation
-- ---------------------------------------------------------------------------
local nav = UI.Inset(f)
nav:SetPoint("TOPLEFT", 10, -(42 + CARDS_H))
nav:SetPoint("BOTTOMLEFT", 10, 10)
nav:SetWidth(NAV_W)

local content = CreateFrame("Frame", nil, f)
content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 12, 0)
content:SetPoint("BOTTOMRIGHT", -12, 10)

local pages, navButtons, pageOrder = {}, {}, {}
local current

-- Navigation is built from sections, so modules loaded later (Fishing) add their pages in the right place.
local SECTIONS = { { "guide", "GUIDE" }, { "gathering", "GATHERING" }, { "fishing", "FISHING" }, { "settings", "SETTINGS" } }
local navEntries = {}   -- [section] = { button, ... }
local navHeaders = {}
for _, sct in ipairs(SECTIONS) do navEntries[sct[1]] = {} end

local function layoutNav()
	local y = -10
	pageOrder = {}
	for _, sct in ipairs(SECTIONS) do
		local list = navEntries[sct[1]]
		local h = navHeaders[sct[1]]
		if #list > 0 then
			if not h then
				h = UI.Text(nav, "GameFontNormalSmall", C.accent .. sct[2] .. "|r", "LEFT")
				navHeaders[sct[1]] = h
			end
			h:ClearAllPoints(); h:SetPoint("TOPLEFT", 12, y); h:Show()
			y = y - 18
			for _, b in ipairs(list) do
				b:ClearAllPoints(); b:SetPoint("TOPLEFT", 4, y)
				y = y - 26
				if b.pageKey then pageOrder[#pageOrder + 1] = b.pageKey end
			end
			y = y - 8
		elseif h then
			h:Hide()
		end
	end
end

local function navButton(section, label, icon, onClick)
	local b = CreateFrame("Button", nil, nav)
	b:SetSize(NAV_W - 8, 24)
	local ic = b:CreateTexture(nil, "ARTWORK")
	ic:SetSize(18, 18)
	ic:SetPoint("LEFT", 8, 0)
	ic:SetTexture(icon)
	ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local t = UI.Text(b, "GameFontHighlight", label, "LEFT")
	t:SetPoint("LEFT", ic, "RIGHT", 8, 0)
	local sel = b:CreateTexture(nil, "BACKGROUND")
	sel:SetAllPoints()
	sel:SetColorTexture(0.45, 0.82, 0.37, 0.22)
	sel:Hide()
	b.sel = sel
	b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
	b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.06)
	b:SetScript("OnClick", onClick)
	table.insert(navEntries[section], b)
	layoutNav()
	return b
end

-- A page in the content area with its nav button. Main.AddPage is how other modules add pages.
local function addPage(section, key, label, icon)
	local b = navButton(section, label, icon, function() Main.ShowPage(key) end)
	b.pageKey = key
	navButtons[key] = b
	local page = CreateFrame("Frame", nil, content)
	page:SetAllPoints()
	page:Hide()
	pages[key] = page
	layoutNav()
	return page
end
Main.AddPage = addPage
Main.AddLink = function(section, label, icon, fn) return navButton(section, label, icon, fn) end
Main.frame = f

local farmPage = addPage("guide", "farm", "Find a resource", "Interface\\Icons\\INV_Misc_Map_01")
local sessionPage = addPage("gathering", "session", "This session", "Interface\\Icons\\INV_Misc_PocketWatch_01")
local lifetimePage = addPage("gathering", "lifetime", "Lifetime", "Interface\\Icons\\INV_Misc_Coin_02")
local spotsPage = addPage("gathering", "spots", "Your spots", "Interface\\Icons\\INV_Misc_Map_01")
local settingsPage = addPage("settings", "settings", "Settings", "Interface\\Icons\\Trade_Engineering")

-- Buttons at the bottom of the navigation, stacked in the order they are added (first on top).
local bottomButtons = {}
function Main.AddBottomButton(label, onClick)
	local b = UI.Button(nav, label, NAV_W - 24, 20)
	b:SetScript("OnClick", onClick)
	bottomButtons[#bottomButtons + 1] = b
	for i, btn in ipairs(bottomButtons) do
		btn:ClearAllPoints()
		btn:SetPoint("BOTTOMLEFT", 12, 6 + (#bottomButtons - i) * 24)
	end
	return b
end
Main.AddBottomButton("Gathering HUD", function() ns:Fire("TOGGLE_HUD") end)
local refreshNavSkill = refreshProfCards

function Main.ShowPage(key)
	if not pages[key] then key = "farm" end
	current = key
	for k, p in pairs(pages) do
		p:SetShown(k == key)
		navButtons[k].sel:SetShown(k == key)
	end
	if pages[key].Refresh then pages[key]:Refresh() end
	refreshNavSkill()
	ns:Fire("MAIN_PAGE", key)
end
function Main.Current() return f:IsShown() and current or nil end
function Main.PageOrder() return pageOrder end

local function pageTitle(page, text)
	local t = UI.Text(page, "GameFontNormalLarge", C.gold .. text .. "|r", "LEFT")
	t:SetPoint("TOPLEFT", 0, -2)
	return t
end

local function rowIcon(row, size)
	local ic = row:CreateTexture(nil, "ARTWORK")
	ic:SetSize(size, size)
	ic:SetPoint("LEFT", 4, 0)
	ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	return ic
end

local function fmtRate(v)
	if v >= 100 then return ("%d"):format(v) end
	if v >= 10 then return ("%.0f"):format(v) end
	return ("%.1f"):format(v)
end

-- ---------------------------------------------------------------------------
-- Find a resource
-- ---------------------------------------------------------------------------
pageTitle(farmPage, "Find a resource")
local FARM_HINT = "Pick a herb, ore or leather. Places are ranked by estimated amount per hour."
local farmHint = UI.Text(farmPage, "GameFontDisableSmall", FARM_HINT, "LEFT", 640)
local fdbWarn = UI.Text(farmPage, "GameFontNormalSmall", "", "RIGHT", 300)
fdbWarn:SetPoint("TOPRIGHT", 0, -6)
farmHint:SetPoint("TOPLEFT", 0, -26)

local search = UI.EditBox(CreateFrame("EditBox", nil, farmPage, "InputBoxTemplate"))
search:SetSize(200, 22)
search:SetPoint("TOPLEFT", 6, -46)
search:SetAutoFocus(false)
local searchHint = UI.Text(search, "GameFontDisable", "Search...", "LEFT")
searchHint:SetPoint("LEFT", 2, 0)

local profFilter = "all"
local filterButtons = {}
local function filterButton(key, label, x)
	local b = UI.Button(farmPage, label, 66, 22)
	b:SetPoint("TOPLEFT", 216 + x, -46)
	b:SetScript("OnClick", function() profFilter = key; farmPage:Refresh() end)
	filterButtons[key] = b
end
filterButton("all", "All", 0)
filterButton("h", "Herbs", 70)
filterButton("m", "Ore", 140)
filterButton("s", "Leather", 210)

local itemsInset = UI.Inset(farmPage)
itemsInset:SetPoint("TOPLEFT", 0, -76)
itemsInset:SetSize(250, 400)
local ITEM_RANGE_W = 52
local itemList = UI.List(itemsInset, 24, 16, function(row)
	row.icon = rowIcon(row, 20)
	row.prof = row:CreateTexture(nil, "ARTWORK")
	row.prof:SetSize(14, 14)
	row.prof:SetPoint("RIGHT", -2, 0)
	row.range = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT", ITEM_RANGE_W)
	row.range:SetPoint("RIGHT", row.prof, "LEFT", -4, 0)
	row.range:SetWordWrap(false)
	row.text = UI.Text(row, "GameFontHighlight", "", "LEFT")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.text:SetPoint("RIGHT", row.range, "LEFT", -4, 0)
	row.text:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		local id = self:GetParent().data[self.index]
		local t = id and Pl.ItemThresholds(id)
		if not t then return end
		local prof = Pl.ProfOfItem(id)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(ns.ItemName(id) or "", 1, 1, 1)
		GameTooltip:AddLine(P.LABELS[prof] or "", 1, 0.82, 0)
		GameTooltip:AddLine(P.ThresholdText(t, P.Skill(prof)), 1, 1, 1)
		GameTooltip:AddLine(prof == "s" and "Skill to skin the lowest beast that drops it, up to grey." or
			"Skill to gather the easiest node that gives it, up to grey.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end)
itemList:SetPoint("TOPLEFT", 6, -6)
itemList:SetPoint("BOTTOMRIGHT", -4, 6)

local placesInset = UI.Inset(farmPage)
placesInset:SetPoint("TOPLEFT", itemsInset, "TOPRIGHT", 8, 0)
placesInset:SetPoint("BOTTOMRIGHT", farmPage, "BOTTOMRIGHT", 0, 70)
local placesHead = UI.Text(placesInset, "GameFontNormal", "", "LEFT", 260)
placesHead:SetPoint("TOPLEFT", 10, -8)
placesHead:SetWordWrap(false)
placesHead:SetPoint("RIGHT", placesInset, "RIGHT", -190, 0)

local RATE_W, MINE_W, SKILL_W, SCROLL_W = 50, 44, 52, 10
local selectedItem, selectedPlace
local placeList = UI.List(placesInset, 36, 10, function(row)
	row.mine = UI.Text(row, "GameFontHighlight", "", "RIGHT", MINE_W)
	row.mine:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.rate = UI.Text(row, "GameFontNormal", "", "RIGHT", RATE_W)
	row.rate:SetPoint("RIGHT", row.mine, "LEFT", -4, 0)
	row.skill = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT", SKILL_W)
	row.skill:SetPoint("RIGHT", row.rate, "LEFT", -4, 0)
	row.skill:SetWordWrap(false)
	row.name = UI.Text(row, "GameFontHighlight", "", "LEFT")
	row.name:SetPoint("TOPLEFT", 6, -4)
	row.name:SetPoint("RIGHT", row.skill, "LEFT", -8, 0)
	row.name:SetWordWrap(false)
	row.sub = UI.Text(row, "GameFontDisableSmall", "", "LEFT")
	row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
	row.sub:SetPoint("RIGHT", row.skill, "LEFT", -8, 0)
	row.sub:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		local e = self.entry
		if not e then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(Pl.Label(e.c), 1, 1, 1)
		GameTooltip:AddLine(Pl.Detail(e.c), nil, nil, nil, true)
		local zl = ns.ZoneLevels(e.c.z)
		if e.c.kind == "beast" then
			if e.c.source == "forever" then
				GameTooltip:AddLine("Skin chance counted on WoW Forever (Drop Tables, via forever-db).", 0.4, 1, 0.4, true)
			else
				GameTooltip:AddLine("Skin chance not counted on Forever yet: Classic loot table (CMaNGOS).", 1, 0.82, 0.3, true)
			end
			if e.c.spots == "forever" then
				GameTooltip:AddLine("Spots from ForeverDB.net (foreverdb.net), including spots seen on Forever.", 0.8, 0.8, 0.8, true)
			else
				GameTooltip:AddLine("Spots from Classic data (CMaNGOS): may differ on Forever.", 1, 0.82, 0.3, true)
			end
		elseif zl then
			GameTooltip:AddLine(("Zone level %s. Not checked for dangerous camps."):format(zl), 0.8, 0.8, 0.8)
		end
		local thr = Pl.CandThresholds(e.c)
		if thr then GameTooltip:AddLine(P.LABELS[e.c.prof] .. "  " .. P.ThresholdText(thr, P.Skill(e.c.prof)), 1, 0.82, 0) end
		GameTooltip:AddLine(("%.2f per %s on average."):format(e.per, e.c.kind == "beast" and "skin" or "node"), 0.8, 0.8, 0.8)
		GameTooltip:AddLine(("Estimated %s per hour."):format(fmtRate(e.rate)), 1, 0.82, 0)
		if e.logged then GameTooltip:AddLine(("Your logged rate: %s per hour."):format(fmtRate(e.logged)), 0.4, 1, 0.4) end
		if e.note then GameTooltip:AddLine(e.note, 1, 0.3, 0.3) end
		GameTooltip:AddLine("Click to select, then Start route.", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end)
placeList:SetPoint("TOPLEFT", 6, -28)
placeList:SetPoint("BOTTOMRIGHT", -4, 6)
local colMine = UI.Text(placesInset, "GameFontDisableSmall", "you/hr", "RIGHT", MINE_W)
colMine:SetPoint("BOTTOMRIGHT", placeList, "TOPRIGHT", -(SCROLL_W + 4), 4)
local colRate = UI.Text(placesInset, "GameFontDisableSmall", "est/hr", "RIGHT", RATE_W)
colRate:SetPoint("RIGHT", colMine, "LEFT", -4, 0)
local colSkill = UI.Text(placesInset, "GameFontDisableSmall", "skill", "RIGHT", SKILL_W)
colSkill:SetPoint("RIGHT", colRate, "LEFT", -4, 0)

local startBtn = UI.Button(farmPage, "Start route", 120, 24)
startBtn:SetPoint("TOPLEFT", placesInset, "BOTTOMLEFT", 0, -8)
local mapBtn = UI.Button(farmPage, "Show on map", 120, 24)
mapBtn:SetPoint("LEFT", startBtn, "RIGHT", 6, 0)
local stopBtn = UI.Button(farmPage, "Stop route", 100, 24)
stopBtn:SetPoint("LEFT", mapBtn, "RIGHT", 6, 0)
-- Footer note across the full page width, under the item list and the buttons, so it stays
-- inside the window (it used to start under the places list and run past the right border).
local assumptions = UI.Text(farmPage, "GameFontDisableSmall", "", "LEFT")
assumptions:SetPoint("TOPLEFT", itemsInset, "BOTTOMLEFT", 2, -6)
assumptions:SetPoint("RIGHT", farmPage, "RIGHT", -4, 0)
assumptions:SetJustifyV("TOP")
assumptions:SetWordWrap(true)
if assumptions.SetMaxLines then assumptions:SetMaxLines(2) end

local function selectedEntry() return placeList:SelectedItem() end

startBtn:SetScript("OnClick", function()
	local e = selectedEntry()
	if e then ns.Route.Start(e.c.key); farmPage:Refresh() end
end)
mapBtn:SetScript("OnClick", function()
	local e = selectedEntry()
	if not e then return end
	local w = Pl.World(e.c.key)
	local map = e.c.z
	if w and w[1] then
		local m = C_Map.GetMapPosFromWorldPos(w.c, Pl.vec(w[1][1], w[1][2]))
		if m then map = m end
	end
	if not WorldMapFrame:IsShown() then ToggleWorldMap() end
	WorldMapFrame:SetMapID(map)
end)
stopBtn:SetScript("OnClick", function() ns.Route.Stop(); farmPage:Refresh() end)

local function matches(name, query)
	if query == "" then return true end
	return name and name:lower():find(query, 1, true) ~= nil
end

local function refreshPlaces()
	if not selectedItem then
		placesHead:SetText(C.muted .. "Choose an item on the left.|r")
		placeList:SetData({}, function() end)
		return
	end
	local name = ns.ItemName(selectedItem)
	placesHead:SetText(ns.ItemQualityColor(selectedItem) .. name .. "|r")
	local ranked = Pl.Rank(selectedItem)
	local active = ns.Route.Current()
	placeList:SetData(ranked, function(row, e, index)
		row.entry = e
		local mark = (active and active.key == e.c.key) and (C.good .. " (active)|r") or ""
		row.name:SetText(("%s%d.|r %s%s%s"):format(C.muted, index, e.alt and (C.muted .. "alt: |r") or "", Pl.Label(e.c), mark))
		row.sub:SetText(e.note and (C.warn .. e.note .. "|r  " .. C.muted .. Pl.Detail(e.c) .. "|r") or (C.muted .. Pl.Detail(e.c) .. "|r"))
		row.rate:SetText(fmtRate(e.rate))
		row.skill:SetText(P.RangeText(Pl.CandThresholds(e.c), P.Skill(e.c.prof)))
		if e.note then row.rate:SetTextColor(0.6, 0.6, 0.6) else row.rate:SetTextColor(1, 0.82, 0) end
		row.mine:SetText(e.logged and (C.good .. fmtRate(e.logged) .. "|r") or (C.muted .. "-|r"))
	end)
	if not placeList.selected and #ranked > 0 then placeList.selected = 1; placeList:Refresh() end
end

for _, row in ipairs(placeList.rows) do
	row:SetScript("OnClick", function(self) placeList.selected = self.index; placeList:Refresh() end)
end
for _, row in ipairs(itemList.rows) do
	row:SetScript("OnClick", function(self)
		local item = itemList.data[self.index]
		selectedItem = item
		ns.char.lastItem = item
		itemList.selected = self.index
		itemList:Refresh()
		placeList.selected = nil
		placeList.offset = 0
		refreshPlaces()
	end)
end

function farmPage:Refresh()
	fdbWarn:SetText("")
	farmHint:SetText(ns.Data.Ok() and FARM_HINT or (C.warn .. ns.Data.Message() .. "|r"))
	local query = strtrim(search:GetText() or ""):lower()
	searchHint:SetShown(search:GetText() == "" and not search:HasFocus())
	for key, b in pairs(filterButtons) do b:SetAlpha(key == profFilter and 1 or 0.6) end
	local data = {}
	for _, itemID in ipairs(Pl.Items()) do
		local prof = Pl.ProfOfItem(itemID)
		local name = ns.LoadedItemName(itemID)
		if name and (profFilter == "all" or prof == profFilter) and matches(name, query) then
			data[#data + 1] = itemID
		end
	end
	table.sort(data, function(a, b) return (ns.LoadedItemName(a) or "") < (ns.LoadedItemName(b) or "") end)
	itemList.selected = nil
	for i, id in ipairs(data) do if id == selectedItem then itemList.selected = i end end
	itemList:SetData(data, function(row, itemID)
		row.icon:SetTexture(ns.ItemIcon(itemID))
		row.text:SetText(ns.ItemQualityColor(itemID) .. (ns.ItemName(itemID) or "?") .. "|r")
		local prof = Pl.ProfOfItem(itemID)
		row.prof:SetTexture(P.ICONS[prof])
		row.range:SetText(P.RangeText(Pl.ItemThresholds(itemID), P.Skill(prof)))
	end)
	refreshPlaces()
	local speed, mode = Pl.Speed()
	assumptions:SetText(("Estimates use %s (%.1f yd/s), %d s per gather, %d s per kill (change them in Settings). Respawns and other players aren't known, so after 20 minutes on a route your own rate replaces the estimate.")
		:format(Pl.SPEED_LABELS[mode] or mode, speed, ns.db.gatherSeconds, ns.db.killSeconds))
	stopBtn:SetEnabled(ns.Route.IsActive())
end

search:SetScript("OnTextChanged", function() farmPage:Refresh() end)
search:SetScript("OnEditFocusGained", function() searchHint:Hide() end)
search:SetScript("OnEditFocusLost", function() farmPage:Refresh() end)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

-- ---------------------------------------------------------------------------
-- Session and lifetime
-- ---------------------------------------------------------------------------
local function statBlock(page)
	local t = UI.Text(page, "GameFontHighlight", "", "LEFT", 640)
	t:SetPoint("TOPLEFT", 0, -32)
	t:SetSpacing(4)
	return t
end

local function itemTable(page)
	local inset = UI.Inset(page)
	inset:SetPoint("TOPLEFT", 0, -120)
	inset:SetPoint("BOTTOMRIGHT", 0, 40)
	local list = UI.List(inset, 24, 15, function(row)
		row.icon = rowIcon(row, 20)
		row.text = UI.Text(row, "GameFontHighlight", "", "LEFT", 300)
		row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.count = UI.Text(row, "GameFontHighlight", "", "RIGHT", 60)
		row.count:SetPoint("RIGHT", -170, 0)
		row.value = UI.Text(row, "GameFontHighlight", "", "RIGHT", 150)
		row.value:SetPoint("RIGHT", -10, 0)
	end)
	list:SetPoint("TOPLEFT", 6, -6)
	list:SetPoint("BOTTOMRIGHT", -4, 6)
	return list
end

local function fillItems(list, items)
	local data = {}
	for itemID, n in pairs(items) do data[#data + 1] = { id = itemID, n = n, v = (ns.Prices.Get(itemID) or 0) * n } end
	table.sort(data, function(a, b) return a.v > b.v end)
	list:SetData(data, function(row, e)
		row.icon:SetTexture(ns.ItemIcon(e.id))
		row.text:SetText(ns.ItemQualityColor(e.id) .. (ns.ItemName(e.id) or ("item " .. e.id)) .. "|r")
		row.count:SetText("x" .. e.n)
		row.value:SetText(ns.FormatMoneyShort(e.v))
	end)
end

pageTitle(sessionPage, "This session")
local sStats = statBlock(sessionPage)
local sItems = itemTable(sessionPage)
local endBtn = UI.Button(sessionPage, "End session", 120, 24)
endBtn:SetPoint("BOTTOMLEFT", 0, 6)
endBtn:SetScript("OnClick", function() ns.Session.End("manual"); sessionPage:Refresh() end)

function sessionPage:Refresh()
	local s = ns.Session.Get()
	if not s then
		sStats:SetText(C.muted .. (ns.db.sessionAutoStart ~= false and "No session. It starts with your first herb, ore or skin, and ends after "
			or "No session. Start one from the gathering HUD or the floating button. It ends after ") ..
			ns.db.autoEndMinutes .. " idle minutes.|r")
		sItems:SetData({}, function() end)
		endBtn:Disable()
		return
	end
	endBtn:Enable()
	local parts = {}
	for key, n in pairs(s.byProf) do parts[#parts + 1] = ("%s %d"):format(P.LABELS[key], n) end
	sStats:SetText(("Time: %s%s|r    Gathers: %s%d|r (%s)\nValue: %s    Per hour: %s\nPrices: %s"):format(
		C.gold, ns.FormatDuration(ns.Session.Elapsed(s)), C.gold, s.gathers, table.concat(parts, ", "),
		ns.FormatMoney(ns.Session.Value(s)), ns.FormatMoney(ns.Session.PerHour(s)),
		ns.Prices.LABELS[ns.Prices.ActiveSource()]))
	fillItems(sItems, s.items)
end

pageTitle(lifetimePage, "Lifetime")
local lStats = statBlock(lifetimePage)
local lItems = itemTable(lifetimePage)
function lifetimePage:Refresh()
	local life = ns.db.lifetime
	local perHour = life.seconds > 60 and life.value / (life.seconds / 3600) or 0
	lStats:SetText(("Gathers: %s%d|r    Time: %s%s|r\nValue when gathered: %s    Average per hour: %s\nSessions kept: %d"):format(
		C.gold, life.gathers, C.gold, ns.FormatDuration(life.seconds), ns.FormatMoney(life.value), ns.FormatMoney(perHour),
		#ns.db.history))
	fillItems(lItems, life.items)
end

-- Your spots: where your gathering sessions started, most sessions first. The top three are marked.
pageTitle(spotsPage, "Your spots")
local spotsHint = UI.Text(spotsPage, "GameFontDisableSmall",
	"Where your gathering sessions started, most sessions first. Click a spot to open it on the map.", "LEFT", 620)
spotsHint:SetPoint("TOPLEFT", 0, -26)
local spotsHead = CreateFrame("Frame", nil, spotsPage)
spotsHead:SetPoint("TOPLEFT", 0, -46)
spotsHead:SetPoint("RIGHT", spotsPage, "RIGHT", 0, 0)
spotsHead:SetHeight(16)
local SP_COLS = { { "SESSIONS", 70, -330 }, { "GATHERS", 70, -250 }, { "PER HOUR", 100, -140 }, { "LAST", 120, -16 } }
do
	local h = UI.Text(spotsHead, "GameFontNormalSmall", C.accent .. "PLACE|r", "LEFT"); h:SetPoint("LEFT", 36, 0)
	for _, col in ipairs(SP_COLS) do
		local t = UI.Text(spotsHead, "GameFontNormalSmall", C.accent .. col[1] .. "|r", "RIGHT", col[2])
		t:SetPoint("RIGHT", spotsHead, "RIGHT", col[3], 0)
	end
end
local spotsBox = UI.Inset(spotsPage)
spotsBox:SetPoint("TOPLEFT", 0, -64)
spotsBox:SetPoint("BOTTOMRIGHT", 0, 0)
local spotsList = UI.List(spotsBox, 28, 16, function(row)
	row.mark = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.mark:SetAllPoints()
	row.mark:SetColorTexture(1, 0.82, 0, 0.10)
	row.rank = UI.Text(row, "GameFontNormal", "", "RIGHT", 22)
	row.rank:SetPoint("LEFT", 2, 0)
	row.name = UI.Text(row, "GameFontHighlight", "", "LEFT")
	row.name:SetPoint("LEFT", 32, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -400, 0)
	row.name:SetWordWrap(false)
	row.cols = {}
	for i, col in ipairs(SP_COLS) do
		local t = UI.Text(row, "GameFontHighlight", "", "RIGHT", col[2])
		t:SetPoint("RIGHT", row, "RIGHT", col[3] + 3 + 10, 0)
		row.cols[i] = t
	end
	row:SetScript("OnClick", function(self)
		if not self.spot then return end
		if not WorldMapFrame:IsShown() then ToggleWorldMap() end
		WorldMapFrame:SetMapID(self.spot.map)
	end)
end)
spotsList:SetPoint("TOPLEFT", 3, -3)
spotsList:SetPoint("BOTTOMRIGHT", -3, 3)
local spotsEmpty = UI.Text(spotsBox, "GameFontDisable", "No sessions yet. Your spots show up after your first gathering session ends.", "LEFT", 500)
spotsEmpty:SetPoint("TOPLEFT", 12, -12)

local function ago(t)
	if not t or t <= 0 then return "-" end
	local d = time() - t
	if d < 3600 then return ("%d min ago"):format(math.max(1, math.floor(d / 60))) end
	if d < 86400 then return ("%d h ago"):format(math.floor(d / 3600)) end
	return ("%d days ago"):format(math.floor(d / 86400))
end
Main.Ago = ago

function spotsPage:Refresh()
	local data = {}
	for _, e in pairs(ns.db.spots or {}) do data[#data + 1] = e end
	table.sort(data, function(a, b)
		if a.sessions ~= b.sessions then return a.sessions > b.sessions end
		return (a.last or 0) > (b.last or 0)
	end)
	spotsEmpty:SetShown(#data == 0)
	spotsList:SetData(data, function(row, e, index)
		row.spot = e
		local top = index <= 3
		row.mark:SetShown(top)
		row.rank:SetText((top and C.gold or C.muted) .. index .. ".|r")
		local zone = ns.MapName(e.map)
		row.name:SetText(e.sub ~= "" and (zone .. C.muted .. ": " .. e.sub .. "|r") or zone)
		row.cols[1]:SetText((top and C.gold or "") .. e.sessions .. (top and "|r" or ""))
		row.cols[2]:SetText(e.gathers)
		row.cols[3]:SetText(e.seconds > 60 and ns.FormatMoneyCompact(e.value / (e.seconds / 3600)) or "-")
		row.cols[4]:SetText(C.muted .. ago(e.last) .. "|r")
	end)
end

-- ---------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------
pageTitle(settingsPage, "Settings")

-- Tabs: Gathering, Fishing (added by the fishing module), General. Main.AddSettingsTab adds one.
local tabs, tabOrder, currentTab = {}, {}, nil
local function layoutTabs()
	local x = 0
	for _, key in ipairs(tabOrder) do
		local t = tabs[key]
		t.button:ClearAllPoints()
		t.button:SetPoint("TOPLEFT", settingsPage, "TOPLEFT", x, -28)
		x = x + t.button:GetWidth() + 4
	end
end
local function showTab(key)
	if not tabs[key] then key = tabOrder[1] end
	currentTab = key
	for k, t in pairs(tabs) do
		t.frame:SetShown(k == key)
		t.button:SetAlpha(k == key and 1 or 0.55)
	end
	if tabs[key].frame.Refresh then tabs[key].frame:Refresh() end
end
function Main.AddSettingsTab(key, label, order)
	local b = UI.Button(settingsPage, label, 96, 22)
	b:SetScript("OnClick", function() showTab(key) end)
	local fr = CreateFrame("Frame", nil, settingsPage)
	fr:SetPoint("TOPLEFT", 0, -58)
	fr:SetPoint("BOTTOMRIGHT", 0, 0)
	fr:Hide()
	tabs[key] = { button = b, frame = fr }
	table.insert(tabOrder, order or (#tabOrder + 1), key)
	layoutTabs()
	return fr
end
Main.ShowSettingsTab = function(key) Main.Open("settings"); showTab(key) end
local gTab = Main.AddSettingsTab("gathering", "Gathering")
local genTab = Main.AddSettingsTab("general", "General")

local COL_W = 320
local col1, col2 = 0, 340
local y1, y2 = 0, 0
local function place1(w, h) w:SetPoint("TOPLEFT", col1, y1); y1 = y1 - (h or 26) end
local function place2(w, h) w:SetPoint("TOPLEFT", col2, y2); y2 = y2 - (h or 26) end
local function section(text, placer)
	local t = UI.Text(gTab, "GameFontNormal", C.accent .. text .. "|r", "LEFT", COL_W)
	placer(t, 20)
end
local function check(placer, label, key, tip)
	placer(UI.Check(gTab, label, key, nil, tip, COL_W - 30), 26)
end
local function stepper(placer, label, key, minV, maxV, step, fmt)
	local frame = CreateFrame("Frame", nil, gTab)
	frame:SetSize(COL_W, 24)
	local l = UI.Text(frame, "GameFontHighlight", label, "LEFT", COL_W - 112); l:SetPoint("LEFT", 0, 0)
	local plus = UI.Button(frame, "+", 24, 22); plus:SetPoint("RIGHT", 0, 0)
	local value = UI.Text(frame, "GameFontHighlight", "", "CENTER", 52); value:SetPoint("RIGHT", plus, "LEFT", -2, 0)
	local minus = UI.Button(frame, "-", 24, 22); minus:SetPoint("RIGHT", value, "LEFT", -2, 0)
	local function update() value:SetText(fmt(ns.db[key])) end
	minus:SetScript("OnClick", function() ns.db[key] = math.max(minV, ns.db[key] - step); update(); ns:Fire("SETTINGS_CHANGED") end)
	plus:SetScript("OnClick", function() ns.db[key] = math.min(maxV, ns.db[key] + step); update(); ns:Fire("SETTINGS_CHANGED") end)
	frame:SetScript("OnShow", update)
	placer(frame, 28)
end
local radios = {}
local function radioGroup(placer, key, options)
	for _, o in ipairs(options) do
		local r = UI.Radio(gTab, o[2], COL_W - 30)
		r:SetSize(20, 20)
		r:SetScript("OnClick", function() ns.db[key] = o[1]; ns:Fire("SETTINGS_CHANGED"); gTab:Refresh() end)
		r.key, r.value = key, o[1]
		radios[#radios + 1] = r
		placer(r, 22)
	end
end

section("Tooltips", place1)
check(place1, "Show gathering skill on nodes and corpses", "tooltip",
	"Adds Herbalism, Mining or Skinning in its difficulty color, your skill, and the skill the node or beast needs.")
check(place1, "Also on living beasts", "tooltipLiveBeasts")
section("Tracking and minimap", place1)
check(place1, "Turn on gathering tracking automatically", "trackAuto",
	"At login, after loading screens and after you die. If you change tracking yourself, it stays that way until then.")
do
	local dd = UI.Dropdown(gTab, COL_W - 60, function() return ns.db and (ns.db.trackType or (ns.Tracking and ns.Tracking.Wanted())) or "h" end, function(v)
		ns.db.trackType = v
		ns:Fire("SETTINGS_CHANGED")
	end, { { "h", "Find Herbs" }, { "m", "Find Minerals" } })
	dd:SetPoint("TOPLEFT", col1 + 28, y1)
	y1 = y1 - 28
	gTab.trackDropdown = dd
end
check(place1, "Zoom the minimap out while gathering", "minimapZoomOut",
	"While a route or session is running. Your zoom comes back afterwards.")
section("Routes", place1)
check(place1, "Draw the route on the world map", "routeWorldMap")
check(place1, "Join the points with lines", "routeLines")
check(place1, "Show the route on the minimap", "routeMinimap")
check(place1, "Arrow to the next point in the HUD", "hudArrow")
stepper(place1, "Next point when within", "reachYards", 10, 80, 5, function(v) return v .. " yd" end)
radioGroup(place1, "arrowMode", { { "auto", "Popup arrow: TomTom if it's loaded" }, { "trep", "Popup arrow: TrepGathering's own" }, { "off", "No popup arrow" } })
check(place1, "Lock the popup arrow", "arrowLocked")

section("Estimates", place2)
radioGroup(place2, "speedMode", { { "auto", "Speed: auto (by level)" }, { "foot", "On foot" }, { "mount60", "Mount 60%" }, { "mount100", "Mount 100%" } })
stepper(place2, "Seconds per gather", "gatherSeconds", 1, 15, 1, function(v) return v .. " s" end)
stepper(place2, "Seconds per kill (Skinning)", "killSeconds", 5, 90, 5, function(v) return v .. " s" end)
stepper(place2, "Warn about areas above my level by", "maxLevelsAbove", 0, 10, 1, function(v) return "+" .. v end)
section("Sessions and HUD", place2)
check(place2, "Start a session on my first gather", "sessionAutoStart",
	"Off: sessions only start from the gathering HUD or the floating button (right-click).")
stepper(place2, "End session after idle", "autoEndMinutes", 1, 30, 1, function(v) return v .. " min" end)
radioGroup(place2, "hudShow", { { "auto", "HUD pops up with a route or session" }, { "always", "HUD always shown" }, { "never", "HUD only when I open it" } })
check(place2, "Lock the gathering HUD", "hudLocked")
check(place2, "Show the floating gathering button", "buttonShow",
	"Left-click: show or hide the gathering HUD. Right-click: start or end a session.")
check(place2, "Lock the floating button", "buttonLocked")
do
	local c = UI.Check(gTab, "Put the button on the TrepArmory bar", "buttonOnArmory", nil, nil, COL_W - 30)
	c:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("TrepArmory bar", 1, 1, 1)
		if ns.FloatButton and ns.FloatButton.ArmoryAPI() then
			GameTooltip:AddLine("Shows the gathering button on TrepArmory's Armory Bar instead of floating on its own.", nil, nil, nil, true)
		else
			GameTooltip:AddLine("Needs TrepArmory 0.2.0 or newer, loaded and enabled.", 1, 0.5, 0.25, true)
		end
		GameTooltip:Show()
	end)
	c:SetScript("OnLeave", GameTooltip_Hide)
	place2(c, 26)
	gTab.armoryCheck = c
end

function gTab:Refresh()
	for _, r in ipairs(radios) do r:SetChecked(ns.db[r.key] == r.value) end
	if self.trackDropdown then
		self.trackDropdown:Refresh()
		self.trackDropdown:SetEnabled(ns.db.trackAuto)
	end
	if self.armoryCheck then
		local ok = ns.FloatButton and ns.FloatButton.ArmoryAPI() ~= nil
		self.armoryCheck:SetEnabled(ok and true or false)
		self.armoryCheck:SetAlpha(ok and 1 or 0.5)
	end
end
ns:Listen("SETTINGS_CHANGED", function() if gTab:IsVisible() then gTab:Refresh() end end)

-- General tab: look and item values (shared by gathering and fishing).
do
	local W2 = 320
	local gy = 0
	local function gplace(w, h, x) w:SetPoint("TOPLEFT", x or 0, gy); gy = gy - (h or 26) end
	local function gsection(text) gplace(UI.Text(genTab, "GameFontNormal", C.accent .. text .. "|r", "LEFT", W2), 20) end
	gsection("Look")
	local skinButtons = {}
	for _, o in ipairs({ { "auto", "Automatic (EllesmereUI if it's loaded)" }, { "forever", "WoW Forever" }, { "eui", "EllesmereUI" } }) do
		local r = UI.Radio(genTab, o[2], W2 - 30)
		r:SetScript("OnClick", function() ns.db.skin = o[1]; genTab:Refresh() end)
		skinButtons[o[1]] = r
		gplace(r, 22)
	end
	local reloadBtn = UI.Button(genTab, "Reload UI", 90, 22)
	gplace(reloadBtn, 30)
	reloadBtn:SetScript("OnClick", function() if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end end)
	local skinNote = UI.Text(genTab, "GameFontDisableSmall", "", "LEFT", W2 - 100)
	skinNote:SetPoint("LEFT", reloadBtn, "RIGHT", 8, 0)
	gsection("Item values")
	local priceButtons = {}
	for _, o in ipairs({ { "auto", "Automatic (first one installed)" }, { "goldwright", "Goldwright" },
		{ "tsm", "TradeSkillMaster" }, { "auctionator", "Auctionator" }, { "vendor", "Vendor price only" } }) do
		local r = UI.Radio(genTab, o[2], W2 - 30)
		r:SetScript("OnClick", function() ns.db.priceSource = o[1]; ns:Fire("SETTINGS_CHANGED"); genTab:Refresh() end)
		priceButtons[o[1]] = r
		gplace(r, 22)
	end
	local tsmLabel = UI.Text(genTab, "GameFontHighlightSmall", "TSM price:", "LEFT")
	tsmLabel:SetPoint("TOPLEFT", 0, gy - 6)
	local tsmBox = UI.EditBox(CreateFrame("EditBox", nil, genTab, "InputBoxTemplate"))
	tsmBox:SetSize(W2 - 76, 20)
	tsmBox:SetPoint("TOPLEFT", 70, gy - 2)
	tsmBox:SetAutoFocus(false)
	tsmBox:SetFontObject("GameFontHighlightSmall")
	tsmBox:SetScript("OnEnterPressed", function(self) ns.db.tsmPriceString = self:GetText(); self:ClearFocus(); ns:Fire("SETTINGS_CHANGED") end)
	tsmBox:SetScript("OnEscapePressed", function(self) self:SetText(ns.db.tsmPriceString or ""); self:ClearFocus() end)
	gy = gy - 30
	local priceStatus = UI.Text(genTab, "GameFontDisableSmall", "", "LEFT", W2)
	gplace(priceStatus, 34)
	local resetPos = UI.Button(genTab, "Reset window positions", 170, 22)
	gplace(resetPos, 30)
	resetPos:SetScript("OnClick", function()
		ns.char.mainPos, ns.char.hudPos, ns.char.cardPos = nil, nil, nil
		if ns.FloatButton then ns.FloatButton.ResetPosition() end
		ns.char.arrowPos = nil
		if ns.Arrow and ns.Arrow.frame:IsShown() then UI.RestorePosition(ns.Arrow.frame, "arrowPos", { "CENTER", UIParent, "CENTER", 0, 180 }) end
		UI.RestorePosition(f, "mainPos", { "CENTER", UIParent, "CENTER", 0, 0 })
		if ns.HUD then UI.RestorePosition(ns.HUD.frame, "hudPos", { "TOP", UIParent, "TOP", 0, -140 }) end
		if ns.Card and ns.Card.frame then
			ns:OutOfCombat("cardpos", function() UI.RestorePosition(ns.Card.frame, "cardPos", { "CENTER", UIParent, "CENTER", 320, 60 }) end)
		end
	end)
	local credits = UI.Text(genTab, "GameFontDisableSmall",
		"Farming places (herb and ore routes, beasts to skin) come from the TrepDB addon, which credits its sources: " ..
		"Data from ForeverDB.net (https://foreverdb.net), Polestar (GPL-3.0), Drop Tables contributors " ..
		"(github.com/valcheffnet/DropTables, CC BY-SA 4.0) via forever-db, and CMaNGOS classic-db (GPL-3.0). " ..
		"Fishing waters: Polestar (GPL-3.0). Skill thresholds: warcraft.wiki.gg (CC BY-SA 4.0). Lure and food bonuses: Icy Veins.", "LEFT", 300)
	credits:SetPoint("TOPLEFT", 340, 0)
	function genTab:Refresh()
		for k, b in pairs(priceButtons) do b:SetChecked(k == ns.db.priceSource) end
		for k, b in pairs(skinButtons) do b:SetChecked(k == (ns.db.skin or "auto")) end
		skinButtons.eui:SetEnabled(UI.EUIAvailable())
		local want = ns.db.skin or "auto"
		local wanted = (want == "eui" or (want == "auto" and UI.EUIAvailable())) and "eui" or "forever"
		if wanted ~= UI.SkinName() then skinNote:SetText(C.warn .. "Reload to switch the look.|r")
		else skinNote:SetText(UI.EUIAvailable() and "" or (C.muted .. "EllesmereUI not loaded.|r")) end
		tsmBox:SetText(ns.db.tsmPriceString or "")
		local found = {}
		found[#found + 1] = "Goldwright " .. (ns.Prices.HasGoldwright() and (C.good .. "found|r") or (C.muted .. "not loaded|r"))
		found[#found + 1] = "TSM " .. (ns.Prices.HasTSM() and (C.good .. "found|r") or (C.muted .. "not loaded|r"))
		found[#found + 1] = "Auctionator " .. (ns.Prices.HasAuctionator() and (C.good .. "found|r") or (C.muted .. "not loaded|r"))
		priceStatus:SetText(table.concat(found, ", ") .. ". Using: " .. ns.Prices.LABELS[ns.Prices.ActiveSource()] .. ".")
	end
end

function settingsPage:Refresh() showTab(currentTab or "gathering") end

-- ---------------------------------------------------------------------------
-- Open, close, refresh
-- ---------------------------------------------------------------------------
f:SetScript("OnShow", function(self)
	UI.RestorePosition(self, "mainPos", { "CENTER", UIParent, "CENTER", 0, 0 })
	if not selectedItem and ns.char.lastItem then selectedItem = ns.char.lastItem end
	Main.ShowPage(current or "farm")
end)

local tick = 0
f:SetScript("OnUpdate", function(_, dt)
	tick = tick + dt
	if tick > 2 then
		tick = 0
		if current == "session" then sessionPage:Refresh() end
	end
end)

function Main.Open(page, query)
	if page then current = page end
	if query then search:SetText(query) end
	if f:IsShown() then Main.ShowPage(current) else f:Show() end
end
function Main.Toggle()
	if f:IsShown() then f:Hide() else f:Show() end
end

ns:Listen("TOGGLE_MAIN", Main.Toggle)
ns:Listen("OPEN_MAIN", Main.Open)
ns:Listen("SKILLS_CHANGED", function() if f:IsShown() then refreshNavSkill() end end)
ns:Listen("SKILL_CHANGED", function() if f:IsShown() then C_Timer.After(0.2, refreshNavSkill) end end)
cardStrip:SetScript("OnSizeChanged", function() refreshProfCards() end)
ns:Listen("ROUTE_CHANGED", function() if f:IsShown() and current == "farm" then farmPage:Refresh() end end)

local namePending
ns:On("ITEM_DATA_LOAD_RESULT", function()
	if not f:IsShown() or namePending then return end
	namePending = true
	C_Timer.After(0.5, function()
		namePending = false
		if f:IsShown() and current and pages[current].Refresh then pages[current]:Refresh() end
	end)
end)

ns:Listen("LOGIN", function()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local panel = CreateFrame("Frame")
	local t = UI.Text(panel, "GameFontNormalLarge", "TrepGathering", "LEFT"); t:SetPoint("TOPLEFT", 16, -16)
	local b = UI.Button(panel, "Open TrepGathering settings", 220, 26); b:SetPoint("TOPLEFT", 16, -50)
	b:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
		Main.Open("settings")
	end)
	pcall(function()
		Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "TrepGathering"))
	end)
end)

ns:Listen("LOGIN", function() if not ns.Data.Ok() then ns:Print(ns.Data.Message()) end end)
