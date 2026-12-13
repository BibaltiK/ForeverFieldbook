local _, ns = ...

local function copy(into, from)
    if not from then
        return into
    end

    for key, value in pairs(from) do
        into[key] = value
    end

    return into
end

local fallback = ns.Locales.enUS or {}
local requestedLocale = GetLocale()
local active = ns.Locales[requestedLocale]

-- English clients and unsupported locales fall back to the English source table.
-- All English variants share the same strings, so they share the same locale key.
if active == nil then
    active = fallback
    requestedLocale = "enUS"
end

local L = copy({}, fallback)
if active ~= fallback then
    copy(L, active)
end

-- Keys are English source strings, so a missing translation shows readable text.
setmetatable(L, {
    __index = function(_, key)
        return key
    end,
})

ns.locale = requestedLocale
ns.L = L
