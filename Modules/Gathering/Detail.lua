local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Gathering = ns.Services.Gathering
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local LinkRows = ns.Widgets.LinkRows

local GatheringDetail = {}
ns.Modules.GatheringDetail = GatheringDetail

local function sourceName(source)
    return source.name or L["Unknown source"]
end

-- Items of one source, highest chance first. Several sources can contain the
-- same item, so the row keys include the source.
local function itemRows(sourceKey, source)
    local rows = {}
    for itemID, count in pairs(LootCodec.Decode(source.loot)) do
        local row = LinkRows.Item(itemID)
        ns.Widgets.SetDropChance(row, count, source.count, row.questKind == "item", L["%d of %d gathers"])
        row.key = sourceKey .. ":" .. itemID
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

local function sourceTitle(source)
    if not source.skillMin then
        return ("%s: %d"):format(sourceName(source), source.count)
    end

    local range = source.skillMin == source.skillMax and tostring(source.skillMin)
        or ("%d-%d"):format(source.skillMin, source.skillMax)
    return L["%s: %d (skill %s)"]:format(sourceName(source), source.count, range)
end

-- One group per source, most gathered first; with `only` just that source.
local function sourceGroups(place, only)
    local groups = {}
    for key, source in pairs(place.sources) do
        if not only or key == only then
            groups[#groups + 1] = {
                key = key,
                title = sourceTitle(source),
                count = source.count,
                rows = itemRows(key, source),
            }
        end
    end

    table.sort(groups, function(left, right)
        if left.count ~= right.count then
            return left.count > right.count
        end

        return left.key < right.key
    end)

    return groups
end

local function placeFacts(place)
    local facts = { ns.Widgets.ZoneFact({ place.mapID }) }
    facts[#facts + 1] = { L["Gathered"], tostring(place.gathers) }

    return facts
end

-- The player's skill in each profession that gathers here.
local function skillFacts(place)
    local facts = {}
    for _, kind in ipairs(Gathering.kinds) do
        if Gathering.Count(place, kind.id) > 0 then
            facts[#facts + 1] = { L[kind.label], ns.Widgets.SkillText(kind.profession) }
        end
    end

    return facts
end

local function historyFacts(place)
    return {
        { L["First gathered"], ns.Widgets.RecordText(place.firstSeen, place.firstSeenBy) },
        { L["Last gathered"], ns.Widgets.RecordText(place.lastSeen, place.lastSeenBy) },
    }
end

function GatheringDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local head = ns.Widgets.CreateDetailHead(panel, { L["Place"], L["Skill"], L["History"] })

    local links = ns.Widgets.CreateLinkList(panel, function()
        object:SetPlace(object.placeKey, object.sourceKey)
    end)
    links.scroll:SetPoint("TOPLEFT", head.frame, "BOTTOMLEFT", 0, -ns.Widgets.HEAD_LIST_SPACE)
    links.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "gathering")

    -- `sourceKey` limits the sources and locations to one source of the place.
    function object:SetPlace(key, sourceKey)
        local place = key and Gathering.Get(key)
        local changed = self.placeKey ~= key or self.sourceKey ~= sourceKey
        self.placeKey = place and key or nil
        self.sourceKey = place and sourceKey and place.sources[sourceKey] and sourceKey or nil
        sourceKey = self.sourceKey
        if not place then
            head:Clear()
            links:SetData({})
            links.scroll:Hide()
            buttons:SetRecord(nil)
            return
        end

        local title = Gathering.Title(place)
        head:SetRecord(title, Theme.colors.accent, placeFacts(place), skillFacts(place), historyFacts(place))

        local spots = {}
        for sourceID, source in pairs(place.sources) do
            if not sourceKey or sourceID == sourceKey then
                Locations.Append(spots, source, sourceName(source), source.kind, LootCodec.MostFrequent(source.loot))
            end
        end
        buttons:SetRecord(key, title, spots)

        local groups = sourceGroups(place, sourceKey)
        LinkRows.AddGroup(groups, "locations", L["Locations: %d"], LinkRows.Locations(spots, true))
        LinkRows.AddGroup(groups, "notes", L["Notes: %d"], LinkRows.Notes("gathering", key))

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "gatheringdetail:")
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
