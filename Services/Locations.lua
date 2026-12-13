local _, ns = ...

-- Places where a creature, object or item was found. They are stored in the
-- `spots` field of a record as "mapID:x:y,...", with the player's coordinates
-- in tenths of a percent of the map. The player stands near the creature, so a
-- spot is approximate; opening its loot, shop or quest window makes it precise.
local Locations = ns.Services.Locations
local Compat = ns.Compat

local MAX_SPOTS = 20
local RADIUS = 20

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

-- Coordinates in percent, as players write them.
function Locations.Format(spot)
    return ("%.1f, %.1f"):format(spot.x / 10, spot.y / 10)
end

-- Appends the spots of a record to `out`; `label` names them on the map.
function Locations.Append(out, record, label)
    local spots = Locations.Decode(record and record.spots)
    for index = 1, #spots do
        spots[index].label = label
        out[#out + 1] = spots[index]
    end
end

local function encode(spots)
    local parts = {}
    for index = 1, #spots do
        local spot = spots[index]
        parts[index] = spot.mapID .. ":" .. spot.x .. ":" .. spot.y
    end

    return table.concat(parts, ",")
end

local function isNear(spot, other)
    local dx, dy = spot.x - other.x, spot.y - other.y
    return spot.mapID == other.mapID and dx * dx + dy * dy <= RADIUS * RADIUS
end

-- Adds `spot` to the record. A precise spot replaces the ones around it, an
-- approximate one is dropped when the place is already known.
function Locations.Add(record, spot, precise)
    local kept = {}
    local spots = Locations.Decode(record.spots)
    for index = 1, #spots do
        if not isNear(spots[index], spot) then
            kept[#kept + 1] = spots[index]
        elseif not precise then
            return
        end
    end

    if #kept >= MAX_SPOTS then
        if not precise then
            return
        end
        table.remove(kept, 1)
    end

    kept[#kept + 1] = spot
    record.spots = encode(kept)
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
    local spot = ns.recordScopes and Locations.Here()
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
    local spot = ns.recordScopes and Locations.Here()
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

-- Sets the client's map pin and tracks it. Some maps do not allow a pin.
function Locations.SetWaypoint(spot, label)
    if not C_Map.CanSetUserWaypointOnMap(spot.mapID) then
        ns.Announce(ns.L["Waypoint"], ns.L["This map does not allow waypoints."], ns.ChatColors.muted)
        return false
    end

    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.mapID, spot.x / 1000, spot.y / 1000))
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    ns.Announce(ns.L["Waypoint"], label, ns.ChatColors.creature)
    return true
end
