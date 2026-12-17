local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Crafting = ns.Services.Crafting
local Items = ns.Services.Items
local Errands = ns.Services.Errands
local Vendor = ns.Services.Vendor
local LinkRows = ns.Widgets.LinkRows

-- A small movable window like the abilities of the target: what the character
-- wants to have, and below each errand the tree of reagents with what is in the
-- bags, what has to be crafted and where the rest comes from; below an item
-- that drops, the creatures it drops from. A click on an item with reagents or
-- creatures folds them in or out, Ctrl-click opens it; the buttons at the top
-- fold all. The
-- gear at the top filters what is shown, like the quest log; a right-click on
-- an errand, a quest or an own group opens a menu to hide, group or remove it.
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
local ROW_HEIGHT = 30
local INDENT = 14
local MISSING_COLOR = { 1, 0.35, 0.3 }
local FOLD_BUTTON_SIZE = 16
local MINIMIZE_BUTTON_SIZE = 18
-- Height of the window minimized to its title.
local MINIMIZED_HEIGHT = 32
local UNSEEN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local GROUP_ICON = "Interface\\Icons\\INV_Misc_Note_01"
-- The sections of the window, like those of the quest tracker: the errands of
-- quests, and the player's own ones with their groups.
local QUEST_SECTION, OWN_SECTION = "section:quests", "section:own"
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
-- Creatures shown below an item that drops; the item's own page lists all.
local MAX_DROPPERS = 5

local window
-- Row keys of the items the character folded in, kept across reloads; new
-- items start folded out.
local function folded()
    return ns.characterDB.meta.errandsFolded
end

local function settings()
    return ns.db.errands
end

