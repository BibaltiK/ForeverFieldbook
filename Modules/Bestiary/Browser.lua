local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Bestiary = ns.Services.Bestiary
local Search = ns.Services.Search
local Goals = ns.Services.Goals
local dates = ns.Services.DataSets.Get("bestiary")
local Vendor = ns.Services.Vendor
local NpcServices = ns.Services.NpcServices
local Grouping = ns.Grouping
local Facets = ns.Widgets.Facets
local BestiaryDetail = ns.Modules.BestiaryDetail

local BestiaryBrowser = {}
ns.Modules.BestiaryBrowser = BestiaryBrowser

local kindDefinitions = {
    { id = "mob", label = "Mobs", store = "mob", icon = Constants.icons.bestiary },
    { id = "npc", label = "NPCs", store = "npc", icon = Constants.icons.npc },
    { id = "vendor", label = "Merchants", store = "npc", icon = Constants.icons.vendor },
}

local statusDefinitions = {
    { id = "all", label = "All" },
    { id = "killed", label = "Killed" },
    { id = "unkilled", label = "Not killed" },
    { id = "loot", label = "With loot" },
    { id = "money", label = "With money" },
}

local sortDefinitions = {
    { id = "name", label = "A-Z" },
    { id = "newest", label = "Newest" },
    { id = "last_seen", label = "Last seen" },
    { id = "average_money", label = "Average money per kill" },
    { id = "total_value", label = "Total value per kill" },
    { id = "kills", label = "Most kills" },
    { id = "level_desc", label = "Highest level" },
    { id = "level_asc", label = "Lowest level" },
}

local groupDefinitions = {
    { id = "none", label = "No grouping" },
    { id = "zone", label = "Zone" },
    { id = "level", label = "Level" },
    { id = "type", label = "Type" },
    { id = "rank", label = "Rarity" },
}

local LIST_WIDTH = 380
local idBuffer = {}

local function definitionFor(list, id, fallback)
    for index = 1, #list do
        if list[index].id == id then
            return list[index]
        end
    end

    return list[fallback]
end

local function matchesStatus(entry, status)
    if status == "killed" then
        return (entry.kills or 0) > 0
    elseif status == "unkilled" then
        return (entry.kills or 0) == 0
    elseif status == "loot" then
        return entry.loot ~= nil and entry.loot ~= ""
    elseif status == "money" then
        return entry.money ~= nil
    end

    return true
end

local rankOrder = {}
for index = 1, #Bestiary.ranks do
    rankOrder[Bestiary.ranks[index]] = index
end

local function rankTitle(key)
    return BestiaryDetail.RarityText({ classification = key }) or L["Rarity unknown"]
end

