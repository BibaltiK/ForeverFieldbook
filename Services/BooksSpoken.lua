local _, ns = ...

-- Optional bridge to Spoken Readables. Nothing here is required for the library
-- to work: without the player addon every call stays silent and the read button
-- is simply not shown.
--
-- Spoken's public book functions come first (FindBook, ReadBookFrom,
-- IsReadingBook, StopBook). Writings they do not find, such as those only a
-- voice pack knows, are looked up in Spoken Readables itself.
local BooksSpoken = ns.Services.BooksSpoken
local SpokenStories = ns.Services.SpokenStories

local activeBookID
local activeKey
-- Whether the active book was started through Spoken's public functions.
local activePublic

-- The book Spoken's public functions know for `entry`, or nil.
local function publicBookID(entry)
    if SpokenStories.Call("IsPartOn", "readables") == false then
        return nil
    end

    local title = entry.title
    local firstPage = entry.pages and entry.pages[1]
    if type(title) ~= "string" or title == "" then
        return nil
    end

    return SpokenStories.Call("FindBook", title, type(firstPage) == "string" and firstPage or nil)
end

local function player()
    local value = _G.SpokenReadables
    if type(value) ~= "table" then
        return nil
    end

    return value
end

local function call(method, ...)
    local reader = player()
    if not reader or type(reader[method]) ~= "function" then
        return nil
    end

    local ok, first, second = pcall(reader[method], reader, ...)
    if not ok then
        return nil
    end

    return first, second
end

local function indexed(index, title, number, checksum)
    local byNumber = type(index) == "table" and index[title]
    local byChecksum = byNumber and byNumber[number]
    return byChecksum and byChecksum[checksum] or nil
end

-- Looks a page up in one index the way the player does for the page on screen:
-- by title, page number and checksum, then by a checksum no other page shares.
-- The "extra" tables hold the pages that only an audio pack knows.
local function findPage(index, title, number, checksum)
    return indexed(index.index, title, number, checksum)
        or (index.loose and index.loose[checksum])
        or indexed(index.extraIndex, title, number, checksum)
        or (index.extraLoose and index.extraLoose[checksum])
        or nil
end

local function findInPacks(packs, language, title, number, checksum)
    for _, pack in ipairs(packs) do
        if call("PackLanguage", pack) == language then
            local pageID = findPage(pack, title, number, checksum)
            if pageID then
                return pageID
            end
        end
    end

    return nil
end

-- The page's own text in the client's language. TitlePageOf only knows the
-- English texts, so on other clients the audio pack of that language answers.
local function exactPageID(title, number, text)
    local packs = call("GetAudioPacks")
    local language = call("GetClientLanguage")
    local corpus = call("Data")

    local checksums = {}
    for _, variant in ipairs({ text, (call("TokenedText", text)) }) do
        checksums[#checksums + 1] = call("ChecksumOf", variant)
        checksums[#checksums + 1] = call("MarkedChecksumOf", variant)
    end

    if type(packs) == "table" and language then
        for _, checksum in ipairs(checksums) do
            local pageID = findInPacks(packs, language, title, number, checksum)
            if pageID then
                return pageID
            end
        end
    end

    if type(corpus) == "table" then
        for _, checksum in ipairs(checksums) do
            local pageID = findPage(corpus, title, number, checksum)
            if pageID then
                return pageID
            end
        end
    end

    return nil
end

function BooksSpoken.PageID(entry, pageIndex)
    if not entry or not pageIndex then
        return nil
    end

    local title = entry.title
    if type(title) ~= "string" then
        title = ""
    end

    local text = entry.pages and entry.pages[pageIndex]
    if type(text) ~= "string" then
        text = ""
    end

    if text == "" then
        return nil
    end

    return exactPageID(title, pageIndex, text) or call("TitlePageOf", title, pageIndex, text)
end

function BooksSpoken.BookID(entry, pageIndex)
    local pageID = pageIndex and BooksSpoken.PageID(entry, pageIndex)
    if pageID then
        local bookID = call("PlaceOf", pageID)
        if bookID then
            return bookID, pageID
        end
    end

    local count = ns.Services.Books.PageCount(entry)
    for page = 1, count do
        local id = BooksSpoken.PageID(entry, page)
        if id then
            local bookID = call("PlaceOf", id)
            if bookID then
                return bookID, id
            end
        end
    end

    return nil
end

function BooksSpoken.Available(entry, pageIndex)
    if not entry then
        return false
    end

    local publicID = publicBookID(entry)
    if publicID then
        return true, nil, publicID, true
    end

    if call("PlayerAvailable") ~= true or call("IsPartOn") ~= true then
        return false
    end

    local pageID = BooksSpoken.PageID(entry, pageIndex)
    if not pageID then
        return false
    end

    -- The player's compendium is not asked: it does not list writings that only an
    -- audio pack knows, although they can be played.
    local bookID = call("PlaceOf", pageID)
    if not bookID then
        return false
    end

    if call("HasAudio", pageID) ~= true then
        return false
    end

    return true, pageID, bookID
end

function BooksSpoken.Read(entry, pageIndex, key)
    local available, pageID, bookID, public = BooksSpoken.Available(entry, pageIndex)
    if not available then
        return false
    end

    if public then
        local queued = SpokenStories.Call("ReadBookFrom", pageIndex or 1, bookID)
        if type(queued) ~= "number" or queued < 1 then
            return false
        end

        activeBookID = bookID
        activeKey = key
        activePublic = true
        return true
    end

    local reader = player()
    if not reader or type(reader.PlayFrom) ~= "function" then
        return false
    end

    local ok = pcall(reader.PlayFrom, reader, pageID, true, true)
    if ok then
        activeBookID = bookID
        activeKey = key
        activePublic = false
    end

    return ok
end

function BooksSpoken.Stop(entry)
    if activePublic and activeBookID then
        SpokenStories.Call("StopBook", activeBookID)
        activeBookID = nil
        activeKey = nil
        activePublic = nil
        return true
    end

    local bookID = activeBookID
    if not bookID and entry then
        bookID = BooksSpoken.BookID(entry)
    end

    local reader = player()
    if not bookID or not reader or type(reader.StopReading) ~= "function" then
        activeBookID = nil
        activeKey = nil
        return false
    end

    local ok = pcall(reader.StopReading, reader, bookID)
    if ok then
        activeBookID = nil
        activeKey = nil
    end

    return ok
end

function BooksSpoken.IsReading(entry, key)
    if not activeBookID then
        return false
    end

    if activePublic then
        if SpokenStories.Call("IsReadingBook", activeBookID) ~= true then
            activeBookID = nil
            activeKey = nil
            activePublic = nil
            return false
        end
        if not entry then
            return false
        end
        return key == nil or activeKey == key
    end

    local reader = player()
    if reader and type(reader.IsNarrating) == "function" then
        local ok, narrating = pcall(reader.IsNarrating, reader, activeBookID)
        if ok and narrating ~= true then
            activeBookID = nil
            activeKey = nil
            return false
        end
    end

    if not entry then
        return false
    end

    if key then
        return activeKey == key
    end

    return true
end
