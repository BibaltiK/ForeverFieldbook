local helpers = ...

local mock = assert(loadfile(helpers.root .. "/tests/mocks/wow.lua"))()
mock.Install()

local ns = helpers.newNamespace()
helpers.loadFile("Core/Util.lua", ns)
helpers.loadFile("Services/SpokenStories.lua", ns)

local SpokenStories = ns.Services.SpokenStories

-- A Spoken that tells the stories of `stories` ({ ["quest:1"] = true }). Like
-- Spoken, a story starts at once when nothing speaks and is otherwise put right
-- behind the line that speaks.
local function fakeSpoken(stories)
    local fake = { queue = {}, stopped = {} }
    function fake.IsCompatible(_, version)
        return version <= 1
    end
    function fake.HasStory(_, kind, id)
        return stories[kind .. ":" .. id] == true
    end
    function fake.GetNowPlaying()
        return fake.now
    end
    function fake.PlayStory(_, kind, id)
        local key = kind .. ":" .. id
        if fake.now then
            table.insert(fake.queue, 1, key)
        else
            fake.now = key
        end
        return true
    end
    function fake.IsPlayingStory(_, kind, id)
        return fake.now == kind .. ":" .. id
    end
    function fake.StopStory(_, kind, id)
        fake.stopped[#fake.stopped + 1] = kind .. ":" .. id
        return true
    end
    return fake
end

helpers.test("Without Spoken no story is offered", function()
    _G.Spoken = nil
    helpers.assertFalse(SpokenStories.Available())
    helpers.assertFalse(SpokenStories.Can("quest", 1))
    helpers.assertEqual(SpokenStories.Play("quest", { 1 }), 0)

    _G.Spoken = fakeSpoken({ ["quest:1"] = true })
    _G.Spoken.IsCompatible = function()
        return false
    end
    helpers.assertFalse(SpokenStories.Can("quest", 1), "an incompatible Spoken")
    _G.Spoken = nil
end)

helpers.test("Stories play in their order, also behind a line that speaks", function()
    local fake = fakeSpoken({ ["quest:1"] = true, ["quest:2"] = true, ["quest:3"] = true })
    _G.Spoken = fake
    helpers.assertTrue(SpokenStories.Can("quest", 1))
    helpers.assertFalse(SpokenStories.Can("quest", 4), "no voice for it")

    helpers.assertEqual(SpokenStories.Play("quest", { 1, 4, 2, 3 }), 3, "only stories Spoken can tell")
    helpers.assertEqual(fake.now, "quest:1")
    helpers.assertEqual(table.concat(fake.queue, ","), "quest:2,quest:3")
    helpers.assertTrue(SpokenStories.IsPlaying("quest", 1))

    fake.now, fake.queue = "places:9", {}
    SpokenStories.Play("quest", { 1, 2, 3 })
    helpers.assertEqual(fake.now, "places:9", "the line that speaks goes on")
    helpers.assertEqual(table.concat(fake.queue, ","), "quest:1,quest:2,quest:3")

    helpers.assertTrue(SpokenStories.Stop("quest", 2))
    helpers.assertEqual(fake.stopped[1], "quest:2")
    _G.Spoken = nil
end)

helpers.test("Errors in Spoken stay inside the bridge", function()
    local fake = fakeSpoken({})
    fake.HasStory = function()
        error("broken")
    end
    _G.Spoken = fake
    helpers.assertFalse(SpokenStories.Can("boss", 5))
    helpers.assertEqual(SpokenStories.Play("boss", { 5 }), 0)
    helpers.assertFalse(SpokenStories.Can("boss", "5"), "ids are numbers")
    _G.Spoken = nil
end)
