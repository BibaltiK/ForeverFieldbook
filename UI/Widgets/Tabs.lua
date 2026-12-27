local _, ns = ...

local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.UI.Theme
local Constants = ns.Constants

local TAB_HEIGHT = 26
local SECTION_HEIGHT = 18
local ICON_SIZE = 24
-- Share of the remaining way that the marker moves per second.
local GLIDE_SPEED = 14

-- A bar that fades out to the right.
local function setFade(texture, alpha)
    local accent = Theme.colors.accent
    texture:SetColorTexture(1, 1, 1, 1)
    texture:SetGradient(
        "HORIZONTAL",
        CreateColor(accent[1], accent[2], accent[3], alpha),
        CreateColor(accent[1], accent[2], accent[3], 0)
    )
end

-- The mark of the open tab. It glides to its new place.
local function createMarker(bar)
    local accent = Theme.colors.accent
    local marker = CreateFrame("Frame", nil, bar)
    -- Below the buttons, so it never covers their text.
    marker:SetFrameLevel(bar:GetFrameLevel())
    marker:SetHeight(TAB_HEIGHT)
    marker:Hide()

    local fade = marker:CreateTexture(nil, "BACKGROUND")
    fade:SetAllPoints()
    setFade(fade, 0.28)

    local edge = marker:CreateTexture(nil, "ARTWORK")
    edge:SetWidth(3)
    edge:SetPoint("TOPLEFT", 0, -2)
    edge:SetPoint("BOTTOMLEFT", 0, 2)
    edge:SetColorTexture(accent[1], accent[2], accent[3], 1)

    local position, target

    local function place()
        marker:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -position)
        marker:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -position)
    end

    local function glide(_, elapsed)
        position = position + (target - position) * math.min(1, elapsed * GLIDE_SPEED)
        if math.abs(target - position) < 0.5 then
            position = target
            marker:SetScript("OnUpdate", nil)
        end
        place()
    end

    function marker:MoveTo(top)
        if target == top then
            return
        end

        target = top
        if position then
            self:SetScript("OnUpdate", glide)
        else
            position = top
            place()
            self:Show()
        end
    end

    return marker
end

local function showTooltip(button)
    if button.newCount > 0 then
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(button.label:GetText())
        GameTooltip:AddLine(
            L["%d |4new entry:new entries; since you last opened this tab"]:format(button.newCount),
            1,
            1,
            1
        )
        GameTooltip:Show()
    end
end

local function hideTooltip()
    GameTooltip:Hide()
end

local function createTab(bar, entry, onSelect)
    local accent = Theme.colors.accent
    local positive = Theme.colors.positive

    local button = CreateFrame("Button", nil, bar)
    button.moduleID = entry.id
    button.newCount = 0
    button:SetHeight(TAB_HEIGHT)

    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    setFade(hover, 0.12)

    button.ring = Theme.CreateCircle(button, "BACKGROUND", 1)
    button.ring:SetSize(ICON_SIZE, ICON_SIZE)
    button.ring:SetPoint("LEFT", 9, 0)
    button.icon = Theme.CreateCircle(button, "ARTWORK")
    button.icon:SetSize(ICON_SIZE - 3, ICON_SIZE - 3)
    button.icon:SetPoint("CENTER", button.ring, "CENTER", 0, 0)
    button.icon:SetTexture(entry.icon or Constants.icons.notes)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    button.new = Theme.CreateText(button, "GameFontHighlightSmall", "", "tabs")
    button.new:SetPoint("RIGHT", -8, 0)
    button.new:SetTextColor(positive[1], positive[2], positive[3])

    button.label = Theme.CreateText(button, "GameFontNormalMed1", L[entry.title], "tabs")
    button.label:SetPoint("LEFT", button.ring, "RIGHT", 8, 0)
    button.label:SetPoint("RIGHT", button.new, "LEFT", -4, 0)
    button.label:SetJustifyH("LEFT")
    button.label:SetWordWrap(false)

    function button:SetSelected(selected)
        local ring = selected and accent or Theme.colors.border
        local text = selected and accent or Theme.colors.text
        self.ring:SetColorTexture(ring[1], ring[2], ring[3], 1)
        self.icon:SetAlpha(selected and 1 or 0.8)
        self.label:SetTextColor(text[1], text[2], text[3])
    end

    button:SetScript("OnClick", function(self)
        onSelect(self.moduleID)
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", hideTooltip)

    return button
end

-- Vertical tab strip. Entries are the module definitions of the registry in
-- their order; a title precedes the first tab of every `section`.
function Widgets.CreateTabs(parent, entries, onSelect)
    local bar = CreateFrame("Frame", nil, parent)
    local marker = createMarker(bar)
    local buttons = {}
    local activeID

    local y = 0
    local section
    for index = 1, #entries do
        local entry = entries[index]
        if entry.section ~= section then
            section = entry.section
            local heading = Widgets.CreateHeading(bar, L[section], "tabs", "GameFontNormalSmall")
            heading:SetPoint("TOPLEFT", 4, -(y + 4))
            heading:SetPoint("TOPRIGHT", 0, -(y + 4))
            y = y + SECTION_HEIGHT
        end

        local button = createTab(bar, entry, onSelect)
        button.top = y
        button:SetPoint("TOPLEFT", 0, -y)
        button:SetPoint("TOPRIGHT", 0, -y)
        button:SetSelected(false)
        buttons[index] = button
        y = y + TAB_HEIGHT
    end

    function bar:SetActive(id)
        activeID = id
        for index = 1, #buttons do
            local button = buttons[index]
            local selected = button.moduleID == id
            button:SetSelected(selected)
            if selected then
                marker:MoveTo(button.top)
            end
        end
    end

    function bar:GetActive()
        return activeID
    end

    -- `countNew` returns the number of new entries of a tab.
    function bar:RefreshNew(countNew)
        for index = 1, #buttons do
            local button = buttons[index]
            button.newCount = button.moduleID ~= activeID and countNew(button.moduleID) or 0
            button.new:SetText(button.newCount > 0 and "+" .. button.newCount or "")
        end
    end

    bar.buttons = buttons
    bar.totalHeight = y
    return bar
end
