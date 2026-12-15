local _, ns = ...

local L = ns.L
local Widgets = ns.Widgets

local BUTTON_WIDTH = 110
local BUTTON_GAP = 4
local RIGHT_INSET = 12

-- Buttons at the bottom right of a detail view: "Goal" marks the record as a
-- goal, "Map" shows its places and "Note" opens a new note that is linked to it.
function Widgets.CreateRecordButtons(panel, moduleID)
    local buttons = {}
    local target
    local title
    local spots = {}

    local function create(label, onClick)
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetSize(BUTTON_WIDTH, 22)
        button:SetText(label)
        button:SetScript("OnClick", onClick)
        return button
    end

    local map = create(L["Show on map"], function()
        ns.UI.MapPins.Show(spots)
    end)

    local note = create(L["Add note"], function()
        ns.UI.Book:NewNote({
            title = title,
            link = ns.Services.Notes.LinkKey(moduleID, target),
        })
    end)
    local goal = create("", function()
        ns.Services.Goals.Toggle(moduleID, target)
        buttons:SyncGoal()
    end)
    goal:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Goals"])
        GameTooltip:AddLine(L["Goals appear on their own tab and on the overview."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    goal:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    note:SetPoint("BOTTOMRIGHT", -RIGHT_INSET, 16)
    map:SetPoint("RIGHT", note, "LEFT", -BUTTON_GAP, 0)

    function buttons:SyncGoal()
        local isGoal = ns.Services.Goals.Has(moduleID, target)
        local star = ("|T%s:14|t "):format(ns.Constants.icons.goalStar)
        goal:SetText(isGoal and star .. L["Goal set"] or L["Set goal"])
    end

    -- Without a record id both buttons hide. Records that have no places, such
    -- as recipes, omit `recordSpots` and only get the note button.
    function buttons:SetRecord(recordID, recordTitle, recordSpots)
        target = recordID
        title = recordTitle
        spots = recordSpots or {}
        note:SetShown(recordID ~= nil)
        map:SetShown(recordID ~= nil and recordSpots ~= nil)
        map:SetEnabled(#spots > 0)
        goal:SetShown(recordID ~= nil and ns.Services.Goals.Supports(moduleID))
        goal:ClearAllPoints()
        goal:SetPoint("RIGHT", map:IsShown() and map or note, "LEFT", -BUTTON_GAP, 0)
        self:SyncGoal()
    end

    -- Width the shown buttons take from the right edge of the panel.
    function buttons:RowWidth()
        local count = 0
        if note:IsShown() then
            count = count + 1
        end
        if map:IsShown() then
            count = count + 1
        end
        if goal:IsShown() then
            count = count + 1
        end
        if count == 0 then
            return 0
        end
        return RIGHT_INSET + count * BUTTON_WIDTH + (count - 1) * BUTTON_GAP
    end

    buttons.map = map
    buttons.note = note
    buttons.goal = goal
    buttons:SetRecord(nil)
    return buttons
end
