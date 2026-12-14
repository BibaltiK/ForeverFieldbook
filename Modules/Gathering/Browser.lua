local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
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
    { id = "none", label = "No grouping" },
}

local kindDefinitions = { { id = "all", label = "All" } }
for _, kind in ipairs(Gathering.kinds) do
    kindDefinitions[#kindDefinitions + 1] = kind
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
    scroll:SetEmptyText(L["No entries"])
    bar:AttachList(scroll)

    -- The professions used at a place and the icon of the most frequent one.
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

        local iconKind = kindID ~= "all" and kindID or topID
        return table.concat(names, ", "), iconKind and Constants.pins[iconKind].icon or Constants.icons.gathering
    end

    local function matchingRows(needle)
        local rows = {}
        for key, place in pairs(ns.charDB and ns.charDB.gathering or {}) do
            local count = Gathering.Count(place, kindID)
            if count > 0 and Gathering.Matches(place, needle) then
                local title = Gathering.Title(place)
                local zone = ns.Compat.MapName(place.mapID)
                local professions, icon = describe(place)
                local source = Gathering.MainSource(place, kindID)
                rows[#rows + 1] = {
                    key = "gathering:" .. key,
                    placeKey = key,
                    place = place,
                    text = title,
                    subtitle = ns.Util.JoinParts(zone ~= title and zone, professions),
                    icon = icon,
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
        ns.Widgets.AppendGroups(data, ordered, "gathering:zone:", true)
        return data
    end

    function object:Rebuild()
        local data = matchingRows(ns.Util.Normalize(bar.search:GetText()))
        if grouping == "zone" then
            data = groupByZone(data)
        end

        if self.selectedKey and not Gathering.Get(self.selectedKey) then
            self.selectedKey = nil
        end
        scroll:SetData(data)
        scroll:SetSelected(self.selectedKey and ("gathering:" .. self.selectedKey))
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
    id = "gathering",
    title = L["Resources"],
    icon = Constants.icons.gathering,
    order = 70,
    section = "Finds",
    build = GatheringBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
