local _, ns = ...

-- English needs no translation table: the keys of ns.L are the English strings.
-- This file only holds the patterns that recognize English texts of the client.
-- They are used by English clients and by clients without patterns of their own.
--
-- All patterns are matched against normalized text: lowercase, without accents
-- or umlauts (see Util.Normalize). Write them that way.
ns.LocalePatterns.enUS = {
    -- Monster emote of a creature that starts to flee. Plain text, no pattern.
    flee = { "run away in fear" },

    -- Whole words of a player emote that address you, e.g. "waves at you".
    address = { "you" },

    -- Lua patterns that find the effects of a spell in its description.
    effects = {
        stun = { "stun%f[%A]", "stuns", "stunned", "stunning" },
        root = { "immobili[sz]", "%f[%a]root", "in place" },
        slow = { "slows", "slowed", "slowing", "reduc%a* [^%.]*movement", "movement speed [^%.]*reduced" },
        daze = { "%f[%a]daze" },
        fear = { "fear%f[%A]", "fears", "feared", "flee" },
        horror = { "horrif", "horror" },
        disorient = { "disorient", "confuse" },
        incapacitate = { "incapacitat", "%f[%a]sleep", "asleep" },
        polymorph = { "polymorph", "transform" },
        charm = { "charms", "charmed", "mind control", "possess" },
        banish = { "banish" },
        knockback = { "knock%a* [^%.]*back", "knockback", "knocks? [^%.]*away", "pulls? [^%.]*toward" },
        disarm = { "disarm" },
        silence = { "silenc" },
        interrupt = { "interrupt" },
        lockout = { "prevent%a* [^%.]*school" },
        dot = {
            "damage every",
            "damage each",
            "damage over",
            "every [%d%.]+ sec%a*%.? [^%.]*damage",
            "bleed",
        },
        heal = { "%f[%a]heals?%f[%A]", "restores [^%.]*health" },
        hot = {
            "heal%a* [^%.]*over %d",
            "heal%a* [^%.]*every",
            "health every",
            "health over",
            "regenerates [^%.]*health",
        },
        absorb = { "absorb" },
        reduction = {
            "reduc%a* [^%.]*damage taken",
            "damage taken [^%.]*reduced",
            "takes? [^%.]*less damage",
        },
        vulnerability = {
            "increas%a* [^%.]*damage taken",
            "damage taken [^%.]*increased",
            "takes? [^%.]*more damage",
            "reduc%a* [^%.]*armor",
            "armor [^%.]*reduced",
        },
        enrage = { "enrage", "frenz" },
        immunity = { "immun", "invulnerab" },
    },
}
