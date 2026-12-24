local helpers = ...

local mock = assert(loadfile(helpers.root .. "/tests/mocks/wow.lua"))()
mock.Install()

local ns = helpers.newNamespace()
helpers.loadFile("Locales/enUS.lua", ns)
helpers.loadFile("Locales/deDE.lua", ns)
helpers.loadFile("Core/Localization.lua", ns)
helpers.loadFile("Core/Util.lua", ns)
helpers.loadFile("Core/Compat.lua", ns)
helpers.loadFile("Core/Events.lua", ns)
helpers.loadFile("Core/Announce.lua", ns)
helpers.loadFile("Core/Database.lua", ns)
helpers.loadFile("Services/Search.lua", ns)
helpers.loadFile("Services/LootCodec.lua", ns)
helpers.loadFile("Services/Locations.lua", ns)
helpers.loadFile("Services/Items.lua", ns)
helpers.loadFile("Services/Quests.lua", ns)
helpers.loadFile("Services/QuestTexts.lua", ns)
helpers.loadFile("Services/QuestTextFallback.lua", ns)
helpers.loadFile("Services/StoryData.lua", ns)
helpers.loadFile("Services/QuestLines.lua", ns)

local QuestTexts = ns.Services.QuestTexts
local QuestLines = ns.Services.QuestLines
local Quests = ns.Services.Quests

ns.db = { options = { debug = false, recording = { paused = false, quests = true } } }
ns.sharedDB = { questTexts = {}, questLines = {} }
ns.characterDB = { quests = {}, meta = { questsUntitled = {} } }
local account = { quests = {} }
ns.itemsDB = { items = {} }
ns.recordScopes = { { bundle = account }, { character = true, bundle = ns.characterDB } }
ns.charDB = ns.characterDB
-- The quest giver of the mock is a creature; the bestiary is not under test here.
ns.Services.Bestiary.Record = function() end
ns.Services.Locations.MarkCreature = function() end

local function reset()
    wipe(ns.sharedDB.questTexts)
    wipe(ns.sharedDB.questLines)
    wipe(ns.characterDB.quests)
    wipe(ns.characterDB.meta.questsUntitled)
    wipe(account.quests)
    wipe(mock.questLineInfo)
    wipe(mock.questLineQuests)
    wipe(mock.questTitles)
    wipe(mock.questRequests)
    wipe(mock.completedQuests)
    wipe(mock.accountQuests)
    ns.db.options.recording.quests = true
    ns.db.options.recording.paused = false
    ns.charDB = ns.characterDB
    mock.quest = { questID = 0, choices = {}, rewards = {} }
    mock.RunTimers()
end

-- Opens the quest windows of `questID` one after another.
local function offer(questID, fields)
    mock.quest = { questID = questID, title = "Quest " .. questID, choices = {}, rewards = {} }
    for key, value in pairs(fields or {}) do
        mock.quest[key] = value
    end
    mock.Fire("QUEST_DETAIL", 0)
end

helpers.test("Quest windows store their texts for the account", function()
    reset()
    offer(100, { text = "Anna, die Defias plündern Westfall.", objective = "Tötet 10 Defias." })
    mock.Fire("QUEST_PROGRESS")
    mock.quest.progress = "Habt Ihr es geschafft, Anna?"
    mock.Fire("QUEST_PROGRESS")
    mock.quest.reward = "Gut gemacht."
    mock.Fire("QUEST_COMPLETE")

    local entry = ns.sharedDB.questTexts[100]
    helpers.assertEqual(entry.d, "$N, die Defias plündern Westfall.", "the name becomes $N")
    helpers.assertEqual(entry.o, "Tötet 10 Defias.")
    helpers.assertEqual(entry.p, "Habt Ihr es geschafft, $N?")
    helpers.assertEqual(entry.r, "Gut gemacht.")
    helpers.assertEqual(entry.l, "deDE")
    helpers.assertTrue(entry.s ~= nil and entry.t ~= nil, "dates")
    helpers.assertEqual(QuestTexts.Part(100, "d"), "Anna, die Defias plündern Westfall.", "the reader's name")
    helpers.assertTrue(QuestTexts.IsComplete(entry))
end)

