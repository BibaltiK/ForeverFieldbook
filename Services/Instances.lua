local _, ns = ...

-- Dungeons, raids and scenarios by instance id. Every visit is a run. Leaving
-- ends it, but going back in within REENTRY seconds continues it, such as a
-- ghost that walks in again after a wipe, unless the instance was reset
-- meanwhile. A record holds:
-- name, kind, firstSeen, firstSeenBy, lastSeen, lastSeenBy, visits, time (seconds
-- inside), deaths, money, loot (LootCodec), seen (LootCodec of the items seen in
-- loot windows or rolls, each once), levelMin, levelMax, spots (entrances,
-- see Locations), maps = { [mapID] = true },
-- bosses = { [encounterID] = { name, kills, wipes, best, firstKill, lastKill,
-- loot, seen, creatures = { [creatureID] = true } } } and
-- runs = { { start, finish, difficulty, difficultyName, groupSize, kills, deaths, money, loot } }.
-- The run in progress is the last one; `meta.instanceRun` of the character
-- names it, so it survives a reload.
--
-- Loot is what reaches the bags or worn slots during a run, so items won by a
-- roll count and items left in a corpse or rolled to others do not. Gains at a
-- merchant, trade, mailbox, bank or quest turn-in are no loot. An item counts for
-- a boss when it came from the boss's corpse, was rolled for shortly after the
-- kill or arrived right after it without a loot window. An item from a corpse
-- also adds its merchant value to that creature once it arrives.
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
local EMPTY = {}
-- Rolls shortly after a boss kill are for its loot.
local BOSS_ROLL_TIME = 300
-- Items that arrive this soon after a kill without a loot window are the boss's
-- personal loot.
local BOSS_LOOT_TIME = 60
-- Quest rewards and trades reach the bags shortly after the turn-in or the
-- closed window.
local SETTLE_TIME = 3
-- Some clients name only the encounter and report the boss's death a moment
-- after its end; the first creature that dies this soon after is the boss.
local KILL_WINDOW = 5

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
-- The last boss killed in the run: its encounter id and when.
local lastBoss, lastBossAt
-- A won encounter whose boss creature is still unknown, and when it ended.
local unnamedBoss, unnamedAt
-- Item counts of bags and worn slots at the last scan, and the table the next
-- scan fills. Nil `owned` waits for the bags to be loaded after a login.
local owned, scanned = nil, {}
-- Windows and menus during which bag gains are no loot.
local busy = { merchant = false, trade = false, mail = false, bank = false }
local quietUntil = 0
-- What an item about to arrive came from: the encounter id of a boss, or 0 for
-- other loot, and when that was noted.
local pendingBoss, pendingAt = {}, {}
-- The corpse an item about to arrive was seen in, and when.
local pendingCorpse, pendingCorpseAt = {}, {}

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

    for encounterID, boss in pairs(record.bosses) do
        if Search.Matches(Instances.BossTitle(boss, encounterID), needle) then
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

-- The server answers frequent requests for the locks with "You are doing that
-- too fast", and the open tab refreshes after every change of the records.
local LOCK_REQUEST_INTERVAL = 60
local locksRequestedAt

-- Asks the server for the instance locks, at most once per interval.
function Instances.RequestLocks()
    local now = time()
    if locksRequestedAt and now - locksRequestedAt < LOCK_REQUEST_INTERVAL then
        return
    end

    locksRequestedAt = now
    Compat.RequestInstanceLocks()
end

-- The creature of a boss: one the end of the fight named, else the mob of the
-- bestiary with the boss's name, as some clients only name the encounter.
function Instances.BossCreature(boss)
    local creatureID = next(boss.creatures or EMPTY)
    if creatureID or not boss.name then
        return creatureID
    end

    return ns.Services.Bestiary.FindMob(boss.name)
end

