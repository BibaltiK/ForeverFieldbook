local _, ns = ...

-- Where a writing comes from. A writing read from an item in the bags keeps the
-- item and the quest the item starts; one read from an object in the world keeps
-- where the object stands. Who handed out or dropped the item and to whom it goes
-- back are looked up from the compendium and the quest records when the library
-- shows them, so they follow what was learned later. Keys of a book entry:
-- itemID, startsQuest, spots (see Locations), instances = { [name] = true }.
local BookOrigins = ns.Services.BookOrigins
local Compat = ns.Compat
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec

-- Seconds between using an item and the server opening its text.
local USE_WINDOW = 3

-- The item used last, as { itemID, questID, at }.
local used = {}

local function rememberUse(bagID, slot)
    local itemID = C_Container.GetContainerItemID(bagID, slot)
    if itemID == nil or Compat.IsSecret(itemID) then
        return
    end

    used.itemID = itemID
    used.questID = Compat.ContainerItemQuest(bagID, slot)
    used.at = GetTime()
end

ns.On("PLAYER_LOGIN", BookOrigins, function()
    Compat.HookItemUse(rememberUse)
end)

-- An item used just before counts when its name, as far as it is known, is the
-- title of the opened text.
local function usedItem(title)
    local itemID = used.itemID
    if not itemID or GetTime() - used.at > USE_WINDOW then
        return nil
    end

    local name = ns.Services.Items.Name(itemID)
    if name and title and ns.Util.Normalize(name) ~= ns.Util.Normalize(title) then
        return nil
    end

    return itemID
end

-- Called when a text opens. Returns where it comes from.
function BookOrigins.Capture(title)
    local origin = {}
    local itemID = usedItem(title)
    used.itemID = nil
    if itemID then
        origin.itemID = itemID
        origin.questID = used.questID
        return origin
    end

    origin.spot = Locations.Here()
    origin.instance = Compat.InstanceName()
    return origin
end

-- Adds the origin to a book entry. A writing can come from several items or
-- places; the latest item is kept, places are collected.
function BookOrigins.Store(entry, origin)
    if not origin then
        return
    end

    if origin.itemID then
        entry.itemID = origin.itemID
        entry.startsQuest = origin.questID or entry.startsQuest
        return
    end

    if origin.spot then
        Locations.Add(entry, origin.spot, true)
    end
    if origin.instance then
        entry.instances = entry.instances or {}
        entry.instances[origin.instance] = true
    end
end

local function quests()
    return ns.charDB and ns.charDB.quests or {}
end

local function addRole(roles, order, questID, role)
    if questID and not roles[questID] then
        roles[questID] = role
        order[#order + 1] = questID
    end
end

local function sortedRows(roles, order)
    table.sort(order)
    local rows = {}
    for index = 1, #order do
        rows[index] = { questID = order[index], role = roles[order[index]] }
    end

    return rows
end

-- Quests that have to do with the writing, as { questID, role } sorted by quest
-- id. Roles of an item: "starts" the quest, "provides" (handed out when the
-- quest was accepted), "needs" (the quest asks for it), "rewards". Roles of an
-- object: "starts" or "ends" the quest there. A quest gets its first role only.
function BookOrigins.Quests(entry)
    local roles, order = {}, {}
    local itemID = entry.itemID
    if itemID then
        local item = ns.Services.Items.Get(itemID)
        addRole(roles, order, entry.startsQuest, "starts")
        addRole(roles, order, item and item.b, "starts")
        for questID, quest in pairs(quests()) do
            if quest.i == itemID then
                addRole(roles, order, questID, "starts")
            elseif LootCodec.Decode(quest.p)[itemID] then
                addRole(roles, order, questID, "provides")
            end
        end
        for _, need in ipairs(ns.Services.QuestItems.NeededBy(itemID)) do
            addRole(roles, order, need.questID, "needs")
        end
        for _, reward in ipairs(ns.Services.Items.Quests(itemID)) do
            addRole(roles, order, reward.questID, "rewards")
        end
        return sortedRows(roles, order)
    end

    -- Objects are known by name only, which is also the title of their text.
    local titleKey = ns.Util.Normalize(entry.title or "")
    for questID, quest in pairs(quests()) do
        if quest.gn and ns.Util.Normalize(quest.gn) == titleKey then
            addRole(roles, order, questID, "starts")
        elseif quest.en and ns.Util.Normalize(quest.en) == titleKey then
            addRole(roles, order, questID, "ends")
        end
    end

    return sortedRows(roles, order)
end
