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

local function entryFacts(entry)
    local facts = { { L["Kind"], kindLabel(entry.kind) } }
    if entry.kind == "mount" or entry.kind == "pet" then
        facts[2] = { L["Status"], entry.collected and L["Collected"] or L["Not collected"] }
    else
        facts[2] = { L["Status"], L["Tracked"] }
        if entry.count and entry.count > 0 then
            facts[3] = { L["In bags"], tostring(entry.count) }
        end
    end
    if ns.db and ns.db.options.showIDs then
        facts[#facts + 1] = { "ID", tostring(entry.id) }
    end

    return facts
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

    local iconButton = CreateFrame("Button", nil, panel)
    iconButton:SetPoint("TOPLEFT", icon)
    iconButton:SetSize(64, 64)

    local head = ns.Widgets.CreateDetailHead(panel, { L["Item"] }, { artWidth = 64, artHeight = 64 })

    local untrack = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    untrack:SetSize(140, 22)
    untrack:SetPoint("BOTTOMLEFT", 16, 16)
    untrack:SetText(L["Untrack"])

    local function showEmpty()
        icon:SetTexture(Constants.icons.item)
        icon:SetDesaturated(true)
        icon:SetAlpha(0.4)
        head:Clear()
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

        local color = Theme.colors.accent
        if entry.kind == "item" and entry.quality then
            color = { Constants.QualityColor(entry.quality) }
        end
        head:SetRecord(displayName, color, entryFacts(entry))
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
