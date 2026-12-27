local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local Quests = ns.Services.Quests
local Recipes = ns.Services.Recipes
local QuestTexts = ns.Services.QuestTexts
local QuestTextFallback = ns.Services.QuestTextFallback
local QuestLines = ns.Services.QuestLines
local LinkRows = ns.Widgets.LinkRows

local QuestsDetail = {}
ns.Modules.QuestsDetail = QuestsDetail

QuestsDetail.STATUS_LABELS = {
    active = "Active",
    done = "Completed",
    open = "Not accepted",
}

-- The creature, object or item at one end of the quest.
local function partnerRows(creatureID, objectName, itemID)
    if creatureID then
        return { LinkRows.Creature(creatureID) }
    elseif itemID then
        return { LinkRows.Item(itemID) }
    elseif objectName then
        return { { key = "object:" .. objectName, text = objectName, icon = Constants.icons.item } }
    end

    return {}
end

-- An objective that names a recorded recipe or its result opens the recipe.
local function objectiveRows(objectives)
    local rows = {}
    local known = ns.characterDB.meta.recipesKnown
    for index, objective in ipairs(objectives or {}) do
        local value = (objective.count or 0) > 1 and "x" .. objective.count or nil
        local recipeID = Recipes.ForName(objective.text)
        local row
        if recipeID then
            row = LinkRows.Recipe(recipeID, value)
            row.text = objective.text
            row.note = known[recipeID] and L["Your recipe; a click opens it."] or L["Recipe seen; a click opens it."]
            row.noteColor = known[recipeID] and Theme.colors.accent or Theme.colors.muted
        else
            row = { text = objective.text, icon = Constants.icons.quest, value = value }
        end
        row.key = "objective:" .. index
        rows[index] = row
    end

    return rows
end

-- The parts of the quest's text in the order the quest shows them. The tooltip
-- shows a part, a click opens it in a window to read and copy.
local TEXT_LABELS = {
    d = "Description",
    o = "Objective",
    p = "Progress",
    r = "Completion",
}

-- Labels of the parts that come from the stored quest texts.
local STORED_LABELS = {
    d = "Description (stored)",
    o = "Objective (stored)",
    p = "Progress (stored)",
    r = "Completion (stored)",
}

local function textLabel(part, source)
    if source == "questie" then
        return L["Objective (QuestieDB)"]
    elseif source == "fallback" then
        return L[STORED_LABELS[part]]
    end
    return L[TEXT_LABELS[part]]
end

local function textRows(questID, title)
    QuestTextFallback.Ensure()
    local rows = {}
    for _, part in ipairs(QuestTexts.PARTS) do
        local text, source = QuestTexts.Part(questID, part)
        if text then
            local label = textLabel(part, source)
            rows[#rows + 1] = {
                key = "text:" .. part,
                text = label,
                icon = Constants.icons.document,
                passage = text,
                onClick = function()
                    ns.Widgets.ShowText(("%s: %s"):format(title, label), text)
                end,
            }
        end
    end

    return rows
end

