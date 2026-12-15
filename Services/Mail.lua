local _, ns = ...

-- Records the items in the player's mailbox, such as auction house purchases.
-- The auction house itself is never read, because browsing it would add items
-- the player has not met. Like merchant goods, mailed items are not finds.
local Mail = ns.Services.Mail
local Items = ns.Services.Items
local Compat = ns.Compat

-- True while the client has not loaded the name of every mailed item.
local pending = false

-- Cash on delivery items being paid for, as item id -> { name, quality }.
-- Paying also takes the item out of the mail, so they are never seen as paid
-- in the mailbox and are recorded once the client confirms the payment.
local purchases = {}

-- Returns the id, name and quality of a mailed item, or nil without an item.
local function readItem(mailIndex, attachment)
    -- The client also returns isCurrency, which the API stubs lack.
    ---@diagnostic disable-next-line: unbalanced-assignments
    local name, itemID, _, _, quality, _, isCurrency = GetInboxItem(mailIndex, attachment)
    if not itemID or Compat.IsSecret(itemID) or isCurrency then
        return nil
    end

    if Compat.IsSecret(name) or name == "" then
        name = nil
    end
    if Compat.IsSecret(quality) then
        quality = nil
    end

    return itemID, name, quality
end

-- Returns the price of a cash on delivery mail, 0 for other mails and nil when
-- the client hides it.
local function cashOnDelivery(mailIndex)
    local _, _, _, _, _, price = GetInboxHeaderInfo(mailIndex)
    if Compat.IsSecret(price) then
        return nil
    end

    return price or 0
end

-- Returns true when the item is new to this character.
local function record(itemID, name, quality)
    local isNew = not ns.characterItemsDB.items[itemID]
    Items.Record(itemID, name, quality, 0)
    return isNew
end

local function captureItem(mailIndex, attachment)
    local itemID, name, quality = readItem(mailIndex, attachment)
    if not itemID then
        return false
    end

    if not name then
        pending = true
        C_Item.RequestLoadItemDataByID(itemID)
        return false
    end

    return record(itemID, name, quality)
end

function Mail.Capture()
    if not ns.IsRecording("items") then
        return
    end

    pending = false
    local changed = false
    for mailIndex = 1, GetInboxNumItems() do
        -- Items that still have to be paid do not belong to the player yet.
        if cashOnDelivery(mailIndex) == 0 then
            for attachment = 1, ATTACHMENTS_MAX_RECEIVE do
                changed = captureItem(mailIndex, attachment) or changed
            end
        end
    end

    if changed then
        ns.DataChanged()
    end
end

-- Remembers the items the player is paying for. Without an attachment the whole
-- mail is taken.
local function rememberPurchase(mailIndex, attachment)
    local price = cashOnDelivery(mailIndex)
    local money = Compat.PlayerMoney()
    if not price or price == 0 or not money or money < price then
        return
    end

    for index = attachment or 1, attachment or ATTACHMENTS_MAX_RECEIVE do
        local itemID, name, quality = readItem(mailIndex, index)
        if itemID then
            purchases[itemID] = { name = name, quality = quality }
        end
    end
end

-- The client names the item of a confirmation, but not always.
local function onMailSuccess(_, confirmedID)
    if not ns.IsRecording("items") then
        return
    end

    local changed = false
    for itemID, purchase in pairs(purchases) do
        if not confirmedID or confirmedID == itemID then
            changed = record(itemID, purchase.name, purchase.quality) or changed
            purchases[itemID] = nil
        end
    end

    if changed then
        ns.DataChanged()
    end
end

local function forgetPurchases()
    wipe(purchases)
end

hooksecurefunc("TakeInboxItem", rememberPurchase)
hooksecurefunc("AutoLootMailItem", function(mailIndex)
    rememberPurchase(mailIndex)
end)

ns.On("MAIL_SUCCESS", Mail, onMailSuccess)
ns.On("MAIL_FAILED", Mail, forgetPurchases)
ns.On("MAIL_SHOW", Mail, forgetPurchases)
ns.On("MAIL_INBOX_UPDATE", Mail, Mail.Capture)

ns.On("GET_ITEM_INFO_RECEIVED", Mail, function()
    if pending then
        ns.Debounce("mail-items", 0.2, Mail.Capture)
    end
end)
