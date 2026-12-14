local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme

local FontOptions = {}
ns.UI.FontOptions = FontOptions

local ROW_STEP = 62
local MIN_OFFSET, MAX_OFFSET = -2, 4

-- The groups of texts in the order of the page. `font` is the client font of the
-- sample. Book pages and notes scroll, so they allow larger letters.
local groups = {
    {
        id = "tabs",
        title = "Tabs",
        description = "The tabs at the left edge of the Fieldbook.",
        sample = "Bestiary",
        font = "GameFontNormalMed1",
    },
    {
        id = "overview",
        title = "Overview",
        description = "All texts of the overview.",
        sample = "Recently recorded",
        font = "GameFontHighlightSmall",
    },
    {
        id = "lists",
        title = "Lists",
        description = "The entries of all lists, also of those in the detail views.",
        sample = "Creatures",
        font = "GameFontHighlight",
    },
    {
        id = "details",
        title = "Detail views",
        description = "Name, description and facts of the selected entry.",
        sample = "Unknown place",
        font = "GameFontHighlightSmall",
    },
    {
        id = "texts",
        title = "Books and notes",
        description = "The pages of recorded writings and the text of your notes.",
        sample = "Write your notes here...",
        font = "GameFontHighlightSmall",
        max = 8,
    },
}

local function formatOffset(value)
    value = math.floor(value + 0.5)
    return value == 0 and L["Standard"] or ("%+d"):format(value)
end

function FontOptions.Build()
    local panel = CreateFrame("Frame", "ForeverFieldbookFontPanel", UIParent)
    panel:SetSize(700, 540)
    panel:Hide()

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Font sizes"])
    title:SetPoint("TOPLEFT", 0, 0)
    local subtitle =
        Theme.CreateMutedText(panel, L["Points added to the standard size. The samples show the result at once."])
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

    local sliders = {}
    local y = -62
    for index, group in ipairs(groups) do
        local id = group.id
        local range = { value = Theme.FontOffset(id), min = MIN_OFFSET, max = group.max or MAX_OFFSET, step = 1 }
        sliders[index] = ns.UI.Options.AddSlider(
            panel,
            y,
            L[group.title],
            L[group.description],
            range,
            formatOffset,
            function(value)
                if value ~= Theme.FontOffset(id) then
                    ns.db.options.fontSizes[id] = value
                    Theme.ApplyFonts()
                end
            end
        )

        local sample = Theme.CreateText(panel, group.font, L[group.sample], id)
        sample:SetPoint("LEFT", panel, "TOPLEFT", 4, y - 38)
        y = y - ROW_STEP
    end

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetSize(180, 24)
    reset:SetPoint("TOPLEFT", 0, y - 8)
    reset:SetText(L["Standard sizes"])
    reset:SetScript("OnClick", function()
        for index = 1, #sliders do
            sliders[index]:SetValue(0)
        end
    end)

    -- A reset of all data also resets the sizes.
    panel:SetScript("OnShow", function()
        for index, group in ipairs(groups) do
            sliders[index]:SetValue(Theme.FontOffset(group.id))
        end
    end)

    return panel
end
