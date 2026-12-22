local _, ns = ...

-- Stored quest texts for quests whose window the player has not opened yet. They come
-- with the load-on-demand addons ForeverFieldbook_QuestTexts_deDE and _enUS (every
-- other client language reads English), are loaded only when a view shows quest texts
-- and are never stored: a text the quest window gives replaces them (QuestTexts.Part).
-- The data addon hands its table over through EventRegistry, so no global is needed.
local QuestTextFallback = ns.Services.QuestTextFallback

local EVENT = "ForeverFieldbook.QuestTextFallback"
local ADDONS = {
    deDE = "ForeverFieldbook_QuestTexts_deDE",
    enUS = "ForeverFieldbook_QuestTexts_enUS",
}

-- questID -> { d, o, p, r }; false once loading failed, nil until tried.
local texts

local function receive(_, locale, data)
    if type(data) == "table" and ADDONS[locale] then
        texts = data
    end
end

function QuestTextFallback.AddOnName()
    return ADDONS[GetLocale()] or ADDONS.enUS
end

-- Loads the texts once. Not in combat, so opening a view there does not stall the
-- frame; the next view after combat loads them. Returns whether they are loaded.
function QuestTextFallback.Ensure()
    if texts ~= nil then
        return texts ~= false
    end
    if InCombatLockdown() then
        return false
    end

    local name = QuestTextFallback.AddOnName()
    EventRegistry:RegisterCallback(EVENT, receive, QuestTextFallback)
    local loaded, reason = C_AddOns.LoadAddOn(name)
    EventRegistry:UnregisterCallback(EVENT, QuestTextFallback)

    if not texts then
        texts = false
        ns.Debug(ns.L["Quest texts"], ns.L["%s not loaded: %s"]:format(name, tostring(loaded and "EMPTY" or reason)))
        return false
    end

    local count = 0
    for _ in pairs(texts) do
        count = count + 1
    end
    ns.Debug(ns.L["Quest texts"], ns.L["%s loaded: %d quests"]:format(name, count))
    return true
end

function QuestTextFallback.IsLoaded()
    return texts ~= nil and texts ~= false
end

-- The stored text of a part ("d", "o", "p" or "r") of a quest, or nil. Never loads.
function QuestTextFallback.Text(questID, part)
    local entry = texts and texts[questID]
    return entry and entry[part] or nil
end
