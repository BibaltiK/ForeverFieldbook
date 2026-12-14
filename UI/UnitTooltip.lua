local _, ns = ...

-- Adds recorded kills, sightings and encounters with players to the Blizzard
-- unit tooltip. The post-call cannot be unregistered and runs again on every
-- rebuild, so it registers once and adds its lines at most once per clear.
local L = ns.L
local Theme = ns.UI.Theme
local Bestiary = ns.Services.Bestiary
local Encounters = ns.Services.Encounters
local Compat = ns.Compat

local INDENT = "    "
local HEADING_COLOR = { 0.31, 0.64, 1 }

local registered = false
local linesAdded = false

local function creatureRecord(creatureID)
    return Bestiary.Get("mob", creatureID) or Bestiary.Get("npc", creatureID)
end

-- The tooltip payload can hide the GUID of some NPCs, while the mouseover unit
-- still exposes it to the same recording code that creates the sightings.
local function tooltipGUID(data)
    local guid = data and data.guid
    if guid and not Compat.IsSecret(guid) then
        return guid
    end

    return (Compat.UnitIdentity("mouseover"))
end

local function addLines(tooltip, first, second)
    -- A heading names the source; the recorded values follow indented below it.
    local accent = Theme.colors.accent
    tooltip:AddLine(L["Fieldbook"], HEADING_COLOR[1], HEADING_COLOR[2], HEADING_COLOR[3])
    if first then
        tooltip:AddLine(INDENT .. first, accent[1], accent[2], accent[3])
    end
    tooltip:AddLine(INDENT .. second, accent[1], accent[2], accent[3])
    linesAdded = true
end

local function addPlayerLines(tooltip, guid)
    local entry = Encounters.Get(guid)
    if entry then
        local last = (L["Last encounter: %s"]):format(ns.Util.FormatRecentTime(entry.lastSeen))
        addLines(tooltip, Encounters.Summary(entry), last)
    end
end

local function addRecordLines(tooltip, data)
    if linesAdded or tooltip ~= GameTooltip or tooltip:IsForbidden() then
        return
    end

    if not ns.db or not ns.db.options.showKillTooltip then
        return
    end

    local guid = tooltipGUID(data)
    if not guid then
        return
    end

    if guid:find("^Player%-") then
        addPlayerLines(tooltip, guid)
        return
    elseif not guid:find("^Creature%-") then
        return
    end

    local creatureID = Compat.CreatureIDFromGUID(guid)
    if not creatureID then
        return
    end

    -- The tooltip is built before the mouseover event records the sighting, so
    -- the hovered unit is recorded here first. Repeats within a session are not
    -- counted again, so this does not inflate the sightings.
    local mouseoverGUID = Compat.UnitIdentity("mouseover")
    if mouseoverGUID and not Compat.IsSecret(mouseoverGUID) and guid == mouseoverGUID then
        Bestiary.Record("mouseover")
    end

    local record = creatureRecord(creatureID)

    if not record then
        return
    end

    addLines(
        tooltip,
        record.kills and (L["Recorded kills: %d"]):format(record.kills),
        (L["Recorded sightings: %d"]):format(record.sightings or 0)
    )
end

local function register()
    if registered or not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then
        return
    end

    registered = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, addRecordLines)
    GameTooltip:HookScript("OnTooltipCleared", function()
        linesAdded = false
    end)
end

register()
ns.On("PLAYER_LOGIN", ns, register)
