local _, ns = ...

local frame = CreateFrame("Frame")
local handlers = {}
local debounces = {}
local changeCallbacks = {}
local clearCallbacks = {}

local function dispatch(event, ...)
    local list = handlers[event]
    if not list then
        return
    end

    for index = 1, #list do
        local entry = list[index]
        if entry then
            entry.fn(event, ...)
        end
    end
end

frame:SetScript("OnEvent", function(_, event, ...)
    dispatch(event, ...)
end)

function ns.On(event, owner, fn)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        frame:RegisterEvent(event)
    end

    list[#list + 1] = { owner = owner, fn = fn }
end

function ns.Off(owner)
    for _, list in pairs(handlers) do
        for index = #list, 1, -1 do
            if list[index].owner == owner then
                table.remove(list, index)
            end
        end
    end
end

-- Trailing debounce: every call re-arms the timer, so the callback only runs
-- once the key has been quiet for `delay` seconds, using the latest function.
function ns.Debounce(key, delay, fn)
    local entry = debounces[key]
    if not entry then
        entry = {}
        debounces[key] = entry
    end

    entry.fn = fn
    entry.version = (entry.version or 0) + 1
    local version = entry.version

    C_Timer.After(delay, function()
        local current = debounces[key]
        if not current or current.version ~= version then
            return
        end

        debounces[key] = nil
        current.fn()
    end)
end

function ns.OnDataChanged(owner, fn)
    changeCallbacks[#changeCallbacks + 1] = { owner = owner, fn = fn }
end

function ns.DataChanged()
    -- Sorted lists are dropped first, so no callback sorts with old ones.
    ns.Util.ForgetSorts()
    for index = 1, #changeCallbacks do
        local entry = changeCallbacks[index]
        if entry then
            entry.fn()
        end
    end
end

-- Records were deleted (reset, purge, replacing import). Services that only read
-- the player's current state on events, such as bags or the quest log, read it
-- again here instead of waiting for the next event or a reload.
function ns.OnDataCleared(owner, fn)
    clearCallbacks[#clearCallbacks + 1] = { owner = owner, fn = fn }
end

function ns.DataCleared()
    for index = 1, #clearCallbacks do
        local entry = clearCallbacks[index]
        if entry then
            entry.fn()
        end
    end
end
