local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme

-- The page that sets the look of the small windows on the screen: the opacity
-- of their background and whether they have a border, for each one.
local WindowOptions = {}
ns.UI.WindowOptions = WindowOptions

local SECTION_STEP = 110

-- The windows in the order of the page, with their saved settings. Those are
-- read on every use, because the database is replaced by a reset.
local windows = {
    {
        title = "Errands",
        settings = function()
            return ns.db.errands
        end,
    },
    {
        title = "Abilities of the target",
        settings = function()
            return ns.db.targetInfo
        end,
    },
}

local function formatPercent(value)
    return ("%d%%"):format(math.floor(value + 0.5))
end

function WindowOptions.Build()
    local panel = CreateFrame("Frame", "ForeverFieldbookWindowPanel", UIParent)
    panel:SetSize(700, 540)
    panel:Hide()

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Windows"])
    title:SetPoint("TOPLEFT", 0, 0)
    local subtitle = Theme.CreateMutedText(panel, L["The look of the small windows on the screen."])
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

    local controls = {}
    local y = -50
    for index, window in ipairs(windows) do
        local settings = window.settings
        local top = ns.UI.Options.AddSection(panel, y, L[window.title])
        local slider = ns.UI.Options.AddSlider(
            panel,
            top,
            L["Background opacity"],
            L["How much the background of the window covers what is behind it."],
            { value = settings().opacity, min = 0, max = 100, step = 5 },
            formatPercent,
            function(value)
                settings().opacity = value
                ns.Widgets.ApplyWindowStyles()
            end
        )
        local border = ns.UI.Options.AddCheckbox(
            panel,
            top - 34,
            window.title,
            L["Show border"],
            L["Draws a line around the window."],
            function(checked)
                settings().border = checked
                ns.Widgets.ApplyWindowStyles()
            end
        )
        controls[index] = { slider = slider, border = border }
        y = y - SECTION_STEP
    end

    -- A reset of all data also resets the windows.
    panel:SetScript("OnShow", function()
        for index, window in ipairs(windows) do
            local settings = window.settings()
            controls[index].slider:SetValue(settings.opacity)
            controls[index].border:SetChecked(settings.border)
        end
    end)

    return panel
end
