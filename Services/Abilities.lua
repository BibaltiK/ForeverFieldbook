local _, ns = ...

-- Records what mobs do in a fight. The combat log is closed to addons and the
-- client hides most details while the fight lasts, so several sources are used:
--   * casts of the target: counted live, named only if the client allows it
--   * auras: read from the units as soon as the client allows it again
--   * the damage meter of the client: read after the fight, or once the client
--     shows it again, such as after leaving a dungeon
--   * the death recap: read after the player died
--   * loss of control of the player: the spell only if the client allows it,
--     otherwise just that the creature uses crowd control
--   * crowd control debuffs on the player, recognized while their spell is secret
--   * the emote of a creature that starts to flee
local Abilities = ns.Services.Abilities
local Bestiary = ns.Services.Bestiary
local SpellEffects = ns.Services.SpellEffects
local Compat = ns.Compat

-- Every melee creature has these: auto attack (under two ids), auto shot and the
-- daze that a hit from behind causes.
local COMMON_SPELLS = { [6603] = true, [88163] = true, [75] = true, [1604] = true }

local GROUP_UNITS = { "player", "party1", "party2", "party3", "party4" }

local function record(creatureID, spellID, kind, dispelName, control)
    if COMMON_SPELLS[spellID] or not Compat.SpellInfo(spellID) then
        return
    end

    Bestiary.AddAbility(creatureID, spellID, kind, SpellEffects.DispelType(dispelName), control)
end

-- The creature id of a GUID, or nil for players and their pets.
local function creatureOf(guid)
    return guid and guid:find("^Creature%-") and Compat.CreatureIDFromGUID(guid) or nil
end

local MAX_NAMEPLATES = 40

-- The creature id of a unit that the player can attack while it fights, or nil.
local function fightingCreature(unit)
    local guid = Compat.UnitIdentity(unit)
    if not guid or not Compat.IsAttackable(unit) or not Compat.InCombat(unit) then
        return nil
    end

    return creatureOf(guid)
end

-- The creature id of the only enemy that fights nearby. With several of them,
-- or with nameplates turned off, the source of an effect stays unknown.
local function onlyFighter()
    local found
    for index = 1, MAX_NAMEPLATES do
        local creatureID = fightingCreature("nameplate" .. index)
        if creatureID then
            if found then
                return nil
            end
            found = creatureID
        end
    end

    return found
end

-- The creature that caused an effect on the player: its caster, or else the only
-- enemy that fights.
local function controllerOf(casterGUID)
    if casterGUID then
        return creatureOf(casterGUID)
    end

    return onlyFighter()
end

-- Reported once per session in debug mode, as it would repeat for every aura.
local hiddenInstanceReported = false

-- A debuff on the player whose spell is secret still tells whether it is crowd
-- control.
local function recordHiddenControl(aura)
    local isControl = Compat.IsCrowdControlAura("player", aura)
    if isControl == nil then
        if not hiddenInstanceReported then
            hiddenInstanceReported = true
            ns.Debug(ns.L["Crowd control aura"], ns.L["instance id hidden by the client"])
        end
        return
    end
    if not isControl then
        return
    end

    local creatureID = controllerOf(Compat.AuraCaster("player", aura))
    ns.Debug(ns.L["Crowd control aura"], creatureID and tostring(creatureID) or "?")
    if creatureID then
        Bestiary.SetControls(creatureID)
    end
end

-- Debuffs count on players and buffs on creatures, both by their caster.
local function recordAura(unit, aura)
    local spellID, harmful, dispelName = Compat.AuraSpell(aura)
    if not spellID then
        if unit == "player" then
            recordHiddenControl(aura)
        end
        return
    elseif harmful ~= Compat.Boolean(UnitIsPlayer(unit)) then
        return
    end

    local creatureID = creatureOf(Compat.AuraCaster(unit, aura))
    if creatureID then
        record(creatureID, spellID, harmful and "debuff" or "buff", dispelName)
    end
end

local function scanAuras(unit, filter)
    local auras = Compat.UnitAuras(unit, filter)
    for index = 1, #auras do
        recordAura(unit, auras[index])
    end
end

-- Fires very often, so it leaves early and creates nothing until an aura counts.
ns.On("UNIT_AURA", Abilities, function(_, unit, updateInfo)
    if not ns.IsRecording("bestiary") then
        return
    end

    local auras = Compat.AddedAuras(updateInfo)
    if not auras or Compat.IsSecret(unit) then
        return
    end

    for index = 1, #auras do
        recordAura(unit, auras[index])
    end
end)

