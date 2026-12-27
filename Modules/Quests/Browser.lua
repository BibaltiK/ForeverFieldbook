local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local Quests = ns.Services.Quests
local Search = ns.Services.Search
local Goals = ns.Services.Goals
local dates = ns.Services.DataSets.Get("quests")

local QuestsBrowser = {}
ns.Modules.QuestsBrowser = QuestsBrowser

local LIST_WIDTH = 380

local statusDefinitions = {
    { id = "all", label = "All" },
    { id = "active", label = "Active" },
    { id = "done", label = "Completed" },
    { id = "open", label = "Not accepted" },
}

local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "newest", label = "Newest" },
    { id = "level", label = "Level" },
}

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "zone", label = "Zone" },
    { id = "status", label = "Status" },
}

local STATUS_ORDER = { active = "1", open = "2", done = "3" }

-- The marks of the client's map and the color of the status text.
QuestsBrowser.STATUS_STYLES = {
    active = { atlas = "QuestTurnin", color = Theme.colors.accent },
    open = { atlas = "QuestNormal" },
    done = { atlas = "common-icon-checkmark", color = Theme.colors.positive },
}

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return id
        end
    end

    return list[1].id
end

function QuestsBrowser.Build(parent)
    local object = {}
    local filters = ns.db and ns.db.filters or {}
    local status = definitionFor(statusDefinitions, filters.questsStatus)
    local sortMode = definitionFor(sortDefinitions, filters.questsSort)
    local grouping = definitionFor(groupDefinitions, filters.questsGroup)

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

    local detail = ns.Modules.QuestsDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local facets = Facets.Create({
        Facets.Zone("questsZones", function()
            return ns.charDB and ns.charDB.quests or {}
        end, function(quest)
            return quest.m
        end),
        Facets.Date("questsDate", dates.addedAt, dates.lastAt),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "quests",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Status"],
                items = statusDefinitions,
                getValue = function()
                    return status
                end,
                setValue = function(id)
                    status = id
                    save("questsStatus", id)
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
                    save("questsSort", id)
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
                    save("questsGroup", id)
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "quests",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedID = entry.questID
            scroll:SetSelected(entry.key)
            detail:SetQuest(entry.questID)
        end,
        -- Moves the quest into a story of the lore tab.
        onRightClick = function(entry, row)
            if entry.questID then
                ns.Modules.LoreDetail.OpenChapterMenu(row, entry.questID)
            end
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    local function matchingRows(query)
        local needle = query.text
        local rows = {}
        for questID, quest in pairs(ns.charDB and ns.charDB.quests or {}) do
            local title = Quests.Title(questID)
            local questStatus = Quests.Status(questID)
            if
                (status == "all" or status == questStatus)
                and facets:Matches(quest, questID)
                and (Search.Matches(title, needle) or Search.Matches(tostring(questID), needle))
                and Search.MatchesRelations("quests", quest, questID, query)
            then
                local style = QuestsBrowser.STATUS_STYLES[questStatus] or {}
                local level = quest.l and quest.l > 0 and quest.l
                rows[#rows + 1] = {
                    key = "quest:" .. questID,
                    goal = Goals.Has("quests", questID),
                    questID = questID,
                    quest = quest,
                    status = questStatus,
                    text = title,
                    subtitle = ns.Util.JoinParts(level and L["Level %s"]:format(level), ns.Compat.MapName(quest.m)),
                    iconAtlas = style.atlas,
                    iconInset = 4,
                    valueColor = style.color,
                    value = L[ns.Modules.QuestsDetail.STATUS_LABELS[questStatus]],
                }
            end
        end

        table.sort(rows, function(left, right)
            if sortMode == "newest" and (left.quest.s or 0) ~= (right.quest.s or 0) then
                return (left.quest.s or 0) > (right.quest.s or 0)
            elseif sortMode == "level" and (left.quest.l or 0) ~= (right.quest.l or 0) then
                return (left.quest.l or 0) < (right.quest.l or 0)
            elseif left.text ~= right.text then
                return left.text < right.text
            end

            return left.questID < right.questID
        end)

        return rows
    end

    local function groupOf(row)
        if grouping == "status" then
            return row.status, row.value, STATUS_ORDER[row.status]
        end

        local key, title = Grouping.ZoneGroup(row.quest.m and { [row.quest.m] = true })
        return key, title, key == "none" and "~" or title
    end

    function object:Rebuild()
        local data = matchingRows(Search.Query(bar.search:GetText()))

        if grouping ~= "none" then
            local groups = {}
            local ordered = {}
            for index = 1, #data do
                local key, title, order = groupOf(data[index])
                if not groups[key] then
                    groups[key] = { key = key, title = title, sort = order, rows = {} }
                    ordered[#ordered + 1] = groups[key]
                end
                local rows = groups[key].rows
                rows[#rows + 1] = data[index]
            end

            table.sort(ordered, function(left, right)
                return left.sort < right.sort
            end)
            data = {}
            ns.Widgets.AppendGroups(data, ordered, "quests:" .. grouping .. ":", true)
        end

        if self.selectedID and not Quests.Get(self.selectedID) then
            self.selectedID = nil
        end
        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(self.selectedID and ("quest:" .. self.selectedID))
        detail:SetQuest(self.selectedID)
    end

    -- Lists the newest quests without changing the saved view.
    function object:ShowNewest(enabled)
        local saved = ns.db.filters
        facets:Suspend(enabled)
        status = enabled and "all" or definitionFor(statusDefinitions, saved.questsStatus)
        sortMode = enabled and "newest" or definitionFor(sortDefinitions, saved.questsSort)
        grouping = enabled and "none" or definitionFor(groupDefinitions, saved.questsGroup)
    end

    function object:Reveal(questID)
        self.selectedID = questID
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
    id = "quests",
    title = "Quests",
    icon = Constants.icons.quest,
    order = 40,
    section = "World",
    build = QuestsBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
