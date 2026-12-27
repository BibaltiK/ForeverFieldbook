local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Crafting = ns.Services.Crafting
local Items = ns.Services.Items
local Errands = ns.Services.Errands
local Vendor = ns.Services.Vendor
local LinkRows = ns.Widgets.LinkRows

-- A small movable window like the abilities of the target: what the character
-- wants to have, and below each errand the tree of reagents with what is in the
-- bags, what has to be crafted and where the rest comes from, each on one line
-- with a mark of how it is obtained. Quests and groups head their trees; hidden
-- errands the filter shows gather in a section of their own at the end. A click
-- on an item with reagents folds them in or out, Ctrl-click opens it; the
-- buttons at the top fold all. The gear at the top filters what is shown, like
-- the quest log; a right-click on an errand, a quest or an own group opens a
-- menu to hide, track, group or remove it.
-- Like the quest tracker, errands can be tracked: while any is, the window
-- gives way to a small tracker of only those, whose plus shows the whole list
-- again; the minus of the list goes back to the tracker.
-- It opens when something is added to the list; /ff errands opens and closes it.
local ErrandsWindow = {}
ns.UI.Errands = ErrandsWindow

local WIDTH = 330
local MIN_WIDTH, MIN_HEIGHT = 260, 120
local MAX_WIDTH, MAX_HEIGHT = 700, 900
-- The highest the window grows by itself before the user chose a size.
local AUTO_MAX_HEIGHT = 600
local PADDING = 10
-- Room at the bottom for the lock and the grip.
local FOOTER_HEIGHT = 22
-- Rows are cards; two pixels of their height are the gap to the next one.
local ROW_HEIGHT = 26
local ICON_SIZE = 16
-- Quests and groups head their trees with a taller row without an icon and a
-- short bar of their progress.
local HEAD_HEIGHT = 30
-- Height of the explanation of an empty list.
local EMPTY_HEIGHT = 80
local EMPTY_ICON_SIZE = 32
local HEAD_BAR_WIDTH = 40
local INDENT = 18
-- Red only marks what blocks an errand: an item never seen or without a source.
local BLOCKED_COLOR = { 1, 0.35, 0.3 }
-- Instead of the icon of the item, a row shows a tick when it is done and
-- otherwise how it is obtained, by the keys of kindOf.
local DONE_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local KIND_ICONS = {
    craft = "Interface\\Icons\\Trade_BlackSmithing",
    buy = "Interface\\Icons\\INV_Misc_Coin_01",
    gather = "Interface\\Icons\\Trade_Mining",
    loot = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    learn = "Interface\\Icons\\INV_Misc_Book_09",
    unseen = UNKNOWN_ICON,
    unknown = UNKNOWN_ICON,
}
-- Tint of the cards by the same keys; done ones are green.
local KIND_COLORS = {
    craft = Constants.kindColors.crafting,
    buy = Constants.pins.item.color,
    gather = Constants.pins.herbalism.color,
    loot = Constants.pins.creature.color,
    learn = Constants.kindColors.books,
    unseen = Theme.colors.border,
    unknown = Theme.colors.border,
}
local FOLD_BUTTON_SIZE = 16
local FOLD_BUTTON_GAP = 4
-- Room right of the list for its scroll bar, and where its rows end: the
-- scroll list leaves 20 more of its width to the bar.
local SCROLL_RIGHT_INSET = 28
local ROWS_RIGHT_INSET = SCROLL_RIGHT_INSET + 20
local MINIMIZE_BUTTON_SIZE = 18
-- Height of the window minimized to its title.
local MINIMIZED_HEIGHT = 32
-- The sections of the window, like those of the quest tracker: the errands of
-- quests, and the player's own ones with their groups.
-- Hidden errands the filter shows follow in a third one.
local QUEST_SECTION, OWN_SECTION, HIDDEN_SECTION = "section:quests", "section:own", "section:hidden"
-- Rows of hidden errands start with a key of their own, apart from those of
-- the same quest or group in the other sections.
local SHOWN_PREFIX, HIDDEN_PREFIX = "errand:", "hidden:"
-- Rows of the tracker fold apart from those of the list.
local TRACKED_PREFIX = "tracked:"
-- The tracker has no scroll bar: it is narrower and as high as its rows.
local TRACKER_WIDTH = 320
-- The radio entry of the group menu for errands without a group.
local NO_GROUP = 0
-- The filter menu: keys of settings().filters by section. Hidden errands stay
-- out after a reset; every other filter shows.
local FILTER_SECTIONS = {
    { title = "Show", items = { { "done", "Done errands" }, { "hidden", "Hidden errands" } } },
    { title = "Origin", items = { { "quest", "Quests" }, { "group", "Own groups" }, { "loose", "Without a group" } } },
    {
        title = "Obtained by",
        items = {
            { "craft", "Craft yourself" },
            { "buy", "Merchants" },
            { "gather", "Gathering" },
            { "loot", "Loot" },
            { "learn", "Recipes to learn" },
            { "unseen", "Never seen" },
            { "unknown", "Unknown source" },
        },
    },
}
local window, tracker
-- Fold keys of the tracker's rows, which it does not fold all.
local trackerFoldKeys = {}
-- Row keys of the items the character folded in, kept across reloads; new
-- items start folded out.
local function folded()
    return ns.characterDB.meta.errandsFolded
