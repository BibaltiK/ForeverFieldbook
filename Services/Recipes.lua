local _, ns = ...

-- Recipes are recorded when the player opens a profession window, learns one or
-- opens a profession trainer, whose listed recipes are kept as seen.
-- The client lists every recipe of the profession there, so each scope keeps
-- only learned ones, those whose recipe item is in its own compendium and those
-- an open quest names as objective. All listed recipes also go to a catalog of
-- the account, from which a quest takes its recipe later without the window. The
-- reagents and the result come from the recipe schematic; the learned state is
-- kept per character. Entry keys: n = name, p = profession, o = result item,
-- r = reagents, s = when it was recorded, t = taught by a trainer.
--
-- A recipe item whose recipe is not in the catalog, because no window of its
-- profession was open yet, still lists its recipe as seen: under the negated
-- item id, with the name and profession the item gives and i = the recipe item.
-- Result and reagents come from the item's tooltip, which names them; reagent
-- names without a known item stay in u (name -> amount) until one is known.
-- Once a window lists the recipe, its entry replaces that one.
--
-- `meta.recipesKnown[id]` is true while the character knows the recipe and false
-- once it was unlearned, such as with a dropped profession: the recipe stays
-- recorded, but is no longer shown as learned.
local Recipes = ns.Services.Recipes
local LootCodec = ns.Services.LootCodec
local Compat = ns.Compat
local Colors = ns.ChatColors

local MAX_RECIPES = 2000
local EMPTY = {}

-- What a recipe item says about where it comes from, by Items.Origin.
local ITEM_SOURCES = {
    vendor = "Recipe from a merchant",
    loot = "Recipe from loot",
    quest = "Recipe from a quest",
    questitem = "Recipe item",
    other = "Recipe item",
}

-- A format string such as "Requires %s" as a pattern capturing its argument.
local function formatPattern(format)
    if type(format) ~= "string" then
        return nil
    end

    local pattern = format:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
    pattern = pattern:gsub("%%%%1%%%$s", "(.+)")
    pattern = pattern:gsub("%%%%s", "(.+)")
    return "^" .. pattern .. "$"
end

-- English clients start the reagents of a recipe item with "Requires".
local REQUIRES_PATTERN = formatPattern(ITEM_REQ_SKILL)

local trainerOpen = false
-- Recipe items of the active scope by the name of their recipe; derived.
local activeRecipeItems
-- Recipes of the active scope by their name and the name of their result; derived.
local recipesByName

-- The profession of the window still names the previously opened one while the
-- window opens, so it is looked up for each recipe.
local function professionName(recipeID)
    local info = C_TradeSkillUI.GetProfessionInfoByRecipeID(recipeID)
    if type(info) ~= "table" then
        return nil
    end

    local name = info.parentProfessionName or info.professionName
    if type(name) ~= "string" or Compat.IsSecret(name) or name == "" then
        return nil
    end

    return name
end

-- The recipe a recipe item teaches, by its name "<kind>: <recipe>", e.g.
-- "Recipe: Smoked Sagefish" or "Pläne: Kupferkettengürtel".
local function taughtName(itemName)
    return type(itemName) == "string" and itemName:match("^[^:]+:%s*(.+)$") or nil
end

-- The recipe items of `items` by the name of the recipe they teach. The lowest
-- item id wins, so the result does not depend on pairs().
local function recipeItems(items)
    local found = {}
    for itemID, item in pairs(items) do
        local name = taughtName(item.n)
        if name and (not found[name] or itemID < found[name]) and Compat.ItemClass(itemID) == Enum.ItemClass.Recipe then
            found[name] = itemID
        end
    end

    return found
end

-- Retail recipes also have slots for optional and finishing reagents.
local function isRequiredSlot(slot)
    return slot.required or slot.reagentType == Enum.CraftingReagentType.Basic
end

local function reagentsText(schematic)
    local text
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local reagent = slot.reagents and slot.reagents[1]
        local quantity = slot.quantityRequired
        if isRequiredSlot(slot) and reagent and reagent.itemID and quantity and quantity > 0 then
            text = LootCodec.Add(text, reagent.itemID, quantity)
        end
    end

    return text
end

