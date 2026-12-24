local _, ns = ...

local L = ns.L
local Constants = ns.Constants
local Services = ns.Services

-- List rows that stand for a record of some tab and open it there. Shared by
-- the overview, the search and the detail views.
local LinkRows = {}
ns.Widgets.LinkRows = LinkRows

function LinkRows.Creature(creatureID, value)
    local record = Services.Bestiary.Find(creatureID)
    return {
        key = "creature:" .. creatureID,
        moduleID = "bestiary",
        target = record and creatureID or nil,
        text = record and record.name or (L["Unknown creature #%d"]):format(creatureID),
        icon = Constants.icons.bestiary,
        portrait = creatureID,
        value = value,
    }
end

-- Creatures that drop the item, highest drop chance first, with the chance as
-- value and bar. Creatures without recorded kills have no known chance and come
-- last.
function LinkRows.Drops(itemID)
    local rows = {}
    local sources = Services.Items.Sources(itemID)
    local isQuestItem = Services.QuestItems.Kind(itemID) == "item"
    for index = 1, #sources do
        local creatureID = sources[index]
        local mob = Services.Bestiary.Get("mob", creatureID)
        local kills = mob and mob.kills or 0
        local drops = mob and Services.LootCodec.Decode(mob.loot)[itemID] or 0
        local row = LinkRows.Creature(creatureID)
        row.key = "drop:" .. creatureID
        row.target = creatureID
        row.chance = ns.Widgets.SetDropChance(row, drops, kills, isQuestItem) or -1
        rows[index] = row
    end

    table.sort(rows, function(left, right)
        if left.chance ~= right.chance then
            return left.chance > right.chance
        end

        return left.text < right.text
    end)

    return rows
end

function LinkRows.Item(itemID, value)
    local item = Services.Items.Get(itemID)
    -- Items never received take the quality the client knows.
    local info = not (item and item.q) and ns.Compat.ItemInfo(itemID) or nil
    local quality = item and item.q or info and info.quality
    return {
        key = "item:" .. itemID,
        moduleID = "compendium",
        target = item and itemID or nil,
        itemID = itemID,
        text = Services.Items.Name(itemID) or (L["Item #%d"]):format(itemID),
        icon = ns.Compat.ItemIcon(itemID) or Constants.icons.item,
        color = quality and { Constants.QualityColor(quality) } or nil,
        unknown = item == nil,
        markUnusable = true,
        questKind = Services.QuestItems.Kind(itemID),
        value = value,
    }
end

function LinkRows.Recipe(recipeID, value)
    local recipe = ns.recipesDB.recipes[recipeID]
    return {
        key = "recipe:" .. recipeID,
        moduleID = "recipes",
        target = recipe and recipeID or nil,
        itemID = recipe and recipe.o,
        text = recipe and recipe.n or (L["Recipe #%d"]):format(recipeID),
        icon = recipe and ns.Compat.ItemIcon(recipe.o or recipe.i) or Constants.icons.recipe,
        value = value,
    }
end

-- A recipe in the professions tab, where its crafts are counted.
function LinkRows.Crafting(recipeID, value)
    local recipe = ns.recipesDB.recipes[recipeID]
    return {
        key = "crafting:" .. recipeID,
        moduleID = "crafting",
        target = recipeID,
        itemID = recipe and recipe.o,
        text = Services.Crafting.Name(recipeID),
        icon = recipe and ns.Compat.ItemIcon(recipe.o) or Constants.icons.crafting,
        value = value,
    }
end

function LinkRows.Quest(questID, value)
    return {
        key = "quest:" .. questID,
        moduleID = "quests",
        target = Services.Quests.Get(questID) and questID or nil,
        questID = questID,
        text = Services.Quests.Title(questID),
        icon = Constants.icons.quest,
        value = value,
    }
end

function LinkRows.Note(noteID, value)
    local note = Services.Notes.Get(noteID)
    local title = note and ns.Util.Trim(note.title) or ""
    return {
        key = "note:" .. noteID,
        moduleID = "notes",
        target = noteID,
        text = title ~= "" and title or L["Untitled"],
        icon = Constants.icons.notes,
        value = value,
    }
end

function LinkRows.Book(bookKey, value)
    local entry = Services.Books.Get(bookKey)
    return {
        key = "book:" .. bookKey,
        moduleID = "books",
        target = bookKey,
        text = Services.Books.Title(entry),
        icon = Services.Books.Icon(entry),
        value = value,
    }
end

