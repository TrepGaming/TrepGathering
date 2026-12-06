local _, ns = ...
local UI = ns.UI

-- Floating gathering button: left-click shows or hides the gathering HUD, right-click starts or
-- ends a session. Drag it anywhere while it is unlocked (Settings, or right-click while holding
-- Shift). It glows green while a session runs. With TrepArmory 0.2.0+ it can sit on the Armory Bar.

local B = {}
ns.FloatButton = B

local SIZE = 38
local DEFAULT_POS = { "CENTER", UIParent, "CENTER", 75, 0 } -- just right of the middle of the screen
local ARMORY_ID = "TrepGathering"

local b = CreateFrame("Button", "TrepGatheringFloatButton", UIParent)
b:SetFrameStrata("MEDIUM")
b:SetClampedToScreen(true)
b:SetMovable(true)
b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
b:RegisterForDrag("LeftButton")
b:Hide()
UI.StyleIconButton(b, SIZE)
b.icon:SetTexture("Interface\\Icons\\Trade_Herbalism")
B.frame = b

local glow = b:CreateTexture(nil, "OVERLAY")
glow:SetPoint("TOPLEFT", -3, 3)
glow:SetPoint("BOTTOMRIGHT", 3, -3)
glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
glow:SetBlendMode("ADD")
glow:SetVertexColor(0.3, 1, 0.3, 0.9)
glow:SetTexCoord(0.2, 0.8, 0.2, 0.8)
glow:Hide()

local timer = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
timer:SetPoint("TOP", b, "BOTTOM", 0, -2)

b:SetScript("OnDragStart", function(self)
	if ns.db.buttonLocked then return end
	self.dragging = true
	self:StartMoving()
end)
b:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relPoint, x, y = self:GetPoint()
	ns.char.buttonPos = { point, relPoint, x, y }
	C_Timer.After(0, function() self.dragging = false end)
end)

local function fillTooltip(tt, onArmory)
	tt:SetText("TrepGathering", 1, 0.82, 0)
	local s = ns.Session.Get()
	if s then
		tt:AddLine(("Session %s, %d gathers, %s"):format(ns.FormatDuration(ns.Session.Elapsed(s)), s.gathers,
			ns.FormatMoneyCompact(ns.Session.Value(s))), 0.4, 1, 0.4)
	else
		tt:AddLine("No session running.", 0.7, 0.7, 0.7)
	end
	tt:AddLine("Left-click: show or hide the gathering HUD", 1, 1, 1)
	tt:AddLine(s and "Right-click: end the session" or "Right-click: start a session", 1, 1, 1)
	if not onArmory then
		tt:AddLine(ns.db.buttonLocked and "Locked. Shift + right-click to unlock it." or
			"Drag to move. Shift + right-click to lock it.", 0.6, 0.6, 0.6)
	end
end

local function showTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	fillTooltip(GameTooltip)
	GameTooltip:Show()
end

local function click(button, onArmory)
	if button == "RightButton" then
		if IsShiftKeyDown() and not onArmory then
			ns.db.buttonLocked = not ns.db.buttonLocked
			ns:Fire("SETTINGS_CHANGED")
		elseif ns.Session.IsActive() then
			ns.Session.End("manual")
		else
			ns.Session.Start(true)
		end
	else
		ns:Fire("TOGGLE_HUD")
	end
end

b:SetScript("OnClick", function(self, button)
	if self.dragging then return end
	click(button)
	if self:IsMouseOver() then showTooltip(self) end
end)
b:SetScript("OnEnter", showTooltip)
b:SetScript("OnLeave", GameTooltip_Hide)

-- ---------------------------------------------------------------------------
-- TrepArmory bar. TrepArmory (0.2.0 and later) offers TrepArmory.BarButtons, a small API for other
-- addons to put a button on its Armory Bar. Version 1:
--   BarButtons.apiVersion             1
--   BarButtons:Add(id, spec)          spec = { icon, onClick(button, mouseButton), tooltip(tooltip),
--                                       active() -> bool (glow), desaturated() -> bool, label() -> text }
--   BarButtons:Remove(id)
--   BarButtons:Refresh(id)            re-reads icon, glow, desaturation and label
-- ---------------------------------------------------------------------------
function B.ArmoryAPI()
	local ta = rawget(_G, "TrepArmory")
	local api = type(ta) == "table" and ta.BarButtons
	if type(api) == "table" and (tonumber(api.apiVersion) or 0) >= 1 and type(api.Add) == "function" then return api end
	return nil
end

local onArmory = false
local function useArmory() return ns.db.buttonShow and ns.db.buttonOnArmory and B.ArmoryAPI() ~= nil end

local function attachArmory()
	local api = B.ArmoryAPI()
	if not api or onArmory then return end
	local ok = pcall(api.Add, api, ARMORY_ID, {
		icon = "Interface\\Icons\\Trade_Herbalism",
		onClick = function(_, button) click(button, true) end,
		tooltip = function(tt) fillTooltip(tt, true) end,
		active = function() return ns.Session.IsActive() end,
		desaturated = function() return not ns.Session.IsActive() end,
		label = function()
			local s = ns.Session.Get()
			return s and ns.FormatDuration(ns.Session.Elapsed(s)) or ""
		end,
	})
	onArmory = ok
end

local function detachArmory()
	local api = B.ArmoryAPI()
	if api and onArmory and api.Remove then pcall(api.Remove, api, ARMORY_ID) end
	onArmory = false
end

function B.Refresh()
	local s = ns.Session.Get()
	glow:SetShown(s ~= nil)
	timer:SetText(s and ns.FormatDuration(ns.Session.Elapsed(s)) or "")
	b.icon:SetDesaturated(s == nil)
	if onArmory then
		local api = B.ArmoryAPI()
		if api and api.Refresh then pcall(api.Refresh, api, ARMORY_ID) end
	end
end

function B.UpdateVisibility()
	if not ns.db then return end
	if useArmory() then
		b:Hide()
		attachArmory()
		B.Refresh()
		return
	end
	detachArmory()
	if ns.db.buttonShow then
		if not b:IsShown() then
			UI.RestorePosition(b, "buttonPos", DEFAULT_POS)
			b:Show()
		end
		B.Refresh()
	else
		b:Hide()
	end
end

local tick = 0
-- A separate driver, so the timer keeps updating while the button sits on TrepArmory's bar.
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, dt)
	tick = tick + dt
	if tick >= 1 then tick = 0; if b:IsShown() or onArmory then B.Refresh() end end
end)

ns:Listen("SESSION_STARTED", B.Refresh)
ns:Listen("SESSION_ENDED", B.Refresh)
ns:Listen("SETTINGS_CHANGED", B.UpdateVisibility)
ns:Listen("LOGIN", function() C_Timer.After(1, B.UpdateVisibility) end)

function B.ResetPosition()
	ns.char.buttonPos = nil
	UI.RestorePosition(b, "buttonPos", DEFAULT_POS)
end