helpers.test("Only the whole name is replaced", function()
    reset()
    offer(101, { text = "Annabelle grüßt Anna. Anna!" })
    helpers.assertEqual(ns.sharedDB.questTexts[101].d, "Annabelle grüßt $N. $N!")
end)

helpers.test("Empty and secret texts never remove a stored text", function()
    reset()
    offer(102, { text = "Erster Text." })
    offer(102, { text = "" })
    helpers.assertEqual(ns.sharedDB.questTexts[102].d, "Erster Text.", "empty")

    local secret = {}
    local originalSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == secret
    end
    _G.GetQuestText = function()
        return secret
    end
    offer(102)
    _G.issecretvalue = originalSecret
    _G.GetQuestText = function()
        return mock.quest.text or ""
    end
    helpers.assertEqual(ns.sharedDB.questTexts[102].d, "Erster Text.", "secret")
end)

helpers.test("Nothing is stored while quests are not recorded", function()
    reset()
    ns.db.options.recording.quests = false
    offer(103, { text = "Aus." })
    helpers.assertEqual(ns.sharedDB.questTexts[103], nil, "category off")

    ns.db.options.recording.quests = true
    ns.db.options.recording.paused = true
    offer(103, { text = "Pause." })
    helpers.assertEqual(ns.sharedDB.questTexts[103], nil, "paused")
end)

helpers.test("A text of another language replaces the entry", function()
    reset()
    offer(104, { text = "Deutsch.", objective = "Ziel." })
    local getLocale = _G.GetLocale
    _G.GetLocale = function()
        return "enUS"
    end
    offer(104, { text = "English." })
    _G.GetLocale = getLocale

    local entry = ns.sharedDB.questTexts[104]
    helpers.assertEqual(entry.d, "English.")
    helpers.assertEqual(entry.o, nil, "no German part stays")
    helpers.assertEqual(entry.l, "enUS")
end)

helpers.test("Quests in the log give their texts once", function()
    reset()
    mock.questLog = { { questID = 105, description = "Aus dem Log.", summary = "Log-Ziel." } }
    helpers.assertTrue(QuestTexts.FromLog(105, 1))
    helpers.assertEqual(ns.sharedDB.questTexts[105].d, "Aus dem Log.")
    helpers.assertEqual(ns.sharedDB.questTexts[105].o, "Log-Ziel.")

    mock.questLog[1].description = "Anders."
    helpers.assertFalse(QuestTexts.FromLog(105, 1), "a stored description is kept")
    mock.questLog = {}
end)

helpers.test("Texts of quests the active mode does not know stay hidden", function()
    reset()
    offer(106, { text = "Nur für diesen Charakter." })
    ns.charDB = { quests = {} }
    helpers.assertEqual(QuestTexts.Get(106), nil)
    ns.charDB = ns.characterDB
    helpers.assertTrue(QuestTexts.Get(106) ~= nil)
end)

helpers.test("A recorded quest without a stored objective shows the one of QuestieDB", function()
    reset()
    local StoryData = ns.Services.StoryData
    local objective = StoryData.Objective
    StoryData.Objective = function()
        return "Bringt $N 10 Knochen."
    end

    offer(107, { text = "Ohne Ziel." })
    local text, source = QuestTexts.Part(107, "o")
    helpers.assertEqual(text, "Bringt Anna 10 Knochen.", "read like a stored text")
    helpers.assertEqual(source, "questie")
    helpers.assertEqual(ns.sharedDB.questTexts[107].o, nil, "never stored")
    helpers.assertEqual(QuestTexts.Part(107, "r"), nil, "only the objective")
    helpers.assertEqual(QuestTexts.Part(108, "o"), nil, "not for a quest never recorded")

    offer(109, { text = "Mit Ziel.", objective = "Eigenes Ziel." })
    helpers.assertEqual(select(2, QuestTexts.Part(109, "o")), nil, "a stored objective wins")
    helpers.assertEqual(QuestTexts.Part(109, "o"), "Eigenes Ziel.")
    StoryData.Objective = objective
end)

