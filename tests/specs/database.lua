local helpers = ...

local ns = helpers.newNamespace()
-- Database only registers its ADDON_LOADED handler; the reset helpers below are
-- pure functions, so the dispatcher is not needed for this spec.
ns.On = function() end
helpers.loadFile("Core/Database.lua", ns)

helpers.test("Account reset restores defaults in place", function()
    ns.db = {
        version = 1,
        options = { showIDs = true, trackNameplates = true },
        window = { width = 10 },
        lastTab = "bestiary",
        filters = { collection = "pets", bestiary = "npc" },
    }

    local reference = ns.db
    helpers.assertTrue(ns.ResetAccountData())

    helpers.assertEqual(ns.db, reference, "same table reference")
    helpers.assertEqual(ns.db.options.showIDs, false)
    helpers.assertEqual(ns.db.options.trackNameplates, false)
    helpers.assertEqual(ns.db.window.width, 940)
    helpers.assertEqual(ns.db.lastTab, "notes")
    helpers.assertEqual(ns.db.filters.collection, "all")
    helpers.assertEqual(ns.db.filters.bestiary, "mob")
end)

helpers.test("Character reset clears notes and tracked items", function()
    ns.charDB = {
        version = 1,
        notes = { [1] = { title = "a" } },
        tracked = { [456] = { added = 1 } },
        nextNoteID = 9,
    }

    local reference = ns.charDB
    helpers.assertTrue(ns.ResetCharacterData())

    helpers.assertEqual(ns.charDB, reference, "same table reference")
    helpers.assertEqual(ns.charDB.nextNoteID, 1)
    helpers.assertEqual(next(ns.charDB.notes), nil)
    helpers.assertEqual(next(ns.charDB.tracked), nil)
end)

helpers.test("Bestiary and items resets clear their stores", function()
    ns.bestiaryDB = { version = 1, mobs = { [1] = { kills = 2 } }, npcs = { [2] = { sightings = 1 } } }
    ns.itemsDB = { version = 1, items = { [3] = { f = 4 } } }

    helpers.assertTrue(ns.ResetBestiaryData())
    helpers.assertTrue(ns.ResetItemsData())

    helpers.assertEqual(next(ns.bestiaryDB.mobs), nil, "mobs")
    helpers.assertEqual(next(ns.bestiaryDB.npcs), nil, "npcs")
    helpers.assertEqual(next(ns.itemsDB.items), nil, "items")
end)

helpers.test("Legacy bestiary entries migrate to npcs and leave the character database", function()
    local character = {
        notes = {},
        nextNoteID = 1,
        tracked = {},
        bestiary = {
            [123] = { name = "Waldwolf", count = 4, firstSeen = 10, lastSeen = 20, maps = { [1] = true } },
        },
    }
    local bestiary = { version = 2, mobs = {}, npcs = {} }

    ns.MigrateLegacyBestiary(character, bestiary)

    local migrated = bestiary.npcs[123]
    helpers.assertEqual(migrated.name, "Waldwolf", "name")
    helpers.assertEqual(migrated.sightings, 4, "sightings")
    helpers.assertEqual(migrated.firstSeen, 10, "first seen")
    helpers.assertEqual(next(bestiary.mobs), nil, "no mobs from legacy data")
    helpers.assertEqual(character.bestiary, nil, "legacy table removed")

    ns.MigrateLegacyBestiary(character, bestiary)
    helpers.assertEqual(bestiary.npcs[123].sightings, 4, "second run keeps data")
end)
