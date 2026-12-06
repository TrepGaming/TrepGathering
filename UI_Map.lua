local _, ns = ...
local Pl = ns.Planner

-- Draws the active route: dots joined by lines on whatever world map is showing (zone or
-- continent), and nearby points on the minimap. Points are placed from world coordinates with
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
local mpins = {}
local MAX_MINI = 40

local function mpin(i)
	local t = mpins[i]
	if t then return t end
	t = Minimap:CreateTexture(nil, "OVERLAY", nil, 7)
	round(t)
	mpins[i] = t
	return t
end

local function hideMini() for _, t in ipairs(mpins) do t:Hide() end end

function M.RefreshMini()
	local c, r = ns.Route.Current()
	local st = ns.Route.state
	if not c or not ns.db.routeMinimap or not st.wx or not Minimap:IsVisible() then hideMini(); return end
	local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
	if not radius or radius <= 0 then hideMini(); return end
	local scale = (Minimap:GetWidth() / 2) / radius
	local rotate = ns.GetCVar("rotateMinimap") == "1"
	local f = rotate and GetPlayerFacing and GetPlayerFacing() or 0
	if not f or ns.IsSecret(f) then f = 0 end
	local cosf, sinf = math.cos(-f), math.sin(-f)
	local w = Pl.World(c.key)
	local n = 0
	for i, p in ipairs(w) do
		local north, east = p[1] - st.wx, -(p[2] - st.wy)
		local x, y = east, north
		if rotate then x, y = east * cosf - north * sinf, east * sinf + north * cosf end
		local d = math.sqrt(x * x + y * y)
		local isCur = i == r.i
		local inside = d < radius * 0.92
		if (inside or isCur) and n < MAX_MINI then
			if not inside and d > 0 then x, y = x / d * radius * 0.92, y / d * radius * 0.92 end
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
