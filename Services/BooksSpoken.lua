local _, ns = ...

-- Optional bridge to Spoken Readables. Nothing here is required for the library
-- to work: without the player addon every call stays silent and the read button
-- is simply not shown.
local BooksSpoken = ns.Services.BooksSpoken

local activeBookID
local activeKey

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

    return call("TitlePageOf", title, pageIndex, text)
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

    if call("PlayerAvailable") ~= true or call("IsPartOn") ~= true then
        return false
    end

    local pageID = BooksSpoken.PageID(entry, pageIndex)
    if not pageID then
        return false
    end

    local bookID = call("PlaceOf", pageID)
    if not bookID or call("CompendiumHas", bookID) ~= true then
        return false
    end

    if call("HasAudio", pageID) ~= true then
        return false
    end

    return true, pageID, bookID
end

function BooksSpoken.Read(entry, pageIndex, key)
    local available, pageID, bookID = BooksSpoken.Available(entry, pageIndex)
    if not available then
        return false
    end

    local reader = player()
    if not reader or type(reader.PlayFrom) ~= "function" then
        return false
    end

    local ok = pcall(reader.PlayFrom, reader, pageID, true, true)
    if ok then
        activeBookID = bookID
        activeKey = key
    end

    return ok
end

function BooksSpoken.Stop(entry)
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
