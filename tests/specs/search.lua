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

helpers.test("Queries split prefixes from the free text", function()
    local query = Search.Query('Wolf zone:Elwynn item:"Grobes Leinen" foo:bar')
    helpers.assertEqual(query.text, "wolf foo:bar", "free text keeps unknown prefixes")
    helpers.assertEqual(query.zone, "elwynn")
    helpers.assertEqual(query.item, "grobes leinen", "quoted value")
    helpers.assertTrue(query.related, "has prefixes")

    local german = Search.Query("kreatur:Wolf gebiet:Wald gegenstand:Fell tag:Erz")
    helpers.assertEqual(german.mob, "wolf")
    helpers.assertEqual(german.zone, "wald")
    helpers.assertEqual(german.item, "fell")
    helpers.assertEqual(german.tag, "erz")

    local plain = Search.Query("  zone:  ")
    helpers.assertEqual(plain.related, nil, "an empty prefix is text")
    helpers.assertTrue(not Search.IsEmpty(plain))
    helpers.assertTrue(Search.IsEmpty(Search.Query("   ")))
end)

helpers.test("Tag prefixes match the tags of notes", function()
    local query = Search.Query("tag:jag")
    helpers.assertTrue(Search.MatchesRelations("notes", ns.charDB.notes[2], 2, query), "jagd")
    helpers.assertTrue(not Search.MatchesRelations("notes", ns.charDB.notes[1], 1, query), "stadt")
    helpers.assertTrue(not Search.MatchesRelations("recipes", {}, 1, query), "tabs without tags match nothing")
    helpers.assertTrue(Search.MatchesRelations("recipes", {}, 1, Search.Query("text")), "without prefixes")
end)
