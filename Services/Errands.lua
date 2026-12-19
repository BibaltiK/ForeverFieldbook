local _, ns = ...

-- What the character wants to have, as a list of { i = item id, n = items
-- wanted, r = recipe id when it was added from one }, { l = recipe id } for a
-- recipe to learn or { t = item name, n = items wanted } for an item a quest
-- names that was never seen (until the item, or a recipe of that name, is
-- recorded), and the tree of what that takes. Errands added
-- from a quest carry q = quest id and are grouped below it; errands of the
-- player's own groups carry g = group id, with the names of the groups in
-- meta.errandGroups. h = true hides an errand in the window until the filter
-- shows hidden ones, or, with the option, while the player is in a zone where
-- it can be obtained. w = true tracks an errand: while any errand is tracked,
-- a small tracker shows only those instead of the whole list. Every item of the tree is first taken from the bags and the bank; only
-- the rest is crafted from a recipe the character knows or else bought, gathered
-- or looted. The stock is shared by the whole tree, so an item counted for one
-- errand is not counted again for another.
local Errands = ns.Services.Errands
local Compat = ns.Compat
local Crafting = ns.Services.Crafting
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec

local EMPTY = {}
-- Levels of reagents crafted from other reagents; deeper recipes are bought.
local MAX_DEPTH = 6
-- Seconds after accepting a quest before its objectives are read.
local ACCEPT_DELAY = 1.5

local function entries()
    return ns.characterDB and ns.characterDB.meta.errands or EMPTY
end

function Errands.Entries()
    return entries()
end

-- The names of the player's own groups by group id.
function Errands.Groups()
    return ns.characterDB and ns.characterDB.meta.errandGroups or EMPTY
end

