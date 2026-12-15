local _, ns = ...

-- Appends the patterns of `from` to `into`: lists are joined, tables of lists are
-- merged by their keys.
local function addPatterns(into, from)
    for key, value in pairs(from) do
        if type(value[1]) == "string" then
            local list = into[key] or {}
            for index = 1, #value do
                list[#list + 1] = value[index]
            end
            into[key] = list
        else
            into[key] = addPatterns(into[key] or {}, value)
        end
    end

    return into
end

local clientLocale = GetLocale()

-- The languages the options offer, by the name each has in itself. "auto" follows
-- the client. English needs no table: its keys are the English source strings.
ns.languages = { "auto", "enUS", "deDE" }
ns.languageNames = { enUS = "English", deDE = "Deutsch" }

-- The locale whose texts `language` shows: a supported locale, or English.
local function resolve(language)
    local locale = (language == nil or language == "auto") and clientLocale or language
    if locale ~= "enUS" and ns.Locales[locale] == nil then
        locale = "enUS"
    end
    return locale
end

-- A missing entry shows the key itself, so untranslated texts appear in English.
ns.L = setmetatable({}, {
    __index = function(_, key)
        return key
    end,
})

-- Fills ns.L in place with the texts of `language`, so the files that keep a
-- reference to it show them. Texts already on screen change after a reload.
function ns.ApplyLanguage(language)
    local locale = resolve(language)
    wipe(ns.L)
    for key, text in pairs(ns.Locales[locale] or {}) do
        ns.L[key] = text
    end
    ns.locale = locale
end

-- The client language until the saved choice is read (see Core/Database.lua).
ns.ApplyLanguage("auto")

-- Texts of the client are recognized only in the client language, whatever language
-- the addon shows: a German client never sends English emotes or spell texts.
-- Clients without patterns of their own (enGB, frFR, ...) use the English ones.
addPatterns(ns.Patterns, ns.LocalePatterns[clientLocale] or ns.LocalePatterns.enUS)
