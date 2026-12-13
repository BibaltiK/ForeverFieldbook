local _, ns = ...

local Collection = ns.Services.Collection

Collection.mounts = {}
Collection.pets = {}
Collection.loaded = { mounts = false, pets = false }

local function byName(left, right)
    return (left.name or "") < (right.name or "")
end

function Collection.RefreshMounts()
    local out = Collection.mounts
    wipe(out)

    for _, mountID in ipairs(C_MountJournal.GetMountIDs()) do
        local name, spellID, icon, _, _, _, _, _, _, _, isCollected = C_MountJournal.GetMountInfoByID(mountID)
        if name ~= nil and not ns.Compat.IsSecret(name) then
            out[#out + 1] = {
                key = "mount:" .. mountID,
                kind = "mount",
                id = mountID,
                spellID = spellID,
                name = name,
                icon = icon,
                collected = isCollected and true or false,
            }
        end
    end

    table.sort(out, byName)
    Collection.loaded.mounts = true
end

function Collection.RefreshPets()
    local out = Collection.pets
    wipe(out)

    local bySpecies = {}
    for index = 1, C_PetJournal.GetNumPets() do
        local _, speciesID, isOwned, customName, _, _, _, name, icon = C_PetJournal.GetPetInfoByIndex(index)
        if speciesID then
            local entry = bySpecies[speciesID]
            if not entry then
                entry = {
                    key = "pet:" .. speciesID,
                    kind = "pet",
                    id = speciesID,
                    name = customName or name,
                    icon = icon,
                    collected = isOwned and true or false,
                }
                bySpecies[speciesID] = entry
                out[#out + 1] = entry
            elseif isOwned and not entry.collected then
                entry.collected = true
            end
        end
    end

    table.sort(out, byName)
    Collection.loaded.pets = true
end

function Collection.EnsureLoaded()
    if not Collection.loaded.mounts then
        Collection.RefreshMounts()
    end

    if not Collection.loaded.pets then
        Collection.RefreshPets()
    end
end

function Collection.TrackedIDs(out)
    wipe(out)

    local charDB = ns.charDB
    if not charDB then
        return out
    end

    for itemID in pairs(charDB.tracked) do
        out[#out + 1] = itemID
    end

    table.sort(out)
    return out
end

function Collection.IsTracked(itemID)
    local charDB = ns.charDB
    return charDB ~= nil and charDB.tracked[itemID] ~= nil
end

function Collection.Track(itemID)
    local charDB = ns.charDB
    if not charDB or not itemID or charDB.tracked[itemID] then
        return false
    end

    charDB.tracked[itemID] = { added = time() }
    ns.DataChanged()
    return true
end

function Collection.Untrack(itemID)
    local charDB = ns.charDB
    if not charDB or not itemID or not charDB.tracked[itemID] then
        return false
    end

    charDB.tracked[itemID] = nil
    ns.DataChanged()
    return true
end

local function trackedEntry(itemID)
    local item = ns.Cache.Item(itemID)
    local toy = ns.Cache.Toy(itemID)

    return {
        key = "item:" .. itemID,
        kind = toy and "toy" or "item",
        id = itemID,
        name = item and item.name or (toy and toy.name) or nil,
        icon = item and item.icon or (toy and toy.icon) or nil,
        quality = item and item.quality or nil,
        collected = nil,
        count = ns.Compat.ItemCount(itemID),
    }
end

local trackedIDs = {}

function Collection.Build(out, filter)
    wipe(out)
    Collection.EnsureLoaded()

    if filter == "all" or filter == "mounts" then
        for index = 1, #Collection.mounts do
            out[#out + 1] = Collection.mounts[index]
        end
    end

    if filter == "all" or filter == "pets" then
        for index = 1, #Collection.pets do
            out[#out + 1] = Collection.pets[index]
        end
    end

    if filter == "all" or filter == "tracked" then
        Collection.TrackedIDs(trackedIDs)
        for index = 1, #trackedIDs do
            out[#out + 1] = trackedEntry(trackedIDs[index])
        end
    end

    return out
end

local function invalidate()
    Collection.loaded.mounts = false
    Collection.loaded.pets = false
    ns.DataChanged()
end

ns.On("NEW_MOUNT_ADDED", Collection, invalidate)
ns.On("NEW_PET_ADDED", Collection, invalidate)
