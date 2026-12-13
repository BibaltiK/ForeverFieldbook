local _, ns = ...

local L = ns.L
local Widgets = ns.Widgets

local BUTTON_WIDTH = 110

-- Buttons at the bottom right of a detail view: "Map" shows the places of the
-- record, "Note" creates a note that is linked to it.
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
        local noteID = ns.Services.Notes.Create({
            title = title,
            link = ns.Services.Notes.LinkKey(moduleID, target),
        })
        if noteID then
            ns.UI.Book:Select("notes", noteID)
        end
    end)
    note:SetPoint("BOTTOMRIGHT", -12, 16)
    map:SetPoint("RIGHT", note, "LEFT", -4, 0)

    -- Without a record id both buttons hide. Records that have no places, such
    -- as recipes, omit `recordSpots` and only get the note button.
    function buttons:SetRecord(recordID, recordTitle, recordSpots)
        target = recordID
        title = recordTitle
        spots = recordSpots or {}
        note:SetShown(recordID ~= nil)
        map:SetShown(recordID ~= nil and recordSpots ~= nil)
        map:SetEnabled(#spots > 0)
    end

    buttons.map = map
    buttons.note = note
    buttons:SetRecord(nil)
    return buttons
end
