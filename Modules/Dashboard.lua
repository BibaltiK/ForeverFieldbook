local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Services = ns.Services

local Dashboard = {}
ns.Modules.Dashboard = Dashboard

local NEWEST_COUNT = 3
local TOP_COUNT = 5

local ROW_HEIGHT = 20
local ICON_SIZE = 16
local HEADER_HEIGHT = 24
local TITLE_HEIGHT = 24
local PADDING = 6
local CARD_GAP = 8

local function creatureRow(top, value)
    return {
        target = top.id,
        text = top.record.name or (L["Unknown creature #%d"]):format(top.id),
        value = value,
    }
end

local function itemRow(top, value)
    local item = top.record
    return {
        target = top.id,
        itemID = top.id,
        text = item.n or (L["Item #%d"]):format(top.id),
        icon = ns.Compat.ItemIcon(top.id) or Constants.icons.item,
        color = item.q and { Constants.QualityColor(item.q) },
        value = value,
    }
end

local function noteRow(top, value)
    local title = ns.Util.Trim(top.record.title)
    return {
        target = top.id,
        text = title ~= "" and title or L["Untitled"],
        value = value,
    }
end

local function bookRow(top, value)
    return { target = top.id, text = Services.Books.Title(top.record), value = value }
end

local function recipeRow(top, value)
    local recipe = top.record
    return {
        target = top.id,
        itemID = recipe.o,
        text = recipe.n or (L["Recipe #%d"]):format(top.id),
        icon = ns.Compat.ItemIcon(recipe.o) or Constants.icons.recipe,
        value = value,
    }
end

local function collectionRow(top, value)
    local entry = top.entry
    local isItem = entry.kind == "item" or entry.kind == "toy"
    return {
        target = entry.key,
        itemID = isItem and entry.id or nil,
        text = entry.name or (L["Item #%d"]):format(entry.id),
        icon = entry.icon,
        color = entry.quality and { Constants.QualityColor(entry.quality) },
        value = value,
    }
end

-- Each section reads its ranking from `fetch` and turns every result into a row.
local function newest(fetch, toRow)
    return {
        title = L["Newest"],
        count = NEWEST_COUNT,
        fetch = fetch,
        toRow = function(top)
            return toRow(top, ns.Util.FormatTime(top.score, "%m-%d %H:%M"))
        end,
    }
end

local function mostFrequent(title, fetch, toRow)
    return {
        title = title,
        count = TOP_COUNT,
        fetch = fetch,
        toRow = function(top)
            return toRow(top, tostring(top.score))
        end,
    }
end

local columns = {
    {
        {
            moduleID = "bestiary",
            sections = {
                newest(Services.Bestiary.Newest, creatureRow),
                mostFrequent(L["Most seen"], Services.Bestiary.MostSeen, creatureRow),
            },
        },
        { moduleID = "notes", sections = { newest(Services.Notes.Newest, noteRow) } },
        { moduleID = "collection", sections = { newest(Services.Collection.Newest, collectionRow) } },
    },
    {
        {
            moduleID = "compendium",
            sections = {
                newest(Services.Items.Newest, itemRow),
                mostFrequent(L["Most found"], Services.Items.MostFound, itemRow),
            },
        },
        { moduleID = "books", sections = { newest(Services.Books.Newest, bookRow) } },
        { moduleID = "recipes", sections = { newest(Services.Recipes.Newest, recipeRow) } },
    },
}

local function addHighlight(button)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.05)
end

local function createHeader(card, moduleID)
    local module = ns.moduleByID[moduleID]
    local accent = Theme.colors.accent

    local header = CreateFrame("Button", nil, card)
    header.dashboardModule = moduleID
    header:SetHeight(HEADER_HEIGHT)
    header:SetPoint("TOPLEFT", PADDING, -PADDING)
    header:SetPoint("TOPRIGHT", -PADDING, -PADDING)
    addHighlight(header)

    local icon = header:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", 4, 0)
    icon:SetTexture(module.icon)

    local label = Theme.CreateText(header, "GameFontNormalLarge", module.title)
    label:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    Theme.Colorize(label, accent[1], accent[2], accent[3])

    header:SetScript("OnClick", function()
        ns.UI.Book:Select(moduleID)
    end)
