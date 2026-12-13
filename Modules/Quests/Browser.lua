local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Quests = ns.Services.Quests
local Search = ns.Services.Search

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
        rowHeight = Constants.layout.rowHeight,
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
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    scroll:SetEmptyText(L["No entries"])
    bar:AttachList(scroll)

    local function matchingRows(needle)
        local rows = {}
        for questID, quest in pairs(ns.charDB and ns.charDB.quests or {}) do
            local title = Quests.Title(questID)
            local questStatus = Quests.Status(questID)
            if
                (status == "all" or status == questStatus)
                and (Search.Matches(title, needle) or Search.Matches(tostring(questID), needle))
            then
                rows[#rows + 1] = {
                    key = "quest:" .. questID,
                    questID = questID,
                    quest = quest,
                    status = questStatus,
                    text = title,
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
        local data = matchingRows(ns.Util.Normalize(bar.search:GetText()))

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
            ns.Widgets.AppendGroups(data, ordered, "quests:" .. grouping .. ":")
        end

        if self.selectedID and not Quests.Get(self.selectedID) then
            self.selectedID = nil
        end
        scroll:SetData(data)
        scroll:SetSelected(self.selectedID and ("quest:" .. self.selectedID))
        detail:SetQuest(self.selectedID)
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
    title = L["Quests"],
    icon = Constants.icons.quest,
    order = 45,
    build = QuestsBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
