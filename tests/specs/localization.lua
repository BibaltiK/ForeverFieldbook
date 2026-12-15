local helpers = ...

local function build(locale)
    local ns = helpers.newNamespace()
    helpers.setLocale(locale)
    helpers.loadFile("Locales/enUS.lua", ns)
    helpers.loadFile("Locales/deDE.lua", ns)
    helpers.loadFile("Core/Localization.lua", ns)
    return ns
end

helpers.test("German clients use the German table", function()
    local ns = build("deDE")
    helpers.assertEqual(ns.locale, "deDE")
    helpers.assertEqual(ns.L["Notes"], "Notizen")
    helpers.assertEqual(ns.L["Bestiary"], "Bestiarium")
end)

helpers.test("Missing keys fall back to the English key", function()
    local ns = build("deDE")
    helpers.assertEqual(ns.L["Some future string"], "Some future string")
end)

helpers.test("English regional clients share the English locale key", function()
    local ns = build("enGB")
    helpers.assertEqual(ns.locale, "enUS")
    helpers.assertEqual(ns.L["Notes"], "Notes")
end)

helpers.test("Unknown locales fall back to English", function()
    local ns = build("ptBR")
    helpers.assertEqual(ns.locale, "enUS")
    helpers.assertEqual(ns.L["Notes"], "Notes")
end)

helpers.test("English is the canonical key set", function()
    local ns = build("enUS")
    helpers.assertEqual(ns.L["Untitled"], "Untitled")
end)

helpers.test("German clients recognize only German client texts", function()
    local ns = build("deDE")
    helpers.assertEqual(ns.Patterns.flee[1], "versucht zu fluchten")
    helpers.assertEqual(#ns.Patterns.flee, 1, "no English emote")
    helpers.assertEqual(ns.Patterns.address[1] ~= "you", true, "no English address")

    ns.ApplyLanguage("enUS")
    helpers.assertEqual(#ns.Patterns.flee, 1, "the addon language does not change the client texts")
end)

helpers.test("Other clients recognize English client texts", function()
    local ns = build("frFR")
    helpers.assertEqual(#ns.Patterns.flee, 1)
    helpers.assertEqual(ns.Patterns.address[1], "you")
end)

helpers.test("The chosen language replaces the client language", function()
    local ns = build("deDE")
    local L = ns.L
    ns.ApplyLanguage("enUS")
    helpers.assertEqual(L["Notes"], "Notes", "same table shows English")
    helpers.assertEqual(ns.locale, "enUS")

    ns.ApplyLanguage("auto")
    helpers.assertEqual(L["Notes"], "Notizen", "auto follows the client")
    ns.ApplyLanguage("xxXX")
    helpers.assertEqual(L["Notes"], "Notes", "unknown languages fall back to English")
end)

helpers.test("English clients can choose German", function()
    local ns = build("enUS")
    ns.ApplyLanguage("deDE")
    helpers.assertEqual(ns.L["Notes"], "Notizen")
    helpers.assertEqual(ns.Patterns.flee[1], "run away in fear", "client texts stay English")
    helpers.assertEqual(ns.languageNames.deDE, "Deutsch")
end)
