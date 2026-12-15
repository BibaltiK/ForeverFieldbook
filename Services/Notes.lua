local _, ns = ...

local Notes = ns.Services.Notes

local function store()
    return ns.charDB and ns.charDB.notes
end

function Notes.Get(noteID)
    local notes = store()
    return notes and notes[noteID] or nil
end

function Notes.Create(fields)
    local charDB = ns.charDB
    if not charDB then
        return nil
    end

    local noteID = charDB.nextNoteID or 1
    charDB.nextNoteID = noteID + 1

    local now = time()
    charDB.notes[noteID] = {
        title = fields.title or "",
        body = fields.body or "",
        tags = fields.tags or {},
        link = fields.link,
        spot = fields.spot,
        -- A note moved to the other data mode keeps the day it was written.
        created = fields.created or now,
        updated = now,
    }

    ns.DataChanged()
    return noteID
end

function Notes.Update(noteID, fields)
    local note = Notes.Get(noteID)
    if not note then
        return false
    end

    local title = fields.title or note.title
    local body = fields.body or note.body
    local tags = fields.tags or note.tags or {}

    -- Saving without an edit keeps the date of the last change.
    if title == note.title and body == note.body and table.concat(tags, ",") == table.concat(note.tags or {}, ",") then
        return true
    end

    note.title = title
    note.body = body
    note.tags = tags
    note.updated = time()

    ns.DataChanged()
    return true
end

-- A linked note belongs to a record of another tab. The link is stored as
-- "moduleID:target".
function Notes.LinkKey(moduleID, target)
    return moduleID .. ":" .. tostring(target)
end

local TEXT_IDS = { collection = true, books = true, fishing = true, gathering = true, encounters = true }

-- Returns the module id and the record id of a link. Record ids are numbers
-- except in the modules of TEXT_IDS.
function Notes.ParseLink(link)
    if type(link) ~= "string" then
        return nil
    end

    local moduleID, target = link:match("^(%a+):(.+)$")
    if moduleID and not TEXT_IDS[moduleID] then
        target = tonumber(target)
    end

    return moduleID, target
end

function Notes.Unlink(noteID)
    local note = Notes.Get(noteID)
    if note and note.link then
        note.link = nil
        ns.DataChanged()
    end
end

-- Ids of the notes that belong to a record, oldest first.
function Notes.ForRecord(moduleID, target)
    local out = {}
    local link = Notes.LinkKey(moduleID, target)
    for noteID, note in pairs(store() or {}) do
        if note.link == link then
            out[#out + 1] = noteID
        end
    end

    table.sort(out)
    return out
end

-- A note can keep one place, stored like the places of records as "mapID:x:y".
function Notes.SetSpot(noteID, spot)
    local note = Notes.Get(noteID)
    if not note then
        return false
    end

    note.spot = spot and ns.Services.Locations.Encode(spot) or nil
    note.updated = time()
    ns.DataChanged()
    return true
end

function Notes.Spot(note)
    return note and note.spot and ns.Services.Locations.Decode(note.spot)[1] or nil
end

-- Ids of the notes with a place on `mapID`.
function Notes.OnMap(mapID, out)
    wipe(out)
    for noteID, note in pairs(store() or {}) do
        local spot = Notes.Spot(note)
        if spot and spot.mapID == mapID then
            out[#out + 1] = noteID
        end
    end

    table.sort(out)
    return out
end

local MENTION_KINDS = { item = true, quest = true, spell = true }

-- The items, quests and spells linked in a text, in their order and each once,
-- as { kind, id }.
function Notes.Mentions(text)
    local out, seen = {}, {}
    if type(text) ~= "string" then
        return out
    end

    for kind, id in text:gmatch("|H(%a+):(%d+)") do
        local key = kind .. ":" .. id
        if MENTION_KINDS[kind] and not seen[key] then
            seen[key] = true
            out[#out + 1] = { kind = kind, id = tonumber(id) }
        end
    end

    return out
end

function Notes.Delete(noteID)
    local notes = store()
    if not notes or not notes[noteID] then
        return false
    end

    notes[noteID] = nil
    ns.DataChanged()
    return true
end

function Notes.Count()
    local notes = store()
    if not notes then
        return 0
    end

    local count = 0
    for _ in pairs(notes) do
        count = count + 1
    end
    return count
end

function Notes.SortedIDs(out, mode)
    wipe(out)

    local notes = store()
    if not notes then
        return out
    end

    for noteID in pairs(notes) do
        out[#out + 1] = noteID
    end

    if mode == "title" then
        table.sort(out, function(left, right)
            return (notes[left].title or ""):lower() < (notes[right].title or ""):lower()
        end)
    else
        table.sort(out, function(left, right)
            return (notes[left].updated or 0) > (notes[right].updated or 0)
        end)
    end

    return out
end

local function updatedAt(note)
    return note.updated
end

function Notes.Newest(limit)
    return ns.Util.CollectTop({}, store(), limit, updatedAt)
end
