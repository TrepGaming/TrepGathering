local _, ns = ...
local G = ns.G

-- "Where do I farm X?": every route that can give an item, with an estimated items per hour.
--
-- Nodes (Herbalism, Mining), per route (a loop through a zone's spawn points of one node kind):
--   nodes/hr = 3600 * up / (max(lapYards / speed, respawn) + gatherSeconds * up)
--   items/hr = nodes/hr * average items of that kind per node (players' recorded gathers)
-- Beasts (Skinning), per Polestar beast area:
--   seconds per beast = killSeconds + (lapYards / speed) / beasts
--   skins/hr = min(3600 / seconds per beast, beasts * 3600 / respawn)
--   items/hr = skins/hr * average items per skin at the area's beast levels
-- "up" is how many of the route's nodes are up at once (from the server's spawn pools). Real
-- respawns and other players aren't known: your own logged rate on a route replaces the estimate.

local Pl = {}
ns.Planner = Pl

local SPEEDS = { foot = 7, mount60 = 11.2, mount100 = 14 }
Pl.SPEED_LABELS = { auto = "Auto (by level)", foot = "On foot", mount60 = "Mount 60%", mount100 = "Mount 100%" }

local byItem      -- [itemID] = { candidate, ... }
local itemList    -- sorted itemIDs
local zonesKnown = {}
local decoded = {}  -- [key] = { {x, y}, ... } in 0-1 map units
local laps = {}     -- [key] = yards

function Pl.Speed()
	local mode = ns.db.speedMode
	if mode == "auto" then
		local lvl = UnitLevel("player") or 1
		mode = lvl >= 60 and "mount100" or lvl >= 40 and "mount60" or "foot"
	end
	return SPEEDS[mode] or 7, mode
end

function Pl.HasZone(mapID) return zonesKnown[mapID] == true end

local function decode(s)
	local pts = {}
	for i = 1, #s - 5, 6 do
		pts[#pts + 1] = { tonumber(s:sub(i, i + 2)) / 1000, tonumber(s:sub(i + 3, i + 5)) / 1000 }
	end
	return pts
end

function Pl.Points(key)
	if decoded[key] then return decoded[key] end
	local c = Pl.Get(key)
	if not c then return nil end
	decoded[key] = decode(c.src.pts)
	return decoded[key]
end

-- ---------------------------------------------------------------------------
-- Geometry. Route points are stored in each zone's Classic Era map frame. Forever moved and
-- rescaled some zone maps, so points are turned into world coordinates (yards) with the Era
-- bounds (Polestar's MapFrames) and placed on whatever map is showing with the game's own
-- C_Map.GetMapPosFromWorldPos. World X runs north, world Y runs west.
-- ---------------------------------------------------------------------------
local worldCache = {}

local function vec(x, y)
	if CreateVector2D then return CreateVector2D(x, y) end
	return { x = x, y = y, GetXY = function(v) return v.x, v.y end }
end
Pl.vec = vec

local function xyOf(v)
	if not v then return nil end
	if v.GetXY then return v:GetXY() end
	return v.x, v.y
end
Pl.xyOf = xyOf

-- Era map point (0-1) to continent and world position.
function Pl.EraToWorld(mapID, x, y)
	local f = G.frames[mapID]
	if f then
		local c, left, right, top, bottom = f[1], f[2], f[3], f[4], f[5]
		return c, top + (bottom - top) * y, left + (right - left) * x
	end
	if C_Map.GetWorldPosFromMapPos then
		local c, pos = C_Map.GetWorldPosFromMapPos(mapID, vec(x, y))
		local wx, wy = xyOf(pos)
		if c and wx then return c, wx, wy end
	end
	return nil
end

-- A route's points in world coordinates: { c = continent, { wx, wy }, ... }.
function Pl.World(key)
	if worldCache[key] then return worldCache[key] end
	local c = Pl.Get(key)
	if c and c.world then worldCache[key] = c.world; return c.world end
	local pts = c and Pl.Points(key)
	if not pts then return nil end
	local out = {}
	for i, p in ipairs(pts) do
		local cont, wx, wy = Pl.EraToWorld(c.z, p[1], p[2])
		if not cont then return nil end
		out.c = out.c or cont
		out[i] = { wx, wy }
	end
	worldCache[key] = out
	return out
end

-- Where the player stands in the world: continent, wx, wy.
function Pl.PlayerWorld()
	local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	if not map then return nil end
	local pos = C_Map.GetPlayerMapPosition(map, "player")
	local x, y = xyOf(pos)
	if not x or ns.IsSecret(x) then return nil end
	local c, wpos = C_Map.GetWorldPosFromMapPos(map, pos)
	local wx, wy = xyOf(wpos)
	if not c or not wx then return nil end
	return c, wx, wy
end

-- Loop length in yards (the walk back to the first point included).
function Pl.LapYards(key)
	if laps[key] then return laps[key] end
	local c = Pl.Get(key)
	if not c then return 0 end
	if c.kind == "beast" then laps[key] = c.src.lap; return c.src.lap end
	local w = Pl.World(key)
	local total = 0
	if w then
		for i = 1, #w do
			local a, b = w[i], w[i % #w + 1]
			total = total + math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		end
	end
	laps[key] = total
	return total
end

local function minLevel(str)
	return str and tonumber(str:match("^(%d+)")) or nil
end

local function build()
	byItem, itemList = {}, {}
	local function add(itemID, cand, perUnit)
		if perUnit < 0.01 then return end
		if not byItem[itemID] then byItem[itemID] = {}; itemList[#itemList + 1] = itemID end
		table.insert(byItem[itemID], { c = cand, per = perUnit })
	end
	Pl.byKey = {}
	for i, r in ipairs(G.routes) do
		local kind = G.kinds[r.k]
		local cand = { key = "n" .. i, kind = "node", prof = kind.p, nodeKind = r.k, z = r.z, src = r,
			cluster = r.c, level = minLevel(ns.ZoneLevels(r.z)) }
		Pl.byKey[cand.key] = cand
		zonesKnown[r.z] = true
		for itemID, per in pairs(kind.y) do add(itemID, cand, per) end
	end
	Pl.nodeItems = {}
	for _, itemID in ipairs(itemList) do Pl.nodeItems[itemID] = true end
	for _, itemID in ipairs(ns.Beasts.Items()) do
		if not byItem[itemID] then byItem[itemID] = {}; itemList[#itemList + 1] = itemID end
	end
	table.sort(itemList)
end

function Pl.Get(key)
	if not byItem then build() end
	if not Pl.byKey[key] and type(key) == "string" and key:sub(1, 1) == "s" then
		local itemID = tonumber(key:match("^s(%d+):"))
		if itemID then
			for _, e in ipairs(ns.Beasts.Candidates(itemID)) do Pl.byKey[e.c.key] = e.c end
		end
	end
	return Pl.byKey[key]
end

function Pl.Items()
	if not byItem then build() end
	return itemList
end

function Pl.ProfOfItem(itemID)
	if not byItem then build() end
	local list = byItem[itemID]
	if list and list[1] then return list[1].c.prof end
	return byItem[itemID] and "s" or nil
end

-- Skill thresholds { start, yellow, green, grey } for a place: the node kind's, or for beasts from
-- the area's highest level (needed to skin all of them) to the lowest level's grey.
function Pl.CandThresholds(c)
	local P = ns.Prof
	if c.kind == "beast" then
		local hi, lo = P.SkinThresholds(c.src.b), P.SkinThresholds(c.src.a)
		if not hi or not lo then return nil end
		return { hi[1], hi[2], hi[3], math.max(hi[1], lo[4]) }
	end
	local k = G.kinds[c.nodeKind]
	return k and k.r
end

-- Thresholds for an item: the easiest node kind that gives it, or the lowest beast that drops it.
local itemThr = {}
function Pl.ItemThresholds(itemID)
	if not byItem then build() end
	if itemThr[itemID] ~= nil then return itemThr[itemID] or nil end
	local best
	for _, e in ipairs(byItem[itemID] or {}) do
		local k = e.c.nodeKind and G.kinds[e.c.nodeKind]
		if k and k.r and (not best or k.r[1] < best[1]) then best = k.r end
	end
	if not best and not Pl.nodeItems[itemID] then
		local lv = ns.Beasts.LowestLevel(itemID)
		best = lv and ns.Prof.SkinThresholds(lv)
	end
	itemThr[itemID] = best or false
	return best
end

-- Label shown for a route.
function Pl.Label(c)
	local zone = ns.MapName(c.z)
	if c.kind == "beast" then
		return ("%s: %s%s"):format(zone, c.src.n, c.src.part > 0 and (" (part " .. c.src.part .. ")") or "")
	end
	if c.cluster == 0 then return ("%s: whole zone"):format(zone) end
	return ("%s: part %d"):format(zone, c.cluster)
end

function Pl.Detail(c)
	if c.kind == "beast" then
		local lv = c.src.a == c.src.b and tostring(c.src.a) or (c.src.a .. "-" .. c.src.b)
		return ("Level %s%s, %d spawns, loop %d yd, respawn %ds"):format(lv, c.src.elite and " elite" or "", c.src.c,
			Pl.LapYards(c.key), c.src.rs)
	end
	return ("%s: %d spawns, ~%.1f up at once, loop %d yd, respawn %ds"):format(c.nodeKind, c.src.sp, c.src.up,
		Pl.LapYards(c.key), c.src.rs)
end

-- Estimated units (nodes or skins) per hour on a candidate.
function Pl.UnitsPerHour(c)
	local speed = Pl.Speed()
	local lapSec = Pl.LapYards(c.key) / speed
	if c.kind == "beast" then
		local n = math.max(1, c.src.c)
		local perBeast = (ns.db.killSeconds or 20) + lapSec / n
		return math.min(3600 / perBeast, n * 3600 / math.max(1, c.src.rs))
	end
	local up = c.src.up
	return 3600 * up / (math.max(lapSec, c.src.rs) + (ns.db.gatherSeconds or 4) * up)
end

-- Your logged units per hour on this route, once you have 20+ minutes on it.
function Pl.LoggedPerHour(key)
	local log = ns.db.routeLog[key]
	if not log or (log.seconds or 0) < 1200 then return nil end
	return log.nodes / (log.seconds / 3600), log
end

-- Requirements check: returns "ok", or a short reason shown in the list.
function Pl.Check(c)
	local P = ns.Prof
	local skill = P.Skill(c.prof)
	local need
	if c.kind == "beast" then
		local t = P.SkinThresholds(c.src.b)
		need = t and t[1]
	else
		local k = G.kinds[c.nodeKind]
		need = k.r and k.r[1]
	end
	if need and (not skill or skill < need) then return ("needs %s %d"):format(P.LABELS[c.prof], need), "skill" end
	local lvl = UnitLevel("player") or 1
	if c.level and c.level > lvl + (ns.db.maxLevelsAbove or 2) then return ("level %d+ area"):format(c.level), "level" end
	if c.elite then return "elite: bring a group", "elite" end
	return nil
end

-- Ranked candidates for an item: { c, per, rate (items/hr), logged, note, why }.
function Pl.Rank(itemID)
	if not byItem then build() end
	local list = {}
	for _, e in ipairs(byItem[itemID] or {}) do list[#list + 1] = e end
	for _, e in ipairs(ns.Beasts.Candidates(itemID)) do
		Pl.byKey[e.c.key] = e.c
		list[#list + 1] = e
	end
	local out = {}
	for _, e in ipairs(list) do
		local c = e.c
		local show = true
		if show then
			local units = Pl.UnitsPerHour(c)
			local logged = Pl.LoggedPerHour(c.key)
			local note, why = Pl.Check(c)
			out[#out + 1] = { c = c, per = e.per, rate = units * e.per, logged = logged and logged * e.per or nil,
				note = note, why = why }
		end
	end
	table.sort(out, function(a, b)
		local ra = a.logged or a.rate
		local rb = b.logged or b.rate
		if (a.note == nil) ~= (b.note == nil) then return a.note == nil end
		return ra > rb
	end)
	-- Best route per zone first, then the other routes in the same zones as alternates.
	local seen, best, rest = {}, {}, {}
	for _, r in ipairs(out) do
		if not seen[r.c.z] then seen[r.c.z] = true; best[#best + 1] = r; r.alt = false
		else rest[#rest + 1] = r; r.alt = true end
	end
	for _, r in ipairs(rest) do best[#best + 1] = r end
	-- Common leathers drop from hundreds of beasts: keep the list to the best 60.
	for i = #best, 61, -1 do best[i] = nil end
	return best
end

function Pl.Invalidate() wipe(laps) end
ns:Listen("SETTINGS_CHANGED", function() end)
ns:Listen("LOGIN", function()
	-- Ask the client for every item name so the search box can find them.
	for _, itemID in ipairs(Pl.Items()) do
		if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
	end
end)
