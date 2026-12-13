local _, ns = ...

-- Creatures are kept in two tables. Mobs are attackable and carry kill counts
-- and loot; npcs only record sightings. A creature moves from npcs to mobs on
-- its first attackable sighting or kill and stays a mob afterwards.
local Bestiary = ns.Services.Bestiary
local LootCodec = ns.Services.LootCodec

local function storeFor(kind)
    local bestiary = ns.bestiaryDB
    if not bestiary then
        return nil
    end

    if kind == "mob" then
        return bestiary.mobs
    end

    return bestiary.npcs
end

local function newEntry(now)
    return { firstSeen = now, sightings = 0, maps = {} }
end

-- Returns the record for a creature, creating or promoting it when needed.
local function ensure(bestiary, creatureID, attackable)
    local mobs = bestiary.mobs
    local entry = mobs[creatureID]
    if entry then
        return entry
    end

    local npcs = bestiary.npcs
    if attackable then
        entry = npcs[creatureID] or newEntry(time())
        npcs[creatureID] = nil
        mobs[creatureID] = entry
        return entry
    end

    entry = npcs[creatureID]
    if not entry then
        entry = newEntry(time())
        npcs[creatureID] = entry
    end

    return entry
end

-- Forever keeps creature GUIDs stable within one session, so each individual
-- creature (spawn) counts once per session, even when several creatures share
-- a creature id. GUIDs change after a login, so a session is the largest scope.
local SESSION_LIMIT = 5000
local countedGUIDs = {}
local countedCount = 0

local function countSighting(guid)
    if countedGUIDs[guid] then
        return false
    end

    if countedCount >= SESSION_LIMIT then
        wipe(countedGUIDs)
        countedCount = 0
    end

    countedGUIDs[guid] = true
    countedCount = countedCount + 1
    return true
end

local function playerName()
    local name = UnitName("player")
    if type(name) ~= "string" or ns.Compat.IsSecret(name) then
        return nil
    end

    return name
end

local function applySighting(entry, name, mapID, level, classification, counted, now, who)
    entry.lastSeen = now
    entry.lastSeenBy = who
    if counted then
        if entry.sightings == 0 then
            entry.firstSeenBy = who
        end
        entry.sightings = entry.sightings + 1
    end

    if name then
        entry.name = name
        entry.nameLocale = ns.locale
    end

    if mapID then
        entry.maps[mapID] = true
    end

    if level then
        entry.levelMin = math.min(entry.levelMin or level, level)
        entry.levelMax = math.max(entry.levelMax or level, level)
    end

    entry.classification = classification or entry.classification
end

-- Writes the sighting into every scope. Chat and debug output follow the
-- character scope, so they report what this character discovered.
function Bestiary.Record(unit)
    if not unit or not ns.recordScopes then
        return
    end

    local isPlayer = ns.Compat.Boolean(UnitIsPlayer(unit))
    if isPlayer == nil or isPlayer then
        return
    end

    local guid, name = ns.Compat.UnitIdentity(unit)
    if not guid then
        return
    end

    local creatureID = ns.Compat.CreatureIDFromGUID(guid)
    if not creatureID then
        return
    end

    local attackable = ns.Compat.IsAttackable(unit)
    local mapID = ns.Compat.CurrentMapID()
    local level = ns.Compat.UnitLevel(unit)
    local classification = ns.Compat.UnitClassification(unit)
    local counted = countSighting(guid)
    local now = time()
    local who = playerName()

    for _, scope in ipairs(ns.recordScopes) do
        local entry = ensure(scope.bestiary, creatureID, attackable)
        local isNew = entry.sightings == 0
        applySighting(entry, name, mapID, level, classification, counted, now, who)

        if scope.character then
            local displayName = entry.name or ns.L["Unknown creature #%d"]:format(creatureID)
            if isNew then
                ns.Announce(ns.L["New creature"], displayName, ns.ChatColors.creature)
            end
            local detail = ("%s [%s]"):format(displayName, guid:sub(-8))
            if not counted then
                detail = ("%s (%s)"):format(detail, ns.L["already counted"])
            end
            ns.Debug(ns.L["Sighting"], detail, ns.ChatColors.creature)
        end
    end

    -- Sightings can happen in bursts (nameplates, target swapping).
    ns.Debounce("bestiary-changed", 1, function()
        ns.DataChanged()
    end)
