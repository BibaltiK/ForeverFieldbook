local _, ns = ...

local Util = ns.Util

local FOLD = {
    ["ä"] = "a",
    ["Ä"] = "a",
    ["ö"] = "o",
    ["Ö"] = "o",
    ["ü"] = "u",
    ["Ü"] = "u",
    ["ß"] = "ss",
    ["á"] = "a",
    ["Á"] = "a",
    ["à"] = "a",
    ["À"] = "a",
    ["â"] = "a",
    ["Â"] = "a",
    ["å"] = "a",
    ["Å"] = "a",
    ["é"] = "e",
    ["É"] = "e",
    ["è"] = "e",
    ["È"] = "e",
    ["ê"] = "e",
    ["Ê"] = "e",
    ["í"] = "i",
    ["Í"] = "i",
    ["ì"] = "i",
    ["Ì"] = "i",
    ["î"] = "i",
    ["Î"] = "i",
    ["ó"] = "o",
    ["Ó"] = "o",
    ["ò"] = "o",
    ["Ò"] = "o",
    ["ô"] = "o",
    ["Ô"] = "o",
    ["ú"] = "u",
    ["Ú"] = "u",
    ["ù"] = "u",
    ["Ù"] = "u",
    ["û"] = "u",
    ["Û"] = "u",
    ["ç"] = "c",
    ["Ç"] = "c",
    ["ñ"] = "n",
    ["Ñ"] = "n",
}

function Util.Clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end

    if value > maxValue then
        return maxValue
    end

    return value
end

local function playerValue(value)
    if type(value) ~= "string" or ns.Compat.IsSecret(value) or value == "" then
        return nil
    end

    return value
end

-- Replaces `token` with `value` when the client gives it.
local function fill(text, token, value)
    if not value then
        return text
    end

    return (text:gsub(token, function()
        return value
    end))
end

-- Fills the game's reader tokens: $N name, $C class, $R race, and $G by the
-- reader's sex, written $Gmale:female; in quests and $Gmale;female; in letters
-- and books.
function Util.FillPlayerTokens(text)
    if type(text) ~= "string" or not text:find("$", 1, true) then
        return text
    end

    local female = UnitSex("player") == 3
    text = text:gsub("%$[Gg]%s*([^:;]*)[:;]([^;]*);", function(male, other)
        return female and other or male
    end)
    text = fill(text, "%$[Nn]", playerValue(UnitName("player")))
    text = fill(text, "%$[Cc]", playerValue((UnitClass("player"))))
    return fill(text, "%$[Rr]", playerValue((UnitRace("player"))))
end

function Util.Trim(text)
    if type(text) ~= "string" then
        return ""
    end

    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Follows the 12/24-hour setting of the game clock.
local function formatClock(timestamp)
    local parts = date("*t", timestamp)
    return GameTime_GetFormattedTime(parts.hour, parts.min, true)
end

Util.FormatClock = formatClock

local MONTHS = {
    "MONTH_JANUARY",
    "MONTH_FEBRUARY",
    "MONTH_MARCH",
    "MONTH_APRIL",
    "MONTH_MAY",
    "MONTH_JUNE",
    "MONTH_JULY",
    "MONTH_AUGUST",
    "MONTH_SEPTEMBER",
    "MONTH_OCTOBER",
    "MONTH_NOVEMBER",
    "MONTH_DECEMBER",
}

-- Indexed like the `wday` field of date("*t"), which starts on Sunday.
local WEEKDAYS = {
    "WEEKDAY_SUNDAY",
    "WEEKDAY_MONDAY",
    "WEEKDAY_TUESDAY",
    "WEEKDAY_WEDNESDAY",
    "WEEKDAY_THURSDAY",
    "WEEKDAY_FRIDAY",
    "WEEKDAY_SATURDAY",
}

-- Midnight of the day of `timestamp`, moved by `offset` days.
function Util.StartOfDay(timestamp, offset)
    local parts = date("*t", timestamp)
    return time({ year = parts.year, month = parts.month, day = parts.day + (offset or 0), hour = 0 })
end