end

local function createRow(card, moduleID, y)
    local row = ns.Widgets.CreateListRow(card, ROW_HEIGHT)
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row:SetPoint("TOPLEFT", PADDING, y)
    row:SetPoint("TOPRIGHT", -PADDING, y)
    addHighlight(row)
    row:SetScript("OnClick", function(self)
        if self.entry then
            ns.UI.Book:Select(moduleID, self.entry.target)
        end
    end)
    row:Hide()

    return row
end

-- Builds one section below `y` and returns its slots and the next free offset.
local function createSection(card, moduleID, definition, y)
    local accent = Theme.colors.accent
    local title = Theme.CreateText(card, "GameFontNormal", definition.title)
    title:SetPoint("TOPLEFT", PADDING + 6, y - 6)
    Theme.Colorize(title, accent[1], accent[2], accent[3])
    y = y - TITLE_HEIGHT

    local divider = card:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", PADDING + 6, y + 2)
    divider:SetPoint("TOPRIGHT", -(PADDING + 6), y + 2)
    divider:SetColorTexture(accent[1], accent[2], accent[3], 0.45)

    local empty = Theme.CreateMutedText(card, L["No entries"])
    empty:SetPoint("TOPLEFT", PADDING + 6, y - 4)

    local section = { definition = definition, empty = empty, rows = {} }
    for index = 1, definition.count do
        section.rows[index] = createRow(card, moduleID, y)
        y = y - ROW_HEIGHT
    end

    return section, y
end

local function createCard(parent, definition, sections)
    local card = Theme.CreatePanel(parent)
    createHeader(card, definition.moduleID)

    local y = -(PADDING + HEADER_HEIGHT)
    for index = 1, #definition.sections do
        sections[#sections + 1], y = createSection(card, definition.moduleID, definition.sections[index], y)
    end

    local height = PADDING - y
    card:SetHeight(height)
    return card, height
end

local function refreshSection(section)
    local definition = section.definition
    local results = definition.fetch(definition.count)

    for index = 1, definition.count do
        local row = section.rows[index]
        local top = results[index]
        if top then
            row:SetEntry(definition.toRow(top))
            row:Show()
        else
            row.entry = nil
            row:Hide()
        end
    end

    section.empty:SetShown(#results == 0)
end

function Dashboard.Build(parent)
    local object = { sections = {} }

    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)

    local content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(content)

    local contentHeight = 1
    for columnIndex = 1, #columns do
        local y = 0
        for cardIndex = 1, #columns[columnIndex] do
            local card, height = createCard(content, columns[columnIndex][cardIndex], object.sections)
            -- The columns meet at the horizontal center, so they share the width evenly.
            if columnIndex == 1 then
                card:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                card:SetPoint("TOPRIGHT", content, "TOP", -CARD_GAP / 2, y)
            else
                card:SetPoint("TOPLEFT", content, "TOP", CARD_GAP / 2, y)
                card:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
            end
            y = y - height - CARD_GAP
        end
        contentHeight = math.max(contentHeight, -y - CARD_GAP)
    end

    local function resize()
        content:SetSize(math.max(1, scroll:GetWidth()), contentHeight)
    end
    scroll:SetScript("OnSizeChanged", resize)
    resize()

    function object:Refresh()
        for index = 1, #self.sections do
            refreshSection(self.sections[index])
        end
    end

    return object
end

ns.RegisterModule({
    id = "dashboard",
    title = L["Overview"],
    icon = Constants.icons.dashboard,
    order = 5,
    build = Dashboard.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
