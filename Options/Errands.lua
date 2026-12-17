local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme

-- The page of the errands: what the list adds and removes by itself, which
-- quests it shows, and how its window behaves in combat. Its look is on the
-- page of the windows.
local ErrandOptions = {}
ns.UI.ErrandOptions = ErrandOptions

local ROW_STEP = 30
local SECTION_GAP = 12

-- The check boxes by section: `key` of ns.db.options, or of the window
-- settings with `window`. Settings are read on every use, because the database
-- is replaced by a reset.
local sections = {
    {
        title = "Quests",
        {
            key = "autoQuestErrands",
            label = "Add errands of accepted quests",
            description = "Accepting a quest adds what it needs to the errands, grouped below the quest. Errands of a quest leave the list when you turn the quest in or abandon it.",
        },
        {
            key = "errandsFollowTracker",
            label = "Only quests tracked in the quest log",
            description = "Shows the errands of a quest only while the quest log tracks the quest, like the objective tracker.",
        },
        {
            key = "errandsAllQuests",
            label = "Show quests without crafting",
            description = "Also shows quests that need nothing you craft, such as items to loot or buy only. When off, only quests for which you craft something or learn a recipe show, with everything they need; the objective tracker shows the others.",
        },
        {
            key = "errandsShowNearby",
            label = "Show hidden errands where they can be obtained",
            description = "A hidden errand shows again while you are in a zone where a recorded merchant sells, a gathering place yields or a creature drops something it still needs.",
        },
        {
            key = "confirmErrandRemove",
            label = "Ask before removing an errand",
            description = "Removing an errand, a quest or a group from the menu of a right-click asks first. When off, it is removed at once.",
        },
    },
    {
        title = "Size",
        {
            key = "autoGrow",
            window = true,
            label = "Fit a size of your own to the content",
            description = "The window fits its height to the errands. Once you resize it at its lower right corner, it keeps fitting but grows no larger than that size; when off, it keeps your size.",
        },
    },
    {
        title = "In combat",
        {
            key = "hideInCombat",
            window = true,
            label = "Hide in combat",
            description = "Hides the window of the errands while you fight and shows it again afterwards.",
        },
        {
            key = "clickThroughInCombat",
            window = true,
            label = "Not clickable in combat",
            description = "While you fight, clicks go through the window to the world behind it.",
        },
    },
}

local function store(check)
    return check.window and ns.db.errands or ns.db.options
end

function ErrandOptions.Build()
    local panel = CreateFrame("Frame", "ForeverFieldbookErrandPanel", UIParent)
    panel:SetSize(700, 540)
    panel:Hide()

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Errands"])
    title:SetPoint("TOPLEFT", 0, 0)
    local subtitle = Theme.CreateMutedText(panel, L["What the errands add by themselves and how their window behaves."])
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

    local boxes = {}
    local y = -50
    for _, section in ipairs(sections) do
        y = ns.UI.Options.AddSection(panel, y, L[section.title])
        for _, check in ipairs(section) do
            local box = ns.UI.Options.AddCheckbox(
                panel,
                y,
                check.key,
                L[check.label],
                L[check.description],
                function(checked)
                    store(check)[check.key] = checked
                    ns.DataChanged()
                end
            )
            boxes[#boxes + 1] = { box = box, check = check }
            y = y - ROW_STEP
        end
        y = y - SECTION_GAP
    end

    local show = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    show:SetSize(180, 24)
    show:SetPoint("TOPLEFT", 0, y - 4)
    show:SetText(L["Show errands"])
    show:SetScript("OnClick", ns.UI.Errands.ToggleShown)

    local resetSize = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetSize:SetSize(180, 24)
    resetSize:SetPoint("LEFT", show, "RIGHT", 10, 0)
    resetSize:SetText(L["Automatic size"])
    resetSize:SetScript("OnClick", ns.UI.Errands.ResetSize)

    panel:SetScript("OnShow", function()
        for _, entry in ipairs(boxes) do
            entry.box:SetChecked(store(entry.check)[entry.check.key] == true)
        end
    end)

    return panel
end
