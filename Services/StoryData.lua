local addonName, ns = ...

-- Story data the Fieldbook does not record itself:
-- - storylines of the Warcraft Wiki, shipped in Data/Storylines.lua (from
--   LoreForever, CC BY-SA 4.0): main quests in story order and side quests;
-- - quest lines of the client table QuestLineXQuest, shipped in
--   Data/QuestLines.lua when it was generated;
-- - the quests before a quest, and the name and objective of a quest, read
--   from QuestieDB while the game runs, when that addon is loaded. Nothing of
--   QuestieDB is copied or stored.
-- Only quests the player recorded are ever shown; these data only bundle and
-- order them.
local StoryData = ns.Services.StoryData

-- The QuestieDB contract this file was written against.
local QUESTIE_CONTRACT = 6

local EMPTY = {}

-- questID -> storylineID and position; position 0 marks a side quest.
local storylineOf, positionOf
-- questID -> quest line and position in it.
local lineOf, orderOf
-- QuestieDB, false when it is not loaded or refused the contract.
local questie
-- questID -> list of quests before it, false when QuestieDB knows none.
local previousCache = {}
-- questID -> name and objective, false when QuestieDB knows none.
local nameCache, objectiveCache = {}, {}

local function shipped(key)
    return ns.StoryData and ns.StoryData[key] or EMPTY
end

local function sortedKeys(store)
    local keys = {}
    for key in pairs(store) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

-- A quest in several storylines belongs to the first that has it on its main
-- path, else to the first that has it as a side quest.
local function indexStorylines()
    storylineOf, positionOf = {}, {}
    local storylines = shipped("storylines")
    local ids = sortedKeys(storylines)
    for _, storylineID in ipairs(ids) do
        for position, questID in ipairs(storylines[storylineID].c) do
            if not storylineOf[questID] then
                storylineOf[questID], positionOf[questID] = storylineID, position
            end
        end
    end
    for _, storylineID in ipairs(ids) do
        for _, questID in ipairs(storylines[storylineID].s or EMPTY) do
            if not storylineOf[questID] then
                storylineOf[questID], positionOf[questID] = storylineID, 0
            end
        end
    end
end

local function indexQuestLines()
    lineOf, orderOf = {}, {}
    local lines = shipped("questLines")
    for _, lineID in ipairs(sortedKeys(lines)) do
        for order, questID in ipairs(lines[lineID]) do
            if not lineOf[questID] then
                lineOf[questID], orderOf[questID] = lineID, order
            end
        end
    end
end

-- The storyline of a quest and its position on the main path (0 for a side
-- quest), or nil.
function StoryData.Storyline(questID)
    if not storylineOf then
        indexStorylines()
    end
    local storylineID = storylineOf[questID]
    return storylineID, storylineID and positionOf[questID] or nil
end

function StoryData.StorylineInfo(storylineID)
    return storylineID and shipped("storylines")[storylineID] or nil
end

-- The name of a storyline: the title of the first quest of it the player
-- recorded, so no quest still ahead is named, else its English name.
function StoryData.StorylineName(storylineID, records)
    local storyline = StoryData.StorylineInfo(storylineID)
    if not storyline then
        return nil
    end

    for _, list in ipairs({ storyline.c, storyline.s or EMPTY }) do
        for _, questID in ipairs(list) do
            if records and records[questID] then
                return ns.Services.Quests.Title(questID)
            end
        end
    end
    return storyline.n ~= "" and storyline.n or nil
end

-- The shipped quest line of a quest, its quests in order and the position of
-- the quest, or nil.
function StoryData.QuestLine(questID)
    if not lineOf then
        indexQuestLines()
    end
    local lineID = lineOf[questID]
    if not lineID then
        return nil
    end
    return lineID, shipped("questLines")[lineID], orderOf[questID]
end

local function library()
    if questie == nil then
        questie = false
        local get = _G.GetLibQuestieDB
        if type(get) == "function" then
            local ok, lib = pcall(get, QUESTIE_CONTRACT, addonName, function(message)
                ns.Debug("QuestieDB", message)
            end)
            if ok and type(lib) == "table" and type(lib.Quest) == "table" then
                questie = lib
            end
        end
    end
    return questie or nil
end

-- A field of a quest in QuestieDB, or nil. An error stays inside.
local function questField(questID, key)
    local lib = library()
    if not lib then
        return nil
    end
    local ok, value = pcall(lib.Quest.Get, questID, key)
    return ok and value or nil
end

local function previousList(questID)
    local cached = previousCache[questID]
    if cached ~= nil then
        return cached or EMPTY
    end

    local list = {}
    for _, key in ipairs({ "preQuestSingle", "preQuestGroup" }) do
        local value = questField(questID, key)
        if type(value) == "table" then
            for _, otherID in ipairs(value) do
                if type(otherID) == "number" then
                    list[#list + 1] = otherID
                end
            end
        end
    end
    previousCache[questID] = #list > 0 and list or false
    return list
end

-- The quest QuestieDB names before `questID` that `records` holds, or nil.
function StoryData.Previous(questID, records)
    for _, otherID in ipairs(previousList(questID)) do
        if records[otherID] then
            return otherID
        end
    end
    return nil
end

-- The name of a quest in the client's language, as QuestieDB has it, or nil.
function StoryData.QuestName(questID)
    local cached = nameCache[questID]
    if cached == nil then
        local value = questField(questID, "name")
        cached = type(value) == "string" and value ~= "" and value or false
        nameCache[questID] = cached
    end
    return cached or nil
end

-- The objective of a quest as QuestieDB has it, its lines joined, or nil. Its
-- translation comes from QuestieDB; a text it has not translated stays English.
function StoryData.Objective(questID)
    local cached = objectiveCache[questID]
    if cached == nil then
        local value = questField(questID, "objectivesText")
        local lines = {}
        if type(value) == "table" then
            for _, line in ipairs(value) do
                if type(line) == "string" and line ~= "" then
                    lines[#lines + 1] = line
                end
            end
        end
        cached = #lines > 0 and table.concat(lines, "\n") or false
        objectiveCache[questID] = cached
    end
    return cached or nil
end