local function typeItems()
    local items = {}
    for _, typeID in ipairs(Bestiary.typeIDs) do
        local name = ns.Compat.CreatureTypeName(typeID)
        if name then
            items[#items + 1] = { id = typeID, text = name }
        end
    end
    items[#items + 1] = { id = "other", text = Bestiary.TypeTitle("other") }
    items[#items + 1] = { id = "unknown", text = Bestiary.TypeTitle("unknown") }
    return items
end

local function serviceItems()
    local items = {}
    for index, service in ipairs(NpcServices.order) do
        items[index] = { id = service, text = NpcServices.Title(service) }
    end
    return items
end

-- An NPC can offer several services, so it matches when it has any chosen one.
local serviceFacet = {
    key = "bestiaryServices",
    items = serviceItems,
    matches = function(selected, entry)
        for service in pairs(selected) do
            if NpcServices.Has(entry, service) then
                return true
            end
        end
        return false
    end,
}

local function rankItems()
    local items = {}
    for index, rank in ipairs(Bestiary.ranks) do
        items[index] = { id = rank, text = rankTitle(rank) }
    end
    return items
end

-- Group order: named groups alphabetically (levels and ranks by value), the
-- remaining types after them, unknown last.
local function groupSortKey(mode, key, title)
    if key == "none" or key == "unknown" then
        return "~" .. title
    end

    if key == "other" then
        return "}" .. title
    elseif mode == "rank" then
        return tostring(rankOrder[key])
    elseif mode == "level" then
        return ("%04d"):format(tonumber(key) or 0)
    end

    return title
end

function BestiaryBrowser.Build(parent)
    local object = { selectedID = nil }
    local filter = (ns.db and ns.db.filters.bestiary) or "mob"
    local status = (ns.db and ns.db.filters.bestiaryStatus) or "all"
    local sortMode = definitionFor(sortDefinitions, ns.db and ns.db.filters.bestiarySort, 1).id
    local grouping = (ns.db and ns.db.filters.bestiaryGroup) or "none"

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.BestiaryDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    serviceFacet.title = L["Service"]
    local facets = Facets.Create({
        Facets.Fixed("bestiaryTypes", L["Type"], Bestiary.TypeKey, typeItems),
        Facets.Fixed("bestiaryRanks", L["Rarity"], Bestiary.RankKey, rankItems),
        serviceFacet,
        Facets.Date("bestiaryDate", dates.addedAt, dates.lastAt),
        Facets.Zone("bestiaryZones", function()
            return Bestiary.All(definitionFor(kindDefinitions, filter, 1).store)
        end, function(entry)
            return entry.maps
        end),
    }, function()
        object:Rebuild()
    end)

    local bar = ns.Widgets.CreateBrowseBar(listPanel, {
        placeholder = L["Search entries..."],
        scope = "bestiary",
        onChanged = function()
            object:Rebuild()
        end,
        filterSections = {
            {
                title = L["Status"],
                items = statusDefinitions,
                getValue = function()
                    return status
                end,
                setValue = function(id)
                    status = id
                    if ns.db then
                        ns.db.filters.bestiaryStatus = id
                    end
                    object:Rebuild()
                end,
            },
            {
                title = L["Sort"],
                isSort = true,
                items = sortDefinitions,
                getValue = function()
                    return sortMode
                end,
                setValue = function(id)
                    sortMode = id
                    if ns.db then
                        ns.db.filters.bestiarySort = id
                    end
                    object:Rebuild()
                end,
            },
        },
        facets = facets,
        groupSections = {
            {
                title = L["Group by"],
                items = groupDefinitions,
                getValue = function()
                    return grouping
                end,
                setValue = function(id)
                    grouping = id
                    if ns.db then
                        ns.db.filters.bestiaryGroup = id
                    end
                    object:Rebuild()
                end,
            },
        },
    })
    bar:SetPoint("TOPLEFT", 8, -8)
    bar:SetPoint("TOPRIGHT", -8, -8)
    local search = bar.search

    local kindButtons = {}
    local previous
    local firstButton
    local tabWidth = ns.Widgets.FilterButtonWidth(#kindDefinitions, LIST_WIDTH)
    for index = 1, #kindDefinitions do
        local definition = kindDefinitions[index]
        local button = ns.Widgets.CreateFilterButton(listPanel, definition.id, L[definition.label], function(filterID)
            object:SetFilter(filterID)
        end)
        button:SetWidth(tabWidth)
        if previous then
            button:SetPoint("TOPLEFT", previous, "TOPRIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
            firstButton = button
        end
        kindButtons[#kindButtons + 1] = button
        previous = button
    end

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.browserRowHeight,
        kind = "bestiary",
        selectable = true,
        onSelect = function(entry)
            if entry.header then
                ns.Widgets.ToggleGroup(entry.groupKey)
                object:Rebuild()
                return
            end

            if not entry.creatureID then
                return
            end

            object.selectedID = entry.creatureID
            scroll:SetSelected(entry.key)
            detail:SetEntry(entry.entry)
        end,
    })
    scroll.scroll:SetPoint("TOPLEFT", firstButton, "BOTTOMLEFT", 0, -8)
    scroll.scroll:SetPoint("BOTTOMRIGHT", listPanel, "BOTTOMRIGHT", -8, 8)
    bar:AttachList(scroll)

    -- Detail pane expects the creature id next to the stored record.
    local function detailEntry(kind, creatureID, entry)
        return {
            kind = kind,
            id = creatureID,
            name = entry.name,
            sightings = entry.sightings,
            kills = entry.kills,
            lastKill = entry.lastKill,
            firstSeen = entry.firstSeen,
            firstSeenBy = entry.firstSeenBy,
            lastSeen = entry.lastSeen,
            lastSeenBy = entry.lastSeenBy,
            lastKillBy = entry.lastKillBy,
            maps = entry.maps,
            loot = entry.loot,
            money = entry.money,
            moneyKills = entry.moneyKills,
            lootValue = entry.lootValue,
            valueKills = entry.valueKills,
            spots = entry.spots,
            vendor = entry.vendor,
            services = entry.services,
            trainer = entry.trainer,
            seen = entry.seen,
            levelMin = entry.levelMin,
            levelMax = entry.levelMax,
            classification = entry.classification,
            creatureType = entry.creatureType,
            abilities = entry.abilities,
            casts = entry.casts,
            flees = entry.flees,
            controls = entry.controls,
            boss = entry.boss,
        }
    end

    local function creatureRow(definition, creatureID, entry, displayName)
        local value = Bestiary.ShowsSightings(entry, definition.id) and L["Seen %d times"]:format(entry.sightings or 0)
            or nil
        local valueOf = definition.id == "mob" and Bestiary.valueOf[sortMode]
        if valueOf then
            -- Show what the list is sorted by.
            local perKill = valueOf(entry)
            value = perKill and C_CurrencyInfo.GetCoinTextureString(perKill, 12) or "-"
        elseif definition.id == "mob" and (entry.kills or 0) > 0 then
            value = L["%d |4kill:kills;"]:format(entry.kills)
        elseif definition.id == "vendor" then
            value = L["%d |4offer:offers;"]:format(#Vendor.Stock(entry.vendor.stock))
        end

        local level = BestiaryDetail.LevelText(entry)
        local description, typeName = BestiaryDetail.RarityText(entry), BestiaryDetail.TypeText(entry)
        if definition.id == "vendor" then
            description, typeName = Vendor.ClassName(entry.vendor.class) or L["General merchant"], nil
        elseif entry.services then
            description, typeName = NpcServices.Text(entry), nil
        end
        if sortMode == "last_seen" and entry.lastSeen then
            value = ns.Util.FormatRecentTime(entry.lastSeen)
        end

        return {
            key = definition.id .. ":" .. creatureID,
            goal = Goals.Has("bestiary", creatureID),
            creatureID = creatureID,
            entry = detailEntry(definition.store, creatureID, entry),
            text = displayName,
            subtitle = ns.Util.JoinParts(level and L["Level %s"]:format(level), description, typeName),
            icon = definition.icon,
            portrait = creatureID,
            borderColor = Constants.rarityColors[entry.classification],
            value = value,
        }
    end

    local function matchesFilters(entry)
        return matchesStatus(entry, status) and facets:Matches(entry)
    end

    -- Text matches the name or the id; prefixes of the query match connected records.
    local function matchesQuery(creatureID, entry, displayName, query)
        local needle = query.text
        return (Search.Matches(displayName, needle) or Search.Matches(tostring(creatureID), needle))
            and Search.MatchesRelations("bestiary", entry, creatureID, query)
    end

    -- Merchants are always grouped by their merchant type.
    local function appendVendorGroups(data, definition, query)
        local groups = {}
        local groupNames = {}
        Bestiary.SortedIDs(definition.store, idBuffer, sortMode)

        for index = 1, #idBuffer do
            local creatureID = idBuffer[index]
            local entry = Bestiary.Get(definition.store, creatureID)
            if entry and entry.vendor and matchesFilters(entry) then
                local displayName = entry.name or (L["Unknown creature #%d"]):format(creatureID)
                if matchesQuery(creatureID, entry, displayName, query) then
                    local groupName = Vendor.ClassName(entry.vendor.class) or L["General merchant"]
                    if not groups[groupName] then
                        groups[groupName] = { key = groupName, title = groupName, rows = {} }
                        groupNames[#groupNames + 1] = groupName
                    end

                    local rows = groups[groupName].rows
                    rows[#rows + 1] = creatureRow(definition, creatureID, entry, displayName)
                end
            end
        end

        table.sort(groupNames)
        local ordered = {}
        for index = 1, #groupNames do
            ordered[index] = groups[groupNames[index]]
        end
        ns.Widgets.AppendGroups(data, ordered, "vendor:", true)
    end

    local function groupOf(entry)
        if grouping == "zone" then
            return Grouping.ZoneGroup(entry.maps)
        elseif grouping == "level" then
            return Grouping.LevelGroup(entry.levelMin, entry.levelMax)
        elseif grouping == "type" then
            local key = Bestiary.TypeKey(entry)
            return key, Bestiary.TypeTitle(key)
        elseif grouping == "rank" then
            local key = Bestiary.RankKey(entry)
            return key, rankTitle(key)
        end

        return nil
    end

    local function appendGrouped(data, definition, query)
        local groups = {}
        local ordered = {}
        Bestiary.SortedIDs(definition.store, idBuffer, sortMode)

        for index = 1, #idBuffer do
            local creatureID = idBuffer[index]
            local entry = Bestiary.Get(definition.store, creatureID)
            if entry and matchesFilters(entry) then
                local displayName = entry.name or (L["Unknown creature #%d"]):format(creatureID)
                if matchesQuery(creatureID, entry, displayName, query) then
                    local key, title = groupOf(entry)
                    local group = groups[key]
                    if not group then
                        group = { key = key, title = title, sort = groupSortKey(grouping, key, title), rows = {} }
                        groups[key] = group
                        ordered[#ordered + 1] = group
                    end
                    group.rows[#group.rows + 1] = creatureRow(definition, creatureID, entry, displayName)
                end
            end
        end

        table.sort(ordered, function(left, right)
            return left.sort < right.sort
        end)
        ns.Widgets.AppendGroups(data, ordered, grouping .. ":", true)
    end

    local function appendEntries(data, definition, query)
        Bestiary.SortedIDs(definition.store, idBuffer, sortMode)

        for index = 1, #idBuffer do
            local creatureID = idBuffer[index]
            local entry = Bestiary.Get(definition.store, creatureID)
            if entry and matchesFilters(entry) then
                local displayName = entry.name or (L["Unknown creature #%d"]):format(creatureID)
                if matchesQuery(creatureID, entry, displayName, query) then
                    data[#data + 1] = creatureRow(definition, creatureID, entry, displayName)
                end
            end
        end
    end

    function object:Rebuild()
        local definition = definitionFor(kindDefinitions, filter, 1)
        local query = Search.Query(search:GetText())
        local data = {}

        bar.group:SetEnabled(definition.id ~= "vendor")
        if definition.id == "vendor" then
            appendVendorGroups(data, definition, query)
        elseif grouping == "none" then
            appendEntries(data, definition, query)
        else
            appendGrouped(data, definition, query)
        end

        scroll:SetEmptyText(bar:EmptyText())
        scroll:SetData(data)
        scroll:SetSelected(object.selectedID and (definition.id .. ":" .. object.selectedID))

        local entry = object.selectedID and Bestiary.Get(definition.store, object.selectedID)
        if entry then
            detail:SetEntry(detailEntry(definition.store, object.selectedID, entry))
        else
            object.selectedID = nil
            detail:SetEntry(nil)
        end
    end

    function object:SetFilter(filterID)
        filter = filterID
        if ns.db then
            ns.db.filters.bestiary = filterID
        end

        object.selectedID = nil
        ns.Widgets.UpdateFilterButtons(kindButtons, filter)
        self:Rebuild()
    end

    -- Lists the kind of the newest creature without changing the saved view.
    function object:ShowNewest(enabled)
        local filters = ns.db.filters
        local newest = enabled and Bestiary.Newest(1)[1]
        if newest then
            filter = Bestiary.Get("mob", newest.id) and "mob" or "npc"
        else
            filter = filters.bestiary
        end
        facets:Suspend(enabled)
        status = enabled and "all" or filters.bestiaryStatus
        sortMode = enabled and "newest" or definitionFor(sortDefinitions, filters.bestiarySort, 1).id
        grouping = enabled and "none" or filters.bestiaryGroup
        ns.Widgets.UpdateFilterButtons(kindButtons, filter)
    end

    function object:Reveal(creatureID)
        self:SetFilter(Bestiary.Get("mob", creatureID) and "mob" or "npc")
        self.selectedID = creatureID
        self:Rebuild()
    end

    function object:Refresh()
        bar:Sync()
        self:Rebuild()
    end

    ns.Widgets.UpdateFilterButtons(kindButtons, filter)
    bar:Sync()

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.bar = bar
    object.search = search

    return object
end

ns.RegisterModule({
    id = "bestiary",
    title = "Bestiary",
    icon = Constants.icons.bestiary,
    order = 30,
    section = "World",
    build = BestiaryBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
