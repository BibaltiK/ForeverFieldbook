local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec

local RecipesDetail = {}
ns.Modules.RecipesDetail = RecipesDetail

-- Only items recorded in the compendium can be opened there. The others have
-- not been found yet and are greyed out.
local function itemRow(key, itemID, count)
    local known = Items.Get(itemID) ~= nil
    return {
        key = key .. ":" .. itemID,
        itemID = itemID,
        moduleID = "compendium",
        target = known and itemID or nil,
        unknown = not known,
        questKind = ns.Services.QuestItems.Kind(itemID),
        text = Items.Name(itemID) or (L["Item #%d"]):format(itemID),
        icon = ns.Compat.ItemIcon(itemID) or Constants.icons.item,
        value = count and "x" .. count,
    }
end

local function reagentRows(reagents)
    local rows = {}
    for itemID, count in pairs(LootCodec.Decode(reagents)) do
        rows[#rows + 1] = itemRow("reagent", itemID, count)
    end

    table.sort(rows, function(left, right)
        if left.text ~= right.text then
            return left.text < right.text
        end

        return left.itemID < right.itemID
    end)

    return rows
end

function RecipesDetail.Build(parent)
    local object = {}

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

    local body = Theme.CreateText(panel, "GameFontHighlightSmall", "", "details")
    body:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -10)
    body:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")

    local items = ns.Widgets.CreateLinkList(panel, function()
        object:SetEntry(object.entry)
    end)
    items.scroll:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -10)
    items.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "recipes")

    local function showEmpty()
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        body:SetText("")
        items:SetData({})
        items.scroll:Hide()
        buttons:SetRecord(nil)
    end

    function object:SetEntry(entry)
        local recipeChanged = not entry or not self.entry or self.entry.id ~= entry.id
        self.entry = entry
        if not entry then
            showEmpty()
            return
        end

        local displayName = entry.name or (L["Recipe #%d"]):format(entry.id)
        name:SetText(displayName)
        buttons:SetRecord(entry.id, displayName)
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        status:SetText(
            ("%s   %s"):format(entry.profession or L["Unknown profession"], entry.known and L["learned"] or L["seen"])
        )

        body:SetText(ns.db and ns.db.options.showIDs and "ID: " .. entry.id or "")

        local groups = {}
        if entry.outputID then
            groups[1] = { key = "result", title = L["Result"], rows = { itemRow("result", entry.outputID) } }
        end
        local reagents = reagentRows(entry.reagents)
        if #reagents > 0 then
            groups[#groups + 1] = { key = "reagents", title = L["Reagents"], rows = reagents }
        end
        ns.Widgets.LinkRows.AddGroup(groups, "notes", L["Notes: %d"], ns.Widgets.LinkRows.Notes("recipes", entry.id))

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "recipeitems:")
        items.scroll:SetShown(#data > 0)
        items:SetData(data)
        if recipeChanged then
            items:ScrollToTop()
        end
    end

    object.panel = panel
    object.items = items
    object.buttons = buttons
    showEmpty()

    return object
end
