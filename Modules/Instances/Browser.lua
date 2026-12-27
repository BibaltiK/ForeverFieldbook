local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local Search = ns.Services.Search
local Locations = ns.Services.Locations
local dates = ns.Services.DataSets.Get("instances")
local Instances = ns.Services.Instances

local InstancesBrowser = {}
ns.Modules.InstancesBrowser = InstancesBrowser

local LIST_WIDTH = 380

local sortDefinitions = {
    { id = "recent", label = "Last visit" },
    { id = "name", label = "A-Z" },
    { id = "visits", label = "Most visits" },
}

local groupDefinitions = {
    { id = "kind", label = "Kind" },
    { id = "continent", label = "Continent" },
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

local function kindItems()
    local items = {}
    for index, kind in ipairs(Instances.kinds) do
        items[index] = { id = kind.id, text = L[kind.label] }
    end
    return items
end

local function kindOf(record)
    return record.kind
end

-- The zone of the entrance, or the maps inside where no entrance is known.
local function mapsOf(record)
    local spot = Locations.First(record)
    return spot and spot.mapID or record.maps
end

local function records()
    return ns.charDB and ns.charDB.instances or {}
end

local KIND_ORDER = {}
for index, kind in ipairs(Instances.kinds) do
    KIND_ORDER[kind.id] = index
end

local function groupOf(row, grouping)
    local record = row.record
    if grouping == "kind" then
        return record.kind, Instances.KindLabel(record.kind), KIND_ORDER[record.kind] or 99
    end

    local spot = Locations.First(record)
    local key, title = Grouping.ContinentGroup(spot and spot.mapID or next(record.maps))
    return key, title, title
end

function InstancesBrowser.Build(parent)
    local object = {}
    local filters = ns.db and ns.db.filters or {}
    local sortMode = definitionFor(sortDefinitions, filters.instancesSort)
    local grouping = definitionFor(groupDefinitions, filters.instancesGroup)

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

    local detail = ns.Modules.InstancesDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Fixed("instancesKinds", L["Kind"], kindOf, kindItems),
        Facets.Zone("instancesZones", records, mapsOf),
        Facets.Date("instancesDate", dates.addedAt, dates.lastAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search instance, boss or loot..."],
        scope = "instances",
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
                    save("instancesSort", id)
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
                    save("instancesGroup", id)
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "instances",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedID = entry.instanceID
            scroll:SetSelected(entry.key)
            detail:SetInstance(entry.instanceID)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function matchingRows(query)
        local rows = {}
        local currentID = Instances.CurrentID()
        for instanceID, record in pairs(records()) do
            if
                facets:Matches(record, instanceID)
                and Instances.Matches(record, query.text)
                and Search.MatchesRelations("instances", record, instanceID, query)
            then
                local row = ns.Widgets.LinkRows.Instance(instanceID, L["%d |4visit:visits;"]:format(record.visits))
                row.instanceID = instanceID
                row.record = record
                row.subtitle = instanceID == currentID and L["You are here"]
                    or Instances.KindLabel(record.kind) .. "  ·  " .. ns.Util.FormatRecentTime(record.lastSeen)
                rows[#rows + 1] = row
            end
        end

        table.sort(rows, function(left, right)
            if sortMode == "recent" and left.record.lastSeen ~= right.record.lastSeen then
                return left.record.lastSeen > right.record.lastSeen
            elseif sortMode == "visits" and left.record.visits ~= right.record.visits then
                return left.record.visits > right.record.visits
            elseif left.text ~= right.text then
                return left.text < right.text
            end

            return left.instanceID < right.instanceID
        end)

        return rows
    end

    local function grouped(rows)
        local groups = {}
        local ordered = {}
        for index = 1, #rows do
            local key, title, order = groupOf(rows[index], grouping)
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
        ns.Widgets.AppendGroups(data, ordered, "instances:" .. grouping .. ":", true)
        return data
    end

    function object:Rebuild()
        local data = matchingRows(Search.Query(bar.search:GetText()))
        if grouping ~= "none" then
            data = grouped(data)
        end

        if self.selectedID and not Instances.Get(self.selectedID) then
            self.selectedID = nil
        end
        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(self.selectedID and ("instance:" .. self.selectedID))
        detail:SetInstance(self.selectedID)
    end

    function object:Reveal(instanceID)
        self.selectedID = instanceID
        self:Rebuild()
    end

    function object:Refresh()
        bar:Sync()
        Instances.RequestLocks()
        self:Rebuild()
    end

    -- The locks arrive after Refresh asked for them.
    ns.On("UPDATE_INSTANCE_INFO", object, function()
        if listPanel:IsVisible() then
            detail:SetInstance(object.selectedID)
        end
    end)

    object.detail = detail
    object.scroll = scroll
    object.search = bar.search

    return object
end

ns.RegisterModule({
    id = "instances",
    title = "Instances",
    icon = Constants.icons.instance,
    order = 55,
    section = "World",
    build = InstancesBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
