local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme
local Portraits = ns.UI.Portraits

local CARD_HEIGHT = 50
local MEDALLION_SIZE = 46
local MEDALLION_HEIGHT = MEDALLION_SIZE + 32
local MIN_MEDALLION_WIDTH = 112
local BADGE_SIZE = 20
local HEADING_HEIGHT = 26
local LINE_GAP = 8
local GROUP_GAP = 12

Widgets.CARD_HEIGHT = CARD_HEIGHT

-- A framed box with the icon, name and description of one entry. It takes the
-- entries of list rows; `edgeColor` marks the kind of the entry at the left
-- edge. A click opens the entry in its tab.
function Widgets.CreateCard(parent)
    local card = Theme.CreatePanel(parent)
    card:SetHeight(CARD_HEIGHT)

    local row = Widgets.CreateListRow(card, CARD_HEIGHT - 2, 34, "overview")
    row:SetPoint("TOPLEFT", 4, -1)
    row:SetPoint("TOPRIGHT", -1, -1)
    row.divider:SetAlpha(0)
    row:SetScript("OnClick", function(self)
        if self.entry and self.entry.target then
            ns.UI.Book:Select(self.entry.moduleID, self.entry.target)
        end
    end)

    local edge = card:CreateTexture(nil, "ARTWORK")
    edge:SetWidth(3)
    edge:SetPoint("TOPLEFT", 1, -1)
    edge:SetPoint("BOTTOMLEFT", 1, 1)

    function card:SetEntry(entry)
        local color = entry.edgeColor or Theme.colors.border
        edge:SetColorTexture(color[1], color[2], color[3], 0.9)
        row:SetEntry(entry)
    end

    card.row = row
    return card
end

local function releaseIcon(medallion)
    Portraits.Release(medallion.icon)
end

local function restoreIcon(medallion)
    if medallion.hasPortrait then
        Widgets.SetEntryIcon(medallion.icon, medallion.entry)
    end
end

local function openEntry(medallion)
    local entry = medallion.entry
    if entry.target then
        ns.UI.Book:Select(entry.moduleID, entry.target)
    end
end

local function setMedallion(medallion, entry)
    medallion.entry = entry
    medallion.hasPortrait = entry.portrait ~= nil

    Widgets.SetEntryIcon(medallion.icon, entry)
    local size = MEDALLION_SIZE - 4 - 2 * (entry.iconInset or 0)
    medallion.icon:SetSize(size, size)
    local ring = entry.borderColor or entry.edgeColor or Theme.colors.border
    medallion.ring:SetColorTexture(ring[1], ring[2], ring[3], 1)

    medallion.name:SetText(entry.text or "")
    medallion.description:SetText(entry.subtitle or "")
    medallion.badge:SetText(entry.badge or "")
    medallion.badgeRing:SetShown(entry.badge ~= nil)
    medallion.badgeBack:SetShown(entry.badge ~= nil)
end

-- A round icon in a colored ring with the name and a description below it. It
-- takes the entries of list rows; `badge` is a short text at the edge of the
-- ring, such as a level. A click opens the entry in its tab.
local function createMedallion(parent)
    local accent = Theme.colors.accent
    local border = Theme.colors.border

    local medallion = CreateFrame("Button", nil, parent)
    medallion.hasPortrait = false

    medallion.ring = Theme.CreateCircle(medallion, "BACKGROUND", 0)
    medallion.ring:SetSize(MEDALLION_SIZE, MEDALLION_SIZE)
    medallion.ring:SetPoint("TOP", 0, 0)
    local back = Theme.CreateCircle(medallion, "BACKGROUND", 1)
    back:SetSize(MEDALLION_SIZE - 4, MEDALLION_SIZE - 4)
    back:SetPoint("CENTER", medallion.ring, "CENTER", 0, 0)
    back:SetColorTexture(0.04, 0.03, 0.02, 1)
    medallion.icon = Theme.CreateCircle(medallion, "ARTWORK", 0)
    medallion.icon:SetPoint("CENTER", medallion.ring, "CENTER", 0, 0)

    local highlight = Theme.CreateCircle(medallion, "HIGHLIGHT", 0)
    highlight:SetAllPoints(medallion.ring)
    highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.25)

    medallion.badgeRing = Theme.CreateCircle(medallion, "OVERLAY", 0)
    medallion.badgeRing:SetSize(BADGE_SIZE, BADGE_SIZE)
    medallion.badgeRing:SetPoint("CENTER", medallion.ring, "BOTTOMRIGHT", -6, 8)
    medallion.badgeRing:SetColorTexture(border[1], border[2], border[3], 1)
    medallion.badgeBack = Theme.CreateCircle(medallion, "OVERLAY", 1)
    medallion.badgeBack:SetSize(BADGE_SIZE - 2, BADGE_SIZE - 2)
    medallion.badgeBack:SetPoint("CENTER", medallion.badgeRing, "CENTER", 0, 0)
    medallion.badgeBack:SetColorTexture(0.07, 0.055, 0.04, 1)
    medallion.badge = Theme.CreateText(medallion, "GameFontHighlightSmall", "")
    medallion.badge:SetDrawLayer("OVERLAY", 2)
    medallion.badge:SetPoint("CENTER", medallion.badgeRing, "CENTER", 0, 0)
    medallion.badge:SetTextColor(accent[1], accent[2], accent[3])

    medallion.name = Theme.CreateText(medallion, "GameFontHighlightSmall", "", "overview")
    medallion.name:SetPoint("TOPLEFT", 3, -(MEDALLION_SIZE + 4))
    medallion.name:SetPoint("TOPRIGHT", -3, -(MEDALLION_SIZE + 4))
    medallion.name:SetWordWrap(false)
    medallion.description = Theme.CreateMutedText(medallion, "", "overview")
    medallion.description:SetWordWrap(false)

    medallion:SetScript("OnClick", openEntry)
    medallion:SetScript("OnEnter", Widgets.ShowEntryTooltip)
    medallion:SetScript("OnLeave", Widgets.HideEntryTooltip)
    medallion:SetScript("OnHide", releaseIcon)
    medallion:SetScript("OnShow", restoreIcon)
    medallion.SetEntry = setMedallion

    return medallion
