local helpers = ...

local mock = assert(loadfile(helpers.root .. "/tests/mocks/wow.lua"))()
mock.Install()

local ns = helpers.newNamespace()
helpers.loadFile("Core/Util.lua", ns)
helpers.loadFile("Core/Compat.lua", ns)
helpers.loadFile("Core/Events.lua", ns)
helpers.loadFile("Core/Database.lua", ns)
helpers.loadFile("Services/Search.lua", ns)
helpers.loadFile("Services/LootCodec.lua", ns)
helpers.loadFile("Services/Locations.lua", ns)
helpers.loadFile("Services/Items.lua", ns)
helpers.loadFile("Services/QuestItems.lua", ns)
helpers.loadFile("Services/Quests.lua", ns)

ns.db = {
    options = { captureAllPages = true, recording = { books = true } },
    filters = { books = "all" },
}
ns.charDB = { books = {}, quests = {} }
ns.itemsDB = { items = {} }
ns.recordScopes = { { character = true, bundle = ns.charDB, items = ns.itemsDB } }
ns.L["Untitled"] = "Untitled"
ns.L["Page %d of %d"] = "Page %d of %d"
ns.L["Page not recorded."] = "Page not recorded."

helpers.loadFile("Services/Books.lua", ns)
helpers.loadFile("Services/BookOrigins.lua", ns)
helpers.loadFile("Services/SpokenStories.lua", ns)
helpers.loadFile("Services/BooksSpoken.lua", ns)
helpers.loadFile("Services/BookMarks.lua", ns)

local Books = ns.Services.Books
local BooksSpoken = ns.Services.BooksSpoken
local BookMarks = ns.Services.BookMarks
local BookOrigins = ns.Services.BookOrigins

mock.Fire("PLAYER_LOGIN")

local function reset()
    wipe(ns.charDB.books)
    wipe(ns.charDB.quests)
    wipe(ns.itemsDB.items)
    wipe(mock.bags)
    mock.playerPosition = nil
    mock.instanceType = "none"
    mock.instanceName = nil
    ns.db.options.captureAllPages = true
    ns.db.options.recording.books = true
    _G.DUIBookFrame = nil
    _G.MailFrame = nil
    _G.SpokenReadables = nil
    mock.RunTimers()
end

local function keyOf(title, firstText)
    return Books.KeyOf(title, firstText)
end

local function seed(title, pages, lastRead, finished)
    local key = keyOf(title, pages[1])
    ns.charDB.books[key] = {
        title = title,
        titleKey = ns.Util.Normalize(title),
        checksum = 0,
        pages = pages,
        reads = 1,
        lastRead = lastRead,
        maps = {},
        finished = finished ~= false,
        partial = finished == false,
    }

    return key, ns.charDB.books[key]
end

helpers.test("Page text turns client line breaks and the player token into display text", function()
    local entry = { pages = { [1] = "Zeile eins$BZeile zwei|nZeile drei $N" } }
    helpers.assertEqual(Books.PageText(entry, 1), "Zeile eins\nZeile zwei\nZeile drei Anna")
    helpers.assertEqual(Books.PageText(entry, 2), "")

    entry.pages[2] = "<HTML><BODY>\r\n<H1>Titel</H1>\r\n<P>Eins<BR/>Zwei</P></BODY></HTML>"
    helpers.assertEqual(Books.PageText(entry, 2), "Titel\n\nEins\nZwei", "markup")
    entry.pages[2] = "<Ihr berührt einen Kristall.>\r\nText"
    helpers.assertEqual(Books.PageText(entry, 2), "<Ihr berührt einen Kristall.>\nText", "brackets of the text")

    entry.pages[3] = "Seid gegrüßt, $gjunger Druide;junge Druidin;!"
    helpers.assertEqual(Books.PageText(entry, 3), "Seid gegrüßt, junger Druide!", "$g of letters by the reader's sex")
    mock.players.player = { sex = 3 }
    helpers.assertEqual(Books.PageText(entry, 3), "Seid gegrüßt, junge Druidin!")
    mock.players.player = nil
end)

helpers.test("The key combines the normalized title with a djb2 checksum", function()
    helpers.assertEqual(keyOf("Buch", "abc"), "buch|193485963")
    helpers.assertEqual(keyOf("BUCH", "abc"), keyOf("Buch", "abc"), "title is normalized")
    helpers.assertFalse(keyOf("Buch", "abc") == keyOf("Buch", "abd"), "text changes the key")
end)

