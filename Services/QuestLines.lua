local _, ns = ...

-- How quests follow each other. The client's quest lines name a line and its
-- order; they are stored for the account in
-- ForeverFieldbookSharedDB.questLines[lineID] = { n name, q quest ids in order,
-- c campaign }, and the quest keeps `ql`, its line. Ids of the line that were
-- never recorded only sort; they are not shown.
--
-- Where the client knows no line, a quest gets `pv`, the quest before it, when
-- it is accepted at most CHAIN_WINDOW seconds after the previous quest was
-- handed in to its quest giver, when it starts from an item that quest gave as
-- a reward, or when that quest handed over an item it needs or starts from.
--
-- Quests completed before they were recorded are added once, with their title
-- and line but without a date (`h` marks them), see ImportCompleted. Account
-- quests are left out: they are completed for every character of the account;
-- so are hidden markers, quests without a title or titled "Tracking Quest".
--
-- When the client names no line, the shipped quest lines of StoryData are used
-- (without a name), and QuestieDB names the quest before one without `pv`.
local QuestLines = ns.Services.QuestLines
local Compat = ns.Compat
local LootCodec = ns.Services.LootCodec
local StoryData = ns.Services.StoryData

local CHAIN_WINDOW = 120
local IMPORT_DELAY = 15
local IMPORT_BATCH = 20
local IMPORT_INTERVAL = 1
local COMBAT_RETRY = 10
local IMPORT_DEBOUNCE = 2
-- Retail names some hidden markers so, untranslated in every language.
local MARKER_TITLE = "Tracking Quest"

QuestLines.CHAIN_WINDOW = CHAIN_WINDOW
QuestLines.IMPORT_DELAY = IMPORT_DELAY

-- Quests whose line was asked this session; a quest without a line is not
-- asked again on every scan of the log.
local asked = {}
local lastTurnIn
local queue
local waiting = {}

local function catalog()
    return ns.sharedDB and ns.sharedDB.questLines
end

local function indexOf(list, value)
    for index = 1, #list do
        if list[index] == value then
            return index
        end
    end

    return nil
end

function QuestLines.Get(lineID)
    local lines = catalog()
    return lines and lineID and lines[lineID] or nil
end

function QuestLines.Name(lineID)
    local line = QuestLines.Get(lineID)
    return line and line.n or nil
end

-- Records the line of `questID` in the catalog and on the quest. Returns true
-- when something changed.
function QuestLines.Learn(questID)
    local lines = catalog()
    if not lines or not ns.IsRecording("quests") or asked[questID] then
        return false
    end

    asked[questID] = true
    local lineID, name, campaign = Compat.QuestLine(questID)
    local shippedOrder
    if not lineID then
        lineID, shippedOrder = StoryData.QuestLine(questID)
        if not lineID then
            return false
        end
    end

    local changed = false
    local line = lines[lineID]
    if not line then
        line = {}
        lines[lineID] = line
        changed = true
    end
    if name and line.n ~= name then
        line.n = name
        changed = true
    end
    if line.c ~= campaign then
        line.c = campaign
        changed = true
    end
    if not (line.q and indexOf(line.q, questID)) then
        local order = Compat.QuestLineQuests(lineID)
        if not order and shippedOrder then
            order = {}
            for index, otherID in ipairs(shippedOrder) do
                order[index] = otherID
            end
        end
        if order then
            line.q = order
            changed = true
        end
    end

    for _, scope in ipairs(ns.recordScopes) do
        local quest = scope.bundle.quests[questID]
        if quest and quest.ql ~= lineID then
            quest.ql = lineID
            changed = true
        end
    end

    return changed
end

-- The recorded quests of the active mode before and after `questID`: from its
-- quest line, otherwise from the chain.
function QuestLines.Neighbours(questID)
    local quests = ns.charDB and ns.charDB.quests
    local quest = quests and quests[questID]
    if not quest then
        return nil, nil
    end

    local before, after
    local line = QuestLines.Get(quest.ql)
    local index = line and line.q and indexOf(line.q, questID)
    if index then
        for other = index - 1, 1, -1 do
            if quests[line.q[other]] then
                before = line.q[other]
                break
            end
        end
        for other = index + 1, #line.q do
            if quests[line.q[other]] then
                after = line.q[other]
                break
            end
        end
    end

    if not before and quest.pv and quests[quest.pv] then
        before = quest.pv
    end
    if not before then
        before = StoryData.Previous(questID, quests)
    end
    if not after then
        for otherID, other in pairs(quests) do
            local previous = other.pv or StoryData.Previous(otherID, quests)
            if previous == questID and (not after or otherID < after) then
                after = otherID
            end
        end
    end

    return before, after
end

local function gaveItem(quest, itemID)
    return (LootCodec.Decode(quest.items)[itemID] or 0) > 0
end

local function handedOver(quest, itemID)
    return (LootCodec.Decode(quest.p)[itemID] or 0) > 0
end

