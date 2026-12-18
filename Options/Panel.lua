local addonName, ns = ...

local L = ns.L
local Theme = ns.UI.Theme

local Options = {}
ns.UI.Options = Options

local panel
local category
local fontCategory
local dataCategory
local recordingCategory
local debugCategory
---@type table<string, CheckButton|UICheckButtonTemplate>
local checks = {}

local ROW_STEP = 30
-- Width of the clickable area of a check box. Buttons beside an option start
-- at BUTTON_X, so the two never overlap.
local HIT_WIDTH = 340
local BUTTON_X = 380
local LINE_WIDTH = 560

local pinSizeSlider

local function optionChecked(key)
    return ns.db ~= nil and ns.db.options[key] == true
end

local function refresh()
    if not panel then
        return
    end

    for key, check in pairs(checks) do
        if key ~= "dataMode" and key ~= "recordingPaused" then
            check:SetChecked(optionChecked(key))
        end
    end
    local hasTomTom = ns.Services.Locations.TomTom() ~= nil
    checks.useTomTom:SetEnabled(hasTomTom)
    checks.useTomTom.Text:SetFontObject(hasTomTom and "GameFontHighlight" or "GameFontDisable")
    if ns.db then
        pinSizeSlider:SetValue(ns.db.options.pinSize)
    end
    checks.dataMode:SetChecked(ns.dataMode == "character")
    checks.recordingPaused:SetChecked(ns.db ~= nil and ns.db.options.recording.paused)
    panel.language:Sync()
end

-- Explanations appear as a tooltip while the pointer rests on the option.
local function attachTooltip(frame, title, description)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1, nil, true)
        GameTooltip:AddLine(description, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- A check box for ns.db.options[key]. `onToggle(checked)` replaces storing the
-- value directly.
function Options.AddCheckbox(parent, y, key, label, description, onToggle)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", 0, y)
    check:SetHitRectInsets(0, -HIT_WIDTH + 24, 0, 0)
    check.Text:SetText(label)
    check.Text:SetFontObject("GameFontHighlight")
    attachTooltip(check, label, description)
    check:SetScript("OnClick", function(self)
        if onToggle then
            onToggle(self:GetChecked() == true)
        elseif ns.db then
            ns.db.options[key] = self:GetChecked() == true
            ns.DataChanged()
        end
    end)

    return check
end

local function addCheckbox(y, key, label, description, onToggle)
    local check = Options.AddCheckbox(panel, y, key, label, description, onToggle)
    checks[key] = check
    return check
end

-- A heading with a line below it. Returns the y of the first row under it.
function Options.AddSection(parent, y, title)
    local heading = Theme.CreateText(parent, "GameFontNormal", title)
    heading:SetPoint("TOPLEFT", 2, y)

    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 0.8)
    line:SetSize(LINE_WIDTH, 1)
    line:SetPoint("TOPLEFT", 0, y - 18)

    return y - 26
end

-- A title with a slider next to it. `formatValue` returns the text at its right
-- side; `onChange` receives the rounded value.
function Options.AddSlider(parent, y, title, description, range, formatValue, onChange)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", 4, y)
    row:SetSize(200, 28)
    attachTooltip(row, title, description)

    local label = Theme.CreateText(row, "GameFontHighlight", title)
    label:SetPoint("LEFT")

    local slider = CreateFrame("Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
    slider:SetPoint("LEFT", row, "RIGHT", 8, 0)
    slider:SetWidth(250)
    slider:Init(range.value, range.min, range.max, (range.max - range.min) / range.step, {
        [MinimalSliderWithSteppersMixin.Label.Right] = formatValue,
    })
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
        onChange(math.floor(value + 0.5))
    end, slider)

    return slider
end

local function addPinSizeSlider(y)
    local range = { value = ns.db.options.pinSize, min = 14, max = 40, step = 2 }
    return Options.AddSlider(
        panel,
        y,
        L["Map pin size"],
        L["Size of the pins that the Fieldbook shows on the world map, in pixels."],
        range,
        function(value)
            return ("%d"):format(value)
        end,
        function(value)
            ns.db.options.pinSize = value
            ns.UI.MapPins.Refresh()
        end
    )
