local _, ns = ...
if ns.fishingOff then return end

local Items = {}
ns.Items = Items

local WEAPON_CLASS = (Enum.ItemClass and Enum.ItemClass.Weapon) or 2
local CONSUMABLE_CLASS = (Enum.ItemClass and Enum.ItemClass.Consumable) or 0
local POLE_SUBCLASS = (Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
local FOOD_SUBCLASS = 5 -- Consumable > Food & Drink
local NUM_BAGS = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4

Items.lures = {}  -- sorted list { id, bonus, count }
Items.foods = {}

-- ---------------------------------------------------------------------------
-- Poles and weapons
-- ---------------------------------------------------------------------------
function Items.IsPole(itemID)
	if not itemID then return false end
	local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
	return classID == WEAPON_CLASS and subClassID == POLE_SUBCLASS
end

function Items.MainHandID()
	return GetInventoryItemID("player", ns.INVSLOT_MAIN)
end

function Items.IsPoleEquipped()
	return Items.IsPole(Items.MainHandID())
end

-- Best pole in bags (highest item level), used when the one key equips a pole.
function Items.FindPoleInBags()
	local best, bestLevel
	if ns.char.lastPole and C_Item.GetItemCount(ns.char.lastPole) > 0 then
		return ns.char.lastPole
	end
	for bag = 0, NUM_BAGS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID and Items.IsPole(info.itemID) then
				local _, _, _, ilvl = C_Item.GetItemInfo(info.itemID)
				ilvl = ilvl or 0
				if not best or ilvl > bestLevel then best, bestLevel = info.itemID, ilvl end
			end
		end
	end
	return best
end

-- Remember weapons so the combat button can put them back.
function Items.RememberWeapons()
	local mh = GetInventoryItemID("player", ns.INVSLOT_MAIN)
	local oh = GetInventoryItemID("player", ns.INVSLOT_OFF)
	if mh and Items.IsPole(mh) then
		ns.char.lastPole = mh
		return
	end
	if mh or oh then
		ns.char.lastWeapons = { [ns.INVSLOT_MAIN] = mh, [ns.INVSLOT_OFF] = oh }
	end
end

-- Is a lure (temporary enchant) on the pole? Returns onPole, millisecondsLeft.
-- On Forever (Mainline API) C_Item.GetWeaponEnchantInfo takes an Enum.WeaponSlot and returns a
-- list of { hasEnchant, timeLeft (ms), ... }, as Blizzard's own BuffFrame reads it.
-- C_PaperDollInfo.GetTemporaryEnchantmentInfo(invSlot) is the fallback.
local function mainHandEnchant()
	if C_Item.GetWeaponEnchantInfo then
		local slot = (Enum.WeaponSlot and Enum.WeaponSlot.MainHand) or 0
		local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, slot)
		if ok and type(enchants) == "table" then
			for _, e in pairs(enchants) do
				if type(e) == "table" and e.hasEnchant and not ns.IsSecret(e.hasEnchant) then
					return true, e.timeLeft
				end
			end
			return false
		end
	end
	if C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo then
		local ok, info = pcall(C_PaperDollInfo.GetTemporaryEnchantmentInfo, ns.INVSLOT_MAIN)
		if ok and type(info) == "table" then return true, info.remainingTimeMs end
		if ok then return false end
	end
	return false
end

function Items.HasLureOnPole()
	if not Items.IsPoleEquipped() then return false end
	return mainHandEnchant()
end

-- ---------------------------------------------------------------------------
-- Fishing skill and spell
-- ---------------------------------------------------------------------------
local RANKS = {
	{ max = 75, name = "Apprentice" },
	{ max = 150, name = "Journeyman" },
	{ max = 225, name = "Expert" },
	{ max = 300, name = "Artisan" },
	{ max = 375, name = "Master" },
}

local function rankName(maxSkill)
	for _, r in ipairs(RANKS) do
		if maxSkill <= r.max then return r.name end
	end
	return "Grand Master"
end

