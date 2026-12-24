local _, ns = ...

-- Account-wide compendium. Entry keys are short because every item is stored
-- once: n = name, q = quality, f = total finds across all characters, s / sb = when
-- and by whom it was added, l / lb = the same for the last find.
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec

local EMPTY = {}
local sourceIndex
local vendorIndex
local questIndex
local handoverIndex
local recipeIndex
local neededIndex
local nameIndex

local function store()
    return ns.itemsDB and ns.itemsDB.items
end

-- Writes the find into every scope and refreshes the name and quality of known
-- items. Chat and debug output follow the character
-- scope, so they report what this character discovered. With `silent` the caller
-- announces new items itself.
function Items.Record(itemID, name, quality, quantity, silent)
    if not ns.IsRecording("items") then
        return
    end

    local renamed, added = false, false
    local now = time()
    local who = ns.Compat.PlayerFullName()
    for _, scope in ipairs(ns.recordScopes) do
        local items = scope.items.items
        local entry = items[itemID]
        if not entry then
            entry = { f = 0, s = now, sb = who }
            items[itemID] = entry
            added = true
            if scope.character and not silent then
                ns.Announce(ns.L["New item"], name or ns.L["Item #%d"]:format(itemID), ns.ChatColors.item)
            end
        end
        if scope.character and quantity > 0 then
            ns.Debug(
                ns.L["Items"],
                ("%s x%d"):format(name or ns.L["Item #%d"]:format(itemID), quantity),
                ns.ChatColors.item
            )
        end

        entry.f = entry.f + quantity
        if quantity > 0 then
            entry.l = now
            entry.lb = who
        end
        if name and entry.n ~= name then
            entry.n = name
            renamed = true
        end
        entry.q = quality or entry.q
    end

    -- Active quests find their items by name, so a new name can be a match.
    if renamed then
        ns.Services.QuestItems.RequestScan()
    end

    -- A new recipe item lists the recipe it teaches as seen.
    if (added or renamed) and ns.Compat.ItemClass(itemID) == Enum.ItemClass.Recipe then
        if ns.Services.Recipes.AdoptForItem(itemID, name or Items.Name(itemID)) then
            ns.DataChanged()
        end
    end
end

-- Name of the world object the item was gathered from, e.g. an herb node.
function Items.SetSource(itemID, sourceName)
    if not sourceName or not ns.IsRecording("items") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.items.items[itemID]
        if entry then
            entry.o = sourceName
        end
    end
end

-- Name from the compendium, or from the client when the item is not recorded.
-- Uncached items request their data and return nil until it arrives.
function Items.Name(itemID)
    local item = Items.Get(itemID)
    if item and item.n then
        return item.n
    end

    local info = ns.Compat.ItemInfo(itemID)
    return info and info.name or nil
end

function Items.Get(itemID)
    local items = store()
    return items and items[itemID] or nil
end

-- Whether the player cannot use the item, kept until the level or the skills
-- change. Nil while the client has not loaded the item; that answer is not kept.
local unusable = {}

function Items.IsUnusable(itemID)
    local known = unusable[itemID]
    if known ~= nil then
        return known
    end

    known = ns.Compat.ItemUnusable(itemID)
    unusable[itemID] = known
    return known
end

local function forgetUsability()
    wipe(unusable)
end

ns.On("PLAYER_LEVEL_UP", Items, forgetUsability)
ns.On("SKILL_LINES_CHANGED", Items, forgetUsability)

function Items.Count()
    local items = store()
    if not items then
        return 0
    end

    local count = 0
    for _ in pairs(items) do
        count = count + 1
    end

    return count
end

-- Comparators return true when left comes before right. Ties fall back to the
-- item id, so the order is stable across rebuilds.
local SORTS = {
    name_asc = function(items, left, right)
        local leftName, rightName = items[left].n or "", items[right].n or ""
        if leftName ~= rightName then
            return leftName < rightName
        end
        return left < right
    end,
    name_desc = function(items, left, right)
        local leftName, rightName = items[left].n or "", items[right].n or ""
        if leftName ~= rightName then
            return leftName > rightName
        end
        return left < right
    end,
    newest = function(items, left, right)
        local leftSeen, rightSeen = items[left].s or 0, items[right].s or 0
        if leftSeen ~= rightSeen then
            return leftSeen > rightSeen
        end
        return left < right
    end,
    finds = function(items, left, right)
        local leftFinds, rightFinds = items[left].f or 0, items[right].f or 0
        if leftFinds ~= rightFinds then
            return leftFinds > rightFinds
        end
        return left < right
    end,
    quality = function(items, left, right)
        local leftQuality, rightQuality = items[left].q or -1, items[right].q or -1
        if leftQuality ~= rightQuality then
            return leftQuality > rightQuality
        end
        return left < right
    end,
}

