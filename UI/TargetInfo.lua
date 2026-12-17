local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Compat = ns.Compat
local Bestiary = ns.Services.Bestiary
local BestiaryDetail = ns.Modules.BestiaryDetail
local BestiaryAbilities = ns.Modules.BestiaryAbilities

-- A small movable window with the recorded abilities of the targeted mob.
-- `/ff target` keeps it open without a target until it is closed again, and the
-- lock in its corner stops it from being moved. Both are saved.
local TargetInfo = {}
ns.UI.TargetInfo = TargetInfo

local WIDTH = 270
local PADDING = 10
local INNER_WIDTH = WIDTH - 2 * PADDING
local ROW_HEIGHT = 34
local MAX_ROWS = 6
local window

local function settings()
    return ns.db.targetInfo
end

local function closeKeptOpen()
    if ns.db.targetInfo.shown then
        TargetInfo.ToggleShown()
    end
end

local function build()
    window = ns.Widgets.CreateFloatingWindow(WIDTH, settings, closeKeptOpen, TargetInfo.Refresh)

    window.name = Theme.CreateText(window, "GameFontNormal", "", "details")
    window.name:SetPoint("TOPLEFT", PADDING, -PADDING)
    window.name:SetWidth(INNER_WIDTH)
    window.name:SetJustifyH("LEFT")
    window.name:SetWordWrap(false)

    window.status = Theme.CreateMutedText(window, "", "details")
    window.status:SetPoint("TOPLEFT", window.name, "BOTTOMLEFT", 0, -3)
    window.status:SetWidth(INNER_WIDTH)
    window.status:SetJustifyH("LEFT")
    window.status:SetWordWrap(false)

    window.facts = ns.Widgets.CreateFactList(window, 70)
    window.facts.frame:SetPoint("TOPLEFT", window.status, "BOTTOMLEFT", 0, -6)
    window.facts.frame:SetWidth(INNER_WIDTH)

    window.rows = {}
    for index = 1, MAX_ROWS do
        local row = ns.Widgets.CreateListRow(window, ROW_HEIGHT, nil, "details")
        row:SetPoint("TOPLEFT", window.facts.frame, "BOTTOMLEFT", -4, -4 - (index - 1) * ROW_HEIGHT)
        row:SetWidth(INNER_WIDTH + 8)
        window:MakeDraggable(row)
        row:Hide()
        window.rows[index] = row
    end

    window.hint = Theme.CreateMutedText(window, "", "details")
    window.hint:SetPoint("BOTTOMLEFT", PADDING, PADDING)
    window.hint:SetWidth(INNER_WIDTH - window.lockSize)
    window.hint:SetJustifyH("LEFT")
end

-- The record of the target, or nil unless it is a known mob.
local function targetEntry()
    if not ns.db.options.showTargetInfo and not ns.db.targetInfo.shown then
        return nil
    end

    local guid = Compat.UnitIdentity("target")
    local creatureID = guid and Compat.CreatureIDFromGUID(guid)
    return creatureID and Bestiary.Get("mob", creatureID)
end

local function rowsFor(entry)
    local rows = BestiaryAbilities.AbilityRows(entry)
    for _, row in ipairs(rows) do
        -- The second line has more room than the right side.
        row.value = nil
        row.subtitle = ns.Util.JoinParts(row.kinds, row.effects)
    end
    for _, row in ipairs(BestiaryAbilities.CastRows(entry)) do
        rows[#rows + 1] = row
    end

    return rows
end

function TargetInfo.Refresh()
    if not ns.db then
        return
    end

    local shown = ns.db.targetInfo.shown
    local entry = targetEntry()
    if not entry and not shown then
        if window then
            window:Hide()
        end
        return
    end

    if not window then
        build()
    end

    -- Without a target the window only shows where it is.
    local hasTarget = entry ~= nil
    entry = entry or { name = L["Abilities of the target"] }
    local level = BestiaryDetail.LevelText(entry)
    window.name:SetText(entry.name or L["Creature"])
    window.status:SetText(
        ns.Util.JoinParts(
            level and L["Level %s"]:format(level),
            BestiaryDetail.RarityText(entry),
            BestiaryDetail.TypeText(entry)
        ) or ""
    )
    window.facts:SetFacts(BestiaryAbilities.Facts(entry))

    local rows = rowsFor(entry)
    for index = 1, MAX_ROWS do
        local row = window.rows[index]
        row:SetShown(rows[index] ~= nil)
        if rows[index] then
            row:SetEntry(rows[index])
        end
    end

    local hint = ""
    if shown and not hasTarget then
        hint = ns.db.targetInfo.locked and L["Right-click to close."] or L["Drag to move. Right-click to close."]
    elseif #rows == 0 then
        hint = L["No special abilities recorded yet"]
    elseif #rows > MAX_ROWS then
        hint = L["%d more in the bestiary"]:format(#rows - MAX_ROWS)
    end
    window.hint:SetText(hint)

    local offset = Theme.FontOffset("details")
    local height = 2 * PADDING + 36 + 2 * offset + window.facts.frame:GetHeight()
    -- The footer line with the hint and the lock is always there.
    height = height + math.min(#rows, MAX_ROWS) * ROW_HEIGHT + 18 + offset
    window:SetHeight(height)
    window:Show()
end

-- Keeps the window open without a target, or closes it again.
function TargetInfo.ToggleShown()
    local position = ns.db.targetInfo
    position.shown = not position.shown
    TargetInfo.Refresh()
end

-- Brings back a window that was kept open before the reload.
ns.On("PLAYER_LOGIN", TargetInfo, TargetInfo.Refresh)
ns.On("PLAYER_TARGET_CHANGED", TargetInfo, TargetInfo.Refresh)
ns.OnDataChanged(TargetInfo, TargetInfo.Refresh)
Theme.OnFontsChanged(TargetInfo.Refresh)
