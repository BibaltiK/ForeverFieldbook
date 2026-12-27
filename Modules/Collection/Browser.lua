local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Collection = ns.Services.Collection
local Search = ns.Services.Search

local CollectionBrowser = {}
ns.Modules.CollectionBrowser = CollectionBrowser

local typeDefinitions = {
    { id = "all", label = "All" },
    { id = "mounts", label = "Mounts" },
    { id = "pets", label = "Pets" },
    { id = "tracked", label = "Tracked" },
}

local statusDefinitions = {
    { id = "all", label = "All" },
    { id = "collected", label = "Collected" },
    { id = "missing", label = "Missing" },
}

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "kind", label = "Type" },
}

local KIND_TITLES = {
    mount = "Mounts",
    pet = "Pets",
    item = "Items",
    toy = "Toys",
}

local KIND_LABELS = {
    mount = "Mount",
    pet = "Pet",
    item = "Item",
    toy = "Toy",
}

local KIND_ORDER = { mount = 1, pet = 2, item = 3, toy = 4 }

local LIST_WIDTH = 380
local entryBuffer = {}

local function definitionFor(list, id)
    for index = 1, #list do
        if list[index].id == id then
            return list[index].id
        end
    end

    return list[1].id
end

-- Status applies to mounts and pets, the only kinds the client reports as owned.
local function matchesStatus(entry, status)
    if status == "all" or (entry.kind ~= "mount" and entry.kind ~= "pet") then
        return true
    end

    if status == "collected" then
        return entry.collected == true
    end

    return entry.collected ~= true
end

