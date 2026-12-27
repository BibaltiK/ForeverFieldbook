local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local CARD_HEIGHT = 50
-- Below this width a card of a single entry uses a smaller font for its name.
local COMPACT_WIDTH = 170

local ENTRY_HEIGHT = 46
local ENTRY_GAP = 6
local MIN_ENTRY_WIDTH = 215
-- What the least width gains with every point of a larger font.
local ENTRY_WIDTH_GROWTH = 14
local RING_SIZE = 42
local BADGE_SIZE = 18
local TEXT_LEFT = 52
-- Distance of the two text lines from the center of the card.
local LINE_OFFSET = 7
-- Share of the card that is tinted, and the strength of the tint at its edge.
local TINT_SHARE, TINT_ALPHA = 0.62, 0.26

local HEADING_HEIGHT = 26
local GROUP_GAP = 12
local SIDE_SHARE = 0.31
local MIN_SIDE_WIDTH, MAX_SIDE_WIDTH = 240, 350
local SIDE_GAP = 14
-- Room for the scroll bar right of the cards, and what the shade of the side
-- column covers above and below them.
local BAR_ROOM, SHADE_MARGIN = 21, 7

Widgets.CARD_HEIGHT = CARD_HEIGHT

-- A framed box with the icon, name and description of one entry. It takes the
-- entries of list rows; `edgeColor` or the color of its kind tints the box and
-- marks its left edge. A click opens the entry in its tab.
function Widgets.CreateCard(parent)
    local card = Theme.CreatePanel(parent)
    card:SetHeight(CARD_HEIGHT)

    local row = Widgets.CreateListRow(card, CARD_HEIGHT - 2, 34, "overview")
    row:SetPoint("TOPLEFT", 4, -1)
    row:SetPoint("TOPRIGHT", -1, -1)
    row.divider:SetAlpha(0)
    row:SetScript("OnClick", function(self)
        if self.entry and not Widgets.LinkEntryToChat(self.entry) and self.entry.target then
            ns.UI.Book:Select(self.entry.moduleID, self.entry.target)
        end
    end)

    local edge = card:CreateTexture(nil, "ARTWORK")
    edge:SetWidth(3)
    edge:SetPoint("TOPLEFT", 1, -1)
    edge:SetPoint("BOTTOMLEFT", 1, 1)
    local tint = card:CreateTexture(nil, "BACKGROUND", nil, 2)
    tint:SetPoint("TOPLEFT", 1, -1)
    tint:SetPoint("BOTTOMLEFT", 1, 1)

    local shown
    local compact = false
    function card:SetEntry(entry)
        shown = entry
        local color = entry.edgeColor or Widgets.CardColor(entry)
        Theme.FadeRight(tint, color, TINT_ALPHA)
        edge:SetColorTexture(color[1], color[2], color[3], 0.9)
        row:SetEntry(entry)
    end

    -- Keeps the name readable on a narrow card.
    function card:FitWidth(width)
        self:SetWidth(width)
        tint:SetWidth(width * TINT_SHARE)
        local narrow = width < COMPACT_WIDTH
        if narrow == compact then
            return
        end

        compact = narrow
        row.text:SetFontObject(Theme.Font("overview", narrow and "GameFontHighlightSmall" or "GameFontHighlight"))
        -- A font object brings its own color.
        if shown then
            row:SetEntry(shown)
        end
    end

    card.row = row
    return card
end

local function restoreIcon(card)
    if card.hasPortrait then
        Widgets.SetEntryIcon(card.icon, card.entry)
    end
end

local function openEntry(card)
    local entry = card.entry
    if not Widgets.LinkEntryToChat(entry) and entry.target then
        ns.UI.Book:Select(entry.moduleID, entry.target)
    end
end

local function setEntryCard(card, entry)
    card.entry = entry
    card.hasPortrait = entry.portrait ~= nil

    Widgets.SetEntryIcon(card.icon, entry)
    local size = RING_SIZE - 4 - 2 * (entry.iconInset or 0)
    card.icon:SetSize(size, size)

    local kind = entry.edgeColor or Theme.colors.border
    local ring = entry.borderColor or kind
    card.ring:SetColorTexture(ring[1], ring[2], ring[3], 1)
    Theme.FadeRight(card.tint, kind, TINT_ALPHA)
    card.bar:SetColorTexture(kind[1], kind[2], kind[3], 0.85)
    card.share = entry.share or 0
    card.bar:SetShown(card.share > 0)

    card.name:SetText(entry.text or "")
    card.description:SetText(entry.subtitle or "")
    card.badge:SetText(entry.badge or "")
    card.badgeRing:SetShown(entry.badge ~= nil)
    card.badgeBack:SetShown(entry.badge ~= nil)
end

