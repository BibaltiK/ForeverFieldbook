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

local function sourceNames(itemID)
    local names = {}
    local sources = Items.Sources(itemID)
    for index = 1, #sources do
        names[#names + 1] = creatureName(sources[index])
    end

    table.sort(names)
    return names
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

local function recipeLine(recipeID, itemID)
    local recipe = ns.recipesDB.recipes[recipeID] or {}
    local name = recipe.n or (L["Recipe #%d"]):format(recipeID)
    local profession = recipe.p or L["Unknown profession"]
    local status = ns.characterDB.meta.recipesKnown[recipeID] and L["learned"] or L["seen"]
    local amount = LootCodec.Decode(recipe.r)[itemID] or 1
    return ("%s x%d (%s, %s)"):format(name, amount, profession, status)
end

local function questLine(reward)
    local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(reward.questID)
    local name = title or (L["Quest #%d"]):format(reward.questID)
    return name .. "   x" .. reward.count
end

local function offerLine(offer)
    local line = creatureName(offer.creatureID) .. "   " .. Vendor.FormatPrice(offer.price)
    if offer.available and offer.available >= 0 then
        line = line .. "   (" .. (L["Limited: %d"]):format(offer.available) .. ")"
    end

    return line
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

    local function showEmpty()
        icon:SetTexture(Constants.icons.item)
        icon:SetDesaturated(true)
        icon:SetAlpha(0.4)
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        body:SetText("")
    end

    function object:SetEntry(entry)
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
            lines[#lines + 1] = (L["Sold by: %d"]):format(#offers)
            for index = 1, #offers do
                lines[#lines + 1] = offerLine(offers[index])
            end
        end

        local drops = sourceNames(entry.id)
        if #drops > 0 then
            lines[#lines + 1] = (L["Dropped by: %d"]):format(#drops)
            lines[#lines + 1] = table.concat(drops, "\n")
        end

        local quests = Items.Quests(entry.id)
        if #quests > 0 then
            lines[#lines + 1] = (L["Quest rewards: %d"]):format(#quests)
            for index = 1, #quests do
                lines[#lines + 1] = questLine(quests[index])
            end
        end

        local item = Items.Get(entry.id)
        if item and item.o then
            lines[#lines + 1] = (L["Gathered from: %s"]):format(item.o)
        end

        local recipes = Items.Recipes(entry.id)
        if #recipes > 0 then
            lines[#lines + 1] = (L["Needed for: %d"]):format(#recipes)
            for index = 1, #recipes do
                lines[#lines + 1] = recipeLine(recipes[index], entry.id)
            end
        end

        if #drops == 0 and #offers == 0 and #quests == 0 and #recipes == 0 and not (item and item.o) then
            lines[#lines + 1] = L["No known source"]
        end

        body:SetText(table.concat(lines, "\n"))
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
    showEmpty()

    return object
end
