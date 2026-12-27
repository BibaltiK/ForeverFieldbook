local _, ns = ...

-- A window with a large text field. The game cannot reach the clipboard, so
-- exports are shown selected for Ctrl+C and imports are pasted with Ctrl+V.
local Widgets = ns.Widgets
local Theme = ns.UI.Theme
local L = ns.L

local dialog

local function build()
    local frame = Theme.CreatePanel(UIParent)
    frame:SetSize(560, 400)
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

    local title = Theme.CreateText(frame, "GameFontNormalLarge", "")
    title:SetPoint("TOPLEFT", 16, -14)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "InputScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 4, -14)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 74)
    scroll.CharCount:Hide()
    local box = scroll.EditBox
    box:SetFontObject("ChatFontSmall")
    box:SetMaxLetters(0)
    box:SetWidth(500)
    box.Instructions:SetText("")
    Theme.AddTitleBar(frame, title, 16)

    local hint = Theme.CreateMutedText(frame, "")
    hint:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", -4, -10)
    hint:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")

    local accept = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    accept:SetSize(120, 22)
    accept:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -4, 14)

    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(120, 22)
    close:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 4, 14)
    close:SetText(CLOSE)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    -- An export stays as it is; typing selects it again.
    box:SetScript("OnTextChanged", function(self, userInput)
        -- Keep the template behaviour (scrolling with the cursor).
        InputScrollFrame_OnTextChanged(self)
        if userInput and frame.fixed then
            self:SetText(frame.fixed)
            self:HighlightText()
        end
    end)
    box:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    accept:SetScript("OnClick", function()
        local problem = frame.onAccept(box:GetText())
        if problem then
            hint:SetText(problem)
            hint:SetTextColor(1, 0.3, 0.3)
            return
        end
        frame:Hide()
    end)

    frame.title, frame.box, frame.hint, frame.accept = title, box, hint, accept
    return frame
end

local function open(heading, hintText)
    dialog = dialog or build()
    dialog.title:SetText(heading)
    dialog.hint:SetText(hintText)
    dialog.hint:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
    dialog:Show()
    return dialog
end

-- Shows `text` selected, ready for Ctrl+C.
function Widgets.ShowText(heading, text)
    local frame = open(heading, L["Ctrl+C copies the selected text. %d KB."]:format(math.ceil(#text / 1024)))
    frame.fixed = text
    frame.onAccept = nil
    frame.accept:Hide()
    frame.box:SetText(text)
    frame.box:SetFocus()
    frame.box:HighlightText()
    return frame
end

-- Asks for pasted text. `onAccept(text)` returns nothing when it is done, or a
-- message that is shown while the window stays open.
function Widgets.AskText(heading, hintText, acceptLabel, onAccept)
    local frame = open(heading, hintText)
    frame.fixed = nil
    frame.onAccept = onAccept
    frame.accept:SetText(acceptLabel)
    frame.accept:Show()
    frame.box:SetText("")
    frame.box:SetFocus()
    return frame
end
