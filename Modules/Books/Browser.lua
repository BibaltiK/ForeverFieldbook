local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Books = ns.Services.Books

local BooksBrowser = {}
ns.Modules.BooksBrowser = BooksBrowser

local filterDefinitions = {
    { id = "all", label = "All" },
    { id = "books", label = "Books" },
    { id = "pages", label = "Documents" },
    { id = "newest", label = "Newest" },
}

local LIST_WIDTH = 380
local keyBuffer = {}

function BooksBrowser.Build(parent)
    local object = { selectedKey = nil }
    local filter = (ns.db and ns.db.filters.books) or "all"

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.BooksDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local search = ns.Widgets.CreateSearchBox(listPanel, {
        placeholder = L["Search entries..."],
        scope = "books",
        onChanged = function()
            object:Rebuild()
        end,
    })
    search:SetPoint("TOPLEFT", 8, -8)
    search:SetPoint("TOPRIGHT", -8, -8)

    local filterButtons = {}
    local previous
    local firstButton
    local tabWidth = ns.Widgets.FilterButtonWidth(#filterDefinitions, LIST_WIDTH)
    for index = 1, #filterDefinitions do
        local definition = filterDefinitions[index]
        local button = ns.Widgets.CreateFilterButton(listPanel, definition.id, L[definition.label], function(filterID)
            object:SetFilter(filterID)
        end)
        button:SetWidth(tabWidth)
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
            if not entry.entryKey then
                return
            end

            object.selectedKey = entry.entryKey
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entryKey, entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", firstButton, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    scroll:SetEmptyText(L["No entries"])

    local function rowFor(key, entry)
        local count = Books.PageCount(entry)
        return {
            key = key,
            entryKey = key,
            entry = entry,
            text = Books.Title(entry),
            value = count > 1 and tostring(count) or "",
        }
    end

    function object:Rebuild()
        local needle = ns.Util.Normalize(search:GetText())
        local keys = Books.SortedKeys(filter, keyBuffer)
        local data = {}

        for index = 1, #keys do
            local key = keys[index]
            local entry = Books.Get(key)
            if entry and Books.Matches(entry, needle) then
                data[#data + 1] = rowFor(key, entry)
            end
        end

        scroll:SetData(data)

        local selected = object.selectedKey and Books.Get(object.selectedKey)
        if selected then
            scroll:SetSelected(object.selectedKey)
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
        ns.Widgets.UpdateFilterButtons(filterButtons, filter)
        self:Rebuild()
    end

    function object:Refresh()
        self:Rebuild()
    end

    ns.Widgets.UpdateFilterButtons(filterButtons, filter)

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search

    return object
end

ns.RegisterModule({
    id = "books",
    title = L["Library"],
    icon = Constants.icons.books,
    order = 35,
    build = BooksBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
