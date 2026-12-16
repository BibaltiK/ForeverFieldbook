local _, ns = ...

-- Highlighter marks on the pages of a writing. A mark keeps its byte range on
-- the display text of its page and the marked text itself, so a page that was
-- recorded again finds the passage anew instead of marking the wrong words.
local BookMarks = ns.Services.BookMarks
local Books = ns.Services.Books
local L = ns.L

-- Ink colors that stay readable on the parchment of the page view. `label` is
-- the locale key of the name, looked up when shown.
BookMarks.COLORS = {
    { id = "red", label = "Red", hex = "9e1c12" },
    { id = "green", label = "Green", hex = "17631f" },
    { id = "blue", label = "Blue", hex = "1a3d99" },
    { id = "violet", label = "Violet", hex = "6e1f80" },
}

local hexByID = {}
for _, color in ipairs(BookMarks.COLORS) do
    hexByID[color.id] = color.hex
end

local function isBlank(text)
    return not text:find("%S")
end

local function byStart(a, b)
    return a.from < b.from
end

local function setMarks(entry, page, list)
    if #list > 0 then
        entry.marks = entry.marks or {}
        entry.marks[page] = list
        return
    end

    if entry.marks then
        entry.marks[page] = nil
        if next(entry.marks) == nil then
            entry.marks = nil
        end
    end
end

-- The valid marks of a page in reading order. Marks whose text moved are placed
-- again; marks whose text is gone are dropped.
local function pageMarks(entry, page, text)
    local list = entry.marks and entry.marks[page]
    if type(list) ~= "table" then
        return {}
    end

    local valid = {}
    for _, mark in ipairs(list) do
        if type(mark.text) == "string" and mark.text ~= "" then
            if not (mark.from and mark.to and text:sub(mark.from, mark.to) == mark.text) then
                local from = text:find(mark.text, 1, true)
                mark.from = from
                mark.to = from and from + #mark.text - 1
            end
            if mark.from then
                valid[#valid + 1] = mark
            end
        end
    end

    if #valid ~= #list then
        setMarks(entry, page, valid)
    end
    table.sort(valid, byStart)
    return valid
end

local function newMark(text, from, to, color)
    return { from = from, to = to, color = color, text = text:sub(from, to) }
end

-- Takes `from`..`to` out of the marks of a page and, with `color`, marks it anew.
local function applyRange(entry, page, text, from, to, color)
    local list = {}
    for _, mark in ipairs(pageMarks(entry, page, text)) do
        if mark.to < from or mark.from > to then
            list[#list + 1] = mark
        else
            if mark.from < from and not isBlank(text:sub(mark.from, from - 1)) then
                list[#list + 1] = newMark(text, mark.from, from - 1, mark.color)
            end
            if mark.to > to and not isBlank(text:sub(to + 1, mark.to)) then
                list[#list + 1] = newMark(text, to + 1, mark.to, mark.color)
            end
        end
    end

    if color then
        list[#list + 1] = newMark(text, from, to, color)
    end
    table.sort(list, byStart)
    setMarks(entry, page, list)
end

local function pageHeading(page, count)
    return "--- " .. L["Page %d of %d"]:format(page, count) .. " ---"
end

function BookMarks.Count(entry)
    if not entry or type(entry.marks) ~= "table" then
        return 0
    end

    local count = 0
    for page = 1, Books.PageCount(entry) do
        count = count + #pageMarks(entry, page, Books.PageText(entry, page))
    end

    return count
end

-- The display text of a page with its marks in colored ink.
function BookMarks.Decorate(entry, page, text)
    local marks = pageMarks(entry, page, text)
    if #marks == 0 then
        return text
    end

    local parts = {}
    local position = 1
    for _, mark in ipairs(marks) do
        local from = math.max(mark.from, position)
        if from <= mark.to then
            parts[#parts + 1] = text:sub(position, from - 1)
            parts[#parts + 1] = "|cff" .. (hexByID[mark.color] or BookMarks.COLORS[1].hex)
            parts[#parts + 1] = text:sub(from, mark.to)
            parts[#parts + 1] = "|r"
            position = mark.to + 1
        end
    end
    parts[#parts + 1] = text:sub(position)

    return table.concat(parts)
end

-- The whole writing as one text to copy: the title, then every page under its
-- heading. `segments` tells where each recorded page lies in it, as 0-based
-- byte offsets, so a selection in the text can be traced back to its pages.
function BookMarks.Compose(entry)
    local parts = { Books.Title(entry) }
    local segments = {}
    local length = #parts[1]
    local count = math.max(1, Books.PageCount(entry))

    local function add(text)
        parts[#parts + 1] = text
        length = length + #text
    end

    for page = 1, count do
        add(page > 1 and "\n\n" .. pageHeading(page, count) .. "\n\n" or "\n\n")

        local text = Books.PageText(entry, page)
        if text ~= "" then
            segments[#segments + 1] = { page = page, start = length, length = #text }
            add(text)
        else
            add(L["Page not recorded."])
        end
    end

    return table.concat(parts), segments
end

-- Marks the selection `start`, `length` of the composed text with `color`, or
-- takes the marks off it without one. Blanks at the edges of a page's part stay
-- unmarked. Returns true when the selection touched a recorded page.
function BookMarks.Apply(entry, segments, start, length, color)
    local stop = start + length
    local changed = false
    for _, segment in ipairs(segments) do
        local first = math.max(start, segment.start) - segment.start + 1
        local last = math.min(stop, segment.start + segment.length) - segment.start
        if first <= last then
            local text = Books.PageText(entry, segment.page)
            first = text:find("%S", first) or last + 1
            while last >= first and text:sub(last, last):find("%s") do
                last = last - 1
            end
            if first <= last then
                applyRange(entry, segment.page, text, first, last, color)
                changed = true
            end
        end
    end

    return changed
end

-- All marked passages as one text to copy, under the heading of their page.
-- Returns nil when nothing is marked.
function BookMarks.Passages(entry)
    local parts = {}
    local count = math.max(1, Books.PageCount(entry))
    for page = 1, count do
        local text = Books.PageText(entry, page)
        local marks = pageMarks(entry, page, text)
        if #marks > 0 and count > 1 then
            parts[#parts + 1] = pageHeading(page, count)
        end
        for _, mark in ipairs(marks) do
            parts[#parts + 1] = mark.text
        end
    end

    if #parts == 0 then
        return nil
    end

    return Books.Title(entry) .. "\n\n" .. table.concat(parts, "\n\n")
end
