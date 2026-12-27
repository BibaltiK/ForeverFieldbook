local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local Search = ns.Services.Search
local Goals = ns.Services.Goals
local dates = ns.Services.DataSets.Get("fishing")
local Fishing = ns.Services.Fishing

local FishingBrowser = {}
ns.Modules.FishingBrowser = FishingBrowser

local LIST_WIDTH = 380

local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "newest", label = "Newest" },
    { id = "catches", label = "Most catches" },
}

local groupDefinitions = {
    { id = "zone", label = "Zone" },
    { id = "none", label = "No grouping" },
}

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return id
        end
    end

    return list[1].id
end

function FishingBrowser.Build(parent)
    local object = {}
    local filters = ns.db and ns.db.filters or {}
    local sortMode = definitionFor(sortDefinitions, filters.fishingSort)
    local grouping = definitionFor(groupDefinitions, filters.fishingGroup)

    local function save(key, value)
        if ns.db then
            ns.db.filters[key] = value
        end
        object:Rebuild()
    end

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.FishingDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Zone("fishingZones", function()
            return ns.charDB and ns.charDB.fishing or {}
        end, function(place)
            return place.mapID
        end),
        Facets.Date("fishingDate", dates.addedAt, dates.lastAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search place or catch..."],
        scope = "fishing",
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
                    sortMode = id
                    save("fishingSort", id)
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
                    save("fishingGroup", id)
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "fishing",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedKey = entry.placeKey
            scroll:SetSelected(entry.key)
            detail:SetPlace(entry.placeKey)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function matchingRows(query)
        local rows = {}
        for key, place in pairs(ns.charDB and ns.charDB.fishing or {}) do
            if
                facets:Matches(place, key)
                and Fishing.Matches(place, query.text)
                and Search.MatchesRelations("fishing", place, key, query)
            then
                local title = Fishing.Title(place)
                local zone = ns.Compat.MapName(place.mapID)
                rows[#rows + 1] = {
                    key = "fishing:" .. key,
                    goal = Goals.Has("fishing", key),
                    placeKey = key,
                    place = place,
                    text = title,
                    subtitle = zone ~= title and zone or nil,
                    icon = Constants.icons.fishing,
                    mapSpot = ns.Services.Locations.First(place),
                    borderColor = Constants.pins.fishing.color,
                    value = L["%d |4catch:catches;"]:format(place.catches),
                }
            end
        end

        table.sort(rows, function(left, right)
            if sortMode == "newest" and left.place.firstSeen ~= right.place.firstSeen then
                return left.place.firstSeen > right.place.firstSeen
            elseif sortMode == "catches" and left.place.catches ~= right.place.catches then
                return left.place.catches > right.place.catches
            elseif left.text ~= right.text then
                return left.text < right.text
            end

            return left.key < right.key
        end)

        return rows
    end

    local function groupByZone(rows)
        local groups = {}
        local ordered = {}
        for index = 1, #rows do
            local key, title = Grouping.ZoneGroup({ [rows[index].place.mapID] = true })
            local group = groups[key]
            if not group then
                group = { key = key, title = title, sort = key == "none" and "~" or title, rows = {} }
                groups[key] = group
                ordered[#ordered + 1] = group
            end
            group.rows[#group.rows + 1] = rows[index]
        end

        table.sort(ordered, function(left, right)
            return left.sort < right.sort
        end)

        local data = {}
        ns.Widgets.AppendGroups(data, ordered, "fishing:zone:", true)
        return data
    end

    function object:Rebuild()
        local data = matchingRows(Search.Query(bar.search:GetText()))
        if grouping == "zone" then
            data = groupByZone(data)
        end

        if self.selectedKey and not Fishing.Get(self.selectedKey) then
            self.selectedKey = nil
        end
        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(self.selectedKey and ("fishing:" .. self.selectedKey))
        detail:SetPlace(self.selectedKey)
    end

    function object:Reveal(key)
        self.selectedKey = key
        self:Rebuild()
    end

    function object:Refresh()
        bar:Sync()
        self:Rebuild()
    end

    object.detail = detail
    object.scroll = scroll
    object.search = bar.search

    return object
end

ns.RegisterModule({
    id = "fishing",
    title = "Fishing",
    icon = Constants.icons.fishing,
    order = 80,
    section = "Crafting",
    build = FishingBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
