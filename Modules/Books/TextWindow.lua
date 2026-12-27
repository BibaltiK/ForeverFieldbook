local _, ns = ...

-- A window with the text of a writing, to copy it whole or in parts and to mark
-- passages with the highlighter. The game cannot reach the clipboard, so the
-- text is shown selected for Ctrl+C and the player selects parts with the mouse.
local L = ns.L
local Theme = ns.UI.Theme
local BookMarks = ns.Services.BookMarks

local BooksTextWindow = {}
ns.Modules.BooksTextWindow = BooksTextWindow

-- Put in place of the selection to find out where it was. The client tells the
-- cursor but not the selection.
local SELECTION_MARK = "{{ffb-selection}}"
local SWATCH_SIZE = 20
local HELP_PADDING = 12
local SCROLL_BAR_WIDTH = 24

local window

local function setHint(text, isProblem)
    window.hint:SetText(text)
    if isProblem then
        window.hint:SetTextColor(1, 0.3, 0.3)
    else
        window.hint:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
    end
end

local function showText(text)
    window.fixed = text
    window.restoring = true
    window.box:SetText(text)
    window.restoring = false
end

-- The selection as 0-based byte offset and length, or nil without one.
local function readSelection()
    local box = window.box
    local text = box:GetText()
    if text:find(SELECTION_MARK, 1, true) then
        return nil
    end

    window.restoring = true
    box:Insert(SELECTION_MARK)
    local changed = box:GetText()
    window.restoring = false

    local at = changed:find(SELECTION_MARK, 1, true)
    local length = #text - (#changed - #SELECTION_MARK)
    if not at then
        return nil
    end

    showText(text)
    box:SetCursorPosition(at - 1)
    if length <= 0 then
        return nil
    end

    return at - 1, length
end

local function helpText()
    local items = {
        {
            L["Copy everything"],
            L["The whole text is selected when the window opens: Ctrl+C copies it. Select all selects it again."],
        },
        {
            L["Copy a passage"],
            L["Click and drag with the mouse over the passage, then press Ctrl+C. Only the selection is copied."],
        },
        {
            L["Highlighter"],
            L["Select a passage and click a color. It shows in that ink on the parchment of the library. Marking it again in another color recolors it."],
        },
        {
            L["Remove marking"],
            L["Takes the marks off the selected passage. Parts of a mark outside the selection stay."],
        },
        {
            L["Marked passages"],
            L["Lists every marked passage under its page, ready to copy. Whole text shows the full writing again."],
        },
    }

    local accent = Theme.colors.accent
    local heading = ("|cff%02x%02x%02x"):format(accent[1] * 255, accent[2] * 255, accent[3] * 255)
    local lines = {}
    for _, item in ipairs(items) do
        lines[#lines + 1] = heading .. item[1] .. "|r\n" .. item[2]
    end
    lines[#lines + 1] =
        L["The title and the page headings can be copied but not marked. Typing does not change the text; Escape closes the window."]

    return table.concat(lines, "\n\n")
end

local function toggleHelp()
    local help = window.help
    if help:IsShown() then
        help:Hide()
        return
    end

    help.text:SetText(helpText())
    help:Show()
end

local function render()
    local entry = window.entry
    window.help:Hide()
    window.title:SetText(ns.Services.Books.Title(entry))
    window.wholeButton:SetEnabled(window.mode ~= "whole")
    window.passagesButton:SetEnabled(window.mode ~= "passages")
    window.markRow:SetShown(window.mode == "whole")

    if window.mode == "passages" then
        local passages = BookMarks.Passages(entry)
        showText(passages or "")
        setHint(
            passages and L["Ctrl+C copies the selected text. %d KB."]:format(math.ceil(#passages / 1024))
                or L["No passages marked yet."]
        )
    else
        local text, segments = BookMarks.Compose(entry)
        window.segments = segments
        showText(text)
        setHint(L["Select a passage with the mouse; Ctrl+C copies the selection. The highlighter marks it."])
    end

    window.box:SetFocus()
    window.box:HighlightText()
end

local function mark(color)
    local start, length = readSelection()
    if not start then
        setHint(L["Select a passage with the mouse first."], true)
        return
    end

    if not BookMarks.Apply(window.entry, window.segments, start, length, color) then
        setHint(L["Only the text of the pages can be marked."], true)
        return
    end

    setHint(color and L["Passage marked."] or L["Marking removed."])
    if window.onChanged then
        window.onChanged()
    end
end

local function createButton(parent, width, label, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    return button
end

local function createSwatch(parent, color)
    local swatch = CreateFrame("Button", nil, parent, "BackdropTemplate")
    swatch:SetSize(SWATCH_SIZE, SWATCH_SIZE)
    swatch:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    swatch:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 1)

    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    fill:SetColorTexture(
        tonumber(color.hex:sub(1, 2), 16) / 255,
        tonumber(color.hex:sub(3, 4), 16) / 255,
        tonumber(color.hex:sub(5, 6), 16) / 255,
        1
    )

    swatch:SetScript("OnClick", function()
        mark(color.id)
    end)
    swatch:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3], 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Mark in %s"]:format(L[color.label]))
        GameTooltip:Show()
    end)
    swatch:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 1)
        GameTooltip:Hide()
    end)

    return swatch
end

