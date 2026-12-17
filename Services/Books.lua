local _, ns = ...

-- Writings are recorded only from the text frame the player opened. The first
-- page's checksum and the normalized title identify a writing, so a book that is
-- opened again updates the same entry instead of creating a duplicate.
local Books = ns.Services.Books
local BookOrigins = ns.Services.BookOrigins
local Compat = ns.Compat
local Search = ns.Services.Search

local MAX_PAGES = 255
local NAV_DELAY = 0.1
local NAV_TIMEOUT = 3

local session
local finalize

local function store()
    return ns.charDB and ns.charDB.books
end

-- djb2 over the raw page text. The hash is kept below 2^32 so Lua 5.1's doubles
-- stay exact for the whole string.
local function checksum(text)
    if type(text) ~= "string" then
        text = ""
    end

    local hash = 5381
    for index = 1, #text do
        hash = (hash * 33 + text:byte(index)) % 4294967296
    end

    return hash
end

local function playerName()
    local name = UnitName("player")
    if type(name) ~= "string" or Compat.IsSecret(name) then
        return nil
    end

    return name
end

-- Some writings are HTML pages. Only their line breaks are kept. Other texts can
-- contain angle brackets of their own, so they are left alone.
local function stripMarkup(text)
    if not text:find("^%s*<[Hh][Tt][Mm][Ll]") then
        return text
    end

    text = text:gsub("%s+", " ")
    text = text:gsub("<[Bb][Rr]%s*/?>", "\n")
    text = text:gsub("</[Pp]>", "\n"):gsub("</[Hh]%d>", "\n\n")
    text = text:gsub("<[^>]*>", ""):gsub("\n +", "\n")
    return ns.Util.Trim(text)
end

-- $B and |n are the client's line breaks; $N is the reader's name.
local function displayText(text)
    if type(text) ~= "string" then
        return ""
    end

    text = stripMarkup(text)
    text = text:gsub("\r\n?", "\n")
    text = text:gsub("%$[Bb]", "\n")
    text = text:gsub("|n", "\n")

    local name = playerName()
    if name then
        text = text:gsub("%$[Nn]", function()
            return name
        end)
    end

    return text
end

function Books.KeyOf(title, firstText)
    local titleKey = ns.Util.Normalize(title or "")
    return titleKey .. "|" .. tostring(checksum(firstText))
end

function Books.PageCount(entry)
    if not entry or type(entry.pages) ~= "table" then
        return 0
    end

    local maxPage = 0
    for page in pairs(entry.pages) do
        if type(page) == "number" and page > maxPage then
            maxPage = page
        end
    end

    return maxPage
end

-- A book for writings with several pages, a scroll for single-page documents,
-- as the library's filter tells them apart.
function Books.Icon(entry)
    if Books.PageCount(entry) > 1 then
        return ns.Constants.icons.books
    end

    return ns.Constants.icons.document
end

function Books.PageText(entry, page)
    local raw = entry and entry.pages and entry.pages[page]
    return displayText(raw)
end

local function entryTitle(title)
    if type(title) ~= "string" or title == "" then
        return ns.L["Untitled"]
    end

    return title
end

function Books.Title(entry)
    return displayText(entryTitle(entry and entry.title))
end

local function contiguous(entry)
    local count = Books.PageCount(entry)
    if count < 1 then
        return false
    end

    for page = 1, count do
        if type(entry.pages[page]) ~= "string" then
            return false
        end
    end

    return true
end

local function isComplete(entry)
    return entry ~= nil and entry.finished == true and contiguous(entry)
end

-- Pages are only skipped when every scope already holds the complete writing.
local function completeInEveryScope(key)
    if not ns.recordScopes then
        return false
    end

    for _, scope in ipairs(ns.recordScopes) do
        if not isComplete(scope.bundle.books[key]) then
            return false
        end
    end

    return true
end

function Books.Get(key)
    local books = store()
    return books and key and books[key] or nil
end

