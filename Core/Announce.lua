local _, ns = ...

-- Chat feedback, formatted as "FFB: [action]: details". Messages raised in the
-- same burst are printed together after a short delay. Debug messages only
-- print while the account-wide debug mode is enabled.
local queue = {}

ns.ChatColors = {
    item = "1eff00",
    creature = "4fc3f7",
    kill = "ff5555",
    loot = "ff9d00",
    merchant = "ffd100",
    quest = "c79cff",
    rare = "a6ccf2",
    chronicle = "e6c47a",
    goal = "ffd700",
    muted = "9d9d9d",
}

local function flush()
    for index = 1, #queue do
        print(queue[index])
    end

    wipe(queue)
end

local function enqueue(action, details, color)
    queue[#queue + 1] = ("|cffd4af6bFFB:|r [|cff%s%s|r]: %s"):format(color or ns.ChatColors.creature, action, details)
    ns.Debounce("announce", 0.2, flush)
end

function ns.Announce(action, details, color)
    if not action or not details then
        return
    end

    enqueue(action, details, color)
end

function ns.Debug(action, details, color)
    if not action or not details or not ns.db or not ns.db.options.debug then
        return
    end

    enqueue(action, details, color or ns.ChatColors.muted)
end

-- Time measurements, shown while the option "Timing" is on.
function ns.Timing(details)
    if not ns.db or not ns.db.options.timing then
        return
    end

    enqueue(ns.L["Timing"], details, ns.ChatColors.muted)
end

function ns.ToggleTiming()
    if not ns.db then
        return
    end

    ns.db.options.timing = not ns.db.options.timing
    print(("|cffd4af6bFFB:|r %s"):format(ns.db.options.timing and ns.L["Timing on"] or ns.L["Timing off"]))
    ns.DataChanged()
end

function ns.ToggleDebug()
    if not ns.db then
        return
    end

    ns.db.options.debug = not ns.db.options.debug
    print(("|cffd4af6bFFB:|r %s"):format(ns.db.options.debug and ns.L["Debug mode on"] or ns.L["Debug mode off"]))
    ns.DataChanged()
end