-- Where an item that is not crafted comes from, with the price of what is missing.
local function sourceText(node)
    if node.source == "buy" then
        local merchant = LinkRows.Creature(node.from.creatureID).text
        local price = node.from.price
        if not price or price == 0 then
            return L["Buy: %s"]:format(merchant)
        end
        return L["Buy: %s · %s"]:format(merchant, Vendor.FormatPrice(price * node.missing))
    elseif node.source == "gather" then
        local place = ns.Services.Gathering.Get(node.from.key)
        return L["Gather: %s"]:format(place and ns.Services.Gathering.Title(place) or L["Unknown place"])
    elseif node.source == "loot" then
        local creatures = node.from
        local first = LinkRows.Creature(creatures[1]).text
        if #creatures == 1 then
            return L["Loot: %s"]:format(first)
        end
        return L["Loot: %s (+%d)"]:format(first, #creatures - 1)
    end

    return L["Unknown source"]
end

local function subtitleOf(node)
    if node.quest then
        return L["Quest: %d of %d errands done"]:format(node.have, node.need)
    elseif node.group then
        return L["%d of %d errands done"]:format(node.have, node.need)
    elseif node.name then
        return L["Never seen"]
    elseif node.learn then
        if node.missing == 0 then
            return L["Learned"]
        end
        local recipe = ns.recipesDB.recipes[node.recipeID]
        return L["Learn: %s"]:format(recipe and ns.Services.Recipes.SourceText(recipe) or L["Unknown source"])
    elseif node.missing == 0 then
        return node.depth == 0 and L["Done"] or L["In your bags"]
    elseif node.crafts then
        return L["Craft %dx: %s"]:format(node.crafts, Crafting.Name(node.recipeID))
    end

    return sourceText(node)
end

-- Done amounts stay green, also on the grey rows of a hidden errand.
local function valueColor(node, dimmed)
    if node.missing == 0 then
        return Theme.colors.positive
    elseif dimmed then
        return Theme.colors.dimmed
    end

    return node.crafts and Theme.colors.accent or MISSING_COLOR
end

-- The creatures an item drops from, best chance first; a click opens one in the
-- bestiary. More than MAX_DROPPERS end in a row that opens the item.
local function addDropperRows(rows, node, key, dimmed)
    local indent = (node.depth + 1) * INDENT
    local droppers = LinkRows.Drops(node.itemID)
    for index = 1, math.min(#droppers, MAX_DROPPERS) do
        local row = droppers[index]
        row.key = key .. ">" .. row.key
        row.indent = indent
        row.fold = "none"
        row.dimmed = dimmed
        if dimmed then
            row.valueColor = Theme.colors.dimmed
        end
        rows[#rows + 1] = row
    end

    local more = #droppers - MAX_DROPPERS
    if more > 0 then
        rows[#rows + 1] = {
            key = key .. ">drops",
            moduleID = "compendium",
            target = Items.Get(node.itemID) and node.itemID or nil,
            text = L["%d more |4creature:creatures;"]:format(more),
            indent = indent,
            fold = "none",
            unknown = true,
            dimmed = dimmed,
        }
    end
end

-- Rows of a node and, unless it is folded in, of its reagents or the creatures
-- it drops from. `foldKeys` collects the keys of all nodes that fold, also of
-- folded-in ones, so that folding all out reaches them; `rows` is nil below a
-- folded-in node. `dimmed` greys the rows of a hidden errand that the filter
-- shows, down to its reagents and creatures.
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

-- Whether every errand a quest or group shows is hidden and greyed.
local function allDimmed(children)
    for _, child in ipairs(children) do
        if not child.errand.h or child.nearby then
            return false
        end
    end

    return true
end

local function addRows(rows, foldKeys, node, key, dimmed)
    -- Quests and groups list only the errands the filter shows.
    local children = node.shown or node.children
    local drops = node.source == "loot"
    local foldable = children ~= nil or drops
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
            row = { text = node.title, icon = GROUP_ICON, errandGroup = node.group }
        elseif node.learn then
            row = LinkRows.Recipe(node.recipeID)
        elseif node.name then
            row = { text = node.name, icon = UNSEEN_ICON }
        else
            row = LinkRows.Item(node.itemID)
        end
        row.key = key
        row.errand = node.errand
        row.groupErrands = node.errands
        row.foldKey = foldable and key or nil
        row.fold = not foldable and "none" or collapsed and "collapsed" or "expanded"
        row.subtitle = subtitleOf(node)
        row.indent = node.depth * INDENT
        row.value = ("%d/%d"):format(node.have, node.need)
        -- The quality colour and the greying of unknown items stay in the item
        -- tab; here grey marks a hidden errand that the filter shows. One shown
        -- because it can be obtained in this zone keeps its colour.
        row.color, row.unknown = nil, nil
        if node.nearby then
            row.subtitle = L["Hidden, obtainable here"] .. "  ·  " .. row.subtitle
        elseif node.errand and node.errand.h or node.shown and allDimmed(node.shown) then
            row.subtitle = L["Hidden"] .. "  ·  " .. row.subtitle
            dimmed = true
        end
        row.dimmed = dimmed
        row.valueColor = valueColor(node, dimmed)
        -- A folded quest or group tells how many errands it keeps below.
        if collapsed and node.shown then
            row.subtitle = row.subtitle .. "  ·  " .. L["%d folded in"]:format(#node.shown)
        end
        rows[#rows + 1] = row
    end

    local childRows = not collapsed and rows or nil
    if drops and childRows then
        addDropperRows(childRows, node, key, dimmed)
    end
    for _, child in ipairs(children or {}) do
        addRows(childRows, foldKeys, child, key .. ">" .. nodeKey(child), dimmed)
    end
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

-- The roots the filter shows, quests and groups with only their shown
-- errands in `shown`, and the number of errands it hides.
local function filterRoots(roots, filters, zone)
    local visible, hidden = {}, 0
    for _, root in ipairs(roots) do
        local origin = originShown(root, filters)
        if root.quest or root.group then
            root.errands, root.shown = {}, {}
            for _, child in ipairs(root.children) do
                root.errands[#root.errands + 1] = child.errand
                if origin and errandShown(child, filters, zone) then
                    root.shown[#root.shown + 1] = child
                else
                    hidden = hidden + 1
                end
            end
            if #root.shown > 0 then
                visible[#visible + 1] = root
            end
        elseif origin and errandShown(root, filters, zone) then
            visible[#visible + 1] = root
        else
            hidden = hidden + 1
        end
    end

    return visible, hidden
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
    local visible = filterRoots(Errands.Tree(), settings().filters, nearbyZone())
    local shown = {}
    for _, root in ipairs(visible) do
        local rootKey = "errand:" .. nodeKey(root)
        local section = root.quest and QUEST_SECTION or OWN_SECTION
        if root.shown then
            for _, child in ipairs(root.shown) do
                shown[rootKey .. ">" .. nodeKey(child)] = { section, rootKey }
            end
        else
            shown[rootKey] = { section }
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
    local present = { [QUEST_SECTION] = true, [OWN_SECTION] = true }
    for _, root in ipairs(roots) do
        present["errand:" .. nodeKey(root)] = true
    end
    local state = folded()
    for key in pairs(state) do
        if not present[key:match("^[^>]+")] then
            state[key] = nil
        end
    end
end

-- A section header with the number of its entries and, unless it is folded
-- in, the rows of the roots of quests (`quests`) or of the player's own. The
-- fold keys of a folded-in section are still collected for folding all.
local function addSection(rows, key, title, roots, quests)
    local count = 0
    for _, root in ipairs(roots) do
        if (root.quest ~= nil) == quests then
            count = count + 1
        end
    end
    if count == 0 then
        return
    end

    local collapsed = folded()[key] == true
    rows[#rows + 1] = {
        key = key,
        header = true,
        sectionKey = key,
        text = title,
        value = tostring(count),
        collapsed = collapsed,
    }
    for _, root in ipairs(roots) do
        if (root.quest ~= nil) == quests then
            addRows(not collapsed and rows or nil, window.foldKeys, root, "errand:" .. nodeKey(root))
        end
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

local function createButton(size, atlas, tooltip, onClick)
    local button = CreateFrame("Button", nil, window)
    button:SetSize(size, size)
    setButtonAtlas(button, atlas)
    button.tooltip = tooltip
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", showButtonTooltip)
    button:SetScript("OnLeave", hideTooltip)
    return button
end

-- Minimizes the window to its title, or gives it back its size.
local function toggleMinimized()
    local position = settings()
    position.minimized = not position.minimized
    ErrandsWindow.Refresh()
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

local function allHidden(errands)
    for _, errand in ipairs(errands) do
        if not errand.h then
            return false
        end
    end

    return true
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

-- The menu of a right-click on an errand, a quest or an own group: hide or show
-- it, move an errand of no quest into a group, rename or dissolve a group, and
-- remove it.
local function openMenu(entry, row)
    local errand, groupID = entry.errand, entry.errandGroup
    local errands = entry.groupErrands or (errand and { errand })
    if not errands then
        return
    end

    MenuUtil.CreateContextMenu(row, function(_, rootDescription)
        rootDescription:CreateTitle(entry.text)
        local hidden = allHidden(errands)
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

local function build()
    window = ns.Widgets.CreateFloatingWindow(WIDTH, settings, closeWindow, ErrandsWindow.Refresh)

    window.title = Theme.CreateText(window, "GameFontNormal", L["Errands"], "details")
    -- Like the quest tracker: the big button minimizes the whole window.
    window.minimize =
        createButton(MINIMIZE_BUTTON_SIZE, "ui-questtrackerbutton-collapse-all", L["Minimize"], toggleMinimized)
    window.minimize:SetPoint("TOPRIGHT", -PADDING + 4, -PADDING + 4)
    -- The gear of the quest log, with the same kind of menu.
    window.filter = CreateFrame("DropdownButton", nil, window, "UIPanelIconDropdownButtonTemplate")
    window.filter:SetPoint("RIGHT", window.minimize, "LEFT", -4, 0)
    window.filter:SetupMenu(buildFilterMenu)

    window.title:SetPoint("TOPLEFT", PADDING, -PADDING)
    window.title:SetPoint("RIGHT", window.filter, "LEFT", -4, 0)
    window.title:SetJustifyH("LEFT")
    window.title:SetWordWrap(false)
    window.foldKeys = {}

    window.status = Theme.CreateMutedText(window, "", "details")
    window.status:SetPoint("TOPLEFT", window.title, "BOTTOMLEFT", 0, -3)
    window.status:SetPoint("RIGHT", window, "RIGHT", -PADDING, 0)
    window.status:SetJustifyH("LEFT")
    window.status:SetWordWrap(false)

    -- The small buttons of the tracker's sections fold all items, in a row of
    -- their own below the status.
    window.collapseAll = createButton(
        FOLD_BUTTON_SIZE,
        "ui-questtrackerbutton-secondary-collapse",
        L["Collapse all"],
        function()
            foldAll(true)
        end
    )
    window.collapseAll:SetPoint("TOPLEFT", window.status, "BOTTOMLEFT", 0, -4)
    window.expandAll = createButton(
        FOLD_BUTTON_SIZE,
        "ui-questtrackerbutton-secondary-expand",
        L["Expand all"],
        function()
            foldAll(false)
        end
    )
    window.expandAll:SetPoint("LEFT", window.collapseAll, "RIGHT", 4, 0)
    window.foldButtons = { window.collapseAll, window.expandAll }

    window.list = ns.Widgets.CreateScrollList(window, {
        rowHeight = ROW_HEIGHT,
        -- A click folds an item with something below it; with Ctrl it opens the
        -- item, creature, recipe or quest in the Fieldbook like any other row.
        onSelect = function(entry)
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
        end,
        onRightClick = openMenu,
    })
    window.list.scroll:SetPoint("TOPLEFT", window.collapseAll, "BOTTOMLEFT", -4, -4)
    window.list.scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -28, FOOTER_HEIGHT + 4)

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

-- The height follows the rows: up to AUTO_MAX_HEIGHT, or once the user sized
-- the window up to that size, unless autoGrow is off and the size stays.
local function fitHeight()
    local position = settings()
    if position.sized and not position.autoGrow then
        window:SetContentHeight(nil)
        return
    end

    local top = PADDING
        + window.title:GetStringHeight()
        + 3
        + window.status:GetStringHeight()
        + 4
        + FOLD_BUTTON_SIZE
        + 4
    local wanted = math.ceil(top + math.max(window.list.totalHeight, ROW_HEIGHT) + FOOTER_HEIGHT + 4)
    local limit = position.sized and position.height or AUTO_MAX_HEIGHT
    window:SetContentHeight(math.max(MIN_HEIGHT, math.min(limit, wanted)))
end

-- Shows the title only, or everything; the button turns into a plus meanwhile.
local function applyMinimized(minimized)
    for _, region in ipairs(window.body) do
        region:SetShown(not minimized)
    end
    setButtonAtlas(
        window.minimize,
        minimized and "ui-questtrackerbutton-expand-all" or "ui-questtrackerbutton-collapse-all"
    )
    window.minimize.tooltip = minimized and L["Restore"] or L["Minimize"]
    window:SetMinimized(minimized and MINIMIZED_HEIGHT or nil)
end

function ErrandsWindow.Refresh()
    if not ns.db or not ns.characterDB then
        return
    end

    if not settings().shown then
        if window then
            window:Hide()
        end
        return
    end

    if not window then
        build()
    end
    if window:HiddenInCombat() then
        window:Hide()
        return
    end

    local minimized = settings().minimized == true
    applyMinimized(minimized)
    if minimized then
        window:Show()
        window:ApplyClickThrough()
        return
    end

    local roots, totals = Errands.Tree()
    forgetRemovedFolds(roots)
    local visible, hidden = filterRoots(roots, settings().filters, nearbyZone())
    local rows = {}
    wipe(window.foldKeys)
    addSection(rows, QUEST_SECTION, L["Quests"], visible, true)
    addSection(rows, OWN_SECTION, L["Own errands"], visible, false)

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
    window.list:SetEmptyText(
        #roots == 0 and L["Add items from the items, recipes or professions tab."]
            or L["The filter hides every errand."]
    )
    window.list:SetData(rows)
    fitHeight()
    window:Show()
    -- Rows created during combat let clicks through as well.
    window:ApplyClickThrough()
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
