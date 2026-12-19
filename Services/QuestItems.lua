local _, ns = ...

-- Marks what an item has to do with quests. Quest items are known from their
-- item class. Ordinary items are marked when a quest asks for them, and items
-- that start a quest when the loot window or the quest window opened from the
-- item says so. Compendium entry keys:
-- u = quests that need the item as "questID:count,...", b = quest it starts,
-- w = 1 when the loot window flagged it without naming a quest. Items a quest
-- hands over on accepting, such as a letter to deliver, are kept in the quest
-- record as p = "itemID:count,...".
local QuestItems = ns.Services.QuestItems
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec
local Compat = ns.Compat

local SCAN_DELAY = 1
-- Seconds after accepting until the handed over items are in the bags.
local HANDOVER_DELAY = 1

-- The quest in the offer window and the bag counts from that moment.
local offer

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

-- An offer window opened from an item names the quest the item starts.
local function markStarter(itemID, questID)
    if not itemID or Compat.IsSecret(itemID) or itemID <= 0 or not ns.IsRecording("items") then
        return
    end

    local changed = false
    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.items.items[itemID]
        if entry and entry.b ~= questID then
            entry.b = questID
            changed = true
        end
    end

    if changed then
        ns.DataChanged()
    end
end

-- The offer window counts the bags, so the items that come with accepting the
-- quest can be told apart afterwards.
function QuestItems.Offered(startItemID)
    offer = nil
    local questID = GetQuestID()
    if not questID or Compat.IsSecret(questID) or questID == 0 then
        return
    end

    markStarter(startItemID, questID)
    if ns.IsRecording("quests") then
        offer = { questID = questID, counts = Compat.BagCounts({}) }
    end
end

local function recordHandover(questID, before)
    local handed = {}
    for itemID, count in pairs(Compat.BagCounts({})) do
        local gained = count - (before[itemID] or 0)
        if gained > 0 then
            handed[itemID] = gained
        end
    end

    if next(handed) and ns.Services.Quests.Learn(questID, { p = LootCodec.Encode(handed) }) then
        ns.DataChanged()
    end
end

-- A quest accepted without an offer window, such as one accepted automatically,
-- compares with the bags at accepting; the items arrive after the event.
function QuestItems.Accepted(questID)
    local accepted = offer
    offer = nil
    if not ns.IsRecording("quests") then
        return
    end

    local before = accepted and accepted.questID == questID and accepted.counts or Compat.BagCounts({})
    C_Timer.After(HANDOVER_DELAY, function()
        recordHandover(questID, before)
    end)
end

ns.On("QUEST_DETAIL", QuestItems, function(_, startItemID)
    QuestItems.Offered(startItemID)
end)
ns.On("QUEST_ACCEPTED", QuestItems, function(_, questID)
    QuestItems.Accepted(questID)
end)
ns.On("QUEST_PROGRESS", QuestItems, QuestItems.CaptureProgress)
ns.On("QUEST_LOG_UPDATE", QuestItems, QuestItems.RequestScan)
ns.OnDataCleared(QuestItems, QuestItems.RequestScan)
