local _, ns = ...

-- The chronicle tells day by day what happened. Most of its events come from
-- the dates the other records already keep, such as the first sighting of a
-- creature or the turn-in of a quest, so it also covers the time before it
-- existed. Events without a record of their own (level ups, deaths, discovered
-- areas, flight paths, the hearthstone and rare creatures) are stored in
-- `chronicle` of the bundle as { t, k kind, n name, id, s spot, by }.
local Chronicle = ns.Services.Chronicle
local Compat = ns.Compat
local Locations = ns.Services.Locations
local Bestiary = ns.Services.Bestiary
local L = ns.L

local MAX_EVENTS = 2000
Chronicle.MAX_EVENTS = MAX_EVENTS
local DEATH_DELAY = 1.6
local FLIGHT_DELAY = 0.5
local EMPTY = {}

-- Filter groups in menu order and the kinds that belong to them.
Chronicle.groups = {
    "level",
    "death",
    "travel",
    "creature",
    "rare",
    "quest",
    "item",
    "recipe",
    "book",
    "place",
    "encounter",
    "instance",
    "note",
}

local GROUP_LABELS = {
    level = "Levels",
    death = "Deaths",
    travel = "Travels",
    creature = "Creatures",
    rare = "Rare creatures",
    quest = "Quests",
    item = "Items",
    recipe = "Recipes",
    book = "Documents",
    place = "Fishing and gathering places",
    encounter = "Encounters",
    instance = "Instances",
    note = "Notes",
}

-- kind -> group, format of the text, icon and the tab that opens its record.
local KINDS = {
    level = { group = "level", text = "Reached level %s", icon = ns.Constants.icons.level },
    death = { group = "death", text = "Died", icon = ns.Constants.icons.death, moduleID = "bestiary" },
    discovery = { group = "travel", text = "Discovered %s", icon = ns.Constants.icons.discovery },
    flight = { group = "travel", text = "New flight path: %s", icon = ns.Constants.icons.flight },
    bind = { group = "travel", text = "Hearthstone bound to %s", icon = ns.Constants.icons.hearthstone },
    creature = {
        group = "creature",
        text = "New creature: %s",
        icon = ns.Constants.icons.bestiary,
        moduleID = "bestiary",
    },
    rare = {
        group = "rare",
        text = "Rare creature spotted: %s",
        icon = ns.Constants.icons.bestiary,
        moduleID = "bestiary",
    },
    quest_accepted = {
        group = "quest",
        text = "Quest accepted: %s",
        icon = ns.Constants.icons.quest,
        moduleID = "quests",
    },
    quest_done = { group = "quest", text = "Quest completed: %s", icon = ns.Constants.icons.quest, moduleID = "quests" },
    item = { group = "item", text = "New item: %s", icon = ns.Constants.icons.item, moduleID = "compendium" },
    recipe = { group = "recipe", text = "New recipe: %s", icon = ns.Constants.icons.recipe, moduleID = "recipes" },
    book = { group = "book", text = "Read: %s", icon = ns.Constants.icons.books, moduleID = "books" },
    fishing = {
        group = "place",
        text = "New fishing place: %s",
        icon = ns.Constants.icons.fishing,
        moduleID = "fishing",
    },
    gathering = {
        group = "place",
        text = "New gathering place: %s",
        icon = ns.Constants.icons.gathering,
        moduleID = "gathering",
    },
    encounter = { group = "encounter", text = "Met %s", icon = ns.Constants.icons.encounter, moduleID = "encounters" },
    instance = {
        group = "instance",
        text = "First visit: %s",
        icon = ns.Constants.icons.instance,
        moduleID = "instances",
    },
    boss = { group = "instance", text = "Boss defeated: %s", icon = ns.Constants.icons.boss, moduleID = "instances" },
    note = { group = "note", text = "Note written: %s", icon = ns.Constants.icons.notes, moduleID = "notes" },
}

function Chronicle.GroupTitle(group)
    return L[GROUP_LABELS[group]]
end

-- Events of unknown kinds never get this far; they are skipped when collected.
local function kindOf(event)
    return assert(KINDS[event.kind], event.kind)
end

function Chronicle.Group(event)
    return kindOf(event).group
end

