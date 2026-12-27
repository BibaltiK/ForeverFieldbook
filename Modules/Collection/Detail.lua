local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Collection = ns.Services.Collection

local CollectionDetail = {}
ns.Modules.CollectionDetail = CollectionDetail

local function kindLabel(kind)
    if kind == "mount" then
        return L["Mount"]
    elseif kind == "pet" then
        return L["Pet"]
    elseif kind == "toy" then
        return L["Toy"]
    end

    return L["Item"]
end

function CollectionDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(64, 64)
    icon:SetPoint("TOPLEFT", 16, -16)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Theme.AddTitleBar(panel, icon, 16)

    local iconButton = CreateFrame("Button", nil, panel)
    iconButton:SetPoint("TOPLEFT", icon)
    iconButton:SetSize(64, 64)

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -4)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "", "details")
    status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")

    local body = Theme.CreateText(panel, "GameFontHighlightSmall", "", "details")
    body:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -18)
    body:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")

    local untrack = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    untrack:SetSize(140, 22)
    untrack:SetPoint("BOTTOMLEFT", 16, 16)
    untrack:SetText(L["Untrack"])

    local function showEmpty()
        icon:SetTexture(Constants.icons.item)
        icon:SetDesaturated(true)
        icon:SetAlpha(0.4)
        name:SetText(L["No selection"])
        name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        body:SetText("")
        untrack:Hide()
    end

    function object:SetEntry(entry)
        self.entry = entry
        if not entry then
            showEmpty()
            return
        end

        icon:SetDesaturated(false)
        icon:SetAlpha(1)
        icon:SetTexture(entry.icon or Constants.icons.item)

        local displayName = entry.name or (L["Item #%d"]):format(entry.id)
        name:SetText(displayName)

        if entry.kind == "item" and entry.quality then
            name:SetTextColor(Constants.QualityColor(entry.quality))
        elseif entry.collected then
            name:SetTextColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3])
        else
            name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        end

        local lines = { kindLabel(entry.kind) }
        if entry.kind == "mount" or entry.kind == "pet" then
            lines[#lines + 1] = entry.collected and L["Collected"] or L["Not collected"]
        else
            lines[#lines + 1] = L["Tracked"]
            if entry.count and entry.count > 0 then
                lines[#lines + 1] = (L["In bags: %d"]):format(entry.count)
            end
        end

        if ns.db and ns.db.options.showIDs then
            lines[#lines + 1] = "ID: " .. entry.id
        end

        status:SetText(lines[1])
        body:SetText(table.concat(lines, "\n", 2))
        untrack:SetShown(entry.kind == "item" or entry.kind == "toy")
    end

    iconButton:SetScript("OnEnter", function(self)
        local entry = object.entry
        if not entry then
            return
        end

        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if entry.kind == "mount" and entry.spellID then
            GameTooltip:SetMountBySpellID(entry.spellID)
        elseif entry.kind == "item" or entry.kind == "toy" then
            GameTooltip:SetItemByID(entry.id)
        else
            GameTooltip:SetText(entry.name or (L["Item #%d"]):format(entry.id))
        end
        GameTooltip:Show()
    end)

    iconButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Mounts link their spell, items and toys themselves.
    iconButton:SetScript("OnClick", function()
        local entry = object.entry
        if not entry then
            return
        end

        if entry.kind == "mount" then
            ns.Widgets.LinkToChat("spell", entry.spellID)
        elseif entry.kind == "item" or entry.kind == "toy" then
            ns.Widgets.LinkToChat("item", entry.id)
        end
    end)

    untrack:SetScript("OnClick", function()
        local entry = object.entry
        if entry then
            Collection.Untrack(entry.id)
        end
    end)

    object.panel = panel
    showEmpty()

    return object
end
