local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Fishing = ns.Services.Fishing
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local LinkRows = ns.Widgets.LinkRows

local FishingDetail = {}
ns.Modules.FishingDetail = FishingDetail

-- Caught items, highest catch chance first.
local function catchRows(place)
    local rows = {}
    for itemID, count in pairs(LootCodec.Decode(place.loot)) do
        local row = LinkRows.Item(itemID)
        ns.Widgets.SetDropChance(row, count, place.catches, row.questKind == "item", L["%d of %d catches"])
        row.count = count
        rows[#rows + 1] = row
    end

    table.sort(rows, function(left, right)
        if left.count ~= right.count then
            return left.count > right.count
        elseif left.text ~= right.text then
            return left.text < right.text
        end

        return left.itemID < right.itemID
    end)

    return rows
end

local function ownSkillText()
    local skill, maximum, modifier = ns.Compat.FishingSkill()
    if not skill then
        return L["not learned"]
    end

    local text = ("%d / %d"):format(skill, maximum)
    return modifier > 0 and ("%s (+%d)"):format(text, modifier) or text
end

local function placeFacts(place)
    local facts = {}
    local zone = ns.Compat.MapName(place.mapID)
    if zone then
        facts[1] = { L["Zone"], zone }
    end

    facts[#facts + 1] = { L["Catches"], tostring(place.catches) }
    facts[#facts + 1] = { L["First catch"], ns.Util.FormatRecentTime(place.firstSeen) }
    facts[#facts + 1] = { L["Last catch"], ns.Util.FormatRecentTime(place.lastSeen) }
    if place.skillMin then
        local range = place.skillMin == place.skillMax and tostring(place.skillMin)
            or ("%d-%d"):format(place.skillMin, place.skillMax)
        facts[#facts + 1] = { L["Caught with skill"], range }
    end
    facts[#facts + 1] = { L["Your fishing skill"], ownSkillText() }

    return facts
end

function FishingDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local name = Theme.CreateText(panel, "GameFontNormalLarge", "")
    name:SetPoint("TOPLEFT", 16, -16)
    name:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    name:SetJustifyH("LEFT")

    local facts = ns.Widgets.CreateFactList(panel, 140)
    facts.frame:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -10)
    facts.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local links = ns.Widgets.CreateLinkList(panel, function()
        object:SetPlace(object.placeKey)
    end)
    links.scroll:SetPoint("TOPLEFT", facts.frame, "BOTTOMLEFT", 0, -10)
    links.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "fishing")

    function object:SetPlace(key)
        local place = key and Fishing.Get(key)
        local changed = self.placeKey ~= key
        self.placeKey = place and key or nil
        if not place then
            name:SetText(L["No selection"])
            name:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
            facts:SetFacts({})
            links:SetData({})
            links.scroll:Hide()
            buttons:SetRecord(nil)
            return
        end

        local title = Fishing.Title(place)
        name:SetText(title)
        name:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        facts:SetFacts(placeFacts(place))

        local spots = {}
        Locations.Append(spots, place, title)
        buttons:SetRecord(key, title, spots)

        local groups = {}
        LinkRows.AddGroup(groups, "catches", L["Caught: %d"], catchRows(place))
        LinkRows.AddGroup(groups, "locations", L["Locations: %d"], LinkRows.Locations(spots))
        LinkRows.AddGroup(groups, "notes", L["Notes: %d"], LinkRows.Notes("fishing", key))

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "fishingdetail:")
        links.scroll:SetShown(#data > 0)
        links:SetData(data)
        if changed then
            links:ScrollToTop()
        end
    end

    object.panel = panel
    object.facts = facts
    object.links = links
    object.buttons = buttons
    object:SetPlace(nil)

    return object
end
