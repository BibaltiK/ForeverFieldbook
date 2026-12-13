local _, ns = ...

-- Recipes are recorded only when the player opens a profession window. The
-- reagents and the result come from the recipe schematic; the learned state is
-- kept per character.
local Recipes = ns.Services.Recipes
local LootCodec = ns.Services.LootCodec
local Compat = ns.Compat
local Colors = ns.ChatColors

local MAX_RECIPES = 2000

local function professionName()
    local info = C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local name = type(info) == "table" and info.professionName or nil
    if type(name) ~= "string" or Compat.IsSecret(name) then
        return nil
    end

    return name
end

local function reagentsText(schematic)
    local text
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local reagent = slot.reagents and slot.reagents[1]
        local quantity = slot.quantityRequired
        if reagent and reagent.itemID and quantity and quantity > 0 then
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

function Recipes.Capture()
    if not ns.recipesDB or not ns.characterDB or not C_TradeSkillUI or not C_TradeSkillUI.GetAllRecipeIDs then
        return
    end

    local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
    if type(recipeIDs) ~= "table" then
        return
    end

    local profession = professionName()
    local recipes = ns.recipesDB.recipes
    local known = ns.characterDB.meta.recipesKnown
    local captured = 0

    for index = 1, math.min(#recipeIDs, MAX_RECIPES) do
        local recipeID = recipeIDs[index]
        local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
        if type(schematic) == "table" and schematic.outputItemID then
            local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
            local entry = recipes[recipeID] or { s = time() }
            entry.n = recipeName(info, schematic)
            entry.p = profession
            entry.o = schematic.outputItemID
            entry.r = reagentsText(schematic)
            recipes[recipeID] = entry

            if type(info) == "table" and info.learned == true then
                known[recipeID] = true
            end
            captured = captured + 1
        end
    end

    if captured > 0 then
        ns.Debug(ns.L["Recipes"], ns.L["%d recipes"]:format(captured), Colors.item)
        ns.DataChanged()
    end
end

-- The date a recipe was learned by this character, or first recorded otherwise.
local function addedAt(recipe, recipeID)
    return ns.characterDB.meta.recipesLearned[recipeID] or recipe.s
end

function Recipes.Newest(limit)
    return ns.Util.CollectTop({}, ns.recipesDB and ns.recipesDB.recipes, limit, addedAt)
end

ns.On("NEW_RECIPE_LEARNED", Recipes, function(_, recipeID)
    if not ns.characterDB or not recipeID or Compat.IsSecret(recipeID) then
        return
    end

    local meta = ns.characterDB.meta
    meta.recipesKnown[recipeID] = true
    meta.recipesLearned[recipeID] = time()
    ns.DataChanged()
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