-- A fresh fallback service whose data addons hand over `data` by locale.
local function fallback(data)
    helpers.loadFile("Services/QuestTextFallback.lua", ns)
    wipe(mock.addOnFiles)
    wipe(mock.loadedAddOns)
    for locale, texts in pairs(data) do
        mock.addOnFiles["ForeverFieldbook_QuestTexts_" .. locale] = function()
            EventRegistry:TriggerEvent("ForeverFieldbook.QuestTextFallback", locale, texts)
        end
    end
    return ns.Services.QuestTextFallback
end

helpers.test("Stored quest texts load once, never in combat, in the client's language", function()
    reset()
    local Fallback = fallback({ deDE = { [110] = { d = "Hinterlegt." } }, enUS = { [110] = { d = "Stored." } } })
    mock.inCombat = true
    helpers.assertEqual(Fallback.Ensure(), false, "not in combat")
    helpers.assertEqual(mock.loadedAddOns.ForeverFieldbook_QuestTexts_deDE, nil, "nothing loaded in combat")
    mock.inCombat = false

    helpers.assertEqual(Fallback.Text(110, "d"), nil, "Text never loads")
    helpers.assertTrue(Fallback.Ensure(), "loaded after combat")
    helpers.assertEqual(Fallback.Text(110, "d"), "Hinterlegt.", "German client")
    helpers.assertEqual(mock.loadedAddOns.ForeverFieldbook_QuestTexts_enUS, nil, "only one language")
    helpers.assertEqual(mock.eventCallbacks["ForeverFieldbook.QuestTextFallback"][Fallback], nil, "callback removed")

    mock.addOnFiles.ForeverFieldbook_QuestTexts_deDE = function()
        error("loaded twice")
    end
    helpers.assertTrue(Fallback.Ensure(), "once per session")

    helpers.setLocale("frFR")
    helpers.assertEqual(
        fallback({ enUS = { [110] = { d = "Stored." } } }).AddOnName(),
        "ForeverFieldbook_QuestTexts_enUS"
    )
    helpers.setLocale("deDE")

    Fallback = fallback({})
    helpers.assertEqual(Fallback.Ensure(), false, "a missing addon")
    helpers.assertEqual(Fallback.IsLoaded(), false)
end)

helpers.test("A stored quest text fills what the quest window has not given", function()
    reset()
    local StoryData = ns.Services.StoryData
    local objective = StoryData.Objective
    StoryData.Objective = function()
        return "Ziel aus QuestieDB."
    end
    local Fallback = fallback({
        deDE = {
            [111] = { d = "Hinterlegt, $N.", o = "Hinterlegtes Ziel.", r = "Danke, $gHeld:Heldin;." },
            [112] = { d = "Nie erfasst." },
        },
    })
    Fallback.Ensure()

    offer(111, { objective = "Ziel aus dem Fenster." })
    local text, source = QuestTexts.Part(111, "d")
    helpers.assertEqual(text, "Hinterlegt, Anna.", "a part not given yet")
    helpers.assertEqual(source, "fallback")
    helpers.assertEqual(select(2, QuestTexts.Part(111, "o")), nil, "the window's text wins")
    helpers.assertEqual(QuestTexts.Part(111, "r"), nil, "no stored completion before the turn-in")
    mock.completedQuests[111] = true
    mock.Fire("QUEST_REMOVED", 111)
    helpers.assertEqual(QuestTexts.Part(111, "r"), "Danke, Held.", "$G by the reader's sex")
    helpers.assertEqual(QuestTexts.Part(111, "p"), nil, "nothing for a missing part")
    helpers.assertEqual(ns.sharedDB.questTexts[111].d, nil, "never stored")
    helpers.assertEqual(QuestTexts.Part(112, "d"), nil, "not for a quest never recorded")

    ns.sharedDB.questTexts[111].l = "enUS"
    helpers.assertEqual(QuestTexts.Part(111, "o"), "Hinterlegtes Ziel.", "the client's language before another")
    ns.sharedDB.questTexts[111].d = "Window text."
    helpers.assertEqual(select(2, QuestTexts.Part(111, "d")), "fallback")

    offer(113, { text = "Ohne Hinterlegung." })
    helpers.assertEqual(select(2, QuestTexts.Part(113, "o")), "questie", "QuestieDB last")
    StoryData.Objective = objective
end)

