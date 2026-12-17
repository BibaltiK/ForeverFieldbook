local _, ns = ...

-- Adds how often the player crafted an item and the recipes that need it to the
-- Blizzard item tooltip. Like the unit tooltip, the lines are added once per
-- tooltip clear, and the heading names the source.
local L = ns.L
local Compat = ns.Compat
local Items = ns.Services.Items
local Crafting = ns.Services.Crafting
local LootCodec = ns.Services.LootCodec

local INDENT = "    "
local HEADING_COLOR = { 0.31, 0.64, 1 }
local MAX_RECIPES = 8
local RECIPE_ICON = ("|T%s:14:14|t"):format(ns.Constants.icons.recipe)
local CRAFTING_ICON = ("|T%s:14:14|t"):format(ns.Constants.icons.crafting)

local registered = false
local linesAdded = false

local function recipeLine(recipeID, itemID)
    local recipe = ns.recipesDB.recipes[recipeID] or {}
    local name = recipe.n or (L["Recipe #%d"]):format(recipeID)
    local profession = recipe.p or L["Unknown profession"]
    local status = ns.characterDB.meta.recipesKnown[recipeID] and L["learned"] or L["seen"]
    local amount = LootCodec.Decode(recipe.r)[itemID] or 1
    return INDENT .. RECIPE_ICON .. " " .. ("%s x%d (%s, %s)"):format(name, amount, profession, status)
end

-- "Crafted by you: 12x", or with the number of characters in account mode.
local function craftedLine(made, characters)
    local text = characters > 1 and L["Crafted: %dx (%d characters)"]:format(made, characters)
        or L["Crafted by you: %dx"]:format(made)
    return INDENT .. CRAFTING_ICON .. " " .. text
end

local function addItemLines(tooltip, data)
    if linesAdded or tooltip ~= GameTooltip or tooltip:IsForbidden() then
        return
    end

    if not ns.db or not ns.db.options.showKillTooltip then
        return
    end

    local itemID = data and data.id
    if type(itemID) ~= "number" or Compat.IsSecret(itemID) then
        return
    end

    local recipes = Items.Recipes(itemID)
    local made, characters = Crafting.CountFor(itemID)
    if #recipes == 0 and made == 0 then
        return
    end

    tooltip:AddLine(L["Fieldbook"], HEADING_COLOR[1], HEADING_COLOR[2], HEADING_COLOR[3])
    if made > 0 then
        tooltip:AddLine(craftedLine(made, characters), 1, 1, 1)
    end
    for index = 1, math.min(#recipes, MAX_RECIPES) do
        tooltip:AddLine(recipeLine(recipes[index], itemID), 1, 1, 1)
    end
    if #recipes > MAX_RECIPES then
        tooltip:AddLine(INDENT .. (L["%d more recipes"]):format(#recipes - MAX_RECIPES), 0.6, 0.6, 0.6)
    end

    linesAdded = true
end

local function register()
    if registered or not (TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item) then
        return
    end

    registered = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addItemLines)
    GameTooltip:HookScript("OnTooltipCleared", function()
        linesAdded = false
    end)
end

register()
ns.On("PLAYER_LOGIN", ns, register)
