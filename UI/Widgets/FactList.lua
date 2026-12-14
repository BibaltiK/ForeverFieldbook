local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local ROW_HEIGHT = 16

-- Two aligned columns: muted labels on the left, values on the right. The
-- caller anchors `frame`; its height follows the number of facts.
function Widgets.CreateFactList(parent, labelWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local list = { frame = frame, rows = {} }

    local function createRow(index)
        local y = -(index - 1) * ROW_HEIGHT
        local label = Theme.CreateText(frame, "GameFontHighlightSmall", "")
        label:SetPoint("TOPLEFT", 0, y)
        label:SetWidth(labelWidth)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        Theme.Colorize(label, Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])

        local value = Theme.CreateText(frame, "GameFontHighlightSmall", "")
        value:SetPoint("TOPLEFT", labelWidth + 8, y)
        value:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        value:SetJustifyH("LEFT")
        value:SetWordWrap(false)

        local row = { label = label, value = value }
        list.rows[index] = row
        return row
    end

    -- `facts` is a list of { label, value } pairs.
    function list:SetFacts(facts)
        for index = 1, math.max(#facts, #self.rows) do
            local fact = facts[index]
            local row = self.rows[index] or createRow(index)
            row.label:SetText(fact and fact[1] or "")
            row.value:SetText(fact and fact[2] or "")
        end

        frame:SetHeight(math.max(1, #facts * ROW_HEIGHT))
    end

    list:SetFacts({})
    return list
end

-- The player's own skill in an Enum.Profession, for a fact list.
function Widgets.SkillText(profession)
    local skill, maximum, modifier = ns.Compat.ProfessionSkill(profession)
    if not skill then
        return ns.L["not learned"]
    end

    local text = ("%d / %d"):format(skill, maximum)
    return modifier > 0 and ("%s (+%d)"):format(text, modifier) or text
end
