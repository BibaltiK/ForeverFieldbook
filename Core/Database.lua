local addonName, ns = ...

local DB_VERSION = 8

local function accountDefaults()
    return {
        version = DB_VERSION,
        modes = {},
        options = {
            showIDs = false,
            showKillTooltip = true,
            showTargetInfo = true,
            -- Item details show the price of the auction price addon the player uses.
            showAuctionPrices = true,
            -- Removing an errand from its menu asks first.
            confirmErrandRemove = true,
            -- Accepted quests add what they need to the errands.
            autoQuestErrands = true,
            -- Errands of quests show only while the quest log tracks the quest.
            errandsFollowTracker = true,
            -- Hidden errands show while the player is in a zone where they can be obtained.
            errandsShowNearby = true,
            -- Quests list every errand, not only what the character crafts for them.
            errandsAllQuests = false,
            debug = false,
            -- Reports how long opening a tab and drawing portraits take.
            timing = false,
            trackNameplates = false,
            captureAllPages = true,
            pinSize = 22,
            useTomTom = false,
            announceRares = true,
            showNotePins = true,
            -- Zone filters start from the zone the player is in instead of every zone.
            zoneFiltersFollow = false,
            -- What is recorded. A category that is off keeps its data; `paused`
            -- stops every recording, also of the chronicle, recipes and collection.
            recording = {
                paused = false,
                bestiary = true,
                items = true,
                quests = true,
                fishing = true,
                gathering = true,
                encounters = true,
                instances = true,
                books = true,
                crafting = true,
            },
            -- "auto" follows the client, otherwise a locale of ns.languages.
            language = "auto",
            -- Points added to the fonts of each group of texts.
            fontSizes = { tabs = 0, overview = 0, lists = 0, details = 0, texts = 0 },
        },
        window = {
            point = "CENTER",
            relativePoint = "CENTER",
            x = 0,
            y = 0,
            width = 1184,
            height = 790,
        },
        minimap = {
            angle = 220,
        },
        targetInfo = {
            relativePoint = "CENTER",
            x = 340,
            y = 120,
            -- Opened with /ff target: stays open without a target until closed.
            shown = true,
            -- The lock in the corner of the window stops it from being moved.
            locked = false,
            -- Opacity of the background in percent, and whether it has a border.
            opacity = 100,
            border = true,
        },
        -- The window of the errands; opened with /ff errands or when
        -- something is added to the list.
        errands = {
            relativePoint = "CENTER",
            x = -340,
            y = 120,
            shown = true,
            locked = false,
            opacity = 100,
            border = true,
            width = 494,
            height = 560,
            -- The height follows the content until the user sizes the window;
            -- then it follows within that size, or with autoGrow off not at all.
            sized = false,
            autoGrow = false,
            -- Minimized to its title, like the quest tracker.
            minimized = false,
            -- The whole list is shown although errands are tracked.
            showAll = false,
            -- Where the small tracker of the tracked errands sits; it takes
            -- its look and its behaviour in combat from the window above.
            tracker = {
                relativePoint = "CENTER",
                x = -340,
                y = 120,
                locked = false,
            },
            -- Hidden during combat, or shown but letting clicks through.
            hideInCombat = true,
            clickThroughInCombat = true,
            -- What the filter menu of the window shows; hidden errands stay
            -- out unless asked for.
            filters = {
                done = true,
                hidden = false,
                quest = true,
                group = true,
                loose = true,
                craft = true,
                buy = true,
                gather = true,
                loot = true,
                learn = true,
                unseen = true,
                unknown = true,
            },
        },
        filters = {
            collection = "all",
            collectionStatus = "all",
            collectionGroup = "none",
            bestiary = "mob",
            bestiaryStatus = "all",
            bestiarySort = "total_value",
            bestiaryGroup = "none",
            -- Filters with several choices keep a set of the chosen ids.
            bestiaryTypes = {},
            bestiaryRanks = {},
            bestiaryZones = {},
            bestiaryServices = {},
            books = "all",
            booksSort = "name",
            booksGroup = "continent",
            booksZones = {},
            lore = "stories",
            loreKind = "all",
            loreSort = "name",
            loreGroup = "zone",
            compendium = "newest",
            compendiumGroup = "none",
            compendiumQualities = {},
            compendiumOrigins = {},
            recipesStatus = "all",
            recipesSort = "name",
            recipesGroup = "profession",
            recipesProfessions = {},
            questsStatus = "active",
            questsSort = "name",
            questsGroup = "none",
            questsZones = {},
            -- Zone filters chosen by hand; the others follow the current zone.
            manualZones = {},
            notesGroup = "none",
            notesTags = {},
            -- Date filters keep { preset, basis, from, to }.
            notesDate = {},
            bestiaryDate = {},
            compendiumDate = {},
            questsDate = {},
            recipesDate = {},
            booksDate = {},
            loreDate = {},
            fishingDate = {},
            gatheringDate = {},
            encountersDate = {},
            chronicleDate = {},
            chronicleKinds = {},
            chronicleGroup = "month",
            instancesKinds = {},
            instancesZones = {},
            instancesDate = {},
            instancesSort = "recent",
            instancesGroup = "kind",
            fishingSort = "name",
            fishingGroup = "zone",
            fishingZones = {},
            gatheringKind = "all",
            gatheringSort = "name",
            gatheringGroup = "zone",
            gatheringZones = {},
            encountersKind = "all",
            encountersSort = "recent",
            encountersGroup = "guild",
            encountersClasses = {},
            craftingStatus = "all",
            craftingSort = "name",
            craftingGroup = "profession",
            craftingProfessions = {},
            craftingDate = {},
        },
        collapsed = {},
        -- The player's corrections of the stories, see Services/Lore.lua: names
        -- by story key, quests pinned to a story, quests taken out, stories
        -- merged into another, and terms that bind nothing.
        lore = {
            names = {},
            pins = {},
            out = {},
            merged = {},
            ignore = {},
            nextStory = 1,
        },
        -- Display ids of creature portraits by creature id.
        portraits = {},
    }
