local _, ns = ...

-- Export, import, reset and thinning out of the data sets of Services/DataSets.lua.
-- They work on the scope of the chosen mode, which follows the data mode until
-- the options page "Data" chooses another. Imports write like new observations
-- into both scopes, notes into the chosen one only.
local Backup = ns.Services.Backup
local DataSets = ns.Services.DataSets
local Locations = ns.Services.Locations
local Codec = ns.Codec
local Compat = ns.Compat

local FORMAT = 1

local chosenMode

-- "account" or "character": the mode whose data the functions below use.
function Backup.Mode()
    return chosenMode or ns.dataMode
end

-- Chooses the mode; nil follows the data mode again.
function Backup.SetMode(mode)
    chosenMode = (mode == "account" or mode == "character") and mode or nil
end

local function activeScope()
    return Backup.Mode() == "character" and ns.characterScope or ns.accountScope
end

local function otherScope()
    return Backup.Mode() == "character" and ns.accountScope or ns.characterScope
end

-- The scopes a reset or purge changes: the active one, and the other on request.
local function changedScopes(both)
    if both then
        return { activeScope(), otherScope() }
    end

    return { activeScope() }
end

local function importScopes(set)
    if set.activeOnly then
        return { activeScope() }
    end

    return ns.recordScopes
end

local function copy(value)
    if type(value) ~= "table" then
        return value
    end

    local result = {}
    for key, item in pairs(value) do
        result[key] = copy(item)
    end

    return result
end

local function countRecords(set, data)
    local count = 0
    for _, part in ipairs(set.parts) do
        local records = data[part.key]
        if part.counted ~= false and type(records) == "table" then
            for _ in pairs(records) do
                count = count + 1
            end
        end
    end

    return count
end

-- Records of the set in the active scope.
function Backup.Count(id)
    local set = DataSets.Get(id)
    local scope = activeScope()
    if not set or not scope then
        return 0
    end

    local data = {}
    for _, part in ipairs(set.parts) do
        data[part.key] = part.get(scope)
    end

    return countRecords(set, data)
end

-- A packed string with the sets of `ids` from the active scope.
function Backup.Export(ids)
    local scope = activeScope()
    if not scope then
        return nil
    end

    local sets = {}
    for _, id in ipairs(ids) do
        local set = DataSets.Get(id)
        if set then
            local data = {}
            for _, part in ipairs(set.parts) do
                data[part.key] = part.get(scope) or {}
            end
            sets[id] = data
        end
    end

    local envelope = { v = FORMAT, addon = ns.version, at = time(), mode = Backup.Mode(), sets = sets }
    return Compat.Pack(assert(Codec.Serialize(envelope)))
end

function Backup.ExportAll()
    local ids = {}
    for index, set in ipairs(DataSets.list) do
        ids[index] = set.id
    end

    return Backup.Export(ids)
end

