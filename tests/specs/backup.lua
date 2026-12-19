local helpers = ...

local ns = helpers.newNamespace()
helpers.loadFile("Core/Util.lua", ns)
helpers.loadFile("Core/Compat.lua", ns)
helpers.loadFile("Shared/Codec.lua", ns)
helpers.loadFile("Services/Locations.lua", ns)
helpers.loadFile("Services/DataSets.lua", ns)
helpers.loadFile("Services/Backup.lua", ns)

local Codec = ns.Codec
local Compat = ns.Compat
local Backup = ns.Services.Backup

local changes = 0
ns.DataChanged = function()
    changes = changes + 1
end
local clears = 0
ns.DataCleared = function()
    clears = clears + 1
end
ns.Services.Chronicle.MAX_EVENTS = 3
ns.Services.Recipes.AddedAt = function(recipe, recipeID)
    return ns.characterDB.meta.recipesLearned[recipeID] or recipe.s
end

local DAY = 86400

local function bundle()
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
        chronicle = {},
    }
end

-- Fresh account and character scopes with the account mode active.
local function setUp()
    local account =
        { bundle = bundle(), bestiary = { mobs = {}, npcs = {} }, items = { items = {} }, recipes = { recipes = {} } }
    local character = {
        character = true,
        bundle = bundle(),
        bestiary = { mobs = {}, npcs = {} },
        items = { items = {} },
        recipes = { recipes = {} },
    }
    character.bundle.meta = { recipesKnown = {}, recipesLearned = {} }
    ns.accountScope, ns.characterScope = account, character
    ns.recordScopes = { account, character }
    ns.characterDB = character.bundle
    ns.recipesDB = account.recipes
    ns.dataMode = "account"
    ns.charDB = account.bundle
    Backup.SetMode(nil)
    return account, character
end

