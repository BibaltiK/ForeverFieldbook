local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme
local Portraits = ns.UI.Portraits
local MapCrops = ns.UI.MapCrops
local Services = ns.Services
local Constants = ns.Constants

local HEADER_HEIGHT = 26
local BAR_WIDTH, BAR_HEIGHT = 80, 6
-- Rows with a bar share this width, so their bars line up.
local BAR_VALUE_WIDTH = 48
-- What that width gains with every point of a larger font.
local BAR_VALUE_GROWTH = 3
-- Column of the arrow left of the icon in rows of a tree.
local FOLD_WIDTH = 16
local FOLD_ARROW = "common-dropdown-icon-next"
-- The arrow points right while folded in and is turned to point down.
local FOLD_ROTATION = { collapsed = 0, expanded = -math.pi / 2 }
-- Lists with `foldSigns` show a plus or a minus instead, like group headers,
-- in the proportions of their art and somewhat smaller, centred in the column.
local FOLD_SIGNS = { collapsed = "common-button-list-plus", expanded = "common-button-list-minus" }
local FOLD_SIGN_SCALE = 0.75
-- Distance of the two text lines from the center of the row.
local LINE_OFFSET = 8
-- The least share of the room between text and value an aside keeps.
local ASIDE_SHARE = 0.4
-- Share of a card that its color tints, and the corners its edges run between.
local CARD_TINT_SHARE = 0.55
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CARD_EDGES = {
    { "TOPLEFT", "TOPRIGHT" },
    { "BOTTOMLEFT", "BOTTOMRIGHT" },
    { "TOPLEFT", "BOTTOMLEFT" },
    { "TOPRIGHT", "BOTTOMRIGHT" },
}

local function setTextColor(label, color)
    label:SetTextColor(color[1], color[2], color[3])
end

-- Group headers are a golden bar with a line below it, and a plus or a minus.
local function setHeader(row, entry)
    local indent = entry.indent or 0
    row.headerBar:SetPoint("TOPLEFT", indent, -1)
    row.headerIcon:SetAtlas(entry.collapsed and "common-button-list-plus" or "common-button-list-minus", true)
    row.value:SetPoint("RIGHT", row, "RIGHT", -30, 0)
    row.text:SetPoint("LEFT", 10 + indent, 0)
    row.text:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
end

-- Shows the portrait, atlas, piece of the map or icon of an entry on `texture`.
function Widgets.SetEntryIcon(texture, entry)
    if entry.portrait then
        Portraits.Set(texture, entry.portrait, entry.icon)
    elseif entry.iconAtlas then
        Portraits.Release(texture)
        texture:SetAtlas(entry.iconAtlas)
    else
        Portraits.Release(texture)
        if not (entry.mapSpot and MapCrops.Set(texture, entry.mapSpot)) then
            texture:SetTexture(entry.icon)
            -- Cuts off the border that is part of the icon files.
            texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end
    local grey = entry.unknown == true or entry.dimmed == true or entry.fadedIcon == true
    texture:SetDesaturated(grey)
    texture:SetAlpha(grey and 0.5 or 1)
    -- Read while shown, so long lists only ask the client for visible rows.
    if entry.markUnusable and entry.itemID and Services.Items.IsUnusable(entry.itemID) then
        texture:SetVertexColor(1, 0.1, 0.1)
    else
        texture:SetVertexColor(1, 1, 1)
    end
end

-- Rows of a tree keep a column for the arrow, so items with and without
-- children line up; only rows that fold show an arrow in it.
local function foldWidth(entry)
    return entry.fold and FOLD_WIDTH or 0
end

local function setFold(row, entry)
    local rotation = entry.fold and FOLD_ROTATION[entry.fold]
    row.foldArrow:SetShown(rotation ~= nil)
    if not rotation then
        return
    end

    local indent = entry.indent or 0
    row.foldArrow:ClearAllPoints()
    if not row.foldSigns then
        row.foldArrow:SetPoint("LEFT", 2 + indent, 0)
        row.foldArrow:SetRotation(rotation)
        return
    end

    row.foldArrow:SetAtlas(FOLD_SIGNS[entry.fold], true)
    row.foldArrow:SetSize(row.foldArrow:GetWidth() * FOLD_SIGN_SCALE, row.foldArrow:GetHeight() * FOLD_SIGN_SCALE)
    row.foldArrow:SetPoint("CENTER", row, "LEFT", 1 + indent + FOLD_WIDTH / 2, 0)
