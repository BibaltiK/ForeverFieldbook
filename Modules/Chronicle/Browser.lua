local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Facets = ns.Widgets.Facets
local Chronicle = ns.Services.Chronicle
local Search = ns.Services.Search

local ChronicleBrowser = {}
ns.Modules.ChronicleBrowser = ChronicleBrowser

local LIST_WIDTH = 380
-- Kinds of events named in the second line of a day.
local SUMMARY_PARTS = 3

local groupDefinitions = {
    { id = "month", label = "Month" },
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
    for index, group in ipairs(Chronicle.groups) do
        items[index] = { id = group, text = Chronicle.GroupTitle(group) }
    end
    return items
end

-- The kinds of events with most entries, such as "Creatures 5 · Quests 2".
local function summary(day)
    local counts, groups = {}, {}
    for _, event in ipairs(day.events) do
        local group = Chronicle.Group(event)
        if not counts[group] then
            counts[group] = 0
            groups[#groups + 1] = group
        end
        counts[group] = counts[group] + 1
    end

    table.sort(groups, function(left, right)
        if counts[left] ~= counts[right] then
            return counts[left] > counts[right]
        end
        return left < right
    end)

    local parts = {}
    for index = 1, math.min(#groups, SUMMARY_PARTS) do
        parts[index] = ("%s %d"):format(Chronicle.GroupTitle(groups[index]), counts[groups[index]])
    end

    return ns.Util.JoinParts(unpack(parts))
end

local function dayRow(day)
    return {
        key = "day:" .. day.key,
        dayKey = day.key,
        text = ns.Util.FormatDay(day.time),
        subtitle = summary(day),
        icon = Constants.icons.chronicle,
        value = L["%d |4event:events;"]:format(#day.events),
    }
end

-- Days are grouped by month, newest first.
local function monthGroups(days)
    local groups, byKey = {}, {}
    for _, day in ipairs(days) do
        local key = day.key:sub(1, 7)
        local group = byKey[key]
        if not group then
            group = { key = key, title = ns.Util.FormatMonth(day.time), rows = {} }
            byKey[key] = group
            groups[#groups + 1] = group
        end
        group.rows[#group.rows + 1] = dayRow(day)
    end

    local data = {}
    ns.Widgets.AppendGroups(data, groups, "chronicle:", true)
    return data
end

function ChronicleBrowser.Build(parent)
    local object = { days = {} }
    local grouping = definitionFor(groupDefinitions, ns.db and ns.db.filters.chronicleGroup)

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.ChronicleDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Fixed("chronicleKinds", L["Kind"], Chronicle.Group, kindItems),
        Facets.Date("chronicleDate", function(event)
            return event.time
        end),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search events..."],
        scope = "chronicle",
        onChanged = function()
            object:Rebuild()
        end,
        -- The kinds of events are the only filter.
        filterSections = {},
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
                        ns.db.filters.chronicleGroup = id
                    end
                    object:Rebuild()
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "chronicle",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedKey = entry.dayKey
            scroll:SetSelected(entry.key)
            detail:SetDay(object.days[entry.dayKey])
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function matchingEvents(query)
        local events = {}
        for index, event in ipairs(Chronicle.Collect()) do
            if
                facets:Matches(event, index)
                and (query.text == "" or Search.Matches(Chronicle.Text(event), query.text))
                and Search.MatchesRelations("chronicle", event, index, query)
            then
                events[#events + 1] = event
            end
        end

        return events
    end

    function object:Rebuild()
        local days = Chronicle.Days(matchingEvents(Search.Query(bar.search:GetText())))
        wipe(self.days)
        for _, day in ipairs(days) do
            self.days[day.key] = day
        end

        if self.selectedKey and not self.days[self.selectedKey] then
            self.selectedKey = nil
        end
        scroll:SetEmptyText(bar:EmptyText())
        if grouping == "month" then
            scroll:SetData(monthGroups(days))
        else
            local data = {}
            for index, day in ipairs(days) do
                data[index] = dayRow(day)
            end
            scroll:SetData(data)
        end
        scroll:SetSelected(self.selectedKey and ("day:" .. self.selectedKey))
        detail:SetDay(self.selectedKey and self.days[self.selectedKey])
    end

    function object:Reveal(dayKey)
        self.selectedKey = dayKey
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
    id = "chronicle",
    title = "Chronicle",
    icon = Constants.icons.chronicle,
    order = 130,
    section = "Records",
    build = ChronicleBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
