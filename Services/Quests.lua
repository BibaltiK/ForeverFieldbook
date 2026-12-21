local _, ns = ...

-- Quest rewards are counted when a turn-in is confirmed. The reward dialogue
-- only offers items, so the offer is remembered until QUEST_TURNED_IN arrives.
-- With several options the chosen item is taken from the reward hook when the
-- client reports it, otherwise from the bag change after the turn-in.
--
-- Every offered or accepted quest is also recorded. Keys of a quest record:
-- n title, l level, m map, s first seen, t accepted, d handed in, turnins,
-- items rewards as "itemID:count,...", o objectives as { text, count, item }
-- with item set for an item to collect,
-- g/gn creature id or object name that starts it, i item that starts it,
-- e/en creature id or object name that ends it, spots of a starting object,
-- p items handed over on accepting (see QuestItems),
-- ql quest line and pv quest before it (see QuestLines), h added afterwards
-- from the completed quests, without dates.
local Quests = ns.Services.Quests
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec
local Compat = ns.Compat

local MAX_OFFER_AGE = 600
local FINISH_DELAY = 0.2
local FORCE_DELAY = 5

local pending

-- Some reward rows omit the item id; the link still carries it.
local function itemIDFromLink(kind, index)
    local link = GetQuestItemLink(kind, index)
    if Compat.IsSecret(link) or type(link) ~= "string" then
        return nil
    end

    return tonumber(link:match("item:(%d+)"))
end

-- `kind` is "choice", "reward" or "required".
function Quests.ReadItem(kind, index)
    local name, _, count, quality, _, itemID = GetQuestItemInfo(kind, index)
    if Compat.IsSecret(itemID) then
        itemID = nil
    end
    itemID = itemID or itemIDFromLink(kind, index)
    if not itemID or not count or Compat.IsSecret(count) then
        return nil
    end

    if Compat.IsSecret(name) then
        name = nil
    end
    if Compat.IsSecret(quality) then
        quality = nil
    end

    return { itemID = itemID, count = count, name = name, quality = quality }
end

-- Called when the reward dialogue opens: remembers the offered items and the
-- bag counts of the choices, so the picked item can be found afterwards.
function Quests.Offer()
    if not ns.IsRecording("quests") then
        return
    end

    local questID = GetQuestID()
    if not questID or Compat.IsSecret(questID) or questID == 0 then
        return
    end

    local choiceCount = GetNumQuestChoices()
    local choices = {}
    local bagCounts = {}
    for index = 1, choiceCount do
        local choice = Quests.ReadItem("choice", index)
        choices[index] = choice
        if choice then
            bagCounts[choice.itemID] = Compat.ItemCount(choice.itemID)
        end
    end

    local rewardCount = GetNumQuestRewards()
    local automatic = {}
    for index = 1, rewardCount do
        automatic[index] = Quests.ReadItem("reward", index)
    end

    pending = {
        questID = questID,
        at = time(),
        choiceCount = choiceCount,
        rewardCount = rewardCount,
        choices = choices,
        bagCounts = bagCounts,
        automatic = automatic,
    }
    ns.Debug(ns.L["Quest offer"], ("%d choices, %d rewards"):format(choiceCount, rewardCount), ns.ChatColors.quest)
end

-- Called after GetQuestReward(choiceIndex) runs. The reward dialogue is still
-- open here, so the chosen item is read directly instead of from the offer.
function Quests.Chose(choiceIndex)
    if not pending or pending.turnedIn or not choiceIndex or choiceIndex < 1 then
        return
    end

    pending.chosen = choiceIndex
    pending.chosenItem = Quests.ReadItem("choice", choiceIndex)
    local result = pending.chosenItem and (pending.chosenItem.name or ("Item #" .. pending.chosenItem.itemID))
        or ns.L["Reward not readable"]
    ns.Debug(ns.L["Quest choice"], ("option %d: %s"):format(choiceIndex, result), ns.ChatColors.quest)
end

