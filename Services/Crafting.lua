local _, ns = ...

-- What the player crafted: one record per recipe with the number of crafts (c),
-- the items they made (q), the result item (o), the crafts per character (by),
-- the skill (sk) and difficulty (d) of the last craft, and the crafts that raised
-- the skill (ups) with the skill they reached last (upAt). Name, profession and
-- reagents come from the recipe of the same id.
local Crafting = ns.Services.Crafting
local Compat = ns.Compat
local AuctionPrices = ns.Services.AuctionPrices
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec
local Search = ns.Services.Search

local EMPTY = {}
-- Seconds a craft waits for its result before the least amount of its recipe is
-- counted. Some recipes or clients report no result.
local RESULT_WAIT = 2
-- Seconds after a craft in which a higher skill counts as its skill-up.
local SKILL_WINDOW = 5

-- The last craft as { recipeID, at, profession, skill }.
local lastCraft
-- Crafts of each recipe that still wait for their result.
local waiting = {}
-- When a result came before its craft, by recipe and GetTime().
local earlyResult = {}
-- Items made by result item as { made, characters }; derived.
local outputIndex

local function store()
    return ns.charDB and ns.charDB.crafting
end

function Crafting.Get(recipeID)
    local crafted = store()
    return crafted and crafted[recipeID] or nil
end

function Crafting.Name(recipeID)
    local recipe = ns.recipesDB and ns.recipesDB.recipes[recipeID]
    return recipe and recipe.n or (ns.L["Recipe #%d"]):format(recipeID)
end

local function professionSkill(name)
    if not name then
        return nil
    end

    for _, profession in ipairs(Compat.Professions()) do
        if profession.name == name then
            return profession.skill
        end
    end

    return nil
end

local function changed()
    ns.Debounce("crafting", 0.5, ns.DataChanged)
end

-- The record of the recipe in a scope, made on its first craft or result.
local function entryFor(scope, recipeID, now)
    local crafted = scope.bundle.crafting
    local entry = crafted[recipeID]
    if not entry then
        entry = { c = 0, q = 0, firstSeen = now, by = {} }
        crafted[recipeID] = entry
    end

    entry.lastSeen = now
    return entry
end

local function addItems(recipeID, itemID, quantity)
    local now = time()
    for _, scope in ipairs(ns.recordScopes) do
        local entry = entryFor(scope, recipeID, now)
        entry.q = entry.q + quantity
        entry.o = itemID
    end

    ns.Debug(ns.L["Professions"], ("%s x%d"):format(Crafting.Name(recipeID), quantity), ns.ChatColors.item)
    changed()
end

-- Counts the least amount of the recipe when the craft reported no result.
local function creditWithoutResult(recipeID)
    if (waiting[recipeID] or 0) == 0 then
        return
    end

    waiting[recipeID] = waiting[recipeID] - 1
    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
    if type(schematic) == "table" and schematic.outputItemID and schematic.quantityMin > 0 then
        addItems(recipeID, schematic.outputItemID, schematic.quantityMin)
    end
end

local function recordCraft(recipeID)
    local recipe = ns.characterScope.recipes.recipes[recipeID]
    local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
    local difficulty = type(info) == "table" and info.relativeDifficulty or nil
    if Compat.IsSecret(difficulty) then
        difficulty = nil
    end

    local profession = recipe and recipe.p
    local skill = professionSkill(profession)
    local who = Compat.PlayerFullName() or ns.L["Unknown player"]
    local now = time()
    for _, scope in ipairs(ns.recordScopes) do
        local entry = entryFor(scope, recipeID, now)
        entry.c = entry.c + 1
        entry.by[who] = (entry.by[who] or 0) + 1
        entry.sk = skill or entry.sk
        entry.d = difficulty or entry.d
    end

    local castAt = GetTime()
    lastCraft = { recipeID = recipeID, at = castAt, profession = profession, skill = skill }
    local early = earlyResult[recipeID]
    earlyResult[recipeID] = nil
    if not early or castAt - early > RESULT_WAIT then
        waiting[recipeID] = (waiting[recipeID] or 0) + 1
        C_Timer.After(RESULT_WAIT, function()
            creditWithoutResult(recipeID)
        end)
    end
    changed()
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", Crafting, function(_, unit, _, spellID)
    if Compat.IsSecret(unit) or unit ~= "player" or Compat.IsSecret(spellID) or not ns.IsRecording("crafting") then
        return
    end

    -- Recipe ids are the ids of their spells; only known recipes can be crafted.
    if ns.characterDB.meta.recipesKnown[spellID] then
        recordCraft(spellID)
    end
end)

-- The recipe of this character that makes the item, the lowest id first.
function Crafting.KnownRecipeFor(itemID)
    local found
    local known = ns.characterDB.meta.recipesKnown
    for recipeID, recipe in pairs(ns.characterScope.recipes.recipes) do
        if recipe.o == itemID and known[recipeID] and (not found or recipeID < found) then
            found = recipeID
        end
    end

    return found
end

-- The recipe of the last craft when it makes the item, otherwise a known one.
local function recipeForOutput(itemID)
    if lastCraft then
        local recipe = ns.characterScope.recipes.recipes[lastCraft.recipeID]
        if recipe and recipe.o == itemID then
            return lastCraft.recipeID
        end
    end

    return Crafting.KnownRecipeFor(itemID)
end

