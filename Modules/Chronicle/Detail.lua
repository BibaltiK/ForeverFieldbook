local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Chronicle = ns.Services.Chronicle

local ChronicleDetail = {}
ns.Modules.ChronicleDetail = ChronicleDetail

local ITEM_KINDS = { item = true }

-- One row per event. Rows open their record, or show their place on the map
-- when they have no record.
local function eventRow(event, index)
    local moduleID = event.target ~= nil and Chronicle.ModuleID(event) or nil
    local row = {
        key = "event:" .. index,
        text = Chronicle.Text(event),
        icon = ITEM_KINDS[event.kind] and ns.Compat.ItemIcon(event.target) or Chronicle.Icon(event),
        itemID = ITEM_KINDS[event.kind] and event.target or nil,
        value = ns.Util.FormatClock(event.time),
        moduleID = moduleID,
        target = moduleID and event.target or nil,
    }
    if not moduleID and event.spot then
        event.spot.label = row.text
        row.spot = event.spot
        row.spots = { event.spot }
    end
    if event.by then
        row.note = event.by
        row.noteColor = Theme.colors.muted
    end

    return row
end

-- Counts per kind of event, in the order of the filter menu.
local function countFacts(day)
    local counts = {}
    for _, event in ipairs(day.events) do
        local group = Chronicle.Group(event)
        counts[group] = (counts[group] or 0) + 1
    end

    local facts = {}
    for _, group in ipairs(Chronicle.groups) do
        if counts[group] then
            facts[#facts + 1] = { Chronicle.GroupTitle(group), tostring(counts[group]) }
        end
    end

    return facts
end

function ChronicleDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", 16, -16)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")
    Theme.AddTitleBar(panel, name, 16)

    local facts = ns.Widgets.CreateFactList(panel, 180)
    facts.frame:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -10)
    facts.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local events = ns.Widgets.CreateLinkList(panel)
    events.scroll:SetPoint("TOPLEFT", facts.frame, "BOTTOMLEFT", 0, -10)
    events.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 16)

    function object:SetDay(day)
        local changed = self.dayKey ~= (day and day.key)
        self.dayKey = day and day.key
        if not day then
            name:SetText(L["No selection"])
            name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
            facts:SetFacts({})
            events:SetData({})
            events.scroll:Hide()
            return
        end

        name:SetText(ns.Util.FormatDay(day.time))
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        facts:SetFacts(countFacts(day))

        local rows = {}
        for index, event in ipairs(day.events) do
            rows[index] = eventRow(event, index)
        end
        events.scroll:Show()
        events:SetData(rows)
        if changed then
            events:ScrollToTop()
        end
    end

    object.panel = panel
    object.events = events
    object:SetDay(nil)

    return object
end
