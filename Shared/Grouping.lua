local _, ns = ...

-- Group keys and titles for the browsers' grouping menus. Each function maps a
-- record to a stable key plus a display title, so headers stay in one order.
local Grouping = {}
ns.Grouping = Grouping

local NO_ZONE = "none"

-- The alphabetically first zone of a record and its map id, or nil when no
-- zone is known.
function Grouping.PrimaryZone(maps)
    if not maps then
        return nil
    end

    local first, firstID
    for mapID in pairs(maps) do
        local name = ns.Compat.MapName(mapID)
        if name and (not first or name < first) then
            first, firstID = name, mapID
        end
    end

    return first, firstID
end

function Grouping.ZoneGroup(maps)
    local zone = Grouping.PrimaryZone(maps)
    if zone then
        return zone, zone
    end

    return NO_ZONE, ns.L["No zone"]
end

-- The continent a zone lies on; zones outside any continent share one group.
function Grouping.ContinentGroup(mapID)
    local continentID = ns.Compat.ContinentOf(mapID)
    local name = continentID and ns.Compat.MapName(continentID)
    if name then
        return tostring(continentID), name
    end

    return NO_ZONE, ns.L["No continent"]
end

-- Creatures are bucketed into bands of five levels.
function Grouping.LevelGroup(levelMin, levelMax)
    if not levelMin then
        return "unknown", ns.L["Level unknown"]
    end

    local first = math.floor((levelMin - 1) / 5) * 5 + 1
    local last = first + 4
    if levelMax and levelMax > last then
        last = levelMax
    end

    return tostring(first), (ns.L["Level %d-%d"]):format(first, last)
end

function Grouping.QualityGroup(quality)
    if not quality then
        return "none", ns.L["No quality"]
    end

    local title = _G["ITEM_QUALITY" .. quality .. "_DESC"]
    return tostring(quality), title or tostring(quality)
end

function Grouping.FirstTagGroup(tags)
    local tag = tags and tags[1]
    if tag and tag ~= "" then
        return tag, tag
    end

    return NO_ZONE, ns.L["No tag"]
end