end

-- A title with a line that fades out to the right. `fontGroup` names the size
-- option of the title.
function Widgets.CreateHeading(parent, title, fontGroup)
    local accent = Theme.colors.accent
    local heading = CreateFrame("Frame", nil, parent)
    heading:SetHeight(HEADING_HEIGHT)

    heading.title = Theme.CreateText(heading, "GameFontNormalSmall", title, fontGroup)
    heading.title:SetPoint("TOPLEFT", 4, -2)
    heading.title:SetTextColor(accent[1], accent[2], accent[3])

    local line = heading:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", heading.title, "TOPRIGHT", 6, -6)
    line:SetPoint("TOPRIGHT", heading, "TOPRIGHT", -12, -8)
    line:SetColorTexture(1, 1, 1, 1)
    line:SetGradient(
        "HORIZONTAL",
        CreateColor(accent[1], accent[2], accent[3], 0.5),
        CreateColor(accent[1], accent[2], accent[3], 0)
    )

    return heading
end

-- Groups of medallions that flow from left to right. Small groups share a line,
-- large ones wrap. The caller anchors `scroll` and leaves 20 pixels for the bar
-- at its right side.
function Widgets.CreateMedallionFlow(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local flow = { scroll = scroll, content = content, groups = {}, headings = {}, medallions = {} }

    local empty = Theme.CreateMutedText(content, "", "overview")
    empty:SetPoint("TOPLEFT", 4, -6)

    local function layout()
        -- Larger texts need higher and wider medallions.
        local offset = Theme.FontOffset("overview")
        local height = MEDALLION_HEIGHT + 2 * offset
        local descriptionTop = -(MEDALLION_SIZE + 18 + offset)
        local width = math.max(1, scroll:GetWidth())
        local columns = math.max(1, math.floor(width / (MIN_MEDALLION_WIDTH + 8 * offset)))
        local columnWidth = width / columns
        -- First free column and top edge of the current line of groups.
        local column, y, lineHeight = 0, 0, 0
        local used = 0

        for groupIndex, group in ipairs(flow.groups) do
            local count = #group.entries
            local span = math.min(count, columns)
            if column + span > columns then
                y = y + lineHeight + GROUP_GAP
                column, lineHeight = 0, 0
            end

            local heading = flow.headings[groupIndex]
            heading:ClearAllPoints()
            heading:SetPoint("TOPLEFT", column * columnWidth, -y)
            heading:SetWidth(span * columnWidth)

            for index = 1, count do
                local medallion = flow.medallions[used + index]
                local x = (column + (index - 1) % span) * columnWidth
                local line = math.floor((index - 1) / span)
                medallion:ClearAllPoints()
                medallion:SetPoint("TOPLEFT", x, -(y + HEADING_HEIGHT + line * (height + LINE_GAP)))
                medallion:SetSize(columnWidth, height)
                medallion.description:SetPoint("TOPLEFT", 3, descriptionTop)
                medallion.description:SetPoint("TOPRIGHT", -3, descriptionTop)
            end

            local lines = math.ceil(count / span)
            lineHeight = math.max(lineHeight, HEADING_HEIGHT + lines * (height + LINE_GAP) - LINE_GAP)
            column = column + span
            used = used + count
        end

        content:SetSize(width, math.max(1, y + lineHeight))
    end
    scroll:SetScript("OnSizeChanged", layout)
    Theme.OnFontsChanged(layout)

    -- `groups` is a list of { title, entries } without empty groups.
    function flow:SetGroups(groups)
        self.groups = groups
        local used = 0
        for groupIndex, group in ipairs(groups) do
            local heading = self.headings[groupIndex] or Widgets.CreateHeading(content, "", "overview")
            self.headings[groupIndex] = heading
            heading.title:SetText(group.title)
            heading:Show()

            for _, entry in ipairs(group.entries) do
                used = used + 1
                local medallion = self.medallions[used] or createMedallion(content)
                self.medallions[used] = medallion
                medallion:SetEntry(entry)
                medallion:Show()
            end
        end
        for index = #groups + 1, #self.headings do
            self.headings[index]:Hide()
        end
        for index = used + 1, #self.medallions do
            self.medallions[index]:Hide()
        end

        empty:SetShown(used == 0)
        layout()
    end

    function flow:SetEmptyText(text)
        empty:SetText(text)
    end

    function flow:ScrollToTop()
        scroll:SetVerticalScroll(0)
    end

    return flow
end
