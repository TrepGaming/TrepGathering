local _, ns = ...
local P = ns.Prof

-- Adds the gathering lines to herb and ore node tooltips and to beast corpses:
--   Herbalism            (colored by difficulty)
--   Your skill: 182
--   Requires 175 · yellow 200 · green 225 · grey 275
-- Checked in game: a node's tooltip name and a mouseover corpse's level, dead state and creature
-- type are readable on Forever out of combat. Anything secret is skipped quietly.

local T = {}
ns.Tooltip = T

local BEAST_TYPE_ID = 1

local function addLines(tt, key, thresholds)
	local skill = P.Skill(key)
	local colorName = skill and P.ColorName(skill, thresholds) or (thresholds and "red" or "none")
	local c = P.COLORS[colorName]
	tt:AddLine(P.LABELS[key], c[1], c[2], c[3])
	if skill then
		tt:AddLine(("Your skill: %d"):format(skill), 1, 1, 1)
	else
		tt:AddLine("Not learned", 0.6, 0.6, 0.6)
	end
	if thresholds then
		if thresholds[1] == thresholds[4] then
			tt:AddLine(("Requires %d"):format(thresholds[1]), 0.7, 0.7, 0.7)
		else
			tt:AddLine(("Requires %d · %syellow %d|r · %sgreen %d|r · %sgrey %d|r"):format(
				thresholds[1], P.COLORS.yellow[4], thresholds[2], P.COLORS.green[4], thresholds[3],
				P.COLORS.grey[4], thresholds[4]), 0.7, 0.7, 0.7)
		end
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
	addLines(tt, prof, thresholds)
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
	addLines(tt, P.SKIN, P.SkinThresholds(level))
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
