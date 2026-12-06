local _, ns = ...
if ns.fishingOff then return end

local Session = {}
ns.FishSession = Session

local MAX_RECENT = 200
local HISTORY_KEEP = 30
local endTimer

function Session.Get() return ns.char and ns.char.fishSession end
function Session.IsActive() return Session.Get() ~= nil end

function Session.Start()
	if Session.IsActive() then return Session.Get() end
	ns.char.fishSession = {
		start = time(),
		catches = 0,
		items = {},     -- [itemID] = count
		recent = {},    -- newest first: { id = itemID, n = count, t = time }
		money = 0,      -- coins looted while fishing
		maps = {},      -- [mapID] = catches
	}
	ns:Fire("FISH_SESSION_STARTED")
	ns:Fire("FISH_SESSION_UPDATED")
	return ns.char.fishSession
end

function Session.Elapsed(s)
	s = s or Session.Get()
	if not s then return 0 end
	return math.max(0, (s.stop or time()) - s.start)
end

-- Total estimated value in copper, priced now from the active price source.
function Session.Value(s)
	s = s or Session.Get()
	if not s then return 0 end
	local total = s.money or 0
	for itemID, count in pairs(s.items) do
		total = total + (ns.Prices.Get(itemID) or 0) * count
	end
	return total
end

function Session.PerHour(s)
	s = s or Session.Get()
	local elapsed = Session.Elapsed(s)
	if elapsed < 60 then return 0 end -- too early to say
	return Session.Value(s) / (elapsed / 3600)
end

local function cancelEndTimer()
	if endTimer then endTimer:Cancel(); endTimer = nil end
	local s = Session.Get()
	if s then s.poleOffAt = nil end
end

function Session.End(reason)
	local s = Session.Get()
	-- An automatic end doesn't count the wait after you put the pole away.
	local stopAt = (reason == "auto" and s and s.poleOffAt) or time()
	cancelEndTimer()
	if not s then return end
	s.stop = stopAt
	local value = Session.Value(s)
	local elapsed = Session.Elapsed(s)
	if s.catches > 0 then
		local life = ns.db.fishLifetime
		life.catches = life.catches + s.catches
		life.value = life.value + value
		life.seconds = life.seconds + elapsed
		for itemID, count in pairs(s.items) do
			life.items[itemID] = (life.items[itemID] or 0) + count
		end
		table.insert(ns.db.fishHistory, 1, {
			start = s.start, seconds = elapsed, catches = s.catches, value = value,
			char = UnitName("player"), map = next(s.maps),
		})
		while #ns.db.fishHistory > HISTORY_KEEP do table.remove(ns.db.fishHistory) end
		ns:Print(("Session ended: %d catches, %s (%s per hour) in %s."):format(
			s.catches, ns.FormatMoney(value), ns.FormatMoney(Session.PerHour(s)), ns.FormatDuration(elapsed)))
	end
	ns.char.fishSession = nil
	ns:Fire("FISH_SESSION_ENDED", reason)
	ns:Fire("FISH_SESSION_UPDATED")
end

function Session.SecondsUntilAutoEnd()
	local s = Session.Get()
	if not s or not s.poleOffAt then return nil end
	return math.max(0, s.poleOffAt + (ns.db.autoEndSeconds or 15) - time())
end

local function scheduleAutoEnd()
	local s = Session.Get()
	if not s then return end
	s.poleOffAt = s.poleOffAt or time()
	local remaining = Session.SecondsUntilAutoEnd() or 0
	if endTimer then endTimer:Cancel() end
	endTimer = C_Timer.NewTimer(math.max(1, remaining), function()
		endTimer = nil
		if not ns.Items.IsPoleEquipped() then Session.End("auto") end
	end)
	ns:Fire("FISH_SESSION_UPDATED")
end

-- ---------------------------------------------------------------------------
-- Recording catches
-- ---------------------------------------------------------------------------
local function logCatch(itemID, count)
	local s = Session.Get() or Session.Start()
	s.catches = s.catches + count
	s.items[itemID] = (s.items[itemID] or 0) + count
	local top = s.recent[1]
	if top and top.id == itemID and time() - top.t < 120 then
		top.n = top.n + count
		top.t = time()
	else
		table.insert(s.recent, 1, { id = itemID, n = count, t = time() })
		if #s.recent > MAX_RECENT then table.remove(s.recent) end
	end
	-- Personal catch log by zone and sub-zone, shared by your characters.
	local mapID = ns.CurrentWaterMap()
	if mapID then
		s.maps[mapID] = (s.maps[mapID] or 0) + count
		local zone = ns.db.fishLog[mapID] or { _sub = {} }
		ns.db.fishLog[mapID] = zone
		zone[itemID] = (zone[itemID] or 0) + count
		local sub = GetSubZoneText()
		if sub and sub ~= "" then
			zone._sub[sub] = zone._sub[sub] or {}
			zone._sub[sub][itemID] = (zone._sub[sub][itemID] or 0) + count
		end
	end
end

local lootRecorded = false
local fishingLootOpen = false
local moneyBefore

local function itemIDFromLink(link)
	if not link then return nil end
	return tonumber(link:match("item:(%d+)"))
end

ns:On("LOOT_READY", function(_, autoLoot)
	if lootRecorded then return end
	if not IsFishingLoot() then return end
	lootRecorded, fishingLootOpen = true, true
	moneyBefore = GetMoney()
	local n = GetNumLootItems()
	for slot = 1, n do
		local link = GetLootSlotLink(slot)
		local itemID = itemIDFromLink(link)
		if itemID then
			local _, _, quantity = GetLootSlotInfo(slot)
			logCatch(itemID, (quantity and quantity > 0) and quantity or 1)
		end
	end
	ns:Fire("FISH_SESSION_UPDATED")
	ns:Fire("CAUGHT")
	-- "Catch all": take everything if the game's own auto loot didn't.
	if ns.db.autoLoot and not autoLoot then
		for slot = n, 1, -1 do LootSlot(slot) end
	end
end)

ns:On("LOOT_CLOSED", function()
	if fishingLootOpen and moneyBefore then
		local gained = GetMoney() - moneyBefore
		local s = Session.Get()
		if gained > 0 and s then
			s.money = (s.money or 0) + gained
			ns:Fire("FISH_SESSION_UPDATED")
		end
	end
	lootRecorded, fishingLootOpen, moneyBefore = false, false, nil
end)

-- ---------------------------------------------------------------------------
-- Start and stop with the pole
-- ---------------------------------------------------------------------------
ns:Listen("POLE_EQUIPPED", function()
	cancelEndTimer()
	Session.Start()
	ns:Fire("FISH_SESSION_UPDATED")
end)
ns:Listen("FISHING_START", function()
	cancelEndTimer()
	Session.Start()
end)
ns:Listen("POLE_UNEQUIPPED", scheduleAutoEnd)

ns:Listen("LOGIN", function()
	local s = Session.Get()
	if not s then return end
	if ns.Items.IsPoleEquipped() then
		cancelEndTimer()
	else
		scheduleAutoEnd() -- picks up the remaining time if you reloaded mid-countdown
	end
end)

ns:Listen("SETTINGS_CHANGED", function()
	if Session.Get() and Session.Get().poleOffAt then scheduleAutoEnd() end
end)