function CollectionBrowser.Build(parent)
    local object = {}
    local filter = definitionFor(typeDefinitions, ns.db and ns.db.filters.collection)
    local status = definitionFor(statusDefinitions, ns.db and ns.db.filters.collectionStatus)
    local grouping = definitionFor(groupDefinitions, ns.db and ns.db.filters.collectionGroup)

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.CollectionDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "collection",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Type"],
                items = typeDefinitions,
                getValue = function()
                    return filter
                end,
                setValue = function(id)
                    object:SetFilter(id)
                end,
            },
            {
                title = L["Status"],
                items = statusDefinitions,
                getValue = function()
                    return status
                end,
                setValue = function(id)
                    status = id
                    if ns.db then
                        ns.db.filters.collectionStatus = id
                    end
                    object:Rebuild()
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
                    if ns.db then
                        ns.db.filters.collectionGroup = id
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
        kind = "collection",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            object.selectedKey = entry.key
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 38)
    bar:AttachList(scroll)

    local trackBox = CreateFrame("EditBox", nil, listPanel, "InputBoxTemplate")
    trackBox:SetPoint("BOTTOMLEFT", 8, 8)
    trackBox:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -104, 8)
    trackBox:SetHeight(24)
    trackBox:SetAutoFocus(false)
    trackBox:SetMaxLetters(200)
    trackBox:SetTextInsets(6, 6, 0, 0)

    local trackPlaceholder = Theme.CreateMutedText(listPanel, L["Item ID or link"])
    trackPlaceholder:SetPoint("LEFT", trackBox, "LEFT", 8, 0)

    local trackButton = CreateFrame("Button", nil, listPanel, "UIPanelButtonTemplate")
    trackButton:SetSize(88, 22)
    trackButton:SetPoint("BOTTOMRIGHT", -8, 9)
    trackButton:SetText(L["Track item"])

    local function rowFor(entry, displayName)
        local owned
        if entry.kind == "mount" or entry.kind == "pet" then
            owned = entry.collected and L["Collected"] or L["Not collected"]
        end
        local isItem = entry.kind == "item" or entry.kind == "toy"
        local row = {
            key = entry.key,
            entry = entry,
            -- Items and toys link themselves in the chat, mounts their spell.
            itemID = isItem and entry.id or nil,
            spellID = entry.kind == "mount" and entry.spellID or nil,
            text = displayName,
            subtitle = ns.Util.JoinParts(L[KIND_LABELS[entry.kind]], owned),
            icon = entry.icon,
            markUnusable = isItem,
        }

        if entry.kind == "item" and entry.quality then
            row.color = { Constants.QualityColor(entry.quality) }
        elseif entry.collected then
            row.color = { Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3] }
        end

        if entry.kind == "item" and entry.count and entry.count > 0 then
            row.value = "x" .. entry.count
        end

        return row
    end

    function object:Rebuild()
        Collection.EnsureLoaded()

        local query = Search.Query(search:GetText())
        local needle = query.text
        Collection.Build(entryBuffer, filter)

        local rows = {}
        local selectedEntry

        for index = 1, #entryBuffer do
            local entry = entryBuffer[index]
            local displayName = entry.name or (L["Item #%d"]):format(entry.id)

            if
                matchesStatus(entry, status)
                and (Search.Matches(displayName, needle) or Search.Matches(tostring(entry.id), needle))
                and Search.MatchesRelations("collection", entry, entry.key, query)
            then
                rows[#rows + 1] = { row = rowFor(entry, displayName), kind = entry.kind }
                if entry.key == object.selectedKey then
                    selectedEntry = entry
                end
            end
        end

        local data = {}
        if grouping == "kind" then
            local groups = {}
            for index = 1, #rows do
                local kind = rows[index].kind
                local group = groups[kind]
                if not group then
                    group = { key = kind, title = L[KIND_TITLES[kind]], sort = KIND_ORDER[kind] or 9, rows = {} }
                    groups[kind] = group
                end
                group.rows[#group.rows + 1] = rows[index].row
            end

            local ordered = {}
            for _, group in pairs(groups) do
                ordered[#ordered + 1] = group
            end
            table.sort(ordered, function(left, right)
                return left.sort < right.sort
            end)
            ns.Widgets.AppendGroups(data, ordered, "kind:", true)
        else
            for index = 1, #rows do
                data[#data + 1] = rows[index].row
            end
        end

        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)

        if selectedEntry then
            scroll:SetSelected(selectedEntry.key)
            detail:SetEntry(selectedEntry)
        else
            object.selectedKey = nil
            scroll:SetSelected(nil)
            detail:SetEntry(nil)
        end
    end

    function object:SetFilter(filterID)
        filter = filterID
        if ns.db then
            ns.db.filters.collection = filterID
        end

        self:Rebuild()
    end

    function object:Reveal(key)
        self.selectedKey = key
        self:Rebuild()
        if self.selectedKey then
            return
        end

        -- Rebuild drops a selection that the active filters or search hide.
        status = "all"
        if ns.db then
            ns.db.filters.collectionStatus = status
        end
        search:Clear()
        self.selectedKey = key
        self:SetFilter("all")
        bar:Sync()
    end

    function object:Refresh()
        bar:Sync()
        self:Rebuild()
    end

    function object:TrackFromInput()
        local itemID = ns.Util.ParseItemID(trackBox:GetText())
        if not itemID then
            print(L["Invalid item ID or link."])
            return
        end

        Collection.Track(itemID)
        trackBox:SetText("")
        trackPlaceholder:Show()

        self.selectedKey = "item:" .. itemID
        if filter ~= "tracked" then
            self:SetFilter("tracked")
        else
            self:Rebuild()
        end
    end

    trackButton:SetScript("OnClick", function()
        object:TrackFromInput()
    end)

    trackBox:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        object:TrackFromInput()
    end)

    trackBox:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        trackPlaceholder:Show()
        self:ClearFocus()
    end)

    trackBox:SetScript("OnTextChanged", function(self)
        trackPlaceholder:SetShown((self:GetText() or "") == "")
    end)

    bar:Sync()

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search

    return object
end

ns.RegisterModule({
    id = "collection",
    title = "Collection",
    icon = Constants.icons.collection,
    order = 65,
    section = "Finds",
    build = CollectionBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
