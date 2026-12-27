local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Compat = ns.Compat
local Widgets = ns.Widgets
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
-- Rows are cards; two pixels of their height are the gap to the next one.
local ROW_HEIGHT = 36
local ROW_ICON_SIZE = 24
local MAX_ROWS = 6
-- Tint of the cards by what the ability does.
local KIND_COLORS = {
    damage = Constants.pins.creature.color,
    heal = Constants.pins.herbalism.color,
    debuff = Constants.pins.encounter.color,
    buff = Constants.pins.note.color,
    cast = Constants.pins.fishing.color,
}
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
    window = Widgets.CreateFloatingWindow(WIDTH, settings, closeKeptOpen, TargetInfo.Refresh)

    window.name = window:CreateHeader(Constants.icons.goals, "")
    window.name:SetPoint("RIGHT", window, "TOPRIGHT", -PADDING, -window.headerHeight / 2)

    window.status = Theme.CreateMutedText(window, "", "details")
    window.status:SetPoint("TOPLEFT", PADDING, -(window.headerHeight + 6))
    window.status:SetWidth(INNER_WIDTH)
    window.status:SetJustifyH("LEFT")
    window.status:SetWordWrap(false)

    window.facts = Widgets.CreateFactList(window, 70)
    window.facts.frame:SetPoint("TOPLEFT", window.status, "BOTTOMLEFT", 0, -6)
    window.facts.frame:SetWidth(INNER_WIDTH)

    window.rows = {}
    for index = 1, MAX_ROWS do
        local row = Widgets.CreateListRow(window, ROW_HEIGHT, ROW_ICON_SIZE, "details")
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

-- The record of the target and its creature id, or nil unless it is a known mob.
local function targetEntry()
    if not ns.db.options.showTargetInfo and not ns.db.targetInfo.shown then
        return nil
    end

    local guid = Compat.UnitIdentity("target")
    local creatureID = guid and Compat.CreatureIDFromGUID(guid)
    return creatureID and Bestiary.Get("mob", creatureID), creatureID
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
    for _, row in ipairs(rows) do
        row.card = KIND_COLORS[row.kind] or Theme.colors.border
    end

    return rows
end

function TargetInfo.Refresh()
    if not ns.db then
        return
    end

    local shown = ns.db.targetInfo.shown
    local entry, creatureID = targetEntry()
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
        not hasTarget and L["Target a creature you have recorded."]
            or ns.Util.JoinParts(
                level and L["Level %s"]:format(level),
                BestiaryDetail.RarityText(entry),
                BestiaryDetail.TypeText(entry)
            )
            or ""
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
    local height = window.headerHeight + 6 + 12 + offset + 6 + window.facts.frame:GetHeight() + 4 + PADDING
    -- The footer line with the hint and the lock is always there.
    height = height + math.min(#rows, MAX_ROWS) * ROW_HEIGHT + 18 + offset
    window:SetHeight(height)
    window:Show()
    -- Portraits are only drawn on visible textures.
    Widgets.SetEntryIcon(
        window.headerIcon,
        hasTarget and { portrait = creatureID, icon = Constants.icons.bestiary } or { icon = Constants.icons.goals }
    )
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
