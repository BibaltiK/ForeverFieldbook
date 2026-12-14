local _, ns = ...

-- Names what a spell does, such as a stun or a heal over time. The client does
-- not tell addons the mechanic of a spell, so it is read from the spell text.
-- Texts are in the client language; English and German are understood.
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

-- Matched against the normalized text: lowercase and without umlauts.
local PATTERNS = {
    stun = { "stun%f[%A]", "stuns", "stunned", "stunning", "betaub" },
    root = {
        "immobili[sz]",
        "%f[%a]root",
        "in place",
        "bewegungsunfahig",
        "wurzel",
        "fesselt",
    },
    slow = {
        "slows",
        "slowed",
        "slowing",
        "reduc%a* [^%.]*movement",
        "movement speed [^%.]*reduced",
        "verlangsam",
        "verring%a* [^%.]*bewegung",
        "bewegung%a* [^%.]*verring",
    },
    daze = { "%f[%a]daze", "benommen" },
    fear = { "fear%f[%A]", "fears", "feared", "flee", "furcht%f[%A]", "angst", "%f[%a]flieh", "%f[%a]flucht" },
    horror = { "horrif", "horror", "entsetz" },
    disorient = { "disorient", "confuse", "desorient", "orientierungslos", "verwirr" },
    incapacitate = { "incapacitat", "%f[%a]sleep", "asleep", "handlungsunfahig", "schlaf", "ausser gefecht" },
    polymorph = { "polymorph", "transform", "verwandel" },
    charm = { "charms", "charmed", "mind control", "possess", "bezauber", "gedankenkontrolle" },
    banish = { "banish", "verbann" },
    knockback = {
        "knock%a* [^%.]*back",
        "knockback",
        "knocks? [^%.]*away",
        "pulls? [^%.]*toward",
        "stosst [^%.]*zuruck",
        "zuruckgestoss",
        "zuruckgeschleudert",
        "zieht [^%.]*heran",
    },
    disarm = { "disarm", "entwaffn" },
    silence = { "silenc", "%f[%a]stille%f[%A]", "schweigen" },
    interrupt = { "interrupt", "unterbricht", "unterbrochen" },
    lockout = { "prevent%a* [^%.]*school", "zauber[^%.]*schule" },
    dot = {
        "damage every",
        "damage each",
        "damage over",
        "every [%d%.]+ sec%a*%.? [^%.]*damage",
        "bleed",
        "schaden uber",
        "schaden [^%.]*alle %d",
        "alle [%d,]+ sek%a*%.? [^%.]*schaden",
        "blutung",
    },
    heal = { "%f[%a]heals?%f[%A]", "restores [^%.]*health", "%f[%a]heilt%f[%A]", "stellt [^%.]*gesundheit" },
    hot = {
        "heal%a* [^%.]*over %d",
        "heal%a* [^%.]*every",
        "health every",
        "health over",
        "regenerates [^%.]*health",
        "%f[%a]heilt [^%.]*uber %d",
        "%f[%a]heilt [^%.]*alle %d",
        "gesundheit [^%.]*alle %d",
        "gesundheit uber %d",
    },
    absorb = { "absorb" },
    reduction = {
        "reduc%a* [^%.]*damage taken",
        "damage taken [^%.]*reduced",
        "takes? [^%.]*less damage",
        "verring%a* [^%.]*erlitten",
        "erlitten%a* [^%.]*schaden [^%.]*verring",
        "erleidet [^%.]*weniger schaden",
    },
    vulnerability = {
        "increas%a* [^%.]*damage taken",
        "damage taken [^%.]*increased",
        "takes? [^%.]*more damage",
        "reduc%a* [^%.]*armor",
        "armor [^%.]*reduced",
        "erhoh%a* [^%.]*erlitten",
        "erlitten%a* [^%.]*schaden [^%.]*erhoh",
        "erleidet [^%.]*mehr schaden",
        "verring%a* [^%.]*rustung",
        "rustung [^%.]*verring",
    },
    enrage = { "enrage", "frenz", "wutend", "wutanfall", "raserei" },
    immunity = { "immun", "invulnerab", "unverwundbar" },
}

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

-- Adds the effects of a recorded ability to the set `out` and returns it.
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
