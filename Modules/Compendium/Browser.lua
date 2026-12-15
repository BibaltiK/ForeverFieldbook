local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local Items = ns.Services.Items
local QuestItems = ns.Services.QuestItems
local Search = ns.Services.Search
local Goals = ns.Services.Goals
local dates = ns.Services.DataSets.Get("compendium")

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

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "quality", label = "Quality" },
    { id = "origin", label = "Origin" },
}

-- Origin groups in priority order: an item sold by a merchant is listed there
-- even when a mob also drops it. Quest items always form their own group.
local ORIGIN_TITLES = {
    questitem = "Quest items",
    vendor = "Merchant",
    quest = "Quest",
    loot = "Loot",
    other = "Other",
}

local ORIGIN_ORDER = { questitem = 1, vendor = 2, quest = 3, loot = 4, other = 5 }

local idBuffer = {}

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return list[index].id
        end
    end

    return list[1].id
end

local function originOf(itemID)
    if QuestItems.Kind(itemID) == "item" then
        return "questitem"
    elseif #Items.Vendors(itemID) > 0 then
        return "vendor"
    elseif #Items.Quests(itemID) > 0 then
        return "quest"
    elseif #Items.Sources(itemID) > 0 then
        return "loot"
    end

    return "other"
end

local function originItems()
    local items = {}
    for origin, position in pairs(ORIGIN_ORDER) do
        items[position] = { id = origin, text = L[ORIGIN_TITLES[origin]] }
    end
    return items
end

-- Returns key, title and position of the item's quality, best first.
local function qualityOf(entry)
    local key, title = Grouping.QualityGroup(entry.q)
    return key, title, entry.q and (10 - entry.q) or 99
end

function CompendiumBrowser.Build(parent)
    local object = {}
    local sortMode = definitionFor(sortDefinitions, ns.db and ns.db.filters.compendium)
    local grouping = definitionFor(groupDefinitions, ns.db and ns.db.filters.compendiumGroup)

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.CompendiumDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Recorded("compendiumQualities", L["Quality"], function()
            return ns.itemsDB and ns.itemsDB.items or {}
        end, qualityOf),
        Facets.Fixed("compendiumOrigins", L["Origin"], function(_, itemID)
            return originOf(itemID)
        end, originItems),
        Facets.Date("compendiumDate", dates.addedAt, dates.lastAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "compendium",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Sort"],
                isSort = true,
                items = sortDefinitions,
                getValue = function()
                    return sortMode
                end,
                setValue = function(id)
                    object:SetSort(id)
                end,
            },
        },
        facets = facets,
        groupSections = {
            {
                title = L["Group by"],
                items = groupDefinitions,
                getValue = function()
                    return grouping
                end,
                setValue = function(id)
                    grouping = id
                    if ns.db then
                        ns.db.filters.compendiumGroup = id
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
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedID = entry.itemID
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function detailEntry(itemID, entry)
        return {
            id = itemID,
            name = entry.n,
            quality = entry.q,
            found = entry.f,
        }
    end

    -- Rows are kept until the records change, because the list rebuilds all of
    -- them on every search, filter or sort change.
    local rows = {}
    ns.OnDataChanged(object, function()
        wipe(rows)
    end)

    local function rowFor(itemID, entry, displayName)
        local cached = rows[itemID]
        if cached and cached.record == entry then
            return cached
        end

        local questKind = QuestItems.Kind(itemID)
        local quality
        if entry.q then
            local _, title = Grouping.QualityGroup(entry.q)
            quality = title
        end
        local row = {
            key = "item:" .. itemID,
            goal = Goals.Has("compendium", itemID),
            itemID = itemID,
            entry = detailEntry(itemID, entry),
            text = displayName,
            icon = ns.Compat.ItemIcon(itemID) or Constants.icons.item,
            subtitle = ns.Util.JoinParts(quality, questKind and ns.Widgets.QuestMarkLabel(questKind)),
            value = "x" .. (entry.f or 0),
            questKind = questKind,
            -- The record the row was made from, so a switch of the data mode is noticed.
            record = entry,
        }
        if entry.q then
            row.color = { Constants.QualityColor(entry.q) }
        end

        rows[itemID] = row
        return row
    end

    -- Returns the group key and title for the active grouping.
    local function groupOf(itemID, entry)
        if grouping == "quality" then
            return qualityOf(entry)
        elseif grouping == "origin" then
            local key = originOf(itemID)
            return key, L[ORIGIN_TITLES[key]], ORIGIN_ORDER[key]
        end

        return nil
    end

    function object:Rebuild()
        local query = Search.Query(search:GetText())
        local needle = query.text
        Items.SortedIDs(idBuffer, sortMode)

        local data = {}
        local groups = {}
        local ordered = {}

        for index = 1, #idBuffer do
            local itemID = idBuffer[index]
            local entry = Items.Get(itemID)
            if
                entry
                and facets:Matches(entry, itemID)
                and Search.MatchesRelations("compendium", entry, itemID, query)
            then
                local displayName = entry.n or (L["Item #%d"]):format(itemID)
                if Search.Matches(displayName, needle) or Search.Matches(tostring(itemID), needle) then
                    local row = rowFor(itemID, entry, displayName)
                    local key, title, order = groupOf(itemID, entry)
                    if key then
                        local group = groups[key]
                        if not group then
                            group = { key = key, title = title, sort = order, rows = {} }
                            groups[key] = group
                            ordered[#ordered + 1] = group
                        end
                        group.rows[#group.rows + 1] = row
                    else
                        data[#data + 1] = row
                    end
                end
            end
        end

        if #ordered > 0 then
            table.sort(ordered, function(left, right)
                return left.sort < right.sort
            end)
            ns.Widgets.AppendGroups(data, ordered, grouping .. ":", true)
        end

        scroll:SetEmptyText(bar:EmptyText())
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
        sortMode = definitionFor(sortDefinitions, sortID)
        if ns.db then
            ns.db.filters.compendium = sortMode
        end

        self:Rebuild()
    end

    -- Lists the newest items without changing the saved view.
    function object:ShowNewest(enabled)
        local filters = ns.db.filters
        facets:Suspend(enabled)
        sortMode = enabled and "newest" or definitionFor(sortDefinitions, filters.compendium)
        grouping = enabled and "none" or definitionFor(groupDefinitions, filters.compendiumGroup)
    end

    function object:Reveal(itemID)
        self.selectedID = itemID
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
    id = "compendium",
    title = "Items",
    icon = Constants.icons.item,
    order = 60,
    section = "Finds",
    build = CompendiumBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
