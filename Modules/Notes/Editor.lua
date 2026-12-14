local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Notes = ns.Services.Notes

local NotesEditor = {}
ns.Modules.NotesEditor = NotesEditor

local SAVE_DELAY = 0.6
local LINK_HEIGHT = 26

function NotesEditor.Build(parent)
    local object = { noteID = nil, suppress = false }

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", Constants.layout.listWidth + 12, 0)
    panel:SetPoint("BOTTOMRIGHT")

    local title = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    title:SetPoint("TOPLEFT", 12, -12)
    title:SetPoint("TOPRIGHT", -12, -12)
    title:SetHeight(26)
    title:SetAutoFocus(false)
    title:SetMaxLetters(120)
    title:SetTextInsets(6, 6, 0, 0)

    local titlePlaceholder = Theme.CreateMutedText(panel, L["Title"])
    titlePlaceholder:SetPoint("LEFT", title, "LEFT", 8, 0)

    local tags = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    tags:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    tags:SetPoint("TOPRIGHT", title, "TOPRIGHT", 0, -10)
    tags:SetHeight(24)
    tags:SetAutoFocus(false)
    tags:SetMaxLetters(200)
    tags:SetTextInsets(6, 6, 0, 0)

    local tagsPlaceholder = Theme.CreateMutedText(panel, L["Tags"])
    tagsPlaceholder:SetPoint("LEFT", tags, "LEFT", 8, 0)

    -- The record the note belongs to; a click opens it.
    local link = ns.Widgets.CreateListRow(panel, LINK_HEIGHT)
    link:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", -4, -8)
    link:SetPoint("TOPRIGHT", tags, "BOTTOMRIGHT", -94, -8)
    link:SetScript("OnClick", function(self)
        if self.entry.target then
            ns.UI.Book:Select(self.entry.moduleID, self.entry.target)
        end
    end)
    link:Hide()

    local unlinkButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    unlinkButton:SetSize(90, 22)
    unlinkButton:SetPoint("LEFT", link, "RIGHT", 4, 0)
    unlinkButton:SetText(L["Unlink"])
    unlinkButton:Hide()

    local body = CreateFrame("ScrollFrame", nil, panel, "InputScrollFrameTemplate")
    body:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", 0, -22)
    body:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, 46)
    body.CharCount:Hide()
    local textFont = Theme.Font("texts", "GameFontHighlightSmall")
    body.EditBox:SetFontObject(textFont)
    body.EditBox.Instructions:SetFontObject(textFont)
    Theme.Colorize(body.EditBox.Instructions, 0.35, 0.35, 0.35)
    body.EditBox:SetMaxLetters(0)
    body.EditBox.Instructions:SetText(L["Write your notes here..."])
    body.EditBox.Instructions:Hide()

    local function resizeBody()
        local width = math.max(1, body:GetWidth() - 18)
        body.EditBox:SetWidth(width)
        body.EditBox.Instructions:SetWidth(width)
    end

    body:SetScript("OnSizeChanged", resizeBody)
    resizeBody()

    local meta = Theme.CreateMutedText(panel, "")
    meta:SetPoint("BOTTOMLEFT", 12, 16)
    local saveButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    saveButton:SetSize(90, 22)
    saveButton:SetPoint("BOTTOMRIGHT", -110, 12)
    saveButton:SetText(L["Save"])

    meta:SetPoint("RIGHT", saveButton, "LEFT", -8, 0)
    meta:SetJustifyH("LEFT")
    meta:SetWordWrap(false)

    local deleteButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    deleteButton:SetSize(90, 22)
    deleteButton:SetPoint("BOTTOMRIGHT", -12, 12)
    deleteButton:SetText(L["Delete"])

    local overlay = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    overlay:SetAllPoints()
    overlay:SetFrameLevel(panel:GetFrameLevel() + 5)
    overlay:EnableMouse(true)
    overlay:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    overlay:SetBackdropColor(0.08, 0.08, 0.1, 0.96)
    overlay.label = Theme.CreateMutedText(overlay, L["No selection"])
    overlay.label:SetPoint("CENTER")

    local function fields()
        return {
            title = title:GetText() or "",
            body = body.EditBox:GetText() or "",
            tags = ns.Util.Split(tags:GetText() or ""),
        }
    end

    local function updateMeta()
        local note = object.noteID and Notes.Get(object.noteID)
        if not note then
            meta:SetText("")
            return
        end

        local created = ns.Util.FormatTime(note.created)
        local updated = ns.Util.FormatTime(note.updated)
        meta:SetText((L["Created: %s"]):format(created) .. "   " .. (L["Updated: %s"]):format(updated))
    end

    local function updateLink()
        local note = object.noteID and Notes.Get(object.noteID)
        local entry = note and ns.Widgets.LinkRows.ForLink(note.link)
        link:SetShown(entry ~= nil)
        unlinkButton:SetShown(entry ~= nil)
        if entry then
            link:SetEntry(entry)
        end
        body:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", 0, entry and -(LINK_HEIGHT + 22) or -22)
    end

    local function updatePlaceholders()
        titlePlaceholder:SetShown((title:GetText() or "") == "")
        tagsPlaceholder:SetShown((tags:GetText() or "") == "")
        body.EditBox.Instructions:SetShown((body.EditBox:GetText() or "") == "")
    end

    local function saveNow()
        local noteID = object.noteID
        if not noteID or object.suppress then
            return
        end

        Notes.Update(noteID, fields())
        updateMeta()
    end

    local function scheduleSave()
        local noteID = object.noteID
        if not noteID or object.suppress then
            return
        end

        ns.Debounce("notes-save", SAVE_DELAY, function()
            if object.noteID == noteID and not object.suppress then
                Notes.Update(noteID, fields())
                updateMeta()
            end
        end)
    end

    function object:Flush()
        if self.noteID and not self.suppress then
            Notes.Update(self.noteID, fields())
        end
    end

    function object:SetNote(noteID)
        -- Persist pending keystrokes of the currently open note before swapping
        -- buffers; the debounce closure would otherwise skip the old note.
        self:Flush()

        local note = noteID and Notes.Get(noteID)
        self.suppress = true
        self.noteID = note and noteID or nil

        if note then
            title:SetText(note.title or "")
            tags:SetText(table.concat(note.tags or {}, ", "))
            body.EditBox:SetText(note.body or "")
            overlay:Hide()
        else
            title:SetText("")
            tags:SetText("")
            body.EditBox:SetText("")

            title:ClearFocus()
            tags:ClearFocus()
            body.EditBox:ClearFocus()
            overlay:Show()
        end

        self.suppress = false
        updatePlaceholders()
        updateMeta()
        updateLink()
    end

    function object:Refresh()
        if self.noteID and not Notes.Get(self.noteID) then
            self:SetNote(nil)
            return
        end

        updateMeta()
        updateLink()
    end

    function object:Focus()
        if self.noteID and not self.suppress then
            title:SetFocus()
        end
    end

    title:SetScript("OnTextChanged", function()
        updatePlaceholders()
        scheduleSave()
    end)

    tags:SetScript("OnTextChanged", function()
        updatePlaceholders()
        scheduleSave()
    end)

    body.EditBox:SetScript("OnTextChanged", function(self)
        -- Keep the template behaviour (instructions visibility and scrolling).
        InputScrollFrame_OnTextChanged(self)

        if object.suppress then
            return
        end

        body.EditBox.Instructions:SetShown((self:GetText() or "") == "")
        scheduleSave()
    end)

    saveButton:SetScript("OnClick", function()
        if object.noteID then
            saveNow()
        end
    end)

    unlinkButton:SetScript("OnClick", function()
        Notes.Unlink(object.noteID)
        updateLink()
    end)

    deleteButton:SetScript("OnClick", function()
        local noteID = object.noteID
        local note = noteID and Notes.Get(noteID)
        if not note then
            return
        end

        local name = ns.Util.Trim(note.title)
        ns.Widgets.Confirm((L['Delete note "%s"?']):format(name ~= "" and name or L["Untitled"]), function()
            Notes.Delete(noteID)
            if object.noteID == noteID then
                object:SetNote(nil)
            end
        end)
    end)

    function object:IsEmpty()
        return self.noteID == nil
    end

    object.panel = panel
    object.title = title
    object.body = body
    object.tags = tags
    object.link = link
    object.unlinkButton = unlinkButton

    -- Notes are auto-saved with a debounce; force a final write before the
    -- client stores SavedVariables on logout/reload.
    ns.On("PLAYER_LOGOUT", object, function()
        object:Flush()
    end)

    return object
end

local function build(parent)
    local editor
    local list

    list = ns.Modules.NotesList.Build(parent, function(noteID)
        editor:SetNote(noteID)
    end, function()
        if not ns.charDB then
            return
        end

        local noteID = Notes.Create({})
        list:Select(noteID)
        editor:SetNote(noteID)
        editor:Focus()
    end)

    editor = NotesEditor.Build(parent)

    local view = { list = list, editor = editor }

    function view:Flush()
        editor:Flush()
    end

    function view:Reveal(noteID)
        list:Select(noteID)
        editor:SetNote(noteID)
    end

    return view
end

ns.RegisterModule({
    id = "notes",
    title = L["Notes"],
    icon = Constants.icons.notes,
    order = 120,
    section = "Records",
    build = build,
    refresh = function(view)
        view.list:Refresh()
        view.editor:Refresh()
    end,
})
