local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Lore = ns.Services.Lore
local Quests = ns.Services.Quests
local QuestTexts = ns.Services.QuestTexts
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local Search = ns.Services.Search
local LinkRows = ns.Widgets.LinkRows

local LoreBrowser = {}
ns.Modules.LoreBrowser = LoreBrowser

local viewDefinitions = {
    { id = "stories", label = "Stories" },
    { id = "register", label = "Register" },
}

local kindDefinitions = {
    { id = "all", label = "All" },
    { id = "person", label = "Persons" },
    { id = "place", label = "Places" },
    { id = "group", label = "Groups" },
    { id = "item", label = "Items" },
}

-- The register sorts by name or by mentions; it has no dates.
local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "size", label = "Size" },
    { id = "recent", label = "Recently met" },
}

local groupDefinitions = {
    { id = "continent", label = "Continent" },
    { id = "zone", label = "Zone" },
    { id = "none", label = "No grouping" },
}

local LIST_WIDTH = 380

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return list[index]
        end
    end

    return list[1]
end

-- Whether the free text names the story, one of its quests or their texts.
local function storyMatches(story, needle)
    if needle == "" or Search.Matches(story.name, needle) then
        return true
    end
    ns.Services.QuestTextFallback.Ensure()
    for _, questID in ipairs(story.quests) do
        if Search.Matches(Quests.Title(questID), needle) then
            return true
        end
        for _, part in ipairs(QuestTexts.PARTS) do
            local text = QuestTexts.Part(questID, part)
            if text and Search.Matches(text, needle) then
                return true
            end
        end
    end
    return false
end
LoreBrowser.StoryMatches = storyMatches

local function compareSize(left, right)
    if #left.quests ~= #right.quests then
        return #left.quests > #right.quests
    end
    return left.name < right.name
end

local function compareRecent(left, right)
    if left.last ~= right.last then
        return left.last > right.last
    end
    return left.name < right.name
end

local function compareCount(left, right)
    if left.count ~= right.count then
        return left.count > right.count
    end
    return left.name < right.name
end

local function compareGroups(left, right)
    return left.sort < right.sort
end

