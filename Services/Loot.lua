local _, ns = ...

-- Turns kill and loot events into records. A corpse counts as one kill per
-- session, shared by PARTY_KILL and loot windows, and each corpse/item pair
-- counts once, so re-opening or skinning a corpse does not inflate the numbers.
local Loot = ns.Services.Loot
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local Compat = ns.Compat
local Colors = ns.ChatColors

local SESSION_LIMIT = 2000
local OBJECT_WINDOW = 15

local recentObject

local seenCorpses = {}
local seenDrops = {}
local rememberedCount = 0

local function forgetIfFull()
    if rememberedCount < SESSION_LIMIT then
        return
    end

    wipe(seenCorpses)
    wipe(seenDrops)
    rememberedCount = 0
end

-- Returns the creature id for a readable Creature GUID, otherwise nil.
local function creatureIDFromGUID(guid)
    if Compat.IsSecret(guid) or type(guid) ~= "string" or not guid:find("^Creature%-") then
        return nil
    end

    return Compat.CreatureIDFromGUID(guid)
end

local function recordKill(guid, creatureID)
    if seenCorpses[guid] then
        return false
    end

    seenCorpses[guid] = true
    rememberedCount = rememberedCount + 1
    Bestiary.RecordKill(creatureID)
    return true
end

-- Called by the object tooltip hook with the name shown under the cursor.
function Loot.RememberObject(name)
    if not name or type(name) ~= "string" then
        return
    end

    recentObject = { name = name, at = time() }
end

local function recentObjectName()
    if recentObject and time() - recentObject.at <= OBJECT_WINDOW then
        return recentObject.name
    end

    return nil
end

local function describe(value)
    if Compat.IsSecret(value) then
        return "secret"
    end

    return tostring(value)
end

-- Every readable source counts for the compendium. Only creatures also become
-- kills and mob loot, because objects, chests and herbs have no mob record.
local function captureSource(guid, quantity, itemID, name, quality)
    if Compat.IsSecret(guid) or type(guid) ~= "string" then
        return false
    end

    local dropKey = guid .. ":" .. itemID
    if seenDrops[dropKey] then
        ns.Debug(ns.L["Duplicate"], ns.L["Item #%d"]:format(itemID), ns.ChatColors.muted)
        return false
    end

    seenDrops[dropKey] = true
    rememberedCount = rememberedCount + 1
    Items.Record(itemID, name, quality, quantity)

    local creatureID = creatureIDFromGUID(guid)
    if creatureID then
        recordKill(guid, creatureID)
        Bestiary.AddDrop(creatureID, itemID)
    elseif guid:find("^GameObject%-") then
        Items.SetSource(itemID, recentObjectName())
    end

    ns.Debug(
        ns.L["Loot"],
        ("%s x%d (%s)"):format(
            name or ns.L["Item #%d"]:format(itemID),
            quantity,
            creatureID and ns.L["creature"] or ns.L["object"]
        ),
        Colors.loot
    )
    return true
end

function Loot.Capture()
    if not ns.recordScopes then
        return
    end

    forgetIfFull()

    local slots = GetNumLootItems()
    ns.Debug(ns.L["Loot window"], ns.L["%d slots"]:format(slots), Colors.loot)

    local changed = false
    for slot = 1, slots do
        local itemID, name, quality = Compat.LootSlotItem(slot)
        if itemID then
            local sources = Compat.LootSources(slot)
            for index = 1, #sources, 2 do
                if captureSource(sources[index], sources[index + 1] or 1, itemID, name, quality) then
                    changed = true
                end
            end
        end
    end

    if changed then
        ns.DataChanged()
    end
end

-- Kills without loot. Only the player's own kills count. Secret GUIDs are
-- skipped, because they cannot be compared or used as keys.
function Loot.OnPartyKill(attackerGUID, targetGUID)
    if not ns.recordScopes then
        return
    end

    ns.Debug(
        ns.L["Party kill"],
        ("attacker=%s target=%s"):format(describe(attackerGUID), describe(targetGUID)),
        Colors.kill
    )

    local playerGUID = UnitGUID("player")
    if Compat.IsSecret(attackerGUID) or Compat.IsSecret(playerGUID) or attackerGUID ~= playerGUID then
        return
    end

    local creatureID = creatureIDFromGUID(targetGUID)
    if not creatureID then
        return
    end

    forgetIfFull()
    if recordKill(targetGUID, creatureID) then
        ns.DataChanged()
    end
end

ns.On("LOOT_OPENED", Loot, function()
    Loot.Capture()
end)

ns.On("PARTY_KILL", Loot, function(_, attackerGUID, targetGUID)
    Loot.OnPartyKill(attackerGUID, targetGUID)
end)