end

-- An entry may ask for an icon of its own size, such as the head of a tree.
local function iconSizeOf(row, entry)
    return entry.iconSize or row.iconSize
end

-- Portraits are round like on the overview, all other icons square.
local function setRound(row, round)
    if row.round == round then
        return
    end

    row.round = round
    if not row.iconMasks then
        row.iconMasks = {}
        for index, texture in ipairs({ row.iconBorder, row.iconBack, row.icon }) do
            local mask = row:CreateMaskTexture()
            mask:SetAllPoints(texture)
            mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            row.iconMasks[index] = { texture = texture, mask = mask }
        end
    end
    for _, part in ipairs(row.iconMasks) do
        if round then
            part.texture:AddMaskTexture(part.mask)
        else
            part.texture:RemoveMaskTexture(part.mask)
        end
    end
    -- A round border needs two pixels to show as a ring.
    local edge = round and 2 or 1
    row.iconBack:SetPoint("TOPLEFT", row.iconBorder, "TOPLEFT", edge, -edge)
    row.iconBack:SetPoint("BOTTOMRIGHT", row.iconBorder, "BOTTOMRIGHT", -edge, edge)
end

local function setIcon(row, entry)
    local shown = entry.icon ~= nil or entry.iconAtlas ~= nil
    row.hasPortrait = entry.portrait ~= nil
    row.icon:SetShown(shown)
    row.iconBorder:SetShown(shown)
    row.iconBack:SetShown(shown)
    if not shown then
        Portraits.Release(row.icon)
        return
    end

    Widgets.SetEntryIcon(row.icon, entry)

    local frameSize = iconSizeOf(row, entry)
    local size = frameSize - 2 * (entry.iconInset or 0)
    row.icon:SetSize(size, size)
    setRound(row, row.hasPortrait)
    local edge = row.round and 2 or 1
    row.iconBorder:SetSize(frameSize + 2 * edge, frameSize + 2 * edge)
    row.iconBorder:SetPoint("LEFT", 5 - edge + (entry.indent or 0) + foldWidth(entry), 0)

    -- A plain icon stands alone, without the border and the dark square.
    local plain = entry.iconPlain == true
    row.iconBack:SetShown(not plain)
    local border = not (entry.unknown or entry.dimmed)
            and (entry.borderColor or entry.color or row.round and Widgets.CardColor(entry, row.kind))
        or Theme.colors.border
    row.iconBorder:SetColorTexture(border[1], border[2], border[3], plain and 0 or 1)
end

local function setBar(row, entry)
    local share = entry.bar and ns.Util.Clamp(entry.bar, 0, 1)
    row.bar:SetShown(share ~= nil)
    row.barFill:SetShown(share ~= nil and share > 0)
    local valueWidth = BAR_VALUE_WIDTH + BAR_VALUE_GROWTH * math.max(0, Theme.FontOffset(row.fontGroup))
    row.value:SetWidth(share and valueWidth or 0)
    if not share then
        return
    end

    row.bar:SetPoint("RIGHT", row, "RIGHT", -(8 + valueWidth + 6), 0)
    local width = entry.barWidth or BAR_WIDTH
    row.bar:SetWidth(width)

    local color = entry.barColor or entry.valueColor or Theme.colors.muted
    row.barFill:SetWidth(math.max(1, share * width))
    row.barFill:SetColorTexture(color[1], color[2], color[3], 0.85)
end

