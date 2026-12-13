local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Items = ns.Services.Items
local Search = ns.Services.Search

local CompendiumBrowser = {}
ns.Modules.CompendiumBrowser = CompendiumBrowser

local LIST_WIDTH = 380

local sortDefinitions = {
    { id = "name_asc", label = "A-Z" },
    { id = "name_desc", label = "Z-A" },
    { id = "newest", label = "Newest" },
    { id = "finds", label = "Finds" },
    { id = "quality", label = "Quality" },
}

local idBuffer = {}

local function sortDefinition(sortID)
    for index = 1, #sortDefinitions do
        if sortDefinitions[index].id == sortID then
            return sortDefinitions[index].id
        end
    end

    return sortDefinitions[1].id
end

function CompendiumBrowser.Build(parent)
    local object = {}
    local sortMode = sortDefinition(ns.db and ns.db.filters.compendium)

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.CompendiumDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local search = ns.Widgets.CreateSearchBox(listPanel, {
        placeholder = L["Search entries..."],
        scope = "compendium",
        onChanged = function()
            object:Rebuild()
        end,
    })
    search:SetPoint("TOPLEFT", 8, -8)
    search:SetPoint("TOPRIGHT", -8, -8)

    local sortButtons = {}
    local previous
    local firstButton
    local tabWidth = ns.Widgets.FilterButtonWidth(#sortDefinitions, LIST_WIDTH)
    for index = 1, #sortDefinitions do
        local definition = sortDefinitions[index]
        local button = ns.Widgets.CreateFilterButton(listPanel, definition.id, L[definition.label], function(sortID)
            object:SetSort(sortID)
        end)
        button:SetWidth(tabWidth)
        if previous then
            button:SetPoint("TOPLEFT", previous, "TOPRIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
            firstButton = button
        end
        sortButtons[#sortButtons + 1] = button
        previous = button
    end

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.rowHeight,
        onSelect = function(entry)
            object.selectedID = entry.itemID
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", firstButton, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    scroll:SetEmptyText(L["No entries"])

    local function detailEntry(itemID, entry)
        return {
            id = itemID,
            name = entry.n,
            quality = entry.q,
            found = entry.f,
        }
    end

    function object:Rebuild()
        local needle = ns.Util.Normalize(search:GetText())
        Items.SortedIDs(idBuffer, sortMode)

        local data = {}
        for index = 1, #idBuffer do
            local itemID = idBuffer[index]
            local entry = Items.Get(itemID)
            if entry then
                local displayName = entry.n or (L["Item #%d"]):format(itemID)
                if Search.Matches(displayName, needle) or Search.Matches(tostring(itemID), needle) then
                    local row = {
                        key = "item:" .. itemID,
                        itemID = itemID,
                        entry = detailEntry(itemID, entry),
                        text = displayName,
                        icon = ns.Compat.ItemIcon(itemID) or Constants.icons.item,
                        value = tostring(entry.f or 0),
                    }
                    if entry.q then
                        row.color = { Constants.QualityColor(entry.q) }
                    end
                    data[#data + 1] = row
                end
            end
        end

        scroll:SetData(data)
        scroll:SetSelected(object.selectedID and ("item:" .. object.selectedID))

        local entry = object.selectedID and Items.Get(object.selectedID)
        if entry then
            detail:SetEntry(detailEntry(object.selectedID, entry))
        else
            object.selectedID = nil
            detail:SetEntry(nil)
        end
    end

    function object:SetSort(sortID)
        sortMode = sortDefinition(sortID)
        if ns.db then
            ns.db.filters.compendium = sortMode
        end

        ns.Widgets.UpdateFilterButtons(sortButtons, sortMode)
        self:Rebuild()
    end

    function object:Refresh()
        self:Rebuild()
    end

    ns.Widgets.UpdateFilterButtons(sortButtons, sortMode)

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search

    return object
end

ns.RegisterModule({
    id = "compendium",
    title = L["Compendium"],
    icon = Constants.icons.item,
    order = 40,
    build = CompendiumBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
