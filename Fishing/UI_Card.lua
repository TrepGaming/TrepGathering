local _, ns = ...
if ns.fishingOff then return end
local UI = ns.UI
local C = UI.COLORS

local Card = {}
ns.Card = Card

local WIDTH, HEIGHT = 396, 470
local ICON = 40
local LIST_ROWS = 6

local card = CreateFrame("Frame", "TGFishCard", UIParent, "BackdropTemplate")
card:SetSize(WIDTH, HEIGHT)
card:SetFrameStrata("MEDIUM")
card:Hide()
UI.Window(card)
UI.Movable(card, "cardPos", "cardLocked")
Card.frame = card

-- ---------------------------------------------------------------------------
-- Header
-- ---------------------------------------------------------------------------
local headerIcon = card:CreateTexture(nil, "ARTWORK")
headerIcon:SetSize(26, 26)
headerIcon:SetPoint("TOPLEFT", 12, -10)
headerIcon:SetTexture("Interface\\Icons\\Trade_Fishing")
headerIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

local title = UI.Text(card, "GameFontNormalLarge", C.accent .. "Fishing HUD|r", "LEFT")
title:SetPoint("LEFT", headerIcon, "RIGHT", 8, 0)

local close = UI.Close(CreateFrame("Button", nil, card, "UIPanelCloseButton"))
close:SetPoint("TOPRIGHT", -4, -4)
close:SetScript("OnClick", function() Card.manual = false; Card.Hide() end)

local function headerButton(texture, tip, onClick)
	local b = CreateFrame("Button", nil, card)
	b:SetSize(22, 22)
	b:SetNormalTexture(texture)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(tip, 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local settingsBtn = headerButton("Interface\\Icons\\Trade_Engineering", "Settings", function() ns:Fire("OPEN_FINDER", "settings") end)
local lockBtn = UI.LockButton(card, "cardLocked", "Fishing HUD")

-- Header placement per skin. EllesmereUI draws a 25px dark title bar, so the title and the
-- header buttons sit inside it; the WoW Forever skin has a taller stone header.
local function layoutHeader()
	headerIcon:ClearAllPoints(); title:ClearAllPoints(); close:ClearAllPoints(); settingsBtn:ClearAllPoints(); lockBtn:ClearAllPoints()
	if UI.SkinName() == "eui" then
		headerIcon:Hide()
		title:SetFontObject("GameFontNormal")
		title:SetPoint("TOPLEFT", 10, -6)
		close:SetSize(22, 22)
		close:SetPoint("TOPRIGHT", -2, -2)
		settingsBtn:SetSize(17, 17)
		settingsBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
		lockBtn:SetSize(16, 16)
		lockBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -4, 0)
	else
		headerIcon:Show()
		headerIcon:SetPoint("TOPLEFT", 12, -10)
		title:SetFontObject("GameFontNormalLarge")
		title:SetPoint("LEFT", headerIcon, "RIGHT", 8, 0)
		close:SetSize(32, 32)
		close:SetPoint("TOPRIGHT", -4, -4)
		settingsBtn:SetSize(22, 22)
		settingsBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
		lockBtn:SetSize(20, 20)
		lockBtn:SetPoint("RIGHT", settingsBtn, "LEFT", -4, 0)
	end
end
layoutHeader()
ns:Listen("SKIN_CHANGED", layoutHeader)