end

-- Whether observations of `category` are recorded now. Without a category only
-- the pause decides, for records that belong to no category.
function ns.IsRecording(category)
    if not ns.recordScopes then
        return false
    end

    local recording = ns.db.options.recording
    if recording.paused then
        return false
    end

    return category == nil or recording[category] ~= false
end

function ns.SetRecordingPaused(paused)
    if not ns.db then
        return
    end

    ns.db.options.recording.paused = paused
    print(("|cffd4af6bFFB:|r %s"):format(paused and ns.L["Recording paused"] or ns.L["Recording resumed"]))
    ns.DataChanged()
end

-- Data that follows the active mode: notes, opened writings, tracked collection
-- items, quests, fishing and gathering places, crafts, met players, visited
-- instances, the events
-- of the chronicle, the goals and the dates of newly acquired mounts and pets.
local function bundleDefaults()
    return {
        notes = {},
        nextNoteID = 1,
        tracked = {},
        acquired = {},
        quests = {},
        books = {},
        fishing = {},
        gathering = {},
        crafting = {},
        encounters = {},
        instances = {},
        chronicle = {},
        goals = {},
    }
end

-- The character's own record. Its bundle is used in character mode only.
local function characterDefaults()
    local defaults = bundleDefaults()
    defaults.version = DB_VERSION
    defaults.meta = {
        recipesKnown = {},
        recipesLearned = {},
        -- What the character wants to have: { i = item id, n = items wanted,
        -- r = recipe id when it was added from one }, see Services/Errands.lua.
        errands = {},
        -- Names of the player's own groups of errands by group id.
        errandGroups = {},
        -- Row keys of the items folded in in the window of the errands.
        errandsFolded = {},
        modeHint = false,
        -- Completed quests without a title, the client's hidden markers; they
        -- are not asked for again, see Services/QuestLines.lua.
        questsUntitled = {},
        -- Members of the current group that were already handled, and whether
        -- the player joined or formed the group on purpose.
        group = {},
        groupChosen = false,
        -- `instanceRun` names the run of a dungeon or raid in progress, see
        -- Services/Instances.lua.
    }
    return defaults
end

