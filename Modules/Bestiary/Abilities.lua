local _, ns = ...

local L = ns.L
local SpellEffects = ns.Services.SpellEffects
local LinkRows = ns.Widgets.LinkRows

-- Texts and rows for the abilities of a creature, shared by the detail view and
-- the target window.
local BestiaryAbilities = {}
ns.Modules.BestiaryAbilities = BestiaryAbilities

---@type { id: string, label: string }[]
local KINDS = {
    { id = "cast", label = "Cast" },
    { id = "damage", label = "Damage" },
    { id = "heal", label = "Heal" },
    { id = "debuff", label = "Debuff" },
    { id = "buff", label = "Buff" },
}

local CASTS = {
    { id = "cast", label = "Casts with a cast time", icon = "Interface\\Icons\\Spell_Nature_WispSplode" },
    { id = "channel", label = "Channeled casts", icon = "Interface\\Icons\\Spell_Nature_WispSplode" },
    { id = "instant", label = "Instant abilities", icon = "Interface\\Icons\\Ability_Warrior_Charge" },
}

---@param ability table<string, any>
local function kindText(ability)
    local text
    for _, kind in ipairs(KINDS) do
        if ability[kind.id] then
            text = text and (text .. ", " .. L[kind.label]) or L[kind.label]
        end
    end

    return text
end

---@param ability table<string, any>
-- What an ability does as the id of its kind; "cast" only without any other.
local function mainKind(ability)
    local main
    for _, kind in ipairs(KINDS) do
        if ability[kind.id] then
            main = kind.id
        end
    end

    return main
end

local function effectText(effects)
    local text
    for _, group in ipairs(SpellEffects.groups) do
        local names = SpellEffects.GroupText(group, effects)
        if names then
            text = text and (text .. ", " .. names) or names
        end
    end

    return text
end

-- { title, effects } for every group of effects the creature can cause.
function BestiaryAbilities.Facts(entry)
    local effects = { control = entry.controls }
    for spellID, ability in pairs(entry.abilities or {}) do
        SpellEffects.Collect(effects, spellID, ability)
    end

    local facts = {}
    for _, group in ipairs(SpellEffects.groups) do
        local names = SpellEffects.GroupText(group, effects)
        if names then
            facts[#facts + 1] = { L[group.title], names }
        end
    end

    return facts
end

-- Fleeing and crowd control of a secret spell first, then one row per known spell, those with a special effect before
-- the others.
function BestiaryAbilities.AbilityRows(entry)
    local rows = {}
    for spellID, ability in pairs(entry.abilities or {}) do
        local row = LinkRows.Spell(spellID)
        row.kinds = kindText(ability)
        row.kind = mainKind(ability)
        row.effects = effectText(SpellEffects.Collect({}, spellID, ability))
        row.value = row.effects or row.kinds
        rows[#rows + 1] = row
    end

    table.sort(rows, function(left, right)
        if (left.effects ~= nil) ~= (right.effects ~= nil) then
            return left.effects ~= nil
        elseif left.text ~= right.text then
            return left.text < right.text
        end

        return left.key < right.key
    end)

    if entry.controls then
        table.insert(rows, 1, {
            key = "controls",
            text = L["Uses crowd control"],
            icon = "Interface\\Icons\\Spell_Frost_Stun",
            value = L["spell hidden by the client"],
        })
    end
    if entry.flees then
        table.insert(rows, 1, {
            key = "flees",
            text = L["Flees at low health"],
            icon = "Interface\\Icons\\Ability_Rogue_Sprint",
        })
    end

    return rows
end

-- The counted casts, which include those whose spell the client kept secret.
function BestiaryAbilities.CastRows(entry)
    local rows = {}
    for _, cast in ipairs(CASTS) do
        local count = entry.casts and entry.casts[cast.id]
        if count then
            rows[#rows + 1] = {
                key = "casts:" .. cast.id,
                text = L[cast.label],
                icon = cast.icon,
                value = L["%d times"]:format(count),
            }
        end
    end

    return rows
end
