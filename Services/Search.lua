local _, ns = ...

local Search = ns.Services.Search

function Search.Normalize(text)
    return ns.Util.Normalize(text)
end

function Search.Matches(text, normalizedNeedle)
    if normalizedNeedle == "" then
        return true
    end

    if not text then
        return false
    end

    return ns.Util.Normalize(text):find(normalizedNeedle, 1, true) ~= nil
end

function Search.MatchesNote(note, normalizedNeedle)
    return Search.Matches(note.title, normalizedNeedle)
        or Search.Matches(note.body, normalizedNeedle)
        or Search.Matches(table.concat(note.tags or {}, " "), normalizedNeedle)
end

function Search.FilterNotes(out, query)
    wipe(out)

    local charDB = ns.charDB
    if not charDB then
        return out
    end

    local needle = ns.Util.Normalize(query or "")
    for noteID, note in pairs(charDB.notes) do
        if Search.MatchesNote(note, needle) then
            out[#out + 1] = noteID
        end
    end

    return out
end

-- kind is "mob" or "npc".
function Search.FilterBestiary(out, query, kind)
    wipe(out)

    local bestiary = ns.bestiaryDB
    if not bestiary then
        return out
    end

    local store = kind == "mob" and bestiary.mobs or bestiary.npcs
    local needle = ns.Util.Normalize(query or "")
    for creatureID, entry in pairs(store) do
        local matches = Search.Matches(entry.name, needle)
            or Search.Matches(entry.nameFemale, needle)
            or Search.Matches(tostring(creatureID), needle)
        if matches then
            out[#out + 1] = creatureID
        end
    end

    return out
end

-- Prefixes narrow a search to records that are connected to a zone, an item, a
-- creature or a tag, such as `wolf zone:elwynn` or `item:"linen cloth"`. Their
-- names are accepted in English and German.
local PREFIXES = {
    item = "item",
    gegenstand = "item",
    mob = "mob",
    npc = "mob",
    creature = "mob",
    kreatur = "mob",
    zone = "zone",
    gebiet = "zone",
    tag = "tag",
}
local RELATION_KINDS = { "zone", "item", "mob", "tag" }
local EMPTY = {}

-- Splits a search text into its free text (`text`) and one normalized needle per
-- prefix (`zone`, `item`, `mob`, `tag`). Unknown prefixes stay part of the text.
function Search.Query(input)
    local query = { maps = {} }
    local function take(prefix, value)
        local kind = PREFIXES[prefix:lower()]
        if not kind or value == "" then
            return nil
        end

        query[kind] = ns.Util.Normalize(value)
        query.related = true
        return " "
    end

    local rest = ns.Util.Trim(input):gsub('(%a+):"([^"]*)"', take):gsub("(%a+):(%S+)", take)
    query.text = ns.Util.Normalize(ns.Util.Trim(rest:gsub("%s+", " ")))
    return query
end

-- True when the query has neither text nor prefixes.
function Search.IsEmpty(query)
    return query.text == "" and not query.related
end

local function itemIDs(query)
    if not query.itemIDs then
        query.itemIDs = {}
        for itemID, item in pairs(ns.itemsDB and ns.itemsDB.items or EMPTY) do
            if Search.Matches(item.n or ns.Services.Items.Name(itemID), query.item) then
                query.itemIDs[itemID] = true
            end
        end
    end

    return query.itemIDs
end

local function creatureIDs(query)
    if not query.creatureIDs then
        query.creatureIDs = {}
        for _, store in ipairs({ ns.bestiaryDB and ns.bestiaryDB.mobs, ns.bestiaryDB and ns.bestiaryDB.npcs }) do
            for creatureID, entry in pairs(store or EMPTY) do
                if Search.Matches(entry.name, query.mob) or Search.Matches(entry.nameFemale, query.mob) then
                    query.creatureIDs[creatureID] = true
                end
            end
        end
    end

    return query.creatureIDs
end

-- Each kind of prefix becomes a test of one id or text, built once per query.
local testBuilders = {
    zone = function(query)
        return function(mapID)
            local known = query.maps[mapID]
            if known == nil then
                known = mapID ~= nil and Search.Matches(ns.Compat.MapName(mapID), query.zone)
                query.maps[mapID] = known
            end
            return known
        end
    end,
    item = function(query)
        local ids = itemIDs(query)
        return function(itemID)
            return ids[itemID] == true
        end
    end,
    mob = function(query)
        local ids = creatureIDs(query)
        return function(creatureID)
            return ids[creatureID] == true
        end
    end,
    tag = function(query)
        return function(tag)
            return Search.Matches(tag, query.tag)
        end
    end,
}

local function testOf(query, kind)
    query.tests = query.tests or {}
    local test = query.tests[kind]
    if not test then
        test = assert(testBuilders[kind], kind)(query)
        query.tests[kind] = test
    end

    return test
end

-- Helpers for the relations below: each calls `test` until it returns true.
local function anyKey(set, test)
    for key in pairs(set or EMPTY) do
        if test(key) then
            return true
        end
    end
    return false
end

local function anyLoot(loot, test)
    return anyKey(ns.Services.LootCodec.Decode(loot), test)
end

-- The result and the reagents of a recipe.
local function recipeItem(recipe, _, test)
    return (recipe.o ~= nil and test(recipe.o)) or anyLoot(recipe.r, test)
end

local function anySpot(spots, test)
    for mapID in (spots or ""):gmatch("(%d+):%d+:%d+") do
        if test(tonumber(mapID)) then
            return true
        end
    end
    return false
end

local function anyCreatureZone(creatureID, test)
    local creature = ns.Services.Bestiary.Find(creatureID)
    return creature ~= nil and (anyKey(creature.maps, test) or anySpot(creature.spots, test))
end

local function placeZone(store, key, test)
    local place = store and store[key]
    return place ~= nil and test(place.mapID)
end

-- What the records of every tab are connected to. A relation receives the
-- record, its id and the test, and returns true when anything passes the test.
-- Tabs without a relation of a kind match nothing with that prefix.
Search.relations = {
    bestiary = {
        zone = function(entry, _, test)
            return anyKey(entry.maps, test) or anySpot(entry.spots, test)
        end,
        item = function(entry, _, test)
            if anyLoot(entry.loot, test) then
                return true
            end
            for _, offer in ipairs(entry.vendor and ns.Services.Vendor.Stock(entry.vendor.stock) or EMPTY) do
                if test(offer.itemID) then
                    return true
                end
            end
            return false
        end,
        mob = function(_, creatureID, test)
            return test(creatureID)
        end,
    },
    compendium = {
        zone = function(item, itemID, test)
            local Services = ns.Services
            if anySpot(item.spots, test) then
                return true
            end
            for _, creatureID in ipairs(Services.Items.Sources(itemID)) do
                if anyCreatureZone(creatureID, test) then
                    return true
                end
            end
            for _, offer in ipairs(Services.Items.Vendors(itemID)) do
                if anyCreatureZone(offer.creatureID, test) then
                    return true
                end
            end
            for _, place in ipairs(Services.Fishing.PlacesFor(itemID)) do
                if placeZone(ns.charDB and ns.charDB.fishing, place.key, test) then
                    return true
                end
            end
            for _, place in ipairs(Services.Gathering.PlacesFor(itemID)) do
                if placeZone(ns.charDB and ns.charDB.gathering, place.key, test) then
                    return true
                end
            end
            return false
        end,
        item = function(_, itemID, test)
            return test(itemID)
        end,
        mob = function(_, itemID, test)
            for _, creatureID in ipairs(ns.Services.Items.Sources(itemID)) do
                if test(creatureID) then
                    return true
                end
            end
            for _, offer in ipairs(ns.Services.Items.Vendors(itemID)) do
                if test(offer.creatureID) then
                    return true
                end
            end
            return false
        end,
    },
    quests = {
        zone = function(quest, _, test)
            return test(quest.m) or anySpot(quest.spots, test)
        end,
        item = function(quest, questID, test)
            if anyLoot(quest.items, test) or (quest.i ~= nil and test(quest.i)) then
                return true
            end
            for _, needed in ipairs(ns.Services.Items.NeededFor(questID)) do
                if test(needed.itemID) then
                    return true
                end
            end
            return false
        end,
        mob = function(quest, _, test)
            return (type(quest.g) == "number" and test(quest.g)) or (type(quest.e) == "number" and test(quest.e))
        end,
    },
    recipes = {
        item = recipeItem,
    },
    -- Crafts are listed with the recipe they were made from.
    crafting = {
        item = recipeItem,
    },
    -- Stories of the lore tab: their zones, their persons and items, and the
    -- partners and items of their quests.
    lore = {
        zone = function(story, _, test)
            return anyKey(story.maps, test)
        end,
        item = function(story, _, test)
            for _, entry in ipairs(story.terms) do
                local term = ns.Services.Lore.Term(entry.key)
                if term and term.kind == "item" and test(term.target) then
                    return true
                end
            end
            return false
        end,
        mob = function(story, _, test)
            for _, entry in ipairs(story.terms) do
                local term = ns.Services.Lore.Term(entry.key)
                if term and term.kind == "person" and test(term.target) then
                    return true
                end
            end
            for _, questID in ipairs(story.quests) do
                local quest = ns.Services.Quests.Get(questID)
                if
                    quest
                    and ((type(quest.g) == "number" and test(quest.g)) or (type(quest.e) == "number" and test(quest.e)))
                then
                    return true
                end
            end
            return false
        end,
    },
    books = {
        zone = function(entry, _, test)
            return anyKey(entry.maps, test)
        end,
    },
    fishing = {
        zone = function(place, _, test)
            return test(place.mapID)
        end,
        item = function(place, _, test)
            return anyLoot(place.loot, test)
        end,
    },
    gathering = {
        zone = function(place, _, test)
            return test(place.mapID)
        end,
        item = function(place, _, test)
            for _, source in pairs(place.sources) do
                if anyLoot(source.loot, test) then
                    return true
                end
            end
            return false
        end,
        -- Skinned creatures are sources of the kind skinning, keyed by creature id.
        mob = function(place, _, test)
            for key, source in pairs(place.sources) do
                if source.kind == "skinning" and test(tonumber(key:match(":(%d+)$"))) then
                    return true
                end
            end
            return false
        end,
    },
    encounters = {
        zone = function(entry, _, test)
            return anySpot(entry.spots, test)
        end,
    },
    instances = {
        zone = function(record, _, test)
            return anyKey(record.maps, test) or anySpot(record.spots, test)
        end,
        item = function(record, _, test)
            return anyLoot(record.loot, test)
        end,
    },
    notes = {
        zone = function(note, _, test)
            return anySpot(note.spot, test)
        end,
        item = function(note, _, test)
            local moduleID, target = ns.Services.Notes.ParseLink(note.link)
            if moduleID == "compendium" and test(target) then
                return true
            end
            for _, mention in ipairs(ns.Services.Notes.Mentions(note.body)) do
                if mention.kind == "item" and test(mention.id) then
                    return true
                end
            end
            return false
        end,
        mob = function(note, _, test)
            local moduleID, target = ns.Services.Notes.ParseLink(note.link)
            return moduleID == "bestiary" and test(target)
        end,
        tag = function(note, _, test)
            for _, tag in ipairs(note.tags or EMPTY) do
                if test(tag) then
                    return true
                end
            end
            return false
        end,
    },
    -- Events of the chronicle as Chronicle.Collect returns them.
    chronicle = {
        zone = function(event, _, test)
            return event.spot ~= nil and test(event.spot.mapID)
        end,
        item = function(event, _, test)
            return event.kind == "item" and test(event.target)
        end,
        mob = function(event, _, test)
            local kind = event.kind
            return (kind == "creature" or kind == "rare" or kind == "death") and test(event.target)
        end,
    },
    -- Entries of Collection.Build.
    collection = {
        item = function(entry, _, test)
            return (entry.kind == "item" or entry.kind == "toy") and test(entry.id)
        end,
    },
}

-- True when a record of `moduleID` passes every prefix of the query.
function Search.MatchesRelations(moduleID, record, id, query)
    if not query.related then
        return true
    end

    local relations = Search.relations[moduleID] or EMPTY
    for _, kind in ipairs(RELATION_KINDS) do
        if query[kind] then
            local relation = relations[kind]
            if not relation or not relation(record, id, testOf(query, kind)) then
                return false
            end
        end
    end

    return true
end
