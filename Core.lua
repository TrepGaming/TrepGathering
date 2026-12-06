local ADDON, ns = ...

ns.name = ADDON
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "0.6.0"

BINDING_HEADER_TREPGATHERING = "TrepGathering"
BINDING_NAME_TREPGATHERING_TOGGLEMAIN = "Open TrepGathering"
BINDING_NAME_TREPGATHERING_TOGGLEHUD = "Show/hide gathering HUD"
BINDING_NAME_TREPGATHERING_NEXTPOINT = "Skip to next route point"

local DEFAULTS = {
	-- Tooltips
	tooltip = true,
	tooltipLiveBeasts = false,
	-- Tracking and minimap
	trackAuto = true,
	trackType = nil, -- "h" (Find Herbs) | "m" (Find Minerals); nil = first one you have
	minimapZoomOut = false,
	-- Routes
	routeWorldMap = true,
	routeMinimap = true,
	routeLines = true,
	hudArrow = true,
	arrowMode = "auto",      -- popup arrow: auto (TomTom if loaded, else ours) | trep | off
	arrowLocked = false,
	reachYards = 30,
	-- Planner
	speedMode = "auto", -- auto | foot | mount60 | mount100
	killSeconds = 20,
	gatherSeconds = 4,
	maxLevelsAbove = 2,
	finderFaction = "mine",
	-- Sessions and prices
	autoEndMinutes = 5,
	sessionAutoStart = true, -- start a session on your first gather
	hudLocked = false,
	buttonShow = true,       -- the floating gathering button
	buttonLocked = false,
	buttonOnArmory = false,  -- put the gathering button on TrepArmory's bar instead of floating
	priceSource = "auto", -- auto | goldwright | auctionator | tsm | vendor
	tsmPriceString = "first(dbminbuyout, dbmarket)",
	hudShow = "auto", -- auto (route or session) | always | never
	hudScale = 1.0,
	skin = "auto", -- auto (EllesmereUI if loaded) | forever | eui
}

local CHAR_DEFAULTS = {
	session = nil,
	route = nil,     -- { id = routeKey, i = waypoint index }
	mainPos = nil,
	hudPos = nil,
	buttonPos = nil,
	arrowPos = nil,
	lastItem = nil,
}

local function applyDefaults(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then
				dst[k] = {}
				applyDefaults(dst[k], v)
			else
				dst[k] = v
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Events and message bus
-- ---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

function ns:On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		eventFrame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], event, ...)
		if not ok then ns:ReportError(event, err) end
	end
end)

-- Run fn now if out of combat, otherwise once combat ends.
local afterCombat = {}
function ns:OutOfCombat(key, fn)
	if not InCombatLockdown() then fn() else afterCombat[key] = fn end
end
ns:On("PLAYER_REGEN_ENABLED", function()
	local queued = afterCombat
	afterCombat = {}
	for _, fn in pairs(queued) do fn() end
end)

local callbacks = {}
function ns:Listen(msg, fn)
	callbacks[msg] = callbacks[msg] or {}
	table.insert(callbacks[msg], fn)
end
function ns:Fire(msg, ...)
	local list = callbacks[msg]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], ...)
		if not ok then ns:ReportError(msg, err) end
	end
end

-- ---------------------------------------------------------------------------
-- Utilities
-- ---------------------------------------------------------------------------
local PREFIX = "|cff7fd35fTrepGathering|r: "
function ns:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

function ns:ReportError(where, err)
	local handler = geterrorhandler and geterrorhandler()
	if handler then
		handler("TrepGathering (" .. tostring(where) .. "): " .. tostring(err))
	else
		self:Print("|cffff4040error|r " .. tostring(where) .. ": " .. tostring(err))
	end
end

function ns:Debug(msg)
	if self.db and self.db.debug then self:Print("|cffff7f50debug|r " .. tostring(msg)) end
end

-- True when a value can't be read by addons right now (Forever's secret values).
function ns.IsSecret(v)
	if type(issecretvalue) == "function" and issecretvalue(v) then return true end
	if type(canaccessvalue) == "function" and v ~= nil and not canaccessvalue(v) then return true end
	return false
