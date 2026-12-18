local _, ns = ...

-- The options page "Recording": what the Fieldbook records, by category. Turning
-- a category off stops new records only; what was recorded stays.
local L = ns.L
local Theme = ns.UI.Theme

local RecordingOptions = ns.UI.RecordingOptions

local ROW_STEP = 30

-- The categories of options.recording in the order of the page, with the English
-- keys of their label and explanation. They are translated when the page is built.
local CATEGORIES = {
    {
        id = "bestiary",
        label = "Bestiary",
        description = "Creatures you see, kill and loot, their abilities, merchants and services. Without it, rare creatures are not reported either.",
    },
    {
        id = "items",
        label = "Items",
        description = "Items you loot, receive by mail, buy, carry or see at merchants, and the quests that need them.",
    },
    {
        id = "quests",
        label = "Quests",
        description = "Accepted and completed quests, their givers, objectives and rewards.",
    },
    { id = "fishing", label = "Fishing", description = "Your catches and the places where you fished." },
    {
        id = "gathering",
        label = "Resources",
        description = "Herbs, ores and other resources you gather, and where.",
    },
    {
        id = "crafting",
        label = "Professions",
        description = "What you craft, how often and how many items it made.",
    },
    {
        id = "encounters",
        label = "Encounters",
        description = "Players you group, trade, whisper, duel, emote or exchange buffs with. Turn off to keep no record of other players.",
    },
    {
        id = "instances",
        label = "Instances",
        description = "Your runs through dungeons and raids: boss fights, deaths, loot and money.",
    },
    {
        id = "books",
        label = "Library",
        description = "Books, letters and plaques you read. Without it, no pages are turned automatically.",
    },
}

local function recording()
    return ns.db and ns.db.options.recording
end

function RecordingOptions.Build()
    local Options = ns.UI.Options
    local panel = CreateFrame("Frame", "ForeverFieldbookRecordingPanel", UIParent)
    panel:SetSize(700, 400)
    panel:Hide()

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Recording"])
    title:SetPoint("TOPLEFT", 0, 0)
    local subtitle = Theme.CreateMutedText(
        panel,
        L["Choose what the Fieldbook records. Turning a category off keeps the data recorded so far."]
    )
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    subtitle:SetJustifyH("LEFT")

    local checks = {}
    local y = -48
    for _, category in ipairs(CATEGORIES) do
        local id = category.id
        checks[id] = Options.AddCheckbox(panel, y, id, L[category.label], L[category.description], function(enabled)
            recording()[id] = enabled
            ns.DataChanged()
        end)
        y = y - ROW_STEP
    end

    local paused = Theme.CreateMutedText(panel, "")
    paused:SetPoint("TOPLEFT", 0, y - 12)
    paused:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    paused:SetJustifyH("LEFT")

    -- The pause and the chat command change the state too, so the page reads it when shown.
    panel:SetScript("OnShow", function()
        local state = recording()
        if not state then
            return
        end

        for category, check in pairs(checks) do
            check:SetChecked(state[category] ~= false)
        end
        paused:SetText(
            state.paused
                    and L["Recording is paused. Nothing is recorded until it is resumed on the main page or with /ff pause."]
                or L["/ff pause pauses all recording, also of the chronicle, recipes and collection."]
        )
    end)

    return panel
end