-- Writings show a book or a scroll, as in the library.
function Chronicle.Icon(event)
    local entry = event.kind == "book" and ns.Services.Books.Get(event.target)
    if entry then
        return ns.Services.Books.Icon(entry)
    end

    return kindOf(event).icon
end

function Chronicle.ModuleID(event)
    return kindOf(event).moduleID
end

-- The line that describes an event.
local function textOf(event)
    if event.kind == "death" then
        return event.name and L["Killed by %s"]:format(event.name) or L["Died"]
    end

    return L[kindOf(event).text]:format(event.name or "?")
end

-- The text of an event; it is kept with the event, because lists sort and
-- search by it.
function Chronicle.Text(event)
    local text = event.text
    if not text then
        text = textOf(event)
        event.text = text
    end

    return text
end

-- Stores an event in every scope at the player's position.
function Chronicle.Add(kind, fields)
    if not ns.IsRecording() or not KINDS[kind] then
        return
    end

    local now = time()
    local who = Compat.PlayerFullName()
    local spot = Locations.Here()
    for _, scope in ipairs(ns.recordScopes) do
        local list = scope.bundle.chronicle
        list[#list + 1] = {
            t = now,
            k = kind,
            n = fields.n,
            id = fields.id,
            s = spot and Locations.Encode(spot),
            by = who,
        }
        while #list > MAX_EVENTS do
            table.remove(list, 1)
        end
    end

    ns.Debug(L["Chronicle"], kind, ns.ChatColors.chronicle)
    ns.DataChanged()
end

