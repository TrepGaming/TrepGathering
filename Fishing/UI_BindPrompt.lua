local _, ns = ...
if ns.fishingOff then return end
local UI = ns.UI
local C = UI.COLORS

-- Asks for the one fishing key the first time a character logs in, and again from Settings.
-- Accepts a keyboard key (with Shift/Ctrl/Alt) or a controller button.

local prompt = CreateFrame("Frame", "TGFishBindPrompt", UIParent, "BackdropTemplate")
prompt:SetSize(440, 240)
prompt:SetPoint("CENTER", 0, 140)
prompt:SetFrameStrata("DIALOG")
prompt:Hide()
UI.Window(prompt)

local icon = prompt:CreateTexture(nil, "ARTWORK")
icon:SetSize(36, 36)
icon:SetPoint("TOPLEFT", 16, -16)
icon:SetTexture("Interface\\Icons\\Trade_Fishing")
local title = UI.Text(prompt, "GameFontNormalLarge", C.accent .. "Set your fishing key|r", "LEFT")
title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
ns:Listen("SKIN_CHANGED", function()
	if UI.SkinName() ~= "eui" then return end
	icon:Hide()
	title:ClearAllPoints()
	title:SetFontObject("GameFontNormal")
	title:SetPoint("TOPLEFT", 10, -6)
end)

local body = UI.Text(prompt, "GameFontHighlight",
	"Press the key or controller button you want to fish with.\n\n" ..
	"One press casts (and first puts on your lure if it ran out). Press it again when the bobber splashes to reel in and loot.", "LEFT")
body:SetPoint("TOPLEFT", 18, -62)
body:SetWidth(404)
body:SetWordWrap(true)

local status = UI.Text(prompt, "GameFontNormal", "", "CENTER")
status:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -12)
status:SetWidth(404)
status:SetWordWrap(true)

local fitHeight -- defined below, once all the text exists
local cancel = UI.Button(prompt, "Not now", 100, 24)
cancel:SetPoint("BOTTOMRIGHT", -16, 14)
cancel:SetScript("OnClick", function() prompt:Hide() end)
local clear = UI.Button(prompt, "Clear key", 100, 24)
clear:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
clear:SetScript("OnClick", function()
	if InCombatLockdown() then return end
	for _, key in ipairs({ GetBindingKey(ns.FISH_KEY_ACTION) }) do SetBinding(key, nil) end
	SaveBindings(GetCurrentBindingSet())
	status:SetText(C.muted .. "Fishing key cleared.|r")
	fitHeight()
end)
local note = UI.Text(prompt, "GameFontDisableSmall", "Esc cancels. Change it later in Settings or Keybindings > AddOns.", "LEFT", 404)
note:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -10)

-- Grow the window to fit its text so nothing spills past the border.
fitHeight = function()
	local h = 62 + body:GetStringHeight() + 12 + math.max(14, status:GetStringHeight()) + 10 + note:GetStringHeight() + 14 + 24 + 16
	prompt:SetHeight(math.max(200, h))
end

local IGNORE = {
	LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
	LMETA = true, RMETA = true, UNKNOWN = true, PRINTSCREEN = true,
}
local MOUSE_MAP = { LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function withModifiers(key)
	local prefix = ""
	if IsAltKeyDown() then prefix = prefix .. "ALT-" end
	if IsControlKeyDown() then prefix = prefix .. "CTRL-" end
	if IsShiftKeyDown() then prefix = prefix .. "SHIFT-" end
	return prefix .. key
end

local function bind(key)
	if InCombatLockdown() then
		status:SetText(C.warn .. "Can't change keys in combat. Try again after the fight.|r")
		fitHeight()
		return
	end
	local previous = GetBindingAction(key)
	for _, old in ipairs({ GetBindingKey(ns.FISH_KEY_ACTION) }) do
		if old ~= key then SetBinding(old, nil) end
	end
	if SetBinding(key, ns.FISH_KEY_ACTION) then
		SaveBindings(GetCurrentBindingSet())
		ns.char.bindPrompted = true
		local text = GetBindingText(key, "KEY_") or key
		local msg = ("Fishing key set to %s."):format(C.gold .. text .. "|r")
		if previous and previous ~= "" and previous ~= ns.FISH_KEY_ACTION then
			local pname = _G["BINDING_NAME_" .. previous] or previous
			msg = msg .. "\n" .. C.warn .. "It was bound to " .. pname .. "; that binding was replaced.|r"
		end
		-- Done: close right away and confirm in chat.
		ns:Print((msg:gsub("\n", " ")))
		prompt:Hide()
	else
		status:SetText(C.warn .. "That key can't be bound. Try another.|r")
		fitHeight()
	end
end

prompt:SetScript("OnKeyDown", function(self, key)
	if key == "ESCAPE" then
		self:Hide()
		return
	end
	if IGNORE[key] then return end
	bind(withModifiers(key))
end)

prompt:SetScript("OnMouseDown", function(self, button)
	-- Plain left/right click are for the window buttons; side buttons can be bound.
	if button == "LeftButton" or button == "RightButton" then return end
	local key = MOUSE_MAP[button]
	if key then bind(withModifiers(key)) end
end)

prompt:SetScript("OnGamePadButtonDown", function(self, button)
	bind(button)
end)

prompt:SetScript("OnShow", function(self)
	status:SetText(ns.UI.KeyHint(ns.FISH_KEY_ACTION) ~= "" and ("Current key: " .. C.gold .. ns.UI.KeyHint(ns.FISH_KEY_ACTION) .. "|r") or (C.muted .. "Waiting for a key...|r"))
	fitHeight()
	if not InCombatLockdown() then
		self:EnableKeyboard(true)
		if self.EnableGamePadButton then self:EnableGamePadButton(true) end
	end
end)
prompt:SetScript("OnHide", function(self)
	ns.char.bindPrompted = true
	if not InCombatLockdown() then
		self:EnableKeyboard(false)
		if self.EnableGamePadButton then self:EnableGamePadButton(false) end
	end
end)

ns:Listen("SHOW_BIND_PROMPT", function()
	ns:OutOfCombat("bindprompt", function() prompt:Show() end)
end)

-- First login on a character with no fishing key: ask once.
ns:Listen("LOGIN", function()
	C_Timer.After(4, function()
		if ns.char.bindPrompted then return end
		if GetBindingKey(ns.FISH_KEY_ACTION) then
			ns.char.bindPrompted = true
			return
		end
		ns:OutOfCombat("bindprompt", function() prompt:Show() end)
	end)
end)

ns:Listen("PRINT_STATUS", function()
	local fish = ns.Items.GetFishing()
	ns:Print(("Fishing: %s | Pole: %s | Key: %s | Lure: %s | Food: %s | Prices: %s"):format(
		fish and (fish.level .. "/" .. fish.max .. " spell " .. tostring(fish.spellID)) or "not learned",
		ns.Items.IsPoleEquipped() and "yes" or "no",
		ns.UI.KeyHint(ns.FISH_KEY_ACTION) ~= "" and ns.UI.KeyHint(ns.FISH_KEY_ACTION) or "none",
		ns.Items.SelectedLure() and ns.ItemName(ns.Items.SelectedLure().id) or "none",
		ns.Items.SelectedFood() and ns.ItemName(ns.Items.SelectedFood().id) or "none",
		ns.Prices.LABELS[ns.Prices.ActiveSource()]))
end)
