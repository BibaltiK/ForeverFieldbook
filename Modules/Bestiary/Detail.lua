local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec
local Vendor = ns.Services.Vendor

local BestiaryDetail = {}
ns.Modules.BestiaryDetail = BestiaryDetail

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
        rows[#rows + 1] = {
            key = "loot:" .. itemID,
            itemID = itemID,
            moduleID = "compendium",
            target = item and itemID,
            text = (item and item.n) or (L["Item #%d"]):format(itemID),
            icon = ns.Compat.ItemIcon(itemID) or Constants.icons.item,
            value = kills > 0 and string.format("%.1f%%", drops / kills * 100) or "",
            drops = drops,
        }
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

-- Appends the character that made the record when it is known.
local function byLine(withoutName, withName, timestamp, character)
    local time = ns.Util.FormatTime(timestamp)
    if character then
        return withName:format(time, character)
    end

    return withoutName:format(time)
end

local function levelLine(entry)
    if not entry.levelMin then
        return L["Level unknown"]
    end

    if entry.levelMin == entry.levelMax then
        return (L["Level %d"]):format(entry.levelMin)
    end

    return (L["Level %d-%d"]):format(entry.levelMin, entry.levelMax)
end

local function rarityLine(classification)
    local label = RARITY_LABELS[classification]
    if not label then
        return L["Rarity unknown"]
    end

    return (L["Rarity: %s"]):format(L[label])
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
            text = name,
            icon = ns.Compat.ItemIcon(stock.itemID) or Constants.icons.item,
            value = Vendor.FormatPrice(stock.price),
            color = limited and { Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3] } or nil,
        }
    end

    return rows
end

function BestiaryDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local model = CreateFrame("PlayerModel", nil, panel)
    model:SetSize(140, 180)
    model:SetPoint("TOPLEFT", 16, -16)
    model:SetCamDistanceScale(1.7)
    model:SetPortraitZoom(1)
    model:Hide()

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "")
    name:SetPoint("TOPLEFT", model, "TOPRIGHT", 14, -6)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "")
    status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -8)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")

    local dates = Theme.CreateText(panel, "GameFontHighlightSmall", "")
    dates:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -10)
    dates:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    dates:SetJustifyH("LEFT")
    dates:SetJustifyV("TOP")

    local zones = Theme.CreateMutedText(panel, "")
    zones:SetPoint("TOPLEFT", model, "BOTTOMLEFT", 0, -16)
    zones:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    zones:SetJustifyH("LEFT")
    zones:SetJustifyV("TOP")

    local lootTitle = Theme.CreateText(panel, "GameFontNormal", L["Loot"])
    lootTitle:SetPoint("TOPLEFT", zones, "BOTTOMLEFT", 0, -14)

    local lootList = ns.Widgets.CreateLinkList(panel)
    lootList.scroll:SetPoint("TOPLEFT", lootTitle, "BOTTOMLEFT", 0, -6)
    lootList.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 50)
    lootList:SetEmptyText(L["No loot recorded"])

    local forget = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    forget:SetSize(120, 22)
    forget:SetPoint("BOTTOMLEFT", 16, 16)
    forget:SetText(L["Forget"])

    local function showEmpty()
        model:Hide()
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        dates:SetText("")
        zones:SetText("")
        lootTitle:Hide()
        lootList.scroll:Hide()
        lootList:SetData({})
        forget:Hide()
    end

    function object:SetEntry(entry)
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

        local lines = {
            levelLine(entry),
            rarityLine(entry.classification),
        }
        local className = entry.vendor and Vendor.ClassName(entry.vendor.class)
        if entry.vendor then
            lines[#lines + 1] = (L["Merchant: %s"]):format(className or L["General merchant"])
        end
        if entry.firstSeen then
            lines[#lines + 1] =
                byLine(L["First seen: %s"], L["First seen: %s by %s"], entry.firstSeen, entry.firstSeenBy)
        end
        if entry.lastSeen then
            lines[#lines + 1] = byLine(L["Last seen: %s"], L["Last seen: %s by %s"], entry.lastSeen, entry.lastSeenBy)
        end
        if entry.lastKill then
            lines[#lines + 1] = byLine(L["Last kill: %s"], L["Last kill: %s by %s"], entry.lastKill, entry.lastKillBy)
        end
        if ns.db and ns.db.options.showIDs then
            lines[#lines + 1] = "ID: " .. entry.id
        end
        dates:SetText(table.concat(lines, "\n"))

        local names = zoneList(entry)
        if #names > 0 then
            zones:SetText((L["Zones: %d"]):format(#names) .. "\n" .. table.concat(names, ", "))
        else
            zones:SetText((L["Zones: %d"]):format(0))
        end

        local isMob = entry.kind == "mob"
        local showStock = not isMob and entry.vendor ~= nil
        lootTitle:SetText(showStock and L["Stock"] or L["Loot"])
        lootTitle:SetShown(isMob or showStock)
        lootList.scroll:SetShown(isMob or showStock)
        if isMob then
            lootList:SetData(lootRows(entry.loot, entry.kills or 0))
        elseif showStock then
            lootList:SetData(vendorRows(entry.vendor))
        else
            lootList:SetData({})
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
    object.lootList = lootList
    showEmpty()

    return object
end