-- The content of a packed string: { at, addon, sets, counts, ids }, or nil and
-- the reason "format", "unsupported", "damaged" or "version".
function Backup.Inspect(packed)
    local text, reason = Compat.Unpack(packed)
    if not text then
        return nil, reason
    end

    local envelope = Codec.Deserialize(text)
    if type(envelope) ~= "table" or type(envelope.sets) ~= "table" then
        return nil, "damaged"
    end
    if envelope.v ~= FORMAT then
        return nil, "version"
    end

    local result = { at = envelope.at, addon = envelope.addon, sets = {}, counts = {}, ids = {} }
    for _, set in ipairs(DataSets.list) do
        local data = envelope.sets[set.id]
        if type(data) == "table" then
            result.sets[set.id] = data
            result.counts[set.id] = countRecords(set, data)
            result.ids[#result.ids + 1] = set.id
        end
    end

    if #result.ids == 0 then
        return nil, "damaged"
    end

    return result
end

-- Newer records replace older ones with the same id; records without a date
-- never replace one. Places of records from older backups follow the current
-- rules of Locations.Add.
local function mergeRecords(set, part, target, incoming)
    local added = 0
    for id, record in pairs(incoming) do
        local existing = target[id]
        local incomingAt = DataSets.LastAt(set, part, record, id)
        local existingAt = existing ~= nil and DataSets.LastAt(set, part, existing, id)
        if existing == nil or (incomingAt and (not existingAt or incomingAt > existingAt)) then
            target[id] = copy(record)
            Locations.Normalize(target[id])
            added = added + 1
        end
    end

    return added
end

-- Parts without dates of their own only gain the ids they lack.
local function mergeMissing(target, incoming)
    for id, value in pairs(incoming) do
        if target[id] == nil then
            target[id] = copy(value)
        end
    end
end

local function eventKey(event)
    return ("%s|%s|%s|%s"):format(tostring(event.t), tostring(event.k), tostring(event.n), tostring(event.id))
end

local function byTime(left, right)
    return (left.t or 0) < (right.t or 0)
end

local function mergeSequence(list, incoming)
    local known = {}
    for _, event in ipairs(list) do
        known[eventKey(event)] = true
    end

    local added = 0
    for _, event in ipairs(incoming) do
        if type(event) == "table" and not known[eventKey(event)] then
            known[eventKey(event)] = true
            list[#list + 1] = copy(event)
            added = added + 1
        end
    end

    table.sort(list, byTime)
    while #list > ns.Services.Chronicle.MAX_EVENTS do
        table.remove(list, 1)
    end

    return added
end

local function noteKey(note)
    return tostring(note.created) .. "|" .. tostring(note.title)
end

-- Imported notes get new ids; a note with the same creation time and title
-- already exists and is skipped.
local function mergeNotes(bundle, incoming)
    local notes = bundle.notes
    local known = {}
    for _, note in pairs(notes) do
        known[noteKey(note)] = true
    end

    local ids = {}
    for id, note in pairs(incoming) do
        if type(note) == "table" then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids, function(left, right)
        return tostring(left) < tostring(right)
    end)

    local added = 0
    for _, id in ipairs(ids) do
        local note = incoming[id]
        if not known[noteKey(note)] then
            known[noteKey(note)] = true
            local noteID = bundle.nextNoteID or 1
            bundle.nextNoteID = noteID + 1
            notes[noteID] = copy(note)
            added = added + 1
        end
    end

    return added
end

local function clear(set, scope)
    for _, part in ipairs(set.parts) do
        local target = part.get(scope)
        if target then
            wipe(target)
        end
    end
    if set.notes then
        scope.bundle.nextNoteID = 1
    end
end

-- Writes the sets of `ids` from an inspected string. `mode` "replace" clears the
-- sets first, "merge" keeps what exists. Returns the records added to the active
-- scope.
function Backup.Import(inspected, ids, mode)
    local added = 0
    local cleared = false
    for _, id in ipairs(ids) do
        local set = DataSets.Get(id)
        local data = set and inspected.sets[id]
        if data then
            for scopeIndex, scope in ipairs(importScopes(set)) do
                if mode == "replace" then
                    clear(set, scope)
                    cleared = true
                end

                local count = 0
                for _, part in ipairs(set.parts) do
                    local target = part.get(scope)
                    local incoming = data[part.key]
                    if target and type(incoming) == "table" then
                        if set.notes then
                            count = count + mergeNotes(scope.bundle, incoming)
                        elseif set.sequence then
                            count = count + mergeSequence(target, incoming)
                        elseif part.counted ~= false then
                            count = count + mergeRecords(set, part, target, incoming)
                        else
                            mergeMissing(target, incoming)
                        end
                    end
                end

                if scopeIndex == 1 then
                    added = added + count
                end
            end
        end
    end

    if cleared then
        ns.DataCleared()
    end
    ns.DataChanged()
    return added
end

-- Deletes every record of the set; `both` also in the other mode.
function Backup.Reset(id, both)
    local set = DataSets.Get(id)
    if not set or not activeScope() then
        return false
    end

    for _, scope in ipairs(changedScopes(both)) do
        clear(set, scope)
    end

    ns.DataCleared()
    ns.DataChanged()
    return true
end

local function purgePart(set, part, target, before, dryRun)
    local removed = 0
    if set.sequence then
        for index = #target, 1, -1 do
            local timestamp = DataSets.LastAt(set, part, target[index], index)
            if timestamp and timestamp < before then
                removed = removed + 1
                if not dryRun then
                    table.remove(target, index)
                end
            end
        end
        return removed
    end

    for id, record in pairs(target) do
        local timestamp = DataSets.LastAt(set, part, record, id)
        if timestamp and timestamp < before then
            removed = removed + 1
            if not dryRun then
                target[id] = nil
            end
        end
    end

    return removed
end

-- Deletes the records whose last activity lies more than `days` days back.
-- Records without a date stay. Returns how many records of the active scope
-- are, or with `dryRun` would be, deleted.
function Backup.Purge(id, days, both, dryRun)
    local set = DataSets.Get(id)
    if not set or not activeScope() or type(days) ~= "number" or days < 0 then
        return 0
    end

    local before = ns.Util.StartOfDay(time(), -days)
    local removed = 0
    for scopeIndex, scope in ipairs(changedScopes(both and not dryRun)) do
        for _, part in ipairs(set.parts) do
            local target = part.get(scope)
            if target and part.counted ~= false then
                local count = purgePart(set, part, target, before, dryRun)
                if scopeIndex == 1 then
                    removed = removed + count
                end
            end
        end
    end

    if removed > 0 and not dryRun then
        ns.DataCleared()
        ns.DataChanged()
    end

    return removed
end

-- Clears every data set in the chosen scopes, like Reset does for one set.
-- Options, windows, filters and the errands of the character stay.
function Backup.ResetAll(both)
    if not activeScope() then
        return false
    end

    for _, scope in ipairs(changedScopes(both)) do
        for _, set in ipairs(DataSets.list) do
            clear(set, scope)
        end
    end

    ns.DataCleared()
    ns.DataChanged()
    return true
end