local function sameValue(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then
        return left == right
    end
    for key, value in pairs(left) do
        if not sameValue(value, right[key]) then
            return false
        end
    end
    for key in pairs(right) do
        if left[key] == nil then
            return false
        end
    end
    return true
end

helpers.test("Codec keeps nested tables, strings and numbers", function()
    local value = {
        title = 'quote " pipe | line\nbreak s3:x',
        [1] = 1.5,
        [2] = -7,
        [40000] = true,
        nested = { deeper = { false, "", 1e20 } },
        ["12"] = "string key",
    }
    local text = Codec.Serialize(value)
    helpers.assertTrue(sameValue(Codec.Deserialize(text), value), "round trip")
    helpers.assertEqual(Codec.Deserialize(text)[40000], true, "number keys stay numbers")
    helpers.assertEqual(Codec.Deserialize(text)["12"], "string key", "string keys stay strings")
end)

helpers.test("Codec writes whole numbers beyond 32 bits", function()
    -- The game's string.format refuses %d for values outside 32 bits.
    local format = string.format
    string.format = function(pattern, ...)
        if pattern:find("%d", 1, true) then
            for index = 1, select("#", ...) do
                local number = select(index, ...)
                if type(number) == "number" and (number > 2147483647 or number < -2147483648) then
                    error("integer overflow attempting to store " .. number)
                end
            end
        end
        return format(pattern, ...)
    end

    local ok, text = pcall(Codec.Serialize, { checksum = 2947463093, low = -2947463093, max = 999999999999999 })
    string.format = format

    helpers.assertTrue(ok, "serialized: " .. tostring(text))
    local value = Codec.Deserialize(text)
    helpers.assertEqual(value.checksum, 2947463093, "large checksum")
    helpers.assertEqual(value.low, -2947463093, "large negative")
    helpers.assertEqual(value.max, 999999999999999, "largest exact integer")
end)

helpers.test("Codec leaves out functions and refuses damaged text", function()
    local text = Codec.Serialize({ keep = 1, skip = print, [print] = 2 })
    helpers.assertTrue(sameValue(Codec.Deserialize(text), { keep = 1 }), "only plain values")

    local good = Codec.Serialize({ a = "abc" })
    for _, broken in ipairs({ "", "x", good:sub(1, -2), good .. "T", "s99:abc", "n12", "tTTe" }) do
        local value, reason = Codec.Deserialize(broken)
        helpers.assertEqual(value, nil, "refused: " .. broken)
        helpers.assertTrue(type(reason) == "string", "reason for: " .. broken)
    end
end)

helpers.test("Base64 round trips every byte", function()
    local bytes = {}
    for byte = 0, 255 do
        bytes[#bytes + 1] = string.char(byte)
    end
    local all = table.concat(bytes)
    for length = 0, 4 do
        local text = all:sub(1, #all - length)
        helpers.assertEqual(Codec.DecodeBase64(Codec.EncodeBase64(text)), text, "length " .. #text)
    end
    helpers.assertEqual(Codec.EncodeBase64("Man"), "TWFu")
    helpers.assertEqual(Codec.DecodeBase64("TWE="), "Ma")
    helpers.assertEqual(Codec.DecodeBase64("T!=="), nil, "invalid character")
end)

helpers.test("Packing works with and without C_EncodingUtil", function()
    local packed = Compat.Pack("hello")
    helpers.assertEqual(packed:sub(1, 7), "FFB1:B:", "plain without the API")
    helpers.assertEqual(Compat.Unpack(packed:sub(1, 10) .. "\n " .. packed:sub(11)), "hello", "line breaks ignored")

    _G.C_EncodingUtil = {
        CompressString = function(text)
            return "z" .. text
        end,
        DecompressString = function(text)
            return text:sub(2)
        end,
        EncodeBase64 = Codec.EncodeBase64,
        DecodeBase64 = Codec.DecodeBase64,
    }
    local compressed = Compat.Pack("hello")
    helpers.assertEqual(compressed:sub(1, 7), "FFB1:Z:", "compressed with the API")
    helpers.assertEqual(Compat.Unpack(compressed), "hello")
    _G.C_EncodingUtil = nil

    local _, reason = Compat.Unpack(compressed)
    helpers.assertEqual(reason, "unsupported", "compressed text without the API")
    _, reason = Compat.Unpack("hello")
    helpers.assertEqual(reason, "format")
end)

helpers.test("Export and replace import restore a set in both scopes", function()
    local account, character = setUp()
    account.bestiary.mobs[10] = { name = "Wolf", firstSeen = 100, lastSeen = 200, maps = { [1] = true } }
    account.bestiary.npcs[11] = { name = "Smith", firstSeen = 100 }
    local packed = Backup.Export({ "bestiary", "unknown" })

    wipe(account.bestiary.mobs)
    character.bestiary.npcs[99] = { name = "Gone" }
    local inspected = Backup.Inspect(packed)
    helpers.assertEqual(#inspected.ids, 1, "only known sets")
    helpers.assertEqual(inspected.counts.bestiary, 2, "mobs and npcs counted")

    helpers.assertEqual(Backup.Import(inspected, { "bestiary" }, "replace"), 2)
    helpers.assertEqual(account.bestiary.mobs[10].name, "Wolf", "account restored")
    helpers.assertEqual(character.bestiary.npcs[99], nil, "replace clears the character scope")
    helpers.assertEqual(character.bestiary.mobs[10].maps[1], true, "character gets the records")
    helpers.assertFalse(character.bestiary.mobs[10] == account.bestiary.mobs[10], "scopes get their own copies")
end)

helpers.test("Merge keeps the newer record and adds missing ones", function()
    local account = setUp()
    account.bundle.fishing.a = { firstSeen = 1, lastSeen = 50, catches = 1 }
    account.bundle.fishing.b = { firstSeen = 1, lastSeen = 500, catches = 9 }
    local inspected = Backup.Inspect(Backup.Export({ "fishing" }))

    account.bundle.fishing.a.lastSeen = 10
    account.bundle.fishing.b.lastSeen = 900
    account.bundle.fishing.b.catches = 12
    wipe(inspected.sets.fishing.fishing.b)
    inspected.sets.fishing.fishing.b.lastSeen = 100
    inspected.sets.fishing.fishing.c = { firstSeen = 3 }

    helpers.assertEqual(Backup.Import(inspected, { "fishing" }, "merge"), 2)
    helpers.assertEqual(account.bundle.fishing.a.lastSeen, 50, "older local record replaced")
    helpers.assertEqual(account.bundle.fishing.b.catches, 12, "newer local record kept")
    helpers.assertTrue(account.bundle.fishing.c ~= nil, "missing record added")
end)

helpers.test("Places of imported and older records follow the current rules", function()
    local account, character = setUp()
    local Locations = ns.Services.Locations
    account.bestiary.mobs[1115] = { name = "Wolf", firstSeen = 1, lastSeen = 2, spots = "1426:716:512,1426:708:532" }
    local inspected = Backup.Inspect(Backup.Export({ "bestiary" }))

    wipe(account.bestiary.mobs)
    Backup.Import(inspected, { "bestiary" }, "merge")
    helpers.assertEqual(account.bestiary.mobs[1115].spots, "1426:708:532", "import merges near places")
    helpers.assertEqual(character.bestiary.mobs[1115].spots, "1426:708:532", "in both scopes")

    account.bundle.gathering["1426:Chillbreezetal"] = {
        firstSeen = 1,
        lastSeen = 2,
        sources = { ["mining:1731"] = { kind = "mining", count = 2, spots = "1426:376:539,1426:357:547" } },
    }
    inspected = Backup.Inspect(Backup.Export({ "gathering" }))
    wipe(account.bundle.gathering)
    Backup.Import(inspected, { "gathering" }, "merge")
    helpers.assertEqual(
        account.bundle.gathering["1426:Chillbreezetal"].sources["mining:1731"].spots,
        "1426:357:547",
        "imported gathering sources are merged too"
    )

    account.bundle.gathering["1426:Iceflowsee"] = {
        firstSeen = 1,
        sources = {
            ["mining:1731"] = { kind = "mining", count = 2, spots = "1426:359:412,1426:378:428" },
            ["mining:1732"] = { kind = "mining", count = 1, spots = "1426:100:100" },
        },
    }
    account.items.items[5] = { s = 1, spots = "1:735:520,1:716:534,2:1:1" }
    account.bundle.fishing.b = { firstSeen = 1, spots = "1:100:100" }
    helpers.assertEqual(Locations.NormalizeScope(account), 2, "only changed records count")
    local sources = account.bundle.gathering["1426:Iceflowsee"].sources
    helpers.assertEqual(sources["mining:1731"].spots, "1426:378:428", "gathering sources keep their own places")
    helpers.assertEqual(sources["mining:1732"].spots, "1426:100:100")
    helpers.assertEqual(account.items.items[5].spots, "1:716:534,2:1:1")
    helpers.assertEqual(account.bundle.fishing.b.spots, "1:100:100", "valid places stay")
end)

helpers.test("Crafts are exported, merged and purged like other records", function()
    local account, character = setUp()
    local now = time()
    account.bundle.crafting[7] = { c = 3, q = 6, o = 70, firstSeen = now - DAY, lastSeen = now, by = { Anna = 3 } }
    account.bundle.crafting[8] = { c = 1, q = 1, firstSeen = now - 400 * DAY, lastSeen = now - 100 * DAY, by = {} }
    local inspected = Backup.Inspect(Backup.Export({ "crafting" }))
    helpers.assertEqual(inspected.counts.crafting, 2, "crafts counted")

    wipe(account.bundle.crafting)
    helpers.assertEqual(Backup.Import(inspected, { "crafting" }, "merge"), 2)
    helpers.assertEqual(account.bundle.crafting[7].by.Anna, 3, "crafts per character restored")
    helpers.assertEqual(character.bundle.crafting[7].q, 6, "imports write into both scopes")

    helpers.assertEqual(Backup.Purge("crafting", 30, true), 1, "old craft deleted")
    helpers.assertEqual(account.bundle.crafting[8], nil, "account scope")
    helpers.assertEqual(character.bundle.crafting[8], nil, "character scope")
    helpers.assertTrue(account.bundle.crafting[7] ~= nil, "recent craft kept")
end)

helpers.test("Imported notes get new ids and duplicates are skipped", function()
    local account, character = setUp()
    account.bundle.notes[1] = { title = "a", created = 10, updated = 10 }
    account.bundle.notes[2] = { title = "b", created = 20, updated = 20, tags = { "x" } }
    account.bundle.nextNoteID = 3
    local inspected = Backup.Inspect(Backup.Export({ "notes" }))

    account.bundle.notes[2] = nil
    account.bundle.notes[3] = { title = "c", created = 30 }
    account.bundle.nextNoteID = 4

    helpers.assertEqual(Backup.Import(inspected, { "notes" }, "merge"), 1, "only b is new")
    helpers.assertEqual(account.bundle.notes[4].title, "b", "b gets the next id")
    helpers.assertEqual(account.bundle.notes[4].tags[1], "x")
    helpers.assertEqual(account.bundle.nextNoteID, 5)
    helpers.assertEqual(next(character.bundle.notes), nil, "notes stay in the active mode")

    Backup.Import(inspected, { "notes" }, "replace")
    helpers.assertEqual(account.bundle.notes[1].title, "a")
    helpers.assertEqual(account.bundle.notes[3], nil, "replace removes c")
    helpers.assertEqual(account.bundle.nextNoteID, 3)
end)

helpers.test("Chronicle merge removes duplicates, sorts and keeps the limit", function()
    local account = setUp()
    account.bundle.chronicle = { { t = 10, k = "level", n = "2" }, { t = 30, k = "level", n = "3" } }
    local inspected = Backup.Inspect(Backup.Export({ "chronicle" }))
    inspected.sets.chronicle.chronicle[3] = { t = 20, k = "death", n = "Wolf" }
    inspected.sets.chronicle.chronicle[4] = { t = 40, k = "level", n = "4" }

    helpers.assertEqual(Backup.Import(inspected, { "chronicle" }, "merge"), 2)
    local list = account.bundle.chronicle
    helpers.assertEqual(#list, 3, "limit")
    helpers.assertEqual(list[1].t, 20, "oldest dropped, sorted by time")
    helpers.assertEqual(list[3].t, 40)
end)

helpers.test("Purge deletes old records, keeps undated ones and can spare the other mode", function()
    local account, character = setUp()
    local now = time()
    for _, scope in ipairs({ account, character }) do
        scope.bundle.gathering.old = { firstSeen = now - 400 * DAY, lastSeen = now - 100 * DAY }
        scope.bundle.gathering.active = { firstSeen = now - 400 * DAY, lastSeen = now - DAY }
        scope.bundle.gathering.undated = { count = 1 }
        scope.bundle.chronicle = { { t = now - 100 * DAY }, { t = now } }
    end

    helpers.assertEqual(Backup.Purge("gathering", 30, false, true), 1, "dry run counts")
    helpers.assertTrue(account.bundle.gathering.old ~= nil, "dry run deletes nothing")
    helpers.assertEqual(Backup.Purge("gathering", 30, false), 1)
    helpers.assertEqual(account.bundle.gathering.old, nil, "old record deleted")
    helpers.assertTrue(account.bundle.gathering.undated ~= nil, "undated record kept")
    helpers.assertTrue(character.bundle.gathering.old ~= nil, "other mode untouched")

    helpers.assertEqual(Backup.Purge("chronicle", 30, true), 1)
    helpers.assertEqual(#account.bundle.chronicle, 1)
    helpers.assertEqual(#character.bundle.chronicle, 1, "both modes on request")
    helpers.assertEqual(Backup.Purge("gathering", -1, false), 0, "negative days refused")
end)

helpers.test("Reset clears a set in the chosen scopes", function()
    local account, character = setUp()
    account.bundle.tracked[5] = { added = 1 }
    account.bundle.acquired.mount = 1
    character.bundle.tracked[5] = { added = 1 }
    helpers.assertEqual(Backup.Count("collection"), 2, "tracked and acquired")

    local clearsBefore = clears
    helpers.assertTrue(Backup.Reset("collection", false))
    helpers.assertEqual(Backup.Count("collection"), 0)
    helpers.assertEqual(clears, clearsBefore + 1, "the current state is read again")
    helpers.assertTrue(character.bundle.tracked[5] ~= nil, "other mode kept")
    Backup.Reset("collection", true)
    helpers.assertEqual(character.bundle.tracked[5], nil, "other mode on request")
end)

helpers.test("Reset all clears every set in the chosen scopes and keeps the rest", function()
    local account, character = setUp()
    account.bundle.notes[1] = { title = "a" }
    account.bundle.nextNoteID = 2
    account.bundle.fishing.a = { firstSeen = 1 }
    account.bestiary.mobs[1] = { kills = 2 }
    account.items.items[3] = { s = 1 }
    account.recipes.recipes[7] = { name = "Bread" }
    character.bundle.fishing.b = { firstSeen = 1 }
    ns.characterDB.meta.recipesKnown[7] = true
    ns.characterDB.meta.errands = { { i = 3, n = 1 } }
    ns.db = { options = { showKillTooltip = true } }

    local clearsBefore = clears
    helpers.assertTrue(Backup.ResetAll(false))
    helpers.assertEqual(next(account.bundle.notes), nil, "notes")
    helpers.assertEqual(account.bundle.nextNoteID, 1, "note ids start over")
    helpers.assertEqual(next(account.bundle.fishing), nil, "fishing")
    helpers.assertEqual(next(account.bestiary.mobs), nil, "bestiary")
    helpers.assertEqual(next(account.items.items), nil, "items")
    helpers.assertEqual(next(account.recipes.recipes), nil, "recipes")
    helpers.assertEqual(clears, clearsBefore + 1, "the current state is read again")
    helpers.assertTrue(character.bundle.fishing.b ~= nil, "other mode kept")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[7], true, "learned state belongs to the character")
    helpers.assertEqual(#ns.characterDB.meta.errands, 1, "errands kept")
    helpers.assertEqual(ns.db.options.showKillTooltip, true, "options kept")

    helpers.assertTrue(Backup.ResetAll(true))
    helpers.assertEqual(next(character.bundle.fishing), nil, "other mode on request")
    helpers.assertEqual(next(ns.characterDB.meta.recipesKnown), nil, "character reset clears known recipes")
    helpers.assertEqual(#ns.characterDB.meta.errands, 1, "errands kept in the character scope too")
end)

helpers.test("Recipes merge with the character's known recipes", function()
    local account, character = setUp()
    Backup.SetMode("character")
    character.recipes.recipes[7] = { name = "Bread", s = 5 }
    ns.characterDB.meta.recipesKnown[7] = true
    ns.characterDB.meta.recipesLearned[7] = 6
    local inspected = Backup.Inspect(Backup.Export({ "recipes" }))
    helpers.assertEqual(inspected.counts.recipes, 1, "known recipes are not counted twice")

    Backup.Reset("recipes")
    helpers.assertEqual(next(character.recipes.recipes), nil, "reset clears the character's recipes")
    helpers.assertEqual(next(ns.characterDB.meta.recipesKnown), nil, "reset clears known recipes")
    helpers.assertEqual(Backup.Import(inspected, { "recipes" }, "merge"), 1)
    helpers.assertEqual(character.recipes.recipes[7].name, "Bread")
    helpers.assertEqual(account.recipes.recipes[7].name, "Bread", "imports write into both scopes")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[7], true)
    helpers.assertEqual(ns.characterDB.meta.recipesLearned[7], 6)
    helpers.assertTrue(changes > 0, "changes are announced")
end)

helpers.test("Recipes of the account mode leave the character's learned state alone", function()
    local account = setUp()
    account.recipes.recipes[7] = { name = "Bread", s = 5 }
    ns.characterDB.meta.recipesKnown[7] = true

    Backup.Reset("recipes", false)
    helpers.assertEqual(next(account.recipes.recipes), nil, "account recipes cleared")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[7], true, "learned state belongs to the character")
end)

helpers.test("Inspect explains unreadable text", function()
    setUp()
    local _, reason = Backup.Inspect("nonsense")
    helpers.assertEqual(reason, "format")
    _, reason = Backup.Inspect("FFB1:B:" .. Codec.EncodeBase64("garbage"))
    helpers.assertEqual(reason, "damaged")
    _, reason = Backup.Inspect("FFB1:B:" .. Codec.EncodeBase64(Codec.Serialize({ v = 99, sets = {} })))
    helpers.assertEqual(reason, "version")
end)

helpers.test("The chosen mode decides which scope is used", function()
    local account, character = setUp()
    account.bundle.fishing.a = { firstSeen = 1 }
    character.bundle.fishing.b = { firstSeen = 1 }
    character.bundle.fishing.c = { firstSeen = 1 }

    helpers.assertEqual(Backup.Mode(), "account", "follows the data mode")
    helpers.assertEqual(Backup.Count("fishing"), 1)
    Backup.SetMode("character")
    helpers.assertEqual(Backup.Count("fishing"), 2, "character scope")
    Backup.Reset("fishing", false)
    helpers.assertEqual(next(character.bundle.fishing), nil, "reset in the chosen mode")
    helpers.assertTrue(account.bundle.fishing.a ~= nil, "account untouched")
    Backup.SetMode("other")
    helpers.assertEqual(Backup.Mode(), "account", "unknown modes follow the data mode")
end)
