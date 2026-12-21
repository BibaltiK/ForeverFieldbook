local _, ns = ...

-- The areas of saved data that can be exported, imported, reset and thinned out.
-- Each set names its parts: the tables of a scope (see Core/Database.lua) that
-- hold its records. `addedAt(record, id)` and `lastAt(record, id)` return when a
-- record was made and last active; the date filters of the lists use the same.
local DataSets = ns.Services.DataSets

local function bundlePart(key)
    return {
        key = key,
        get = function(scope)
            return scope.bundle[key]
        end,
    }
end

local function field(name)
    return function(record)
        return type(record) == "table" and record[name] or nil
    end
end

local function seenSet(id, title, key)
    return {
        id = id,
        title = title,
        parts = { bundlePart(key) },
        addedAt = field("firstSeen"),
        lastAt = field("lastSeen"),
    }
end

local function recipeAddedAt(recipe, recipeID)
    return ns.Services.Recipes.AddedAt(recipe, recipeID)
end

-- What the character knows belongs to the character, not to the account scope.
local function characterMeta(key)
    return {
        key = key,
        counted = false,
        get = function(scope)
            return scope.character and ns.characterDB and ns.characterDB.meta[key] or nil
        end,
    }
end

DataSets.list = {
    {
        id = "notes",
        title = "Notes",
        -- Notes belong to the mode they were written in.
        activeOnly = true,
        notes = true,
        parts = { bundlePart("notes") },
        addedAt = field("created"),
        lastAt = field("updated"),
    },
    {
        id = "bestiary",
        title = "Bestiary",
        parts = {
            {
                key = "mobs",
                get = function(scope)
                    return scope.bestiary.mobs
                end,
            },
            {
                key = "npcs",
                get = function(scope)
                    return scope.bestiary.npcs
                end,
            },
        },
        addedAt = field("firstSeen"),
        lastAt = field("lastSeen"),
    },
    {
        id = "books",
        title = "Library",
        parts = { bundlePart("books") },
        addedAt = field("firstRead"),
        lastAt = field("lastRead"),
    },
    {
        id = "compendium",
        title = "Items",
        parts = {
            {
                key = "items",
                get = function(scope)
                    return scope.items.items
                end,
            },
        },
        addedAt = field("s"),
        lastAt = field("l"),
    },
    {
        id = "quests",
        title = "Quests",
        parts = { bundlePart("quests") },
        addedAt = field("s"),
        lastAt = function(quest)
            return quest.d or quest.t or quest.s
        end,
    },
    {
        id = "questTexts",
        title = "Quest texts",
        -- Game data kept once for the account; both modes see the same tables.
        parts = {
            {
                key = "questTexts",
                get = function()
                    return ns.sharedDB and ns.sharedDB.questTexts
                end,
            },
            {
                key = "questLines",
                counted = false,
                get = function()
                    return ns.sharedDB and ns.sharedDB.questLines
                end,
            },
        },
        addedAt = field("s"),
        lastAt = field("t"),
    },
    {
        id = "recipes",
        title = "Recipes",
        -- Each scope keeps its recipes; the character also keeps which it knows.
        parts = {
            {
                key = "recipes",
                get = function(scope)
                    return scope.recipes and scope.recipes.recipes
                end,
            },
            characterMeta("recipesKnown"),
            characterMeta("recipesLearned"),
        },
        addedAt = recipeAddedAt,
    },
    seenSet("fishing", "Fishing", "fishing"),
    seenSet("gathering", "Resources", "gathering"),
    seenSet("crafting", "Professions", "crafting"),
    seenSet("encounters", "Encounters", "encounters"),
    seenSet("instances", "Instances", "instances"),
    {
        id = "chronicle",
        title = "Chronicle",
        -- A list ordered by time instead of records by id.
        sequence = true,
        parts = { bundlePart("chronicle") },
        addedAt = field("t"),
    },
    {
        id = "goals",
        title = "Goals",
        -- Goals are chosen by hand in the mode they belong to, like notes.
        activeOnly = true,
        parts = { bundlePart("goals") },
        addedAt = field("added"),
        lastAt = function(goal)
            return type(goal) == "table" and (goal.reached or goal.added) or nil
        end,
    },
    {
        id = "collection",
        title = "Collection",
        parts = {
            bundlePart("tracked"),
            -- Dates of acquired mounts and pets are stored as plain numbers.
            {
                key = "acquired",
                addedAt = function(timestamp)
                    return type(timestamp) == "number" and timestamp or nil
                end,
                get = function(scope)
                    return scope.bundle.acquired
                end,
            },
        },
        addedAt = field("added"),
    },
}

DataSets.byID = {}
for index = 1, #DataSets.list do
    local set = DataSets.list[index]
    DataSets.byID[set.id] = set
end

function DataSets.Get(id)
    return DataSets.byID[id]
end

-- When a record of the part was made and last active, or nil.
function DataSets.AddedAt(set, part, record, id)
    local addedAt = part.addedAt or set.addedAt
    return addedAt and addedAt(record, id)
end

function DataSets.LastAt(set, part, record, id)
    local lastAt = not part.addedAt and set.lastAt
    return lastAt and lastAt(record, id) or DataSets.AddedAt(set, part, record, id)
end