-- `offset` is what the font size option adds to the texts.
local function placeEntryCard(card, x, y, width, offset)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", x, -y)
    card:SetSize(width, ENTRY_HEIGHT + 2 * offset)
    card.tint:SetWidth(width * TINT_SHARE)
    card.bar:SetWidth(math.max(1, card.share * (width - 2)))

    local lineOffset = LINE_OFFSET + offset / 2
    card.name:SetPoint("LEFT", TEXT_LEFT, lineOffset)
    card.name:SetPoint("RIGHT", -4, lineOffset)
    card.description:SetPoint("LEFT", TEXT_LEFT, -lineOffset)
    card.description:SetPoint("RIGHT", -4, -lineOffset)
end

-- A card with a round icon in a colored ring, the name and a description. It
-- takes the entries of list rows; `edgeColor` tints the card, `badge` is a
-- short text at the edge of the ring, such as a level, and `share` from 0 to 1
-- the length of the bar at the lower edge. A click opens the entry in its tab.
local function createEntryCard(parent)
    local accent = Theme.colors.accent
    local border = Theme.colors.border

    local card = Theme.CreatePanel(parent, "Button")
    card.hasPortrait = false
    card.share = 0

    card.tint = card:CreateTexture(nil, "BACKGROUND", nil, 2)
    card.tint:SetPoint("TOPLEFT", 1, -1)
    card.tint:SetPoint("BOTTOMLEFT", 1, 1)
    card.bar = card:CreateTexture(nil, "ARTWORK")
    card.bar:SetHeight(2)
    card.bar:SetPoint("BOTTOMLEFT", 1, 1)

    card.ring = Theme.CreateCircle(card, "ARTWORK", 1)
    card.ring:SetSize(RING_SIZE, RING_SIZE)
    card.ring:SetPoint("LEFT", 3, 0)
    local back = Theme.CreateCircle(card, "ARTWORK", 2)
    back:SetSize(RING_SIZE - 4, RING_SIZE - 4)
    back:SetPoint("CENTER", card.ring, "CENTER", 0, 0)
    back:SetColorTexture(0.04, 0.03, 0.02, 1)
    card.icon = Theme.CreateCircle(card, "ARTWORK", 3)
    card.icon:SetPoint("CENTER", card.ring, "CENTER", 0, 0)

    local highlight = card:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.1)

    card.badgeRing = Theme.CreateCircle(card, "OVERLAY", 0)
    card.badgeRing:SetSize(BADGE_SIZE, BADGE_SIZE)
    card.badgeRing:SetPoint("CENTER", card.ring, "BOTTOMRIGHT", -6, 7)
    card.badgeRing:SetColorTexture(border[1], border[2], border[3], 1)
    card.badgeBack = Theme.CreateCircle(card, "OVERLAY", 1)
    card.badgeBack:SetSize(BADGE_SIZE - 2, BADGE_SIZE - 2)
    card.badgeBack:SetPoint("CENTER", card.badgeRing, "CENTER", 0, 0)
    card.badgeBack:SetColorTexture(0.07, 0.055, 0.04, 1)
    card.badge = Theme.CreateText(card, "GameFontHighlightSmall", "")
    card.badge:SetDrawLayer("OVERLAY", 2)
    card.badge:SetPoint("CENTER", card.badgeRing, "CENTER", 0, 0)
    card.badge:SetTextColor(accent[1], accent[2], accent[3])

    card.name = Theme.CreateText(card, "GameFontHighlightSmall", "", "overview")
    card.name:SetJustifyH("LEFT")
    card.name:SetWordWrap(false)
    card.description = Theme.CreateMutedText(card, "", "overview")
    card.description:SetJustifyH("LEFT")
    card.description:SetWordWrap(false)

    card:SetScript("OnClick", openEntry)
    card:SetScript("OnEnter", Widgets.ShowEntryTooltip)
    card:SetScript("OnLeave", Widgets.HideEntryTooltip)
    card:SetScript("OnShow", restoreIcon)
    card.SetEntry = setEntryCard

    return card
end

-- A title with a line that fades out to the right. `fontGroup` names the size
-- option of the title and `fontObject` its font.
function Widgets.CreateHeading(parent, title, fontGroup, fontObject)
    local accent = Theme.colors.accent
    local heading = CreateFrame("Frame", nil, parent)
    heading:SetHeight(HEADING_HEIGHT)

    heading.title = Theme.CreateText(heading, fontObject or "GameFontNormal", title, fontGroup)
    heading.title:SetPoint("TOPLEFT", 4, -2)
    heading.title:SetTextColor(accent[1], accent[2], accent[3])

    local line = heading:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("LEFT", heading.title, "RIGHT", 6, 0)
    line:SetPoint("RIGHT", heading, "RIGHT", -12, 0)
    Theme.FadeRight(line, accent, 0.65)

    return heading
end