-- The recorded quests before and after this one in its line or chain.
local function storyRows(questID)
    local rows = {}
    local before, after = QuestLines.Neighbours(questID)
    if before then
        rows[#rows + 1] = LinkRows.Quest(before, L["Before"])
    end
    if after then
        rows[#rows + 1] = LinkRows.Quest(after, L["After"])
    end

    return rows
end

local function neededRows(questID)
    local rows = {}
    for index, need in ipairs(Items.NeededFor(questID)) do
        rows[index] = LinkRows.Item(need.itemID, "x" .. need.count)
    end

    return rows
end

local function rewardRows(text)
    local rows = {}
    for itemID, count in pairs(LootCodec.Decode(text)) do
        rows[#rows + 1] = LinkRows.Item(itemID, "x" .. count)
    end

    table.sort(rows, function(left, right)
        return left.text < right.text
    end)

    return rows
end

-- Places of both ends of the quest.
local function questSpots(quest)
    local spots = {}
    Locations.Append(spots, quest, quest.gn, "quest")

    local starter = quest.g and Bestiary.Find(quest.g)
    Locations.Append(spots, starter, starter and starter.name, "quest")
    local ender = quest.e and quest.e ~= quest.g and Bestiary.Find(quest.e)
    Locations.Append(spots, ender, ender and ender.name, "quest")

    return spots
end

local function questFacts(questID, quest)
    local facts = {
        { L["Status"], L[QuestsDetail.STATUS_LABELS[Quests.Status(questID)]] },
    }
    if quest.l and quest.l > 0 then
        facts[#facts + 1] = { L["Level"], tostring(quest.l) }
    end
    local lineName = QuestLines.Name(quest.ql)
    if lineName then
        facts[#facts + 1] = { L["Quest line"], lineName }
    end
    local zone = ns.Compat.MapName(quest.m)
    if zone then
        facts[#facts + 1] = { L["Zone"], zone }
    end
    if quest.t then
        facts[#facts + 1] = { L["Accepted"], ns.Util.FormatRecentTime(quest.t) }
    end
    if quest.d then
        local text = ns.Util.FormatRecentTime(quest.d)
        facts[#facts + 1] = { L["Handed in"], quest.turnins > 1 and ("%s (%dx)"):format(text, quest.turnins) or text }
    end
    if ns.db and ns.db.options.showIDs then
        facts[#facts + 1] = { "ID", tostring(questID) }
    end

    return facts
end

function QuestsDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local errandButton = ns.Widgets.CreateQuestErrandButton(panel)
    errandButton:SetPoint("TOPRIGHT", -12, -12)

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", 16, -16)
    name:SetPoint("RIGHT", errandButton, "LEFT", -8, 0)
    name:SetJustifyH("LEFT")
    Theme.AddTitleBar(panel, name, 16)

    local facts = ns.Widgets.CreateFactList(panel, 100)
    facts.frame:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -10)
    facts.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local links = ns.Widgets.CreateLinkList(panel, function()
        object:SetQuest(object.questID)
    end)
    links.scroll:SetPoint("TOPLEFT", facts.frame, "BOTTOMLEFT", 0, -10)
    links.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "quests")

    local speak = ns.Widgets.CreateSpeakButton(panel)
    speak:SetPoint("BOTTOMLEFT", 16, 16)

    function object:SetQuest(questID)
        local quest = questID and Quests.Get(questID)
        local changed = self.questID ~= questID
        self.questID = quest and questID or nil
        if not quest then
            name:SetText(L["No selection"])
            name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
            facts:SetFacts({})
            links:SetData({})
            links.scroll:Hide()
            buttons:SetRecord(nil)
            errandButton:SetQuest(nil)
            speak:SetStory("quest", nil)
            return
        end

        local title = Quests.Title(questID)
        name:SetText(title)
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        facts:SetFacts(questFacts(questID, quest))

        local spots = questSpots(quest)
        buttons:SetRecord(questID, title, spots)
        errandButton:SetQuest(questID)
        speak:SetStory("quest", questID)

        local groups = {}
        local function add(key, label, rows)
            if #rows > 0 then
                groups[#groups + 1] = { key = key, title = label, rows = rows }
            end
        end
        add("text", L["Quest text"], textRows(questID, title))
        add("story", L["Quest line"], storyRows(questID))
        add("lore", L["Story"], ns.Modules.LoreDetail.QuestStoryRows(questID))
        add("starter", L["Started by"], partnerRows(quest.g, quest.gn, quest.i))
        add("ender", L["Handed in to"], partnerRows(quest.e, quest.en))
        add("objectives", L["Objectives"], objectiveRows(quest.o))
        add("handed", L["Items handed over"], rewardRows(quest.p))
        add("needed", L["Needed items"], neededRows(questID))
        add("rewards", L["Rewards"], rewardRows(quest.items))
        LinkRows.AddGroup(groups, "locations", L["Locations: %d"], LinkRows.Locations(spots))
        LinkRows.AddGroup(groups, "notes", L["Notes: %d"], LinkRows.Notes("quests", questID))

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "questdetail:")
        links.scroll:SetShown(#data > 0)
        links:SetData(data)
        if changed then
            links:ScrollToTop()
        end
    end

    object.panel = panel
    object.facts = facts
    object.links = links
    object.buttons = buttons
    object.errandButton = errandButton
    object.speak = speak
    object:SetQuest(nil)

    return object
end
