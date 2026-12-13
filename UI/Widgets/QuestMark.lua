local _, ns = ...

local Widgets = ns.Widgets

-- Marks drawn over the item icon, like in the client's bags and loot window.
-- `corner` marks are small and sit in the lower right corner of the icon.
local MARKS = {
    item = {
        texture = "Interface\\ContainerFrame\\UI-Icon-QuestBorder",
        label = "Quest item",
    },
    starts = {
        texture = "Interface\\ContainerFrame\\UI-Icon-QuestBang",
        label = "Starts a quest",
    },
    needed = {
        texture = "Interface\\GossipFrame\\ActiveQuestIcon",
        corner = true,
        label = "Needed for a quest",
    },
}

function Widgets.QuestMarkLabel(kind)
    local mark = MARKS[kind]
    return mark and ns.L[mark.label] or ""
end

-- Shows the mark of `kind` on `texture`, which belongs to `icon`, or hides it.
function Widgets.SetQuestMark(texture, icon, kind)
    local mark = kind and MARKS[kind]
    texture:SetShown(mark ~= nil)
    if not mark then
        return
    end

    texture:SetTexture(mark.texture)
    texture:ClearAllPoints()
    texture:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", mark.corner and 3 or 0, mark.corner and -3 or 0)
    if mark.corner then
        texture:SetSize(14, 14)
    else
        texture:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    end
end