-- A story of the lore tab, by its key.
function LinkRows.Story(story, value)
    return {
        key = "story:" .. story.key,
        moduleID = "lore",
        target = story.key,
        text = story.name,
        icon = Constants.icons.story,
        value = value or (L["%d |4quest:quests;"]):format(#story.quests),
    }
end

local TERM_ICONS = { person = "npc", place = "location", group = "group", item = "item" }

-- A term of the lore register, by its register entry or dictionary term.
function LinkRows.Term(term, value)
    return {
        key = "term:" .. term.key,
        moduleID = "lore",
        target = "term:" .. term.key,
        text = term.name,
        icon = Constants.icons[TERM_ICONS[term.kind]] or Constants.icons.lore,
        value = value,
    }
end

function LinkRows.Fishing(placeKey, value)
    local place = Services.Fishing.Get(placeKey)
    return {
        key = "fishing:" .. placeKey,
        moduleID = "fishing",
        target = place and placeKey or nil,
        text = place and Services.Fishing.Title(place) or L["Unknown place"],
        icon = Constants.icons.fishing,
        mapSpot = place and Services.Locations.First(place),
        borderColor = Constants.pins.fishing.color,
        value = value,
    }
end

function LinkRows.Gathering(placeKey, value)
    local place = Services.Gathering.Get(placeKey)
    local source = place and Services.Gathering.MainSource(place, "all")
    return {
        key = "gathering:" .. placeKey,
        moduleID = "gathering",
        target = place and placeKey or nil,
        text = place and Services.Gathering.Title(place) or L["Unknown place"],
        icon = Constants.icons.gathering,
        mapSpot = source and Services.Locations.First(source),
        borderColor = source and Constants.pins[source.kind].color,
        value = value,
    }
end

function LinkRows.Encounter(guid, value)
    local entry = Services.Encounters.Get(guid)
    return {
        key = "encounter:" .. guid,
        moduleID = "encounters",
        target = entry and guid or nil,
        text = entry and entry.name or L["Unknown player"],
        icon = Constants.icons.encounter,
        iconAtlas = entry and entry.class and GetClassAtlas(entry.class) or nil,
        color = entry and Services.Encounters.ClassColor(entry) or nil,
        value = value,
    }
end

function LinkRows.Instance(instanceID, value)
    local record = Services.Instances.Get(instanceID)
    return {
        key = "instance:" .. instanceID,
        moduleID = "instances",
        target = record and instanceID or nil,
        text = Services.Instances.Title(record, instanceID),
        icon = Constants.icons.instance,
        mapSpot = record and Services.Locations.First(record),
        borderColor = Constants.pins.instance.color,
        value = value,
    }
end

-- Spells have no tab, so these rows only name them.
function LinkRows.Spell(spellID, value)
    local name, icon = ns.Compat.SpellInfo(spellID)
    return {
        key = "spell:" .. spellID,
        spellID = spellID,
        text = name or (L["Spell #%d"]):format(spellID),
        icon = icon or Constants.icons.recipe,
        value = value,
    }
end

-- `entry` comes from the collection service.
function LinkRows.Collection(entry, value)
    local isItem = entry.kind == "item" or entry.kind == "toy"
    return {
        key = "collection:" .. entry.key,
        moduleID = "collection",
        target = entry.key,
        itemID = isItem and entry.id or nil,
        text = entry.name or (L["Item #%d"]):format(entry.id),
        icon = entry.icon,
        color = entry.quality and { Constants.QualityColor(entry.quality) } or nil,
        markUnusable = isItem,
        value = value,
    }
end

local byModule = {
    bestiary = LinkRows.Creature,
    compendium = LinkRows.Item,
    recipes = LinkRows.Recipe,
    quests = LinkRows.Quest,
    fishing = LinkRows.Fishing,
    gathering = LinkRows.Gathering,
    encounters = LinkRows.Encounter,
    instances = LinkRows.Instance,
}

-- The record a note is linked to, or nil for an unknown link.
function LinkRows.ForLink(link)
    local moduleID, target = Services.Notes.ParseLink(link)
    local build = moduleID and byModule[moduleID]
    return build and target and build(target) or nil
end

function LinkRows.Notes(moduleID, target)
    local rows = {}
    local noteIDs = Services.Notes.ForRecord(moduleID, target)
    for index = 1, #noteIDs do
        rows[index] = LinkRows.Note(noteIDs[index])
    end

    return rows
end

function LinkRows.Quests(questIDs)
    local rows = {}
    for index = 1, #questIDs do
        rows[index] = LinkRows.Quest(questIDs[index])
    end

    return rows
end

-- Rows for { mapID, x, y, label } spots, sorted by zone. A click shows all of
-- them on the map and highlights the clicked one. With `byLabel` the rows name
-- the label of the spot instead of its zone, and a click shows only the spots
-- with the same label.
function LinkRows.Locations(spots, byLabel)
    local labelSpots = {}
    if byLabel then
        for index = 1, #spots do
            local label = spots[index].label
            local list = labelSpots[label] or {}
            list[#list + 1] = spots[index]
            labelSpots[label] = list
        end
    end

    local rows = {}
    for index = 1, #spots do
        local spot = spots[index]
        rows[index] = {
            key = "spot:" .. index,
            spot = spot,
            spots = byLabel and labelSpots[spot.label] or spots,
            text = byLabel and spot.label or ns.Compat.MapName(spot.mapID) or L["No zone"],
            icon = Constants.icons.location,
            mapSpot = spot,
            value = Services.Locations.Format(spot),
            note = L["Click: show on map"] .. "\n" .. L["Right-click: set waypoint"],
            noteColor = { 0.6, 0.6, 0.6 },
        }
    end

    table.sort(rows, function(left, right)
        if left.text ~= right.text then
            return left.text < right.text
        end

        return left.value < right.value
    end)

    return rows
end

-- Appends a group unless it is empty. `title` contains a %d for the count,
-- which defaults to the number of rows.
function LinkRows.AddGroup(groups, key, title, rows, count)
    count = count or #rows
    if count > 0 then
        groups[#groups + 1] = { key = key, title = title:format(count), rows = rows }
    end
end
