local _, ns = ...

-- Dungeons, raids and scenarios by instance id. Every visit is a run. Leaving
-- ends it, but going back in within REENTRY seconds continues it, such as a
-- ghost that walks in again after a wipe. The first loot tells the copy of the
-- instance (see copyOf) and corrects that guess: a visit to the copy of the
-- previous run continues it however late, a reset copy starts a new run. A
-- record holds:
-- name, kind, firstSeen, firstSeenBy, lastSeen, lastSeenBy, visits, time (seconds
-- inside), deaths, money, loot (LootCodec), levelMin, levelMax, spots (entrances,
-- see Locations), maps = { [mapID] = true },
-- bosses = { [encounterID] = { name, kills, wipes, best, firstKill, lastKill,
-- creatures = { [creatureID] = true } } } and
-- runs = { { start, finish, difficulty, difficultyName, groupSize, kills, deaths, money, loot, copy } }.
-- The run in progress is the last one; `meta.instanceRun` of the character
-- names it and its copy, so it survives a reload.
local Instances = ns.Services.Instances
local Compat = ns.Compat
local Items = ns.Services.Items
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local Search = ns.Services.Search

local MAX_RUNS = 30
Instances.MAX_RUNS = MAX_RUNS
local REENTRY = 900
Instances.REENTRY = REENTRY

-- Kinds in menu order, with the English keys of their label.
Instances.kinds = {
    { id = "party", label = "Dungeon" },
    { id = "raid", label = "Raid" },
    { id = "scenario", label = "Scenario" },
}

local kindLabels = {}
for _, kind in ipairs(Instances.kinds) do
    kindLabels[kind.id] = kind.label
end

-- Where the player stood when the last loading screen began, outside of instances.
local entrance
-- When the boss fight in progress began.
local pullAt

local function store()
    return ns.charDB and ns.charDB.instances
end

local function activeRun()
    local run = ns.characterDB and ns.characterDB.meta.instanceRun
    return run and not run.left and run or nil
end

function Instances.Get(instanceID)
    local records = store()
    return records and records[instanceID] or nil
end

function Instances.Title(record, instanceID)
    return record and record.name or ns.L["Instance #%d"]:format(instanceID)
end

function Instances.KindLabel(kind)
    return ns.L[kindLabels[kind] or "Instance"]
end

-- The id of the instance the player is in while a run is recorded, or nil.
function Instances.CurrentID()
    local run = activeRun()
    return run and run.id or nil
end

-- Finds an instance by its name, a boss or an item looted inside.
function Instances.Matches(record, needle)
    if Search.Matches(record.name, needle) then
        return true
    end

    for _, boss in pairs(record.bosses) do
        if Search.Matches(boss.name, needle) then
            return true
        end
    end

    for itemID in pairs(LootCodec.Decode(record.loot)) do
        if Search.Matches(Items.Name(itemID), needle) then
            return true
        end
    end

    return false
end

