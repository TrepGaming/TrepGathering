local _, ns = ...

-- Gathering sessions: start on your first herb, ore or skin (Settings can turn that off, so they only
-- start from the HUD or the floating button); end after a few idle minutes
-- (Settings) or with /tg end. A gather is a loot window that opens within a few seconds of
-- a Herb Gathering, Mining or Skinning cast.

local Session = {}
ns.Session = Session

local MAX_RECENT = 2000
local HISTORY_KEEP = 30
local PENDING_SECONDS = 6

-- Rank spells of each gathering cast (Classic IDs); matched by name too, so other ranks or
-- Forever-only IDs still count.
local GATHER_SPELLS = {
	h = { 2366, 2368, 3570, 11993 },
	m = { 2575, 2576, 3564, 10248 },
	s = { 8613, 8617, 8618, 10768 },
}
local ENGLISH = { ["Herb Gathering"] = "h", ["Mining"] = "m", ["Skinning"] = "s" }
local spellProf, nameProf = {}, {}
for key, ids in pairs(GATHER_SPELLS) do for _, id in ipairs(ids) do spellProf[id] = key end end

local function buildNames()
	for name, key in pairs(ENGLISH) do nameProf[name] = key end
	if not (C_Spell and C_Spell.GetSpellName) then return end
	for id, key in pairs(spellProf) do
		local name = C_Spell.GetSpellName(id)
		if name then nameProf[name] = key end
	end
end

function Session.Get() return ns.char and ns.char.session end
function Session.IsActive() return Session.Get() ~= nil end

function Session.Start(manual)
	if Session.IsActive() then return Session.Get() end
	local sub = GetSubZoneText and GetSubZoneText() or ""
	if ns.IsSecret(sub) then sub = "" end
	ns.char.session = { start = time(), last = time(), gathers = 0, byProf = {}, profItems = {}, items = {}, recent = {},
		maps = {}, manual = manual or nil, startMap = ns.CurrentZone(), startSub = sub or "" }
	ns:Fire("SESSION_STARTED")
	ns:Fire("SESSION_UPDATED")
	return ns.char.session
end

function Session.Elapsed(s)
	s = s or Session.Get()
	if not s then return 0 end
	return math.max(0, (s.stop or time()) - s.start)
end

function Session.Value(s)
	s = s or Session.Get()
	if not s then return 0 end
	local total = 0
	for itemID, count in pairs(s.items) do total = total + (ns.Prices.Get(itemID) or 0) * count end
	return total
end

function Session.PerHour(s)
	s = s or Session.Get()
	local elapsed = Session.Elapsed(s)
	if elapsed < 60 then return 0 end
	return Session.Value(s) / (elapsed / 3600)
end

function Session.End(reason)
	local s = Session.Get()
	if not s then return end
	s.stop = (reason == "auto" and s.last) or time()
	local value, elapsed = Session.Value(s), Session.Elapsed(s)
	if s.gathers > 0 then
		local life = ns.db.lifetime
		life.gathers = life.gathers + s.gathers
		life.value = life.value + value
		life.seconds = life.seconds + elapsed
		for itemID, count in pairs(s.items) do life.items[itemID] = (life.items[itemID] or 0) + count end
		local map = s.startMap or next(s.maps)
		table.insert(ns.db.history, 1, { start = s.start, seconds = elapsed, gathers = s.gathers, value = value,
			char = UnitName("player"), map = map, sub = s.startSub, byProf = s.byProf })
		if map then
			local key = map .. ":" .. (s.startSub or "")
			local e = ns.db.spots[key] or { map = map, sub = s.startSub or "", sessions = 0, gathers = 0, value = 0, seconds = 0, last = 0 }
			e.sessions = e.sessions + 1
			e.gathers = e.gathers + s.gathers
			e.value = e.value + value
			e.seconds = e.seconds + elapsed
			e.last = s.start
			ns.db.spots[key] = e
		end
		while #ns.db.history > HISTORY_KEEP do table.remove(ns.db.history) end
		ns:Print(("Session ended: %d gathers, %s (%s per hour) in %s."):format(
			s.gathers, ns.FormatMoney(value), ns.FormatMoney(Session.PerHour(s)), ns.FormatDuration(elapsed)))
	end
	ns.char.session = nil
	ns:Fire("SESSION_ENDED", reason)
	ns:Fire("SESSION_UPDATED")
end

-- Every gather's items are logged on their own, newest first, for the HUD's gather log.
local function logItem(s, itemID, count, prof)
	s.items[itemID] = (s.items[itemID] or 0) + count
	s.profItems = s.profItems or {}
	s.profItems[prof] = (s.profItems[prof] or 0) + count
	table.insert(s.recent, 1, { id = itemID, n = count, t = time(), p = prof })
	if #s.recent > MAX_RECENT then table.remove(s.recent) end
	local mapID = ns.CurrentZone()
	if mapID then
		local zone = ns.db.log[mapID] or {}
		ns.db.log[mapID] = zone
		zone[itemID] = (zone[itemID] or 0) + count
	end
end

-- ---------------------------------------------------------------------------
-- Detecting gathers
-- ---------------------------------------------------------------------------
local pending -- { prof, t }
local lootRecorded = false

ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
	if unit ~= "player" or ns.IsSecret(spellID) then return end
	local key = spellProf[spellID]
	if not key and C_Spell and C_Spell.GetSpellName then
		local name = C_Spell.GetSpellName(spellID)
		key = name and nameProf[name]
	end
	if key then pending = { prof = key, t = GetTime() } end
end)

ns:On("LOOT_READY", function()
	if lootRecorded or not pending or GetTime() - pending.t > PENDING_SECONDS then return end
	if IsFishingLoot and IsFishingLoot() then return end
	lootRecorded = true
	local prof = pending.prof
	pending = nil
	local s = Session.Get()
	if not s and ns.db.sessionAutoStart == false then
		-- No session and auto start is off: the gather still counts for the route's own rate.
		if ns.Route then ns.Route.LogGather(prof) end
		ns:Fire("GATHERED", prof)
		return
	end
	s = s or Session.Start()
	s.gathers = s.gathers + 1
	s.last = time()
	s.byProf[prof] = (s.byProf[prof] or 0) + 1
	local mapID = ns.CurrentZone()
	if mapID then s.maps[mapID] = (s.maps[mapID] or 0) + 1 end
	for slot = 1, GetNumLootItems() do
		local link = GetLootSlotLink(slot)
		local itemID = link and tonumber(link:match("item:(%d+)"))
		if itemID then
			local _, _, quantity = GetLootSlotInfo(slot)
			logItem(s, itemID, (quantity and quantity > 0) and quantity or 1, prof)
		end
	end
	if ns.Route then ns.Route.LogGather(prof) end
	ns:Fire("GATHERED", prof)
	ns:Fire("SESSION_UPDATED")
end)

ns:On("LOOT_CLOSED", function() lootRecorded = false end)

-- Auto end after idle minutes.
C_Timer.NewTicker(15, function()
	local s = Session.Get()
	if s and ns.db and (ns.db.autoEndMinutes or 0) > 0 and time() - (s.last or s.start) >= ns.db.autoEndMinutes * 60 then
		Session.End("auto")
	end
end)

ns:Listen("LOGIN", buildNames)