-- The quest of `quests` that came right before `quest`, or nil.
local function previousOf(questID, quest, quests)
    if lastTurnIn and lastTurnIn.questID ~= questID and time() - lastTurnIn.at <= CHAIN_WINDOW then
        local before = quests[lastTurnIn.questID]
        if before and before.e and before.e == quest.g then
            return lastTurnIn.questID
        end
    end

    local needed = {}
    if quest.i then
        needed[#needed + 1] = quest.i
    end
    for _, need in ipairs(ns.Services.Items.NeededFor(questID)) do
        needed[#needed + 1] = need.itemID
    end
    if #needed == 0 then
        return nil
    end

    local found
    for otherID, other in pairs(quests) do
        if otherID ~= questID and (not found or otherID < found) then
            for _, itemID in ipairs(needed) do
                if (itemID == quest.i and gaveItem(other, itemID)) or handedOver(other, itemID) then
                    found = otherID
                    break
                end
            end
        end
    end

    return found
end

-- Links an accepted quest to the one before it. Returns true when it did.
function QuestLines.LinkAccepted(questID)
    local own = ns.characterDB and ns.characterDB.quests
    local quest = own and own[questID]
    if not quest or quest.pv or not ns.IsRecording("quests") then
        return false
    end

    local previous = previousOf(questID, quest, own)
    if not previous then
        return false
    end

    for _, scope in ipairs(ns.recordScopes) do
        local record = scope.bundle.quests[questID]
        if record and not record.pv then
            record.pv = previous
        end
    end

    return true
end

ns.On("QUEST_TURNED_IN", QuestLines, function(_, questID)
    lastTurnIn = { questID = questID, at = time() }
end)

ns.On("QUEST_ACCEPTED", QuestLines, function(_, questID)
    local linked = QuestLines.LinkAccepted(questID)
    if QuestLines.Learn(questID) or linked then
        ns.DataChanged()
    end
end)

ns.On("QUEST_DETAIL", QuestLines, function()
    local questID = ns.Services.Quests.OpenQuestID()
    if questID and QuestLines.Learn(questID) then
        ns.DataChanged()
    end
end)

-- Completed quests without a record ----------------------------------------

local function storeCompleted(questID, title)
    if not ns.IsRecording("quests") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local quests = scope.bundle.quests
        if not quests[questID] then
            quests[questID] = { turnins = 0, n = title, h = true }
        end
    end
    QuestLines.Learn(questID)
    ns.Debounce("questLinesImport", IMPORT_DEBOUNCE, ns.DataChanged)
end

-- Quests without a title, or titled MARKER_TITLE, are the client's hidden
-- markers. They are remembered, so they are not asked for again at the next login.
local function markUntitled(questID)
    ns.characterDB.meta.questsUntitled[questID] = true
end

local function step()
    if not queue then
        return
    end
    if not ns.IsRecording("quests") then
        queue = nil
        return
    end
    if InCombatLockdown() then
        C_Timer.After(COMBAT_RETRY, step)
        return
    end

    for _ = 1, IMPORT_BATCH do
        local questID = table.remove(queue)
        if not questID then
            break
        end

        local title = Compat.QuestTitle(questID, true)
        if title == MARKER_TITLE then
            markUntitled(questID)
        elseif title then
            storeCompleted(questID, title)
        else
            waiting[questID] = true
        end
    end

    if #queue > 0 then
        C_Timer.After(IMPORT_INTERVAL, step)
    else
        queue = nil
    end
end

-- Account quests and hidden markers were added as completed by earlier
-- versions; their records that were never seen by the character are dropped
-- again. A dropped marker is marked untitled by the next import.
local function isStrayImport(questID, quest)
    if not quest.h or quest.s or quest.t or quest.d then
        return false
    end

    return quest.n == MARKER_TITLE or Compat.IsAccountQuest(questID)
end

local function dropStrayImports()
    local dropped = false
    for _, scope in ipairs(ns.recordScopes) do
        local quests = scope.bundle.quests
        for questID, quest in pairs(quests) do
            if isStrayImport(questID, quest) then
                quests[questID] = nil
                dropped = true
            end
        end
    end
    if dropped then
        ns.DataChanged()
    end
end

-- Adds the completed quests of the character that have no record yet, a batch
-- every second and never in combat.
function QuestLines.ImportCompleted()
    if queue or not ns.characterDB or not ns.IsRecording("quests") then
        return
    end

    dropStrayImports()

    local known = ns.characterDB.quests
    local untitled = ns.characterDB.meta.questsUntitled
    local list = {}
    for _, questID in ipairs(Compat.CompletedQuestIDs()) do
        if type(questID) == "number" and not known[questID] and not untitled[questID] then
            list[#list + 1] = questID
        end
    end

    if #list > 0 then
        queue = list
        step()
    end
end

ns.On("QUEST_DATA_LOAD_RESULT", QuestLines, function(_, questID, success)
    if not waiting[questID] then
        return
    end

    waiting[questID] = nil
    local title = success and Compat.QuestTitle(questID)
    if title and title ~= MARKER_TITLE then
        storeCompleted(questID, title)
    else
        markUntitled(questID)
    end
end)

ns.On("PLAYER_LOGIN", QuestLines, function()
    C_Timer.After(IMPORT_DELAY, QuestLines.ImportCompleted)
end)