helpers.test("Stored texts name the reader's class and race", function()
    mock.players.player = { class = "MAGE", race = "Gnom", sex = 3 }
    helpers.assertEqual(
        QuestTexts.Display("Seid gegrüßt, $C. Ein $R! $Gder:die; $N."),
        "Seid gegrüßt, Magier. Ein Gnom! die Anna."
    )
    mock.players.player = nil
    helpers.assertEqual(QuestTexts.Display("Hallo $C."), "Hallo $C.", "kept when the client gives none")
end)

helpers.test("Quest lines name their quests and their order", function()
    reset()
    mock.questLineInfo[201] = { questLineID = 7, questLineName = "Die Defias", isCampaign = false }
    mock.questLineQuests[7] = { 200, 201, 202, 203 }
    offer(200)
    offer(201)
    mock.Fire("QUEST_ACCEPTED", 201)
    offer(203)

    local line = ns.sharedDB.questLines[7]
    helpers.assertEqual(line.n, "Die Defias")
    helpers.assertEqual(#line.q, 4, "the whole order")
    helpers.assertEqual(ns.characterDB.quests[201].ql, 7, "character")
    helpers.assertEqual(account.quests[201].ql, 7, "account")
    helpers.assertEqual(QuestLines.Name(7), "Die Defias")

    local before, after = QuestLines.Neighbours(201)
    helpers.assertEqual(before, 200, "before")
    helpers.assertEqual(after, 203, "after skips the quest that was never recorded")
end)

helpers.test("A quest accepted from the one who took the last quest follows it", function()
    reset()
    offer(300)
    ns.characterDB.quests[300].e = 50
    mock.Fire("QUEST_TURNED_IN", 300)
    offer(301)
    ns.characterDB.quests[301].g = 50
    mock.Fire("QUEST_ACCEPTED", 301)
    helpers.assertEqual(ns.characterDB.quests[301].pv, 300, "character")
    helpers.assertEqual(account.quests[301].pv, 300, "account")
    local before, after = QuestLines.Neighbours(300)
    helpers.assertEqual(before, nil)
    helpers.assertEqual(after, 301)

    -- Another giver, or too long after the turn-in, is no chain.
    offer(302)
    ns.characterDB.quests[302].g = 51
    mock.Fire("QUEST_ACCEPTED", 302)
    helpers.assertEqual(ns.characterDB.quests[302].pv, nil, "another giver")

    mock.Fire("QUEST_TURNED_IN", 300)
    local realTime = _G.time
    _G.time = function()
        return realTime() + QuestLines.CHAIN_WINDOW + 1
    end
    offer(303)
    ns.characterDB.quests[303].g = 50
    mock.Fire("QUEST_ACCEPTED", 303)
    _G.time = realTime
    helpers.assertEqual(ns.characterDB.quests[303].pv, nil, "too late")
end)

helpers.test("A quest started by an item of another quest follows it", function()
    reset()
    offer(400)
    ns.characterDB.quests[400].items = "5000:1"
    offer(401)
    ns.characterDB.quests[401].i = 5000
    mock.Fire("QUEST_ACCEPTED", 401)
    helpers.assertEqual(ns.characterDB.quests[401].pv, 400, "reward starts it")

    offer(402)
    ns.characterDB.quests[402].p = "6000:1"
    offer(403)
    ns.characterDB.quests[403].i = 6000
    mock.Fire("QUEST_ACCEPTED", 403)
    helpers.assertEqual(ns.characterDB.quests[403].pv, 402, "handed over on accepting")
end)

helpers.test("Completed quests are added without dates", function()
    reset()
    ns.characterDB.quests[499] = { turnins = 1, n = "Schon da", s = 1 }
    mock.completedQuests[499] = true
    mock.completedQuests[500] = true
    mock.completedQuests[501] = true
    mock.completedQuests[502] = true
    mock.questTitles[500] = "Alte Quest"
    mock.questLineInfo[500] = { questLineID = 9, questLineName = "Alte Reihe" }
    mock.questLineQuests[9] = { 500 }

    QuestLines.ImportCompleted()
    mock.RunTimers()
    local quest = ns.characterDB.quests[500]
    helpers.assertEqual(quest.n, "Alte Quest")
    helpers.assertTrue(quest.h, "marked as added afterwards")
    helpers.assertEqual(quest.s, nil, "no date")
    helpers.assertEqual(quest.ql, 9, "its line")
    helpers.assertEqual(account.quests[500].n, "Alte Quest", "account")
    helpers.assertEqual(ns.characterDB.quests[499].n, "Schon da", "a recorded quest stays")
    helpers.assertEqual(#mock.questRequests, 2, "titles not loaded yet are asked for")

    -- The title of 502 arrives; 501 has none and is a hidden marker.
    mock.questTitles[502] = "Späte Quest"
    mock.Fire("QUEST_DATA_LOAD_RESULT", 502, true)
    mock.Fire("QUEST_DATA_LOAD_RESULT", 501, true)
    mock.RunTimers()
    helpers.assertEqual(ns.characterDB.quests[502].n, "Späte Quest")
    helpers.assertEqual(ns.characterDB.quests[501], nil)
    helpers.assertTrue(ns.characterDB.meta.questsUntitled[501], "remembered")

    wipe(mock.questRequests)
    QuestLines.ImportCompleted()
    mock.RunTimers()
    helpers.assertEqual(#mock.questRequests, 0, "nothing is asked again")
end)

helpers.test("Account quests are not added and earlier imports are dropped", function()
    reset()
    mock.completedQuests[700] = true
    mock.accountQuests[700] = true
    mock.questTitles[700] = "Kriegsmeute"
    mock.completedQuests[701] = true
    mock.questTitles[701] = "Eigene Quest"
    -- Added by an earlier version; 703 was accepted later and is kept.
    mock.accountQuests[702] = true
    mock.accountQuests[703] = true
    ns.characterDB.quests[702] = { turnins = 0, n = "Alt", h = true }
    account.quests[702] = { turnins = 0, n = "Alt", h = true }
    ns.characterDB.quests[703] = { turnins = 0, n = "Angenommen", h = true, t = 1 }

    QuestLines.ImportCompleted()
    mock.RunTimers()
    helpers.assertEqual(ns.characterDB.quests[700], nil, "account quest skipped")
    helpers.assertEqual(ns.characterDB.quests[701].n, "Eigene Quest")
    helpers.assertEqual(ns.characterDB.quests[702], nil, "earlier import dropped")
    helpers.assertEqual(account.quests[702], nil, "dropped for the account")
    helpers.assertEqual(ns.characterDB.quests[703].n, "Angenommen", "seen quest stays")
end)

helpers.test("Quests titled Tracking Quest are hidden markers", function()
    reset()
    mock.completedQuests[710] = true
    mock.questTitles[710] = "Tracking Quest"
    mock.completedQuests[711] = true
    -- Added by an earlier version.
    mock.completedQuests[712] = true
    mock.questTitles[712] = "Tracking Quest"
    ns.characterDB.quests[712] = { turnins = 0, n = "Tracking Quest", h = true }
    account.quests[712] = { turnins = 0, n = "Tracking Quest", h = true }

    QuestLines.ImportCompleted()
    mock.RunTimers()
    mock.questTitles[711] = "Tracking Quest"
    mock.Fire("QUEST_DATA_LOAD_RESULT", 711, true)
    mock.RunTimers()
    for _, questID in ipairs({ 710, 711, 712 }) do
        helpers.assertEqual(ns.characterDB.quests[questID], nil, "not stored " .. questID)
        helpers.assertTrue(ns.characterDB.meta.questsUntitled[questID], "remembered " .. questID)
    end
    helpers.assertEqual(account.quests[712], nil, "dropped for the account")
end)

helpers.test("Completed quests wait for the end of combat and stop without recording", function()
    reset()
    mock.completedQuests[600] = true
    mock.questTitles[600] = "Im Kampf"
    mock.inCombat = true
    QuestLines.ImportCompleted()
    helpers.assertEqual(ns.characterDB.quests[600], nil, "not in combat")
    mock.inCombat = false
    mock.RunTimers()
    helpers.assertEqual(ns.characterDB.quests[600].n, "Im Kampf", "after combat")

    reset()
    mock.completedQuests[601] = true
    mock.questTitles[601] = "Pausiert"
    ns.db.options.recording.paused = true
    QuestLines.ImportCompleted()
    mock.RunTimers()
    helpers.assertEqual(ns.characterDB.quests[601], nil, "paused")
end)
