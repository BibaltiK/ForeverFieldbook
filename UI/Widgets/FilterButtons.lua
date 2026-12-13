local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

-- Underlined text button for filter rows. onClick receives the filter id.
function Widgets.CreateFilterButton(parent, filterID, label, onClick)
    local button = CreateFrame("Button", nil, parent)
    button.filterID = filterID
    button:SetHeight(22)

    button.label = Theme.CreateMutedText(button, label)
    button.label:SetPoint("LEFT")
    button.label:SetPoint("RIGHT")
    button.label:SetJustifyH("CENTER")
    button.label:SetWordWrap(false)

    button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
    button.highlight:SetAllPoints()
    button.highlight:SetColorTexture(1, 1, 1, 0.05)

    button.underline = button:CreateTexture(nil, "ARTWORK")
    button.underline:SetHeight(1)
    button.underline:SetPoint("BOTTOMLEFT")
    button.underline:SetPoint("BOTTOMRIGHT")
    button.underline:SetColorTexture(0.86, 0.73, 0.42, 0.9)
    button.underline:Hide()

    button:SetScript("OnClick", function(self)
        onClick(self.filterID)
    end)

    return button
end

-- Splits the list width evenly between the tabs, with the same gaps the browsers use.
function Widgets.FilterButtonWidth(count, totalWidth)
    return (totalWidth - 16 - (count - 1) * 4) / count
end

function Widgets.UpdateFilterButtons(buttons, activeID)
    for index = 1, #buttons do
        local button = buttons[index]
        local active = button.filterID == activeID
        local color = active and Theme.colors.accent or Theme.colors.muted

        button.underline:SetShown(active)
        button.label:SetTextColor(color[1], color[2], color[3])
    end
end
