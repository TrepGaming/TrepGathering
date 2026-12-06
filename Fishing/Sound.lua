local _, ns = ...
if ns.fishingOff then return end

-- Loud fishing.
-- The game gives addons no "the bobber splashed" event, so an addon can't play its own sound at
-- the exact moment of a bite. What it can do is make the game's own splash much easier to hear:
-- while the line is in the water, sound effects go to full volume, music and ambience are muted,
-- and sound keeps playing while the game is in the background. Everything is put back a few
-- seconds after you stop fishing (and on the next login if the game closed mid-cast).

local Sound = {}
ns.Sound = Sound

local CVARS = {
	"Sound_MasterVolume", "Sound_SFXVolume", "Sound_MusicVolume", "Sound_AmbienceVolume",
	"Sound_EnableSoundWhenGameIsInBG", "Sound_EnableSFX", "Sound_EnableAllSound",
}

local restoreTimer

local function getCVar(name) return C_CVar.GetCVar(name) end
local function setCVar(name, value)
	if value ~= nil then pcall(C_CVar.SetCVar, name, tostring(value)) end
end

function Sound.IsBoosted() return ns.db and ns.db.loudSaved ~= nil end

function Sound.Boost()
	if not ns.db.loud then return end
	if restoreTimer then restoreTimer:Cancel(); restoreTimer = nil end
	if not ns.db.loudSaved then
		local saved = {}
		for _, name in ipairs(CVARS) do saved[name] = getCVar(name) end
		ns.db.loudSaved = saved
	end
	setCVar("Sound_EnableAllSound", 1)
	setCVar("Sound_EnableSFX", 1)
	setCVar("Sound_SFXVolume", 1)
	setCVar("Sound_MasterVolume", ns.db.loudMaster or 1)
	if ns.db.loudMuteMusic then setCVar("Sound_MusicVolume", 0) end
	if ns.db.loudMuteAmbience then setCVar("Sound_AmbienceVolume", 0) end
	if ns.db.loudInBackground then setCVar("Sound_EnableSoundWhenGameIsInBG", 1) end
end

function Sound.Restore()
	if restoreTimer then restoreTimer:Cancel(); restoreTimer = nil end
	local saved = ns.db and ns.db.loudSaved
	if not saved then return end
	for name, value in pairs(saved) do setCVar(name, value) end
	ns.db.loudSaved = nil
end

-- Called when the line comes out of the water. Wait a little: you usually recast right away.
function Sound.RestoreSoon()
	if not Sound.IsBoosted() then return end
	if restoreTimer then restoreTimer:Cancel() end
	restoreTimer = C_Timer.NewTimer(12, function()
		restoreTimer = nil
		Sound.Restore()
	end)
end

-- A short test so the player can hear the boosted level from Settings.
function Sound.Test()
	PlaySound((SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_OPEN) or 875, "SFX")
end

ns:Listen("FISHING_START", Sound.Boost)
ns:Listen("FISHING_STOP", Sound.RestoreSoon)
ns:Listen("FISH_SESSION_ENDED", Sound.Restore)
ns:Listen("SETTINGS_CHANGED", function()
	if not ns.db.loud then Sound.Restore() end
end)
-- If the game closed while boosted, put the player's volumes back now.
ns:Listen("LOGIN", function() Sound.Restore() end)
ns:On("PLAYER_LOGOUT", function() Sound.Restore() end)
