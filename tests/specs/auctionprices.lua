local helpers = ...

local NOW = 1800000000
local GLOBALS =
    { "Auctionator", "TSM_API", "AuctionMaster", "AuctionDB", "AucAdvanced", "GetServerTime", "issecretvalue" }

local function build()
    for index = 1, #GLOBALS do
        _G[GLOBALS[index]] = nil
    end
    _G.GetServerTime = function()
        return NOW
    end

    local ns = helpers.newNamespace()
    helpers.setLocale("enUS")
    helpers.loadFile("Locales/enUS.lua", ns)
    helpers.loadFile("Core/Localization.lua", ns)
    helpers.loadFile("Core/Util.lua", ns)
    helpers.loadFile("Core/Compat.lua", ns)
    ns.Debug = function() end
    helpers.loadFile("Services/AuctionPrices.lua", ns)
    return ns.Services.AuctionPrices
end

local function auctionator(price, ageDays)
    return {
        API = {
            v1 = {
                GetAuctionPriceByItemID = function(caller, itemID)
                    assert(caller == "ForeverFieldbook" and itemID == 2589)
                    return price
                end,
                GetAuctionAgeByItemID = function()
                    return ageDays
                end,
            },
        },
    }
end

helpers.test("Auction prices are nil without a price addon", function()
    local AuctionPrices = build()
    helpers.assertEqual(AuctionPrices.Get(2589), nil)
end)

helpers.test("Auctionator comes first and tells the age in days", function()
    local AuctionPrices = build()
    _G.Auctionator = auctionator(120, 3)
    _G.AucAdvanced = {
        API = {
            GetMarketValue = function()
                return 999
            end,
        },
    }

    local price, source, age, wholeDays = AuctionPrices.Get(2589)
    helpers.assertEqual(price, 120)
    helpers.assertEqual(source, "Auctionator")
    helpers.assertEqual(age, 3 * 86400)
    helpers.assertTrue(wholeDays)
    helpers.assertEqual(AuctionPrices.SourceText(source, age, wholeDays), "Auctionator, 3 d ago")
    helpers.assertEqual(AuctionPrices.SourceText(source, 0, true), "Auctionator, today")
end)

helpers.test("Invalid prices fall through to the next source", function()
    local AuctionPrices = build()
    _G.Auctionator = auctionator(0 / 0)
    _G.TSM_API = {
        GetCustomPriceValue = function(priceString, itemString)
            helpers.assertEqual(itemString, "i:2589")
            return priceString == "DBMinBuyout" and 250.7 or nil
        end,
    }

    local price, source, age = AuctionPrices.Get(2589)
    helpers.assertEqual(price, 250)
    helpers.assertEqual(source, "TradeSkillMaster")
    helpers.assertEqual(age, nil)
    helpers.assertEqual(AuctionPrices.SourceText(source, age), "TradeSkillMaster")
end)

helpers.test("Auction House DataBase gives the lowest price of the player's house", function()
    local AuctionPrices = build()
    _G.AuctionDB = {
        PlayerHouse = function()
            return "Horde"
        end,
        LastPrice = function(_, itemID, house)
            helpers.assertEqual(itemID, 2589)
            helpers.assertEqual(house, "Horde")
            return { NOW - 7200, 80, 95, 12 }
        end,
    }

    local price, source, age, wholeDays = AuctionPrices.Get(2589)
    helpers.assertEqual(price, 80)
    helpers.assertEqual(source, "Auction House DataBase")
    helpers.assertEqual(age, 7200)
    helpers.assertFalse(wholeDays)
end)

helpers.test("AuctionMaster falls back to the lowest price", function()
    local AuctionPrices = build()
    _G.AuctionMaster = {
        API = {
            GetMarketPrice = function() end,
            GetLowestPrice = function()
                return 310
            end,
            GetDataAge = function()
                return 600
            end,
        },
    }

    local price, source, age = AuctionPrices.Get(2589)
    helpers.assertEqual(price, 310)
    helpers.assertEqual(source, "AuctionMaster")
    helpers.assertEqual(age, 600)
end)

helpers.test("A failing source is skipped and left out after repeated errors", function()
    local AuctionPrices = build()
    local calls = 0
    _G.Auctionator = {
        API = {
            v1 = {
                GetAuctionPriceByItemID = function()
                    calls = calls + 1
                    error("broken")
                end,
            },
        },
    }
    _G.AucAdvanced = {
        API = {
            GetMarketValue = function(itemID)
                helpers.assertEqual(type(itemID), "number")
                return 42
            end,
        },
    }

    for _ = 1, 5 do
        local price, source = AuctionPrices.Get(2589)
        helpers.assertEqual(price, 42)
        helpers.assertEqual(source, "Auctioneer")
    end
    helpers.assertEqual(calls, 3)
end)

helpers.test("Secret prices are ignored", function()
    local AuctionPrices = build()
    _G.issecretvalue = function(value)
        return value == 777
    end
    _G.AucAdvanced = {
        API = {
            GetMarketValue = function()
                return 777
            end,
        },
    }

    helpers.assertEqual(AuctionPrices.Get(2589), nil)
end)

for index = 1, #GLOBALS do
    _G[GLOBALS[index]] = nil
end