-- The aside sits on the line of the text, right before the value. The text
-- keeps its whole width where it can; the aside takes the rest, but never less
-- than ASIDE_SHARE of the room, and is cut off beyond that.
local function setAside(row, left, rightOf, rightPoint)
    -- What the value and its bar take at the right edge.
    local reserved = 0
    if rightOf == row.bar then
        reserved = row.value:GetWidth() + 6 + row.bar:GetWidth() + 8
    elseif rightOf == row.value then
        reserved = row.value:GetUnboundedStringWidth() + 8
    end
    local room = row:GetWidth() - left - reserved - 16
    local wanted = row.aside:GetUnboundedStringWidth()
    local width =
        math.max(math.min(wanted, room - row.text:GetUnboundedStringWidth()), math.min(wanted, room * ASIDE_SHARE))
    row.aside:ClearAllPoints()
    row.aside:SetPoint("RIGHT", rightOf, rightPoint, -8, 0)
    row.aside:SetWidth(math.max(1, width))
end

-- The parts of a card are only made for rows that show one.
local function createCard(row)
    local border = Theme.colors.border
    local card = { edges = {}, red = false, green = false, blue = false }

    card.fill = row:CreateTexture(nil, "BACKGROUND", nil, -3)
    card.fill:SetPoint("BOTTOMRIGHT", 0, 1)
    card.fill:SetColorTexture(0.11, 0.085, 0.06, 0.55)
    card.tint = row:CreateTexture(nil, "BACKGROUND", nil, -2)
    card.tint:SetPoint("TOPLEFT", card.fill, "TOPLEFT")
    card.tint:SetPoint("BOTTOMLEFT", card.fill, "BOTTOMLEFT")
    card.share = row:CreateTexture(nil, "ARTWORK")
    card.share:SetHeight(2)
    card.share:SetPoint("BOTTOMLEFT", card.fill, "BOTTOMLEFT", 1, 1)

    for index, corners in ipairs(CARD_EDGES) do
        local edge = row:CreateTexture(nil, "BORDER", nil, -1)
        edge:SetColorTexture(border[1], border[2], border[3], 0.7)
        edge:SetPoint(corners[1], card.fill, corners[1])
        edge:SetPoint(corners[2], card.fill, corners[2])
        if index <= 2 then
            edge:SetHeight(1)
        else
            edge:SetWidth(1)
        end
        card.edges[index] = edge
    end

    return card
end

-- The tint of a card: its own color, else that of its rarity, quality or class,
-- else that of the tab `kind` or of the one the entry opens.
function Widgets.CardColor(entry, kind)
    if entry.dimmed then
        return Theme.colors.dimmed
    elseif entry.card then
        return entry.card
    elseif entry.unknown then
        return Theme.colors.border
    end

    return entry.borderColor
        or entry.color
        or Constants.kindColors[entry.moduleID or kind]
        or entry.spot and Constants.pins.service.color
        or Theme.colors.border
end

-- Draws `row` as a card tinted in `color`, or without a card for nil. `share`
-- from 0 to 1 is the length of a bar at its lower edge.
function Widgets.DrawCard(row, color, share, indent)
    if not color and not row.card then
        return
    end

    row.card = row.card or createCard(row)
    local card = row.card
    local shown = color ~= nil
    card.fill:SetShown(shown)
    card.tint:SetShown(shown)
    for _, edge in ipairs(card.edges) do
        edge:SetShown(shown)
    end
    share = shown and share and ns.Util.Clamp(share, 0, 1) or 0
    card.share:SetShown(share > 0)
    if not shown then
        return
    end

    local width = math.max(1, row:GetWidth() - indent)
    card.fill:SetPoint("TOPLEFT", indent, -1)
    card.tint:SetWidth(width * CARD_TINT_SHARE)
    card.share:SetWidth(math.max(1, share * (width - 2)))
    -- Rows are drawn again while a list scrolls, mostly in the same color.
    local red, green, blue = color[1], color[2], color[3]
    if card.red ~= red or card.green ~= green or card.blue ~= blue then
        card.red, card.green, card.blue = red, green, blue
        Theme.FadeRight(card.tint, color, 0.28)
        card.share:SetColorTexture(red, green, blue, 0.85)
    end
end