local function sharedDefaults()
    return {
        version = DB_VERSION,
        bundle = bundleDefaults(),
        bestiary = { version = DB_VERSION, mobs = {}, npcs = {} },
        -- Every recipe a profession window listed, as { n, p, o, r } by recipe id.
        -- Game data rather than a record: it is only looked up, so a quest that
        -- names a recipe finds it without opening the window again.
        recipeCatalog = {},
        -- Texts of quests as their windows showed them, see Services/QuestTexts.lua,
        -- and the client's quest lines, see Services/QuestLines.lua. Game data,
        -- the same for every character, so it is kept once.
        questTexts = {},
        questLines = {},
    }
end

local function itemsDefaults()
    return {
        version = DB_VERSION,
        items = {},
    }
end

local function bestiaryDefaults()
    return {
        version = DB_VERSION,
        mobs = {},
        npcs = {},
    }
end

local function recipesDefaults()
    return {
        version = DB_VERSION,
        recipes = {},
    }
end

-- Fills in missing keys without replacing existing user data.
local function applyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then
            target[key] = value
        elseif type(value) == "table" and type(target[key]) == "table" then
            applyDefaults(target[key], value)
        end
    end

    return target
end

local function migrate(db, defaults)
    applyDefaults(db, defaults)

    -- Bump DB_VERSION and add sequential steps here when the schema changes.
    db.version = DB_VERSION
    return db
end

-- Version 1 kept every creature sighting in the character database. Those
-- entries carry no attackable information, so they move to npcs and are
-- promoted to mobs on their next attackable sighting.
function ns.MigrateLegacyBestiary(character, bestiary)
    local legacy = character.bestiary
    if type(legacy) ~= "table" then
        return
    end

    for creatureID, entry in pairs(legacy) do
        bestiary.npcs[creatureID] = {
            name = entry.name,
            nameLocale = entry.nameLocale,
            sightings = entry.count or 0,
            firstSeen = entry.firstSeen,
            lastSeen = entry.lastSeen,
            maps = entry.maps or {},
        }
    end

    character.bestiary = nil
end

-- Up to version 4 every recipe of a profession was stored as soon as its window
-- opened, often under the wrong profession. Only the recipes this character knows
-- are kept; those of other characters return when they open their professions.
function ns.MigrateLegacyRecipes(character, recipesDB)
    local known = character.meta.recipesKnown
    for recipeID, recipe in pairs(recipesDB.recipes) do
        if known[recipeID] then
            recipe.p = nil
        else
            recipesDB.recipes[recipeID] = nil
        end
    end
end

-- Up to version 0.5 the recipes existed once for the account. A character that
-- gets its own recipe store keeps the ones it learned itself, so character mode
-- shows nothing that only another character recorded.
function ns.SeedCharacterRecipes(character, account, own)
    for recipeID in pairs(character.meta.recipesKnown) do
        local recipe = account.recipes[recipeID]
        if recipe and not own.recipes[recipeID] then
            local copy = {}
            for key, value in pairs(recipe) do
                copy[key] = value
            end
            own.recipes[recipeID] = copy
        end
    end
end

-- Up to version 7 the objectives of every character's open quests took catalog
-- recipes into the character scope too, so a new character listed recipes only
-- another character's quest named. A character recipe stays if the character
-- learned or unlearned it, a trainer listed it, its recipe item is recorded by
-- the character, or one of the character's own quests names it or its result.
function ns.DropForeignQuestRecipes(character, items, recipesDB, itemNames)
    local named = {}
    for _, quest in pairs(character.quests) do
        for _, objective in ipairs(quest.o or {}) do
            named[objective.text] = true
        end
    end
    for _, item in pairs(items.items) do
        local taught = type(item.n) == "string" and item.n:match("^[^:]+:%s*(.+)$")
        if taught then
            named[taught] = true
        end
    end

    local known = character.meta.recipesKnown
    for recipeID, recipe in pairs(recipesDB.recipes) do
        local result = recipe.o and itemNames(recipe.o)
        local keep = recipeID < 0
            or known[recipeID] ~= nil
            or recipe.t
            or recipe.i
            or named[recipe.n]
            or (result and named[result])
        if not keep then
            recipesDB.recipes[recipeID] = nil
        end
    end
end

-- Adds the character to the dates of older records. Both scopes get the same
-- timestamp when a record is made, so an account record with the date of this
-- character's own record was made by this character. Other dates stay without one.
local function fillAuthors(own, shared, timeField, authorField, who)
    for id, record in pairs(own) do
        local timestamp = record[timeField]
        if timestamp then
            record[authorField] = record[authorField] or who
            local other = shared[id]
            if other and other[timeField] == timestamp then
                other[authorField] = other[authorField] or who
            end
        end
    end
