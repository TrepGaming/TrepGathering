local _, ns = ...

-- Fishing module (TrepAngler folded into TrepGathering). If the standalone TrepAngler addon is
-- also enabled, this module stays off so the two don't fight over the fishing key and loot.
-- Only a TrepAngler that actually loaded counts: GetAddOnEnableState returns "enabled for some characters"
-- when it is switched off for this character but on for another, which wrongly turned this module off.
-- TrepAngler sorts before TrepGathering, so if it is enabled it has loaded by now.
local function standaloneEnabled()
	return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("TrepAngler") and true or false
end
ns.fishingOff = standaloneEnabled()
if ns.fishingOff then
	ns:Listen("LOGIN", function()
		ns:Print("Fishing module is off because the standalone TrepAngler addon is enabled. Disable TrepAngler to use fishing here.")
	end)
	return
end

ns.FISH_KEY_ACTION = "CLICK TGFishFishButton:LeftButton"
ns.INVSLOT_MAIN = INVSLOT_MAINHAND or 16
ns.INVSLOT_OFF = INVSLOT_OFFHAND or 17

_G["BINDING_NAME_CLICK TGFishFishButton:LeftButton"] = "Fish (cast, lure, reel in)"
_G["BINDING_NAME_CLICK TGFishKeyWeapons:LeftButton"] = "Re-equip weapons (combat)"
_G["BINDING_NAME_CLICK TGFishKeyLure:LeftButton"] = "Apply lure"
_G["BINDING_NAME_CLICK TGFishKeyFood:LeftButton"] = "Eat fishing food"
BINDING_NAME_TREPGATHERING_TOGGLECARD = "Show/hide Fishing HUD"
BINDING_NAME_TREPGATHERING_TOGGLEFINDER = "Open fish finder"

local DEFAULTS = {
	showCardOnEquip = true, autoLoot = true, autoLure = true, autoEquipPole = true, softInteract = true,
	loud = false, loudMaster = 1.0, loudMuteMusic = true, loudMuteAmbience = true, loudInBackground = true,
	autoEndSeconds = 15, cardScale = 1.0, gamepadNav = true, cardLocked = false,
}
local CHAR_DEFAULTS = { bindPrompted = false, lastWeapons = {}, preferredLure = nil, preferredFood = nil }

ns:Listen("DB_READY", function()
	for k, v in pairs(DEFAULTS) do if ns.db[k] == nil then ns.db[k] = v end end
	for k, v in pairs(CHAR_DEFAULTS) do if ns.char[k] == nil then ns.char[k] = type(v) == "table" and {} or v end end
	ns.db.fishLog = ns.db.fishLog or {}
	ns.db.fishLifetime = ns.db.fishLifetime or { catches = 0, value = 0, seconds = 0, items = {} }
	ns.db.fishHistory = ns.db.fishHistory or {}
end)

-- The fishing zone (from the fishing data) the player is in, walking up from sub-maps.
function ns.CurrentWaterMap()
	local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	local guard = 0
	while mapID and guard < 6 do
		if ns.Waters and ns.Waters[mapID] then return mapID end
		local info = C_Map.GetMapInfo(mapID)
		mapID = info and info.parentMapID
		guard = guard + 1
	end
	return C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
end

function TrepGathering_ToggleCard() ns:Fire("TOGGLE_CARD") end
function TrepGathering_ToggleFinder() ns:Fire("TOGGLE_FINDER") end