end

function ns.FormatMoney(copper)
	copper = math.floor((copper or 0) + 0.5)
	if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
		return C_CurrencyInfo.GetCoinTextureString(copper)
	elseif GetMoneyString then
		return GetMoneyString(copper)
	end
	return string.format("%dg %ds %dc", copper / 10000, (copper / 100) % 100, copper % 100)
end

function ns.FormatMoneyShort(copper)
	copper = math.floor((copper or 0) + 0.5)
	if copper >= 10000 then return ns.FormatMoney(copper - (copper % 100)) end
	return ns.FormatMoney(copper)
end

-- Compact money for narrow columns: "12g 34s", "56s 7c", "8c".
function ns.FormatMoneyCompact(copper)
	copper = math.floor((copper or 0) + 0.5)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local G, S, Cc = "|cffffd700g|r", "|cffc7c7cfs|r", "|cffeda55fc|r"
	if g > 0 then return ("%d%s %d%s"):format(g, G, s, S) end
	if s > 0 then return ("%d%s %d%s"):format(s, S, c, Cc) end
	return ("%d%s"):format(c, Cc)
end

function ns.FormatDuration(sec)
	sec = math.max(0, math.floor(sec or 0))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
	return string.format("%d:%02d", m, s)
end

-- Item name once the client has it, else nil (and asks the server for it).
function ns.LoadedItemName(itemID)
	local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if name then return name end
	if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
	return nil
end

-- Item name, never nil: known English fallbacks while the client loads it.
function ns.ItemName(itemID)
	return ns.LoadedItemName(itemID) or (ns.ItemNames and ns.ItemNames[itemID]) or ("item:" .. itemID)
end

function ns.ItemIcon(itemID)
	local icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
	return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function ns.ItemQualityColor(itemID)
	local q = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
	if q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
		return ITEM_QUALITY_COLORS[q].hex or "|cffffffff"
	end
	return "|cffffffff"
end

function ns.MapName(mapID)
	local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
	if info and info.name and info.name ~= "" then return info.name end
	local z = ns.G.zones[mapID]
	local w = ns.Waters and ns.Waters[mapID]
	return (z and z[1]) or (w and w.n) or ("Map " .. tostring(mapID))
end

function ns.ZoneLevels(mapID)
	local z = ns.G.zones[mapID]
	return z and z[2] or nil
end

-- The zone map (one our data knows) the player is in, walking up from sub-maps.
function ns.CurrentZone()
	local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	local first = mapID
	local guard = 0
	while mapID and guard < 6 do
		if ns.Planner and ns.Planner.HasZone(mapID) then return mapID end
		local info = C_Map.GetMapInfo(mapID)
		if info and info.mapType == (Enum.UIMapType and Enum.UIMapType.Zone or 3) then return mapID end
		mapID = info and info.parentMapID
		guard = guard + 1
	end
	return first
end

function ns.PlayerSide()
	local f = UnitFactionGroup("player")
	if f == "Horde" then return "H" elseif f == "Alliance" then return "A" end
	return nil
end

function ns.GetCVar(name)
	if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
	return GetCVar and GetCVar(name)
end