-- Boss fights as { encounterID, boss } sorted by the first kill, unbeaten bosses last.
function Instances.Bosses(record)
    local list = {}
    for encounterID, boss in pairs(record.bosses) do
        list[#list + 1] = { encounterID = encounterID, boss = boss }
    end

    table.sort(list, function(left, right)
        local leftKill, rightKill = left.boss.firstKill or math.huge, right.boss.firstKill or math.huge
        if leftKill ~= rightKill then
            return leftKill < rightKill
        end

        return left.encounterID < right.encounterID
    end)

    return list
end

-- The current locks of the instance from Compat.SavedInstances, one per difficulty.
function Instances.Locks(instanceID)
    local locks = {}
    for _, lock in ipairs(Compat.SavedInstances()) do
        if lock.id == instanceID then
            locks[#locks + 1] = lock
        end
    end

    return locks
end

local function newRecord(current, now, who)
    return {
        name = current.name,
        kind = current.kind,
        firstSeen = now,
        firstSeenBy = who,
        visits = 0,
        time = 0,
        deaths = 0,
        money = 0,
        maps = {},
        bosses = {},
        runs = {},
    }
end

local function startRun(current, now)
    local who = Compat.PlayerFullName()
    local level = Compat.UnitLevel("player")
    local mapID = Compat.CurrentMapID()

    for _, scope in ipairs(ns.recordScopes) do
        local records = scope.bundle.instances
        local record = records[current.id]
        if not record then
            record = newRecord(current, now, who)
            records[current.id] = record
        end

        record.name = current.name or record.name
        record.kind = current.kind
        record.visits = record.visits + 1
        record.lastSeen = now
        record.lastSeenBy = who
        if level then
            record.levelMin = math.min(record.levelMin or level, level)
            record.levelMax = math.max(record.levelMax or level, level)
        end
        if mapID then
            record.maps[mapID] = true
        end
        if entrance then
            Locations.Add(record, entrance, true)
        end

        local runs = record.runs
        runs[#runs + 1] = {
            start = now,
            difficulty = current.difficultyID,
            difficultyName = current.difficultyName,
            groupSize = current.groupSize,
            kills = 0,
            deaths = 0,
            money = 0,
        }
        while #runs > MAX_RUNS do
            table.remove(runs, 1)
        end

        if scope.character then
            ns.Debug(ns.L["Instance"], Instances.Title(record, current.id), ns.ChatColors.chronicle)
        end
    end

    ns.characterDB.meta.instanceRun = { id = current.id, entered = now }
    ns.DataChanged()
end

-- Calls `apply(record, run, ...)` for the run in progress in every scope.
-- `apply` is a function of this file, so no closure is made per call.
local function forActive(apply, a, b)
    local active = activeRun()
    if not active then
        return false
    end

    for _, scope in ipairs(ns.recordScopes) do
        local record = scope.bundle.instances[active.id]
        local run = record and record.runs[#record.runs]
        if run then
            apply(record, run, a, b)
        end
    end

    ns.DataChanged()
    return true
end

local function finish(record, run, now, entered)
    record.time = record.time + math.max(0, now - entered)
    run.finish = now
end

-- Ends the run in progress when the player left its instance; a logout inside
-- ends it when the player stepped out of the world.
local function leave(active, now)
    local left = active.out or now
    forActive(finish, left, active.entered)
    active.left = left
    active.out = nil
end

local function resume(active, now)
    active.left = nil
    active.out = nil
    active.entered = now
end

local function addMap(record, _, mapID)
    record.maps[mapID] = true
end

-- The copy of the instance a creature or object belongs to: its GUID carries it
-- as zone uid, `<type>-0-<server>-<instanceID>-<zoneUID>-<id>-<spawn>`. Nil for
-- other GUIDs and those of another instance.
local function copyOf(guid, instanceID)
    if Compat.IsSecret(guid) or type(guid) ~= "string" then
        return nil
    end

    local mapID, zoneUID = guid:match("^%a+%-%d+%-%d+%-(%d+)%-(%d+)%-")
    if tonumber(mapID) ~= instanceID or zoneUID == "0" then
        return nil
    end

    return zoneUID
end

-- Joins a run that turned out to be in the copy of the previous run into that
-- one, so the earlier run goes on.
local function joinPrevious(record, run, copy)
    local runs = record.runs
    local previous = runs[#runs - 1]
    if not previous or previous.copy ~= copy then
        run.copy = copy
        return
    end

    previous.kills = previous.kills + run.kills
    previous.deaths = previous.deaths + run.deaths
    previous.money = previous.money + run.money
    for itemID, count in pairs(LootCodec.Decode(run.loot)) do
        previous.loot = LootCodec.Add(previous.loot, itemID, count)
    end
    runs[#runs] = nil
    record.visits = record.visits - 1
end

-- A creature or object of the instance, such as a looted corpse, tells which
-- copy the run is in.
function Instances.NoteGUID(guid)
    local active = activeRun()
    local copy = active and copyOf(guid, active.id)
    if not copy or copy == active.copy then
        return
    end
    ns.Debug(ns.L["Instance copy"], copy, ns.ChatColors.chronicle)

    if not active.copy then
        active.copy = copy
        forActive(joinPrevious, copy)
        return
    end

    -- The instance was reset, so the visit since going back in is a new run.
    local current = Compat.CurrentInstance()
    if current and current.id == active.id and ns.IsRecording("instances") then
        startRun(current, active.entered)
        forActive(joinPrevious, copy)
        ns.characterDB.meta.instanceRun.copy = copy
    end
end

function Instances.Update()
    if not ns.characterDB then
        return
    end

    local now = time()
    local meta = ns.characterDB.meta
    local run = meta.instanceRun
    local current = Compat.CurrentInstance()
    if run and not run.left and (not current or current.id ~= run.id) then
        leave(run, now)
    end
    if not current then
        return
    end

    if run and run.id == current.id then
        if not run.left then
            run.out = nil
            return
        end
        if now - run.left <= REENTRY then
            resume(run, now)
            return
        end
    end

    if ns.IsRecording("instances") then
        startRun(current, now)
    end
end

local function addLoot(record, run, itemID, quantity)
    record.loot = LootCodec.Add(record.loot, itemID, quantity)
    run.loot = LootCodec.Add(run.loot, itemID, quantity)
end

-- An item looted while a run is in progress.
function Instances.AddLoot(itemID, quantity)
    if ns.IsRecording("instances") then
        forActive(addLoot, itemID, quantity)
    end
end

local function addMoney(record, run, copper)
    record.money = record.money + copper
    run.money = run.money + copper
end

-- Money that arrived from loot while a run is in progress.
function Instances.AddMoney(copper)
    if ns.IsRecording("instances") and copper > 0 then
        forActive(addMoney, copper)
    end
end

local function addDeath(record, run)
    record.deaths = record.deaths + 1
    run.deaths = run.deaths + 1
end

-- `fight` is { encounterID, name, won, duration, creatures }, see RecordFight.
local function addFight(record, run, fight, now)
    local boss = record.bosses[fight.encounterID]
    if not boss then
        boss = { name = fight.name, kills = 0, wipes = 0 }
        record.bosses[fight.encounterID] = boss
    end

    boss.name = fight.name or boss.name
    for _, creature in ipairs(fight.creatures) do
        boss.creatures = boss.creatures or {}
        boss.creatures[creature.creatureID] = true
    end
    if not fight.won then
        boss.wipes = boss.wipes + 1
        return
    end

    boss.kills = boss.kills + 1
    boss.firstKill = boss.firstKill or now
    boss.lastKill = now
    if fight.duration then
        boss.best = math.min(boss.best or fight.duration, fight.duration)
    end
    run.kills = run.kills + 1
end

-- A boss fight that ended. `creatures` lists its bosses as { creatureID, name }.
function Instances.RecordFight(encounterID, name, won, creatures)
    if not encounterID or not ns.IsRecording("instances") then
        return
    end

    local now = time()
    local fight = {
        encounterID = encounterID,
        name = name,
        won = won,
        duration = pullAt and now - pullAt,
        creatures = creatures,
    }
    pullAt = nil
    if forActive(addFight, fight, now) then
        ns.Debug(ns.L[won and "Boss defeated" or "Wipe"], name or tostring(encounterID), ns.ChatColors.kill)
    end
end

local function firstSeenAt(record)
    return record.firstSeen
end

function Instances.Newest(limit)
    return ns.Util.CollectTop({}, store(), limit, firstSeenAt)
end

-- The loading screen begins where the player entered, unless the dungeon
-- finder teleports the group in.
ns.On("PLAYER_LEAVING_WORLD", Instances, function()
    local run = activeRun()
    if run then
        run.out = time()
    end
    entrance = not Compat.CurrentInstance() and not Compat.InFinderGroup() and Locations.Here() or nil
end)

ns.On("PLAYER_ENTERING_WORLD", Instances, Instances.Update)
ns.On("ZONE_CHANGED_NEW_AREA", Instances, Instances.Update)

-- Floors of an instance are maps of their own.
local function onSubZone()
    local mapID = activeRun() and Compat.CurrentMapID()
    if mapID then
        forActive(addMap, mapID)
    end
end

ns.On("ZONE_CHANGED", Instances, onSubZone)
ns.On("ZONE_CHANGED_INDOORS", Instances, onSubZone)

ns.On("ENCOUNTER_START", Instances, function()
    pullAt = time()
end)

ns.On("ENCOUNTER_END", Instances, function(_, encounterID, encounterName, _, _, success, unitStatus)
    local id, name, won = Compat.Encounter(encounterID, encounterName, success)
    local _, creatures = Compat.EncounterBosses(encounterName, unitStatus)
    Instances.RecordFight(id, name, won, creatures)
end)

ns.On("PLAYER_DEAD", Instances, function()
    if ns.IsRecording("instances") then
        forActive(addDeath)
    end
end)

ns.OnDataCleared(Instances, function()
    if ns.characterDB then
        ns.characterDB.meta.instanceRun = nil
    end
    Instances.Update()
end)