-- Errands of the same item are merged within one quest, or among the errands
-- of no quest and no group.
local function addItem(list, itemID, items, recipeID, questID)
    for _, errand in ipairs(list) do
        if errand.i == itemID and errand.q == questID and errand.g == nil then
            errand.n = errand.n + items
            errand.r = recipeID or errand.r
            return
        end
    end

    list[#list + 1] = { i = itemID, n = items, r = recipeID, q = questID }
end

local function addNamed(list, name, items, questID)
    for _, errand in ipairs(list) do
        if errand.t == name and errand.q == questID and errand.g == nil then
            errand.n = errand.n + items
            return
        end
    end

    list[#list + 1] = { t = name, n = items, q = questID }
end

local function addRecipe(list, recipeID, questID)
    for _, errand in ipairs(list) do
        if errand.l == recipeID and errand.q == questID and errand.g == nil then
            return
        end
    end

    list[#list + 1] = { l = recipeID, q = questID }
end

-- Adds items, made by `recipeID` if given; an item already on the list is wanted
-- more often.
function Errands.Add(itemID, items, recipeID)
    addItem(ns.characterDB.meta.errands, itemID, items, recipeID)
    ns.DataChanged()
end

local function drop(list, errand)
    for index = #list, 1, -1 do
        if list[index] == errand then
            table.remove(list, index)
        end
    end
end

-- Groups that no errand belongs to any more are forgotten.
local function pruneGroups(meta)
    local used = {}
    for _, errand in ipairs(meta.errands) do
        if errand.g then
            used[errand.g] = true
        end
    end
    for groupID in pairs(meta.errandGroups) do
        if not used[groupID] then
            meta.errandGroups[groupID] = nil
        end
    end
end

-- Merges the errand into another one of the same thing in the same quest or
-- group; the merged errand stays shown when one of them was.
local function merge(list, errand)
    for _, other in ipairs(list) do
        if
            other ~= errand
            and other.i == errand.i
            and other.t == errand.t
            and other.l == errand.l
            and other.q == errand.q
            and other.g == errand.g
        then
            if other.n then
                other.n = other.n + errand.n
            end
            other.h = other.h and errand.h
            other.w = other.w or errand.w
            drop(list, errand)
            return
        end
    end
end

function Errands.Remove(errand)
    local meta = ns.characterDB.meta
    drop(meta.errands, errand)
    pruneGroups(meta)
    ns.DataChanged()
end

-- Hides the errands in the window, or shows them again.
function Errands.SetHidden(errands, hidden)
    for _, errand in ipairs(errands) do
        errand.h = hidden or nil
    end
    ns.DataChanged()
end

-- Tracks the errands, or stops tracking them.
function Errands.SetTracked(errands, tracked)
    for _, errand in ipairs(errands) do
        errand.w = tracked or nil
    end
    ns.DataChanged()
end

-- Puts an errand of no quest into a group, or with `groupID` nil into none.
function Errands.MoveToGroup(errand, groupID)
    local meta = ns.characterDB.meta
    errand.g = groupID
    merge(meta.errands, errand)
    pruneGroups(meta)
    ns.DataChanged()
end

-- Puts an errand of no quest into a new group named `name`.
function Errands.MoveToNewGroup(errand, name)
    local groups = ns.characterDB.meta.errandGroups
    local groupID = 1
    for id in pairs(groups) do
        groupID = math.max(groupID, id + 1)
    end
    groups[groupID] = name
    Errands.MoveToGroup(errand, groupID)
end

function Errands.RenameGroup(groupID, name)
    ns.characterDB.meta.errandGroups[groupID] = name
    ns.DataChanged()
end

-- Dissolves a group: its errands stay, without a group.
function Errands.Ungroup(groupID)
    local meta = ns.characterDB.meta
    for index = #meta.errands, 1, -1 do
        local errand = meta.errands[index]
        if errand.g == groupID then
            errand.g = nil
            merge(meta.errands, errand)
        end
    end
    meta.errandGroups[groupID] = nil
    ns.DataChanged()
end

-- Removes a group with all of its errands.
function Errands.RemoveGroup(groupID)
    local meta = ns.characterDB.meta
    for index = #meta.errands, 1, -1 do
        if meta.errands[index].g == groupID then
            table.remove(meta.errands, index)
        end
    end
    meta.errandGroups[groupID] = nil
    ns.DataChanged()
end

-- What a quest needs: { i, n, r } for every needed item, and for an objective
-- that names a recorded recipe its result to craft, or { l } to learn the recipe
-- first while the character does not know it. An item objective that matches
-- no recorded item becomes { t, n, q } by its name.
function Errands.QuestNeeds(questID)
    local quest = ns.Services.Quests.Get(questID)
    if not quest or not ns.recipesDB then
        return EMPTY
    end

    -- Items already planned, by id, and objectives a recipe answers.
    local needs, covered, answered = {}, {}, {}
    local known = ns.characterDB.meta.recipesKnown
    for _, objective in ipairs(quest.o or EMPTY) do
        local recipeID = ns.Services.Recipes.ForName(objective.text)
        local recipe = recipeID and ns.recipesDB.recipes[recipeID]
        if recipe then
            answered[objective] = true
            if recipe.o then
                covered[recipe.o] = true
            end
            if not known[recipeID] then
                needs[#needs + 1] = { l = recipeID }
            elseif recipe.o then
                needs[#needs + 1] = { i = recipe.o, n = objective.count or 1, r = recipeID }
            end
        end
    end
    for _, need in ipairs(Items.NeededFor(questID)) do
        if not covered[need.itemID] then
            covered[need.itemID] = true
            needs[#needs + 1] = { i = need.itemID, n = need.count }
        end
    end
    for _, objective in ipairs(quest.o or EMPTY) do
        if objective.item and not answered[objective] then
            local itemID = Items.ByName(objective.text)
            if not itemID then
                needs[#needs + 1] = { t = objective.text, n = objective.count or 1 }
            elseif not covered[itemID] then
                covered[itemID] = true
                needs[#needs + 1] = { i = itemID, n = objective.count or 1 }
            end
        end
    end

    return needs
end

-- Whether errands of the quest are on the list.
function Errands.HasQuest(questID)
    for _, errand in ipairs(entries()) do
        if errand.q == questID then
            return true
        end
    end

    return false
end

-- Adds everything the quest needs at once, grouped below the quest.
function Errands.AddQuest(questID)
    local list = ns.characterDB.meta.errands
    for _, need in ipairs(Errands.QuestNeeds(questID)) do
        if need.l then
            addRecipe(list, need.l, questID)
        elseif need.t then
            addNamed(list, need.t, need.n, questID)
        else
            addItem(list, need.i, need.n, need.r, questID)
        end
    end
    ns.DataChanged()
end

-- Removes every errand of the quest.
function Errands.RemoveQuest(questID)
    local list = ns.characterDB.meta.errands
    for index = #list, 1, -1 do
        if list[index].q == questID then
            table.remove(list, index)
        end
    end
    ns.DataChanged()
end

-- Items one craft makes for planning: the whole items of the average so far,
-- so extra items of multicraft are not counted on.
function Errands.PerCraft(recipeID, recipe)
    return math.max(1, math.floor(Crafting.Yield(Crafting.Get(recipeID), recipe)))
end

-- How an item that is not crafted is obtained: "buy" with the cheapest offer
-- (one without a known price when none has one), "gather" with a place, "loot"
-- with the creatures that drop it, or nil when no source is recorded.
local function sourceOf(itemID)
    local offer = Crafting.CheapestOffer(itemID) or Items.Vendors(itemID)[1]
    if offer then
        return "buy", offer
    end

    local places = ns.Services.Gathering.PlacesFor(itemID)
    if places[1] then
        return "gather", places[1]
    end

    local creatures = Items.Sources(itemID)
    if creatures[1] then
        return "loot", creatures
    end

    return nil
end

-- Whether the item can be planned: crafted by this character, or with a
-- recorded merchant, gathering place or creature that drops it.
function Errands.CanObtain(itemID)
    return Crafting.KnownRecipeFor(itemID) ~= nil or sourceOf(itemID) ~= nil
end

-- Whether the creature was recorded in the zone named `zone`.
local function creatureIn(creatureID, zone)
    local creature = ns.Services.Bestiary.Find(creatureID)
    for mapID in pairs(creature and creature.maps or EMPTY) do
        if Compat.MapName(mapID) == zone then
            return true
        end
    end

    return false
end

-- Whether the item can be bought, gathered or looted in the zone: at any
-- recorded merchant, gathering place or creature there, not only the one the
-- tree shows.
local function obtainableIn(itemID, zone)
    for _, offer in ipairs(Items.Vendors(itemID)) do
        if creatureIn(offer.creatureID, zone) then
            return true
        end
    end
    for _, entry in ipairs(ns.Services.Gathering.PlacesFor(itemID)) do
        local place = ns.Services.Gathering.Get(entry.key)
        if place and Compat.MapName(place.mapID) == zone then
            return true
        end
    end
    for _, creatureID in ipairs(Items.Sources(itemID)) do
        if creatureIn(creatureID, zone) then
            return true
        end
    end

    return false
end

-- Whether something still missing in the tree of `node` can be obtained in the
-- zone named `zone`: the item itself or one of its reagents.
function Errands.ObtainableIn(node, zone)
    if node.missing == 0 then
        return false
    end
    if node.itemID and obtainableIn(node.itemID, zone) then
        return true
    end
    for _, child in ipairs(node.children or EMPTY) do
        if Errands.ObtainableIn(child, zone) then
            return true
        end
    end

    return false
end

-- A node of the tree: { itemID, need, have, missing, depth, recipeID, crafts,
-- children } for a crafted item, or { ..., source, from } for one obtained
-- elsewhere. `pool` holds the stock that is still free by item id; `path` the
-- recipes above, so a recipe never needs itself.
local function buildNode(itemID, need, depth, pool, path, totals, recipeID)
    if pool[itemID] == nil then
        pool[itemID] = Compat.ItemCount(itemID)
    end

    local have = math.min(pool[itemID], need)
    pool[itemID] = pool[itemID] - have
    local node = { itemID = itemID, need = need, have = have, missing = need - have, depth = depth }
    if node.missing == 0 then
        return node
    end

    recipeID = recipeID or (depth < MAX_DEPTH and Crafting.KnownRecipeFor(itemID))
    local recipe = recipeID and not path[recipeID] and ns.characterScope.recipes.recipes[recipeID]
    if recipe then
        node.recipeID = recipeID
        node.crafts = math.ceil(node.missing / Errands.PerCraft(recipeID, recipe))
        node.children = {}
        path[recipeID] = true
        for reagentID, count in pairs(LootCodec.Decode(recipe.r)) do
            local child = buildNode(reagentID, count * node.crafts, depth + 1, pool, path, totals)
            node.children[#node.children + 1] = child
        end
        path[recipeID] = nil
        table.sort(node.children, function(left, right)
            local leftName, rightName = Items.Name(left.itemID) or "", Items.Name(right.itemID) or ""
            if leftName ~= rightName then
                return leftName < rightName
            end
            return left.itemID < right.itemID
        end)
        return node
    end

    local source, from = sourceOf(itemID)
    node.source, node.from = source, from
    if source == "buy" and from and from.price and from.price > 0 then
        totals.cost = totals.cost + from.price * node.missing
    else
        totals.unpriced = totals.unpriced + 1
    end

    return node
end

-- A recipe to learn: { learn, recipeID, need, have, missing, depth } and, until
-- it is learned, its recipe item with where to get it as the only child.
local function learnNode(recipeID, depth, known, pool, path, totals)
    local learned = known[recipeID] == true
    local node = {
        learn = true,
        recipeID = recipeID,
        need = 1,
        have = learned and 1 or 0,
        missing = learned and 0 or 1,
        depth = depth,
    }
    local recipe = ns.recipesDB.recipes[recipeID]
    local itemID = not learned and recipe and ns.Services.Recipes.SourceItem(recipe)
    if itemID then
        node.children = { buildNode(itemID, 1, depth + 1, pool, path, totals) }
    end

    return node
end

local function errandNode(errand, depth, known, pool, path, totals)
    -- An item named by a quest becomes an item once it is recorded.
    local itemID = errand.i or (errand.t and Items.ByName(errand.t))
    if errand.l then
        return learnNode(errand.l, depth, known, pool, path, totals)
    elseif itemID then
        -- A recipe the character forgot is replaced by another one or a source.
        local recipeID = errand.r and known[errand.r] and errand.r or nil
        return buildNode(itemID, errand.n, depth, pool, path, totals, recipeID)
    end

    -- Or once a recorded recipe of that name tells which item it makes: it is
    -- crafted by a character who knows the recipe, or else learned first.
    local recipeID = ns.Services.Recipes.ForName(errand.t)
    local recipe = recipeID and ns.recipesDB.recipes[recipeID]
    if recipe and recipe.o then
        if not known[recipeID] then
            return learnNode(recipeID, depth, known, pool, path, totals)
        end
        return buildNode(recipe.o, errand.n, depth, pool, path, totals, recipeID)
    end

    return { name = errand.t, need = errand.n, have = 0, missing = errand.n, depth = depth }
end

-- The node of a quest or of an own group: { quest } or { group, title }, with
-- children, need = errands and have = done ones.
local function groupNode(questID, groupID)
    return {
        quest = questID,
        group = groupID,
        title = groupID and Errands.Groups()[groupID],
        children = {},
        need = 0,
        have = 0,
        missing = 0,
        depth = 0,
    }
end

-- Which errands get the stock first: tracked ones, then shown ones, hidden
-- ones last, so a hidden errand never takes what a shown one needs.
local function priorityOf(errand)
    if errand.w then
        return 1
    end

    return errand.h and 3 or 2
end

-- The trees of all errands and the totals { cost, unpriced } of what has to be
-- bought: the merchant price and the number of items without one.
function Errands.Tree()
    local roots, pool, path = {}, {}, {}
    local totals = { cost = 0, unpriced = 0 }
    if not ns.characterScope then
        return roots, totals
    end

    local known = ns.characterDB.meta.recipesKnown
    local list = entries()
    local nodes = {}
    for priority = 1, 3 do
        for index, errand in ipairs(list) do
            if priorityOf(errand) == priority then
                local depth = (errand.q or errand.g) and 1 or 0
                nodes[index] = errandNode(errand, depth, known, pool, path, totals)
            end
        end
    end

    local groups = {}
    for index, errand in ipairs(list) do
        local questID, groupID = errand.q, errand.g
        local node = nodes[index]
        node.errand = errand
        if questID or groupID then
            local key = questID and "quest:" .. questID or "group:" .. groupID
            local group = groups[key]
            if not group then
                group = groupNode(questID, groupID)
                groups[key] = group
                roots[#roots + 1] = group
            end
            group.children[#group.children + 1] = node
            group.need = group.need + 1
            if node.missing == 0 then
                group.have = group.have + 1
            end
            group.missing = group.need - group.have
        else
            roots[#roots + 1] = node
        end
    end

    return roots, totals
end

-- Quests accepted while the option is on, until their objectives are read.
local accepted = {}

local function addAccepted()
    ns.Services.Quests.ScanLog()
    ns.Services.QuestItems.ScanLog()
    for questID in pairs(accepted) do
        if C_QuestLog.IsOnQuest(questID) and not Errands.HasQuest(questID) and #Errands.QuestNeeds(questID) > 0 then
            Errands.AddQuest(questID)
        end
    end
    wipe(accepted)
end

ns.On("QUEST_ACCEPTED", Errands, function(_, questID)
    if not ns.characterDB or not ns.db.options.autoQuestErrands or Compat.IsSecret(questID) then
        return
    end

    accepted[questID] = true
    ns.Debounce("errand-accept", ACCEPT_DELAY, addAccepted)
end)

-- A quest turned in or abandoned takes its errands with it.
ns.On("QUEST_REMOVED", Errands, function(_, questID)
    if ns.characterDB and not Compat.IsSecret(questID) and Errands.HasQuest(questID) then
        Errands.RemoveQuest(questID)
    end
end)
