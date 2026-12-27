local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Books = ns.Services.Books
local BooksSpoken = ns.Services.BooksSpoken
local BookMarks = ns.Services.BookMarks
local BookOrigins = ns.Services.BookOrigins
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local Locations = ns.Services.Locations
local Quests = ns.Services.Quests
local LinkRows = ns.Widgets.LinkRows

local BooksDetail = {}
ns.Modules.BooksDetail = BooksDetail

-- The origin list stays short, so the pages keep most of the room.
local MAX_ORIGIN_HEIGHT = 150

local ROLE_LABELS = {
    starts = "Starts the quest",
    provides = "Received with the quest",
    needs = "Needed for the quest",
    rewards = "Quest reward",
    ends = "Handed in here",
}

-- Quests whose items go back to someone: the hand-in of these is listed.
local RETURNED = { starts = true, provides = true, needs = true }

local function zoneNames(entry)
    if not entry or not entry.maps then
        return {}
    end

    local names = {}
    for mapID in pairs(entry.maps) do
        local name = ns.Compat.MapName(mapID)
        if name then
            names[#names + 1] = name
        end
    end

    table.sort(names)
    return names
end

local function objectRow(name, value)
    return { key = "object:" .. name, text = name, icon = Constants.icons.item, value = value }
end

-- The creature or object at one end of a quest, or nil while it is unknown.
local function partnerRow(creatureID, objectName, value)
    if creatureID then
        return LinkRows.Creature(creatureID, value)
    elseif objectName then
        return objectRow(objectName, value)
    end

    return nil
end

local function append(rows, row)
    if row then
        rows[#rows + 1] = row
    end
end

-- Where the writing or the item it was read from was found.
local function findSpots(entry)
    local spots = {}
    Locations.Append(spots, entry, Books.Title(entry), "item")
    local item = entry.itemID and Items.Get(entry.itemID)
    Locations.Append(spots, item, item and item.n, "item", entry.itemID)
    return spots
end

-- The item the writing was read from and the places it was found at. Writings
-- recorded before origins were kept only name their zones.
local function originRows(entry, spots)
    local rows = LinkRows.Locations(spots)
    if entry.itemID then
        table.insert(rows, 1, LinkRows.Item(entry.itemID))
    end

    local instances = {}
    for name in pairs(entry.instances or {}) do
        instances[#instances + 1] = name
    end
    table.sort(instances)
    for _, name in ipairs(instances) do
        rows[#rows + 1] =
            { key = "instance:" .. name, text = name, icon = Constants.icons.location, value = L["Instance"] }
    end

    if #rows == 0 then
        for _, name in ipairs(zoneNames(entry)) do
            rows[#rows + 1] = { key = "zone:" .. name, text = name, icon = Constants.icons.location }
        end
    end

    return rows
end

-- Who handed out, sold, dropped or rewarded the item the writing was read from.
local function receivedRows(entry, questRows)
    local rows = {}
    local itemID = entry.itemID
    if not itemID then
        return rows
    end

    for _, row in ipairs(questRows) do
        local quest = Quests.Get(row.questID)
        if quest and row.role == "provides" then
            append(rows, partnerRow(quest.g, quest.gn, Quests.Title(row.questID)))
        elseif quest and row.role == "rewards" then
            append(rows, partnerRow(quest.e, quest.en, Quests.Title(row.questID)))
        end
    end
    for _, vendor in ipairs(Items.Vendors(itemID)) do
        rows[#rows + 1] = LinkRows.Creature(vendor.creatureID, L["Merchant"])
    end
    for _, creatureID in ipairs(Items.Sources(itemID)) do
        rows[#rows + 1] = LinkRows.Creature(creatureID, L["Loot"])
    end

    local item = Items.Get(itemID)
    if item and item.o then
        rows[#rows + 1] = objectRow(item.o, L["Gathered"])
    end

    return rows
end

local function questLinkRows(questRows)
    local rows = {}
    for index, row in ipairs(questRows) do
        rows[index] = LinkRows.Quest(row.questID, L[ROLE_LABELS[row.role]])
    end

    return rows
end

-- Where the item has to go: the end of every quest it starts, comes with or is
-- needed for, as far as that end is known.
local function handInRows(questRows)
    local rows = {}
    for _, row in ipairs(questRows) do
        local quest = RETURNED[row.role] and Quests.Get(row.questID)
        if quest then
            append(rows, partnerRow(quest.e, quest.en, Quests.Title(row.questID)))
        end
    end

    return rows
end

-- Places of the creatures the item is handed in to. Objects are known by name
-- only and have no places.
local function appendHandInSpots(spots, questRows)
    for _, row in ipairs(questRows) do
        local quest = RETURNED[row.role] and Quests.Get(row.questID)
        local creature = quest and quest.e and Bestiary.Find(quest.e)
        if creature then
            Locations.Append(spots, creature, creature.name, "quest")
        end
    end
end

-- Returns the rows of the origin list and the places the map button shows:
-- where the writing was found and where it is handed in. The list ends with
-- the stories the writing is background of.
local function originGroups(key, entry)
    local questRows = BookOrigins.Quests(entry)
    local spots = findSpots(entry)
    local groups = {}
    LinkRows.AddGroup(groups, "origin", L["Origin"], originRows(entry, spots))
    LinkRows.AddGroup(groups, "received", L["Received from"], receivedRows(entry, questRows))
    LinkRows.AddGroup(groups, "quests", L["Quests"], questLinkRows(questRows))
    LinkRows.AddGroup(groups, "handin", L["Handed in to"], handInRows(questRows))
    LinkRows.AddGroup(
        groups,
        "stories",
        L["Stories: %d"],
        ns.Modules.LoreDetail.StoryRows(ns.Services.Lore.BookStories(key))
    )

    local data = {}
    ns.Widgets.AppendGroups(data, groups, "bookdetail:")

    local mapSpots = {}
    for index = 1, #spots do
        mapSpots[index] = spots[index]
    end
    appendHandInSpots(mapSpots, questRows)
    return data, mapSpots
end

local function historyFacts(entry)
    local facts = {}
    if entry.firstRead or entry.firstReadBy then
        facts[#facts + 1] = { L["First read"], ns.Widgets.RecordText(entry.firstRead, entry.firstReadBy) }
    end
    if entry.lastRead then
        facts[#facts + 1] = { L["Last read"], ns.Widgets.RecordText(entry.lastRead, entry.lastReadBy) }
    end

    return facts
end

local function pageTexts(entry)
    local texts = {}
    for page = 1, math.max(1, Books.PageCount(entry)) do
        local text = Books.PageText(entry, page)
        texts[page] = text ~= "" and BookMarks.Decorate(entry, page, text) or L["Page not recorded."]
    end

    return texts
end

-- The first page from `page` on that can be read aloud, or else the first of all.
local function readablePage(entry, page)
    for index = page, Books.PageCount(entry) do
        if BooksSpoken.Available(entry, index) then
            return index
        end
    end

    return page > 1 and readablePage(entry, 1) or nil
end

function BooksDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local title = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    title:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "", "details")
    status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")
    Theme.AddTitleBar(panel, status, 16)

    local history = ns.Widgets.CreateFactList(panel, 100)
    history.frame:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -8)
    history.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local origin = ns.Widgets.CreateLinkList(panel, function()
        object:Refresh()
    end)
    origin.scroll:SetPoint("TOPLEFT", history.frame, "BOTTOMLEFT", 0, -10)
    origin.scroll:SetPoint("RIGHT", panel, "RIGHT", -8, 0)
    origin.scroll:SetHeight(1)

    -- Below the origin list, because the bottom row has no room left.
    local mapButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    mapButton:SetSize(130, 22)
    mapButton:SetPoint("TOPRIGHT", origin.scroll, "BOTTOMRIGHT", -8, -6)
    mapButton:SetText(L["Show on map"])
    mapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Show on map"])
        GameTooltip:AddLine(L["Where the writing was found and where it is handed in."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    mapButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local pages = ns.Widgets.CreatePageView(panel)
    pages.frame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 48)

    -- The pages start below the map button, the origin list, or the history.
    local function showOrigin(data, mapSpots)
        object.mapSpots = mapSpots
        origin:SetData(data)
        origin.scroll:SetShown(#data > 0)
        origin.scroll:SetHeight(math.max(1, math.min(origin.totalHeight, MAX_ORIGIN_HEIGHT)))
        mapButton:SetShown(#data > 0 and mapSpots ~= nil and #mapSpots > 0)

        pages.frame:ClearAllPoints()
        pages.frame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 48)
        if mapButton:IsShown() then
            pages.frame:SetPoint("TOP", mapButton, "BOTTOM", 0, -8)
            pages.frame:SetPoint("LEFT", history.frame, "LEFT", 0, 0)
        elseif #data > 0 then
            pages.frame:SetPoint("TOPLEFT", origin.scroll, "BOTTOMLEFT", 0, -10)
        else
            pages.frame:SetPoint("TOPLEFT", history.frame, "BOTTOMLEFT", 0, -10)
        end
    end

    local forgetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    forgetButton:SetSize(120, 22)
    forgetButton:SetPoint("BOTTOMLEFT", 16, 16)
    forgetButton:SetText(L["Forget"])

    local copyButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    copyButton:SetSize(150, 22)
    copyButton:SetPoint("LEFT", forgetButton, "RIGHT", 8, 0)
    copyButton:SetText(L["Copy and mark"])

    local readButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    readButton:SetSize(130, 22)
    readButton:SetPoint("BOTTOMRIGHT", -16, 16)
    readButton:SetText(L["Read aloud"])
    readButton:Hide()

    local function showEmpty()
        object.key = nil
        object.entry = nil

        title:SetText(L["No selection"])
        title:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        history:SetFacts({})
        showOrigin({})
        pages:SetPages({})
        pages.frame:Hide()
        forgetButton:Hide()
        copyButton:Hide()
        readButton:Hide()
    end

    local function render()
        local entry = object.entry
        if not entry then
            showEmpty()
            return
        end

        title:SetText(Books.Title(entry))
        title:SetTextColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3])

        local statusLines = {
            (L["Pages: %d"]):format(math.max(1, Books.PageCount(entry))),
            (L["Read %d times"]):format(entry.reads or 0),
        }
        if entry.partial then
            statusLines[#statusLines + 1] = L["Partially recorded"]
        end
        local marks = BookMarks.Count(entry)
        if marks > 0 then
            statusLines[#statusLines + 1] = (L["Marked passages: %d"]):format(marks)
        end
        status:SetText(table.concat(statusLines, "   "))
        history:SetFacts(historyFacts(entry))

        showOrigin(originGroups(object.key, entry))

        pages:SetPages(pageTexts(entry))
        pages.frame:Show()
        forgetButton:Show()
        copyButton:Show()

        local available = readablePage(entry, 1) ~= nil
        readButton:SetShown(available)
        if available then
            if BooksSpoken.IsReading(entry, object.key) then
                readButton:SetText(L["Stop"])
            else
                readButton:SetText(L["Read aloud"])
            end
        end
    end

    function object:SetEntry(key, entry)
        if self.key == key then
            self.entry = entry
            if entry then
                render()
            else
                showEmpty()
            end
            return
        end

        self.key = key
        self.entry = entry
        if entry then
            render()
            origin:ScrollToTop()
            pages:ScrollToTop()
        else
            showEmpty()
        end
    end

    function object:Refresh()
        if self.key and not Books.Get(self.key) then
            self:SetEntry(nil, nil)
            return
        end

        if self.entry then
            render()
        else
            showEmpty()
        end
    end

    forgetButton:SetScript("OnClick", function()
        local entry = object.entry
        local key = object.key
        if not entry or not key then
            return
        end

        ns.Widgets.Confirm((L['Forget "%s"?']):format(Books.Title(entry)), function()
            BooksSpoken.Stop(entry)
            ns.Modules.BooksTextWindow.Close(key)
            Books.Forget(key)
            object:SetEntry(nil, nil)
        end)
    end)

    mapButton:SetScript("OnClick", function()
        if object.mapSpots then
            ns.UI.MapPins.Show(object.mapSpots)
        end
    end)

    copyButton:SetScript("OnClick", function()
        if object.entry then
            ns.Modules.BooksTextWindow.Open(object.key, object.entry, render)
        end
    end)

    readButton:SetScript("OnClick", function()
        local entry = object.entry
        if not entry then
            return
        end

        if BooksSpoken.IsReading(entry, object.key) then
            BooksSpoken.Stop(entry)
        else
            BooksSpoken.Read(entry, readablePage(entry, pages:CurrentPage()), object.key)
        end

        render()
    end)

    object.panel = panel
    object.pages = pages
    object.history = history
    object.origin = origin
    showEmpty()

    return object
end