-- The option whose item count grew after the turn-in was the one picked.
local function chosenFromBags(offer)
    for index = 1, offer.choiceCount do
        local choice = offer.choices[index]
        if choice and Compat.ItemCount(choice.itemID) > (offer.bagCounts[choice.itemID] or 0) then
            return index
        end
    end

    return nil
end

local function finish(offer)
    local gained = {}
    for _, reward in pairs(offer.automatic) do
        gained[#gained + 1] = reward
    end

    -- With several options only the one the player picked counts.
    local chosen
    if offer.choiceCount == 1 then
        chosen = offer.choices[1]
    elseif offer.chosen then
        chosen = offer.chosenItem or offer.choices[offer.chosen]
    end
    if chosen then
        gained[#gained + 1] = chosen
    end

    for _, scope in ipairs(ns.recordScopes) do
        local quests = scope.bundle.quests
        local quest = quests[offer.questID] or { turnins = 0, items = nil }
        quests[offer.questID] = quest
        quest.turnins = quest.turnins + 1
        quest.d = time()

        for _, reward in ipairs(gained) do
            quest.items = LootCodec.Add(quest.items, reward.itemID, reward.count)
        end
    end

    if offer.choiceCount > 1 and not offer.chosen then
        ns.Announce(ns.L["Quest"], ns.L["Choice not recorded"], ns.ChatColors.quest)
    elseif offer.choiceCount > 1 and not chosen then
        ns.Announce(ns.L["Quest"], ns.L["Choice not readable"], ns.ChatColors.quest)
    elseif #gained == 0 and (offer.choiceCount > 0 or offer.rewardCount > 0) then
        ns.Announce(ns.L["Quest"], ns.L["Reward not readable"], ns.ChatColors.quest)
    end

    for _, reward in ipairs(gained) do
        Items.Record(reward.itemID, reward.name, reward.quality, reward.count)
        local item = Items.Get(reward.itemID)
        local label = reward.name or (item and item.n) or ns.L["Item #%d"]:format(reward.itemID)
        ns.Announce(ns.L["Quest reward"], label .. " x" .. reward.count, ns.ChatColors.quest)
    end

    ns.DataChanged()
end

-- Finishes the turned-in offer once its choice is known. Without a choice the
-- forced attempt still counts the automatic rewards.
function Quests.TryFinish(force)
    local offer = pending
    if not offer or not offer.turnedIn then
        return
    end
    -- Recording was turned off while the reward window was open.
    if not ns.IsRecording("quests") then
        pending = nil
        return
    end

    if offer.choiceCount > 1 and not offer.chosen then
        local index = chosenFromBags(offer)
        if index then
            offer.chosen = index
            offer.chosenItem = offer.choices[index]
            ns.Debug(ns.L["Quest choice"], ("option %d: %s"):format(index, ns.L["bag"]), ns.ChatColors.quest)
        end
    end

    if offer.choiceCount > 1 and not offer.chosen and not force then
        return
    end

    pending = nil
    finish(offer)
end

-- QUEST_TURNED_IN can arrive before the reward hook or the bag update, so the
-- offer waits for the choice and is forced after a few seconds.
function Quests.TurnedIn(questID)
    if not pending or pending.questID ~= questID or pending.turnedIn then
        ns.Debug(ns.L["Ignored"], ("quest %s"):format(tostring(questID)), ns.ChatColors.muted)
        return
    end

    ns.Debug(ns.L["Quest turn-in"], ("quest %s"):format(tostring(questID)), ns.ChatColors.quest)

    if time() - pending.at > MAX_OFFER_AGE then
        pending = nil
        return
    end

    pending.turnedIn = true
    C_Timer.After(FINISH_DELAY, function()
        Quests.TryFinish(false)
    end)
    C_Timer.After(FORCE_DELAY, function()
        Quests.TryFinish(true)
    end)
end

function Quests.Get(questID)
    return ns.charDB and ns.charDB.quests[questID] or nil
end

-- The summary of a quest in the log, as the quest log shows it below the
-- title, and its objectives with `text` and `finished`; nil and none for a
-- quest that is not in the log.
function Quests.LogSummary(questID)
    local objectives = {}
    local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
    if not logIndex then
        return nil, objectives
    end

    local _, summary = GetQuestLogQuestText(logIndex)
    if not summary or Compat.IsSecret(summary) or summary == "" then
        summary = nil
    end
    for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or objectives) do
        local text = objective.text
        if text and not Compat.IsSecret(text) and text ~= "" then
            objectives[#objectives + 1] = objective
        end
    end

    return summary, objectives
end

function Quests.Title(questID)
    local quest = Quests.Get(questID)
    return quest and quest.n
        or C_QuestLog.GetTitleForQuestID(questID)
        or ns.Services.StoryData.QuestName(questID)
        or ns.L["Quest #%d"]:format(questID)
end

-- Lists and the toolbar ask for the status of every quest on each rebuild, so
-- statuses and counts are kept until the records or the quest log change.
local statuses, counts = {}, {}

local function forgetStatuses()
    wipe(statuses)
    wipe(counts)
end

ns.OnDataChanged(Quests, forgetStatuses)
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do
    ns.On(event, Quests, forgetStatuses)
end

-- "active", "done" or "open" for quests that were offered or abandoned.
function Quests.Status(questID)
    local status = statuses[questID]
    if status then
        return status
    end

    local quest = Quests.Get(questID)
    if C_QuestLog.IsOnQuest(questID) then
        status = "active"
    elseif (quest and quest.turnins > 0) or C_QuestLog.IsQuestFlaggedCompleted(questID) then
        status = "done"
    else
        status = "open"
    end

    statuses[questID] = status
    return status
end

-- Number of recorded quests with the given status.
function Quests.Count(status)
    local count = counts[status]
    if count then
        return count
    end

    count = 0
    for questID in pairs(ns.charDB and ns.charDB.quests or {}) do
        if Quests.Status(questID) == status then
            count = count + 1
        end
    end

    counts[status] = count
    return count
end

local function firstSeenAt(quest)
    return quest.s
end

function Quests.Newest(limit)
    return ns.Util.CollectTop({}, ns.charDB and ns.charDB.quests, limit, firstSeenAt)
end

-- Ids of the quests whose `key` names the creature: "g" starts, "e" ends.
function Quests.OfCreature(creatureID, key)
    local out = {}
    for questID, quest in pairs(ns.charDB and ns.charDB.quests or {}) do
        if quest[key] == creatureID then
            out[#out + 1] = questID
        end
    end

    table.sort(out)
    return out
end

-- Merges the known fields into the quest record of every scope. Returns true
-- when something was new.
function Quests.Learn(questID, fields)
    local changed = false
    for _, scope in ipairs(ns.recordScopes) do
        local quests = scope.bundle.quests
        local quest = quests[questID]
        if not quest then
            quest = { turnins = 0 }
            quests[questID] = quest
            changed = true
        end
        if not quest.s then
            quest.s = time()
            changed = true
        end

        for key, value in pairs(fields) do
            if quest[key] ~= value then
                quest[key] = value
                changed = true
            end
        end
    end

    return changed
end

-- The creature or object whose quest window is open. Creatures get their
-- precise position; the name is only returned for objects.
local function questPartner()
    local guid, name = Compat.UnitIdentity("questnpc")
    if not guid then
        return nil
    end

    if guid:find("^Creature%-") then
        local creatureID = Compat.CreatureIDFromGUID(guid)
        if creatureID then
            ns.Services.Bestiary.Record("questnpc")
            ns.Services.Locations.MarkCreature(creatureID, true)
        end
        return creatureID
    elseif guid:find("^GameObject%-") then
        return nil, name
    end

    return nil
end

-- The quest of the open quest window while quests are recorded, or nil.
function Quests.OpenQuestID()
    local questID = GetQuestID()
    if not ns.IsRecording("quests") or not questID or Compat.IsSecret(questID) or questID == 0 then
        return nil
    end

    return questID
end

local function openTitle()
    local title = GetTitleText()
    if Compat.IsSecret(title) or title == "" then
        return nil
    end

    return title
end

-- The offer window names who or what starts the quest.
function Quests.Offered(startItemID)
    local questID = Quests.OpenQuestID()
    if not questID then
        return
    end

    local fields = { n = openTitle(), m = Compat.CurrentMapID() }
    if startItemID and not Compat.IsSecret(startItemID) and startItemID > 0 then
        fields.i = startItemID
    else
        fields.g, fields.gn = questPartner()
    end

    local changed = Quests.Learn(questID, fields)
    local spot = fields.gn and ns.Services.Locations.Here()
    if spot then
        for _, scope in ipairs(ns.recordScopes) do
            ns.Services.Locations.Add(scope.bundle.quests[questID], spot, true)
        end
    end
    if changed then
        ns.DataChanged()
    end
end

-- The progress and reward windows name who takes the quest.
function Quests.AtEnder()
    local questID = Quests.OpenQuestID()
    if not questID then
        return
    end

    local creatureID, name = questPartner()
    if Quests.Learn(questID, { n = openTitle(), e = creatureID, en = name }) then
        ns.DataChanged()
    end
end

-- Objectives read "3/8 Name" or "Name: 3/8" depending on the client.
function Quests.ObjectiveName(text)
    return text:match("^%d+/%d+%s+(.+)$") or text:match("^(.-)%s*:%s*%d+/%d+$")
end

local function readObjectives(questID)
    local out = {}
    for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
        local text = objective.text
        if text and not Compat.IsSecret(text) and text ~= "" then
            out[#out + 1] = {
                text = Quests.ObjectiveName(text) or text,
                count = objective.numRequired,
                item = objective.type == "item" or nil,
            }
        end
    end

    return #out > 0 and out or nil
end

local function sameObjectives(left, right)
    if #left ~= #right then
        return false
    end
    for index, objective in ipairs(left) do
        local other = right[index]
        if objective.text ~= other.text or objective.count ~= other.count or objective.item ~= other.item then
            return false
        end
    end

    return true
end

-- Learns the quests that are already in the log, including those accepted
-- before they were recorded.
function Quests.ScanLog()
    if not ns.IsRecording("quests") then
        return
    end

    local changed = false
    for index = 1, (C_QuestLog.GetNumQuestLogEntries()) do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden and not Compat.IsSecret(info.title) then
            changed = Quests.Learn(info.questID, { n = info.title, l = info.level }) or changed
            changed = ns.Services.QuestTexts.FromLog(info.questID, index) or changed
            changed = ns.Services.QuestLines.Learn(info.questID) or changed

            -- Objectives recorded before they named their kind are read again.
            local objectives = readObjectives(info.questID)
            for _, scope in ipairs(ns.recordScopes) do
                local quest = scope.bundle.quests[info.questID]
                if objectives and not (quest.o and sameObjectives(quest.o, objectives)) then
                    quest.o = objectives
                    changed = true
                end
            end
        end
    end

    -- New objectives may name a recipe the catalog already knows.
    if changed then
        ns.Services.Recipes.AdoptForQuests()
        ns.DataChanged()
    end
end

local function registerHooks()
    if type(hooksecurefunc) ~= "function" or type(GetQuestReward) ~= "function" then
        return
    end

    hooksecurefunc("GetQuestReward", function(choiceIndex)
        Quests.Chose(choiceIndex)
    end)
end

ns.On("PLAYER_LOGIN", Quests, registerHooks)

ns.On("QUEST_DETAIL", Quests, function(_, startItemID)
    Quests.Offered(startItemID)
end)

ns.On("QUEST_ACCEPTED", Quests, function(_, questID)
    if ns.IsRecording("quests") and Quests.Learn(questID, { t = time() }) then
        ns.DataChanged()
    end
end)

ns.On("QUEST_PROGRESS", Quests, Quests.AtEnder)

ns.On("QUEST_COMPLETE", Quests, function()
    Quests.AtEnder()
    Quests.Offer()
end)

ns.On("QUEST_TURNED_IN", Quests, function(_, questID)
    Quests.TurnedIn(questID)
end)

ns.On("BAG_UPDATE_DELAYED", Quests, function()
    Quests.TryFinish(false)
end)
