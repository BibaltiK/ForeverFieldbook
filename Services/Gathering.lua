local _, ns = ...

-- Gathering places: one record per zone and subzone with the herbs, veins and
-- skinned creatures found there. Every source keeps its own count, loot and
-- spots. `loot` counts the gathers that contained an item, not the amount.
local Gathering = ns.Services.Gathering
local Compat = ns.Compat
local Items = ns.Services.Items
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local Search = ns.Services.Search

local EMPTY = {}
-- Seconds between the start of a gathering spell and its loot window.
local PENDING_WINDOW = 15

Gathering.kinds = {
    { id = "herbalism", label = "Herbalism", profession = Enum.Profession.Herbalism },
    { id = "mining", label = "Mining", profession = Enum.Profession.Mining },
    { id = "skinning", label = "Skinning", profession = Enum.Profession.Skinning },
}

local professions = {}
for _, kind in ipairs(Gathering.kinds) do
    professions[kind.id] = kind.profession
end

-- The gathering spell whose loot window has not opened yet.
local pending
local placeIndex

local function store()
    return ns.charDB and ns.charDB.gathering
end

function Gathering.Get(key)
    local places = store()
    return places and places[key] or nil
end

-- A target for the gathering tab that opens a place showing only one source.
function Gathering.SourceTarget(placeKey, sourceKey)
    return placeKey .. "#" .. sourceKey
end

-- The place key and the optional source key of a target.
function Gathering.ParseTarget(target)
    local placeKey, sourceKey = target:match("^(.*)#([^#]+)$")
    if placeKey then
        return placeKey, sourceKey
    end

    return target
end

-- The subzone, or the zone where the client names no subzone.
function Gathering.Title(place)
    if place.subzone ~= "" then
        return place.subzone
    end

    return Compat.MapName(place.mapID) or ns.L["Unknown place"]
end

-- Gathers at a place, for one profession or for "all".
function Gathering.Count(place, kind)
    if kind == "all" then
        return place.gathers
    end

    local count = 0
    for _, source in pairs(place.sources) do
        if source.kind == kind then
            count = count + source.count
        end
    end

    return count
end

-- The most frequent source of a place with a known spot, for one profession or
-- for "all".
function Gathering.MainSource(place, kind)
    local main, mainKey
    for key, source in pairs(place.sources) do
        if source.spots and (kind == "all" or source.kind == kind) then
            if not main or source.count > main.count or (source.count == main.count and key < mainKey) then
                main, mainKey = source, key
            end
        end
    end

    return main
end

local function moreGathers(left, right)
    if left.count ~= right.count then
        return left.count > right.count
    end

    return left.id < right.id
end

