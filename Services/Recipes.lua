local _, ns = ...

-- Recipes are recorded when the player opens a profession window or learns one.
-- The client lists every recipe of the profession there, so only learned ones
-- and those whose recipe item is in the compendium are kept. The reagents and
-- the result come from the recipe schematic; the learned state is kept per
-- character.
local Recipes = ns.Services.Recipes
local LootCodec = ns.Services.LootCodec
local Compat = ns.Compat
local Colors = ns.ChatColors

local MAX_RECIPES = 2000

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

-- Names of the recipes taught by the recipe items in the compendium. Those
-- items are named "<kind>: <recipe>", e.g. "Recipe: Smoked Sagefish".
local function foundRecipeNames()
    local names = {}
    for itemID, item in pairs(ns.accountItemsDB.items) do
        local name = item.n and item.n:match("^[^:]+:%s*(.+)$")
        if name then
            if ns.Compat.ItemClass(itemID) == Enum.ItemClass.Recipe then
                names[name] = true
            end
        end
    end

    return names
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

-- Stores the recipe when it has a result item. Returns whether it was stored.
local function record(recipeID, info)
    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
    if type(schematic) ~= "table" or not schematic.outputItemID then
        return false
    end

    local recipes = ns.recipesDB.recipes
    local entry = recipes[recipeID] or { s = time() }
    entry.n = recipeName(info, schematic)
    entry.p = professionName(recipeID) or entry.p
    entry.o = schematic.outputItemID
    entry.r = reagentsText(schematic)
    recipes[recipeID] = entry
    return true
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

    local recipes = ns.recipesDB.recipes
    local known = ns.characterDB.meta.recipesKnown
    local found = foundRecipeNames()
    local captured = 0

    for index = 1, math.min(#recipeIDs, MAX_RECIPES) do
        local recipeID = recipeIDs[index]
        local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if type(info) == "table" then
            local learned = info.learned == true
            -- A recorded recipe is refreshed even if only another character knows it.
            local wanted = learned or recipes[recipeID] or (not Compat.IsSecret(info.name) and found[info.name or ""])
            if wanted and record(recipeID, info) then
                if learned then
                    known[recipeID] = true
                end
                captured = captured + 1
            end
        end
    end

    if captured > 0 then
        ns.Debug(ns.L["Recipes"], ns.L["%d recipes"]:format(captured), Colors.item)
        ns.DataChanged()
    end
end

-- The date a recipe was learned by this character, or first recorded otherwise.
function Recipes.AddedAt(recipe, recipeID)
    return ns.characterDB.meta.recipesLearned[recipeID] or recipe.s
end

function Recipes.Newest(limit)
    return ns.Util.CollectTop({}, ns.recipesDB and ns.recipesDB.recipes, limit, Recipes.AddedAt)
end

ns.On("NEW_RECIPE_LEARNED", Recipes, function(_, recipeID)
    if not ns.IsRecording() or not ns.characterDB or not recipeID or Compat.IsSecret(recipeID) then
        return
    end

    local meta = ns.characterDB.meta
    meta.recipesKnown[recipeID] = true
    meta.recipesLearned[recipeID] = time()
    record(recipeID, C_TradeSkillUI.GetRecipeInfo(recipeID))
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
