local _, ns = ...

-- A small dialog with the fields From and To for the date filter of the lists.
local Widgets = ns.Widgets
local Theme = ns.UI.Theme
local L = ns.L

local dialog

local function createField(parent, label, anchor)
    local title = Theme.CreateText(parent, "GameFontHighlight", label)
    title:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -14)
    title:SetWidth(60)
    title:SetJustifyH("LEFT")

    local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    field:SetSize(150, 24)
    field:SetPoint("LEFT", title, "RIGHT", 10, 0)
    field:SetAutoFocus(false)
    field:SetMaxLetters(10)
    field:SetTextInsets(6, 6, 0, 0)

    return title, field
end

local function build()
    local frame = Theme.CreatePanel(UIParent)
    frame:SetSize(300, 190)
    frame:SetPoint("CENTER")
    -- Above the Fieldbook window, which shares DIALOG and rises when clicked.
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:Hide()

    local heading = Theme.CreateText(frame, "GameFontNormalLarge", L["Period"])
    heading:SetPoint("TOPLEFT", 16, -14)

    local fromTitle, from = createField(frame, L["From"], heading)
    local toTitle, to = createField(frame, L["To"], fromTitle)
    toTitle:SetPoint("TOPLEFT", fromTitle, "BOTTOMLEFT", 0, -18)
    Theme.AddTitleBar(frame, heading, 16)

    local hint = Theme.CreateMutedText(frame, "")
    hint:SetPoint("TOPLEFT", toTitle, "BOTTOMLEFT", 0, -16)
    hint:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")

    local accept = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    accept:SetSize(100, 22)
    accept:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -4, 14)
    accept:SetText(L["Apply"])

    local cancel = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    cancel:SetSize(100, 22)
    cancel:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 4, 14)
    cancel:SetText(L["Cancel"])

    local function apply()
        local first = ns.Util.ParseDate(from:GetText())
        local last = ns.Util.Trim(to:GetText()) == "" and ns.Util.StartOfDay(time()) or ns.Util.ParseDate(to:GetText())
        if not first or not last then
            hint:SetText(L["Unknown date. Example: %s"]:format(ns.Util.FormatDateInput(time())))
            hint:SetTextColor(1, 0.3, 0.3)
            return
        end

        if first > last then
            first, last = last, first
        end
        frame:Hide()
        frame.onAccept(first, last)
    end

    accept:SetScript("OnClick", apply)
    cancel:SetScript("OnClick", function()
        frame:Hide()
    end)
    for _, field in ipairs({ from, to }) do
        field:SetScript("OnEnterPressed", apply)
        field:SetScript("OnEscapePressed", function()
            frame:Hide()
        end)
    end
    from:SetScript("OnTabPressed", function()
        to:SetFocus()
    end)
    to:SetScript("OnTabPressed", function()
        from:SetFocus()
    end)

    frame.from = from
    frame.to = to
    frame.hint = hint
    frame.accept = accept
    return frame
end

-- Asks for the first and the last day of a period; `onAccept(first, last)`
-- receives midnight of both days. Empty To means today.
function Widgets.OpenDateRange(first, last, onAccept)
    dialog = dialog or build()
    dialog.onAccept = onAccept
    dialog.from:SetText(first and ns.Util.FormatDateInput(first) or "")
    dialog.to:SetText(ns.Util.FormatDateInput(last or time()))
    dialog.hint:SetText(L["Example: %s"]:format(ns.Util.FormatDateInput(time())))
    dialog.hint:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
    dialog:Show()
    dialog.from:SetFocus()
    return dialog
end
