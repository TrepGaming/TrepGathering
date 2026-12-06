local _, ns = ...

-- Where to train the next rank of a gathering profession or Fishing.
-- Trainer list and coordinates: Warcraft Tavern's WoW Forever profession trainer guide (Dec 2026),
-- full trainers only (every trainer outside the starting areas teaches all four ranks). Rank
-- requirements (skill and character level): WoW Forever profession guides (Journeyman 50/10,
-- Expert 125/20, Artisan 200/35). Fishing: trainers teach up to Journeyman; Expert is a book from
-- Old Man Heming in Booty Bay; Artisan is Nat Pagle's quest in Dustwallow Marsh.
-- side: "A" Alliance, "H" Horde, "N" both. Map IDs are uiMapIDs; x, y are percent.

local T = {}
ns.Trainers = T

local SW, OG, IF, TB, DN, UC = 1453, 1454, 1455, 1456, 1457, 1458
local ZEPHRAS, RIVERGLADES = 2521, 2548

T.LIST = {
	h = {
		{ "Alma Jainrose", "A", 1433, 16.8, 46.8, "Lakeshire" },
		{ "Brant Jasperbloom", "A", 1445, 64.1, 47.5, "Theramore Isle" },
		{ "Cylania Rootstalker", "A", 1440, 50.6, 67.0, "Silverwind Refuge" },
		{ "Edward Egan", "A", 1416, 18.4, 63.4, "Dalaran" },
		{ "Firodren Mooncaller", "A", DN, 47.9, 68.6, "Temple Gardens" },
		{ "Herbalist Pomeroy", "A", 1429, 39.9, 48.3, "outside Stormwind" },
		{ "Kali Healtouch", "A", 1432, 36.6, 48.4, "Thelsamar" },
		{ "Malorne Bladeleaf", "A", 1438, 57.7, 60.6, "Dolanaar" },
		{ "Reyna Stonebranch", "A", IF, 55.6, 58.0, "The Great Forge" },
		{ "Shylamiir", "A", SW, 31.4, 62.9, "The Park" },
		{ "Tannysa", "A", SW, 54.5, 83.9, "Mage Quarter" },
		{ "Telurinon Moonshadow", "A", 1437, 8.0, 55.9, "Menethil Harbor" },
		{ "Angrun", "H", 1434, 32.2, 27.6, "Grom'gol Base Camp" },
		{ "Aranae Venomblood", "H", 1424, 61.8, 19.7, "Tarren Mill" },
		{ "Faruza", "H", 1420, 59.9, 52.1, "Brill" },
		{ "Jandi", "H", OG, 55.6, 40.0, "The Drag" },
		{ "Komin Winterhoof", "H", TB, 49.7, 39.6, "Middle Rise" },
		{ "Martha Alliestar", "H", UC, 54.8, 50.1, "The Apothecarium" },
		{ "Mishiki", "H", 1411, 55.4, 75.1, "Sen'jin Village" },
		{ "Ruw", "H", 1444, 76.0, 43.4, "Camp Mojache" },
		{ "Flora Silverwind", "N", 1434, 27.6, 77.8, "Booty Bay" },
		{ "Halassa Fernbreeze", "N", ZEPHRAS, 43.1, 43.5, "Shen'dar Village" },
		{ "Malvor", "N", 1450, 45.6, 46.8, "Nighthaven" },
		{ "Syriel Nightrain", "N", ZEPHRAS, 57.9, 75.5, "Valanaar" },
	},
	m = {
		{ "Brock Stoneseeker", "A", 1432, 37.2, 46.9, "Thelsamar" },
		{ "Dank Drizzlecut", "A", 1426, 69.1, 55.5, "Gol'Bolar Quarry" },
		{ "Gelman Stonehand", "A", SW, 59.1, 37.7, "Dwarven District" },
		{ "Geofram Bouldertoe", "A", IF, 50.3, 28.0, "The Great Forge" },
		{ "Kurdram Stonehammer", "A", 1439, 38.2, 41.0, "Auberdine" },
		{ "Matt Johnson", "A", 1431, 74.0, 49.6, "Darkshire" },
		{ "Yarr Hammerstone", "A", 1426, 50.0, 50.4, "Kharanos" },
		{ "Brek Stonehoof", "H", TB, 34.5, 57.5, "Middle Rise" },
		{ "Brom Killian", "H", UC, 55.9, 36.0, "The War Quarter" },
		{ "Johan Focht", "H", 1421, 43.3, 40.6, "The Sepulcher" },
		{ "Krunn", "H", 1411, 51.8, 40.7, "Razor Hill" },
		{ "Makaru", "H", OG, 73.0, 27.0, "Valley of Honor" },
		{ "Grungle", "N", RIVERGLADES, 77.7, 51.9, "Powderfuse Port" },
		{ "Halavuul Cragwind", "N", ZEPHRAS, 65.4, 80.4, "Valanaar" },
		{ "Messana Crestwind", "N", ZEPHRAS, 44.7, 44.5, "Shen'dar Village" },
		{ "Pikkle", "N", 1446, 51.0, 28.0, "Gadgetzan" },
	},
	s = {
		{ "Balthus Stoneflayer", "A", IF, 39.6, 32.8, "The Great Forge" },
		{ "Eladriel", "A", DN, 64.2, 21.7, "Craftsmen's Terrace" },
		{ "Helene Peltskinner", "A", 1429, 46.3, 62.2, "Goldshire" },
		{ "Jayla", "A", 1440, 50.1, 67.2, "Silverwind Refuge" },
		{ "Maris Granger", "A", SW, 72.3, 62.3, "Old Town" },
		{ "Radnaal Maneweaver", "A", 1438, 42.1, 50.0, "outside Darnassus" },
		{ "Wilma Ranthal", "A", 1433, 83.6, 71.1, "Shalewind Canyon" },
		{ "Dranh", "H", 1413, 45.1, 59.0, "Camp Taurajo" },
		{ "Killian Hagey", "H", UC, 71.0, 59.5, "Rogues' Quarter" },
		{ "Kulleg Stonehorn", "H", 1444, 74.4, 43.0, "Camp Mojache" },
		{ "Malux", "H", 1443, 23.2, 69.8, "Shadowprey Village" },
		{ "Mooranta", "H", TB, 44.7, 43.3, "Middle Rise" },
		{ "Rand Rhobart", "H", 1420, 65.6, 60.1, "camp near Undercity" },
		{ "Thuwd", "H", OG, 63.1, 45.3, "The Drag" },
		{ "Yonn Deepcut", "H", 1412, 45.0, 61.4, "Bloodhoof Village" },
		{ "Ishlee Breezewhisper", "N", ZEPHRAS, 59.6, 75.9, "Valanaar" },
		{ "Mendalass Tattermend", "N", ZEPHRAS, 43.2, 43.4, "Shen'dar Village" },
	},
	f = {
		{ "Androl Oakhand", "A", 1438, 55.8, 93.5, "Rut'theran Village" },
		{ "Arnold Leland", "A", SW, 55.1, 69.6, "Trade District" },
		{ "Astaia", "A", DN, 47.5, 56.5, "Temple Gardens" },
		{ "Brannock", "A", 1444, 32.2, 41.4, "Feathermoon Stronghold" },
		{ "Donald Rabonne", "A", 1424, 50.3, 64.3, "Southshore" },
		{ "Grimnur Stonebrand", "A", IF, 48.5, 6.2, "The Forlorn Cavern" },
		{ "Harold Riggs", "A", 1437, 8.2, 58.3, "Menethil Harbor" },
		{ "Hunter Moore", "A", 1424, 54.0, 80.6, "island off the coast" },
		{ "Lee Brown", "A", 1429, 47.6, 62.3, "Goldshire" },
		{ "Matthew Hooper", "A", 1433, 21.5, 51.0, "Lakeshire" },
		{ "Paxton Ganter", "A", 1426, 35.6, 40.4, "Iceflow Lake" },
		{ "Warg Deepwater", "A", 1432, 40.5, 39.4, "The Loch" },
		{ "Armand Cromwell", "H", UC, 81.0, 29.5, "Magic Quarter" },
		{ "Clyde Kellen", "H", 1420, 67.1, 51.0, "Brightwater Lake" },
		{ "Kah Mistrunner", "H", TB, 56.4, 47.6, "Middle Rise" },
		{ "Katoom the Angler", "H", 1425, 80.5, 81.5, "Revantusk Village" },
		{ "Kil'Hiwana", "H", 1440, 10.7, 33.5, "Zoram Strand" },
		{ "Lau'Tiki", "H", 1411, 53.2, 81.5, "Sen'jin Village" },
		{ "Lui'Mala", "H", 1443, 22.7, 72.7, "Shadowprey Village" },
		{ "Lumak", "H", OG, 69.7, 29.3, "Valley of Honor" },
		{ "Uthan Stillwater", "H", 1412, 44.2, 63.9, "Bloodhoof Village" },
		{ "Baelann Swiftcurrent", "N", ZEPHRAS, 63.2, 75.7, "Valanaar" },
		{ "Fenn Fairweather", "N", ZEPHRAS, 45.0, 48.4, "Shen'dar Village" },
		{ "Krix", "N", RIVERGLADES, 79.3, 54.7, "Powderfuse Port" },
		{ "Myizz Luckycatch", "N", 1434, 27.5, 77.2, "Booty Bay" },
	},
}

