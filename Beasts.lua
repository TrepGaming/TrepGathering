local _, ns = ...
local G = ns.G

-- Skinning areas, built in game from Data_Beasts.lua (G.beastDB), bundled with the addon:
--   npc[id]          = { name, nil, minLv, maxLv, rank }
--   mp["c"..id]      = { { uiMapID, x, y, ... } }  spots on Forever's zone maps, tenths of a percent (ForeverDB.net)
--   spw["c"..id]     = { { continent, wx, wy, ... } } world spawns for beasts ForeverDB.net doesn't list (CMaNGOS)
--   skin[item]       = { npc, chance per 10000, ... } skin chances recorded in Forever (forever-db / Drop Tables)
--   resp["c"..id]    = respawn seconds seen in Forever
-- Per creature and item the Forever skin chance wins; CMaNGOS's loot table (G.skinLoot) fills the rest. Spots are
-- grouped by zone, split into up to three loops for big groups, and ordered into a walking loop.

local B = {}
ns.Beasts = B

local FDB
local byItem       -- [itemID] = { [npc] = expected per skin }
local sourceOf     -- ["npc:item"] = "forever" | "classic"
local candCache = {} -- [itemID] = { cand, ... }
local ZONE_TYPE = Enum.UIMapType and Enum.UIMapType.Zone or 3

function B.Load()
	FDB = FDB or G.beastDB
	return FDB
end

function B.Available() return B.Load() ~= nil end


local function buildIndex()
	byItem, sourceOf = {}, {}
	local db = B.Load()
	-- Classic fallback first, then ForeverDB overwrites what it has.
	for npc, loot in pairs(G.skinLoot) do
		for itemID, v in pairs(loot) do
			if type(itemID) == "number" then
				byItem[itemID] = byItem[itemID] or {}
				byItem[itemID][npc] = v
				sourceOf[npc .. ":" .. itemID] = "classic"
			end
		end
	end
	if db and db.skin then
		for itemID, list in pairs(db.skin) do
			byItem[itemID] = byItem[itemID] or {}
			for i = 1, #list - 1, 2 do
				local npc, chance = list[i], list[i + 1]
				if chance and chance > 0 then
					byItem[itemID][npc] = chance / 10000
					sourceOf[npc .. ":" .. itemID] = "forever"
				end
			end
		end
	end
end

