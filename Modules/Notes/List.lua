local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Notes = ns.Services.Notes
local Search = ns.Services.Search

local NotesList = {}
ns.Modules.NotesList = NotesList

local sortBuffer = {}

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "tag", label = "Tag" },
}

function NotesList.Build(parent, onSelect, onCreate)
    local list = {}
    local grouping = (ns.db and ns.db.filters.notesGroup) or "none"

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMLEFT")
    panel:SetWidth(Constants.layout.listWidth)

    local search = ns.Widgets.CreateSearchBox(panel, {
        placeholder = L["Search entries..."],
        scope = "notes",
        onChanged = function()
            list:Refresh()
        end,
    })
    search:SetPoint("TOPLEFT", 8, -8)
    search:SetPoint("TOPRIGHT", -38, -8)

    local newButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    newButton:SetSize(110, 22)
    newButton:SetPoint("BOTTOMLEFT", 8, 8)
    newButton:SetText(L["New note"])
    newButton:SetScript("OnClick", function()
        if onCreate then
            onCreate()
        end
    end)

    local groupMenu = ns.Widgets.CreateMenuDropdown(panel, {
        showValue = true,
        sections = {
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
    groupMenu:SetPoint("BOTTOMRIGHT", -8, 8)
    groupMenu:SetWidth(130)
    groupMenu:Sync()

    local scroll = ns.Widgets.CreateScrollList(panel, {
        rowHeight = Constants.layout.browserRowHeight,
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
    scroll.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 36)
    scroll:SetEmptyText(L["No entries"])

    local groupToggle = ns.Widgets.CreateGroupToggle(panel, scroll, function()
        list:Refresh()
    end)
    groupToggle:SetPoint("TOPRIGHT", -8, -8)

    list.panel = panel
    list.search = search
    list.list = scroll

    local function noteRow(noteID, note)
        local title = ns.Util.Trim(note.title)
        local tags = note.tags and table.concat(note.tags, ", ")
        local record = note.link and ns.Widgets.LinkRows.ForLink(note.link)
        return {
            key = "note:" .. noteID,
            id = noteID,
            text = title ~= "" and title or L["Untitled"],
            subtitle = ns.Util.JoinParts(record and record.text, tags),
            icon = record and record.icon or Constants.icons.notes,
            portrait = record and record.portrait,
            value = ns.Util.FormatTime(note.updated, true),
        }
    end

    local function buildData()
        Notes.SortedIDs(sortBuffer, "updated")

        local needle = ns.Util.Normalize(search:GetText())
        local data = {}
        local groups = {}
        local ordered = {}

        for index = 1, #sortBuffer do
            local noteID = sortBuffer[index]
            local note = Notes.Get(noteID)
            if note then
                if Search.MatchesNote(note, needle) then
                    local row = noteRow(noteID, note)
                    if grouping == "tag" then
                        local key, title = Grouping.FirstTagGroup(note.tags)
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

        if grouping == "tag" then
            table.sort(ordered, function(left, right)
                return left.sort < right.sort
            end)
            ns.Widgets.AppendGroups(data, ordered, "tag:", true)
        end

        scroll:SetData(data)
    end

    function list:Refresh()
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
