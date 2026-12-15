local _, ns = ...

-- The options page "Debug": options for checking what the Fieldbook records.
local L = ns.L
local Theme = ns.UI.Theme

local DebugOptions = ns.UI.DebugOptions

local ROW_STEP = 30

function DebugOptions.Build()
    local Options = ns.UI.Options
    local panel = CreateFrame("Frame", "ForeverFieldbookDebugPanel", UIParent)
    panel:SetSize(700, 300)
    panel:Hide()

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Debug"])
    title:SetPoint("TOPLEFT", 0, 0)
    local subtitle = Theme.CreateMutedText(panel, L["Options for checking what the Fieldbook records."])
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

    local checks = {}
    local y = -48
    checks.debug = Options.AddCheckbox(
        panel,
        y,
        "debug",
        L["Debug mode"],
        L["Prints every recorded action in chat, colored by its type. Useful for checking what is recorded."]
    )
    y = y - ROW_STEP
    checks.timing = Options.AddCheckbox(
        panel,
        y,
        "timing",
        L["Timing"],
        L["Prints in chat how long opening a tab and drawing creature portraits take. Same as /ff timing."]
    )
    y = y - ROW_STEP
    checks.showIDs = Options.AddCheckbox(
        panel,
        y,
        "showIDs",
        L["Show IDs"],
        L["Shows internal IDs of creatures, items and maps in detail views."]
    )

    local hint =
        Theme.CreateMutedText(panel, L["The chat commands /ff debug and /ff timing switch the first two as well."])
    hint:SetPoint("TOPLEFT", 0, y - ROW_STEP - 12)
    hint:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    hint:SetJustifyH("LEFT")

    -- The chat commands change the options too, so the page reads them when shown.
    panel:SetScript("OnShow", function()
        for key, check in pairs(checks) do
            check:SetChecked(ns.db ~= nil and ns.db.options[key] == true)
        end
    end)

    return panel
end
