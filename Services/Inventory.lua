local _, ns = ...

-- Records the items the player owns: worn equipment, bags, the opened bank and the viewed tabs
-- of the guild bank. Like mailed items they are not finds, so items that were
-- owned before the addon was installed get an entry without a count.
local Inventory = ns.Services.Inventory
local Items = ns.Services.Items
local Compat = ns.Compat

local GUILD_BANK_SLOTS = 98
local SCAN_DELAY = 0.2
local REPORT_DELAY = 0.5
-- Larger batches, such as the first look into the bank, are announced as a number.
local MAX_NAMED = 3

local bankOpen = false

-- Items whose data the client is still loading, as a set of item ids.
local loading = {}

-- Names of the items added since the last report.
local added = {}

local function isKnown(itemID)
    for _, scope in ipairs(ns.recordScopes) do
        if not scope.items.items[itemID] then
            return false
        end
    end

    return true
end

local function report()
    if #added > MAX_NAMED then
        ns.Announce(ns.L["New items"], ns.L["%d items"]:format(#added), ns.ChatColors.item)
    else
        for index = 1, #added do
            ns.Announce(ns.L["New item"], added[index], ns.ChatColors.item)
        end
    end

    wipe(added)
    ns.DataChanged()
end

local function record(itemID)
    -- A secret value must not be tested as a condition, so this check comes first.
    if Compat.IsSecret(itemID) or not itemID or isKnown(itemID) then
        return
    end

    -- Requests the data when the client has not loaded it.
    local info = Compat.ItemInfo(itemID)
    if not info then
        loading[itemID] = true
        return
    end

    loading[itemID] = nil
    local isNew = not ns.characterItemsDB.items[itemID]
    Items.Record(itemID, info.name, info.quality, 0, true)
    if isNew then
        added[#added + 1] = info.name
    end
    ns.Debounce("inventory-report", REPORT_DELAY, report)
end

local function scanContainer(bagID)
    for slot = 1, C_Container.GetContainerNumSlots(bagID) do
        record(C_Container.GetContainerItemID(bagID, slot))
    end
end

function Inventory.ScanBags()
    if not ns.IsRecording("items") then
        return
    end

    for bagID = Enum.BagIndex.Keyring, Enum.BagIndex.ReagentBag do
        scanContainer(bagID)
    end
end

-- The inventory slots run from the head over the profession tools to the worn
-- bags, with the reagent bag as the last one.
function Inventory.ScanEquipment()
    if not ns.IsRecording("items") then
        return
    end

    for slot = INVSLOT_FIRST_EQUIPPED, C_Container.ContainerIDToInventoryID(Enum.BagIndex.ReagentBag) do
        record((GetInventoryItemID("player", slot)))
    end
end

-- Covers the bank of the character and, where the client has one, of the account.
function Inventory.ScanBank()
    if not ns.IsRecording("items") then
        return
    end

    for _, bankType in ipairs(C_Bank.FetchViewableBankTypes()) do
        for _, bagID in ipairs(C_Bank.FetchPurchasedBankTabIDs(bankType)) do
            scanContainer(bagID)
        end
    end
end

-- The client only loads the guild bank tab the player looks at.
function Inventory.ScanGuildBank()
    if not ns.IsRecording("items") then
        return
    end

    local tab = GetCurrentGuildBankTab()
    for slot = 1, GUILD_BANK_SLOTS do
        local link = GetGuildBankItemLink(tab, slot)
        if not Compat.IsSecret(link) and link then
            record(ns.Util.ParseItemID(link))
        end
    end
end

local function scanOwned()
    Inventory.ScanBags()
    Inventory.ScanEquipment()
    if bankOpen then
        Inventory.ScanBank()
    end
end

-- Also fires after login, so bags and equipment are known without opening them.
ns.On("BAG_UPDATE_DELAYED", Inventory, scanOwned)
ns.OnDataCleared(Inventory, scanOwned)

ns.On("PLAYER_EQUIPMENT_CHANGED", Inventory, Inventory.ScanEquipment)

ns.On("BANKFRAME_OPENED", Inventory, function()
    bankOpen = true
    Inventory.ScanBank()
end)

ns.On("BANKFRAME_CLOSED", Inventory, function()
    bankOpen = false
end)

ns.On("GUILDBANKBAGSLOTS_CHANGED", Inventory, function()
    ns.Debounce("inventory-guild-bank", SCAN_DELAY, Inventory.ScanGuildBank)
end)

ns.On("GET_ITEM_INFO_RECEIVED", Inventory, function(_, itemID, success)
    if not loading[itemID] then
        return
    end

    -- A failed item is requested again by the next scan.
    loading[itemID] = nil
    if success then
        record(itemID)
    end
end)