function Books.Count()
    local books = store()
    if not books then
        return 0
    end

    local count = 0
    for _ in pairs(books) do
        count = count + 1
    end

    return count
end

function Books.Forget(key)
    local books = store()
    if not books or not key or not books[key] then
        return false
    end

    books[key] = nil
    ns.DataChanged()
    return true
end

function Books.ForgetAll()
    local books = store()
    if not books then
        return false
    end

    wipe(books)
    ns.DataChanged()
    return true
end

local function titleKeyOf(entry)
    local titleKey = entry and entry.titleKey
    if type(titleKey) == "string" and titleKey ~= "" then
        return titleKey
    end

    return ns.Util.Normalize(entry and entry.title or "")
end

-- Tooltips only know a writing's name, so its state is looked up by the
-- normalized title. The index is built on demand and dropped on every change.
local titleIndex

local function buildTitleIndex()
    local books = store()
    if not books then
        return nil
    end

    titleIndex = {}
    for _, entry in pairs(books) do
        local titleKey = titleKeyOf(entry)
        if titleKey ~= "" then
            if isComplete(entry) then
                titleIndex[titleKey] = "complete"
            elseif not titleIndex[titleKey] then
                titleIndex[titleKey] = "partial"
            end
        end
    end

    return titleIndex
end

local function dropTitleIndex()
    titleIndex = nil
end

ns.OnDataChanged(Books, dropTitleIndex)
ns.OnDataCleared(Books, dropTitleIndex)

-- Returns "complete" when a writing of that title is fully recorded, "partial"
-- when one was read but misses pages, and nil when none was read.
function Books.TitleStatus(title)
    if type(title) ~= "string" or title == "" then
        return nil
    end

    local index = titleIndex or buildTitleIndex()
    return index and index[ns.Util.Normalize(title)] or nil
end

local function matchesFilter(entry, filter)
    local count = Books.PageCount(entry)
    if filter == "books" then
        return count > 1
    elseif filter == "pages" then
        return count <= 1
    elseif filter == "partial" then
        return entry ~= nil and entry.partial == true
    end

    return true
end