local function setEntry(row, entry)
    local header = entry.header == true
    row.entry = entry
    row.highlight:SetShown(header or row.selectable or entry.target ~= nil or entry.spot ~= nil or entry.onClick ~= nil)
    row.headerBar:SetShown(header)
    row.headerLine:SetShown(header)
    row.headerIcon:SetShown(header)
    row.band:SetShown(entry.band == true)
    local card = not header and (row.cards and Widgets.CardColor(entry, row.kind) or entry.card) or nil
    row.divider:SetShown(not header and not card)
    Widgets.DrawCard(row, card, entry.share, entry.indent or 0)

    local dimmed = entry.dimmed == true
    row.dimmedTexture:SetShown(dimmed)
    row.text:SetText(entry.text or "")
    setTextColor(
        row.text,
        dimmed and Theme.colors.dimmed or entry.color or entry.unknown and Theme.colors.muted or Theme.colors.text
    )
    row.value:SetText(entry.value or "")
    -- A value keeps its own colour on a dimmed row, such as the green of a done amount.
    setTextColor(row.value, entry.valueColor or dimmed and Theme.colors.dimmed or Theme.colors.muted)
    setTextColor(row.subtitle, dimmed and Theme.colors.dimmed or Theme.colors.muted)

    local subtitle = entry.subtitle
    local hasSubtitle = not header and subtitle ~= nil and subtitle ~= ""
    row.subtitle:SetText(hasSubtitle and subtitle or "")
    row.subtitle:SetShown(hasSubtitle)
    local aside = not header and entry.aside or nil
    row.aside:SetText(aside or "")
    row.aside:SetShown(aside ~= nil)
    setTextColor(row.aside, dimmed and Theme.colors.dimmed or Theme.colors.muted)

    setFold(row, entry)
    setIcon(row, entry)
    setBar(row, entry)
    Widgets.SetQuestMark(row.questMark, row.icon, entry.icon and entry.questKind)
    row.goalMark:SetShown(entry.goal == true and row.icon:IsShown())

    row.text:ClearAllPoints()
    if header then
        setHeader(row, entry)
        return
    end

    local left = 6 + (entry.indent or 0) + foldWidth(entry)
    if entry.icon or entry.iconAtlas then
        left = left + iconSizeOf(row, entry) + 8
    end

    -- The text ends where the value or its bar starts, whatever their width.
    row.value:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    local rightOf, rightPoint = row, "RIGHT"
    if entry.bar then
        rightOf, rightPoint = row.bar, "LEFT"
    elseif entry.value then
        rightOf, rightPoint = row.value, "LEFT"
    end

    if aside then
        setAside(row, left, rightOf, rightPoint)
        rightOf, rightPoint = row.aside, "LEFT"
    end

    local y = hasSubtitle and LINE_OFFSET or 0
    row.text:SetPoint("LEFT", left, y)
    row.text:SetPoint("RIGHT", rightOf, rightPoint, -8, y)
    row.subtitle:SetPoint("LEFT", left, -LINE_OFFSET)
    row.subtitle:SetPoint("RIGHT", rightOf, rightPoint, -8, -LINE_OFFSET)
end

-- Tooltip of any frame with an `entry`.
-- The summary of a quest and its objectives below the title, like the
-- tooltip of the quest tracker; finished objectives are grey. A quest that
-- left the log shows the objective its window gave, when it was stored.
local function addQuestSummary(questID)
    local summary, objectives = ns.Services.Quests.LogSummary(questID)
    if not summary and #objectives == 0 then
        local stored = ns.Services.QuestTexts.Part(questID, "o")
        if stored then
            GameTooltip:AddLine(stored, 1, 1, 1, true)
        end
        local muted = Theme.colors.muted
        GameTooltip:AddLine(ns.L["Not in your quest log."], muted[1], muted[2], muted[3], true)
        return
    end

    if summary then
        GameTooltip:AddLine(summary, 1, 1, 1, true)
    end
    for _, objective in ipairs(objectives) do
        local shade = objective.finished and 0.5 or 1
        GameTooltip:AddLine("- " .. objective.text, shade, shade, shade, true)
    end
end