-- A date as it is typed into a date field, in the order of the locale.
function Util.FormatDateInput(timestamp)
    local parts = date("*t", timestamp)
    local pattern = ns.L["mm/dd/yyyy"]:gsub("yyyy", tostring(parts.year))
    pattern = pattern:gsub("mm", ("%02d"):format(parts.month)):gsub("dd", ("%02d"):format(parts.day))
    return pattern
end

local function dayOf(year, month, day)
    year, month, day = tonumber(year), tonumber(month), tonumber(day)
    if not year or not month or not day or month < 1 or month > 12 or day < 1 or day > 31 then
        return nil
    end
    if year < 100 then
        year = year + 2000
    end

    local timestamp = time({ year = year, month = month, day = day, hour = 0 })
    -- Days such as February 30 move to another month and are rejected.
    return date("*t", timestamp).day == day and timestamp or nil
end

-- Reads a typed date: 15.12.2026 or 15.12., 12/15/2026 or 12/15, or 2026-12-15.
-- Without a year the current one is used. Returns midnight of that day or nil.
function Util.ParseDate(text)
    text = Util.Trim(text)
    local year = date("*t").year
    local day, month, typedYear = text:match("^(%d%d?)%.(%d%d?)%.(%d*)$")
    if day then
        return dayOf(typedYear ~= "" and typedYear or year, month, day)
    end

    month, day, typedYear = text:match("^(%d%d?)/(%d%d?)/?(%d*)$")
    if month then
        return dayOf(typedYear ~= "" and typedYear or year, month, day)
    end

    typedYear, month, day = text:match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$")
    return typedYear and dayOf(typedYear, month, day) or nil
end

-- Month and year in the words of the client, such as "December 2026".
function Util.FormatMonth(timestamp)
    local parts = date("*t", timestamp)
    return (_G[MONTHS[parts.month]] or tostring(parts.month)) .. " " .. parts.year
end

-- The weekday and the date, such as "Tuesday, 12/15/2026".
function Util.FormatDay(timestamp)
    local parts = date("*t", timestamp)
    local day = FormatShortDate(parts.day, parts.month, parts.year)
    local weekday = _G[WEEKDAYS[parts.wday]]
    return weekday and (weekday .. ", " .. day) or day
end

-- The client's own short date format decides the order and separators.
-- The year is optional in FormatShortDate, although its annotation requires it.
function Util.FormatTime(timestamp, withoutYear)
    if not timestamp then
        return ""
    end

    local parts = date("*t", timestamp)
    ---@diagnostic disable-next-line: missing-parameter
    local day = withoutYear and FormatShortDate(parts.day, parts.month)
        or FormatShortDate(parts.day, parts.month, parts.year)
    return day .. " " .. formatClock(timestamp)
end

-- Names today and yesterday instead of their date.
function Util.FormatRecentTime(timestamp)
    if not timestamp then
        return ""
    end

    local now = time()
    local day = date("%Y%m%d", timestamp)
    if day == date("%Y%m%d", now) then
        return ns.L["Today"] .. " " .. formatClock(timestamp)
    elseif day == date("%Y%m%d", now - 86400) then
        return ns.L["Yesterday"] .. " " .. formatClock(timestamp)
    end

    return Util.FormatTime(timestamp)
end

-- Turns a format string of the client such as "Discovered: %s" into a pattern
-- that captures its text.
function Util.FormatPattern(format)
    if type(format) ~= "string" then
        return nil
    end

    -- Placeholders such as %s or %1$s are swapped for markers before escaping.
    local pattern = format:gsub("%%%%", "\003"):gsub("%%%d*%$?s", "\001"):gsub("%%%d*%$?d", "\002")
    pattern = pattern:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    pattern = pattern:gsub("\001", "(.+)"):gsub("\002", "%%d+"):gsub("\003", "%%%%")
    return "^" .. pattern .. "$"
end