end

local function settings()
    return ns.db.errands
end

-- The tracker keeps its own place and lock; its look and its behaviour in
-- combat are those of the window.
local TRACKER_META = {
    __index = function(_, key)
        return ns.db.errands[key]
    end,
}

local function trackerSettings()
    local position = ns.db.errands.tracker
    if not getmetatable(position) then
        setmetatable(position, TRACKER_META)
    end
    return position
end

-- The creature with the best drop chance and how many others drop the item.
local function dropText(node)
    local droppers = LinkRows.Drops(node.itemID)
    local first = droppers[1] and droppers[1].text or LinkRows.Creature(node.from[1]).text
    local more = math.max(#droppers, #node.from) - 1
    if more == 0 then
        return first
    end

    return ("%s (+%d)"):format(first, more)
end

-- Where an item that is not crafted comes from, with the price of what is
-- missing; `labelled` puts the kind of source in words in front, as the tooltip
-- does, while the row shows its mark instead.
local function sourceText(node, labelled)
    if node.source == "buy" then
        local merchant = LinkRows.Creature(node.from.creatureID).text
        local price = node.from.price
        if price and price > 0 then
            merchant = merchant .. " · " .. Vendor.FormatPrice(price * node.missing)
        end
        return labelled and L["Buy: %s"]:format(merchant) or merchant
    elseif node.source == "gather" then
        local place = ns.Services.Gathering.Get(node.from.key)
        local name = place and ns.Services.Gathering.Title(place) or L["Unknown place"]
        return labelled and L["Gather: %s"]:format(name) or name
    elseif node.source == "loot" then
        local text = dropText(node)
        return labelled and L["Loot: %s"]:format(text) or text
    end

    return L["Unknown source"]
end

local function recipeSource(node)
    local recipe = ns.recipesDB.recipes[node.recipeID]
    return recipe and ns.Services.Recipes.SourceText(recipe) or L["Unknown source"]
end

-- The whole of how an item is obtained, for its tooltip.
local function noteOf(node)
    if node.name then
        return L["Never seen"]
    elseif node.learn then
        return node.missing == 0 and L["Learned"] or L["Learn: %s"]:format(recipeSource(node))
    elseif node.missing == 0 then
        return node.depth == 0 and L["Done"] or L["In your bags"]
    elseif node.crafts then
        return L["Craft %dx: %s"]:format(node.crafts, Crafting.Name(node.recipeID))
    end

    return sourceText(node, true)
end

-- The short source on the line of an item that is still missing, next to the
-- icon of its kind; nothing for one that is done, whose tick shows it.
local function asideOf(node)
    if node.name then
        return L["Never seen"]
    elseif node.missing == 0 then
        return nil
    elseif node.learn then
        return recipeSource(node)
    elseif node.crafts then
        return node.crafts .. "x"
    elseif node.source then
        return sourceText(node, false)
    end

    return L["Unknown source"]
end

-- Whether nothing on the list tells how to obtain the item.
local function blocked(node)
    return node.name ~= nil or not (node.crafts or node.learn or node.source or node.quest or node.group)
end

-- Done amounts stay green, also on the grey rows of a hidden errand; red marks
-- only what blocks an errand.
local function valueColor(node, dimmed)
    if node.missing == 0 then
        return Theme.colors.positive
    elseif dimmed then
        return Theme.colors.dimmed
    end

    return blocked(node) and BLOCKED_COLOR or Theme.colors.text
end

-- What tells a node from its siblings in the keys of the rows.
local function nodeKey(node)
    if node.quest then
        return "quest:" .. node.quest
    elseif node.group then
        return "group:" .. node.group
    elseif node.learn then
        return "learn:" .. node.recipeID
    elseif node.name then
        return "name:" .. node.name
    end

    return tostring(node.itemID)
end

-- How an errand that is still open is obtained, as a key of the filters.
local function kindOf(node)
    if node.learn then
        return "learn"
    elseif node.name then
        return "unseen"
    elseif node.crafts then
        return "craft"
    end

    return node.source or "unknown"
end

-- The head of a quest or group: a taller card, the title in gold and a short bar of the errands done.
local function setHead(row, node)
    row.height = HEAD_HEIGHT
    row.icon = nil
    row.card = node.quest and Constants.pins.quest.color or Constants.pins.note.color
    row.color = node.missing == 0 and Theme.colors.muted or Theme.colors.accent
    row.bar = node.need > 0 and node.have / node.need or 0
    row.barWidth = HEAD_BAR_WIDTH
    row.barColor = node.missing == 0 and Theme.colors.positive or Theme.colors.accent
end

-- Rows of a node and, unless it is folded in, of its reagents, or of
-- `children` for a quest or group: those the filter shows in the section.
-- `foldKeys` collects the keys of all nodes that fold, also of folded-in ones,
-- so that folding all out reaches them; `rows` is nil below a folded-in node.
-- `dimmed` greys the rows of hidden errands, down to their reagents.
local function addRows(rows, foldKeys, node, key, dimmed, children)
    children = children or node.children
    local foldable = children ~= nil
    if foldable then
        foldKeys[#foldKeys + 1] = key
    end
    local collapsed = foldable and folded()[key] == true

    if rows then
        -- A quest opens the quest, a recipe to learn the recipe, an item never
        -- seen nothing, any other node its item.
        local row
        if node.quest then
            row = LinkRows.Quest(node.quest)
            row.questErrands = node.quest
            row.questSummary = node.quest
        elseif node.group then
            row = { text = node.title, errandGroup = node.group }
        elseif node.learn then
            row = LinkRows.Recipe(node.recipeID)
        elseif node.name then
            row = { text = node.name }
        else
            row = LinkRows.Item(node.itemID)
        end
        row.key = key
        row.errand = node.errand
        -- The menu of a quest or group hides or shows the errands of its section.
        row.groupErrands = node.errands and (dimmed and node.hiddenErrands or node.errands)
        row.foldKey = foldable and key or nil
        row.fold = not foldable and "none" or collapsed and "collapsed" or "expanded"
        row.indent = node.depth * INDENT
        row.value = ("%d/%d"):format(node.have, node.need)
        -- The quality colour and the greying of unknown items stay in the item
        -- tab; here done rows are muted.
        row.color, row.unknown = node.missing == 0 and Theme.colors.muted or nil, nil
        if node.quest or node.group then
            setHead(row, node)
            -- A folded quest or group tells how many errands it keeps below.
            row.aside = collapsed and L["%d folded in"]:format(#children) or nil
        else
            row.icon = node.missing == 0 and DONE_ICON or KIND_ICONS[kindOf(node)]
            row.iconAtlas, row.portrait, row.iconPlain = nil, nil, true
            row.aside = asideOf(node)
            row.card = node.missing == 0 and Theme.colors.positive or KIND_COLORS[kindOf(node)]
            row.share = node.need > 0 and node.have / node.need or 0
            row.note, row.noteColor = noteOf(node), Theme.colors.muted
        end
        -- A hidden errand shown because it can be obtained in this zone is marked.
        if node.nearby then
            row.aside = row.aside and L["Obtainable here"] .. "  ·  " .. row.aside or L["Obtainable here"]
        end
        row.dimmed = dimmed
        row.card = dimmed and Theme.colors.dimmed or row.card
        row.valueColor = valueColor(node, dimmed)
        rows[#rows + 1] = row
    end

    local childRows = not collapsed and rows or nil
    for _, child in ipairs(children or {}) do
        addRows(childRows, foldKeys, child, key .. ">" .. nodeKey(child), dimmed)
    end
end

-- A hidden errand also shows in `zone`, the zone the player is in while the
-- option asks for it, when something it still needs can be obtained there.
local function errandShown(node, filters, zone)
    -- Whether it can be obtained here is also asked when the filter shows
    -- hidden errands, so such an errand is marked and not greyed there. A done
    -- errand shows with the done ones, hidden or not.
    if node.errand.h then
        node.nearby = zone and Errands.ObtainableIn(node, zone) or false
        local done = node.missing == 0 and filters.done
        if not (node.nearby or done or filters.hidden) then
            return false
        end
    end
    if node.missing == 0 then
        return filters.done
    end

    return filters[kindOf(node)] == true
end

-- Quests follow the tracking of the quest log when the option asks for it.
local function originShown(root, filters)
    if root.quest then
        return filters.quest
            and (not ns.db.options.errandsFollowTracker or C_QuestLog.GetQuestWatchType(root.quest) ~= nil)
    end

    return filters[root.group and "group" or "loose"]
end

-- Whether the character crafts the errand, or learns the recipe to craft it,
-- also once it is done and its node no longer tells.
local function isCrafted(node)
    if node.learn or node.recipeID or node.errand.r then
        return true
    end

    return node.itemID ~= nil and Crafting.KnownRecipeFor(node.itemID) ~= nil
end

-- Quests show in the window only when the character crafts something for them,
-- as the objective tracker shows the others, unless the option asks for all
-- quests. A quest that shows lists every errand it needs.
local function listed(root)
    if not root.quest or ns.db.options.errandsAllQuests then
        return true
    end
    for _, child in ipairs(root.children) do
        if isCrafted(child) then
            return true
        end
    end

    return false
end

-- Whether an errand the filter shows belongs to the hidden ones: hidden, and
-- not shown because it can be obtained in this zone.
local function isDimmed(node)
    return node.errand.h and not node.nearby
end

-- Puts a root, or the errands of a quest or group, into the sections they show
-- in; returns how many errands the filter hides.
local function sortRoot(sections, root, filters, zone)
    local origin = originShown(root, filters)
    local list = root.quest and sections.quests or sections.own
    if not (root.quest or root.group) then
        if not (origin and errandShown(root, filters, zone)) then
            return 1
        end
        local section = isDimmed(root) and sections.hidden or list
        section[#section + 1] = root
        return 0
    end

    local hidden = 0
    root.errands, root.shown, root.hidden, root.hiddenErrands = {}, {}, {}, {}
    for _, child in ipairs(root.children) do
        root.errands[#root.errands + 1] = child.errand
        if not (origin and errandShown(child, filters, zone)) then
            hidden = hidden + 1
        elseif isDimmed(child) then
            root.hidden[#root.hidden + 1] = child
            root.hiddenErrands[#root.hiddenErrands + 1] = child.errand
        else
            root.shown[#root.shown + 1] = child
        end
    end
    if #root.shown > 0 then
        list[#list + 1] = root
    end
    if #root.hidden > 0 then
        sections.hidden[#sections.hidden + 1] = root
    end

    return hidden
end

-- The roots the filter shows by section, and the number of errands it hides;
-- errands of quests the window does not list count neither.
-- Quests and groups keep their shown errands in `shown` and the hidden ones in
-- `hidden`, so that one can head rows in both sections.
---@return table<string, table[]> sections
---@return integer hidden
local function filterRoots(roots, filters, zone)
    local sections, hidden = { quests = {}, own = {}, hidden = {} }, 0
    for _, root in ipairs(roots) do
        if listed(root) then
            hidden = hidden + sortRoot(sections, root, filters, zone)
        end
    end

    return sections, hidden
end

-- The sections of the window in their order: the key of their header, the
-- list of filterRoots and whether its rows are greyed.
local SECTIONS = {
    { key = QUEST_SECTION, title = "Quests", list = "quests" },
    { key = OWN_SECTION, title = "Own errands", list = "own" },
    { key = HIDDEN_SECTION, title = "Hidden", list = "hidden", dimmed = true },
}

-- The errands of a quest or group in a section, or nil for an errand of no group.
local function childrenIn(root, dimmed)
    if root.quest or root.group then
        return dimmed and root.hidden or root.shown
    end
end

local function rootKeyOf(root, dimmed)
    return (dimmed and HIDDEN_PREFIX or SHOWN_PREFIX) .. nodeKey(root)
end

local function filterChecked(key)
    return settings().filters[key] == true
end

-- The zone where hidden errands show while the option asks for it, or nil.
local function nearbyZone()
    local mapID = ns.db.options.errandsShowNearby and ns.Compat.CurrentMapID()
    return mapID and ns.Compat.MapName(mapID) or nil
end

-- Row keys of the errands the filter shows, each with the keys of what folds
-- above it: its section and its quest or group.
local function shownErrands()
    local sections = filterRoots(Errands.Tree(), settings().filters, nearbyZone())
    local shown = {}
    for _, section in ipairs(SECTIONS) do
        for _, root in ipairs(sections[section.list]) do
            local rootKey = rootKeyOf(root, section.dimmed)
            local children = childrenIn(root, section.dimmed)
            if children then
                for _, child in ipairs(children) do
                    shown[rootKey .. ">" .. nodeKey(child)] = { section.key, rootKey }
                end
            else
                shown[rootKey] = { section.key }
            end
        end
    end

    return shown
end

-- Changes the filters with `change` and unfolds the sections, quests and
-- groups under which errands come to show, so a filter never seems to do
-- nothing behind a folded quest.
local function changeFilters(change)
    local before = shownErrands()
    change(settings().filters)
    local state = folded()
    for key, above in pairs(shownErrands()) do
        if not before[key] then
            for _, foldKey in ipairs(above) do
                state[foldKey] = nil
            end
        end
    end
    ErrandsWindow.Refresh()
end

local function toggleFilter(key)
    changeFilters(function(filters)
        filters[key] = not filters[key]
    end)
end

local function resetFilters()
    changeFilters(function(filters)
        for _, section in ipairs(FILTER_SECTIONS) do
            for _, item in ipairs(section.items) do
                filters[item[1]] = item[1] ~= "hidden"
            end
        end
    end)
end

-- Every filter on, also the one for hidden errands.
local ALL_FILTERS = {}
for _, section in ipairs(FILTER_SECTIONS) do
    for _, item in ipairs(section.items) do
        ALL_FILTERS[item[1]] = true
    end
end

local function showEveryErrand()
    changeFilters(function(filters)
        for key in pairs(ALL_FILTERS) do
            filters[key] = true
        end
    end)
end

local function showEveryQuest()
    ns.db.options.errandsAllQuests = true
    ErrandsWindow.Refresh()
end

-- Why the list is empty although there are errands, with the text and the
-- action of the button that helps, if one does.
local function emptyReason(roots, hidden)
    if hidden == 0 then
        return L["The errands belong to quests without crafting, which are not listed."],
            L["Show all quests"],
            showEveryQuest
    end

    local sections = filterRoots(roots, ALL_FILTERS, nearbyZone())
    if #sections.quests + #sections.own + #sections.hidden > 0 then
        return L["The filter hides every errand."], L["Show all errands"], showEveryErrand
    end
    return L["Only quests tracked in the quest log show their errands."]
end

local function buildFilterMenu(_, rootDescription)
    for _, section in ipairs(FILTER_SECTIONS) do
        rootDescription:CreateTitle(L[section.title])
        for _, item in ipairs(section.items) do
            rootDescription:CreateCheckbox(L[item[2]], filterChecked, toggleFilter, item[1])
        end
    end
    rootDescription:CreateDivider()
    rootDescription:CreateButton(L["Reset filters"], resetFilters)
end

-- Folds below errands that left the list are forgotten. A row key starts with
-- the key of its errand, quest or group up to the first ">".
local function forgetRemovedFolds(roots)
    local present = {}
    for _, section in ipairs(SECTIONS) do
        present[section.key] = true
    end
    for _, root in ipairs(roots) do
        present[rootKeyOf(root, false)] = true
        present[rootKeyOf(root, true)] = true
        present[TRACKED_PREFIX .. nodeKey(root)] = true
    end
    local state = folded()
    for key in pairs(state) do
        if not present[key:match("^[^>]+")] then
            state[key] = nil
        end
    end
end

-- A section header with the number of its entries and, unless it is folded
-- in, the rows of its roots. The fold keys of a folded-in section are still
-- collected for folding all.
---@param roots table[]
local function addSection(rows, section, roots)
    if #roots == 0 then
        return
    end

    local collapsed = folded()[section.key] == true
    rows[#rows + 1] = {
        key = section.key,
        header = true,
        sectionKey = section.key,
        text = L[section.title],
        value = tostring(#roots),
        collapsed = collapsed,
    }
    for _, root in ipairs(roots) do
        addRows(
            not collapsed and rows or nil,
            window.foldKeys,
            root,
            rootKeyOf(root, section.dimmed),
            section.dimmed == true,
            childrenIn(root, section.dimmed)
        )
    end
end

-- Folds every item with reagents in, or all of them out.
local function foldAll(collapsed)
    local state = folded()
    for _, key in ipairs(window.foldKeys) do
        state[key] = collapsed or nil
    end
    ErrandsWindow.Refresh()
end

local function showButtonTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    GameTooltip:SetText(button.tooltip)
    GameTooltip:Show()
end

local function hideTooltip()
    GameTooltip:Hide()
end

-- A button with the atlas of the quest tracker and its pressed state.
local function setButtonAtlas(button, atlas)
    button:SetNormalAtlas(atlas)
    button:SetPushedAtlas(atlas .. "-pressed")
    button:SetHighlightAtlas(atlas, "ADD")
end

local function createButton(parent, size, atlas, tooltip, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    setButtonAtlas(button, atlas)
    button.tooltip = tooltip
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", showButtonTooltip)
    button:SetScript("OnLeave", hideTooltip)
    return button
end

-- Minimizes the window to its title, or gives it back its size; while errands
-- are tracked, gives way to the tracker instead.
local function toggleMinimized()
    local position = settings()
    if window.hasTracked then
        position.showAll = false
    else
        position.minimized = not position.minimized
    end
    ErrandsWindow.Refresh()
end

local function showAll()
    settings().showAll = true
    ErrandsWindow.Refresh()
end

-- The number of errands that are not done yet.
local function openText(roots)
    local open = 0
    for _, root in ipairs(roots) do
        if not (root.quest or root.group) then
            open = open + (root.missing > 0 and 1 or 0)
        else
            for _, child in ipairs(root.children) do
                open = open + (child.missing > 0 and 1 or 0)
            end
        end
    end

    return L["%d open"]:format(open)
end

local function totalsText(totals)
    if totals.cost == 0 and totals.unpriced == 0 then
        return L["Nothing left to obtain"]
    end

    local text = L["At merchants: %s"]:format(Vendor.FormatPrice(totals.cost))
    if totals.unpriced > 0 then
        text = text .. "  ·  " .. L["%d without a merchant price"]:format(totals.unpriced)
    end

    return text
end

local function closeWindow()
    if settings().shown then
        ErrandsWindow.ToggleShown()
    end
end

-- Removes an errand, a quest with all of its errands or an own group with
-- its errands, after asking unless that is turned off.
local function removeErrand(entry)
    local errand, questID, groupID = entry.errand, entry.questErrands, entry.errandGroup
    local function remove()
        if questID then
            Errands.RemoveQuest(questID)
        elseif groupID then
            Errands.RemoveGroup(groupID)
        else
            Errands.Remove(errand)
        end
    end
    if not ns.db.options.confirmErrandRemove then
        remove()
        return
    end

    ns.Widgets.Confirm(L["Remove %s from your errands?"]:format(entry.text), remove)
end

-- Whether every one of the errands has `flag` set: h hidden, w tracked.
local function allFlagged(errands, flag)
    for _, errand in ipairs(errands) do
        if not errand[flag] then
            return false
        end
    end

    return true
end

-- Tracking errands brings up the tracker in place of the whole list.
local function setTracked(errands, tracked)
    if tracked then
        settings().showAll = false
    end
    Errands.SetTracked(errands, tracked)
end

-- The groups by name, for the menu that moves an errand.
local function sortedGroups()
    local list = {}
    for groupID, name in pairs(Errands.Groups()) do
        list[#list + 1] = { id = groupID, name = name }
    end
    table.sort(list, function(left, right)
        return left.name < right.name
    end)
    return list
end

local function addGroupMenu(rootDescription, errand)
    local move = rootDescription:CreateButton(L["Move to group"])
    local function isIn(groupID)
        return (errand.g or NO_GROUP) == groupID
    end
    local function moveTo(groupID)
        Errands.MoveToGroup(errand, groupID ~= NO_GROUP and groupID or nil)
    end
    for _, group in ipairs(sortedGroups()) do
        move:CreateRadio(group.name, isIn, moveTo, group.id)
    end
    move:CreateRadio(L["No group"], isIn, moveTo, NO_GROUP)
    move:CreateDivider()
    move:CreateButton(L["New group..."], function()
        ns.Widgets.Prompt(L["Name of the new group:"], "", function(name)
            Errands.MoveToNewGroup(errand, name)
        end)
    end)
end

-- The menu of a right-click on an errand, a quest or an own group: track it or
-- stop, hide or show it, move an errand of no quest into a group, rename or dissolve a group, and
-- remove it.
local function openMenu(entry, row)
    local errand, groupID = entry.errand, entry.errandGroup
    local errands = entry.groupErrands or (errand and { errand })
    if not errands then
        return
    end

    MenuUtil.CreateContextMenu(row, function(_, rootDescription)
        rootDescription:CreateTitle(entry.text)
        local tracked = allFlagged(errands, "w")
        rootDescription:CreateButton(tracked and L["Untrack"] or L["Track"], function()
            setTracked(errands, not tracked)
        end)
        local hidden = allFlagged(errands, "h")
        rootDescription:CreateButton(hidden and L["Show"] or L["Hide"], function()
            Errands.SetHidden(errands, not hidden)
        end)
        if groupID then
            rootDescription:CreateButton(L["Rename group..."], function()
                ns.Widgets.Prompt(L["New name of the group:"], entry.text, function(name)
                    Errands.RenameGroup(groupID, name)
                end)
            end)
            rootDescription:CreateButton(L["Dissolve group"], function()
                Errands.Ungroup(groupID)
            end)
        elseif errand and not errand.q then
            addGroupMenu(rootDescription, errand)
        end
        rootDescription:CreateDivider()
        rootDescription:CreateButton(L["Remove"], function()
            removeErrand(entry)
        end)
    end)
end

-- A click folds an item with something below it; with Ctrl it opens the item,
-- creature, recipe or quest in the Fieldbook like any other row.
local function selectRow(entry)
    if entry.sectionKey then
        local state = folded()
        state[entry.sectionKey] = not state[entry.sectionKey] or nil
        ErrandsWindow.Refresh()
    elseif entry.target and IsControlKeyDown() then
        ns.UI.Book:Select(entry.moduleID, entry.target)
    elseif entry.foldKey then
        local state = folded()
        state[entry.foldKey] = not state[entry.foldKey] or nil
        ErrandsWindow.Refresh()
    elseif entry.target then
        ns.UI.Book:Select(entry.moduleID, entry.target)
    end
end

local function build()
    window = ns.Widgets.CreateFloatingWindow(WIDTH, settings, closeWindow, ErrandsWindow.Refresh)

    window.title = window:CreateHeader(Constants.icons.item, L["Errands"])
    -- Like the quest tracker: the big button minimizes the whole window.
    window.minimize =
        createButton(window, MINIMIZE_BUTTON_SIZE, "ui-questtrackerbutton-collapse-all", L["Minimize"], toggleMinimized)
    window.minimize:SetPoint("TOPRIGHT", -PADDING + 4, -PADDING + 4)
    -- The gear of the quest log, with the same kind of menu.
    window.filter = CreateFrame("DropdownButton", nil, window, "UIPanelIconDropdownButtonTemplate")
    window.filter:SetPoint("RIGHT", window.minimize, "LEFT", -4, 0)
    window.filter:SetupMenu(buildFilterMenu)

    window.open = Theme.CreateMutedText(window, "", "details")
    window.open:SetPoint("LEFT", window.title, "RIGHT", 8, 0)
    window.open:SetPoint("RIGHT", window.filter, "LEFT", -4, 0)
    window.open:SetJustifyH("LEFT")
    window.open:SetWordWrap(false)
    window.foldKeys = {}

    window.status = Theme.CreateMutedText(window, "", "details")
    window.status:SetPoint("TOPLEFT", PADDING, -(window.headerHeight + 6))
    -- The status ends where the two buttons that fold all begin; they end where
    -- the rows of the list end.
    window.status:SetPoint("RIGHT", window, "RIGHT", -(ROWS_RIGHT_INSET + 2 * (FOLD_BUTTON_SIZE + FOLD_BUTTON_GAP)), 0)
    window.status:SetJustifyH("LEFT")
    window.status:SetWordWrap(false)

    -- The small buttons of the tracker's sections fold all items, at the right
    -- end of the line of the status.
    window.collapseAll = createButton(
        window,
        FOLD_BUTTON_SIZE,
        "ui-questtrackerbutton-secondary-collapse",
        L["Collapse all"],
        function()
            foldAll(true)
        end
    )
    window.collapseAll:SetPoint("LEFT", window.status, "RIGHT", FOLD_BUTTON_GAP, 0)
    window.expandAll = createButton(
        window,
        FOLD_BUTTON_SIZE,
        "ui-questtrackerbutton-secondary-expand",
        L["Expand all"],
        function()
            foldAll(false)
        end
    )
    window.expandAll:SetPoint("LEFT", window.collapseAll, "RIGHT", FOLD_BUTTON_GAP, 0)
    window.foldButtons = { window.collapseAll, window.expandAll }

    window.list = ns.Widgets.CreateScrollList(window, {
        rowHeight = ROW_HEIGHT,
        iconSize = ICON_SIZE,
        foldSigns = true,
        hideScrollBar = true,
        onSelect = selectRow,
        onRightClick = openMenu,
    })
    window.list.scroll:SetPoint("TOPLEFT", window.status, "BOTTOMLEFT", -4, -6)
    window.list.scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -SCROLL_RIGHT_INSET, FOOTER_HEIGHT + 4)

    -- An empty list says why, with a button that shows the errands again.
    window.emptyIcon = Theme.CreateCircle(window.list.content, "ARTWORK", 0)
    window.emptyIcon:SetSize(EMPTY_ICON_SIZE, EMPTY_ICON_SIZE)
    window.emptyIcon:SetPoint("TOPLEFT", 6, -8)
    window.emptyIcon:SetTexture(Constants.icons.item)
    window.emptyIcon:SetAlpha(0.7)
    local emptyLabel = window.list.emptyLabel
    emptyLabel:ClearAllPoints()
    emptyLabel:SetPoint("TOPLEFT", EMPTY_ICON_SIZE + 16, -8)
    emptyLabel:SetPoint("TOPRIGHT", 0, -8)
    emptyLabel:SetJustifyH("LEFT")
    emptyLabel:SetWordWrap(true)
    window.emptyButton = CreateFrame("Button", nil, window.list.content, "UIPanelButtonTemplate")
    window.emptyButton:SetSize(170, 20)
    window.emptyButton:SetPoint("TOPLEFT", emptyLabel, "BOTTOMLEFT", 0, -6)

    -- Only an empty list explains the window; the lock and the grip sit right of it.
    window.hint = Theme.CreateMutedText(window, "", "details")
    window.hint:SetPoint("BOTTOMLEFT", PADDING, PADDING - 2)
    window.hint:SetPoint("RIGHT", window.lock, "LEFT", -4, 0)
    window.hint:SetJustifyH("LEFT")
    window.hint:SetWordWrap(false)

    window:MakeResizable(MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
    -- What a minimized window hides below its title.
    window.body = { window.status, window.collapseAll, window.expandAll, window.list.scroll, window.hint }
end

-- The small tracker: a title, the plus that shows the whole list, and the rows
-- of the tracked errands.
local function buildTracker()
    tracker = ns.Widgets.CreateFloatingWindow(TRACKER_WIDTH, trackerSettings, closeWindow, ErrandsWindow.Refresh)
    tracker.showAll =
        createButton(tracker, MINIMIZE_BUTTON_SIZE, "ui-questtrackerbutton-expand-all", L["Show all errands"], showAll)
    tracker.showAll:SetPoint("TOPRIGHT", -PADDING + 4, -PADDING + 4)

    tracker.title = tracker:CreateHeader(Constants.icons.item, L["Tracked errands"])
    tracker.title:SetPoint("RIGHT", tracker.showAll, "LEFT", -4, 0)

    tracker.list = ns.Widgets.CreateScrollList(tracker, {
        rowHeight = ROW_HEIGHT,
        iconSize = ICON_SIZE,
        foldSigns = true,
        noScrollBar = true,
        onSelect = selectRow,
        onRightClick = openMenu,
    })
    tracker.list.scroll:SetPoint("TOPLEFT", PADDING - 4, -(tracker.headerHeight + 5))
    tracker.list.scroll:SetPoint("BOTTOMRIGHT", tracker, "BOTTOMRIGHT", -PADDING, FOOTER_HEIGHT + 4)
end

-- The height follows the rows: up to AUTO_MAX_HEIGHT, or once the user sized
-- the window up to that size, unless autoGrow is off and the size stays.
local function fitHeight()
    local position = settings()
    if position.sized and not position.autoGrow then
        window:SetContentHeight(nil)
        return
    end

    local top = window.headerHeight + 6 + window.status:GetStringHeight() + 6
    local rowsHeight = #window.list.data > 0 and window.list.totalHeight or EMPTY_HEIGHT
    local wanted = math.ceil(top + rowsHeight + FOOTER_HEIGHT + 4)
    local limit = position.sized and position.height or AUTO_MAX_HEIGHT
    window:SetContentHeight(math.max(MIN_HEIGHT, math.min(limit, wanted)))
end

-- Shows the title only, or everything; the button turns into a plus meanwhile.
-- While errands are tracked it goes back to the tracker instead.
local function applyMinimized(minimized, hasTracked)
    for _, region in ipairs(window.body) do
        region:SetShown(not minimized)
    end
    setButtonAtlas(
        window.minimize,
        minimized and "ui-questtrackerbutton-expand-all" or "ui-questtrackerbutton-collapse-all"
    )
    window.headerLine:SetShown(not minimized)
    window.hasTracked = hasTracked
    window.minimize.tooltip = hasTracked and L["Show tracked errands only"]
        or minimized and L["Restore"]
        or L["Minimize"]
    window:SetMinimized(minimized and MINIMIZED_HEIGHT or nil)
end

-- The roots with tracked errands: tracked errands of no group, and quests and
-- groups with their tracked errands in `tracked`, which the menu of their row
-- tracks and hides as well.
local function trackedRoots(roots)
    local list = {}
    for _, root in ipairs(roots) do
        if root.quest or root.group then
            local children, errands = {}, {}
            for _, child in ipairs(root.children) do
                if child.errand.w then
                    children[#children + 1] = child
                    errands[#errands + 1] = child.errand
                end
            end
            if #children > 0 then
                root.tracked, root.errands = children, errands
                list[#list + 1] = root
            end
        elseif root.errand.w then
            list[#list + 1] = root
        end
    end

    return list
end

-- Shows the tracked errands in the tracker, as high as all of its rows.
local function refreshTracker(roots)
    if not tracker then
        buildTracker()
    end
    if tracker:HiddenInCombat() then
        tracker:Hide()
        return
    end

    local rows = {}
    wipe(trackerFoldKeys)
    for _, root in ipairs(roots) do
        addRows(rows, trackerFoldKeys, root, TRACKED_PREFIX .. nodeKey(root), false, root.tracked)
    end
    tracker.list:SetData(rows)
    local top = tracker.headerHeight + 5
    local wanted = math.ceil(top + math.max(tracker.list.totalHeight, ROW_HEIGHT) + FOOTER_HEIGHT + 4)
    tracker:SetContentHeight(wanted)
    tracker:Show()
    tracker:ApplyClickThrough()
end

local function refreshList(roots, totals, hasTracked)
    if not window then
        build()
    end
    if window:HiddenInCombat() then
        window:Hide()
        return
    end

    local minimized = not hasTracked and settings().minimized == true
    applyMinimized(minimized, hasTracked)
    window.open:SetText(#roots > 0 and openText(roots) or "")
    if minimized then
        window:Show()
        window:ApplyClickThrough()
        return
    end

    local sections, hidden = filterRoots(roots, settings().filters, nearbyZone())
    local rows = {}
    wipe(window.foldKeys)
    for _, section in ipairs(SECTIONS) do
        addSection(rows, section, sections[section.list])
    end

    local foldable = #window.foldKeys > 0
    for _, button in ipairs(window.foldButtons) do
        button:SetEnabled(foldable)
        button:SetAlpha(foldable and 1 or 0.4)
    end
    local status = totalsText(totals)
    if hidden > 0 then
        status = status .. "  ·  " .. L["%d hidden"]:format(hidden)
    end
    window.status:SetText(status)
    window.hint:SetShown(#roots == 0)
    window.hint:SetText(settings().locked and L["Right-click to close."] or L["Drag to move. Right-click to close."])
    local empty, label, action = "", nil, nil
    if #roots == 0 then
        empty = L["Add items from the items, recipes or professions tab."]
    elseif #rows == 0 then
        empty, label, action = emptyReason(roots, hidden)
    end
    window.list:SetEmptyText(empty)
    window.emptyIcon:SetShown(#rows == 0)
    window.emptyButton:SetShown(action ~= nil)
    window.emptyButton:SetText(label or "")
    window.emptyButton:SetScript("OnClick", action)
    window.list:SetData(rows)
    fitHeight()
    window:Show()
    -- Rows created during combat let clicks through as well.
    window:ApplyClickThrough()
end

-- Shows the tracker while errands are tracked, unless the whole list was
-- asked for, and the list otherwise.
function ErrandsWindow.Refresh()
    if not ns.db or not ns.characterDB then
        return
    end

    if not settings().shown then
        if window then
            window:Hide()
        end
        if tracker then
            tracker:Hide()
        end
        return
    end

    local roots, totals = Errands.Tree()
    forgetRemovedFolds(roots)
    local tracked = trackedRoots(roots)
    if #tracked > 0 and not settings().showAll then
        if window then
            window:Hide()
        end
        refreshTracker(tracked)
        return
    end

    if tracker then
        tracker:Hide()
    end
    refreshList(roots, totals, #tracked > 0)
end

-- Lets the content choose the height again, as before the user sized it.
function ErrandsWindow.ResetSize()
    settings().sized = false
    ErrandsWindow.Refresh()
end

-- Opens the window, or closes it again.
function ErrandsWindow.ToggleShown()
    local position = settings()
    position.shown = not position.shown
    ErrandsWindow.Refresh()
end

-- Adds items, made by `recipeID` if given, and opens the window.
function ErrandsWindow.Add(itemID, items, recipeID)
    settings().shown = true
    Errands.Add(itemID, items, recipeID)
end

-- Adds what the quest needs and opens the window. A quest already on the list
-- is only added again after asking, as its amounts add up.
function ErrandsWindow.AddQuest(questID)
    local function add()
        settings().shown = true
        Errands.AddQuest(questID)
    end
    if not Errands.HasQuest(questID) then
        add()
        return
    end

    local title = ns.Services.Quests.Title(questID)
    ns.Widgets.Confirm(L["%s is already on your errands. Add its needs once more?"]:format(title), add)
end

-- Brings back a window that was open before the reload.
ns.On("PLAYER_LOGIN", ErrandsWindow, ErrandsWindow.Refresh)
ns.OnDataChanged(ErrandsWindow, ErrandsWindow.Refresh)
ns.On("BAG_UPDATE_DELAYED", ErrandsWindow, function()
    if ns.db and settings().shown then
        ns.Debounce("errand-bags", 0.3, ErrandsWindow.Refresh)
    end
end)
Theme.OnFontsChanged(ErrandsWindow.Refresh)
-- Hidden errands that can be obtained in the new zone show there.
for _, event in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }) do
    ns.On(event, ErrandsWindow, function()
        if ns.db and ns.db.options.errandsShowNearby and settings().shown then
            ns.Debounce("errand-zone", 0.5, ErrandsWindow.Refresh)
        end
    end)
end
ns.On("QUEST_WATCH_LIST_CHANGED", ErrandsWindow, function()
    if ns.db and ns.db.options.errandsFollowTracker then
        ErrandsWindow.Refresh()
    end
end)
