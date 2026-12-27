local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Compat = ns.Compat
local Crafting = ns.Services.Crafting
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec
local Vendor = ns.Services.Vendor
local AuctionPrices = ns.Services.AuctionPrices
local LinkRows = ns.Widgets.LinkRows
local Util = ns.Util

local CraftingDetail = {}
ns.Modules.CraftingDetail = CraftingDetail

-- Sources shown below each reagent of the calculator.
local MAX_SOURCES = 3
local SOURCE_INDENT = 16
local MISSING_COLOR = { 1, 0.35, 0.3 }
local LOSS_COLOR = { 1, 0.35, 0.3 }

local function itemRow(key, itemID, value)
    local known = Items.Get(itemID) ~= nil
    return {
        key = key .. ":" .. itemID,
        itemID = itemID,
        moduleID = "compendium",
        target = known and itemID or nil,
        unknown = not known,
        text = Items.Name(itemID) or (L["Item #%d"]):format(itemID),
        icon = Compat.ItemIcon(itemID) or Constants.icons.item,
        value = value,
    }
end

-- Merchants, gathering places and creatures that give the reagent.
local function addSources(rows, itemID)
    local added = 0
    local function add(row)
        if added < MAX_SOURCES then
            row.key = itemID .. ":" .. row.key
            row.indent = SOURCE_INDENT
            rows[#rows + 1] = row
            added = added + 1
        end
    end

    for _, offer in ipairs(Items.Vendors(itemID)) do
        add(LinkRows.Creature(offer.creatureID, offer.price and Vendor.FormatPrice(offer.price) or L["Merchant"]))
    end
    for _, place in ipairs(ns.Services.Gathering.PlacesFor(itemID)) do
        add(LinkRows.Gathering(place.key, L["%d |4gather:gathers;"]:format(place.count)))
    end
    for _, creatureID in ipairs(Items.Sources(itemID)) do
        add(LinkRows.Creature(creatureID, L["Loot"]))
    end
end

-- The reagents of `times` crafts with the amount in the bags, and their sources.
local function reagentRows(recipe, times)
    local reagents = {}
    for itemID, count in pairs(LootCodec.Decode(recipe.r)) do
        reagents[#reagents + 1] = { itemID = itemID, count = count * times, name = Items.Name(itemID) or "" }
    end
    table.sort(reagents, function(left, right)
        if left.name ~= right.name then
            return left.name < right.name
        end
        return left.itemID < right.itemID
    end)

    local rows = {}
    for _, reagent in ipairs(reagents) do
        local owned = Compat.ItemCount(reagent.itemID)
        -- Like the professions window: the amount in the bags of the amount needed.
        local row = itemRow("material", reagent.itemID, ("%d / %d"):format(owned, reagent.count))
        row.valueColor = owned < reagent.count and MISSING_COLOR or Theme.colors.positive
        rows[#rows + 1] = row
        addSources(rows, reagent.itemID)
    end

    return rows
end

local function priceRow(key, text, copper, color)
    return {
        key = "price:" .. key,
        text = text,
        value = copper and Vendor.FormatPrice(copper) or L["Unknown"],
        valueColor = color,
    }
end

-- Merchant price of the reagents against what the result fetches at a
-- merchant and at the auction house. The profit uses the better of the two.
local function profitRows(entry, times)
    local recipe = entry.recipe
    local items = Crafting.Yield(entry.craft, recipe) * times
    local cost, unpriced = Crafting.Cost(recipe, times)
    local value = Crafting.Value(recipe, items)
    local rows = {
        priceRow("cost", L["Reagents from merchants"], cost),
        priceRow("value", L["Sale value of the result"], value),
    }

    local auction, source, age, wholeDays
    if recipe.o and ns.db and ns.db.options.showAuctionPrices then
        auction, source, age, wholeDays = Crafting.AuctionValue(recipe, items)
    end
    if auction then
        local text = L["Auction price (%s)"]:format(AuctionPrices.SourceText(source, age, wholeDays))
        rows[#rows + 1] = priceRow("auction", text, auction)
    end

    local atAuction = auction and (not value or auction > value)
    local best = atAuction and auction or value
    if best then
        local profit = best - cost
        local label
        if atAuction then
            label = profit >= 0 and L["Profit at the auction house"] or L["Loss at the auction house"]
        else
            label = profit >= 0 and L["Profit at merchants"] or L["Loss at merchants"]
        end
        local color = profit >= 0 and Theme.colors.positive or LOSS_COLOR
        rows[#rows + 1] = priceRow("profit", label, math.abs(profit), color)
    end
    if unpriced > 0 then
        rows[#rows + 1] = { key = "price:unpriced", text = L["Reagents without a merchant price: %d"]:format(unpriced) }
    end

    return rows
end

local function characterRows(craft)
    local rows = {}
    for _, character in ipairs(Crafting.Characters(craft)) do
        rows[#rows + 1] = {
            key = "character:" .. character.name,
            text = character.name,
            icon = Constants.icons.encounter,
            value = L["%dx crafted"]:format(character.count),
        }
    end

    return rows
end

local function statusText(entry)
    local craft = entry.craft
    local profession = entry.recipe.p or L["Unknown profession"]
    if not craft then
        return ("%s   %s"):format(profession, L["Never crafted"])
    end

    return ("%s   %s   %s"):format(profession, L["%dx crafted"]:format(craft.c), L["%d items"]:format(craft.q))
end

local function bodyText(entry)
    local craft = entry.craft
    local lines = {}
    if craft then
        lines[#lines + 1] = L["First crafted: %s"]:format(Util.FormatTime(craft.firstSeen))
        lines[#lines + 1] = L["Last crafted: %s"]:format(Util.FormatRecentTime(craft.lastSeen))
        if craft.sk then
            lines[#lines + 1] = L["Skill at the last craft: %d"]:format(craft.sk)
        end
        if craft.ups then
            lines[#lines + 1] = L["Skill-ups from this recipe: %d (last at %d)"]:format(craft.ups, craft.upAt)
        end
    end
    if ns.db and ns.db.options.showIDs then
        lines[#lines + 1] = "ID: " .. entry.id
    end

    return table.concat(lines, "\n")
end

function CraftingDetail.Build(parent)
    local object = { times = 1 }

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", 16, -16)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "", "details")
    status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")
    Theme.AddTitleBar(panel, status, 16)

    local body = Theme.CreateText(panel, "GameFontHighlightSmall", "", "details")
    body:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -10)
    body:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")

    local timesLabel = Theme.CreateText(panel, "GameFontHighlightSmall", L["Crafts to plan:"], "details")
    timesLabel:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -12)

    local timesField = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    timesField:SetSize(50, 20)
    timesField:SetPoint("LEFT", timesLabel, "RIGHT", 10, 0)
    timesField:SetAutoFocus(false)
    timesField:SetNumeric(true)
    timesField:SetMaxLetters(4)
    timesField:SetText("1")

    -- Adds the items of the planned crafts to the errands of this character.
    local addButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    addButton:SetSize(150, 22)
    addButton:SetPoint("LEFT", timesField, "RIGHT", 10, 0)
    addButton:SetText(L["To the errands"])
    addButton:SetScript("OnClick", function()
        local entry = object.entry
        local perCraft = ns.Services.Errands.PerCraft(entry.id, entry.recipe)
        ns.UI.Errands.Add(entry.recipe.o, object.times * perCraft, entry.id)
    end)

    local items = ns.Widgets.CreateLinkList(panel, function()
        object:SetEntry(object.entry)
    end)
    items.scroll:SetPoint("TOPLEFT", timesLabel, "BOTTOMLEFT", 0, -12)
    items.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)

    timesField:SetScript("OnTextChanged", function(field, userInput)
        if not userInput then
            return
        end
        object.times = math.max(1, tonumber(field:GetText()) or 1)
        object:SetEntry(object.entry)
    end)
    timesField:SetScript("OnEnterPressed", timesField.ClearFocus)
    timesField:SetScript("OnEscapePressed", timesField.ClearFocus)

    local function showEmpty()
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        body:SetText("")
        timesLabel:Hide()
        timesField:Hide()
        addButton:Hide()
        items:SetData({})
        items.scroll:Hide()
    end

    -- `entry` is { id, recipe, craft }; craft is nil for a recipe never crafted.
    function object:SetEntry(entry)
        local recipeChanged = not entry or not self.entry or self.entry.id ~= entry.id
        self.entry = entry
        if not entry then
            showEmpty()
            return
        end

        name:SetText(Crafting.Name(entry.id))
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        status:SetText(statusText(entry))
        body:SetText(bodyText(entry))
        timesLabel:Show()
        timesField:Show()
        -- Only recipes of this character that make an item can be planned.
        addButton:SetShown(entry.recipe.o ~= nil and ns.characterDB.meta.recipesKnown[entry.id] == true)

        local groups = {}
        local result = {}
        if entry.recipe.o then
            result[1] = itemRow("result", entry.recipe.o, entry.craft and "x" .. entry.craft.q or nil)
        end
        result[#result + 1] = LinkRows.Recipe(entry.id, L["Recipe"])
        groups[1] = { key = "result", title = L["Result"], rows = result }

        local reagents = reagentRows(entry.recipe, self.times)
        if #reagents > 0 then
            groups[#groups + 1] = {
                key = "reagents",
                title = L["Reagents for %d crafts"]:format(self.times),
                rows = reagents,
            }
            groups[#groups + 1] = { key = "profit", title = L["Cost and profit"], rows = profitRows(entry, self.times) }
        end
        if entry.craft and ns.dataMode == "account" then
            groups[#groups + 1] = { key = "characters", title = L["Per character"], rows = characterRows(entry.craft) }
        end

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "craftingitems:")
        items.scroll:Show()
        items:SetData(data)
        if recipeChanged then
            items:ScrollToTop()
        end
    end

    object.panel = panel
    object.items = items
    object.timesField = timesField
    object.addButton = addButton
    showEmpty()

    return object
end
