local addonName, ns = ...

local L = ns.L
local Theme = ns.UI.Theme

local Options = {}
ns.UI.Options = Options

local panel
local category
local fontCategory
---@type table<string, CheckButton|UICheckButtonTemplate>
local checks = {}

local ROW_STEP = 34
local ROW_WIDTH = 560

local pinSizeSlider

local function refresh()
    if not panel then
        return
    end

    checks.showIDs:SetChecked(ns.db ~= nil and ns.db.options.showIDs == true)
    checks.trackNameplates:SetChecked(ns.db ~= nil and ns.db.options.trackNameplates == true)
    checks.showKillTooltip:SetChecked(ns.db ~= nil and ns.db.options.showKillTooltip == true)
    checks.showTargetInfo:SetChecked(ns.db ~= nil and ns.db.options.showTargetInfo == true)
    checks.captureAllPages:SetChecked(ns.db ~= nil and ns.db.options.captureAllPages == true)
    checks.debug:SetChecked(ns.db ~= nil and ns.db.options.debug == true)
    local hasTomTom = ns.Services.Locations.TomTom() ~= nil
    checks.useTomTom:SetChecked(ns.db ~= nil and ns.db.options.useTomTom == true)
    checks.useTomTom:SetEnabled(hasTomTom)
    checks.useTomTom.Text:SetFontObject(hasTomTom and "GameFontHighlight" or "GameFontDisable")
    if ns.db then
        pinSizeSlider:SetValue(ns.db.options.pinSize)
    end
    checks.dataMode:SetChecked(ns.dataMode == "character")
    panel.locale:SetText((L["Current locale: %s"]):format(GetLocale()))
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

local function addCheckbox(y, key, label, description, onToggle)
    local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", 0, y)
    check:SetHitRectInsets(0, -ROW_WIDTH + 24, 0, 0)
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

    checks[key] = check
    return check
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

local function addButton(y, width, text, description, onClick)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetPoint("TOPLEFT", 0, y)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    attachTooltip(button, text, description)

    return button
end

local function resetAll()
    if not ns.db or not ns.charDB then
        return
    end

    ns.ResetAccountData()
    ns.ResetCharacterData()
    ns.ResetBestiaryData()
    ns.ResetItemsData()
    ns.ResetRecipesData()

    Theme.ApplyFonts()
    ns.DataChanged()
    refresh()
    print(L["Data has been reset."])
end

function Options:Build()
    if panel then
        return
    end

    panel = CreateFrame("Frame", "ForeverFieldbookOptionsPanel", UIParent)
    panel:SetSize(700, 540)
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

    local y = -62
    addCheckbox(y, "showIDs", L["Show IDs"], L["Shows internal IDs of creatures, items and maps in detail views."])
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
        "showKillTooltip",
        L["Show records in tooltip"],
        L["Shows recorded kills and sightings of creatures and your encounters with players when you hover them."]
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "showTargetInfo",
        L["Show abilities of the target"],
        L["Shows a window with the recorded abilities of the targeted mob. Drag it to move it."]
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "captureAllPages",
        L["Capture all pages when opening"],
        L["Reads every page of an opened book automatically. Turn off to record only the pages you turn to."]
    )
    y = y - ROW_STEP
    addCheckbox(
        y,
        "debug",
        L["Debug mode"],
        L["Prints every recorded action in chat, colored by its type. Useful for checking what is recorded."]
    )
    y = y - ROW_STEP
    addCheckbox(y, "dataMode", L["Character mode"], L["Character mode description"], function(enabled)
        if not ns.SetDataMode(enabled and "character" or "account") then
            print(L["Data mode could not be changed."])
        end
        refresh()
    end)

    y = y - ROW_STEP
    pinSizeSlider = addPinSizeSlider(y)

    y = y - ROW_STEP
    local useTomTom = addCheckbox(
        y,
        "useTomTom",
        L["Use the TomTom arrow"],
        L["Waypoints of the Fieldbook are set in TomTom, whose arrow shows the way. Without TomTom, or when turned off, the map pin of the game is used."]
    )
    -- The tooltip explains why the option is gray without TomTom.
    useTomTom:SetMotionScriptsWhileDisabled(true)

    y = y - ROW_STEP - 8
    addButton(y, 180, L["Open Forever Fieldbook"], L["Opens the Fieldbook window, the same as /ff."], function()
        ns.UI.Book:Open()
    end)
    local fontButton = addButton(y, 180, L["Font sizes"], L["Opens the page with the font sizes."], function()
        Settings.OpenToCategory(fontCategory:GetID())
    end)
    fontButton:SetPoint("TOPLEFT", 190, y)
    local moveButton = addButton(
        y,
        180,
        L["Move target window"],
        L["Shows the window with the abilities of the target, also without a target, so you can drag it to its place. The same as /ff target."],
        ns.UI.TargetInfo.TogglePlacing
    )
    moveButton:SetPoint("TOPLEFT", 380, y)

    y = y - ROW_STEP
    addButton(
        y,
        180,
        L["Reset bestiary"],
        L["Deletes all recorded mobs and NPCs of this character. Notes stay."],
        function()
            ns.Widgets.Confirm(L["Delete all bestiary entries?"], function()
                ns.Services.Bestiary.ForgetAll()
                print(L["Data has been reset."])
                refresh()
            end)
        end
    )

    local libraryButton = addButton(
        y,
        180,
        L["Reset library"],
        L["Deletes all recorded writings of this character. Notes stay."],
        function()
            ns.Widgets.Confirm(L["Delete all recorded writings?"], function()
                ns.ResetBooksData()
                ns.DataChanged()
                print(L["Data has been reset."])
                refresh()
            end)
        end
    )
    libraryButton:SetPoint("TOPLEFT", 190, y)

    y = y - ROW_STEP
    addButton(
        y,
        180,
        L["Reset all data"],
        L["Deletes all notes, writings, bestiary entries, encounters and recorded items. This cannot be undone."],
        function()
            ns.Widgets.Confirm(
                L["Delete all notes, writings, bestiary entries, encounters and recorded items?"],
                resetAll
            )
        end
    )

    panel.locale = Theme.CreateMutedText(panel, "")
    panel.locale:SetPoint("TOPLEFT", 0, y - 32)
    panel.locale:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    panel.locale:SetJustifyH("LEFT")

    local fallback = Theme.CreateMutedText(panel, L["Missing translations fall back to English."])
    fallback:SetPoint("TOPLEFT", panel.locale, "BOTTOMLEFT", 0, -6)
    fallback:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    fallback:SetJustifyH("LEFT")

    local hint = Theme.CreateMutedText(panel, L["The Fieldbook can be opened with /ff."])
    hint:SetPoint("TOPLEFT", fallback, "BOTTOMLEFT", 0, -6)
    hint:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    hint:SetJustifyH("LEFT")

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
        Settings.RegisterAddOnCategory(category)
    end
end)