end

-- A writing that was read once was read first and last at the same time.
local function fillFirstRead(books)
    for _, entry in pairs(books) do
        if not entry.firstRead and entry.reads == 1 then
            entry.firstRead = entry.lastRead
        end
    end
end

-- When this character made every read of a writing, it also made the first one,
-- even if the date of that read was never stored.
local function fillFirstReader(own, shared, who)
    for key, entry in pairs(own) do
        entry.firstReadBy = entry.firstReadBy or who
        local other = shared[key]
        if other and not other.firstReadBy and other.reads == entry.reads then
            other.firstReadBy = who
        end
    end
end

-- Only fills gaps, so it can run at every login.
function ns.FillAuthors(own, shared, who)
    fillFirstRead(own.bundle.books)
    fillFirstRead(shared.bundle.books)
    fillAuthors(own.bundle.books, shared.bundle.books, "firstRead", "firstReadBy", who)
    fillAuthors(own.bundle.books, shared.bundle.books, "lastRead", "lastReadBy", who)
    fillFirstReader(own.bundle.books, shared.bundle.books, who)
    fillAuthors(own.items.items, shared.items.items, "s", "sb", who)
    for _, key in ipairs({ "fishing", "gathering" }) do
        fillAuthors(own.bundle[key], shared.bundle[key], "firstSeen", "firstSeenBy", who)
        fillAuthors(own.bundle[key], shared.bundle[key], "lastSeen", "lastSeenBy", who)
    end
end

local function playerKey()
    local guid = UnitGUID("player")
    if type(guid) ~= "string" or ns.Compat.IsSecret(guid) then
        return nil
    end

    return guid
end

local function fixNoteIDs()
    local maxID = 0
    for noteID in pairs(ns.charDB.notes) do
        if noteID > maxID then
            maxID = noteID
        end
    end

    if (ns.charDB.nextNoteID or 1) <= maxID then
        ns.charDB.nextNoteID = maxID + 1
    end
end

-- Points the shared database references at the active mode's stores. Services
-- read these references on every call, so nothing else needs to change.
function ns.ApplyDataMode(mode)
    if not ns.characterDB then
        return
    end

    if mode == "character" then
        ns.charDB = ns.characterDB
        ns.bestiaryDB = ns.characterBestiaryDB
        ns.itemsDB = ns.characterItemsDB
        ns.recipesDB = ns.characterRecipesDB
    else
        mode = "account"
        ns.charDB = ns.sharedDB.bundle
        ns.bestiaryDB = ns.sharedDB.bestiary
        ns.itemsDB = ns.accountItemsDB
        ns.recipesDB = ns.accountRecipesDB
    end

    ns.dataMode = mode
    fixNoteIDs()
end

-- Resolves the mode of the logged-in character; new characters start in
-- character mode. Requires the player GUID, which is unavailable while the
-- addon loads.
function ns.ResolveDataMode()
    local key = playerKey()
    if not key or not ns.db or not ns.characterDB then
        return
    end

    local modes = ns.db.modes
    local mode = modes[key]
    if not mode then
        mode = "character"
        modes[key] = mode
    end

    ns.ApplyDataMode(mode)

    if not ns.characterDB.meta.modeHint then
        ns.characterDB.meta.modeHint = true
        local hint = mode == "character"
                and ns.L["Your data stays with this character (character mode). Turn off Options → Character mode to see the data of all characters."]
            or ns.L["Your data is shared by all characters (account mode). Options → Character mode keeps data for this character only."]
        print(("|cffd4af6bFFB:|r %s"):format(hint))
    end
end

function ns.SetDataMode(mode)
    local key = playerKey()
    if not key or not ns.db or (mode ~= "account" and mode ~= "character") then
        return false
    end

    ns.db.modes[key] = mode
    ns.ApplyDataMode(mode)
    ns.DataChanged()
    return true
end

-- The version a saved table had before this load; a new table is current.
local function storedVersion(name)
    local db = _G[name]
    return type(db) == "table" and db.version or DB_VERSION
end