-- Groups of entry cards below each other. Groups with `side` form a narrow
-- column at the right; when only one of both columns has groups, it takes the
-- whole width. The caller anchors `scroll` and leaves 20 pixels for the bar at
-- its right side and 8 above and below.
function Widgets.CreateCardDeck(parent)
    local accent = Theme.colors.accent
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local deck = { scroll = scroll, content = content, groups = {}, headings = {}, cards = {} }

    local empty = Theme.CreateMutedText(content, "", "overview")
    empty:SetPoint("TOPLEFT", 4, -6)

    -- The side column is darker and stays while the cards scroll.
    local shade = scroll:CreateTexture(nil, "BACKGROUND")
    shade:SetPoint("TOPRIGHT", BAR_ROOM, SHADE_MARGIN)
    shade:SetPoint("BOTTOMRIGHT", BAR_ROOM, -SHADE_MARGIN)
    shade:SetColorTexture(0, 0, 0, 0.18)
    local divider = scroll:CreateTexture(nil, "BORDER")
    divider:SetWidth(1)
    divider:SetPoint("TOPLEFT", shade, "TOPLEFT")
    divider:SetPoint("BOTTOMLEFT", shade, "BOTTOMLEFT")
    divider:SetColorTexture(accent[1], accent[2], accent[3], 0.25)
    deck.shade = shade

    -- Places one group and returns its lower edge.
    local function placeGroup(groupIndex, first, x, y, width, offset)
        local heading = deck.headings[groupIndex]
        heading:ClearAllPoints()
        heading:SetPoint("TOPLEFT", x, -y)
        heading:SetWidth(width)

        local count = #deck.groups[groupIndex].entries
        local columns = math.max(1, math.floor(width / (MIN_ENTRY_WIDTH + ENTRY_WIDTH_GROWTH * offset)))
        local columnWidth = width / columns
        local rowHeight = ENTRY_HEIGHT + 2 * offset + ENTRY_GAP
        local top = y + HEADING_HEIGHT + offset
        for index = 0, count - 1 do
            local row = math.floor(index / columns)
            placeEntryCard(
                deck.cards[first + index],
                x + index % columns * columnWidth,
                top + row * rowHeight,
                math.max(1, columnWidth - ENTRY_GAP),
                offset
            )
        end

        return top + math.ceil(count / columns) * rowHeight - ENTRY_GAP
    end

    local function layout()
        local offset = Theme.FontOffset("overview")
        local width = math.max(1, scroll:GetWidth())
        local hasMain, hasSide = false, false
        for _, group in ipairs(deck.groups) do
            if group.side then
                hasSide = true
            else
                hasMain = true
            end
        end

        local split = hasMain and hasSide
        local mainWidth, sideWidth, sideX = width, width, 0
        if split then
            sideWidth = ns.Util.Clamp(width * SIDE_SHARE, MIN_SIDE_WIDTH, MAX_SIDE_WIDTH)
            sideX = width - sideWidth
            mainWidth = math.max(1, sideX - SIDE_GAP / 2)
            shade:SetWidth(sideWidth + SIDE_GAP / 2 + BAR_ROOM)
        end
        shade:SetShown(split)
        divider:SetShown(split)

        local mainY, sideY = 0, 0
        local first = 1
        for groupIndex, group in ipairs(deck.groups) do
            if group.side then
                sideY = placeGroup(groupIndex, first, sideX, sideY, sideWidth, offset) + GROUP_GAP
            else
                mainY = placeGroup(groupIndex, first, 0, mainY, mainWidth, offset) + GROUP_GAP
            end
            first = first + #group.entries
        end

        content:SetSize(width, math.max(1, math.max(mainY, sideY) - GROUP_GAP))
    end
    scroll:SetScript("OnSizeChanged", layout)
    Theme.OnFontsChanged(layout)

    -- `groups` is a list of { title, entries, side } without empty groups.
    function deck:SetGroups(groups)
        self.groups = groups
        local used = 0
        for groupIndex, group in ipairs(groups) do
            local heading = self.headings[groupIndex] or Widgets.CreateHeading(content, "", "overview")
            self.headings[groupIndex] = heading
            heading.title:SetText(group.title)
            heading:Show()

            for _, entry in ipairs(group.entries) do
                used = used + 1
                local card = self.cards[used] or createEntryCard(content)
                self.cards[used] = card
                card:SetEntry(entry)
                card:Show()
            end
        end
        for index = #groups + 1, #self.headings do
            self.headings[index]:Hide()
        end
        for index = used + 1, #self.cards do
            self.cards[index]:Hide()
        end

        empty:SetShown(used == 0)
        layout()
    end

    function deck:SetEmptyText(text)
        empty:SetText(text)
    end

    function deck:ScrollToTop()
        scroll:SetVerticalScroll(0)
    end

    return deck
end
