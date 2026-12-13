local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Collection = ns.Services.Collection
local Search = ns.Services.Search

local CollectionBrowser = {}
ns.Modules.CollectionBrowser = CollectionBrowser

local filterDefinitions = {
    { id = "all", label = "All" },
    { id = "mounts", label = "Mounts" },
    { id = "pets", label = "Pets" },
    { id = "tracked", label = "Tracked" },
}

local entryBuffer = {}

function CollectionBrowser.Build(parent)
    local object = {}
    local filter = (ns.db and ns.db.filters.collection) or "all"

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(380)

    local detail = ns.Modules.CollectionDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local search = ns.Widgets.CreateSearchBox(listPanel, {
        placeholder = L["Search entries..."],
        scope = "collection",
        onChanged = function()
            object:Rebuild()
        end,
    })
    search:SetPoint("TOPLEFT", 8, -8)
    search:SetPoint("TOPRIGHT", -8, -8)

    local filterButtons = {}
    local previous
    local firstButton
    for index = 1, #filterDefinitions do
        local definition = filterDefinitions[index]
        local button = ns.Widgets.CreateFilterButton(listPanel, definition.id, L[definition.label], function(filterID)
            object:SetFilter(filterID)
        end)
        button:SetWidth(ns.Widgets.FilterButtonWidth(#filterDefinitions, 380))
        if previous then
            button:SetPoint("TOPLEFT", previous, "TOPRIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
            firstButton = button
        end
        filterButtons[#filterButtons + 1] = button
        previous = button
    end

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.rowHeight,
        onSelect = function(entry)
            object.selectedKey = entry.key
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", firstButton, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 38)
    scroll:SetEmptyText(L["No entries"])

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

    function object:Rebuild()
        Collection.EnsureLoaded()

        local needle = ns.Util.Normalize(search:GetText())
        Collection.Build(entryBuffer, filter)

        local data = {}
        local selectedEntry

        for index = 1, #entryBuffer do
            local entry = entryBuffer[index]
            local displayName = entry.name or (L["Item #%d"]):format(entry.id)

            if Search.Matches(displayName, needle) or Search.Matches(tostring(entry.id), needle) then
                local row = {
                    key = entry.key,
                    entry = entry,
                    text = displayName,
                    icon = entry.icon,
                }

                if entry.kind == "item" and entry.quality then
                    row.color = { Constants.QualityColor(entry.quality) }
                elseif entry.collected then
                    row.color = { 0.86, 0.73, 0.42 }
                end

                if entry.kind == "item" and entry.count and entry.count > 0 then
                    row.value = "x" .. entry.count
                end

                data[#data + 1] = row
                if entry.key == object.selectedKey then
                    selectedEntry = entry
                end
            end
        end

        scroll:SetData(data)

        if selectedEntry then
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

        ns.Widgets.UpdateFilterButtons(filterButtons, filter)
        self:Rebuild()
    end

    function object:Refresh()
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

    ns.Widgets.UpdateFilterButtons(filterButtons, filter)

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search

    return object
end

ns.RegisterModule({
    id = "collection",
    title = L["Collection"],
    icon = Constants.icons.collection,
    order = 20,
    build = CollectionBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