local function recipeName(info, schematic)
    local name = type(info) == "table" and info.name or nil
    if type(name) ~= "string" or Compat.IsSecret(name) then
        name = schematic.name
    end
    if type(name) ~= "string" or Compat.IsSecret(name) then
        return nil
    end

    return name
end

function Recipes.Count()
    local recipes = ns.recipesDB and ns.recipesDB.recipes
    if not recipes then
        return 0
    end

    local count = 0
    for _ in pairs(recipes) do
        count = count + 1
    end

    return count
end

-- The fields every scope stores for the recipe, or nil without a result item.
local function readRecipe(recipeID, info)
    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
    if type(schematic) ~= "table" or not schematic.outputItemID then
        return nil
    end

    return {
        n = recipeName(info, schematic),
        p = professionName(recipeID),
        o = schematic.outputItemID,
        r = reagentsText(schematic),
    }
end

local function store(scope, recipeID, read, now)
    local recipes = scope.recipes.recipes
    local entry = recipes[recipeID] or { s = now }
    entry.n = read.n
    entry.p = read.p or entry.p
    entry.o = read.o
    entry.r = read.r
    entry.i = read.i
    entry.u = read.u
    recipes[recipeID] = entry
    return entry
end

-- Drops the entry a recipe item had while its recipe was unknown. Returns
-- whether there was one.
local function dropItemEntry(scope, itemID)
    local recipes = scope.recipes.recipes
    if not recipes[-itemID] then
        return false
    end

    recipes[-itemID] = nil
    if ns.characterDB then
        ns.characterDB.meta.recipesKnown[-itemID] = nil
    end
    return true
end

-- Stores a recipe the window listed and drops the entry its recipe item had
-- while the recipe was unknown.
local function storeListed(scope, recipeID, read, now, itemID)
    if itemID then
        dropItemEntry(scope, itemID)
    end

    return store(scope, recipeID, read, now)
end

-- Objectives of the quests in `quests` not handed in yet, by their text.
local function openObjectives(quests)
    local names = {}
    for _, quest in pairs(quests) do
        if (quest.turnins or 0) == 0 then
            for _, objective in ipairs(quest.o or EMPTY) do
                names[objective.text] = true
            end
        end
    end

    return names
end

-- Takes the catalog recipes that open quests of the scope name, by the recipe or
-- the name of its result, into that scope, so their objectives link
-- them although they are neither learned nor have a recorded recipe item. Each
-- scope reads only its own quests: a quest of another character never lists a
-- recipe in the character scope. Returns whether one was new.
function Recipes.AdoptForQuests()
    if not ns.IsRecording() or not ns.sharedDB then
        return false
    end

    local now = time()
    local adopted = false
    for _, scope in ipairs(ns.recordScopes) do
        local objectives = openObjectives(scope.bundle.quests)
        local recipes = scope.recipes.recipes
        if next(objectives) ~= nil then
            for recipeID, entry in pairs(ns.sharedDB.recipeCatalog) do
                local result = entry and entry.o and ns.Services.Items.Name(entry.o)
                if entry and not recipes[recipeID] and (objectives[entry.n] or (result and objectives[result])) then
                    store(scope, recipeID, entry, now)
                    adopted = true
                end
            end
        end
    end

    return adopted
end

local function itemIDByName(name)
    return ns.Services.Items.ByName(name) or Compat.ItemIDByName(name)
end

