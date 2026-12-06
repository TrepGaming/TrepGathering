local _, ns = ...
local Pl = ns.Planner

-- The active route: a loop of points. Walks you to the nearest point first, then around the
-- loop, moving on when you come within reach (Settings). Works in world coordinates, so it
-- doesn't matter which map ID the game uses for the zone. Logs time and gathers per route.

local R = {}
ns.Route = R

local state = { dist = nil, angle = nil, onMap = false }
R.state = state
local tomtomUID

function R.IsActive() return ns.char and ns.char.route ~= nil end
function R.Current()
	local r = ns.char and ns.char.route
	if not r then return nil end
	local c = Pl.Get(r.key)
	if not c or not Pl.World(r.key) then ns.char.route = nil; return nil end
	return c, r
end

local function nearestIndex(key)
	local w = Pl.World(key)
	local pc, px, py = Pl.PlayerWorld()
	if not pc or pc ~= w.c then return 1 end
	local best, bestD = 1, math.huge
	for i, p in ipairs(w) do
		local d = (p[1] - px) ^ 2 + (p[2] - py) ^ 2
		if d < bestD then best, bestD = i, d end
	end
	return best
end

local function updateTomTom()
	if not (TomTom and TomTom.AddWaypoint) then return end
	if tomtomUID and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, tomtomUID); tomtomUID = nil end
	if not (ns.Arrow and ns.Arrow.UseTomTom()) then return end
	local c, r = R.Current()
	if not c then return end
	local w = Pl.World(c.key)
	local p = w[r.i]
	if not p then return end
	-- TomTom wants a map point: ask the game where the world point sits on the zone's live map.
	local map, pos = C_Map.GetMapPosFromWorldPos(w.c, Pl.vec(p[1], p[2]))
	local x, y = Pl.xyOf(pos)
	if not map or not x then return end
	-- TomTom's crazy arrow points at it (Settings: arrow "TomTom if it's loaded").
	tomtomUID = ns.Arrow.TomTomWaypoint(map, x, y, ("TrepGathering %d/%d"):format(r.i, #w), ns.db.reachYards)
end
R.UpdateTomTom = updateTomTom
ns:Listen("SETTINGS_CHANGED", function() if R.IsActive() then updateTomTom() end end)

function R.Start(key)
	local c = Pl.Get(key)
	if not c or not Pl.World(key) then ns:Print("This route can't be placed on the map."); return end
	ns.char.route = { key = key, i = nearestIndex(key), started = time() }
	ns:Print(("Route started: %s. %d points."):format(Pl.Label(c), #Pl.World(key)))
	updateTomTom()
	ns:Fire("ROUTE_CHANGED")
end

function R.Stop()
	if not ns.char.route then return end
	ns.char.route = nil
	updateTomTom()
	ns:Fire("ROUTE_CHANGED")
end

function R.Advance(n)
	local c, r = R.Current()
	if not c then return end
	local total = #Pl.World(c.key)
	r.i = ((r.i - 1 + (n or 1)) % total) + 1
	if r.i == 1 then r.laps = (r.laps or 0) + 1 end
	updateTomTom()
	ns:Fire("ROUTE_POINT", r.i, total)
end

function R.LogGather(prof)
	local c = R.Current()
	if not c or c.prof ~= prof or not state.onMap then return end
	local log = ns.db.routeLog[c.key] or { seconds = 0, nodes = 0 }
	ns.db.routeLog[c.key] = log
	log.nodes = log.nodes + 1
end

local elapsed = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
	elapsed = elapsed + dt
	if elapsed < 0.1 then return end
	local step = elapsed
	elapsed = 0
	local c, r = R.Current()
	if not c then state.onMap, state.wx, state.wy = false, nil, nil; return end
	local w = Pl.World(c.key)
	local p = w[r.i]
	local pc, px, py = Pl.PlayerWorld()
	if not pc or pc ~= w.c or not p then
		state.onMap, state.dist, state.angle, state.wx, state.wy = false, nil, nil, nil, nil
		ns:Fire("ROUTE_TICK", state)
		return
	end
	state.wx, state.wy = px, py
	local north, west = p[1] - px, p[2] - py
	state.dist = math.sqrt(north * north + west * west)
	-- On the route when within 1,500 yards of any of its points (time counts only then).
	local near = state.dist < 1500
	if not near then
		for _, q in ipairs(w) do
			if (q[1] - px) ^ 2 + (q[2] - py) ^ 2 < 2250000 then near = true; break end
		end
	end
	state.onMap = near
	if near and not UnitIsAFK("player") then
		local log = ns.db.routeLog[c.key] or { seconds = 0, nodes = 0 }
		ns.db.routeLog[c.key] = log
		log.seconds = log.seconds + step
	end
	-- Bearing in the game's facing convention: 0 = north, counter-clockwise (west = +90 degrees).
	local bearing = math.atan2(west, north)
	local facing = GetPlayerFacing and GetPlayerFacing()
	state.angle = (facing and not ns.IsSecret(facing)) and (bearing - facing) or nil
	if state.dist <= (ns.db.reachYards or 30) then R.Advance(1) end
	ns:Fire("ROUTE_TICK", state)
end)

ns:Listen("LOGIN", function()
	if R.IsActive() then C_Timer.After(2, function() updateTomTom(); ns:Fire("ROUTE_CHANGED") end) end
end)