function Widgets.ShowEntryTooltip(row)
    local entry = row.entry
    if not entry or not (entry.itemID or entry.spellID or entry.note or entry.questSummary or entry.passage) then
        return
    end

    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if entry.itemID then
        GameTooltip:SetItemByID(entry.itemID)
    elseif entry.spellID then
        GameTooltip:SetSpellByID(entry.spellID)
    else
        GameTooltip:SetText(entry.text)
    end
    if entry.questSummary then
        addQuestSummary(entry.questSummary)
    end
    if entry.questKind then
        local accent = Theme.colors.accent
        GameTooltip:AddLine(Widgets.QuestMarkLabel(entry.questKind), accent[1], accent[2], accent[3])
    end
    if entry.passage then
        GameTooltip:AddLine(entry.passage, 1, 1, 1, true)
    end
    if entry.note then
        GameTooltip:AddLine(entry.note, entry.noteColor[1], entry.noteColor[2], entry.noteColor[3])
    end
    GameTooltip:Show()
end

function Widgets.HideEntryTooltip()
    GameTooltip:Hide()
end

-- Hidden rows keep their portrait, because drawing it again is slow. Portraits
-- frees the oldest hidden ones beyond its limit; they are drawn again here.
local function restorePortrait(row)
    if row.hasPortrait then
        setIcon(row, row.entry)
    end
end

