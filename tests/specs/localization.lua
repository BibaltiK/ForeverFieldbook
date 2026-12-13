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