-- Next rank by your current cap: { name, new cap, skill needed, level needed }.
T.RANKS = {
	[75] = { "Journeyman", 150, 50, 10 },
	[150] = { "Expert", 225, 125, 20 },
	[225] = { "Artisan", 300, 200, 35 },
}

-- Fishing past Journeyman isn't taught by trainers.
T.FISH_SPECIAL = {
	[150] = { "Expert", 225, how = "Buy the book Expert Fishing - The Bass and You from Old Man Heming.",
		where = { "Old Man Heming", "N", 1434, 27.5, 77.0, "Booty Bay" } },
	[225] = { "Artisan", 300, how = "Do Nat Pagle's quest Nat Pagle, Angler Extreme.",
		where = { "Nat Pagle", "N", 1445, 58.5, 59.8, "Dustwallow Marsh" } },
}

local worldCache = {}
local function worldOf(t)
	local key = t[1] .. t[3]
	if worldCache[key] ~= nil then return worldCache[key] or nil end
	local c, wx, wy
	if C_Map.GetWorldPosFromMapPos then
		local cont, pos = C_Map.GetWorldPosFromMapPos(t[3], ns.Planner.vec(t[4] / 100, t[5] / 100))
		local x, y = ns.Planner.xyOf(pos)
		if cont and x then c, wx, wy = cont, x, y end
	end
	worldCache[key] = c and { c = c, wx = wx, wy = wy } or false
	return worldCache[key] or nil