helpers.test("Opening a writing captures every page into one entry", function()
    reset()
    mock.OpenBook("Buch des Testes", { "Seite eins", "Seite zwei $N", "Seite drei" })
    mock.RunTimers()
    mock.CloseBook()

    local key = keyOf("Buch des Testes", "Seite eins")
    local entry = Books.Get(key)
    helpers.assertTrue(entry ~= nil, "entry recorded")
    helpers.assertEqual(entry.title, "Buch des Testes")
    helpers.assertEqual(entry.pages[1], "Seite eins")
    helpers.assertEqual(entry.pages[2], "Seite zwei $N")
    helpers.assertEqual(entry.pages[3], "Seite drei")
    helpers.assertEqual(Books.PageCount(entry), 3)
    helpers.assertEqual(entry.reads, 1, "one read per opening")
    helpers.assertEqual(entry.finished, true, "last page reached")
    helpers.assertEqual(entry.partial, false, "no gaps")
    helpers.assertTrue(entry.maps[1], "map recorded")
    helpers.assertEqual(Books.Count(), 1)
end)

helpers.test("Without library recording a writing is neither paged nor stored", function()
    reset()
    ns.db.options.recording.books = false
    mock.OpenBook("Buch des Testes", { "Seite eins", "Seite zwei $N", "Seite drei" })
    mock.RunTimers()
    helpers.assertEqual(mock.itemText.moves, 0, "no automatic page turns")
    mock.CloseBook()

    helpers.assertEqual(Books.Count(), 0, "nothing recorded")
end)

helpers.test("A complete writing is not paged through a second time", function()
    reset()
    mock.OpenBook("Buch des Testes", { "Seite eins", "Seite zwei $N", "Seite drei" })
    mock.RunTimers()
    mock.CloseBook()

    mock.OpenBook("Buch des Testes", { "Seite eins", "Seite zwei $N", "Seite drei" })
    mock.RunTimers()
    helpers.assertEqual(mock.itemText.moves, 0, "no automatic page turns")
    mock.CloseBook()

    local entry = Books.Get(keyOf("Buch des Testes", "Seite eins"))
    helpers.assertEqual(entry.reads, 2, "each opening counts as one read")
    helpers.assertEqual(entry.firstReadBy, ns.Compat.PlayerFullName(), "first reader")
    helpers.assertEqual(entry.lastReadBy, ns.Compat.PlayerFullName(), "last reader")
    helpers.assertTrue(entry.firstRead <= entry.lastRead)
    helpers.assertEqual(entry.partial, false, "still complete")
end)

helpers.test("A skipped page is re-read once and kept as partial when it stays missing", function()
    reset()
    mock.OpenBook("Lückenbuch", { "Erste", "Zweite", "Dritte" })
    mock.itemText.skip[2] = true
    mock.RunTimers()
    mock.CloseBook()

    local entry = Books.Get(keyOf("Lückenbuch", "Erste"))
    helpers.assertTrue(entry ~= nil)
    helpers.assertEqual(entry.pages[1], "Erste")
    helpers.assertEqual(entry.pages[2], nil, "gap stays")
    helpers.assertEqual(entry.pages[3], "Dritte")
    helpers.assertEqual(entry.finished, true)
    helpers.assertEqual(entry.partial, true, "gap marks the entry partial")
end)

helpers.test("Mail and letters are ignored", function()
    reset()
    mock.OpenBook("Liebesbrief", { "Für dich" }, "Absender")
    mock.RunTimers()
    mock.CloseBook()
    helpers.assertEqual(Books.Count(), 0, "creator marks mail")

    _G.MailFrame = {
        IsShown = function()
            return true
        end,
    }
    mock.OpenBook("Ohne Absender", { "Auch ein Brief" })
    mock.RunTimers()
    mock.CloseBook()
    helpers.assertEqual(Books.Count(), 0, "visible MailFrame marks mail")
    _G.MailFrame = nil
end)

helpers.test("A visible DialogueUI book frame stops the automatic page turns", function()
    reset()
    _G.DUIBookFrame = {
        IsShown = function()
            return true
        end,
    }

    mock.OpenBook("Dialogbuch", { "Eins", "Zwei" })
    mock.RunTimers()
    helpers.assertEqual(mock.itemText.moves, 0, "DialogueUI owns navigation")
    mock.CloseBook()

    local entry = Books.Get(keyOf("Dialogbuch", "Eins"))
    helpers.assertEqual(entry.pages[2], nil, "only the shown page was captured")
    helpers.assertEqual(entry.partial, true)
    _G.DUIBookFrame = nil
end)

