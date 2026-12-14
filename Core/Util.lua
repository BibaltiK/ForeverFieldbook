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

-- Lowercase and fold diacritics so search stays accent-insensitive. The pattern
-- matches complete UTF-8 code points; FOLD only contains the accented ones.
function Util.Normalize(text)
    if type(text) ~= "string" then
        return ""
    end

    return (text:lower():gsub("[%z\1-\127\194-\244][\128-\191]*", FOLD))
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
