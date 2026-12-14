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
        created = now,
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

    -- The editor flushes on every note or tab change; only edits count as updates.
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
