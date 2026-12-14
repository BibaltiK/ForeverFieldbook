local _, ns = ...

local L = ns.L
local Compat = ns.Compat
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local QuestItems = ns.Services.QuestItems
local LootCodec = ns.Services.LootCodec
local Locations = ns.Services.Locations
local Quests = ns.Services.Quests
local LinkRows = ns.Widgets.LinkRows
local Vendor = ns.Services.Vendor

local BestiaryDetail = {}
ns.Modules.BestiaryDetail = BestiaryDetail

local MODEL_HEIGHT = 170
-- What the model gains with every point of a larger font.
local MODEL_GROWTH = 9

local function zoneList(entry)
    if not entry.maps then
        return {}
    end

    local names = {}
    for mapID in pairs(entry.maps) do
        local name = ns.Compat.MapName(mapID)
        if name then
            names[#names + 1] = name
        end
    end

    table.sort(names)
    return names
end

local function lootRows(loot, kills)
    local rows = {}
    for itemID, drops in pairs(LootCodec.Decode(loot)) do
        local item = Items.Get(itemID)
        local questKind = QuestItems.Kind(itemID)
        local row = {
            key = "loot:" .. itemID,
            itemID = itemID,
            moduleID = "compendium",
            target = item and itemID,
            text = (item and item.n) or (L["Item #%d"]):format(itemID),
            icon = ns.Compat.ItemIcon(itemID) or Constants.icons.item,
            questKind = questKind,
            drops = drops,
        }
        ns.Widgets.SetDropChance(row, drops, kills, questKind == "item")
        rows[#rows + 1] = row
    end

    table.sort(rows, function(left, right)
        if left.drops ~= right.drops then
            return left.drops > right.drops
        end

        return left.text < right.text
    end)

    return rows
end

local RARITY_LABELS = {
    normal = "Normal",
    elite = "Elite",
    rare = "Rare",
    rareelite = "Rare elite",
    worldboss = "World boss",
    trivial = "Trivial",
    minus = "Minor",
}

local CHARACTER_COLOR = ("|cff%02x%02x%02x"):format(
    math.floor(Theme.colors.muted[1] * 255),
    math.floor(Theme.colors.muted[2] * 255),
    math.floor(Theme.colors.muted[3] * 255)
)

-- Appends the character that made the record when it is known.
local function recordText(timestamp, character)
    local text = ns.Util.FormatRecentTime(timestamp)
    if character then
        text = text .. "   " .. CHARACTER_COLOR .. character .. "|r"
    end

    return text
end

function BestiaryDetail.LevelText(entry)
    if not entry.levelMin then
        return nil
    elseif entry.levelMin == entry.levelMax then
        return tostring(entry.levelMin)
    end

    return entry.levelMin .. "-" .. entry.levelMax
end

function BestiaryDetail.RarityText(entry)
    local label = RARITY_LABELS[entry.classification]
    return label and L[label] or nil
end

function BestiaryDetail.TypeText(entry)
    return entry.creatureType and Compat.CreatureTypeName(entry.creatureType) or nil
end

local function addCoins(facts, label, copper)
    if copper then
        facts[#facts + 1] = { label, C_CurrencyInfo.GetCoinTextureString(copper, 12) }
    end
end

local function creatureFacts(entry)
    local facts = {
        { L["Level"], BestiaryDetail.LevelText(entry) or "?" },
        { L["Rarity"], BestiaryDetail.RarityText(entry) or "?" },
    }
    local typeName = BestiaryDetail.TypeText(entry)
    if typeName then
        facts[#facts + 1] = { L["Type"], typeName }
    end
    if entry.vendor then
        facts[#facts + 1] = { L["Merchant"], Vendor.ClassName(entry.vendor.class) or L["General merchant"] }
    end
    addCoins(facts, L["Money looted"], entry.money)
    local averageMoney = Bestiary.AverageMoney(entry)
    addCoins(facts, L["Avg. per kill"], averageMoney)

    local lootValue = Bestiary.AverageLootValue(entry)
    if lootValue then
        addCoins(facts, L["Merchant value per kill"], lootValue)
        -- Without looted money the sum would only repeat the merchant value.
        if averageMoney then
            addCoins(facts, L["Money + merchant value"], Bestiary.TotalValue(entry))
        end
    end

    return facts
end

local function historyFacts(entry)
    local facts = {}
    if entry.firstSeen then
        facts[#facts + 1] = { L["First seen"], recordText(entry.firstSeen, entry.firstSeenBy) }
    end
    if entry.lastSeen then
        facts[#facts + 1] = { L["Last seen"], recordText(entry.lastSeen, entry.lastSeenBy) }
    end
    if entry.lastKill then
        facts[#facts + 1] = { L["Last kill"], recordText(entry.lastKill, entry.lastKillBy) }
    end
    if ns.db and ns.db.options.showIDs then
        facts[#facts + 1] = { "ID", tostring(entry.id) }
    end

    return facts
end

local function vendorRows(vendor)
    local rows = {}
    for _, stock in ipairs(Vendor.Stock(vendor.stock)) do
        local item = Items.Get(stock.itemID)
        local limited = stock.available >= 0
        local name = (item and item.n) or (L["Item #%d"]):format(stock.itemID)
        if limited then
            name = name .. " (" .. (L["Limited: %d"]):format(stock.available) .. ")"
        end

        rows[#rows + 1] = {
            key = "stock:" .. stock.itemID,
            itemID = stock.itemID,
            moduleID = "compendium",
            target = item and stock.itemID,
            questKind = QuestItems.Kind(stock.itemID),
            text = name,
            icon = ns.Compat.ItemIcon(stock.itemID) or Constants.icons.item,
            value = Vendor.FormatPrice(stock.price),
            color = limited and { Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3] } or nil,
        }
    end

    return rows
end

local function detailGroups(entry, spots)
    local groups = {}
    if entry.kind == "mob" then
        LinkRows.AddGroup(groups, "loot", L["Loot: %d"], lootRows(entry.loot, entry.kills or 0))
    elseif entry.vendor then
        LinkRows.AddGroup(groups, "stock", L["Stock: %d"], vendorRows(entry.vendor))
    end
    LinkRows.AddGroup(groups, "starts", L["Starts quests: %d"], LinkRows.Quests(Quests.OfCreature(entry.id, "g")))
    LinkRows.AddGroup(groups, "ends", L["Ends quests: %d"], LinkRows.Quests(Quests.OfCreature(entry.id, "e")))
    LinkRows.AddGroup(groups, "locations", L["Locations: %d"], LinkRows.Locations(spots))
    LinkRows.AddGroup(groups, "notes", L["Notes: %d"], LinkRows.Notes("bestiary", entry.id))

    return groups
end

function BestiaryDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local model = CreateFrame("PlayerModel", nil, panel)
    model:SetPoint("TOPLEFT", 16, -16)
    model:SetCamDistanceScale(1.7)
    model:SetPortraitZoom(1)
    model:Hide()

    -- The name, status and facts beside the model must end above its lower edge.
    local function resizeModel()
        model:SetSize(140, MODEL_HEIGHT + MODEL_GROWTH * math.max(0, Theme.FontOffset("details")))
    end
    Theme.OnFontsChanged(resizeModel)
    resizeModel()

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", model, "TOPRIGHT", 14, -6)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "", "details")
    status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -8)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")

    local facts = ns.Widgets.CreateFactList(panel, 124)
    facts.frame:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -10)
    facts.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    -- The dates need the full width, so they follow below the model.
    local history = ns.Widgets.CreateFactList(panel, 100)
    history.frame:SetPoint("TOPLEFT", model, "BOTTOMLEFT", 0, -12)
    history.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local zones = Theme.CreateMutedText(panel, "", "details")
    zones:SetPoint("TOPLEFT", history.frame, "BOTTOMLEFT", 0, -10)
    zones:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    zones:SetJustifyH("LEFT")
    zones:SetJustifyV("TOP")

    -- Loot or stock, quests, places and notes, one group per kind.
    local links = ns.Widgets.CreateLinkList(panel, function()
        object:SetEntry(object.entry)
    end)
    links.scroll:SetPoint("TOPLEFT", zones, "BOTTOMLEFT", 0, -28)
    links.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 50)
    links:SetEmptyText(L["No loot recorded"])

    local forget = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    forget:SetSize(100, 22)
    forget:SetPoint("BOTTOMLEFT", 16, 16)
    forget:SetText(L["Forget"])

    local buttons = ns.Widgets.CreateRecordButtons(panel, "bestiary")

    local function showEmpty()
        model:Hide()
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        facts:SetFacts({})
        history:SetFacts({})
        zones:SetText("")
        links.scroll:Hide()
        links:SetData({})
        buttons:SetRecord(nil)
        forget:Hide()
    end

    function object:SetEntry(entry)
        local creatureChanged = not entry or not self.entry or self.entry.id ~= entry.id
        self.entry = entry
        if not entry then
            showEmpty()
            return
        end

        local displayName = entry.name or (L["Unknown creature #%d"]):format(entry.id)
        name:SetText(displayName)
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])

        local statusLines = { (L["Seen %d times"]):format(entry.sightings or 0) }
        if entry.kind == "mob" then
            table.insert(statusLines, 1, (L["Kills: %d"]):format(entry.kills or 0))
        end
        status:SetText(table.concat(statusLines, "   "))

        facts:SetFacts(creatureFacts(entry))
        history:SetFacts(historyFacts(entry))

        local names = zoneList(entry)
        if #names > 0 then
            zones:SetText((L["Zones: %d"]):format(#names) .. "\n" .. table.concat(names, ", "))
        else
            zones:SetText((L["Zones: %d"]):format(0))
        end

        local spots = {}
        Locations.Append(spots, entry, displayName, "creature")
        buttons:SetRecord(entry.id, displayName, spots)

        local data = {}
        ns.Widgets.AppendGroups(data, detailGroups(entry, spots), "creature:")
        links.scroll:SetShown(#data > 0 or entry.kind == "mob")
        links:SetData(data)
        if creatureChanged then
            links:ScrollToTop()
        end

        forget:Show()
        model:Show()

        local creatureID = entry.id
        local ok = pcall(function()
            model:SetCreature(creatureID)
        end)

        if not ok then
            model:Hide()
        end
    end

    forget:SetScript("OnClick", function()
        local entry = object.entry
        if entry then
            Bestiary.Forget(entry.kind, entry.id)
            object:SetEntry(nil)
        end
    end)

    object.panel = panel
    object.model = model
    object.links = links
    object.buttons = buttons
    object.facts = facts
    object.history = history
    showEmpty()

    return object
end
