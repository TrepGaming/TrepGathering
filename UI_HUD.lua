local _, ns = ...
local UI = ns.UI
local C = UI.COLORS
local P = ns.Prof
local Pl = ns.Planner

-- Movable HUD: the active route with an arrow to the next point, the session (manual start/stop,
-- totals per trained profession, value and gold per hour), a scrollable log of every gather with
-- each item's value, and your gathering skills. Shows while a route or session runs
-- (Settings: always / never), or with /tg hud. The key in the title bar locks it in place.

local H = {}
ns.HUD = H

local W, PAD, BAR = 310, 12, 25   -- BAR: the title bar (EllesmereUI's shell draws a 25px dark bar)
local LOG_ROWS, LOG_ROW_H = 5, 16
local COL_QTY, COL_EACH, COL_TOTAL = 34, 62, 66

local f = CreateFrame("Frame", "TrepGatheringHUD", UIParent, "BackdropTemplate")
f:SetSize(W, 300)
f:SetFrameStrata("MEDIUM")
f:Hide()
UI.Window(f)
UI.Movable(f, "hudPos", "hudLocked")
H.frame = f

local function line(parent, template, justify, width)
	local t = UI.Text(parent, template, "", justify)
	if width then t:SetWidth(width) end
	t:SetWordWrap(false)
	return t
end

-- ---------------------------------------------------------------------------
-- Title bar: icon (Blizzard skin only), title left-aligned and centered in the bar, close button.
-- ---------------------------------------------------------------------------
local icon = f:CreateTexture(nil, "ARTWORK")
icon:SetSize(16, 16)
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
local close = UI.Close(CreateFrame("Button", nil, f, "UIPanelCloseButton"))
close:SetScript("OnClick", function() H.userHidden, H.userShown = true, false; f:Hide() end)
local title = line(f, "GameFontNormal", "LEFT")
local lock = UI.LockButton(f, "hudLocked", "Gathering HUD")

local function layoutHeader()
	icon:ClearAllPoints(); title:ClearAllPoints(); close:ClearAllPoints(); lock:ClearAllPoints()
	if UI.SkinName() == "eui" then
		icon:Hide()
		title:SetPoint("LEFT", f, "TOPLEFT", PAD, -BAR / 2)
		close:SetSize(20, 20)
		close:SetPoint("RIGHT", f, "TOPRIGHT", -3, -BAR / 2)
	else
		icon:Show()
		icon:SetPoint("LEFT", f, "TOPLEFT", PAD, -BAR / 2 - 3)
		title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
		close:SetSize(24, 24)
		close:SetPoint("RIGHT", f, "TOPRIGHT", -4, -BAR / 2 - 3)
	end
	lock:SetSize(UI.SkinName() == "eui" and 15 or 16, UI.SkinName() == "eui" and 15 or 16)
	lock:SetPoint("RIGHT", close, "LEFT", -2, 0)
	title:SetPoint("RIGHT", lock, "LEFT", -4, 0)
end
layoutHeader()
ns:Listen("SKIN_CHANGED", layoutHeader)

-- ---------------------------------------------------------------------------
-- Route: arrow, distance, point counter (or a hint when no route runs).
-- ---------------------------------------------------------------------------
local y = -(BAR + 10)
local arrow = f:CreateTexture(nil, "ARTWORK")
arrow:SetSize(24, 24)
arrow:SetPoint("TOPLEFT", PAD - 2, y + 2)
arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
local dist = line(f, "GameFontHighlightLarge", "LEFT", 130)
dist:SetPoint("LEFT", arrow, "RIGHT", 6, 0)
local point = line(f, "GameFontDisableSmall", "RIGHT", 90)
point:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
point:SetPoint("TOP", dist, "TOP", 0, -3)
local noRoute = line(f, "GameFontHighlightSmall", "LEFT", W - 2 * PAD)
noRoute:SetPoint("TOPLEFT", PAD, y - 4)

y = y - 30
local function separator(atY)
	local s = f:CreateTexture(nil, "ARTWORK")
	s:SetColorTexture(1, 0.82, 0, 0.25)
	s:SetHeight(1)
	s:SetPoint("TOPLEFT", PAD, atY)
	s:SetPoint("TOPRIGHT", -PAD, atY)
	return s
end
separator(y)

-- ---------------------------------------------------------------------------
-- Session: time + start/stop button, totals per trained profession, value and per hour.
-- ---------------------------------------------------------------------------
y = y - 8
local sessTitle = line(f, "GameFontNormal", "LEFT", 170)
sessTitle:SetPoint("TOPLEFT", PAD, y - 3)
local sessBtn = UI.Button(f, "Start session", 104, 20)
sessBtn:SetPoint("TOPRIGHT", -PAD + 2, y)
sessBtn:SetScript("OnClick", function()
	if ns.Session.IsActive() then ns.Session.End("manual") else ns.Session.Start(true) end
	H.Refresh()
end)

y = y - 24
local totals = line(f, "GameFontHighlightSmall", "LEFT", W - 2 * PAD)
totals:SetPoint("TOPLEFT", PAD, y)
y = y - 16
local valueLeft = line(f, "GameFontHighlightSmall", "LEFT", W - 2 * PAD)
valueLeft:SetPoint("TOPLEFT", PAD, y)
local valueRight = line(f, "GameFontHighlightSmall", "RIGHT", 140)
valueRight:SetPoint("TOPRIGHT", -PAD, y)

-- ---------------------------------------------------------------------------
-- Gather log: last 5 gathers, scroll for the whole session.
-- ---------------------------------------------------------------------------
y = y - 22
local LOG_H = 20 + LOG_ROWS * LOG_ROW_H + 8
local logInset = UI.Inset(f)
logInset:SetPoint("TOPLEFT", PAD - 4, y)
logInset:SetPoint("TOPRIGHT", -PAD + 4, y)
logInset:SetHeight(LOG_H)

local function columns(row, template)
	local name = line(row, template, "LEFT")
	local qty = line(row, template, "RIGHT", COL_QTY)
	local each = line(row, template, "RIGHT", COL_EACH)
	local total = line(row, template, "RIGHT", COL_TOTAL)
	total:SetPoint("RIGHT", row, "RIGHT", -2, 0)
	each:SetPoint("RIGHT", total, "LEFT", -4, 0)
	qty:SetPoint("RIGHT", each, "LEFT", -4, 0)
	name:SetPoint("LEFT", row, "LEFT", 4, 0)
	name:SetPoint("RIGHT", qty, "LEFT", -4, 0)
	return name, qty, each, total
end

local head = CreateFrame("Frame", nil, logInset)
head:SetPoint("TOPLEFT", 6, -4)
head:SetPoint("TOPRIGHT", -16, -4)
head:SetHeight(16)
do
	local n, q, e, t = columns(head, "GameFontDisableSmall")
	n:SetText("Gathered"); q:SetText("Qty"); e:SetText("Each"); t:SetText("Total")
end

local log = UI.List(logInset, LOG_ROW_H, LOG_ROWS, function(row)
	row.name, row.qty, row.each, row.total = columns(row, "GameFontHighlightSmall")
end)
log:SetPoint("TOPLEFT", 6, -20)
log:SetPoint("BOTTOMRIGHT", -4, 6)
local logEmpty = line(logInset, "GameFontDisableSmall", "LEFT", W - 2 * PAD - 16)
logEmpty:SetPoint("TOPLEFT", 10, -26)

for _, row in ipairs(log.rows) do
	row:SetScript("OnEnter", function(self)
		if not self.entry then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.entry.id)
		GameTooltip:AddLine(("Gathered %s ago"):format(ns.FormatDuration(time() - self.entry.t)), 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

y = y - LOG_H - 8
local skills = line(f, "GameFontDisableSmall", "LEFT", W - 2 * PAD)
skills:SetPoint("TOPLEFT", PAD, y)
y = y - 18

-- Buttons.
local nextBtn = UI.Button(f, "Next point", 84, 20)
nextBtn:SetPoint("TOPLEFT", PAD - 2, y)
nextBtn:SetScript("OnClick", function() ns.Route.Advance(1) end)
local stopBtn = UI.Button(f, "Stop route", 84, 20)
stopBtn:SetPoint("LEFT", nextBtn, "RIGHT", 4, 0)
stopBtn:SetScript("OnClick", function() ns.Route.Stop() end)
local openBtn = UI.Button(f, "Open", 60, 20)
openBtn:SetPoint("TOPRIGHT", -PAD + 2, y)
openBtn:SetScript("OnClick", function() ns:Fire("TOGGLE_MAIN") end)
f:SetHeight(-y + 20 + 10)

-- ---------------------------------------------------------------------------
-- Refresh
-- ---------------------------------------------------------------------------
local SHORT = { h = "Herb", m = "Mining", s = "Skin" }
local PLURAL = { h = "Herbs", m = "Ore", s = "Skins" }
local GOLD, WHITE = "|cffffd100", "|cffffffff"

local function skillText()
	local parts = {}
	for _, key in ipairs({ "h", "m", "s" }) do
		local v = P.Skill(key)
		if v then parts[#parts + 1] = ("%s %d"):format(SHORT[key], v) end
	end
	local fish = ns.Items and ns.Items.GetFishing and ns.Items.GetFishing()
	if fish then parts[#parts + 1] = ("Fish %d"):format(fish.level) end
	return table.concat(parts, "  ·  ")
end

local function totalsText(s)
	local parts = {}
	for _, key in ipairs({ "h", "m", "s" }) do
		if P.Has(key) then
			local n = s and s.profItems and s.profItems[key] or 0
			parts[#parts + 1] = ("%s %s%d|r"):format(PLURAL[key], GOLD, n)
		end
	end
	if #parts == 0 then return C.muted .. "No gathering profession learned.|r" end
	return table.concat(parts, "     ")
end

local lastLogCount, lastLogSession = -1, nil
local function refreshLog(s)
	local data = s and s.recent or {}
	if s ~= lastLogSession or #data ~= lastLogCount then
		lastLogSession, lastLogCount = s, #data
		log:SetData(data, function(row, e)
			row.entry = e
			local price = ns.Prices.Get(e.id)
			row.name:SetText(ns.ItemQualityColor(e.id) .. ns.ItemName(e.id) .. "|r")
			row.qty:SetText(tostring(e.n))
			row.each:SetText(price and ns.FormatMoneyCompact(price) or (C.muted .. "-|r"))
			row.total:SetText(price and ns.FormatMoneyCompact(price * e.n) or (C.muted .. "-|r"))
		end)
	end
	logEmpty:SetText(#data == 0 and "Your gathers show here." or "")
end

function H.Refresh()
	local c, r = ns.Route.Current()
	if c then
		icon:SetTexture(P.ICONS[c.prof])
		title:SetText(Pl.Label(c))
		local st = ns.Route.state
		local world = Pl.World(c.key)
		point:SetText(("Point %d/%d"):format(r.i, world and #world or 0))
		noRoute:SetText("")
		if st.dist then
			dist:SetFontObject("GameFontHighlightLarge")
			dist:SetText(("%d yd"):format(st.dist))
		else
			dist:SetFontObject("GameFontHighlight")
			dist:SetText(C.muted .. "Head to " .. ns.MapName(c.z) .. "|r")
		end
		arrow:SetShown(ns.db.hudArrow and st.angle ~= nil)
		if st.angle then arrow:SetRotation(st.angle) end
		nextBtn:Show(); stopBtn:Show()
	else
		icon:SetTexture("Interface\\Icons\\Trade_Herbalism")
		title:SetText(C.accent .. "TrepGathering|r")
		arrow:Hide(); dist:SetText(""); point:SetText("")
		noRoute:SetText(C.muted .. "No route running. Pick one with Open.|r")
		nextBtn:Hide(); stopBtn:Hide()
	end

	local s = ns.Session.Get()
	if s then
		sessTitle:SetText(("Session %s%s|r"):format(WHITE, ns.FormatDuration(ns.Session.Elapsed(s))))
		sessBtn:SetText("End session")
		valueLeft:SetText(("Value %s"):format(ns.FormatMoneyCompact(ns.Session.Value(s))))
		valueRight:SetText(("%s / hr"):format(ns.FormatMoneyCompact(ns.Session.PerHour(s))))
	else
		sessTitle:SetText(C.muted .. "No session|r")
		sessBtn:SetText("Start session")
		valueLeft:SetText(C.muted .. (ns.db.sessionAutoStart ~= false and "A session starts by itself on your first gather.|r"
			or "Start a session here or with the floating button.|r"))
		valueRight:SetText("")
	end
	totals:SetText(totalsText(s))
	refreshLog(s)
	skills:SetText(skillText())
end

function H.UpdateVisibility()
	if not ns.db then return end
	local mode = ns.db.hudShow
	local want = mode == "always" or (mode == "auto" and (ns.Route.IsActive() or ns.Session.IsActive()))
	if H.userShown then want = true end
	if H.userHidden and not H.userShown then want = false end
	if want and not f:IsShown() then f:Show() elseif not want and f:IsShown() then f:Hide() end
end

f:SetScript("OnShow", function(self)
	self:SetScale(ns.db.hudScale or 1)
	UI.RestorePosition(self, "hudPos", { "TOP", UIParent, "TOP", 0, -140 })
	H.Refresh()
end)
UI.Stackable(f)   -- after OnShow is set: the last HUD opened or clicked draws on top

local tick = 0
f:SetScript("OnUpdate", function(_, dt)
	tick = tick + dt
	if tick > 0.1 then tick = 0; H.Refresh() end
end)

ns:Listen("TOGGLE_HUD", function()
	if f:IsShown() then H.userHidden, H.userShown = true, false; f:Hide()
	else H.userHidden, H.userShown = false, true; f:Show() end
end)
ns:Listen("ROUTE_CHANGED", function() H.userHidden = false; H.UpdateVisibility() end)
ns:Listen("SESSION_STARTED", H.UpdateVisibility)
ns:Listen("SESSION_ENDED", H.UpdateVisibility)
ns:Listen("SESSION_UPDATED", function() lastLogCount = -1; if f:IsShown() then H.Refresh() end end)
ns:Listen("SETTINGS_CHANGED", function() H.UpdateVisibility(); if f:IsShown() then f:SetScale(ns.db.hudScale or 1) end end)
ns:Listen("LOGIN", function() C_Timer.After(2, H.UpdateVisibility) end)
