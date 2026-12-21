local _, ns = ...

-- Turns kill and loot events into records. A corpse counts as one kill per
-- session, shared by PARTY_KILL and loot windows, and each corpse/item pair
-- counts once, so re-opening or skinning a corpse does not inflate the numbers.
local Loot = ns.Services.Loot
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local Locations = ns.Services.Locations
local Fishing = ns.Services.Fishing
local Gathering = ns.Services.Gathering
local Instances = ns.Services.Instances
local Compat = ns.Compat
local Colors = ns.ChatColors

local SESSION_LIMIT = 2000
local OBJECT_WINDOW = 15
local MONEY_WINDOW = 2

local recentObject

-- Money seen in a loot window that has not reached the player yet.
local pendingMoney

local seenCorpses = {}
local seenDrops = {}
-- Drops of the open fishing window. Several casts can share one source, such as
-- a school of fish, so they are only compared until the window closes.
local catchDrops = {}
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
-- kills and mob loot, because objects, chests and herbs have no mob record. The
-- source of a catch is only the bobber, so its name is not kept. A locked slot,
-- such as an item that is still rolled for, and every slot inside an instance
-- only count as seen: inside, the items count once they reach the bags (see
-- Services/Instances.lua). The merchant value of the mob follows the same
-- amount, so items the player never took add no value.
local function captureSource(guid, quantity, itemID, name, quality, isFishing, locked)
    if Compat.IsSecret(guid) or type(guid) ~= "string" then
        return false
    end

    local dropKey = guid .. ":" .. itemID
    local known = isFishing and catchDrops or seenDrops
    if known[dropKey] then
        ns.Debug(ns.L["Duplicate"], ns.L["Item #%d"]:format(itemID), ns.ChatColors.muted)
        return false
    end

    known[dropKey] = true
    rememberedCount = rememberedCount + 1
    local creatureID = creatureIDFromGUID(guid)
    local inside = Instances.CurrentID() ~= nil
    local taken = (locked or inside) and 0 or quantity
    Items.Record(itemID, name, quality, taken)
    if inside then
        Instances.NoteDrop(itemID, creatureID, locked)
    end

    if creatureID then
        recordKill(guid, creatureID)
        Bestiary.AddDrop(creatureID, itemID)
        Locations.MarkCreature(creatureID, true)
        if taken > 0 then
            Bestiary.AddItemValue(creatureID, itemID, taken)
        end
    elseif guid:find("^GameObject%-") then
        if not isFishing then
            Items.SetSource(itemID, recentObjectName())
        end
        Locations.MarkItem(itemID)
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

