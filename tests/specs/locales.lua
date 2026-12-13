local helpers = ...

local ns = helpers.newNamespace()
helpers.loadFile("Locales/enUS.lua", ns)
helpers.loadFile("Locales/deDE.lua", ns)

local en = ns.Locales.enUS
local de = ns.Locales.deDE

local function sortedKeys(table_)
    local keys = {}
    for key in pairs(table_) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

local function specifiers(text)
    local found = {}
    for spec in text:gmatch("%%[-%d%.]*[dsqfc]") do
        found[#found + 1] = spec
    end
    return table.concat(found, ",")
end

helpers.test("Both locale tables exist", function()
    helpers.assertTrue(type(en) == "table")
    helpers.assertTrue(type(de) == "table")
end)

helpers.test("German locale has no missing or extra keys", function()
    local enKeys = sortedKeys(en)
    local deKeys = sortedKeys(de)

    helpers.assertEqual(#deKeys, #enKeys, "key count")

    for index = 1, #enKeys do
        local key = enKeys[index]
        helpers.assertTrue(de[key] ~= nil, "missing deDE key: " .. key)
    end
end)

helpers.test("Translations keep format specifiers in sync", function()
    for key, translation in pairs(de) do
        helpers.assertTrue(type(translation) == "string", "translation is not a string: " .. key)
        helpers.assertTrue(translation ~= "", "empty translation: " .. key)
        helpers.assertEqual(specifiers(translation), specifiers(key), "specifier mismatch: " .. key)
    end
end)

helpers.test("Format strings can be formatted with their placeholders", function()
    for key in pairs(en) do
        local _, count = key:gsub("%%[-%d%.]*[dsqfc]", "X")

        if count > 0 then
            local args = {}
            for index = 1, count do
                args[index] = "1"
            end

            local ok = pcall(string.format, key, unpack(args))
            helpers.assertTrue(ok, "format failure for key: " .. key)
        end
    end
end)
