local _, ns = ...

-- Filters that allow several choices at once, such as zones or creature types.
-- Choices within one filter widen the result, different filters narrow it.
-- The chosen ids are a set in ns.db.filters[key]; an empty set shows everything.
--
-- A facet is { key, title, items(), matches(selected, record, id) }. `items`
-- returns a list of { id, text } and runs whenever the menu opens.
local Facets = {}
ns.Widgets.Facets = Facets

local L = ns.L
local Compat = ns.Compat

local EMPTY = {}
local NO_ZONE = "none"
local CURRENT_ZONE = "@current"

local function byText(left, right)
    return left.text < right.text
end

-- A filter with a fixed list of choices. `keyOf(record, id)` returns the choice
-- a record belongs to.
function Facets.Fixed(key, title, keyOf, items)
    return {
        key = key,
        title = title,
        items = items,
        matches = function(selected, record, id)
            return selected[keyOf(record, id)] == true
        end,
    }
end

-- A filter that offers the groups found in the records. `groupOf(record, id)`
-- returns the key and title of a group and, optionally, its position.
function Facets.Recorded(key, title, records, groupOf)
    local function items()
        local list, known = {}, {}
        for id, record in pairs(records()) do
            local groupKey, text, order = groupOf(record, id)
            if not known[groupKey] then
                known[groupKey] = true
                list[#list + 1] = { id = groupKey, text = text, order = order or 0 }
            end
        end
        table.sort(list, function(left, right)
            if left.order ~= right.order then
                return left.order < right.order
            end
            return left.text < right.text
        end)
        return list
    end

    return Facets.Fixed(key, title, function(record, id)
        return (groupOf(record, id))
    end, items)
end

-- Calls `visit` with the name of every zone of a record. `maps` is a map id or a
-- set of map ids. Returns true as soon as `visit` does.
local function anyZone(maps, visit)
    if type(maps) == "number" then
        local name = Compat.MapName(maps)
        return visit(name or NO_ZONE)
    end

    local found = false
    for mapID in pairs(maps or EMPTY) do
        local name = Compat.MapName(mapID)
        if name then
            found = true
            if visit(name) then
                return true
            end
        end
    end

    return not found and visit(NO_ZONE)
end

-- A filter by zone, including the zone the player is in. `mapsOf(record)` returns
-- the map id or the set of map ids of a record.
function Facets.Zone(key, records, mapsOf)
    local function items()
        local known = {}
        for _, record in pairs(records()) do
            anyZone(mapsOf(record), function(name)
                known[name] = true
            end)
        end
        -- A chosen zone stays in the menu without records, so it can be cleared.
        for name in pairs(ns.db and ns.db.filters[key] or EMPTY) do
            known[name] = true
        end

        local noZone = known[NO_ZONE]
        known[NO_ZONE], known[CURRENT_ZONE] = nil, nil
        local list = {}
        for name in pairs(known) do
            list[#list + 1] = { id = name, text = name }
        end
        table.sort(list, byText)
        table.insert(list, 1, { id = CURRENT_ZONE, text = L["Current zone"] })
        if noZone then
            list[#list + 1] = { id = NO_ZONE, text = L["No zone"] }
        end
        return list
    end

    return {
        key = key,
        title = L["Zone"],
        items = items,
        matches = function(selected, record)
            local mapID = selected[CURRENT_ZONE] and Compat.CurrentMapID()
            local current = mapID and Compat.MapName(mapID)
            return anyZone(mapsOf(record), function(name)
                return selected[name] == true or name == current
            end)
        end,
    }
end

-- Combines the filters of one list. `sections` belongs into the filter menu,
-- `onChanged` rebuilds the list.
function Facets.Create(definitions, onChanged)
    local facets = { sections = {}, suspended = false }

    local function savedSet(key)
        return ns.db and ns.db.filters[key] or {}
    end

    local function selectedOf(key)
        return facets.suspended and EMPTY or savedSet(key)
    end

    -- Lists of newest entries ignore the saved choices without changing them.
    function facets:Suspend(suspended)
        self.suspended = suspended
    end

    function facets:Matches(record, id)
        for index = 1, #definitions do
            local definition = definitions[index]
            local selected = selectedOf(definition.key)
            if next(selected) ~= nil and not definition.matches(selected, record, id) then
                return false
            end
        end

        return true
    end

    -- The menu of a suspended list shows no choices, so a change starts from none.
    local function resume()
        if facets.suspended then
            facets.suspended = false
            for index = 1, #definitions do
                wipe(savedSet(definitions[index].key))
            end
        end
    end

    for index = 1, #definitions do
        local definition = definitions[index]
        facets.sections[index] = {
            title = definition.title,
            multiple = true,
            items = definition.items,
            isSelected = function(id)
                return selectedOf(definition.key)[id] == true
            end,
            isEmpty = function()
                return next(selectedOf(definition.key)) == nil
            end,
            toggle = function(id)
                resume()
                local selected = savedSet(definition.key)
                selected[id] = not selected[id] or nil
                onChanged()
            end,
            clear = function()
                resume()
                wipe(savedSet(definition.key))
                onChanged()
            end,
        }
    end

    return facets
end
