local _, ns = ...
local P = ns.Prof

-- Turns on Find Herbs or Find Minerals (one at a time, your choice) at login, after loading screens
-- and after you die, if you have that profession. It never fights you: if you turn tracking off
-- yourself, it stays off until the next login, loading screen or resurrection.
-- Also: optional minimap zoom-out while a route or session is running.

local Tr = {}
ns.Tracking = Tr

local SPELLS = { h = 2383, m = 2580 } -- Find Herbs, Find Minerals

local function trackingEntries()
	local out = {}
	if not (C_Minimap and C_Minimap.GetNumTrackingTypes) then return out end
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(i)
		if type(info) == "table" then
			out[#out + 1] = { index = i, name = info.name, active = info.active, spellID = info.spellID }
		end
	end
	return out
end

local function findEntry(key)
	local spellID = SPELLS[key]
	local spellName = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
	for _, e in ipairs(trackingEntries()) do
		if e.spellID == spellID or (spellName and e.name == spellName) then return e end
	end
end

function Tr.IsTracking(key)
	local e = findEntry(key)
	return e and e.active or false
end

-- The one tracking type to turn on: your choice, or the other one if you don't have that profession.
function Tr.Wanted()
	local db = ns.db
	if not db then return nil end
	if db.trackType == nil then
		-- Settings from 0.4 and older: two checkboxes.
		if db.trackHerbs == false and db.trackMinerals ~= false then db.trackType = "m"
		elseif db.trackHerbs ~= nil or db.trackMinerals ~= nil then db.trackType = "h" end
		if db.trackHerbs == false and db.trackMinerals == false then db.trackAuto = false end
		db.trackHerbs, db.trackMinerals = nil, nil
	end
	local want = db.trackType or (P.Has("h") and "h") or "m"
	if not P.Has(want) then
		local other = want == "h" and "m" or "h"
		want = P.Has(other) and other or nil
	end
	return want
end

function Tr.Apply()
	if not ns.db or not ns.db.trackAuto then return end
	if InCombatLockdown() then Tr.pending = true; return end
	local key = Tr.Wanted()
	local e = key and findEntry(key)
	if e and not e.active then pcall(C_Minimap.SetTracking, e.index, true) end
end

local function applySoon(delay)
	C_Timer.After(delay or 1.5, Tr.Apply)
end

ns:Listen("SKILLS_CHANGED", function() if not Tr.done then Tr.done = true; applySoon(0.5) end end)
ns:On("PLAYER_ENTERING_WORLD", function() applySoon(2) end)
ns:On("PLAYER_ALIVE", function() applySoon(1) end)
ns:On("PLAYER_UNGHOST", function() applySoon(1) end)
ns:On("PLAYER_REGEN_ENABLED", function() if Tr.pending then Tr.pending = false; Tr.Apply() end end)
ns:Listen("SETTINGS_CHANGED", function() Tr.Apply(); Tr.UpdateZoom() end)

-- ---------------------------------------------------------------------------
-- Minimap zoom while gathering
-- ---------------------------------------------------------------------------
local savedZoom
function Tr.UpdateZoom()
	if not (Minimap and Minimap.SetZoom and ns.db) then return end
	local active = ns.db.minimapZoomOut and ((ns.Route and ns.Route.IsActive()) or (ns.Session and ns.Session.IsActive()))
	if active and not savedZoom then
		savedZoom = Minimap:GetZoom()
		Minimap:SetZoom(0)
	elseif not active and savedZoom then
		Minimap:SetZoom(savedZoom)
		savedZoom = nil
	end
end
ns:Listen("ROUTE_CHANGED", Tr.UpdateZoom)
ns:Listen("SESSION_STARTED", Tr.UpdateZoom)
ns:Listen("SESSION_ENDED", Tr.UpdateZoom)
