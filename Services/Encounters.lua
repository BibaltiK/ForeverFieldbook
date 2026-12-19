local _, ns = ...

-- Other players the character interacted with, keyed by GUID. Seeing a player is
-- no encounter. Only the number of interactions is kept, never the text of a
-- whisper or emote.
local Encounters = ns.Services.Encounters
local Compat = ns.Compat
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local Search = ns.Services.Search

local GROUP_DELAY = 1
-- Shorter auras are heals over time; auras without a duration are passive.
local MIN_BUFF_DURATION = 60
local BUFF_COOLDOWN = 600

-- Interactions as shown and filtered; `counts` are the stored counters.
Encounters.kinds = {
    { id = "group", label = "Groups", counts = { "group" } },
    { id = "trade", label = "Trades", counts = { "trade" } },
    { id = "whisper", label = "Whispers", counts = { "whisperIn", "whisperOut" } },
    { id = "duel", label = "Duels", counts = { "duel" } },
    { id = "emote", label = "Emotes", counts = { "emote" } },
    { id = "buff", label = "Buffs", counts = { "buffOut", "buffIn" } },
}

local kindByCount = {}
local kindByID = {}
for _, kind in ipairs(Encounters.kinds) do
    kindByID[kind.id] = kind
    for _, count in ipairs(kind.counts) do
        kindByCount[count] = kind
    end
end

-- Both players stand close to each other, so the own position is the place.
local NEARBY = { trade = true, duel = true, emote = true, buffOut = true, buffIn = true }
local SPELL_FIELDS = { buffOut = "buffsOut", buffIn = "buffsIn" }

local function store()
    return ns.charDB and ns.charDB.encounters
end

function Encounters.Get(guid)
    local entries = store()
    return entries and entries[guid] or nil
end

-- Number of interactions of one kind, or of all kinds without `kindID`.
function Encounters.Count(entry, kindID)
    local total = 0
    if not kindID then
        for _, count in pairs(entry.counts) do
            total = total + count
        end
        return total
    end

    for _, count in ipairs(kindByID[kindID].counts) do
        total = total + (entry.counts[count] or 0)
    end
    return total
end

-- The kind of the last encounter as a title.
function Encounters.LastKind(entry)
    return ns.L[kindByCount[entry.lastKind].label]
end

