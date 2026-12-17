local _, ns = ...

-- Recipes are recorded when the player opens a profession window or learns one.
-- The client lists every recipe of the profession there, so each scope keeps
-- only learned ones, those whose recipe item is in its own compendium and those
-- an open quest names as objective. All listed recipes also go to a catalog of
-- the account, from which a quest takes its recipe later without the window. The
-- reagents and the result come from the recipe schematic; the learned state is
-- kept per character. Entry keys: n = name, p = profession, o = result item,
-- r = reagents, s = when it was recorded, t = learned from a trainer.
local Recipes = ns.Services.Recipes
local LootCodec = ns.Services.LootCodec
local Compat = ns.Compat
local Colors = ns.ChatColors

local MAX_RECIPES = 2000
local EMPTY = {}

-- What a recipe item says about where it comes from, by Items.Origin.
local ITEM_SOURCES = {
    vendor = "Recipe from a merchant",
    loot = "Recipe from loot",
    quest = "Recipe from a quest",
    questitem = "Recipe item",
    other = "Recipe item",
}

local trainerOpen = false
-- Recipe items of the active scope by the name of their recipe; derived.
local activeRecipeItems
-- Recipes of the active scope by their name and the name of their result; derived.
local recipesByName

-- The profession of the window still names the previously opened one while the
-- window opens, so it is looked up for each recipe.
local function professionName(recipeID)
    local info = C_TradeSkillUI.GetProfessionInfoByRecipeID(recipeID)
    if type(info) ~= "table" then
        return nil
    end

    local name = info.parentProfessionName or info.professionName
    if type(name) ~= "string" or Compat.IsSecret(name) or name == "" then
        return nil
    end

    return name
end

-- The recipe items of `items` by the name of the recipe they teach. Those items
-- are named "<kind>: <recipe>", e.g. "Recipe: Smoked Sagefish". The lowest item
-- id wins, so the result does not depend on pairs().
local function recipeItems(items)
    local found = {}
    for itemID, item in pairs(items) do
        local name = item.n and item.n:match("^[^:]+:%s*(.+)$")
        if name and (not found[name] or itemID < found[name]) and Compat.ItemClass(itemID) == Enum.ItemClass.Recipe then
            found[name] = itemID
        end
    end

    return found
end

-- Retail recipes also have slots for optional and finishing reagents.
local function isRequiredSlot(slot)
    return slot.required or slot.reagentType == Enum.CraftingReagentType.Basic
end

local function reagentsText(schematic)
    local text
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local reagent = slot.reagents and slot.reagents[1]
        local quantity = slot.quantityRequired
        if isRequiredSlot(slot) and reagent and reagent.itemID and quantity and quantity > 0 then
            text = LootCodec.Add(text, reagent.itemID, quantity)
        end
    end

    return text
end

local function recipeName(info, schematic)
    local name = type(info) == "table" and info.name or nil
    if type(name) ~= "string" or Compat.IsSecret(name) then
        name = schematic.name
    end
    if type(name) ~= "string" or Compat.IsSecret(name) then
        return nil
    end

    return name
end

function Recipes.Count()
    local recipes = ns.recipesDB and ns.recipesDB.recipes
    if not recipes then
        return 0
    end

    local count = 0
    for _ in pairs(recipes) do
        count = count + 1
    end

    return count
end

-- The fields every scope stores for the recipe, or nil without a result item.
local function readRecipe(recipeID, info)
    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
    if type(schematic) ~= "table" or not schematic.outputItemID then
        return nil
    end

    return {
        n = recipeName(info, schematic),
        p = professionName(recipeID),
        o = schematic.outputItemID,
        r = reagentsText(schematic),
    }
end

local function store(scope, recipeID, read, now)
    local recipes = scope.recipes.recipes
    local entry = recipes[recipeID] or { s = now }
    entry.n = read.n
    entry.p = read.p or entry.p
    entry.o = read.o
    entry.r = read.r
    recipes[recipeID] = entry
    return entry
end

-- Objectives of the quests not handed in yet, by their text.
local function openObjectives()
    local names = {}
    for _, scope in ipairs(ns.recordScopes) do
        for _, quest in pairs(scope.bundle.quests) do
            if (quest.turnins or 0) == 0 then
                for _, objective in ipairs(quest.o or EMPTY) do
                    names[objective.text] = true
                end
            end
        end
    end

    return names
end

-- Takes the catalog recipes that open quests name, by the recipe or the
-- recorded name of its result, into every scope, so their objectives link them
-- although they are neither learned nor have a recorded recipe item. Returns
-- whether one was new.
function Recipes.AdoptForQuests()
    if not ns.IsRecording() or not ns.sharedDB then
        return false
    end

    local objectives = openObjectives()
    if next(objectives) == nil then
        return false
    end

    local now = time()
    local adopted = false
    for recipeID, entry in pairs(ns.sharedDB.recipeCatalog) do
        local result = entry and entry.o and ns.Services.Items.Get(entry.o)
        if entry and (objectives[entry.n] or (result and objectives[result.n])) then
            for _, scope in ipairs(ns.recordScopes) do
                if not scope.recipes.recipes[recipeID] then
                    store(scope, recipeID, entry, now)
                    adopted = true
                end
            end
        end
    end

    return adopted
end