function B.Items()
	if not byItem then buildIndex() end
	local out = {}
	for itemID in pairs(byItem) do out[#out + 1] = itemID end
	return out
end

-- Level of the lowest beast that drops this skin (for the skill column), or nil.
function B.LowestLevel(itemID)
	if not byItem then buildIndex() end
	local db = B.Load()
	local low
	for npc, per in pairs(byItem[itemID] or {}) do
		local info = db and db.npc and db.npc[npc]
		local lv = info and (info[4] or info[3])
		if lv and per >= 0.01 and (not low or lv < low) then low = lv end
	end
	return low
end

function B.Source(npc, itemID)
	if not sourceOf then buildIndex() end
	return sourceOf[npc .. ":" .. itemID]
end

-- ---------------------------------------------------------------------------
-- Geometry helpers
-- ---------------------------------------------------------------------------
local function zoneOf(cont, wx, wy)
	local map = C_Map.GetMapPosFromWorldPos(cont, ns.Planner.vec(wx, wy))
	local guard = 0
	while map and guard < 8 do
		local info = C_Map.GetMapInfo(map)
		if not info then return nil end
		if info.mapType == ZONE_TYPE then return map end
		if info.mapType < ZONE_TYPE then return nil end
		map = info.parentMapID
		guard = guard + 1
	end
	return nil
end

local function d2(a, b) return (a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 end

local function tour(pts)
	local n = #pts
	if n < 3 then return pts end
	local left, path = {}, { pts[1] }
	for i = 2, n do left[#left + 1] = pts[i] end
	while #left > 0 do
		local last, bi, bd = path[#path], 1, math.huge
		for i, p in ipairs(left) do
			local d = d2(last, p)
			if d < bd then bi, bd = i, d end
		end
		path[#path + 1] = table.remove(left, bi)
	end
	local dist = function(a, b) return math.sqrt(d2(a, b)) end
	for _ = 1, 8 do
		local improved = false
		for i = 1, n - 2 do
			for j = i + 2, (i == 1) and (n - 1) or n do
				local a, b, c, d = path[i], path[i + 1], path[j], path[j % n + 1]
				if dist(a, c) + dist(b, d) < dist(a, b) + dist(c, d) - 0.01 then
					local lo, hi = i + 1, j
					while lo < hi do path[lo], path[hi] = path[hi], path[lo]; lo, hi = lo + 1, hi - 1 end
					improved = true
				end
			end
		end
		if not improved then break end
	end
	return path
end

local function kmeans(pts, k)
	table.sort(pts, function(a, b) return a[1] < b[1] end)
	local cents = {}
	for i = 1, k do cents[i] = { pts[math.floor((i - 0.5) * #pts / k) + 1][1], pts[math.floor((i - 0.5) * #pts / k) + 1][2] } end
	local groups
	for _ = 1, 20 do
		groups = {}
		for i = 1, k do groups[i] = {} end
		for _, p in ipairs(pts) do
			local bi, bd = 1, math.huge
			for i, c in ipairs(cents) do local d = d2(p, c); if d < bd then bi, bd = i, d end end
			table.insert(groups[bi], p)
		end
		for i, g in ipairs(groups) do
			if #g > 0 then
				local sx, sy = 0, 0
				for _, p in ipairs(g) do sx, sy = sx + p[1], sy + p[2] end
				cents[i] = { sx / #g, sy / #g }
			end
		end
	end
	local out = {}
	for _, g in ipairs(groups) do if #g >= 4 then out[#out + 1] = g end end
	return out
end

local function lapOf(path)
	local total = 0
	for i = 1, #path do total = total + math.sqrt(d2(path[i], path[i % #path + 1])) end
	return #path > 1 and total or 0
end

-- ---------------------------------------------------------------------------
-- Candidates for an item
-- ---------------------------------------------------------------------------
local seq = 0
function B.Candidates(itemID)
	if candCache[itemID] then return candCache[itemID] end
	if not byItem then buildIndex() end
	local db = B.Load()
	local out = {}
	candCache[itemID] = out
	local npcs = byItem[itemID]
	if not npcs or not db then return out end
	for npc, per in pairs(npcs) do
		local info = db.npc and db.npc[npc]
		local groups = db.spw and db.spw["c" .. npc] or {}
		if info and per >= 0.01 then
			local byZone = {}
			for _, g in ipairs(db.mp and db.mp["c" .. npc] or {}) do
				local z = g[1]
				for i = 2, #g - 1, 2 do
					local cont, pos = C_Map.GetWorldPosFromMapPos(z, ns.Planner.vec(g[i] / 1000, g[i + 1] / 1000))
					local wx, wy = ns.Planner.xyOf(pos)
					if cont and wx then
						byZone[z] = byZone[z] or { c = cont }
						table.insert(byZone[z], { wx, wy })
					end
				end
			end
			for _, g in ipairs(groups) do
				local cont = g[1]
				for i = 2, #g - 1, 2 do
					local wx, wy = g[i], g[i + 1]
					local z = zoneOf(cont, wx, wy)
					if z then
						byZone[z] = byZone[z] or { c = cont }
						table.insert(byZone[z], { wx, wy })
					end
				end
			end
			local respawn = (db.resp and db.resp["c" .. npc]) or (G.skinLoot[npc] and G.skinLoot[npc].rs) or 300
			for z, pts in pairs(byZone) do
				local parts = (#pts >= 30) and kmeans(pts, math.min(3, math.floor(#pts / 15))) or { pts }
				for pi, part in ipairs(parts) do
					local path = tour(part)
					seq = seq + 1
					local key = ("s%d:%d:%d:%d"):format(itemID, npc, z, pi)
					local cand = {
						key = key, kind = "beast", prof = "s", z = z, npc = npc,
						level = info[3], elite = (info[5] or 0) > 0,
						src = { n = info[1], a = info[3] or 1, b = info[4] or info[3] or 1, c = #part,
							lap = lapOf(path), rs = respawn, part = #parts > 1 and pi or 0,
							elite = (info[5] or 0) > 0 },
						world = { c = pts.c },
						source = B.Source(npc, itemID),
						spots = (db.mp and db.mp["c" .. npc]) and "forever" or "classic",
					}
					for i, p in ipairs(path) do cand.world[i] = p end
					out[#out + 1] = { c = cand, per = per }
				end
			end
		end
	end
	return out
end

function B.Reset() byItem, sourceOf = nil, nil; wipe(candCache) end
