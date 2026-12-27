local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Goals = ns.Services.Goals
local LinkRows = ns.Widgets.LinkRows
local JoinParts = ns.Util.JoinParts

-- The tab of the goals: open goals with their progress, then the reached ones.
local GoalsPage = {}
ns.Modules.GoalsPage = GoalsPage

-- A list row for a goal of Goals.List, or nil when its record cannot be shown.
function GoalsPage.Row(goal)
    local row = LinkRows.ForLink(goal.key)
    if not row then
        return nil
    end

    local module = ns.moduleByID[goal.moduleID]
    row.value = goal.value
    row.valueColor = Theme.colors[goal.color]
    row.subtitle = JoinParts(module and L[module.title], goal.lines[1])
    row.note = #goal.lines > 0 and table.concat(goal.lines, "\n") or nil
    row.noteColor = Theme.colors.muted
    if goal.goal.reached then
        local reached = L["Reached %s"]:format(ns.Util.FormatRecentTime(goal.goal.reached))
        row.note = row.note and row.note .. "\n" .. reached or reached
    end

    return row
end

local function buildGroups()
    local open, reached = {}, {}
    for _, goal in ipairs(Goals.List()) do
        local row = GoalsPage.Row(goal)
        if row then
            local rows = goal.reached and reached or open
            rows[#rows + 1] = row
        end
    end

    local groups = {}
    LinkRows.AddGroup(groups, "open", L["Open goals: %d"], open)
    LinkRows.AddGroup(groups, "reached", L["Reached: %d"], reached)
    return groups, #reached
end

function GoalsPage.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Goals"], "overview")
    title:SetPoint("TOPLEFT", 14, -14)
    local accent = Theme.colors.accent
    title:SetTextColor(accent[1], accent[2], accent[3])

    local clear = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    clear:SetSize(180, 22)
    clear:SetPoint("TOPRIGHT", -44, -10)
    clear:SetText(L["Remove reached goals"])
    clear:SetScript("OnClick", function()
        Goals.ClearReached()
    end)

    local hint = Theme.CreateMutedText(
        panel,
        L["Mark creatures, items, recipes, quests and places as goals in their detail view."],
        "lists"
    )
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    hint:SetPoint("RIGHT", panel, "RIGHT", -60, 0)
    hint:SetJustifyH("LEFT")
    Theme.AddTitleBar(panel, hint, 14)

    local results = ns.Widgets.CreateLinkList(panel, function()
        object:Refresh()
    end, Constants.layout.browserRowHeight)
    results.scroll:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", -6, -10)
    results.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 8)
    results:SetEmptyText(L["No goals yet"])

    function object:Refresh()
        local groups, reached = buildGroups()
        local data = {}
        ns.Widgets.AppendGroups(data, groups, "goals:")
        results:SetData(data)
        clear:SetEnabled(reached > 0)
    end

    object.results = results
    object.clear = clear

    return object
end

ns.RegisterModule({
    id = "goals",
    title = "Goals",
    icon = Constants.icons.goals,
    order = 15,
    build = GoalsPage.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
