local _, ns = ...

-- Adds the recipes that need an item to the Blizzard item tooltip. Like the unit
-- tooltip, the lines are added once per tooltip clear, and the heading names the source.
local L = ns.L
local Compat = ns.Compat
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec

local INDENT = "    "
local HEADING_COLOR = { 0.31, 0.64, 1 }
local MAX_RECIPES = 8
local RECIPE_ICON = ("|T%s:14:14|t"):format(ns.Constants.icons.recipe)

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

local function addRecipeLines(tooltip, data)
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
    if #recipes == 0 then
        return
    end

    tooltip:AddLine(L["Fieldbook"], HEADING_COLOR[1], HEADING_COLOR[2], HEADING_COLOR[3])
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
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addRecipeLines)
    GameTooltip:HookScript("OnTooltipCleared", function()
        linesAdded = false
    end)
end

register()
ns.On("PLAYER_LOGIN", ns, register)
