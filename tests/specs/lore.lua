local helpers = ...

local mock = assert(loadfile(helpers.root .. "/tests/mocks/wow.lua"))()
mock.Install()

local ns = helpers.newNamespace()
helpers.loadFile("Core/Util.lua", ns)
helpers.loadFile("Core/Compat.lua", ns)
helpers.loadFile("Core/Events.lua", ns)
helpers.loadFile("Core/Announce.lua", ns)
helpers.loadFile("Core/Database.lua", ns)
helpers.loadFile("Services/Search.lua", ns)
helpers.loadFile("Services/LootCodec.lua", ns)
helpers.loadFile("Services/Locations.lua", ns)
helpers.loadFile("Services/Items.lua", ns)
helpers.loadFile("Services/Quests.lua", ns)
helpers.loadFile("Services/QuestTexts.lua", ns)
helpers.loadFile("Services/StoryData.lua", ns)
helpers.loadFile("Services/QuestLines.lua", ns)
helpers.loadFile("Services/Lore.lua", ns)

local Lore = ns.Services.Lore

-- Shipped storylines; only quests 50 to 53 and 60 to 61 of the last tests are in them.
ns.StoryData = {
    storylines = {
        [7] = { n = "The Defias Brotherhood", c = { 50, 51, 52 }, s = { 53 } },
        [8] = { n = "Testing the Wells", c = { 60, 61 } },
    },
}

ns.L["Untitled story"] = "Untitled story"
ns.db = {
    options = { debug = false, recording = { paused = false, quests = true } },
    lore = { names = {}, pins = {}, out = {}, merged = {}, ignore = {}, nextStory = 1 },
}
ns.sharedDB = { questTexts = {}, questLines = {} }
ns.characterDB = { quests = {}, meta = { questsUntitled = {} } }
ns.charDB = ns.characterDB
ns.itemsDB = { items = {} }
ns.recordScopes = { { character = true, bundle = ns.characterDB } }

local creatures = {
    npc = {
        [10] = { name = "Gryan Starkmantel" },
        [11] = { name = "Edwin VanCleef" },
        [12] = { name = "Edwin" },
    },
    mob = {
        [20] = { name = "Defias-Schleicher" },
        [21] = { name = "Defias-Wegelagerer" },
        [22] = { name = "Murloc-Gezeitenjäger" },
    },
}
ns.Services.Bestiary.All = function(kind)
    return creatures[kind] or {}
end

local function quest(questID, text, fields)
    local record = { turnins = 0, n = "Quest " .. questID, s = questID }
    for key, value in pairs(fields or {}) do
        record[key] = value
    end
    ns.characterDB.quests[questID] = record
    if text then
        ns.sharedDB.questTexts[questID] = { d = text, l = "deDE", s = 1, t = 1 }
    end
end

-- Twenty quests whose texts name nothing the Fieldbook knows, so the terms of
-- the others are rare among them.
local function world()
    wipe(ns.characterDB.quests)
    wipe(ns.sharedDB.questTexts)
    wipe(ns.sharedDB.questLines)
    for _, key in ipairs({ "names", "pins", "out", "merged", "ignore" }) do
        wipe(ns.db.lore[key])
    end
    ns.db.lore.nextStory = 1
    ns.charDB = ns.characterDB

    for questID = 100, 119 do
        quest(questID, "Sammelt zehn Kräuter am Fluss.")
    end
    quest(1, "Die Defias bedrohen das Land. Edwin VanCleef führt sie an.", { g = 10 })
    quest(2, "Edwin VanCleef und seine Defias haben Halstücher.", { g = 10 })
    quest(3, "Die Defias lagern am Hof.", { g = 10 })
    quest(4, "Ein Murloc stiehlt Netze.", { g = 60 })
    ns.DataChanged()
end

local function storyQuests(story)
    return table.concat(story.quests, ",")
end

helpers.test("Texts name the longest known term", function()
    world()
    local dictionary = {
        terms = {},
        byFirst = {
            edwin = {
                { key = "edwin vancleef", words = { "edwin", "vancleef" } },
                { key = "edwin", words = { "edwin" } },
            },
            defias = {
                { key = "defias schleicher", words = { "defias", "schleicher" } },
                { key = "defias", words = { "defias" } },
            },
        },
    }
    local found = Lore.Mentions(dictionary, "Edwin VanCleef schickt Edwin und einen Defias-Schleicher. Defias!")
    helpers.assertEqual(table.concat(found, ","), "edwin vancleef,edwin,defias schleicher,defias")
end)

