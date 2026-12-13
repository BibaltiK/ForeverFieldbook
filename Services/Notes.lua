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

    note.title = fields.title or note.title
    note.body = fields.body or note.body
    if fields.tags then
        note.tags = fields.tags
    end
    note.updated = time()

    ns.DataChanged()
    return true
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
