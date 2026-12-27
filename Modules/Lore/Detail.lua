local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Lore = ns.Services.Lore
local Quests = ns.Services.Quests
local QuestTexts = ns.Services.QuestTexts
local QuestTextFallback = ns.Services.QuestTextFallback
local QuestLines = ns.Services.QuestLines
local SpokenStories = ns.Services.SpokenStories
local LinkRows = ns.Widgets.LinkRows

local LoreDetail = {}
ns.Modules.LoreDetail = LoreDetail

-- The link list stays short, so the chapters keep most of the room.
local MAX_LINKS_HEIGHT = 170
-- Headings and the completion on the parchment, in the colors of its ink.
local HEADING_COLOR = "|cff5a2e0c%s|r"
local FADED_COLOR = "|cff47301a%s|r"

local KIND_LABELS = {
    person = "Person",
    place = "Place",
    group = "Group",
    item = "Item",
}
LoreDetail.KIND_LABELS = KIND_LABELS

-- Applies a correction and shows its result in the open tab.
local function apply(correction, ...)
    correction(...)
    ns.UI.Book:Refresh()
end

-- Stories a quest can move into: every story but the one it is in.
local function otherStories(currentKey)
    local list = {}
    for _, story in ipairs(Lore.Stories()) do
        if story.key ~= currentKey then
            list[#list + 1] = story
        end
    end
    return list
end

-- Long menus scroll instead of leaving the screen.
local function scrolling(description)
    if description.SetScrollMode then
        description:SetScrollMode(400)
    end
end

-- The menu of a right-click on a quest of a story: read it aloud, move it into
-- another or a new story, take it out, or give it back to the bundling.
function LoreDetail.OpenChapterMenu(owner, questID)
    local story = Lore.StoryOf(questID)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(Quests.Title(questID))
        if SpokenStories.Can("quest", questID) then
            local playing = SpokenStories.IsPlaying("quest", questID)
            root:CreateButton(playing and L["Stop"] or L["Read aloud"], function()
                if playing then
                    SpokenStories.Stop("quest", questID)
                else
                    SpokenStories.Play("quest", { questID })
                end
            end)
            root:CreateDivider()
        end

        local move = root:CreateButton(L["Move to story"])
        scrolling(move)
        for _, other in ipairs(otherStories(story and story.key)) do
            move:CreateButton(other.name, function()
                apply(Lore.Move, questID, other.key)
            end)
        end
        move:CreateDivider()
        move:CreateButton(L["New story..."], function()
            ns.Widgets.Prompt(L["Name of the new story:"], Quests.Title(questID), function(name)
                apply(Lore.MoveToNew, questID, name)
            end)
        end)

        if story then
            root:CreateButton(L["Take out of the story"], function()
                apply(Lore.Remove, questID)
            end)
        end
        if Lore.IsPinned(questID) or Lore.IsOut(questID) then
            root:CreateButton(L["Bundle automatically again"], function()
                apply(Lore.Restore, questID)
            end)
        end
    end)
end

local function openTermMenu(owner, term)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(term.name)
        if Lore.IsIgnored(term.key) then
            root:CreateButton(L["Use for bundling again"], function()
                apply(Lore.Unignore, term.key)
            end)
        else
            root:CreateButton(L["Do not bundle by this term"], function()
                apply(Lore.Ignore, term.key)
            end)
        end
    end)
end

local function chapterRightClick(entry, row)
    LoreDetail.OpenChapterMenu(row, entry.questID)
end

local function termRightClick(entry, row)
    openTermMenu(row, entry.term)
end

-- A row that opens a term in the register; a right-click ignores it.
local function termRow(term, value)
    local row = LinkRows.Term(term, value)
    row.term = term
    row.onRightClick = termRightClick
    row.note = L["Right-click: bundle by this term or not"]
    row.noteColor = Theme.colors.muted
    return row
end