function LoreBrowser.Build(parent)
    local object = { selectedKey = nil }
    local filters = ns.db and ns.db.filters or {}
    local view = definitionFor(viewDefinitions, filters.lore).id
    local kind = definitionFor(kindDefinitions, filters.loreKind).id
    local sortMode = definitionFor(sortDefinitions, filters.loreSort).id
    local grouping = definitionFor(groupDefinitions, filters.loreGroup).id

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.LoreDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Date("loreDate", function(story)
            return story.first
        end, function(story)
            return story.last
        end),
    }, function()
        object:Rebuild()
    end)

    local function setting(key, value)
        if ns.db then
            ns.db.filters[key] = value
        end
    end

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "lore",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Register shows"],
                items = kindDefinitions,
                getValue = function()
                    return kind
                end,
                setValue = function(id)
                    kind = id
                    setting("loreKind", id)
                    object:Rebuild()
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
                    setting("loreSort", id)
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
                    setting("loreGroup", id)
                    object:Rebuild()
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)
    local search = bar.search

    local viewButtons = {}
    local previous
    local tabWidth = ns.Widgets.FilterButtonWidth(#viewDefinitions, LIST_WIDTH)
    for index = 1, #viewDefinitions do
        local definition = viewDefinitions[index]
        local button = ns.Widgets.CreateFilterButton(listPanel, definition.id, L[definition.label], function(id)
            object:SetView(id)
        end)
        button:SetWidth(tabWidth)
        if previous then
            button:SetPoint("TOPLEFT", previous, "TOPRIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
        end
        viewButtons[index] = button
        previous = button
    end

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "lore",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end
            if not entry.loreKey then
                return
            end

            object.selectedKey = entry.loreKey
            scroll:SetSelected(entry.key)
            detail:Show(entry.loreKey)
        end,
        onRightClick = function(entry, row)
            if entry.questID then
                ns.Modules.LoreDetail.OpenChapterMenu(row, entry.questID)
            end
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", viewButtons[1], "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function storyRow(story)
        local row = LinkRows.Story(story)
        row.loreKey = story.key
        row.key = story.key
        row.subtitle = ns.Compat.MapName(story.zone)
        row.moduleID, row.target = nil, nil
        return row
    end

    local function termRow(entry)
        local row = LinkRows.Term(entry, (L["%d |4time:times;"]):format(entry.count))
        row.loreKey = "term:" .. entry.key
        row.key = row.loreKey
        row.subtitle = L[ns.Modules.LoreDetail.KIND_LABELS[entry.kind]]
        row.moduleID, row.target = nil, nil
        return row
    end

    local function newGroup(key, title, query)
        return {
            key = key,
            title = title,
            sort = key == "none" and "~" or title,
            open = not Search.IsEmpty(query),
            rows = {},
        }
    end

    local function groupOf(story)
        if not story.zone then
            return "none", L["No zone"]
        end
        if grouping == "continent" then
            return Grouping.ContinentGroup(story.zone)
        end
        return Grouping.ZoneGroup({ [story.zone] = true })
    end

    local function appendStories(data, query)
        local list = {}
        for _, story in ipairs(Lore.Stories()) do
            if
                facets:Matches(story, story.key)
                and storyMatches(story, query.text)
                and Search.MatchesRelations("lore", story, story.key, query)
            then
                list[#list + 1] = story
            end
        end
        if sortMode == "size" then
            table.sort(list, compareSize)
        elseif sortMode == "recent" then
            table.sort(list, compareRecent)
        end

        if grouping == "none" then
            for _, story in ipairs(list) do
                data[#data + 1] = storyRow(story)
            end
            return
        end

        local groups, ordered = {}, {}
        for _, story in ipairs(list) do
            local groupKey, groupTitle = groupOf(story)
            local group = groups[groupKey]
            if not group then
                group = newGroup(groupKey, groupTitle, query)
                groups[groupKey] = group
                ordered[#ordered + 1] = group
            end
            group.rows[#group.rows + 1] = storyRow(story)
        end
        table.sort(ordered, compareGroups)
        ns.Widgets.AppendGroups(data, ordered, "lore:" .. grouping .. ":", true)
    end

    local function appendTerms(data, query)
        local list = {}
        for _, entry in ipairs(Lore.Terms()) do
            if (kind == "all" or entry.kind == kind) and Search.Matches(entry.name, query.text) then
                list[#list + 1] = entry
            end
        end
        if sortMode ~= "name" then
            table.sort(list, compareCount)
        end
        for _, entry in ipairs(list) do
            data[#data + 1] = termRow(entry)
        end
    end

    function object:Rebuild()
        local query = Search.Query(search:GetText())
        local data = {}
        if view == "register" then
            appendTerms(data, query)
        else
            appendStories(data, query)
        end

        scroll:SetEmptyText(view == "register" and L["Nothing named yet."] or bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(object.selectedKey)
        detail:Show(object.selectedKey)
        if not detail.shownKey then
            object.selectedKey = nil
        end
    end

    function object:SetView(id)
        view = id
        setting("lore", id)
        object.selectedKey = nil
        ns.Widgets.UpdateFilterButtons(viewButtons, view)
        self:Rebuild()
    end

    -- `key` is a story key or "term:" with a term key.
    function object:Reveal(key)
        view = key:match("^term:") and "register" or "stories"
        setting("lore", view)
        ns.Widgets.UpdateFilterButtons(viewButtons, view)
        self.selectedKey = key
        self:Rebuild()
    end

    function object:Refresh()
        bar:Sync()
        self:Rebuild()
    end

    ns.Widgets.UpdateFilterButtons(viewButtons, view)
    bar:Sync()

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search
    object.viewButtons = viewButtons

    return object
end

ns.RegisterModule({
    id = "lore",
    title = "Lore",
    icon = Constants.icons.lore,
    order = 115,
    section = "Records",
    build = LoreBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