-- ---------------------------------------------------------------------------
-- Startup
-- ---------------------------------------------------------------------------
ns:On("ADDON_LOADED", function(_, name)
	if name ~= ADDON then return end
	TrepGatheringDB = TrepGatheringDB or {}
	TrepGatheringCharDB = TrepGatheringCharDB or {}
	applyDefaults(TrepGatheringDB, DEFAULTS)
	applyDefaults(TrepGatheringCharDB, CHAR_DEFAULTS)
	TrepGatheringDB.log = TrepGatheringDB.log or {}        -- [mapID] = { [itemID] = count }
	TrepGatheringDB.routeLog = TrepGatheringDB.routeLog or {} -- [routeKey] = { seconds, nodes, items = { [itemID] = n } }
	TrepGatheringDB.lifetime = TrepGatheringDB.lifetime or { gathers = 0, value = 0, seconds = 0, items = {} }
	TrepGatheringDB.history = TrepGatheringDB.history or {}
	if not TrepGatheringDB.spots then
		-- Your spots: [mapID .. ":" .. sub-area] = { map, sub, sessions, gathers, value, seconds, last }.
		-- The first time, it is seeded from the sessions you already have.
		local spots = {}
		for _, h in ipairs(TrepGatheringDB.history) do
			if h.map then
				local key = h.map .. ":"
				local e = spots[key] or { map = h.map, sub = "", sessions = 0, gathers = 0, value = 0, seconds = 0, last = 0 }
				e.sessions = e.sessions + 1
				e.gathers = e.gathers + (h.gathers or 0)
				e.value = e.value + (h.value or 0)
				e.seconds = e.seconds + (h.seconds or 0)
				e.last = math.max(e.last, h.start or 0)
				spots[key] = e
			end
		end
		TrepGatheringDB.spots = spots
	end
	ns.db = TrepGatheringDB
	ns.char = TrepGatheringCharDB
	ns:Fire("DB_READY")
end)

ns:On("PLAYER_LOGIN", function() ns:Fire("LOGIN") end)

-- ---------------------------------------------------------------------------
-- Slash commands and global entry points
-- ---------------------------------------------------------------------------
function TrepGathering_ToggleMain() ns:Fire("TOGGLE_MAIN") end
function TrepGathering_ToggleHUD() ns:Fire("TOGGLE_HUD") end
function TrepGathering_NextPoint() if ns.Route then ns.Route.Advance(1) end end
function TrepGathering_OnCompartmentClick(_, buttonInfo)
	local button = type(buttonInfo) == "table" and buttonInfo.buttonName or buttonInfo
	if button == "RightButton" then ns:Fire("TOGGLE_HUD") else ns:Fire("TOGGLE_MAIN") end
end

SLASH_TREPGATHERING1 = "/tg"
SLASH_TREPGATHERING2 = "/trepgathering"
SlashCmdList.TREPGATHERING = function(msg)
	msg = strtrim(msg or "")
	local cmd, rest = msg:match("^(%S*)%s*(.-)$")
	cmd = string.lower(cmd or "")
	if cmd == "" then
		ns:Fire("TOGGLE_MAIN")
	elseif cmd == "find" or cmd == "farm" then
		ns:Fire("OPEN_MAIN", "farm", rest ~= "" and rest or nil)
	elseif cmd == "hud" then
		ns:Fire("TOGGLE_HUD")
	elseif cmd == "config" or cmd == "settings" or cmd == "options" then
		ns:Fire("OPEN_MAIN", "settings")
	elseif cmd == "next" then
		ns.Route.Advance(1)
	elseif cmd == "stop" then
		ns.Route.Stop()
	elseif cmd == "end" then
		ns.Session.End("manual")
	elseif cmd == "fish" then
		local sub = string.lower(rest or "")
		if ns.fishingOff then ns:Print("Fishing module is off (the standalone TrepAngler addon is enabled).")
		elseif sub == "" or sub == "card" then ns:Fire("TOGGLE_CARD")
		elseif sub == "find" or sub == "finder" then ns:Fire("TOGGLE_FINDER")
		elseif sub == "key" or sub == "bind" then ns:Fire("SHOW_BIND_PROMPT")
		elseif sub == "end" then ns.FishSession.End("manual")
		elseif sub == "loud" then
			ns.db.loud = not ns.db.loud
			ns:Print("Loud fishing " .. (ns.db.loud and "on" or "off"))
			ns:Fire("SETTINGS_CHANGED")
		elseif sub == "config" then ns:Fire("OPEN_FINDER", "settings")
		else ns:Print("/tg fish (Fishing HUD), /tg fish find, /tg fish key, /tg fish loud, /tg fish end, /tg fish config") end
	elseif cmd == "debug" then
		ns.db.debug = not ns.db.debug
		ns:Print("Debug " .. (ns.db.debug and "on" or "off"))
	else
		ns:Print("/tg (window), /tg find <item>, /tg hud, /tg next, /tg stop, /tg end, /tg config, /tg fish")
	end
end
