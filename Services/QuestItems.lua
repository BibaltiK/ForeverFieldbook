local _, ns = ...

-- Marks what an item has to do with quests. Quest items are known from their
-- item class. Ordinary items are marked when a quest asks for them, and items
-- that start a quest when the loot window says so. Compendium entry keys:
-- u = quests that need the item as "questID:count,...", b = quest it starts,
-- w = 1 when the loot window flagged it without naming a quest.
local QuestItems = ns.Services.QuestItems
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec
local Compat = ns.Compat

local SCAN_DELAY = 1

local function isQuestClass(itemID)
    return Compat.ItemClass(itemID) == Enum.ItemClass.Questitem
end

-- Returns "item" for quest items, "starts" for items that start a quest,
-- "needed" for ordinary items a quest asks for, or nil.
function QuestItems.Kind(itemID)
    if isQuestClass(itemID) then
        return "item"
    end

    local entry = Items.Get(itemID)
    if not entry then
        return nil
    elseif entry.b then
        return "starts"
    elseif entry.u or entry.w then
        return "needed"
    end

    return nil
end

-- Quests that need the item, as { questID, count } sorted by quest id.
function QuestItems.NeededBy(itemID)
    local rows = {}
    local entry = Items.Get(itemID)
    for questID, count in pairs(LootCodec.Decode(entry and entry.u)) do
        rows[#rows + 1] = { questID = questID, count = count }
    end

    table.sort(rows, function(left, right)
        return left.questID < right.questID
    end)

    return rows
end

local function setNeed(entry, questID, count)
    local needs = LootCodec.Decode(entry.u)
    if needs[questID] == count then
        return false
    end

    needs[questID] = count
    entry.u = LootCodec.Encode(needs)
    return true
end

-- Stores the quest flags of a loot slot. Returns true when an entry changed.
function QuestItems.MarkLoot(itemID, isQuestItem, questID, isActive)
    local startedQuest = questID and questID > 0 and not isActive and questID or nil
    local flagged = (isQuestItem or (questID and questID > 0)) and not startedQuest and not isQuestClass(itemID)
    if (not startedQuest and not flagged) or not ns.IsRecording("items") then
        return false
    end

    local changed = false
    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.items.items[itemID]
        if entry then
            if startedQuest and entry.b ~= startedQuest then
                entry.b = startedQuest
                changed = true
            elseif flagged and not entry.w then
                entry.w = 1
                changed = true
            end
        end
    end

    return changed
end

-- The hand-in window names the exact items a quest asks for.
function QuestItems.CaptureProgress()
    local questID = GetQuestID()
    if not ns.IsRecording("items") or not questID or Compat.IsSecret(questID) or questID == 0 then
        return
    end

    local changed = false
    for index = 1, GetNumQuestItems() do
        local required = ns.Services.Quests.ReadItem("required", index)
        if required then
            for _, scope in ipairs(ns.recordScopes) do
                local entry = scope.items.items[required.itemID]
                if entry and setNeed(entry, questID, required.count) then
                    changed = true
                end
            end
        end
    end

    if changed then
        ns.DataChanged()
    end
end

local function addNeeds(needs, questID)
    local objectives = C_QuestLog.GetQuestObjectives(questID)
    for _, objective in ipairs(objectives or {}) do
        local text = objective.text
        if objective.type == "item" and text and not Compat.IsSecret(text) then
            local name = ns.Services.Quests.ObjectiveName(text)
            if name then
                needs[name] = needs[name] or {}
                needs[name][questID] = objective.numRequired
            end
        end
    end
end

-- Item names asked for by the quest log, as needs[name][questID] = count.
local function collectNeeds()
    local needs = {}
    for index = 1, (C_QuestLog.GetNumQuestLogEntries()) do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader then
            addNeeds(needs, info.questID)
        end
    end

    return needs
end

-- Quest objectives carry no item id, so they are matched by name with the
-- compendium. This also marks items that were found before the quest.
function QuestItems.ScanLog()
    if not ns.IsRecording("items") then
        return
    end

    local needs = collectNeeds()
    if not next(needs) then
        return
    end

    local changed = false
    for _, scope in ipairs(ns.recordScopes) do
        for _, entry in pairs(scope.items.items) do
            local quests = entry.n and needs[entry.n]
            if quests then
                for questID, count in pairs(quests) do
                    changed = setNeed(entry, questID, count) or changed
                end
            end
        end
    end

    if changed then
        ns.DataChanged()
    end
end

local function scan()
    ns.Services.Quests.ScanLog()
    QuestItems.ScanLog()
end

function QuestItems.RequestScan()
    ns.Debounce("quest-items", SCAN_DELAY, scan)
end

ns.On("QUEST_PROGRESS", QuestItems, QuestItems.CaptureProgress)
ns.On("QUEST_LOG_UPDATE", QuestItems, QuestItems.RequestScan)
ns.OnDataCleared(QuestItems, QuestItems.RequestScan)
