local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Search = ns.Services.Search
local Goals = ns.Services.Goals
local dates = ns.Services.DataSets.Get("recipes")
local Facets = ns.Widgets.Facets

local RecipesBrowser = {}
ns.Modules.RecipesBrowser = RecipesBrowser

local LIST_WIDTH = 380

local statusDefinitions = {
    { id = "all", label = "All" },
    { id = "learned", label = "Learned" },
    { id = "unlearned", label = "Not learned" },
}

local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "newest", label = "Newest" },
}

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "profession", label = "Profession" },
}

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return list[index].id
        end
    end

    return list[1].id
end

local function detailEntry(recipeID, recipe)
    return {
        id = recipeID,
        name = recipe.n,
        profession = recipe.p,
        outputID = recipe.o,
        reagents = recipe.r,
        known = ns.characterDB.meta.recipesKnown[recipeID] == true,
        recipe = recipe,
    }
end

local function matchesStatus(known, status)
    if status == "learned" then
        return known
    elseif status == "unlearned" then
        return not known
    end

    return true
end

function RecipesBrowser.Build(parent)
    local object = {}
    local status = definitionFor(statusDefinitions, ns.db and ns.db.filters.recipesStatus)
    local sortMode = definitionFor(sortDefinitions, ns.db and ns.db.filters.recipesSort)
    local grouping = definitionFor(groupDefinitions, ns.db and ns.db.filters.recipesGroup)

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.RecipesDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Recorded("recipesProfessions", L["Profession"], function()
            return ns.recipesDB and ns.recipesDB.recipes or {}
        end, function(recipe)
            return recipe.p or "", recipe.p or L["Unknown profession"], recipe.p and 0 or 1
        end),
        Facets.Date("recipesDate", dates.addedAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "recipes",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Status"],
                items = statusDefinitions,
                getValue = function()
                    return status
                end,
                setValue = function(id)
                    status = id
                    if ns.db then
                        ns.db.filters.recipesStatus = id
                    end
                    object:Rebuild()
                end,
            },
            {
                title = L["Sort"],
                isSort = true,
                items = sortDefinitions,
                getValue = function()
                    return sortMode
                end,
                setValue = function(id)
                    sortMode = id
                    if ns.db then
                        ns.db.filters.recipesSort = id
                    end
                    object:Rebuild()
                end,
            },
        },
        facets = facets,
        groupSections = {
            {
                title = L["Group by"],
                items = groupDefinitions,
                default = "profession",
                getValue = function()
                    return grouping
                end,
                setValue = function(id)
                    grouping = id
                    if ns.db then
                        ns.db.filters.recipesGroup = id
                    end
                    object:Rebuild()
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)
    local search = bar.search

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "recipes",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            if not entry.recipeID then
                return
            end

            object.selectedID = entry.recipeID
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    function object:Rebuild()
        local query = Search.Query(search:GetText())
        local needle = query.text
        local recipes = ns.recipesDB and ns.recipesDB.recipes or {}
        local known = ns.characterDB.meta.recipesKnown
        local groups = {}
        local ordered = {}
        local data = {}

        for recipeID, recipe in pairs(recipes) do
            local name = recipe.n or (L["Recipe #%d"]):format(recipeID)
            local isKnown = known[recipeID] == true
            if
                matchesStatus(isKnown, status)
                and facets:Matches(recipe, recipeID)
                and Search.MatchesRelations("recipes", recipe, recipeID, query)
                and (Search.Matches(name, needle) or Search.Matches(tostring(recipeID), needle))
            then
                local profession = recipe.p or L["Unknown profession"]
                local groupKey = grouping == "profession" and profession or "all"
                local group = groups[groupKey]
                if not group then
                    group = { key = groupKey, title = profession, rows = {}, name = profession }
                    groups[groupKey] = group
                    ordered[#ordered + 1] = group
                end

                group.rows[#group.rows + 1] = {
                    key = "recipe:" .. recipeID,
                    goal = Goals.Has("recipes", recipeID),
                    recipeID = recipeID,
                    entry = detailEntry(recipeID, recipe),
                    text = name,
                    subtitle = ("%s · %s"):format(profession, ns.Services.Recipes.SourceText(recipe)),
                    icon = ns.Compat.ItemIcon(recipe.o or recipe.i) or Constants.icons.recipe,
                    value = isKnown and L["learned"] or L["seen"],
                    valueColor = isKnown and Theme.colors.positive or nil,
                    sortName = name,
                    sortID = recipeID,
                    addedAt = ns.Services.Recipes.AddedAt(recipe, recipeID) or 0,
                }
            end
        end

        local function sortRows(rows)
            table.sort(rows, function(left, right)
                if sortMode == "newest" and left.addedAt ~= right.addedAt then
                    return left.addedAt > right.addedAt
                end
                if left.sortName ~= right.sortName then
                    return left.sortName < right.sortName
                end
                return left.sortID < right.sortID
            end)
        end

        if grouping == "profession" then
            table.sort(ordered, function(left, right)
                return left.name < right.name
            end)
            for index = 1, #ordered do
                sortRows(ordered[index].rows)
            end
            ns.Widgets.AppendGroups(data, ordered, "profession:", true)
        else
            for index = 1, #ordered do
                sortRows(ordered[index].rows)
                for rowIndex = 1, #ordered[index].rows do
                    data[#data + 1] = ordered[index].rows[rowIndex]
                end
            end
        end

        scroll:SetEmptyText(bar:EmptyText())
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

    -- Lists the newest recipes without changing the saved view.
    function object:ShowNewest(enabled)
        local filters = ns.db.filters
        facets:Suspend(enabled)
        status = enabled and "all" or definitionFor(statusDefinitions, filters.recipesStatus)
        sortMode = enabled and "newest" or definitionFor(sortDefinitions, filters.recipesSort)
        grouping = enabled and "none" or definitionFor(groupDefinitions, filters.recipesGroup)
    end

    function object:Reveal(recipeID)
        self.selectedID = recipeID
        self:Rebuild()
    end

    function object:Refresh()
        bar:Sync()
        self:Rebuild()
    end

    bar:Sync()

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search

    return object
end

ns.RegisterModule({
    id = "recipes",
    title = "Recipes",
    icon = Constants.icons.profession,
    order = 90,
    section = "Crafting",
    build = RecipesBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