-- A span of time in its two largest units, such as "2 d 5 h" or "12 min".
function Util.FormatDuration(seconds)
    local L = ns.L
    seconds = math.max(0, math.floor(seconds or 0))
    local days = math.floor(seconds / 86400)
    local hours = math.floor(seconds % 86400 / 3600)
    local minutes = math.floor(seconds % 3600 / 60)
    if days > 0 then
        return hours > 0 and L["%d d %d h"]:format(days, hours) or L["%d d"]:format(days)
    elseif hours > 0 then
        return minutes > 0 and L["%d h %d min"]:format(hours, minutes) or L["%d h"]:format(hours)
    end

    return L["%d min"]:format(math.max(1, minutes))
end

-- Lowercase and fold diacritics so search stays accent-insensitive. The pattern
-- matches complete UTF-8 code points; FOLD only contains the accented ones.
-- Searches normalize the names of every record on each keystroke, so results
-- for names are kept until there are too many of them. Long texts such as note
-- bodies are not kept.
local MAX_NORMALIZED = 20000
local MAX_KEPT_LENGTH = 120
local normalized, normalizedCount = {}, 0

function Util.Normalize(text)
    if type(text) ~= "string" then
        return ""
    end

    local result = normalized[text]
    if result then
        return result
    end

    result = text:lower():gsub("[%z\1-\127\194-\244][\128-\191]*", FOLD)
    if #text > MAX_KEPT_LENGTH then
        return result
    end
    if normalizedCount >= MAX_NORMALIZED then
        wipe(normalized)
        normalizedCount = 0
    end
    normalized[text] = result
    normalizedCount = normalizedCount + 1
    return result
end

-- Sorted key lists of large stores, kept until the records change, because
-- every list rebuild would sort thousands of records again. ns.DataChanged
-- forgets them; a changed number of records does as well. `id` names the store
-- and order; `sort(out)` fills `out` with the keys of `store` in order. The
-- result is copied into `out`.
local sortedLists, sortedStores = {}, {}

function Util.CachedSort(id, store, out, sort)
    wipe(out)
    local count = 0
    for _ in pairs(store) do
        count = count + 1
    end

    local sorted = sortedLists[id]
    if not sorted or sortedStores[id] ~= store or #sorted ~= count then
        sorted = sort({})
        sortedLists[id], sortedStores[id] = sorted, store
    end

    for index = 1, #sorted do
        out[index] = sorted[index]
    end

    return out
end

function Util.ForgetSorts()
    wipe(sortedLists)
    wipe(sortedStores)
end

function Util.Split(text, separator)
    local parts = {}
    if type(text) ~= "string" then
        return parts
    end

    local pattern = "([^%" .. (separator or ",") .. "]+)"
    for token in text:gmatch(pattern) do
        parts[#parts + 1] = Util.Trim(token)
    end

    return parts
end

-- Joins the known parts of a description and skips missing ones (nil, false or
-- empty). Returns nil when nothing is known.
function Util.JoinParts(...)
    local text
    for index = 1, select("#", ...) do
        local part = select(index, ...)
        if part and part ~= "" then
            text = text and (text .. "  ·  " .. part) or part
        end
    end

    return text
end

function Util.ParseItemID(text)
    if type(text) == "number" then
        return text
    end

    if type(text) ~= "string" then
        return nil
    end

    local itemID = text:match("[Ii]tem:(%d+)") or text:match("^(%d+)$")
    return itemID and tonumber(itemID) or nil
end

-- Inserts the highest scored records into `out` as { id, score, record }, best
-- first and capped at `limit`. Records without a positive score are skipped.
-- `out` is not wiped, so several stores can be merged into one ranking.
---@param out table
---@param records table?
---@param limit number
---@param scoreOf fun(record: any, id: any): number?
---@return table
function Util.CollectTop(out, records, limit, scoreOf)
    if not records then
        return out
    end

    for id, record in pairs(records) do
        local score = scoreOf(record, id) or 0
        if score > 0 then
            local position = #out + 1
            while position > 1 do
                local other = out[position - 1]
                -- Equal scores fall back to the id, so the order is stable.
                if other.score > score or (other.score == score and other.id < id) then
                    break
                end
                position = position - 1
            end

            if position <= limit then
                table.insert(out, position, { id = id, score = score, record = record })
                out[limit + 1] = nil
            end
        end
    end

    return out
end
