local helpers = ...

local ns = helpers.newNamespace()
-- Database only registers its ADDON_LOADED handler; the migration helpers below
-- are pure functions, so the dispatcher is not needed for this spec.
ns.On = function() end
helpers.loadFile("Core/Database.lua", ns)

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

helpers.test("Older records get the character that made them", function()
    local function scope(firstSeen, reads)
        return {
            bundle = {
                books = { a = { reads = reads, lastRead = 20 } },
                fishing = { b = { firstSeen = firstSeen, lastSeen = 30 } },
                gathering = {},
            },
            items = { items = { [1] = { s = firstSeen } } },
        }
    end
    local own, shared = scope(10, 1), scope(5, 2)

    ns.FillAuthors(own, shared, "Anna")

    helpers.assertEqual(own.bundle.books.a.firstRead, 20, "read once")
    helpers.assertEqual(own.bundle.books.a.firstReadBy, "Anna")
    helpers.assertEqual(shared.bundle.books.a.firstRead, nil, "first of several reads is unknown")
    helpers.assertEqual(shared.bundle.books.a.firstReadBy, nil, "another character read it too")
    helpers.assertEqual(shared.bundle.books.a.lastReadBy, "Anna", "same date, same character")
    helpers.assertEqual(own.bundle.fishing.b.firstSeenBy, "Anna")
    helpers.assertEqual(shared.bundle.fishing.b.firstSeenBy, nil, "another character was first")
    helpers.assertEqual(shared.bundle.fishing.b.lastSeenBy, "Anna")
    helpers.assertEqual(own.items.items[1].sb, "Anna")
    helpers.assertEqual(shared.items.items[1].sb, nil)

    own, shared = scope(10, 2), scope(10, 2)
    ns.FillAuthors(own, shared, "Anna")
    helpers.assertEqual(shared.bundle.books.a.firstRead, nil, "date stays unknown")
    helpers.assertEqual(shared.bundle.books.a.firstReadBy, "Anna", "every read is by this character")
end)

helpers.test("Character recipes only another character's quest named are dropped", function()
    local character = {
        meta = { recipesKnown = { [1] = true, [2] = false } },
        quests = { [10] = { o = { { text = "Kupferaxt" } } } },
    }
    local items = { items = { [500] = { n = "Pläne: Kupferner Kettengürtel" } } }
    local recipes = {
        recipes = {
            [1] = { n = "Gelernt" },
            [2] = { n = "Verlernt" },
            [3] = { n = "Lehrer", t = true },
            [4] = { n = "Kupferner Kettengürtel" },
            [5] = { n = "Axt", o = 900 },
            [6] = { n = "Schwerer Kupferschlägel", o = 901 },
            [-7] = { n = "Rezeptgegenstand", i = 7 },
        },
    }
    local names = { [900] = "Kupferaxt", [901] = "Schwerer Kupferschlägel" }

    ns.DropForeignQuestRecipes(character, items, recipes, function(itemID)
        return names[itemID]
    end)

    helpers.assertTrue(recipes.recipes[1], "learned")
    helpers.assertTrue(recipes.recipes[2], "unlearned")
    helpers.assertTrue(recipes.recipes[3], "trainer")
    helpers.assertTrue(recipes.recipes[4], "recipe item")
    helpers.assertTrue(recipes.recipes[5], "own quest names the result")
    helpers.assertEqual(recipes.recipes[6], nil, "named only by a foreign quest")
    helpers.assertTrue(recipes.recipes[-7], "entry of a recipe item")
end)