end
T.WorldOf = worldOf

-- Trainers for your faction, nearest first (same continent first, then the rest), up to n.
function T.Nearest(prof, n)
	local side = ns.PlayerSide()
	local pc, px, py = ns.Planner.PlayerWorld()
	local out = {}
	for _, t in ipairs(T.LIST[prof] or {}) do
		if t[2] == "N" or not side or t[2] == side then
			local w = worldOf(t)
			local d = math.huge
			if w and pc and w.c == pc then d = math.sqrt((w.wx - px) ^ 2 + (w.wy - py) ^ 2) end
			out[#out + 1] = { t = t, d = d }
		end
	end
	table.sort(out, function(a, b)
		if a.d ~= b.d then return a.d < b.d end
		return a.t[1] < b.t[1]
	end)
	for i = #out, (n or 3) + 1, -1 do out[i] = nil end
	return out
end

-- What to tell the player about their next rank: nil when maxed (or unknown cap).
-- Returns { rank, cap, skill, level, how (optional), trainers = { { t, d }, ... } }.
function T.Next(prof, maxSkill)
	if prof == "f" and T.FISH_SPECIAL[maxSkill] then
		local s = T.FISH_SPECIAL[maxSkill]
		return { rank = s[1], cap = s[2], how = s.how, trainers = { { t = s.where, d = nil } } }
	end
	local r = T.RANKS[maxSkill]
	if not r then return nil end
	return { rank = r[1], cap = r[2], skill = r[3], level = r[4], trainers = T.Nearest(prof, 3) }
end

-- "Tannysa, Stormwind City (Mage Quarter) 54.5, 83.9"
function T.Describe(t)
	return ("%s, %s (%s) %.1f, %.1f"):format(t[1], ns.MapName(t[3]), t[6], t[4], t[5])
end

-- Point the arrow (or TomTom) at a trainer.
function T.Guide(t)
	if ns.Arrow then ns.Arrow.SetTarget({ map = t[3], x = t[4] / 100, y = t[5] / 100, title = t[1] }) end
end
