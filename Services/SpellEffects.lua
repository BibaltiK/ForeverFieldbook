local _, ns = ...

-- Names what a spell does, such as a stun or a heal over time. The client does
-- not tell addons the mechanic of a spell, so it is read from the spell text.
-- Texts are in the client language; the patterns come from the locale files.
local SpellEffects = ns.Services.SpellEffects
local Compat = ns.Compat

-- Effects by group, in display order. The ids of the dispel types match the
-- lowercase dispel names of auras; they never come from the spell text.
SpellEffects.groups = {
    {
        title = "Control",
        effects = {
            { id = "stun", label = "Stun" },
            { id = "root", label = "Root" },
            { id = "slow", label = "Slow" },
            { id = "daze", label = "Daze" },
            { id = "fear", label = "Fear" },
            { id = "horror", label = "Horror" },
            { id = "disorient", label = "Disorient" },
            { id = "incapacitate", label = "Incapacitate" },
            { id = "polymorph", label = "Polymorph" },
            { id = "charm", label = "Charm" },
            { id = "banish", label = "Banish" },
            { id = "knockback", label = "Knockback" },
            { id = "disarm", label = "Disarm" },
            { id = "silence", label = "Silence" },
            -- Crowd control whose kind the client did not tell.
            { id = "control", label = "Crowd control" },
        },
    },
    {
        title = "Combat",
        effects = {
            { id = "interrupt", label = "Interrupt" },
            { id = "lockout", label = "School lockout" },
            { id = "dot", label = "Damage over time" },
            { id = "heal", label = "Heal" },
            { id = "hot", label = "Heal over time" },
            { id = "absorb", label = "Absorb" },
            { id = "reduction", label = "Damage reduction" },
            { id = "vulnerability", label = "Damage vulnerability" },
            { id = "enrage", label = "Enrage" },
            { id = "immunity", label = "Immunity" },
        },
    },
    {
        title = "Dispel type",
        effects = {
            { id = "magic", label = "Magic" },
            { id = "curse", label = "Curse" },
            { id = "disease", label = "Disease" },
            { id = "poison", label = "Poison" },
        },
    },
}

local DISPEL_TYPES = { magic = true, curse = true, disease = true, poison = true }

-- The control effects of a known kind.
local KNOWN_CONTROLS = {}
for _, effect in ipairs(SpellEffects.groups[1].effects) do
    if effect.id ~= "control" then
        KNOWN_CONTROLS[effect.id] = true
    end
end

local function hasKnownControl(effects)
    for id in pairs(KNOWN_CONTROLS) do
        if effects[id] then
            return true
        end
    end

    return false
end

-- Patterns of the effects by id, from the locale files. Matched against the
-- normalized text: lowercase and without umlauts.
local PATTERNS = ns.Patterns.effects

local function matches(text, patterns)
    for index = 1, #patterns do
        if text:find(patterns[index]) then
            return true
        end
    end

    return false
end

-- The effects a spell text describes, as a set of effect ids.
function SpellEffects.FromText(description)
    local effects = {}
    local text = ns.Util.Normalize(description)
    for id, patterns in pairs(PATTERNS) do
        effects[id] = matches(text, patterns) or nil
    end
    if effects.hot then
        effects.heal = nil
    end

    return effects
end

local textEffects = {}
local requested = {}
local NONE = {}

local function effectsOf(spellID)
    local effects = textEffects[spellID]
    if effects then
        return effects
    end

    local description = Compat.SpellDescription(spellID)
    if description then
        effects = SpellEffects.FromText(description)
        textEffects[spellID] = effects
        return effects
    end

    -- The text arrives later. A spell without a text is only asked for once.
    if not requested[spellID] then
        requested[spellID] = "pending"
        Compat.RequestSpell(spellID)
    end

    return NONE
end

-- Adds the effects of a recorded ability to the set `out` and returns it. Crowd
-- control of an unknown kind only stays while the set names no known kind.
function SpellEffects.Collect(out, spellID, ability)
    for id in pairs(effectsOf(spellID)) do
        out[id] = true
    end
    if ability.dispel then
        out[ability.dispel] = true
    end
    if ability.control then
        out[ability.control] = true
    end

    if hasKnownControl(out) then
        out.control = nil
    elseif Compat.IsSpellCrowdControl(spellID) then
        out.control = true
    end

    return out
end

-- The types of a loss of control by the effect they stand for.
local CONTROL_TYPES = {
    STUN = "stun",
    STUN_MECHANIC = "stun",
    ROOT = "root",
    FREEZE = "root",
    SNARE = "slow",
    DAZE = "daze",
    FEAR = "fear",
    FEAR_MECHANIC = "fear",
    TURN_UNDEAD = "fear",
    HORROR = "horror",
    DISORIENT = "disorient",
    CONFUSE = "disorient",
    INCAPACITATE = "incapacitate",
    SLEEP = "incapacitate",
    SAP = "incapacitate",
    POLYMORPH = "polymorph",
    CHARM = "charm",
    POSSESS = "charm",
    BANISH = "banish",
    CYCLONE = "banish",
    DISARM = "disarm",
    SILENCE = "silence",
    PACIFYSILENCE = "silence",
    INTERRUPT = "interrupt",
    SCHOOL_INTERRUPT = "lockout",
}

-- The effect id of a loss of control, or nil for unknown types.
function SpellEffects.ControlEffect(controlType)
    return controlType and CONTROL_TYPES[controlType]
end

-- The id of the dispel type of an aura, or nil for auras nobody can dispel.
function SpellEffects.DispelType(dispelName)
    local id = dispelName and dispelName:lower()
    return DISPEL_TYPES[id] and id or nil
end

-- The localized names of the effects of a group that are in the set, or nil.
---@param effects table<string, boolean?>
function SpellEffects.GroupText(group, effects)
    local text
    for _, effect in ipairs(group.effects) do
        if effects[effect.id] then
            local label = ns.L[effect.label]
            text = text and (text .. ", " .. label) or label
        end
    end

    return text
end

ns.On("SPELL_DATA_LOAD_RESULT", SpellEffects, function(_, spellID)
    if Compat.IsSecret(spellID) or requested[spellID] ~= "pending" then
        return
    end

    requested[spellID] = "done"
    ns.Debounce("spell-texts", 0.5, ns.DataChanged)
end)
