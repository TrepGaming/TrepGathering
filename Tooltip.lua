local _, ns = ...
local P = ns.Prof

-- Adds the gathering lines to herb and ore node tooltips and to beast corpses:
--   Herbalism            (living beasts only, as "Skinning"; colored by difficulty)
--   Your skill: 182
--   175 | 200 | 225 | 275   (each number in its difficulty color; the first is red until you can gather)
-- Checked in game: a node's tooltip name and a mouseover corpse's level, dead state and creature
-- type are readable on Forever out of combat. Anything secret is skipped quietly.

local T = {}
ns.Tooltip = T

local BEAST_TYPE_ID = 1

-- showName: the game already shows the profession name on nodes ("Herbalism", "Mining",
-- colored by difficulty) and "Skinnable" on corpses, so the name line is only added for
-- living beasts, where the game shows nothing.
local function addLines(tt, key, thresholds, showName)
	local skill = P.Skill(key)
	if showName then
		local colorName = skill and P.ColorName(skill, thresholds) or (thresholds and "red" or "none")
		local c = P.COLORS[colorName]
		tt:AddLine(P.LABELS[key], c[1], c[2], c[3])
	end
	if skill then
		tt:AddLine(("Your skill: %d"):format(skill), 1, 1, 1)
	else
		tt:AddLine("Not learned", 0.6, 0.6, 0.6)
	end
	if thresholds then
		tt:AddLine(P.ThresholdText(thresholds, skill), 1, 1, 1)
	else
		tt:AddLine("Skill needed: unknown", 0.6, 0.6, 0.6)
	end
end

local function readName(tt, data)
	local name = data and data.lines and data.lines[1] and data.lines[1].leftText
	if not name then
		local fs = _G[(tt:GetName() or "GameTooltip") .. "TextLeft1"]
		name = fs and fs:GetText()
	end
	if not name or ns.IsSecret(name) then return nil end
	return name
end

function T.OnObject(tt, data)
	if not ns.db or not ns.db.tooltip or tt ~= GameTooltip then return end
	local name = readName(tt, data)
	if not name then return end
	local thresholds, prof = P.NodeThresholds(name)
	if not prof then return end
	addLines(tt, prof, thresholds, false)
	tt:Show()
end

function T.OnUnit(tt)
	if not ns.db or not ns.db.tooltip or tt ~= GameTooltip then return end
	local _, unit = tt:GetUnit()
	if not unit or ns.IsSecret(unit) then return end
	if UnitIsPlayer(unit) then return end
	local dead = UnitIsDead(unit)
	if ns.IsSecret(dead) then return end
	if not dead and not ns.db.tooltipLiveBeasts then return end
	local _, typeID = UnitCreatureType(unit)
	if ns.IsSecret(typeID) or typeID ~= BEAST_TYPE_ID then return end
	local level = UnitLevel(unit)
	if ns.IsSecret(level) or not level or level < 1 then return end
	addLines(tt, P.SKIN, P.SkinThresholds(level), not dead)
	tt:Show()
end

local hooked = false
ns:Listen("LOGIN", function()
	if hooked then return end
	hooked = true
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, T.OnObject)
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, T.OnUnit)
	else
		-- Older tooltip code: look at every plain tooltip that isn't a unit or an item.
		GameTooltip:HookScript("OnShow", function(tt)
			if tt:GetUnit() or tt:GetItem() then return end
			T.OnObject(tt)
		end)
		GameTooltip:HookScript("OnTooltipSetUnit", T.OnUnit)
	end
end)
