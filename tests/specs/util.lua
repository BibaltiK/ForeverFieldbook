local helpers = ...

local ns = helpers.newNamespace()
helpers.loadFile("Core/Util.lua", ns)

local Util = ns.Util

helpers.test("Clamp keeps values inside the bounds", function()
    helpers.assertEqual(Util.Clamp(5, 0, 10), 5)
    helpers.assertEqual(Util.Clamp(-1, 0, 10), 0)
    helpers.assertEqual(Util.Clamp(11, 0, 10), 10)
end)

helpers.test("Trim removes surrounding whitespace", function()
    helpers.assertEqual(Util.Trim("  hello  "), "hello")
    helpers.assertEqual(Util.Trim(nil), "")
end)

helpers.test("Split trims comma separated values", function()
    local parts = Util.Split("one, two ,three")
    helpers.assertEqual(#parts, 3)
    helpers.assertEqual(parts[1], "one")
    helpers.assertEqual(parts[2], "two")
    helpers.assertEqual(parts[3], "three")
end)

helpers.test("Split accepts a custom separator", function()
    local parts = Util.Split("one|two", "|")
    helpers.assertEqual(#parts, 2)
    helpers.assertEqual(parts[2], "two")
end)

helpers.test("ParseItemID accepts ids and item links", function()
    helpers.assertEqual(Util.ParseItemID(1234), 1234)
    helpers.assertEqual(Util.ParseItemID("1234"), 1234)
    helpers.assertEqual(Util.ParseItemID("|cffa335ee|Hitem:1234::::::::|h[Thing]|h|r"), 1234)
    helpers.assertEqual(Util.ParseItemID("no item here"), nil)
end)

helpers.test("Normalize folds case and diacritics", function()
    helpers.assertEqual(Util.Normalize("Grüße"), "grusse")
    helpers.assertEqual(Util.Normalize("ÄRGER"), "arger")
    helpers.assertEqual(Util.Normalize("Épée"), "epee")
    helpers.assertEqual(Util.Normalize(nil), "")
end)

helpers.test("FormatTime uses the date format of the client", function()
    local stamp = os.time({ year = 2023, month = 11, day = 4, hour = 9, min = 5 })
    helpers.assertEqual(Util.FormatTime(stamp), "4.11.2023 09:05")
    helpers.assertEqual(Util.FormatTime(stamp, true), "4.11. 09:05", "without year")
    helpers.militaryTime = false
    local evening = Util.FormatTime(stamp + 12 * 3600)
    helpers.militaryTime = true
    helpers.assertEqual(evening, "4.11.2023 9:05 PM", "12-hour clock")
    helpers.assertEqual(Util.FormatTime(nil), "")
end)

helpers.test("CollectTop ranks by score, breaks ties by id and respects the limit", function()
    local function scoreOf(record)
        return record.v
    end

    local top = Util.CollectTop({}, { { v = 2 }, { v = 9 }, { v = 2 }, { v = 5 }, {}, { v = 0 } }, 3, scoreOf)
    helpers.assertEqual(#top, 3)
    helpers.assertEqual(top[1].id, 2)
    helpers.assertEqual(top[2].id, 4)
    helpers.assertEqual(top[3].id, 1, "lower id wins the tie")

    Util.CollectTop(top, { [20] = { v = 7 } }, 3, scoreOf)
    helpers.assertEqual(#top, 3, "merged stores keep the limit")
    helpers.assertEqual(top[2].id, 20)
    helpers.assertEqual(#Util.CollectTop({}, nil, 3, scoreOf), 0, "missing store")
end)