-- The reagents line of a recipe item follows its last "Use:" line, as the item
-- it creates can have one of its own above.
local function reagentsLine(texts)
    local onUse = ITEM_SPELL_TRIGGER_ONUSE
    if type(onUse) ~= "string" then
        return nil
    end

    local last
    for index, text in ipairs(texts) do
        if text:sub(1, #onUse) == onUse then
            last = index
        end
    end
    local line = last and texts[last + 1]
    if not line then
        return nil
    end

    return REQUIRES_PATTERN and line:match(REQUIRES_PATTERN) or line
end

-- "Heavy Leather (10), Fine Thread (2), Moss Agate" as encoded reagents and the
-- names without a known item.
local function parseReagents(line)
    local reagents, unknown
    for part in line:gmatch("[^,]+") do
        local name, amount = part:match("^%s*(.-)%s*%((%d+)%)%s*$")
        name = name or part:match("^%s*(.-)%s*$")
        amount = tonumber(amount) or 1
        if name ~= "" then
            local itemID = itemIDByName(name)
            if itemID then
                reagents = LootCodec.Add(reagents, itemID, amount)
            else
                unknown = unknown or {}
                unknown[name] = amount
            end
        end
    end

    return reagents, unknown
end

-- What the tooltip of the recipe item says about its recipe: the result, named
-- like the recipe below the item's own name, and the reagents.
local function readItemTooltip(itemID, name)
    local texts = Compat.ItemTooltipTexts(itemID)
    if not texts then
        return nil
    end

    local result
    for index = 2, #texts do
        if texts[index] == name then
            result = itemIDByName(name)
            break
        end
    end
    local line = reagentsLine(texts)
    local reagents, unknown
    if line then
        reagents, unknown = parseReagents(line)
    end

    return result, reagents, unknown
end

-- Whether the entry of a recipe item still misses something its tooltip names.
-- Item 0 stood for unknown names in entries read before that was caught; the
-- reagents are sorted by id, so it comes first.
local function incomplete(entry)
    return not entry.o or entry.o == 0 or not entry.r or entry.u ~= nil or entry.r:sub(1, 2) == "0:"
end

local function sameAmounts(left, right)
    if left == nil or right == nil then
        return left == right
    end
    for name, amount in pairs(left) do
        if right[name] ~= amount then
            return false
        end
    end
    for name in pairs(right) do
        if left[name] == nil then
            return false
        end
    end

    return true
end

-- Reads result and reagents of the entry under the recipe item from its tooltip,
-- keeping what an earlier read found. Returns whether the entry changed.
local function completeItemEntry(entry)
    local result, reagents, unknown = readItemTooltip(entry.i, entry.n)
    if not result and not reagents and not unknown then
        return false
    end

    local changed = false
    if (result and result ~= entry.o) or entry.o == 0 then
        entry.o = result
        changed = true
    end
    -- A read reagents line replaces the earlier reagents as a whole.
    if (reagents or unknown) and (reagents ~= entry.r or not sameAmounts(unknown, entry.u)) then
        entry.r = reagents
        entry.u = unknown
        changed = true
    end

    return changed
end

-- Whether this character knows the recipe comes from the "Already known" line
-- of the recipe item, as the learned state is kept by recipe id otherwise.
-- Returns whether the state changed.
local function updateItemKnown(itemID)
    local known = ns.characterDB and ns.characterDB.meta.recipesKnown
    local texts = known and type(ITEM_SPELL_KNOWN) == "string" and Compat.ItemTooltipTexts(itemID)
    if not texts then
        return false
    end

    local isKnown
    for _, text in ipairs(texts) do
        if text == ITEM_SPELL_KNOWN then
            isKnown = true
            break
        end
    end
    -- A recipe the character knew before stays recorded as unlearned.
    local state = isKnown
    if not state and known[-itemID] ~= nil then
        state = false
    end
    if known[-itemID] == state then
        return false
    end

    known[-itemID] = state
    return true
end

-- Recipes with an id by name; the lowest id wins, so pairs() does not decide.
local function listedByName(recipes)
    local index = {}
    for recipeID, entry in pairs(recipes) do
        if entry and entry.n and recipeID > 0 and (not index[entry.n] or recipeID < index[entry.n]) then
            index[entry.n] = recipeID
        end
    end

    return index
end

-- Lists the recipe the recipe item teaches as seen in the scope: the recipe the
-- scope already has, the catalog recipe, or one under the item while neither
-- knows it. Recipes recorded before the catalog existed are only in the scope.
-- Returns whether the scope changed.
local function adoptItem(scope, itemID, itemName, catalogIndex, scopeIndex, now)
    local name = taughtName(itemName)
    if not name or Compat.ItemClass(itemID) ~= Enum.ItemClass.Recipe then
        return false
    end

    -- The entry under the item is left over once the recipe is listed.
    if scopeIndex[name] then
        return dropItemEntry(scope, itemID)
    end
    local recipeID = catalogIndex[name]
    if recipeID then
        storeListed(scope, recipeID, ns.sharedDB.recipeCatalog[recipeID], now, itemID)
        scopeIndex[name] = recipeID
        return true
    end

    local recipes = scope.recipes.recipes

    local entry = recipes[-itemID]
    if entry then
        local completed = incomplete(entry) and completeItemEntry(entry)
        return updateItemKnown(itemID) or completed
    end
    entry = store(scope, -itemID, { n = name, p = Compat.RecipeProfession(itemID), i = itemID }, now)
    completeItemEntry(entry)
    updateItemKnown(itemID)
    return true
end

-- Completes the entries of recipe items once the client has loaded the items
-- their tooltips name. Returns whether one changed.
function Recipes.CompleteItemEntries()
    if not ns.IsRecording() or not ns.recordScopes then
        return false
    end

    local changed = false
    for _, scope in ipairs(ns.recordScopes) do
        for recipeID, entry in pairs(scope.recipes.recipes) do
            if recipeID < 0 and entry.i and incomplete(entry) then
                changed = completeItemEntry(entry) or changed
            end
        end
    end

    return changed
end

-- Lists the recipe of a newly recorded recipe item, e.g. one a merchant offers
-- or one from loot, as seen without opening the profession window. Returns
-- whether one was new.
function Recipes.AdoptForItem(itemID, itemName)
    if not ns.IsRecording() or not ns.sharedDB or not taughtName(itemName) then
        return false
    end

    local catalogIndex = listedByName(ns.sharedDB.recipeCatalog)
    local now = time()
    local adopted = false
    for _, scope in ipairs(ns.recordScopes) do
        local scopeIndex = listedByName(scope.recipes.recipes)
        adopted = adoptItem(scope, itemID, itemName, catalogIndex, scopeIndex, now) or adopted
    end

    return adopted
end

-- Lists the recipes of the recipe items each scope recorded before this was
-- done, e.g. on an earlier merchant visit. Returns whether one was new.
function Recipes.AdoptRecordedItems()
    if not ns.IsRecording() or not ns.sharedDB then
        return false
    end

    local catalogIndex = listedByName(ns.sharedDB.recipeCatalog)
    local now = time()
    local adopted = false
    for _, scope in ipairs(ns.recordScopes) do
        local scopeIndex = listedByName(scope.recipes.recipes)
        for itemID, item in pairs(scope.items.items) do
            adopted = adoptItem(scope, itemID, item.n, catalogIndex, scopeIndex, now) or adopted
        end
    end

    return adopted
end

function Recipes.Capture()
    if
        not ns.IsRecording()
        or not ns.recipesDB
        or not ns.characterDB
        or not C_TradeSkillUI
        or not C_TradeSkillUI.GetAllRecipeIDs
    then
        return
    end

    -- The learned state of a linked or guild profession belongs to someone else.
    if C_TradeSkillUI.IsTradeSkillLinked() or C_TradeSkillUI.IsTradeSkillGuild() then
        return
    end

    local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
    if type(recipeIDs) ~= "table" then
        return
    end

    local scopes = ns.recordScopes
    local known = ns.characterDB.meta.recipesKnown
    local found = {}
    for index, scope in ipairs(scopes) do
        found[index] = recipeItems(scope.items.items)
    end
    local catalog = ns.sharedDB.recipeCatalog
    local now = time()
    local captured, unlearned = 0, 0

    for index = 1, math.min(#recipeIDs, MAX_RECIPES) do
        local recipeID = recipeIDs[index]
        local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if type(info) == "table" then
            local learned = info.learned == true
            local name = not Compat.IsSecret(info.name) and info.name or ""
            local read
            -- Each recipe is read for the catalog once, false without a result;
            -- recorded ones are read on every visit.
            if catalog[recipeID] == nil then
                read = readRecipe(recipeID, info)
                catalog[recipeID] = read or false
            end
            local stored = false
            for scopeIndex, scope in ipairs(scopes) do
                -- A recorded recipe is refreshed even if only another character knows it.
                local itemID = found[scopeIndex][name]
                if learned or scope.recipes.recipes[recipeID] or itemID then
                    read = read or readRecipe(recipeID, info)
                    if read then
                        storeListed(scope, recipeID, read, now, itemID)
                        stored = true
                    end
                end
            end
            if stored then
                if learned then
                    known[recipeID] = true
                end
                captured = captured + 1
            end
            -- The window lists a recipe the character knew as not learned any more.
            if not learned and known[recipeID] == true then
                known[recipeID] = false
                unlearned = unlearned + 1
            end
        end
    end

    local adopted = Recipes.AdoptForQuests()
    if captured > 0 or unlearned > 0 or adopted then
        ns.Debug(ns.L["Recipes"], ns.L["%d recipes"]:format(captured), Colors.item)
        ns.DataChanged()
    end
end

-- The date a recipe was learned by this character, or first recorded otherwise.
function Recipes.AddedAt(recipe, recipeID)
    return ns.characterDB.meta.recipesLearned[recipeID] or recipe.s
end

-- The recipe item that teaches the recipe, as recorded in the active mode.
function Recipes.SourceItem(recipe)
    if recipe.i then
        return recipe.i
    end
    if not recipe.n then
        return nil
    end

    if not activeRecipeItems then
        activeRecipeItems = recipeItems(ns.itemsDB and ns.itemsDB.items or EMPTY)
    end

    return activeRecipeItems[recipe.n]
end

-- "trainer", "item" with the recipe item, or nil when the source is unknown, for
-- example for a recipe learned before the recording.
function Recipes.Source(recipe)
    if recipe.t then
        return "trainer"
    end

    local itemID = Recipes.SourceItem(recipe)
    if itemID then
        return "item", itemID
    end

    return nil
end

-- Short text of the source, e.g. "Trainer" or "Recipe from a merchant".
function Recipes.SourceText(recipe)
    local kind, itemID = Recipes.Source(recipe)
    if kind == "trainer" then
        return ns.L["Trainer"]
    elseif kind == "item" then
        return ns.L[ITEM_SOURCES[ns.Services.Items.Origin(itemID)]]
    end

    return ns.L["Unknown source"]
end

-- A learned recipe wins over one only seen, a listed one over one known only by
-- its recipe item, then the lower id.
local function better(recipeID, other, known)
    if not other then
        return true
    end
    if (known[recipeID] == true) ~= (known[other] == true) then
        return known[recipeID] == true
    end
    if (recipeID > 0) ~= (other > 0) then
        return recipeID > 0
    end

    return recipeID < other
end

local function buildRecipesByName()
    local index = {}
    local known = ns.characterDB.meta.recipesKnown
    local function add(name, recipeID)
        if name and better(recipeID, index[name], known) then
            index[name] = recipeID
        end
    end

    for recipeID, recipe in pairs(ns.recipesDB.recipes) do
        add(recipe.n, recipeID)
        add(recipe.o and ns.Services.Items.Name(recipe.o), recipeID)
    end

    return index
end

-- The recorded recipe named so or making an item named so, for texts such as
-- quest objectives that name an item without its id.
function Recipes.ForName(name)
    if not ns.recipesDB or not name then
        return nil
    end
    if not recipesByName then
        recipesByName = buildRecipesByName()
    end

    return recipesByName[name]
end

function Recipes.Newest(limit)
    return ns.Util.CollectTop({}, ns.recipesDB and ns.recipesDB.recipes, limit, Recipes.AddedAt)
end

ns.On("NEW_RECIPE_LEARNED", Recipes, function(_, recipeID)
    if not ns.IsRecording() or not ns.characterDB or not recipeID or Compat.IsSecret(recipeID) then
        return
    end

    local now = time()
    local meta = ns.characterDB.meta
    meta.recipesKnown[recipeID] = true
    meta.recipesLearned[recipeID] = now
    local read = readRecipe(recipeID, C_TradeSkillUI.GetRecipeInfo(recipeID))
    if read then
        for _, scope in ipairs(ns.recordScopes) do
            local itemID = read.n and recipeItems(scope.items.items)[read.n]
            local entry = storeListed(scope, recipeID, read, now, itemID)
            if trainerOpen then
                entry.t = true
            end
        end
    end
    ns.DataChanged()
end)

-- Recipe items recorded before their recipes were listed.
ns.On("PLAYER_LOGIN", Recipes, function()
    if Recipes.AdoptRecordedItems() then
        ns.DataChanged()
    end
end)

-- Professions seen in this session. One that disappears was dropped and its
-- recipes are unlearned. Professions only seen missing, such as while the client
-- still loads them after the login, never count as dropped.
local seenProfessions = {}

local function forgetDroppedProfessions()
    local names = Compat.ProfessionNames()
    if not names or not ns.characterDB or not ns.characterScope then
        return
    end

    local dropped
    for name in pairs(seenProfessions) do
        if not names[name] then
            dropped = dropped or {}
            dropped[name] = true
            seenProfessions[name] = nil
        end
    end
    for name in pairs(names) do
        seenProfessions[name] = true
    end
    if not dropped then
        return
    end

    local known = ns.characterDB.meta.recipesKnown
    local changed = false
    for recipeID, recipe in pairs(ns.characterScope.recipes.recipes) do
        if known[recipeID] == true and recipe.p and dropped[recipe.p] then
            known[recipeID] = false
            changed = true
        end
    end
    if changed then
        ns.DataChanged()
    end
end

ns.On("PLAYER_LOGIN", Recipes, forgetDroppedProfessions)
ns.On("SKILL_LINES_CHANGED", Recipes, forgetDroppedProfessions)

-- Whether the trainer service creates the item the recipe makes, so a tooltip
-- spell that is no recipe of the service is not taken for one.
local function teachesResult(read, resultID)
    return resultID == nil or resultID == read.o
end

-- Records the recipes a profession trainer lists, also those the character
-- cannot learn, as seen in every scope and in the catalog, taught by a trainer.
-- The list only holds what the trainer's filter shows.
function Recipes.CaptureTrainer()
    if
        not trainerOpen
        or not ns.IsRecording()
        or not ns.characterDB
        or not ns.sharedDB
        or not IsTradeskillTrainer
        or not IsTradeskillTrainer()
    then
        return
    end

    local scopes = ns.recordScopes
    local found = {}
    for index, scope in ipairs(scopes) do
        found[index] = recipeItems(scope.items.items)
    end
    local known = ns.characterDB.meta.recipesKnown
    local catalog = ns.sharedDB.recipeCatalog
    local now = time()
    local captured = 0

    for index = 1, math.min(GetNumTrainerServices() or 0, MAX_RECIPES) do
        local serviceType = Compat.TrainerServiceType(index)
        local recipeID, resultID
        if serviceType and serviceType ~= "header" then
            recipeID, resultID = Compat.TrainerServiceRecipe(index)
        end
        local read = recipeID and readRecipe(recipeID, C_TradeSkillUI.GetRecipeInfo(recipeID))
        if read and read.n and teachesResult(read, resultID) then
            read.p = read.p or Compat.TrainerServiceProfession(index)
            local changed = not catalog[recipeID]
            catalog[recipeID] = catalog[recipeID] or read
            for scopeIndex, scope in ipairs(scopes) do
                local entry = scope.recipes.recipes[recipeID]
                changed = changed or not entry or not entry.t
                entry = storeListed(scope, recipeID, read, now, found[scopeIndex][read.n])
                entry.t = true
            end
            if serviceType == "used" and known[recipeID] ~= true then
                known[recipeID] = true
                changed = true
            end
            if changed then
                captured = captured + 1
            end
        end
    end

    if captured > 0 then
        ns.Debug(ns.L["Trainer"], ns.L["%d recipes"]:format(captured), Colors.item)
        ns.DataChanged()
    end
end

-- The list arrives with the window and changes with the trainer's filter.
local function scheduleTrainerCapture()
    ns.Debounce("recipe-trainer", 0.2, Recipes.CaptureTrainer)
end

ns.On("TRAINER_SHOW", Recipes, function()
    trainerOpen = true
    scheduleTrainerCapture()
end)

ns.On("TRAINER_UPDATE", Recipes, function()
    if trainerOpen then
        scheduleTrainerCapture()
    end
end)

ns.On("TRAINER_CLOSED", Recipes, function()
    trainerOpen = false
end)

ns.OnDataChanged(Recipes, function()
    activeRecipeItems = nil
    recipesByName = nil
end)

ns.On("TRADE_SKILL_SHOW", Recipes, function()
    Recipes.Capture()
end)

-- Item names arrive asynchronously; the recipe views are rebuilt once they do.
ns.On("GET_ITEM_INFO_RECEIVED", Recipes, function()
    ns.Debounce("recipe-items", 0.3, function()
        Recipes.CompleteItemEntries()
        ns.DataChanged()
    end)
end)