end

local function addButton(x, y, text, description, onClick)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(180, 24)
    button:SetPoint("TOPLEFT", x, y)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    attachTooltip(button, text, description)

    return button
end

local function openCategory(subcategory)
    return function()
        Settings.OpenToCategory(subcategory():GetID())
    end
end

local function buildDisplay(y)
    y = Options.AddSection(panel, y, L["Display"])
    addCheckbox(
        y,
        "showKillTooltip",
        L["Show records in tooltip"],
        L["Shows recorded kills and sightings of creatures and your encounters with players when you hover them."]
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "showTargetInfo",
        L["Show abilities of the target"],
        L["Shows a window with the recorded abilities of the targeted mob. Drag it to move it; the lock in its corner fixes its place."]
    )
    addButton(
        BUTTON_X,
        y - 2,
        L["Show target window"],
        L["Keeps the window with the abilities of the target open, also without a target, until you close it with a right-click or this button. The same as /ff target."],
        ns.UI.TargetInfo.ToggleShown
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "showAuctionPrices",
        L["Show auction prices"],
        L["Shows auction prices in the details of the items and professions tabs, read from Auctionator, TradeSkillMaster, AuctionMaster, Auction House DataBase or Auctioneer, whichever is installed. The Fieldbook does not scan the auction house itself."]
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "announceRares",
        L["Report rare creatures"],
        L["Reports a rare creature in the chat with a warning sound when you see it, and how long ago it was seen last."]
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "zoneFiltersFollow",
        L["Zone filters follow the current zone"],
        L["Lists with a zone filter first show only the zone you are in, until you choose zones yourself. When off, they show every zone."]
    )
    return y - ROW_STEP - 8
end

local function buildRecording(y)
    y = Options.AddSection(panel, y, L["Recording"])
    addCheckbox(
        y,
        "recordingPaused",
        L["Pause recording"],
        L["Records nothing until turned off again. The recorded data stays. The same as /ff pause."],
        ns.SetRecordingPaused
    )
    addButton(
        BUTTON_X,
        y - 2,
        L["Choose what is recorded"],
        L["Opens the page to turn the recording of single categories on or off."],
        openCategory(function()
            return recordingCategory
        end)
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "trackNameplates",
        L["Track nameplates"],
        L["Also records creatures shown above their heads. This creates more sightings and uses more memory."]
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "captureAllPages",
        L["Capture all pages when opening"],
        L["Reads every page of an opened book automatically. Turn off to record only the pages you turn to."]
    )
    return y - ROW_STEP - 8
end

local function buildMap(y)
    y = Options.AddSection(panel, y, L["Map"])
    addCheckbox(
        y,
        "showNotePins",
        L["Show notes on the world map"],
        L["Shows notes with a place as pins on the world map."],
        function(enabled)
            ns.db.options.showNotePins = enabled
            ns.UI.MapPins.Refresh()
        end
    )
    y = y - ROW_STEP
    local useTomTom = addCheckbox(
        y,
        "useTomTom",
        L["Use the TomTom arrow"],
        L["Waypoints of the Fieldbook are set in TomTom, whose arrow shows the way. Without TomTom, or when turned off, the map pin of the game is used."]
    )
    -- The tooltip explains why the option is gray without TomTom.
    useTomTom:SetMotionScriptsWhileDisabled(true)
    y = y - ROW_STEP
    pinSizeSlider = addPinSizeSlider(y)
    return y - ROW_STEP - 8
end

local function buildData(y)
    y = Options.AddSection(panel, y, L["Data"])
    addCheckbox(
        y,
        "dataMode",
        L["Character mode"],
        L["Shows only what this character found, killed, saw or looted. Account data keeps being recorded in the background, so switching back shows everything again."],
        function(enabled)
            if not ns.SetDataMode(enabled and "character" or "account") then
                print(L["Data mode could not be changed. The character is not identified yet."])
            end
            refresh()
        end
    )
    addButton(
        BUTTON_X,
        y - 2,
        L["Manage data"],
        L["Opens the page to export, import, reset or thin out the recorded data."],
        openCategory(function()
            return dataCategory
        end)
    )
    return y - ROW_STEP - 8
