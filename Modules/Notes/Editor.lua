local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Notes = ns.Services.Notes
local Locations = ns.Services.Locations
local LinkRows = ns.Widgets.LinkRows

local NotesEditor = {}
ns.Modules.NotesEditor = NotesEditor

local SAVE_DELAY = 0.6
local MENTIONS_DELAY = 0.3
local LINK_HEIGHT = 26
local ROW_GAP = 4
local FOOTER_HEIGHT = 46
local MAX_MENTION_ROWS = 3
local MODE_WIDTH = 150
local MODE_LABEL_WIDTH = 130

local mentionRow = {
    item = LinkRows.Item,
    quest = LinkRows.Quest,
    spell = LinkRows.Spell,
}

-- Rows for the items, quests and spells linked in the text of a note.
local function mentionRows(text)
    local rows = {}
    for _, mention in ipairs(Notes.Mentions(text)) do
        local build = mentionRow[mention.kind]
        if build then
            rows[#rows + 1] = build(mention.id)
        end
    end

    return rows
end

function NotesEditor.Build(parent)
    local object = { noteID = nil, suppress = false, targetMode = ns.dataMode or "account" }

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
    tags:SetPoint("TOPRIGHT", title, "TOPRIGHT", -(MODE_WIDTH + MODE_LABEL_WIDTH + 14), -10)
    tags:SetHeight(24)
    tags:SetAutoFocus(false)
    tags:SetMaxLetters(200)
    tags:SetTextInsets(6, 6, 0, 0)

    local tagsPlaceholder = Theme.CreateMutedText(panel, L["Tags"])
    tagsPlaceholder:SetPoint("LEFT", tags, "LEFT", 8, 0)

    -- A new note can be written into either data mode. The choice is only open
    -- until the note exists; an existing note keeps the mode it was created in.
    local modeDropdown
    modeDropdown = ns.Widgets.CreateMenuDropdown(panel, {
        showValue = true,
        sections = {
            {
                title = L["Save note in"],
                items = {
                    { id = "account", label = "Account mode" },
                    { id = "character", label = "Character mode" },
                },
                getValue = function()
                    return object.targetMode or ns.dataMode or "account"
                end,
                setValue = function(value)
                    object.targetMode = value
                end,
            },
        },
    })
    modeDropdown:SetWidth(MODE_WIDTH)
    modeDropdown:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Save note in"])
        GameTooltip:AddLine(
            L["Account notes are shared with all characters; character notes stay with this one."],
            1,
            1,
            1,
            true
        )
        GameTooltip:Show()
    end)
    modeDropdown:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local modeLabel = Theme.CreateMutedText(panel, L["Save note in"], "details")
    modeLabel:SetJustifyH("RIGHT")
    modeLabel:SetWidth(MODE_LABEL_WIDTH)
    modeLabel:SetPoint("TOPLEFT", tags, "TOPRIGHT", 4, 0)
    modeDropdown:SetPoint("TOPLEFT", modeLabel, "TOPRIGHT", 6, 0)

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

    -- The place of the note: a click shows it on the map, a right-click sets a waypoint.
    local place = ns.Widgets.CreateListRow(panel, LINK_HEIGHT)
    place:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    place:SetScript("OnClick", function(self, button)
        local spot = self.entry and self.entry.spot
        if not spot then
            return
        end

        if button == "RightButton" then
            Locations.SetWaypoint(spot, spot.label)
        else
            ns.UI.MapPins.Show({ spot }, spot)
        end
    end)
    place:Hide()

    local removePlaceButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    removePlaceButton:SetSize(90, 22)
    removePlaceButton:SetPoint("LEFT", place, "RIGHT", 4, 0)
    removePlaceButton:SetText(L["Remove"])
    removePlaceButton:Hide()

    local body = CreateFrame("ScrollFrame", nil, panel, "InputScrollFrameTemplate")
    body:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", 0, -22)
    body:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, FOOTER_HEIGHT)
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

    -- Items, quests and spells that were shift-clicked into the text.
    local mentions = ns.Widgets.CreateLinkList(panel)
    mentions.scroll:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 8, FOOTER_HEIGHT)
    mentions.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, FOOTER_HEIGHT)
    mentions.scroll:Hide()

    local mentionsLabel = Theme.CreateMutedText(panel, L["Mentioned"], "details")
    mentionsLabel:SetPoint("BOTTOMLEFT", mentions.scroll, "TOPLEFT", 4, 4)
    mentionsLabel:Hide()

    local meta = Theme.CreateMutedText(panel, "")
    meta:SetPoint("BOTTOMLEFT", 12, 16)
    local saveButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    saveButton:SetSize(90, 22)
    saveButton:SetPoint("BOTTOMRIGHT", -110, 12)
    saveButton:SetText(L["Save"])

    local placeButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    placeButton:SetSize(110, 22)
    placeButton:SetPoint("RIGHT", saveButton, "LEFT", -4, 0)
    placeButton:SetText(L["Set place"])

    meta:SetPoint("RIGHT", placeButton, "LEFT", -8, 0)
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

    -- The selector stays usable while the empty editor shows its overlay.
    modeDropdown:SetFrameLevel(overlay:GetFrameLevel() + 1)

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

    local function placeEntry(note, spot)
        local title = ns.Util.Trim(note.title)
        spot.label = title ~= "" and title or L["Untitled"]
        return {
            key = "place",
            spot = spot,
            text = ns.Compat.MapName(spot.mapID) or L["No zone"],
            icon = Constants.icons.location,
            mapSpot = spot,
            value = Locations.Format(spot),
            note = L["Click: show on map"] .. "\n" .. L["Right-click: set waypoint"],
            noteColor = { 0.6, 0.6, 0.6 },
        }
    end

    -- The record and the place of the note stand between the tags and the text.
    local function updateLink()
        local note = object.noteID and Notes.Get(object.noteID)
        local entry = note and LinkRows.ForLink(note.link)
        link:SetShown(entry ~= nil)
        unlinkButton:SetShown(entry ~= nil)
        local y = -8
        if entry then
            link:SetEntry(entry)
            y = y - LINK_HEIGHT - ROW_GAP
        end

        local spot = Notes.Spot(note)
        place:SetShown(spot ~= nil)
        removePlaceButton:SetShown(spot ~= nil)
        placeButton:SetEnabled(note ~= nil)
        place:ClearAllPoints()
        place:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", -4, y)
        place:SetPoint("TOPRIGHT", tags, "BOTTOMRIGHT", -94, y)
        if spot then
            place:SetEntry(placeEntry(note, spot))
            y = y - LINK_HEIGHT - ROW_GAP
        end
        body:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", 0, y - 14)
    end

    local function updateMentions()
        local rows = object.noteID and mentionRows(body.EditBox:GetText()) or {}
        local visible = math.min(#rows, MAX_MENTION_ROWS)
        local height = visible * Constants.layout.rowHeight
        mentions.scroll:SetShown(visible > 0)
        mentionsLabel:SetShown(visible > 0)
        mentions.scroll:SetHeight(math.max(1, height))
        mentions:SetData(rows)
        body:SetPoint(
            "BOTTOMRIGHT",
            panel,
            "BOTTOMRIGHT",
            -12,
            visible > 0 and FOOTER_HEIGHT + height + 22 or FOOTER_HEIGHT
        )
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

    function object:TargetMode()
        return self.targetMode or ns.dataMode or "account"
    end

    function object:CreateNote(newFields)
        local mode = self:TargetMode()
        if ns.dataMode ~= mode then
            ns.SetDataMode(mode)
        end

        self.targetMode = mode
        return Notes.Create(newFields or {})
    end

    function object:SetNote(noteID)
        -- Persist pending keystrokes of the currently open note before swapping
        -- buffers; the debounce closure would otherwise skip the old note.
        self:Flush()

        local note = noteID and Notes.Get(noteID)
        self.suppress = true
        self.noteID = note and noteID or nil
        self.targetMode = ns.dataMode
        modeDropdown:SetEnabled(note == nil)
        modeDropdown:Sync()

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
        updateMentions()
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
        ns.Debounce("notes-mentions", MENTIONS_DELAY, updateMentions)
    end)

    -- Shift-clicking an item, quest or spell while the text has the focus adds its link.
    ns.Compat.HookInsertLink(function(text)
        if object.noteID and body.EditBox:HasFocus() then
            body.EditBox:Insert(text)
        end
    end)

    placeButton:SetScript("OnClick", function()
        local spot = Locations.Here()
        if not spot then
            ns.Announce(L["Notes"], L["The client gives no position here."], ns.ChatColors.muted)
            return
        end

        Notes.SetSpot(object.noteID, spot)
        updateLink()
    end)

    removePlaceButton:SetScript("OnClick", function()
        Notes.SetSpot(object.noteID, nil)
        updateLink()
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
    object.mode = modeDropdown
    object.modeLabel = modeLabel
    object.link = link
    object.unlinkButton = unlinkButton
    object.place = place
    object.placeButton = placeButton
    object.removePlaceButton = removePlaceButton
    object.mentions = mentions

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

        local noteID = editor:CreateNote()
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
    title = "Notes",
    icon = Constants.icons.notes,
    order = 120,
    section = "Records",
    build = build,
    refresh = function(view)
        view.list:Refresh()
        view.editor:Refresh()
    end,
})
