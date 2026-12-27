local _, ns = ...

-- The crafting professions above the list of the professions tab: one line each
-- with icon, name, skill bar and skill, set apart from the list by a divider.
-- Professions without recipes, such as mining or fishing, are left out. A click
-- filters the list by profession.
local L = ns.L
local Theme = ns.UI.Theme

local ProfessionBar = {}
ns.Modules.CraftingProfessionBar = ProfessionBar

-- Lines are cards; two pixels of their height are the gap to the next one.
local LINE_HEIGHT = 24
local ICON_SIZE = 16
local SKILL_BAR_WIDTH = 70
local SKILL_BAR_HEIGHT = 6
local VALUE_WIDTH = 56
-- Room below the lines for the divider.
local DIVIDER_SPACE = 6

local function showTooltip(line)
    local profession = line.profession
    local accent = Theme.colors.accent
    GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
    GameTooltip:SetText(profession.name, accent[1], accent[2], accent[3])
    GameTooltip:AddLine(L["%d recipes · %dx crafted"]:format(profession.known, profession.crafts), 1, 1, 1)
    GameTooltip:AddLine(L["Click shows only this profession, a second click all again."], 0.66, 0.6, 0.5, true)
    GameTooltip:Show()
end

local function hideTooltip()
    GameTooltip:Hide()
end

local function click(line)
    line.onClick(line.profession.name)
end

local function createLine(bar, onClick)
    local accent = Theme.colors.accent
    local line = CreateFrame("Button", nil, bar)
    line:SetHeight(LINE_HEIGHT)
    line.card = false

    line.selected = line:CreateTexture(nil, "BACKGROUND")
    line.selected:SetAllPoints()
    line.selected:SetColorTexture(accent[1], accent[2], accent[3], 0.14)

    local highlight = line:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.08)

    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(ICON_SIZE, ICON_SIZE)
    line.icon:SetPoint("LEFT", 4, 0)
    line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    line.value = Theme.CreateMutedText(line, "", "lists")
    line.value:SetWidth(VALUE_WIDTH)
    line.value:SetPoint("RIGHT", -4, 0)
    line.value:SetJustifyH("RIGHT")

    line.track = line:CreateTexture(nil, "BORDER")
    line.track:SetSize(SKILL_BAR_WIDTH, SKILL_BAR_HEIGHT)
    line.track:SetPoint("RIGHT", line.value, "LEFT", -6, 0)
    line.track:SetColorTexture(0.04, 0.03, 0.02, 0.9)

    line.fill = line:CreateTexture(nil, "ARTWORK")
    line.fill:SetHeight(SKILL_BAR_HEIGHT)
    line.fill:SetPoint("LEFT", line.track, "LEFT", 0, 0)
    line.fill:SetColorTexture(accent[1], accent[2], accent[3], 0.85)

    line.name = Theme.CreateText(line, "GameFontHighlightSmall", "", "lists")
    line.name:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
    line.name:SetPoint("RIGHT", line.track, "LEFT", -6, 0)
    line.name:SetJustifyH("LEFT")
    line.name:SetWordWrap(false)

    line.onClick = onClick
    line:SetScript("OnClick", click)
    line:SetScript("OnEnter", showTooltip)
    line:SetScript("OnLeave", hideTooltip)

    return line
end

local function showProfession(line, profession, selected)
    local share = profession.max > 0 and ns.Util.Clamp(profession.skill / profession.max, 0, 1) or 0
    local text = selected and Theme.colors.accent or Theme.colors.text
    line.profession = profession
    line.icon:SetTexture(profession.icon)
    line.name:SetText(profession.name)
    line.name:SetTextColor(text[1], text[2], text[3])
    line.value:SetText(("%d/%d"):format(profession.skill, profession.max))
    line.fill:SetShown(share > 0)
    line.fill:SetWidth(math.max(1, share * SKILL_BAR_WIDTH))
    line.selected:SetShown(selected)
    line:Show()
    ns.Widgets.DrawCard(line, ns.Constants.kindColors.crafting, 0, 0)
end

-- `onClick(name)` receives the name of a clicked profession. The caller anchors
-- the top of the bar; its height follows the number of professions.
function ProfessionBar.Create(parent, onClick)
    local border = Theme.colors.border
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(1)
    local lines = {}

    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetPoint("TOPLEFT")
    background:SetPoint("BOTTOMRIGHT", 0, DIVIDER_SPACE)
    background:SetColorTexture(0, 0, 0, 0.25)

    local divider = bar:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("BOTTOMLEFT")
    divider:SetPoint("BOTTOMRIGHT")
    divider:SetColorTexture(border[1], border[2], border[3], 0.9)

    -- Shows the professions with recipes of `professions` from
    -- Crafting.ProfessionSummary; `selected` is the set of chosen names.
    function bar:SetProfessions(professions, selected)
        local shown = 0
        for _, profession in ipairs(professions) do
            if profession.known > 0 or profession.crafts > 0 then
                shown = shown + 1
                local line = lines[shown]
                if not line then
                    line = createLine(self, onClick)
                    line:SetPoint("TOPLEFT", 0, -(shown - 1) * LINE_HEIGHT)
                    line:SetPoint("TOPRIGHT", 0, -(shown - 1) * LINE_HEIGHT)
                    lines[shown] = line
                end
                showProfession(line, profession, selected[profession.name] == true)
            end
        end
        for index = shown + 1, #lines do
            lines[index]:Hide()
        end

        -- A frame of height 0 would lose its size, so an empty bar keeps one pixel.
        background:SetShown(shown > 0)
        divider:SetShown(shown > 0)
        self:SetHeight(shown > 0 and shown * LINE_HEIGHT + DIVIDER_SPACE or 1)
    end

    return bar
end