-- One row of a list. `SetEntry` takes a table with these optional fields:
-- text, subtitle (second line), aside (a note on the line of the text, right
-- before the value), value and valueColor (right side), color, icon or
-- iconAtlas, iconSize (instead of the list's), iconPlain (without border),
-- band (a background band), card (a color: the row is a card tinted in it, see
-- Widgets.CardColor for rows without one) with
-- share (from 0 to 1, a bar at the lower edge of the card),
-- portrait (creature id, shown instead of the icon), mapSpot (a place whose piece of the map is shown instead of the icon),
-- iconInset, borderColor, unknown (greyed out; a colour of its own keeps the
-- text coloured), markUnusable (with itemID: a red icon while the player
-- cannot use the item), dimmed (grey text and a grey
-- background, for entries that are hidden but shown on request), fadedIcon (a
-- grey icon only, the text keeps its colour), questKind, passage (a longer
-- text for the tooltip, wrapped), onClick (called instead of opening a record
-- in lists of detail views),
-- bar (share from 0 to 1 next to the value) with barWidth and barColor,
-- height (instead of the list's row height), indent, fold ("expanded" or
-- "collapsed" shows an arrow left of the icon, "none" only keeps its column)
-- for trees, and header with collapsed for group headers. `fontGroup` names the size option of its texts.
function Widgets.CreateListRow(parent, rowHeight, iconSize, fontGroup)
    fontGroup = fontGroup or "lists"
    local accent = Theme.colors.accent
    local border = Theme.colors.border

    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(rowHeight)
    row.iconSize = iconSize or rowHeight - 10
    row.fontGroup = fontGroup
    row.selectable = false
    row.hasPortrait = false
    row.card = false
    -- Whether rows without a color of their own are cards too, and the tab
    -- whose tint they take.
    row.cards = false
    row.kind = false
    row.round = false
    row.iconMasks = false
    -- Key and position of the entry a list drew on the row, false before.
    row.shownKey = false
    row.y = false

    row.selectedTexture = row:CreateTexture(nil, "BACKGROUND")
    row.selectedTexture:SetAllPoints()
    row.selectedTexture:SetColorTexture(accent[1], accent[2], accent[3], 0.14)
    row.selectedTexture:Hide()

    local dimmedBackground = Theme.colors.dimmedBackground
    row.dimmedTexture = row:CreateTexture(nil, "BACKGROUND")
    row.dimmedTexture:SetAllPoints()
    row.dimmedTexture:SetColorTexture(
        dimmedBackground[1],
        dimmedBackground[2],
        dimmedBackground[3],
        dimmedBackground[4]
    )
    row.dimmedTexture:Hide()

    row.selectedEdge = row:CreateTexture(nil, "ARTWORK")
    row.selectedEdge:SetWidth(2)
    row.selectedEdge:SetPoint("TOPLEFT")
    row.selectedEdge:SetPoint("BOTTOMLEFT")
    row.selectedEdge:SetColorTexture(accent[1], accent[2], accent[3], 0.9)
    row.selectedEdge:Hide()

    -- Only rows that can be clicked react to the mouse.
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.08)
    row.highlight:Hide()

    row.divider = row:CreateTexture(nil, "BACKGROUND")
    row.divider:SetHeight(1)
    row.divider:SetPoint("BOTTOMLEFT")
    row.divider:SetPoint("BOTTOMRIGHT")
    row.divider:SetColorTexture(border[1], border[2], border[3], 0.3)

    -- A band behind rows that head a tree, such as a quest among the errands.
    local band = Theme.colors.border
    row.band = row:CreateTexture(nil, "BACKGROUND")
    row.band:SetAllPoints()
    row.band:SetColorTexture(band[1], band[2], band[3], 0.22)
    row.band:Hide()

    row.headerBar = row:CreateTexture(nil, "BACKGROUND")
    row.headerBar:SetPoint("BOTTOMRIGHT", 0, 1)
    Theme.FadeRight(row.headerBar, accent, 0.16)
    row.headerBar:Hide()
    row.headerLine = row:CreateTexture(nil, "BORDER")
    row.headerLine:SetHeight(1)
    row.headerLine:SetPoint("BOTTOMLEFT", row.headerBar, "BOTTOMLEFT")
    row.headerLine:SetPoint("BOTTOMRIGHT", row.headerBar, "BOTTOMRIGHT")
    row.headerLine:SetColorTexture(border[1], border[2], border[3], 0.7)
    row.headerLine:Hide()

    row.headerIcon = row:CreateTexture(nil, "ARTWORK")
    row.headerIcon:SetPoint("CENTER", row, "RIGHT", -16, 0)
    row.headerIcon:Hide()

    -- The border is a slightly larger square behind the icon. The dark square
    -- between them keeps it from shining through transparent icons.
    row.iconBorder = row:CreateTexture(nil, "BORDER", nil, 0)
    row.iconBorder:SetSize(row.iconSize + 2, row.iconSize + 2)
    row.iconBack = row:CreateTexture(nil, "BORDER", nil, 1)
    row.iconBack:SetPoint("TOPLEFT", row.iconBorder, "TOPLEFT", 1, -1)
    row.iconBack:SetPoint("BOTTOMRIGHT", row.iconBorder, "BOTTOMRIGHT", -1, 1)
    row.iconBack:SetColorTexture(0.04, 0.03, 0.02, 1)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER", row.iconBorder, "CENTER", 0, 0)

    row.foldArrow = row:CreateTexture(nil, "ARTWORK")
    row.foldArrow:SetSize(FOLD_WIDTH - 2, FOLD_WIDTH - 2)
    row.foldArrow:SetAtlas(FOLD_ARROW)
    row.foldArrow:Hide()

    row.questMark = row:CreateTexture(nil, "OVERLAY")
    row.questMark:Hide()

    -- Rows of records that are goals carry a star on their icon.
    row.goalMark = row:CreateTexture(nil, "OVERLAY", nil, 1)
    row.goalMark:SetTexture(ns.Constants.icons.goalStar)
    row.goalMark:SetSize(12, 12)
    row.goalMark:SetPoint("CENTER", row.iconBorder, "TOPRIGHT", -2, -2)
    row.goalMark:Hide()

    row.text = Theme.CreateText(row, "GameFontHighlight", "", fontGroup)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    row.subtitle = Theme.CreateMutedText(row, "", fontGroup)
    row.subtitle:SetJustifyH("LEFT")
    row.subtitle:SetWordWrap(false)

    row.aside = Theme.CreateMutedText(row, "", fontGroup)
    row.aside:SetJustifyH("RIGHT")
    row.aside:SetWordWrap(false)

    row.value = Theme.CreateMutedText(row, "", fontGroup)
    row.value:SetJustifyH("RIGHT")
    row.value:SetWordWrap(false)

    row.bar = row:CreateTexture(nil, "BORDER")
    row.bar:SetSize(BAR_WIDTH, BAR_HEIGHT)
    row.bar:SetColorTexture(0.04, 0.03, 0.02, 0.9)

    row.barFill = row:CreateTexture(nil, "ARTWORK")
    row.barFill:SetHeight(BAR_HEIGHT)
    row.barFill:SetPoint("LEFT", row.bar, "LEFT", 0, 0)

    row.SetEntry = setEntry

    function row:SetSelected(selected)
        self.selectedTexture:SetShown(selected)
        self.selectedEdge:SetShown(selected)
        if self.card then
            local color = selected and accent or border
            for _, edge in ipairs(self.card.edges) do
                edge:SetColorTexture(color[1], color[2], color[3], selected and 0.9 or 0.7)
            end
        end
    end

    row:SetScript("OnEnter", Widgets.ShowEntryTooltip)
    row:SetScript("OnLeave", Widgets.HideEntryTooltip)
    row:SetScript("OnShow", restorePortrait)

    return row
