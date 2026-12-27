local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Encounters = ns.Services.Encounters
local Facets = ns.Widgets.Facets
local Search = ns.Services.Search
local dates = ns.Services.DataSets.Get("encounters")
local LinkRows = ns.Widgets.LinkRows

local EncountersBrowser = {}
ns.Modules.EncountersBrowser = EncountersBrowser

local LIST_WIDTH = 380

local sortDefinitions = {
    { id = "recent", label = "Recent" },
    { id = "name", label = "A-Z" },
    { id = "count", label = "Most encounters" },
}

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "class", label = "Class" },
    { id = "guild", label = "Guild" },
}

local kindDefinitions = { { id = "all", label = "All" } }
for _, kind in ipairs(Encounters.kinds) do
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

function EncountersBrowser.Build(parent)
    local object = {}
    local filters = ns.db and ns.db.filters or {}
    local kindID = definitionFor(kindDefinitions, filters.encountersKind)
    local sortMode = definitionFor(sortDefinitions, filters.encountersSort)
    local grouping = definitionFor(groupDefinitions, filters.encountersGroup)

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

    local detail = ns.Modules.EncountersDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Recorded("encountersClasses", L["Class"], function()
            return ns.charDB and ns.charDB.encounters or {}
        end, function(entry)
            return entry.class or "", Encounters.ClassName(entry) or L["Unknown class"], entry.class and 0 or 1
        end),
        Facets.Date("encountersDate", dates.addedAt, dates.lastAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search player or guild..."],
        scope = "encounters",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Interaction"],
                items = kindDefinitions,
                getValue = function()
                    return kindID
                end,
                setValue = function(id)
                    kindID = id
                    save("encountersKind", id)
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
                    save("encountersSort", id)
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
                    save("encountersGroup", id)
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "encounters",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedKey = entry.guid
            scroll:SetSelected(entry.key)
            detail:SetPlayer(entry.guid)
        end,
        onRightClick = function(entry)
            if entry.entry and entry.entry.name then
                ns.Compat.OpenPlayerMenu(entry.entry.name, entry.guid)
            end
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function matchingRows(query)
        local rows = {}
        local countedKind = kindID ~= "all" and kindID or nil
        for guid, entry in pairs(ns.charDB and ns.charDB.encounters or {}) do
            local count = Encounters.Count(entry, countedKind)
            if
                count > 0
                and facets:Matches(entry, guid)
                and Encounters.Matches(entry, query.text)
                and Search.MatchesRelations("encounters", entry, guid, query)
            then
                local row = LinkRows.Encounter(guid, "x" .. count)
                row.subtitle = ns.Util.JoinParts(
                    entry.level and L["Level %s"]:format(entry.level),
                    Encounters.ClassName(entry),
                    entry.guild and "<" .. entry.guild .. ">"
                )
                row.guid = guid
                row.entry = entry
                row.count = count
                rows[#rows + 1] = row
            end
        end

        table.sort(rows, function(left, right)
            if sortMode == "recent" and left.entry.lastSeen ~= right.entry.lastSeen then
                return left.entry.lastSeen > right.entry.lastSeen
            elseif sortMode == "count" and left.count ~= right.count then
                return left.count > right.count
            elseif left.text ~= right.text then
                return left.text < right.text
            end

            return left.key < right.key
        end)

        return rows
    end

    local function groupTitle(entry)
        if grouping == "class" then
            return Encounters.ClassName(entry), L["Unknown class"]
        end

        return entry.guild, L["No guild"]
    end

    local function groupRows(rows)
        local groups = {}
        local ordered = {}
        for index = 1, #rows do
            local title, fallback = groupTitle(rows[index].entry)
            local key = title or ""
            local group = groups[key]
            if not group then
                group = { key = key, title = title or fallback, rows = {} }
                groups[key] = group
                ordered[#ordered + 1] = group
            end
            group.rows[#group.rows + 1] = rows[index]
        end

        -- Players without a class or guild come last.
        table.sort(ordered, function(left, right)
            if (left.key == "") ~= (right.key == "") then
                return right.key == ""
            end

            return left.key < right.key
        end)

        local data = {}
        ns.Widgets.AppendGroups(data, ordered, "encounters:" .. grouping .. ":", true)
        return data
    end

    function object:Rebuild()
        local data = matchingRows(Search.Query(bar.search:GetText()))
        if grouping ~= "none" then
            data = groupRows(data)
        end

        if self.selectedKey and not Encounters.Get(self.selectedKey) then
            self.selectedKey = nil
        end
        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(self.selectedKey and ("encounter:" .. self.selectedKey))
        detail:SetPlayer(self.selectedKey)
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
    id = "encounters",
    title = "Encounters",
    icon = Constants.icons.encounter,
    order = 50,
    section = "World",
    build = EncountersBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
