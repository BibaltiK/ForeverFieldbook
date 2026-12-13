local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme
local Constants = ns.Constants

local TAB_WIDTH = 168
local TAB_HEIGHT = 34
local TAB_GAP = 6

-- Vertical tab strip. Entries are module definitions ({ id, title }) from the
-- registry, so ordering always follows ns.SortedModules().
function Widgets.CreateTabs(parent, entries, onSelect)
    local bar = CreateFrame("Frame", nil, parent)
    local buttons = {}
    local activeID

    local function setActive(id)
        activeID = id
        for index = 1, #buttons do
            local button = buttons[index]
            local selected = button.moduleID == id
            button.selected:SetShown(selected)
            button.accent:SetShown(selected)
            button.icon:SetDesaturated(not selected)
            button.icon:SetAlpha(selected and 1 or 0.75)

            if selected then
                button.label:SetTextColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3])
            else
                button.label:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
            end
        end
    end

    for index = 1, #entries do
        local entry = entries[index]
        local offset = -(index - 1) * (TAB_HEIGHT + TAB_GAP)

        local button = CreateFrame("Button", nil, bar)
        button.moduleID = entry.id
        button:SetSize(TAB_WIDTH, TAB_HEIGHT)
        button:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, offset)
        button:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, offset)

        button.selected = button:CreateTexture(nil, "BACKGROUND")
        button.selected:SetAllPoints()
        button.selected:SetColorTexture(0.86, 0.73, 0.42, 0.1)
        button.selected:Hide()

        button.hover = button:CreateTexture(nil, "HIGHLIGHT")
        button.hover:SetAllPoints()
        button.hover:SetColorTexture(1, 1, 1, 0.05)

        button.accent = button:CreateTexture(nil, "ARTWORK")
        button.accent:SetSize(2, TAB_HEIGHT)
        button.accent:SetPoint("TOPLEFT")
        button.accent:SetColorTexture(0.86, 0.73, 0.42, 0.9)
        button.accent:Hide()

        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetSize(20, 20)
        button.icon:SetPoint("LEFT", 10, 0)
        button.icon:SetTexture(entry.icon or Constants.icons.notes)
        button.icon:SetDesaturated(true)

        button.label = Theme.CreateText(button, "GameFontNormal", entry.title)
        button.label:SetPoint("LEFT", button.icon, "RIGHT", 8, 0)
        button.label:SetPoint("RIGHT", button, "RIGHT", -8, 0)
        button.label:SetJustifyH("LEFT")
        button.label:SetWordWrap(false)

        button:SetScript("OnClick", function(self)
            if onSelect then
                onSelect(self.moduleID)
            end
        end)

        buttons[#buttons + 1] = button
    end

    function bar:SetActive(id)
        setActive(id)
    end

    function bar:GetActive()
        return activeID
    end

    return bar
end
