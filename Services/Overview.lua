local _, ns = ...

-- Figures for the overview page. Everything is derived from the records of the
-- other services and never stored.
local Overview = ns.Services.Overview
local Bestiary = ns.Services.Bestiary
local Compat = ns.Compat
local LootCodec = ns.Services.LootCodec
local Quests = ns.Services.Quests

local MAX_QUESTS = 6
local MAX_CREATURES = 12
local MAX_VENDORS = 6
local MAX_RESOURCES = 9
local MAX_FISHING = 6
local MAX_RARES = 6
-- A capital has dozens of NPCs with services, and all of them are worth finding.
local MAX_SERVICES = math.huge

local EMPTY = {}
local CREATURE_KINDS = { "mob", "npc" }

-- Timestamp of the last midnight.
function Overview.StartOfDay()
    local now = date("*t", time())
    return time({ year = now.year, month = now.month, day = now.day, hour = 0 })
end

-- Number of records and how many of them were added since `since`. Without
-- `addedAt` the records have no date and only the total is known.
function Overview.Count(records, since, addedAt)
    local total, added = 0, 0
    for id, record in pairs(records or EMPTY) do
        total = total + 1
        if addedAt and (addedAt(record, id) or 0) >= since then
            added = added + 1
        end
    end

    return total, added
end

local function firstSeenAt(record)
    return record.firstSeen
end

local function shortFirstSeenAt(record)
    return record.s
end

local function firstReadAt(record)
    return record.firstRead
end

-- The records of every tab whose entries are found while playing.
local tabRecords = {
    compendium = function()
        return ns.itemsDB and ns.itemsDB.items, shortFirstSeenAt
    end,
    quests = function()
        return ns.charDB and ns.charDB.quests, shortFirstSeenAt
    end,
    recipes = function()
        return ns.recipesDB and ns.recipesDB.recipes, ns.Services.Recipes.AddedAt
    end,
    books = function()
        return ns.charDB and ns.charDB.books, firstReadAt
    end,
    fishing = function()
        return ns.charDB and ns.charDB.fishing, firstSeenAt
    end,
    gathering = function()
        return ns.charDB and ns.charDB.gathering, firstSeenAt
    end,
    crafting = function()
        return ns.charDB and ns.charDB.crafting, firstSeenAt
    end,
    encounters = function()
        return ns.charDB and ns.charDB.encounters, firstSeenAt
    end,
    instances = function()
        return ns.charDB and ns.charDB.instances, firstSeenAt
    end,
}

-- Number of entries of a tab and how many of them were added since `since`.
function Overview.CountTab(moduleID, since)
    if moduleID == "bestiary" then
        local mobs, newMobs = Overview.Count(Bestiary.All("mob"), since, firstSeenAt)
        local npcs, newNpcs = Overview.Count(Bestiary.All("npc"), since, firstSeenAt)
        return mobs + npcs, newMobs + newNpcs
    end

    local source = tabRecords[moduleID]
    if not source then
        return 0, 0
    end

    local records, addedAt = source()
    return Overview.Count(records, since, addedAt)
end

local mapNames = {}

-- Map names do not change, so every map is looked up once.
local function mapName(mapID)
    local name = mapNames[mapID]
    if not name then
        name = Compat.MapName(mapID)
        mapNames[mapID] = name
    end

    return name
end

-- All places with records as name -> set of map ids. Maps with the same name,
-- such as the floors of a cave, are one place.
function Overview.Places()
    local places = {}
    local function add(mapID)
        local name = mapID and mapName(mapID)
        if name then
            places[name] = places[name] or {}
            places[name][mapID] = true
        end
    end

    for _, kind in ipairs(CREATURE_KINDS) do
        for _, creature in pairs(Bestiary.All(kind)) do
            for mapID in pairs(creature.maps or EMPTY) do
                add(mapID)
            end
        end
    end
    for _, quest in pairs(ns.charDB and ns.charDB.quests or EMPTY) do
        add(quest.m)
    end
    for _, place in pairs(ns.charDB and ns.charDB.fishing or EMPTY) do
        add(place.mapID)
    end
    for _, place in pairs(ns.charDB and ns.charDB.gathering or EMPTY) do
        add(place.mapID)
    end

    return places
end

-- Quests that can still be done: active ones first, then by level.
local function sortQuests(quests)
    table.sort(quests, function(left, right)
        if left.status ~= right.status then
            return left.status == "active"
        end
        local leftLevel, rightLevel = left.quest.l or 0, right.quest.l or 0
        if leftLevel ~= rightLevel then
            return leftLevel < rightLevel
        end

        return left.id < right.id
    end)
    for index = #quests, MAX_QUESTS + 1, -1 do
        quests[index] = nil
    end
end

local function sightingsOf(creature)
    return creature.sightings
end

local function killsOf(creature)
    return creature.kills
end

