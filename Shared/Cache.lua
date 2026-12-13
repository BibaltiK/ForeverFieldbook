local _, ns = ...

local Cache = ns.Cache

Cache.items = {}
Cache.toys = {}

function Cache.Reset()
    wipe(Cache.items)
    wipe(Cache.toys)
end

function Cache.Item(itemID)
    if not itemID then
        return nil
    end

    local entry = Cache.items[itemID]
    if entry then
        return entry
    end

    entry = ns.Compat.ItemInfo(itemID)
    if entry then
        Cache.items[itemID] = entry
    end

    return entry
end

function Cache.Toy(itemID)
    if not itemID then
        return nil
    end

    local entry = Cache.toys[itemID]
    if entry then
        return entry
    end

    entry = ns.Compat.ToyInfo(itemID)
    if entry then
        Cache.toys[itemID] = entry
    end

    return entry
end

ns.On("PLAYER_LOGIN", Cache, Cache.Reset)

ns.On("GET_ITEM_INFO_RECEIVED", Cache, function(_, itemID)
    Cache.items[itemID] = nil
    Cache.toys[itemID] = nil

    -- Only tracked items affect the visible collection list.
    if ns.charDB and ns.charDB.tracked[itemID] then
        ns.DataChanged()
    end
end)