-- The items gathered at a place as { id, count, sources }, most gathered first;
-- `sources` holds { id, count, source } for each source that yields the item. A
-- profession or a source key limits them.
function Gathering.ItemsOf(place, kind, sourceKey)
    local items, byID = {}, {}
    for key, source in pairs(place.sources) do
        if (kind == "all" or source.kind == kind) and (not sourceKey or key == sourceKey) then
            for itemID, count in pairs(LootCodec.Decode(source.loot)) do
                local item = byID[itemID]
                if not item then
                    item = { id = itemID, count = 0, sources = {} }
                    byID[itemID] = item
                    items[#items + 1] = item
                end
                item.count = item.count + count
                item.sources[#item.sources + 1] = { id = key, count = count, source = source }
            end
        end
    end

    table.sort(items, moreGathers)
    for _, item in ipairs(items) do
        table.sort(item.sources, moreGathers)
    end

    return items
end

-- Returns the last gathering spell once, so a loot window that is opened again
-- does not count twice.
function Gathering.TakePending()
    local gather = pending
    pending = nil
    if gather and time() - gather.at <= PENDING_WINDOW then
        return gather
    end

    return nil
end

local function addToSource(place, key, gather, name, itemIDs, skill, spot)
    local source = place.sources[key]
    if not source then
        source = { kind = gather.kind, count = 0 }
        place.sources[key] = source
    end

    source.name = name or source.name
    source.count = source.count + 1
    for index = 1, #itemIDs do
        source.loot = LootCodec.Add(source.loot, itemIDs[index], 1)
    end
    if skill then
        source.skillMin = math.min(source.skillMin or skill, skill)
        source.skillMax = math.max(source.skillMax or skill, skill)
    end
    if spot then
        Locations.Add(source, spot, true)
    end
end

-- Records one gather. `itemIDs` lists every item once; `name` is used when the
-- spell did not name its target.
function Gathering.RecordGather(gather, sourceID, name, itemIDs)
    if not ns.IsRecording("gathering") then
        return
    end

    name = gather.name or name
    local mapID = Compat.CurrentMapID() or 0
    local subzone = Compat.SubZone()
    local key = mapID .. ":" .. subzone
    local sourceKey = gather.kind .. ":" .. sourceID
    local spot = Locations.Here()
    local skill = Compat.ProfessionSkill(professions[gather.kind])
    local now = time()
    local who = Compat.PlayerFullName()

    for _, scope in ipairs(ns.recordScopes) do
        local places = scope.bundle.gathering
        local place = places[key]
        if not place then
            place = { mapID = mapID, subzone = subzone, gathers = 0, firstSeen = now, firstSeenBy = who, sources = {} }
            places[key] = place
        end

        place.gathers = place.gathers + 1
        place.lastSeen = now
        place.lastSeenBy = who
        addToSource(place, sourceKey, gather, name, itemIDs, skill, spot)
    end

    ns.Debug(ns.L["Resources"], ("%s (%s)"):format(name or ns.L["Unknown source"], sourceKey), ns.ChatColors.loot)
end

-- Finds a place by its subzone, its zone, a source or an item gathered there.
function Gathering.Matches(place, needle)
    if Search.Matches(place.subzone, needle) or Search.Matches(Compat.MapName(place.mapID), needle) then
        return true
    end

    for _, source in pairs(place.sources) do
        if Search.Matches(source.name, needle) then
            return true
        end
        for itemID in pairs(LootCodec.Decode(source.loot)) do
            if Search.Matches(Items.Name(itemID), needle) then
                return true
            end
        end
    end

    return false
end

-- Adds up the sources of a place that contained the item.
local function indexPlace(index, key, place)
    local added = {}
    for _, source in pairs(place.sources) do
        for itemID, count in pairs(LootCodec.Decode(source.loot)) do
            local entry = added[itemID]
            if not entry then
                entry = { key = key, kind = source.kind, count = 0, total = 0 }
                added[itemID] = entry
                index[itemID] = index[itemID] or {}
                table.insert(index[itemID], entry)
            end
            entry.count = entry.count + count
            entry.total = entry.total + source.count
        end
    end
end

-- Places where the item was gathered, as { key, kind, count, total }. Derived, never
-- stored.
function Gathering.PlacesFor(itemID)
    if not placeIndex then
        placeIndex = {}
        for key, place in pairs(store() or EMPTY) do
            indexPlace(placeIndex, key, place)
        end
    end

    return placeIndex[itemID] or EMPTY
end

ns.OnDataChanged(Gathering, function()
    placeIndex = nil
end)

local function firstSeenAt(place)
    return place.firstSeen
end

function Gathering.Newest(limit)
    return ns.Util.CollectTop({}, store(), limit, firstSeenAt)
end

ns.On("UNIT_SPELLCAST_SENT", Gathering, function(_, unit, target, castGUID, spellID)
    if Compat.IsSecret(unit) or unit ~= "player" or Compat.IsSecret(spellID) or Compat.IsSecret(castGUID) then
        return
    end

    local name = not Compat.IsSecret(target) and target ~= "" and target or nil
    local kind = Compat.GatheringKind(spellID)
    if kind then
        pending = { kind = kind, name = name, castGUID = castGUID, at = time() }
    end
    if kind or name then
        ns.Debug(ns.L["Spell cast"], ("%d %s %s"):format(spellID, kind or "-", name or "-"))
    end
end)

-- Other spells can fail while the gathering spell is still being cast.
local function onCastStopped(_, unit, castGUID)
    if not pending or Compat.IsSecret(unit) or unit ~= "player" or Compat.IsSecret(castGUID) then
        return
    end

    if castGUID == pending.castGUID then
        pending = nil
    end
end

ns.On("UNIT_SPELLCAST_FAILED", Gathering, onCastStopped)
ns.On("UNIT_SPELLCAST_INTERRUPTED", Gathering, onCastStopped)
