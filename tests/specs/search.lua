local helpers = ...

local ns = helpers.newNamespace()
helpers.loadFile("Core/Util.lua", ns)
helpers.loadFile("Services/Search.lua", ns)

ns.charDB = {
    notes = {
        [1] = { title = "Grüße aus Sturmwind", body = "Der Hafen ist voll.", tags = { "stadt" } },
        [2] = { title = "Beute", body = "Wilde Tiere im Wald", tags = { "jagd" } },
        [3] = { title = "", body = "", tags = {} },
    },
}

ns.bestiaryDB = {
    mobs = {
        [123] = { name = "Waldwolf", kills = 4 },
    },
    npcs = {
        [456] = { name = "Murloc", sightings = 1 },
    },
}

local Search = ns.Services.Search

local function sortIDs(ids)
    table.sort(ids)
    return table.concat(ids, ",")
end

helpers.test("FilterNotes finds matches in the body", function()
    local out = {}
    Search.FilterNotes(out, "hafen")
    helpers.assertEqual(sortIDs(out), "1")
end)

helpers.test("FilterNotes is accent and case insensitive", function()
    local out = {}
    Search.FilterNotes(out, "GRUSSE")
    helpers.assertEqual(sortIDs(out), "1")
end)

helpers.test("FilterNotes matches tags", function()
    local out = {}
    Search.FilterNotes(out, "jagd")
    helpers.assertEqual(sortIDs(out), "2")
end)

helpers.test("FilterNotes returns everything for an empty query", function()
    local out = {}
    Search.FilterNotes(out, "")
    helpers.assertEqual(#out, 3)
end)

helpers.test("FilterBestiary matches names and ids within one kind", function()
    local out = {}
    Search.FilterBestiary(out, "wolf", "mob")
    helpers.assertEqual(sortIDs(out), "123")

    Search.FilterBestiary(out, "456", "npc")
    helpers.assertEqual(sortIDs(out), "456")

    Search.FilterBestiary(out, "456", "mob")
    helpers.assertEqual(sortIDs(out), "")
end)