local function lastSeenOf(creature)
    return creature.lastSeen
end

-- Every NPC with a service is listed, also one that was never counted.
local function serviceScoreOf(creature)
    return (creature.sightings or 0) + 1
end

local function scoreOf(record)
    return record.count
end

-- The item found most often in a source, which gives it its icon.
local function commonItem(loot)
    local best, bestCount
    for itemID, count in pairs(LootCodec.Decode(loot)) do
        if not best or count > bestCount or (count == bestCount and itemID < best) then
            best, bestCount = itemID, count
        end
    end

    return best
end

-- The same herb or vein grows at several places of a zone, so its gathers are
-- added up. The entry opens the place with the most gathers.
local function addSources(resources, placeKey, place)
    for sourceKey, source in pairs(place.sources) do
        local resource = resources[sourceKey]
        if not resource then
            resource = { count = 0, best = 0 }
            resources[sourceKey] = resource
        end
        resource.count = resource.count + source.count
        if source.count > resource.best then
            resource.best = source.count
            resource.placeKey = placeKey
            resource.name = source.name
            resource.kind = sourceKey:match("^(%a+):")
            resource.itemID = commonItem(source.loot) or resource.itemID
        end
    end
end

-- Joins the sources that yield the same item, such as the creatures skinned for
-- one leather. The record of an item is the richest source with the count of
-- all; `sources` holds their names.
local function resourcesByItem(resources)
    local merged = {}
    for sourceKey, source in pairs(resources) do
        local key = source.itemID and (source.kind or "") .. ":item:" .. source.itemID or sourceKey
        local item = merged[key]
        if not item then
            item = { count = 0, best = 0, sourceKey = sourceKey, placeKey = source.placeKey, sources = {} }
            merged[key] = item
        end
        item.count = item.count + source.count
        item.sources[#item.sources + 1] = source.name or ns.L["Unknown source"]
        if source.count > item.best or (source.count == item.best and sourceKey < item.sourceKey) then
            item.best = source.count
            item.sourceKey = sourceKey
            item.placeKey = source.placeKey
            item.name, item.kind, item.itemID = source.name, source.kind, source.itemID
        end
    end

    return merged
end

local function isIn(creature, maps)
    for mapID in pairs(creature.maps or EMPTY) do
        if maps[mapID] then
            return true
        end
    end

    return false
end

-- What is recorded for a set of map ids: the number of creatures, quests,
-- fishing and gathering places, the open quests as { id, status, quest } and
-- rankings of creatures, rare creatures, merchants, NPCs with services, resources
-- and fishing places as { id, score, record }.
---@param maps table<number, boolean>
function Overview.Zone(maps)
    local zone = { creatures = 0, quests = 0, fishing = 0, gathering = 0, openQuests = {} }
    local mobs, vendors, resources, waters, rares, services = {}, {}, {}, {}, {}, {}

    for _, kind in ipairs(CREATURE_KINDS) do
        for creatureID, creature in pairs(Bestiary.All(kind)) do
            if isIn(creature, maps) then
                zone.creatures = zone.creatures + 1
                local group = creature.vendor and vendors or mobs
                group[creatureID] = creature
                if Bestiary.IsRare(creature) then
                    rares[creatureID] = creature
                end
                if creature.services then
                    services[creatureID] = creature
                end
            end
        end
    end
    for questID, quest in pairs(ns.charDB and ns.charDB.quests or EMPTY) do
        if quest.m and maps[quest.m] then
            zone.quests = zone.quests + 1
            local status = Quests.Status(questID)
            if status ~= "done" then
                zone.openQuests[#zone.openQuests + 1] = { id = questID, status = status, quest = quest }
            end
        end
    end
    for key, place in pairs(ns.charDB and ns.charDB.fishing or EMPTY) do
        if maps[place.mapID] then
            zone.fishing = zone.fishing + 1
            waters[key] = { count = place.catches }
        end
    end
    for key, place in pairs(ns.charDB and ns.charDB.gathering or EMPTY) do
        if maps[place.mapID] then
            zone.gathering = zone.gathering + 1
            addSources(resources, key, place)
        end
    end

    sortQuests(zone.openQuests)
    zone.topCreatures = ns.Util.CollectTop({}, mobs, MAX_CREATURES, killsOf)
    zone.topVendors = ns.Util.CollectTop({}, vendors, MAX_VENDORS, sightingsOf)
    zone.topRares = ns.Util.CollectTop({}, rares, MAX_RARES, lastSeenOf)
    zone.topServices = ns.Util.CollectTop({}, services, MAX_SERVICES, serviceScoreOf)
    zone.topResources = ns.Util.CollectTop({}, resourcesByItem(resources), MAX_RESOURCES, scoreOf)
    zone.topFishing = ns.Util.CollectTop({}, waters, MAX_FISHING, scoreOf)
    return zone
end