-- An opaque sheet over the text and the highlighter while the help is open.
local function buildHelp(frame)
    local help = Theme.CreatePanel(frame)
    local background = Theme.colors.panel
    help:SetBackdropColor(background[1], background[2], background[3], 1)
    help:SetPoint("TOPLEFT", 16, -46)
    help:SetPoint("BOTTOMRIGHT", -16, 44)
    help:SetFrameLevel(frame:GetFrameLevel() + 20)
    help:EnableMouse(true)
    help:Hide()
    frame.help = help

    local scroll = CreateFrame("ScrollFrame", nil, help, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", HELP_PADDING, -HELP_PADDING)
    scroll:SetPoint("BOTTOMRIGHT", -HELP_PADDING - SCROLL_BAR_WIDTH, HELP_PADDING)
    -- Read by the template: no bar while everything fits.
    scroll.scrollBarHideable = true
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local text = Theme.CreateText(content, "GameFontHighlight", "", "details")
    text:SetPoint("TOPLEFT")
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    help.text = text

    local function layout()
        local width = math.max(1, scroll:GetWidth())
        text:SetWidth(width)
        content:SetSize(width, text:GetStringHeight())
    end
    scroll:SetScript("OnSizeChanged", layout)
    help:SetScript("OnShow", layout)
    Theme.OnFontsChanged(layout)
end

local function build()
    local frame = Theme.CreatePanel(UIParent)
    frame:SetSize(620, 480)
    frame:SetPoint("CENTER")
    -- Above the Fieldbook window, which shares DIALOG and rises when clicked.
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    frame:Hide()
    window = frame

    frame.passagesButton = createButton(frame, 140, L["Marked passages"], function()
        frame.mode = "passages"
        render()
    end)
    local helpButton = createButton(frame, 22, "?", toggleHelp)
    helpButton:SetPoint("TOPRIGHT", -16, -12)
    helpButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["Help"])
        GameTooltip:AddLine(L["Explains how to copy and mark the text."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    helpButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    frame.helpButton = helpButton

    frame.passagesButton:SetPoint("RIGHT", helpButton, "LEFT", -6, 0)
    frame.wholeButton = createButton(frame, 120, L["Whole text"], function()
        frame.mode = "whole"
        render()
    end)
    frame.wholeButton:SetPoint("RIGHT", frame.passagesButton, "LEFT", -6, 0)

    frame.title = Theme.CreateText(frame, "GameFontNormalLarge", "")
    frame.title:SetPoint("TOPLEFT", 16, -14)
    frame.title:SetPoint("RIGHT", frame.wholeButton, "LEFT", -12, 0)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)
    Theme.AddTitleBar(frame, frame.title, 16)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "InputScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 20, -50)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -32, 104)
    scroll.CharCount:Hide()
    local box = scroll.EditBox
    box:SetFontObject("ChatFontNormal")
    box:SetMaxLetters(0)
    box:SetWidth(560)
    box.Instructions:SetText("")
    frame.box = box

    -- The text stays as it is; typing shows it again.
    box:SetScript("OnTextChanged", function(self, userInput)
        -- Keep the template behaviour (scrolling with the cursor).
        InputScrollFrame_OnTextChanged(self)
        if userInput and not frame.restoring and self:GetText() ~= frame.fixed then
            showText(frame.fixed)
        end
    end)
    box:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)

    frame.hint = Theme.CreateMutedText(frame, "")
    frame.hint:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", -4, -12)
    frame.hint:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    frame.hint:SetJustifyH("LEFT")

    local markRow = CreateFrame("Frame", nil, frame)
    markRow:SetPoint("BOTTOMLEFT", 16, 48)
    markRow:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    markRow:SetHeight(24)
    frame.markRow = markRow

    local markLabel = Theme.CreateText(markRow, "GameFontNormal", L["Highlighter"])
    markLabel:SetPoint("LEFT", 0, 0)

    frame.swatches = {}
    local previous = markLabel
    for _, color in ipairs(BookMarks.COLORS) do
        local swatch = createSwatch(markRow, color)
        swatch:SetPoint("LEFT", previous, "RIGHT", previous == markLabel and 10 or 6, 0)
        frame.swatches[color.id] = swatch
        previous = swatch
    end

    local removeButton = createButton(markRow, 160, L["Remove marking"], function()
        mark(nil)
    end)
    removeButton:SetPoint("LEFT", previous, "RIGHT", 12, 0)

    local selectAll = createButton(frame, 130, L["Select all"], function()
        box:SetFocus()
        box:HighlightText()
    end)
    selectAll:SetPoint("BOTTOMLEFT", 16, 14)

    local close = createButton(frame, 120, CLOSE, function()
        frame:Hide()
    end)
    close:SetPoint("BOTTOMRIGHT", -16, 14)

    buildHelp(frame)

    frame:SetScript("OnHide", function()
        frame.entry = nil
        frame.key = nil
        frame.onChanged = nil
    end)
end

-- Opens the text of the writing `entry` under `key` and returns the window.
-- `onChanged` runs after its marks changed.
function BooksTextWindow.Open(key, entry, onChanged)
    if not window then
        build()
    end

    window.key = key
    window.entry = entry
    window.onChanged = onChanged
    window.mode = "whole"
    window:Show()
    render()
    return window
end

-- Closes the window while it shows the writing under `key`.
function BooksTextWindow.Close(key)
    if window and window:IsShown() and window.key == key then
        window:Hide()
    end
end
