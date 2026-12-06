local _, ns = ...

local Prices = {}
ns.Prices = Prices

local CALLER = "TrepGathering"
local cache = {}     -- itemID -> { value, source, t }
local CACHE_SECONDS = 60

local function addonLoaded(name)
	return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name)
end

function Prices.HasAuctionator()
	return addonLoaded("Auctionator") and Auctionator and Auctionator.API and Auctionator.API.v1
		and Auctionator.API.v1.GetAuctionPriceByItemID and true or false
end

function Prices.HasTSM()
	return TSM_API and TSM_API.GetCustomPriceValue and true or false
end

-- Goldwright (Forever auction prices) has no published API; this reads its own item data table
-- (Goldwright.ItemData), checked against Goldwright 0.7.13. Market value for your faction's house.
function Prices.HasGoldwright()
	return addonLoaded("Goldwright") and type(Goldwright) == "table" and type(Goldwright.ItemData) == "function" or false
end

local function goldwrightPrice(itemID)
	if not Prices.HasGoldwright() then return nil end
	local ok, data = pcall(Goldwright.ItemData, itemID)
	if not ok or type(data) ~= "table" then return nil end
	local side = Goldwright.house and Goldwright.house.side
	if not side and type(Goldwright.House) == "function" then
		local okHouse, house = pcall(Goldwright.House)
		side = okHouse and type(house) == "table" and house.side or nil
	end
	side = side or ns.PlayerSide()
	local d = side and data[side]
	if type(d) ~= "table" then return nil end
	local value = d.mv or d.min or d.avg7
	if type(value) == "number" and value > 0 then return value end
	return nil
end

local function auctionatorPrice(itemID)
	if not Prices.HasAuctionator() then return nil end
	local ok, value = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, CALLER, itemID)
	if ok and type(value) == "number" and value > 0 then return value end
	return nil
end

local function tsmPrice(itemID)
	if not Prices.HasTSM() then return nil end
	local str = ns.db.tsmPriceString
	if not str or str == "" then str = "dbmarket" end
	local ok, value = pcall(TSM_API.GetCustomPriceValue, str, "i:" .. itemID)
	if ok and type(value) == "number" and value > 0 then return value end
	return nil
end

-- Which source "auto" resolves to right now.
function Prices.ActiveSource()
	local pref = ns.db.priceSource
	if pref == "vendor" then return "vendor" end
	if pref == "tsm" then return Prices.HasTSM() and "tsm" or "vendor" end
	if pref == "auctionator" then return Prices.HasAuctionator() and "auctionator" or "vendor" end
	if pref == "goldwright" then return Prices.HasGoldwright() and "goldwright" or "vendor" end
	if Prices.HasGoldwright() then return "goldwright" end
	if Prices.HasTSM() then return "tsm" end
	if Prices.HasAuctionator() then return "auctionator" end
	return "vendor"
end

Prices.LABELS = { goldwright = "Goldwright", tsm = "TSM", auctionator = "Auctionator", vendor = "Vendor" }

-- Value of one item in copper, and the source it came from. Items with no auction price
-- (soulbound, never listed) fall back to their vendor price.
function Prices.Get(itemID)
	local now = GetTime()
	local c = cache[itemID]
	if c and now - c.t < CACHE_SECONDS then return c.value, c.source end
	local source = Prices.ActiveSource()
	local value
	if source == "tsm" then
		value = tsmPrice(itemID)
	elseif source == "auctionator" then
		value = auctionatorPrice(itemID)
	elseif source == "goldwright" then
		value = goldwrightPrice(itemID)
	end
	if not value then
		local sell = select(11, C_Item.GetItemInfo(itemID))
		if sell == nil then
			-- Not cached yet: ask the client and don't remember the 0.
			if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
			return 0, "vendor"
		end
		value, source = sell, "vendor"
	end
	cache[itemID] = { value = value, source = source, t = now }
	return value, source
end

function Prices.Flush() wipe(cache) end
ns:Listen("SETTINGS_CHANGED", Prices.Flush)