end

local function languageItems()
    local client = GetLocale()
    local items = {}
    for index, language in ipairs(ns.languages) do
        local label = ns.languageNames[language]
        if language == "auto" then
            label = L["Client language (%s)"]:format(ns.languageNames[client] or client)
        end
        items[index] = { id = language, label = label }
    end
    return items
end

-- The language is read when the addon loads, so a change asks for a reload.
local function buildLanguage(y)
    y = Options.AddSection(panel, y, L["Language"])
    panel.language = ns.Widgets.CreateMenuDropdown(panel, {
        showValue = true,
        sections = {
            {
                title = L["Language"],
                items = languageItems(),
                getValue = function()
                    return ns.db.options.language or "auto"
                end,
                setValue = function(language)
                    if language == ns.db.options.language then
                        return
                    end
                    ns.db.options.language = language
                    ns.Widgets.Confirm(L["The language changes after reloading the interface. Reload now?"], ReloadUI)
                end,
            },
        },
    })
    panel.language:SetPoint("TOPLEFT", 4, y - 2)
    panel.language:SetWidth(220)

    local fallback = Theme.CreateMutedText(panel, L["Missing translations fall back to English."])
    fallback:SetPoint("LEFT", panel.language, "RIGHT", 16, 0)
    return y - ROW_STEP - 8
end

function Options:Build()
    if panel then
        return
    end

    panel = CreateFrame("Frame", "ForeverFieldbookOptionsPanel", UIParent)
    panel:SetSize(700, 670)
    -- The settings canvas reparents and shows the frame when the category is
    -- opened; hide it now so the widgets do not float over UIParent at login.
    panel:Hide()
    panel:SetScript("OnShow", refresh)

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Forever Fieldbook"])
    title:SetPoint("TOPLEFT", 0, 0)

    local subtitle = Theme.CreateMutedText(panel, L["A field journal for your adventures."])
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    subtitle:SetJustifyH("LEFT")

    local y = buildDisplay(-48)
    y = buildRecording(y)
    y = buildMap(y)
    y = buildData(y)
    y = buildLanguage(y)

    addButton(0, y - 4, L["Open Forever Fieldbook"], L["Opens the Fieldbook window, the same as /ff."], function()
        ns.UI.Book:Open()
    end)
    addButton(
        190,
        y - 4,
        L["Font sizes"],
        L["Opens the page with the font sizes."],
        openCategory(function()
            return fontCategory
        end)
    )
    addButton(
        BUTTON_X,
        y - 4,
        L["Debug"],
        L["Opens the page with the options for checking what the Fieldbook records."],
        openCategory(function()
            return debugCategory
        end)
    )

    refresh()
end

function Options:Open()
    self:Build()
    refresh()

    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    elseif ns.UI.Book then
        ns.UI.Book:Open()
    end
end

ns.On("ADDON_LOADED", Options, function(_, loadedAddon)
    if loadedAddon ~= addonName or not ns.db then
        return
    end

    Options:Build()

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, L["Forever Fieldbook"])
        fontCategory = Settings.RegisterCanvasLayoutSubcategory(category, ns.UI.FontOptions.Build(), L["Font sizes"])
        Settings.RegisterCanvasLayoutSubcategory(category, ns.UI.WindowOptions.Build(), L["Windows"])
        Settings.RegisterCanvasLayoutSubcategory(category, ns.UI.ErrandOptions.Build(), L["Errands"])
        recordingCategory =
            Settings.RegisterCanvasLayoutSubcategory(category, ns.UI.RecordingOptions.Build(), L["Recording"])
        dataCategory = Settings.RegisterCanvasLayoutSubcategory(category, ns.UI.DataOptions.Build(), L["Data"])
        debugCategory = Settings.RegisterCanvasLayoutSubcategory(category, ns.UI.DebugOptions.Build(), L["Debug"])
        Settings.RegisterAddOnCategory(category)
    end
end)
