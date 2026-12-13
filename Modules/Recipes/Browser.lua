local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Search = ns.Services.Search

local RecipesBrowser = {}
ns.Modules.RecipesBrowser = RecipesBrowser

local LIST_WIDTH = 380

local function detailEntry(recipeID, recipe)
    return {
        id = recipeID,
        name = recipe.n,
        profession = recipe.p,
        outputID = recipe.o,
        reagents = recipe.r,
        known = ns.characterDB.meta.recipesKnown[recipeID] == true,
    }
end

function RecipesBrowser.Build(parent)
    local object = {}

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.RecipesDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local search = ns.Widgets.CreateSearchBox(listPanel, {
        placeholder = L["Search entries..."],
        scope = "recipes",
        onChanged = function()
            object:Rebuild()
        end,
    })
    search:SetPoint("TOPLEFT", 8, -8)
    search:SetPoint("TOPRIGHT", -8, -8)

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.rowHeight,
        onSelect = function(entry)
            if not entry.recipeID then
                return
            end

            object.selectedID = entry.recipeID
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    scroll:SetEmptyText(L["No entries"])

    -- Recipes are grouped by profession, with a header row per group.
    function object:Rebuild()
        local needle = ns.Util.Normalize(search:GetText())
        local groups = {}
        local professions = {}
        local recipes = ns.recipesDB and ns.recipesDB.recipes or {}

        for recipeID, recipe in pairs(recipes) do
            local name = recipe.n or (L["Recipe #%d"]):format(recipeID)
            if Search.Matches(name, needle) or Search.Matches(tostring(recipeID), needle) then
                local profession = recipe.p or L["Unknown profession"]
                if not groups[profession] then
                    groups[profession] = {}
                    professions[#professions + 1] = profession
                end
                local group = groups[profession]
                group[#group + 1] = { id = recipeID, name = name, recipe = recipe }
            end
        end

        table.sort(professions)
        local data = {}
        for index = 1, #professions do
            local profession = professions[index]
            local group = groups[profession]
            table.sort(group, function(left, right)
                if left.name ~= right.name then
                    return left.name < right.name
                end
                return left.id < right.id
            end)

            data[#data + 1] = {
                key = "header:" .. profession,
                text = profession,
                color = { Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3] },
            }
            for rowIndex = 1, #group do
                local row = group[rowIndex]
                local entry = detailEntry(row.id, row.recipe)
                data[#data + 1] = {
                    key = "recipe:" .. row.id,
                    recipeID = row.id,
                    entry = entry,
                    text = row.name,
                    value = entry.known and L["learned"] or L["seen"],
                }
            end
        end

        scroll:SetData(data)
        scroll:SetSelected(object.selectedID and ("recipe:" .. object.selectedID))

        local recipe = object.selectedID and recipes[object.selectedID]
        if recipe then
            detail:SetEntry(detailEntry(object.selectedID, recipe))
        else
            object.selectedID = nil
            detail:SetEntry(nil)
        end
    end

    function object:Refresh()
        self:Rebuild()
    end

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search

    return object
end

ns.RegisterModule({
    id = "recipes",
    title = L["Recipes"],
    icon = Constants.icons.item,
    order = 50,
    build = RecipesBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
