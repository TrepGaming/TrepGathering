local _, ns = ...
local UI = ns.UI
local Pl = ns.Planner

-- Popup arrow to the next route point, or to a single target (a trainer). It pops up when a route
-- starts. With TomTom loaded (and Settings on "TomTom if it's loaded") TomTom's own arrow is used
-- instead and this one stays hidden. Drag it while unlocked; the key on it locks it.

local A = {}
ns.Arrow = A

local SIZE = 56
local f = CreateFrame("Frame", "TrepGatheringArrow", UIParent)
f:SetSize(150, SIZE + 40)
f:SetFrameStrata("MEDIUM")
f:Hide()
UI.Movable(f, "arrowPos", "arrowLocked")
A.frame = f

local arrow = f:CreateTexture(nil, "ARTWORK")
arrow:SetSize(SIZE, SIZE)
arrow:SetPoint("TOP", 0, -2)
arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
local dist = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
dist:SetPoint("TOP", arrow, "BOTTOM", 0, -2)
local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
label:SetPoint("TOP", dist, "BOTTOM", 0, -2)
label:SetWidth(150)
label:SetWordWrap(false)

local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
close:SetSize(20, 20)
close:SetPoint("TOPRIGHT", 2, 2)
close:SetAlpha(0.7)
local lock = UI.LockButton(f, "arrowLocked", "Arrow")
lock:SetSize(14, 14)
lock:SetPoint("TOPLEFT", 4, -2)

-- Only the arrow's buttons react to the mouse until you hover it, so it stays out of the way.
local function setChrome(shown) close:SetShown(shown); lock:SetShown(shown) end
setChrome(false)
f:SetScript("OnEnter", function() setChrome(true) end)
f:SetScript("OnLeave", function() if not f:IsMouseOver() then setChrome(false) end end)
close:HookScript("OnLeave", function() if not f:IsMouseOver() then setChrome(false) end end)
lock:HookScript("OnLeave", function() if not f:IsMouseOver() then setChrome(false) end end)

local target       -- { map, x, y, title, c, wx, wy }
local dismissedRoute
local tomtomTarget

-- TomTom if the setting allows it and TomTom is loaded.
function A.UseTomTom()
	local mode = ns.db and ns.db.arrowMode or "auto"
	return mode == "auto" and TomTom ~= nil and type(TomTom.AddWaypoint) == "function"
end

local function wantOwn()
	local mode = ns.db and ns.db.arrowMode or "auto"
	return mode ~= "off" and not A.UseTomTom()
end

local function clearTomTomTarget()
	if tomtomTarget and TomTom and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, tomtomTarget) end
	tomtomTarget = nil
end

-- Add a TomTom waypoint and make it the crazy arrow's target. Returns its uid.
function A.TomTomWaypoint(map, x, y, title, arrive)
	if not (TomTom and TomTom.AddWaypoint) then return nil end
	local ok, uid = pcall(TomTom.AddWaypoint, TomTom, map, x, y,
		{ title = title, persistent = false, minimap = true, world = true, crazy = true })
	if not ok or not uid then return nil end
	if TomTom.SetCrazyArrow then pcall(TomTom.SetCrazyArrow, TomTom, uid, arrive or 15, title) end
	return uid
end

function A.SetTarget(t)
	clearTomTomTarget()
	local c, pos = C_Map.GetWorldPosFromMapPos(t.map, Pl.vec(t.x, t.y))
	local wx, wy = Pl.xyOf(pos)
	if not c or not wx then ns:Print("Can't place that point on the map."); return end
	target = { map = t.map, x = t.x, y = t.y, title = t.title, c = c, wx = wx, wy = wy }
	ns:Print(("Guiding you to %s, %s %.1f, %.1f."):format(t.title, ns.MapName(t.map), t.x * 100, t.y * 100))
	if A.UseTomTom() then
		tomtomTarget = A.TomTomWaypoint(t.map, t.x, t.y, t.title)
	end
	A.Update()
end

function A.ClearTarget()
	target = nil
	clearTomTomTarget()
	A.Update()
end

-- Direction and distance from the player to a world point (game's facing convention).
local function towards(c, wx, wy)
	local pc, px, py = Pl.PlayerWorld()
	if not pc or pc ~= c then return nil end
	local north, west = wx - px, wy - py
	local d = math.sqrt(north * north + west * west)
	local facing = GetPlayerFacing and GetPlayerFacing()
	if not facing or ns.IsSecret(facing) then return d, nil end
	return d, math.atan2(west, north) - facing
end

local function colorFor(angle)
	if not angle then return 1, 1, 1 end
	local a = math.abs(((angle + math.pi) % (2 * math.pi)) - math.pi)
	if a < 0.35 then return 0.3, 1, 0.3 end
	if a < 1.4 then return 1, 0.85, 0.2 end
	return 1, 0.35, 0.3
end

function A.Update()
	if not ns.db then return end
	local d, angle, text
	if target then
		d, angle = towards(target.c, target.wx, target.wy)
		text = target.title
		if d and d < 15 then
			ns:Print(("You've reached %s."):format(target.title))
			target = nil
			clearTomTomTarget()
			return A.Update()
		end
		if not d then text = target.title .. " (" .. ns.MapName(target.map) .. ")" end
	else
		local c, r = ns.Route.Current()
		if not c or dismissedRoute == c.key then f:Hide(); return end
		local st = ns.Route.state
		d, angle = st.dist, st.angle
		local w = Pl.World(c.key)
		text = ("Point %d/%d"):format(r.i, w and #w or 0)
		if not d then text = "Head to " .. ns.MapName(c.z) end
	end
	if not wantOwn() then f:Hide(); return end
	if not f:IsShown() then
		UI.RestorePosition(f, "arrowPos", { "CENTER", UIParent, "CENTER", 0, 180 })
		f:Show()
	end
	arrow:SetShown(angle ~= nil)
	if angle then arrow:SetRotation(angle); arrow:SetVertexColor(colorFor(angle)) end
	dist:SetText(d and ("%d yd"):format(d) or "")
	label:SetText(text or "")
end

close:SetScript("OnClick", function()
	if target then
		A.ClearTarget()
	else
		local c = ns.Route.Current()
		dismissedRoute = c and c.key
		f:Hide()
	end
end)

local tick = 0
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, dt)
	tick = tick + dt
	if tick < 0.05 then return end
	tick = 0
	if target or (ns.Route and ns.Route.IsActive()) then A.Update() elseif f:IsShown() then f:Hide() end
end)

ns:Listen("ROUTE_CHANGED", function() dismissedRoute = nil; A.Update() end)
ns:Listen("SETTINGS_CHANGED", function() A.Update() end)
