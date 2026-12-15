local _, ns = ...

-- Fishing places: one record per zone and subzone with the catches made there.
-- `loot` counts the catches that contained an item, not the amount of items, so
-- it can be turned into a catch chance.
local Fishing = ns.Services.Fishing
local Compat = ns.Compat
local Items = ns.Services.Items
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local Search = ns.Services.Search

local EMPTY = {}
local placeIndex

local function store()
    return ns.charDB and ns.charDB.fishing
end

function Fishing.Get(key)
    local places = store()
    return places and places[key] or nil
end

-- The subzone, or the zone where the client names no subzone.
function Fishing.Title(place)
    if place.subzone ~= "" then
        return place.subzone
    end

    return Compat.MapName(place.mapID) or ns.L["Unknown place"]
end

-- Records one catch. `itemIDs` lists every item of the catch once.
function Fishing.RecordCatch(itemIDs)
    if not ns.IsRecording("fishing") then
        return
    end

    local mapID = Compat.CurrentMapID() or 0
    local subzone = Compat.SubZone()
    local key = mapID .. ":" .. subzone
    local spot = Locations.Here()
    local skill = Compat.ProfessionSkill(Enum.Profession.Fishing)
    local now = time()
    local who = Compat.PlayerFullName()

    for _, scope in ipairs(ns.recordScopes) do
        local places = scope.bundle.fishing
        local place = places[key]
        if not place then
            place = { mapID = mapID, subzone = subzone, catches = 0, firstSeen = now, firstSeenBy = who }
            places[key] = place
        end

        place.catches = place.catches + 1
        place.lastSeen = now
        place.lastSeenBy = who
        for index = 1, #itemIDs do
            place.loot = LootCodec.Add(place.loot, itemIDs[index], 1)
        end
        if skill then
            place.skillMin = math.min(place.skillMin or skill, skill)
            place.skillMax = math.max(place.skillMax or skill, skill)
        end
        if spot then
            Locations.Add(place, spot, true)
        end

        if scope.character then
            ns.Debug(ns.L["Fishing"], ("%s (%d)"):format(Fishing.Title(place), place.catches), ns.ChatColors.loot)
        end
    end
end

-- Finds a place by its subzone, its zone or a fish caught there.
function Fishing.Matches(place, needle)
    if Search.Matches(place.subzone, needle) or Search.Matches(Compat.MapName(place.mapID), needle) then
        return true
    end

    for itemID in pairs(LootCodec.Decode(place.loot)) do
        if Search.Matches(Items.Name(itemID), needle) then
            return true
        end
    end

    return false
end

local function buildPlaceIndex()
    local index = {}
    for key, place in pairs(store() or EMPTY) do
        for itemID, count in pairs(LootCodec.Decode(place.loot)) do
            local list = index[itemID]
            if not list then
                list = {}
                index[itemID] = list
            end
            list[#list + 1] = { key = key, count = count, total = place.catches }
        end
    end

    return index
end

-- Places where the item was caught, as { key, count, total }. Derived, never stored.
function Fishing.PlacesFor(itemID)
    if not placeIndex then
        placeIndex = buildPlaceIndex()
    end

    return placeIndex[itemID] or EMPTY
end

ns.OnDataChanged(Fishing, function()
    placeIndex = nil
end)

local function firstSeenAt(place)
    return place.firstSeen
end

function Fishing.Newest(limit)
    return ns.Util.CollectTop({}, store(), limit, firstSeenAt)
end
