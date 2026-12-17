local _, ns = ...

local Widgets = ns.Widgets

local DIALOG = "FOREVER_FIELDBOOK_CONFIRM"
local pendingCallback = nil

-- One shared popup whose callback is replaced per request. Keeps the addon from
-- registering a growing number of StaticPopupDialogs.
StaticPopupDialogs[DIALOG] = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnAccept = function()
        local callback = pendingCallback
        pendingCallback = nil
        if callback then
            callback()
        end
    end,
    OnCancel = function()
        pendingCallback = nil
    end,
}

function Widgets.Confirm(text, onAccept)
    pendingCallback = onAccept
    StaticPopup_Show(DIALOG, text)
end

local PROMPT = "FOREVER_FIELDBOOK_PROMPT"
local MAX_LETTERS = 40
local pendingPrompt, promptDefault = nil, ""

-- Hands the trimmed text to the waiting callback; an empty text changes nothing.
local function acceptPrompt(dialog)
    local callback = pendingPrompt
    pendingPrompt = nil
    local text = (dialog:GetEditBox():GetText() or ""):match("^%s*(.-)%s*$")
    if callback and text ~= "" then
        callback(text)
    end
end

StaticPopupDialogs[PROMPT] = {
    text = "%s",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = true,
    maxLetters = MAX_LETTERS,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnShow = function(dialog)
        local editBox = dialog:GetEditBox()
        editBox:SetText(promptDefault)
        editBox:HighlightText()
    end,
    OnAccept = acceptPrompt,
    OnCancel = function()
        pendingPrompt = nil
    end,
    EditBoxOnEnterPressed = function(editBox)
        local dialog = editBox:GetParent()
        acceptPrompt(dialog)
        dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(editBox)
        editBox:GetParent():Hide()
    end,
}

-- Asks for a short text, such as a name, starting with `default`.
function Widgets.Prompt(text, default, onAccept)
    pendingPrompt, promptDefault = onAccept, default or ""
    StaticPopup_Show(PROMPT, text)
end

local choiceDialog

local function buildChoiceDialog()
    local Theme = ns.UI.Theme
    local L = ns.L

    local frame = Theme.CreatePanel(UIParent)
    frame:SetSize(400, 200)
    frame:SetPoint("CENTER")
    -- Above the Fieldbook window, which shares DIALOG and rises when clicked.
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:Hide()

    local text = Theme.CreateText(frame, "GameFontHighlight", "")
    text:SetPoint("TOPLEFT", 16, -16)
    text:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)

    local daysLabel = Theme.CreateText(frame, "GameFontHighlight", L["Days"])
    daysLabel:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -16)

    local days = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    days:SetSize(70, 24)
    days:SetPoint("LEFT", daysLabel, "RIGHT", 12, 0)
    days:SetAutoFocus(false)
    days:SetNumeric(true)
    days:SetMaxLetters(5)
    days:SetTextInsets(6, 6, 0, 0)

    local preview = Theme.CreateMutedText(frame, "")
    preview:SetPoint("TOPLEFT", daysLabel, "BOTTOMLEFT", 0, -12)
    preview:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    preview:SetJustifyH("LEFT")

    local check = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    check.Text:SetFontObject("GameFontHighlight")

    local accept = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    accept:SetSize(110, 22)
    accept:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -4, 14)
    accept:SetText(YES)

    local cancel = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    cancel:SetSize(110, 22)
    cancel:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 4, 14)
    cancel:SetText(NO)

    local function dayCount()
        return frame.withDays and tonumber(days:GetText()) or nil
    end

    local function update()
        local options = frame.options
        local count = frame.withDays and dayCount()
        accept:SetEnabled(not frame.withDays or count ~= nil)
        preview:SetText(options.preview and options.preview(count, check:GetChecked() == true) or "")
    end

    local function confirm()
        local options = frame.options
        frame:Hide()
        options.onAccept(check:GetChecked() == true, dayCount())
    end

    days:SetScript("OnTextChanged", update)
    days:SetScript("OnEnterPressed", function()
        if accept:IsEnabled() then
            confirm()
        end
    end)
    days:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    check:SetScript("OnClick", update)
    accept:SetScript("OnClick", confirm)
    cancel:SetScript("OnClick", function()
        frame:Hide()
    end)

    frame.text, frame.daysLabel, frame.days, frame.preview = text, daysLabel, days, preview
    frame.check, frame.accept, frame.update = check, accept, update
    return frame
end

-- A confirmation with the checkbox `options.check` and, with `options.days`, a
-- field for a number of days. `options.preview(days, checked)` returns a line shown below it, and
-- `options.onAccept(checked, days)` runs on Yes.
function Widgets.ConfirmChoice(options)
    choiceDialog = choiceDialog or buildChoiceDialog()
    local frame = choiceDialog
    frame.options = options
    frame.withDays = options.days ~= nil

    frame.text:SetText(options.text)
    frame.daysLabel:SetShown(frame.withDays)
    frame.days:SetShown(frame.withDays)
    frame.days:SetText(frame.withDays and tostring(options.days) or "")

    frame.check:ClearAllPoints()
    if frame.withDays then
        frame.check:SetPoint("TOPLEFT", frame.preview, "BOTTOMLEFT", -4, -10)
    else
        frame.check:SetPoint("TOPLEFT", frame.text, "BOTTOMLEFT", -4, -14)
    end
    frame.check.Text:SetText(options.check or "")
    frame.check:SetChecked(false)
    frame.check:SetShown(options.check ~= nil)
    frame:SetHeight((frame.withDays and 200 or 140) + (options.check and 30 or 0))

    frame.update()
    frame:Show()
    if frame.withDays then
        frame.days:SetFocus()
        frame.days:HighlightText()
    end

    return frame
end

local unsavedDialog

local function buildUnsavedDialog()
    local Theme = ns.UI.Theme
    local L = ns.L

    local frame = Theme.CreatePanel(UIParent)
    frame:SetSize(420, 120)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:Hide()

    local text = Theme.CreateText(frame, "GameFontHighlight", "")
    text:SetPoint("TOPLEFT", 16, -18)
    text:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    text:SetJustifyH("CENTER")
    text:SetWordWrap(true)

    local function answer(key)
        local handlers = frame.handlers
        frame.handlers = nil
        frame:Hide()
        if handlers and handlers[key] then
            handlers[key]()
        end
    end

    local function create(label, key)
        local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        button:SetSize(120, 22)
        button:SetText(label)
        button:SetScript("OnClick", function()
            answer(key)
        end)
        return button
    end

    local discard = create(L["Discard"], "onDiscard")
    discard:SetPoint("BOTTOM", frame, "BOTTOM", 0, 14)
    local save = create(L["Save"], "onSave")
    save:SetPoint("RIGHT", discard, "LEFT", -6, 0)
    local cancel = create(L["Cancel"], "onCancel")
    cancel:SetPoint("LEFT", discard, "RIGHT", 6, 0)

    frame.text = text
    return frame
end

-- Asks what happens to unsaved input before it is left: `handlers.onSave`,
-- `handlers.onDiscard` or `handlers.onCancel` runs. A new question replaces an
-- open one without an answer.
function Widgets.ConfirmUnsaved(text, handlers)
    unsavedDialog = unsavedDialog or buildUnsavedDialog()
    unsavedDialog.handlers = handlers
    unsavedDialog.text:SetText(text)
    unsavedDialog:Show()
    return unsavedDialog
end
