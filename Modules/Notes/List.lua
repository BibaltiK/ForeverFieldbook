local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Notes = ns.Services.Notes
local Search = ns.Services.Search
local dates = ns.Services.DataSets.Get("notes")

local NotesList = {}
ns.Modules.NotesList = NotesList

local sortBuffer = {}

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "tag", label = "Tag" },
    { id = "zone", label = "Zone" },
}

local NO_MAPS = {}

-- Notes are grouped by their first tag or by the zone of their place.
local function groupOf(grouping, note)
    if grouping == "tag" then
        return Grouping.FirstTagGroup(note.tags)
    end

    local spot = Notes.Spot(note)
    return Grouping.ZoneGroup(spot and { [spot.mapID] = true } or NO_MAPS)
end

function NotesList.Build(parent, onSelect, onCreate)
    local list = {}
    local grouping = (ns.db and ns.db.filters.notesGroup) or "none"

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMLEFT")
    panel:SetWidth(Constants.layout.listWidth)

    -- A note matches every chosen tag it carries; tags are compared as typed.
    local tagFacet = {
        key = "notesTags",
        title = L["Tags"],
        items = function()
            local items, known = {}, {}
            for _, note in pairs(ns.charDB and ns.charDB.notes or {}) do
                for _, tag in ipairs(note.tags or {}) do
                    if tag ~= "" and not known[tag] then
                        known[tag] = true
                        items[#items + 1] = { id = tag, text = tag }
                    end
                end
            end
            table.sort(items, function(left, right)
                return left.text:lower() < right.text:lower()
            end)
            return items
        end,
        matches = function(selected, note)
            for _, tag in ipairs(note.tags or {}) do
                if selected[tag] then
                    return true
                end
            end
            return false
        end,
    }

    local facets = ns.Widgets.Facets.Create({
        tagFacet,
        ns.Widgets.Facets.Date("notesDate", dates.addedAt, dates.lastAt),
    }, function()
        list:Refresh()
    end)

    local bar = ns.Widgets.CreateBrowseBar(panel, {
        placeholder = L["Search entries..."],
        scope = "notes",
        onChanged = function()
            list:Refresh()
        end,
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
                        ns.db.filters.notesGroup = id
                    end
                    list:Refresh()
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)
    local search = bar.search

    local newButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    newButton:SetSize(110, 22)
    newButton:SetPoint("BOTTOMLEFT", 8, 8)
    newButton:SetText(L["New note"])
    newButton:SetScript("OnClick", function()
        if onCreate then
            onCreate()
        end
    end)

    local scroll = ns.Widgets.CreateScrollList(panel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "notes",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                list:Refresh()
                return
            end

            list:Select(entry.id)
            if onSelect then
                onSelect(entry.id)
            end
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 36)
    bar:AttachList(scroll)

    list.panel = panel
    list.search = search
    list.list = scroll

    local function noteRow(noteID, note)
        local title = ns.Util.Trim(note.title)
        local tags = note.tags and table.concat(note.tags, ", ")
        local record = note.link and ns.Widgets.LinkRows.ForLink(note.link)
        local spot = Notes.Spot(note)
        return {
            key = "note:" .. noteID,
            id = noteID,
            text = title ~= "" and title or L["Untitled"],
            subtitle = ns.Util.JoinParts(record and record.text, spot and ns.Compat.MapName(spot.mapID), tags),
            icon = record and record.icon or Constants.icons.notes,
            portrait = record and record.portrait,
            value = ns.Util.FormatTime(note.updated, true),
        }
    end

    local function buildData()
        Notes.SortedIDs(sortBuffer, "updated")

        local query = Search.Query(search:GetText())
        local data = {}
        local groups = {}
        local ordered = {}

        for index = 1, #sortBuffer do
            local noteID = sortBuffer[index]
            local note = Notes.Get(noteID)
            if note then
                if
                    facets:Matches(note, noteID)
                    and Search.MatchesNote(note, query.text)
                    and Search.MatchesRelations("notes", note, noteID, query)
                then
                    local row = noteRow(noteID, note)
                    if grouping ~= "none" then
                        local key, title = groupOf(grouping, note)
                        local group = groups[key]
                        if not group then
                            group = { key = key, title = title, sort = key == "none" and "~" or key, rows = {} }
                            groups[key] = group
                            ordered[#ordered + 1] = group
                        end
                        group.rows[#group.rows + 1] = row
                    else
                        data[#data + 1] = row
                    end
                end
            end
        end

        if grouping ~= "none" then
            table.sort(ordered, function(left, right)
                return left.sort < right.sort
            end)
            ns.Widgets.AppendGroups(data, ordered, grouping .. ":", true)
        end

        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
    end

    function list:Refresh()
        bar:Sync()
        buildData()
        self:Select(self.selectedID)
    end

    function list:Select(noteID)
        self.selectedID = noteID
        scroll:SetSelected(noteID and ("note:" .. noteID))
    end

    function list:GetSelected()
        return self.selectedID
    end

    function list:FocusSearch()
        search:Focus()
    end

    return list
end
