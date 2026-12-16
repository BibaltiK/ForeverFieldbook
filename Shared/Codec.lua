local _, ns = ...

-- Turns saved data into text and back. Pure Lua without game API, so the format
-- is the same on every client and can be tested outside the game.
--
-- Format: `T` true, `F` false, `n<number>;`, `s<length>:<bytes>`, and tables as
-- `t` followed by key and value pairs and `e`. Strings carry their length, so
-- they need no escaping and the parser never evaluates code.
local Codec = ns.Codec

local MAX_DEPTH = 64

local function isFinite(value)
    return value == value and value ~= math.huge and value ~= -math.huge
end

local function writable(value)
    local kind = type(value)
    return kind == "string" or kind == "boolean" or kind == "table" or (kind == "number" and isFinite(value))
end

local write

-- Whole numbers use %.0f: the game's %d only takes 32-bit values, but
-- checksums and timestamps can be larger. Below 1e15 every integer is exact.
local function writeNumber(out, value)
    if value == math.floor(value) and value > -1e15 and value < 1e15 then
        out[#out + 1] = ("n%.0f;"):format(value)
    else
        out[#out + 1] = ("n%.17g;"):format(value)
    end
end

function write(out, value, depth)
    local kind = type(value)
    if kind == "string" then
        out[#out + 1] = "s" .. #value .. ":" .. value
    elseif kind == "number" then
        writeNumber(out, value)
    elseif kind == "boolean" then
        out[#out + 1] = value and "T" or "F"
    elseif depth < MAX_DEPTH then
        out[#out + 1] = "t"
        for key, item in pairs(value) do
            local keyKind = type(key)
            if (keyKind == "string" or (keyKind == "number" and isFinite(key))) and writable(item) then
                write(out, key, depth + 1)
                write(out, item, depth + 1)
            end
        end
        out[#out + 1] = "e"
    end
end

-- Text of a string, number, boolean or table. Functions and other values in a
-- table are left out.
function Codec.Serialize(value)
    if not writable(value) then
        return nil
    end

    local out = {}
    write(out, value, 0)
    return table.concat(out)
end

local read

-- Each reader returns the value and the position after it, or nil and a reason.
function read(text, position, depth)
    local tag = text:sub(position, position)
    if tag == "T" then
        return true, position + 1
    elseif tag == "F" then
        return false, position + 1
    elseif tag == "n" then
        local finish = text:find(";", position + 1, true)
        local number = finish and tonumber(text:sub(position + 1, finish - 1))
        if not number then
            return nil, "number"
        end
        return number, finish + 1
    elseif tag == "s" then
        local colon = text:find(":", position + 1, true)
        local length = colon and tonumber(text:sub(position + 1, colon - 1))
        if not length or length < 0 or colon + length > #text then
            return nil, "string"
        end
        return text:sub(colon + 1, colon + length), colon + length + 1
    elseif tag == "t" then
        if depth >= MAX_DEPTH then
            return nil, "depth"
        end

        local result = {}
        position = position + 1
        while text:sub(position, position) ~= "e" do
            if position > #text then
                return nil, "table"
            end

            local key, value
            key, position = read(text, position, depth + 1)
            if key == nil or type(key) == "boolean" then
                return nil, type(position) == "string" and position or "key"
            end
            value, position = read(text, position, depth + 1)
            if value == nil then
                return nil, position
            end
            result[key] = value
        end
        return result, position + 1
    end

    return nil, "tag"
end

-- The value of a text made by Serialize, or nil and a reason.
function Codec.Deserialize(text)
    if type(text) ~= "string" or text == "" then
        return nil, "empty"
    end

    local value, position = read(text, 1, 0)
    if value == nil then
        return nil, position
    end
    if position ~= #text + 1 then
        return nil, "trailing"
    end

    return value
end

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local encodeChars, decodeValues = {}, {}
for index = 1, #ALPHABET do
    local char = ALPHABET:sub(index, index)
    encodeChars[index - 1] = char
    decodeValues[char:byte()] = index - 1
end

-- Base64 for clients without C_EncodingUtil.
function Codec.EncodeBase64(text)
    local out = {}
    for index = 1, #text, 3 do
        local a, b, c = text:byte(index, index + 2)
        local value = a * 65536 + (b or 0) * 256 + (c or 0)
        out[#out + 1] = encodeChars[math.floor(value / 262144)]
            .. encodeChars[math.floor(value / 4096) % 64]
            .. (b and encodeChars[math.floor(value / 64) % 64] or "=")
            .. (c and encodeChars[value % 64] or "=")
    end

    return table.concat(out)
end

function Codec.DecodeBase64(text)
    text = text:gsub("=+$", "")
    if #text % 4 == 1 then
        return nil
    end

    local out = {}
    for index = 1, #text, 4 do
        local value, count = 0, 0
        for offset = 0, 3 do
            local byte = text:byte(index + offset)
            if byte then
                local digit = decodeValues[byte]
                if not digit then
                    return nil
                end
                value = value * 64 + digit
                count = count + 1
            else
                value = value * 64
            end
        end

        local a, b, c = math.floor(value / 65536), math.floor(value / 256) % 256, value % 256
        if count == 4 then
            out[#out + 1] = string.char(a, b, c)
        elseif count == 3 then
            out[#out + 1] = string.char(a, b)
        else
            out[#out + 1] = string.char(a)
        end
    end

    return table.concat(out)
end
