local source = debug.getinfo(1, "S").source
local script = source:sub(1, 1) == "@" and source:sub(2) or source
local root = script:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local helpers = {
    root = root,
    total = 0,
    failed = 0,
    failures = {},
}

function helpers.setLocale(locale)
    _G.GetLocale = function()
        return locale
    end
end

function helpers.newNamespace()
    _G.C_AddOns = _G.C_AddOns or {
        GetAddOnMetadata = function()
            return "0.0.0"
        end,
    }

    local ns = {}
    helpers.loadFile("Core/Bootstrap.lua", ns)
    return ns
end

function helpers.loadFile(relativePath, ns)
    local chunk = assert(loadfile(root .. "/" .. relativePath))
    return chunk("ForeverFieldbook", ns)
end

function helpers.test(name, fn)
    helpers.total = helpers.total + 1

    local ok, err = pcall(fn)
    if not ok then
        helpers.failed = helpers.failed + 1
        helpers.failures[#helpers.failures + 1] = name .. "\n    " .. tostring(err)
    end
end

local function fail(message, level)
    error(message, (level or 1) + 1)
end

function helpers.assertEqual(actual, expected, message)
    if actual ~= expected then
        fail((message and (message .. ": ") or "") .. "expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end
end

function helpers.assertTrue(value, message)
    if not value then
        fail(message or "expected a truthy value")
    end
end

function helpers.assertFalse(value, message)
    if value then
        fail(message or "expected a falsy value")
    end
end

-- Minimal global helpers that addon files rely on.
function _G.wipe(target)
    for key in pairs(target) do
        target[key] = nil
    end

    return target
end

_G.date = _G.date or os.date
_G.time = _G.time or os.time
-- Game clock setting; tests switch it to check the 12-hour format.
helpers.militaryTime = true
_G.GameTime_GetFormattedTime = function(hour, minute, wantAMPM)
    if helpers.militaryTime then
        return ("%02d:%02d"):format(hour, minute)
    end
    local suffix = wantAMPM and (hour >= 12 and " PM" or " AM") or ""
    return ("%d:%02d"):format((hour + 11) % 12 + 1, minute) .. suffix
end
-- German client format
_G.FormatShortDate = function(day, month, year)
    return year and ("%d.%d.%02d"):format(day, month, year) or ("%d.%d."):format(day, month)
end

local specs = {
    "tests/specs/util.lua",
    "tests/specs/locales.lua",
    "tests/specs/localization.lua",
    "tests/specs/search.lua",
    "tests/specs/database.lua",
    "tests/specs/lootcodec.lua",
    "tests/specs/books.lua",
    "tests/specs/questtexts.lua",
    "tests/specs/spoken.lua",
    "tests/specs/storydata.lua",
    "tests/specs/lore.lua",
    "tests/specs/backup.lua",
    "tests/specs/auctionprices.lua",
    -- Smoke test installs the WoW API mock, so it must run last.
    "tests/specs/smoke.lua",
}

for index = 1, #specs do
    local chunk = assert(loadfile(root .. "/" .. specs[index]))
    chunk(helpers)
end

print(("tests: %d run, %d failed"):format(helpers.total, helpers.failed))

for index = 1, #helpers.failures do
    print("FAIL " .. helpers.failures[index])
end

if helpers.failed > 0 then
    os.exit(1)
end
