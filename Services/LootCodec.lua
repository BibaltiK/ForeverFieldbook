local _, ns = ...

-- Loot is stored per mob as "itemID:count,itemID:count" to keep the
-- SavedVariables small. Malformed pairs are skipped when decoding.
local LootCodec = ns.Services.LootCodec

function LootCodec.Decode(text)
    local loot = {}
    if type(text) ~= "string" then
        return loot
    end

    for itemID, count in text:gmatch("(%d+):(%d+)") do
        loot[tonumber(itemID)] = tonumber(count)
    end

    return loot
end

function LootCodec.Encode(loot)
    local itemIDs = {}
    for itemID in pairs(loot) do
        itemIDs[#itemIDs + 1] = itemID
    end
    table.sort(itemIDs)

    local parts = {}
    for index = 1, #itemIDs do
        local itemID = itemIDs[index]
        parts[index] = itemID .. ":" .. loot[itemID]
    end

    return table.concat(parts, ",")
end

function LootCodec.Add(text, itemID, count)
    local loot = LootCodec.Decode(text)
    loot[itemID] = (loot[itemID] or 0) + count

    return LootCodec.Encode(loot)
end

-- The item with the highest count, or nil for empty loot.
function LootCodec.MostFrequent(text)
    local bestID, bestCount
    for itemID, count in pairs(LootCodec.Decode(text)) do
        if not bestID or count > bestCount or (count == bestCount and itemID < bestID) then
            bestID, bestCount = itemID, count
        end
    end

    return bestID
end