-- Remembers which corpses the money of a loot slot comes from. Returns true
-- when a corpse was counted as a new kill.
local function captureMoney(slot)
    local sources = Compat.LootSources(slot)
    local shares = {}
    local total = 0
    local newKill = false
    for index = 1, #sources, 2 do
        local guid, weight = sources[index], sources[index + 1]
        if Compat.IsSecret(weight) or not weight or weight <= 0 then
            weight = 1
        end

        local creatureID = creatureIDFromGUID(guid)
        if creatureID then
            newKill = recordKill(guid, creatureID) or newKill
        end
        shares[#shares + 1] = { creatureID = creatureID, weight = weight }
        total = total + weight
    end

    local before = Compat.PlayerMoney()
    if before and total > 0 then
        pendingMoney = { before = before, shares = shares, total = total }
    end

    return newKill
end

-- Books the money that really arrived, which is only the player's share in a
-- group, and splits it by the amounts the corpses carried.
function Loot.OnMoneyChanged()
    local pending = pendingMoney
    local money = pending and Compat.PlayerMoney()
    if not money or money <= pending.before then
        return
    end

    pendingMoney = nil
    local gained = money - pending.before
    local weightSum = 0
    local booked = 0
    for _, share in ipairs(pending.shares) do
        -- Rounding the running sum keeps the parts equal to the gained amount.
        weightSum = weightSum + share.weight
        local copper = math.floor(gained * weightSum / pending.total) - booked
        booked = booked + copper
        if share.creatureID and copper > 0 then
            Bestiary.AddMoney(share.creatureID, copper)
        end
    end

    Instances.AddMoney(gained)
    ns.Debug(ns.L["Loot"], ns.Services.Vendor.FormatPrice(gained), Colors.loot)
    ns.DataChanged()
end

-- The money can arrive shortly after the window closes. Later changes come
-- from something else, such as a merchant.
function Loot.OnClosed()
    wipe(catchDrops)
    local pending = pendingMoney
    if not pending then
        return
    end

    C_Timer.After(MONEY_WINDOW, function()
        if pendingMoney == pending then
            pendingMoney = nil
        end
    end)
end

-- Books the open loot window as one gather. It does not look at earlier drops,
-- because a vein can be mined several times and a skinned corpse was looted.
local function captureGather(pending)
    local itemIDs = {}
    local known = {}
    local sourceID, name
    for slot = 1, GetNumLootItems() do
        local itemID = Compat.LootSlotItem(slot)
        local guid = Compat.LootSources(slot)[1]
        if itemID and not known[itemID] and type(guid) == "string" and not Compat.IsSecret(guid) then
            local creatureID = creatureIDFromGUID(guid)
            local objectID = tonumber(guid:match("^GameObject%-.*%-(%d+)%-%x+$"))
            if creatureID or objectID then
                known[itemID] = true
                itemIDs[#itemIDs + 1] = itemID
                sourceID = sourceID or creatureID or objectID
                local creature = creatureID and Bestiary.Find(creatureID)
                name = name or (creature and creature.name) or (objectID and recentObjectName())
            end
        end
    end

    if #itemIDs == 0 then
        return false
    end

    Gathering.RecordGather(pending, sourceID, name, itemIDs)
    return true
end

function Loot.Capture()
    if not ns.IsRecording() then
        return
    end

    forgetIfFull()

    local slots = GetNumLootItems()
    ns.Debug(ns.L["Loot window"], ns.L["%d slots"]:format(slots), Colors.loot)

    local isFishing = Compat.IsFishingLoot()
    local caught = {}
    local changed = false
    for slot = 1, slots do
        local itemID, name, quality, isQuestItem, questID, isActive, locked = Compat.LootSlotItem(slot)
        if itemID then
            local isNew = false
            local sources = Compat.LootSources(slot)
            for index = 1, #sources, 2 do
                if captureSource(sources[index], sources[index + 1] or 1, itemID, name, quality, isFishing, locked) then
                    isNew = true
                end
            end
            if isNew then
                changed = true
                caught[#caught + 1] = itemID
            end
            changed = ns.Services.QuestItems.MarkLoot(itemID, isQuestItem, questID, isActive) or changed
        elseif Compat.IsMoneySlot(slot) then
            changed = captureMoney(slot) or changed
        end
    end

    if isFishing and #caught > 0 then
        Fishing.RecordCatch(caught)
    end

    local gather = not isFishing and Gathering.TakePending()
    if gather then
        changed = captureGather(gather) or changed
    end

    if changed then
        ns.DataChanged()
    end
end

-- Kills without loot. Only the player's own kills count. Secret GUIDs are
-- skipped, because they cannot be compared or used as keys.
function Loot.OnPartyKill(attackerGUID, targetGUID)
    if not ns.IsRecording("bestiary") then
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

-- The window is read at LOOT_READY, because fast auto loot can empty and close
-- it before LOOT_OPENED arrives. The LOOT_OPENED that follows is the same
-- window; a client that sends no LOOT_READY is still read at LOOT_OPENED.
local readyCaptured = false

ns.On("LOOT_READY", Loot, function()
    readyCaptured = true
    Loot.Capture()
end)

ns.On("LOOT_OPENED", Loot, function()
    if readyCaptured then
        readyCaptured = false
        return
    end

    Loot.Capture()
end)

ns.On("LOOT_CLOSED", Loot, function()
    readyCaptured = false
    Loot.OnClosed()
end)
ns.On("PLAYER_MONEY", Loot, Loot.OnMoneyChanged)

ns.On("PARTY_KILL", Loot, function(_, attackerGUID, targetGUID)
    Loot.OnPartyKill(attackerGUID, targetGUID)
end)