ns.On("PLAYER_TARGET_CHANGED", Abilities, function()
    scanAuras("target", "HELPFUL")
end)

-- The end of a fight makes the auras readable that are still active.
ns.On("ADDON_RESTRICTION_STATE_CHANGED", Abilities, function()
    for index = 1, #GROUP_UNITS do
        scanAuras(GROUP_UNITS[index], "HARMFUL")
    end
    scanAuras("target", "HELPFUL")
end)

-- A finished cast also reports its success, so only a success without a cast
-- before it is an instant ability.
local casting = false

local CAST_KINDS = {
    UNIT_SPELLCAST_START = "cast",
    UNIT_SPELLCAST_CHANNEL_START = "channel",
    UNIT_SPELLCAST_SUCCEEDED = "instant",
}

local function onCast(_, event, _, _, spellID)
    local kind = CAST_KINDS[event]
    if not kind then
        casting = false
        return
    elseif kind == "instant" and casting then
        casting = false
        return
    end

    casting = kind ~= "instant"
    local creatureID = fightingCreature("target")
    if not creatureID then
        return
    end

    local readable = not Compat.IsSecret(spellID)
    if readable and COMMON_SPELLS[spellID] then
        return
    end

    Bestiary.CountCast(creatureID, kind)
    if readable then
        record(creatureID, spellID, "cast")
    end
end

-- The unit in the payload can be secret, so only the target is listened to.
local castFrame = CreateFrame("Frame")
for event in pairs(CAST_KINDS) do
    castFrame:RegisterUnitEvent(event, "target")
end
castFrame:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "target")
castFrame:SetScript("OnEvent", onCast)

ns.On("PLAYER_TARGET_CHANGED", castFrame, function()
    casting = false
end)

-- Damage meter sessions with data not read yet, with the map of the fight (or
-- true without one). The meter hides its values in combat and on restricted maps
-- such as dungeons, so a session stays here until it could be read.
local pendingSessions = {}
-- The map of an update that came with a secret session id, or false. Then every
-- session the meter keeps is read the next time.
local unknownSessionMap = false

-- The creature ids of the enemies of a session by their name, as the meter names
-- attackers only. Names that several creatures share are false. Nil while the
-- client hides the session. Every enemy goes into the bestiary, as the client
-- can hide the units themselves in dungeons.
local function enemiesByName(sessionID, mapID)
    local sources = Compat.MeterSources(sessionID, "EnemyDamageTaken")
    if not sources then
        return nil
    end

    local enemies = {}
    for _, source in ipairs(sources) do
        local creatureID, name = Compat.MeterCreature(source)
        if creatureID then
            Bestiary.Learn(creatureID, name, mapID)
        end
        if name then
            local known = enemies[name]
            enemies[name] = (known == nil or known == creatureID) and creatureID or false
        end
    end

    return enemies
end

-- False if the client hid a part of the data.
local function readDamageTaken(sessionID, enemies)
    local victims = Compat.MeterSources(sessionID, "DamageTaken")
    if not victims then
        return false
    end

    local complete = true
    for _, victim in ipairs(victims) do
        local spells = Compat.MeterSpells(sessionID, "DamageTaken", victim)
        if not spells then
            complete = false
        else
            for _, spell in ipairs(spells) do
                local spellID, attacker = Compat.MeterSpell(spell)
                local creatureID = spellID and attacker and enemies[attacker]
                if creatureID then
                    record(creatureID, spellID, "damage")
                end
            end
        end
    end

    return complete
end

-- False if the client hid a part of the data.
local function readHealing(sessionID, enemies)
    local healers = Compat.MeterSources(sessionID, "HealingDone")
    if not healers then
        return false
    end

    local complete = true
    for _, source in ipairs(healers) do
        local creatureID, name = Compat.MeterCreature(source)
        if creatureID and name and enemies[name] == creatureID then
            local spells = Compat.MeterSpells(sessionID, "HealingDone", source)
            if not spells then
                complete = false
            else
                for _, spell in ipairs(spells) do
                    local spellID = Compat.MeterSpell(spell)
                    if spellID then
                        record(creatureID, spellID, "heal")
                    end
                end
            end
        end
    end

    return complete
end

-- True once the session is read completely.
local function readSession(sessionID, mapID)
    local enemies = enemiesByName(sessionID, mapID)
    if not enemies then
        return false
    elseif not next(enemies) then
        return true
    end

    local damageRead = readDamageTaken(sessionID, enemies)
    return readHealing(sessionID, enemies) and damageRead
end