-- One line such as "Groups: 2, Trades: 1".
function Encounters.Summary(entry)
    local parts = {}
    for _, kind in ipairs(Encounters.kinds) do
        local count = Encounters.Count(entry, kind.id)
        if count > 0 then
            parts[#parts + 1] = ns.L[kind.label] .. ": " .. count
        end
    end

    return table.concat(parts, ", ")
end

function Encounters.ClassName(entry)
    return entry.class and (LOCALIZED_CLASS_NAMES_MALE[entry.class] or entry.class) or nil
end

function Encounters.ClassColor(entry)
    local color = entry.class and C_ClassColor.GetClassColor(entry.class)
    return color and { color.r, color.g, color.b } or nil
end

function Encounters.Matches(entry, needle)
    return Search.Matches(entry.name, needle) or Search.Matches(entry.guild, needle)
end

local function describe(entry, player)
    -- Only units report the full name in a known format.
    if player.fromUnit or not entry.name then
        entry.name = player.name
    end
    entry.class = player.class or entry.class
    entry.race = player.race or entry.race
    entry.level = player.level or entry.level
    entry.guild = player.guild or entry.guild
end

-- `count` is a counter name of `kinds`, `player` comes from Compat.PlayerUnit or
-- Compat.PlayerByGUID. Buffs also pass their spell.
function Encounters.Record(count, player, spellID)
    if not ns.IsRecording("encounters") then
        return
    end

    local now = time()
    local spot = NEARBY[count] and Locations.Here()
    local spellField = SPELL_FIELDS[count]

    for _, scope in ipairs(ns.recordScopes) do
        local entries = scope.bundle.encounters
        local entry = entries[player.guid]
        if not entry then
            entry = { firstSeen = now, counts = {} }
            entries[player.guid] = entry
        end

        describe(entry, player)
        entry.lastSeen = now
        entry.lastKind = count
        entry.counts[count] = (entry.counts[count] or 0) + 1
        if spellField and spellID then
            entry[spellField] = LootCodec.Add(entry[spellField], spellID, 1)
        end
        if spot then
            Locations.Add(entry, spot, false)
        end

        if scope.character then
            ns.Debug(ns.L["Encounters"], ("%s (%s)"):format(entry.name, count), ns.ChatColors.creature)
        end
    end

    ns.DataChanged()
end

function Encounters.Forget(guid)
    local entries = store()
    if not entries or not entries[guid] then
        return false
    end

    entries[guid] = nil
    ns.DataChanged()
    return true
end

local function lastSeenAt(entry)
    return entry.lastSeen
end

function Encounters.Newest(limit)
    return ns.Util.CollectTop({}, store(), limit, lastSeenAt)
end

-- Events, units and chat may join first name and surname differently.
local function nameKey(name)
    return (name:gsub("[%s%-]+", " "):lower())
end

-- Layer addons (ForeverLayerSwapCombined, AutoLayer, ...) accept and send invites
-- on their own. Only their group calls have such an addon on the call stack.
local LAYER_ADDON = "AddOns[/\\][^/\\]*Layer"

local function calledByLayerAddon()
    local stack = debugstack()
    return not Compat.IsSecret(stack) and stack:find(LAYER_ADDON) ~= nil
end

-- Names invited by a layer addon. They do not count, even in a chosen group.
local layerGuests = {}

-- Only groups the player joined or formed on purpose count. This is decided
-- before the group exists, so own invites never turn the group of a layer addon
-- into a counted one. The flag is saved for a reload inside the group.
local function setGroupChosen(chosen)
    if not ns.characterDB or IsInGroup() then
        return
    end

    local meta = ns.characterDB.meta
    -- The scan after leaving the last group may still be waiting.
    wipe(meta.group)
    meta.groupChosen = chosen
end

local function onJoin()
    if not IsInGroup() then
        wipe(layerGuests)
    end
    setGroupChosen(not calledByLayerAddon())
end

local function onInvite(name)
    local key = type(name) == "string" and not Compat.IsSecret(name) and nameKey(name) or nil
    local byLayerAddon = calledByLayerAddon()
    if key then
        layerGuests[key] = byLayerAddon or nil
    end
    setGroupChosen(not byLayerAddon)
end

local function hookGroupCall(owner, name, fn)
    if owner and owner[name] then
        hooksecurefunc(owner, name, fn)
    end
end

hookGroupCall(_G, "AcceptGroup", onJoin)
hookGroupCall(C_PartyInfo, "RequestInviteFromUnit", onJoin)
hookGroupCall(C_PartyInfo, "InviteUnit", onInvite)
hookGroupCall(C_PartyInfo, "ConfirmInviteUnit", onInvite)
hookGroupCall(C_BattleNet, "InviteFriend", onInvite)
hookGroupCall(_G, "BNRequestInviteFriend", onJoin)
hookGroupCall(_G, "RespondToInviteConfirmation", function(_, accepted)
    if accepted then
        onInvite()
    end
end)

-- Members met while encounters were not recorded wait for the recording.
local skippedMembers = false

-- Every member counts once until the player leaves the group. The GUIDs are
-- saved, so a reload or login inside a group does not count them again.
-- Without recording nobody is marked, so the members count once it resumes.
local function scanGroup()
    if not ns.characterDB or Compat.InPvPInstance() then
        return
    end

    local meta = ns.characterDB.meta
    local counted = meta.group
    if not IsInGroup() then
        skippedMembers = false
        -- Without members the player may still wait for an invited one.
        if next(counted) then
            wipe(counted)
            wipe(layerGuests)
            meta.groupChosen = false
        end
        return
    end

    skippedMembers = not ns.IsRecording("encounters")
    if skippedMembers then
        return
    end

    local prefix, size = "party", 4
    if IsInRaid() then
        prefix, size = "raid", 40
    end

    for index = 1, size do
        local player = Compat.PlayerUnit(prefix .. index)
        if player and not counted[player.guid] then
            counted[player.guid] = true
            if meta.groupChosen and not layerGuests[nameKey(player.name)] then
                Encounters.Record("group", player)
            end
        end
    end
end

local function queueGroupScan()
    ns.Debounce("encounter-group", GROUP_DELAY, scanGroup)
end

ns.On("GROUP_ROSTER_UPDATE", Encounters, queueGroupScan)
-- Turning the recording on again counts the members of the current group.
ns.OnDataChanged(Encounters, function()
    if skippedMembers and ns.IsRecording("encounters") then
        queueGroupScan()
    end
end)
ns.On("PLAYER_ENTERING_WORLD", Encounters, queueGroupScan)
-- Names of new members can arrive after the roster.
ns.On("UNIT_NAME_UPDATE", Encounters, function()
    if IsInGroup() then
        queueGroupScan()
    end
end)

ns.On("TRADE_SHOW", Encounters, function()
    local player = Compat.PlayerUnit("NPC")
    if player then
        Encounters.Record("trade", player)
    end
end)

local function recordWhisper(count, name, guid)
    local player = Compat.PlayerByGUID(guid, name)
    if player then
        Encounters.Record(count, player)
    end
end

ns.On("CHAT_MSG_WHISPER", Encounters, function(_, _, name, _, _, _, _, _, _, _, _, _, guid)
    recordWhisper("whisperIn", name, guid)
end)

ns.On("CHAT_MSG_WHISPER_INFORM", Encounters, function(_, _, name, _, _, _, _, _, _, _, _, _, guid)
    recordWhisper("whisperOut", name, guid)
end)

-- Words that address the reader in emote texts, from the locale files.
local ADDRESS_WORDS = ns.Patterns.address

local function addressesPlayer(text)
    if Compat.IsSecret(text) then
        return false
    end

    text = text:lower()
    for index = 1, #ADDRESS_WORDS do
        if text:find("%f[%a]" .. ADDRESS_WORDS[index] .. "%f[%A]") then
            return true
        end
    end

    return false
end

-- Emotes do not name their target. It is the current target of the sender, or
-- follows from the text when the client has no unit for the sender.
ns.On("CHAT_MSG_TEXT_EMOTE", Encounters, function(_, text, name, _, _, _, _, _, _, _, _, _, guid)
    if guid == nil or Compat.IsSecret(guid) then
        return
    end

    local playerGUID = UnitGUID("player")
    if guid == playerGUID then
        local target = Compat.PlayerUnit("target")
        if target then
            Encounters.Record("emote", target)
        end
        return
    end

    local unit = Compat.UnitToken(guid)
    local targetGUID = unit and Compat.UnitIdentity(unit .. "target")
    local isTarget = targetGUID == playerGUID
    if not targetGUID then
        isTarget = addressesPlayer(text)
    end

    local player = isTarget and (unit and Compat.PlayerUnit(unit) or Compat.PlayerByGUID(guid, name))
    if player then
        Encounters.Record("emote", player)
    end
end)

-- Duel requests only name the opponent, so the name is looked up among the
-- visible units and known players, or kept until a unit with it appears.
local pendingDuel

local function matchUnit(unit, key)
    local player = Compat.PlayerUnit(unit)
    return player and nameKey(player.name) == key and player or nil
end

local function matchUnits(prefix, size, key)
    for index = 1, size do
        local player = matchUnit(prefix .. index, key)
        if player then
            return player
        end
    end

    return nil
end

local function findByName(key)
    local player = matchUnit("target", key)
        or matchUnit("mouseover", key)
        or matchUnits("party", 4, key)
        or matchUnits("nameplate", 40, key)
    if player then
        return player
    end

    for guid, entry in pairs(ns.charDB.encounters) do
        if nameKey(entry.name) == key then
            return { guid = guid, name = entry.name }
        end
    end

    return nil
end

local function recordDuel(name)
    if type(name) ~= "string" or Compat.IsSecret(name) or name == "" or not ns.IsRecording("encounters") then
        return
    end

    local key = nameKey(name)
    local player = findByName(key)
    if player then
        Encounters.Record("duel", player)
    else
        pendingDuel = key
    end
end

local function resolveDuel(unit)
    local player = pendingDuel and matchUnit(unit, pendingDuel)
    if player then
        pendingDuel = nil
        Encounters.Record("duel", player)
    end
end

ns.On("DUEL_REQUESTED", Encounters, function(_, name)
    recordDuel(name)
end)

ns.On("PLAYER_TARGET_CHANGED", Encounters, function()
    resolveDuel("target")
end)

ns.On("UPDATE_MOUSEOVER_UNIT", Encounters, function()
    resolveDuel("mouseover")
end)

if type(StartDuel) == "function" then
    -- The unit menu passes a unit, the slash command a name or nothing.
    hooksecurefunc("StartDuel", function(unit)
        if unit == nil or Compat.IsSecret(unit) or unit == "" then
            unit = "target"
        end

        local player = Compat.PlayerUnit(unit)
        if player then
            Encounters.Record("duel", player)
        else
            recordDuel(unit)
        end
    end)
end

-- Last time a spell was counted per direction, player and spell. A unit can
-- report the same aura under several tokens.
local countedBuffs = {}

local function recordBuff(count, player, spellID)
    if not player then
        return
    end

    local key = count .. player.guid .. ":" .. spellID
    local now = time()
    if countedBuffs[key] and now - countedBuffs[key] < BUFF_COOLDOWN then
        return
    end

    countedBuffs[key] = now
    Encounters.Record(count, player, spellID)
end

-- Players passing by often have no unit token, so the caster is then known only
-- by the GUID of the aura.
local function buffGiver(aura, source)
    if source == "player" then
        return nil
    end

    return source and Compat.PlayerUnit(source) or Compat.PlayerByGUID(Compat.AuraCaster("player", aura))
end

-- Fires very often, so it leaves early and creates nothing until a buff counts.
ns.On("UNIT_AURA", Encounters, function(_, unit, updateInfo)
    if not ns.IsRecording("encounters") then
        return
    end

    local auras = Compat.AddedAuras(updateInfo)
    if not auras or Compat.IsSecret(unit) then
        return
    end

    for index = 1, #auras do
        local aura = auras[index]
        local spellID, duration, source = Compat.HelpfulAura(aura)
        if spellID and duration >= MIN_BUFF_DURATION then
            if unit == "player" then
                recordBuff("buffIn", buffGiver(aura, source), spellID)
            elseif source == "player" then
                recordBuff("buffOut", Compat.PlayerUnit(unit), spellID)
            end
        end
    end
end)
