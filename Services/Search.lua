local _, ns = ...

local Search = ns.Services.Search

function Search.Normalize(text)
    return ns.Util.Normalize(text)
end

function Search.Matches(text, normalizedNeedle)
    if normalizedNeedle == "" then
        return true
    end

    if not text then
        return false
    end

    return ns.Util.Normalize(text):find(normalizedNeedle, 1, true) ~= nil
end

function Search.MatchesNote(note, normalizedNeedle)
    return Search.Matches(note.title, normalizedNeedle)
        or Search.Matches(note.body, normalizedNeedle)
        or Search.Matches(table.concat(note.tags or {}, " "), normalizedNeedle)
end

function Search.FilterNotes(out, query)
    wipe(out)

    local charDB = ns.charDB
    if not charDB then
        return out
    end

    local needle = ns.Util.Normalize(query or "")
    for noteID, note in pairs(charDB.notes) do
        if Search.MatchesNote(note, needle) then
            out[#out + 1] = noteID
        end
    end

    return out
end

-- kind is "mob" or "npc".
function Search.FilterBestiary(out, query, kind)
    wipe(out)

    local bestiary = ns.bestiaryDB
    if not bestiary then
        return out
    end

    local store = kind == "mob" and bestiary.mobs or bestiary.npcs
    local needle = ns.Util.Normalize(query or "")
    for creatureID, entry in pairs(store) do
        local matches = Search.Matches(entry.name, needle) or Search.Matches(tostring(creatureID), needle)
        if matches then
            out[#out + 1] = creatureID
        end
    end

    return out
end
