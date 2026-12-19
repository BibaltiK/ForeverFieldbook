local _, ns = ...

-- Places where a creature, object or item was found. They are stored in the
-- `spots` field of a record as "mapID:x:y,...", with the player's coordinates
-- in tenths of a percent of the map. The player stands near the creature, so a
-- spot is approximate; opening its loot, shop or quest window makes it precise.
local Locations = ns.Services.Locations
local Compat = ns.Compat

-- Per map, so a zone with many finds cannot push out the places of others.
local MAX_SPOTS_PER_MAP = 30
-- In tenths of a percent of the map; about the size of a pin on the world map.
local RADIUS = 30

function Locations.Decode(text)
    local spots = {}
    if type(text) ~= "string" then
        return spots
    end

    for mapID, x, y in text:gmatch("(%d+):(%d+):(%d+)") do
        spots[#spots + 1] = { mapID = tonumber(mapID), x = tonumber(x), y = tonumber(y) }
    end

    return spots
end

-- One spot that stands for the record, or nil.
function Locations.First(record)
    return Locations.Decode(record.spots)[1]
end

-- Coordinates in percent, as players write them.
function Locations.Format(spot)
    return ("%.1f, %.1f"):format(spot.x / 10, spot.y / 10)
end

-- Appends the spots of a record to `out`; `label` names them on the map. `kind`
-- is a key of Constants.pins and styles the pin, which shows the icon of
-- `itemID` when there is one.
function Locations.Append(out, record, label, kind, itemID)
    local spots = Locations.Decode(record and record.spots)
    local icon = Compat.ItemIcon(itemID)
    for index = 1, #spots do
        spots[index].label = label
        spots[index].kind = kind
        spots[index].icon = icon
        out[#out + 1] = spots[index]
    end
end

-- One spot in the stored form "mapID:x:y".
function Locations.Encode(spot)
    return spot.mapID .. ":" .. spot.x .. ":" .. spot.y
end

local function encode(spots)
    local parts = {}
    for index = 1, #spots do
        parts[index] = Locations.Encode(spots[index])
    end

    return table.concat(parts, ",")
end

local function isNear(spot, other)
    local dx, dy = spot.x - other.x, spot.y - other.y
    return spot.mapID == other.mapID and dx * dx + dy * dy <= RADIUS * RADIUS
end

-- Adds `spot` to the record. A precise spot replaces the ones around it, an
-- approximate one is dropped when the place is already known. When the map of
-- the spot is full, a precise spot replaces the oldest one of that map.
function Locations.Add(record, spot, precise)
    local kept = {}
    local oldestOnMap
    local onMap = 0
    local spots = Locations.Decode(record.spots)
    for index = 1, #spots do
        local other = spots[index]
        if isNear(other, spot) then
            if not precise then
                return
            end
        else
            kept[#kept + 1] = other
            if other.mapID == spot.mapID then
                onMap = onMap + 1
                oldestOnMap = oldestOnMap or #kept
            end
        end
    end

    if onMap >= MAX_SPOTS_PER_MAP then
        if not precise then
            return
        end
        table.remove(kept, oldestOnMap)
    end

    kept[#kept + 1] = spot
    record.spots = encode(kept)
end

local function isNearAny(spots, spot)
    for index = 1, #spots do
        if isNear(spots[index], spot) then
            return true
        end
    end

    return false
end

local function isValid(spot)
    return spot.mapID > 0 and spot.x <= 1000 and spot.y <= 1000
end

-- Brings the spots of one record in line with the rules of Locations.Add.
-- Spots are stored oldest first, so the newest spot wins: it replaces the older
-- ones around it, and a full map keeps its newest spots.
local function normalizeSpots(record)
    if type(record.spots) ~= "string" then
        return false
    end

    local spots = Locations.Decode(record.spots)
    local newestFirst = {}
    local perMap = {}
    for index = #spots, 1, -1 do
        local spot = spots[index]
        if isValid(spot) and (perMap[spot.mapID] or 0) < MAX_SPOTS_PER_MAP and not isNearAny(newestFirst, spot) then
            newestFirst[#newestFirst + 1] = spot
            perMap[spot.mapID] = (perMap[spot.mapID] or 0) + 1
        end
    end

    local kept = {}
    for index = #newestFirst, 1, -1 do
        kept[#kept + 1] = newestFirst[index]
    end

    local text = #kept > 0 and encode(kept) or nil
    if text == record.spots then
        return false
    end

    record.spots = text
    return true
end

-- Brings the spots of a record in line with the rules of Locations.Add, for
-- records written under older rules (radius 20, 20 spots in all) or imported
-- from such a backup. Gathering places keep their spots in their sources.
-- Returns true when the record changed.
function Locations.Normalize(record)
    if type(record) ~= "table" then
        return false
    end

    local changed = normalizeSpots(record)
    if type(record.sources) == "table" then
        for _, source in pairs(record.sources) do
            if type(source) == "table" and normalizeSpots(source) then
                changed = true
            end
        end
    end

    return changed
end

-- Normalizes the spots of every record a scope holds (see Services/DataSets.lua).
-- Returns the number of records that changed.
function Locations.NormalizeScope(scope)
    local changed = 0
    for _, set in ipairs(ns.Services.DataSets.list) do
        for _, part in ipairs(set.parts) do
            local records = part.get(scope)
            if type(records) == "table" then
                for _, record in pairs(records) do
                    if Locations.Normalize(record) then
                        changed = changed + 1
                    end
                end
            end
        end
    end

    return changed
end

-- The player's position, or nil where the client has none, such as in dungeons.
function Locations.Here()
    local mapID, x, y = Compat.PlayerPosition()
    if not mapID then
        return nil
    end

    return { mapID = mapID, x = math.floor(x * 1000 + 0.5), y = math.floor(y * 1000 + 0.5) }
end

function Locations.MarkCreature(creatureID, precise)
    local spot = ns.IsRecording("bestiary") and Locations.Here()
    if not spot then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.bestiary.mobs[creatureID] or scope.bestiary.npcs[creatureID]
        if entry then
            Locations.Add(entry, spot, precise)
        end
    end
end

-- Items gathered from world objects, such as herbs and chests.
function Locations.MarkItem(itemID)
    local spot = ns.IsRecording("items") and Locations.Here()
    if not spot then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.items.items[itemID]
        if entry then
            Locations.Add(entry, spot, true)
        end
    end
end

-- The waypoint that was handed to TomTom last.
local tomTomWaypoint

-- TomTom is an optional addon that points an arrow at its waypoints.
function Locations.TomTom()
    local tomTom = _G.TomTom
    if type(tomTom) == "table" and tomTom.AddWaypoint and tomTom.RemoveWaypoint and tomTom.IsValidWaypoint then
        return tomTom
    end

    return nil
end

-- Replaces only the Fieldbook's own waypoint and keeps the player's other ones.
local function setTomTomWaypoint(tomTom, spot, label)
    if tomTomWaypoint and tomTom:IsValidWaypoint(tomTomWaypoint) then
        tomTom:RemoveWaypoint(tomTomWaypoint)
    end

    tomTomWaypoint = tomTom:AddWaypoint(spot.mapID, spot.x / 1000, spot.y / 1000, {
        title = label or ns.L["Location"],
        from = "Forever Fieldbook",
        persistent = false,
        crazy = true,
        silent = true,
    })
end

-- Sets a waypoint in TomTom, or the client's map pin when TomTom is missing or
-- turned off in the options. Some maps do not allow the client's pin.
function Locations.SetWaypoint(spot, label)
    local tomTom = ns.db.options.useTomTom and Locations.TomTom()
    if tomTom then
        setTomTomWaypoint(tomTom, spot, label)
        ns.Announce(ns.L["Waypoint"], label, ns.ChatColors.creature)
        return true
    end

    if not C_Map.CanSetUserWaypointOnMap(spot.mapID) then
        ns.Announce(ns.L["Waypoint"], ns.L["This map does not allow waypoints."], ns.ChatColors.muted)
        return false
    end

    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.mapID, spot.x / 1000, spot.y / 1000))
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    ns.Announce(ns.L["Waypoint"], label, ns.ChatColors.creature)
    return true
end
