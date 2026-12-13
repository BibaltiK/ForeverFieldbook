local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Bestiary = ns.Services.Bestiary
local Search = ns.Services.Search
local Vendor = ns.Services.Vendor

local BestiaryBrowser = {}
ns.Modules.BestiaryBrowser = BestiaryBrowser

local filterDefinitions = {
    { id = "mob", label = "Mobs", store = "mob" },
    { id = "npc", label = "NPCs", store = "npc" },
    { id = "vendor", label = "Merchants", store = "npc" },
}

local LIST_WIDTH = 380
local idBuffer = {}

local function filterDefinition(filterID)
    for index = 1, #filterDefinitions do
        if filterDefinitions[index].id == filterID then
            return filterDefinitions[index]
        end
    end

    return filterDefinitions[1]
end

function BestiaryBrowser.Build(parent)
    local object = {}
    local filter = (ns.db and ns.db.filters.bestiary) or "mob"

    local listPanel = Theme.CreatePanel(parent)
    listPanel:SetPoint("TOPLEFT")
    listPanel:SetPoint("BOTTOMLEFT")
    listPanel:SetWidth(LIST_WIDTH)

    local detail = ns.Modules.BestiaryDetail.Build(parent)
    detail.panel:ClearAllPoints()
    detail.panel:SetPoint("TOPLEFT", listPanel, "TOPRIGHT", 12, 0)
    detail.panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)

    local search = ns.Widgets.CreateSearchBox(listPanel, {
        placeholder = L["Search entries..."],
        scope = "bestiary",
        onChanged = function()
            object:Rebuild()
        end,
    })
    search:SetPoint("TOPLEFT", 8, -8)
    search:SetPoint("TOPRIGHT", -8, -8)

    local filterButtons = {}
    local previous
    local firstButton
    local tabWidth = ns.Widgets.FilterButtonWidth(#filterDefinitions, LIST_WIDTH)
    for index = 1, #filterDefinitions do
        local definition = filterDefinitions[index]
        local button = ns.Widgets.CreateFilterButton(listPanel, definition.id, L[definition.label], function(filterID)
            object:SetFilter(filterID)
        end)
        button:SetWidth(tabWidth)
        if previous then
            button:SetPoint("TOPLEFT", previous, "TOPRIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
            firstButton = button
        end
        filterButtons[#filterButtons + 1] = button
        previous = button
    end

    local scroll
    scroll = ns.Widgets.CreateScrollList(listPanel, {
        rowHeight = Constants.layout.rowHeight,
        onSelect = function(entry)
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
    scroll:SetEmptyText(L["No entries"])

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
            vendor = entry.vendor,
            levelMin = entry.levelMin,
            levelMax = entry.levelMax,
            classification = entry.classification,
        }
    end

    local function creatureRow(definition, creatureID, entry, displayName)
        local value
        if definition.id == "mob" then
            value = ("%d / %d"):format(entry.kills or 0, entry.sightings or 0)
        elseif definition.id == "vendor" then
            value = #Vendor.Stock(entry.vendor.stock)
        else
            value = entry.sightings or 0
        end

        return {
            key = definition.id .. ":" .. creatureID,
            creatureID = creatureID,
            entry = detailEntry(definition.store, creatureID, entry),
            text = displayName,
            value = tostring(value),
        }
    end

    -- Merchants are grouped by their merchant type, with a header row per group.
    local function appendVendorGroups(data, definition, needle)
        local groups = {}
        local groupNames = {}
        Bestiary.SortedIDs(definition.store, idBuffer)

        for index = 1, #idBuffer do
            local creatureID = idBuffer[index]
            local entry = Bestiary.Get(definition.store, creatureID)
            if entry and entry.vendor then
                local displayName = entry.name or (L["Unknown creature #%d"]):format(creatureID)
                if Search.Matches(displayName, needle) or Search.Matches(tostring(creatureID), needle) then
                    local groupName = Vendor.ClassName(entry.vendor.class) or L["General merchant"]
                    if not groups[groupName] then
                        groups[groupName] = {}
                        groupNames[#groupNames + 1] = groupName
                    end

                    local group = groups[groupName]
                    group[#group + 1] = creatureRow(definition, creatureID, entry, displayName)
                end
            end
        end

        table.sort(groupNames)
        for index = 1, #groupNames do
            local groupName = groupNames[index]
            data[#data + 1] = {
                key = "header:" .. groupName,
                text = groupName,
                color = { Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3] },
            }

            for rowIndex = 1, #groups[groupName] do
                data[#data + 1] = groups[groupName][rowIndex]
            end
        end
    end

    local function appendEntries(data, definition, needle)
        Bestiary.SortedIDs(definition.store, idBuffer)

        for index = 1, #idBuffer do
            local creatureID = idBuffer[index]
            local entry = Bestiary.Get(definition.store, creatureID)
            if entry then
                local displayName = entry.name or (L["Unknown creature #%d"]):format(creatureID)
                if Search.Matches(displayName, needle) or Search.Matches(tostring(creatureID), needle) then
                    data[#data + 1] = creatureRow(definition, creatureID, entry, displayName)
                end
            end
        end
    end

    function object:Rebuild()
        local definition = filterDefinition(filter)
        local needle = ns.Util.Normalize(search:GetText())
        local data = {}

        if definition.id == "vendor" then
            appendVendorGroups(data, definition, needle)
        else
            appendEntries(data, definition, needle)
        end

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
        ns.Widgets.UpdateFilterButtons(filterButtons, filter)
        self:Rebuild()
    end

    function object:Refresh()
        self:Rebuild()
    end

    ns.Widgets.UpdateFilterButtons(filterButtons, filter)

    object.listPanel = listPanel
    object.detail = detail
    object.scroll = scroll
    object.search = search

    return object
end

ns.RegisterModule({
    id = "bestiary",
    title = L["Bestiary"],
    icon = Constants.icons.bestiary,
    order = 30,
    build = BestiaryBrowser.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
