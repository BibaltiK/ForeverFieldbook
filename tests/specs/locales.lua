local helpers = ...

local ns = helpers.newNamespace()
helpers.loadFile("Locales/enUS.lua", ns)
helpers.loadFile("Locales/deDE.lua", ns)

local de = ns.Locales.deDE
local patternsByLocale = ns.LocalePatterns

local SOURCE_FILES = {
    "Core",
    "Shared",
    "Services",
    "UI",
    "Modules",
    "Options",
}

local function specifiers(text)
    local found = {}
    for spec in text:gmatch("%%[-%d%.]*[dsqfc]") do
        found[#found + 1] = spec
    end
    return table.concat(found, ",")
end

-- Literal keys such as L["Notes"] or ns.L['Forget "%s"?'] in the addon sources.
local function literalKeys()
    local keys = {}
    for index = 1, #SOURCE_FILES do
        local listing = io.popen('find "' .. helpers.root .. "/" .. SOURCE_FILES[index] .. '" -name "*.lua"')
        for path in listing:lines() do
            local file = assert(io.open(path, "r"))
            local text = file:read("*a")
            file:close()

            for key in text:gmatch('%f[%w_%.]L%["(.-)"%]') do
                keys[key] = path
            end
            for key in text:gmatch("%f[%w_%.]L%['(.-)'%]") do
                keys[key] = path
            end
            for key in text:gmatch('ns%.L%["(.-)"%]') do
                keys[key] = path
            end
            for key in text:gmatch("ns%.L%['(.-)'%]") do
                keys[key] = path
            end
        end
        listing:close()
    end
    return keys
end

helpers.test("German locale table exists", function()
    helpers.assertTrue(type(de) == "table")
end)

helpers.test("German locale translates every literal key in the sources", function()
    for key, path in pairs(literalKeys()) do
        helpers.assertTrue(de[key] ~= nil, "missing deDE key: " .. key .. " (" .. path .. ")")
    end
end)

-- Help texts are keys in a table, so the literal key check above does not see them.
local function helpKeys()
    local helpNs = helpers.newNamespace()
    helpers.loadFile("Shared/Constants.lua", helpNs)
    helpers.loadFile("UI/HelpTopics.lua", helpNs)

    local keys = {}
    for _, topic in ipairs(helpNs.UI.Help.topics) do
        keys[#keys + 1] = topic.title
        for _, section in ipairs(topic.sections) do
            keys[#keys + 1] = section.title
            for _, part in ipairs(section) do
                if type(part) == "table" then
                    keys[#keys + 1] = part[1]
                    keys[#keys + 1] = part[2]
                else
                    keys[#keys + 1] = part
                end
            end
        end
    end
    return keys
end

helpers.test("German locale translates every help text", function()
    for _, key in pairs(helpKeys()) do
        helpers.assertTrue(de[key] ~= nil, "missing deDE help key: " .. key)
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
    for key in pairs(de) do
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

-- Calls fn(locale, path, pattern) for every pattern of every locale.
local function eachPattern(fn)
    for locale, patterns in pairs(patternsByLocale) do
        for kind, value in pairs(patterns) do
            if type(value[1]) == "string" then
                for index = 1, #value do
                    fn(locale, kind, value[index])
                end
            else
                for id, list in pairs(value) do
                    for index = 1, #list do
                        fn(locale, kind .. "." .. id, list[index])
                    end
                end
            end
        end
    end
end

helpers.test("Locale patterns only use kinds known from English", function()
    local english = patternsByLocale.enUS
    for locale, patterns in pairs(patternsByLocale) do
        for kind, value in pairs(patterns) do
            helpers.assertTrue(english[kind] ~= nil, locale .. ": unknown pattern kind " .. kind)
            if type(value[1]) ~= "string" then
                for id in pairs(value) do
                    helpers.assertTrue(english[kind][id] ~= nil, locale .. ": unknown pattern " .. kind .. "." .. id)
                end
            end
        end
    end
end)

helpers.test("Locale patterns are valid and normalized", function()
    eachPattern(function(locale, path, pattern)
        helpers.assertTrue(pcall(string.find, "", pattern), locale .. ": invalid pattern " .. path .. ": " .. pattern)
        local plain = pattern:gsub("%%%a", "")
        helpers.assertEqual(plain, plain:lower(), locale .. ": pattern not lowercase " .. path)
        helpers.assertTrue(not plain:find("[\128-\255]"), locale .. ": pattern not normalized " .. path)
    end)
end)
