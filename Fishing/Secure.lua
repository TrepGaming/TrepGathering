local _, ns = ...
if ns.fishingOff then return end

-- Everything here that equips, uses or casts goes through Blizzard's secure action buttons, the
-- only way an addon is allowed to do those things. Rules this file works within:
--   * One key press can do one action. The one key changes what it does between presses
--     (equip pole -> apply lure -> cast), and while the bobber is out the same key is
--     temporarily rebound to "Interact With Target", which reels in via soft targeting.
--   * Button set-up can only change out of combat. In combat the buttons keep their last
--     set-up, which is why the fishing key and the weapons button are prepared ahead of time to
--     put your weapons back when you are in combat.

local Secure = {}
ns.Secure = Secure

local bindingOwner = CreateFrame("Frame", "TGFishBindingOwner", UIParent)
local fishing = false
local savedSoftInteract

local function itemToken(itemID) return "item:" .. itemID end

-- Lines that put weapons back when a macro is pressed in combat.
local function combatWeaponLines()
	local w = ns.char.lastWeapons or {}
	local mh, oh = w[ns.INVSLOT_MAIN], w[ns.INVSLOT_OFF]
	local lines = {}
	if mh then table.insert(lines, ("/equipslot [combat] %d %s"):format(ns.INVSLOT_MAIN, itemToken(mh))) end
	if oh then table.insert(lines, ("/equipslot [combat] %d %s"):format(ns.INVSLOT_OFF, itemToken(oh))) end
	if #lines > 0 then table.insert(lines, "/stopmacro [combat]") end
	return lines
end

local function weaponsMacro()
	local w = ns.char.lastWeapons or {}
	local mh, oh = w[ns.INVSLOT_MAIN], w[ns.INVSLOT_OFF]
	local lines = {}
	if mh then table.insert(lines, ("/equipslot %d %s"):format(ns.INVSLOT_MAIN, itemToken(mh))) end
	if oh then table.insert(lines, ("/equipslot %d %s"):format(ns.INVSLOT_OFF, itemToken(oh))) end
	return table.concat(lines, "\n")
end

local function lureMacro(itemID)
	-- Use the lure, then target the main-hand slot (the pole) with it.
	return ("/use %s\n/use %d"):format(itemToken(itemID), ns.INVSLOT_MAIN)
end

local function setMacro(btn, text)
	if InCombatLockdown() then return end
	if text and text ~= "" then
		btn:SetAttribute("type", "macro")
		btn:SetAttribute("macrotext", text)
	else
		btn:SetAttribute("type", nil)
		btn:SetAttribute("macrotext", nil)
	end
end

