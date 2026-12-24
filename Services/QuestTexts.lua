local _, ns = ...

-- The texts of quests as their windows show them, kept after the quest left the
-- log. The client gives them only while a quest window is open or the quest is
-- in the log, so they are stored once for the account in
-- ForeverFieldbookSharedDB.questTexts[questID] = { d description, o objective,
-- p progress, r completion, l locale, s first stored, t last changed }.
--
-- The player's name becomes $N, as in the game's own quest data, and is put
-- back for the character who reads it. Race and class stay as they are: in
-- German "Krieger" is singular and plural, so "die Krieger der Defias" would
-- read as the reader's class.
local QuestTexts = ns.Services.QuestTexts
local Compat = ns.Compat

QuestTexts.PARTS = { "d", "o", "p", "r" }

local function catalog()
    return ns.sharedDB and ns.sharedDB.questTexts
end

local function readable(value)
    if type(value) ~= "string" or Compat.IsSecret(value) or value == "" then
        return nil
    end

    return value
end

local function playerName()
    return readable(UnitName("player"))
end

-- Letters, digits and the bytes of UTF-8 characters belong to a word.
local function isWordByte(byte)
    return byte ~= nil
        and (byte >= 128 or (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122))
end

-- Replaces `word` where it stands as a whole word.
local function replaceWord(text, word, token)
    local out = {}
    local from = 1
    while true do
        local first, last = text:find(word, from, true)
        if not first then
            break
        end

        if isWordByte(text:byte(first - 1)) or isWordByte(text:byte(last + 1)) then
            out[#out + 1] = text:sub(from, last)
        else
            out[#out + 1] = text:sub(from, first - 1)
            out[#out + 1] = token
        end
        from = last + 1
    end

    out[#out + 1] = text:sub(from)
    return table.concat(out)
end

function QuestTexts.Tokenize(text)
    local name = playerName()
    if not name then
        return text
    end

    return replaceWord(text, name, "$N")
end

-- $B and |n are the client's line breaks; the reader tokens are filled by
-- Util.FillPlayerTokens. Stored quest texts (QuestTextFallback) also hold $C
-- class, $R race and $G, as the game's quest data does; recorded texts never do.
function QuestTexts.Display(text)
    if type(text) ~= "string" then
        return nil
    end

    text = text:gsub("\r\n?", "\n"):gsub("%$[Bb]", "\n"):gsub("|n", "\n")
    return ns.Util.FillPlayerTokens(text)
end

-- The stored texts of a quest the active data mode knows, or nil.
function QuestTexts.Get(questID)
    local texts = catalog()
    local entry = texts and texts[questID]
    if not entry or not ns.Services.Quests.Get(questID) then
        return nil
    end

    return entry
end

-- A part of the texts ready to read, or nil, and where it came from. A recorded
-- quest reads, in this order: the text its window gave in the client's language,
-- the stored text ("fallback", see QuestTextFallback), a text its window gave in
-- another language, and for the objective the one QuestieDB has ("questie").
-- Neither the stored text nor QuestieDB's is ever saved, so the window's text wins
-- as soon as the game gives it. The stored progress and completion wait until the
-- quest is turned in, so they never tell more than the player has seen.
local AFTER_TURN_IN = { p = true, r = true }

local function storedText(questID, part)
    if AFTER_TURN_IN[part] and ns.Services.Quests.Status(questID) ~= "done" then
        return nil
    end

    return ns.Services.QuestTextFallback.Text(questID, part)
end

function QuestTexts.Part(questID, part)
    local entry = QuestTexts.Get(questID)
    if not entry and not ns.Services.Quests.Get(questID) then
        return nil
    end

    local text = entry and entry[part]
    if text and entry.l == GetLocale() then
        return QuestTexts.Display(text)
    end

    local stored = storedText(questID, part)
    if stored then
        return QuestTexts.Display(stored), "fallback"
    end
    if text then
        return QuestTexts.Display(text)
    end
    if part ~= "o" then
        return nil
    end

    local objective = ns.Services.StoryData.Objective(questID)
    if objective then
        return QuestTexts.Display(objective), "questie"
    end
    return nil
end

-- Whether the quest has every part a finished quest can have.
function QuestTexts.IsComplete(entry)
    return entry ~= nil and entry.d ~= nil and entry.r ~= nil
end

-- Merges the readable `parts` ({ d = text, ... }) into the catalog. A text of
-- another locale replaces the entry; a missing part never removes one.
-- Returns true when something changed.
function QuestTexts.Store(questID, parts)
    local texts = catalog()
    if not texts or not ns.IsRecording("quests") then
        return false
    end

    local locale = GetLocale()
    local now = time()
    local entry = texts[questID]
    local fresh = not entry or entry.l ~= locale
    if fresh then
        entry = { s = entry and entry.s or now, l = locale }
    end

    local changed = false
    for _, part in ipairs(QuestTexts.PARTS) do
        local value = parts[part]
        if type(value) == "string" and not Compat.IsSecret(value) and value ~= "" then
            value = QuestTexts.Tokenize(value)
            if entry[part] ~= value then
                entry[part] = value
                changed = true
            end
        end
    end

    if changed then
        entry.t = now
        texts[questID] = entry
    end

    return changed
end

-- Reads the parts the open quest window shows.
local function fromWindow(...)
    local questID = ns.Services.Quests.OpenQuestID()
    if not questID then
        return
    end

    local parts = {}
    for index = 1, select("#", ...) do
        local part = select(index, ...)
        parts[part] = Compat.QuestWindowText(part)
    end

    if QuestTexts.Store(questID, parts) then
        ns.DataChanged()
    end
end

-- Quests already in the log give their description and objective. A stored
-- description is kept, so the window's text is not read again from the log.
function QuestTexts.FromLog(questID, logIndex)
    local texts = catalog()
    local entry = texts and texts[questID]
    if entry and entry.d and entry.l == GetLocale() then
        return false
    end

    local description, objective = Compat.QuestLogTexts(logIndex)
    return QuestTexts.Store(questID, { d = description, o = objective })
end

ns.On("QUEST_DETAIL", QuestTexts, function()
    fromWindow("d", "o")
end)

ns.On("QUEST_PROGRESS", QuestTexts, function()
    fromWindow("p")
end)

ns.On("QUEST_COMPLETE", QuestTexts, function()
    fromWindow("r")
end)
