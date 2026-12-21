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

-- Remembers the map of a creature that has none yet, such as one known only
-- from its loot.
local function noteMap(entry, mapID)
    if mapID and not next(entry.maps) then
        entry.maps[mapID] = true
    end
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

-- Rare creatures keep the times of their latest sightings, so the bestiary can
-- tell how long ago one was seen and roughly how often it appears.
local MAX_RARE_SIGHTINGS = 5
-- Sightings closer than this belong to the same appearance.
local MIN_SIGHTING_GAP = 300
-- A rare creature is reported again at the earliest after this time.
local RARE_REPORT_DELAY = 600
local reportedRares = {}

function Bestiary.IsRare(entry)
    return entry.classification == "rare" or entry.classification == "rareelite"
end

-- Times of the latest sightings of a rare creature, oldest first.
function Bestiary.Sightings(entry)
    local times = {}
    for value in (entry.seen or ""):gmatch("%d+") do
        times[#times + 1] = tonumber(value)
    end

    return times
end

local function addSightingTime(entry, now)
    local times = Bestiary.Sightings(entry)
    times[#times + 1] = now
    while #times > MAX_RARE_SIGHTINGS do
        table.remove(times, 1)
    end

    entry.seen = table.concat(times, ",")
end

-- Average time between the recorded appearances, or nil with fewer than two.
function Bestiary.SightingGap(entry)
    local times = Bestiary.Sightings(entry)
    local total, gaps = 0, 0
    for index = 2, #times do
        local gap = times[index] - times[index - 1]
        if gap >= MIN_SIGHTING_GAP then
            total = total + gap
            gaps = gaps + 1
        end
    end

    return gaps > 0 and math.floor(total / gaps) or nil
end

local function reportRare(creatureID, entry, displayName, previousSeen, isNew, now)
    if isNew then
        ns.Services.Chronicle.Add("rare", { id = creatureID, n = entry.name })
    end

    local last = reportedRares[creatureID]
    if not ns.db.options.announceRares or (last and now - last < RARE_REPORT_DELAY) then
        return
    end

    reportedRares[creatureID] = now
    local text = displayName
    if previousSeen and not isNew then
        text = ns.L["%s, last seen %s ago"]:format(displayName, ns.Util.FormatDuration(now - previousSeen))
    end
    ns.Announce(ns.L["Rare creature"], text, ns.ChatColors.rare)
    PlaySound(SOUNDKIT.RAID_WARNING)
end

-- Some client languages name male and female creatures of one id apart, such as
-- "Schleicher" and "Schleicherin der Defias". `name` keeps the male or neutral
-- form and `nameFemale` the female one where it differs; a creature only seen
-- as female shows that form as `name`. `female` is nil when the sex is unknown.
-- Names come from the client, whatever language the addon shows; another
-- client language starts both over.
local function applyName(entry, name, female)
    local locale = GetLocale()
    if entry.nameLocale ~= locale then
        entry.name, entry.nameFemale, entry.nameLocale = nil, nil, locale
    end

    if not female then
        if name ~= entry.nameFemale then
            entry.name = name
        end
    elseif not entry.name or entry.name == name then
        entry.name = name
        entry.nameFemale = nil
    else
        entry.nameFemale = name
    end
end

local function applySighting(entry, name, female, mapID, level, classification, creatureType, counted, now, who)
    entry.lastSeen = now
    entry.lastSeenBy = who
    if counted then
        if entry.sightings == 0 then
            entry.firstSeenBy = who
        end
        entry.sightings = entry.sightings + 1
    end

    if name then
        applyName(entry, name, female)
    end

    if mapID then
        entry.maps[mapID] = true
    end

    if level then
        entry.levelMin = math.min(entry.levelMin or level, level)
        entry.levelMax = math.max(entry.levelMax or level, level)
    end

    entry.classification = classification or entry.classification
    entry.creatureType = creatureType or entry.creatureType
    if counted and Bestiary.IsRare(entry) then
        addSightingTime(entry, now)
    end
end

-- Writes the sighting into every scope. Chat and debug output follow the
-- character scope, so they report what this character discovered.
function Bestiary.Record(unit)
    if not unit or not ns.IsRecording("bestiary") then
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

    -- Pets of players carry the name their owner gave them and stand where
    -- the owner is, so they say nothing about the creature itself.
    if guid:find("^Pet%-") then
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
    local creatureType = ns.Compat.UnitCreatureType(unit)
    local female = ns.Compat.UnitIsFemale(unit)
    local counted = countSighting(guid)
    local now = time()
    local who = ns.Compat.PlayerFullName()

    for _, scope in ipairs(ns.recordScopes) do
        local entry = ensure(scope.bestiary, creatureID, attackable)
        local isNew = entry.sightings == 0
        local previousSeen = entry.lastSeen
        applySighting(entry, name, female, mapID, level, classification, creatureType, counted, now, who)

        if scope.character then
            local displayName = entry.name or ns.L["Unknown creature #%d"]:format(creatureID)
            if isNew then
                ns.Announce(ns.L["New creature"], displayName, ns.ChatColors.creature)
            end
            if counted and Bestiary.IsRare(entry) then
                reportRare(creatureID, entry, displayName, previousSeen, isNew, now)
            end
            local detail = ("%s [%s]"):format(displayName, guid:sub(-8))
            if not counted then
                detail = ("%s (%s)"):format(detail, ns.L["already counted"])
            end
            ns.Debug(ns.L["Sighting"], detail, ns.ChatColors.creature)
        end
    end

    if counted then
        ns.Services.Locations.MarkCreature(creatureID, false)
    end

    -- Sightings can happen in bursts (nameplates, target swapping).
    ns.Debounce("bestiary-changed", 1, function()
        ns.DataChanged()
    end)
end

-- Mobs known only from kills, loot or the damage meter were never seen as a
-- unit, such as in dungeons where the client hides them. Their count of
-- sightings means nothing and is not shown.
function Bestiary.ShowsSightings(entry, kind)
    return kind ~= "mob" or (entry.sightings or 0) > 0
end

-- The mob of that name, or nil. A mob marked as the boss of that name comes
-- first, then the one with the most kills.
function Bestiary.FindMob(name)
    local best, bestScore
    for creatureID, entry in pairs(storeFor("mob") or {}) do
        if entry.name == name or entry.nameFemale == name or entry.boss == name then
            local score = (entry.boss == name and 1000000 or 0) + (entry.kills or 0)
            if not best or score > bestScore or (score == bestScore and creatureID < best) then
                best, bestScore = creatureID, score
            end
        end
    end

    return best
end

-- A creature id exists in only one of the stores.
function Bestiary.Find(creatureID)
    return Bestiary.Get("mob", creatureID) or Bestiary.Get("npc", creatureID)
end

function Bestiary.RecordKill(creatureID)
    if not ns.IsRecording("bestiary") then
        return
    end

    local who = ns.Compat.PlayerFullName()
    local mapID = ns.Compat.CurrentMapID()
    for _, scope in ipairs(ns.recordScopes) do
        local mob = ensure(scope.bestiary, creatureID, true)
        noteMap(mob, mapID)
        if scope.character and not mob.kills then
            ns.Announce(
                ns.L["First kill"],
                mob.name or ns.L["Unknown creature #%d"]:format(creatureID),
                ns.ChatColors.kill
            )
        end
        -- Kills from before money was counted would lower the average, so the
        -- kills that can have brought money are counted on their own.
        mob.moneyKills = (mob.moneyKills or mob.money and mob.kills or 0) + 1
        mob.valueKills = (mob.valueKills or 0) + 1
        mob.kills = (mob.kills or 0) + 1
        mob.lastKill = time()
        mob.lastKillBy = who
    end
end

-- Adds money looted from the creature, in copper.
function Bestiary.AddMoney(creatureID, copper)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = ensure(scope.bestiary, creatureID, true)
        mob.money = (mob.money or 0) + copper
    end
end

-- Adds the merchant value of items looted from the creature, in copper.
function Bestiary.AddLootValue(creatureID, copper)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = ensure(scope.bestiary, creatureID, true)
        mob.lootValue = (mob.lootValue or 0) + copper
    end
end

-- Seconds until the sell price of an item that was still loading is asked for again.
local PRICE_DELAY = 1

-- Adds the merchant value of `quantity` items the player took from the
-- creature. The price can still be loading, so it is asked for once more.
function Bestiary.AddItemValue(creatureID, itemID, quantity, isRetry)
    local price = ns.Compat.SellPrice(itemID)
    if price then
        if price > 0 then
            Bestiary.AddLootValue(creatureID, price * quantity)
            ns.DataChanged()
        end
    elseif not isRetry then
        C_Timer.After(PRICE_DELAY, function()
            Bestiary.AddItemValue(creatureID, itemID, quantity, true)
        end)
    end
end

-- Average merchant value of the looted items per kill in copper, or nil. Like
-- for money, only kills since the value is counted lower the average.
function Bestiary.AverageLootValue(entry)
    if not entry.lootValue then
        return nil
    end

    return math.floor(entry.lootValue / math.max(1, entry.valueKills or 0) + 0.5)
end

-- Money and merchant value of the loot per kill in copper, or nil.
function Bestiary.TotalValue(entry)
    local money = Bestiary.AverageMoney(entry)
    local loot = Bestiary.AverageLootValue(entry)
    if not money and not loot then
        return nil
    end

    return (money or 0) + (loot or 0)
end

-- Average money per kill in copper, or nil without looted money. Kills without
-- looted money lower the average.
function Bestiary.AverageMoney(entry)
    local kills = entry.moneyKills or entry.kills or 0
    if not entry.money or kills == 0 then
        return nil
    end

    return math.floor(entry.money / kills + 0.5)
end

-- Counts corpses that dropped the item, not the stack size, so the drop chance
-- is drops divided by kills.
function Bestiary.AddDrop(creatureID, itemID)
    if not ns.IsRecording("bestiary") then
        return
    end

    local mapID = ns.Compat.CurrentMapID()
    for _, scope in ipairs(ns.recordScopes) do
        local mob = ensure(scope.bestiary, creatureID, true)
        noteMap(mob, mapID)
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

local function notifyChanged()
    ns.Debounce("bestiary-changed", 1, ns.DataChanged)
end

-- Records a mob known only by its id and name, such as from the damage meter or
-- a boss fight, where the client can hide the unit itself (in dungeons). `mapID`
-- is the map of the fight and only counts for a mob without a known map.
function Bestiary.Learn(creatureID, name, mapID)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local bestiary = scope.bestiary
        local isNew = not bestiary.mobs[creatureID] and not bestiary.npcs[creatureID]
        local entry = ensure(bestiary, creatureID, true)
        -- The sex of a learned mob is unknown, so its female form is kept.
        if name then
            applyName(entry, name, nil)
        end
        noteMap(entry, mapID)
        if isNew and scope.character then
            local displayName = entry.name or ns.L["Unknown creature #%d"]:format(creatureID)
            ns.Announce(ns.L["New creature"], displayName, ns.ChatColors.creature)
        end
    end
    notifyChanged()
end

-- Marks a mob as the boss of an encounter, by the encounter's name.
function Bestiary.SetBoss(creatureID, encounterName)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = scope.bestiary.mobs[creatureID]
        if mob and mob.boss ~= encounterName then
            mob.boss = encounterName
            notifyChanged()
        end
    end
end

-- Remembers a spell of a known mob. `kind` is "cast", "damage", "heal", "debuff"
-- or "buff"; `dispel` is the dispel type of the aura, if it has one; `control`
-- is the effect id of a loss of control that the client reported.
function Bestiary.AddAbility(creatureID, spellID, kind, dispel, control)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = scope.bestiary.mobs[creatureID]
        if mob then
            mob.abilities = mob.abilities or {}
            local ability = mob.abilities[spellID]
            if not ability then
                ability = {}
                mob.abilities[spellID] = ability
                if scope.character then
                    local creature = mob.name or ns.L["Unknown creature #%d"]:format(creatureID)
                    local spell = ns.Compat.SpellInfo(spellID) or ns.L["Spell #%d"]:format(spellID)
                    ns.Announce(ns.L["New ability"], creature .. ": " .. spell, ns.ChatColors.kill)
                end
            end
            local isNew = not ability[kind]
                or (dispel and ability.dispel ~= dispel)
                or (control and ability.control ~= control)
            if isNew then
                ability[kind] = true
                ability.dispel = dispel or ability.dispel
                ability.control = control or ability.control
                notifyChanged()
            end
        end
    end
end

-- Remembers that a known mob tries to run away at low health.
function Bestiary.SetFlees(creatureID)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = scope.bestiary.mobs[creatureID]
        if mob and not mob.flees then
            mob.flees = true
            if scope.character then
                local creature = mob.name or ns.L["Unknown creature #%d"]:format(creatureID)
                ns.Announce(ns.L["New ability"], creature .. ": " .. ns.L["Flees at low health"], ns.ChatColors.kill)
            end
            notifyChanged()
        end
    end
end

-- Remembers that a known mob put the player under crowd control whose spell and
-- kind the client kept secret.
function Bestiary.SetControls(creatureID)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = scope.bestiary.mobs[creatureID]
        if mob and not mob.controls then
            mob.controls = true
            if scope.character then
                local creature = mob.name or ns.L["Unknown creature #%d"]:format(creatureID)
                ns.Announce(ns.L["New ability"], creature .. ": " .. ns.L["Uses crowd control"], ns.ChatColors.kill)
            end
            notifyChanged()
        end
    end
end

-- Counts a cast of a known mob. `kind` is "cast", "channel" or "instant".
function Bestiary.CountCast(creatureID, kind)
    if not ns.IsRecording("bestiary") then
        return
    end

    for _, scope in ipairs(ns.recordScopes) do
        local mob = scope.bestiary.mobs[creatureID]
        if mob then
            mob.casts = mob.casts or {}
            mob.casts[kind] = (mob.casts[kind] or 0) + 1
            notifyChanged()
        end
    end
end

function Bestiary.SetVendor(creatureID, stock, classID)
    if not ns.IsRecording("bestiary") then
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

-- All creatures of a kind by their id.
function Bestiary.All(kind)
    return storeFor(kind) or {}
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

-- The creature types the list can be filtered and grouped by. Totems, gas clouds,
-- pets and creatures without a type count as "other".
Bestiary.typeIDs = { 1, 7, 2, 3, 4, 5, 6, 9, 8, 15 }

local listedTypes = {}
for index = 1, #Bestiary.typeIDs do
    listedTypes[Bestiary.typeIDs[index]] = true
end

-- A type id of `typeIDs`, "other", or "unknown" for creatures that were last seen
-- before their type was recorded.
function Bestiary.TypeKey(entry)
    local typeID = entry.creatureType
    if not typeID then
        return "unknown"
    end

    return listedTypes[typeID] and typeID or "other"
end

function Bestiary.TypeTitle(key)
    if key == "unknown" then
        return ns.L["Type unknown"]
    end

    return key ~= "other" and ns.Compat.CreatureTypeName(key) or ns.L["Other"]
end

Bestiary.ranks = { "normal", "elite", "rare", "rareelite", "worldboss" }

local listedRanks = {}
for index = 1, #Bestiary.ranks do
    listedRanks[Bestiary.ranks[index]] = true
end

-- Trivial and minor creatures count as normal ones.
function Bestiary.RankKey(entry)
    if not entry.classification then
        return "unknown"
    end

    return listedRanks[entry.classification] and entry.classification or "normal"
end

-- Values per kill the list can be sorted by.
Bestiary.valueOf = {
    average_money = Bestiary.AverageMoney,
    total_value = Bestiary.TotalValue,
}

local function firstSeenAt(entry)
    return entry.firstSeen
end

local sortValueOf = {
    newest = firstSeenAt,
    last_seen = function(entry)
        return entry.lastSeen
    end,
    average_money = Bestiary.AverageMoney,
    total_value = Bestiary.TotalValue,
    kills = function(entry)
        return entry.kills
    end,
    level_desc = function(entry)
        return entry.levelMax
    end,
    level_asc = function(entry)
        return entry.levelMin and -entry.levelMin
    end,
}

-- `mode` is "name" (default) or a key of `sortValueOf`: highest first, creatures
-- without a value last.
local sortIDs

function Bestiary.SortedIDs(kind, out, mode)
    local store = storeFor(kind)
    if not store then
        return wipe(out)
    end

    return ns.Util.CachedSort("bestiary:" .. kind .. ":" .. tostring(mode), store, out, function(sorted)
        for creatureID in pairs(store) do
            sorted[#sorted + 1] = creatureID
        end
        return sortIDs(store, sorted, mode)
    end)
end

-- Sorts creature ids of `store` by `mode`.
function sortIDs(store, out, mode)
    local valueOf = sortValueOf[mode]
    table.sort(out, function(left, right)
        local leftEntry, rightEntry = store[left], store[right]
        if valueOf then
            local leftValue = valueOf(leftEntry) or -math.huge
            local rightValue = valueOf(rightEntry) or -math.huge
            if leftValue ~= rightValue then
                return leftValue > rightValue
            end
        end

        local leftName, rightName = leftEntry.name or "", rightEntry.name or ""
        if leftName ~= rightName then
            return leftName < rightName
        end

        return left < right
    end)

    return out
end

-- Ranks mobs and npcs together; a creature id exists in only one of the stores.
function Bestiary.Newest(limit)
    local out = ns.Util.CollectTop({}, storeFor("mob"), limit, firstSeenAt)
    return ns.Util.CollectTop(out, storeFor("npc"), limit, firstSeenAt)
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

-- The end of a boss fight names its bosses even where the client hides the units.
ns.On("ENCOUNTER_END", Bestiary, function(_, _, encounterName, _, _, _, unitStatus)
    local title, bosses = ns.Compat.EncounterBosses(encounterName, unitStatus)
    local mapID = ns.Compat.CurrentMapID()
    for _, boss in ipairs(bosses) do
        Bestiary.Learn(boss.creatureID, boss.name, mapID)
        Bestiary.SetBoss(boss.creatureID, title or boss.name)
        ns.Debug(ns.L["Boss"], ("%s [%d]"):format(boss.name or "?", boss.creatureID), ns.ChatColors.creature)
    end
end)

ns.On("NAME_PLATE_UNIT_ADDED", Bestiary, function(_, unit)
    if Bestiary.TrackNameplates() then
        Bestiary.Record(unit)
    end
end)