-- `sortMode` is "name" (default) or "newest", the last read writing first.
function Books.SortedKeys(filter, out, sortMode)
    out = out or {}
    wipe(out)

    local books = store()
    if not books then
        return out
    end

    for key, entry in pairs(books) do
        if matchesFilter(entry, filter) then
            out[#out + 1] = key
        end
    end

    if sortMode == "newest" then
        table.sort(out, function(left, right)
            local leftEntry, rightEntry = books[left], books[right]
            local leftRead = (leftEntry and leftEntry.lastRead) or 0
            local rightRead = (rightEntry and rightEntry.lastRead) or 0
            if leftRead ~= rightRead then
                return leftRead > rightRead
            end

            return titleKeyOf(leftEntry) < titleKeyOf(rightEntry)
        end)
    else
        table.sort(out, function(left, right)
            local leftKey, rightKey = titleKeyOf(books[left]), titleKeyOf(books[right])
            if leftKey ~= rightKey then
                return leftKey < rightKey
            end

            return left < right
        end)
    end

    return out
end

function Books.Matches(entry, needle)
    if not entry then
        return false
    end

    if Search.Matches(entry.title, needle) then
        return true
    end

    local count = Books.PageCount(entry)
    for page = 1, count do
        local text = displayText(entry.pages[page])
        if text ~= "" and Search.Matches(text, needle) then
            return true
        end
    end

    return false
end

local function readTitle()
    local title = ItemTextGetItem and ItemTextGetItem()
    if title == nil or Compat.IsSecret(title) or type(title) ~= "string" then
        return nil
    end

    return title
end

local function readPage()
    local page = ItemTextGetPage and ItemTextGetPage()
    if page == nil or Compat.IsSecret(page) then
        return nil
    end

    page = tonumber(page)
    if not page or page < 1 or page > MAX_PAGES then
        return nil
    end

    return math.floor(page)
end

local function readText()
    local text = ItemTextGetText and ItemTextGetText()
    if text == nil or Compat.IsSecret(text) or type(text) ~= "string" then
        return nil
    end

    return text
end

local function hasNextPage()
    local value = ItemTextHasNextPage and ItemTextHasNextPage()
    if value == nil or Compat.IsSecret(value) then
        return false
    end

    return value == true or value == 1
end

local function duiVisible()
    local frame = _G.DUIBookFrame
    if not frame or type(frame.IsShown) ~= "function" then
        return false
    end

    local ok, shown = pcall(frame.IsShown, frame)
    return ok and shown == true
end

-- ItemTextFrame also serves mail. A creator is a player name, and only mail has
-- one; a visible MailFrame catches letters without a creator.
local function isMail()
    local mail = _G.MailFrame
    if mail and type(mail.IsShown) == "function" then
        local ok, shown = pcall(mail.IsShown, mail)
        if ok and shown == true then
            return true
        end
    end

    local creator = ItemTextGetCreator and ItemTextGetCreator()
    if creator ~= nil and not Compat.IsSecret(creator) then
        return true
    end

    local spoken = _G.SpokenReadables
    if spoken and type(spoken.IsMail) == "function" then
        local ok, mailText = pcall(spoken.IsMail, spoken)
        if ok and mailText == true then
            return true
        end
    end

    return false
end

local function captureAll()
    return ns.db ~= nil and ns.db.options.captureAllPages == true
end

local function after(delay, expected, fn)
    C_Timer.After(delay, function()
        if session == expected and expected.active then
            fn(expected)
        end
    end)
end

local function hasGaps(current)
    local maxPage = 0
    for page in pairs(current.pages) do
        if page > maxPage then
            maxPage = page
        end
    end

    if maxPage < 1 then
        return true
    end

    for page = 1, maxPage do
        if type(current.pages[page]) ~= "string" then
            return true
        end
    end

    return false
end

local requestNext
local settle
local rewind

settle = function(current)
    if not current.active or current.settled then
        return
    end

    current.settled = true
    if current.reachedEnd and hasGaps(current) and not current.rewound and captureAll() and not duiVisible() then
        current.rewound = true
        current.rewinding = true
        rewind(current)
    end
end

requestNext = function(current)
    if not current.active or current.navigating or current.rewinding then
        return
    end

    if current.reachedEnd or current.stalled or current.skipNavigation then
        return
    end

    if not captureAll() or duiVisible() then
        return
    end

    if not hasNextPage() then
        current.reachedEnd = true
        settle(current)
        return
    end

    current.navigating = true
    after(NAV_DELAY, current, function(step)
        if not step.active or not step.navigating then
            return
        end

        if duiVisible() or not captureAll() then
            step.navigating = false
            return
        end

        local mark = step.page
        ItemTextNextPage()

        after(NAV_TIMEOUT, step, function(timed)
            if not timed.active or timed.navigating == false or timed.page ~= mark then
                return
            end

            if timed.navRetried then
                timed.navigating = false
                timed.stalled = true
                settle(timed)
                return
            end

            if duiVisible() or not captureAll() then
                timed.navigating = false
                settle(timed)
                return
            end

            timed.navRetried = true
            if hasNextPage() then
                ItemTextNextPage()
                after(NAV_TIMEOUT, timed, function(waiting)
                    if waiting.active and waiting.page == mark then
                        waiting.navigating = false
                        waiting.stalled = true
                        settle(waiting)
                    end
                end)
            else
                timed.navigating = false
                timed.reachedEnd = true
                settle(timed)
            end
        end)
    end)
end

-- One return to page one fills pages that the forward pass skipped. A second
-- gap is kept, and the entry is marked partial.
rewind = function(current)
    if not current.active or not current.rewinding then
        return
    end

    if duiVisible() then
        current.rewinding = false
        return
    end

    local page = readPage()
    if not page or page <= 1 then
        current.rewinding = false
        requestNext(current)
        return
    end

    ItemTextPrevPage()

    after(NAV_DELAY, current, function(step)
        if not step.active or not step.rewinding then
            return
        end

        local now = readPage()
        if not now or now >= page then
            step.rewinding = false
            return
        end

        rewind(step)
    end)
end

local function onReady(current)
    if isMail() then
        session = nil
        current.active = false
        return
    end

    local page = readPage()
    if not page then
        return
    end

    local text = readText()
    current.gotReady = true
    current.navigating = false
    current.navRetried = false
    current.page = page
    if text ~= nil then
        current.pages[page] = text
    end

    if not current.title then
        current.title = readTitle()
    end

    if not current.mapID then
        current.mapID = Compat.CurrentMapID()
    end

    if page == 1 and text ~= nil then
        current.key = Books.KeyOf(entryTitle(current.title), text)
        if completeInEveryScope(current.key) then
            current.skipNavigation = true
        end
    end

    if not hasNextPage() then
        current.reachedEnd = true
    end

    if current.rewinding then
        return
    end

    if captureAll() and not duiVisible() and not current.skipNavigation then
        if current.reachedEnd then
            settle(current)
        else
            requestNext(current)
        end
    end
end

local function writeSession(books, key, title, first, current, now, who, mapID)
    local entry = books[key]
    if not entry then
        entry = {
            title = title,
            titleKey = ns.Util.Normalize(title),
            checksum = checksum(first),
            pages = {},
            reads = 0,
            firstRead = now,
            firstReadBy = who,
            maps = {},
            finished = false,
            partial = true,
        }
        books[key] = entry
    end

    entry.title = title
    entry.titleKey = ns.Util.Normalize(title)
    entry.checksum = checksum(first)
    entry.reads = (entry.reads or 0) + 1
    entry.lastRead = now
    entry.lastReadBy = who

    for page, text in pairs(current.pages) do
        if type(page) == "number" and page >= 1 and page <= MAX_PAGES and type(text) == "string" then
            entry.pages[page] = text
        end
    end

    if current.reachedEnd then
        entry.finished = true
    end

    if mapID then
        entry.maps[mapID] = true
    end

    BookOrigins.Store(entry, current.origin)
    entry.partial = not (entry.finished == true and contiguous(entry))
end

local function saveSession(current)
    if not current or not current.gotReady or not ns.IsRecording("books") then
        return
    end

    local title = entryTitle(current.title)

    local first = current.pages[1]
    if type(first) ~= "string" then
        first = current.pages[current.page]
    end
    if type(first) ~= "string" then
        return
    end

    local key = Books.KeyOf(title, first)
    local now = time()
    local who = Compat.PlayerFullName()
    local mapID = current.mapID or Compat.CurrentMapID()
    for _, scope in ipairs(ns.recordScopes) do
        writeSession(scope.bundle.books, key, title, first, current, now, who, mapID)
    end

    ns.DataChanged()
end

finalize = function()
    local current = session
    if not current then
        return
    end

    session = nil
    current.active = false
    saveSession(current)
end

local function newSession()
    return { active = true, pages = {}, page = 0, origin = BookOrigins.Capture(readTitle()) }
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ITEM_TEXT_BEGIN")
frame:RegisterEvent("ITEM_TEXT_READY")
frame:RegisterEvent("ITEM_TEXT_CLOSED")

frame:SetScript("OnEvent", function(_, event)
    if event == "ITEM_TEXT_BEGIN" then
        finalize()
        if not isMail() and ns.IsRecording("books") then
            session = newSession()
        end
        return
    end

    if event == "ITEM_TEXT_READY" then
        local current = session
        if not current or not current.active then
            if isMail() or not ns.IsRecording("books") then
                return
            end

            current = newSession()
            session = current
        end

        onReady(current)
        return
    end

    if event == "ITEM_TEXT_CLOSED" then
        finalize()
    end
end)

local function lastReadAt(entry)
    return entry.lastRead
end

function Books.Newest(limit)
    return ns.Util.CollectTop({}, store(), limit, lastReadAt)
end