-- Returns a table { level, max, modifier, rank, spellID, spellName } or nil if not learned.
function Items.GetFishing()
	local _, _, _, fishing = GetProfessions()
	local out
	if fishing then
		local name, _, level, maxLevel, numAbilities, spellOffset, skillLine, modifier = GetProfessionInfo(fishing)
		out = { name = name, level = level or 0, max = maxLevel or 0, modifier = modifier or 0, skillLine = skillLine }
		if spellOffset and numAbilities and numAbilities > 0 and C_SpellBook.GetSpellBookItemInfo then
			local bank = (Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
			local info = C_SpellBook.GetSpellBookItemInfo(spellOffset + 1, bank)
			if info and info.spellID then
				out.spellID = info.actionID or info.spellID
				out.spellName = info.name
			end
		end
	elseif C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
		local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(ns.FISHING_SKILL_LINE)
		if info and info.maxSkillLevel and info.maxSkillLevel > 0 then
			out = { name = info.professionName, level = info.skillLevel or 0, max = info.maxSkillLevel, modifier = info.skillModifier or 0 }
		end
	end
	if not out then return nil end
	if not out.spellID then
		for _, id in ipairs(ns.FishingSpellIDs) do
			if C_SpellBook.IsSpellKnown(id) then
				out.spellID = id
				break
			end
		end
	end
	if out.spellID and not out.spellName then
		out.spellName = C_Spell.GetSpellName(out.spellID)
	end
	out.spellName = out.spellName or PROFESSIONS_FISHING or "Fishing"
	out.rank = rankName(out.max)
	return out
end

-- ---------------------------------------------------------------------------
-- Lures and food in bags
-- ---------------------------------------------------------------------------
local kindCache = {} -- itemID -> { kind = "lure"|"food", bonus = n } or false

local FISH_WORD = PROFESSIONS_FISHING or "Fishing"
local USE_PREFIX = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
-- Only the item's "Use:" line counts, and it must raise Fishing by a number. That skips lines
-- like "Requires Fishing (20)" on camp items such as the Fish Bowl, Fishing Rack and Fishing Hut.
local function bonusFromText(text)
	if not text or ns.IsSecret(text) then return nil end
	if text:sub(1, #USE_PREFIX) ~= USE_PREFIX then return nil end
	if not text:find(FISH_WORD, 1, true) then return nil end
	local lower = text
	-- "Fishing ... by 75", "+5 Fishing", "75 Fishing"
	local n = lower:match(FISH_WORD .. "[^%d%.]-by (%d+)") or lower:match("%+(%d+)%s*" .. FISH_WORD)
	return n and tonumber(n)
end

local function classify(itemID, bag, slot)
	if kindCache[itemID] ~= nil then return kindCache[itemID] end
	if ns.KnownLures[itemID] then
		kindCache[itemID] = { kind = "lure", bonus = ns.KnownLures[itemID] }
		return kindCache[itemID]
	end
	if ns.KnownFoods[itemID] then
		kindCache[itemID] = { kind = "food", bonus = ns.KnownFoods[itemID] }
		return kindCache[itemID]
	end
	local _, _, _, equipLoc, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
	if classID ~= CONSUMABLE_CLASS or (equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE") then
		kindCache[itemID] = false
		return false
	end
	if not C_TooltipInfo or not C_TooltipInfo.GetBagItem then return false end
	local data = C_TooltipInfo.GetBagItem(bag, slot)
	if not data or not data.lines then return false end -- try again later
	local bonus
	for _, line in ipairs(data.lines) do
		bonus = bonusFromText(line.leftText)
		if bonus then break end
	end
	if bonus then
		kindCache[itemID] = { kind = (subClassID == FOOD_SUBCLASS) and "food" or "lure", bonus = bonus }
	else
		kindCache[itemID] = false
	end
	return kindCache[itemID]
end

function Items.ScanBags()
	if InCombatLockdown() then return end
	local found = { lure = {}, food = {} }
	for bag = 0, NUM_BAGS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				local c = classify(info.itemID, bag, slot)
				if c then
					local list = found[c.kind]
					local entry = list[info.itemID]
					if entry then
						entry.count = entry.count + (info.stackCount or 1)
					else
						list[info.itemID] = { id = info.itemID, bonus = c.bonus, count = info.stackCount or 1 }
					end
				end
			end
		end
	end
	local function sorted(map)
		local out = {}
		for _, e in pairs(map) do table.insert(out, e) end
		table.sort(out, function(a, b)
			if a.bonus ~= b.bonus then return a.bonus > b.bonus end
			return a.id < b.id
		end)
		return out
	end
	Items.lures = sorted(found.lure)
	Items.foods = sorted(found.food)
	ns:Fire("BAGS_SCANNED")
end

local function pick(list, preferred)
	if preferred then
		for _, e in ipairs(list) do
			if e.id == preferred then return e end
		end
	end
	return list[1]
end

-- The lure / food the buttons will use: the player's pick if still in bags, else the strongest.
function Items.SelectedLure() return pick(Items.lures, ns.char.preferredLure) end
function Items.SelectedFood() return pick(Items.foods, ns.char.preferredFood) end

-- Lure use should not be wasted: skip if the player can't use it yet (skill requirement) or it's on cooldown.
function Items.CanUseNow(itemID)
	if not itemID then return false end
	local usable = C_Item.IsUsableItem and C_Item.IsUsableItem(itemID)
	if usable == false then return false end
	local start, duration = C_Container.GetItemCooldown(itemID)
	if start and duration and start > 0 and duration > 1.5 then return false end
	return true
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
local scanPending = false
local function queueScan()
	if scanPending then return end
	scanPending = true
	C_Timer.After(0.3, function()
		scanPending = false
		ns:OutOfCombat("scan", Items.ScanBags)
	end)
end

ns:On("BAG_UPDATE_DELAYED", queueScan)
ns:On("ITEM_DATA_LOAD_RESULT", function() wipe(kindCache); queueScan() end)
ns:Listen("LOGIN", function()
	Items.RememberWeapons()
	queueScan()
end)

local wasPole
ns:On("PLAYER_EQUIPMENT_CHANGED", function(_, slot)
	if slot ~= ns.INVSLOT_MAIN and slot ~= ns.INVSLOT_OFF then return end
	local isPole = Items.IsPoleEquipped()
	if not isPole then Items.RememberWeapons() else ns.char.lastPole = Items.MainHandID() end
	if isPole ~= wasPole then
		wasPole = isPole
		ns:Fire(isPole and "POLE_EQUIPPED" or "POLE_UNEQUIPPED")
	end
	ns:Fire("GEAR_CHANGED")
end)
ns:Listen("LOGIN", function()
	wasPole = Items.IsPoleEquipped()
	if wasPole then ns:Fire("POLE_EQUIPPED") end
end)

ns:On("UNIT_INVENTORY_CHANGED", function(_, unit)
	if unit == "player" then ns:Fire("GEAR_CHANGED") end
end)
ns:On("SKILL_LINES_CHANGED", function() ns:Fire("SKILL_CHANGED") end)
ns:On("CHAT_MSG_SKILL", function() ns:Fire("SKILL_CHANGED") end)