end

function Bestiary.RecordKill(creatureID)
    if not ns.recordScopes then
        return
    end

    local who = playerName()
    for _, scope in ipairs(ns.recordScopes) do
        local mob = ensure(scope.bestiary, creatureID, true)
        if scope.character and not mob.kills then
            ns.Announce(
                ns.L["First kill"],
                mob.name or ns.L["Unknown creature #%d"]:format(creatureID),
                ns.ChatColors.kill
            )
        end
        mob.kills = (mob.kills or 0) + 1
        mob.lastKill = time()
        mob.lastKillBy = who
    end
end

-- Counts corpses that dropped the item, not the stack size, so the drop chance
-- is drops divided by kills.
function Bestiary.AddDrop(creatureID, itemID)
    if not ns.recordScopes then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = ensure(scope.bestiary, creatureID, true)
        local known = LootCodec.Decode(mob.loot)[itemID] ~= nil
        mob.loot = LootCodec.Add(mob.loot, itemID, 1)
        if scope.character and not known then
            local item = ns.Services.Items.Get(itemID)
            local itemName = item and item.n or ns.L["Item #%d"]:format(itemID)
            local creature = mob.name or ns.L["Unknown creature #%d"]:format(creatureID)
            ns.Announce(ns.L["New loot"], creature .. ": " .. itemName, ns.ChatColors.loot)
        end
    end
end

function Bestiary.SetVendor(creatureID, stock, classID)
    if not ns.recordScopes then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local entry = ensure(scope.bestiary, creatureID, false)
        if scope.character and not entry.vendor then
            ns.Announce(
                ns.L["New merchant"],
                entry.name or ns.L["Unknown creature #%d"]:format(creatureID),
                ns.ChatColors.merchant
            )
        end
        entry.vendor = { stock = stock, class = classID, seen = time() }
    end

    ns.DataChanged()
end

-- kind is "mob" or "npc".
function Bestiary.Get(kind, creatureID)
    local store = storeFor(kind)
    return store and store[creatureID] or nil
end

function Bestiary.CountMaps(entry)
    local count = 0
    if entry and entry.maps then
        for _ in pairs(entry.maps) do
            count = count + 1
        end
    end

    return count
end

function Bestiary.Count(kind)
    local store = storeFor(kind)
    if not store then
        return 0
    end

    local count = 0
    for _ in pairs(store) do
        count = count + 1
    end

    return count
end

function Bestiary.Forget(kind, creatureID)
    local store = storeFor(kind)
    if not store or not store[creatureID] then
        return false
    end

    store[creatureID] = nil
    ns.DataChanged()
    return true
end

function Bestiary.ForgetAll()
    if not ns.bestiaryDB then
        return
    end

    wipe(ns.bestiaryDB.mobs)
    wipe(ns.bestiaryDB.npcs)
    ns.DataChanged()
end

function Bestiary.SortedIDs(kind, out)
    wipe(out)

    local store = storeFor(kind)
    if not store then
        return out
    end

    for creatureID in pairs(store) do
        out[#out + 1] = creatureID
    end

    table.sort(out, function(left, right)
        return (store[left].name or "") < (store[right].name or "")
    end)

    return out
end

local function firstSeenAt(entry)
    return entry.firstSeen
end

local function totalSightings(entry)
    return entry.sightings
end

-- Ranks mobs and npcs together; a creature id exists in only one of the stores.
local function topCreatures(limit, scoreOf)
    local out = ns.Util.CollectTop({}, storeFor("mob"), limit, scoreOf)
    return ns.Util.CollectTop(out, storeFor("npc"), limit, scoreOf)
end

function Bestiary.Newest(limit)
    return topCreatures(limit, firstSeenAt)
end

function Bestiary.MostSeen(limit)
    return topCreatures(limit, totalSightings)
end

function Bestiary.TrackNameplates()
    return ns.db ~= nil and ns.db.options.trackNameplates == true
end

ns.On("PLAYER_TARGET_CHANGED", Bestiary, function()
    Bestiary.Record("target")
end)

ns.On("UPDATE_MOUSEOVER_UNIT", Bestiary, function()
    Bestiary.Record("mouseover")
end)

ns.On("NAME_PLATE_UNIT_ADDED", Bestiary, function(_, unit)
    if Bestiary.TrackNameplates() then
        Bestiary.Record(unit)
    end
end)
