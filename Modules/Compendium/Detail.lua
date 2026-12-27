local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Grouping = ns.Grouping
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local Vendor = ns.Services.Vendor
local AuctionPrices = ns.Services.AuctionPrices
local QuestItems = ns.Services.QuestItems
local LootCodec = ns.Services.LootCodec
local Locations = ns.Services.Locations
local Quests = ns.Services.Quests
local Fishing = ns.Services.Fishing
local Gathering = ns.Services.Gathering
local LinkRows = ns.Widgets.LinkRows

local ZONE_INDENT = 14

local CompendiumDetail = {}
ns.Modules.CompendiumDetail = CompendiumDetail

local function creatureName(creatureID)
    local npc = Bestiary.Find(creatureID)
    return (npc and npc.name) or (L["Unknown creature #%d"]):format(creatureID)
end

local function compareZoneTitles(left, right)
    if left.hasZone ~= right.hasZone then
        return left.hasZone
    end

    return left.title < right.title
end

-- Ranks zones by their best row, which is the first one in a sorted list.
local function compareZoneRanks(left, right)
    if left.hasZone ~= right.hasZone then
        return left.hasZone
    end

    return left.rank < right.rank
end

-- Puts creature rows below one nested header per zone, unknown zones last. The
-- rows keep their order inside each zone.
local function groupByZone(rows, groupKey, compare)
    local zones = {}
    local ordered = {}
    for index = 1, #rows do
        local row = rows[index]
        local creature = Bestiary.Find(row.target)
        local maps = creature and creature.maps
        local key, title = Grouping.ZoneGroup(maps)
        local zone = zones[key]
        if not zone then
            zone = {
                key = key,
                title = title,
                hasZone = Grouping.PrimaryZone(maps) ~= nil,
                rank = index,
                indent = ZONE_INDENT,
                rows = {},
            }
            zones[key] = zone
            ordered[#ordered + 1] = zone
        end

        row.indent = ZONE_INDENT
        zone.rows[#zone.rows + 1] = row
    end

    table.sort(ordered, compare)

    local grouped = {}
    ns.Widgets.AppendGroups(grouped, ordered, "itemsource:" .. groupKey .. ":", true)
    return grouped
end

local function placeRows(itemID, places, toRow, sampleFormat)
    local rows = {}
    local isQuestItem = QuestItems.Kind(itemID) == "item"
    for index, source in ipairs(places) do
        local row = toRow(source.key)
        row.chance = ns.Widgets.SetDropChance(row, source.count, source.total, isQuestItem, sampleFormat)
        rows[index] = row
    end

    table.sort(rows, function(left, right)
        if left.chance ~= right.chance then
            return left.chance > right.chance
        elseif left.text ~= right.text then
            return left.text < right.text
        end

        return left.key < right.key
    end)

    return rows
end

-- Sorted by price, cheapest first. Offers without a known price come last.
local function sortedOffers(itemID)
    local offers = {}
    local source = Items.Vendors(itemID)
    for index = 1, #source do
        offers[index] = source[index]
    end

    table.sort(offers, function(left, right)
        local leftPrice = left.price or math.huge
        local rightPrice = right.price or math.huge
        if leftPrice ~= rightPrice then
            return leftPrice < rightPrice
        end

        return creatureName(left.creatureID) < creatureName(right.creatureID)
    end)

    return offers
end

local function offerRows(offers)
    local rows = {}
    for index = 1, #offers do
        local offer = offers[index]
        local text = creatureName(offer.creatureID)
        if offer.available and offer.available >= 0 then
            text = text .. " (" .. (L["Limited: %d"]):format(offer.available) .. ")"
        end

        rows[index] = {
            key = "offer:" .. offer.creatureID,
            moduleID = "bestiary",
            target = offer.creatureID,
            text = text,
            icon = Constants.icons.vendor,
            portrait = offer.creatureID,
            value = Vendor.FormatPrice(offer.price),
        }
    end

    return rows
end

-- `quests` is a list of { questID, count }.
local function questRows(quests, keyPrefix)
    local rows = {}
    for index = 1, #quests do
        local quest = quests[index]
        rows[index] = LinkRows.Quest(quest.questID, "x" .. quest.count)
        rows[index].key = keyPrefix .. quest.questID
    end

    return rows
end

-- The quest givers who handed the item over when their quest was accepted, with
-- the quest title as value. Givers that are not known yet are left out.
local function giverRows(handovers)
    local rows = {}
    for _, handover in ipairs(handovers) do
        local quest = Quests.Get(handover.questID)
        local title = Quests.Title(handover.questID)
        local row
        if quest and quest.g then
            row = LinkRows.Creature(quest.g, title)
        elseif quest and quest.gn then
            row = { text = quest.gn, icon = Constants.icons.item, value = title }
        end
        if row then
            row.key = "giver:" .. handover.questID
            rows[#rows + 1] = row
        end
    end

    return rows
end

-- How the item is found in the world, for the style of its map pins.
local function spotKind(itemID)
    local gathered = Gathering.PlacesFor(itemID)[1]
    if gathered then
        return gathered.kind
    end

    return #Fishing.PlacesFor(itemID) > 0 and "fishing" or "item"
end

-- Every known place to get the item. The label says who or what is there.
local function sourceSpots(itemID, gatheredSpots)
    local spots = {}
    for index = 1, #gatheredSpots do
        spots[index] = gatheredSpots[index]
    end

    local added = {}
    local function addCreature(creatureID)
        if not added[creatureID] then
            added[creatureID] = true
            Locations.Append(spots, Bestiary.Find(creatureID), creatureName(creatureID), "creature")
        end
    end

    for _, offer in ipairs(Items.Vendors(itemID)) do
        addCreature(offer.creatureID)
    end
    for _, creatureID in ipairs(Items.Sources(itemID)) do
        addCreature(creatureID)
    end

    return spots
end

local function recipeRows(itemID)
    local rows = {}
    local recipes = Items.Recipes(itemID)
    for index = 1, #recipes do
        local recipeID = recipes[index]
        local recipe = ns.recipesDB.recipes[recipeID] or {}
        local name = recipe.n or (L["Recipe #%d"]):format(recipeID)
        local profession = recipe.p or L["Unknown profession"]
        local status = ns.characterDB.meta.recipesKnown[recipeID] and L["learned"] or L["seen"]
        rows[index] = {
            key = "recipe:" .. recipeID,
            moduleID = "recipes",
            target = recipeID,
            text = ("%s (%s, %s)"):format(name, profession, status),
            icon = Constants.icons.recipe,
            value = "x" .. (LootCodec.Decode(recipe.r)[itemID] or 1),
        }
    end

    return rows
end

local function historyFacts(item)
    local facts = {}
    if item and item.s then
        facts[#facts + 1] = { L["Added"], ns.Widgets.RecordText(item.s, item.sb) }
    end
    if item and item.l then
        facts[#facts + 1] = { L["Last found"], ns.Widgets.RecordText(item.l, item.lb) }
    end

    return facts
end

function CompendiumDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(64, 64)
    icon:SetPoint("TOPLEFT", 16, -16)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Theme.AddTitleBar(panel, icon, 16)

    local questMark = panel:CreateTexture(nil, "OVERLAY")
    questMark:Hide()

    local iconButton = CreateFrame("Button", nil, panel)
    iconButton:SetPoint("TOPLEFT", icon)
    iconButton:SetSize(64, 64)

    local errandButton = ns.Widgets.CreateErrandButton(panel)
    errandButton:SetPoint("TOPRIGHT", -12, -12)

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -4)
    name:SetPoint("RIGHT", errandButton, "LEFT", -8, 0)
    name:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "", "details")
    status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")

    local history = ns.Widgets.CreateFactList(panel, 100)
    history.frame:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -12)
    history.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local body = Theme.CreateText(panel, "GameFontHighlightSmall", "", "details")
    body:SetPoint("TOPLEFT", history.frame, "BOTTOMLEFT", 0, -8)
    body:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")

    -- Where the item comes from and what it is used for, one group per kind.
    local sources = ns.Widgets.CreateLinkList(panel, function()
        object:SetEntry(object.entry)
    end)
    sources.scroll:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -10)
    sources.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "compendium")

    local function showEmpty()
        icon:SetTexture(Constants.icons.item)
        icon:SetDesaturated(true)
        icon:SetAlpha(0.4)
        questMark:Hide()
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        history:SetFacts({})
        body:SetText("")
        sources:SetData({})
        sources.scroll:Hide()
        buttons:SetRecord(nil)
        errandButton:SetItem(nil)
    end

    function object:SetEntry(entry)
        local itemChanged = not entry or not self.entry or self.entry.id ~= entry.id
        self.entry = entry
        if not entry then
            showEmpty()
            return
        end

        icon:SetDesaturated(false)
        icon:SetAlpha(1)
        icon:SetTexture(ns.Compat.ItemIcon(entry.id) or Constants.icons.item)

        name:SetText(entry.name or (L["Item #%d"]):format(entry.id))
        if entry.quality then
            name:SetTextColor(Constants.QualityColor(entry.quality))
        else
            name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        end

        status:SetText((L["Found in total: %d"]):format(entry.found or 0))

        local lines = {}
        if ns.db and ns.db.options.showIDs then
            lines[#lines + 1] = "ID: " .. entry.id
        end

        local offers = sortedOffers(entry.id)
        if #offers > 0 then
            lines[#lines + 1] = (L["Vendor price: %s"]):format(Vendor.FormatPrice(offers[1].price))
        end
        if ns.db and ns.db.options.showAuctionPrices then
            local price, source, age, wholeDays = AuctionPrices.Get(entry.id)
            if price then
                lines[#lines + 1] = (L["Auction price: %s (%s)"]):format(
                    Vendor.FormatPrice(price),
                    AuctionPrices.SourceText(source, age, wholeDays)
                )
            end
        end

        local item = Items.Get(entry.id)
        history:SetFacts(historyFacts(item))
        if item and item.o then
            lines[#lines + 1] = (L["Gathered from: %s"]):format(item.o)
        end

        local questKind = QuestItems.Kind(entry.id)
        ns.Widgets.SetQuestMark(questMark, icon, questKind)
        if questKind then
            table.insert(lines, 1, ns.Widgets.QuestMarkLabel(questKind))
        end
        if item and item.b then
            lines[#lines + 1] = (L["Starts the quest: %s"]):format(Quests.Title(item.b))
        end

        local displayName = entry.name or (L["Item #%d"]):format(entry.id)
        local gatheredSpots = {}
        Locations.Append(gatheredSpots, item, item and item.o or displayName, spotKind(entry.id), entry.id)
        buttons:SetRecord(entry.id, displayName, sourceSpots(entry.id, gatheredSpots))
        errandButton:SetItem(entry.id)

        local groups = {}
        local drops = LinkRows.Drops(entry.id)
        local needs = questRows(QuestItems.NeededBy(entry.id), "need:")
        local quests = questRows(Items.Quests(entry.id), "quest:")
        local handedOver = Items.HandedOverBy(entry.id)
        local handovers = questRows(handedOver, "handover:")
        local recipes = recipeRows(entry.id)
        LinkRows.AddGroup(groups, "giver", L["Received from: %d"], giverRows(handedOver))
        LinkRows.AddGroup(
            groups,
            "vendor",
            L["Sold by: %d"],
            groupByZone(offerRows(offers), "vendor", compareZoneTitles),
            #offers
        )
        LinkRows.AddGroup(groups, "drop", L["Dropped by: %d"], groupByZone(drops, "drop", compareZoneRanks), #drops)
        LinkRows.AddGroup(
            groups,
            "fishing",
            L["Caught at: %d"],
            placeRows(entry.id, Fishing.PlacesFor(entry.id), LinkRows.Fishing, L["%d of %d catches"])
        )
        LinkRows.AddGroup(
            groups,
            "gathering",
            L["Gathered at: %d"],
            placeRows(entry.id, Gathering.PlacesFor(entry.id), LinkRows.Gathering, L["%d of %d gathers"])
        )
        LinkRows.AddGroup(groups, "need", L["Needed for quests: %d"], needs)
        LinkRows.AddGroup(groups, "quest", L["Quest rewards: %d"], quests)
        LinkRows.AddGroup(groups, "handover", L["Handed over by quests: %d"], handovers)
        LinkRows.AddGroup(groups, "recipe", L["Needed for: %d"], recipes)
        local hasSource = #groups > 0
        LinkRows.AddGroup(groups, "locations", L["Locations: %d"], LinkRows.Locations(gatheredSpots))
        LinkRows.AddGroup(groups, "notes", L["Notes: %d"], LinkRows.Notes("compendium", entry.id))

        if not hasSource and not (item and item.o) then
            lines[#lines + 1] = L["No known source"]
        end

        body:SetText(table.concat(lines, "\n"))

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "itemsource:")
        sources.scroll:SetShown(#data > 0)
        sources:SetData(data)
        if itemChanged then
            sources:ScrollToTop()
        end
    end

    iconButton:SetScript("OnEnter", function(self)
        local entry = object.entry
        if not entry then
            return
        end

        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(entry.id)
        GameTooltip:Show()
    end)

    iconButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    iconButton:SetScript("OnClick", function()
        if object.entry then
            ns.Widgets.LinkToChat("item", object.entry.id)
        end
    end)

    object.panel = panel
    object.history = history
    object.sources = sources
    object.buttons = buttons
    showEmpty()

    return object
end