helpers.test("Quests that name the same rare terms form one story", function()
    world()
    local story = Lore.StoryOf(1)
    helpers.assertTrue(story ~= nil, "a story")
    helpers.assertEqual(story.key, "t:defias", "named after its strongest term")
    helpers.assertEqual(story.name, "Defias", "a part of creature names")
    helpers.assertEqual(storyQuests(story), "1,2,3", "joined by terms and by the same quest giver")
    helpers.assertEqual(Lore.StoryOf(4), nil, "a quest alone is no story")
    helpers.assertEqual(Lore.Story("t:defias"), story)
    helpers.assertEqual(story.terms[1].key, "defias", "participants by weight")
end)

helpers.test("Terms many quests name bind nothing", function()
    world()
    for questID = 200, 207 do
        quest(questID, "Gryan Starkmantel braucht Hilfe.")
    end
    ns.DataChanged()
    helpers.assertEqual(Lore.StoryOf(200), nil, "named by more than a tenth of the quests")
end)

helpers.test("Quest lines and chains belong together, in their order", function()
    world()
    ns.sharedDB.questLines[5] = { n = "Die Reihe", q = { 31, 30 } }
    quest(30, nil, { ql = 5, s = 1 })
    quest(31, nil, { ql = 5, s = 2 })
    quest(40, nil, { n = "Erste" })
    quest(41, nil, { pv = 40 })
    ns.DataChanged()

    local line = Lore.StoryOf(30)
    helpers.assertEqual(line.key, "ql:5")
    helpers.assertEqual(line.name, "Die Reihe")
    helpers.assertEqual(storyQuests(line), "31,30", "the order of the line")

    local chain = Lore.StoryOf(41)
    helpers.assertEqual(chain.key, "q:40")
    helpers.assertEqual(chain.name, "Erste", "named after its first quest")
end)

helpers.test("The player's corrections come first and last", function()
    world()
    Lore.Rename("t:defias", "Die Bruderschaft")
    helpers.assertEqual(Lore.StoryOf(1).name, "Die Bruderschaft")

    Lore.Move(4, "t:defias")
    helpers.assertEqual(storyQuests(Lore.StoryOf(4)), "1,2,3,4", "moved in")

    Lore.Remove(3)
    helpers.assertEqual(Lore.StoryOf(3), nil, "taken out")
    helpers.assertEqual(storyQuests(Lore.StoryOf(1)), "1,2,4")

    local key = Lore.MoveToNew(4, "Murlocs")
    helpers.assertEqual(key, "u:1")
    helpers.assertEqual(Lore.StoryOf(4).name, "Murlocs", "a story of one pinned quest")

    ns.sharedDB.questLines[5] = { n = "Die Reihe", q = { 30, 31 } }
    quest(30, nil, { ql = 5 })
    quest(31, nil, { ql = 5 })
    Lore.Merge("ql:5", "t:defias")
    helpers.assertEqual(storyQuests(Lore.StoryOf(30)), "30,31,1,2", "lines first, then the other quests")
    Lore.Merge("t:defias", "ql:5")
    helpers.assertEqual(Lore.StoryOf(1).key, "t:defias", "no merge into itself")

    Lore.ResetCorrections()
    helpers.assertEqual(storyQuests(Lore.StoryOf(1)), "1,2,3", "back to the rules")
end)

helpers.test("An ignored term binds nothing", function()
    world()
    Lore.Ignore("defias")
    local story = Lore.StoryOf(1)
    helpers.assertEqual(story.key, "t:edwin vancleef", "the next term names it")
    helpers.assertEqual(storyQuests(story), "1,2", "quest 3 shared only the term and the quest giver")
end)

helpers.test("Character mode only bundles the character's quests", function()
    world()
    ns.charDB = { quests = { [1] = ns.characterDB.quests[1], [3] = ns.characterDB.quests[3] } }
    ns.DataChanged()
    helpers.assertEqual(Lore.StoryOf(2), nil)
    ns.charDB = ns.characterDB
    ns.DataChanged()
    helpers.assertTrue(Lore.StoryOf(2) ~= nil)
end)

-- Writings of the library: a title and pages of text.
local books = {}
ns.Services.Books = {
    PageCount = function(entry)
        return #entry.pages
    end,
    PageText = function(entry, page)
        return entry.pages[page]
    end,
}

