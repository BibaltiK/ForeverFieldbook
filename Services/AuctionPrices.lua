local _, ns = ...

-- Auction prices from the price addon the player already uses. Nothing is
-- scanned or stored here: every call asks the installed addons through their
-- public APIs, in a fixed order, and the first valid price wins. Those addons
-- keep their prices per realm and faction, so the price fits the auction house
-- of the game mode the character plays in.
local AuctionPrices = ns.Services.AuctionPrices
local Compat = ns.Compat

-- Name the Auctionator API asks callers for.
local CALLER = "ForeverFieldbook"
-- A source that raises this many errors is left out for the rest of the session.
local MAX_ERRORS = 3
local DAY = 86400

-- Copper as a positive whole number, or nil for anything else, also for a
-- secret value.
---@param value any
---@return integer?
local function copper(value)
    if Compat.IsSecret(value) or type(value) ~= "number" then
        return nil
    end
    if value ~= value or value < 1 or value == math.huge then
        return nil
    end

    return math.floor(value)
end

-- Seconds since the price was seen, or nil when unknown or in the future.
---@param value any
---@return integer?
local function seconds(value)
    if Compat.IsSecret(value) or type(value) ~= "number" or value ~= value then
        return nil
    end
    if value < 0 or value == math.huge then
        return nil
    end

    return math.floor(value)
end

local function since(timestamp)
    if Compat.IsSecret(timestamp) or type(timestamp) ~= "number" then
        return nil
    end

    return seconds(GetServerTime() - timestamp)
end

local function auctionator()
    local addon = _G.Auctionator
    local api = type(addon) == "table" and type(addon.API) == "table" and addon.API.v1
    if type(api) ~= "table" or type(api.GetAuctionPriceByItemID) ~= "function" then
        return nil
    end

    return api
end

local function tsm()
    local api = _G.TSM_API
    if type(api) ~= "table" or type(api.GetCustomPriceValue) ~= "function" then
        return nil
    end

    return api
end

local function auctionMaster()
    local addon = _G.AuctionMaster
    local api = type(addon) == "table" and addon.API
    if type(api) ~= "table" or type(api.GetMarketPrice) ~= "function" then
        return nil
    end

    return api
end

local function ahdb()
    local addon = _G.AuctionDB
    if type(addon) ~= "table" or type(addon.LastPrice) ~= "function" or type(addon.PlayerHouse) ~= "function" then
        return nil
    end

    return addon
end

local function auctioneer()
    local addon = _G.AucAdvanced
    local api = type(addon) == "table" and addon.API
    if type(api) ~= "table" or type(api.GetMarketValue) ~= "function" then
        return nil
    end

    return api
end

-- Each source returns the price in copper and, when its addon tells, the age of
-- the price in seconds and whether that age counts whole days only.
local SOURCES = {
    {
        name = "Auctionator",
        api = auctionator,
        read = function(api, itemID)
            local price = api.GetAuctionPriceByItemID(CALLER, itemID)
            if not copper(price) then
                return nil
            end
            if type(api.GetAuctionAgeSecondsByItemID) == "function" then
                return price, seconds(api.GetAuctionAgeSecondsByItemID(CALLER, itemID))
            end
            if type(api.GetAuctionAgeByItemID) == "function" then
                local days = seconds(api.GetAuctionAgeByItemID(CALLER, itemID))
                return price, days and days * DAY, true
            end

            return price
        end,
    },
    {
        name = "TradeSkillMaster",
        api = tsm,
        read = function(api, itemID)
            local itemString = "i:" .. itemID
            return copper(api.GetCustomPriceValue("DBMarket", itemString))
                or api.GetCustomPriceValue("DBMinBuyout", itemString)
        end,
    },
    {
        name = "AuctionMaster",
        api = auctionMaster,
        read = function(api, itemID)
            local price = copper(api.GetMarketPrice(itemID))
            if not price and type(api.GetLowestPrice) == "function" then
                price = api.GetLowestPrice(itemID)
            end
            if not copper(price) or type(api.GetDataAge) ~= "function" then
                return price
            end

            return price, seconds(api.GetDataAge(itemID))
        end,
    },
    {
        name = "Auction House DataBase",
        api = ahdb,
        read = function(addon, itemID)
            -- { time, lowest price, median, quantity } of the last scan that saw it.
            local last = addon:LastPrice(itemID, addon:PlayerHouse())
            if type(last) ~= "table" then
                return nil
            end

            return last[2], since(last[1])
        end,
    },
    {
        name = "Auctioneer",
        api = auctioneer,
        read = function(api, itemID)
            -- A number, not an "item:" string, which Auctioneer rejects.
            return api.GetMarketValue(itemID)
        end,
    },
}

local errors = {}

-- Asks one source; an error inside the other addon counts against the source
-- instead of breaking the Fieldbook.
local function ask(source, api, itemID)
    local ok, price, age, wholeDays = pcall(source.read, api, itemID)
    if not ok then
        errors[source.name] = (errors[source.name] or 0) + 1
        ns.Debug(ns.L["Auction price"], ("%s: %s"):format(source.name, tostring(price)))
        return nil
    end

    price = copper(price)
    if not price then
        return nil
    end

    age = seconds(age)
    return price, age, age ~= nil and wholeDays == true
end

-- Returns the price in copper, the name of the addon it comes from, its age in
-- seconds or nil, and whether the age counts whole days only. Nil without a
-- price addon that knows the item.
function AuctionPrices.Get(itemID)
    if type(itemID) ~= "number" then
        return nil
    end

    for index = 1, #SOURCES do
        local source = SOURCES[index]
        local api = (errors[source.name] or 0) < MAX_ERRORS and source.api()
        if api then
            local price, age, wholeDays = ask(source, api, itemID)
            if price then
                return price, source.name, age, wholeDays
            end
        end
    end

    return nil
end

-- "Auctionator, 3 d ago" or only the name when its addon does not tell the age.
function AuctionPrices.SourceText(name, age, wholeDays)
    local L = ns.L
    if not age then
        return name
    end
    if wholeDays and age < DAY then
        return L["%s, today"]:format(name)
    end

    return L["%s, %s ago"]:format(name, ns.Util.FormatDuration(age))
end
