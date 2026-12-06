local _, ns = ...
if ns.fishingOff then return end

-- Lures applied to the fishing pole. IDs 6529, 6530 and 6532 are confirmed by the Polestar
-- Forever fishing guide; the rest are the long-standing Classic item IDs. Bonuses are from the
-- Icy Veins WoW Forever fishing guide. Any other lure in your bags is found by reading its tooltip.
ns.KnownLures = {
	[6529] = 25,  -- Shiny Bauble
	[6530] = 50,  -- Nightcrawlers
	[6811] = 50,  -- Aquadynamic Fish Lens
	[6532] = 75,  -- Bright Baubles
	[7307] = 75,  -- Flesh Eating Worm
	[6533] = 100, -- Aquadynamic Fish Attractor (5 min)
}

-- Fishing-skill food. IDs confirmed against the Forever 1.60.1 item table; bonuses from Icy Veins.
-- Any other fishing food in your bags is found by reading its tooltip.
ns.KnownFoods = {
	[6316]  = 3,  -- Loch Frenzy Delight
	[5476]  = 5,  -- Fillet of Frenzy
	[4593]  = 8,  -- Bristle Whisker Catfish
	[4594]  = 12, -- Rockscale Cod
	[13930] = 18, -- Filet of Redgill
	[8957]  = 18, -- Spinefin Halibut
}

-- Fishing spell IDs to try if the profession tab can't tell us (Forever, Classic ranks, Mainline).
ns.FishingSpellIDs = { 7620, 7731, 7732, 18248, 131474 }

ns.FISHING_SKILL_LINE = 356
