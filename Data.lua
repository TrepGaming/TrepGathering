local _, ns = ...

-- Reads gathering data from the TrepDB addon through its versioned API (global TrepDB, see TrepDB's Core.lua).
-- If TrepDB is missing, too old, too new or broken, TrepGathering still loads: fishing, the HUD, sessions and tooltips
-- work, and Find a resource says what's wrong instead of listing places.

local SUPPORTED_SCHEMA = 1
local REQUIRED = { "kinds", "skins", "zones", "routes", "frames", "skinLoot", "beastDB" }

local function fallback()
	return { kinds = ns.FallbackKinds or {}, zones = ns.FallbackZones or {}, skins = {}, routes = {}, frames = {}, skinLoot = {} }
end

local function validate(data)
	if type(data) ~= "table" then return false end
	for _, name in ipairs(REQUIRED) do
		if type(data[name]) ~= "table" then return false end
	end
	for _, sub in ipairs({ "npc", "mp", "spw", "skin", "resp" }) do
		if type(data.beastDB[sub]) ~= "table" then return false end
	end
	-- Spot-check a few routes.
	for i = 1, math.min(5, #data.routes) do
		local r = data.routes[i]
		if type(r) ~= "table" or type(r.pts) ~= "string" or type(r.z) ~= "number" or not data.kinds[r.k] then return false end
	end
	return true
end

local status, G = "ok", nil
local db = rawget(_G, "TrepDB")
if type(db) ~= "table" then
	status = "missing"
elseif type(db.schema) ~= "number" or type(db.Data) ~= "function" then
	status = "broken"
elseif db.schema < SUPPORTED_SCHEMA then
	status = "old"
elseif db.schema > SUPPORTED_SCHEMA then
	status = "new"
else
	local ok, data = pcall(db.Data)
	local valid = ok and select(2, pcall(validate, data))
	if valid == true then G = data else status = "broken" end
end

ns.G = G or fallback()
ns.Data = {
	status = status,
	version = type(db) == "table" and db.version or nil,
	built = type(db) == "table" and db.built or nil,
}

local TEXT = {
	missing = "TrepDB isn't installed or enabled, so Find a resource has no places. Fishing, the HUD and tooltips still work.",
	old = "Your TrepDB is older than this TrepGathering needs. Update TrepDB to see farming places.",
	new = "Your TrepDB is newer than this TrepGathering understands. Update TrepGathering to see farming places.",
	broken = "TrepDB's data didn't load correctly, so Find a resource has no places. Reinstall or update TrepDB.",
}
function ns.Data.Ok() return status == "ok" end
function ns.Data.Message() return TEXT[status] end
