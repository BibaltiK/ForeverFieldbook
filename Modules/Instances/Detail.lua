local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Util = ns.Util
local Instances = ns.Services.Instances
local Bestiary = ns.Services.Bestiary
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local LinkRows = ns.Widgets.LinkRows
local SpokenStories = ns.Services.SpokenStories

local InstancesDetail = {}
ns.Modules.InstancesDetail = InstancesDetail

local EMPTY = {}

local function money(copper)
    return C_CurrencyInfo.GetCoinTextureString(copper, 12)
end

-- Fights are short, so they are shown to the second.
local function fightTime(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function lockText(lock)
    local parts = { L["Locked until %s"]:format(Util.FormatTime(lock.resetAt, true)) }
    if lock.bosses and lock.killed then
        parts[#parts + 1] = L["%d/%d bosses"]:format(lock.killed, lock.bosses)
    end
    if lock.extended then
        parts[#parts + 1] = L["extended"]
    end

    return Util.JoinParts(lock.difficultyName, table.concat(parts, ", "))
end

local function instanceFacts(record, instanceID)
    local facts = { { L["Kind"], Instances.KindLabel(record.kind) } }
    if instanceID == Instances.CurrentID() then
        facts[#facts + 1] = { L["Status"], L["You are here"] }
    end
    facts[#facts + 1] = { L["Visits"], tostring(record.visits) }
    facts[#facts + 1] = { L["First visit"], ns.Widgets.RecordText(record.firstSeen, record.firstSeenBy) }
    facts[#facts + 1] = { L["Last visit"], ns.Widgets.RecordText(record.lastSeen, record.lastSeenBy) }
    if record.time > 0 then
        facts[#facts + 1] = { L["Time inside"], Util.FormatDuration(record.time) }
    end
    if record.levelMin then
        local range = record.levelMin == record.levelMax and tostring(record.levelMin)
            or ("%d-%d"):format(record.levelMin, record.levelMax)
        facts[#facts + 1] = { L["Your level"], range }
    end
    facts[#facts + 1] = { L["Deaths"], tostring(record.deaths) }
    if record.money > 0 then
        facts[#facts + 1] = { L["Looted money"], money(record.money) }
    end
    for _, lock in ipairs(Instances.Locks(instanceID)) do
        facts[#facts + 1] = { L["Lock"], lockText(lock) }
    end

    return facts
end

local function bossValue(boss)
    local parts = { L["%d |4kill:kills;"]:format(boss.kills) }
    if boss.wipes > 0 then
        parts[#parts + 1] = L["%d |4wipe:wipes;"]:format(boss.wipes)
    end
    if boss.best then
        parts[#parts + 1] = fightTime(boss.best)
    end

    return table.concat(parts, "  ·  ")
end

-- A right click reads the boss's story aloud with Spoken, or stops it.
local function speakBoss(entry)
    if SpokenStories.IsPlaying("boss", entry.encounterID) then
        SpokenStories.Stop("boss", entry.encounterID)
    else
        SpokenStories.Play("boss", { entry.encounterID })
    end
end

-- One row per boss fight. A fight with a known creature opens it in the bestiary.
local function bossRows(record)
    local rows = {}
    for _, fight in ipairs(Instances.Bosses(record)) do
        local boss = fight.boss
        local creatureID = Instances.BossCreature(boss)
        local row = creatureID and LinkRows.Creature(creatureID)
            or { key = "boss:" .. fight.encounterID, icon = Constants.icons.boss }
        row.key = "boss:" .. fight.encounterID
        row.text = Instances.BossTitle(boss, fight.encounterID)
        row.value = bossValue(boss)
        if boss.firstKill then
            row.note = L["First kill: %s"]:format(Util.FormatTime(boss.firstKill))
            row.noteColor = Theme.colors.muted
        end
        if SpokenStories.Can("boss", fight.encounterID) then
            row.encounterID = fight.encounterID
            row.onRightClick = speakBoss
            row.note = (row.note and row.note .. "\n" or "") .. L["Right-click: read the story aloud"]
            row.noteColor = Theme.colors.muted
        end
        rows[#rows + 1] = row
    end

    return rows
end

-- Items of `loot` with their count. An item can show under several bosses, so
-- `prefix` keeps the keys of the rows apart.
local function lootRows(loot, prefix)
    local rows = {}
    for itemID, count in pairs(loot) do
        if count > 0 then
            local row = LinkRows.Item(itemID, "x" .. count)
            row.key = prefix .. ":" .. itemID
            row.count = count
            rows[#rows + 1] = row
        end
    end

    table.sort(rows, function(left, right)
        if left.count ~= right.count then
            return left.count > right.count
        end

        return left.text < right.text
    end)

    return rows
end

-- Appends the items of `seen` that were never received after the loot.
local function appendSeen(rows, seen, received, prefix)
    local seenRows = {}
    for itemID in pairs(seen) do
        if not received[itemID] then
            -- The name keeps the colour of its quality; the grey icon marks it.
            local row = LinkRows.Item(itemID, L["seen only"])
            row.key = prefix .. ":seen:" .. itemID
            row.fadedIcon = true
            seenRows[#seenRows + 1] = row
        end
    end

    table.sort(seenRows, function(left, right)
        return left.text < right.text
    end)
    for index = 1, #seenRows do
        rows[#rows + 1] = seenRows[index]
    end

    return rows
end

-- One group of loot per boss in the order of the boss fights, then the rest.
-- Items that dropped but went to others or stayed in the corpse show as seen.
local function addLootGroups(groups, record)
    local received = LootCodec.Decode(record.loot)
    local rest = LootCodec.Decode(record.loot)
    local restSeen = LootCodec.Decode(record.seen)
    for _, fight in ipairs(Instances.Bosses(record)) do
        local loot = LootCodec.Decode(fight.boss.loot)
        local seen = LootCodec.Decode(fight.boss.seen)
        for itemID, count in pairs(loot) do
            rest[itemID] = (rest[itemID] or 0) - count
        end
        for itemID in pairs(seen) do
            restSeen[itemID] = nil
        end
        local prefix = "bossloot:" .. fight.encounterID
        local rows = appendSeen(lootRows(loot, prefix), seen, received, prefix)
        local name = Instances.BossTitle(fight.boss, fight.encounterID)
        -- The title is a format string for the count, so a % in the name is escaped.
        local title = L["Loot of %s"]:format((name:gsub("%%", "%%%%"))) .. ": %d"
        LinkRows.AddGroup(groups, "loot:" .. fight.encounterID, title, rows)
    end

    local rows = appendSeen(lootRows(rest, "loot"), restSeen, received, "loot")
    LinkRows.AddGroup(groups, "loot", L["Other loot: %d"], rows)
end

local function runNote(run)
    local parts = { L["%d |4boss:bosses;"]:format(run.kills), L["%d |4death:deaths;"]:format(run.deaths) }
    if run.money > 0 then
        parts[#parts + 1] = money(run.money)
    end
    local items = 0
    for _, count in pairs(LootCodec.Decode(run.loot)) do
        items = items + count
    end
    if items > 0 then
        parts[#parts + 1] = L["%d |4item:items;"]:format(items)
    end

    return table.concat(parts, "  ·  ")
end

-- The runs, newest first. The run in progress has no end yet.
local function runRows(record)
    local rows = {}
    for index = #record.runs, 1, -1 do
        local run = record.runs[index]
        rows[#rows + 1] = {
            key = "run:" .. run.start,
            text = Util.JoinParts(Util.FormatTime(run.start), run.difficultyName),
            icon = Constants.icons.chronicle,
            value = run.finish and Util.FormatDuration(run.finish - run.start) or L["in progress"],
            note = runNote(run),
            noteColor = Theme.colors.muted,
        }
    end

    return rows
end

-- Creatures of the bestiary seen on the maps of the instance, bosses excluded.
local function creatureRows(record, bosses)
    local rows = {}
    for creatureID, entry in pairs(Bestiary.All("mob")) do
        if not bosses[creatureID] then
            for mapID in pairs(entry.maps or EMPTY) do
                if record.maps[mapID] then
                    rows[#rows + 1] =
                        LinkRows.Creature(creatureID, entry.kills and entry.kills > 0 and "x" .. entry.kills)
                    break
                end
            end
        end
    end

    table.sort(rows, function(left, right)
        return left.text < right.text
    end)

    return rows
end

local function questRows(record)
    local questIDs = {}
    for questID, quest in pairs(ns.charDB and ns.charDB.quests or EMPTY) do
        if quest.m and record.maps[quest.m] then
            questIDs[#questIDs + 1] = questID
        end
    end

    table.sort(questIDs)
    return LinkRows.Quests(questIDs)
end

local function bookRows(record)
    local rows = {}
    for key, book in pairs(ns.charDB and ns.charDB.books or EMPTY) do
        if record.name and book.instances and book.instances[record.name] then
            rows[#rows + 1] = LinkRows.Book(key)
        end
    end

    table.sort(rows, function(left, right)
        return left.text < right.text
    end)

    return rows
end

local function bossCreatures(record)
    local set = {}
    for _, boss in pairs(record.bosses) do
        for creatureID in pairs(boss.creatures or EMPTY) do
            set[creatureID] = true
        end
        local creatureID = Instances.BossCreature(boss)
        if creatureID then
            set[creatureID] = true
        end
    end

    return set
end

function InstancesDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", 16, -16)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")
    Theme.AddTitleBar(panel, name, 16)

    local facts = ns.Widgets.CreateFactList(panel, 140)
    facts.frame:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -10)
    facts.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local links = ns.Widgets.CreateLinkList(panel, function()
        object:SetInstance(object.instanceID)
    end)
    links.scroll:SetPoint("TOPLEFT", facts.frame, "BOTTOMLEFT", 0, -10)
    links.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "instances")

    local speak = ns.Widgets.CreateSpeakButton(panel)
    speak:SetPoint("BOTTOMLEFT", 16, 16)

    function object:SetInstance(instanceID)
        local record = instanceID and Instances.Get(instanceID)
        local changed = self.instanceID ~= instanceID
        self.instanceID = record and instanceID or nil
        if not record then
            name:SetText(L["No selection"])
            name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
            facts:SetFacts({})
            links:SetData({})
            links.scroll:Hide()
            buttons:SetRecord(nil)
            speak:SetStory("instance", nil)
            return
        end

        local title = Instances.Title(record, instanceID)
        name:SetText(title)
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        facts:SetFacts(instanceFacts(record, instanceID))

        local spots = {}
        Locations.Append(spots, record, title, "instance")
        buttons:SetRecord(instanceID, title, spots)
        speak:SetStory("instance", instanceID)

        local groups = {}
        LinkRows.AddGroup(groups, "bosses", L["Bosses: %d"], bossRows(record))
        addLootGroups(groups, record)
        LinkRows.AddGroup(groups, "runs", L["Runs: %d"], runRows(record))
        LinkRows.AddGroup(groups, "creatures", L["Creatures: %d"], creatureRows(record, bossCreatures(record)))
        LinkRows.AddGroup(groups, "quests", L["Quests: %d"], questRows(record))
        LinkRows.AddGroup(groups, "books", L["Documents: %d"], bookRows(record))
        LinkRows.AddGroup(groups, "locations", L["Entrances: %d"], LinkRows.Locations(spots))
        LinkRows.AddGroup(groups, "notes", L["Notes: %d"], LinkRows.Notes("instances", instanceID))

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "instancesdetail:")
        links.scroll:SetShown(#data > 0)
        links:SetData(data)
        if changed then
            links:ScrollToTop()
        end
    end

    object.panel = panel
    object.facts = facts
    object.links = links
    object.buttons = buttons
    object.speak = speak
    object:SetInstance(nil)

    return object
end
