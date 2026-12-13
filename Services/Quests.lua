local _, ns = ...

-- Quest rewards are counted when a turn-in is confirmed. The reward dialogue
-- only offers items, so the offer is remembered until QUEST_TURNED_IN arrives.
-- With several options the chosen item is taken from the reward hook when the
-- client reports it, otherwise from the bag change after the turn-in.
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

local function readReward(kind, index)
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
    if not ns.recordScopes then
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
        local choice = readReward("choice", index)
        choices[index] = choice
        if choice then
            bagCounts[choice.itemID] = Compat.ItemCount(choice.itemID)
        end
    end

    local rewardCount = GetNumQuestRewards()
    local automatic = {}
    for index = 1, rewardCount do
        automatic[index] = readReward("reward", index)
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
    pending.chosenItem = readReward("choice", choiceIndex)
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

local function registerHooks()
    if type(hooksecurefunc) ~= "function" or type(GetQuestReward) ~= "function" then
        return
    end

    hooksecurefunc("GetQuestReward", function(choiceIndex)
        Quests.Chose(choiceIndex)
    end)
end

ns.On("PLAYER_LOGIN", Quests, registerHooks)

ns.On("QUEST_COMPLETE", Quests, function()
    Quests.Offer()
end)

ns.On("QUEST_TURNED_IN", Quests, function(_, questID)
    Quests.TurnedIn(questID)
end)

ns.On("BAG_UPDATE_DELAYED", Quests, function()
    Quests.TryFinish(false)
end)