local function push(out, at, kind, name, target, by, spot)
    if at then
        out[#out + 1] = { time = at, kind = kind, name = name, target = target, by = by, spot = spot }
    end
end

local function creatureName(creatureID, fallback)
    local record = creatureID and Bestiary.Find(creatureID)
    return record and record.name or fallback
end

local function addStored(out)
    for _, stored in ipairs(ns.charDB and ns.charDB.chronicle or EMPTY) do
        if KINDS[stored.k] then
            local name, target = stored.n, nil
            if stored.k == "death" or stored.k == "rare" then
                name = creatureName(stored.id, stored.n)
                target = stored.id and Bestiary.Find(stored.id) and stored.id
            end
            local spot = stored.s and Locations.Decode(stored.s)[1]
            push(out, stored.t, stored.k, name and tostring(name), target, stored.by, spot)
        end
    end
end

local function addCreatures(out)
    for _, kind in ipairs({ "mob", "npc" }) do
        for creatureID, entry in pairs(Bestiary.All(kind)) do
            push(out, entry.firstSeen, "creature", entry.name, creatureID, entry.firstSeenBy)
        end
    end
end

local function addQuests(out)
    for questID, quest in pairs(ns.charDB and ns.charDB.quests or EMPTY) do
        push(out, quest.t, "quest_accepted", quest.n, questID)
        push(out, quest.d, "quest_done", quest.n, questID)
    end
end

local function addRecords(out)
    local Services = ns.Services
    for itemID, item in pairs(ns.itemsDB and ns.itemsDB.items or EMPTY) do
        push(out, item.s, "item", item.n or Services.Items.Name(itemID), itemID, item.sb)
    end
    for recipeID, recipe in pairs(ns.recipesDB and ns.recipesDB.recipes or EMPTY) do
        push(out, Services.Recipes.AddedAt(recipe, recipeID), "recipe", recipe.n, recipeID)
    end
    for key, book in pairs(ns.charDB and ns.charDB.books or EMPTY) do
        push(out, book.firstRead, "book", Services.Books.Title(book), key, book.firstReadBy)
    end
    for key, place in pairs(ns.charDB and ns.charDB.fishing or EMPTY) do
        push(out, place.firstSeen, "fishing", Services.Fishing.Title(place), key, place.firstSeenBy)
    end
    for key, place in pairs(ns.charDB and ns.charDB.gathering or EMPTY) do
        push(out, place.firstSeen, "gathering", Services.Gathering.Title(place), key, place.firstSeenBy)
    end
    for guid, entry in pairs(ns.charDB and ns.charDB.encounters or EMPTY) do
        push(out, entry.firstSeen, "encounter", entry.name, guid)
    end
    for instanceID, record in pairs(ns.charDB and ns.charDB.instances or EMPTY) do
        push(
            out,
            record.firstSeen,
            "instance",
            Services.Instances.Title(record, instanceID),
            instanceID,
            record.firstSeenBy
        )
        for _, boss in pairs(record.bosses) do
            push(out, boss.firstKill, "boss", boss.name, instanceID)
        end
    end
    for noteID, note in pairs(ns.charDB and ns.charDB.notes or EMPTY) do
        local title = ns.Util.Trim(note.title)
        push(out, note.created, "note", title ~= "" and title or L["Untitled"], noteID)
    end
end

-- Every event of the active data mode as { time, kind, name, target, by, spot }.
-- Collecting reads every record, so the events are kept until the records
-- change. Callers must not change the list.
local collected

ns.OnDataChanged(Chronicle, function()
    collected = nil
end)

function Chronicle.Collect()
    if collected then
        return collected
    end

    collected = {}
    addStored(collected)
    addCreatures(collected)
    addQuests(collected)
    addRecords(collected)
    -- Sorted once here, so the days keep their events in order.
    table.sort(collected, function(left, right)
        if left.time ~= right.time then
            return left.time < right.time
        end

        return Chronicle.Text(left) < Chronicle.Text(right)
    end)
    return collected
end

-- The key of the day of a timestamp, such as "2026-12-15".
function Chronicle.DayKey(timestamp)
    return date("%Y-%m-%d", timestamp)
end

-- Groups events by day as { key, time, events }, newest day first and the
-- events of a day in the order they happened. `events` keep the order of
-- Chronicle.Collect.
function Chronicle.Days(events)
    local byKey, days = {}, {}
    for index = 1, #events do
        local event = events[index]
        local key = event.day
        if not key then
            key = Chronicle.DayKey(event.time)
            event.day = key
        end
        local day = byKey[key]
        if not day then
            day = { key = key, time = event.time, events = {} }
            byKey[key] = day
            days[#days + 1] = day
        end
        day.events[#day.events + 1] = event
    end

    table.sort(days, function(left, right)
        return left.key > right.key
    end)

    return days
end

-- Turns a format string of the client such as "Discovered: %s" into a pattern
-- that captures its text.
local function formatPattern(format)
    if type(format) ~= "string" then
        return nil
    end

    -- Placeholders such as %s or %1$s are swapped for markers before escaping.
    local pattern = format:gsub("%%%%", "\003"):gsub("%%%d*%$?s", "\001"):gsub("%%%d*%$?d", "\002")
    pattern = pattern:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    pattern = pattern:gsub("\001", "(.+)"):gsub("\002", "%%d+"):gsub("\003", "%%%%")
    return "^" .. pattern .. "$"
end

local discoveryPatterns = {
    formatPattern(_G.ERR_ZONE_EXPLORED),
    formatPattern(_G.ERR_ZONE_EXPLORED_XP),
}

local function discoveredArea(message)
    for _, pattern in ipairs(discoveryPatterns) do
        local area = message:match(pattern)
        if area then
            return area
        end
    end

    return nil
end

local function addFlightPath()
    local name = Compat.CurrentTaxiNode()
    if not name then
        local subzone = Compat.SubZone()
        local mapID = Compat.CurrentMapID()
        name = subzone ~= "" and subzone or (mapID and Compat.MapName(mapID))
    end
    Chronicle.Add("flight", { n = name })
end

ns.On("UI_INFO_MESSAGE", Chronicle, function(_, _, message)
    if type(message) ~= "string" or Compat.IsSecret(message) then
        return
    end

    if message == _G.ERR_NEWTAXIPATH then
        -- The flight map opens right after the message and names the flight point.
        ns.Debounce("chronicle-flight", FLIGHT_DELAY, addFlightPath)
        return
    end

    local area = discoveredArea(message)
    if area then
        Chronicle.Add("discovery", { n = area })
    end
end)

ns.On("PLAYER_LEVEL_UP", Chronicle, function(_, level)
    if type(level) == "number" and not Compat.IsSecret(level) then
        Chronicle.Add("level", { n = level })
    end
end)

-- The client fills the death recap shortly after the death.
ns.On("PLAYER_DEAD", Chronicle, function()
    ns.Debounce("chronicle-death", DEATH_DELAY, function()
        Chronicle.Add("death", { id = Compat.DeathRecapKiller() })
    end)
end)

ns.On("HEARTHSTONE_BOUND", Chronicle, function()
    Chronicle.Add("bind", { n = Compat.BindLocation() })
end)