local function chapterRows(story)
    local rows = {}
    for index, questID in ipairs(story.quests) do
        local row = LinkRows.Quest(questID, (L["Chapter %d"]):format(index))
        row.onRightClick = chapterRightClick
        row.note = L["Right-click: move, take out or read aloud"]
        row.noteColor = Theme.colors.muted
        rows[index] = row
    end
    return rows
end

local function participantRows(story)
    local rows = {}
    for _, entry in ipairs(story.terms) do
        local term = Lore.Term(entry.key)
        if term then
            rows[#rows + 1] = termRow(term, (L["%d |4quest:quests;"]):format(entry.count))
        end
    end
    return rows
end

local function backgroundRows(story)
    local rows = {}
    for _, book in ipairs(Lore.StoryBooks(story.key)) do
        if ns.Services.Books.Get(book.key) then
            rows[#rows + 1] = LinkRows.Book(book.key)
        end
    end
    return rows
end

local function lineNames(story)
    local names, seen = {}, {}
    for _, questID in ipairs(story.quests) do
        local quest = Quests.Get(questID)
        local name = quest and QuestLines.Name(quest.ql)
        if name and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    return table.concat(names, ", ")
end

local function storyFacts(story)
    local facts = {
        { L["Quests"], tostring(#story.quests) },
    }
    local lines = lineNames(story)
    if lines ~= "" then
        facts[#facts + 1] = { L["Quest line"], lines }
    end
    local zone = ns.Compat.MapName(story.zone)
    if zone then
        facts[#facts + 1] = { L["Zone"], zone }
    end
    if story.first then
        facts[#facts + 1] = { L["First met"], ns.Util.FormatRecentTime(story.first) }
    end
    if story.last and story.last > 0 and story.last ~= story.first then
        facts[#facts + 1] = { L["Last met"], ns.Util.FormatRecentTime(story.last) }
    end
    if ns.db and ns.db.options.showIDs then
        facts[#facts + 1] = { "ID", story.key }
    end
    return facts
end

-- One page per chapter: its title, the description and the completion; a
-- quest without them shows its objective, else that its text is missing. A
-- chapter that reads a stored text says so below.
local function chapterTexts(story)
    QuestTextFallback.Ensure()
    local texts = {}
    for index, questID in ipairs(story.quests) do
        local parts = { HEADING_COLOR:format(Quests.Title(questID)) }
        local description, descriptionSource = QuestTexts.Part(questID, "d")
        local completion, completionSource = QuestTexts.Part(questID, "r")
        local stored = descriptionSource == "fallback" or completionSource == "fallback"
        if description then
            parts[#parts + 1] = description
        end
        if completion then
            parts[#parts + 1] = FADED_COLOR:format(L["Completion"] .. ":\n" .. completion)
        end
        if not description and not completion then
            local objective, source = QuestTexts.Part(questID, "o")
            stored = source == "fallback"
            parts[#parts + 1] = objective and FADED_COLOR:format(L["Objective"] .. ":\n" .. objective)
                or FADED_COLOR:format(L["Quest text not recorded."])
        end
        if stored then
            parts[#parts + 1] =
                FADED_COLOR:format(L["Stored text, replaced by the game's text when you meet the quest."])
        end
        texts[index] = table.concat(parts, "\n\n")
    end
    return texts
end

local function termFacts(entry)
    local facts = {
        { L["Kind"], L[KIND_LABELS[entry.kind]] },
        { L["Named"], (L["%d |4time:times;"]):format(entry.count) },
    }
    local binds
    if Lore.IsIgnored(entry.key) then
        binds = L["Ignored"]
    elseif Lore.Weight(entry.key) then
        binds = L["Yes"]
    else
        binds = L["No, too rare or too common"]
    end
    facts[#facts + 1] = { L["Bundles stories"], binds }
    return facts
end

local function recordRows(entry)
    if entry.kind == "person" and entry.target then
        return { LinkRows.Creature(entry.target) }
    elseif entry.kind == "item" and entry.target then
        return { LinkRows.Item(entry.target) }
    end
    return {}
end

local function storyRows(stories)
    local rows = {}
    for index, story in ipairs(stories) do
        rows[index] = LinkRows.Story(story)
    end
    return rows
end
LoreDetail.StoryRows = storyRows

-- The register entry of a name and the stories it is named in, for the
-- details of other tabs.
function LoreDetail.NamedRows(entry)
    local rows = { LinkRows.Term(entry, L["Register"]) }
    for _, story in ipairs(Lore.TermStories(entry.key)) do
        rows[#rows + 1] = LinkRows.Story(story)
    end
    return rows
end

-- The story of a quest for the quest details. A quest in no story gets a row
-- of its own: its right-click moves the quest into a story, and for a quest
-- taken out of every story a click gives it back to the bundling.
function LoreDetail.QuestStoryRows(questID)
    local story = Lore.StoryOf(questID)
    if story then
        local row = LinkRows.Story(story)
        row.questID = questID
        row.onRightClick = chapterRightClick
        row.note = L["Right-click: move, take out or read aloud"]
        row.noteColor = Theme.colors.muted
        return { row }
    end
    local row = {
        key = "lore:none",
        questID = questID,
        text = L["In no story"],
        icon = ns.Constants.icons.story,
        note = L["Right-click: move into a story"],
        noteColor = Theme.colors.muted,
        onRightClick = chapterRightClick,
    }
    if Lore.IsOut(questID) then
        row.key = "lore:out"
        row.text = L["Taken out of every story"]
        row.note = L["Click: bundle automatically again. Right-click: move into a story"]
        row.onClick = function()
            apply(Lore.Restore, questID)
        end
    end
    return { row }
end

local function bookRows(keys)
    local rows = {}
    for _, key in ipairs(keys) do
        if ns.Services.Books.Get(key) then
            rows[#rows + 1] = LinkRows.Book(key)
        end
    end
    return rows
end

local function termGroups(entry)
    local groups = {}
    LinkRows.AddGroup(groups, "record", L["Record"], recordRows(entry))
    LinkRows.AddGroup(groups, "stories", L["Stories: %d"], storyRows(Lore.TermStories(entry.key)))
    if entry.kind == "person" and entry.target then
        local given, ended = Lore.PartnerQuests(entry.target)
        LinkRows.AddGroup(groups, "given", L["Quests given: %d"], LinkRows.Quests(given))
        LinkRows.AddGroup(groups, "ended", L["Quests handed in: %d"], LinkRows.Quests(ended))
    end
    LinkRows.AddGroup(groups, "quests", L["Named in quests: %d"], LinkRows.Quests(entry.quests))
    LinkRows.AddGroup(groups, "books", L["Named in writings: %d"], bookRows(entry.books))
    return groups
end

function LoreDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local title = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    title:SetJustifyH("LEFT")
    Theme.AddTitleBar(panel, title, 16)

    local facts = ns.Widgets.CreateFactList(panel, 110)
    facts.frame:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    facts.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local links = ns.Widgets.CreateLinkList(panel, function()
        object:Refresh()
    end)
    links.scroll:SetPoint("TOPLEFT", facts.frame, "BOTTOMLEFT", 0, -10)
    links.scroll:SetPoint("RIGHT", panel, "RIGHT", -8, 0)
    links.scroll:SetHeight(1)

    local pages = ns.Widgets.CreatePageView(panel)

    local speak = ns.Widgets.CreateSpeakButton(panel, 150)
    speak:SetPoint("BOTTOMLEFT", 16, 16)

    local correctButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    correctButton:SetSize(130, 22)
    correctButton:SetPoint("BOTTOMRIGHT", -16, 16)
    correctButton:SetText(L["Correct..."])

    -- With chapters, the link list stays short and the parchment fills the rest.
    local function showLinks(data, withPages)
        links:SetData(data)
        links.scroll:SetShown(#data > 0)
        links.scroll:ClearAllPoints()
        links.scroll:SetPoint("TOPLEFT", facts.frame, "BOTTOMLEFT", 0, -10)
        links.scroll:SetPoint("RIGHT", panel, "RIGHT", -8, 0)
        if withPages then
            links.scroll:SetHeight(math.max(1, math.min(links.totalHeight, MAX_LINKS_HEIGHT)))
            pages.frame:ClearAllPoints()
            pages.frame:SetPoint("LEFT", facts.frame, "LEFT", 0, 0)
            pages.frame:SetPoint("TOP", #data > 0 and links.scroll or facts.frame, "BOTTOM", 0, -10)
            pages.frame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 48)
        else
            links.scroll:SetPoint("BOTTOM", panel, "BOTTOM", 0, 48)
        end
        pages.frame:SetShown(withPages)
    end

    local function showEmpty()
        object.storyKey, object.termKey = nil, nil
        title:SetText(L["No selection"])
        title:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        facts:SetFacts({})
        showLinks({}, false)
        pages:SetPages({})
        speak:SetStory("quest", nil)
        correctButton:Hide()
    end

    local function renderStory(story)
        title:SetText(story.name)
        title:SetTextColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3])
        facts:SetFacts(storyFacts(story))

        local groups = {}
        LinkRows.AddGroup(groups, "chapters", L["Chapters: %d"], chapterRows(story))
        LinkRows.AddGroup(groups, "participants", L["Participants: %d"], participantRows(story))
        LinkRows.AddGroup(groups, "background", L["Background: %d"], backgroundRows(story))
        local data = {}
        ns.Widgets.AppendGroups(data, groups, "lorestory:")
        showLinks(data, true)

        pages:SetPages(chapterTexts(story), L["Chapter %d of %d"])
        speak:SetStory("quest", story.quests)
        correctButton:Show()
    end

    local function renderTerm(entry)
        title:SetText(entry.name)
        title:SetTextColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3])
        facts:SetFacts(termFacts(entry))

        local data = {}
        ns.Widgets.AppendGroups(data, termGroups(entry), "loreterm:")
        showLinks(data, false)
        pages:SetPages({})
        speak:SetStory("quest", nil)
        correctButton:Hide()
    end

    -- `key` is a story key, or "term:" followed by a term key.
    function object:Show(key)
        local changed = key ~= self.shownKey
        self.shownKey = key
        local termKey = key and key:match("^term:(.+)$")
        local entry = termKey and Lore.Entry(termKey)
        local story = not termKey and Lore.Story(key)
        if entry then
            self.storyKey, self.termKey = nil, termKey
            renderTerm(entry)
        elseif story then
            self.storyKey, self.termKey = key, nil
            renderStory(story)
        else
            self.shownKey = nil
            showEmpty()
            return
        end

        if changed then
            links:ScrollToTop()
            pages:ScrollToTop()
        end
    end

    function object:Refresh()
        self:Show(self.shownKey)
    end

    correctButton:SetScript("OnClick", function(self)
        local story = Lore.Story(object.storyKey)
        if not story then
            return
        end

        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle(story.name)
            root:CreateButton(L["Rename..."], function()
                ns.Widgets.Prompt(L["New name of the story:"], story.name, function(name)
                    apply(Lore.Rename, story.key, name)
                end)
            end)
            local merge = root:CreateButton(L["Merge into"])
            scrolling(merge)
            for _, other in ipairs(otherStories(story.key)) do
                merge:CreateButton(other.name, function()
                    object.shownKey = other.key
                    apply(Lore.Merge, story.key, other.key)
                end)
            end
            root:CreateDivider()
            root:CreateButton(L["Undo all corrections..."], function()
                ns.Widgets.Confirm(L["Undo every correction of the stories?"], function()
                    apply(Lore.ResetCorrections)
                end)
            end)
        end)
    end)

    object.panel = panel
    object.facts = facts
    object.links = links
    object.pages = pages
    object.speak = speak
    object.correctButton = correctButton
    showEmpty()

    return object
end