-- The name of a boss: its creature's, followed by the encounter's when that
-- differs, as in "Magmatus (Infurnus)".
function Instances.BossTitle(boss, encounterID)
    local creatureID = Instances.BossCreature(boss)
    local creature = creatureID and ns.Services.Bestiary.Find(creatureID)
    local name = creature and creature.name
    if not name then
        return boss.name or ns.L["Boss #%d"]:format(encounterID)
    end
    if boss.name and boss.name ~= name then
        return ("%s (%s)"):format(name, boss.name)
    end

    return name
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
local function forActive(apply, a, b, c)
    local active = activeRun()
    if not active then
        return false
    end

    for _, scope in ipairs(ns.recordScopes) do
        local record = scope.bundle.instances[active.id]
        local run = record and record.runs[#record.runs]
        if run then
            apply(record, run, a, b, c)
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

local function readOwned(out)
    wipe(out)
    Compat.BagCounts(out)
    return Compat.EquippedCounts(out)
end

local function isBusy()
    return busy.merchant or busy.trade or busy.mail or busy.bank or time() < quietUntil
end

-- Compares the bags and worn slots with the last scan; what was added is loot.
local function scanOwned()
    if not activeRun() then
        return
    end

    readOwned(scanned)
    if owned and not isBusy() then
        for itemID, count in pairs(scanned) do
            local gained = count - (owned[itemID] or 0)
            if gained > 0 then
                Instances.AddLoot(itemID, gained)
            end
        end
    end
    owned, scanned = scanned, owned or {}
end

-- The counts a run starts from. After a login or reload the bags may still be
-- loading, so the next scan only takes them.
local function resetOwned(loading)
    wipe(pendingBoss)
    wipe(pendingAt)
    wipe(pendingCorpse)
    wipe(pendingCorpseAt)
    lastBoss, lastBossAt = nil, nil
    -- A loading screen closes every window, also when no event told so.
    for key in pairs(busy) do
        busy[key] = false
    end
    if loading then
        owned = nil
        return
    end

    owned = readOwned(owned or {})
end

-- Called on entering the world, where `loading` tells a login or reload, and
-- on every change of the zone. Only a loading screen leaves an instance, so a
-- change of the zone never ends or replaces the run in progress.
function Instances.Update(event, isInitialLogin, isReloadingUi)
    if not ns.characterDB then
        return
    end

    local meta = ns.characterDB.meta
    local run = meta.instanceRun
    local current, unknown = Compat.CurrentInstance()
    if unknown or (event == "ZONE_CHANGED_NEW_AREA" and run and not run.left) then
        return
    end

    local loading = isInitialLogin == true or isReloadingUi == true
    local now = time()
    if run and not run.left and (not current or current.id ~= run.id) then
        leave(run, now)
    end
    if not current then
        return
    end

    if run and run.id == current.id then
        if not run.left then
            run.out = nil
            if loading then
                resetOwned(true)
            end
            return
        end
        if now - run.left <= REENTRY and not run.reset then
            resume(run, now)
            resetOwned(loading)
            return
        end
    end

    if ns.IsRecording("instances") then
        startRun(current, now)
        resetOwned(loading)
    end
end

local function addLoot(record, run, itemID, quantity, encounterID)
    record.loot = LootCodec.Add(record.loot, itemID, quantity)
    run.loot = LootCodec.Add(run.loot, itemID, quantity)
    local boss = encounterID and record.bosses[encounterID]
    if boss then
        boss.loot = LootCodec.Add(boss.loot, itemID, quantity)
    end
end

-- The boss an item is loot of, or nil: where it came from, else a kill just before.
local function bossOf(itemID, now)
    local noted = pendingBoss[itemID]
    if noted and now - pendingAt[itemID] <= BOSS_ROLL_TIME then
        pendingBoss[itemID] = nil
        return noted ~= 0 and noted or nil
    end

    return lastBoss and now - lastBossAt <= BOSS_LOOT_TIME and lastBoss or nil
end

-- The creature whose corpse held the item, or nil: a loot window shortly before.
local function corpseOf(itemID, now)
    local creatureID = pendingCorpse[itemID]
    if not creatureID then
        return nil
    end

    pendingCorpse[itemID] = nil
    return now - pendingCorpseAt[itemID] <= BOSS_ROLL_TIME and creatureID or nil
end

-- An item that reached the bags or worn slots during the run.
function Instances.AddLoot(itemID, quantity)
    if not ns.IsRecording("instances") or not activeRun() then
        return
    end

    local info = Compat.ItemInfo(itemID)
    local now = time()
    Items.Record(itemID, info and info.name, info and info.quality, quantity)
    forActive(addLoot, itemID, quantity, bossOf(itemID, now))
    local creatureID = corpseOf(itemID, now)
    if creatureID then
        ns.Services.Bestiary.AddItemValue(creatureID, itemID, quantity)
    end
end

-- The encounter id of the boss the creature is, or nil.
local function encounterOf(creatureID)
    local active = activeRun()
    local record = creatureID and active and Instances.Get(active.id)
    if not record then
        return nil
    end

    -- Without the creatures of a fight the name of the corpse tells the boss.
    local creature = ns.Services.Bestiary.Find(creatureID)
    local name = creature and creature.name
    for encounterID, boss in pairs(record.bosses) do
        if boss.creatures then
            if boss.creatures[creatureID] then
                return encounterID
            end
        elseif name and boss.name == name then
            return encounterID
        end
    end

    return nil
end

local function notePending(itemID, encounterID)
    pendingBoss[itemID] = encounterID or 0
    pendingAt[itemID] = time()
end

-- An item the player may take from a loot window; `creatureID` is its corpse.
-- Marks an item as seen in the instance and, with `encounterID`, at its boss.
local function addSeen(record, _, itemID, encounterID)
    if not LootCodec.Decode(record.seen)[itemID] then
        record.seen = LootCodec.Add(record.seen, itemID, 1)
    end
    local boss = encounterID and record.bosses[encounterID]
    if boss and not LootCodec.Decode(boss.seen)[itemID] then
        boss.seen = LootCodec.Add(boss.seen, itemID, 1)
    end
end

local function noteSeen(itemID, encounterID)
    if ns.IsRecording("instances") then
        forActive(addSeen, itemID, encounterID)
    end
end

-- An item in a loot window; `creatureID` is its corpse. A locked slot, such as
-- one that is still rolled for, is only seen; the player may take the others.
function Instances.NoteDrop(itemID, creatureID, locked)
    if creatureID then
        pendingCorpse[itemID] = creatureID
        pendingCorpseAt[itemID] = time()
    end
    local encounterID = encounterOf(creatureID)
    if not locked then
        notePending(itemID, encounterID)
    end
    noteSeen(itemID, encounterID)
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
    if won then
        lastBoss, lastBossAt = encounterID, now
        unnamedBoss = #creatures == 0 and encounterID or nil
        unnamedAt = now
    end
    if forActive(addFight, fight, now) then
        ns.Debug(ns.L[won and "Boss defeated" or "Wipe"], name or tostring(encounterID), ns.ChatColors.kill)
    end
end

local function addBossCreature(record, _, encounterID, creatureID)
    local boss = record.bosses[encounterID]
    if boss and not boss.creatures then
        boss.creatures = { [creatureID] = true }
        ns.Services.Bestiary.SetBoss(creatureID, boss.name)
    end
end

-- A creature died. The first one right after a won encounter without named
-- bosses is its boss. Secret GUIDs and players or pets are skipped.
local function noteDeath(guid)
    local creatureID = unnamedBoss and Compat.CreatureIDFromGUID(guid)
    if not creatureID or not guid:find("^Creature%-") then
        return
    end

    local encounterID = unnamedBoss
    unnamedBoss = nil
    if time() - unnamedAt <= KILL_WINDOW and ns.IsRecording("instances") then
        forActive(addBossCreature, encounterID, creatureID)
    end
end

-- Bosses recorded before their creature was learned: the mob of the bestiary
-- with the boss's name, else the one that died first within KILL_WINDOW after
-- the last kill of the boss.
local function learnBossCreatures(scope)
    local mobs = scope.bestiary.mobs
    for _, record in pairs(scope.bundle.instances) do
        for encounterID, boss in pairs(record.bosses) do
            local named = not boss.creatures and boss.name and ns.Services.Bestiary.FindMob(boss.name)
            local killedAt = not boss.creatures and not named and boss.lastKill
            local best, bestAt = named, nil
            for creatureID, mob in pairs(killedAt and mobs or EMPTY) do
                local at = mob.lastKill
                if at and at >= killedAt and at - killedAt <= KILL_WINDOW and (not bestAt or at < bestAt) then
                    best, bestAt = creatureID, at
                end
            end
            if best then
                addBossCreature(record, nil, encounterID, best)
            end
        end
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

ns.On("UNIT_DIED", Instances, function(_, guid)
    noteDeath(guid)
end)

ns.On("PARTY_KILL", Instances, function(_, _, targetGUID)
    noteDeath(targetGUID)
end)

ns.On("PLAYER_LOGIN", Instances, function()
    for _, scope in ipairs(ns.recordScopes) do
        learnBossCreatures(scope)
    end
end)

ns.On("PLAYER_DEAD", Instances, function()
    if ns.IsRecording("instances") then
        forActive(addDeath)
    end
end)

ns.On("BAG_UPDATE_DELAYED", Instances, scanOwned)

-- A roll shortly after a boss kill is for the boss's loot.
ns.On("START_LOOT_ROLL", Instances, function(_, rollID)
    local itemID = activeRun() and Compat.RollItem(rollID)
    if not itemID then
        return
    end

    local recent = lastBoss and time() - lastBossAt <= BOSS_ROLL_TIME
    local encounterID = recent and lastBoss or nil
    notePending(itemID, encounterID)
    noteSeen(itemID, encounterID)
end)

local function watch(key, openEvent, closeEvent)
    ns.On(openEvent, Instances, function()
        busy[key] = true
    end)
    ns.On(closeEvent, Instances, function()
        busy[key] = false
        quietUntil = time() + SETTLE_TIME
    end)
end

watch("merchant", "MERCHANT_SHOW", "MERCHANT_CLOSED")
watch("trade", "TRADE_SHOW", "TRADE_CLOSED")
watch("mail", "MAIL_SHOW", "MAIL_CLOSED")
watch("bank", "BANKFRAME_OPENED", "BANKFRAME_CLOSED")

ns.On("QUEST_TURNED_IN", Instances, function()
    quietUntil = time() + SETTLE_TIME
end)

-- A reset makes the next visit a new run, however soon. It is noticed when the
-- player resets the instances and when the client reports a reset; a report
-- that the reset failed takes it back.
local function leftRun()
    local run = ns.characterDB and ns.characterDB.meta.instanceRun
    return run and run.left and run or nil
end

local function markReset(reset)
    local run = leftRun()
    if not run or run.reset == reset then
        return
    end

    run.reset = reset
    local title = Instances.Title(ns.characterDB.instances[run.id], run.id)
    ns.Debug(ns.L[reset and "Instance reset" or "Instance not reset"], title, ns.ChatColors.chronicle)
end

Compat.OnInstancesReset(function()
    markReset(true)
end)

local resetPatterns = {
    [true] = { ns.Util.FormatPattern(_G.INSTANCE_RESET_SUCCESS) },
    [false] = {
        ns.Util.FormatPattern(_G.INSTANCE_RESET_FAILED),
        ns.Util.FormatPattern(_G.INSTANCE_RESET_FAILED_OFFLINE),
        ns.Util.FormatPattern(_G.INSTANCE_RESET_FAILED_ZONING),
    },
}

ns.On("CHAT_MSG_SYSTEM", Instances, function(_, message)
    local run = leftRun()
    if not run or type(message) ~= "string" or Compat.IsSecret(message) then
        return
    end

    local record = ns.characterDB.instances[run.id]
    for reset, patterns in pairs(resetPatterns) do
        for _, pattern in pairs(patterns) do
            if record and message:match(pattern) == record.name then
                markReset(reset)
            end
        end
    end
end)

ns.OnDataCleared(Instances, function()
    if ns.characterDB then
        ns.characterDB.meta.instanceRun = nil
    end
    Instances.Update()
end)
