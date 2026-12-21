local _, ns = ...

-- Optional bridge to the stories the addon Spoken tells: a quest by its id, a
-- boss by its encounter id and an instance by its instance map id. Only
-- Spoken's public functions (API version 1) are called, each through pcall:
-- without Spoken, without a voice pack or with the story locked, nothing is
-- offered and nothing happens.
local SpokenStories = ns.Services.SpokenStories

local API_VERSION = 1

-- Spoken when it keeps the contract this file was written against.
local function player()
    local spoken = _G.Spoken
    if type(spoken) ~= "table" or type(spoken.IsCompatible) ~= "function" then
        return nil
    end

    local ok, compatible = pcall(spoken.IsCompatible, spoken, API_VERSION)
    if not ok or compatible ~= true then
        return nil
    end

    return spoken
end

local function call(method, ...)
    local spoken = player()
    local fn = spoken and spoken[method]
    if type(fn) ~= "function" then
        return nil
    end

    local ok, result = pcall(fn, spoken, ...)
    if not ok then
        return nil
    end

    return result
end

-- Spoken's public functions, for BooksSpoken.
SpokenStories.Call = call

function SpokenStories.Available()
    return player() ~= nil
end

-- Whether Spoken can tell the story `id` of `kind` ("quest", "boss" or "instance") now.
function SpokenStories.Can(kind, id)
    return type(id) == "number" and call("HasStory", kind, id) == true
end

function SpokenStories.IsPlaying(kind, id)
    return type(id) == "number" and call("IsPlayingStory", kind, id) == true
end

function SpokenStories.Stop(kind, id)
    return type(id) == "number" and call("StopStory", kind, id) == true
end

-- Plays the stories of `ids` in their order. Spoken puts a story right behind
-- the line that speaks, so the stories after the first are queued last first.
-- Returns how many were queued.
function SpokenStories.Play(kind, ids)
    local playable = {}
    for _, id in ipairs(ids) do
        if SpokenStories.Can(kind, id) then
            playable[#playable + 1] = id
        end
    end
    if #playable == 0 then
        return 0
    end

    local first = 1
    if call("GetNowPlaying") == nil then
        call("PlayStory", kind, playable[1])
        first = 2
    end
    for index = #playable, first, -1 do
        call("PlayStory", kind, playable[index])
    end

    return #playable
end
