local helpers = ...

local mock = assert(loadfile(helpers.root .. "/tests/mocks/wow.lua"))()
mock.Install()

-- Names and objectives of the QuestieDB mock.
local QUESTIE_TEXTS = {
    name = { [101] = "Die Verteidigung" },
    objectivesText = { [101] = { "Tötet 10 Kobolde.", "", "Kehrt zurück." }, [102] = {} },
}

-- A namespace with the shipped data `data` and, when given, a QuestieDB whose
-- quests name the quests before them in `previous` ({ [questID] = { ... } }).
local function load(data, previous)
    local ns = helpers.newNamespace()
    ns.Debug = function() end
    ns.StoryData = data
    ns.Services.Quests = {
        Title = function(questID)
            return "Quest " .. questID
        end,
    }
    _G.GetLibQuestieDB = previous
            and function(contract, addonName)
                helpers.assertEqual(contract, 6, "the contract this addon was written for")
                helpers.assertEqual(addonName, "ForeverFieldbook")
                return {
                    Quest = {
                        Get = function(questID, key)
                            if questID == 666 then
                                error("broken entry")
                            end
                            if QUESTIE_TEXTS[key] then
                                return QUESTIE_TEXTS[key][questID]
                            end
                            return key == "preQuestSingle" and previous[questID] or nil
                        end,
                    },
                }
            end
        or nil
    helpers.loadFile("Services/StoryData.lua", ns)
    return ns.Services.StoryData
end

local DATA = {
    storylines = {
        [1] = { n = "A Threat Within", c = { 10, 11, 12 }, s = { 13 } },
        [2] = { n = "Other", c = { 11, 20 }, s = { 12 } },
        [3] = { n = "", c = { 30 } },
    },
    questLines = { [5] = { 40, 41 } },
}

helpers.test("Shipped storylines and quest lines are found by quest", function()
    local StoryData = load(DATA)
    local storylineID, position = StoryData.Storyline(11)
    helpers.assertEqual(storylineID, 1, "the first storyline with it on its main path")
    helpers.assertEqual(position, 2)
    helpers.assertEqual(StoryData.Storyline(12), 1, "the main path wins over a side quest")
    helpers.assertEqual(select(2, StoryData.Storyline(13)), 0, "a side quest")
    helpers.assertEqual(StoryData.Storyline(99), nil)

    local lineID, quests, order = StoryData.QuestLine(41)
    helpers.assertEqual(lineID, 5)
    helpers.assertEqual(table.concat(quests, ","), "40,41")
    helpers.assertEqual(order, 2)
    helpers.assertEqual(StoryData.QuestLine(99), nil)
end)

helpers.test("A storyline is named after its first recorded quest", function()
    local StoryData = load(DATA)
    helpers.assertEqual(StoryData.StorylineName(1, { [12] = {}, [13] = {} }), "Quest 12", "never a quest ahead")
    helpers.assertEqual(StoryData.StorylineName(1, { [13] = {} }), "Quest 13", "a side quest when no other")
    helpers.assertEqual(StoryData.StorylineName(1, {}), "A Threat Within", "else the shipped name")
    helpers.assertEqual(StoryData.StorylineName(3, {}), nil, "no name at all")
    helpers.assertEqual(StoryData.StorylineName(99, {}), nil)
end)

helpers.test("Without shipped data nothing is found", function()
    local StoryData = load(nil)
    helpers.assertEqual(StoryData.Storyline(10), nil)
    helpers.assertEqual(StoryData.QuestLine(40), nil)
end)

helpers.test("QuestieDB names the recorded quest before a quest", function()
    local StoryData = load(DATA, { [101] = { 99, 100 } })
    helpers.assertEqual(StoryData.Previous(101, { [100] = {} }), 100, "the one that was recorded")
    helpers.assertEqual(StoryData.Previous(101, {}), nil, "none recorded")
    helpers.assertEqual(StoryData.Previous(102, { [100] = {} }), nil, "no quest before")
    helpers.assertEqual(StoryData.Previous(666, { [100] = {} }), nil, "an error stays inside")

    StoryData = load(DATA)
    helpers.assertEqual(StoryData.Previous(101, { [100] = {} }), nil, "without QuestieDB")
    _G.GetLibQuestieDB = nil
end)

helpers.test("QuestieDB gives the name and objective of a quest", function()
    local StoryData = load(DATA, {})
    helpers.assertEqual(StoryData.QuestName(101), "Die Verteidigung")
    helpers.assertEqual(StoryData.QuestName(102), nil, "no name")
    helpers.assertEqual(
        StoryData.Objective(101),
        "Tötet 10 Kobolde.\nKehrt zurück.",
        "lines joined, empty ones left out"
    )
    helpers.assertEqual(StoryData.Objective(102), nil, "no objective")
    helpers.assertEqual(StoryData.Objective(666), nil, "an error stays inside")

    StoryData = load(DATA)
    helpers.assertEqual(StoryData.QuestName(101), nil, "without QuestieDB")
    helpers.assertEqual(StoryData.Objective(101), nil, "without QuestieDB")
    _G.GetLibQuestieDB = nil
end)
