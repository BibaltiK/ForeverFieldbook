local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Books = ns.Services.Books
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local Search = ns.Services.Search
local dates = ns.Services.DataSets.Get("books")

local BooksBrowser = {}
ns.Modules.BooksBrowser = BooksBrowser

local filterDefinitions = {
    { id = "all", label = "All" },
    { id = "books", label = "Books" },
    { id = "pages", label = "Documents" },
    { id = "partial", label = "Partially recorded" },
}

local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "newest", label = "Recently read" },
}

local groupDefinitions = {
    { id = "continent", label = "Continent and zone" },
    { id = "zone", label = "Zone" },
    { id = "none", label = "No grouping" },
}

local LIST_WIDTH = 380
local ZONE_INDENT = 14
local keyBuffer = {}

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return list[index]
        end
    end

    return list[1]
end

function BooksBrowser.Build(parent)
    local object = { selectedKey = nil }
    local filter = definitionFor(filterDefinitions, ns.db and ns.db.filters.books).id
    local sortMode = definitionFor(sortDefinitions, ns.db and ns.db.filters.booksSort).id
    local grouping = definitionFor(groupDefinitions, ns.db and ns.db.filters.booksGroup).id

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.BooksDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Zone("booksZones", function()
            return ns.charDB and ns.charDB.books or {}
        end, function(entry)
            return entry.maps
        end),
        Facets.Date("booksDate", dates.addedAt, dates.lastAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "books",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Show"],
                items = filterDefinitions,
                getValue = function()
                    return filter
                end,
                setValue = function(id)
                    object:SetFilter(id)
                end,
            },
            -- Unlike other lists, the reset returns the library to A-Z as well.
            {
                title = L["Sort"],
                items = sortDefinitions,
                getValue = function()
                    return sortMode
                end,
                setValue = function(id)
                    sortMode = id
                    if ns.db then
                        ns.db.filters.booksSort = id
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
                getValue = function()
                    return grouping
                end,
                setValue = function(id)
                    grouping = id
                    if ns.db then
                        ns.db.filters.booksGroup = id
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
        kind = "books",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            if not entry.entryKey then
                return
            end

            object.selectedKey = entry.entryKey
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entryKey, entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function rowFor(key, entry)
        return {
            key = key,
            entryKey = key,
            entry = entry,
            text = Books.Title(entry),
            subtitle = Grouping.PrimaryZone(entry.maps),
            icon = Books.Icon(entry),
            value = L["%d |4page:pages;"]:format(Books.PageCount(entry)),
        }
    end

    local function matches(key, entry, query)
        return facets:Matches(entry, key)
            and Books.Matches(entry, query.text)
            and Search.MatchesRelations("books", entry, key, query)
    end

    -- Groups without a zone or continent come last, the others by title.
    local function compareGroups(left, right)
        return left.sort < right.sort
    end

    -- A search opens every group, so no hit hides below a folded header.
    local function newGroup(key, title, query)
        return {
            key = key,
            title = title,
            sort = key == "none" and "~" or title,
            open = not Search.IsEmpty(query),
            rows = {},
        }
    end

    -- Groups keep the order of the sorted keys inside each zone.
    local function appendGrouped(data, query)
        local groups = {}
        local ordered = {}
        for index = 1, #keyBuffer do
            local key = keyBuffer[index]
            local entry = Books.Get(key)
            if entry and matches(key, entry, query) then
                local zoneKey, zoneTitle = Grouping.ZoneGroup(entry.maps)
                local group = groups[zoneKey]
                if not group then
                    group = newGroup(zoneKey, zoneTitle, query)
                    groups[zoneKey] = group
                    ordered[#ordered + 1] = group
                end
                group.rows[#group.rows + 1] = rowFor(key, entry)
            end
        end

        table.sort(ordered, compareGroups)
        ns.Widgets.AppendGroups(data, ordered, "zone:", true)
    end

    -- The continent group of a writing: writings without a zone have one of
    -- their own after the continents, zones outside a continent before it.
    local function continentOf(maps)
        local _, mapID = Grouping.PrimaryZone(maps)
        if not mapID then
            return "none", L["No zone"], "~~"
        end

        local key, title = Grouping.ContinentGroup(mapID)
        if key == "none" then
            return "nocontinent", title, "~"
        end

        return key, title, title
    end

    -- Continents hold one nested group per zone, as Azeroth's Compendium
    -- lists its readables. Writings without a zone sit directly below theirs.
    local function appendNested(data, query)
        local continents = {}
        local ordered = {}
        for index = 1, #keyBuffer do
            local key = keyBuffer[index]
            local entry = Books.Get(key)
            if entry and matches(key, entry, query) then
                local continentKey, continentTitle, continentSort = continentOf(entry.maps)
                local continent = continents[continentKey]
                if not continent then
                    continent = newGroup(continentKey, continentTitle, query)
                    continent.sort = continentSort
                    continent.count = 0
                    continent.zones = {}
                    continent.zoneList = {}
                    continents[continentKey] = continent
                    ordered[#ordered + 1] = continent
                end

                local row = rowFor(key, entry)
                continent.count = continent.count + 1
                -- A writing sits one step to the right of its header.
                if continentKey == "none" then
                    row.indent = ZONE_INDENT
                    continent.rows[#continent.rows + 1] = row
                else
                    local zoneKey, zoneTitle = Grouping.ZoneGroup(entry.maps)
                    local zone = continent.zones[zoneKey]
                    if not zone then
                        zone = newGroup(zoneKey, zoneTitle, query)
                        zone.indent = ZONE_INDENT
                        continent.zones[zoneKey] = zone
                        continent.zoneList[#continent.zoneList + 1] = zone
                    end
                    row.indent = 2 * ZONE_INDENT
                    zone.rows[#zone.rows + 1] = row
                end
            end
        end

        table.sort(ordered, compareGroups)
        for index = 1, #ordered do
            local continent = ordered[index]
            if #continent.zoneList > 0 then
                table.sort(continent.zoneList, compareGroups)
                ns.Widgets.AppendGroups(continent.rows, continent.zoneList, "continent:" .. continent.key .. ":", true)
            end
        end
        ns.Widgets.AppendGroups(data, ordered, "continent:", true)
    end

    function object:Rebuild()
        local query = Search.Query(search:GetText())
        Books.SortedKeys(filter, keyBuffer, sortMode)
        local data = {}

        if grouping == "continent" then
            appendNested(data, query)
        elseif grouping == "zone" then
            appendGrouped(data, query)
        else
            for index = 1, #keyBuffer do
                local key = keyBuffer[index]
                local entry = Books.Get(key)
                if entry and matches(key, entry, query) then
                    data[#data + 1] = rowFor(key, entry)
                end
            end
        end

        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(object.selectedKey)

        local selected = object.selectedKey and Books.Get(object.selectedKey)
        if selected then
            detail:SetEntry(object.selectedKey, selected)
        else
            object.selectedKey = nil
            detail:SetEntry(nil, nil)
        end
    end

    function object:SetFilter(filterID)
        filter = filterID
        if ns.db then
            ns.db.filters.books = filterID
        end

        object.selectedKey = nil
        self:Rebuild()
    end

    function object:Reveal(key)
        self.selectedKey = key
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
    id = "books",
    title = "Library",
    icon = Constants.icons.books,
    order = 110,
    section = "Records",
    build = BooksBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
