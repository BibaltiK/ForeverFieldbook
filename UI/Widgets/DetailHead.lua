local _, ns = ...

local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local MARGIN = 16
-- Space between the picture and the texts beside it, and above the name there.
local TEXT_LEFT, TEXT_TOP = 14, 6
local NAME_GAP = 8
-- The first two groups stand side by side while each has the smallest width,
-- which grows with every point of a larger font.
local GROUP_MIN_WIDTH, GROUP_MIN_GROWTH = 170, 14
local GROUP_MAX_WIDTH, SINGLE_MAX_WIDTH = 250, 400
local GROUP_GAP, GROUP_SPACE = 22, 8

-- Space from the head to a list below it, with room for the button that folds
-- all groups.
Widgets.HEAD_LIST_SPACE = 34

-- The head of a detail view: the name of the record and up to three groups of
-- facts on a golden bar. `titles` heads the groups. `options` can hold artWidth
-- and artHeight, the size of a picture the caller places at the top left, and
-- `button`, a button at the top right that the name must not cover. The caller
-- anchors what follows to `frame`.
function Widgets.CreateDetailHead(panel, titles, options)
    local artWidth, artHeight = options and options.artWidth or 0, options and options.artHeight or 0
    local button = options and options.button
    local textLeft = artWidth > 0 and artWidth + TEXT_LEFT or 0
    local textTop = artWidth > 0 and TEXT_TOP or 0

    local frame = CreateFrame("Frame", nil, panel)
    frame:SetPoint("TOPLEFT", MARGIN, -MARGIN)
    frame:SetSize(1, math.max(1, artHeight))
    Theme.AddTitleBar(panel, frame, MARGIN)

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", frame, "TOPLEFT", textLeft, -textTop)
    if button then
        name:SetPoint("RIGHT", button, "LEFT", -8, 0)
    else
        name:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -MARGIN, -MARGIN - textTop)
    end
    name:SetJustifyH("LEFT")

    local head = { frame = frame, name = name, groups = {} }
    for index, title in ipairs(titles) do
        head.groups[index] = Widgets.CreateFactGroup(panel, title)
    end
    local first, second, third = head.groups[1], head.groups[2], head.groups[3]

    -- The third group stands below the others, as wide as both. In a narrow panel
    -- all are stacked, and the third takes the full width below the picture.
    local function layout()
        local inner = math.max(1, panel:GetWidth() - 2 * MARGIN)
        local room = math.max(1, inner - textLeft)
        local smallest = GROUP_MIN_WIDTH + GROUP_MIN_GROWTH * Theme.FontOffset("details")
        local column = (room - GROUP_GAP) / 2
        local wide = column >= smallest
        local beside = wide and second ~= nil and first.count > 0 and second.count > 0
        local width = math.min(room, SINGLE_MAX_WIDTH)
        local thirdWidth = wide and width or inner
        if beside then
            width = math.min(column, math.max(smallest, GROUP_MAX_WIDTH))
            thirdWidth = 2 * width + GROUP_GAP
        end

        -- `bottom` is the lower end of what is placed, from the top of the head.
        local top = textTop + name:GetStringHeight()
        local bottom = top
        local gap = NAME_GAP
        local function place(group, left, groupWidth)
            group:SetWidth(groupWidth)
            if group.count > 0 then
                group.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -bottom - gap)
                bottom = bottom + gap + group.frame:GetHeight()
                gap = GROUP_SPACE
            end
        end

        place(first, textLeft, width)
        if beside then
            second:SetWidth(width)
            second.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", textLeft + width + GROUP_GAP, -top - NAME_GAP)
            bottom = math.max(bottom, top + NAME_GAP + second.frame:GetHeight())
        elseif second then
            place(second, textLeft, width)
        end
        if third then
            if not wide then
                bottom = math.max(bottom, artHeight)
            end
            place(third, wide and textLeft or 0, thirdWidth)
        end
        frame:SetHeight(math.max(1, artHeight, bottom))
    end
    Theme.OnFontsChanged(layout)
    panel:HookScript("OnSizeChanged", layout)

    -- Shows the facts of one record, one list per group.
    function head:SetRecord(title, color, ...)
        name:SetText(title)
        name:SetTextColor(color[1], color[2], color[3])
        for index, group in ipairs(self.groups) do
            group:SetFacts((select(index, ...)) or {})
        end
        layout()
    end

    function head:Clear()
        self:SetRecord(L["No selection"], Theme.colors.muted)
    end

    head:Clear()
    return head
end