local function newSecureButton(name, parent)
	local b = CreateFrame("Button", name, parent or UIParent, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	return b
end

-- ---------------------------------------------------------------------------
-- The one fishing key
-- ---------------------------------------------------------------------------
-- What the next press will do: "equip", "lure", "cast", "busy", or nil.
function Secure.NextFishAction()
	local fish = ns.Items.GetFishing()
	if not fish then return nil, "Fishing not learned" end
	if not ns.Items.IsPoleEquipped() then
		local pole = ns.db.autoEquipPole and ns.Items.FindPoleInBags()
		if pole then return "equip", pole end
		-- Some versions let you fish without a pole; try to cast anyway.
	else
		local lure = ns.db.autoLure and ns.Items.SelectedLure()
		if lure and not ns.Items.HasLureOnPole() and ns.Items.CanUseNow(lure.id) then
			return "lure", lure.id
		end
	end
	local casting = UnitCastingInfo("player")
	if casting and not ns.IsSecret(casting) then return "busy" end
	return "cast", fish.spellName
end

local function prepareFishButton(btn)
	if InCombatLockdown() or not ns.char then return end
	local action, arg = Secure.NextFishAction()
	local lines = combatWeaponLines()
	if action == "equip" then
		table.insert(lines, "/equip " .. itemToken(arg))
	elseif action == "lure" then
		table.insert(lines, lureMacro(arg))
	elseif action == "cast" then
		table.insert(lines, "/cast " .. arg)
	end
	setMacro(btn, table.concat(lines, "\n"))
	btn.nextAction = action
end

local fishButtons = {}
function Secure.CreateFishButton(name, parent)
	local b = newSecureButton(name, parent)
	b:SetScript("PreClick", prepareFishButton)
	table.insert(fishButtons, b)
	return b
end

function Secure.RefreshFishButtons()
	ns:OutOfCombat("fishbuttons", function()
		for _, b in ipairs(fishButtons) do prepareFishButton(b) end
	end)
end

-- Hidden button the key binding clicks.
local keyFish = Secure.CreateFishButton("TGFishFishButton", UIParent)
keyFish:Hide()

-- ---------------------------------------------------------------------------
-- Weapons / pole toggle (the "combat" button)
-- ---------------------------------------------------------------------------
local weaponButtons = {}
local function prepareWeaponButton(btn)
	if InCombatLockdown() or not ns.char then return end
	if ns.Items.IsPoleEquipped() or not ns.char.lastPole then
		setMacro(btn, weaponsMacro())
		btn.mode = "weapons"
	else
		setMacro(btn, "/equip " .. itemToken(ns.char.lastPole))
		btn.mode = "pole"
	end
end

function Secure.CreateWeaponButton(name, parent)
	local b = newSecureButton(name, parent)
	table.insert(weaponButtons, b)
	prepareWeaponButton(b)
	return b
end

local keyWeapons = Secure.CreateWeaponButton("TGFishKeyWeapons", UIParent)
keyWeapons:Hide()

-- ---------------------------------------------------------------------------
-- Lure / food buttons
-- ---------------------------------------------------------------------------
local lureButtons, foodButtons = {}, {}

local function prepareLureButton(btn)
	if InCombatLockdown() or not ns.char then return end
	local itemID = btn.fixedItem or (ns.Items.SelectedLure() and ns.Items.SelectedLure().id)
	if itemID == 0 then itemID = nil end
	setMacro(btn, itemID and lureMacro(itemID) or nil)
	btn.itemID = itemID
end

local function prepareFoodButton(btn)
	if InCombatLockdown() or not ns.char then return end
	local itemID = btn.fixedItem or (ns.Items.SelectedFood() and ns.Items.SelectedFood().id)
	if itemID == 0 then itemID = nil end
	setMacro(btn, itemID and ("/use " .. itemToken(itemID)) or nil)
	btn.itemID = itemID
end

function Secure.CreateLureButton(name, parent, fixedItem)
	local b = newSecureButton(name, parent)
	b.fixedItem = fixedItem
	table.insert(lureButtons, b)
	prepareLureButton(b)
	return b
end

function Secure.CreateFoodButton(name, parent, fixedItem)
	local b = newSecureButton(name, parent)
	b.fixedItem = fixedItem
	table.insert(foodButtons, b)
	prepareFoodButton(b)
	return b
end

-- Flyout entries pick a specific item.
function Secure.SetFixedItem(btn, kind, itemID)
	btn.fixedItem = itemID
	if kind == "lure" then prepareLureButton(btn) else prepareFoodButton(btn) end
end

local keyLure = Secure.CreateLureButton("TGFishKeyLure", UIParent)
keyLure:Hide()
local keyFood = Secure.CreateFoodButton("TGFishKeyFood", UIParent)
keyFood:Hide()

function Secure.RefreshAll()
	ns:OutOfCombat("allbuttons", function()
		for _, b in ipairs(fishButtons) do prepareFishButton(b) end
		for _, b in ipairs(weaponButtons) do prepareWeaponButton(b) end
		for _, b in ipairs(lureButtons) do prepareLureButton(b) end
		for _, b in ipairs(foodButtons) do prepareFoodButton(b) end
	end)
end

-- ---------------------------------------------------------------------------
-- Reel in with the same key while the bobber is out
-- ---------------------------------------------------------------------------
function Secure.FishKeys()
	return { GetBindingKey(ns.FISH_KEY_ACTION) }
end

local function setReelOverrides(on)
	if InCombatLockdown() then return end
	ClearOverrideBindings(bindingOwner)
	if on then
		for _, key in ipairs(Secure.FishKeys()) do
			SetOverrideBinding(bindingOwner, true, key, "INTERACTTARGET")
		end
	end
end

local function enableSoftInteract()
	if not ns.db.softInteract then return end
	local current = C_CVar.GetCVar("SoftTargetInteract")
	if current ~= "3" then
		savedSoftInteract = savedSoftInteract or current
		ns.char.savedSoftInteract = savedSoftInteract
		pcall(C_CVar.SetCVar, "SoftTargetInteract", "3")
	end
end

local function restoreSoftInteract()
	local value = savedSoftInteract or ns.char.savedSoftInteract
	if value then
		pcall(C_CVar.SetCVar, "SoftTargetInteract", value)
	end
	savedSoftInteract, ns.char.savedSoftInteract = nil, nil
end

local function isFishingSpell(spellID)
	if not spellID or ns.IsSecret(spellID) then return false end
	local fish = ns.Items.GetFishing()
	if not fish then return false end
	if fish.spellID == spellID then return true end
	local name = C_Spell.GetSpellName(spellID)
	return name ~= nil and name == fish.spellName
end

function Secure.IsFishing() return fishing end

ns:On("UNIT_SPELLCAST_CHANNEL_START", function(_, unit, _, spellID)
	if unit ~= "player" or not isFishingSpell(spellID) then return end
	fishing = true
	enableSoftInteract()
	setReelOverrides(true)
	ns:Fire("FISHING_START")
end)

ns:On("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit, _, spellID)
	if unit ~= "player" or not fishing then return end
	fishing = false
	-- Keep the reel-in key a moment so a late press still loots instead of recasting.
	C_Timer.After(0.6, function()
		if not fishing then
			setReelOverrides(false)
			Secure.RefreshFishButtons()
		end
	end)
	ns:Fire("FISHING_STOP")
end)

-- Runs before combat lockdown starts: drop overrides so the key does its combat job.
ns:On("PLAYER_REGEN_DISABLED", function()
	setReelOverrides(false)
	for _, b in ipairs(fishButtons) do
		local lines = combatWeaponLines()
		if #lines > 0 then setMacro(b, table.concat(lines, "\n")) end
	end
end)

ns:On("PLAYER_REGEN_ENABLED", Secure.RefreshAll)
ns:Listen("GEAR_CHANGED", Secure.RefreshAll)
ns:Listen("BAGS_SCANNED", Secure.RefreshAll)
ns:Listen("SKILL_CHANGED", Secure.RefreshFishButtons)
ns:Listen("LOGIN", function()
	restoreSoftInteract()
	Secure.RefreshAll()
end)
ns:Listen("FISH_SESSION_ENDED", function()
	restoreSoftInteract()
	setReelOverrides(false)
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit)
	if unit == "player" then Secure.RefreshFishButtons() end
end)
