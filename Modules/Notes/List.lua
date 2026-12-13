local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Notes = ns.Services.Notes
local Search = ns.Services.Search

local NotesList = {}
ns.Modules.NotesList = NotesList

local sortBuffer = {}

function NotesList.Build(parent, onSelect, onCreate)
    local list = {}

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
    search:SetPoint("TOPRIGHT", -8, -8)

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
        rowHeight = Constants.layout.rowHeight,
        onSelect = function(entry)
            list:Select(entry.id)
            if onSelect then
                onSelect(entry.id)
            end
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 36)
    scroll:SetEmptyText(L["No entries"])

    list.panel = panel
    list.search = search
    list.list = scroll

    local function buildData()
        Notes.SortedIDs(sortBuffer, "updated")

        local needle = ns.Util.Normalize(search:GetText())
        local data = {}

        for index = 1, #sortBuffer do
            local noteID = sortBuffer[index]
            local note = Notes.Get(noteID)
            if note then
                local matches = Search.Matches(note.title, needle) or Search.Matches(note.body, needle)
                if not matches and note.tags then
                    matches = Search.Matches(table.concat(note.tags, " "), needle)
                end

                if matches then
                    local title = ns.Util.Trim(note.title)
                    data[#data + 1] = {
                        key = "note:" .. noteID,
                        id = noteID,
                        text = title ~= "" and title or L["Untitled"],
                        value = ns.Util.FormatTime(note.updated, "%m-%d %H:%M"),
                    }
                end
            end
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