local function loadTable(name, defaults)
    local db = _G[name]
    if type(db) ~= "table" then
        db = {}
    end

    db = migrate(db, defaults)
    _G[name] = db
    return db
end

ns.On("ADDON_LOADED", ns, function(_, loadedAddon)
    if loadedAddon ~= addonName then
        return
    end

    -- Up to version 5 places were merged within a radius of 20 instead of 30;
    -- version 6 left out the places of gathering sources.
    local accountSpotsOld = storedVersion("ForeverFieldbookSharedDB") < 7
        or storedVersion("ForeverFieldbookItemsDB") < 7
    local characterSpotsOld = storedVersion("ForeverFieldbookCharDB") < 7
        or storedVersion("ForeverFieldbookBestiaryDB") < 7
        or storedVersion("ForeverFieldbookCharItemsDB") < 7
    ns.db = loadTable("ForeverFieldbookDB", accountDefaults())
    -- Before any window is built, so every text appears in the chosen language.
    ns.ApplyLanguage(ns.db.options.language)
    ns.accountItemsDB = loadTable("ForeverFieldbookItemsDB", itemsDefaults())
    ns.sharedDB = loadTable("ForeverFieldbookSharedDB", sharedDefaults())
    local storedRecipes = _G.ForeverFieldbookRecipesDB
    local recipesVersion = type(storedRecipes) == "table" and storedRecipes.version or DB_VERSION
    ns.accountRecipesDB = loadTable("ForeverFieldbookRecipesDB", recipesDefaults())
    ns.characterDB = loadTable("ForeverFieldbookCharDB", characterDefaults())
    ns.characterBestiaryDB = loadTable("ForeverFieldbookBestiaryDB", bestiaryDefaults())
    ns.characterItemsDB = loadTable("ForeverFieldbookCharItemsDB", itemsDefaults())
    local newCharacterRecipes = type(_G.ForeverFieldbookCharRecipesDB) ~= "table"
    local characterRecipesVersion = storedVersion("ForeverFieldbookCharRecipesDB")
    ns.characterRecipesDB = loadTable("ForeverFieldbookCharRecipesDB", recipesDefaults())

    ns.MigrateLegacyBestiary(ns.characterDB, ns.characterBestiaryDB)
    if recipesVersion < 5 then
        ns.MigrateLegacyRecipes(ns.characterDB, ns.accountRecipesDB)
    end
    if newCharacterRecipes then
        ns.SeedCharacterRecipes(ns.characterDB, ns.accountRecipesDB, ns.characterRecipesDB)
    elseif characterRecipesVersion < 8 then
        ns.DropForeignQuestRecipes(ns.characterDB, ns.characterItemsDB, ns.characterRecipesDB, function(itemID)
            local item = ns.characterItemsDB.items[itemID] or ns.accountItemsDB.items[itemID]
            return item and item.n
        end)
    end
    ns.accountScope = {
        bundle = ns.sharedDB.bundle,
        bestiary = ns.sharedDB.bestiary,
        items = ns.accountItemsDB,
        recipes = ns.accountRecipesDB,
    }
    ns.characterScope = {
        character = true,
        bundle = ns.characterDB,
        bestiary = ns.characterBestiaryDB,
        items = ns.characterItemsDB,
        recipes = ns.characterRecipesDB,
    }
    -- Every observation is written to both scopes. The data mode only decides
    -- which scope the views read, so switching never loses or hides records.
    ns.recordScopes = { ns.accountScope, ns.characterScope }
    if accountSpotsOld then
        ns.Services.Locations.NormalizeScope(ns.accountScope)
    end
    if characterSpotsOld then
        ns.Services.Locations.NormalizeScope(ns.characterScope)
    end
    ns.ApplyDataMode("account")
    ns.ResolveDataMode()
end)

-- The player's GUID and name are available only after login, so the mode is
-- resolved again.
ns.On("PLAYER_LOGIN", ns, function()
    ns.ResolveDataMode()

    local who = ns.Compat.PlayerFullName()
    if who and ns.characterScope then
        ns.FillAuthors(ns.characterScope, ns.accountScope, who)
    end
    -- A forgotten pause would silently lose every record of the session.
    if ns.db and ns.db.options.recording.paused then
        print(("|cffd4af6bFFB:|r %s"):format(ns.L["Recording is paused. /ff pause resumes it."]))
    end
end)