function Items.SortedIDs(out, mode)
    local items = store()
    if not items then
        return wipe(out)
    end

    local comparator = SORTS[mode] or SORTS.name_asc
    return ns.Util.CachedSort("items:" .. tostring(mode), items, out, function(sorted)
        for itemID in pairs(items) do
            sorted[#sorted + 1] = itemID
        end
        table.sort(sorted, function(left, right)
            return comparator(items, left, right)
        end)
        return sorted
    end)
end

local function buildSourceIndex()
    local index = {}
    local mobs = ns.bestiaryDB and ns.bestiaryDB.mobs
    if not mobs then
        return index
    end

    for creatureID, mob in pairs(mobs) do
        if mob.loot then
            for itemID in pairs(LootCodec.Decode(mob.loot)) do
                local list = index[itemID]
                if not list then
                    list = {}
                    index[itemID] = list
                end
                list[#list + 1] = creatureID
            end
        end
    end

    return index
end

-- Creature ids that have dropped the item for this character. Computed on
-- demand and not stored, so the SavedVariables stay free of derived data.
function Items.Sources(itemID)
    if not sourceIndex then
        sourceIndex = buildSourceIndex()
    end

    return sourceIndex[itemID] or EMPTY
end

local function buildVendorIndex()
    local index = {}
    local bestiary = ns.bestiaryDB
    if not bestiary then
        return index
    end

    for _, creatures in ipairs({ bestiary.mobs, bestiary.npcs }) do
        for creatureID, creature in pairs(creatures) do
            if creature.vendor then
                local stock = ns.Services.Vendor.Stock(creature.vendor.stock)
                for offerIndex = 1, #stock do
                    local offer = stock[offerIndex]
                    local offers = index[offer.itemID]
                    if not offers then
                        offers = {}
                        index[offer.itemID] = offers
                    end
                    offers[#offers + 1] = {
                        creatureID = creatureID,
                        price = offer.price,
                        available = offer.available,
                    }
                end
            end
        end
    end

    return index
end

-- Merchants that sell the item, with their prices and stock. Derived on demand.
function Items.Vendors(itemID)
    if not vendorIndex then
        vendorIndex = buildVendorIndex()
    end

    return vendorIndex[itemID] or EMPTY
end

-- Index lists are sorted so their order does not depend on pairs().
local function byQuestID(left, right)
    return left.questID < right.questID
end

local function byItemID(left, right)
    return left.itemID < right.itemID
end

-- Items of a quest record field ("itemID:count,...") by item id.
local function buildQuestIndex(field)
    local index = {}
    local quests = ns.charDB and ns.charDB.quests
    if not quests then
        return index
    end

    for questID, quest in pairs(quests) do
        for itemID, count in pairs(LootCodec.Decode(quest[field])) do
            local list = index[itemID]
            if not list then
                list = {}
                index[itemID] = list
            end
            list[#list + 1] = { questID = questID, count = count }
        end
    end

    for _, list in pairs(index) do
        table.sort(list, byQuestID)
    end

    return index
end

-- Quests whose turn-in rewarded the item, with the amount gained per character.
function Items.Quests(itemID)
    if not questIndex then
        questIndex = buildQuestIndex("items")
    end

    return questIndex[itemID] or EMPTY
end

-- Quests that handed the item over on accepting, with the amount per quest.
function Items.HandedOverBy(itemID)
    if not handoverIndex then
        handoverIndex = buildQuestIndex("p")
    end

    return handoverIndex[itemID] or EMPTY
end

-- Where the item comes from, in priority order: an item sold by a merchant is
-- "vendor" even when a mob also drops it. Quest items are always "questitem".
function Items.Origin(itemID)
    if ns.Services.QuestItems.Kind(itemID) == "item" then
        return "questitem"
    elseif #Items.Vendors(itemID) > 0 then
        return "vendor"
    elseif #Items.Quests(itemID) > 0 then
        return "quest"
    elseif #Items.Sources(itemID) > 0 then
        return "loot"
    end

    return "other"
end

local function buildNeededIndex()
    local index = {}
    for itemID, item in pairs(store() or EMPTY) do
        for questID, count in pairs(LootCodec.Decode(item.u)) do
            local list = index[questID]
            if not list then
                list = {}
                index[questID] = list
            end
            list[#list + 1] = { itemID = itemID, count = count }
        end
    end

    for _, list in pairs(index) do
        table.sort(list, byItemID)
    end

    return index
end

-- Items a quest asks for, as far as they are known, as { itemID, count }.
function Items.NeededFor(questID)
    if not neededIndex then
        neededIndex = buildNeededIndex()
    end

    return neededIndex[questID] or EMPTY
end

local function buildRecipeIndex()
    local index = {}
    local recipes = ns.recipesDB and ns.recipesDB.recipes
    if not recipes then
        return index
    end

    for recipeID, recipe in pairs(recipes) do
        for itemID in pairs(LootCodec.Decode(recipe.r)) do
            local list = index[itemID]
            if not list then
                list = {}
                index[itemID] = list
            end
            list[#list + 1] = recipeID
        end
    end

    return index
end

-- Recipes that use the item as a reagent. Derived on demand, never stored.
function Items.Recipes(itemID)
    if not recipeIndex then
        recipeIndex = buildRecipeIndex()
    end

    return recipeIndex[itemID] or EMPTY
end

-- Any data change can alter mob loot, stock, quest rewards or recipes, so derived indexes are rebuilt lazily.
-- The recorded item of that name, for texts such as quest objectives that name
-- an item without its id. The lowest id wins.
function Items.ByName(name)
    if not nameIndex then
        nameIndex = {}
        for itemID, item in pairs(store() or EMPTY) do
            local known = item.n and nameIndex[item.n]
            if item.n and (not known or itemID < known) then
                nameIndex[item.n] = itemID
            end
        end
    end

    return nameIndex[name]
end

ns.OnDataChanged(Items, function()
    sourceIndex = nil
    vendorIndex = nil
    questIndex = nil
    handoverIndex = nil
    recipeIndex = nil
    neededIndex = nil
    nameIndex = nil
end)

local function firstFoundAt(item)
    return item.s
end

function Items.Newest(limit)
    return ns.Util.CollectTop({}, store(), limit, firstFoundAt)
end
