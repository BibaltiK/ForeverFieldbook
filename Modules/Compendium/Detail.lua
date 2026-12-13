local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local Vendor = ns.Services.Vendor
local LootCodec = ns.Services.LootCodec

local CompendiumDetail = {}
ns.Modules.CompendiumDetail = CompendiumDetail

local function creatureName(creatureID)
    local npc = Bestiary.Get("npc", creatureID) or Bestiary.Get("mob", creatureID)
    return (npc and npc.name) or (L["Unknown creature #%d"]):format(creatureID)
end

-- Creatures that drop the item, highest drop chance first. Creatures without
-- recorded kills have no known chance and come last.
local function dropRows(itemID)
    local rows = {}
    local sources = Items.Sources(itemID)
    for index = 1, #sources do
        local creatureID = sources[index]
        local mob = Bestiary.Get("mob", creatureID)
        local kills = mob and mob.kills or 0
        local drops = mob and LootCodec.Decode(mob.loot)[itemID] or 0
        local chance = kills > 0 and drops / kills * 100 or nil
        rows[index] = {
            key = "drop:" .. creatureID,
            moduleID = "bestiary",
            target = creatureID,
            text = creatureName(creatureID),
            icon = Constants.icons.bestiary,
            value = chance and ("%.1f%%"):format(chance) or "?",
            chance = chance or -1,
        }
    end

    table.sort(rows, function(left, right)
        if left.chance ~= right.chance then
            return left.chance > right.chance
        end

        return left.text < right.text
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
            icon = Constants.icons.collection,
            value = Vendor.FormatPrice(offer.price),
        }
    end

    return rows
end

local function questRows(itemID)
    local rows = {}
    local quests = Items.Quests(itemID)
    for index = 1, #quests do
        local reward = quests[index]
        local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(reward.questID)
        rows[index] = {
            key = "quest:" .. reward.questID,
            text = title or (L["Quest #%d"]):format(reward.questID),
            icon = Constants.icons.notes,
            value = "x" .. reward.count,
        }
    end

    return rows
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

local function addGroup(groups, key, title, rows)
    if #rows > 0 then
        groups[#groups + 1] = { key = key, title = title:format(#rows), rows = rows }
    end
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

    local iconButton = CreateFrame("Button", nil, panel)
    iconButton:SetPoint("TOPLEFT", icon)
    iconButton:SetSize(64, 64)

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -4)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "")
    status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")

    local body = Theme.CreateText(panel, "GameFontHighlightSmall", "")
    body:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -18)
    body:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")

    -- Where the item comes from and what it is used for, one group per kind.
    local sources = ns.Widgets.CreateLinkList(panel, function()
        object:SetEntry(object.entry)
    end)
    sources.scroll:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -10)
    sources.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)

    local function showEmpty()
        icon:SetTexture(Constants.icons.item)
        icon:SetDesaturated(true)
        icon:SetAlpha(0.4)
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        body:SetText("")
        sources:SetData({})
        sources.scroll:Hide()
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

        local item = Items.Get(entry.id)
        if item and item.o then
            lines[#lines + 1] = (L["Gathered from: %s"]):format(item.o)
        end

        local groups = {}
        addGroup(groups, "vendor", L["Sold by: %d"], offerRows(offers))
        addGroup(groups, "drop", L["Dropped by: %d"], dropRows(entry.id))
        addGroup(groups, "quest", L["Quest rewards: %d"], questRows(entry.id))
        addGroup(groups, "recipe", L["Needed for: %d"], recipeRows(entry.id))

        if #groups == 0 and not (item and item.o) then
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

    object.panel = panel
    object.sources = sources
    showEmpty()

    return object
end
