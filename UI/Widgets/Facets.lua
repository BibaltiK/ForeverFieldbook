local _, ns = ...

-- Filters that allow several choices at once, such as zones or creature types.
-- Choices within one filter widen the result, different filters narrow it.
-- The chosen ids are a set in ns.db.filters[key]; an empty set shows everything.
-- With ns.db.options.zoneFiltersFollow, zone filters follow the zone the player
-- is in until a choice is made in their menu; ns.db.filters.manualZones holds
-- the keys of those changed by hand. Without it they start from every zone.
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
-- The choice of a zone filter that nobody changed by hand.
local FOLLOW_ZONE = { [CURRENT_ZONE] = true }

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

-- The name of the zone the player is in, read once per zone change because
-- lists test it for every record.
local currentZone

local function currentZoneName()
    if currentZone == nil then
        local mapID = Compat.CurrentMapID()
        currentZone = mapID and Compat.MapName(mapID) or false
    end

    return currentZone or nil
end

for _, event in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }) do
    ns.On(event, Facets, function()
        currentZone = nil
    end)
end

-- True when the zone `name` is chosen in `selected`.
local function zoneChosen(selected, name, current)
    return selected[name] == true or name == current
end

-- Like anyZone with zoneChosen, without a closure per record.
local function inChosenZone(maps, selected, current)
    if type(maps) == "number" then
        return zoneChosen(selected, Compat.MapName(maps) or NO_ZONE, current)
    end

    local found = false
    for mapID in pairs(maps or EMPTY) do
        local name = Compat.MapName(mapID)
        if name then
            found = true
            if zoneChosen(selected, name, current) then
                return true
            end
        end
    end

    return not found and zoneChosen(selected, NO_ZONE, current)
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
        followsZone = true,
        matches = function(selected, record)
            local current = selected[CURRENT_ZONE] and currentZoneName()
            -- Without a known zone, the automatic choice keeps everything.
            if selected == FOLLOW_ZONE and not current then
                return true
            end
            return inChosenZone(mapsOf(record), selected, current)
        end,
    }
end

-- Spans of the date filter, counted in days back from today. "range" is a period
-- chosen in a dialog.
local DATE_PRESETS = {
    { id = "all", label = "All" },
    { id = "today", label = "Today", from = 0, to = 1 },
    { id = "yesterday", label = "Yesterday", from = -1, to = 0 },
    { id = "week", label = "Last 7 days", from = -6, to = 1 },
    { id = "month", label = "Last 30 days", from = -29, to = 1 },
    { id = "range", label = "Period..." },
}

-- A filter by date. `addedAt(record, id)` returns when a record was added,
-- `lastAt(record, id)` the time of its latest activity; lists without one omit it.
-- The choice is saved as { preset, basis, from, to } in ns.db.filters[key].
function Facets.Date(key, addedAt, lastAt)
    return { key = key, date = true, addedAt = addedAt, lastAt = lastAt }
end

-- The first second of a date filter and the first second after it, or nil.
function Facets.DateSpan(state)
    if state.preset == "range" and state.from and state.to then
        return state.from, ns.Util.StartOfDay(state.to, 1)
    end

    for _, preset in ipairs(DATE_PRESETS) do
        if preset.id == state.preset and preset.from then
            local now = time()
            return ns.Util.StartOfDay(now, preset.from), ns.Util.StartOfDay(now, preset.to)
        end
    end

    return nil
end

-- The span of the last state asked for. Lists test it for every record, so it
-- is computed once and forgotten when the day ends.
local span = {}

local function forgetSpan()
    span.state = nil
end

local function cachedSpan(state)
    if span.state ~= state or span.preset ~= state.preset or span.from ~= state.from or span.to ~= state.to then
        span.state, span.preset, span.from, span.to = state, state.preset, state.from, state.to
        span.first, span.after = Facets.DateSpan(state)
        local now = time()
        C_Timer.After(ns.Util.StartOfDay(now, 1) - now, forgetSpan)
    end

    return span.first, span.after
end

local function matchesDate(definition, state, record, id)
    if (state.preset or "all") == "all" then
        return true
    end

    local first, after = cachedSpan(state)
    if not first then
        return true
    end

    local timestamp = state.basis == "last" and definition.lastAt and definition.lastAt(record, id)
    timestamp = timestamp or definition.addedAt(record, id)
    return timestamp ~= nil and timestamp >= first and timestamp < after
end

local function presetLabel(preset, state)
    if preset.id == "range" and state.preset == "range" and state.from and state.to then
        local function short(timestamp)
            local parts = date("*t", timestamp)
            return FormatShortDate(parts.day, parts.month, parts.year)
        end
        return L["Period: %s - %s"]:format(short(state.from), short(state.to))
    end

    return L[preset.label]
end

