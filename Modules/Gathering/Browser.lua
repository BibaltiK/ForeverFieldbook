local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local Search = ns.Services.Search
local Goals = ns.Services.Goals
local dates = ns.Services.DataSets.Get("gathering")
local Gathering = ns.Services.Gathering

local GatheringBrowser = {}
ns.Modules.GatheringBrowser = GatheringBrowser

local LIST_WIDTH = 380

local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "newest", label = "Newest" },
    { id = "gathers", label = "Most gathered" },
}

local groupDefinitions = {
    { id = "zone", label = "Zone" },
    { id = "profession", label = "Profession" },
    { id = "none", label = "No grouping" },
}

local kindDefinitions = { { id = "all", label = "All" } }
local professionLabels = {}
for _, kind in ipairs(Gathering.kinds) do
    kindDefinitions[#kindDefinitions + 1] = kind
    professionLabels[kind.id] = kind.label
end

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return id
        end
    end

    return list[1].id
end

function GatheringBrowser.Build(parent)
    local object = {}
    local filters = ns.db and ns.db.filters or {}
    local kindID = definitionFor(kindDefinitions, filters.gatheringKind)
    local sortMode = definitionFor(sortDefinitions, filters.gatheringSort)
    local grouping = definitionFor(groupDefinitions, filters.gatheringGroup)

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

    local detail = ns.Modules.GatheringDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Zone("gatheringZones", function()
            return ns.charDB and ns.charDB.gathering or {}
        end, function(place)
            return place.mapID
        end),
        Facets.Date("gatheringDate", dates.addedAt, dates.lastAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search place or resource..."],
        scope = "gathering",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Profession"],
                items = kindDefinitions,
                getValue = function()
                    return kindID
                end,
                setValue = function(id)
                    kindID = id
                    save("gatheringKind", id)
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
                    save("gatheringSort", id)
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
                    save("gatheringGroup", id)
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "gathering",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedKey = entry.placeKey
            object.sourceKey = nil
            scroll:SetSelected(entry.key)
            detail:SetPlace(entry.placeKey)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    -- The professions used at a place and the most frequent one, or the filtered one.
    local function describe(place)
        local names = {}
        local topID, topCount = nil, 0
        for _, kind in ipairs(Gathering.kinds) do
            local count = Gathering.Count(place, kind.id)
            if count > 0 then
                names[#names + 1] = L[kind.label]
            end
            if count > topCount then
                topID, topCount = kind.id, count
            end
        end

        return table.concat(names, ", "), kindID ~= "all" and kindID or topID
    end

    local function matchingRows(query)
        local rows = {}
        for key, place in pairs(ns.charDB and ns.charDB.gathering or {}) do
            local count = Gathering.Count(place, kindID)
            if
                count > 0
                and facets:Matches(place, key)
                and Gathering.Matches(place, query.text)
                and Search.MatchesRelations("gathering", place, key, query)
            then
                local title = Gathering.Title(place)
                local zone = ns.Compat.MapName(place.mapID)
                local professions, mainKind = describe(place)
                local source = Gathering.MainSource(place, kindID)
                rows[#rows + 1] = {
                    key = "gathering:" .. key,
                    goal = Goals.Has("gathering", key),
                    placeKey = key,
                    place = place,
                    text = title,
                    subtitle = ns.Util.JoinParts(zone ~= title and zone, professions),
                    icon = mainKind and Constants.pins[mainKind].icon or Constants.icons.gathering,
                    mainKind = mainKind,
                    mapSpot = source and ns.Services.Locations.First(source),
                    borderColor = source and Constants.pins[source.kind].color,
                    count = count,
                    value = L["%d |4gather:gathers;"]:format(count),
                }
            end
        end

        table.sort(rows, function(left, right)
            if sortMode == "newest" and left.place.firstSeen ~= right.place.firstSeen then
                return left.place.firstSeen > right.place.firstSeen
            elseif sortMode == "gathers" and left.count ~= right.count then
                return left.count > right.count
            elseif left.text ~= right.text then
                return left.text < right.text
            end

            return left.key < right.key
        end)

        return rows
    end

    -- A place with several professions is listed under its most frequent one.
    local function groupOf(row)
        if grouping == "profession" then
            local title = L[professionLabels[row.mainKind]]
            return row.mainKind, title, title
        end

        local key, title = Grouping.ZoneGroup({ [row.place.mapID] = true })
        return key, title, key == "none" and "~" or title
    end

    local function groupRows(rows)
        local groups = {}
        local ordered = {}
        for index = 1, #rows do
            local key, title, order = groupOf(rows[index])
            local group = groups[key]
            if not group then
                group = { key = key, title = title, sort = order, rows = {} }
                groups[key] = group
                ordered[#ordered + 1] = group
            end
            group.rows[#group.rows + 1] = rows[index]
        end

        table.sort(ordered, function(left, right)
            return left.sort < right.sort
        end)

        local data = {}
        ns.Widgets.AppendGroups(data, ordered, "gathering:" .. grouping .. ":", true)
        return data
    end

    function object:Rebuild()
        local data = matchingRows(Search.Query(bar.search:GetText()))
        if grouping ~= "none" then
            data = groupRows(data)
        end

        if self.selectedKey and not Gathering.Get(self.selectedKey) then
            self.selectedKey = nil
            self.sourceKey = nil
        end
        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(self.selectedKey and ("gathering:" .. self.selectedKey))
        detail:SetPlace(self.selectedKey, self.sourceKey)
    end

    -- Opening the tab drops the source filter of an overview card; Reveal sets it again.
    function object:Opened()
        self.sourceKey = nil
    end

    -- `target` is a place key, or a place and source from Gathering.SourceTarget.
    function object:Reveal(target)
        self.selectedKey, self.sourceKey = Gathering.ParseTarget(target)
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
    id = "gathering",
    title = "Resources",
    icon = Constants.icons.gathering,
    order = 70,
    section = "Crafting",
    build = GatheringBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
