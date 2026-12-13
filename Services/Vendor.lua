local _, ns = ...

-- Records the stock of a merchant NPC while its window is open. Stock is stored
-- as "itemID:available" pairs, where -1 means unlimited stock.
local Vendor = ns.Services.Vendor
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local Compat = ns.Compat

local MAX_STOCK = 500
local MAJORITY = 0.5

local function merchantCreatureID()
    local guid = Compat.UnitIdentity("npc")
    if not guid or Compat.IsSecret(guid) or not guid:find("^Creature%-") then
        return nil
    end

    return Compat.CreatureIDFromGUID(guid)
end

-- The dominant item class names the merchant type. Mixed stock has no type.
local function dominantClass(counts, total)
    local bestClass
    local bestCount = 0
    for classID, count in pairs(counts) do
        if count > bestCount then
            bestClass = classID
            bestCount = count
        end
    end

    if bestClass and bestCount >= total * MAJORITY then
        return bestClass
    end

    return nil
end

function Vendor.Capture()
    if not ns.recordScopes then
        return
    end

    local creatureID = merchantCreatureID()
    local stock = {}
    local classCounts = {}
    local classTotal = 0

    for index = 1, MAX_STOCK do
        local info = C_MerchantFrame.GetItemInfo(index)
        if not info or Compat.IsSecret(info.name) or not info.name then
            break
        end

        local itemID = GetMerchantItemID(index)
        if itemID and not Compat.IsSecret(itemID) then
            local available = info.numAvailable
            if Compat.IsSecret(available) or not available then
                available = -1
            end

            local price = info.price
            if Compat.IsSecret(price) or not price then
                price = 0
            end

            stock[#stock + 1] = itemID .. ":" .. available .. ":" .. price
            Items.Record(itemID, info.name, nil, 0)

            local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemID)
            if classID then
                classCounts[classID] = (classCounts[classID] or 0) + 1
                classTotal = classTotal + 1
            end
        end
    end

    ns.Debug(ns.L["Merchant"], ns.L["%d items"]:format(#stock), ns.ChatColors.merchant)
    if creatureID and #stock > 0 then
        Bestiary.SetVendor(creatureID, table.concat(stock, ","), dominantClass(classCounts, classTotal))
    end
end

-- Parses "itemID:available:price" entries. Older "itemID:available" entries
-- are accepted and report a nil price.
function Vendor.Stock(text)
    local rows = {}
    if type(text) ~= "string" then
        return rows
    end

    for entry in text:gmatch("[^,]+") do
        local itemID, available, price = entry:match("^(%d+):(%-?%d+):?(%d*)$")
        if itemID then
            rows[#rows + 1] = {
                itemID = tonumber(itemID),
                available = tonumber(available),
                price = tonumber(price),
            }
        end
    end

    return rows
end

-- Formats a copper amount as gold, silver and copper, omitting empty parts.
function Vendor.FormatPrice(copper)
    if not copper then
        return ""
    end

    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper % 10000 / 100)
    local rest = copper % 100
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = ns.L["%dG"]:format(gold)
    end
    if silver > 0 then
        parts[#parts + 1] = ns.L["%dS"]:format(silver)
    end
    if rest > 0 or #parts == 0 then
        parts[#parts + 1] = ns.L["%dK"]:format(rest)
    end

    return table.concat(parts, " ")
end

-- Returns the client's name for an item class, or nil for mixed stock.
function Vendor.ClassName(classID)
    if not classID then
        return nil
    end

    return C_Item.GetItemClassInfo(classID)
end

ns.On("MERCHANT_SHOW", Vendor, function()
    Vendor.Capture()
end)