local function readMeter()
    -- The values are secret during combat; the end of the fight tries again.
    if InCombatLockdown() then
        return
    end

    if unknownSessionMap then
        for _, sessionID in ipairs(Compat.MeterSessions()) do
            pendingSessions[sessionID] = pendingSessions[sessionID] or unknownSessionMap
        end
        unknownSessionMap = false
    end

    local hidden = 0
    for sessionID, mapID in pairs(pendingSessions) do
        if readSession(sessionID, mapID ~= true and mapID or nil) then
            pendingSessions[sessionID] = nil
        else
            hidden = hidden + 1
        end
    end
    if hidden > 0 then
        ns.Debug(ns.L["Damage meter"], ns.L["%d sessions hidden by the client, read later"]:format(hidden))
    end
end

local function scheduleMeter()
    if (next(pendingSessions) or unknownSessionMap) and not InCombatLockdown() then
        ns.Debounce("ability-meter", 1, readMeter)
    end
end

ns.On("DAMAGE_METER_COMBAT_SESSION_UPDATED", Abilities, function(_, _, sessionID)
    local mapID = Compat.CurrentMapID() or true
    if Compat.IsSecret(sessionID) then
        unknownSessionMap = mapID
    elseif sessionID then
        pendingSessions[sessionID] = mapID
    end
    scheduleMeter()
end)

ns.On("DAMAGE_METER_RESET", Abilities, function()
    wipe(pendingSessions)
    unknownSessionMap = false
end)

ns.On("PLAYER_REGEN_ENABLED", Abilities, scheduleMeter)

-- The end of any restriction, such as leaving a dungeon, may make hidden
-- sessions readable.
ns.On("ADDON_RESTRICTION_STATE_CHANGED", Abilities, function(_, _, state)
    if not Compat.IsSecret(state) and state == Enum.AddOnRestrictionState.Inactive then
        scheduleMeter()
    end
end)

ns.On("LOSS_OF_CONTROL_ADDED", Abilities, function(_, unit, index)
    if Compat.IsSecret(unit) or Compat.IsSecret(index) or unit ~= "player" then
        return
    end

    local spellID, controlType, data = Compat.LossOfControl(index)
    if not spellID then
        -- Spell and kind are secret, the event itself still counts.
        ns.Debug(ns.L["Loss of control"], ns.L["hidden by the client"])
        local creatureID = onlyFighter()
        if creatureID then
            Bestiary.SetControls(creatureID)
        end
        return
    end
    ns.Debug(ns.L["Loss of control"], ("%s (%s)"):format(Compat.SpellInfo(spellID) or spellID, controlType or "?"))

    local creatureID = controllerOf(Compat.AuraCaster("player", data))
    if creatureID then
        local effect = SpellEffects.ControlEffect(controlType)
        -- An interrupted spell leaves no debuff.
        record(creatureID, spellID, effect == "lockout" and "cast" or "debuff", nil, effect)
    end
end)

-- Parts of the flee emote, normalized, from the locale files.
local FLEE_TEXTS = ns.Patterns.flee

local function isFleeText(text)
    local normalized = ns.Util.Normalize(text)
    for index = 1, #FLEE_TEXTS do
        if normalized:find(FLEE_TEXTS[index], 1, true) then
            return true
        end
    end

    return false
end

-- The creature id of a unit with this name that fights, the target first.
local function fighterNamed(name)
    for index = 0, MAX_NAMEPLATES do
        local unit = index == 0 and "target" or "nameplate" .. index
        local _, unitName = Compat.UnitIdentity(unit)
        local creatureID = unitName == name and fightingCreature(unit)
        if creatureID then
            return creatureID
        end
    end

    return nil
end

ns.On("CHAT_MSG_MONSTER_EMOTE", Abilities, function(_, text, name, ...)
    if Compat.IsSecret(text) or Compat.IsSecret(name) or not isFleeText(text) then
        return
    end

    -- The 12th value of the payload; it can be missing for creatures.
    local guid = select(10, ...)
    local creatureID = not Compat.IsSecret(guid) and creatureOf(guid) or fighterNamed(name)
    if creatureID then
        Bestiary.SetFlees(creatureID)
    end
end)

local function readDeathRecap()
    for _, recapEvent in ipairs(Compat.DeathRecapEvents()) do
        local spellID, attacker = Compat.DeathRecapSpell(recapEvent)
        local creatureID = creatureOf(attacker)
        if creatureID then
            record(creatureID, spellID, "damage")
        end
    end
end

-- The client fills the recap shortly after the death.
ns.On("PLAYER_DEAD", Abilities, function()
    ns.Debounce("death-recap", 1.5, readDeathRecap)
end)