-- Combines the filters of one list. `sections` belongs into the filter menu,
-- `onChanged` rebuilds the list.
function Facets.Create(definitions, onChanged)
    local facets = { sections = {}, suspended = false }

    local function savedSet(key)
        return ns.db and ns.db.filters[key] or {}
    end

    local function manualZones()
        return ns.db and ns.db.filters.manualZones or {}
    end

    -- Whether the option lets zone filters follow the player.
    local function followOption(definition)
        return definition.followsZone == true and ns.db ~= nil and ns.db.options.zoneFiltersFollow == true
    end

    -- A zone filter follows the player while it is unchanged and the option asks
    -- for it.
    local function follows(definition)
        return followOption(definition) and not manualZones()[definition.key] and next(savedSet(definition.key)) == nil
    end

    local function selectedOf(definition)
        if facets.suspended then
            return EMPTY
        end
        return follows(definition) and FOLLOW_ZONE or savedSet(definition.key)
    end

    -- The zone a zone filter follows now, or nil, for the text of an empty list.
    function facets:FollowedZone()
        if self.suspended then
            return nil
        end
        for index = 1, #definitions do
            if follows(definitions[index]) then
                return currentZoneName()
            end
        end
        return nil
    end

    -- Lists of newest entries ignore the saved choices without changing them.
    function facets:Suspend(suspended)
        self.suspended = suspended
    end

    function facets:Matches(record, id)
        for index = 1, #definitions do
            local definition = definitions[index]
            local selected = selectedOf(definition)
            if definition.date then
                if not matchesDate(definition, selected, record, id) then
                    return false
                end
            elseif next(selected) ~= nil and not definition.matches(selected, record, id) then
                return false
            end
        end

        return true
    end

    -- The menu of a suspended list shows no choices, so a change starts from none.
    -- Returns true when the list was suspended.
    local function resume()
        if not facets.suspended then
            return false
        end
        facets.suspended = false
        for index = 1, #definitions do
            wipe(savedSet(definitions[index].key))
        end
        return true
    end

    local function dateSection(definition)
        local function state()
            return savedSet(definition.key)
        end
        local function isEmpty()
            return facets.suspended or (state().preset or "all") == "all"
        end
        local function setPreset(id, refresh)
            local saved = state()
            if id ~= "range" then
                saved.preset = id
                onChanged()
                refresh()
                return
            end

            ns.Widgets.OpenDateRange(saved.from, saved.to, function(first, last)
                saved.preset, saved.from, saved.to = "range", first, last
                onChanged()
                refresh()
            end)
        end

        return {
            title = L["Date"],
            multiple = true,
            isEmpty = isEmpty,
            isDefault = isEmpty,
            clear = function()
                resume()
                state().preset = "all"
                onChanged()
            end,
            build = function(submenu, refresh)
                local saved = state()
                for _, preset in ipairs(DATE_PRESETS) do
                    submenu:CreateRadio(presetLabel(preset, saved), function(id)
                        return (isEmpty() and "all" or saved.preset) == id
                    end, function(id)
                        resume()
                        setPreset(id, refresh)
                    end, preset.id)
                end
                if definition.lastAt then
                    submenu:CreateDivider()
                    submenu:CreateTitle(L["Date of"])
                    submenu:CreateRadio(L["Added"], function(id)
                        return (saved.basis or "added") == id
                    end, function(id)
                        saved.basis = id
                        onChanged()
                    end, "added")
                    submenu:CreateRadio(L["Last activity"], function(id)
                        return saved.basis == id
                    end, function(id)
                        saved.basis = id
                        onChanged()
                    end, "last")
                end
            end,
        }
    end

    -- A choice in the menu of a zone filter stops it from following the player;
    -- a following filter starts from the current zone, a suspended one from none.
    local function choose(definition, resumed)
        if not definition.followsZone or not ns.db then
            return
        end
        if not resumed and follows(definition) then
            savedSet(definition.key)[CURRENT_ZONE] = true
        end
        manualZones()[definition.key] = true
    end

    local function multipleSection(definition)
        return {
            title = definition.title,
            multiple = true,
            items = definition.items,
            isSelected = function(id)
                return selectedOf(definition)[id] == true
            end,
            isEmpty = function()
                return next(selectedOf(definition)) == nil
            end,
            -- The state the reset button returns to.
            isDefault = function()
                if followOption(definition) then
                    return not facets.suspended and follows(definition)
                end
                return next(selectedOf(definition)) == nil
            end,
            toggle = function(id)
                choose(definition, resume())
                local selected = savedSet(definition.key)
                selected[id] = not selected[id] or nil
                onChanged()
            end,
            clear = function()
                choose(definition, resume())
                wipe(savedSet(definition.key))
                onChanged()
            end,
            reset = function()
                resume()
                wipe(savedSet(definition.key))
                manualZones()[definition.key] = nil
                onChanged()
            end,
        }
    end

    for index = 1, #definitions do
        local definition = definitions[index]
        facets.sections[index] = definition.date and dateSection(definition) or multipleSection(definition)
    end

    return facets
end
