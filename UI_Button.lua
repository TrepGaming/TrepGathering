local _, ns = ...
local UI = ns.UI

-- Floating gathering button: left-click shows or hides the gathering HUD, right-click starts or
-- ends a session. Drag it anywhere while it is unlocked (Settings, or right-click while holding
-- Shift). It glows green while a session runs.

local B = {}
ns.FloatButton = B

local SIZE = 38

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

local function showTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("TrepGathering", 1, 0.82, 0)
	local s = ns.Session.Get()
	if s then
		GameTooltip:AddLine(("Session %s, %d gathers, %s"):format(ns.FormatDuration(ns.Session.Elapsed(s)), s.gathers,
			ns.FormatMoneyCompact(ns.Session.Value(s))), 0.4, 1, 0.4)
	else
		GameTooltip:AddLine("No session running.", 0.7, 0.7, 0.7)
	end
	GameTooltip:AddLine("Left-click: show or hide the gathering HUD", 1, 1, 1)
	GameTooltip:AddLine(s and "Right-click: end the session" or "Right-click: start a session", 1, 1, 1)
	GameTooltip:AddLine(ns.db.buttonLocked and "Locked. Shift + right-click to unlock it." or
		"Drag to move. Shift + right-click to lock it.", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

b:SetScript("OnClick", function(self, button)
	if self.dragging then return end
	if button == "RightButton" then
		if IsShiftKeyDown() then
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
	if self:IsMouseOver() then showTooltip(self) end
end)
b:SetScript("OnEnter", showTooltip)
b:SetScript("OnLeave", GameTooltip_Hide)

function B.Refresh()
	local s = ns.Session.Get()
	glow:SetShown(s ~= nil)
	timer:SetText(s and ns.FormatDuration(ns.Session.Elapsed(s)) or "")
	b.icon:SetDesaturated(s == nil)
end

function B.UpdateVisibility()
	if not ns.db then return end
	if ns.db.buttonShow then
		if not b:IsShown() then
			UI.RestorePosition(b, "buttonPos", { "RIGHT", UIParent, "RIGHT", -220, 120 })
			b:Show()
		end
		B.Refresh()
	else
		b:Hide()
	end
end

local tick = 0
b:SetScript("OnUpdate", function(_, dt)
	tick = tick + dt
	if tick >= 1 then tick = 0; B.Refresh() end
end)

ns:Listen("SESSION_STARTED", B.Refresh)
ns:Listen("SESSION_ENDED", B.Refresh)
ns:Listen("SETTINGS_CHANGED", B.UpdateVisibility)
ns:Listen("LOGIN", function() C_Timer.After(1, B.UpdateVisibility) end)

function B.ResetPosition()
	ns.char.buttonPos = nil
	UI.RestorePosition(b, "buttonPos", { "RIGHT", UIParent, "RIGHT", -220, 120 })
end