end

-- `onSelect` receives the entry of a clicked row and `onRightClick` the entry
-- and the row of a right-clicked one. `iconSize` overrides the size of the icons
-- that follows from `rowHeight`; `foldSigns` shows a plus or a minus instead of
-- the arrow of rows that fold. With `selectable`, every row reacts to the mouse, not
-- only those that open another entry. With `noScrollBar` the rows take the
-- whole width and the list does not scroll: its owner fits its height to them.
-- Rows are cards; `kind` is the tab whose tint those without another color take.
-- With `hideScrollBar` the bar only shows while there is something to scroll.
function Widgets.CreateScrollList(parent, options)
    local rowHeight = options.rowHeight or 30
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    -- Room the template's bar takes right of the rows.
    local barWidth = 20
    local bar = scroll.ScrollBar
    if options.noScrollBar and bar then
        barWidth = 0
        -- The template shows its bar again whenever the scroll range changes.
        bar:HookScript("OnShow", bar.Hide)
        bar:Hide()
    elseif options.hideScrollBar and bar then
        -- Read by the template.
        scroll.scrollBarHideable = true
        bar:Hide()
    end
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local list = {
        scroll = scroll,
        content = content,
        rowHeight = rowHeight,
        data = {},
        slots = {},
        -- Top edge of every entry, because headers are lower than other rows.
        offsets = {},
        totalHeight = 0,
        selectedKey = nil,
        onSelect = options.onSelect,
        onRightClick = options.onRightClick,
    }

    list.emptyLabel = Theme.CreateMutedText(content, "", "lists")
    list.emptyLabel:SetPoint("TOPLEFT", 8, -8)

    local updateRows

    local function ensureSlots()
        local needed = math.ceil(scroll:GetHeight() / math.min(rowHeight, HEADER_HEIGHT)) + 2
        while #list.slots < needed do
            local row = Widgets.CreateListRow(content, rowHeight, options.iconSize)
            row.selectable = options.selectable == true
            row.foldSigns = options.foldSigns == true
            row.cards = true
            row.kind = options.kind or false
            row:Hide()
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            row:SetScript("OnClick", function(self, button)
                local entry = self.entry
                if not entry then
                    return
                end

                if button == "RightButton" then
                    if entry.spot then
                        ns.Services.Locations.SetWaypoint(entry.spot, entry.spot.label)
                    elseif list.onRightClick then
                        list.onRightClick(entry, self)
                    end
                elseif not Widgets.LinkEntryToChat(entry) and list.onSelect then
                    list.onSelect(entry)
                end
            end)
            list.slots[#list.slots + 1] = row
        end
    end

    local function heightOf(entry)
        return entry.height or entry.header and HEADER_HEIGHT or rowHeight
    end

    local function measure()
        local offsets = wipe(list.offsets)
        local y = 0
        for index = 1, #list.data do
            offsets[index] = y
            y = y + heightOf(list.data[index])
        end
        list.totalHeight = y
    end

    -- The last entry that starts at or above the scroll position.
    local function firstVisible(position)
        local low, high = 1, #list.offsets
        while low < high do
            local middle = math.ceil((low + high) / 2)
            if list.offsets[middle] <= position then
                low = middle
            else
                high = middle - 1
            end
        end

        return low
    end

    -- Scrolling calls this for every step. An entry keeps its row while
    -- scrolling, so only rows that show another entry or moved are drawn again;
    -- `redraw` draws all of them, after the data, the fonts or the width changed.
    local lastFirst
    local function drawRows(redraw)
        ensureSlots()

        local firstIndex = firstVisible(scroll:GetVerticalScroll())
        if not redraw then
            if firstIndex == lastFirst then
                return
            end
            Portraits.Hold()
        end
        lastFirst = firstIndex

        local slotCount = #list.slots
        for dataIndex = firstIndex, firstIndex + slotCount - 1 do
            local row = list.slots[(dataIndex - 1) % slotCount + 1]
            local entry = list.data[dataIndex]

            if entry then
                local y = -list.offsets[dataIndex]
                if redraw or row.entry ~= entry or row.y ~= y then
                    row.y = y
                    row.shownKey = entry.key
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
                    row:SetHeight(heightOf(entry))
                    row:SetEntry(entry)
                    row:SetSelected(list.selectedKey ~= nil and entry.key == list.selectedKey)
                end
                row:Show()
            else
                row.shownKey = false
                row:Hide()
            end
        end

        list.emptyLabel:SetShown(#list.data == 0)
    end

    updateRows = function()
        drawRows(true)
    end

    local function scrollRows()
        drawRows(false)
    end

    -- Marks the selected row without drawing the others again.
    local function markSelected()
        for _, row in ipairs(list.slots) do
            row:SetSelected(list.selectedKey ~= nil and row.shownKey == list.selectedKey)
        end
    end

    local function resizeContent()
        content:SetSize(math.max(1, scroll:GetWidth() - barWidth), math.max(1, list.totalHeight))
        updateRows()
    end

    scroll:SetScript("OnSizeChanged", resizeContent)
    Theme.OnFontsChanged(updateRows)
    scroll:EnableMouseWheel(not options.noScrollBar)
    -- The template owns OnVerticalScroll/OnMouseWheel (scrollbar sync and wheel
    -- handling), so only observe the scroll position instead of replacing it.
    scroll:HookScript("OnVerticalScroll", scrollRows)

    function list:SetData(data)
        self.data = data
        measure()
        if self.groupToggle then
            self.groupToggle:Sync()
        end
        resizeContent()
    end

    function list:SetSelected(key)
        self.selectedKey = key
        markSelected()
    end

    function list:GetSelected()
        return self.selectedKey
    end

    function list:SetEmptyText(text)
        self.emptyLabel:SetText(text or "")
    end

    function list:Refresh()
        resizeContent()
    end

    function list:ScrollToTop()
        self.scroll:SetVerticalScroll(0)
        scrollRows()
    end

    return list
end

-- List for detail views. Rows with `moduleID` and `target` open that record in
-- its tab; rows with a `spot` show it on the map; group headers collapse and
-- call `onToggle` to rebuild the data. Lists without groups omit `onToggle`.
-- A row's own `onRightClick` handles its right click.
-- `rowHeight` defaults to one line of text.
function Widgets.CreateLinkList(parent, onToggle, rowHeight)
    local list = Widgets.CreateScrollList(parent, {
        rowHeight = rowHeight or ns.Constants.layout.rowHeight,
        onSelect = function(entry)
            if entry.header then
                Widgets.ToggleGroup(entry.groupKey)
                onToggle()
            elseif entry.spot then
                ns.UI.MapPins.Show(entry.spots, entry.spot)
            elseif entry.onClick then
                entry.onClick(entry)
            elseif entry.target then
                ns.UI.Book:Select(entry.moduleID, entry.target)
            end
        end,
        onRightClick = function(entry, row)
            if entry.onRightClick then
                entry.onRightClick(entry, row)
            end
        end,
    })

    if onToggle then
        local toggle = Widgets.CreateGroupToggle(list.scroll, list, onToggle)
        toggle:SetPoint("BOTTOMRIGHT", list.scroll, "TOPRIGHT", -8, 4)
    end

    return list
end
