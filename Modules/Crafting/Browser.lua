local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Search = ns.Services.Search
local Crafting = ns.Services.Crafting
local Facets = ns.Widgets.Facets

local CraftingBrowser = {}
ns.Modules.CraftingBrowser = CraftingBrowser

local LIST_WIDTH = 380
local EMPTY = {}

local statusDefinitions = {
    { id = "crafted", label = "Crafted" },
    { id = "never", label = "Never crafted" },
    { id = "all", label = "All" },
}

local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "most", label = "Most crafted" },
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

local function recipes()
    return ns.recipesDB and ns.recipesDB.recipes or EMPTY
end

-- When the recipe was first and last crafted; recipes never crafted have no date.
local function firstCraftedAt(_, recipeID)
    local craft = Crafting.Get(recipeID)
    return craft and craft.firstSeen
end

local function lastCraftedAt(_, recipeID)
    local craft = Crafting.Get(recipeID)
    return craft and craft.lastSeen
end

-- Crafted recipes and, for the status "never" or "all", the known ones without a craft.
local function candidates(status)
    local list = {}
    if status ~= "never" then
        for recipeID in pairs(ns.charDB and ns.charDB.crafting or EMPTY) do
            list[recipeID] = true
        end
    end
    if status ~= "crafted" then
        for recipeID, known in pairs(ns.characterDB.meta.recipesKnown) do
            if known == true and not Crafting.Get(recipeID) and recipes()[recipeID] then
                list[recipeID] = true
            end
        end
    end

    return list
end

function CraftingBrowser.Build(parent)
    local object = {}
    local status = definitionFor(statusDefinitions, ns.db and ns.db.filters.craftingStatus)
    local sortMode = definitionFor(sortDefinitions, ns.db and ns.db.filters.craftingSort)
    local grouping = definitionFor(groupDefinitions, ns.db and ns.db.filters.craftingGroup)

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.CraftingDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Recorded("craftingProfessions", L["Profession"], recipes, function(recipe)
            return recipe.p or "", recipe.p or L["Unknown profession"], recipe.p and 0 or 1
        end),
        Facets.Date("craftingDate", firstCraftedAt, lastCraftedAt),
    }, function()
        object:Rebuild()
    end)

    local function setFilter(key, value)
        if ns.db then
            ns.db.filters[key] = value
        end
        object:Rebuild()
    end

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "crafting",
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
                    setFilter("craftingStatus", id)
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
                    setFilter("craftingSort", id)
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
                    setFilter("craftingGroup", id)
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)
    local search = bar.search

    -- A click on a profession shows only its recipes, a second click all again.
    local function toggleProfession(name)
        local selected = ns.db.filters.craftingProfessions
        local only = selected[name] and next(selected, next(selected)) == nil
        wipe(selected)
        if not only then
            selected[name] = true
        end
        bar:Sync()
        object:Rebuild()
    end

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "crafting",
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
    local professionBar = ns.Modules.CraftingProfessionBar.Create(listPanel, toggleProfession)
    professionBar:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
    professionBar:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -6)

    scroll.scroll:SetPoint("TOPLEFT", professionBar, "BOTTOMLEFT", 0, -6)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function detailEntry(recipeID)
        return { id = recipeID, recipe = recipes()[recipeID] or EMPTY, craft = Crafting.Get(recipeID) }
    end

    local function recipeRow(recipeID, recipe, craft)
        local profession = recipe.p or L["Unknown profession"]
        local last = craft and L["last %s"]:format(ns.Util.FormatRecentTime(craft.lastSeen)) or L["Never crafted"]
        local value, color
        if craft then
            value = craft.q > 0 and "x" .. craft.q or L["%dx crafted"]:format(craft.c)
            color = craft.d and Constants.difficultyColors[craft.d] or nil
        else
            value = "0"
        end

        return {
            key = "crafting:" .. recipeID,
            recipeID = recipeID,
            entry = detailEntry(recipeID),
            itemID = recipe.o,
            text = Crafting.Name(recipeID),
            subtitle = ("%s · %s"):format(profession, last),
            icon = ns.Compat.ItemIcon(recipe.o) or Constants.icons.crafting,
            unknown = craft == nil,
            value = value,
            valueColor = color,
            sortName = Crafting.Name(recipeID),
            sortID = recipeID,
            amount = craft and math.max(craft.q, craft.c) or 0,
            lastAt = craft and craft.lastSeen or 0,
            groupTitle = profession,
        }
    end

    local function sortRows(rows)
        table.sort(rows, function(left, right)
            if sortMode == "newest" and left.lastAt ~= right.lastAt then
                return left.lastAt > right.lastAt
            end
            if sortMode == "most" and left.amount ~= right.amount then
                return left.amount > right.amount
            end
            if left.sortName ~= right.sortName then
                return left.sortName < right.sortName
            end
            return left.sortID < right.sortID
        end)
    end

    function object:Rebuild()
        local query = Search.Query(search:GetText())
        local groups, ordered, rows = {}, {}, {}

        for recipeID in pairs(candidates(status)) do
            local recipe = recipes()[recipeID] or EMPTY
            if
                facets:Matches(recipe, recipeID)
                and Search.MatchesRelations("crafting", recipe, recipeID, query)
                and Crafting.Matches(recipe, recipeID, query.text)
            then
                local row = recipeRow(recipeID, recipe, Crafting.Get(recipeID))
                if grouping == "profession" then
                    local group = groups[row.groupTitle]
                    if not group then
                        group = { key = row.groupTitle, title = row.groupTitle, rows = {} }
                        groups[row.groupTitle] = group
                        ordered[#ordered + 1] = group
                    end
                    group.rows[#group.rows + 1] = row
                else
                    rows[#rows + 1] = row
                end
            end
        end

        -- The list of newest crafts ignores the saved filters, so no profession is marked.
        local chosen = facets.suspended and EMPTY or ns.db.filters.craftingProfessions
        professionBar:SetProfessions(Crafting.ProfessionSummary(), chosen)

        local data = {}
        if grouping == "profession" then
            table.sort(ordered, function(left, right)
                return left.title < right.title
            end)
            for index = 1, #ordered do
                sortRows(ordered[index].rows)
            end
            ns.Widgets.AppendGroups(data, ordered, "craftingprofession:", true)
        else
            sortRows(rows)
            for index = 1, #rows do
                data[#data + 1] = rows[index]
            end
        end

        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(object.selectedID and ("crafting:" .. object.selectedID))

        local selected = object.selectedID
        if selected and (Crafting.Get(selected) or ns.characterDB.meta.recipesKnown[selected]) then
            detail:SetEntry(detailEntry(selected))
        else
            object.selectedID = nil
            detail:SetEntry(nil)
        end
    end

    -- Lists the newest crafts without changing the saved view.
    function object:ShowNewest(enabled)
        local filters = ns.db.filters
        facets:Suspend(enabled)
        status = enabled and "crafted" or definitionFor(statusDefinitions, filters.craftingStatus)
        sortMode = enabled and "newest" or definitionFor(sortDefinitions, filters.craftingSort)
        grouping = enabled and "none" or definitionFor(groupDefinitions, filters.craftingGroup)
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
    id = "crafting",
    title = "Professions",
    icon = Constants.icons.crafting,
    order = 95,
    section = "Crafting",
    build = CraftingBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
