local _, ns = ...

local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local ROW_HEIGHT = 16
local FONT_HEIGHT = 10
-- Space between the line of a heading and its first fact.
local HEADING_GAP = 5
-- Space between a label and its value, and below a value of several lines.
local VALUE_GAP, LINE_GAP = 8, 4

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

-- Facts below a golden heading with a line: muted labels at the left, values at
-- the right edge, where long ones wrap. The caller anchors `frame` and calls
-- `SetWidth`; the height follows the facts, and without facts it is hidden.
function Widgets.CreateFactGroup(parent, title)
    local frame = CreateFrame("Frame", nil, parent)
    local group = { frame = frame, rows = {}, count = 0, width = 1 }

    local heading = Theme.CreateText(frame, "GameFontHighlightSmall", title, "details")
    heading:SetPoint("TOPLEFT")
    heading:SetTextColor(unpack(Theme.colors.accent))

    local border = Theme.colors.border
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetColorTexture(border[1], border[2], border[3], border[4])

    local function layout()
        local rowHeight = ROW_HEIGHT + Theme.FontOffset("details")
        line:SetPoint("TOPLEFT", 0, -rowHeight)
        line:SetPoint("TOPRIGHT", 0, -rowHeight)
        local y = rowHeight + HEADING_GAP
        for index, row in ipairs(group.rows) do
            row.label:SetPoint("TOPLEFT", 0, -y)
            row.value:SetPoint("TOPRIGHT", 0, -y)
            if index <= group.count then
                row.value:SetWidth(math.max(1, group.width - row.label:GetUnboundedStringWidth() - VALUE_GAP))
                local height = math.max(rowHeight, row.value:GetStringHeight() + LINE_GAP)
                if row.button then
                    row.button:SetPoint("TOPLEFT", 0, 2 - y)
                    row.button:SetSize(group.width, height)
                end
                y = y + height
            end
        end
        frame:SetHeight(y)
    end
    Theme.OnFontsChanged(layout)

    local function createRow(index)
        local label = Theme.CreateText(frame, "GameFontHighlightSmall", "", "details")
        label:SetWordWrap(false)

        local value = Theme.CreateText(frame, "GameFontHighlightSmall", "", "details")
        value:SetJustifyH("RIGHT")
        value:SetJustifyV("TOP")

        local row = { label = label, value = value }
        group.rows[index] = row
        return row
    end

    -- Only facts that react to a click have a button.
    local function setClick(row, onClick, hint)
        if onClick and not row.button then
            local accent = Theme.colors.accent
            local button = CreateFrame("Button", nil, frame)
            local highlight = button:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints()
            highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.12)
            button:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(row.hint, 1, 1, 1)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            button:SetScript("OnClick", function(self)
                row.onClick(self)
            end)
            row.button = button
        end
        row.onClick, row.hint = onClick, hint
        if row.button then
            row.button:SetShown(onClick ~= nil)
        end
    end

    -- `facts` is a list of { label, value, color, onClick, hint }. `color` is
    -- optional and applies to both texts. With `onClick` the value is golden and
    -- the row can be clicked; `hint` is its tooltip.
    function group:SetFacts(facts)
        for index = 1, math.max(#facts, #self.rows) do
            local fact = facts[index]
            local row = self.rows[index] or createRow(index)
            local color = fact and fact[3]
            row.label:SetText(fact and fact[1] or "")
            row.label:SetTextColor(unpack(color or Theme.colors.muted))
            row.value:SetText(fact and fact[2] or "")
            local onClick = fact and fact.onClick
            row.value:SetTextColor(unpack(color or onClick and Theme.colors.accent or Theme.colors.text))
            setClick(row, onClick, fact and fact.hint)
        end

        self.count = #facts
        frame:SetShown(self.count > 0)
        layout()
    end

    function group:SetWidth(width)
        self.width = width
        frame:SetWidth(width)
        layout()
    end

    function group:SetTitle(text)
        heading:SetText(text)
    end

    group:SetFacts({})
    return group
end

-- A fact with the names of the zones in `mapIDs`, or nil when none is known. A
-- click shows the zone on the overview, or a menu to choose from several.
function Widgets.ZoneFact(mapIDs)
    -- Maps with the same name, such as the floors of a cave, are one place.
    local names, added = {}, {}
    for _, mapID in ipairs(mapIDs) do
        local name = ns.Compat.MapName(mapID)
        if name and not added[name] then
            added[name] = true
            names[#names + 1] = name
        end
    end
    if #names == 0 then
        return nil
    end

    table.sort(names)
    return {
        #names == 1 and L["Zone"] or (L["Zones: %d"]):format(#names),
        table.concat(names, ", "),
        hint = L["Click: show the zone on the overview"],
        onClick = function(owner)
            if #names == 1 then
                ns.UI.Book:Select("dashboard", names[1])
                return
            end

            MenuUtil.CreateContextMenu(owner, function(_, root)
                root:CreateTitle(L["Overview"])
                for _, name in ipairs(names) do
                    root:CreateButton(name, function()
                        ns.UI.Book:Select("dashboard", name)
                    end)
                end
            end)
        end,
    }
end

-- The player's own skill in an Enum.Profession, for a fact list.
function Widgets.SkillText(profession)
    local skill, maximum, modifier = ns.Compat.ProfessionSkill(profession)
    if not skill then
        return L["not learned"]
    end

    local text = ("%d / %d"):format(skill, maximum)
    return modifier > 0 and ("%s (+%d)"):format(text, modifier) or text
end
