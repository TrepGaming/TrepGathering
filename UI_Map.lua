local _, ns = ...
local Pl = ns.Planner

-- Draws the active route: dots joined by lines on whatever world map is showing (zone or
-- continent), and nearby points and lines on the minimap. Points are placed from world coordinates with
-- C_Map.GetMapPosFromWorldPos, so Forever's moved zone maps line up.

local M = {}
ns.MapPins = M

local CUR_COLOR = { 1, 0.82, 0 }
local DOT_COLOR = { 0.35, 0.9, 0.45 }

local function round(t)
	t:SetTexture("Interface\\Buttons\\WHITE8X8")
	if t.SetMask then pcall(t.SetMask, t, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
end

-- ---------------------------------------------------------------------------
-- World map
-- ---------------------------------------------------------------------------
local overlay, dots, lines, label = nil, {}, {}, nil

local function ensureOverlay()
	if overlay or not (WorldMapFrame and WorldMapFrame.GetCanvas) then return overlay end
	local canvas = WorldMapFrame:GetCanvas()
	overlay = CreateFrame("Frame", nil, canvas)
	overlay:SetAllPoints(canvas)
	overlay:SetFrameStrata("HIGH")
	overlay:SetFrameLevel(canvas:GetFrameLevel() + 100)
	label = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalOutline")
	return overlay
end

local function dot(i)
	local d = dots[i]
	if d then return d end
	d = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
	round(d)
	dots[i] = d
	return d
end

local function line(i)
	local l = lines[i]
	if l then return l end
	l = overlay:CreateLine(nil, "OVERLAY", nil, 1)
	lines[i] = l
	return l
end

-- Map position (0-1) of a world point on a map, or nil when it isn't on that map.
local function onMap(cont, p, mapID)
	local map, pos = C_Map.GetMapPosFromWorldPos(cont, Pl.vec(p[1], p[2]), mapID)
	local x, y = Pl.xyOf(pos)
	if not x or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
	return x, y
end

function M.RefreshWorld()
	if not ensureOverlay() then return end
	for _, d in ipairs(dots) do d:Hide() end
	for _, l in ipairs(lines) do l:Hide() end
	label:Hide()
	local c, r = ns.Route.Current()
	if not c or not ns.db.routeWorldMap or not WorldMapFrame:IsShown() then return end
	local mapID = WorldMapFrame:GetMapID()
	local w = Pl.World(c.key)
	if not mapID or not w then return end
	local width, height = overlay:GetWidth(), overlay:GetHeight()
	if width <= 0 then return end
	local s = (WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()) or 1
	local size, thick = 9 / s, 2 / s
	local pos = {}
	for i, p in ipairs(w) do
		local x, y = onMap(w.c, p, mapID)
		if x then pos[i] = { x * width, -y * height } end
	end
	for i = 1, #w do
		local a = pos[i]
		if a then
			local d = dot(i)
			local isCur = i == r.i
			local col = isCur and CUR_COLOR or DOT_COLOR
			local sz = isCur and size * 1.8 or size
			d:SetVertexColor(col[1], col[2], col[3], 1)
			d:SetSize(sz, sz)
			d:ClearAllPoints()
			d:SetPoint("CENTER", overlay, "TOPLEFT", a[1], a[2])
			d:Show()
			local b = pos[i % #w + 1]
			if ns.db.routeLines and b and #w > 1 then
				local l = line(i)
				l:SetThickness(thick)
				l:SetColorTexture(DOT_COLOR[1], DOT_COLOR[2], DOT_COLOR[3], 0.55)
				l:SetStartPoint("TOPLEFT", overlay, a[1], a[2])
				l:SetEndPoint("TOPLEFT", overlay, b[1], b[2])
				l:Show()
			end
			if isCur then
				label:SetText(("%d/%d"):format(r.i, #w))
				label:ClearAllPoints()
				label:SetPoint("BOTTOM", overlay, "TOPLEFT", a[1], a[2] + sz)
				label:Show()
			end
		end
	end
	if ns.db.debug then
		local n = 0
		for _ in pairs(pos) do n = n + 1 end
		ns:Debug(("World map %d: %d of %d route points on it."):format(mapID, n, #w))
	end
end

local hooked = false
local function hookWorldMap()
	if hooked or not WorldMapFrame then return end
	hooked = true
	WorldMapFrame:HookScript("OnShow", function() C_Timer.After(0, M.RefreshWorld) end)
	if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() C_Timer.After(0, M.RefreshWorld) end) end
	if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", M.RefreshWorld) end
end

-- ---------------------------------------------------------------------------
-- Minimap
-- ---------------------------------------------------------------------------
-- Points and the lines joining them, drawn on a layer over the minimap. Children of the
-- minimap aren't clipped to its round mask, so each line is cut to the circle here.
local mpins, mlines = {}, {}
local MAX_MINI = 40
local mini

local function ensureMini()
	if mini then return mini end
	mini = CreateFrame("Frame", nil, Minimap)
	mini:SetAllPoints(Minimap)
	mini:SetFrameLevel(Minimap:GetFrameLevel() + 5)
	return mini
end

local function mpin(i)
	local t = mpins[i]
	if t then return t end
	t = ensureMini():CreateTexture(nil, "OVERLAY", nil, 7)
	round(t)
	mpins[i] = t
	return t
end

local function mline(i)
	local l = mlines[i]
	if l then return l end
	l = ensureMini():CreateLine(nil, "OVERLAY", nil, 1)
	mlines[i] = l
	return l
end

local function hideMini()
	for _, t in ipairs(mpins) do t:Hide() end
	for _, l in ipairs(mlines) do l:Hide() end
end

-- The part of the segment a-b inside a circle of radius R around 0,0, or nil if none of it is.
local function clipToCircle(ax, ay, bx, by, R)
	local dx, dy = bx - ax, by - ay
	local A = dx * dx + dy * dy
	local inA = ax * ax + ay * ay <= R * R
	local inB = bx * bx + by * by <= R * R
	if inA and inB then return ax, ay, bx, by end
	if A == 0 then return nil end
	local B = 2 * (ax * dx + ay * dy)
	local C = ax * ax + ay * ay - R * R
	local disc = B * B - 4 * A * C
	if disc <= 0 then return nil end
	local sq = math.sqrt(disc)
	local t1, t2 = (-B - sq) / (2 * A), (-B + sq) / (2 * A)
	if t1 < 0 then t1 = 0 end
	if t2 > 1 then t2 = 1 end
	if t1 >= t2 then return nil end
	return ax + dx * t1, ay + dy * t1, ax + dx * t2, ay + dy * t2
end
M.clipToCircle = clipToCircle

function M.RefreshMini()
	local c, r = ns.Route.Current()
	local st = ns.Route.state
	if not c or not ns.db.routeMinimap or not st.wx or not Minimap:IsVisible() then hideMini(); return end
	local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
	if not radius or radius <= 0 then hideMini(); return end
	ensureMini()
	local scale = (Minimap:GetWidth() / 2) / radius
	local rotate = ns.GetCVar("rotateMinimap") == "1"
	local f = rotate and GetPlayerFacing and GetPlayerFacing() or 0
	if not f or ns.IsSecret(f) then f = 0 end
	local cosf, sinf = math.cos(-f), math.sin(-f)
	local w = Pl.World(c.key)
	local R = radius * 0.92
	-- Every point relative to the player, in yards (x = right, y = up on the minimap).
	local pts = {}
	for i, p in ipairs(w) do
		local north, east = p[1] - st.wx, -(p[2] - st.wy)
		local x, y = east, north
		if rotate then x, y = east * cosf - north * sinf, east * sinf + north * cosf end
		pts[i] = { x, y }
	end
	-- Lines first, so the points sit on top of them.
	local nl = 0
	if ns.db.routeLines and #w > 1 then
		for i = 1, #w do
			if nl >= MAX_MINI then break end
			local a, b = pts[i], pts[i % #w + 1]
			local x1, y1, x2, y2 = clipToCircle(a[1], a[2], b[1], b[2], R)
			if x1 then
				nl = nl + 1
				local l = mline(nl)
				l:SetThickness(2)
				l:SetColorTexture(DOT_COLOR[1], DOT_COLOR[2], DOT_COLOR[3], 0.7)
				l:SetStartPoint("CENTER", Minimap, x1 * scale, y1 * scale)
				l:SetEndPoint("CENTER", Minimap, x2 * scale, y2 * scale)
				l:Show()
			end
		end
	end
	for i = nl + 1, #mlines do mlines[i]:Hide() end
	local n = 0
	for i = 1, #w do
		local x, y = pts[i][1], pts[i][2]
		local d = math.sqrt(x * x + y * y)
		local isCur = i == r.i
		local inside = d < R
		if (inside or isCur) and n < MAX_MINI then
			if not inside and d > 0 then x, y = x / d * R, y / d * R end
			n = n + 1
			local t = mpin(n)
			local col = isCur and CUR_COLOR or DOT_COLOR
			t:SetVertexColor(col[1], col[2], col[3], isCur and 1 or 0.85)
			t:SetSize(isCur and 10 or 6, isCur and 10 or 6)
			t:ClearAllPoints()
			t:SetPoint("CENTER", Minimap, "CENTER", x * scale, y * scale)
			t:Show()
		end
	end
	for i = n + 1, #mpins do mpins[i]:Hide() end
end

ns:Listen("ROUTE_TICK", M.RefreshMini)
ns:Listen("ROUTE_CHANGED", function() M.RefreshWorld(); M.RefreshMini() end)
ns:Listen("ROUTE_POINT", M.RefreshWorld)
ns:Listen("SETTINGS_CHANGED", function() M.RefreshWorld(); M.RefreshMini() end)
ns:Listen("LOGIN", hookWorldMap)
