local _, ns = ...

-- Your gathering skills and the difficulty colors.
-- Skill line IDs checked in game on Forever 1.60.1: Herbalism 182, Skinning 393.
-- Mining 186 is the Classic ID (not yet seen on Forever), so Mining is also matched by name.

local P = {}
ns.Prof = P

P.HERB, P.MINE, P.SKIN = "h", "m", "s"
P.SKILL_LINES = { [182] = "h", [186] = "m", [393] = "s" }
P.LABELS = { h = "Herbalism", m = "Mining", s = "Skinning" }
P.ICONS = {
	h = "Interface\\Icons\\Trade_Herbalism",
	m = "Interface\\Icons\\Trade_Mining",
	s = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
}

-- Difficulty colors, the game's own order.
P.COLORS = {
	red    = { 1.00, 0.10, 0.10, "|cffff1919" },
	orange = { 1.00, 0.50, 0.25, "|cffff8040" },
	yellow = { 1.00, 1.00, 0.00, "|cffffff00" },
	green  = { 0.25, 0.75, 0.25, "|cff40bf40" },
	grey   = { 0.50, 0.50, 0.50, "|cff808080" },
	none   = { 0.85, 0.85, 0.85, "|cffd9d9d9" },
}

local skills = {} -- [h|m|s] = { rank, max, mod, name }

local function englishKey(name)
	if not name then return nil end
	for key, label in pairs(P.LABELS) do
		if name == label then return key end
	end
end

function P.Scan()
	wipe(skills)
	if not GetProfessions then return end
	local list = { GetProfessions() }
	for i = 1, 6 do
		local index = list[i]
		if index then
			local name, _, rank, maxRank, _, _, skillLine, mod = GetProfessionInfo(index)
			local key = P.SKILL_LINES[skillLine] or englishKey(name)
			if key and not ns.IsSecret(rank) then
				skills[key] = { rank = rank or 0, max = maxRank or 0, mod = (not ns.IsSecret(mod) and mod) or 0, name = name }
			end
		end
	end
	ns:Fire("SKILLS_CHANGED")
end

-- Effective skill (rank plus gear bonuses), or nil if you don't have the profession.
function P.Skill(key)
	local s = skills[key]
	if not s then return nil end
	return s.rank + (s.mod or 0), s
end

function P.Has(key) return skills[key] ~= nil end

-- thresholds = { orange(required), yellow, green, grey }.
function P.ColorName(skill, t)
	if not t then return "none" end
	if not skill or skill < t[1] then return "red" end
	if t[4] == t[1] then return "orange" end -- same value for all four (Heavy Thorium): always a skill-up
	if skill < t[2] then return "orange" end
	if skill < t[3] then return "yellow" end
	if skill < t[4] then return "green" end
	return "grey"
end

-- Skinning: required skill from the beast's level (warcraft.wiki.gg and Polestar agree).
-- Colors assume the Classic offsets +25/+50/+100; not documented for Forever.
function P.SkinThresholds(level)
	if not level or level < 1 then return nil end
	local req
	if level <= 10 then req = 1
	elseif level <= 20 then req = (level - 10) * 10
	else req = level * 5 end
	return { req, req + 25, req + 50, req + 100 }
end

function P.NodeThresholds(kind)
	local k = ns.G.kinds[kind]
	return k and k.r, k and k.p
end

ns:On("SKILL_LINES_CHANGED", P.Scan)
ns:On("TRADE_SKILL_LIST_UPDATE", P.Scan)
ns:On("CHAT_MSG_SKILL", function() C_Timer.After(0.2, P.Scan) end)
ns:Listen("LOGIN", function() C_Timer.After(1, P.Scan) end)
