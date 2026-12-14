local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local ROW_HEIGHT = 16
local FONT_HEIGHT = 10

local CHARACTER_COLOR = ("|cff%02x%02x%02x"):format(
    math.floor(Theme.colors.muted[1] * 255),
    math.floor(Theme.colors.muted[2] * 255),
    math.floor(Theme.colors.muted[3] * 255)
)

-- Date of a record for a fact list, followed by the character that made the
-- record when it is known. Either of them can be missing.
function Widgets.RecordText(timestamp, character)
    local text = ns.Util.FormatRecentTime(timestamp)
    if character then
        local name = CHARACTER_COLOR .. character .. "|r"
        text = text ~= "" and (text .. "   " .. name) or name
    end

    return text
end

-- Two aligned columns: muted labels on the left, values on the right. The
-- caller anchors `frame`; its height follows the number of facts.
function Widgets.CreateFactList(parent, labelWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local list = { frame = frame, rows = {}, count = 0 }

    local function layout()
        local offset = Theme.FontOffset("details")
        local rowHeight = ROW_HEIGHT + offset
        local width = labelWidth * (FONT_HEIGHT + offset) / FONT_HEIGHT
        for index, row in ipairs(list.rows) do
            local y = -(index - 1) * rowHeight
            row.label:SetPoint("TOPLEFT", 0, y)
            row.label:SetWidth(width)
            row.value:SetPoint("TOPLEFT", width + 8, y)
        end
        frame:SetHeight(math.max(1, list.count * rowHeight))
    end
    Theme.OnFontsChanged(layout)

    local function createRow(index)
        local label = Theme.CreateText(frame, "GameFontHighlightSmall", "", "details")
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        Theme.Colorize(label, Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])

        local value = Theme.CreateText(frame, "GameFontHighlightSmall", "", "details")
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

        self.count = #facts
        layout()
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
