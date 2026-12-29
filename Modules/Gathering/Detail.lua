local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Gathering = ns.Services.Gathering
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local LinkRows = ns.Widgets.LinkRows
local Constants = ns.Constants
local Bestiary = ns.Services.Bestiary
local QuestItems = ns.Services.QuestItems

local GatheringDetail = {}
ns.Modules.GatheringDetail = GatheringDetail

local SOURCE_INDENT = 18

local function sourceName(source)
    return source.name or L["Unknown source"]
end

-- One source with the skill it was gathered at. A skinned creature that is known
-- opens in the bestiary.
local function sourceRow(sourceKey, source)
    local creatureID = source.kind == "skinning" and tonumber(sourceKey:match(":(%d+)$"))
    local row = creatureID and Bestiary.Find(creatureID) and LinkRows.Creature(creatureID)
        or { icon = Constants.pins[source.kind].icon }
    row.key = sourceKey
    row.text = sourceName(source)
    row.card = Constants.pins[source.kind].color
    if source.skillMin then
        local range = source.skillMin == source.skillMax and tostring(source.skillMin)
            or ("%d-%d"):format(source.skillMin, source.skillMax)
        row.aside = L["Skill %s"]:format(range)
    end

    return row
end

-- Every item gathered here, with the sources that yield it below. With `only`
-- just those of one source. Also returns the number of resources.
local function resourceRows(place, only)
    local rows = {}
    local items = Gathering.ItemsOf(place, "all", only)
    for _, item in ipairs(items) do
        rows[#rows + 1] = LinkRows.Item(item.id, L["%d |4gather:gathers;"]:format(item.count))
        for _, part in ipairs(item.sources) do
            local row = sourceRow(part.id, part.source)
            row.key = part.id .. ":" .. item.id
            row.indent = SOURCE_INDENT
            ns.Widgets.SetDropChance(
                row,
                part.count,
                part.source.count,
                QuestItems.Kind(item.id) == "item",
                L["%d of %d gathers"]
            )
            rows[#rows + 1] = row
        end
    end

    -- Sources without a recorded item stand alone at the end.
    local count = #items
    local empty = {}
    for key, source in pairs(place.sources) do
        if (not only or key == only) and not next(LootCodec.Decode(source.loot)) then
            local row = sourceRow(key, source)
            row.value = L["%d |4gather:gathers;"]:format(source.count)
            empty[#empty + 1] = row
        end
    end
    table.sort(empty, function(left, right)
        return left.key < right.key
    end)
    for _, row in ipairs(empty) do
        rows[#rows + 1] = row
        count = count + 1
    end

    return rows, count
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

        local groups = {}
        local resources, count = resourceRows(place, sourceKey)
        LinkRows.AddGroup(groups, "resources", L["Resources: %d"], resources, count)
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
