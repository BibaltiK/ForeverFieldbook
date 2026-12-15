local helpers = ...

local mock = assert(loadfile(helpers.root .. "/tests/mocks/wow.lua"))()
mock.Install()

local ns = helpers.newNamespace()
helpers.loadFile("Core/Util.lua", ns)
helpers.loadFile("Core/Compat.lua", ns)
helpers.loadFile("Core/Events.lua", ns)
helpers.loadFile("Core/Database.lua", ns)
helpers.loadFile("Services/Search.lua", ns)

ns.db = {
    options = { captureAllPages = true, recording = { books = true } },
    filters = { books = "all" },
}
ns.charDB = { books = {} }
ns.recordScopes = { { character = true, bundle = ns.charDB } }
ns.L["Untitled"] = "Untitled"

helpers.loadFile("Services/Books.lua", ns)
helpers.loadFile("Services/BooksSpoken.lua", ns)

local Books = ns.Services.Books
local BooksSpoken = ns.Services.BooksSpoken

local function reset()
    wipe(ns.charDB.books)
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