helpers.test("Filters, search and newest ordering use the recorded pages", function()
    reset()

    local fullKey, full = seed("Buch des Testes", { [1] = "Seite eins", [2] = "Seite zwei", [3] = "Seite drei" }, 100)
    local gapKey, gap = seed("Lückenbuch", { [1] = "Erste", [3] = "Dritte" }, 300, false)
    local dialogKey = seed("Dialogbuch", { [1] = "Eins" }, 200)

    local books = Books.SortedKeys("books", {})
    helpers.assertEqual(#books, 2, "multi-page filter")

    local pages = Books.SortedKeys("pages", {})
    helpers.assertEqual(#pages, 1, "single-page filter")
    helpers.assertEqual(pages[1], dialogKey)

    local newest = Books.SortedKeys("all", {}, "newest")
    helpers.assertEqual(newest[1], gapKey)
    helpers.assertEqual(newest[2], dialogKey)
    helpers.assertEqual(newest[3], fullKey)

    helpers.assertTrue(Books.Matches(full, ns.Util.Normalize("seite drei")), "page text is searchable")
    helpers.assertTrue(Books.Matches(gap, ns.Util.Normalize("lücken")), "title is searchable")
    helpers.assertFalse(Books.Matches(full, ns.Util.Normalize("nichtvorhanden")))
end)

helpers.test("Forget removes one writing, ForgetAll removes the rest", function()
    reset()
    seed("Buch des Testes", { [1] = "Seite eins", [2] = "Seite zwei" }, 100)
    seed("Lückenbuch", { [1] = "Erste" }, 200)
    seed("Dialogbuch", { [1] = "Eins" }, 300)

    local key = keyOf("Buch des Testes", "Seite eins")
    helpers.assertTrue(Books.Forget(key))
    helpers.assertEqual(Books.Get(key), nil)
    helpers.assertEqual(Books.Count(), 2)

    helpers.assertTrue(Books.ForgetAll())
    helpers.assertEqual(Books.Count(), 0)
end)

helpers.test("The Spoken bridge guards availability and starts and stops the book", function()
    reset()

    local title = "Buch des Testes"
    local entry = {
        title = title,
        pages = { [1] = "Seite eins" },
        finished = true,
        partial = false,
        reads = 1,
        maps = {},
    }
    local key = keyOf(title, entry.pages[1])
    ns.charDB.books[key] = entry

    local played
    local stopped
    local fake = {
        PlayerAvailable = function()
            return true
        end,
        IsPartOn = function()
            return true
        end,
        TitlePageOf = function(_, bookTitle, number)
            if bookTitle == title then
                return 100 + number
            end
        end,
        PlaceOf = function()
            return 50
        end,
        HasAudio = function(_, pageID)
            return pageID ~= nil
        end,
        PlayFrom = function(_, pageID, browsing, asked)
            played = { pageID, browsing, asked }
            return 1
        end,
        IsNarrating = function(_, bookID)
            return stopped == nil and bookID == 50
        end,
        StopReading = function(_, bookID)
            stopped = bookID
        end,
    }
    _G.SpokenReadables = fake

    local available, pageID, bookID = BooksSpoken.Available(entry, 1)
    helpers.assertEqual(available, true)
    helpers.assertEqual(pageID, 101)
    helpers.assertEqual(bookID, 50)

    helpers.assertTrue(BooksSpoken.Read(entry, 1, key))
    helpers.assertEqual(played[1], 101)
    helpers.assertEqual(played[2], true)
    helpers.assertEqual(played[3], true)
    helpers.assertTrue(BooksSpoken.IsReading(entry, key))

    helpers.assertTrue(BooksSpoken.Stop(entry))
    helpers.assertEqual(stopped, 50)
    helpers.assertFalse(BooksSpoken.IsReading(entry, key))

    fake.PlayerAvailable = function()
        return false
    end
    helpers.assertFalse(BooksSpoken.Available(entry, 1))

    _G.SpokenReadables = nil
end)

helpers.test("The Spoken bridge finds pages that only the client language's audio pack knows", function()
    reset()

    local entry = { title = "Blutige Notiz", pages = { "Seite eins", "Seite zwei", "Seite drei" } }
    local packs = {
        { language = "frFR", loose = { [10] = "french" } },
        {
            language = "deDE",
            extraIndex = { ["Blutige Notiz"] = { [1] = { [10] = "german-1" } } },
            extraLoose = { [11] = "german-2" },
        },
    }
    _G.SpokenReadables = {
        PlayerAvailable = function()
            return true
        end,
        IsPartOn = function()
            return true
        end,
        CompendiumHas = function()
            return false
        end,
        GetAudioPacks = function()
            return packs
        end,
        PackLanguage = function(_, pack)
            return pack.language
        end,
        GetClientLanguage = function()
            return "deDE"
        end,
        ChecksumOf = function(_, text)
            return #text
        end,
        TitlePageOf = function()
            return nil
        end,
        PlaceOf = function()
            return "book"
        end,
        HasAudio = function()
            return true
        end,
    }

    local available, pageID = BooksSpoken.Available(entry, 1)
    helpers.assertTrue(available)
    helpers.assertEqual(pageID, "german-1")
    entry.pages[2] = "Seite zwei!"
    helpers.assertEqual(BooksSpoken.PageID(entry, 2), "german-2")
    entry.pages[3] = "An unknown page"
    helpers.assertFalse(BooksSpoken.Available(entry, 3))

    _G.SpokenReadables = nil
end)

helpers.test("Spoken's public book functions come before Spoken Readables", function()
    reset()

    local entry = { title = "Die Chroniken", pages = { "Erste Seite", "Zweite Seite" } }
    local calls = {}
    local reading
    _G.Spoken = {
        IsCompatible = function(_, version)
            return version <= 1
        end,
        IsPartOn = function()
            return true
        end,
        FindBook = function(_, title, firstPage)
            calls.find = { title, firstPage }
            return title == "Die Chroniken" and 77 or nil
        end,
        ReadBookFrom = function(_, page, book)
            calls.read = { page, book }
            reading = book
            return 2
        end,
        IsReadingBook = function(_, book)
            return reading == book
        end,
        StopBook = function(_, book)
            calls.stop = book
            reading = nil
        end,
    }

    local available, pageID, bookID = BooksSpoken.Available(entry, 2)
    helpers.assertTrue(available)
    helpers.assertEqual(pageID, nil)
    helpers.assertEqual(bookID, 77)
    helpers.assertEqual(calls.find[2], "Erste Seite", "the first page picks the book")

    helpers.assertTrue(BooksSpoken.Read(entry, 2, "key"))
    helpers.assertEqual(calls.read[1], 2, "from the page")
    helpers.assertEqual(calls.read[2], 77)
    helpers.assertTrue(BooksSpoken.IsReading(entry, "key"))
    helpers.assertFalse(BooksSpoken.IsReading(entry, "other"))

    helpers.assertTrue(BooksSpoken.Stop(entry))
    helpers.assertEqual(calls.stop, 77)
    helpers.assertFalse(BooksSpoken.IsReading(entry, "key"))

    -- A writing the public functions do not know falls back to Spoken Readables.
    helpers.assertFalse(BooksSpoken.Available({ title = "Unbekannt", pages = { "x" } }, 1))

    -- Readables switched off in Spoken offers nothing.
    _G.Spoken.IsPartOn = function()
        return false
    end
    helpers.assertFalse(BooksSpoken.Available(entry, 1))
    _G.Spoken = nil
end)

helpers.test("Title status marks read writings by their name for tooltips", function()
    reset()
    ns.DataChanged()
    helpers.assertEqual(Books.TitleStatus("Die Chroniken"), nil)

    seed("Die Chroniken", { [1] = "Eins", [2] = "Zwei" }, 10, false)
    ns.DataChanged()
    helpers.assertEqual(Books.TitleStatus("die chroniken"), "partial")

    seed("Die Chroniken", { [1] = "Andere Ausgabe" }, 20)
    ns.DataChanged()
    helpers.assertEqual(Books.TitleStatus("Die Chroniken"), "complete")
    helpers.assertEqual(Books.TitleStatus(""), nil)
    helpers.assertEqual(Books.TitleStatus(nil), nil)
end)

-- 0-based offset of `needle` in the composed text, as the edit box reports it.
local function selectionOf(text, needle)
    local at = assert(text:find(needle, 1, true), needle)
    return at - 1, #needle
end

helpers.test("Composed text keeps the title, page headings and the place of every page", function()
    local entry = { title = "Buch", pages = { [1] = "Eins", [3] = "Drei" } }
    local text, segments = BookMarks.Compose(entry)

    helpers.assertTrue(text:find("^Buch\n\nEins\n\n%-%-%- ") ~= nil, "title and first page")
    helpers.assertTrue(text:find("Page not recorded.", 1, true) ~= nil, "missing page")
    helpers.assertEqual(#segments, 2, "only recorded pages")
    helpers.assertEqual(text:sub(segments[2].start + 1, segments[2].start + segments[2].length), "Drei")
end)

helpers.test("The highlighter marks, recolors and removes passages across pages", function()
    local entry = { title = "Buch", pages = { "Der Wolf heult laut.", "Im Wald wird es still." } }
    local text, segments = BookMarks.Compose(entry)

    local start, length = selectionOf(text, "Wolf")
    helpers.assertTrue(BookMarks.Apply(entry, segments, start, length, "red"), "marked")
    helpers.assertEqual(BookMarks.Decorate(entry, 1, Books.PageText(entry, 1)), "Der |cff9e1c12Wolf|r heult laut.")

    -- From "laut." over the page heading to "Im Wald": one part on each page.
    start = selectionOf(text, "laut.")
    local stop = select(2, text:find("Im Wald", 1, true))
    helpers.assertTrue(BookMarks.Apply(entry, segments, start, stop - start, "blue"), "across pages")
    helpers.assertEqual(entry.marks[2][1].text, "Im Wald", "second page part")
    helpers.assertEqual(BookMarks.Count(entry), 3)

    -- Marking inside a mark in another color splits it.
    start, length = selectionOf(text, "heult")
    BookMarks.Apply(entry, segments, start, length, "green")
    helpers.assertEqual(
        BookMarks.Decorate(entry, 1, Books.PageText(entry, 1)),
        "Der |cff9e1c12Wolf|r |cff17631fheult|r |cff1a3d99laut.|r"
    )

    start, length = selectionOf(text, "Wolf heult")
    BookMarks.Apply(entry, segments, start, length, nil)
    helpers.assertEqual(BookMarks.Decorate(entry, 1, Books.PageText(entry, 1)), "Der Wolf heult |cff1a3d99laut.|r")
    helpers.assertEqual(
        BookMarks.Passages(entry),
        "Buch\n\n--- Page 1 of 2 ---\n\nlaut.\n\n--- Page 2 of 2 ---\n\nIm Wald"
    )

    start, length = selectionOf(text, "Buch")
    helpers.assertFalse(BookMarks.Apply(entry, segments, start, length, "red"), "the title is no page")

    BookMarks.Apply(entry, segments, 0, #text, nil)
    helpers.assertEqual(entry.marks, nil, "no marks left")
    helpers.assertEqual(BookMarks.Passages(entry), nil)
end)

helpers.test("Marks follow their text when a page was recorded again", function()
    local entry = { title = "Buch", pages = { "Ein alter Satz." } }
    local text, segments = BookMarks.Compose(entry)
    local start, length = selectionOf(text, "alter")
    BookMarks.Apply(entry, segments, start, length, "violet")

    entry.pages[1] = "Neu: Ein alter Satz."
    helpers.assertEqual(BookMarks.Decorate(entry, 1, Books.PageText(entry, 1)), "Neu: Ein |cff6e1f80alter|r Satz.")

    entry.pages[1] = "Ganz anders."
    helpers.assertEqual(BookMarks.Count(entry), 0, "lost text is dropped")
    helpers.assertEqual(entry.marks, nil)
end)

helpers.test("A writing read from a bag item keeps the item and the quest it starts", function()
    reset()
    mock.playerPosition = { 0.451, 0.672 }
    mock.bags[0] = { [3] = { 4711, 1, 900 } }
    mock.hooks.UseContainerItem(0, 3)
    mock.OpenBook("Versiegelter Brief", { "Bringt dies nach Goldhain." })
    mock.RunTimers()
    mock.CloseBook()

    local entry = Books.Get(keyOf("Versiegelter Brief", "Bringt dies nach Goldhain."))
    helpers.assertEqual(entry.itemID, 4711)
    helpers.assertEqual(entry.startsQuest, 900)
    helpers.assertEqual(entry.spots, nil, "an item has no place of its own")

    mock.OpenBook("Gedenktafel", { "Hier ruhen die Helden." })
    mock.RunTimers()
    mock.CloseBook()
    local plaque = Books.Get(keyOf("Gedenktafel", "Hier ruhen die Helden."))
    helpers.assertEqual(plaque.itemID, nil, "the item counts only for the text it opened")
    helpers.assertEqual(plaque.spots, "1:451:672")
end)

helpers.test("A writing read in a dungeon keeps the instance", function()
    reset()
    mock.instanceType = "party"
    mock.instanceName = "Die Todesminen"
    mock.OpenBook("Zettel", { "Van Cleef war hier." })
    mock.RunTimers()
    mock.CloseBook()

    local entry = Books.Get(keyOf("Zettel", "Van Cleef war hier."))
    helpers.assertTrue(entry.instances["Die Todesminen"], "instance recorded")
    helpers.assertEqual(entry.spots, nil, "dungeons have no coordinates")
end)

helpers.test("Quests of a writing name what the item or object has to do with them", function()
    reset()
    ns.itemsDB.items[4711] = { f = 1, u = "300:1" }
    ns.charDB.quests[100] = { turnins = 0, i = 4711 }
    ns.charDB.quests[200] = { turnins = 0, p = "4711:1", g = 55, e = 66 }
    ns.charDB.quests[400] = { turnins = 1, items = "4711:1" }
    ns.charDB.quests[500] = { turnins = 0, gn = "Gedenktafel" }
    ns.charDB.quests[600] = { turnins = 0, en = "GEDENKTAFEL" }

    local rows = BookOrigins.Quests({ itemID = 4711, startsQuest = 100 })
    helpers.assertEqual(#rows, 4)
    helpers.assertEqual(rows[1].questID, 100)
    helpers.assertEqual(rows[1].role, "starts")
    helpers.assertEqual(rows[2].role, "provides")
    helpers.assertEqual(rows[3].role, "needs")
    helpers.assertEqual(rows[4].role, "rewards")

    rows = BookOrigins.Quests({ title = "Gedenktafel" })
    helpers.assertEqual(#rows, 2)
    helpers.assertEqual(rows[1].role, "starts")
    helpers.assertEqual(rows[2].role, "ends", "object names are compared normalized")
end)

helpers.test("Items handed over when a quest is accepted are kept with the quest", function()
    reset()
    mock.quest.questID = 700
    mock.bags[0] = { [1] = { 25, 2 } }
    ns.Services.QuestItems.Offered()
    mock.bags[0][1] = { 25, 3 }
    mock.bags[0][2] = 4711
    ns.Services.QuestItems.Accepted(700)
    mock.RunTimers()

    helpers.assertEqual(ns.Services.LootCodec.Decode(ns.charDB.quests[700].p)[4711], 1)
    helpers.assertEqual(ns.Services.LootCodec.Decode(ns.charDB.quests[700].p)[25], 1, "stacks count the gain")
    mock.quest.questID = 0
end)

helpers.test("Items handed over by a quest accepted without an offer window are kept", function()
    reset()
    mock.bags[0] = { [1] = { 25, 2 } }
    ns.Services.QuestItems.Accepted(702)
    mock.bags[0][2] = 4713
    mock.RunTimers()

    local handed = ns.Services.LootCodec.Decode(ns.charDB.quests[702].p)
    helpers.assertEqual(handed[4713], 1)
    helpers.assertEqual(handed[25], nil, "items already in the bags are not handed over")
end)

helpers.test("Items list the quests that handed them over and the quest they start", function()
    reset()
    mock.quest.questID = 701
    ns.itemsDB.items[4712] = { f = 0, n = "Versiegelter Brief" }
    mock.bags[0] = {}
    ns.Services.QuestItems.Offered(4712)
    helpers.assertEqual(ns.Services.Items.Get(4712).b, 701, "the offer window names the start item")
    helpers.assertEqual(ns.Services.QuestItems.Kind(4712), "starts")

    mock.bags[0][1] = 4712
    ns.Services.QuestItems.Accepted(701)
    mock.RunTimers()
    ns.DataChanged()

    local rows = ns.Services.Items.HandedOverBy(4712)
    helpers.assertEqual(#rows, 1)
    helpers.assertEqual(rows[1].questID, 701)
    helpers.assertEqual(rows[1].count, 1)
    mock.quest.questID = 0
end)

helpers.test("Books show a book icon, single-page documents a scroll", function()
    ns.Constants.icons = { books = "book", document = "scroll" }
    helpers.assertEqual(Books.Icon({ pages = { "Eins", "Zwei" } }), "book")
    helpers.assertEqual(Books.Icon({ pages = { "Eins" } }), "scroll")
    helpers.assertEqual(Books.Icon({ pages = {} }), "scroll", "nothing recorded yet")
end)