function Recipes.Capture()
    if
        not ns.IsRecording()
        or not ns.recipesDB
        or not ns.characterDB
        or not C_TradeSkillUI
        or not C_TradeSkillUI.GetAllRecipeIDs
    then
        return
    end

    -- The learned state of a linked or guild profession belongs to someone else.
    if C_TradeSkillUI.IsTradeSkillLinked() or C_TradeSkillUI.IsTradeSkillGuild() then
        return
    end

    local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
    if type(recipeIDs) ~= "table" then
        return
    end

    local scopes = ns.recordScopes
    local known = ns.characterDB.meta.recipesKnown
    local found = {}
    for index, scope in ipairs(scopes) do
        found[index] = recipeItems(scope.items.items)
    end
    local catalog = ns.sharedDB.recipeCatalog
    local now = time()
    local captured = 0

    for index = 1, math.min(#recipeIDs, MAX_RECIPES) do
        local recipeID = recipeIDs[index]
        local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if type(info) == "table" then
            local learned = info.learned == true
            local name = not Compat.IsSecret(info.name) and info.name or ""
            local read
            -- Each recipe is read for the catalog once, false without a result;
            -- recorded ones are read on every visit.
            if catalog[recipeID] == nil then
                read = readRecipe(recipeID, info)
                catalog[recipeID] = read or false
            end
            local stored = false
            for scopeIndex, scope in ipairs(scopes) do
                -- A recorded recipe is refreshed even if only another character knows it.
                if learned or scope.recipes.recipes[recipeID] or found[scopeIndex][name] then
                    read = read or readRecipe(recipeID, info)
                    if read then
                        store(scope, recipeID, read, now)
                        stored = true
                    end
                end
            end
            if stored then
                if learned then
                    known[recipeID] = true
                end
                captured = captured + 1
            end
        end
    end

    local adopted = Recipes.AdoptForQuests()
    if captured > 0 or adopted then
        ns.Debug(ns.L["Recipes"], ns.L["%d recipes"]:format(captured), Colors.item)
        ns.DataChanged()
    end
end

-- The date a recipe was learned by this character, or first recorded otherwise.
function Recipes.AddedAt(recipe, recipeID)
    return ns.characterDB.meta.recipesLearned[recipeID] or recipe.s
end

-- The recipe item that teaches the recipe, as recorded in the active mode.
function Recipes.SourceItem(recipe)
    if not recipe.n then
        return nil
    end

    if not activeRecipeItems then
        activeRecipeItems = recipeItems(ns.itemsDB and ns.itemsDB.items or EMPTY)
    end

    return activeRecipeItems[recipe.n]
end

-- "trainer", "item" with the recipe item, or nil when the source is unknown, for
-- example for a recipe learned before the recording.
function Recipes.Source(recipe)
    if recipe.t then
        return "trainer"
    end

    local itemID = Recipes.SourceItem(recipe)
    if itemID then
        return "item", itemID
    end

    return nil
end

-- Short text of the source, e.g. "Trainer" or "Recipe from a merchant".
function Recipes.SourceText(recipe)
    local kind, itemID = Recipes.Source(recipe)
    if kind == "trainer" then
        return ns.L["Trainer"]
    elseif kind == "item" then
        return ns.L[ITEM_SOURCES[ns.Services.Items.Origin(itemID)]]
    end

    return ns.L["Unknown source"]
end

-- A learned recipe wins over one only seen, then the lower id.
local function better(recipeID, other, known)
    if not other then
        return true
    end
    if (known[recipeID] == true) ~= (known[other] == true) then
        return known[recipeID] == true
    end

    return recipeID < other
end

local function buildRecipesByName()
    local index = {}
    local known = ns.characterDB.meta.recipesKnown
    local function add(name, recipeID)
        if name and better(recipeID, index[name], known) then
            index[name] = recipeID
        end
    end

    for recipeID, recipe in pairs(ns.recipesDB.recipes) do
        add(recipe.n, recipeID)
        add(recipe.o and ns.Services.Items.Name(recipe.o), recipeID)
    end

    return index
end

-- The recorded recipe named so or making an item named so, for texts such as
-- quest objectives that name an item without its id.
function Recipes.ForName(name)
    if not ns.recipesDB or not name then
        return nil
    end
    if not recipesByName then
        recipesByName = buildRecipesByName()
    end

    return recipesByName[name]
end

function Recipes.Newest(limit)
    return ns.Util.CollectTop({}, ns.recipesDB and ns.recipesDB.recipes, limit, Recipes.AddedAt)
end

ns.On("NEW_RECIPE_LEARNED", Recipes, function(_, recipeID)
    if not ns.IsRecording() or not ns.characterDB or not recipeID or Compat.IsSecret(recipeID) then
        return
    end

    local now = time()
    local meta = ns.characterDB.meta
    meta.recipesKnown[recipeID] = true
    meta.recipesLearned[recipeID] = now
    local read = readRecipe(recipeID, C_TradeSkillUI.GetRecipeInfo(recipeID))
    if read then
        for _, scope in ipairs(ns.recordScopes) do
            local entry = store(scope, recipeID, read, now)
            if trainerOpen then
                entry.t = true
            end
        end
    end
    ns.DataChanged()
end)

ns.On("TRAINER_SHOW", Recipes, function()
    trainerOpen = true
end)

ns.On("TRAINER_CLOSED", Recipes, function()
    trainerOpen = false
end)

ns.OnDataChanged(Recipes, function()
    activeRecipeItems = nil
    recipesByName = nil
end)

ns.On("TRADE_SKILL_SHOW", Recipes, function()
    Recipes.Capture()
end)

-- Item names arrive asynchronously; the recipe views are rebuilt once they do.
ns.On("GET_ITEM_INFO_RECEIVED", Recipes, function()
    ns.Debounce("recipe-items", 0.3, function()
        ns.DataChanged()
    end)
end)