-- Holds the amount of the result, including extra items of multicraft. It names
-- no recipe, so the result item tells which one it was.
ns.On("TRADE_SKILL_ITEM_CRAFTED_RESULT", Crafting, function(_, data)
    if type(data) ~= "table" or not ns.IsRecording("crafting") or data.isEnchant == true then
        return
    end

    local itemID, quantity = data.itemID, data.quantity
    if Compat.IsSecret(itemID) or Compat.IsSecret(quantity) or not itemID or itemID == 0 then
        return
    end
    if not quantity or quantity <= 0 then
        return
    end

    local recipeID = recipeForOutput(itemID)
    if not recipeID then
        return
    end

    if (waiting[recipeID] or 0) > 0 then
        waiting[recipeID] = waiting[recipeID] - 1
    else
        earlyResult[recipeID] = GetTime()
    end
    addItems(recipeID, itemID, quantity)
end)

-- A skill that rose right after a craft was raised by it.
ns.On("SKILL_LINES_CHANGED", Crafting, function()
    local craft = lastCraft
    if not craft or not craft.skill or GetTime() - craft.at > SKILL_WINDOW or not ns.IsRecording("crafting") then
        return
    end

    local skill = professionSkill(craft.profession)
    if not skill or skill <= craft.skill then
        return
    end

    craft.skill = skill
    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.bundle.crafting[craft.recipeID]
        if entry then
            entry.ups = (entry.ups or 0) + 1
            entry.upAt = skill
            entry.sk = skill
        end
    end
    changed()
end)

local function buildOutputIndex()
    local index = {}
    for _, entry in pairs(store() or EMPTY) do
        if entry.o and entry.q > 0 then
            local made = index[entry.o]
            if not made then
                made = { made = 0, by = {}, characters = 0 }
                index[entry.o] = made
            end
            made.made = made.made + entry.q
            for who in pairs(entry.by) do
                if not made.by[who] then
                    made.by[who] = true
                    made.characters = made.characters + 1
                end
            end
        end
    end

    return index
end

-- How many of the item were crafted and by how many characters.
function Crafting.CountFor(itemID)
    if not outputIndex then
        outputIndex = buildOutputIndex()
    end

    local made = outputIndex[itemID]
    if not made then
        return 0, 0
    end

    return made.made, made.characters
end

ns.OnDataChanged(Crafting, function()
    outputIndex = nil
end)

-- The characters that crafted the recipe as { name, count }, most crafts first.
function Crafting.Characters(entry)
    local list = {}
    for who, count in pairs(entry.by) do
        list[#list + 1] = { name = who, count = count }
    end

    table.sort(list, function(left, right)
        if left.count ~= right.count then
            return left.count > right.count
        end
        return left.name < right.name
    end)

    return list
end

-- The learned professions as { name, icon, skill, max, known, crafts } with the
-- known recipes and the crafts of each.
function Crafting.ProfessionSummary()
    local professions = Compat.Professions()
    local byName = {}
    for _, profession in ipairs(professions) do
        profession.known = 0
        profession.crafts = 0
        byName[profession.name] = profession
    end

    local recipes = ns.recipesDB and ns.recipesDB.recipes or EMPTY
    for recipeID, known in pairs(ns.characterDB.meta.recipesKnown) do
        local recipe = known == true and recipes[recipeID]
        local profession = recipe and byName[recipe.p]
        if profession then
            profession.known = profession.known + 1
        end
    end
    for recipeID, entry in pairs(store() or EMPTY) do
        local recipe = recipes[recipeID]
        local profession = recipe and byName[recipe.p]
        if profession then
            profession.crafts = profession.crafts + entry.c
        end
    end

    return professions
end

-- Items made per craft: the average so far, or one for a recipe with a result.
function Crafting.Yield(entry, recipe)
    if entry and entry.c > 0 then
        return entry.q / entry.c
    end

    return recipe and recipe.o and 1 or 0
end

-- The merchant offer of an item with the lowest known price, or nil.
function Crafting.CheapestOffer(itemID)
    local cheapest
    for _, offer in ipairs(Items.Vendors(itemID)) do
        if offer.price and offer.price > 0 and (not cheapest or offer.price < cheapest.price) then
            cheapest = offer
        end
    end

    return cheapest
end

local function merchantPrice(itemID)
    local offer = Crafting.CheapestOffer(itemID)
    return offer and offer.price
end

-- Price of the reagents of `times` crafts at merchants, and the number of
-- reagents without a known price.
function Crafting.Cost(recipe, times)
    local cost, unpriced = 0, 0
    for itemID, count in pairs(LootCodec.Decode(recipe.r)) do
        local price = merchantPrice(itemID)
        if price then
            cost = cost + price * count * times
        else
            unpriced = unpriced + 1
        end
    end

    return cost, unpriced
end

-- What `items` of the result fetch from a merchant, or nil when unknown.
function Crafting.Value(recipe, items)
    local price = recipe.o and Compat.SellPrice(recipe.o)
    if not price then
        return nil
    end

    return math.floor(price * items + 0.5)
end

-- What `items` of the result fetch at the auction house, before its cut, from
-- the price addon the player uses: the copper, then the source, age and
-- whole-days flag of AuctionPrices.Get. Nil when no price addon knows the result.
function Crafting.AuctionValue(recipe, items)
    local price, source, age, wholeDays = AuctionPrices.Get(recipe.o)
    if not price then
        return nil
    end

    return math.floor(price * items + 0.5), source, age, wholeDays
end

-- Finds a recipe by its name, its result or a reagent.
function Crafting.Matches(recipe, recipeID, needle)
    if Search.Matches(recipe and recipe.n or tostring(recipeID), needle) then
        return true
    end
    if not recipe then
        return false
    end
    if recipe.o and Search.Matches(Items.Name(recipe.o), needle) then
        return true
    end

    for itemID in pairs(LootCodec.Decode(recipe.r)) do
        if Search.Matches(Items.Name(itemID), needle) then
            return true
        end
    end

    return false
end
