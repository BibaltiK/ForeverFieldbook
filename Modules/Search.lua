local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants
local Services = ns.Services
local Search = ns.Services.Search
local LinkRows = ns.Widgets.LinkRows

local SearchPage = {}
ns.Modules.SearchPage = SearchPage

local MIN_LENGTH = 2
local MAX_ROWS = 50

local collectionBuffer = {}

-- Adds a row for every record of `store` whose name matches.
local function collectByName(store, needle, nameOf, toRow)
    local rows = {}
    for id, record in pairs(store or {}) do
        if Search.Matches(nameOf(record, id), needle) then
            rows[#rows + 1] = toRow(id)
        end
    end

    return rows
end

local function nameField(record)
    return record.name
end

local function shortNameField(record)
    return record.n
end

local categories = {
    {
        moduleID = "notes",
        collect = function(needle)
            local rows = {}
            for noteID, note in pairs(ns.charDB and ns.charDB.notes or {}) do
                if Search.MatchesNote(note, needle) then
                    rows[#rows + 1] = LinkRows.Note(noteID)
                end
            end

            return rows
        end,
    },
    {
        moduleID = "bestiary",
        collect = function(needle)
            local bestiary = ns.bestiaryDB or {}
            local rows = collectByName(bestiary.mobs, needle, nameField, LinkRows.Creature)
            local npcs = collectByName(bestiary.npcs, needle, nameField, LinkRows.Creature)
            for index = 1, #npcs do
                rows[#rows + 1] = npcs[index]
            end

            return rows
        end,
    },
    {
        moduleID = "compendium",
        collect = function(needle)
            return collectByName(ns.itemsDB and ns.itemsDB.items, needle, shortNameField, LinkRows.Item)
        end,
    },
    {
        moduleID = "quests",
        collect = function(needle)
            return collectByName(ns.charDB and ns.charDB.quests, needle, function(_, questID)
                return Services.Quests.Title(questID)
            end, LinkRows.Quest)
        end,
    },
    {
        moduleID = "recipes",
        collect = function(needle)
            return collectByName(ns.recipesDB and ns.recipesDB.recipes, needle, shortNameField, LinkRows.Recipe)
        end,
    },
    {
        moduleID = "fishing",
        collect = function(needle)
            local rows = {}
            for key, place in pairs(ns.charDB and ns.charDB.fishing or {}) do
                if Services.Fishing.Matches(place, needle) then
                    rows[#rows + 1] = LinkRows.Fishing(key)
                end
            end

            return rows
        end,
    },
    {
        moduleID = "gathering",
        collect = function(needle)
            local rows = {}
            for key, place in pairs(ns.charDB and ns.charDB.gathering or {}) do
                if Services.Gathering.Matches(place, needle) then
                    rows[#rows + 1] = LinkRows.Gathering(key)
                end
            end

            return rows
        end,
    },
    {
        moduleID = "encounters",
        collect = function(needle)
            local rows = {}
            for guid, entry in pairs(ns.charDB and ns.charDB.encounters or {}) do
                if Services.Encounters.Matches(entry, needle) then
                    rows[#rows + 1] = LinkRows.Encounter(guid)
                end
            end

            return rows
        end,
    },
    {
        moduleID = "books",
        collect = function(needle)
            local rows = {}
            for key, entry in pairs(ns.charDB and ns.charDB.books or {}) do
                if Services.Books.Matches(entry, needle) then
                    rows[#rows + 1] = LinkRows.Book(key)
                end
            end

            return rows
        end,
    },
    {
        moduleID = "collection",
        collect = function(needle)
            local rows = {}
            Services.Collection.Build(collectionBuffer, "all")
            for index = 1, #collectionBuffer do
                local entry = collectionBuffer[index]
                if Search.Matches(entry.name, needle) then
                    rows[#rows + 1] = LinkRows.Collection(entry)
                end
            end

            return rows
        end,
    },
}

local function byText(left, right)
    if left.text ~= right.text then
        return left.text < right.text
    end

    return left.key < right.key
end

-- One group per tab with matches; long groups are cut but keep their count.
local function buildGroups(needle)
    local groups = {}
    for index = 1, #categories do
        local category = categories[index]
        local rows = category.collect(needle)
        local count = #rows
        if count > 0 then
            table.sort(rows, byText)
            for rowIndex = count, MAX_ROWS + 1, -1 do
                rows[rowIndex] = nil
            end

            local title = ("%s: %d"):format(ns.moduleByID[category.moduleID].title, count)
            if count > MAX_ROWS then
                title = title .. " (" .. (L["first %d shown"]):format(MAX_ROWS) .. ")"
            end
            groups[#groups + 1] = { key = category.moduleID, title = title, rows = rows }
        end
    end

    return groups
end

function SearchPage.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local search = ns.Widgets.CreateSearchBox(panel, {
        placeholder = L["Search all tabs..."],
        scope = "everywhere",
        onChanged = function()
            object:Refresh()
            object.results:ScrollToTop()
        end,
    })
    search:SetPoint("TOPLEFT", 8, -8)
    search:SetPoint("TOPRIGHT", -44, -8)

    local results = ns.Widgets.CreateLinkList(panel, function()
        object:Refresh()
    end)
    results.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    results.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    results.groupToggle:ClearAllPoints()
    results.groupToggle:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -10)

    function object:Refresh()
        local needle = ns.Util.Normalize(ns.Util.Trim(search:GetText()))
        local data = {}
        if #needle < MIN_LENGTH then
            results:SetEmptyText((L["Enter at least %d characters."]):format(MIN_LENGTH))
        else
            results:SetEmptyText(L["No entries"])
            ns.Widgets.AppendGroups(data, buildGroups(needle), "search:")
        end

        results:SetData(data)
    end

    function object:Focus()
        search:Focus()
    end

    function object:SetQuery(text)
        search:SetText(text)
        self:Refresh()
    end

    object.search = search
    object.results = results

    return object
end

ns.RegisterModule({
    id = "search",
    title = L["Search"],
    icon = Constants.icons.search,
    order = 20,
    build = SearchPage.Build,
    refresh = function(view)
        view:Refresh()
    end,
})
