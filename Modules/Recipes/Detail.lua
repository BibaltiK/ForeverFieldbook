local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec

local RecipesDetail = {}
ns.Modules.RecipesDetail = RecipesDetail

local function itemName(itemID)
    return Items.Name(itemID) or (L["Item #%d"]):format(itemID)
end

local function reagentLines(reagents)
    local lines = {}
    for itemID, count in pairs(LootCodec.Decode(reagents)) do
        lines[#lines + 1] = { name = itemName(itemID), count = count }
    end

    table.sort(lines, function(left, right)
        return left.name < right.name
    end)

    for index = 1, #lines do
        lines[index] = ("%s x%d"):format(lines[index].name, lines[index].count)
    end

    return lines
end

function RecipesDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "")
    name:SetPoint("TOPLEFT", 16, -16)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "")
    status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")

    local body = Theme.CreateText(panel, "GameFontHighlightSmall", "")
    body:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -16)
    body:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")

    local function showEmpty()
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

        name:SetText(entry.name or (L["Recipe #%d"]):format(entry.id))
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        status:SetText(
            ("%s   %s"):format(entry.profession or L["Unknown profession"], entry.known and L["learned"] or L["seen"])
        )

        local lines = {}
        if entry.outputID then
            lines[#lines + 1] = (L["Result: %s"]):format(itemName(entry.outputID))
        end
        local reagents = reagentLines(entry.reagents)
        if #reagents > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = L["Reagents"]
            for index = 1, #reagents do
                lines[#lines + 1] = reagents[index]
            end
        end
        if ns.db and ns.db.options.showIDs then
            lines[#lines + 1] = "ID: " .. entry.id
        end

        body:SetText(table.concat(lines, "\n"))
    end

    object.panel = panel
    showEmpty()

    return object
end
