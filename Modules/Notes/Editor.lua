local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Notes = ns.Services.Notes
local Locations = ns.Services.Locations
local LinkRows = ns.Widgets.LinkRows

local NotesEditor = {}
ns.Modules.NotesEditor = NotesEditor

local MENTIONS_DELAY = 0.3
local LINK_HEIGHT = 26
local ROW_GAP = 4
local FOOTER_HEIGHT = 46
local MAX_MENTION_ROWS = 3
local MODE_WIDTH = 150
local MODE_LABEL_WIDTH = 130
local MODE_GAP = 8
local TAGS_HEIGHT = 24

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
    -- `saved` holds the stored state of the open note, or empty fields for a
    -- new one; nil while no note is open. `draft` holds its link and place.
    local object = { noteID = nil, suppress = false, targetMode = ns.dataMode or "account" }
    local draft = {}
    local updateMeta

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
    tags:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", -(MODE_WIDTH + MODE_GAP + MODE_LABEL_WIDTH + MODE_GAP), -10)
    tags:SetHeight(TAGS_HEIGHT)
    tags:SetAutoFocus(false)
    tags:SetMaxLetters(200)
    tags:SetTextInsets(6, 6, 0, 0)

    local tagsPlaceholder = Theme.CreateMutedText(panel, L["Tags"])
    tagsPlaceholder:SetPoint("LEFT", tags, "LEFT", 8, 0)

    -- Every note can be stored in either data mode. Saving a note in the other
    -- mode moves it there.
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
                    updateMeta()
                end,
            },
        },
    })
    -- Same row and height as the tags field, flush with the right edge of the title.
    modeDropdown:SetSize(MODE_WIDTH, TAGS_HEIGHT)
    modeDropdown:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -10)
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
    modeLabel:SetPoint("RIGHT", modeDropdown, "LEFT", -MODE_GAP, 0)

    -- The record the note belongs to; a click opens it.
    local link = ns.Widgets.CreateListRow(panel, LINK_HEIGHT)
    link.cards = true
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
    place.cards = true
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

    local function tagsKey(text)
        return table.concat(ns.Util.Split(text or ""), ",")
    end

    local function fields()
        return {
            title = title:GetText() or "",
            body = body.EditBox:GetText() or "",
            tags = ns.Util.Split(tags:GetText() or ""),
            link = draft.link,
            spot = draft.spot,
        }
    end

    -- Whether the editor holds input that differs from the stored note. A new
    -- note counts once it has any content; its data mode alone is no content.
    local function isDirty()
        local saved = object.saved
        if not saved then
            return false
        end

        return (title:GetText() or "") ~= saved.title
            or (body.EditBox:GetText() or "") ~= saved.body
            or tagsKey(tags:GetText()) ~= saved.tags
            or draft.link ~= saved.link
            or draft.spot ~= saved.spot
            or (object.noteID ~= nil and object.targetMode ~= saved.mode)
    end

    function updateMeta()
        local note = object.noteID and Notes.Get(object.noteID)
        local text = ""
        if note then
            local created = ns.Util.FormatTime(note.created)
            local updated = ns.Util.FormatTime(note.updated)
            text = (L["Created: %s"]):format(created) .. "   " .. (L["Updated: %s"]):format(updated)
        end

        local dirty = isDirty()
        if dirty then
            text = ns.Util.JoinParts(text, L["Unsaved changes"])
        end
        meta:SetText(text)
        saveButton:SetEnabled(object.saved ~= nil and (dirty or object.noteID == nil))
    end

    local function placeEntry(spot)
        local noteTitle = ns.Util.Trim(title:GetText() or "")
        spot.label = noteTitle ~= "" and noteTitle or L["Untitled"]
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
        local entry = LinkRows.ForLink(draft.link)
        link:SetShown(entry ~= nil)
        unlinkButton:SetShown(entry ~= nil)
        local y = -8
        if entry then
            link:SetEntry(entry)
            y = y - LINK_HEIGHT - ROW_GAP
        end

        local spot = Notes.Spot(draft)
        place:SetShown(spot ~= nil)
        removePlaceButton:SetShown(spot ~= nil)
        placeButton:SetEnabled(object.saved ~= nil)
        place:ClearAllPoints()
        place:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", -4, y)
        place:SetPoint("TOPRIGHT", tags, "BOTTOMRIGHT", -94, y)
        if spot then
            place:SetEntry(placeEntry(spot))
            y = y - LINK_HEIGHT - ROW_GAP
        end
        body:SetPoint("TOPLEFT", tags, "BOTTOMLEFT", 0, y - 14)
    end

    local function updateMentions()
        local rows = object.saved and mentionRows(body.EditBox:GetText()) or {}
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

    -- Fills the editor with `source`, a stored note when `noteID` is given and
    -- the fields of a new note otherwise. Without `source` the editor closes.
    local function fill(source, noteID)
        local mode = ns.dataMode or "account"
        local tagText = source and table.concat(source.tags or {}, ", ") or ""

        object.suppress = true
        object.noteID = source and noteID or nil
        draft.link = source and source.link or nil
        draft.spot = source and source.spot or nil
        object.targetMode = mode
        object.saved = nil
        if source then
            object.saved = noteID
                    and {
                        title = source.title or "",
                        body = source.body or "",
                        tags = tagsKey(tagText),
                        link = source.link,
                        spot = source.spot,
                        mode = mode,
                    }
                or { title = "", body = "", tags = "" }
        end

        title:SetText(source and source.title or "")
        tags:SetText(tagText)
        body.EditBox:SetText(source and source.body or "")
        if not source then
            title:ClearFocus()
            tags:ClearFocus()
            body.EditBox:ClearFocus()
        end
        overlay:SetShown(source == nil)
        modeDropdown:SetEnabled(source ~= nil)
        modeDropdown:Sync()
        deleteButton:SetEnabled(source ~= nil)
        object.suppress = false

        updatePlaceholders()
        updateMeta()
        updateLink()
        updateMentions()
    end

    -- Writes the editor into the chosen data mode. A note that changes its mode
    -- moves to the other store, and the view follows it there.
    local function save()
        if not object.saved or not ns.charDB then
            return nil
        end

        local current = fields()
        local noteID = object.noteID
        local mode = object:TargetMode()
        local note = noteID and Notes.Get(noteID)
        if note and mode == object.saved.mode then
            Notes.Update(noteID, current)
            if note.link ~= current.link then
                Notes.Unlink(noteID)
            end
            if note.spot ~= current.spot then
                Notes.SetSpot(noteID, Notes.Spot(current))
            end
        else
            if note then
                current.created = note.created
                Notes.Delete(noteID)
            end
            if ns.dataMode ~= mode then
                ns.SetDataMode(mode)
            end
            noteID = Notes.Create(current)
        end

        fill(noteID and Notes.Get(noteID), noteID)
        if object.onSaved then
            object.onSaved(noteID)
        end
        return noteID
    end

    function object:TargetMode()
        return self.targetMode or ns.dataMode or "account"
    end

    function object:HasUnsavedChanges()
        return isDirty()
    end

    function object:Save()
        return save()
    end

    -- Shows a stored note, or closes the editor without `noteID`. Unsaved input
    -- is dropped; ConfirmLeave asks about it first.
    function object:SetNote(noteID)
        fill(noteID and Notes.Get(noteID), noteID)
    end

    -- Opens a new note that is stored only when it is saved. `newFields` may
    -- hold its title, link and place.
    function object:NewNote(newFields)
        fill(newFields or {}, nil)
    end

    -- Runs `proceed` once the open input may be left. With unsaved changes the
    -- user saves, discards or cancels them; on cancel `cancel` runs instead.
    function object:ConfirmLeave(proceed, cancel)
        if not isDirty() then
            if proceed then
                proceed()
            end
            return
        end

        ns.Widgets.ConfirmUnsaved(L["The note has unsaved changes. Save them?"], {
            onSave = function()
                save()
                if proceed then
                    proceed()
                end
            end,
            onDiscard = function()
                self:SetNote(self.noteID)
                if proceed then
                    proceed()
                end
            end,
            onCancel = cancel,
        })
    end

    -- A note of the other data mode, or one deleted elsewhere, closes. A new
    -- note keeps its input.
    function object:Refresh()
        if self.noteID and (self.saved.mode ~= ns.dataMode or not Notes.Get(self.noteID)) then
            self:SetNote(nil)
            return
        end

        updateMeta()
        updateLink()
    end

    function object:Focus()
        if self.saved and not self.suppress then
            title:SetFocus()
        end
    end

    local function onFieldChanged()
        updatePlaceholders()
        if not object.suppress then
            updateMeta()
        end
    end

    title:SetScript("OnTextChanged", onFieldChanged)
    tags:SetScript("OnTextChanged", onFieldChanged)

    body.EditBox:SetScript("OnTextChanged", function(self)
        -- Keep the template behaviour (instructions visibility and scrolling).
        InputScrollFrame_OnTextChanged(self)

        if object.suppress then
            return
        end

        body.EditBox.Instructions:SetShown((self:GetText() or "") == "")
        updateMeta()
        ns.Debounce("notes-mentions", MENTIONS_DELAY, updateMentions)
    end)

    -- Shift-clicking an item, quest or spell while the text has the focus adds its link.
    ns.Compat.HookInsertLink(function(text)
        if object.saved and body.EditBox:HasFocus() then
            body.EditBox:Insert(text)
        end
    end)

    placeButton:SetScript("OnClick", function()
        local spot = Locations.Here()
        if not spot then
            ns.Announce(L["Notes"], L["The client gives no position here."], ns.ChatColors.muted)
            return
        end

        draft.spot = Locations.Encode(spot)
        updateLink()
        updateMeta()
    end)

    removePlaceButton:SetScript("OnClick", function()
        draft.spot = nil
        updateLink()
        updateMeta()
    end)

    saveButton:SetScript("OnClick", save)

    unlinkButton:SetScript("OnClick", function()
        draft.link = nil
        updateLink()
        updateMeta()
    end)

    -- A stored note is deleted after a confirmation; a new one is only dropped.
    deleteButton:SetScript("OnClick", function()
        local noteID = object.noteID
        if not noteID then
            object:SetNote(nil)
            return
        end

        local name = ns.Util.Trim(title:GetText() or "")
        ns.Widgets.Confirm((L['Delete note "%s"?']):format(name ~= "" and name or L["Untitled"]), function()
            Notes.Delete(noteID)
            if object.noteID == noteID then
                object:SetNote(nil)
            end
        end)
    end)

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
    object.saveButton = saveButton
    object.deleteButton = deleteButton
    object.mentions = mentions

    fill(nil)
    return object
end

local function build(parent)
    local editor
    local list

    -- Opens `noteID` in the editor once unsaved input of the open note is
    -- saved or discarded; on cancel the list keeps the open note selected.
    local function open(noteID)
        if noteID == editor.noteID and editor.saved then
            list:Select(noteID)
            return
        end

        list:Select(editor.noteID)
        editor:ConfirmLeave(function()
            list:Select(noteID)
            editor:SetNote(noteID)
        end)
    end

    local function newNote(fields)
        if not ns.charDB then
            return
        end

        list:Select(editor.noteID)
        editor:ConfirmLeave(function()
            list:Select(nil)
            editor:NewNote(fields)
            editor:Focus()
        end)
    end

    list = ns.Modules.NotesList.Build(parent, open, function()
        newNote()
    end)

    editor = NotesEditor.Build(parent)
    editor.onSaved = function(noteID)
        list:Refresh()
        list:Select(noteID)
    end

    local view = { list = list, editor = editor }

    function view:ConfirmLeave(proceed, cancel)
        editor:ConfirmLeave(proceed, cancel)
    end

    function view:Reveal(noteID)
        open(noteID)
    end

    function view:NewNote(fields)
        newNote(fields)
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
