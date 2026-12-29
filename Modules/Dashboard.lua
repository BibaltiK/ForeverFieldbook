local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Services = ns.Services
local Overview = ns.Services.Overview
local Goals = ns.Services.Goals
local LinkRows = ns.Widgets.LinkRows
local JoinParts = ns.Util.JoinParts
local BestiaryDetail = ns.Modules.BestiaryDetail
local QuestsDetail = ns.Modules.QuestsDetail
local QuestsBrowser = ns.Modules.QuestsBrowser

local Dashboard = {}
ns.Modules.Dashboard = Dashboard

local RECENT_COUNT = 5
-- Keeps a walk through a city from filling the whole line with creatures.
local RECENT_PER_KIND = 2
local GAP = 8
local HEADER_HEIGHT = 48
local PORTRAIT_SIZE = 40
local TILE_HEIGHT = 56
-- Narrower tiles get a smaller icon, so their label keeps its room.
local COMPACT_TILE_WIDTH = 150
local PLACE_BAR_HEIGHT = 38
local TITLE_HEIGHT = 20
local PLACE_MENU_HEIGHT = 400
-- Open goals named in the tooltip of the goals tile.
local TOOLTIP_GOALS = 10
-- Stands for the place of the player in the menu of places.
local CURRENT_PLACE = ""

local function zoneOf(record)
    return ns.Compat.MapName(record.mapID)
end

local function firstZone(record)
    return Grouping.PrimaryZone(record.maps)
end

-- Every kind of record among the recent entries: the ranking by date, the
-- row and the second part of its description.
local recentSources = {
    { fetch = Services.Bestiary.Newest, build = LinkRows.Creature, label = "Creature", detail = firstZone },
    { fetch = Services.Items.Newest, build = LinkRows.Item, label = "Item" },
    {
        fetch = Services.Quests.Newest,
        build = LinkRows.Quest,
        label = "Quest",
        detail = function(quest)
            return ns.Compat.MapName(quest.m)
        end,
    },
    { fetch = Services.Recipes.Newest, build = LinkRows.Recipe, label = "Recipe" },
    { fetch = Services.Books.Newest, build = LinkRows.Book, label = "Document", detail = firstZone },
    { fetch = Services.Fishing.Newest, build = LinkRows.Fishing, label = "Fishing place", detail = zoneOf },
    { fetch = Services.Gathering.Newest, build = LinkRows.Gathering, label = "Gathering place", detail = zoneOf },
    {
        fetch = Services.Encounters.Newest,
        build = LinkRows.Encounter,
        label = "Encounter",
        detail = Services.Encounters.LastKind,
    },
    {
        fetch = Services.Instances.Newest,
        build = LinkRows.Instance,
        label = "Instance",
        detail = function(record)
            return Services.Instances.KindLabel(record.kind)
        end,
    },
    { fetch = Services.Notes.Newest, build = LinkRows.Note, label = "Note" },
}

local COLLECTION_LABELS = { mount = "Mount", pet = "Pet", item = "Tracked", toy = "Toy" }