helpers.test("Writings that name a story's rare terms are its background", function()
    world()
    ns.characterDB.books = books
    books.chronik = { pages = { "Die Chronik der Defias.", "Edwin VanCleef baute Sturmwind." } }
    books.kraut = { pages = { "Kräuterkunde." } }
    books.kurz = { pages = { "Edwin VanCleef." } }
    ns.DataChanged()

    local list = Lore.StoryBooks("t:defias")
    helpers.assertEqual(#list, 1, "only the writing with enough shared weight")
    helpers.assertEqual(list[1].key, "chronik")
    helpers.assertTrue(list[1].score >= Lore.BOOK_THRESHOLD)
    helpers.assertEqual(Lore.BookStories("chronik")[1].key, "t:defias")
    helpers.assertEqual(#Lore.BookStories("kraut"), 0)
    helpers.assertEqual(#Lore.StoryBooks("missing"), 0, "no story")

    ns.characterDB.books = nil
    wipe(books)
end)

helpers.test("The register lists every named term with its quests and writings", function()
    world()
    ns.characterDB.books = { chronik = { pages = { "Edwin VanCleef." } } }
    ns.DataChanged()

    local entry = Lore.Entry("edwin vancleef")
    helpers.assertEqual(entry.kind, "person")
    helpers.assertEqual(entry.target, 11)
    helpers.assertEqual(table.concat(entry.quests, ","), "1,2")
    helpers.assertEqual(table.concat(entry.books, ","), "chronik")
    helpers.assertEqual(entry.count, 3)
    helpers.assertEqual(Lore.Entry("defias").kind, "group", "a part of several creature names")
    helpers.assertEqual(Lore.Entry("gryan starkmantel"), nil, "named nowhere")

    local names = {}
    for _, term in ipairs(Lore.Terms()) do
        names[#names + 1] = term.key
    end
    helpers.assertEqual(table.concat(names, "|"), "defias|edwin vancleef", "sorted by name; one murloc makes no group")

    helpers.assertEqual(Lore.TermStories("edwin vancleef")[1].key, "t:defias")
    local given, ended = Lore.PartnerQuests(10)
    helpers.assertEqual(table.concat(given, ","), "1,2,3")
    helpers.assertEqual(#ended, 0)
    helpers.assertEqual(Lore.KeyOf("Edwin VanCleef"), "edwin vancleef")

    ns.characterDB.books = nil
end)

helpers.test("Ignored terms and quests taken out can come back", function()
    world()
    Lore.Ignore("defias")
    helpers.assertTrue(Lore.IsIgnored("defias"))
    helpers.assertEqual(Lore.Weight("defias"), nil, "an ignored term has no weight")
    Lore.Unignore("defias")
    helpers.assertTrue(not Lore.IsIgnored("defias") and Lore.Weight("defias") ~= nil)

    Lore.Remove(2)
    helpers.assertTrue(Lore.IsOut(2))
    Lore.Restore(2)
    helpers.assertTrue(not Lore.IsOut(2) and Lore.StoryOf(2) ~= nil, "bundled again")

    Lore.Move(4, "t:defias")
    helpers.assertTrue(Lore.IsPinned(4))
    Lore.Restore(4)
    helpers.assertEqual(Lore.StoryOf(4), nil, "back on its own")
end)

helpers.test("Quests of one storyline form a story, also without texts", function()
    world()
    quest(52, nil, { t = 5 })
    quest(50, nil, { t = 9 })
    quest(53, nil, { t = 1 })
    ns.DataChanged()

    local story = Lore.StoryOf(52)
    helpers.assertEqual(story.key, "sl:7")
    helpers.assertEqual(storyQuests(story), "50,52,53", "main path in story order, then side quests")
    helpers.assertEqual(story.name, "Quest 50", "named after its first recorded quest")

    Lore.Move(52, "t:defias")
    helpers.assertEqual(Lore.StoryOf(52).key, "t:defias", "a correction wins over the storyline")
    helpers.assertEqual(storyQuests(Lore.StoryOf(50)), "50,53")
end)

helpers.test("Two storylines stay apart; only a correction joins them", function()
    world()
    quest(50, nil, { t = 1 })
    quest(51, nil, { t = 1 })
    quest(60, nil, { t = 2, pv = 51 })
    quest(61, nil, { t = 3 })
    quest(70, nil, { t = 4, pv = 61 })
    ns.DataChanged()

    helpers.assertEqual(storyQuests(Lore.StoryOf(50)), "50,51", "a chain does not join another storyline")
    helpers.assertEqual(Lore.StoryOf(60).key, "sl:8")
    helpers.assertEqual(storyQuests(Lore.StoryOf(60)), "60,61,70", "a quest without a storyline joins one")

    Lore.Merge("sl:8", "sl:7")
    helpers.assertEqual(Lore.StoryOf(60).key, "sl:7", "a correction joins them")
end)