-- ---------------------------------------------------------------------------
-- Action buttons
-- ---------------------------------------------------------------------------
local function tip(btn, titleText, bodyFn)
	btn:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(titleText, 1, 1, 1)
		local body = bodyFn and bodyFn(self)
		if body then GameTooltip:AddLine(body, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	btn:HookScript("OnLeave", GameTooltip_Hide)
end

local buttons = {}
local function placeButton(b, index)
	local spacing = (WIDTH - 24) / 6
	b:SetPoint("TOP", card, "TOPLEFT", 12 + spacing * (index - 0.5), -52)
end

-- Cast (same logic as the one key)
local castBtn = ns.Secure.CreateFishButton("TGFishCardCast", card)
UI.StyleIconButton(castBtn, ICON, "Cast")
placeButton(castBtn, 1)
tip(castBtn, "Cast", function(self)
	local action = ns.Secure.NextFishAction()
	local lines = {
		equip = "Next press: equip your fishing pole.",
		lure = "Next press: put your lure on the pole.",
		cast = "Next press: cast.",
		busy = "Wait for the current cast to finish.",
	}
	return (lines[action] or "Learn Fishing first.") .. "\nWith your fishing key, pressing again while the bobber is out reels in."
end)
buttons.cast = castBtn

-- Lure
local lureBtn = ns.Secure.CreateLureButton("TGFishCardLure", card)
UI.StyleIconButton(lureBtn, ICON, "Lure")
placeButton(lureBtn, 2)
tip(lureBtn, "Lure", function()
	local l = ns.Items.SelectedLure()
	if not l then return "No lures in your bags." end
	local onPole, expires = ns.Items.HasLureOnPole()
	local s = ("%s (+%d)\nClick to put it on your pole."):format(ns.ItemName(l.id), l.bonus)
	if onPole and expires then s = s .. ("\nLure active: %s left."):format(ns.FormatDuration(expires / 1000)) end
	if #ns.Items.lures > 1 then s = s .. "\nHover to choose another lure." end
	return s
end)
buttons.lure = lureBtn

-- Food
local foodBtn = ns.Secure.CreateFoodButton("TGFishCardFood", card)
UI.StyleIconButton(foodBtn, ICON, "Food")
placeButton(foodBtn, 3)
tip(foodBtn, "Fishing food", function()
	local f = ns.Items.SelectedFood()
	if not f then return "No fishing food in your bags." end
	local s = ("%s (+%d Fishing)\nClick to eat."):format(ns.ItemName(f.id), f.bonus)
	if #ns.Items.foods > 1 then s = s .. "\nHover to choose another food." end
	return s
end)
buttons.food = foodBtn

-- Weapons / pole
local weaponBtn = ns.Secure.CreateWeaponButton("TGFishCardWeapons", card)
UI.StyleIconButton(weaponBtn, ICON, "Weapons")
placeButton(weaponBtn, 4)
tip(weaponBtn, "Combat", function(self)
	if self.mode == "pole" then return "Equip your fishing pole again." end
	return "Put your weapons back on. Works in combat too; your fishing key does the same if pressed in combat."
end)
buttons.weapons = weaponBtn

-- Loud toggle (not secure)
local loudBtn = CreateFrame("Button", nil, card)
UI.StyleIconButton(loudBtn, ICON, "Loud")
placeButton(loudBtn, 5)
loudBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Horn_01")
loudBtn:SetScript("OnClick", function()
	ns.db.loud = not ns.db.loud
	ns:Fire("SETTINGS_CHANGED")
end)
tip(loudBtn, "Loud fishing", function()
	return (ns.db.loud and "On" or "Off") .. ": turns sound effects to full and mutes music and ambience while your line is in the water, so the splash is easy to hear."
end)
buttons.loud = loudBtn

-- Fish finder (not secure)
local guideBtn = CreateFrame("Button", nil, card)
UI.StyleIconButton(guideBtn, ICON, "Finder")
placeButton(guideBtn, 6)
guideBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
guideBtn:SetScript("OnClick", function() ns:Fire("OPEN_FINDER", "where") end)
tip(guideBtn, "Fish finder", function() return "Where each fish is most common, chances per catch, and your own spots." end)
buttons.guide = guideBtn

-- ---------------------------------------------------------------------------
-- Flyouts for lure and food choice
-- ---------------------------------------------------------------------------
local FLYOUT_MAX = 8
local function makeFlyout(kind, anchorBtn)
	local fly = CreateFrame("Frame", nil, card, "BackdropTemplate")
	UI.Panel(fly)
	fly:SetFrameStrata("DIALOG")
	fly:Hide()
	fly.entries = {}
	for i = 1, FLYOUT_MAX do
		local name = "TGFishFly" .. kind .. i
		local e = (kind == "lure") and ns.Secure.CreateLureButton(name, fly, 0) or ns.Secure.CreateFoodButton(name, fly, 0)
		UI.StyleIconButton(e, 34)
		e:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 40)
		e.text = UI.Text(e, "GameFontHighlightSmall", "", "LEFT")
		e.text:SetPoint("LEFT", e, "RIGHT", 8, 0)
		e.text:SetWidth(170)
		e:HookScript("PostClick", function(self)
			if kind == "lure" then ns.char.preferredLure = self.itemID else ns.char.preferredFood = self.itemID end
			fly:Hide()
			ns.Secure.RefreshAll()
			Card.Refresh()
		end)
		fly.entries[i] = e
	end
	fly:SetScript("OnUpdate", function(self)
		if InCombatLockdown() then return end
		if not self:IsMouseOver(8, -8, -8, 8) and not anchorBtn:IsMouseOver() then self:Hide() end
	end)
	function fly:Open()
		if InCombatLockdown() then return end
		local list = (kind == "lure") and ns.Items.lures or ns.Items.foods
		if #list < 2 then return end
		local n = math.min(#list, FLYOUT_MAX)
		for i = 1, FLYOUT_MAX do
			local e, item = self.entries[i], list[i]
			if item and i <= n then
				ns.Secure.SetFixedItem(e, kind, item.id)
				e.icon:SetTexture(ns.ItemIcon(item.id))
				e.count:SetText(item.count > 1 and item.count or "")
				e.text:SetText(("%s\n%s+%d|r"):format(ns.ItemName(item.id), C.good, item.bonus))
				e:Show()
			else
				e:Hide()
			end
		end
		self:SetSize(230, 16 + n * 40)
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", -6, -18)
		self:Show()
	end
	anchorBtn:HookScript("OnEnter", function() fly:Open() end)
	return fly
end
local lureFly = makeFlyout("lure", lureBtn)
local foodFly = makeFlyout("food", foodBtn)

-- ---------------------------------------------------------------------------
-- Skill, zone, stats
-- ---------------------------------------------------------------------------
local skillText = UI.Text(card, "GameFontNormal", "", "LEFT", WIDTH - 28)
skillText:SetPoint("TOPLEFT", 14, -134)
local skillBar = CreateFrame("StatusBar", nil, card)
skillBar:SetPoint("TOPLEFT", skillText, "BOTTOMLEFT", 0, -4)
skillBar:SetPoint("RIGHT", card, "RIGHT", -14, 0)
skillBar:SetHeight(8)
UI.Bar(skillBar)
local skillBg = skillBar:CreateTexture(nil, "BACKGROUND")
skillBg:SetAllPoints()
skillBg:SetColorTexture(1, 1, 1, 0.08)

local zoneText = UI.Text(card, "GameFontHighlightSmall", "", "LEFT")
zoneText:SetPoint("TOPLEFT", skillBar, "BOTTOMLEFT", 0, -6)
zoneText:SetPoint("RIGHT", card, "RIGHT", -14, 0)
zoneText:SetWordWrap(true)
zoneText:SetHeight(28)
zoneText:SetMaxLines(2)
zoneText:SetJustifyV("TOP")

local stats = UI.Inset(card)
stats:SetPoint("TOPLEFT", zoneText, "BOTTOMLEFT", -2, -4)
stats:SetPoint("RIGHT", card, "RIGHT", -12, 0)
stats:SetHeight(50)
local statCells = {}
for i, label in ipairs({ "CATCHES", "VALUE", "PER HOUR" }) do
	local l = UI.Text(stats, "GameFontNormalSmall", C.accent .. label .. "|r")
	local v = UI.Text(stats, "GameFontHighlightLarge", "0")
	local x = (i - 0.5) / 3
	l:SetPoint("TOP", stats, "TOPLEFT", (WIDTH - 24) * x, -7)
	v:SetPoint("TOP", l, "BOTTOM", 0, -4)
	statCells[i] = v
end
local sourceText = UI.Text(card, "GameFontDisableSmall", "", "RIGHT")
sourceText:SetPoint("TOPRIGHT", stats, "BOTTOMRIGHT", -2, -2)

-- ---------------------------------------------------------------------------
-- Catch list
-- ---------------------------------------------------------------------------
local listLabel = UI.Text(card, "GameFontNormalSmall", C.accent .. "CAUGHT THIS SESSION|r", "LEFT")
listLabel:SetPoint("TOPLEFT", stats, "BOTTOMLEFT", 2, -4)

local listBox = UI.Inset(card)
listBox:SetPoint("TOPLEFT", listLabel, "BOTTOMLEFT", -2, -3)
listBox:SetPoint("RIGHT", card, "RIGHT", -12, 0)
listBox:SetHeight(LIST_ROWS * 20 + 6)

local catchList = UI.List(listBox, 20, LIST_ROWS, function(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 4, 0)
	row.name = UI.Text(row, "GameFontHighlightSmall", "", "LEFT")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -90, 0)
	row.value = UI.Text(row, "GameFontHighlightSmall", "", "RIGHT")
	row.value:SetPoint("RIGHT", -4, 0)
	row:SetScript("OnEnter", function(self)
		if not self.itemID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
end)
catchList:SetPoint("TOPLEFT", 3, -3)
catchList:SetPoint("BOTTOMRIGHT", -3, 3)
local emptyText = UI.Text(listBox, "GameFontDisableSmall", "Nothing caught yet.")
emptyText:SetPoint("CENTER")

-- ---------------------------------------------------------------------------
-- Footer
-- ---------------------------------------------------------------------------
local endBtn = UI.Button(card, "End session", 110, 22)
endBtn:ClearAllPoints()
endBtn:SetPoint("BOTTOMRIGHT", -12, 12)
endBtn:SetScript("OnClick", function() ns.FishSession.End("manual") end)

-- Footer sits under the catch list, never on top of it.
local timerText = UI.Text(card, "GameFontHighlightSmall", "", "LEFT", WIDTH - 28)
timerText:SetPoint("TOPLEFT", listBox, "BOTTOMLEFT", 2, -6)
local hintText = UI.Text(card, "GameFontDisableSmall", "", "LEFT", WIDTH - 150)
hintText:SetPoint("TOPLEFT", timerText, "BOTTOMLEFT", 0, -6)

-- ---------------------------------------------------------------------------
-- Refresh
-- ---------------------------------------------------------------------------
local function setItemButton(b, entry)
	if entry then
		b.icon:SetTexture(ns.ItemIcon(entry.id))
		b.count:SetText(entry.count)
		UI.SetDesaturated(b, false)
	else
		b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
		b.count:SetText("")
		UI.SetDesaturated(b, true)
	end
end

local function zoneSummary()
	local mapID = ns.CurrentWaterMap()
	local w = mapID and ns.Waters[mapID]
	local name = mapID and ns.MapName(mapID) or (GetRealZoneText() or "")
	if not w then return ("%s%s:|r no catch data for this zone yet."):format(C.gold, name) end
	local parts = {}
	for i = 1, math.min(3, #w.loot) do
		local id, pct = w.loot[i][1], w.loot[i][2]
		table.insert(parts, ("%s %s%s%%|r"):format(ns.ItemName(id), C.muted, pct))
	end
	local fish = ns.Items.GetFishing()
	local warn = ""
	if fish and w.full and (fish.level + fish.modifier) < w.full then
		warn = ("  %s(fish can get away below %d)|r"):format(C.warn, w.full)
	end
	return ("%s%s:|r %s%s"):format(C.gold, name, table.concat(parts, ", "), warn)
end

-- Each part refreshes on its own, so one problem can't blank the rest of the card.
local function safely(where, fn)
	local ok, err = pcall(fn)
	if not ok then ns:ReportError("card " .. where, err) end
end

local function num(v)
	if v == nil or ns.IsSecret(v) then return nil end
	return tonumber(v)
end

function Card.Refresh()
	if not card:IsShown() then return end
	local fish
	safely("skill data", function() fish = ns.Items.GetFishing() end)
	safely("cast", function()
		local tex = fish and fish.spellID and C_Spell.GetSpellTexture(fish.spellID)
		castBtn.icon:SetTexture(tex or "Interface\\Icons\\Trade_Fishing")
		castBtn.hint:SetText(UI.KeyHint(ns.FISH_KEY_ACTION))
	end)
	safely("lure", function()
		setItemButton(lureBtn, ns.Items.SelectedLure())
		local onPole = ns.Items.HasLureOnPole()
		lureBtn.badge:SetText(onPole and (C.good .. "ON|r") or "")
		lureBtn.hint:SetText(UI.KeyHint("CLICK TGFishKeyLure:LeftButton"))
	end)
	safely("food", function()
		setItemButton(foodBtn, ns.Items.SelectedFood())
		foodBtn.hint:SetText(UI.KeyHint("CLICK TGFishKeyFood:LeftButton"))
	end)
	safely("weapons", function()
		local w = ns.char.lastWeapons or {}
		local showID = (weaponBtn.mode == "pole") and ns.char.lastPole or w[ns.INVSLOT_MAIN]
		local tex = showID and C_Item.GetItemIconByID(showID)
		weaponBtn.icon:SetTexture(tex or "Interface\\Icons\\INV_Sword_04")
		weaponBtn.label:SetText(weaponBtn.mode == "pole" and "Pole" or "Weapons")
		weaponBtn.hint:SetText(UI.KeyHint("CLICK TGFishKeyWeapons:LeftButton"))
	end)
	safely("loud", function()
		UI.SetDesaturated(loudBtn, not ns.db.loud)
		loudBtn.badge:SetText(ns.db.loud and (C.good .. "ON|r") or "")
	end)
	safely("skill", function()
		local level, maxLevel, modifier = fish and num(fish.level), fish and num(fish.max), fish and num(fish.modifier) or 0
		if fish and level and maxLevel then
			local bonus = modifier > 0 and (" " .. C.good .. "(+" .. modifier .. ")|r") or ""
			skillText:SetText(C.gold .. fish.rank .. "|r  " .. level .. bonus .. " / " .. maxLevel)
			skillBar:SetMinMaxValues(0, math.max(1, maxLevel))
			skillBar:SetValue(level)
		elseif fish then
			skillText:SetText(C.gold .. (fish.rank or "Fishing") .. "|r")
			skillBar:SetMinMaxValues(0, 1)
			skillBar:SetValue(0)
		else
			skillText:SetText(C.warn .. "Fishing not learned. Visit a fishing trainer.|r")
			skillBar:SetMinMaxValues(0, 1)
			skillBar:SetValue(0)
		end
	end)
	safely("zone", function() zoneText:SetText(zoneSummary()) end)
	safely("session", Card.RefreshSession)
end

function Card.RefreshSession()
	if not card:IsShown() then return end
	local s = ns.FishSession.Get()
	if s then
		statCells[1]:SetText(s.catches)
		statCells[2]:SetText(ns.FormatMoneyShort(ns.FishSession.Value(s)))
		statCells[3]:SetText(ns.FormatMoneyShort(ns.FishSession.PerHour(s)))
		local data = {}
		for _, e in ipairs(s.recent) do table.insert(data, e) end
		catchList:SetData(data, function(row, e)
			row.itemID = e.id
			row.icon:SetTexture(ns.ItemIcon(e.id))
			row.name:SetText(("%s%s|r x%d"):format(ns.ItemQualityColor(e.id), ns.ItemName(e.id), e.n))
			row.value:SetText(ns.FormatMoneyShort((ns.Prices.Get(e.id) or 0) * e.n))
		end)
		emptyText:SetShown(#data == 0)
		local auto = ns.FishSession.SecondsUntilAutoEnd()
		if auto then
			timerText:SetText(("%sSession %s|r  %sauto-ends in %s|r"):format(C.muted, ns.FormatDuration(ns.FishSession.Elapsed(s)), C.warn, ns.FormatDuration(auto)))
		else
			timerText:SetText(("%sSession %s|r"):format(C.muted, ns.FormatDuration(ns.FishSession.Elapsed(s))))
		end
	else
		for i = 1, 3 do statCells[i]:SetText(i == 1 and "0" or ns.FormatMoneyShort(0)) end
		catchList:SetData({})
		emptyText:SetShown(true)
		timerText:SetText(C.muted .. "No session running. Equip a pole or cast to start.|r")
	end
	sourceText:SetText("Prices: " .. (ns.Prices.LABELS[ns.Prices.ActiveSource()] or "Vendor"))
	local key = UI.KeyHint(ns.FISH_KEY_ACTION)
	if key ~= "" then
		hintText:SetText(("Press %s to cast, again when it splashes."):format(C.gold .. key .. "|r"))
	else
		hintText:SetText("Set a fishing key with /trep key.")
	end
end

-- ---------------------------------------------------------------------------
-- Show / hide (the card holds secure buttons, so it can only change outside combat)
-- ---------------------------------------------------------------------------
function Card.Show()
	ns:OutOfCombat("cardshow", function()
		UI.RestorePosition(card, "cardPos", { "CENTER", UIParent, "CENTER", 320, 60 })
		card:SetScale(ns.db.cardScale or 1)
		card:Show()
		Card.Refresh()
	end)
end

function Card.Hide()
	ns:OutOfCombat("cardshow", function() card:Hide() end)
end

-- Opened by hand (button, /tg fish, key binding): stays open until closed by hand. Opened because
-- a pole was equipped: closes again when the pole comes off. The fishing session itself keeps
-- running in the background until its idle timeout (Settings).
Card.manual = false
function Card.Toggle()
	if card:IsShown() then Card.manual = false; Card.Hide() else Card.manual = true; Card.Show() end
end

local elapsed = 0
card:SetScript("OnUpdate", function(_, dt)
	elapsed = elapsed + dt
	if elapsed >= 1 then
		elapsed = 0
		Card.RefreshSession()
	end
end)
card:SetScript("OnShow", function() Card.Refresh() end)
UI.Stackable(card)   -- after OnShow is set: the last HUD opened or clicked draws on top

ns:Listen("TOGGLE_CARD", Card.Toggle)
ns:Listen("POLE_EQUIPPED", function()
	if ns.db.showCardOnEquip then Card.Show() end
end)
ns:Listen("POLE_UNEQUIPPED", function()
	if not Card.manual then Card.Hide() end
end)
ns:Listen("FISH_SESSION_ENDED", function()
	if not Card.manual and not ns.Items.IsPoleEquipped() then Card.Hide() end
end)
ns:Listen("FISH_SESSION_UPDATED", Card.RefreshSession)
for _, msg in ipairs({ "BAGS_SCANNED", "GEAR_CHANGED", "SKILL_CHANGED", "SETTINGS_CHANGED" }) do
	ns:Listen(msg, function() C_Timer.After(0.1, Card.Refresh) end)
end
ns:On("ZONE_CHANGED_NEW_AREA", function() Card.Refresh() end)
ns:On("UPDATE_BINDINGS", function() Card.Refresh() end)
