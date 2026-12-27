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

local function placeFacts(place)
    local facts = { ns.Widgets.ZoneFact({ place.mapID }) }
    facts[#facts + 1] = { L["Catches"], tostring(place.catches) }

    return facts
end

local function skillFacts(place)
    local facts = { { L["Your fishing skill"], ns.Widgets.SkillText(Enum.Profession.Fishing) } }
    if place.skillMin then
        local range = place.skillMin == place.skillMax and tostring(place.skillMin)
            or ("%d-%d"):format(place.skillMin, place.skillMax)
        facts[2] = { L["Caught with skill"], range }
    end

    return facts
end

local function historyFacts(place)
    return {
        { L["First catch"], ns.Widgets.RecordText(place.firstSeen, place.firstSeenBy) },
        { L["Last catch"], ns.Widgets.RecordText(place.lastSeen, place.lastSeenBy) },
    }
end

function FishingDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local head = ns.Widgets.CreateDetailHead(panel, { L["Place"], L["Skill"], L["History"] })

    local links = ns.Widgets.CreateLinkList(panel, function()
        object:SetPlace(object.placeKey)
    end)
    links.scroll:SetPoint("TOPLEFT", head.frame, "BOTTOMLEFT", 0, -ns.Widgets.HEAD_LIST_SPACE)
    links.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "fishing")

    function object:SetPlace(key)
        local place = key and Fishing.Get(key)
        local changed = self.placeKey ~= key
        self.placeKey = place and key or nil
        if not place then
            head:Clear()
            links:SetData({})
            links.scroll:Hide()
            buttons:SetRecord(nil)
            return
        end

        local title = Fishing.Title(place)
        head:SetRecord(title, Theme.colors.accent, placeFacts(place), skillFacts(place), historyFacts(place))

        local spots = {}
        Locations.Append(spots, place, title, "fishing", LootCodec.MostFrequent(place.loot))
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
    object.head = head
    object.links = links
    object.buttons = buttons
    object:SetPlace(nil)

    return object
end