local function recentRows()
    local rows = {}
    local function add(row, score, description)
        row.score = score
        row.subtitle = ns.Util.FormatRecentTime(score)
        row.note = description
        row.noteColor = Theme.colors.muted
        rows[#rows + 1] = row
    end

    for _, source in ipairs(recentSources) do
        for _, top in ipairs(source.fetch(RECENT_PER_KIND)) do
            local detail = source.detail and source.detail(top.record)
            add(source.build(top.id), top.score, JoinParts(L[source.label], detail))
        end
    end
    for _, top in ipairs(Services.Collection.Newest(RECENT_PER_KIND)) do
        add(LinkRows.Collection(top.entry), top.score, L[COLLECTION_LABELS[top.entry.kind]])
    end

    table.sort(rows, function(left, right)
        if left.score ~= right.score then
            return left.score > right.score
        end

        return left.key < right.key
    end)
    for index = #rows, RECENT_COUNT + 1, -1 do
        rows[index] = nil
    end

    return rows
end

local function levelOf(level)
    return level and L["Level %s"]:format(level)
end

-- Everything worth opening at a place, one group per kind. The ring color is
-- that of the map pins. `details` is only shown in the tooltip. Groups with
-- `side` stand in the narrow column at the right.
local function zoneGroups(zone)
    local groups = {}
    local entries
    local function startGroup(title, side)
        entries = {}
        groups[#groups + 1] = { title = L[title], entries = entries, side = side }
    end
    -- Length of the bar compared with the first entry, which has the highest score.
    local function shareOf(top, ranking)
        return top.score / ranking[1].score
    end
    local function add(entry, pin, description, details)
        entry.subtitle = description
        entry.edgeColor = Constants.pins[pin].color
        entry.note = JoinParts(details, description) or ""
        entry.noteColor = Theme.colors.muted
        entries[#entries + 1] = entry
    end

    startGroup("Quests", true)
    for _, open in ipairs(zone.openQuests) do
        local entry = LinkRows.Quest(open.id)
        local level = open.quest.l
        level = level and level > 0 and level or nil
        entry.iconAtlas = QuestsBrowser.STATUS_STYLES[open.status].atlas
        entry.iconInset = 6
        entry.badge = level and tostring(level)
        add(entry, "quest", L[QuestsDetail.STATUS_LABELS[open.status]], levelOf(level))
    end

    startGroup("Creatures")
    for _, top in ipairs(zone.topCreatures) do
        local creature = top.record
        local entry = LinkRows.Creature(top.id)
        entry.borderColor = Constants.rarityColors[creature.classification]
        entry.badge = creature.levelMax and tostring(creature.levelMax)
        local details = JoinParts(levelOf(BestiaryDetail.LevelText(creature)), BestiaryDetail.RarityText(creature))
        entry.share = shareOf(top, zone.topCreatures)
        add(entry, "creature", L["%d |4kill:kills;"]:format(top.score), details)
    end

    startGroup("Rare creatures", true)
    for _, top in ipairs(zone.topRares) do
        local creature = top.record
        local entry = LinkRows.Creature(top.id)
        entry.borderColor = Constants.rarityColors[creature.classification]
        entry.badge = creature.levelMax and tostring(creature.levelMax)
        local details = JoinParts(levelOf(BestiaryDetail.LevelText(creature)), BestiaryDetail.RarityText(creature))
        add(entry, "rare", L["Seen %s"]:format(ns.Util.FormatRecentTime(top.score)), details)
    end

    startGroup("Resources")
    for _, top in ipairs(zone.topResources) do
        local resource = top.record
        local pin = Constants.pins[resource.kind] and resource.kind or "item"
        local entry = LinkRows.Gathering(resource.placeKey)
        local itemName = resource.itemID and Services.Items.Name(resource.itemID)
        local sourceName = resource.name or L["Unknown source"]
        local gathers = L["%d |4gather:gathers;"]:format(top.score)
        local single = #resource.sources == 1
        entry.key = "resource:" .. resource.sourceKey
        -- With several sources the place opens unfiltered.
        if single and entry.target then
            entry.target = Services.Gathering.SourceTarget(resource.placeKey, resource.sourceKey)
        end
        entry.text = itemName or sourceName
        entry.icon = ns.Compat.ItemIcon(resource.itemID) or Constants.pins[pin].icon
        -- The entry stands for the item, not for its place.
        entry.mapSpot = nil
        entry.borderColor = nil
        entry.share = shareOf(top, zone.topResources)
        if single then
            -- A herb is often called like the item it yields.
            add(entry, pin, JoinParts(gathers, sourceName ~= entry.text and sourceName or nil))
        else
            add(entry, pin, JoinParts(gathers, L["%d sources"]:format(#resource.sources)))
            table.sort(resource.sources)
            entry.note = entry.note .. "\n" .. table.concat(resource.sources, "\n")
        end
    end

    startGroup("Fishing")
    for _, top in ipairs(zone.topFishing) do
        local entry = LinkRows.Fishing(top.id)
        entry.share = shareOf(top, zone.topFishing)
        add(entry, "fishing", L["%d |4catch:catches;"]:format(top.score))
    end

    startGroup("Merchants", true)
    for _, top in ipairs(zone.topVendors) do
        local entry = LinkRows.Creature(top.id)
        entry.icon = Constants.icons.vendor
        add(entry, "item", Services.Vendor.ClassName(top.record.vendor.class) or L["General merchant"])
    end

    -- A capital has dozens of them, which need the wide column.
    startGroup("Services")
    for _, top in ipairs(zone.topServices) do
        local entry = LinkRows.Creature(top.id)
        entry.icon = Constants.icons.service
        add(entry, "service", Services.NpcServices.Text(top.record))
    end

    for index = #groups, 1, -1 do
        if #groups[index].entries == 0 then
            table.remove(groups, index)
        end
    end

    return groups
end

local function zoneSummary(zone)
    local function part(count, text)
        return count > 0 and L[text]:format(count)
    end

    return JoinParts(
        part(zone.creatures, "%d |4creature:creatures;"),
        part(zone.quests, "%d |4quest:quests;"),
        part(zone.gathering, "%d |4gathering place:gathering places;"),
        part(zone.fishing, "%d |4fishing place:fishing places;")
    )
end

local tileDefinitions = {
    { moduleID = "bestiary", label = "Creatures", color = Constants.pins.creature.color },
    { moduleID = "compendium", label = "Items", color = Constants.pins.item.color },
    { moduleID = "quests", label = "Quests", color = Constants.pins.quest.color },
    { moduleID = "recipes", label = "Recipes", color = Constants.kindColors.recipes },
    { moduleID = "books", label = "Documents", color = Constants.kindColors.books },
    { moduleID = "goals", label = "Goals", color = Theme.colors.border, goals = true },
}

-- Lists the open goals with their progress and counts the reached ones.
local function showGoalsTooltip(owner, openGoals, reached)
    local accent = Theme.colors.accent
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Goals"], accent[1], accent[2], accent[3])
    if #openGoals == 0 then
        GameTooltip:AddLine(L["No open goals"], 1, 1, 1)
    end
    for index = 1, math.min(#openGoals, TOOLTIP_GOALS) do
        local goal = openGoals[index]
        local row = LinkRows.ForLink(goal.key)
        local color = Theme.colors[goal.color] or Theme.colors.muted
        GameTooltip:AddDoubleLine(row and row.text or goal.key, goal.value, 1, 1, 1, color[1], color[2], color[3])
    end
    if #openGoals > TOOLTIP_GOALS then
        GameTooltip:AddLine(L["and %d more"]:format(#openGoals - TOOLTIP_GOALS), 0.66, 0.6, 0.5)
    end
    if reached > 0 then
        local positive = Theme.colors.positive
        GameTooltip:AddLine(L["%d reached"]:format(reached), positive[1], positive[2], positive[3])
    end
    GameTooltip:Show()
end

-- Names the entries of a tab added today; the tile itself only has room for "+N".
local function showAddedTooltip(owner, label, added)
    local accent = Theme.colors.accent
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(label, accent[1], accent[2], accent[3])
    if added > 0 then
        local positive = Theme.colors.positive
        GameTooltip:AddLine(
            L["Today: %d |4new entry:new entries;"]:format(added),
            positive[1],
            positive[2],
            positive[3]
        )
    else
        GameTooltip:AddLine(L["Nothing new today yet"], 1, 1, 1)
    end
    GameTooltip:Show()
end

local function createHeader(parent)
    local accent = Theme.colors.accent
    local muted = Theme.colors.muted
    local header = CreateFrame("Frame", nil, parent)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER_HEIGHT)

    -- The portrait in a golden ring that is lighter at the top.
    local ring = Theme.CreateCircle(header, "BACKGROUND", 0)
    ring:SetSize(PORTRAIT_SIZE + 6, PORTRAIT_SIZE + 6)
    ring:SetPoint("LEFT", 1, 0)
    ring:SetColorTexture(1, 1, 1, 1)
    ring:SetGradient("VERTICAL", CreateColor(0.43, 0.3, 0.11, 1), CreateColor(0.94, 0.78, 0.38, 1))
    local back = Theme.CreateCircle(header, "BACKGROUND", 1)
    back:SetSize(PORTRAIT_SIZE + 2, PORTRAIT_SIZE + 2)
    back:SetPoint("CENTER", ring, "CENTER", 0, 0)
    back:SetColorTexture(0.04, 0.03, 0.02, 1)
    local portrait = header:CreateTexture(nil, "ARTWORK")
    portrait:SetSize(PORTRAIT_SIZE, PORTRAIT_SIZE)
    portrait:SetPoint("CENTER", ring, "CENTER", 0, 0)

    local name = Theme.CreateText(header, "GameFontNormalLarge", "", "overview")
    name:SetPoint("LEFT", ring, "RIGHT", 10, 9)
    local guild = Theme.CreateMutedText(header, "", "overview")
    guild:SetPoint("LEFT", name, "RIGHT", 8, 0)
    local description = Theme.CreateMutedText(header, "", "overview")
    description:SetPoint("LEFT", ring, "RIGHT", 10, -10)

    local today = Theme.CreateText(header, "GameFontHighlight", "", "overview")
    today:SetPoint("RIGHT", -4, 0)
    today:SetJustifyH("RIGHT")

    function header:Refresh(added)
        SetPortraitTexture(portrait, "player")
        name:SetText(ns.Compat.PlayerFullName("player") or "")

        local guildName = ns.Compat.GuildName("player")
        guild:SetText(guildName and "<" .. guildName .. ">" or "")

        local className, class = UnitClass("player")
        local color = class and C_ClassColor.GetClassColor(class)
        if color then
            name:SetTextColor(color.r, color.g, color.b)
        else
            name:SetTextColor(accent[1], accent[2], accent[3])
        end

        local level = ns.Compat.UnitLevel("player")
        description:SetText(JoinParts(levelOf(level), className) or "")

        local todayColor = added > 0 and Theme.colors.positive or muted
        today:SetText(added > 0 and L["Today: %d |4new entry:new entries;"]:format(added) or L["Nothing new today yet"])
        today:SetTextColor(todayColor[1], todayColor[2], todayColor[3])
    end

    header.guild = guild
    header.today = today
    return header
end

-- A tile shows the number of records of a tab and opens it, with the newest first
-- if any were added today.
local function createTile(parent, definition)
    local accent = Theme.colors.accent
    local muted = Theme.colors.muted
    local positive = Theme.colors.positive

    local addedToday = 0
    local reached = 0
    local tile = Theme.CreatePanel(parent)
    tile:SetHeight(TILE_HEIGHT)

    local button = CreateFrame("Button", nil, tile)
    button:SetAllPoints()
    button:SetScript("OnClick", function()
        ns.UI.Book:Select(definition.moduleID, nil, addedToday > 0)
    end)

    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.08)

    local color = definition.color
    local edge = button:CreateTexture(nil, "ARTWORK")
    edge:SetHeight(2)
    edge:SetPoint("BOTTOMLEFT", 1, 1)
    edge:SetPoint("BOTTOMRIGHT", -1, 1)
    edge:SetColorTexture(color[1], color[2], color[3], 0.85)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.moduleByID[definition.moduleID].icon)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local total = Theme.CreateText(button, "GameFontHighlightLarge", "", "overview")

    local label = Theme.CreateMutedText(button, L[definition.label], "overview")
    label:SetPoint("RIGHT", button, "RIGHT", -4, -10)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)

    local added = Theme.CreateText(button, "GameFontHighlightSmall", "", "overview")
    added:SetPoint("LEFT", total, "RIGHT", 6, 0)
    added:SetTextColor(positive[1], positive[2], positive[3])

    -- A tile without records steps back.
    local function setTotal(count)
        local totalColor = count > 0 and accent or muted
        total:SetText(tostring(count))
        total:SetTextColor(totalColor[1], totalColor[2], totalColor[3])
        icon:SetDesaturated(count == 0)
        icon:SetAlpha(count == 0 and 0.5 or 1)
    end

    function tile:FitWidth(width)
        local compact = width < COMPACT_TILE_WIDTH
        local size, gap = compact and 28 or 34, compact and 6 or 10
        self:SetWidth(width)
        icon:SetSize(size, size)
        icon:SetPoint("LEFT", gap, 0)
        total:SetPoint("LEFT", icon, "RIGHT", gap, 9)
        label:SetPoint("LEFT", icon, "RIGHT", gap, -10)
    end

    -- The goals tile counts open goals and names the newest one with its progress.
    local openGoals = {}
    local function refreshGoals()
        wipe(openGoals)
        reached = 0
        for _, goal in ipairs(Goals.List()) do
            if goal.reached then
                reached = reached + 1
            else
                openGoals[#openGoals + 1] = goal
            end
        end

        local first = openGoals[1]
        local row = first and LinkRows.ForLink(first.key)
        addedToday = 0
        setTotal(#openGoals)
        label:SetText(row and ("%s: %s"):format(row.text, first.value) or L[definition.label])
        return 0
    end

    button:SetScript("OnEnter", function(self)
        if definition.goals then
            showGoalsTooltip(self, openGoals, reached)
        else
            showAddedTooltip(self, L[definition.label], addedToday)
        end
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Returns the number of entries added since `since`.
    function tile:Refresh(since)
        if definition.goals then
            return refreshGoals()
        end

        local count, new = Overview.CountTab(definition.moduleID, since)
        addedToday = new
        setTotal(count)
        added:SetText(new > 0 and ("+%d"):format(new) or "")
        return new
    end

    tile.button = button
    tile.total = total
    tile.added = added
    return tile
end

-- Places `frames` in one line of equal widths below `anchor`.
local function anchorLine(frames, anchor)
    for index = 1, #frames do
        if index == 1 then
            frames[index]:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -GAP)
        else
            frames[index]:SetPoint("TOPLEFT", frames[index - 1], "TOPRIGHT", GAP, 0)
        end
    end
end

local function resizeLine(frames, width)
    local frameWidth = math.max(1, (width - (#frames - 1) * GAP) / #frames)
    for index = 1, #frames do
        frames[index]:FitWidth(frameWidth)
    end
end

local function byLabel(left, right)
    return left.label < right.label
end

-- The current place first, then all other places with records by name. Places
-- on more than one continent get a submenu per continent, those outside any
-- continent last.
local function placeItems(places, current)
    local groups, ordered = {}, {}
    for name, mapIDs in pairs(places) do
        if name ~= current then
            local key, title = Grouping.ContinentGroup(next(mapIDs))
            local group = groups[key]
            if not group then
                group = { label = title, items = {}, last = key == "none" }
                groups[key] = group
                ordered[#ordered + 1] = group
            end
            group.items[#group.items + 1] = { id = name, label = name }
        end
    end
    for index = 1, #ordered do
        table.sort(ordered[index].items, byLabel)
    end
    table.sort(ordered, function(left, right)
        if left.last ~= right.last then
            return right.last
        end
        return left.label < right.label
    end)

    local items = #ordered == 1 and ordered[1].items or ordered
    local short = current or L["Unknown place"]
    table.insert(items, 1, {
        id = CURRENT_PLACE,
        label = ("%s (%s)"):format(short, L["current place"]),
        short = short,
    })

    return items
end

function Dashboard.Build(parent)
    local accent = Theme.colors.accent
    local object = { tiles = {}, recent = {} }
    local tiles, recent = object.tiles, object.recent

    local header = createHeader(parent)
    for index = 1, #tileDefinitions do
        tiles[index] = createTile(parent, tileDefinitions[index])
    end
    anchorLine(tiles, header)

    -- The latest entries form the last line, in boxes as wide as the tiles.
    local recentTitle = Theme.CreateText(parent, "GameFontNormal", L["Recently recorded"], "overview")
    recentTitle:SetPoint("BOTTOMLEFT", 2, ns.Widgets.CARD_HEIGHT + GAP)
    recentTitle:SetTextColor(accent[1], accent[2], accent[3])
    for index = 1, RECENT_COUNT do
        recent[index] = ns.Widgets.CreateCard(parent)
        if index == 1 then
            recent[index]:SetPoint("BOTTOMLEFT")
        else
            recent[index]:SetPoint("BOTTOMLEFT", recent[index - 1], "BOTTOMRIGHT", GAP, 0)
        end
    end

    local zonePanel = Theme.CreatePanel(parent)
    zonePanel:SetPoint("TOPLEFT", 0, -(HEADER_HEIGHT + TILE_HEIGHT + 2 * GAP))
    zonePanel:SetPoint("BOTTOMRIGHT", 0, ns.Widgets.CARD_HEIGHT + TITLE_HEIGHT + 2 * GAP)

    local placeBar = zonePanel:CreateTexture(nil, "BACKGROUND", nil, 2)
    placeBar:SetPoint("TOPLEFT", 1, -1)
    placeBar:SetPoint("TOPRIGHT", -1, -1)
    placeBar:SetHeight(PLACE_BAR_HEIGHT)
    Theme.FadeRight(placeBar, accent, 0.1)
    local placeLine = zonePanel:CreateTexture(nil, "ARTWORK")
    placeLine:SetHeight(1)
    placeLine:SetPoint("TOPLEFT", placeBar, "BOTTOMLEFT")
    placeLine:SetPoint("TOPRIGHT", placeBar, "BOTTOMRIGHT")
    placeLine:SetColorTexture(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 0.5)

    local zoneTitle = Theme.CreateText(zonePanel, "GameFontNormalLarge", L["Here in"], "overview")
    zoneTitle:SetPoint("LEFT", zonePanel, "TOPLEFT", 12, -20)
    zoneTitle:SetTextColor(accent[1], accent[2], accent[3])

    local place = CURRENT_PLACE
    local function choosePlace(id)
        place = id
        object:RefreshZone()
        object.zone:ScrollToTop()
    end
    local placeSection = {
        title = L["Place"],
        items = placeItems({}, nil),
        getValue = function()
            return place
        end,
        setValue = choosePlace,
    }
    local placeMenu = ns.Widgets.CreateMenuDropdown(zonePanel, {
        showValue = true,
        maxHeight = PLACE_MENU_HEIGHT,
        sections = { placeSection },
    })
    placeMenu:SetPoint("LEFT", zoneTitle, "RIGHT", 8, 0)
    placeMenu:SetWidth(190)

    local summary = Theme.CreateMutedText(zonePanel, "", "overview")
    summary:SetPoint("LEFT", placeMenu, "RIGHT", 10, 0)
    summary:SetPoint("RIGHT", zonePanel, "TOPRIGHT", -12, -20)
    summary:SetJustifyH("RIGHT")
    summary:SetWordWrap(false)

    local zone = ns.Widgets.CreateCardDeck(zonePanel)
    zone.scroll:SetPoint("TOPLEFT", 10, -(PLACE_BAR_HEIGHT + 8))
    zone.scroll:SetPoint("BOTTOMRIGHT", -22, 8)

    local function resize()
        resizeLine(tiles, parent:GetWidth())
        resizeLine(recent, parent:GetWidth())
    end
    parent:HookScript("OnSizeChanged", resize)
    resize()

    function object:RefreshZone()
        local mapID = ns.Compat.CurrentMapID()
        local current = mapID and ns.Compat.MapName(mapID)
        local places = Overview.Places()
        -- The chosen place may be reached by now, or its records are gone.
        if place == current or not places[place] then
            place = CURRENT_PLACE
        end
        placeSection.items = placeItems(places, current)
        placeMenu:Sync()

        local name = place == CURRENT_PLACE and current or place
        local found = Overview.Zone(places[name] or {})
        local counts = zoneSummary(found)
        summary:SetText(counts or "")
        -- A place can have records that are not shown, such as creatures without a kill.
        zone:SetEmptyText(counts and "" or L["Nothing recorded here yet"])
        zone:SetGroups(zoneGroups(found))
    end

    function object:Refresh()
        local since = Overview.StartOfDay()
        local added = 0
        for index = 1, #tiles do
            added = added + tiles[index]:Refresh(since)
        end
        header:Refresh(added)
        self:RefreshZone()

        local rows = recentRows()
        for index = 1, RECENT_COUNT do
            if rows[index] then
                recent[index]:SetEntry(rows[index])
            end
            recent[index]:SetShown(rows[index] ~= nil)
        end
        recentTitle:SetShown(#rows > 0)
    end

    -- Shows the place with this name, as if chosen from the menu.
    function object:Reveal(name)
        choosePlace(name)
    end

    object.header = header
    object.zone = zone
    object.zoneSummary = summary
    object.placeMenu = placeMenu

    return object
end

-- The records do not change with these events, only what the page shows.
local function refreshBook()
    if ns.UI.Book:IsOpen() then
        ns.Debounce("book-refresh", 0.2, function()
            ns.UI.Book:Refresh()
        end)
    end
end

ns.On("ZONE_CHANGED_NEW_AREA", Dashboard, refreshBook)
ns.On("QUEST_REMOVED", Dashboard, refreshBook)
ns.On("PLAYER_GUILD_UPDATE", Dashboard, refreshBook)

ns.RegisterModule({
    id = "dashboard",
    title = "Overview",
    icon = Constants.icons.dashboard,
    order = 10,
    -- The tiles show the counters of the footer.
    hideCounters = true,
    build = Dashboard.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
