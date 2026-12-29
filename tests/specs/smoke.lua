local helpers = ...

local mock = assert(loadfile(helpers.root .. "/tests/mocks/wow.lua"))()
mock.Install()

local function tocFiles()
    local path = helpers.root .. "/ForeverFieldbook.toc"
    local handle = assert(io.open(path, "r"))
    local files = {}

    for line in handle:lines() do
        line = line:gsub("\r$", "")
        if line ~= "" and not line:match("^##") then
            files[#files + 1] = line:gsub("\\", "/")
        end
    end

    handle:close()
    return files
end

local ns = helpers.newNamespace()
local files = tocFiles()

-- Texts translated while the files load would keep the client language, because
-- the chosen language is read only at ADDON_LOADED. They are recorded here.
local loadTimeTexts = {}

local function loadAddon()
    local translations, current
    for index = 1, #files do
        current = files[index]
        helpers.loadFile(current, ns)
        if current == "Core/Localization.lua" then
            translations = {}
            for key, text in pairs(ns.L) do
                translations[key] = text
            end
            wipe(ns.L)
            setmetatable(ns.L, {
                __index = function(_, key)
                    loadTimeTexts[#loadTimeTexts + 1] = current .. ": " .. tostring(key)
                    return key
                end,
            })
        end
    end

    setmetatable(ns.L, {
        __index = function(_, key)
            return key
        end,
    })
    for key, text in pairs(translations) do
        ns.L[key] = text
    end
end

helpers.test("All TOC files load and initialize the databases", function()
    helpers.assertTrue(#files > 0, "TOC lists files")
    _G.ForeverFieldbookDB = nil
    _G.ForeverFieldbookCharDB = nil
    _G.ForeverFieldbookItemsDB = nil
    _G.ForeverFieldbookBestiaryDB = nil

    loadAddon()
    mock.Fire("ADDON_LOADED", "ForeverFieldbook")

    helpers.assertEqual(table.concat(loadTimeTexts, ", "), "", "no texts are translated while the files load")
    helpers.assertTrue(ns.db ~= nil, "account database")
    helpers.assertTrue(ns.charDB ~= nil, "character database")
    helpers.assertTrue(ns.bestiaryDB ~= nil, "bestiary database")
    helpers.assertTrue(ns.itemsDB ~= nil, "items database")
    helpers.assertEqual(ns.db.version, 8)
    helpers.assertEqual(ns.charDB.nextNoteID, 1)
    helpers.assertEqual(next(ns.db.filters.manualZones), nil, "no zone filter is chosen by hand")
    helpers.assertFalse(ns.db.options.zoneFiltersFollow, "zone filters show every zone")

    -- The defaults follow the settings the author plays with.
    local options, filters, errands, target = ns.db.options, ns.db.filters, ns.db.errands, ns.db.targetInfo
    helpers.assertTrue(options.autoQuestErrands and options.errandsFollowTracker, "quests add and follow the tracker")
    helpers.assertFalse(options.useTomTom, "the game's own map pin")
    helpers.assertTrue(errands.shown and target.shown, "both small windows open")
    helpers.assertEqual(errands.opacity, 100, "opaque errands")
    helpers.assertTrue(errands.hideInCombat and errands.clickThroughInCombat, "out of the way in combat")
    helpers.assertFalse(errands.autoGrow or errands.filters.hidden, "own size, no hidden errands")
    helpers.assertEqual(filters.questsStatus, "active", "active quests")
    helpers.assertEqual(ns.db.window.width, 1184, "a large book")

    -- The specs below are written for neutral settings: every entry of a list,
    -- closed small windows that fit their content, and TomTom when installed.
    options.autoQuestErrands, options.errandsFollowTracker, options.useTomTom = false, false, true
    filters.bestiarySort, filters.compendium, filters.questsStatus = "name", "name_asc", "all"
    filters.encountersGroup, filters.craftingStatus = "none", "crafted"
    errands.shown, errands.opacity, errands.width, errands.height = false, 94, 330, 400
    errands.autoGrow, errands.hideInCombat, errands.clickThroughInCombat = true, false, false
    target.shown, target.opacity = false, 94
end)

local frame

helpers.test("The book opens and builds every module lazily", function()
    ns.UI.Book:Open()
    mock.RunTimers()

    frame = mock.named.ForeverFieldbookFrame
    helpers.assertTrue(frame ~= nil, "book frame")
    helpers.assertTrue(ns.UI.Book:IsOpen())

    ns.UI.Book:Select("collection")
    ns.UI.Book:Select("bestiary")
    ns.UI.Book:Select("notes")
    mock.RunTimers()

    helpers.assertTrue(ns.Modules.NotesList ~= nil)
    helpers.assertTrue(ns.Modules.CollectionBrowser ~= nil)
    helpers.assertTrue(ns.Modules.BestiaryBrowser ~= nil)
end)

helpers.test("The help covers every tab and follows the open tab", function()
    local covered = {}
    for _, topic in ipairs(ns.UI.Help.topics) do
        if topic.module then
            covered[topic.module] = true
        end
    end
    for _, module in ipairs(ns.modules) do
        helpers.assertTrue(covered[module.id], "help topic for tab " .. module.id)
    end

    ns.UI.Help.Toggle()
    ns.UI.Book:Select("bestiary")
    ns.UI.Book:Select("chronicle")
    ns.UI.Help.Toggle()
    ns.UI.Book:Select("notes")
end)

helpers.test("Bestiary records target, mouseover and nameplates on demand", function()
    mock.Fire("PLAYER_TARGET_CHANGED")
    mock.Fire("UPDATE_MOUSEOVER_UNIT")
    mock.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Bestiary.Count("mob"), 1)

    local entry = ns.Services.Bestiary.Get("mob", 1234)
    helpers.assertTrue(entry ~= nil, "creature entry")
    helpers.assertEqual(entry.sightings, 1, "one sighting per creature instance")
    helpers.assertEqual(entry.firstSeenBy, "Anna Muster", "first sighting stores the full name")
    helpers.assertEqual(entry.lastSeenBy, "Anna Muster", "last sighting stores the full name")
    helpers.assertEqual(entry.name, "Waldwolf")
    helpers.assertTrue(entry.maps[1], "map recorded")

    local mob = ns.Services.Bestiary.Get("mob", 1234)
    helpers.assertEqual(mob.levelMin, 12, "level recorded")
    helpers.assertEqual(mob.levelMax, 12, "level recorded")
    helpers.assertEqual(mob.classification, "elite", "rarity recorded")

    mock.creatureLevel = 10
    mock.Fire("PLAYER_TARGET_CHANGED")
    mock.RunTimers()
    mock.creatureLevel = 12
    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 1234).levelMin, 10, "lower level range end")
    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 1234).levelMax, 12, "upper level range end")

    ns.db.options.trackNameplates = true
    mock.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 1234).sightings, 1, "repeated nameplate event is not counted")
end)

helpers.test("Friendly creatures are kept apart from mobs", function()
    local originalCanAttack = _G.UnitCanAttack
    local originalGUID = _G.UnitGUID
    _G.UnitCanAttack = function()
        return false
    end
    _G.UnitGUID = function()
        return "Creature-0-1-0-0-5678-0000000001"
    end

    mock.Fire("PLAYER_TARGET_CHANGED")
    mock.RunTimers()

    _G.UnitCanAttack = originalCanAttack
    _G.UnitGUID = originalGUID

    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 5678), nil, "npc is not a mob")
    helpers.assertEqual(ns.Services.Bestiary.Get("npc", 5678).sightings, 1, "npc sighting")
    helpers.assertEqual(ns.Services.Bestiary.Count("npc"), 1)
end)

helpers.test("Loot windows record kills, drops and compendium finds once per corpse", function()
    mock.SetLoot({
        {
            link = "|cff0070dd|Hitem:12345|h[Test Item]|h|r",
            name = "Test Item",
            quality = 3,
            sources = { "Creature-0-1-0-0-1234-0000000002", 2 },
        },
        {
            link = "|cff0070dd|Hitem:12345|h[Test Item]|h|r",
            name = "Test Item",
            quality = 3,
            sources = { "GameObject-0-1-0-0-9999-0000000003", 1 },
        },
    })

    mock.Fire("LOOT_OPENED")
    mock.Fire("LOOT_OPENED")
    mock.RunTimers()

    local mob = ns.Services.Bestiary.Get("mob", 1234)
    helpers.assertEqual(mob.kills, 1, "kill counted once")
    helpers.assertEqual(mob.loot, "12345:1", "one drop per corpse")

    local item = ns.Services.Items.Get(12345)
    helpers.assertEqual(item.f, 3, "finds from the creature and the object source")
    helpers.assertEqual(item.n, "Test Item", "name")
    helpers.assertEqual(item.q, 3, "quality")
    helpers.assertEqual(ns.Services.Items.Count(), 1)
    helpers.assertEqual(ns.Services.Items.Sources(12345)[1], 1234, "drop source")
end)

helpers.test("Object loot counts for the compendium without creating a mob", function()
    mock.SetLoot({
        {
            link = "|cff0070dd|Hitem:777|h[Test Toy]|h|r",
            name = "Test Toy",
            quality = 3,
            sources = { "GameObject-0-1-0-0-9999-0000000004", 1 },
        },
    })

    mock.Fire("LOOT_OPENED")

    helpers.assertTrue(ns.Services.Items.Get(777) ~= nil, "object loot recorded")
    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 9999), nil, "object not a mob")
    mock.SetLoot({})
end)

helpers.test("Loot is read at LOOT_READY once per window, even without LOOT_OPENED", function()
    mock.items[8711] = { name = "Test Ore", link = "|Hitem:8711|h[Test Ore]|h", quality = 1, sellPrice = 5 }
    local function open(corpse, quantity)
        mock.SetLoot({
            {
                link = mock.items[8711].link,
                name = "Test Ore",
                quality = 1,
                sources = { "Creature-0-1-0-0-8710-000000871" .. corpse, quantity },
            },
        })
        mock.Fire("LOOT_READY")
    end

    -- Fast auto loot: the window closes before LOOT_OPENED arrives.
    open(1, 3)
    mock.SetLoot({})
    mock.Fire("LOOT_CLOSED")
    -- A regular window sends both events for the same window.
    open(2, 2)
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})
    mock.Fire("LOOT_CLOSED")
    mock.RunTimers()

    for _, scope in ipairs(ns.recordScopes) do
        local label = scope.character and "character" or "account"
        helpers.assertEqual(scope.items.items[8711].f, 5, "finds counted once per window in " .. label)
        local mob = scope.bestiary.mobs[8710]
        helpers.assertEqual(mob.kills, 2, "two corpses in " .. label)
        helpers.assertEqual(mob.loot, "8711:2", "drop noted per corpse in " .. label)
        helpers.assertEqual(mob.lootValue, 25, "five items of 5 copper in " .. label)
    end
end)

local noteID

helpers.test("Notes can be created, edited and deleted through the UI", function()
    noteID = ns.Services.Notes.Create({ title = "Grüße", body = "Der Hafen", tags = { "stadt" } })
    helpers.assertTrue(noteID ~= nil)
    mock.RunTimers()

    local row = mock.FindRowByKey(frame, "note:" .. noteID)
    helpers.assertTrue(row ~= nil, "note row")
    row.__scripts.OnClick(row)

    local deleteButton = mock.FindButtonByText(frame, "Löschen")
    helpers.assertTrue(deleteButton ~= nil, "delete button")
    deleteButton.__scripts.OnClick(deleteButton)
    helpers.assertTrue(mock.AcceptPopup(), "delete confirmation")

    mock.RunTimers()
    helpers.assertEqual(ns.Services.Notes.Get(noteID), nil)
end)

helpers.test("Saving an unchanged note keeps its date", function()
    local Notes = ns.Services.Notes
    local id = Notes.Create({ title = "Alt", body = "Text", tags = { "a", "b" } })
    Notes.Get(id).updated = 1
    Notes.Update(id, { title = "Alt", body = "Text", tags = { "a", "b" } })
    helpers.assertEqual(Notes.Get(id).updated, 1, "viewing is not an edit")
    Notes.Update(id, { tags = { "a" } })
    helpers.assertTrue(Notes.Get(id).updated > 1, "changed tags count as an edit")
    Notes.Delete(id)
end)

helpers.test("Shift-clicking a row puts its link into the chat", function()
    ns.Services.Collection.Track(12345)
    mock.Fire("GET_ITEM_INFO_RECEIVED", 12345)
    ns.UI.Book:Select("collection")
    mock.RunTimers()

    local row = mock.FindRowByKey(frame, "item:12345")
    helpers.assertTrue(row ~= nil, "tracked row")
    mock.shiftDown = true
    row.__scripts.OnClick(row, "LeftButton")
    row.__scripts.OnClick(row, "LeftButton")
    mock.shiftDown = false

    local link = "|cff0070dd|Hitem:12345|h[Test Item]|h|r"
    helpers.assertEqual(#mock.chatLinks, 2, "every shift-click links the item")
    helpers.assertEqual(mock.chatLinks[1], link, "the first click opens the chat with the link")
    helpers.assertEqual(mock.chatLinks[2], link, "the next click adds it to the open chat")
    row.__scripts.OnClick(row, "LeftButton")
    helpers.assertEqual(#mock.chatLinks, 2, "a plain click links nothing")

    wipe(mock.chatLinks)
    mock.chatOpen = false
end)

helpers.test("Tracked items survive a collection rebuild", function()
    ns.Services.Collection.Track(12345)
    mock.Fire("GET_ITEM_INFO_RECEIVED", 12345)
    ns.UI.Book:Select("collection")
    mock.RunTimers()

    local row = mock.FindRowByKey(frame, "item:12345")
    helpers.assertTrue(row ~= nil, "tracked row")
    row.__scripts.OnClick(row)

    local model
    local detail = mock.Find(frame, function(widget)
        return widget.__kind == "PlayerModel"
    end)
    model = detail
    helpers.assertTrue(model ~= nil, "bestiary model exists")

    ns.UI.Book:Select("bestiary")
    mock.RunTimers()

    local creatureRow = mock.FindRowByKey(frame, "mob:1234")
    helpers.assertTrue(creatureRow ~= nil, "bestiary row")
    creatureRow.__scripts.OnClick(creatureRow)

    local creatureModel = mock.Find(frame, function(widget)
        return widget.__kind == "PlayerModel" and rawget(widget, "__creatureID") == 1234
    end)
    helpers.assertTrue(creatureModel ~= nil, "creature model set")
end)

helpers.test("Own kills without loot are counted through PARTY_KILL", function()
    mock.Fire("PARTY_KILL", "Player-0-1-0-0-0000000001", "Creature-0-1-0-0-2345-0000000005")
    mock.Fire("PARTY_KILL", "Player-0-1-0-0-0000000001", "Creature-0-1-0-0-2345-0000000005")

    local mob = ns.Services.Bestiary.Get("mob", 2345)
    helpers.assertTrue(mob ~= nil, "mob created from kill")
    helpers.assertEqual(mob.kills, 1, "kill counted once")
    helpers.assertEqual(mob.loot, nil, "no loot needed")
end)

helpers.test("Kills by other players and secret GUIDs are ignored", function()
    mock.Fire("PARTY_KILL", "Player-0-1-0-0-0000000099", "Creature-0-1-0-0-2346-0000000006")
    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 2346), nil, "foreign kill")

    local marker = {}
    local originalSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == marker
    end
    mock.Fire("PARTY_KILL", marker, "Creature-0-1-0-0-2347-0000000007")
    mock.Fire("PARTY_KILL", "Player-0-1-0-0-0000000001", marker)
    _G.issecretvalue = originalSecret

    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 2347), nil, "secret attacker")
end)

helpers.test("Loot after a PARTY_KILL does not count the kill twice", function()
    local corpse = "Creature-0-1-0-0-2345-0000000005"
    mock.SetLoot({
        {
            link = "|cff0070dd|Hitem:777|h[Test Toy]|h|r",
            name = "Test Toy",
            quality = 3,
            sources = { corpse, 1 },
        },
    })
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})

    local mob = ns.Services.Bestiary.Get("mob", 2345)
    helpers.assertEqual(mob.kills, 1, "kill still counted once")
    helpers.assertEqual(mob.loot, "777:1", "loot added to the same mob")
end)

helpers.test("Compendium rows show item icons and the item tooltip on hover", function()
    helpers.assertEqual(ns.Compat.ItemIcon(12345), 17345, "item specific icon")

    ns.UI.Book:Select("compendium")
    mock.RunTimers()

    local row = mock.Find(frame, function(widget)
        local entry = rawget(widget, "entry")
        return entry ~= nil and entry.itemID == 12345
    end)
    helpers.assertTrue(row ~= nil, "compendium row")
    row.__scripts.OnEnter(row)
    helpers.assertEqual(GameTooltip.itemID, 12345, "item tooltip")
    row.__scripts.OnLeave(row)
end)

helpers.test("Gathered objects name their source from the last hover", function()
    mock.tooltipCallbacks[4](GameTooltip, { lines = { { leftText = "Friedensblume" } } })
    mock.SetLoot({
        {
            link = "|cff0070dd|Hitem:777|h[Test Toy]|h|r",
            name = "Test Toy",
            quality = 3,
            sources = { "GameObject-0-1-0-0-9999-0000000005", 1 },
        },
    })
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})

    helpers.assertEqual(ns.Services.Items.Get(777).o, "Friedensblume", "gathered from")
end)

helpers.test("A chosen quest reward is found from the bag change when the hook is silent", function()
    mock.Fire("PLAYER_LOGIN")
    local rewardBefore = ns.Services.Items.Get(777).f
    local originalCount = _G.C_Item.GetItemCount

    mock.quest = {
        questID = 5001,
        choices = {
            { name = "Test Item", itemID = 12345, count = 1, quality = 3 },
            { name = "Test Toy", itemID = 777, count = 1, quality = 3 },
        },
        rewards = {},
    }
    mock.Fire("QUEST_COMPLETE")
    _G.C_Item.GetItemCount = function(itemID)
        return itemID == 777 and 3 or 2
    end
    mock.Fire("QUEST_TURNED_IN", 5001, 0, 0)
    mock.RunTimers()
    _G.C_Item.GetItemCount = originalCount

    helpers.assertEqual(ns.Services.Items.Get(777).f, rewardBefore + 1, "option found from the bags")
    helpers.assertEqual(ns.charDB.quests[5001].items, "777:1", "quest records the picked item")
    mock.quest = { questID = 0, choices = {}, rewards = {} }
end)

helpers.test("Character mode keeps its own data and account data survives switching", function()
    helpers.assertEqual(ns.dataMode, "character", "new characters start in character mode")
    ns.SetDataMode("account")
    local accountNotes = ns.Services.Notes.Count()

    ns.SetDataMode("character")
    helpers.assertEqual(ns.Services.Notes.Count(), 0, "character mode starts empty")
    ns.Services.Notes.Create({ title = "nur Charakter" })
    helpers.assertEqual(ns.Services.Notes.Count(), 1, "character note")

    ns.SetDataMode("account")
    helpers.assertEqual(ns.Services.Notes.Count(), accountNotes, "account notes unchanged")

    ns.SetDataMode("character")
    helpers.assertEqual(ns.Services.Notes.Count(), 1, "character notes restored")
    ns.SetDataMode("account")
end)

helpers.test("Finds are recorded in both scopes and the mode only chooses the view", function()
    ns.SetDataMode("character")
    ns.Services.Items.Record(4343, "Sichtbar nur im Charakter", 1, 1)
    helpers.assertTrue(ns.accountItemsDB.items[4343] ~= nil, "account scope keeps the find")
    helpers.assertTrue(ns.characterItemsDB.items[4343] ~= nil, "character scope keeps the find")

    ns.SetDataMode("account")
    helpers.assertTrue(ns.Services.Items.Get(4343) ~= nil, "account view shows the find")

    ns.Services.Items.Record(4444, "Konto-Fund", 1, 2)
    ns.SetDataMode("character")
    helpers.assertTrue(ns.Services.Items.Get(4444) ~= nil, "character scope kept the account find")
    helpers.assertEqual(ns.Services.Items.Get(4444).f, 2, "finds counted in the character scope")

    ns.SetDataMode("account")
    for _, itemID in ipairs({ 4343, 4444 }) do
        ns.accountItemsDB.items[itemID] = nil
        ns.characterItemsDB.items[itemID] = nil
    end
end)

helpers.test("The character mode checkbox switches back to account mode", function()
    local panelFrame = mock.named.ForeverFieldbookOptionsPanel
    local modeCheck = mock.FindCheckBoxByText(panelFrame, "Charakter-Modus")
    helpers.assertTrue(modeCheck ~= nil, "character mode checkbox")

    modeCheck:SetChecked(true)
    modeCheck.__scripts.OnClick(modeCheck)
    helpers.assertEqual(ns.dataMode, "character", "switched to character")
    helpers.assertEqual(modeCheck:GetChecked(), true, "box stays checked")

    modeCheck:SetChecked(false)
    modeCheck.__scripts.OnClick(modeCheck)
    helpers.assertEqual(ns.dataMode, "account", "switched back to account")
    helpers.assertEqual(modeCheck:GetChecked(), false, "box unchecked")
end)

helpers.test("Recipes are recorded from the profession window with reagents and learned state", function()
    mock.Fire("TRADE_SKILL_SHOW")

    local recipe = ns.recipesDB.recipes[9001]
    helpers.assertTrue(recipe ~= nil, "recipe recorded")
    helpers.assertEqual(recipe.n, "Friedenstrank", "recipe name")
    helpers.assertEqual(recipe.p, "Kräuterkunde", "profession")
    helpers.assertEqual(recipe.o, 12345, "result item")
    helpers.assertEqual(recipe.r, "777:2", "reagents")
    helpers.assertTrue(ns.characterDB.meta.recipesKnown[9001], "learned for this character")
    helpers.assertEqual(ns.Services.Items.Recipes(777)[1], 9001, "reagent is needed for the recipe")
    helpers.assertEqual(ns.Services.Items.Name(12345), "Test Item", "name from the compendium")
    helpers.assertEqual(ns.Services.Items.Name(99999), nil, "unknown item has no name yet")
end)

helpers.test("Mailed items are recorded without counting as finds", function()
    mock.inbox = {
        { { id = 4501, name = "Rezept: Posttrank" }, { id = 4502 }, { id = 4503, name = "Marke", isCurrency = true } },
        { cod = 100, { id = 4504, name = "Nachnahme" } },
    }
    mock.Fire("MAIL_INBOX_UPDATE")

    local items = ns.accountItemsDB.items
    helpers.assertEqual(items[4501].n, "Rezept: Posttrank", "name")
    helpers.assertEqual(items[4501].f, 0, "not a find")
    helpers.assertTrue(ns.characterItemsDB.items[4501] ~= nil, "character scope")
    helpers.assertEqual(items[4502], nil, "name is still loading")
    helpers.assertEqual(items[4503], nil, "currency")
    helpers.assertEqual(items[4504], nil, "unpaid")

    mock.inbox[1][2].name = "Nachgeladen"
    mock.Fire("GET_ITEM_INFO_RECEIVED", 4502, true)
    mock.RunTimers()
    helpers.assertEqual(items[4502].n, "Nachgeladen", "recorded once loaded")

    mock.inbox = {}
    for _, itemID in ipairs({ 4501, 4502 }) do
        items[itemID], ns.characterItemsDB.items[itemID] = nil, nil
    end
end)

helpers.test("Items in bags, bank and guild bank are recorded without counting as finds", function()
    local items = ns.accountItemsDB.items
    for itemID = 4601, 4607 do
        mock.items[itemID] = { name = "Besitz " .. itemID, quality = 1 }
    end
    mock.items[4602] = nil
    mock.bags = { [0] = { 4601, nil, 4602 }, [5] = { 4603 }, [7] = { 4604 }, [15] = { 4605 } }
    mock.guildBank = { { [98] = 4606 }, { 4607 } }

    local printed = {}
    local originalPrint = print
    _G.print = function(text)
        printed[#printed + 1] = text
    end
    mock.Fire("BAG_UPDATE_DELAYED")
    local bankBeforeOpening = items[4604]
    -- The account bank opens without a banker, so only the items are announced.
    mock.players.npc = { guid = "Player-0-1-0-0-0000000077", name = "Truhe" }
    mock.Fire("BANKFRAME_OPENED")
    mock.players.npc = nil
    mock.Fire("GUILDBANKBAGSLOTS_CHANGED")
    mock.RunTimers()
    local stillLoading = items[4602]
    mock.items[4602] = { name = "Besitz 4602", quality = 1 }
    mock.Fire("GET_ITEM_INFO_RECEIVED", 4602, true)
    mock.Fire("BAG_UPDATE_DELAYED")
    mock.Fire("BANKFRAME_CLOSED")
    mock.RunTimers()
    _G.print = originalPrint

    helpers.assertEqual(bankBeforeOpening, nil, "bank is closed")
    helpers.assertEqual(stillLoading, nil, "name is still loading")
    for itemID = 4601, 4606 do
        helpers.assertEqual(items[itemID].n, "Besitz " .. itemID, "name")
        helpers.assertEqual(items[itemID].f, 0, "not a find")
        helpers.assertTrue(ns.characterItemsDB.items[itemID] ~= nil, "character scope")
    end
    helpers.assertEqual(items[4607], nil, "guild bank tab that was not opened")
    local text = table.concat(printed, "\n")
    helpers.assertTrue(#printed <= 3, "a batch is announced as a number: " .. text)
    helpers.assertTrue(text:find("Gegenstände", 1, true) ~= nil, "number of new items")

    mock.bags, mock.guildBank = {}, {}
    for itemID = 4601, 4607 do
        mock.items[itemID], items[itemID], ns.characterItemsDB.items[itemID] = nil, nil, nil
    end
end)

helpers.test("Worn equipment, profession tools and bags are recorded", function()
    local items = ns.accountItemsDB.items
    local slots = { [1] = 4611, [19] = 4612, [20] = 4613, [35] = 4614 }
    for _, itemID in pairs(slots) do
        mock.items[itemID] = { name = "Angelegt " .. itemID, quality = 2 }
    end

    mock.equipment = { [1] = 4611 }
    mock.Fire("BAG_UPDATE_DELAYED")
    helpers.assertEqual(items[4611].f, 0, "recorded after login, not a find")
    mock.equipment = slots
    mock.Fire("PLAYER_EQUIPMENT_CHANGED", 19, false)
    mock.RunTimers()

    mock.equipment = {}
    for slot, itemID in pairs(slots) do
        helpers.assertTrue(items[itemID] ~= nil, "slot " .. slot)
        mock.items[itemID], items[itemID], ns.characterItemsDB.items[itemID] = nil, nil, nil
    end
end)

helpers.test("Cash on delivery items are recorded once they are paid", function()
    local items, money = ns.accountItemsDB.items, mock.money
    mock.money = 500
    mock.inbox = { { cod = 100, { id = 4511, name = "Eins" }, { id = 4512, name = "Zwei" } } }

    mock.hooks.TakeInboxItem(1, 1)
    helpers.assertEqual(items[4511], nil, "not confirmed yet")
    mock.Fire("MAIL_FAILED", 4511)
    mock.Fire("MAIL_SUCCESS", 4511)
    helpers.assertEqual(items[4511], nil, "payment failed")

    mock.money = 50
    mock.hooks.TakeInboxItem(1, 1)
    mock.Fire("MAIL_SUCCESS")
    helpers.assertEqual(items[4511], nil, "not enough money")

    mock.money = 500
    mock.hooks.TakeInboxItem(1, 1)
    mock.inbox = {}
    mock.Fire("MAIL_SUCCESS", 4511)
    helpers.assertEqual(items[4511].n, "Eins", "paid item")
    helpers.assertEqual(items[4511].f, 0, "not a find")
    helpers.assertEqual(items[4512], nil, "item left in the mail")

    mock.inbox = { { cod = 100, { id = 4512, name = "Zwei" } } }
    mock.hooks.AutoLootMailItem(1)
    mock.inbox = {}
    mock.Fire("MAIL_SUCCESS")
    helpers.assertEqual(items[4512].n, "Zwei", "whole mail taken")

    mock.money = money
    for _, itemID in ipairs({ 4511, 4512 }) do
        items[itemID], ns.characterItemsDB.items[itemID] = nil, nil
    end
end)

helpers.test("Only learned recipes and those with a found recipe item are recorded", function()
    local recipes, items = ns.recipesDB.recipes, ns.accountItemsDB.items
    helpers.assertEqual(recipes[9002], nil, "recipe without a find")

    items[4401] = { n = "Rezept: Fundtrank", f = 0, s = 1 }
    items[4402] = { n = "Notiz: Fremdtrank", f = 0, s = 1 }
    mock.itemClasses[4401] = Enum.ItemClass.Recipe
    mock.tradeSkillLinked = true
    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertEqual(recipes[9002], nil, "linked professions are ignored")

    mock.tradeSkillLinked = nil
    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertTrue(recipes[9002] ~= nil, "recipe item found")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[9002], nil, "found but not learned")
    helpers.assertEqual(recipes[9003], nil, "never met")

    recipes[9002], items[4401], items[4402], mock.itemClasses[4401] = nil, nil, nil, nil
end)

helpers.test("A quest takes the unlearned recipe it names from the catalog", function()
    local recipes = ns.recipesDB.recipes
    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertEqual(recipes[9003], nil, "an unlearned recipe is not recorded")
    helpers.assertEqual(ns.sharedDB.recipeCatalog[9003].n, "Fremdtrank", "but listed in the catalog")

    -- Accepted later: the window does not need to be opened again.
    mock.activeQuests[9400] = true
    mock.questLog = {
        {
            questID = 9400,
            title = "Fremdes Gebräu",
            level = 5,
            objectives = { { type = "item", text = "0/2 Fremdtrank", numRequired = 2 } },
        },
    }
    mock.Fire("QUEST_LOG_UPDATE")
    mock.RunTimers()
    helpers.assertTrue(recipes[9003] ~= nil, "named by the new quest")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[9003], nil, "still not learned")
    helpers.assertEqual(recipes[9002], nil, "other unlearned recipes are not")

    ns.accountScope.bundle.quests[9400].turnins = 1
    ns.characterDB.quests[9400].turnins = 1
    ns.accountRecipesDB.recipes[9003], ns.characterRecipesDB.recipes[9003] = nil, nil
    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertEqual(recipes[9003], nil, "a handed in quest does not count")

    mock.activeQuests[9400], mock.questLog = nil, {}
    ns.accountScope.bundle.quests[9400], ns.characterDB.quests[9400] = nil, nil
    ns.accountRecipesDB.recipes[9003], ns.characterRecipesDB.recipes[9003] = nil, nil
    wipe(ns.sharedDB.recipeCatalog)
    ns.DataChanged()
end)

helpers.test("A recipe item recorded later lists its catalog recipe as seen", function()
    local recipes = ns.recipesDB.recipes
    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertEqual(recipes[9003], nil, "only in the catalog")

    -- E.g. offered by a merchant: the profession window is not opened again.
    mock.itemClasses[4403] = Enum.ItemClass.Recipe
    ns.Services.Items.Record(4403, "Rezept: Fremdtrank", nil, 0)
    helpers.assertTrue(ns.accountRecipesDB.recipes[9003] ~= nil, "account scope lists it")
    helpers.assertTrue(ns.characterRecipesDB.recipes[9003] ~= nil, "character scope lists it")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[9003], nil, "only seen")

    for _, itemID in ipairs({ 4403 }) do
        ns.accountItemsDB.items[itemID], ns.characterItemsDB.items[itemID] = nil, nil
    end
    mock.itemClasses[4403] = nil
    ns.accountRecipesDB.recipes[9003], ns.characterRecipesDB.recipes[9003] = nil, nil
    wipe(ns.sharedDB.recipeCatalog)
    ns.DataChanged()
end)

helpers.test("A recipe item of a profession never opened lists its recipe by the item", function()
    local Recipes = ns.Services.Recipes
    mock.itemClasses[4405] = Enum.ItemClass.Recipe
    mock.recipeProfessions[4405] = "Schmiedekunst"
    mock.itemClasses[4406] = Enum.ItemClass.Recipe
    ns.Services.Items.Record(4405, "Pläne: Fundgürtel", nil, 0)
    ns.Services.Items.Record(4406, "Ohne Doppelpunkt", nil, 0)

    local recipe = ns.recipesDB.recipes[-4405]
    helpers.assertTrue(recipe ~= nil, "listed under the item")
    helpers.assertEqual(recipe.n, "Fundgürtel", "named after the item")
    helpers.assertEqual(recipe.p, "Schmiedekunst", "profession of the item")
    helpers.assertTrue(ns.characterRecipesDB.recipes[-4405] ~= nil, "character scope too")
    helpers.assertEqual(ns.recipesDB.recipes[-4406], nil, "an item without a recipe name")
    helpers.assertEqual(Recipes.SourceItem(recipe), 4405, "teaching item")
    helpers.assertEqual(Recipes.ForName("Fundgürtel"), -4405, "found by name")

    -- Result and reagents from the tooltip of the item, as the client shows it.
    mock.itemTooltips[4407] = {
        "Muster: Barbarische Gamaschen",
        "Wird beim Aufheben gebunden",
        "Barbarische Gamaschen",
        "Benutzen: Stellt etwas her.",
        "Benötigt Stufe 29",
        "Benutzen: Lehrt Euch die Herstellung von barbarischen Gamaschen.",
        "Schweres Leder (10), Feiner Faden (2), Moosachat",
    }
    mock.itemClasses[4407] = Enum.ItemClass.Recipe
    mock.cachedItems["Barbarische Gamaschen"] = 4417
    mock.cachedItems["Schweres Leder"] = 4234
    ns.accountItemsDB.items[2321] = { n = "Feiner Faden", f = 0, s = 1 }
    ns.Services.Items.Record(4407, "Muster: Barbarische Gamaschen", nil, 0)
    local leggings = ns.accountRecipesDB.recipes[-4407]
    helpers.assertEqual(leggings.o, 4417, "result from the tooltip")
    local reagents = ns.Services.LootCodec.Decode(leggings.r)
    helpers.assertEqual(reagents[4234], 10, "reagent known to the client")
    helpers.assertEqual(reagents[2321], 2, "reagent from the compendium")
    helpers.assertEqual(leggings.u["Moosachat"], 1, "unknown reagent kept by name")

    mock.cachedItems["Moosachat"] = 1206
    mock.Fire("GET_ITEM_INFO_RECEIVED", 1206)
    mock.RunTimers()
    helpers.assertEqual(ns.Services.LootCodec.Decode(leggings.r)[1206], 1, "resolved once loaded")
    helpers.assertEqual(leggings.u, nil, "no unknown reagent left")

    -- English clients put "Requires" in front of the reagents.
    mock.itemTooltips[4408] = { "Plans: X", "Benutzen: Lehrt Euch X.", "Benötigt Moosachat (3)" }
    mock.itemClasses[4408] = Enum.ItemClass.Recipe
    ns.Services.Items.Record(4408, "Pläne: X", nil, 0)
    helpers.assertEqual(ns.Services.LootCodec.Decode(ns.accountRecipesDB.recipes[-4408].r)[1206], 3, "prefix")

    -- Several unknown reagents without amounts, as for "Rezept: Frostschutztrank".
    mock.itemTooltips[4409] = {
        "Rezept: Frostschutztrank",
        "Frostschutztrank",
        "Benutzen: Absorbiert Frostschaden.",
        "Benutzen: Lehrt Euch die Herstellung eines Frostschutztranks.",
        "Winterbiss, Golddorn, Verbleite Phiole",
        "Benötigt Alchimie (190)",
    }
    mock.itemClasses[4409] = Enum.ItemClass.Recipe
    mock.cachedItems["Verbleite Phiole"] = 3372
    ns.Services.Items.Record(4409, "Rezept: Frostschutztrank", nil, 0)
    local potion = ns.accountRecipesDB.recipes[-4409]
    helpers.assertEqual(potion.r, "3372:1", "only the known reagent by id")
    helpers.assertEqual(potion.u["Winterbiss"], 1, "first unknown reagent")
    helpers.assertEqual(potion.u["Golddorn"], 1, "second unknown reagent")
    helpers.assertEqual(potion.o, nil, "unknown result")

    -- "Already known" in the tooltip: this character knows the recipe.
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[-4409], nil, "not known yet")
    table.insert(mock.itemTooltips[4409], 2, "Bereits bekannt")
    mock.Fire("PLAYER_LOGIN")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[-4409], true, "known from the tooltip")
    table.remove(mock.itemTooltips[4409], 2)
    mock.Fire("PLAYER_LOGIN")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[-4409], false, "no longer known, kept as unlearned")

    -- Entries read while 0 stood for unknown names are read again.
    potion.r, potion.u, potion.o = "0:2,3372:1", nil, 0
    mock.Fire("PLAYER_LOGIN")
    helpers.assertEqual(potion.r, "3372:1", "item 0 removed")
    helpers.assertEqual(potion.o, nil, "result 0 removed")
    helpers.assertEqual(potion.u["Golddorn"], 1, "names kept instead")

    for _, itemID in ipairs({ 4407, 4408, 4409 }) do
        ns.accountItemsDB.items[itemID], ns.characterItemsDB.items[itemID] = nil, nil
        ns.accountRecipesDB.recipes[-itemID], ns.characterRecipesDB.recipes[-itemID] = nil, nil
        mock.itemClasses[itemID], mock.itemTooltips[itemID] = nil, nil
    end
    ns.accountItemsDB.items[2321] = nil
    wipe(mock.cachedItems)

    -- Recorded before: listed on login.
    ns.accountRecipesDB.recipes[-4405], ns.characterRecipesDB.recipes[-4405] = nil, nil
    mock.Fire("PLAYER_LOGIN")
    helpers.assertTrue(ns.accountRecipesDB.recipes[-4405] ~= nil, "listed on login")

    -- A recipe recorded before the catalog existed also replaces the item's entry.
    ns.accountRecipesDB.recipes[9006] = { n = "Fundgürtel", p = "Schmiedekunst", s = 1 }
    mock.Fire("PLAYER_LOGIN")
    helpers.assertEqual(ns.accountRecipesDB.recipes[-4405], nil, "no second entry beside the recorded one")
    helpers.assertTrue(ns.characterRecipesDB.recipes[-4405] ~= nil, "scopes without it keep the item's entry")
    ns.accountRecipesDB.recipes[9006] = nil
    mock.Fire("PLAYER_LOGIN")

    -- A profession window lists the recipe later: its entry replaces the item's.
    ns.sharedDB.recipeCatalog[9005] = { n = "Fundgürtel", p = "Schmiedekunst", o = 12345 }
    mock.Fire("PLAYER_LOGIN")
    helpers.assertEqual(ns.accountRecipesDB.recipes[-4405], nil, "item entry dropped")
    helpers.assertEqual(ns.characterDB.meta.recipesKnown[-4405], nil, "with its learned state")
    helpers.assertTrue(ns.accountRecipesDB.recipes[9005] ~= nil, "catalog recipe listed")
    helpers.assertEqual(ns.accountRecipesDB.recipes[9005].i, nil, "no item key on a listed recipe")

    for _, itemID in ipairs({ 4405, 4406 }) do
        ns.accountItemsDB.items[itemID], ns.characterItemsDB.items[itemID] = nil, nil
        mock.itemClasses[itemID], mock.recipeProfessions[itemID] = nil, nil
    end
    ns.accountRecipesDB.recipes[9005], ns.characterRecipesDB.recipes[9005] = nil, nil
    wipe(ns.sharedDB.recipeCatalog)
    ns.DataChanged()
end)

helpers.test("Character mode only uses recipe items of the character", function()
    local accountItems = ns.accountItemsDB.items
    accountItems[4401] = { n = "Rezept: Fundtrank", f = 0, s = 1 }
    mock.itemClasses[4401] = Enum.ItemClass.Recipe
    mock.Fire("TRADE_SKILL_SHOW")

    helpers.assertTrue(ns.accountRecipesDB.recipes[9002] ~= nil, "account scope has the recipe item")
    helpers.assertEqual(ns.characterRecipesDB.recipes[9002], nil, "character scope never saw it")
    ns.SetDataMode("character")
    helpers.assertEqual(ns.recipesDB, ns.characterRecipesDB, "character mode reads its own recipes")
    helpers.assertEqual(ns.recipesDB.recipes[9002], nil, "no recipe from the account")
    ns.SetDataMode("account")
    helpers.assertEqual(ns.recipesDB, ns.accountRecipesDB, "account mode reads the account recipes")

    ns.accountRecipesDB.recipes[9002], accountItems[4401], mock.itemClasses[4401] = nil, nil, nil
    ns.DataChanged()
end)

helpers.test("Profession trainers list their recipes as seen", function()
    local Recipes = ns.Services.Recipes
    local known = ns.characterDB.meta.recipesKnown
    mock.tradeskillTrainer = true
    mock.trainerServices = {
        { name = "Alchemie", type = "header" },
        { name = "Fremdtrank", type = "unavailable", recipe = 9003, result = 12345, skill = "Alchemie" },
        { name = "Friedenstrank", type = "used", recipe = 9001, result = 12345, skill = "Alchemie" },
        { name = "Falschtrank", type = "available", recipe = 9004, result = 54321, skill = "Alchemie" },
        { name = "Ohne Tooltip", type = "available", skill = "Alchemie" },
    }
    mock.Fire("TRAINER_SHOW")
    mock.RunTimers()

    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.recipes.recipes[9003]
        helpers.assertTrue(entry ~= nil, "unlearnable recipe recorded")
        helpers.assertEqual(entry.t, true, "taught by a trainer")
        helpers.assertEqual(entry.o, 12345, "result from the schematic")
        helpers.assertEqual(scope.recipes.recipes[9004], nil, "spell of another result is skipped")
    end
    helpers.assertTrue(ns.sharedDB.recipeCatalog[9003] ~= nil, "in the catalog")
    helpers.assertEqual(known[9003], nil, "not learned")
    helpers.assertEqual(known[9001], true, "already learned at the trainer")
    helpers.assertEqual(Recipes.SourceText(ns.recipesDB.recipes[9003]), "Lehrer")

    -- A class trainer lists spells, no recipes.
    mock.Fire("TRAINER_CLOSED")
    ns.accountRecipesDB.recipes[9003], ns.characterRecipesDB.recipes[9003] = nil, nil
    mock.tradeskillTrainer = false
    mock.Fire("TRAINER_SHOW")
    mock.RunTimers()
    helpers.assertEqual(ns.recipesDB.recipes[9003], nil, "class trainer records nothing")

    mock.Fire("TRAINER_CLOSED")
    mock.trainerServices = {}
    for _, scope in ipairs(ns.recordScopes) do
        scope.recipes.recipes[9001] = nil
    end
    known[9001] = nil
    wipe(ns.sharedDB.recipeCatalog)
    ns.DataChanged()
end)

helpers.test("Open quests take catalog recipes only into their own scope", function()
    local Recipes = ns.Services.Recipes
    ns.sharedDB.recipeCatalog[9006] = { n = "Kupferaxt", p = "Schmiedekunst" }
    -- Only another character has the quest: the account knows it, this character does not.
    ns.accountScope.bundle.quests[9906] = { n = "Äxte für Thorvald", o = { { text = "Kupferaxt" } } }

    helpers.assertTrue(Recipes.AdoptForQuests(), "the account scope takes it")
    helpers.assertTrue(ns.accountRecipesDB.recipes[9006] ~= nil, "account recipe")
    helpers.assertEqual(ns.characterRecipesDB.recipes[9006], nil, "not for this character")

    ns.characterScope.bundle.quests[9906] = { n = "Äxte für Thorvald", o = { { text = "Kupferaxt" } } }
    helpers.assertTrue(Recipes.AdoptForQuests(), "own quest")
    helpers.assertTrue(ns.characterRecipesDB.recipes[9006] ~= nil, "character recipe")

    for _, scope in ipairs(ns.recordScopes) do
        scope.bundle.quests[9906] = nil
        scope.recipes.recipes[9006] = nil
    end
    wipe(ns.sharedDB.recipeCatalog)
    ns.DataChanged()
end)

helpers.test("Recipes name their source", function()
    local Recipes = ns.Services.Recipes
    mock.Fire("TRAINER_SHOW")
    mock.Fire("NEW_RECIPE_LEARNED", 9001)
    mock.Fire("TRAINER_CLOSED")
    helpers.assertEqual(ns.accountRecipesDB.recipes[9001].t, true, "learned from a trainer")
    helpers.assertEqual(ns.characterRecipesDB.recipes[9001].t, true, "in both scopes")
    helpers.assertEqual(Recipes.SourceText(ns.recipesDB.recipes[9001]), "Lehrer")

    local items = ns.itemsDB.items
    items[4401] = { n = "Rezept: Fundtrank", f = 0, s = 1 }
    mock.itemClasses[4401] = Enum.ItemClass.Recipe
    ns.DataChanged()
    local kind, itemID = Recipes.Source({ n = "Fundtrank" })
    helpers.assertEqual(kind, "item", "recipe item in the compendium")
    helpers.assertEqual(itemID, 4401)
    helpers.assertEqual(Recipes.SourceText({ n = "Fundtrank" }), "Rezept-Gegenstand")
    helpers.assertEqual(Recipes.SourceText({ n = "Fremdtrank" }), "Unbekannte Quelle")

    items[4401], mock.itemClasses[4401] = nil, nil
    ns.DataChanged()
end)

helpers.test("A new character recipe store keeps only the character's own recipes", function()
    local character = { meta = { recipesKnown = { [1] = true } } }
    local account = { recipes = { [1] = { n = "Eigen", s = 3 }, [2] = { n = "Fremd" } } }
    local own = { recipes = {} }
    ns.SeedCharacterRecipes(character, account, own)

    helpers.assertEqual(own.recipes[1].n, "Eigen", "learned recipe copied")
    helpers.assertTrue(own.recipes[1] ~= account.recipes[1], "a copy, not the account record")
    helpers.assertEqual(own.recipes[2], nil, "recipe of another character stays out")
end)

helpers.test("Recipes stored from the whole catalogue are removed once", function()
    local old = { recipes = { [1] = { n = "Bekannt", p = "Falsch" }, [2] = { n = "Fremd", p = "Falsch" } } }
    ns.MigrateLegacyRecipes({ meta = { recipesKnown = { [1] = true } } }, old)

    helpers.assertEqual(old.recipes[1].n, "Bekannt", "learned recipe stays")
    helpers.assertEqual(old.recipes[1].p, nil, "profession is read again")
    helpers.assertEqual(old.recipes[2], nil, "unlearned recipe removed")
end)

helpers.test("Item tooltips list the recipes that need the item", function()
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[0](GameTooltip, { id = 777 })

    helpers.assertEqual(GameTooltip.lines[1], "Fieldbook", "source heading")
    helpers.assertTrue(
        GameTooltip.lines[2]:find("Friedenstrank x2 (Kräuterkunde, gelernt)", 1, true) ~= nil,
        "recipe line"
    )

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
end)

helpers.test("Crafts are counted with their results, skill-ups and characters", function()
    local Crafting = ns.Services.Crafting
    local originalInfo = _G.GetProfessionInfo
    local skill = 10
    _G.GetProfessionInfo = function(index)
        if index == 1 then
            return "Kräuterkunde", 136245, skill, 75, 1, 0, 181, 0
        end
        return originalInfo(index)
    end

    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 9001)
    skill = 11
    mock.Fire("SKILL_LINES_CHANGED")
    mock.Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 12345, quantity = 3 })
    mock.RunTimers()

    local craft = ns.accountScope.bundle.crafting[9001]
    local who = ns.Compat.PlayerFullName()
    helpers.assertEqual(craft.c, 1, "one craft")
    helpers.assertEqual(craft.q, 3, "items of the result, with multicraft")
    helpers.assertEqual(craft.o, 12345, "result item")
    helpers.assertEqual(craft.by[who], 1, "craft of this character")
    helpers.assertEqual(craft.ups, 1, "skill-up")
    helpers.assertEqual(craft.upAt, 11, "skill reached")
    helpers.assertEqual(ns.characterScope.bundle.crafting[9001].q, 3, "character scope")

    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 9001)
    mock.RunTimers()
    helpers.assertEqual(craft.c, 2, "second craft")
    helpers.assertEqual(craft.q, 4, "least amount of the recipe without a result")

    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3", 9001)
    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", 9002)
    mock.Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 12345, quantity = 2, isEnchant = true })
    ns.db.options.recording.crafting = false
    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-5", 9001)
    ns.db.options.recording.crafting = true
    mock.RunTimers()
    helpers.assertEqual(craft.c, 2, "other units, unknown recipes and a stopped category are ignored")
    helpers.assertEqual(craft.q, 4, "enchantments make no items")
    helpers.assertEqual(ns.accountScope.bundle.crafting[9002], nil, "no record of an unknown recipe")

    local herbalism
    for _, profession in ipairs(Crafting.ProfessionSummary()) do
        if profession.name == "Kräuterkunde" then
            herbalism = profession
        end
    end
    helpers.assertEqual(herbalism.skill, 11, "skill of the profession")
    helpers.assertEqual(herbalism.crafts, 2, "crafts of the profession")
    helpers.assertEqual(herbalism.known, 1, "known recipes of the profession")

    local cost, unpriced = Crafting.Cost({ r = "999991:2" }, 3)
    helpers.assertEqual(cost, 0, "no merchant price")
    helpers.assertEqual(unpriced, 1, "reagent without a price")
    helpers.assertEqual(Crafting.Value({}, 3), nil, "no result, no value")
    helpers.assertEqual(Crafting.AuctionValue({ o = 12345 }, 3), nil, "no price addon, no auction value")
    _G.AucAdvanced = {
        API = {
            GetMarketValue = function()
                return 150
            end,
        },
    }
    local auction, auctionSource = Crafting.AuctionValue({ o = 12345 }, 3)
    _G.AucAdvanced = nil
    helpers.assertEqual(auction, 450, "auction value of three items")
    helpers.assertEqual(auctionSource, "Auctioneer", "source of the auction value")
    helpers.assertEqual(Crafting.Yield(craft, {}), 2, "items per craft")

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[0](GameTooltip, { id = 12345 })
    helpers.assertEqual(GameTooltip.lines[1], "Fieldbook", "source heading")
    helpers.assertTrue(GameTooltip.lines[2]:find("Von dir hergestellt: 4x", 1, true) ~= nil, "crafted line")
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}

    _G.GetProfessionInfo = originalInfo
end)

helpers.test("Tooltips of read writings show their state in the library", function()
    local books = ns.charDB.books
    books["tooltipbuch|1"] = {
        title = "Tooltipbuch",
        titleKey = "tooltipbuch",
        pages = { [1] = "Eins" },
        finished = true,
    }
    books["halbes buch|1"] = {
        title = "Halbes Buch",
        titleKey = "halbes buch",
        pages = { [2] = "Zwei" },
        finished = false,
    }
    ns.DataChanged()

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[4](GameTooltip, { lines = { { leftText = "Tooltipbuch" } } })
    helpers.assertEqual(GameTooltip.lines[1], "Fieldbook", "source heading")
    helpers.assertTrue(GameTooltip.lines[2]:find("In deiner Bibliothek", 1, true) ~= nil, "complete line")

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[0](GameTooltip, { id = 4242, lines = { { leftText = "Halbes Buch" } } })
    helpers.assertTrue(GameTooltip.lines[2]:find("Gelesen, teilweise erfasst", 1, true) ~= nil, "partial line")

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[4](GameTooltip, { lines = { { leftText = "Unbekannte Truhe" } } })
    helpers.assertEqual(#GameTooltip.lines, 0, "unread objects stay unchanged")

    _G.ITEM_READABLE = "<Zum Lesen rechtsklicken>"
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[0](GameTooltip, {
        id = 4343,
        lines = { { leftText = "Neues Buch" }, { leftText = "<Zum Lesen rechtsklicken>" } },
    })
    helpers.assertEqual(GameTooltip.lines[1], "Fieldbook", "unread heading")
    helpers.assertTrue(GameTooltip.lines[2]:find("Noch nicht gelesen", 1, true) ~= nil, "unread line")

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[0](GameTooltip, { id = 4444, lines = { { leftText = "Schwert" } } })
    helpers.assertEqual(#GameTooltip.lines, 0, "items that cannot be read stay unchanged")
    _G.ITEM_READABLE = nil

    books["tooltipbuch|1"] = nil
    books["halbes buch|1"] = nil
    ns.DataChanged()
end)

helpers.test("The items tab opens with its new and its old command", function()
    local originalOpen = ns.UI.Book.Open
    local opened = {}
    ns.UI.Book.Open = function(_, id)
        opened[#opened + 1] = id
    end
    SlashCmdList.FOREVERFIELDBOOK("items")
    SlashCmdList.FOREVERFIELDBOOK("compendium")
    ns.UI.Book.Open = originalOpen
    helpers.assertEqual(table.concat(opened, ","), "compendium,compendium")
    helpers.assertEqual(ns.L[ns.moduleByID.compendium.title], "Gegenstände")
end)

helpers.test("Compendium sorting orders items by name, newest, finds and quality", function()
    local sorted = ns.Services.Items.SortedIDs({}, "name_asc")
    local reversed = ns.Services.Items.SortedIDs({}, "name_desc")
    helpers.assertEqual(sorted[1], 12345, "A-Z starts with Test Item")
    helpers.assertEqual(reversed[1], 777, "Z-A starts with Test Toy")

    local newest = ns.Services.Items.SortedIDs({}, "newest")
    for index = 2, #newest do
        helpers.assertTrue(
            ns.Services.Items.Get(newest[index - 1]).s >= ns.Services.Items.Get(newest[index]).s,
            "newest first"
        )
    end

    local finds = ns.Services.Items.SortedIDs({}, "finds")
    for index = 2, #finds do
        helpers.assertTrue(
            ns.Services.Items.Get(finds[index - 1]).f >= ns.Services.Items.Get(finds[index]).f,
            "most found first"
        )
    end

    ns.UI.Book:Select("compendium")
    mock.RunTimers()
    local newestItem = mock.MenuItem(ns.L["Sort"], "newest")
    helpers.assertTrue(newestItem ~= nil, "sort menu item")
    newestItem.setSelected("newest")
    helpers.assertEqual(ns.db.filters.compendium, "newest", "sort saved")
    ns.db.filters.compendium = "name_asc"
end)

helpers.test("Mob loot rows show item icons and the item tooltip on hover", function()
    ns.UI.Book:Select("bestiary")
    mock.RunTimers()

    local creatureRow = mock.FindRowByKey(frame, "mob:1234")
    helpers.assertTrue(creatureRow ~= nil, "mob row")
    creatureRow.__scripts.OnClick(creatureRow)

    local lootRow = mock.Find(frame, function(widget)
        local entry = rawget(widget, "entry")
        return entry ~= nil and entry.key == "loot:12345"
    end)
    helpers.assertTrue(lootRow ~= nil, "loot row")
    helpers.assertEqual(lootRow.entry.icon, 17345, "item icon")
    helpers.assertEqual(lootRow.entry.value, "100.0%", "drop chance")
    local color = lootRow.entry.color
    helpers.assertTrue(color ~= nil and color[1] == 0.0 and color[3] == 0.87, "colored by the rare quality")
    lootRow.__scripts.OnEnter(lootRow)
    helpers.assertEqual(GameTooltip.itemID, 12345, "item tooltip")
    lootRow.__scripts.OnLeave(lootRow)
end)

helpers.test("Opening a merchant records its stock and limited items", function()
    local originalGUID = _G.UnitGUID
    local originalCanAttack = _G.UnitCanAttack
    _G.UnitGUID = function(unit)
        if unit == "npc" then
            return "Creature-0-1-0-0-3456-0000000008"
        end

        return originalGUID(unit)
    end
    _G.UnitCanAttack = function()
        return false
    end

    local findsBefore = ns.Services.Items.Get(777).f
    mock.Fire("MERCHANT_SHOW")

    _G.UnitGUID = originalGUID
    _G.UnitCanAttack = originalCanAttack

    local npc = ns.Services.Bestiary.Get("npc", 3456)
    helpers.assertTrue(npc ~= nil and npc.vendor ~= nil, "vendor recorded")
    helpers.assertEqual(npc.vendor.stock, "12345:-1:1250,777:3:300", "stock")
    helpers.assertEqual(npc.vendor.class, 15, "dominant class")

    local stock = ns.Services.Vendor.Stock(npc.vendor.stock)
    helpers.assertEqual(stock[2].available, 3, "limited amount")
    helpers.assertEqual(stock[1].available, -1, "unlimited amount")
    helpers.assertEqual(stock[1].price, 1250, "price in copper")
    helpers.assertEqual(ns.Services.Vendor.FormatPrice(stock[1].price), "1250c", "formatted price")
    helpers.assertEqual(ns.Services.Vendor.FormatPrice(stock[2].price), "300c", "coins of the client")
    helpers.assertEqual(ns.Services.Vendor.FormatPrice(nil), "", "unknown price")
    helpers.assertEqual(ns.Services.Vendor.Stock("777:3")[1].price, nil, "older entries without price")

    ns.UI.Book:Select("bestiary")
    mock.RunTimers()
    local merchantFilter = mock.Find(frame, function(widget)
        return rawget(widget, "filterID") == "vendor"
    end)
    helpers.assertTrue(merchantFilter ~= nil, "merchant filter")
    merchantFilter.__scripts.OnClick(merchantFilter)
    mock.RunTimers()

    local header = mock.Find(frame, function(widget)
        local entry = rawget(widget, "entry")
        return entry ~= nil and entry.key == "group:vendor:Verschiedenes"
    end)
    helpers.assertTrue(header ~= nil, "merchant group header")
    local merchantRow = mock.FindRowByKey(frame, "vendor:3456")
    helpers.assertTrue(merchantRow ~= nil, "merchant row in its group")
    ns.db.filters.bestiary = "mob"

    local vendors = ns.Services.Items.Vendors(12345)
    helpers.assertEqual(#vendors, 1, "one merchant sells the item")
    helpers.assertEqual(vendors[1].creatureID, 3456, "merchant id")
    helpers.assertEqual(vendors[1].price, 1250, "vendor price")
    helpers.assertEqual(#ns.Services.Items.Vendors(999), 0, "unknown item has no merchant")
    helpers.assertEqual(ns.Services.Items.Get(777).f, findsBefore, "vendor items do not count as finds")
end)

helpers.test("Compendium detail groups merchants and drops by drop chance", function()
    local mobs = ns.bestiaryDB.mobs
    local function addMob(creatureID, name, kills, drops)
        mobs[creatureID] =
            { name = name, kills = kills, loot = "12345:" .. drops, firstSeen = 1, sightings = 1, maps = {} }
    end
    addMob(8001, "Aal", 10, 1)
    addMob(8002, "Zecke", 4, 3)
    addMob(8003, "Adler", nil, 1)
    ns.DataChanged()

    local detail = ns.Modules.CompendiumDetail.Build(frame)
    detail:SetEntry({ id = 12345, name = "Test Item" })

    local function positions()
        local byKey = {}
        for index, row in ipairs(detail.sources.data) do
            byKey[row.key] = index
        end
        return byKey
    end

    local at = positions()
    local data = detail.sources.data
    helpers.assertEqual(at["group:itemsource:vendor"], 1, "merchant group first")
    helpers.assertEqual(data[at["offer:3456"]].value, "1250c", "price column")
    helpers.assertTrue(at["offer:3456"] < at["group:itemsource:drop"], "drops follow the merchants")
    helpers.assertTrue(at["group:itemsource:drop"] < at["drop:8002"], "drops below their header")
    helpers.assertTrue(at["drop:8002"] < at["drop:8001"], "higher chance first")
    helpers.assertTrue(at["drop:8001"] < at["drop:8003"], "unknown chance last")
    helpers.assertEqual(data[at["drop:8002"]].value, "75.0%", "chance column")
    helpers.assertEqual(data[at["drop:8003"]].value, "?", "no kills, no chance")

    local row = {}
    ns.Widgets.SetDropChance(row, 14, 20)
    local uncertain = row.valueColor
    ns.Widgets.SetDropChance(row, 15, 1000)
    local rough = row.valueColor
    ns.Widgets.SetDropChance(row, 59, 60)
    helpers.assertEqual(row.valueColor, rough, "15 to 59 drops are a rough value")
    ns.Widgets.SetDropChance(row, 60, 1000)
    helpers.assertTrue(uncertain ~= rough and rough ~= row.valueColor, "one color per reliability")

    local listRow = ns.Widgets.CreateListRow(frame, 30)
    listRow:SetEntry(data[at["drop:8002"]])
    GameTooltip.lines = {}
    listRow.__scripts.OnEnter(listRow)
    helpers.assertTrue(
        table.concat(GameTooltip.lines, "\n"):find("3 Drops bei 4 Kills", 1, true) ~= nil,
        "tooltip names the sample"
    )
    GameTooltip.lines = {}
    listRow:Hide()

    detail.sources.onSelect(data[at["group:itemsource:drop"]])
    helpers.assertEqual(positions()["drop:8002"], nil, "group collapses")
    detail.sources.onSelect(detail.sources.data[positions()["group:itemsource:drop"]])
    helpers.assertTrue(positions()["drop:8002"] ~= nil, "group opens again")

    mobs[8001], mobs[8002], mobs[8003] = nil, nil, nil
    detail.panel:Hide()
    ns.DataChanged()
end)

helpers.test("Compendium detail groups merchants and drops by zone", function()
    local npcs = ns.bestiaryDB.npcs
    local originalInfo = _G.C_Map.GetMapInfo
    _G.C_Map.GetMapInfo = function(mapID)
        return { mapID = mapID, name = mapID == 501 and "Westfall" or "Durotar" }
    end
    local function addMerchant(creatureID, name, price, maps)
        npcs[creatureID] = {
            name = name,
            firstSeen = 1,
            sightings = 1,
            maps = maps,
            vendor = { stock = "555:-1:" .. price, seen = 1 },
        }
    end
    addMerchant(8101, "Ohne", 1, {})
    addMerchant(8102, "Teuer", 300, { [501] = true })
    addMerchant(8103, "Billig", 100, { [501] = true })
    addMerchant(8104, "Orc", 200, { [502] = true })
    ns.DataChanged()

    local detail = ns.Modules.CompendiumDetail.Build(frame)
    detail:SetEntry({ id = 555, name = "Test" })

    local function keys()
        local list = {}
        for index, row in ipairs(detail.sources.data) do
            list[index] = row.key
        end
        return table.concat(list, " ")
    end

    local zone = "group:itemsource:vendor:"
    helpers.assertEqual(
        keys(),
        "group:itemsource:vendor "
            .. (zone .. "Durotar offer:8104 ")
            .. (zone .. "Westfall offer:8103 offer:8102 ")
            .. (zone .. "none offer:8101"),
        "zones by name, offers by price, unknown zone last"
    )
    helpers.assertEqual(detail.sources.data[1].text, ns.L["Sold by: %d"]:format(4), "merchants counted, not zones")

    detail.sources.onSelect(detail.sources.data[4])
    helpers.assertTrue(not keys():find("offer:8103", 1, true), "zone collapses")
    helpers.assertTrue(keys():find("offer:8104", 1, true) ~= nil, "other zones stay open")
    detail.sources.onSelect(detail.sources.data[4])

    local mobs = ns.bestiaryDB.mobs
    local function addMob(creatureID, kills, maps)
        mobs[creatureID] = { name = "Mob", kills = kills, loot = "556:1", firstSeen = 1, sightings = 1, maps = maps }
    end
    addMob(8201, 10, { [502] = true })
    addMob(8202, 20, { [501] = true })
    addMob(8203, 2, { [501] = true })
    addMob(8204, 1, {})
    ns.DataChanged()
    detail:SetEntry({ id = 556, name = "Test" })
    zone = "group:itemsource:drop:"
    helpers.assertEqual(
        keys(),
        "group:itemsource:drop "
            .. (zone .. "Westfall drop:8203 drop:8202 ")
            .. (zone .. "Durotar drop:8201 ")
            .. (zone .. "none drop:8204"),
        "zones by best chance, unknown zone last"
    )

    local toggle = detail.sources.groupToggle
    toggle.__scripts.OnClick(toggle)
    helpers.assertEqual(keys(), "group:itemsource:drop", "all groups collapse")
    helpers.assertTrue(ns.db.collapsed["itemsource:drop:Durotar"], "nested groups collapse too")
    helpers.assertEqual(toggle:GetText(), "+", "button now expands")
    toggle.__scripts.OnClick(toggle)
    helpers.assertTrue(keys():find("drop:8204", 1, true) ~= nil, "all groups expand, even below collapsed headers")
    helpers.assertEqual(ns.db.collapsed["itemsource:drop:Durotar"], nil, "no collapsed state is left")

    _G.C_Map.GetMapInfo = originalInfo
    for index = 1, 4 do
        npcs[8100 + index] = nil
        mobs[8200 + index] = nil
    end
    detail.panel:Hide()
    ns.DataChanged()
end)

helpers.test("Merchant items that load late are read while the window is open", function()
    local originalGUID = _G.UnitGUID
    local originalCanAttack = _G.UnitCanAttack
    local guid = "Creature-0-1-0-0-3457-0000000009"
    _G.UnitGUID = function(unit)
        return unit == "npc" and guid or originalGUID(unit)
    end
    _G.UnitCanAttack = function()
        return false
    end

    local function stockOf(creatureID)
        local npc = ns.Services.Bestiary.Get("npc", creatureID)
        return npc and npc.vendor and npc.vendor.stock
    end

    local first = mock.merchantStock[1]
    local name = first.name
    first.name = nil
    mock.Fire("MERCHANT_SHOW")
    helpers.assertEqual(stockOf(3457), "777:3:300", "loaded items after an unloaded one are read")

    first.name = name
    mock.Fire("GET_ITEM_INFO_RECEIVED", 12345, true)
    mock.RunTimers()
    helpers.assertEqual(stockOf(3457), "12345:-1:1250,777:3:300", "late item is added")

    mock.merchantStock[2].numAvailable = 2
    mock.Fire("MERCHANT_UPDATE")
    mock.RunTimers()
    helpers.assertEqual(stockOf(3457), "12345:-1:1250,777:3:300", "complete stock is read once per visit")
    mock.merchantStock[2].numAvailable = 3
    mock.Fire("MERCHANT_CLOSED")

    first.name = nil
    mock.Fire("MERCHANT_SHOW")
    helpers.assertEqual(stockOf(3457), "12345:-1:1250,777:3:300", "partial read keeps the fuller record")
    mock.Fire("MERCHANT_CLOSED")

    guid = "Creature-0-1-0-0-3458-0000000010"
    first.name = name
    mock.Fire("MERCHANT_UPDATE")
    mock.RunTimers()
    helpers.assertEqual(stockOf(3458), nil, "nothing is read after closing")

    _G.UnitGUID = originalGUID
    _G.UnitCanAttack = originalCanAttack
end)

helpers.test("Unit tooltip shows recorded kills once per clear", function()
    mock.Fire("PLAYER_LOGIN")
    local callback = mock.tooltipCallbacks[2]
    helpers.assertTrue(callback ~= nil, "unit post-call registered")

    GameTooltip.lines = {}
    local mobData = { guid = "Creature-0-1-0-0-1234-0000000002" }
    callback(GameTooltip, mobData)
    callback(GameTooltip, mobData)
    helpers.assertEqual(#GameTooltip.lines, 3, "heading and kill and sighting lines added once")
    helpers.assertEqual(GameTooltip.lines[1], "Fieldbook", "source heading")
    helpers.assertTrue(GameTooltip.lines[2]:find("Erfasste Kills: 1", 1, true) ~= nil, "indented kill line")
    helpers.assertTrue(GameTooltip.lines[3]:find("Erfasste Sichtungen", 1, true) ~= nil, "indented sighting line")

    callback(GameTooltip, { guid = "Player-0-1-0-0-1234-0000000002" })
    helpers.assertEqual(#GameTooltip.lines, 3, "players are ignored")

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    callback(GameTooltip, mobData)
    helpers.assertEqual(#GameTooltip.lines, 6, "lines added again after clear")

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    callback(GameTooltip, {})
    helpers.assertEqual(#GameTooltip.lines, 3, "falls back to the mouseover unit when the payload has no GUID")
    GameTooltip.lines = {}

    ns.Services.Bestiary.Forget("mob", 1234)
    local previousGUID = _G.UnitGUID
    _G.UnitGUID = function(unit)
        if unit == "mouseover" then
            return "Creature-0-1-0-0-1234-0000000009"
        end

        return previousGUID(unit)
    end
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    callback(GameTooltip, {})
    _G.UnitGUID = previousGUID
    helpers.assertEqual(#GameTooltip.lines, 2, "first hover of an unknown creature shows its sighting")

    helpers.assertTrue(
        GameTooltip.lines[2]:find("Erfasste Sichtungen: 1", 1, true) ~= nil,
        "sighting recorded on first hover"
    )

    _G.UnitGUID = function(unit)
        if unit == "mouseover" then
            return "Creature-0-1-0-0-1234-0000000010"
        end

        return previousGUID(unit)
    end
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    callback(GameTooltip, {})
    _G.UnitGUID = previousGUID
    helpers.assertTrue(
        GameTooltip.lines[2]:find("Erfasste Sichtungen: 2", 1, true) ~= nil,
        "new spawn raises the count on its first hover"
    )
    GameTooltip.lines = {}
end)

helpers.test("Quest rewards count the confirmed choice and automatic items at turn-in", function()
    mock.Fire("PLAYER_LOGIN")
    local choiceBefore = ns.Services.Items.Get(12345).f
    local rewardBefore = ns.Services.Items.Get(777).f

    mock.quest = {
        questID = 5000,
        choices = {
            { name = "Test Item", itemID = 12345, count = 1, quality = 3 },
            { name = "Test Toy", itemID = 777, count = 1, quality = 3 },
        },
        rewards = { { name = "Test Toy", itemID = 777, count = 2, quality = 3 } },
    }

    mock.Fire("QUEST_COMPLETE")
    mock.hooks.GetQuestReward(1)
    mock.Fire("QUEST_TURNED_IN", 5000, 0, 0)
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Items.Get(12345).f, choiceBefore + 1, "chosen option counted")
    helpers.assertEqual(ns.Services.Items.Get(777).f, rewardBefore + 2, "automatic reward counted")
    helpers.assertEqual(ns.charDB.quests[5000].turnins, 1, "turn-in recorded")
    helpers.assertEqual(ns.Services.Items.Quests(777)[1].questID, 5000, "quest source")

    mock.quest = { questID = 0, choices = {}, rewards = {} }
end)

-- A separate overview page, so its lists can be read directly.
local overview
local function refreshOverview()
    overview = overview or ns.Modules.Dashboard.Build(CreateFrame("Frame", nil, nil))
    overview:Refresh()
    return overview
end

-- The shown recent entries, optionally only those of one tab.
local function recentRows(moduleID)
    local rows = {}
    for _, card in ipairs(refreshOverview().recent) do
        if card:IsShown() and (not moduleID or card.row.entry.moduleID == moduleID) then
            rows[#rows + 1] = card.row
        end
    end
    return rows
end

helpers.test("The Fieldbook always opens on the overview with the latest entries of all tabs", function()
    for index = 1, 7 do
        ns.bestiaryDB.npcs[7000 + index] =
            { name = "NPC " .. index, sightings = 100 + index, firstSeen = 4000000000 + index, maps = {} }
        ns.itemsDB.items[8000 + index] = { n = "Fund " .. index, q = 2, f = 500 + index, s = 4000000000 - index }
    end
    ns.Services.Notes.Create({ title = "Neue Notiz" })
    mock.Fire("NEW_MOUNT_ADDED", 1)
    mock.Fire("NEW_PET_ADDED", "BattlePet-0-0001")
    mock.Fire("NEW_RECIPE_LEARNED", 9001)

    ns.UI.Book:Select("recipes")
    ns.UI.Book:Close()
    ns.UI.Book:Open()
    mock.RunTimers()
    local shown = mock.Find(frame, function(widget)
        local entry = rawget(widget, "entry")
        return entry ~= nil and entry.key == "creature:7007" and widget:IsShown()
    end)
    helpers.assertTrue(shown ~= nil, "the book shows the overview")

    local rows = recentRows()
    helpers.assertEqual(#rows, 5, "one line")
    helpers.assertEqual(rows[1].entry.target, 7007, "newest entry first")
    helpers.assertEqual(rows[2].entry.target, 7006, "two creatures at most")
    helpers.assertEqual(rows[3].entry.target, 8001, "other kinds follow")
    helpers.assertEqual(rows[3].entry.note, "Gegenstand", "the tooltip names the kind")
    helpers.assertEqual(ns.Services.Recipes.Newest(1)[1].id, 9001, "newest recipe")
end)

helpers.test("Overview tiles count all records and those of today", function()
    local Overview = ns.Services.Overview
    local today = Overview.StartOfDay()
    local total, added = Overview.Count({ { s = today - 1 }, { s = today }, {} }, today, function(record)
        return record.s
    end)
    helpers.assertEqual(total, 3)
    helpers.assertEqual(added, 1, "midnight belongs to today")
    total, added = Overview.Count(nil, today)
    helpers.assertTrue(total == 0 and added == 0, "no store")

    local tile = refreshOverview().tiles[1]
    local count = ns.Services.Bestiary.Count("mob") + ns.Services.Bestiary.Count("npc")
    helpers.assertEqual(tile.total:GetText(), tostring(count), "mobs and npcs")
    helpers.assertTrue(tile.added:GetText() ~= "", "new creatures")
    tile.button.__scripts.OnClick(tile.button)
    helpers.assertTrue(ns.UI.Book:IsOpen(), "tile opens its tab")
end)

helpers.test("Tiles with new entries list the newest first until the tab is opened", function()
    local filters, recipes = ns.db.filters, ns.recipesDB.recipes
    local creatures, npcs = ns.bestiaryDB.mobs, ns.bestiaryDB.npcs
    ns.bestiaryDB.npcs = {}
    ns.recipesDB.recipes = {
        [1] = { n = "Alt", p = "Kochkunst", s = 10 },
        [2] = { n = "Neu", p = "Schmiedekunst", s = time() },
    }
    ns.bestiaryDB.mobs = {
        [1] = { name = "Alt", firstSeen = 10 },
        [2] = { name = "Neu", firstSeen = time() },
    }
    local status = filters.recipesStatus
    filters.recipesStatus = "learned"

    local book = ns.UI.Book
    local selected
    local select = book.Select
    book.Select = function(self, ...)
        selected = { ... }
        return select(self, ...)
    end
    local function click(index)
        local tile = refreshOverview().tiles[index]
        tile.button.__scripts.OnClick(tile.button)
    end

    local view = ns.Modules.RecipesBrowser.Build(CreateFrame("Frame"))
    view:ShowNewest(true)
    view:Refresh()
    helpers.assertEqual(#view.scroll.data, 2, "neither groups nor filters hide entries")
    helpers.assertEqual(view.scroll.data[1].text, "Neu", "newest recipe first")
    helpers.assertEqual(filters.recipesStatus, "learned", "the saved filter stays")
    filters.recipesStatus = status
    view:ShowNewest(false)
    view:Refresh()
    helpers.assertTrue(view.scroll.data[1].header, "saved grouping")
    helpers.assertEqual(view.scroll.data[2].text, "Alt", "saved sorting")

    view = ns.Modules.BestiaryBrowser.Build(CreateFrame("Frame"))
    view:ShowNewest(true)
    view:Refresh()
    helpers.assertEqual(view.scroll.data[1].text, "Neu", "newest creature first")
    view:ShowNewest(false)
    view:Refresh()
    helpers.assertEqual(view.scroll.data[1].text, "Alt", "A-Z")

    click(4)
    helpers.assertTrue(selected[1] == "recipes" and selected[3] == true, "new entries today")
    ns.recipesDB.recipes[2].s = 20
    click(4)
    helpers.assertEqual(selected[3], false, "nothing new")

    book.Select = select
    ns.recipesDB.recipes = recipes
    ns.bestiaryDB.mobs, ns.bestiaryDB.npcs = creatures, npcs
end)

helpers.test("The overview shows cards for the current place and any other recorded place", function()
    local charDB, mobs = ns.charDB, ns.bestiaryDB.mobs
    local quests, fishing, gathering = charDB.quests, charDB.fishing, charDB.gathering
    mock.mapNames[2] = "Westfall"
    mobs[8903] = { name = "Schmied", sightings = 3, maps = { [1] = true }, vendor = { stock = "" } }
    mobs[8901] = { name = "Eber", kills = 900, sightings = 900, maps = { [1] = true } }
    mobs[8902] = { name = "Fern", kills = 999, sightings = 999, maps = { [2] = true } }
    charDB.quests = { [8911] = { n = "Hier", l = 5, m = 1, turnins = 0 }, [8912] = { n = "Dort", m = 2, turnins = 0 } }
    charDB.fishing = { ["1:See"] = { mapID = 1, subzone = "See", catches = 4, firstSeen = 1 } }
    charDB.gathering = {
        ["1:A"] = { mapID = 1, subzone = "A", sources = { ["herbalism:5"] = { name = "Kraut", count = 2 } } },
        ["1:B"] = {
            mapID = 1,
            subzone = "B",
            sources = {
                ["herbalism:5"] = { name = "Kraut", count = 3, loot = "765:3" },
                ["skinning:7"] = { name = "Eber", count = 2, loot = "8921:2" },
                ["skinning:8"] = { name = "Bock", count = 1, loot = "8921:1" },
            },
        },
        ["2:C"] = { mapID = 2, subzone = "C", sources = { ["mining:6"] = { name = "Erz", count = 9 } } },
    }
    mock.activeQuests[8911] = true
    ns.itemsDB.items[765] = { n = "Silberblatt" }
    ns.itemsDB.items[8921] = { n = "Lederrest" }

    local view = refreshOverview()
    local cards
    local function readCards()
        cards = {}
        for _, group in ipairs(view.zone.groups) do
            for _, entry in ipairs(group.entries) do
                cards[entry.key] = entry
            end
        end
    end
    readCards()
    helpers.assertEqual(view.zone.groups[1].entries[1].key, "quest:8911", "open quests first")
    helpers.assertEqual(cards["quest:8911"].note, "Stufe 5  ·  Aktiv", "quest details")
    helpers.assertEqual(view.zone.groups[2].entries[1].key, "creature:8901", "most killed creature next")
    helpers.assertEqual(cards["quest:8911"].badge, "5", "level at the icon")
    helpers.assertEqual(view.zone.groups[2].title, "Kreaturen", "title of the group")
    helpers.assertEqual(cards["creature:8902"], nil, "other place")
    helpers.assertEqual(cards["creature:8903"].subtitle, "Allgemeiner Händler", "merchant")
    helpers.assertEqual(cards["resource:herbalism:5"].subtitle, "5 |4Fund:Funde;  ·  Kraut", "gathers and source")
    helpers.assertEqual(cards["resource:herbalism:5"].text, "Silberblatt", "named after the item")
    local leather = cards["resource:skinning:7"]
    helpers.assertEqual(leather.text, "Lederrest", "one card per item")
    helpers.assertEqual(leather.subtitle, "3 |4Fund:Funde;  ·  2 Quellen", "gathers of all sources")
    helpers.assertTrue(leather.note:find("Bock\nEber", 1, true) ~= nil, "the tooltip names the sources")
    helpers.assertEqual(leather.target, "1:B", "several sources open the place unfiltered")
    helpers.assertEqual(cards["resource:skinning:8"], nil, "no second card")
    helpers.assertEqual(
        cards["resource:herbalism:5"].target,
        "1:B#herbalism:5",
        "opens the best place with only this source"
    )
    helpers.assertEqual(cards["creature:8901"].share, 1, "full bar of the most killed creature")
    helpers.assertTrue(view.zone.groups[1].side and not view.zone.groups[2].side, "quests at the side")
    helpers.assertEqual(cards["resource:mining:6"], nil, "resource of another place")
    helpers.assertEqual(cards["fishing:1:See"].subtitle, "4 |4Fang:Fänge;", "fishing place")
    local summary = view.zoneSummary:GetText()
    helpers.assertTrue(summary:find("1 |4Quest:Quests;", 1, true) ~= nil, "quests of the place")
    helpers.assertTrue(summary:find("2 |4Sammelort:Sammelorte;", 1, true) ~= nil, "gathering places")
    helpers.assertEqual(view.placeMenu:GetText(), "Elwynn Forest", "the menu shows the current place")

    mock.MenuItem("Ort", "Westfall").setSelected("Westfall")
    readCards()
    helpers.assertEqual(view.placeMenu:GetText(), "Westfall", "chosen place")
    helpers.assertTrue(cards["creature:8902"] ~= nil and cards["resource:mining:6"] ~= nil, "its records")
    helpers.assertEqual(cards["creature:8901"], nil, "not those of the current place")
    view:Refresh()
    helpers.assertEqual(view.placeMenu:GetText(), "Westfall", "a refresh keeps the choice")

    mobs[8902], charDB.quests[8912], charDB.gathering["2:C"] = nil, nil, nil
    view:Refresh()
    helpers.assertEqual(view.placeMenu:GetText(), "Elwynn Forest", "back to the current place without records")

    mock.mapNames[2] = nil
    mobs[8903] = nil
    mock.activeQuests[8911] = nil
    ns.itemsDB.items[765], ns.itemsDB.items[8921] = nil, nil
    mobs[8901], mobs[8902] = nil, nil
    charDB.quests, charDB.fishing, charDB.gathering = quests, fishing, gathering
end)

helpers.test("The place menu of the overview groups places by continent", function()
    local mobs = ns.bestiaryDB.mobs
    local continentType, zoneType = Enum.UIMapType.Continent, Enum.UIMapType.Zone
    mock.mapNames[810], mock.mapNames[820] = "Kalimdor", "Eastern Kingdoms"
    mock.mapNames[811], mock.mapNames[812], mock.mapNames[813] = "Durotar", "Dun Morogh", "Nowhere"
    mock.mapInfo[810] = { mapType = continentType }
    mock.mapInfo[820] = { mapType = continentType }
    mock.mapInfo[811] = { mapType = zoneType, parentMapID = 810 }
    mock.mapInfo[812] = { mapType = zoneType, parentMapID = 820 }
    mock.mapInfo[813] = { mapType = zoneType }
    mobs[8921] = { name = "Eber", kills = 1, sightings = 1, maps = { [811] = true } }
    mobs[8922] = { name = "Troll", kills = 1, sightings = 1, maps = { [812] = true } }
    mobs[8923] = { name = "Geist", kills = 1, sightings = 1, maps = { [813] = true } }

    local view = refreshOverview()
    helpers.assertTrue(mock.MenuItem("Ort", "") ~= nil, "the current place stays on top")
    helpers.assertEqual(mock.MenuItem("Ort", "Durotar"), nil, "no flat list")
    helpers.assertTrue(mock.MenuItem("Eastern Kingdoms", "Dun Morogh") ~= nil, "submenu of a continent")
    helpers.assertTrue(mock.MenuItem("Ohne Kontinent", "Nowhere") ~= nil, "places outside any continent")
    mock.MenuItem("Kalimdor", "Durotar").setSelected("Durotar")
    helpers.assertEqual(view.placeMenu:GetText(), "Durotar", "a place from a submenu")

    mobs[8922], mobs[8923] = nil, nil
    view:Refresh()
    helpers.assertEqual(view.placeMenu:GetText(), "Durotar", "the choice stays")
    helpers.assertTrue(mock.MenuItem("Ort", "Durotar") ~= nil, "one continent needs no submenu")

    mobs[8921] = nil
    for _, mapID in ipairs({ 810, 811, 812, 813, 820 }) do
        mock.mapNames[mapID], mock.mapInfo[mapID] = nil, nil
    end
    view:Refresh()
end)

-- Other tabs may use the same key, so look for the selected row itself.
local function selected(key)
    return mock.Find(frame, function(widget)
        local entry = rawget(widget, "entry")
        return entry ~= nil and entry.key == key and widget.selectedTexture:IsShown()
    end) ~= nil
end

-- The button with this text whose window and parents are all shown.
local function visibleButton(text)
    return mock.Find(UIParent, function(widget)
        if widget.__kind ~= "Button" or widget:GetText() ~= text then
            return false
        end

        local node = widget
        while node do
            if not node:IsShown() then
                return false
            end
            node = rawget(node, "__parent")
        end
        return true
    end)
end

local function clickVisible(text)
    local button = visibleButton(text)
    helpers.assertTrue(button ~= nil, "button " .. text)
    button.__scripts.OnClick(button)
end

helpers.test("Overview rows reveal their entry in the matching tab", function()
    local function click(moduleID, target)
        local card = overview.recent[1]
        card:SetEntry({ moduleID = moduleID, target = target })
        card.row.__scripts.OnClick(card.row)
    end

    click("bestiary", 7007)
    helpers.assertTrue(selected("npc:7007"), "npc selected")
    helpers.assertEqual(ns.db.filters.bestiary, "npc", "kind follows the creature")
    click("compendium", 8007)
    helpers.assertTrue(selected("item:8007"), "item selected")
    click("recipes", 9001)
    helpers.assertTrue(selected("recipe:9001"), "recipe selected")

    local noteID = ns.Services.Notes.Newest(1)[1].id
    click("notes", noteID)
    helpers.assertTrue(selected("note:" .. noteID), "note selected")

    -- A filter that hides the entry is cleared.
    ns.UI.Book:Select("collection")
    mock.MenuItem(ns.L["Type"], "tracked").setSelected("tracked")
    click("collection", "mount:1")
    helpers.assertTrue(selected("mount:1"), "mount selected")
    helpers.assertEqual(ns.db.filters.collection, "all", "hiding filter cleared")

    for index = 1, 7 do
        ns.bestiaryDB.npcs[7000 + index] = nil
        ns.itemsDB.items[8000 + index] = nil
    end
    ns.db.filters.bestiary = "mob"
end)

helpers.test("Detail rows open the linked entry in its tab", function()
    local mobs = ns.bestiaryDB.mobs
    mobs[8001] = { name = "Aal", kills = 2, loot = "12345:1,99999:1", firstSeen = 1, sightings = 1, maps = {} }
    ns.itemsDB.items[12345] = ns.itemsDB.items[12345] or { n = "Test Item", f = 1, s = 1 }
    ns.itemsDB.items[777] = nil
    ns.recipesDB.recipes[9001] = { n = "Friedenstrank", o = 12345, r = "777:2" }
    ns.DataChanged()

    local function click(list, key)
        for _, row in ipairs(list.data) do
            if row.key == key then
                list.onSelect(row)
                return row
            end
        end
        error("no detail row " .. key)
    end

    local compendium = ns.Modules.CompendiumDetail.Build(frame)
    compendium:SetEntry({ id = 12345, name = "Test Item" })
    click(compendium.sources, "drop:8001")
    helpers.assertTrue(selected("mob:8001"), "drop opens the creature")

    local bestiary = ns.Modules.BestiaryDetail.Build(frame)
    bestiary:SetEntry({ kind = "mob", id = 8001, kills = 2, loot = mobs[8001].loot })
    click(bestiary.links, "loot:12345")
    helpers.assertTrue(selected("item:12345"), "loot opens the item")
    helpers.assertEqual(click(bestiary.links, "loot:99999").target, nil, "unrecorded item is no link")

    local recipes = ns.Modules.RecipesDetail.Build(frame)
    recipes:SetEntry({
        id = 9001,
        name = "Friedenstrank",
        outputID = 12345,
        reagents = "777:2",
        recipe = ns.recipesDB.recipes[9001],
    })
    local reagent = click(recipes.items, "reagent:777")
    helpers.assertEqual(reagent.value, "x2", "reagent amount")
    helpers.assertEqual(reagent.target, nil, "unrecorded reagent is no link")
    helpers.assertEqual(reagent.unknown, true, "unrecorded reagent is greyed out")
    helpers.assertEqual(recipes.items.data[2].unknown, false, "recorded result is not greyed out")

    ns.UI.Book:Select("compendium", 8001)
    helpers.assertTrue(not selected("item:12345"), "selection cleared")
    click(recipes.items, "result:12345")
    helpers.assertTrue(selected("item:12345"), "result opens the item")

    mobs[8001] = nil
    compendium.panel:Hide()
    bestiary.panel:Hide()
    recipes.panel:Hide()
    ns.DataChanged()
end)

helpers.test("Browse lists collapse and expand all groups with one button", function()
    ns.itemsDB.items[8301] = { n = "Alt", q = 2, f = 1, s = 1 }
    ns.itemsDB.items[8302] = { n = "Neu", q = 3, f = 1, s = 1 }
    local previous = ns.db.filters.compendiumGroup
    local host = CreateFrame("Frame", nil, frame)

    ns.db.filters.compendiumGroup = "none"
    local flat = ns.Modules.CompendiumBrowser.Build(host)
    flat:Rebuild()
    helpers.assertEqual(flat.scroll.groupToggle.__enabled, false, "no groups, nothing to toggle")

    ns.db.filters.compendiumGroup = "quality"
    local view = ns.Modules.CompendiumBrowser.Build(host)
    view:Rebuild()
    local toggle = view.scroll.groupToggle
    local expandedRows = #view.scroll.data
    local groupCount = #view.scroll.data.groupKeys
    helpers.assertTrue(groupCount >= 2, "several groups")
    helpers.assertEqual(toggle.__enabled, true, "button enabled")

    toggle.__scripts.OnClick(toggle)
    helpers.assertEqual(#view.scroll.data, groupCount, "only headers are left")
    view.scroll.onSelect(view.scroll.data[1])
    helpers.assertEqual(toggle:GetText(), "-", "an open group can be collapsed again")
    toggle.__scripts.OnClick(toggle)
    toggle.__scripts.OnClick(toggle)
    helpers.assertEqual(#view.scroll.data, expandedRows, "all groups are open again")

    ns.db.filters.compendiumGroup = previous
    ns.itemsDB.items[8301], ns.itemsDB.items[8302] = nil, nil
    host:Hide()
    ns.DataChanged()
end)

helpers.test("Quest items, quest starters and needed ordinary items are told apart", function()
    local QuestItems = ns.Services.QuestItems
    local items = ns.itemsDB.items
    for itemID, name in pairs({ [8401] = "Amulett", [8402] = "Brief", [8403] = "Wollstoff", [8404] = "Leinen" }) do
        for _, scope in ipairs(ns.recordScopes) do
            scope.items.items[itemID] = { n = name, f = 1, s = 1 }
        end
    end
    mock.itemClasses[8401] = 12

    helpers.assertEqual(QuestItems.Kind(8401), "item", "quest item by class")
    helpers.assertEqual(QuestItems.Kind(8403), nil, "ordinary item")

    mock.SetLoot({
        {
            link = "|cffffffff|Hitem:8402|h[Brief]|h|r",
            name = "Brief",
            quality = 1,
            questID = 55,
            sources = { "Creature-0-1-0-0-8400-0000000084", 1 },
        },
        {
            link = "|cffffffff|Hitem:8404|h[Leinen]|h|r",
            name = "Leinen",
            quality = 1,
            isQuestItem = true,
            sources = { "Creature-0-1-0-0-8400-0000000084", 1 },
        },
    })
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})
    helpers.assertEqual(QuestItems.Kind(8402), "starts", "loot window names a quest that is not active")
    helpers.assertEqual(QuestItems.Kind(8404), "needed", "flagged ordinary item is no quest item")

    mock.questLog = {
        { isHeader = true, questID = 0 },
        {
            questID = 56,
            objectives = {
                { type = "item", text = "3/10 Wollstoff", numRequired = 10 },
                { type = "monster", text = "0/5 Leinen", numRequired = 5 },
            },
        },
        { questID = 57, objectives = { { type = "item", text = "Wollstoff: 0/4", numRequired = 4 } } },
    }
    mock.Fire("QUEST_LOG_UPDATE")
    mock.RunTimers()
    helpers.assertEqual(items[8403].u, "56:10,57:4", "both objective formats match by name")
    helpers.assertEqual(items[8404].u, nil, "only item objectives count")
    helpers.assertEqual(QuestItems.Kind(8403), "needed")

    -- Finding a known or new item again picks up what is known by now.
    items[8403].u = nil
    items[8403].n = nil
    ns.Services.Items.Record(8403, "Wollstoff", 2, 1)
    mock.RunTimers()
    helpers.assertEqual(items[8403].u, "56:10,57:4", "new name is matched without a quest log change")
    helpers.assertEqual(items[8403].q, 2, "quality refreshed")
    mock.SetLoot({
        {
            link = "|cffffffff|Hitem:8403|h[Wollstoff]|h|r",
            name = "Wollstoff",
            quality = 1,
            questID = 59,
            sources = { "Creature-0-1-0-0-8400-0000000085", 1 },
        },
    })
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})
    helpers.assertEqual(items[8403].b, 59, "known item learns the quest it starts")
    for _, scope in ipairs(ns.recordScopes) do
        scope.items.items[8403].b = nil
    end

    mock.questLog = {}
    local previousQuest = mock.quest
    mock.quest = { questID = 58, choices = {}, rewards = {}, required = { { itemID = 8404, count = 6 } } }
    mock.Fire("QUEST_PROGRESS")
    mock.quest = previousQuest
    helpers.assertEqual(items[8404].u, "58:6", "hand-in window names the item")

    local detail = ns.Modules.CompendiumDetail.Build(frame)
    detail:SetEntry({ id = 8403, name = "Wollstoff" })
    local needed
    for _, row in ipairs(detail.sources.data) do
        needed = row.key == "need:56" and row or needed
    end
    helpers.assertEqual(needed and needed.value, "x10", "detail lists the quest with the amount")

    local bestiary = ns.Modules.BestiaryDetail.Build(frame)
    bestiary:SetEntry({ kind = "mob", id = 8400, kills = 100, loot = "8401:70,8403:70" })
    for _, row in ipairs(bestiary.links.data) do
        if row.itemID == 8401 then
            helpers.assertEqual(row.questKind, "item", "loot row is marked")
            helpers.assertEqual(row.valueColor, nil, "quest item chance has no reliability")
        elseif row.itemID then
            helpers.assertEqual(row.questKind, "needed", "needed item is marked")
            helpers.assertTrue(row.valueColor ~= nil, "ordinary item keeps its reliability")
        end
    end

    for _, scope in ipairs(ns.recordScopes) do
        for itemID = 8401, 8404 do
            scope.items.items[itemID] = nil
        end
        scope.bestiary.mobs[8400] = nil
    end
    mock.itemClasses = {}
    detail.panel:Hide()
    bestiary.panel:Hide()
    ns.DataChanged()
end)

helpers.test("Looted money is counted per creature with the amount that arrives", function()
    local function moneyOf(creatureID)
        local mob = ns.Services.Bestiary.Get("mob", creatureID)
        return mob and mob.money
    end
    local function open(...)
        mock.SetLoot({ { money = true, sources = { ... } } })
        mock.Fire("LOOT_OPENED")
        mock.SetLoot({})
    end
    local function receive(copper)
        mock.money = mock.money + copper
        mock.Fire("PLAYER_MONEY")
    end

    open("Creature-0-1-0-0-8501-0000000851", 100, "Creature-0-1-0-0-8502-0000000852", 50)
    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 8501).kills, 1, "money-only corpse is a kill")
    helpers.assertEqual(moneyOf(8501), nil, "nothing counts before it arrives")
    receive(76)
    helpers.assertEqual(moneyOf(8501), 50, "group share split by corpse")
    helpers.assertEqual(moneyOf(8502), 26, "parts add up to the received money")
    receive(500)
    helpers.assertEqual(moneyOf(8501), 50, "other income does not count")

    open("Creature-0-1-0-0-8501-0000000853", 30)
    mock.Fire("LOOT_CLOSED")
    receive(30)
    helpers.assertEqual(moneyOf(8501), 80, "money may arrive after closing and adds up")

    open("Creature-0-1-0-0-8501-0000000854", 30)
    mock.Fire("LOOT_CLOSED")
    mock.RunTimers()
    receive(999)
    helpers.assertEqual(moneyOf(8501), 80, "late income is ignored")

    local Bestiary = ns.Services.Bestiary
    helpers.assertEqual(Bestiary.AverageMoney(Bestiary.Get("mob", 8501)), 27, "80 copper from three kills")
    ns.bestiaryDB.mobs[8503] = { name = "Alt", kills = 100, sightings = 1, maps = {} }
    Bestiary.RecordKill(8503)
    Bestiary.AddMoney(8503, 40)
    helpers.assertEqual(Bestiary.AverageMoney(Bestiary.Get("mob", 8503)), 40, "older kills do not lower the average")

    for _, scope in ipairs(ns.recordScopes) do
        for creatureID = 8501, 8503 do
            scope.bestiary.mobs[creatureID] = nil
        end
    end
    ns.DataChanged()
end)

helpers.test("Bestiary sorts by average money and filters creatures with money", function()
    local mobs = ns.bestiaryDB.mobs
    mobs[8601] = { name = "Arm", kills = 10, moneyKills = 10, money = 50, sightings = 1, maps = {} }
    mobs[8602] = { name = "Reich", kills = 2, moneyKills = 2, money = 40, sightings = 1, maps = {} }
    mobs[8603] = { name = "Aal", kills = 1, sightings = 1, maps = {} }
    local filters = ns.db.filters
    local previousKind = filters.bestiary
    filters.bestiary = "mob"

    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.BestiaryBrowser.Build(host)
    local function position(creatureID)
        for index, row in ipairs(view.scroll.data) do
            if row.creatureID == creatureID then
                return index, row.value
            end
        end
    end

    mock.MenuItem(ns.L["Sort"], "average_money").setSelected("average_money")
    local rich, richValue = position(8602)
    local poor = position(8601)
    local none, noneValue = position(8603)
    helpers.assertTrue(rich < poor and poor < none, "highest average first, no money last")
    helpers.assertEqual(richValue, "20c", "list shows the average")
    helpers.assertEqual(noneValue, "-")
    helpers.assertEqual(filters.bestiarySort, "average_money", "sorting is saved")

    mock.MenuItem(ns.L["Status"], "money").setSelected("money")
    helpers.assertEqual(position(8603), nil, "filter hides creatures without money")
    helpers.assertTrue(position(8601) ~= nil, "creature with money stays")

    mock.MenuItem(ns.L["Status"], "all").setSelected("all")
    mock.MenuItem(ns.L["Sort"], "name").setSelected("name")
    helpers.assertTrue(position(8603) < position(8601), "back to names")

    for creatureID = 8601, 8603 do
        mobs[creatureID] = nil
    end
    filters.bestiary = previousKind
    host:Hide()
    ns.DataChanged()
end)

helpers.test("Creature details show aligned facts and short dates", function()
    local detail = ns.Modules.BestiaryDetail.Build(frame)
    local now = time()
    detail:SetEntry({
        kind = "mob",
        id = 1,
        levelMin = 7,
        levelMax = 8,
        classification = "normal",
        money = 7,
        moneyKills = 2,
        firstSeen = 86400,
        lastSeen = now,
        lastSeenBy = "Anna Muster",
    })

    local facts, yield, history = detail.head.groups[1].rows, detail.head.groups[2].rows, detail.head.groups[3].rows
    helpers.assertEqual(facts[1].label:GetText(), "Stufe")
    helpers.assertEqual(facts[1].value:GetText(), "7-8")
    helpers.assertEqual(facts[3].label:GetText(), "Kills")
    helpers.assertEqual(facts[3].value:GetText(), "0", "kills")
    helpers.assertEqual(yield[1].value:GetText(), "7c", "coins")
    helpers.assertEqual(yield[2].value:GetText(), "4c", "average per kill")
    helpers.assertEqual(history[1].value:GetText(), ns.Util.FormatTime(86400), "old dates stay complete")
    local lastSeen = history[2].value:GetText()
    helpers.assertTrue(lastSeen:find("Heute " .. date("%H:%M", now), 1, true) == 1, "today by name")
    helpers.assertTrue(lastSeen:find("Anna Muster", 1, true) ~= nil, "character")

    detail:SetEntry({ kind = "npc", id = 2, firstSeen = now })
    helpers.assertEqual(facts[1].value:GetText(), "Unbekannt", "no question mark")
    helpers.assertEqual(yield[1].value:GetText(), "", "unused rows are cleared")
    helpers.assertFalse(detail.head.groups[2].frame:IsShown(), "no yield, no heading")
    detail:SetEntry({ kind = "mob", id = 3, maps = { [1] = true, [2] = true } })
    helpers.assertEqual(history[1].label:GetText(), "Zonen: 2", "zones belong to the history")
    local opened = {}
    local select = ns.UI.Book.Select
    ns.UI.Book.Select = function(_, moduleID, target)
        opened[#opened + 1] = moduleID .. ":" .. target
    end
    history[1].button.__scripts.OnClick(history[1].button)
    helpers.assertEqual(#opened, 0, "several zones open a menu")
    mock.ContextMenu()[ns.Compat.MapName(2)].run()
    helpers.assertEqual(opened[1], "dashboard:" .. ns.Compat.MapName(2), "chosen zone")
    detail:SetEntry({ kind = "mob", id = 3, maps = { [1] = true } })
    history[1].button.__scripts.OnClick(history[1].button)
    helpers.assertEqual(opened[2], "dashboard:" .. ns.Compat.MapName(1), "one zone opens at once")
    ns.UI.Book.Select = select
    detail:SetEntry({ kind = "mob", id = 3, firstSeen = now })
    helpers.assertFalse(history[1].button:IsShown(), "other facts are not clickable")
    helpers.assertTrue(detail.head.groups[3].frame:IsShown(), "history")
    detail.panel:Hide()
end)

helpers.test("Heads of details place their groups by width and content", function()
    local panel = CreateFrame("Frame", nil, frame)
    panel:SetWidth(779)
    local head = ns.Widgets.CreateDetailHead(panel, { "One", "Two", "Three" })
    helpers.assertEqual(head.name:GetText(), "Nichts ausgewählt", "empty at first")
    local accent = ns.UI.Theme.colors.accent
    head:SetRecord("Record", accent, { { "a", "1" } }, { { "b", "2" } }, { { "c", "3" } })
    helpers.assertEqual(head.groups[1].width, 250, "two columns")
    helpers.assertEqual(head.groups[3].width, 2 * 250 + 22, "the third is as wide as both")
    local both = head.frame:GetHeight()

    head:SetRecord("Record", accent, { { "a", "1" } }, nil, { { "c", "3" } })
    helpers.assertFalse(head.groups[2].frame:IsShown(), "an empty group is hidden")
    helpers.assertEqual(head.groups[1].width, 400, "one group alone is wider")
    helpers.assertEqual(head.frame:GetHeight(), both, "same rows, same height")

    panel:SetWidth(340)
    head:SetRecord("Record", accent, { { "a", "1" } }, { { "b", "2" } }, { { "c", "3" } })
    helpers.assertTrue(head.frame:GetHeight() > both, "stacked in a narrow panel")
    panel:Hide()
end)

helpers.test("The groups of creature facts stack in a narrow panel", function()
    local detail = ns.Modules.BestiaryDetail.Build(frame)
    local function show(width)
        detail.panel:SetWidth(width)
        detail:SetEntry({ kind = "mob", id = 1, kills = 2, money = 7, moneyKills = 2, lootValue = 4, valueKills = 2 })
        return detail.head.groups[1].frame, detail.head.groups[2].frame
    end

    local creature, yield = show(773)
    helpers.assertEqual(creature:GetWidth(), 250, "wide columns")
    -- Texts are 100 pixels high in the tests, with 4 pixels below them.
    helpers.assertEqual(yield:GetHeight(), 16 + 5 + 4 * 104, "wrapped values make rows higher")
    local wide = detail.head.frame:GetHeight()
    creature = show(420)
    helpers.assertEqual(creature:GetWidth(), 420 - 32 - 140 - 14, "stacked groups take the room")
    helpers.assertEqual(detail.head.groups[3].frame:GetWidth(), 420 - 32, "the history takes the full width")
    helpers.assertTrue(detail.head.frame:GetHeight() > wide, "the head grows")
    detail:SetEntry(nil)
    helpers.assertFalse(creature:IsShown(), "empty")
    detail.panel:Hide()
end)

local function rowIn(list, key)
    for _, row in ipairs(list.data) do
        if row.key == key then
            return row
        end
    end

    return nil
end

helpers.test("Places are stored once and refined by precise ones", function()
    local Locations = ns.Services.Locations
    local record = {}
    Locations.Add(record, { mapID = 1, x = 450, y = 670 }, false)
    Locations.Add(record, { mapID = 1, x = 455, y = 675 }, false)
    helpers.assertEqual(record.spots, "1:450:670", "a known place is not added again")
    Locations.Add(record, { mapID = 1, x = 455, y = 675 }, true)
    helpers.assertEqual(record.spots, "1:455:675", "a precise spot replaces the rough one")
    Locations.Add(record, { mapID = 2, x = 455, y = 675 }, false)
    helpers.assertEqual(#Locations.Decode(record.spots), 2, "another map is another place")
    helpers.assertEqual(Locations.Format({ x = 455, y = 675 }), "45.5, 67.5")

    Locations.Add(record, { mapID = 1, x = 480, y = 670 }, false)
    helpers.assertEqual(#Locations.Decode(record.spots), 2, "a place within the radius is merged")

    for index = 1, 32 do
        Locations.Add(record, { mapID = 3, x = index * 31, y = 10 }, true)
    end
    local spots = Locations.Decode(record.spots)
    helpers.assertEqual(#spots, 32, "each map keeps its own places")
    helpers.assertEqual(spots[1].mapID, 1, "a full map does not push out another")
    helpers.assertEqual(spots[3].x, 93, "a full map drops its oldest place")

    Locations.Add(record, { mapID = 3, x = 500, y = 500 }, false)
    helpers.assertEqual(#Locations.Decode(record.spots), 32, "a full map takes no rough place")

    mock.playerPosition = nil
    helpers.assertEqual(Locations.Here(), nil, "no position in a dungeon")
    mock.playerPosition = { 0.451, 0.672 }
end)

helpers.test("Places stored under older rules are brought in line with the current ones", function()
    local Locations = ns.Services.Locations
    -- 23 apart: kept under the old radius of 20, within the radius of 30.
    local record = { spots = "2521:527:794,2521:516:774,1:100:100,1:1200:5" }
    helpers.assertTrue(Locations.Normalize(record), "changed")
    helpers.assertEqual(record.spots, "2521:516:774,1:100:100", "the newer of two near places wins")
    helpers.assertFalse(Locations.Normalize(record), "a second run changes nothing")

    local parts = {}
    for index = 1, 32 do
        parts[index] = "3:" .. index * 31 .. ":10"
    end
    parts[#parts + 1] = "4:500:500"
    record.spots = table.concat(parts, ",")
    Locations.Normalize(record)
    local spots = Locations.Decode(record.spots)
    helpers.assertEqual(#spots, 31, "30 places per map and another map")
    helpers.assertEqual(spots[1].x, 3 * 31, "a full map keeps its newest places")
    helpers.assertEqual(spots[31].mapID, 4, "order stays oldest first")

    record.spots = "1:2000:2000"
    Locations.Normalize(record)
    helpers.assertEqual(record.spots, nil, "no valid place left")

    Locations.Add(record, { mapID = 1, x = 500, y = 500 }, false)
    Locations.Add(record, { mapID = 1, x = 520, y = 520 }, false)
    Locations.Add(record, { mapID = 1, x = 520, y = 520 }, true)
    helpers.assertEqual(record.spots, "1:520:520", "Locations.Add leaves no near places")
end)

helpers.test("Places open the world map with pins and set waypoints", function()
    ns.UI.Book:Open("bestiary")
    local spots = {
        { mapID = 1, x = 100, y = 200, label = "Eber", kind = "mining", icon = 4711 },
        { mapID = 1, x = 300, y = 400, label = "Eber" },
        { mapID = 2, x = 500, y = 500, label = "Eber" },
    }

    local function visiblePins()
        local pins = {}
        for _, child in ipairs(mock.mapCanvas.__children) do
            if child:IsShown() then
                pins[#pins + 1] = child
            end
        end
        return pins
    end

    mock.inCombat = true
    ns.UI.MapPins.Show(spots)
    helpers.assertFalse(WorldMapFrame:IsShown(), "no map during combat")
    mock.inCombat = false

    ns.UI.MapPins.Show(spots, spots[2])
    helpers.assertEqual(mock.worldMapID, 1, "map of the chosen place")
    helpers.assertFalse(ns.UI.Book:IsOpen(), "the book steps aside")
    local pins = visiblePins()
    helpers.assertEqual(#pins, 2, "only pins of the shown map")
    helpers.assertEqual(pins[1].spot, spots[1])
    helpers.assertEqual(pins[1].icon:GetTexture(), 4711, "icon of the item")
    helpers.assertEqual(pins[2].icon:GetTexture(), ns.Constants.pins.item.icon, "default icon")
    helpers.assertTrue(pins[2]:GetWidth() > pins[1]:GetWidth(), "the chosen pin is larger")

    local slider = mock.Find(mock.named.ForeverFieldbookOptionsPanel, function(widget)
        return rawget(widget, "onValueChanged") ~= nil
    end)
    slider:SetValue(32)
    helpers.assertEqual(ns.db.options.pinSize, 32, "size is stored")
    helpers.assertEqual(pins[1]:GetWidth(), 32, "an open map follows the option")
    helpers.assertEqual(pins[2]:GetWidth(), 40, "the chosen pin stays larger")
    slider:SetValue(22)
    pins[1].__scripts.OnClick(pins[1])
    helpers.assertEqual(mock.waypoint.x, 0.1, "a pin sets the waypoint")
    helpers.assertEqual(pins[1]:GetWidth(), 30, "the clicked pin grows")
    helpers.assertEqual(pins[2]:GetWidth(), 22, "the previous one shrinks")
    helpers.assertEqual(mock.waypointTracked, true)

    mock.worldMapID = 2
    mock.hooks.OnMapChanged()
    helpers.assertEqual(#visiblePins(), 1, "pins follow the map")

    WorldMapFrame:Hide()
    helpers.assertTrue(ns.UI.Book:IsOpen(), "the book returns")
    helpers.assertEqual(#visiblePins(), 0, "pins are gone")
    WorldMapFrame:Show()
    helpers.assertTrue(ns.UI.Book:IsOpen(), "opening the map by hand changes nothing")
    WorldMapFrame:Hide()

    helpers.assertFalse(ns.Services.Locations.SetWaypoint({ mapID = 99, x = 1, y = 1 }), "map without waypoints")
end)

helpers.test("Waypoints use TomTom when it is installed and turned on", function()
    local Locations = ns.Services.Locations
    local panel = mock.named.ForeverFieldbookOptionsPanel
    local check = mock.FindCheckBoxByText(panel, "TomTom-Pfeil verwenden")
    ns.UI.Options:Open()
    helpers.assertFalse(check:IsEnabled(), "gray without TomTom")
    mock.waypoint = nil
    Locations.SetWaypoint({ mapID = 1, x = 100, y = 200 }, "Eber")
    helpers.assertEqual(mock.waypoint.x, 0.1, "the map pin is the fallback")

    local waypoints = { own = true }
    _G.TomTom = {
        AddWaypoint = function(_, mapID, x, y, options)
            local uid = { mapID, x, y, title = options.title, options = options }
            waypoints[uid] = true
            return uid
        end,
        RemoveWaypoint = function(_, uid)
            waypoints[uid] = nil
        end,
        IsValidWaypoint = function(_, uid)
            return waypoints[uid] == true
        end,
    }
    local function current()
        local found
        for uid in pairs(waypoints) do
            if type(uid) == "table" then
                helpers.assertEqual(found, nil, "only one waypoint of the Fieldbook")
                found = uid
            end
        end
        return found
    end

    ns.UI.Options:Open()
    helpers.assertTrue(check:IsEnabled(), "usable with TomTom")
    mock.waypoint = nil
    helpers.assertTrue(Locations.SetWaypoint({ mapID = 1, x = 100, y = 200 }, "Eber"))
    helpers.assertTrue(Locations.SetWaypoint({ mapID = 99, x = 300, y = 400 }, "Wolf"))
    local uid = current()
    helpers.assertEqual(uid.title, "Wolf", "the newest place")
    helpers.assertEqual(uid[2], 0.3, "position")
    helpers.assertTrue(uid.options.crazy, "arrow")
    helpers.assertTrue(waypoints.own, "other waypoints stay")
    helpers.assertEqual(mock.waypoint, nil, "no second map pin")

    ns.db.options.useTomTom = false
    Locations.SetWaypoint({ mapID = 1, x = 500, y = 200 }, "Eber")
    helpers.assertEqual(mock.waypoint.x, 0.5, "turned off")
    ns.db.options.useTomTom = true
    _G.TomTom = nil
    mock.RunTimers()
end)

helpers.test("Loot is valued per kill and sorts the bestiary", function()
    local Bestiary = ns.Services.Bestiary
    mock.items[8701] = { name = "Eberzahn", link = "|Hitem:8701|h[Eberzahn]|h", quality = 1, sellPrice = 25 }
    for corpse = 1, 2 do
        mock.SetLoot({
            {
                link = mock.items[8701].link,
                name = "Eberzahn",
                quality = 1,
                sources = { "Creature-0-1-0-0-8700-000000870" .. corpse, corpse },
            },
        })
        mock.Fire("LOOT_OPENED")
    end
    mock.SetLoot({})
    mock.RunTimers()

    local mob = Bestiary.Find(8700)
    helpers.assertEqual(mob.lootValue, 75, "three items of 25 copper")
    helpers.assertEqual(Bestiary.AverageLootValue(mob), 38, "two kills")
    helpers.assertEqual(Bestiary.TotalValue(mob), 38, "without money")
    helpers.assertEqual(mob.spots, "1:451:672", "looted here")
    mob.money, mob.moneyKills = 20, 2
    helpers.assertEqual(Bestiary.TotalValue(mob), 48, "money and loot")

    local previous = ns.db.filters.bestiarySort
    ns.db.filters.bestiarySort = "total_value"
    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.BestiaryBrowser.Build(host)
    view:Reveal(8700)
    helpers.assertEqual(view.scroll.data[1].value, "48c", "most valuable first")
    local facts = {}
    for _, row in ipairs(view.detail.head.groups[2].rows) do
        facts[row.label:GetText()] = row.value:GetText()
    end
    helpers.assertEqual(facts["Beute pro Kill"], "38c")
    helpers.assertEqual(facts["Zusammen"], "48c")
    view.detail:SetEntry({ kind = "mob", id = 8700, kills = 2, lootValue = 75, valueKills = 2 })
    for _, row in ipairs(view.detail.head.groups[2].rows) do
        helpers.assertTrue(row.label:GetText() ~= "Zusammen", "no sum without money")
    end
    view:Reveal(8700)
    helpers.assertEqual(rowIn(view.detail.links, "spot:1").value, "45.1, 67.2", "place in the detail view")
    helpers.assertTrue(view.detail.buttons.map.__enabled, "map button")

    ns.db.filters.bestiarySort = previous
    host:Hide()
end)

helpers.test("The back button returns to the previous entries", function()
    local Book = ns.UI.Book
    ns.itemsDB.items[8701] = ns.itemsDB.items[8701] or { n = "Eberzahn", f = 1, s = 1 }
    Book:Open("bestiary")
    local back = mock.FindButtonByText(frame, "Zurück")
    helpers.assertEqual(back.__enabled, false, "nothing to go back to")

    Book:Select("bestiary", 8700)
    Book:Select("compendium", 8701)
    Book:Select("compendium")
    helpers.assertEqual(back.__enabled, true)
    Book:Select("notes")

    back.__scripts.OnClick(back)
    helpers.assertTrue(selected("item:8701"), "item again")
    back.__scripts.OnClick(back)
    helpers.assertTrue(selected("mob:8700"), "creature again")
    back.__scripts.OnClick(back)
    helpers.assertEqual(back.__enabled, false, "history is used up")
    Book:Back()
end)

helpers.test("Offered, accepted and finished quests fill the quest tab", function()
    local Quests = ns.Services.Quests
    local previousGUID = UnitGUID
    _G.UnitGUID = function(unit)
        if unit == "questnpc" then
            return "Creature-0-1-0-0-8800-0000000088"
        end
        return previousGUID(unit)
    end

    local previousQuest = mock.quest
    mock.quest = {
        questID = 880,
        title = "Eberplage",
        text = "Die Eber fressen unsere Ernte, Anna.",
        choices = {},
        rewards = {},
    }
    mock.questLineInfo[880] = { questLineID = 88, questLineName = "Ärger mit Ebern" }
    mock.questLineQuests[88] = { 879, 880 }
    mock.Fire("QUEST_DETAIL", 0)
    helpers.assertEqual(Quests.Title(880), "Eberplage")
    helpers.assertEqual(Quests.Get(880).g, 8800, "starter")
    helpers.assertEqual(Quests.Status(880), "open", "offered only")

    mock.activeQuests[880] = true
    mock.questLog = {
        {
            questID = 880,
            title = "Eberplage",
            level = 7,
            objectives = { { type = "item", text = "0/3 Eberzahn", numRequired = 3 } },
        },
    }
    mock.Fire("QUEST_ACCEPTED", 880)
    mock.Fire("QUEST_LOG_UPDATE")
    mock.RunTimers()
    helpers.assertEqual(Quests.Status(880), "active")
    helpers.assertEqual(Quests.Get(880).l, 7, "level from the log")
    helpers.assertTrue(Quests.Get(880).o[1].item, "an item objective is marked")
    Quests.Get(880).o[1].item = nil
    mock.Fire("QUEST_LOG_UPDATE")
    mock.RunTimers()
    helpers.assertTrue(Quests.Get(880).o[1].item, "older objectives are read again")

    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.QuestsBrowser.Build(host)
    view:Reveal(880)
    local links = view.detail.links
    helpers.assertEqual(view.detail.head.groups[1].rows[1].value:GetText(), "Aktiv")
    helpers.assertEqual(rowIn(links, "creature:8800").target, 8800, "starter opens the creature")
    helpers.assertEqual(rowIn(links, "objective:1").value, "x3")
    helpers.assertEqual(rowIn(links, "item:8701").value, "x3", "needed item from the compendium")
    helpers.assertTrue(rowIn(links, "spot:1") ~= nil, "place of the starter")
    helpers.assertEqual(rowIn(links, "text:d").passage, "Die Eber fressen unsere Ernte, Anna.", "stored text")
    helpers.assertTrue(rowIn(links, "text:d").onClick ~= nil, "a click opens the text")
    local lineFact
    for _, fact in ipairs(view.detail.head.groups[1].rows) do
        if fact.value:GetText() == "Ärger mit Ebern" then
            lineFact = fact
        end
    end
    helpers.assertTrue(lineFact ~= nil, "quest line")

    -- With Spoken the quest is read aloud, without it the button stays hidden.
    helpers.assertFalse(view.detail.speak:IsShown(), "no Spoken")
    local played
    _G.Spoken = {
        IsCompatible = function()
            return true
        end,
        HasStory = function(_, kind, id)
            return kind == "quest" and id == 880
        end,
        GetNowPlaying = function()
            return nil
        end,
        PlayStory = function(_, kind, id)
            played = kind .. ":" .. id
            return true
        end,
        IsPlayingStory = function(_, kind, id)
            return played == kind .. ":" .. id
        end,
        StopStory = function()
            played = nil
            return true
        end,
    }
    view:Reveal(880)
    helpers.assertTrue(view.detail.speak:IsShown(), "Spoken tells the quest")
    view.detail.speak.__scripts.OnClick(view.detail.speak)
    helpers.assertEqual(played, "quest:880")
    helpers.assertEqual(view.detail.speak:GetText(), "Stopp")
    view.detail.speak.__scripts.OnClick(view.detail.speak)
    helpers.assertEqual(played, nil, "stopped")
    _G.Spoken = nil
    view:Reveal(880)

    -- An objective that names the result of a recorded recipe opens the recipe.
    helpers.assertEqual(rowIn(links, "objective:1").target, nil, "no recipe yet")
    local recipes, known = ns.recipesDB.recipes, ns.characterDB.meta.recipesKnown
    recipes[9880] = { n = "Zahnkette", p = "Schmiedekunst", o = 8701, r = "", s = 1 }
    recipes[9881] = { n = "Eberzahn", p = "Schmiedekunst", r = "", s = 1 }
    known[9880] = true
    ns.DataChanged()
    view:Reveal(880)
    local objective = rowIn(links, "objective:1")
    helpers.assertEqual(objective.moduleID, "recipes", "objective links the recipe")
    helpers.assertEqual(objective.target, 9880, "the learned one before one only seen")
    helpers.assertEqual(objective.text, "Eberzahn", "keeps the objective text")
    helpers.assertEqual(objective.value, "x3", "and its count")
    recipes[9880], recipes[9881], known[9880] = nil, nil, nil
    ns.DataChanged()

    mock.quest.rewards = { { name = "Eberzahn", count = 2, quality = 1, itemID = 8701 } }
    mock.Fire("QUEST_COMPLETE")
    mock.Fire("QUEST_TURNED_IN", 880)
    mock.activeQuests[880] = nil
    mock.questLog = {}
    mock.RunTimers()
    helpers.assertEqual(Quests.Status(880), "done")
    local completed = Quests.Count("done")
    Quests.Get(880).turnins = 0
    ns.DataChanged()
    helpers.assertEqual(Quests.Count("done"), completed - 1, "only completed quests count")
    Quests.Get(880).turnins = 1
    ns.DataChanged()
    ns.UI.Book:Refresh()
    local footer = completed .. " abgeschlossene Quests"
    helpers.assertTrue(mock.Find(frame, function(widget)
        local text = rawget(widget, "__text")
        return type(text) == "string" and text:find(footer, 1, true) ~= nil
    end) ~= nil, "footer names the completed quests")
    helpers.assertEqual(Quests.Get(880).e, 8800, "ender")
    view:Refresh()
    helpers.assertTrue(rowIn(links, "group:questdetail:rewards") ~= nil, "rewards")

    for _, group in ipairs({ "zone", "status" }) do
        ns.db.filters.questsGroup = group
        local grouped = ns.Modules.QuestsBrowser.Build(CreateFrame("Frame", nil, host))
        grouped:Rebuild()
        helpers.assertTrue(grouped.scroll.data[1].header, "grouped by " .. group)
    end
    ns.db.filters.questsGroup = "none"

    local bestiary = ns.Modules.BestiaryDetail.Build(host)
    bestiary:SetEntry({ kind = "npc", id = 8800, name = "Waldwolf" })
    helpers.assertEqual(rowIn(bestiary.links, "quest:880").text, "Eberplage", "creature lists its quest")

    _G.UnitGUID = previousGUID
    mock.quest = previousQuest
    wipe(mock.questLineInfo)
    wipe(mock.questLineQuests)
    host:Hide()
end)

helpers.test("The search covers every tab", function()
    ns.Services.Notes.Create({ title = "Wo der Eber wohnt" })
    ns.UI.Book:Select("search")
    local host = CreateFrame("Frame", nil, frame)
    local page = ns.Modules.SearchPage.Build(host)

    page:SetQuery("e")
    helpers.assertEqual(#page.results.data, 0, "too short")
    local clear = page.search.clear
    helpers.assertTrue(clear:IsShown(), "text can be cleared")
    clear.__scripts.OnClick(clear)
    helpers.assertEqual(page.search:GetText(), "", "search cleared")
    helpers.assertFalse(clear:IsShown(), "nothing left to clear")
    page:SetQuery("eber")
    local results = page.results
    helpers.assertTrue(rowIn(results, "group:search:notes") ~= nil, "notes")
    helpers.assertEqual(rowIn(results, "item:8701").moduleID, "compendium")
    helpers.assertEqual(rowIn(results, "quest:880").moduleID, "quests")
    page:SetQuery("waldwolf")
    helpers.assertTrue(rowIn(results, "creature:8800") ~= nil, "creatures")
    page:SetQuery("test mount")
    helpers.assertTrue(rowIn(results, "collection:mount:1") ~= nil, "collection")
    page:SetQuery("friedens")
    helpers.assertTrue(rowIn(results, "recipe:9001") ~= nil, "recipes")

    for index = 1, 60 do
        ns.itemsDB.items[880000 + index] = { n = "Massenware " .. index, f = 1, s = 1 }
    end
    page:SetQuery("massenware")
    helpers.assertEqual(#results.data, 51, "long groups are cut")
    helpers.assertTrue(results.data[1].text:find("60", 1, true) ~= nil, "but keep their count")
    for index = 1, 60 do
        ns.itemsDB.items[880000 + index] = nil
    end

    page:SetQuery("eber")
    results.onSelect(rowIn(results, "quest:880"))
    helpers.assertTrue(selected("quest:880"), "a result opens its tab")
    host:Hide()
end)

helpers.test("Notes can be linked to a record and unlinked", function()
    local Notes = ns.Services.Notes
    ns.UI.Book:Open("quests")
    ns.UI.Book:Select("quests", 880)
    local host = CreateFrame("Frame", nil, frame)
    local detail = ns.Modules.QuestsDetail.Build(host)
    detail:SetQuest(880)
    detail.buttons.note.__scripts.OnClick(detail.buttons.note)
    helpers.assertEqual(#Notes.ForRecord("quests", 880), 0, "stored only when saved")
    clickVisible("Speichern")

    local noteID = Notes.ForRecord("quests", 880)[1]
    helpers.assertEqual(Notes.Get(noteID).title, "Eberplage", "title of the record")
    helpers.assertTrue(selected("note:" .. noteID), "the note opens")
    detail:SetQuest(880)
    helpers.assertEqual(rowIn(detail.links, "note:" .. noteID).target, noteID, "the record lists the note")

    local editor = ns.Modules.NotesEditor.Build(host)
    editor:SetNote(noteID)
    helpers.assertTrue(editor.link:IsShown(), "linked record")
    editor.link.__scripts.OnClick(editor.link)
    helpers.assertTrue(selected("quest:880"), "the link opens the record")
    editor.unlinkButton.__scripts.OnClick(editor.unlinkButton)
    helpers.assertFalse(editor.link:IsShown(), "unlinked")
    helpers.assertEqual(#Notes.ForRecord("quests", 880), 1, "linked until saved")
    editor:Save()
    helpers.assertEqual(#Notes.ForRecord("quests", 880), 0)

    Notes.Delete(noteID)
    host:Hide()
    mock.RunTimers()
end)

helpers.test("The language option is stored and asks for a reload", function()
    local reloads = 0
    _G.ReloadUI = function()
        reloads = reloads + 1
    end
    helpers.assertEqual(ns.db.options.language, "auto", "client language by default")

    local item = mock.MenuItem("Sprache", "enUS")
    helpers.assertTrue(item ~= nil, "English offered")
    helpers.assertTrue(mock.MenuItem("Sprache", "auto").isSelected("auto"), "auto chosen")
    item.setSelected("enUS")
    helpers.assertEqual(ns.db.options.language, "enUS", "choice stored")
    helpers.assertTrue(mock.AcceptPopup(), "reload asked")
    helpers.assertEqual(reloads, 1, "interface reloaded")
    helpers.assertEqual(ns.L["Notes"], "Notizen", "texts change only after the reload")

    ns.db.options.language = "auto"
    _G.ReloadUI = nil
end)

helpers.test("Options panel registers with Settings and toggles options", function()
    ns.UI.Options:Open()
    helpers.assertEqual(mock.Settings.opened, 1)
    helpers.assertTrue(mock.named.ForeverFieldbookOptionsPanel:IsShown())

    local main = mock.named.ForeverFieldbookOptionsPanel
    local debugPanel = mock.named.ForeverFieldbookDebugPanel
    helpers.assertEqual(mock.FindCheckBoxByText(main, "Debugmodus"), nil, "debug options left the main page")
    helpers.assertTrue(mock.FindCheckBoxByText(debugPanel, "Debugmodus") ~= nil, "debug mode on its page")
    helpers.assertTrue(mock.FindCheckBoxByText(debugPanel, "Zeitmessung") ~= nil, "timing on the debug page")
    helpers.assertTrue(mock.FindButtonByText(main, "Debug") ~= nil, "button to the debug page")

    local showIDs = mock.FindCheckBoxByText(debugPanel, "IDs anzeigen")
    helpers.assertTrue(showIDs ~= nil, "show IDs checkbox")

    showIDs:SetChecked(true)
    showIDs.__scripts.OnClick(showIDs)
    helpers.assertEqual(ns.db.options.showIDs, true)
end)

-- The row of a data set on the options page "Data".
local function dataRow(setID)
    return mock.Find(mock.named.ForeverFieldbookDataPanel, function(widget)
        local set = rawget(widget, "set")
        return set ~= nil and set.id == setID
    end)
end

-- Clicks a button that opens Widgets.ConfirmChoice and returns the dialog.
local function openChoice(button)
    local original = ns.Widgets.ConfirmChoice
    local dialog
    ns.Widgets.ConfirmChoice = function(options)
        dialog = original(options)
        return dialog
    end
    button.__scripts.OnClick(button)
    ns.Widgets.ConfirmChoice = original
    return dialog
end

helpers.test("The data page chooses the mode whose data it uses", function()
    local panel = mock.named.ForeverFieldbookDataPanel
    local account = mock.FindCheckBoxByText(panel, "Account-Modus")
    local character = mock.FindCheckBoxByText(panel, "Charakter-Modus")
    helpers.assertTrue(account ~= nil and character ~= nil, "both modes offered")

    local displayed = ns.dataMode
    character.__scripts.OnClick(character)
    helpers.assertEqual(ns.Services.Backup.Mode(), "character")
    helpers.assertTrue(character:GetChecked() and not account:GetChecked(), "one choice at a time")
    helpers.assertEqual(ns.dataMode, displayed, "the shown mode stays")

    account.__scripts.OnClick(account)
    helpers.assertEqual(ns.Services.Backup.Mode(), "account")
    ns.Services.Backup.SetMode(nil)
end)

helpers.test("Bestiary reset keeps the account data intact", function()
    local row = dataRow("bestiary")
    helpers.assertTrue(row ~= nil, "bestiary row on the data page")
    local dialog = openChoice(row.reset)
    helpers.assertTrue(dialog ~= nil and dialog:IsShown(), "bestiary reset confirmation")
    helpers.assertTrue(dialog.check:IsShown(), "choice of the other mode")
    dialog.accept.__scripts.OnClick(dialog.accept)
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Bestiary.Count("mob"), 0)
    helpers.assertEqual(ns.Services.Bestiary.Count("npc"), 0)
    helpers.assertEqual(row.count:GetText(), "0", "count of the row")
    helpers.assertTrue(ns.Services.Notes.Create({ title = "bleibt" }) ~= nil)
end)

helpers.test("Data page exports a set, imports it back and thins out old notes", function()
    local Backup = ns.Services.Backup
    local notes = ns.charDB.notes
    wipe(notes)
    ns.charDB.nextNoteID = 1
    local old = ns.Services.Notes.Create({ title = "alt" })
    notes[old].updated = time() - 200 * 86400
    ns.Services.Notes.Create({ title = "neu" })

    local row = dataRow("notes")
    local export = row.export
    export.__scripts.OnClick(export)
    local box = mock.Find(UIParent, function(widget)
        return widget.__kind == "EditBox" and (widget:GetText() or ""):sub(1, 5) == "FFB1:"
    end)
    helpers.assertTrue(box ~= nil, "export text shown")
    local packed = box:GetText()

    local purge = openChoice(row.purge)
    helpers.assertEqual(purge.days:GetText(), "90", "default days")
    helpers.assertEqual(purge.preview:GetText(), "Einträge in diesem Modus, die gelöscht werden: 1.", "preview")
    purge.accept.__scripts.OnClick(purge.accept)
    helpers.assertEqual(ns.Services.Notes.Count(), 1, "old note deleted")

    local inspected = Backup.Inspect(packed)
    helpers.assertEqual(inspected.counts.notes, 2, "two notes in the export")
    helpers.assertEqual(Backup.Import(inspected, { "notes" }, "merge"), 1, "only the missing note is added")
    helpers.assertEqual(ns.Services.Notes.Count(), 2, "notes after the import")
end)

helpers.test("The library lists an opened writing and shows its pages", function()
    mock.OpenBook("Buch des Testes", { "Seite eins", "Seite zwei" })
    mock.RunTimers()
    mock.CloseBook()

    ns.UI.Book:Select("books")
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Books.Count(), 1, "writing recorded")
    local key = ns.Services.Books.KeyOf("Buch des Testes", "Seite eins")
    local row = mock.FindRowByKey(frame, key)
    helpers.assertTrue(row ~= nil, "library row")
    row.__scripts.OnClick(row)
    mock.RunTimers()

    local texts = {}
    for index = 1, #mock.frames do
        local widget = mock.frames[index]
        if widget:IsShown() then
            texts[widget:GetText() or ""] = true
        end
    end
    helpers.assertTrue(texts["Seite eins"], "first page shown")
    helpers.assertTrue(texts["Seite zwei"], "second page shown below")
    helpers.assertTrue(texts["Seite 2 von 2"], "page number between them")

    local view = ns.Widgets.CreatePageView(frame)
    view:SetPages({ "a", "b", "c" })
    helpers.assertEqual(view:CurrentPage(), 1, "starts at the first page")
    view.scroll:SetVerticalScroll(view.pages[3].top)
    helpers.assertEqual(view:CurrentPage(), 3, "page at the upper edge")
end)

helpers.test("The library shows where a writing was found on the map", function()
    local position = mock.playerPosition
    mock.playerPosition = { 0.25, 0.5 }
    mock.OpenBook("Wegweiser", { "Nach Goldhain" })
    mock.RunTimers()
    mock.CloseBook()
    mock.playerPosition = position

    ns.UI.Book:Select("books")
    mock.RunTimers()
    local row = mock.FindRowByKey(frame, ns.Services.Books.KeyOf("Wegweiser", "Nach Goldhain"))
    row.__scripts.OnClick(row)
    mock.RunTimers()

    local button = mock.FindButtonByText(frame, "Auf Karte zeigen")
    helpers.assertTrue(button ~= nil and button:IsShown(), "map button below the origin")
    button.__scripts.OnClick(button)
    helpers.assertTrue(WorldMapFrame:IsShown(), "the map opens")
    helpers.assertEqual(mock.worldMapID, 1, "map of the place")
    WorldMapFrame:Hide()
    ns.UI.Book:Select("books")
end)

helpers.test("Full reset clears the data of the chosen mode and keeps the options", function()
    ns.db.options.showIDs = true
    local resetButton = mock.FindButtonByText(mock.named.ForeverFieldbookDataPanel, "Alle Daten zurücksetzen")
    helpers.assertTrue(resetButton ~= nil, "full reset button")
    local dialog = openChoice(resetButton)
    helpers.assertTrue(dialog ~= nil and dialog:IsShown(), "full reset confirmation")
    helpers.assertTrue(dialog.check:IsShown(), "choice of the other mode")
    dialog.accept.__scripts.OnClick(dialog.accept)
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Notes.Count(), 0, "notes")
    helpers.assertEqual(ns.Services.Bestiary.Count("mob"), 0, "bestiary")
    helpers.assertEqual(ns.Services.Books.Count(), 0, "library")
    helpers.assertEqual(ns.Services.Items.Count(), 0, "items")
    helpers.assertEqual(ns.Services.Collection.IsTracked(12345), false, "tracked items")
    helpers.assertEqual(ns.db.options.showIDs, true, "options kept")
    ns.db.options.showIDs = false
end)

helpers.test("Secret values are filtered by the compat layer", function()
    local marker = {}
    local originalSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == marker
    end

    helpers.assertEqual(ns.Compat.Boolean(marker), nil, "secret boolean")
    helpers.assertFalse(ns.Compat.IsSecret("plain"), "plain value")

    local originalMountUp = _G.C_Map.GetBestMapForUnit
    _G.C_Map.GetBestMapForUnit = function()
        return marker
    end
    helpers.assertEqual(ns.Compat.CurrentMapID(), nil, "secret map id")
    _G.C_Map.GetBestMapForUnit = originalMountUp

    local originalMapInfo = _G.C_Map.GetMapInfo
    _G.C_Map.GetMapInfo = function()
        return { mapID = 1, name = marker }
    end
    helpers.assertEqual(ns.Compat.MapName(987654), nil, "secret map name")
    _G.C_Map.GetMapInfo = originalMapInfo

    local originalExists = _G.UnitExists
    _G.UnitExists = function()
        return marker
    end
    helpers.assertEqual(ns.Compat.UnitIdentity("target"), nil, "secret unit identity")
    _G.UnitExists = originalExists

    local originalItemInfo = _G.C_Item.GetItemInfo
    _G.C_Item.GetItemInfo = function()
        return marker
    end
    helpers.assertEqual(ns.Compat.ItemInfo(12345), nil, "secret item name")
    _G.C_Item.GetItemInfo = originalItemInfo

    _G.issecretvalue = originalSecret
end)

helpers.test("Fishing records places with catch chances and links them everywhere", function()
    local function fish(castID, ...)
        local slots = {}
        for index = 1, select("#", ...) do
            local itemID = select(index, ...)
            slots[index] = {
                link = "|Hitem:" .. itemID .. "|h[Fisch " .. itemID .. "]|h",
                name = "Fisch " .. itemID,
                quality = 1,
                sources = { "GameObject-0-1-0-0-35591-" .. castID, 1 },
            }
        end
        mock.SetLoot(slots)
        mock.Fire("LOOT_OPENED")
        mock.RunTimers()
    end

    local position = mock.playerPosition
    mock.playerPosition = { 0.25, 0.5 }
    ns.Services.Loot.RememberObject("Schwimmer")
    fish("00A0", 6100)
    helpers.assertEqual(next(ns.charDB.fishing), nil, "other objects are no catch")

    mock.isFishing = true
    mock.subZone = "Kristallsee"
    fish("00A1", 6101)
    helpers.assertEqual(ns.Services.Fishing.Get("1:Kristallsee").skillMin, nil, "fishing not learned")
    mock.fishingSkill = 40
    mock.Fire("LOOT_CLOSED")
    fish("00A2", 6101, 6102, 6101)
    fish("00A2", 6101, 6102, 6101)
    mock.fishingSkill = 45
    mock.Fire("LOOT_CLOSED")
    fish("00A2", 6101)
    mock.subZone = ""
    fish("00A4", 6102)
    mock.Fire("LOOT_CLOSED")
    mock.RunTimers()
    mock.isFishing = false

    for _, scope in ipairs(ns.recordScopes) do
        local place = scope.bundle.fishing["1:Kristallsee"]
        helpers.assertEqual(place.catches, 3, "a window counts once, casts into the same school each")
        helpers.assertEqual(place.loot, "6101:3,6102:1", "an item counts once per catch")
        helpers.assertEqual(place.skillMin .. "-" .. place.skillMax, "40-45", "skill range")
        helpers.assertEqual(place.spots, "1:250:500", "place on the map")
    end
    helpers.assertEqual(ns.Services.Fishing.Title(ns.Services.Fishing.Get("1:")), "Elwynn Forest", "zone as title")
    helpers.assertEqual(ns.itemsDB.items[6100].o, "Schwimmer", "gathered items keep their source")
    helpers.assertEqual(ns.itemsDB.items[6101].o, nil, "the bobber is no source")

    ns.UI.Book:Open("fishing")
    ns.UI.Book:Select("fishing", "1:Kristallsee")
    helpers.assertTrue(selected("fishing:1:Kristallsee"), "place selected")

    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.FishingBrowser.Build(host)
    view:Reveal("1:Kristallsee")
    local row = rowIn(view.detail.links, "item:6102")
    helpers.assertEqual(row.value, "33.3%", "catch chance")
    helpers.assertTrue(row.note:find("In 1 von 3 Fängen", 1, true) ~= nil, "sample")
    helpers.assertEqual(view.detail.head.groups[2].rows[1].value:GetText(), "45 / 150 (+5)", "own skill")
    view.search:SetText("kristall")
    view:Rebuild()
    helpers.assertEqual(#view.scroll.data, 2, "zone header and one place")
    view.search:SetText("")

    local item = ns.Modules.CompendiumDetail.Build(host)
    item:SetEntry({ id = 6102, name = "Fisch 6102", found = 2 })
    helpers.assertEqual(rowIn(item.sources, "fishing:1:").value, "100.0%", "best place in the items tab")
    helpers.assertEqual(rowIn(item.sources, "fishing:1:Kristallsee").moduleID, "fishing")

    local page = ns.Modules.SearchPage.Build(host)
    page:SetQuery("fisch 6101")
    helpers.assertTrue(rowIn(page.results, "fishing:1:Kristallsee") ~= nil, "search by fish")

    helpers.assertEqual(#ns.Services.Fishing.Newest(5), 2, "newest places")

    local link = ns.Services.Notes.LinkKey("fishing", "1:Kristallsee")
    helpers.assertEqual(ns.Widgets.LinkRows.ForLink(link).target, "1:Kristallsee", "linked note")

    host:Hide()
    mock.playerPosition = position
    mock.fishingSkill = nil
end)

helpers.test("Gathering records places with positions and links them everywhere", function()
    local Gathering = ns.Services.Gathering
    local HERB, VEIN = "GameObject-0-1-0-0-1617-00000000A1", "GameObject-0-1-0-0-1731-00000000B1"
    local CORPSE = "Creature-0-1-0-0-1234-0000000991"
    mock.spellNames =
        { [2366] = "Kräutersammeln", [2368] = "Kräutersammeln", [2575] = "Bergbau", [8613] = "Kürschnern" }

    local casts = 0
    local function cast(spellID, target)
        casts = casts + 1
        mock.Fire("UNIT_SPELLCAST_SENT", "player", target, "Cast-" .. casts, spellID)
        return "Cast-" .. casts
    end
    local function loot(guid, ...)
        local slots = {}
        for index = 1, select("#", ...) do
            local itemID = select(index, ...)
            slots[index] = {
                link = "|Hitem:" .. itemID .. "|h[Fund " .. itemID .. "]|h",
                name = "Fund " .. itemID,
                quality = 1,
                sources = { guid, 1 },
            }
        end
        mock.SetLoot(slots)
        mock.Fire("LOOT_OPENED")
        mock.Fire("LOOT_CLOSED")
        mock.RunTimers()
    end

    local position = mock.playerPosition
    mock.playerPosition = { 0.25, 0.5 }
    mock.subZone = "Kristallsee"

    loot("GameObject-0-1-0-0-50-00000000D1", 6200)
    loot(CORPSE, 6201, 6204)
    cast(1000, "Waldwolf")
    loot("GameObject-0-1-0-0-50-00000000D2", 6200)
    mock.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", cast(2366, "Friedensblume"), 2366)
    loot("GameObject-0-1-0-0-50-00000000D3", 6200)
    mock.Fire("UNIT_SPELLCAST_SENT", "party1", "Friedensblume", "Cast-x", 2366)
    loot("GameObject-0-1-0-0-50-00000000D4", 6200)
    cast(2366, "Friedensblume")
    mock.isFishing = true
    loot("GameObject-0-1-0-0-35591-00000000D5", 6200)
    mock.isFishing = false
    Gathering.TakePending()
    local originalSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == "geheim"
    end
    mock.Fire("UNIT_SPELLCAST_SENT", "player", "geheim", "geheim", 2366)
    _G.issecretvalue = originalSecret
    loot("GameObject-0-1-0-0-50-00000000D6", 6200)
    helpers.assertEqual(next(ns.charDB.gathering), nil, "chests, loot, fishing and stopped casts are no gather")

    -- A failing other spell does not stop the gather, and any rank counts.
    cast(2368, "Friedensblume")
    mock.Fire("UNIT_SPELLCAST_FAILED", "player", "Cast-other", 1000)
    loot(HERB, 6202, 6203, 6202)
    loot(HERB, 6202, 6203)
    mock.playerPosition = { 0.75, 0.5 }
    cast(2366, "Friedensblume")
    loot("GameObject-0-1-0-0-1617-00000000A2", 6202)
    -- Every tap of a vein counts. Without a target the last hover names it.
    ns.Services.Loot.RememberObject("Kupfervorkommen")
    cast(2575, "")
    loot(VEIN, 6205)
    cast(2575, "")
    loot(VEIN, 6205)
    cast(8613, "Waldwolf")
    loot(CORPSE, 6204)

    for _, scope in ipairs(ns.recordScopes) do
        local place = scope.bundle.gathering["1:Kristallsee"]
        helpers.assertEqual(place.gathers, 5, "gathers")
        local herb, vein = place.sources["herbalism:1617"], place.sources["mining:1731"]
        helpers.assertEqual(herb.name, "Friedensblume", "name from the spell")
        helpers.assertEqual(herb.loot, "6202:2,6203:1", "an item counts once per gather")
        helpers.assertEqual(herb.spots, "1:250:500,1:750:500", "every position")
        helpers.assertEqual(herb.skillMin, 1, "skill")
        helpers.assertEqual(vein.name, "Kupfervorkommen", "name from the hover")
        helpers.assertEqual(vein.count, 2, "two taps of one vein")
        helpers.assertEqual(vein.skillMin, nil, "mining not learned")
        helpers.assertEqual(place.sources["skinning:1234"].loot, "6204:1", "a looted corpse can be skinned")
    end

    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.GatheringBrowser.Build(host)
    view:Reveal("1:Kristallsee")
    local links = view.detail.links
    helpers.assertEqual(rowIn(links, "group:gatheringdetail:resources").text, "Rohstoffe: 4", "items gathered")
    helpers.assertEqual(rowIn(links, "item:6202").value, "2 |4Fund:Funde;", "gathers of the item")
    local herbRow = rowIn(links, "herbalism:1617:6202")
    helpers.assertEqual(herbRow.text .. ", " .. herbRow.aside, "Friedensblume, Fertigkeit 1", "source of the item")
    helpers.assertEqual(rowIn(links, "herbalism:1617:6203").value, "50.0%", "chance per source")
    local named = {}
    for _, row in ipairs(links.data) do
        if row.spot then
            helpers.assertTrue(ns.Constants.pins[row.spot.kind] ~= nil, "pin style")
            named[#named + 1] = row.text .. " " .. row.value
        end
    end
    helpers.assertEqual(
        table.concat(named, "; "),
        "Friedensblume 25.0, 50.0; Friedensblume 75.0, 50.0; Kupfervorkommen 75.0, 50.0; Waldwolf 75.0, 50.0",
        "positions name their source"
    )
    -- A resource card of the overview opens the place with only that source.
    view:Reveal(ns.Services.Gathering.SourceTarget("1:Kristallsee", "mining:1731"))
    helpers.assertEqual(view.selectedKey, "1:Kristallsee", "place of the source")
    helpers.assertTrue(rowIn(links, "mining:1731:6205") ~= nil, "the chosen source")
    helpers.assertEqual(rowIn(links, "herbalism:1617:6202"), nil, "no other source")
    helpers.assertEqual(rowIn(links, "group:gatheringdetail:locations").text, "Fundorte: 1", "only its locations")
    view.scroll.onSelect(rowIn(view.scroll, "gathering:1:Kristallsee"))
    helpers.assertTrue(rowIn(links, "herbalism:1617:6202") ~= nil, "a click shows all sources")
    view.search:SetText("kupfer")
    view:Rebuild()
    helpers.assertEqual(#view.scroll.data, 2, "zone header and one place")
    view.search:SetText("")

    ns.db.filters.gatheringKind = "mining"
    local filtered = ns.Modules.GatheringBrowser.Build(host)
    filtered:Refresh()
    helpers.assertEqual(
        rowIn(filtered.scroll, "gathering:1:Kristallsee").value,
        "2 |4Fund:Funde;",
        "gathers of the profession"
    )
    ns.db.filters.gatheringKind = "all"

    ns.db.filters.gatheringGroup = "resource"
    local grouped = ns.Modules.GatheringBrowser.Build(host)
    grouped:Refresh()
    helpers.assertEqual(#grouped.scroll.data, 8, "the place below each of its four items")
    helpers.assertTrue(rowIn(grouped.scroll, "group:gathering:resource:6204") ~= nil, "header of an item")
    grouped.search:SetText(ns.Services.Items.Name(6205))
    grouped:Rebuild()
    helpers.assertEqual(#grouped.scroll.data, 2, "a search for an item lists only that item")
    ns.db.filters.gatheringGroup = "zone"

    local item = ns.Modules.CompendiumDetail.Build(host)
    item:SetEntry({ id = 6203, name = "Fund 6203", found = 1 })
    helpers.assertEqual(rowIn(item.sources, "gathering:1:Kristallsee").value, "50.0%", "items tab")
    local page = ns.Modules.SearchPage.Build(host)
    page:SetQuery("friedensblume")
    helpers.assertTrue(rowIn(page.results, "gathering:1:Kristallsee") ~= nil, "search by source")

    -- Only a card of the overview filters; opening the tab or the place shows all sources.
    local function showsHerb()
        return mock.Find(frame, function(widget)
            local entry = rawget(widget, "entry")
            if entry == nil or entry.key ~= "herbalism:1617:6202" then
                return false
            end

            local node = widget
            while node do
                if not node:IsShown() then
                    return false
                end
                node = rawget(node, "__parent")
            end
            return true
        end) ~= nil
    end
    host:Hide()
    local filteredTarget = ns.Services.Gathering.SourceTarget("1:Kristallsee", "mining:1731")
    ns.UI.Book:Select("gathering", filteredTarget)
    helpers.assertTrue(not showsHerb(), "filtered from the overview")
    ns.UI.Book:Select("dashboard")
    ns.UI.Book:Select("gathering")
    helpers.assertTrue(showsHerb(), "opening the tab normally shows all sources")
    ns.UI.Book:Select("gathering", filteredTarget)
    ns.UI.Book:Select("gathering", "1:Kristallsee")
    helpers.assertTrue(showsHerb(), "opening the place shows all sources")
    host:Show()
    SlashCmdList.FOREVERFIELDBOOK("resources")
    ns.UI.Book:Select("gathering", "1:Kristallsee")
    helpers.assertTrue(selected("gathering:1:Kristallsee"), "place selected")
    helpers.assertEqual(#ns.Services.Gathering.Newest(5), 1, "newest places")
    local link = ns.Services.Notes.LinkKey("gathering", "1:Kristallsee")
    helpers.assertEqual(ns.Widgets.LinkRows.ForLink(link).target, "1:Kristallsee", "linked note")

    host:Hide()
    mock.playerPosition = position
    mock.subZone = ""
    mock.spellNames = {}
end)

helpers.test("Retail names players by realm", function()
    mock.WithRetailNames(function()
        local retail = helpers.newNamespace()
        helpers.loadFile("Core/Compat.lua", retail)
        local Compat = retail.Compat
        mock.players.target = { guid = "Player-1-000000E1", name = "Emil" }
        mock.players.party1 = { guid = "Player-2-000000F1", name = "Frida", surname = "Fremdland" }

        helpers.assertEqual(Compat.PlayerUnit("target").name, "Emil", "own realm")
        helpers.assertEqual(Compat.PlayerUnit("party1").name, "Frida-Fremdland", "other realm")
        helpers.assertEqual(Compat.PlayerByGUID("Player-1-000000E1", "Emil-Heimat").name, "Emil", "chat, own realm")
        helpers.assertEqual(
            Compat.PlayerByGUID("Player-2-000000F1", "Frida-Fremdland").name,
            "Frida-Fremdland",
            "chat, other realm"
        )
    end)
    mock.players.target, mock.players.party1 = nil, nil
end)

helpers.test("Recipes keep only required reagents", function()
    ns.Services.Recipes.Capture()
    helpers.assertEqual(ns.recipesDB.recipes[9001].r, "777:2", "no optional or finishing reagents")
end)

helpers.test("Encounters count interactions with other players", function()
    local Encounters = ns.Services.Encounters
    local berta = {
        guid = "Player-1-000000B1",
        name = "Berta",
        surname = "Blau",
        class = "MAGE",
        race = "Mensch",
        guild = "Nordlicht",
    }
    local carl = { guid = "Player-1-000000C1", name = "Carl", surname = "Rot", class = "PRIEST", race = "Zwerg" }
    local dora = { guid = "Player-1-000000D1", name = "Dora", surname = "Gelb" }
    local pet = { guid = "Creature-0-1-0-0-77-0000000001", name = "Begleiter" }
    local me = UnitGUID("player")
    local players = mock.players

    local function count(guid, kind)
        local entry = Encounters.Get(guid)
        return entry and entry.counts[kind] or 0
    end
    local function roster()
        mock.Fire("GROUP_ROSTER_UPDATE")
        mock.RunTimers()
    end
    local function chat(event, text, name, guid)
        mock.Fire(event, text, name, "", "", "", "", 0, 0, "", 0, 1, guid)
    end
    local function aura(unit, spellID, duration, source, full, harmful)
        mock.Fire("UNIT_AURA", unit, {
            isFullUpdate = full == true,
            addedAuras = {
                { spellId = spellID, duration = duration, sourceUnit = source, isHelpful = not harmful },
            },
        })
    end

    -- Groups
    mock.hooks.AcceptGroup()
    roster()
    mock.grouped = true
    players.party1, players.party2 = berta, pet
    players.party3 = { guid = dora.guid, name = "Unbekannt" }
    roster()
    roster()
    mock.Fire("PLAYER_ENTERING_WORLD", false, true)
    mock.RunTimers()
    helpers.assertEqual(count(berta.guid, "group"), 1, "one group counts once, also after a reload")
    helpers.assertEqual(Encounters.Get(pet.guid), nil, "companions are no players")
    helpers.assertEqual(Encounters.Get(dora.guid), nil, "names that are not loaded wait")
    mock.grouped = false
    roster()
    mock.hooks.InviteUnit("Berta Blau")
    mock.grouped = true
    roster()
    helpers.assertEqual(count(berta.guid, "group"), 2, "a new group counts again")

    -- Groups of layer addons
    local layerStack = "[Interface/AddOns/ForeverLayerSwapCombined/Core.lua]:787: in function <...>"
    players.party3 = nil
    mock.grouped = false
    roster()
    mock.callStack = layerStack
    mock.hooks.AcceptGroup()
    mock.grouped = true
    roster()
    helpers.assertEqual(count(berta.guid, "group"), 2, "groups joined by a layer addon do not count")
    mock.callStack = "[Interface/AddOns/Blizzard_StaticPopup_Game/GameDialogDefs.lua]:1319: in function <...>"
    mock.hooks.InviteUnit("Dora Gelb")
    players.party3 = dora
    roster()
    helpers.assertEqual(Encounters.Get(dora.guid), nil, "own invites do not count in such a group")
    players.party3 = nil
    mock.grouped = false
    roster()
    mock.callStack = layerStack
    mock.hooks.InviteUnit("Berta Blau")
    mock.grouped = true
    roster()
    mock.callStack = ""
    mock.hooks.InviteUnit("Dora Gelb")
    players.party3 = dora
    roster()
    helpers.assertEqual(count(berta.guid, "group"), 2, "groups formed by a layer addon do not count")
    helpers.assertEqual(Encounters.Get(dora.guid), nil, "own invites do not count there either")
    players.party3 = nil
    mock.grouped = false
    mock.hooks.AcceptGroup()
    mock.grouped = true
    roster()
    helpers.assertEqual(count(berta.guid, "group"), 3, "chosen groups count, even right after leaving another")
    mock.callStack = layerStack
    mock.hooks.InviteUnit("Carl-Rot")
    players.party2 = carl
    roster()
    helpers.assertEqual(Encounters.Get(carl.guid), nil, "guests of a layer addon do not count")
    mock.callStack = ""
    players.party2 = nil
    mock.instanceType = "pvp"
    players.party2 = carl
    roster()
    helpers.assertEqual(Encounters.Get(carl.guid), nil, "battlegrounds do not count")
    mock.instanceType = "none"
    mock.grouped = false
    players.party1, players.party2, players.party3 = nil, nil, nil
    roster()

    -- Trade and whispers
    players.NPC = berta
    mock.Fire("TRADE_SHOW")
    players.NPC = nil
    chat("CHAT_MSG_WHISPER", "Geheimtext", "Carl Rot", carl.guid)
    chat("CHAT_MSG_WHISPER_INFORM", "Geheimtext", "Carl Rot", carl.guid)
    chat("CHAT_MSG_WHISPER", "Geheimtext", "Anna Muster", me)
    helpers.assertEqual(count(berta.guid, "trade"), 1, "trade")
    helpers.assertEqual(count(carl.guid, "whisperIn"), 1, "received")
    helpers.assertEqual(count(carl.guid, "whisperOut"), 1, "sent")
    helpers.assertEqual(Encounters.Get(carl.guid).spots, nil, "whispers have no place")
    helpers.assertEqual(Encounters.Get(me), nil, "not the own character")
    for _, value in pairs(Encounters.Get(carl.guid)) do
        helpers.assertFalse(value == "Geheimtext", "no text is stored")
    end

    local originalSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == carl.guid or value == 4242
    end
    chat("CHAT_MSG_WHISPER", "x", "Carl Rot", carl.guid)
    chat("CHAT_MSG_TEXT_EMOTE", "x", "Carl Rot", carl.guid)
    players.target = berta
    aura("target", 4242, 1800, "player")
    _G.issecretvalue = originalSecret
    helpers.assertEqual(count(carl.guid, "whisperIn"), 1, "secret senders are skipped")
    helpers.assertEqual(count(berta.guid, "buffOut"), 0, "secret auras are skipped")

    -- Emotes
    chat("CHAT_MSG_TEXT_EMOTE", "Ihr winkt Berta zu.", "Anna Muster", me)
    helpers.assertEqual(count(berta.guid, "emote"), 1, "own emote at the target")
    players.target = nil
    players.nameplate1, players.nameplate1target = berta, carl
    chat("CHAT_MSG_TEXT_EMOTE", "Berta winkt Carl zu.", "Berta Blau", berta.guid)
    helpers.assertEqual(count(berta.guid, "emote"), 1, "emotes at others do not count")
    players.nameplate1target = { guid = me, name = "Anna" }
    chat("CHAT_MSG_TEXT_EMOTE", "Berta winkt Euch zu.", "Berta Blau", berta.guid)
    helpers.assertEqual(count(berta.guid, "emote"), 2, "emote at the player")
    players.nameplate1, players.nameplate1target = nil, nil
    chat("CHAT_MSG_TEXT_EMOTE", "Carl winkt Euch zu.", "Carl Rot", carl.guid)
    chat("CHAT_MSG_TEXT_EMOTE", "Carl tanzt.", "Carl Rot", carl.guid)
    helpers.assertEqual(count(carl.guid, "emote"), 1, "without a unit the address decides")

    -- Duels
    mock.Fire("DUEL_REQUESTED", "Carl Rot")
    helpers.assertEqual(count(carl.guid, "duel"), 1, "known by name")
    mock.Fire("DUEL_REQUESTED", "Dora Gelb")
    helpers.assertEqual(Encounters.Get(dora.guid), nil, "unknown opponent waits")
    players.mouseover = dora
    mock.Fire("UPDATE_MOUSEOVER_UNIT")
    mock.Fire("UPDATE_MOUSEOVER_UNIT")
    players.mouseover = nil
    helpers.assertEqual(count(dora.guid, "duel"), 1, "opponent resolved once")
    players.target = berta
    mock.hooks.StartDuel("target")
    helpers.assertEqual(count(berta.guid, "duel"), 1, "own request")

    -- Buffs
    aura("target", 1459, 1800, "player")
    players.party1 = berta
    aura("party1", 1459, 1800, "player")
    aura("target", 139, 15, "player")
    aura("target", 465, 0, "player")
    aura("target", 118, 1800, "player", false, true)
    aura("target", 1243, 1800, "player", true)
    aura("target", 1243, 1800, "party1")
    aura("player", 21562, 3600, "party1")
    aura("player", 1459, 1800, "player")
    mock.Fire("UNIT_AURA", "target", { isFullUpdate = false, removedAuraInstanceIDs = { 1 } })
    players.party1, players.target = nil, nil
    mock.RunTimers()

    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.bundle.encounters[berta.guid]
        helpers.assertEqual(entry.buffsOut, "1459:1", "given buffs")
        helpers.assertEqual(entry.buffsIn, "21562:1", "received buffs")
        helpers.assertEqual(entry.name, "Berta Blau", "full name")
        helpers.assertEqual(entry.guild, "Nordlicht", "guild")
        helpers.assertTrue(entry.spots ~= nil, "place")
    end
    helpers.assertEqual(Encounters.Count(Encounters.Get(berta.guid)), 9, "total")

    -- A passing player has no unit token, only the caster GUID of the aura.
    local function passingBuff(instanceID, caster)
        mock.auraCasters[instanceID] = caster
        mock.Fire("UNIT_AURA", "player", {
            isFullUpdate = false,
            addedAuras = { { spellId = 1243, duration = 1800, isHelpful = true, auraInstanceID = instanceID } },
        })
    end
    players.cached = { guid = carl.guid, name = carl.name }
    passingBuff(71, carl.guid)
    passingBuff(72, carl.guid)
    passingBuff(73, pet.guid)
    passingBuff(74, me)
    players.cached = nil
    helpers.assertEqual(count(carl.guid, "buffIn"), 1, "buff from a passing player")
    helpers.assertEqual(Encounters.Get(carl.guid).buffsIn, "1243:1", "spell of the passing player")
    helpers.assertEqual(Encounters.Get(pet.guid), nil, "buffs of creatures do not count")

    -- Views
    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.EncountersBrowser.Build(host)
    view:Reveal(berta.guid)
    helpers.assertEqual(#view.scroll.data, 3, "all players")
    helpers.assertEqual(rowIn(view.detail.links, "spell:1459").text, "Zauber 1459", "buff row")
    helpers.assertEqual(view.detail.head.groups[1].rows[1].value:GetText(), "Magier", "class")
    view.search:SetText("nordlicht")
    view:Rebuild()
    helpers.assertEqual(#view.scroll.data, 1, "search by guild")
    view.search:SetText("")
    mock.MenuItem("Interaktion", "whisper").setSelected("whisper")
    helpers.assertEqual(#view.scroll.data, 1, "filter by interaction")
    helpers.assertEqual(view.scroll.data[1].value, "x2", "count of the filtered kind")
    mock.MenuItem("Interaktion", "all").setSelected("all")
    mock.MenuItem("Gruppieren nach", "class").setSelected("class")
    helpers.assertEqual(#view.scroll.data, 5, "two class groups")
    helpers.assertEqual(view.scroll.data[3].text, "Unbekannte Klasse", "unknown class last")
    mock.MenuItem("Gruppieren nach", "none").setSelected("none")

    local page = ns.Modules.SearchPage.Build(host)
    page:SetQuery("berta")
    helpers.assertTrue(rowIn(page.results, "encounter:" .. berta.guid) ~= nil, "search")
    ns.UI.Book:Open("dashboard")
    helpers.assertEqual(#ns.Services.Encounters.Newest(5), 3, "overview")
    ns.UI.Book:Select("encounters", berta.guid)
    helpers.assertTrue(selected("encounter:" .. berta.guid), "player selected")
    local link = ns.Services.Notes.LinkKey("encounters", berta.guid)
    helpers.assertEqual(ns.Widgets.LinkRows.ForLink(link).target, berta.guid, "linked note")

    GameTooltip.hooks.OnTooltipCleared(GameTooltip)
    GameTooltip.lines = {}
    mock.tooltipCallbacks[2](GameTooltip, { guid = berta.guid })
    helpers.assertEqual(#GameTooltip.lines, 3, "tooltip of a known player")
    helpers.assertTrue(GameTooltip.lines[2]:find("Gruppen: 3, Handel: 1", 1, true) ~= nil, "tooltip summary")
    GameTooltip.hooks.OnTooltipCleared(GameTooltip)

    view.detail.forget.__scripts.OnClick(view.detail.forget)
    mock.AcceptPopup()
    helpers.assertEqual(Encounters.Get(berta.guid), nil, "forgotten")
    mock.RunTimers()
    host:Hide()
end)

helpers.test("Lists place lower headers and higher rows without gaps", function()
    local host = CreateFrame("Frame", nil, frame)
    local list = ns.Widgets.CreateScrollList(host, { rowHeight = 40, selectable = true })
    local rows = {}
    for index = 1, 50 do
        rows[index] = { key = "row:" .. index, text = "Row " .. index, icon = 1, subtitle = "Info" }
    end
    local data = {}
    ns.Widgets.AppendGroups(data, {
        { key = "a", title = "A", rows = { rows[1], rows[2] } },
        { key = "b", title = "B", rows = { unpack(rows, 3) } },
    }, "layouttest:", true)
    list:SetData(data)

    helpers.assertEqual(list.content:GetHeight(), 2 * 26 + 50 * 40, "total height")
    helpers.assertEqual(data[1].value, "2", "header counts its rows")
    local function rowAt(key)
        for _, row in ipairs(list.slots) do
            if row:IsShown() and row.entry.key == key then
                return row
            end
        end
    end
    local slot = list.slots[1]
    helpers.assertEqual(slot:GetHeight(), 26, "header height")
    helpers.assertTrue(slot.headerBar:IsShown() and not slot.icon:IsShown(), "header look")
    helpers.assertEqual(slot.headerIcon:GetAtlas(), "common-button-list-minus", "open group")

    local function scrollTo(position)
        list.scroll:SetVerticalScroll(position)
        list:Refresh()
    end
    -- Header 0-26, rows to 66 and 106, second header to 132.
    local second = rowAt("row:2")
    scrollTo(105)
    helpers.assertEqual(rowAt("row:2"), second, "a visible entry keeps its row")
    helpers.assertEqual(rowAt("row:1"), nil, "entries above are not shown")
    helpers.assertFalse(slot.headerBar:IsShown(), "a reused header becomes a row")
    helpers.assertTrue(slot.icon:IsShown() and slot.subtitle:IsShown(), "row look")
    scrollTo(106)
    helpers.assertEqual(rowAt("row:2"), nil, "next entry exactly at the edge")
    scrollTo(0)
    helpers.assertTrue(slot.entry.header and not slot.subtitle:IsShown(), "a reused row becomes a header")

    scrollTo(list.scroll:GetVerticalScrollRange())
    local last
    for _, row in ipairs(list.slots) do
        if row:IsShown() then
            last = row
        end
    end
    helpers.assertEqual(last.entry.key, "row:50", "the last row is reachable")

    list:SetData({})
    helpers.assertTrue(list.emptyLabel:IsShown() and not slot:IsShown(), "empty list")
    host:Hide()
end)

helpers.test("List rows are cards tinted by color, kind or tab", function()
    local host = CreateFrame("Frame", nil, frame)
    local list = ns.Widgets.CreateScrollList(host, { rowHeight = 40, selectable = true, kind = "bestiary" })
    local blue, red = { 0, 0, 1 }, { 1, 0, 0 }
    list:SetData({
        { key = "header", header = true, text = "Group" },
        { key = "tab", text = "Creature", icon = 1, portrait = 1 },
        { key = "module", text = "Quest", moduleID = "quests" },
        { key = "quality", text = "Item", color = blue },
        { key = "explicit", text = "Card", color = blue, card = red, share = 0.5 },
    })
    local kinds = ns.Constants.kindColors
    local expected = { false, kinds.bestiary, kinds.quests, blue, red }
    for index, color in ipairs(expected) do
        local slot = list.slots[index]
        if color then
            helpers.assertTrue(slot.card.fill:IsShown() and not slot.divider:IsShown(), "card " .. index)
            helpers.assertEqual(slot.card.red, color[1], "red " .. index)
            helpers.assertEqual(slot.card.blue, color[3], "blue " .. index)
        else
            helpers.assertFalse(slot.card, "a header is no card")
        end
        helpers.assertEqual(slot.headerLine:IsShown(), not color, "header line " .. index)
    end
    helpers.assertTrue(list.slots[5].card.share:IsShown(), "share")
    local portrait = list.slots[2]
    helpers.assertTrue(portrait.round and rawget(portrait.icon, "mask") ~= nil, "round portrait")

    list:SetData({
        { key = "header", header = true, text = "Group" },
        { key = "header2", header = true, text = "Next" },
    })
    helpers.assertFalse(portrait.card.fill:IsShown(), "a row reused as header loses its card")
    list:SetData({ { key = "header", header = true, text = "Group" }, { key = "item", text = "Item", icon = 1 } })
    helpers.assertTrue(portrait.card.fill:IsShown(), "and gets it back")
    helpers.assertEqual(rawget(portrait.icon, "mask"), nil, "other icons are square")

    helpers.assertEqual(ns.Widgets.CardColor({ dimmed = true, color = blue }), ns.UI.Theme.colors.dimmed, "dimmed")
    helpers.assertEqual(ns.Widgets.CardColor({ unknown = true, color = blue }), ns.UI.Theme.colors.border, "unknown")
    host:Hide()
end)

helpers.test("Tabs are grouped, fit the smallest window and count new entries", function()
    local tabs = mock.Find(frame, function(widget)
        return rawget(widget, "totalHeight") ~= nil
    end)
    local order = {}
    for index, button in ipairs(tabs.buttons) do
        order[index] = button.moduleID
    end
    helpers.assertEqual(
        table.concat(order, " "),
        "dashboard goals search bestiary quests encounters instances compendium collection gathering fishing recipes crafting books lore notes chronicle"
    )
    -- The smallest window leaves 630 - 58 - 50 pixels.
    helpers.assertTrue(tabs.totalHeight <= 522, "height")

    local bestiary = tabs.buttons[4]
    local mobs = ns.bestiaryDB.mobs
    ns.UI.Book:Select("bestiary")
    ns.UI.Book:Select("dashboard")
    helpers.assertEqual(bestiary.new:GetText(), "", "nothing new after a visit")
    mobs[8951] = { name = "Neu", sightings = 1, firstSeen = os.time() + 60, maps = {} }
    ns.DataChanged()
    ns.UI.Book:Refresh()
    helpers.assertEqual(bestiary.new:GetText(), "+1", "new entry")
    ns.UI.Book:Select("bestiary")
    helpers.assertEqual(bestiary.new:GetText(), "", "the open tab has no number")
    mobs[8951] = nil
end)

helpers.test("Card groups stand in two columns, and a lone column takes the whole width", function()
    local deck = ns.Widgets.CreateCardDeck(CreateFrame("Frame", nil, frame))
    local function group(title, count, side)
        local entries = {}
        for index = 1, count do
            entries[index] = { key = title .. index, text = title, icon = 1, share = 1 / index }
        end
        return { title = title, entries = entries, side = side }
    end
    local function topOf(widget)
        local _, _, _, x, y = widget:GetPoint(1)
        return x, -y
    end

    -- The side column takes 240 of 700 pixels, the main one fits two cards.
    deck.scroll:SetSize(700, 200)
    deck:SetGroups({ group("A", 1, true), group("B", 3), group("C", 2, true), group("D", 1) })
    helpers.assertTrue(deck.shade:IsShown(), "two columns")
    local x, y = topOf(deck.headings[1])
    helpers.assertTrue(x == 460 and y == 0, "side group at the right")
    x, y = topOf(deck.headings[2])
    helpers.assertTrue(x == 0 and y == 0, "main group at the left")
    local _, firstLine = topOf(deck.cards[2])
    x, y = topOf(deck.cards[3])
    helpers.assertTrue(x > 0 and y == firstLine, "second card next to the first")
    x, y = topOf(deck.cards[4])
    helpers.assertTrue(x == 0 and y > firstLine, "third card wraps")
    x = topOf(deck.headings[3])
    helpers.assertEqual(x, 460, "the side column goes on below")
    local _, sideFirst = topOf(deck.cards[5])
    local _, sideSecond = topOf(deck.cards[6])
    helpers.assertTrue(sideSecond > sideFirst, "one card per line at the side")
    x, y = topOf(deck.cards[7])
    helpers.assertEqual(deck.content:GetHeight(), y + deck.cards[7]:GetHeight(), "height of the longer column")
    helpers.assertTrue(
        math.abs(deck.cards[3].bar:GetWidth() * 2 - deck.cards[2].bar:GetWidth()) < 0.01,
        "the bar shows the share"
    )

    deck:SetGroups({ group("E", 3, true) })
    helpers.assertTrue(not deck.shade:IsShown(), "one column")
    x = topOf(deck.headings[1])
    helpers.assertEqual(x, 0, "a lone side group starts at the left")
    x = topOf(deck.cards[3])
    helpers.assertTrue(x > 460, "three cards share the line")
    helpers.assertTrue(not deck.cards[4]:IsShown() and not deck.headings[2]:IsShown(), "unused parts are hidden")

    deck:SetGroups({})
    helpers.assertEqual(deck.content:GetHeight(), 1, "empty")
end)

helpers.test("Creatures show their portrait once the client knows it", function()
    mock.displayIDs[51] = 901
    mock.displayIDs[52] = 902
    local function creature(creatureID)
        local row = ns.Widgets.CreateListRow(frame, 40)
        row:SetEntry({ text = "Creature", icon = "fallback", portrait = creatureID })
        return row
    end

    local boar, unknown, wolf = creature(51), creature(53), creature(52)
    helpers.assertEqual(boar.icon:GetTexture(), "fallback", "placeholder while loading")
    for _ = 1, 40 do
        mock.RunTimers()
    end
    helpers.assertEqual(boar.icon:GetTexture(), "portrait:901")
    helpers.assertEqual(wolf.icon:GetTexture(), "portrait:902")
    helpers.assertEqual(unknown.icon:GetTexture(), "fallback", "never the portrait of another creature")

    local again = creature(51)
    helpers.assertEqual(again.icon:GetTexture(), "fallback", "drawing waits for the next frame")
    mock.RunTimers()
    helpers.assertEqual(again.icon:GetTexture(), "portrait:901", "known portraits need no model")
    local draws = 0
    local previousDraw = _G.SetPortraitTextureFromCreatureDisplayID
    _G.SetPortraitTextureFromCreatureDisplayID = function(...)
        draws = draws + 1
        previousDraw(...)
    end
    boar:Hide()
    helpers.assertEqual(boar.icon:GetTexture(), "portrait:901", "hidden rows keep their portrait")
    boar:Show()
    mock.RunTimers()
    helpers.assertEqual(boar.icon:GetTexture(), "portrait:901", "shown again")
    helpers.assertEqual(draws, 0, "without drawing it again")
    _G.SetPortraitTextureFromCreatureDisplayID = previousDraw
    boar:SetEntry({ text = "Item", icon = "item" })
    helpers.assertEqual(boar.icon:GetTexture(), "item", "a reused row shows its own icon")
    for _ = 1, 10 do
        mock.RunTimers()
    end
    helpers.assertEqual(boar.icon:GetTexture(), "item", "later repaints leave it alone")
end)

helpers.test("List rows draw drop chances as bars and skip unknown details", function()
    local row = ns.Widgets.CreateListRow(frame, 30)
    local function show(drops, kills)
        local entry = { text = "Item" }
        ns.Widgets.SetDropChance(entry, drops, kills)
        row:SetEntry(entry)
    end

    show(1, 4)
    helpers.assertTrue(row.bar:IsShown() and row.barFill:IsShown(), "bar")
    helpers.assertEqual(row.barFill:GetWidth(), 20, "a quarter of the bar")
    show(6, 4)
    helpers.assertEqual(row.barFill:GetWidth(), 80, "never wider than the bar")
    show(0, 4)
    helpers.assertTrue(row.bar:IsShown() and not row.barFill:IsShown(), "empty bar")
    show(0, 0)
    helpers.assertFalse(row.bar:IsShown(), "no bar for an unknown chance")
    row:Hide()

    helpers.assertEqual(ns.Util.JoinParts(nil, "a", false, "", "b"), "a  ·  b", "known parts")
    helpers.assertEqual(ns.Util.JoinParts(nil, false), nil, "nothing known")
end)

helpers.test("Places show their piece of the map", function()
    local row = ns.Widgets.CreateListRow(frame, 40)
    local function show(x, y)
        row:SetEntry({ text = "Place", icon = "fallback", mapSpot = { mapID = 77, x = x, y = y } })
        return row.icon:GetTexture(), unpack(row.icon.__texCoord)
    end

    helpers.assertEqual(show(500, 500), "fallback", "a map without art keeps the icon")

    local tiles = {}
    for index = 1, 12 do
        tiles[index] = "base" .. index
    end
    mock.mapArt[77] = {
        layer = { layerWidth = 1000, layerHeight = 660, tileWidth = 256, tileHeight = 256 },
        tiles = tiles,
        overlays = {
            {
                textureWidth = 300,
                textureHeight = 200,
                offsetX = 100,
                offsetY = 100,
                fileDataIDs = { "area1", "area2" },
            },
            {
                textureWidth = 100,
                textureHeight = 100,
                offsetX = 150,
                offsetY = 150,
                fileDataIDs = { "corner" },
            },
            {
                textureWidth = 1000,
                textureHeight = 660,
                offsetX = 0,
                offsetY = 0,
                isShownByMouseOver = true,
                fileDataIDs = { "hover" },
            },
        },
    }
    mock.Fire("MAP_EXPLORATION_UPDATED")

    local file, left, right, top, bottom = show(900, 900)
    helpers.assertEqual(file, "base12", "base tile where nothing is explored")
    helpers.assertTrue(right - left == 80 / 256 and bottom - top == 80 / 256, "size of the piece")
    helpers.assertTrue(bottom <= (660 - 512) / 256, "stays inside the drawn part of the last tile")

    file, left, right, top, bottom = show(200, 250)
    helpers.assertEqual(file, "area1", "the overlay whose edges are farthest away")
    helpers.assertTrue(left == 60 / 256 and right == 140 / 256, "centered horizontally")
    helpers.assertTrue(top == 25 / 256 and bottom == 105 / 256, "centered vertically")

    file, left, right = show(380, 300)
    helpers.assertEqual(file, "area2", "second tile of the overlay")
    helpers.assertTrue(left == 0 and right == 44 / 64, "a narrow tile is used completely")

    helpers.assertEqual(select(2, pcall(show, 1000, 1000)), "base12", "lower right corner")
    mock.mapArt[77] = nil
    mock.Fire("MAP_EXPLORATION_UPDATED")
    row:Hide()
end)

helpers.test("Gathering places are represented by their main source", function()
    local place = {
        sources = {
            ["herbalism:1"] = { kind = "herbalism", count = 2, spots = "1:100:200" },
            ["mining:1"] = { kind = "mining", count = 5, spots = "1:300:400" },
            ["skinning:1"] = { kind = "skinning", count = 9 },
        },
    }
    local MainSource = ns.Services.Gathering.MainSource
    helpers.assertEqual(MainSource(place, "all").kind, "mining", "most frequent one with a spot")
    helpers.assertEqual(MainSource(place, "herbalism").kind, "herbalism", "of the chosen profession")
    helpers.assertEqual(MainSource(place, "skinning"), nil, "no spot")
    helpers.assertEqual(ns.Services.Locations.First(place.sources["mining:1"]).x, 300, "its spot")
end)

helpers.test("Font sizes can be set per group of texts", function()
    local Theme = ns.UI.Theme
    local panel = mock.named.ForeverFieldbookFontPanel
    local sliders = {}
    for _, child in ipairs(panel.__children) do
        if rawget(child, "onValueChanged") then
            sliders[#sliders + 1] = child
        end
    end
    helpers.assertEqual(#sliders, 5, "one slider per group")

    local row = ns.Widgets.CreateListRow(frame, 40)
    local facts = ns.Widgets.CreateFactList(frame, 100)
    facts:SetFacts({ { "a", "1" }, { "b", "2" } })
    helpers.assertEqual(row.text:GetFontObject():GetFontHeight(), 12, "standard size")
    helpers.assertEqual(facts.frame:GetHeight(), 32, "standard row height")

    sliders[3]:SetValue(3)
    helpers.assertEqual(ns.db.options.fontSizes.lists, 3, "size is stored")
    helpers.assertEqual(row.text:GetFontObject():GetFontHeight(), 15, "existing rows follow")
    helpers.assertEqual(row.subtitle:GetFontObject():GetFontHeight(), 13, "all fonts of the group")
    helpers.assertEqual(facts.rows[1].value:GetFontObject():GetFontHeight(), 10, "other groups stay")
    row:SetEntry({ text = "Item", value = "100.0%", bar = 1 })
    helpers.assertEqual(row.value:GetWidth(), 57, "room for larger percentages")

    sliders[4]:SetValue(4)
    helpers.assertEqual(facts.frame:GetHeight(), 40, "rows grow with their texts")
    helpers.assertEqual(facts.rows[1].label:GetWidth(), 140, "labels get more room")

    local deck = ns.Widgets.CreateCardDeck(CreateFrame("Frame", nil, frame))
    deck:SetGroups({ { title = "A", entries = { { key = "a", text = "A", icon = 1 } } } })
    local height = deck.cards[1]:GetHeight()
    sliders[2]:SetValue(2)
    helpers.assertEqual(deck.cards[1]:GetHeight(), height + 4, "cards grow")

    mock.FindButtonByText(panel, "Standardgrößen").__scripts.OnClick()
    for group, offset in pairs(ns.db.options.fontSizes) do
        helpers.assertEqual(offset, 0, group)
    end
    helpers.assertEqual(row.text:GetFontObject():GetFontHeight(), 12, "standard size again")
    helpers.assertEqual(Theme.FontOffset("lists"), 0, "offset")

    ns.db.options.fontSizes.lists = 2
    panel.__scripts.OnShow(panel)
    helpers.assertEqual(sliders[3].value, 2, "the page shows the stored size")
    sliders[3]:SetValue(0)
    row:Hide()
end)

helpers.test("Bestiary filters and groups by type, rarity and zone", function()
    local mobs, filters = ns.bestiaryDB.mobs, ns.db.filters
    local previousKind, previousGroup = filters.bestiary, filters.bestiaryGroup
    filters.bestiary, filters.bestiaryGroup = "mob", "none"
    filters.manualZones.bestiaryZones = true
    mock.mapNames[2] = "Westfall"
    mobs[9101] = { name = "Wolf", creatureType = 1, classification = "elite", kills = 2, maps = { [1] = true } }
    mobs[9102] = { name = "Bandit", creatureType = 7, levelMin = 9, levelMax = 9, maps = { [1] = true, [2] = true } }
    mobs[9103] = { name = "Totem", creatureType = 11, classification = "minus", levelMax = 3, maps = {} }
    mobs[9104] = { name = "Alt", kills = 5, levelMin = 2, levelMax = 2, maps = { [2] = true } }

    local view = ns.Modules.BestiaryBrowser.Build(CreateFrame("Frame", nil, frame))
    view:Refresh()
    local function shown()
        local names = {}
        for _, row in ipairs(view.scroll.data) do
            if row.creatureID and row.creatureID >= 9101 and row.creatureID <= 9104 then
                names[#names + 1] = row.text
            end
        end
        return table.concat(names, ",")
    end
    local function toggle(title, id)
        local item, dropdown = mock.MenuItem(title, id)
        item.setSelected(id)
        return dropdown, item
    end

    local dropdown, item = toggle("Art", 1)
    helpers.assertEqual(item.text, "Wildtier", "localized type")
    helpers.assertTrue(item.isSelected(1), "checked")
    helpers.assertFalse(dropdown.__isDefault(), "reset is offered")
    helpers.assertEqual(shown(), "Wolf", "one type")
    toggle("Art", 7)
    helpers.assertEqual(shown(), "Bandit,Wolf", "two types")
    toggle("Zone", "Westfall")
    helpers.assertEqual(shown(), "Bandit", "filters combine")
    dropdown.__resetFilters()
    helpers.assertTrue(dropdown.__isDefault(), "no filter left")
    helpers.assertEqual(shown(), "Alt,Bandit,Totem,Wolf", "every zone after the reset")

    toggle("Art", "other")
    toggle("Art", "unknown")
    helpers.assertEqual(shown(), "Alt,Totem", "other and unknown types")
    toggle("Art", nil)
    toggle("Seltenheit", "normal")
    helpers.assertEqual(shown(), "Totem", "minor creatures are normal ones")
    toggle("Seltenheit", nil)
    toggle("Zone", "@current")
    helpers.assertEqual(shown(), "Bandit,Wolf", "current zone")
    toggle("Zone", nil)
    toggle("Zone", "none")
    helpers.assertEqual(shown(), "Totem", "without a zone")

    view:ShowNewest(true)
    view:Refresh()
    helpers.assertEqual(#shown(), #"Alt,Bandit,Totem,Wolf", "the newest list ignores filters")
    helpers.assertTrue(filters.bestiaryZones.none, "and keeps them")
    view:ShowNewest(false)
    view:Refresh()
    helpers.assertEqual(shown(), "Totem", "saved filters return")
    toggle("Zone", nil)

    toggle("Sortieren", "level_asc")
    helpers.assertEqual(shown(), "Alt,Bandit,Totem,Wolf", "lowest level first, unknown last")
    toggle("Sortieren", "kills")
    helpers.assertEqual(shown(), "Alt,Wolf,Bandit,Totem", "most kills first")
    toggle("Sortieren", "name")

    for _, case in ipairs({ { "type", 1, "Wildtier" }, { "rank", "elite", "Elite" } }) do
        toggle("Gruppieren nach", case[1])
        local title
        for _, row in ipairs(view.scroll.data) do
            if row.groupKey == case[1] .. ":" .. case[2] then
                title = row.text
            end
        end
        helpers.assertEqual(title, case[3], "group header")
        local last = view.scroll.data.groupKeys
        helpers.assertEqual(last[#last], case[1] .. ":unknown", "unknown comes last")
    end

    for creatureID = 9101, 9104 do
        mobs[creatureID] = nil
    end
    mock.mapNames[2] = nil
    filters.bestiary, filters.bestiaryGroup = previousKind, previousGroup
    ns.DataChanged()
end)

helpers.test("A sighting records the creature type", function()
    ns.Services.Bestiary.Record("target")
    local typed
    for _, store in pairs({ ns.bestiaryDB.mobs, ns.bestiaryDB.npcs }) do
        for _, entry in pairs(store) do
            typed = typed or entry.creatureType
        end
    end
    helpers.assertEqual(typed, 1, "type id")
end)

helpers.test("A sighting takes the name of the unit and skips pets of players", function()
    ns.Services.Bestiary.Record("target")
    local mob = ns.bestiaryDB.mobs[1234] or ns.bestiaryDB.npcs[1234]
    helpers.assertEqual(mob.name, "Waldwolf", "name of the unit")
    local sightings, lastSeen = mob.sightings, mob.lastSeen
    mob.lastSeen = 0

    mock.players.target = { guid = "Pet-0-1-0-0-1234-0000000002", name = "Lumpi" }
    ns.Services.Bestiary.Record("target")
    mock.players.target = nil
    helpers.assertEqual(mob.name, "Waldwolf", "the name a player gave the pet is ignored")
    helpers.assertEqual(mob.sightings, sightings, "a pet is no sighting")
    helpers.assertEqual(mob.lastSeen, 0, "a pet leaves the entry alone")
    mob.lastSeen = lastSeen
end)

helpers.test("Gendered creature names keep the male and the female form apart", function()
    local Bestiary = ns.Services.Bestiary
    local function sight(name, sex)
        mock.players.target = { guid = "Creature-0-1-0-0-4810-000000481" .. sex, name = name, sex = sex }
        Bestiary.Record("target")
        mock.players.target = nil
    end
    local function each(check)
        for _, scope in ipairs(ns.recordScopes) do
            local entry = scope.bestiary.mobs[4810] or scope.bestiary.npcs[4810]
            check(entry, scope.character and "character" or "account")
        end
    end

    sight("Schleicherin der Defias", 3)
    each(function(entry, label)
        helpers.assertEqual(entry.name, "Schleicherin der Defias", "only seen as female in " .. label)
        helpers.assertEqual(entry.nameFemale, nil, "no second form yet in " .. label)
    end)

    sight("Schleicher der Defias", 2)
    sight("Schleicherin der Defias", 3)
    sight("Schleicher der Defias", 1)
    each(function(entry, label)
        helpers.assertEqual(entry.name, "Schleicher der Defias", "male form stays the name in " .. label)
        helpers.assertEqual(entry.nameFemale, "Schleicherin der Defias", "female form in " .. label)
    end)

    -- A learned name has no sex, so the female form does not replace the name.
    Bestiary.Learn(4810, "Schleicherin der Defias")
    each(function(entry, label)
        helpers.assertEqual(entry.name, "Schleicher der Defias", "learned female form kept apart in " .. label)
    end)

    helpers.assertEqual(Bestiary.FindMob("Schleicherin der Defias"), 4810, "found by the female form")
    local found = ns.Services.Search.FilterBestiary({}, "schleicherin", "mob")
    helpers.assertEqual(found[1], 4810, "search finds the female form")

    -- Another client language starts the names over.
    for _, scope in ipairs(ns.recordScopes) do
        (scope.bestiary.mobs[4810] or scope.bestiary.npcs[4810]).nameLocale = "enUS"
    end
    sight("Schleicherin der Defias", 3)
    each(function(entry, label)
        helpers.assertEqual(entry.name, "Schleicherin der Defias", "names restart in " .. label)
        helpers.assertEqual(entry.nameFemale, nil, "old female form dropped in " .. label)
    end)

    for _, scope in ipairs(ns.recordScopes) do
        scope.bestiary.mobs[4810], scope.bestiary.npcs[4810] = nil, nil
    end
end)

helpers.test("Spell texts name their effects in the client language only", function()
    local function effects(text)
        local ids = {}
        for id in pairs(ns.Services.SpellEffects.FromText(text)) do
            ids[#ids + 1] = id
        end
        table.sort(ids)
        return table.concat(ids, ",")
    end

    local texts = {
        { "Stuns the target for 3 sec.", "" },
        { "Betäubt das Ziel 3 Sek. lang.", "stun" },
        { "Hält 2 Stunden lang an.", "" },
        { "Inflicts 12 Nature damage every 3 sec. for 15 sec.", "" },
        { "Verursacht alle 3 Sek. 12 Naturschaden.", "dot" },
        { "Verursacht 40 Feuerschaden.", "" },
        { "Reduces the target's movement speed by 50% for 8 sec.", "" },
        { "Verringert das Bewegungstempo des Ziels um 50%.", "slow" },
        { "Immobilizes an enemy for 5 sec.", "" },
        { "Macht das Ziel bewegungsunfähig.", "root" },
        { "Heals an ally for 100.", "" },
        { "Heilt das Ziel alle 3 Sek. um 10.", "hot" },
        { "Der Feind ist verflucht.", "" },
        { "Der Feind flieht voller Furcht.", "fear" },
        { "Reduces healing received by 50%.", "" },
        { "Verringert die Rüstung des Ziels um 90.", "vulnerability" },
        { "Increases attack speed by 30%. Enraged.", "" },
        { "Entwaffnet das Ziel.", "disarm" },
    }
    for _, case in ipairs(texts) do
        helpers.assertEqual(effects(case[1]), case[2], case[1])
    end
end)

helpers.test("Fights record the abilities of mobs", function()
    ns.Services.Bestiary.Record("target")
    local mob = ns.bestiaryDB.mobs[1234]
    mob.abilities, mob.casts = nil, nil
    local guid = UnitGUID("target")

    -- The client keeps spell ids of creatures secret, so casts are only counted.
    local isSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == "secret"
    end
    mock.inCombat = true
    mock.Fire("UNIT_SPELLCAST_START", "target", "secret", "secret")
    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "secret", "secret")
    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "secret", "secret")
    helpers.assertEqual(mob.casts.cast, 1, "casts")
    helpers.assertEqual(mob.casts.instant, 1, "instant abilities")
    helpers.assertEqual(mob.abilities, nil, "no secret spells")
    mock.Fire("UNIT_SPELLCAST_CHANNEL_START", "target", "guid", 501)
    helpers.assertTrue(mob.abilities[501].cast, "readable cast")
    _G.issecretvalue = isSecret

    -- A debuff is read after the fight, even if its caster is dead by then.
    local isPlayer = _G.UnitIsPlayer
    _G.UnitIsPlayer = function(unit)
        return unit == "player"
    end
    mock.auras["player:HARMFUL"] = {
        { spellId = 502, isHarmful = true, dispelName = "Poison", auraInstanceID = 7 },
        { spellId = 503, isHarmful = true, auraInstanceID = 8 },
        { spellId = 1604, isHarmful = true, auraInstanceID = 7 },
    }
    mock.auraCasters[7] = guid
    mock.Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 1)
    helpers.assertEqual(mob.abilities[502], nil, "auras are hidden in combat")

    -- The meter names attackers only and is secret during the fight.
    mock.meter = {
        [10] = {
            { sourceCreatureID = 1234, name = "Waldwolf", sourceGUID = guid },
            { sourceCreatureID = 77, name = "Zwilling" },
            { sourceCreatureID = 78, name = "Zwilling" },
        },
        [7] = {
            {
                sourceGUID = "Player-0-1-0-0-0000000001",
                name = "Anna",
                spells = {
                    { spellID = 504, combatSpellDetails = { unitName = "Waldwolf", isMob = true } },
                    { spellID = 6603, combatSpellDetails = { unitName = "Waldwolf", isMob = true } },
                    { spellID = 505, combatSpellDetails = { unitName = "Zwilling", isMob = true } },
                    { spellID = 506, combatSpellDetails = { unitName = "Waldwolf", isMob = false } },
                },
            },
        },
        [2] = {
            { sourceCreatureID = 1234, name = "Waldwolf", sourceGUID = guid, spells = { { spellID = 507 } } },
        },
    }
    mock.Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, 1)
    mock.RunTimers()
    helpers.assertEqual(mob.abilities[504], nil, "the meter waits for the end of the fight")

    mock.inCombat = false
    mock.Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
    mock.Fire("PLAYER_REGEN_ENABLED")
    mock.RunTimers()
    local known = {}
    for spellID in pairs(mob.abilities) do
        known[#known + 1] = spellID
    end
    table.sort(known)
    helpers.assertEqual(table.concat(known, ","), "501,502,504,507", "recorded spells")
    helpers.assertEqual(mob.abilities[502].dispel, "poison", "dispel type")
    helpers.assertTrue(mob.abilities[502].debuff and mob.abilities[504].damage and mob.abilities[507].heal)

    -- A buff the mob gives itself.
    mock.Fire("UNIT_AURA", "target", {
        isFullUpdate = false,
        addedAuras = { { spellId = 508, isHarmful = false, sourceUnit = "target" } },
    })
    helpers.assertTrue(mob.abilities[508].buff, "buff")

    _G.UnitIsPlayer = isPlayer
    mock.auras, mock.auraCasters, mock.meter = {}, {}, {}
end)

helpers.test("Damage meter sessions hidden in a dungeon are read later", function()
    local mob = ns.bestiaryDB.mobs[1234]
    mob.abilities = nil
    local guid = UnitGUID("target")
    local isSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == "secret"
    end

    -- The dungeon hides the units, so the hammer was never sighted.
    local hammer = 261319
    ns.bestiaryDB.mobs[hammer], ns.bestiaryDB.npcs[hammer] = nil, nil
    mock.meter = {
        [10] = {
            { sourceCreatureID = 1234, name = "Waldwolf", sourceGUID = guid },
            { sourceCreatureID = hammer, name = "Düsterhammer" },
        },
        [7] = {
            {
                sourceGUID = "Player-0-1-0-0-0000000001",
                name = "Anna",
                spells = {
                    { spellID = 701, combatSpellDetails = { unitName = "Waldwolf", isMob = true } },
                    { spellID = 702, combatSpellDetails = { unitName = "Düsterhammer", isMob = true } },
                },
            },
        },
    }
    mock.meterSessions = { { sessionID = 3, name = "Waldwolf" } }

    -- The map keeps the meter hidden after the fight; the session id is secret too.
    mock.meterHidden = true
    mock.Fire("DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, "secret")
    mock.Fire("PLAYER_REGEN_ENABLED")
    mock.RunTimers()
    helpers.assertEqual(mob.abilities, nil, "hidden while in the dungeon")

    -- Leaving the dungeon ends the restriction.
    mock.meterHidden = false
    mock.Fire("ADDON_RESTRICTION_STATE_CHANGED", 4, 0)
    mock.RunTimers()
    helpers.assertTrue(mob.abilities[701].damage, "read after the restriction ended")
    local boss = ns.bestiaryDB.mobs[hammer]
    helpers.assertEqual(boss.name, "Düsterhammer", "learned from the meter")
    helpers.assertTrue(boss.maps[1], "map of the fight")
    helpers.assertTrue(boss.abilities[702].damage, "ability of the learned mob")

    -- The end of a boss fight names its bosses.
    ns.bestiaryDB.mobs[hammer] = nil
    mock.Fire("ENCOUNTER_END", 9, "Halle der Thanen", 1, 5, 1, {
        { creatureID = hammer, creatureName = "Düsterhammer", remainingHealthPercent = 0 },
        { creatureID = "secret", creatureName = "secret" },
    })
    boss = ns.bestiaryDB.mobs[hammer]
    helpers.assertEqual(boss.name, "Düsterhammer", "boss name")
    helpers.assertEqual(boss.boss, "Halle der Thanen", "encounter")

    -- Loot alone gives an unknown creature its map.
    ns.bestiaryDB.mobs[hammer] = nil
    ns.Services.Bestiary.AddDrop(hammer, 4242)
    helpers.assertTrue(ns.bestiaryDB.mobs[hammer].maps[1], "map of the loot")
    ns.bestiaryDB.mobs[hammer] = nil

    _G.issecretvalue = isSecret
    mock.meter, mock.meterSessions = {}, {}
end)

helpers.test("The death recap and loss of control name abilities", function()
    local mob = ns.bestiaryDB.mobs[1234]
    mob.abilities = nil
    local guid = UnitGUID("target")
    mock.recap = {
        { event = "SPELL_DAMAGE", spellId = 601, sourceGUID = guid },
        { event = "SWING_DAMAGE", sourceGUID = guid },
        { event = "SPELL_DAMAGE", spellId = 88163, sourceGUID = guid },
        { event = "SPELL_DAMAGE", spellId = 602, sourceGUID = "Player-0-1-0-0-0000000002" },
        { event = "ENVIRONMENTAL_DAMAGE" },
    }
    mock.Fire("PLAYER_DEAD")
    mock.RunTimers()
    helpers.assertTrue(mob.abilities[601].damage, "spell of the recap")
    helpers.assertEqual(next(mob.abilities, 601), nil, "nothing else")
    mock.recap = {}

    -- Without a readable aura, the only fighting enemy caused the effect.
    local isSecret, unitExists = _G.issecretvalue, _G.UnitExists
    local plates = { nameplate1 = true, nameplate2 = true }
    _G.UnitExists = function(unit)
        return plates[unit] == true
    end
    mock.inCombat = true
    mock.lossOfControl = { spellID = 603, locType = "STUN_MECHANIC", auraInstanceID = 9 }
    mock.Fire("LOSS_OF_CONTROL_ADDED", "player", 1)
    helpers.assertEqual(mob.abilities[603], nil, "two enemies are ambiguous")
    plates.nameplate2 = nil
    mock.Fire("LOSS_OF_CONTROL_ADDED", "player", 1)
    helpers.assertEqual(mob.abilities[603].control, "stun")
    helpers.assertEqual(ns.Modules.BestiaryAbilities.Facts(mob)[1][2], "Betäubung")

    _G.issecretvalue = function(value)
        return value == mock.lossOfControl or value == "secret"
    end
    mock.lossOfControl = { spellID = 604, locType = "FEAR" }
    mock.Fire("LOSS_OF_CONTROL_ADDED", "player", 1)
    mock.lossOfControl = nil
    helpers.assertEqual(mob.abilities[604], nil, "secret data names no spell")
    helpers.assertTrue(mob.controls, "but the only fighter uses crowd control")
    _G.issecretvalue, _G.UnitExists = isSecret, unitExists
    mock.inCombat = false
    mock.RunTimers()
end)

helpers.test("Crowd control is recognized while its spell is secret", function()
    local mob = ns.bestiaryDB.mobs[1234]
    mob.abilities, mob.controls = nil, nil
    local isSecret, unitExists = _G.issecretvalue, _G.UnitExists
    _G.issecretvalue = function(value)
        return value == "secret"
    end
    _G.UnitExists = function(unit)
        return unit == "nameplate1"
    end
    mock.inCombat = true
    local function landed(instanceID)
        mock.Fire("UNIT_AURA", "player", {
            isFullUpdate = false,
            addedAuras = { { spellId = "secret", isHarmful = "secret", auraInstanceID = instanceID } },
        })
    end

    landed(31)
    helpers.assertEqual(mob.controls, nil, "a debuff without crowd control")
    mock.controlAuras[31] = true
    landed("secret")
    helpers.assertEqual(mob.controls, nil, "a secret instance id")
    landed(31)
    helpers.assertTrue(mob.controls, "crowd control of the only fighter")

    local facts = ns.Modules.BestiaryAbilities.Facts(mob)
    helpers.assertEqual(facts[1][2], "Kontrolleffekt")
    helpers.assertEqual(ns.Modules.BestiaryAbilities.AbilityRows(mob)[1].key, "controls")

    -- A known kind of a recorded spell replaces the unknown one.
    mob.abilities = { [605] = { debuff = true, control = "stun" } }
    helpers.assertEqual(ns.Modules.BestiaryAbilities.Facts(mob)[1][2], "Betäubung")

    -- The client flag marks spells whose text names no effect.
    mob.abilities, mob.controls = { [606] = { cast = true } }, nil
    mock.controlSpells[606] = true
    local row = ns.Modules.BestiaryAbilities.AbilityRows(mob)[1]
    helpers.assertEqual(row.value, "Kontrolleffekt")

    mock.controlAuras, mock.controlSpells = {}, {}
    mob.abilities, mob.controls = nil, nil
    _G.issecretvalue, _G.UnitExists = isSecret, unitExists
    mock.inCombat = false
    mock.RunTimers()
end)

helpers.test("The emote of a fleeing mob is remembered", function()
    local mob = ns.bestiaryDB.mobs[1234]
    local name, guid = UnitName("target"), UnitGUID("target")
    local rowsOf = ns.Modules.BestiaryAbilities.AbilityRows
    local function emote(text, sender, senderGUID)
        mock.Fire("CHAT_MSG_MONSTER_EMOTE", text, sender, "", "", "", "", 0, 0, "", 0, 1, senderGUID)
    end

    mock.inCombat = true
    emote("%s knurrt.", name, guid)
    emote("%s versucht zu flüchten!", "Jemand anderes", "")
    helpers.assertEqual(mob.flees, nil, "other emotes and creatures")
    emote("%s versucht zu flüchten!", name, "")
    helpers.assertTrue(mob.flees, "found by the name of the target")

    mob.flees = nil
    mock.inCombat = false
    emote("%s attempts to run away in fear!", "Jemand anderes", guid)
    helpers.assertEqual(mob.flees, nil, "a German client sends no English emote")
    emote("%s versucht zu flüchten!", "Jemand anderes", guid)
    helpers.assertTrue(mob.flees, "found by the GUID")
    helpers.assertEqual(rowsOf(mob)[1].text, "Flüchtet bei wenig Leben")

    mob.flees = nil
    mock.RunTimers()
end)

helpers.test("The target window and the detail view show the abilities", function()
    local TargetInfo = ns.UI.TargetInfo
    local mob = ns.bestiaryDB.mobs[1234]
    mob.abilities = { [502] = { debuff = true, dispel = "poison" }, [504] = { damage = true } }
    local function findRow(spellID)
        for _, widget in ipairs(mock.frames) do
            local entry = rawget(widget, "entry")
            if entry and entry.key == "spell:" .. spellID and entry.subtitle and widget:IsShown() then
                return widget
            end
        end
    end

    mock.Fire("PLAYER_TARGET_CHANGED")
    local row = findRow(502)
    helpers.assertEqual(row.entry.subtitle, "Schwächung  ·  Gift")
    row:GetScript("OnEnter")(row)
    helpers.assertEqual(GameTooltip.spellID, 502, "spell tooltip")

    -- The text of a spell arrives later and is requested once.
    helpers.assertEqual(mock.requestedSpells[504], 1, "text requested")
    mock.spellTexts[504] = "Betäubt das Ziel 2 Sek. lang."
    mock.Fire("SPELL_DATA_LOAD_RESULT", 504, true)
    mock.RunTimers()
    helpers.assertEqual(findRow(504).entry.subtitle, "Schaden  ·  Betäubung")

    -- The window can be dragged by its rows, also in combat.
    local panel = row:GetParent()
    mock.inCombat = true
    row:GetScript("OnDragStart")(row)
    row:GetScript("OnDragStop")(row)
    mock.inCombat = false
    helpers.assertEqual(ns.db.targetInfo.relativePoint, "BOTTOMLEFT", "position saved")
    helpers.assertEqual(ns.db.targetInfo.y, 500, "top edge saved")

    -- The lock stops the window from being moved and is saved.
    panel.lock:GetScript("OnClick")(panel.lock)
    helpers.assertTrue(ns.db.targetInfo.locked, "lock saved")
    helpers.assertEqual(panel.lock.icon:GetTexture(), "Interface\\Buttons\\LockButton-Locked-Up", "a closed padlock")
    ns.db.targetInfo.y = 123
    row:GetScript("OnDragStart")(row)
    row:GetScript("OnDragStop")(row)
    helpers.assertEqual(ns.db.targetInfo.y, 123, "a locked window stays in place")
    panel.lock:GetScript("OnClick")(panel.lock)
    helpers.assertFalse(ns.db.targetInfo.locked, "unlocked again")
    helpers.assertEqual(panel.lock.icon:GetTexture(), "Interface\\Buttons\\LockButton-Unlocked-Up", "an open one")

    -- It is hidden by the option or without a target, but /ff target keeps it open.
    ns.db.options.showTargetInfo = false
    TargetInfo.Refresh()
    helpers.assertFalse(panel:IsShown(), "hidden by the option")
    SlashCmdList.FOREVERFIELDBOOK("target")
    helpers.assertTrue(panel:IsShown(), "kept open by /ff target")
    helpers.assertTrue(ns.db.targetInfo.shown, "open state saved")
    mock.Fire("PLAYER_TARGET_CHANGED")
    helpers.assertTrue(panel:IsShown(), "stays open on a target change")
    panel:GetScript("OnMouseUp")(panel, "RightButton")
    helpers.assertFalse(panel:IsShown(), "a right-click closes it")
    helpers.assertFalse(ns.db.targetInfo.shown, "closed state saved")
    ns.db.options.showTargetInfo = true
    TargetInfo.Refresh()
    helpers.assertTrue(panel:IsShown(), "shown again")
    helpers.assertTrue(findRow(502).entry.card ~= findRow(504).entry.card, "cards tinted by what the ability does")

    local detail = ns.Modules.BestiaryDetail.Build(CreateFrame("Frame", nil, frame))
    detail:SetEntry({ kind = "mob", id = 1234, name = mob.name, abilities = mob.abilities, casts = mob.casts })
    helpers.assertEqual(detail.links.data[1].text, "Fähigkeiten: 2")
    helpers.assertEqual(detail.links.data[3].value, "Betäubung")
end)

helpers.test("Every list filters by its own choices", function()
    local data = ns.charDB
    local saved = { data.quests, data.fishing, data.gathering, data.encounters, data.books }
    local savedItems, savedRecipes = ns.itemsDB.items, ns.recipesDB.recipes
    mock.mapNames[2] = "Westfall"
    data.quests = {
        [1] = { n = "A", turnins = 0, m = 1, s = 1 },
        [2] = { n = "B", turnins = 0, m = 2, s = 1 },
        [3] = { n = "C", turnins = 0, s = 1 },
    }
    data.fishing = {
        a = { mapID = 1, subzone = "", catches = 1, firstSeen = 1 },
        b = { mapID = 2, subzone = "", catches = 1, firstSeen = 1 },
    }
    data.gathering = {
        a = { mapID = 1, subzone = "", gathers = 1, firstSeen = 1, sources = { x = { kind = "mining", count = 1 } } },
        b = { mapID = 2, subzone = "", gathers = 1, firstSeen = 1, sources = { x = { kind = "herbalism", count = 1 } } },
    }
    data.books = {
        a = { title = "A", pages = { "x" }, maps = { [1] = true }, lastRead = 1 },
        b = { title = "B", pages = { "x" }, maps = { [2] = true }, lastRead = 2 },
    }
    ns.itemsDB.items = { [1] = { n = "A", q = 1 }, [2] = { n = "B", q = 4 }, [3] = { n = "C" } }
    ns.recipesDB.recipes = { [1] = { n = "A", p = "Kochkunst" }, [2] = { n = "B" } }
    ns.DataChanged()

    -- Lists with a zone filter are no longer chosen by hand after the reset.
    local function check(module, title, id, total, zoneKey)
        if zoneKey then
            ns.db.filters.manualZones[zoneKey] = true
        end
        local view = ns.Modules[module].Build(CreateFrame("Frame", nil, frame))
        view:Refresh()
        local function count()
            local rows = 0
            for _, row in ipairs(view.scroll.data) do
                rows = rows + (row.header and 0 or 1)
            end
            return rows
        end
        helpers.assertEqual(count(), total, module .. " unfiltered")
        local item, dropdown = mock.MenuItem(title, id)
        item.setSelected(id)
        helpers.assertEqual(count(), 1, module .. " filtered by " .. title)
        dropdown.__resetFilters()
        helpers.assertEqual(count(), total, module .. " reset")
        if zoneKey then
            helpers.assertEqual(ns.db.filters.manualZones[zoneKey], nil, module .. " not chosen by hand")
        end
        return view
    end

    check("QuestsBrowser", "Zone", "Westfall", 3, "questsZones")
    check("QuestsBrowser", "Zone", "none", 3, "questsZones")
    check("FishingBrowser", "Zone", "Westfall", 2, "fishingZones")
    local resources = check("GatheringBrowser", "Zone", "Westfall", 2, "gatheringZones")
    mock.MenuItem("Gruppieren nach", "profession").setSelected("profession")
    helpers.assertEqual(resources.scroll.data[1].text, "Bergbau", "resources by profession")
    mock.MenuItem("Gruppieren nach", "zone").setSelected("zone")
    local library = check("BooksBrowser", "Zone", "Westfall", 2, "booksZones")
    mock.MenuItem("Gruppieren nach", "none").setSelected("none")
    mock.MenuItem("Sortieren", "newest").setSelected("newest")
    helpers.assertEqual(library.scroll.data[1].text, "B", "last read writing first")
    mock.MenuItem("Sortieren", "name").setSelected("name")
    check("CompendiumBrowser", "Qualität", "4", 3)
    check("RecipesBrowser", "Beruf", "Kochkunst", 2)

    data.encounters = {
        a = { name = "A", class = "MAGE", lastSeen = 1 },
        b = { name = "B", lastSeen = 1 },
    }
    for _, entry in pairs(data.encounters) do
        entry.counts = {}
        for _, kind in ipairs(ns.Services.Encounters.kinds) do
            entry.counts[kind.id] = 1
        end
    end
    check("EncountersBrowser", "Klasse", "MAGE", 2)

    data.quests, data.fishing, data.gathering, data.encounters, data.books = unpack(saved)
    ns.itemsDB.items, ns.recipesDB.recipes = savedItems, savedRecipes
    mock.mapNames[2] = nil
    ns.DataChanged()
end)

helpers.test("The library groups writings by continent and zone", function()
    local data = ns.charDB
    local saved = data.books
    local filters = ns.db.filters
    local savedGroup, savedSort, savedFilter = filters.booksGroup, filters.booksSort, filters.books
    local continentType, zoneType = Enum.UIMapType.Continent, Enum.UIMapType.Zone
    mock.mapNames[710], mock.mapNames[720] = "Kalimdor", "Eastern Kingdoms"
    mock.mapNames[701], mock.mapNames[702], mock.mapNames[703] = "Durotar", "Mulgore", "Dun Morogh"
    mock.mapNames[704] = "Nowhere"
    mock.mapInfo[710] = { mapType = continentType }
    mock.mapInfo[720] = { mapType = continentType }
    mock.mapInfo[701] = { mapType = zoneType, parentMapID = 710 }
    mock.mapInfo[702] = { mapType = zoneType, parentMapID = 710 }
    mock.mapInfo[703] = { mapType = zoneType, parentMapID = 720 }
    mock.mapInfo[704] = { mapType = zoneType }
    data.books = {
        a = { title = "Alpha", pages = { "orc" }, maps = { [701] = true }, lastRead = 1 },
        b = { title = "Beta", pages = { "kodo" }, maps = { [702] = true }, lastRead = 1 },
        c = { title = "Gamma", pages = { "dwarf" }, maps = { [703] = true }, lastRead = 1 },
        d = { title = "Delta", pages = { "void" }, maps = { [704] = true }, lastRead = 1 },
        e = { title = "Epsilon", pages = { "lost" }, maps = {}, lastRead = 1 },
    }
    filters.booksGroup, filters.booksSort, filters.books = "continent", "name", "all"
    ns.DataChanged()

    helpers.assertEqual(ns.Compat.ContinentOf(701), 710, "zone walks up to its continent")
    helpers.assertEqual(ns.Compat.ContinentOf(704), nil, "zone outside a continent")

    local view = ns.Modules.BooksBrowser.Build(CreateFrame("Frame", nil, frame))
    view:Refresh()
    local function layout()
        local parts = {}
        for _, row in ipairs(view.scroll.data) do
            parts[#parts + 1] = (row.header and "#" or "") .. row.text .. (row.value and row.header and row.value or "")
        end
        return table.concat(parts, ",")
    end
    helpers.assertEqual(
        layout(),
        "#Eastern Kingdoms1,#Dun Morogh1,Gamma,#Kalimdor2,#Durotar1,Alpha,#Mulgore1,Beta,"
            .. "#Ohne Kontinent1,#Nowhere1,Delta,#Ohne Zone1,Epsilon",
        "continents, then zones, then writings"
    )
    helpers.assertEqual(view.scroll.data[2].indent, 14, "zones are indented")
    helpers.assertEqual(view.scroll.data[3].indent, 28, "writings are indented below their zone")
    helpers.assertEqual(view.scroll.data[#view.scroll.data].indent, 14, "writings without a zone below their header")

    ns.db.collapsed["continent:710"] = true
    view:Refresh()
    helpers.assertEqual(
        layout(),
        "#Eastern Kingdoms1,#Dun Morogh1,Gamma,#Kalimdor2,#Ohne Kontinent1,#Nowhere1,Delta,#Ohne Zone1,Epsilon",
        "a folded continent hides its zones"
    )

    view.search:SetText("kodo")
    view:Rebuild()
    helpers.assertEqual(layout(), "#Kalimdor1,#Mulgore1,Beta", "a search opens folded groups")

    view.search:SetText("")
    ns.db.collapsed["continent:710"] = nil

    -- The reset returns the library to all writings, A-Z, continent and zone.
    local sortItem, filterMenu = mock.MenuItem("Sortieren", "newest")
    sortItem.setSelected("newest")
    mock.MenuItem("Anzeigen", "books").setSelected("books")
    local groupItem, groupMenu = mock.MenuItem("Gruppieren nach", "none")
    groupItem.setSelected("none")
    helpers.assertFalse(filterMenu.__isDefault(), "a changed sort offers the reset")
    filterMenu.__resetFilters()
    groupMenu.__resetFilters()
    helpers.assertEqual(filters.books, "all", "reset filter")
    helpers.assertEqual(filters.booksSort, "name", "reset sort")
    helpers.assertEqual(filters.booksGroup, "continent", "reset grouping")
    data.books = saved
    filters.booksGroup, filters.booksSort, filters.books = savedGroup, savedSort, savedFilter
    for _, mapID in ipairs({ 701, 702, 703, 704, 710, 720 }) do
        mock.mapNames[mapID], mock.mapInfo[mapID] = nil, nil
    end
    ns.DataChanged()
end)

helpers.test("A zone opens the overview at its place", function()
    mock.mapNames[771] = "Klickzone"
    ns.bestiaryDB.npcs[7710] =
        { name = "Klickling", sightings = 1, firstSeen = 1, maps = { [771] = true }, spots = "771:450:670" }
    local page = refreshOverview()
    page:Reveal("Klickzone")
    helpers.assertEqual(page.placeMenu:GetText(), "Klickzone", "the chosen zone is shown")
    page:Reveal("Nirgendwo")
    helpers.assertTrue(page.placeMenu:GetText() ~= "Nirgendwo", "a place without records falls back")
    ns.bestiaryDB.npcs[7710] = nil
    mock.mapNames[771] = nil
end)

helpers.test("The book closes and flushes pending note edits", function()
    ns.UI.Book:Close()
    helpers.assertFalse(ns.UI.Book:IsOpen())
end)

helpers.test("No unimplemented widget methods were touched", function()
    local names = {}
    for name in pairs(mock.unknownMethods) do
        names[#names + 1] = name
    end

    table.sort(names)
    helpers.assertEqual(#names, 0, "unknown widget methods: " .. table.concat(names, ", "))
end)

helpers.test("Detail views show when and by whom an entry was added", function()
    local who = ns.Compat.PlayerFullName()
    local host = CreateFrame("Frame", nil, frame)
    local function assertHistory(history, label, description)
        helpers.assertEqual(history.count, 2, description)
        helpers.assertEqual(history.rows[1].label:GetText(), label, description)
        for index = 1, 2 do
            local value = history.rows[index].value:GetText()
            helpers.assertTrue(value:find(who, 1, true) ~= nil, description .. " character")
        end
    end

    ns.Services.Items.Record(8990, "Verlaufsfund", 1, 1)
    local item = ns.Modules.CompendiumDetail.Build(host)
    item:SetEntry({ id = 8990, name = "Verlaufsfund" })
    assertHistory(item.head.groups[3], "Hinzugefügt", "item")

    ns.Services.Items.Record(8991, "Nur gesehen", 1, 0)
    item:SetEntry({ id = 8991, name = "Nur gesehen" })
    helpers.assertEqual(item.head.groups[3].count, 1, "never found")

    local book = ns.Modules.BooksDetail.Build(host)
    local now = os.time()
    book:SetEntry("x", {
        title = "X",
        pages = { "x" },
        reads = 1,
        firstRead = now,
        firstReadBy = who,
        lastRead = now,
        lastReadBy = who,
    })
    assertHistory(book.head.groups[2], "Zuerst gelesen", "writing")

    book:SetEntry("y", { title = "Y", pages = { "y" }, reads = 2, firstReadBy = who, lastRead = now, lastReadBy = who })
    assertHistory(book.head.groups[2], "Zuerst gelesen", "writing without its first date")

    for _, scope in ipairs(ns.recordScopes) do
        scope.items.items[8990], scope.items.items[8991] = nil, nil
    end
end)

helpers.test("Writings can be copied and marked with the highlighter", function()
    local host = CreateFrame("Frame", nil, frame)
    local detail = ns.Modules.BooksDetail.Build(host)
    local entry = { title = "Markbuch", pages = { "Der Wolf heult." }, reads = 1 }
    detail:SetEntry("markbuch", entry)

    local changed = 0
    local window = ns.Modules.BooksTextWindow.Open("markbuch", entry, function()
        changed = changed + 1
    end)
    local box = window.box
    helpers.assertEqual(box:GetText(), "Markbuch\n\nDer Wolf heult.", "whole text to copy")

    window.swatches.red.__scripts.OnClick(window.swatches.red)
    helpers.assertEqual(changed, 0, "nothing selected")
    helpers.assertEqual(box:GetText(), "Markbuch\n\nDer Wolf heult.", "text restored")

    box.__selection = { 14, 4 }
    window.swatches.red.__scripts.OnClick(window.swatches.red)
    helpers.assertEqual(changed, 1, "selection marked")
    helpers.assertEqual(entry.marks[1][1].text, "Wolf")
    helpers.assertEqual(box:GetText(), "Markbuch\n\nDer Wolf heult.", "text restored after marking")

    box.__scripts.OnTextChanged(box, true)
    helpers.assertEqual(box:GetText(), "Markbuch\n\nDer Wolf heult.", "typing keeps the text")

    window.helpButton.__scripts.OnClick(window.helpButton)
    helpers.assertTrue(window.help:IsShown(), "help opens")
    helpers.assertTrue(window.help.text:GetText():find("Textmarker", 1, true) ~= nil, "help explains the highlighter")
    window.helpButton.__scripts.OnClick(window.helpButton)
    helpers.assertFalse(window.help:IsShown(), "help closes")

    local passages = mock.FindButtonByText(window, "Markierte Stellen")
    passages.__scripts.OnClick(passages)
    helpers.assertEqual(box:GetText(), "Markbuch\n\nWolf", "marked passages to copy")

    ns.Modules.BooksTextWindow.Close("markbuch")
    helpers.assertFalse(window:IsShown(), "closed with its writing")
end)

helpers.test("Notes find the items, quests and spells linked in their text", function()
    local text = "Kauf |cff0070dd|Hitem:12345|h[Test Item]|h|r bei |Hquest:77:12|h[Quest]|h, "
        .. "dann |Hspell:603|h[Zauber]|h und nochmal |Hitem:12345|h[Test Item]|h |Hachievement:1|h[x]|h"
    local mentions = ns.Services.Notes.Mentions(text)
    helpers.assertEqual(#mentions, 3, "each link once, unknown kinds skipped")
    helpers.assertEqual(mentions[1].kind .. ":" .. mentions[1].id, "item:12345")
    helpers.assertEqual(mentions[2].kind .. ":" .. mentions[2].id, "quest:77")
    helpers.assertEqual(mentions[3].kind .. ":" .. mentions[3].id, "spell:603")
end)

helpers.test("Shift-clicked links go into the focused note and are listed below it", function()
    local noteID = ns.Services.Notes.Create({ title = "Einkauf" })
    -- The newest editor owns the hook of the mock.
    local host = CreateFrame("Frame", nil, frame)
    local editor = ns.Modules.NotesEditor.Build(host)
    editor:SetNote(noteID)
    local body = editor.body.EditBox

    mock.hooks.ChatEdit_InsertLink("|Hitem:12345|h[Test Item]|h")
    helpers.assertEqual(body:GetText(), "", "no focus, no link")
    body:SetFocus()
    mock.hooks.ChatEdit_InsertLink("|Hitem:12345|h[Test Item]|h")
    body:ClearFocus()
    mock.RunTimers()

    helpers.assertEqual(body:GetText(), "|Hitem:12345|h[Test Item]|h")
    helpers.assertTrue(editor.mentions.scroll:IsShown(), "mentions shown")
    helpers.assertEqual(editor.mentions.data[1].moduleID, "compendium", "opens the item")
    helpers.assertEqual(ns.Services.Notes.Get(noteID).body, "", "not saved while typing")
    helpers.assertTrue(editor:HasUnsavedChanges(), "unsaved changes")
    editor.saveButton.__scripts.OnClick(editor.saveButton)
    helpers.assertTrue(ns.Services.Notes.Get(noteID).body:find("item:12345", 1, true) ~= nil, "saved")
    helpers.assertFalse(editor:HasUnsavedChanges(), "nothing left to save")

    editor.placeButton.__scripts.OnClick(editor.placeButton)
    helpers.assertTrue(editor.place:IsShown(), "place of the note")
    helpers.assertEqual(editor.place.entry.value, "45.1, 67.2", "coordinates")
    helpers.assertEqual(ns.Services.Notes.Get(noteID).spot, nil, "place stored only when saved")
    editor:Save()
    helpers.assertTrue(ns.Services.Notes.Get(noteID).spot ~= nil, "place saved")
    editor.removePlaceButton.__scripts.OnClick(editor.removePlaceButton)
    helpers.assertTrue(not editor.place:IsShown(), "place removed")
    editor:Save()
    helpers.assertEqual(ns.Services.Notes.Get(noteID).spot, nil, "removal saved")

    ns.Services.Notes.Delete(noteID)
    host:Hide()
    mock.RunTimers()
end)

helpers.test("The note editor saves every note in its selected data mode", function()
    local Notes = ns.Services.Notes
    helpers.assertEqual(ns.dataMode, "account", "start in account mode")
    local host = CreateFrame("Frame", nil, frame)
    local editor = ns.Modules.NotesEditor.Build(host)
    helpers.assertFalse(editor.mode:IsEnabled(), "no note, no mode")

    editor:NewNote({ title = "Nur für diesen Charakter" })
    helpers.assertTrue(editor.mode:IsEnabled(), "mode can be chosen for a new note")
    mock.MenuItem(ns.L["Save note in"], "character").setSelected("character")
    helpers.assertEqual(editor:TargetMode(), "character", "character mode selected")
    helpers.assertEqual(ns.dataMode, "account", "nothing changes before saving")

    local noteID = editor:Save()
    helpers.assertTrue(noteID ~= nil, "note created")
    helpers.assertEqual(ns.dataMode, "character", "view follows the chosen mode")
    helpers.assertTrue(ns.characterDB.notes[noteID] ~= nil, "stored in the character data")
    helpers.assertTrue(ns.sharedDB.bundle.notes[noteID] == nil, "not in the account data")
    ns.characterDB.notes[noteID].created = 5

    helpers.assertTrue(editor.mode:IsEnabled(), "an existing note can change its mode")
    mock.MenuItem(ns.L["Save note in"], "account").setSelected("account")
    helpers.assertTrue(editor:HasUnsavedChanges(), "a new mode is a change")
    local movedID = editor:Save()
    helpers.assertEqual(ns.dataMode, "account", "view follows the note")
    helpers.assertTrue(ns.characterDB.notes[noteID] == nil, "gone from the character data")
    helpers.assertEqual(Notes.Get(movedID).title, "Nur für diesen Charakter", "moved to the account data")
    helpers.assertEqual(Notes.Get(movedID).created, 5, "keeps the day it was written")
    helpers.assertEqual(editor.noteID, movedID, "the moved note stays open")

    editor:SetNote(nil)
    Notes.Delete(movedID)
    host:Hide()
    mock.RunTimers()
end)

helpers.test("Leaving a note with unsaved changes asks to save, discard or cancel", function()
    local Notes = ns.Services.Notes
    local Book = ns.UI.Book
    -- Opened first, so the editor closes a note of an earlier test whose id the
    -- new note may get again.
    Book:Open("notes")
    local noteID = Notes.Create({ title = "Vorher" })
    Book:Select("notes", noteID)
    local title = mock.Find(frame, function(widget)
        return widget.__kind == "EditBox" and widget:GetText() == "Vorher"
    end)
    helpers.assertTrue(title ~= nil, "title field")

    title:SetText("Nachher")
    mock.RunTimers()
    helpers.assertEqual(Notes.Get(noteID).title, "Vorher", "no saving in the background")

    Book:Select("quests")
    helpers.assertTrue(visibleButton("Verwerfen") ~= nil, "asked before leaving")
    clickVisible("Abbrechen")
    helpers.assertTrue(selected("note:" .. noteID), "cancel stays on the note")
    helpers.assertEqual(title:GetText(), "Nachher", "and keeps the input")

    Book:Select("quests")
    clickVisible("Verwerfen")
    helpers.assertEqual(Notes.Get(noteID).title, "Vorher", "discarded")
    Book:Select("notes", noteID)
    helpers.assertEqual(title:GetText(), "Vorher", "the stored text returns")

    title:SetText("Gespeichert")
    frame:Hide()
    clickVisible("Speichern")
    helpers.assertEqual(Notes.Get(noteID).title, "Gespeichert", "saved on closing")
    helpers.assertFalse(frame:IsShown(), "the window stays closed")

    Book:Open("notes")
    Book:Select("notes", noteID)
    title:SetText("Nochmal")
    frame:Hide()
    clickVisible("Abbrechen")
    helpers.assertTrue(frame:IsShown(), "cancel opens the window again")
    clickVisible("Speichern")
    helpers.assertEqual(Notes.Get(noteID).title, "Nochmal", "save button")

    Notes.Delete(noteID)
    mock.RunTimers()
end)

helpers.test("Quick notes keep the place and appear on the world map", function()
    mock.playerPosition = { 0.25, 0.5 }
    SlashCmdList.FOREVERFIELDBOOK("note Schatz unter dem Baum")
    mock.RunTimers()

    local noteID
    for id, note in pairs(ns.charDB.notes) do
        if note.title == "Schatz unter dem Baum" then
            noteID = id
        end
    end
    helpers.assertTrue(noteID ~= nil, "note created")
    local spot = ns.Services.Notes.Spot(ns.Services.Notes.Get(noteID))
    helpers.assertEqual(spot.mapID, 1, "map")
    helpers.assertEqual(spot.x, 250, "x")
    helpers.assertEqual(spot.y, 500, "y")

    local function notePin()
        return mock.Find(mock.mapCanvas, function(widget)
            local pinSpot = rawget(widget, "spot")
            return pinSpot ~= nil and pinSpot.kind == "note" and widget:IsShown()
        end)
    end

    mock.Fire("PLAYER_LOGIN")
    mock.worldMapID = 1
    WorldMapFrame:Show()
    mock.hooks.OnMapChanged()
    local pin = notePin()
    helpers.assertTrue(pin ~= nil, "note pin")
    helpers.assertEqual(pin.spot.label, "Schatz unter dem Baum", "pin label")

    ns.db.options.showNotePins = false
    ns.UI.MapPins.Refresh()
    helpers.assertEqual(notePin(), nil, "turned off")
    ns.db.options.showNotePins = true
    WorldMapFrame:Hide()

    ns.Services.Notes.SetSpot(noteID, nil)
    helpers.assertEqual(ns.Services.Notes.Get(noteID).spot, nil, "place removed")
    ns.Services.Notes.Delete(noteID)
    mock.playerPosition = { 0.451, 0.672 }
end)

helpers.test("NPC services are recorded when their window opens", function()
    local guid = "Creature-0-1-0-0-6100-0000000001"
    mock.players.npc = nil
    local originalGUID = _G.UnitGUID
    local originalCanAttack = _G.UnitCanAttack
    _G.UnitGUID = function(unit)
        return unit == "npc" and guid or originalGUID(unit)
    end
    _G.UnitCanAttack = function()
        return false
    end

    mock.Fire("TAXIMAP_OPENED", 1)
    mock.canRepair = true
    mock.Fire("MERCHANT_SHOW")
    mock.Fire("MERCHANT_CLOSED")
    mock.canRepair = false
    mock.Fire("TAXIMAP_OPENED", 1)
    mock.RunTimers()

    -- Without a subtitle the second line holds the level, which names no trainer.
    mock.unitTooltips.npc = { "Groum Steinbart", "Stufe 30 Humanoid" }
    mock.Fire("TRAINER_SHOW")
    helpers.assertEqual(ns.Services.NpcServices.Text(ns.bestiaryDB.npcs[6100]), "Flugmeister, Lehrer, Reparatur")
    mock.unitTooltips.npc = { "Groum Steinbart", "Jägerlehrer", "Stufe 30 Humanoid" }
    mock.Fire("TRAINER_SHOW")
    mock.unitTooltips.npc = nil
    mock.RunTimers()

    _G.UnitGUID = originalGUID
    _G.UnitCanAttack = originalCanAttack

    local Services = ns.Services.NpcServices
    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.bestiary.npcs[6100]
        helpers.assertTrue(entry ~= nil, "npc recorded")
        helpers.assertEqual(entry.services, "flight,repair,trainer", "each service once")
        helpers.assertEqual(entry.trainer, "Jägerlehrer", "trainer subtitle")
        helpers.assertTrue(entry.spots ~= nil, "precise place")
    end
    local entry = ns.bestiaryDB.npcs[6100]
    helpers.assertEqual(Services.Text(entry), "Flugmeister, Jägerlehrer, Reparatur", "titles in order")

    -- The service filter of the bestiary only lists NPCs with a chosen service.
    local function npcRow()
        local row = mock.FindRowByKey(frame, "npc:6100")
        return row ~= nil and row:IsShown()
    end
    ns.db.filters.bestiaryServices = { flight = true }
    ns.UI.Book:Select("bestiary", 6100)
    helpers.assertTrue(npcRow(), "npc with service")
    ns.db.filters.bestiaryServices = { stable = true }
    ns.UI.Book:Select("bestiary", 6100)
    helpers.assertTrue(not npcRow(), "other service")
    ns.db.filters.bestiaryServices = {}
    ns.UI.Book:Select("bestiary", 1234)
    ns.UI.Book:Select("dashboard")

    local zone = ns.Services.Overview.Zone({ [1] = true })
    local listed = false
    for _, top in ipairs(zone.topServices) do
        listed = listed or top.id == 6100
    end
    helpers.assertTrue(listed, "overview lists the service")

    -- A capital has more NPCs with services than any other group shows, and an
    -- NPC seen only once is listed as well.
    for creatureID = 6101, 6120 do
        ns.bestiaryDB.npcs[creatureID] =
            { name = "Lehrer", services = "trainer", sightings = 50, maps = { [1] = true } }
    end
    zone = ns.Services.Overview.Zone({ [1] = true })
    helpers.assertEqual(#zone.topServices, 21, "every service npc listed")

    for creatureID = 6101, 6120 do
        ns.bestiaryDB.npcs[creatureID] = nil
    end
    for _, scope in ipairs(ns.recordScopes) do
        scope.bestiary.npcs[6100] = nil
    end
end)

helpers.test("Rare creatures keep their sightings and are reported", function()
    local guids = { "Creature-0-1-0-0-6200-0000000001", "Creature-0-1-0-0-6200-0000000002" }
    local current = guids[1]
    local originalGUID = _G.UnitGUID
    local originalClassification = _G.UnitClassification
    _G.UnitGUID = function(unit)
        return unit == "target" and current or originalGUID(unit)
    end
    _G.UnitClassification = function()
        return "rare"
    end
    local printed = {}
    local originalPrint = print
    _G.print = function(text)
        printed[#printed + 1] = text
    end
    local sounds = #mock.sounds

    ns.Services.Bestiary.Record("target")
    mock.RunTimers()
    local entry = ns.bestiaryDB.mobs[6200]
    entry.seen = tostring(os.time() - 3600)
    current = guids[2]
    ns.Services.Bestiary.Record("target")
    mock.RunTimers()

    _G.print = originalPrint
    _G.UnitGUID = originalGUID
    _G.UnitClassification = originalClassification

    helpers.assertEqual(#ns.Services.Bestiary.Sightings(entry), 2, "sightings")
    helpers.assertEqual(ns.Services.Bestiary.SightingGap(entry), 3600, "an hour between the sightings")
    helpers.assertEqual(#mock.sounds, sounds + 1, "one report within ten minutes")
    helpers.assertTrue(table.concat(printed, "\n"):find("Seltener Gegner", 1, true) ~= nil, "reported")

    entry.seen = table.concat({ 1000, 1000 + 7200, 1000 + 7200 + 3600 }, ",")
    helpers.assertEqual(ns.Services.Bestiary.SightingGap(entry), 5400, "average gap")

    local rare = 0
    for _, event in ipairs(ns.charDB.chronicle) do
        if event.k == "rare" and event.id == 6200 then
            rare = rare + 1
        end
    end
    helpers.assertEqual(rare, 1, "first sighting in the chronicle")

    for _, scope in ipairs(ns.recordScopes) do
        scope.bestiary.mobs[6200] = nil
    end
end)

helpers.test("The chronicle lists stored and derived events by day", function()
    local Chronicle = ns.Services.Chronicle
    local before = #ns.charDB.chronicle
    mock.Fire("PLAYER_LEVEL_UP", 13)
    mock.Fire("UI_INFO_MESSAGE", 0, "Entdeckt: Goldhain")
    mock.Fire("UI_INFO_MESSAGE", 0, "Nordhain entdeckt: 120 Erfahrung erhalten.")
    mock.Fire("UI_INFO_MESSAGE", 0, "Etwas anderes")
    mock.Fire("HEARTHSTONE_BOUND")
    mock.taxiNodes = { { name = "Sturmwind", state = 1 }, { name = "Seenhain", state = 0 } }
    mock.Fire("UI_INFO_MESSAGE", 0, "Neue Flugroute entdeckt!")
    mock.recap = { { spellId = 603, sourceGUID = "Creature-0-1-0-0-1234-0000000001" } }
    mock.Fire("PLAYER_DEAD")
    mock.RunTimers()
    mock.recap = {}
    mock.taxiNodes = {}

    local stored = {}
    for index = before + 1, #ns.charDB.chronicle do
        local event = ns.charDB.chronicle[index]
        stored[#stored + 1] = event.k .. "=" .. tostring(event.n or event.id)
    end
    helpers.assertEqual(
        table.concat(stored, " "),
        "level=13 discovery=Goldhain discovery=Nordhain bind=Goldhain flight=Seenhain death=1234"
    )
    helpers.assertEqual(#ns.characterDB.chronicle, #ns.sharedDB.bundle.chronicle, "both scopes")

    local events = Chronicle.Collect()
    local kinds = {}
    for _, event in ipairs(events) do
        kinds[event.kind] = (kinds[event.kind] or 0) + 1
    end
    helpers.assertTrue(kinds.creature and kinds.creature > 0, "creatures from the bestiary")
    helpers.assertTrue(kinds.item and kinds.item > 0, "items")

    local death
    for _, event in ipairs(events) do
        if event.kind == "death" then
            death = event
        end
    end
    helpers.assertEqual(Chronicle.Text(death), "Getötet von Waldwolf", "killer")
    helpers.assertEqual(death.target, 1234, "opens the killer")

    local days = Chronicle.Days(events)
    local today = Chronicle.DayKey(os.time())
    helpers.assertEqual(days[1].key, today, "newest day first")
    for index = 2, #days[1].events do
        helpers.assertTrue(days[1].events[index - 1].time <= days[1].events[index].time, "in order")
    end

    ns.db.filters.chronicleKinds = { level = true }
    ns.UI.Book:Select("chronicle")
    mock.RunTimers()
    local row = mock.FindRowByKey(frame, "day:" .. today)
    helpers.assertTrue(row ~= nil, "day row")
    helpers.assertTrue(row.entry.value:find("^1 ") ~= nil, "filtered to the level")
    row.__scripts.OnClick(row, "LeftButton")
    local eventRow = mock.Find(frame, function(widget)
        local entry = rawget(widget, "entry")
        return entry ~= nil and entry.text == "Stufe 13 erreicht" and widget:IsShown()
    end)
    helpers.assertTrue(eventRow ~= nil, "event row")
    ns.db.filters.chronicleKinds = {}
    ns.UI.Book:Select("dashboard")
end)

-- Creates a creature that drops an item in a named zone, plus a creature seen
-- only today, runs `fn` and removes them again.
local function withTestRecords(fn)
    ns.db.filters.manualZones.bestiaryZones = true
    local old = os.time() - 40 * 86400
    local now = os.time()
    mock.mapNames[630] = "Prüftal"
    for _, scope in ipairs(ns.recordScopes) do
        scope.bestiary.mobs[6300] = {
            name = "Prüfwolf",
            sightings = 1,
            firstSeen = old,
            lastSeen = old,
            maps = { [630] = true },
            loot = "6301:2",
            kills = 3,
        }
        scope.bestiary.mobs[6302] = { name = "Prüfneuling", sightings = 1, firstSeen = now, lastSeen = now }
        scope.items.items[6301] = { n = "Prüffell", q = 1, f = 2, s = old, l = old }
    end
    ns.DataChanged()

    local ok, err = pcall(fn)

    for _, scope in ipairs(ns.recordScopes) do
        scope.bestiary.mobs[6300], scope.bestiary.mobs[6302], scope.items.items[6301] = nil, nil, nil
    end
    mock.mapNames[630] = nil
    ns.db.filters.bestiaryDate = {}
    ns.DataChanged()
    assert(ok, err)
end

helpers.test("Prefixes find records by their connections", function()
    withTestRecords(function()
        local Search = ns.Services.Search
        local wolf, fur = ns.bestiaryDB.mobs[6300], ns.itemsDB.items[6301]
        local function matches(moduleID, record, id, input)
            return Search.MatchesRelations(moduleID, record, id, Search.Query(input))
        end

        helpers.assertTrue(matches("bestiary", wolf, 6300, "item:prüffell"), "creature drops the item")
        helpers.assertTrue(matches("compendium", fur, 6301, "mob:prüfwolf"), "item dropped by the creature")
        helpers.assertTrue(matches("compendium", fur, 6301, 'zone:"prüftal"'), "zone of the item's source")
        helpers.assertTrue(matches("bestiary", wolf, 6300, "zone:tal mob:wolf"), "every prefix must match")
        helpers.assertFalse(matches("bestiary", wolf, 6300, "zone:sturmwind"), "other zone")
        helpers.assertFalse(matches("books", {}, "x", "item:prüffell"), "tabs without the relation")

        local host = CreateFrame("Frame", nil, frame)
        local page = ns.Modules.SearchPage.Build(host)
        page:SetQuery("mob:prüfwolf")
        helpers.assertTrue(rowIn(page.results, "item:6301") ~= nil, "search tab lists the drop")
        helpers.assertTrue(rowIn(page.results, "creature:6300") ~= nil, "and the creature itself")
        helpers.assertTrue(rowIn(page.results, "creature:6302") == nil, "but no other creature")
        host:Hide()
    end)
end)

helpers.test("The date filter keeps what was seen in the chosen period", function()
    withTestRecords(function()
        local host = CreateFrame("Frame", nil, frame)
        local view = ns.Modules.BestiaryBrowser.Build(host)
        ns.db.filters.bestiaryDate = { preset = "today" }
        view:Refresh()
        helpers.assertTrue(rowIn(view.scroll, "mob:6302") ~= nil, "seen today")
        helpers.assertEqual(rowIn(view.scroll, "mob:6300"), nil, "seen 40 days ago")

        local day = 86400
        local today = ns.Util.StartOfDay(time())
        ns.db.filters.bestiaryDate = { preset = "range", from = today - 45 * day, to = today - 35 * day }
        view:Refresh()
        helpers.assertTrue(rowIn(view.scroll, "mob:6300") ~= nil, "seen inside the period")
        helpers.assertEqual(rowIn(view.scroll, "mob:6302"), nil, "seen after the period")
        helpers.assertEqual(ns.Widgets.Facets.DateSpan(ns.db.filters.bestiaryDate), today - 45 * day)
        host:Hide()
    end)
end)

helpers.test("The period dialog reads typed dates", function()
    local first, last
    local dialog = ns.Widgets.OpenDateRange(nil, nil, function(from, to)
        first, last = from, to
    end)
    helpers.assertTrue(dialog:IsShown(), "dialog open")
    helpers.assertEqual(dialog.from:GetText(), "", "no start yet")

    dialog.from:SetText("31.02.2026")
    dialog.accept.__scripts.OnClick(dialog.accept)
    helpers.assertTrue(dialog:IsShown(), "an impossible day keeps the dialog open")
    helpers.assertEqual(first, nil)
    helpers.assertEqual(
        dialog.hint:GetText(),
        ns.L["Unknown date. Example: %s"]:format(ns.Util.FormatDateInput(time()))
    )

    dialog.from:SetText("20.03.2026")
    dialog.to:SetText("2026-03-10")
    dialog.from.__scripts.OnEnterPressed(dialog.from)
    helpers.assertFalse(dialog:IsShown(), "applied")
    helpers.assertEqual(first, time({ year = 2026, month = 3, day = 10, hour = 0 }), "swapped start")
    helpers.assertEqual(last, time({ year = 2026, month = 3, day = 20, hour = 0 }), "swapped end")
end)

helpers.test("Notes can be filtered by tag and date", function()
    local Notes = ns.Services.Notes
    local tagged = Notes.Create({ title = "Prüfnotiz Erz", tags = { "erz" } })
    local plain = Notes.Create({ title = "Prüfnotiz Kräuter", tags = { "kräuter" } })
    ns.charDB.notes[plain].created, ns.charDB.notes[plain].updated = time() - 40 * 86400, time() - 40 * 86400

    local host = CreateFrame("Frame", nil, frame)
    local list = ns.Modules.NotesList.Build(host, function() end, function() end)
    local function ids()
        list:Refresh()
        local found = {}
        for _, row in ipairs(list.list.data) do
            found[row.key or ""] = true
        end
        return found
    end

    ns.db.filters.notesTags = { erz = true }
    local found = ids()
    helpers.assertTrue(found["note:" .. tagged], "tagged note")
    helpers.assertFalse(found["note:" .. plain] == true, "other tag")

    ns.db.filters.notesTags = {}
    ns.db.filters.notesDate = { preset = "week" }
    found = ids()
    helpers.assertTrue(found["note:" .. tagged], "written today")
    helpers.assertFalse(found["note:" .. plain] == true, "written long ago")

    helpers.assertTrue(
        ns.Services.Search.MatchesRelations(
            "notes",
            ns.charDB.notes[tagged],
            tagged,
            ns.Services.Search.Query("tag:erz")
        ),
        "tag prefix"
    )

    ns.db.filters.notesDate = {}
    Notes.Delete(tagged)
    Notes.Delete(plain)
    host:Hide()
end)

helpers.test("With the option, zone filters follow the player until they are chosen by hand", function()
    local mobs, filters = ns.bestiaryDB.mobs, ns.db.filters
    local previousKind, previousGroup = filters.bestiary, filters.bestiaryGroup
    filters.bestiary, filters.bestiaryGroup = "mob", "none"
    ns.db.options.zoneFiltersFollow = true
    filters.manualZones.bestiaryZones = nil
    wipe(filters.bestiaryZones)
    mock.mapNames[2] = "Westfall"
    mobs[9201] = { name = "Hiesig", maps = { [1] = true } }
    mobs[9202] = { name = "Fremd", maps = { [2] = true } }

    local view = ns.Modules.BestiaryBrowser.Build(CreateFrame("Frame", nil, frame))
    view:Refresh()
    local function shown()
        local names = {}
        for _, row in ipairs(view.scroll.data) do
            if row.creatureID == 9201 or row.creatureID == 9202 then
                names[#names + 1] = row.text
            end
        end
        return table.concat(names, ",")
    end

    local bar = view.bar
    helpers.assertTrue(bar ~= nil and bar.reset ~= nil, "reset button")
    helpers.assertEqual(shown(), "Hiesig", "only the current zone")
    local current, dropdown = mock.MenuItem("Zone", "@current")
    helpers.assertTrue(current.isSelected("@current"), "the menu shows the automatic choice")
    helpers.assertTrue(dropdown.__isDefault(), "following is the default")
    bar:Sync()
    helpers.assertFalse(bar.reset:IsEnabled(), "nothing to reset")

    mock.MenuItem("Zone", "Westfall").setSelected("Westfall")
    helpers.assertEqual(shown(), "Fremd,Hiesig", "a choice adds to the current zone")
    helpers.assertTrue(filters.manualZones.bestiaryZones, "chosen by hand")
    mock.MenuItem("Gruppieren nach", "zone").setSelected("zone")
    bar:Sync()
    helpers.assertTrue(bar.reset:IsEnabled(), "something to reset")

    bar.reset.__scripts.OnClick(bar.reset)
    helpers.assertEqual(filters.manualZones.bestiaryZones, nil, "follows the player again")
    helpers.assertEqual(filters.bestiaryGroup, "none", "grouping reset")
    helpers.assertEqual(shown(), "Hiesig", "the current zone again")
    helpers.assertFalse(bar.reset:IsEnabled(), "all reset")

    mock.MenuItem("Zone", nil).setSelected(nil)
    helpers.assertEqual(shown(), "Fremd,Hiesig", "every zone is kept as a choice")
    helpers.assertTrue(filters.manualZones.bestiaryZones, "every zone was chosen by hand")

    mobs[9201], mobs[9202] = nil, nil
    filters.bestiary, filters.bestiaryGroup = previousKind, previousGroup
    filters.manualZones.bestiaryZones = nil
    wipe(filters.bestiaryZones)
    ns.db.options.zoneFiltersFollow = false
    mock.mapNames[2] = nil
end)

helpers.test("An empty list names the filters that hide its entries", function()
    local data, filters = ns.charDB, ns.db.filters
    local saved = data.fishing
    data.fishing = {}
    filters.manualZones.fishingZones = nil
    wipe(filters.fishingZones)

    local view = ns.Modules.FishingBrowser.Build(CreateFrame("Frame", nil, frame))
    local function emptyText()
        view:Refresh()
        return view.scroll.emptyLabel:GetText()
    end
    helpers.assertEqual(emptyText(), "Keine Einträge", "nothing recorded")

    data.fishing.a = { mapID = 2, subzone = "", catches = 1, firstSeen = 1 }
    mock.MenuItem("Zone", "@current").setSelected("@current")
    helpers.assertEqual(
        emptyText(),
        "Keine Einträge für diese Filter. Der Zurücksetzen-Knopf zeigt wieder alles.",
        "a chosen filter"
    )

    ns.db.options.zoneFiltersFollow = true
    filters.manualZones.fishingZones = nil
    wipe(filters.fishingZones)
    helpers.assertEqual(
        emptyText(),
        "Keine Einträge in Elwynn Forest. Wähle im Zonenfilter „Alle“, um alle Zonen zu sehen.",
        "the followed zone"
    )

    ns.db.options.zoneFiltersFollow = false
    view:Refresh()
    helpers.assertTrue(#view.scroll.data > 0, "every zone without the option")
    data.fishing = saved
end)

helpers.test("Grouping resets to the default of its list", function()
    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.RecipesBrowser.Build(host)
    local item, dropdown = mock.MenuItem("Gruppieren nach", "none")
    helpers.assertTrue(dropdown.__isDefault(), "recipes are grouped by profession by default")
    item.setSelected("none")
    helpers.assertFalse(dropdown.__isDefault(), "changed")
    dropdown.__resetFilters()
    helpers.assertEqual(ns.db.filters.recipesGroup, "profession", "back to the profession")
    helpers.assertTrue(view ~= nil)
    host:Hide()
end)

helpers.test("Scrolling draws only the rows that show another entry", function()
    local host = CreateFrame("Frame", nil, frame)
    local list = ns.Widgets.CreateScrollList(host, { rowHeight = 30 })
    list.scroll:SetSize(200, 300)
    local data = {}
    for index = 1, 100 do
        data[index] = { key = "row:" .. index, text = "Zeile " .. index }
    end
    list:SetData(data)

    local drawn = 0
    for _, row in ipairs(list.slots) do
        local setEntry = row.SetEntry
        row.SetEntry = function(self, entry)
            drawn = drawn + 1
            setEntry(self, entry)
        end
    end

    local function scrollTo(position)
        list.scroll:SetVerticalScroll(position)
        list.scroll.__scripts.OnVerticalScroll(list.scroll, position)
    end

    scrollTo(10)
    helpers.assertEqual(drawn, 0, "the same rows stay")
    scrollTo(30)
    helpers.assertEqual(drawn, 1, "one row moves to the end")
    list:SetSelected("row:5")
    helpers.assertEqual(drawn, 1, "selecting draws nothing")
    local selected = 0
    for _, row in ipairs(list.slots) do
        selected = selected + (row.selectedTexture:IsShown() and 1 or 0)
    end
    helpers.assertEqual(selected, 1, "one row is marked")
    host:Hide()
end)

helpers.test("Creature portraits are saved and only visible ones are loaded", function()
    local Portraits = ns.UI.Portraits
    local saved = ns.db.portraits
    saved[7777] = 4242
    local known = frame:CreateTexture()
    Portraits.Set(known, 7777, "fallback")
    mock.RunTimers()
    helpers.assertEqual(known:GetTexture(), "portrait:4242", "a saved portrait needs no model")

    mock.displayIDs[7778], mock.displayIDs[7779] = 99, 98
    local shown, gone = frame:CreateTexture(), frame:CreateTexture()
    Portraits.Set(shown, 7778, "fallback")
    Portraits.Set(gone, 7779, "fallback")
    Portraits.Release(gone)
    mock.RunTimers()
    helpers.assertEqual(saved[7778], 99, "a loaded portrait is saved")
    helpers.assertEqual(shown:GetTexture(), "portrait:99")
    helpers.assertEqual(saved[7779], nil, "a portrait nobody shows is not loaded")

    Portraits.Release(known)
    Portraits.Release(shown)
    saved[7777], saved[7778] = nil, nil
    mock.displayIDs[7778], mock.displayIDs[7779] = nil, nil
end)

helpers.test("Hidden portraits are freed only beyond the limit, oldest first", function()
    local Portraits = ns.UI.Portraits
    local saved = ns.db.portraits
    local textures = {}
    for index = 1, 101 do
        saved[80000 + index] = 500 + index
        textures[index] = frame:CreateTexture()
        textures[index]:Hide()
        Portraits.Set(textures[index], 80000 + index, "fallback")
    end
    mock.RunTimers()

    helpers.assertEqual(textures[1]:GetTexture(), nil, "the oldest hidden portrait is freed")
    local kept = 0
    for index = 1, 101 do
        kept = kept + (textures[index]:GetTexture() and 1 or 0)
    end
    helpers.assertTrue(kept >= 80, "most of them stay")
    helpers.assertEqual(textures[101]:GetTexture(), "portrait:601", "the newest stays")

    for index = 1, 101 do
        Portraits.Release(textures[index])
        saved[80000 + index] = nil
    end
end)

helpers.test("Timing is turned on and off on its own", function()
    local options = ns.db.options
    local debug = options.debug
    helpers.assertFalse(options.timing, "off by default")
    SlashCmdList.FOREVERFIELDBOOK("timing")
    helpers.assertTrue(options.timing, "on")
    helpers.assertEqual(options.debug, debug, "the debug mode stays as it was")
    SlashCmdList.FOREVERFIELDBOOK("timing")
    helpers.assertFalse(options.timing, "off again")
end)

helpers.test("Goals follow their records, are reached once and live on the overview", function()
    local Goals = ns.Services.Goals
    local mobs = ns.bestiaryDB.mobs
    local getItemCount = C_Item.GetItemCount
    local owned = 0
    C_Item.GetItemCount = function()
        return owned
    end
    mobs[9100] = { name = "Schreckenswolf", kills = 10, loot = "4242:2", maps = {} }
    mock.RunTimers()

    helpers.assertFalse(Goals.Toggle("encounters", "Player-1"), "encounters cannot be goals")
    helpers.assertTrue(Goals.Toggle("compendium", 4242), "item set")
    helpers.assertTrue(Goals.Toggle("bestiary", 9100), "creature set")
    helpers.assertTrue(Goals.Has("compendium", 4242))

    local list = Goals.List()
    helpers.assertEqual(#list, 2)
    for _, goal in ipairs(list) do
        helpers.assertFalse(goal.reached, goal.key .. " open")
    end
    local byKey = {}
    for _, goal in ipairs(list) do
        byKey[goal.key] = goal
    end
    helpers.assertEqual(byKey["compendium:4242"].value, "20.0%", "best drop chance")
    -- The client resolves the plural; the mock keeps it as written.
    helpers.assertEqual(byKey["bestiary:9100"].value:match("^%d+"), "1", "the creature still owes the item")

    ns.UI.Book:Select("goals")
    local tabs = mock.Find(frame, function(widget)
        return rawget(widget, "totalHeight") ~= nil
    end)
    helpers.assertEqual(tabs:GetActive(), "goals", "the goals have a tab")
    helpers.assertTrue(mock.FindRowByKey(frame, "item:4242") ~= nil, "the goal is listed")

    owned = 1
    mobs[9100].lastKill = time() + 1
    ns.DataChanged()
    mock.RunTimers()
    helpers.assertEqual(select(2, Goals.Counts()), 2, "both reached")
    local reachedAt = Goals.Get("compendium", 4242).reached
    owned = 0
    ns.DataChanged()
    mock.RunTimers()
    helpers.assertEqual(Goals.Get("compendium", 4242).reached, reachedAt, "a reached goal stays reached")

    helpers.assertEqual(Goals.ClearReached(), 2)
    helpers.assertEqual(next(ns.charDB.goals), nil, "nothing left")

    ns.UI.Book:Select("dashboard")
    mobs[9100] = nil
    C_Item.GetItemCount = getItemCount
    ns.DataChanged()
    mock.RunTimers()
end)

helpers.test("Recording can be turned off by category and paused", function()
    local Bestiary = ns.Services.Bestiary
    local recording = ns.db.options.recording
    local originalGUID = _G.UnitGUID
    local creature
    _G.UnitGUID = function(unit)
        if unit == "target" then
            return "Creature-0-1-0-0-" .. creature .. "-0000000001"
        end
        return originalGUID(unit)
    end

    local function target(creatureID)
        creature = creatureID
        mock.Fire("PLAYER_TARGET_CHANGED")
        mock.RunTimers()
    end

    recording.bestiary = false
    target(7101)
    helpers.assertEqual(Bestiary.Find(7101), nil, "a turned off category records nothing")
    helpers.assertTrue(Bestiary.Get("mob", 1234) ~= nil, "recorded data stays")
    helpers.assertTrue(ns.IsRecording("items"), "other categories go on")

    recording.bestiary = true
    ns.SetRecordingPaused(true)
    target(7102)
    helpers.assertEqual(Bestiary.Find(7102), nil, "the pause records nothing")
    helpers.assertTrue(not ns.IsRecording(), "the pause also stops records without a category")

    ns.SetRecordingPaused(false)
    target(7103)
    helpers.assertTrue(Bestiary.Find(7103) ~= nil, "recording resumes")

    _G.UnitGUID = originalGUID
    for _, scope in ipairs(ns.recordScopes) do
        scope.bestiary.mobs[7103] = nil
        scope.bestiary.npcs[7103] = nil
    end
    ns.DataChanged()
    mock.RunTimers()
end)

-- Runs last: the tab builds a sort menu, which tests of other menus would find first.
helpers.test("The professions tab lists crafts, known recipes and the reagents to plan", function()
    -- The first profession makes the recorded recipes; the others have none.
    local originalInfo = _G.GetProfessionInfo
    _G.GetProfessionInfo = function(index)
        if index == 1 then
            return "Kräuterkunde", 136245, 12, 75, 1, 0, 181, 0
        end
        return originalInfo(index)
    end
    mock.Fire("TRADE_SKILL_SHOW")
    mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-UI", 9001)
    mock.Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 12345, quantity = 2 })
    mock.RunTimers()
    local made = ns.Services.Crafting.Get(9001).q

    ns.UI.Book:Select("crafting", 9001)
    mock.RunTimers()

    local row = mock.FindRowByKey(frame, "crafting:9001")
    helpers.assertTrue(row ~= nil, "crafted recipe listed")
    helpers.assertEqual(row.entry.value, "x" .. made, "items made")
    local function professionLine(name)
        return mock.Find(frame, function(widget)
            local shown = rawget(widget, "profession")
            return shown ~= nil and shown.name == name and widget:IsShown()
        end)
    end
    local profession = professionLine("Kräuterkunde")
    helpers.assertTrue(profession ~= nil, "profession with its skill above the list")
    helpers.assertEqual(profession.value:GetText(), "12/75", "skill")
    helpers.assertEqual(professionLine("Beruf 5"), nil, "professions without recipes are left out")
    profession.__scripts.OnClick(profession)
    helpers.assertTrue(ns.db.filters.craftingProfessions["Kräuterkunde"], "click filters by the profession")
    profession.__scripts.OnClick(profession)
    helpers.assertEqual(next(ns.db.filters.craftingProfessions), nil, "second click shows all again")

    local reagent = mock.FindRowByKey(frame, "material:777")
    helpers.assertTrue(reagent ~= nil, "reagent of the calculator")
    helpers.assertEqual(reagent.entry.value, "2 / 2", "owned of needed")
    helpers.assertTrue(mock.FindRowByKey(frame, "price:cost") ~= nil, "cost and profit")
    helpers.assertTrue(mock.FindRowByKey(frame, "character:" .. ns.Compat.PlayerFullName()) ~= nil, "per character")

    local function shownRow(key)
        return mock.Find(frame, function(widget)
            local entry = rawget(widget, "entry")
            return entry ~= nil and entry.key == key and widget:IsShown()
        end)
    end
    mock.MenuItem(ns.L["Status"], "never").setSelected("never")
    helpers.assertEqual(ns.db.filters.craftingStatus, "never", "status saved")
    helpers.assertEqual(shownRow("crafting:9001"), nil, "crafted recipes are hidden")
    mock.MenuItem(ns.L["Status"], "crafted").setSelected("crafted")
    helpers.assertTrue(shownRow("crafting:9001") ~= nil, "crafted recipes are back")
    ns.UI.Book:Select("dashboard")
    _G.GetProfessionInfo = originalInfo
end)

helpers.test("The errands show a tree of what to craft and to buy", function()
    -- Every quest shows here, also without anything to craft.
    ns.db.options.errandsAllQuests = true
    local Errands = ns.Services.Errands
    local recipes, known = ns.characterScope.recipes.recipes, ns.characterDB.meta.recipesKnown
    -- The reagent 777 of recipe 9001 is crafted from 888 by recipe 9100.
    recipes[9100] = { n = "Zwischenstufe", p = "Kräuterkunde", o = 777, r = "888:3", s = 1 }
    known[9100] = true
    local originalCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(itemID)
        return ({ [12345] = 1, [888] = 4 })[itemID] or 0
    end
    local function shownRow(key)
        for _, widget in ipairs(mock.frames) do
            local entry = rawget(widget, "entry")
            if entry and entry.key == key and widget:IsShown() then
                return widget
            end
        end
    end

    ns.UI.Book:Select("crafting", 9001)
    mock.RunTimers()
    local add = mock.FindButtonByText(frame, "Zu den Besorgungen")
    helpers.assertTrue(add ~= nil and add:IsShown(), "button in the detail view")
    add:GetScript("OnClick")(add)
    mock.RunTimers()

    local perCraft = Errands.PerCraft(9001, recipes[9001])
    helpers.assertEqual(Errands.Entries()[1].n, perCraft, "one craft planned")
    helpers.assertTrue(ns.db.errands.shown, "the window opens")

    Errands.Entries()[1].n = 5
    local roots, totals = Errands.Tree()
    local root = roots[1]
    local crafts = math.ceil(4 / perCraft)
    helpers.assertEqual(root.have, 1, "one in the bags")
    helpers.assertEqual(root.crafts, crafts, "crafts for the rest")
    local reagent = root.children[1]
    helpers.assertEqual(reagent.itemID, 777, "reagent below the errand")
    helpers.assertEqual(reagent.need, 2 * crafts, "reagents of all crafts")
    helpers.assertEqual(reagent.recipeID, 9100, "a reagent the character can craft")
    local base = reagent.children[1]
    helpers.assertEqual(base.itemID, 888, "its own reagent")
    helpers.assertEqual(base.need, 3 * reagent.crafts, "for every craft of the reagent")
    helpers.assertEqual(base.have, 4, "taken from the bags")
    helpers.assertEqual(base.missing, base.need - 4, "the rest is obtained")
    helpers.assertEqual(totals.unpriced, 1, "no merchant sells it")

    ns.DataChanged()
    helpers.assertTrue(shownRow("errand:12345") ~= nil, "errand row")
    helpers.assertTrue(shownRow("errand:12345>777>888") ~= nil, "tree rows")
    helpers.assertEqual(shownRow("errand:12345>777>888").entry.indent, 36, "indented by depth")
    helpers.assertEqual(shownRow("errand:12345>777>888").entry.aside, "Unbekannte Quelle", "its source on its line")
    helpers.assertEqual(
        shownRow("errand:12345>777>888").entry.valueColor[1],
        1,
        "red, as nothing tells how to obtain it"
    )
    helpers.assertTrue(shownRow("errand:12345>777").entry.aside:find("^%d+x$") ~= nil, "crafts on the line")
    helpers.assertTrue(
        shownRow("errand:12345>777").entry.icon:find("BlackSmithing", 1, true) ~= nil,
        "marked as crafted instead of its icon"
    )
    helpers.assertTrue(shownRow("errand:12345>777").entry.iconPlain, "without a border")
    helpers.assertEqual(
        shownRow("errand:12345>777").entry.valueColor,
        ns.UI.Theme.colors.text,
        "an item to craft is not red"
    )
    helpers.assertTrue(
        shownRow("errand:12345>777").entry.note:find("herstellen", 1, true) ~= nil,
        "in words in the tooltip"
    )

    -- An item that drops names the creature with the best chance and how many
    -- others drop it, on its own line.
    local mobs = ns.bestiaryDB.mobs
    mobs[4001] = { name = "Erzgolem", kills = 10, sightings = 10, loot = "888:4", maps = {} }
    mobs[4002] = { name = "Steinwurm", kills = 0, sightings = 1, loot = "888:1", maps = {} }
    ns.DataChanged()
    local drops = shownRow("errand:12345>777>888")
    helpers.assertTrue(drops.entry.aside:find("Erzgolem (+1)", 1, true) ~= nil, "the best creature and the others")
    helpers.assertTrue(drops.entry.note:find("Beute: Erzgolem (+1)", 1, true) == 1, "in words in the tooltip")
    helpers.assertEqual(shownRow("errand:12345>777>888>drop:4001"), nil, "no rows of creatures")
    helpers.assertFalse(drops.foldArrow:IsShown(), "the item does not fold")
    local tabs = mock.Find(frame, function(widget)
        return rawget(widget, "totalHeight") ~= nil
    end)
    mobs[4001], mobs[4002] = nil, nil
    ns.DataChanged()

    -- A click folds the reagents of an item in and out; the buttons fold all.
    local middle = shownRow("errand:12345>777")
    helpers.assertTrue(middle.foldArrow:IsShown(), "open by default")
    helpers.assertEqual(middle.foldArrow:GetAtlas(), "common-button-list-minus", "with a minus")
    helpers.assertFalse(shownRow("errand:12345>777>888").foldArrow:IsShown(), "no sign without reagents")
    middle:GetScript("OnClick")(middle, "LeftButton")
    helpers.assertEqual(shownRow("errand:12345>777>888"), nil, "folded in")
    helpers.assertEqual(shownRow("errand:12345>777").foldArrow:GetAtlas(), "common-button-list-plus", "with a plus")
    helpers.assertTrue(shownRow("errand:12345") ~= nil, "the errand stays")
    middle = shownRow("errand:12345>777")
    middle:GetScript("OnClick")(middle, "LeftButton")
    helpers.assertTrue(shownRow("errand:12345>777>888") ~= nil, "folded out")
    -- Ctrl-click opens the item instead of folding it, also in a closed Fieldbook.
    ns.UI.Book:Close()
    mock.controlDown = true
    middle = shownRow("errand:12345>777")
    middle:GetScript("OnClick")(middle, "LeftButton")
    mock.controlDown = false
    helpers.assertTrue(ns.UI.Book:IsOpen(), "the Fieldbook opens")
    helpers.assertEqual(tabs:GetActive(), "compendium", "Ctrl-click opens the item")
    helpers.assertTrue(shownRow("errand:12345>777>888") ~= nil, "without folding it")
    local window = mock.Find(UIParent, function(widget)
        return rawget(widget, "foldKeys") ~= nil
    end)
    window.collapseAll:GetScript("OnClick")(window.collapseAll)
    helpers.assertEqual(shownRow("errand:12345>777"), nil, "all folded in")
    window.expandAll:GetScript("OnClick")(window.expandAll)
    helpers.assertTrue(shownRow("errand:12345>777>888") ~= nil, "all folded out")

    local errandRow = shownRow("errand:12345")
    errandRow:GetScript("OnClick")(errandRow, "RightButton")
    helpers.assertEqual(mock.contextMenu.owner, errandRow, "a right-click opens the menu of the row")
    mock.ContextMenu()["Entfernen"].run()
    helpers.assertEqual(#Errands.Entries(), 1, "removing asks first")
    local question = mock.popups[#mock.popups]
    helpers.assertTrue(question.text:find(ns.Services.Items.Name(12345), 1, true) ~= nil, "the question names the item")
    question.dialog.OnAccept()
    helpers.assertEqual(#Errands.Entries(), 0, "right-click removes the errand")
    -- Without the question the errand goes at once.
    Errands.Add(12345, 1)
    ns.db.options.confirmErrandRemove = false
    errandRow = shownRow("errand:12345")
    errandRow:GetScript("OnClick")(errandRow, "RightButton")
    mock.ContextMenu()["Entfernen"].run()
    helpers.assertEqual(#Errands.Entries(), 0, "removed without asking")
    ns.db.options.confirmErrandRemove = true

    -- The grip resizes the window and keeps its size.
    window.grip:GetScript("OnMouseDown")(window.grip)
    window:SetSize(400, 300)
    window.grip:GetScript("OnMouseUp")(window.grip)
    helpers.assertEqual(ns.db.errands.width, 400, "width is saved")
    helpers.assertEqual(ns.db.errands.height, 300, "height is saved")
    -- The lock keeps the size as well.
    window.lock:GetScript("OnClick")(window.lock)
    helpers.assertFalse(window.grip:IsShown(), "no grip while locked")
    window.lock:GetScript("OnClick")(window.lock)
    helpers.assertTrue(window.grip:IsShown(), "grip again when unlocked")

    -- Items and recipes are added from their tabs with an amount.
    ns.UI.Book:Select("compendium", 12345)
    mock.RunTimers()
    local cart = mock.Find(frame, function(widget)
        return rawget(widget, "SetItem") ~= nil and widget:IsShown() and rawget(widget, "itemID") == 12345
    end)
    helpers.assertTrue(cart ~= nil, "cart button of a craftable item")
    cart:GetScript("OnClick")(cart)
    local popup = mock.Find(UIParent, function(widget)
        return rawget(widget, "owner") == cart and widget:IsShown()
    end)
    helpers.assertTrue(popup ~= nil, "amount field opens")
    helpers.assertEqual(rawget(popup, "__strata"), "FULLSCREEN_DIALOG", "above the Fieldbook window")
    local amount = popup.amount
    helpers.assertEqual(amount:GetText(), "1", "amount starts at one")
    amount:SetText("3")
    amount:GetScript("OnEnterPressed")(amount)
    helpers.assertEqual(Errands.Entries()[1].i, 12345, "item added")
    helpers.assertEqual(Errands.Entries()[1].n, 3, "with its amount")
    Errands.Remove(Errands.Entries()[1])
    helpers.assertEqual(#Errands.Entries(), 0, "removed")

    -- A quest adds the result of a known recipe it names, and an unknown recipe
    -- to learn first.
    local active = ns.recipesDB.recipes
    active[9100] = recipes[9100]
    active[9200] = { n = "Geheimrezept", p = "Kräuterkunde", o = 999, r = "", s = 1 }
    ns.charDB.quests[9300] = {
        n = "Bestellung",
        m = 1,
        turnins = 0,
        o = {
            { text = "Zwischenstufe", count = 4 },
            { text = "Geheimrezept", count = 1 },
            { text = "Sprengpulver", count = 16, item = true },
            { text = "Kobolde getötet", count = 5 },
        },
    }
    ns.DataChanged()
    local needs = Errands.QuestNeeds(9300)
    helpers.assertEqual(#needs, 3, "three needs, no kills")
    helpers.assertEqual(needs[1].i, 777, "the result of the known recipe")
    helpers.assertEqual(needs[1].n, 4, "as often as the objective asks")
    helpers.assertEqual(needs[1].r, 9100, "made by that recipe")
    helpers.assertEqual(needs[2].l, 9200, "the unknown recipe to learn")
    helpers.assertEqual(needs[3].t, "Sprengpulver", "an item never seen by its name")
    helpers.assertEqual(needs[3].n, 16, "with its amount")

    ns.UI.Book:Select("quests", 9300)
    mock.RunTimers()
    local questButton = mock.Find(frame, function(widget)
        return rawget(widget, "SetQuest") ~= nil and widget:IsShown()
    end)
    helpers.assertTrue(questButton ~= nil, "errand button of the quest")
    questButton:GetScript("OnClick")(questButton)
    mock.RunTimers()
    helpers.assertEqual(#Errands.Entries(), 3, "the quest's needs are added")
    -- They are grouped below the quest.
    local group = shownRow("errand:quest:9300")
    helpers.assertTrue(group ~= nil, "a row for the quest")
    helpers.assertEqual(group.entry.text, "Bestellung", "named after the quest")
    helpers.assertEqual(group.entry.value, "0/3", "none of its errands done")
    local unseen = shownRow("errand:quest:9300>name:Sprengpulver")
    helpers.assertTrue(unseen ~= nil, "a row for the item never seen")
    helpers.assertEqual(unseen.entry.value, "0/16", "nothing of it yet")
    helpers.assertEqual(unseen.entry.indent, 18, "below the quest")
    helpers.assertEqual(unseen.entry.aside, "Noch nie gesehen", "marked on its line")
    helpers.assertEqual(unseen.entry.valueColor[1], 1, "red, as it blocks the quest")
    helpers.assertEqual(group.entry.color, ns.UI.Theme.colors.accent, "the quest heads its errands in gold")
    helpers.assertEqual(group.entry.icon, nil, "without an icon")
    helpers.assertTrue(
        unseen.entry.icon:find("QuestionMark", 1, true) ~= nil,
        "a question mark for the item never seen"
    )
    -- Once found, the item is recorded and the errand counts it.
    ns.itemsDB.items[4600] = { n = "Sprengpulver", f = 1, s = 1 }
    ns.DataChanged()
    helpers.assertEqual(shownRow("errand:quest:9300>name:Sprengpulver"), nil, "no longer by name")
    helpers.assertTrue(shownRow("errand:quest:9300>4600") ~= nil, "but as the recorded item")
    ns.itemsDB.items[4600] = nil
    ns.DataChanged()
    local learn = shownRow("errand:quest:9300>learn:9200")
    helpers.assertTrue(learn ~= nil, "a row to learn the recipe")
    helpers.assertEqual(learn.entry.value, "0/1", "not learned yet")
    helpers.assertEqual(learn.entry.moduleID, "recipes", "opens the recipe")
    known[9200] = true
    ns.DataChanged()
    local learned = shownRow("errand:quest:9300>learn:9200").entry
    helpers.assertEqual(learned.value, "1/1", "learned")
    helpers.assertTrue(learned.icon:find("ReadyCheck-Ready", 1, true) ~= nil, "ticked instead of its icon")
    helpers.assertEqual(shownRow("errand:quest:9300").entry.value, "1/3", "one errand of the quest done")
    helpers.assertEqual(Errands.QuestNeeds(9300)[2].i, 999, "a learned recipe is crafted")

    -- A quest already on the list is added again only after asking.
    local asked = #mock.popups
    questButton:GetScript("OnClick")(questButton)
    helpers.assertEqual(#mock.popups, asked + 1, "asks first")
    helpers.assertEqual(#Errands.Entries(), 3, "nothing added before the answer")
    mock.popups[#mock.popups].dialog.OnAccept()
    helpers.assertEqual(#Errands.Entries(), 4, "the learn errand is not added twice")
    helpers.assertEqual(Errands.Entries()[3].n, 32, "an item by name is wanted more often")

    -- An errand of your own stays apart from the quest.
    Errands.Add(777, 1)
    helpers.assertEqual(#Errands.Entries(), 5, "not merged into the quest")
    helpers.assertTrue(shownRow("errand:777") ~= nil, "a row of its own")

    -- The menu of the quest removes all of its errands.
    ns.db.options.confirmErrandRemove = false
    group = shownRow("errand:quest:9300")
    group:GetScript("OnClick")(group, "RightButton")
    helpers.assertEqual(mock.ContextMenu()["In Gruppe verschieben"], nil, "quest errands stay with their quest")
    mock.ContextMenu()["Entfernen"].run()
    ns.db.options.confirmErrandRemove = true
    helpers.assertEqual(#Errands.Entries(), 1, "only your own errand is left")
    Errands.Remove(Errands.Entries()[1])
    ns.charDB.quests[9300], active[9100], active[9200], known[9200] = nil, nil, nil, nil

    SlashCmdList.FOREVERFIELDBOOK("errands")
    helpers.assertFalse(ns.db.errands.shown, "/ff errands closes it")

    C_Item.GetItemCount = originalCount
    recipes[9100], known[9100] = nil, nil
    ns.UI.Book:Select("dashboard")
    ns.db.options.errandsAllQuests = false
end)

helpers.test("Tracked errands take the bag stock before hidden ones", function()
    local Errands = ns.Services.Errands
    local meta = ns.characterDB.meta
    local saved = meta.errands
    local originalCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(itemID)
        return itemID == 6889 and 1 or 0
    end

    -- The hidden errand comes first in the list, the tracked one last.
    meta.errands = {
        { i = 6889, n = 5, h = true },
        { i = 6889, n = 5 },
        { i = 6889, n = 5, w = true },
    }
    local roots = Errands.Tree()
    helpers.assertEqual(roots[3].have, 1, "the tracked errand gets the item")
    helpers.assertEqual(roots[1].have, 0, "the hidden errand gets nothing")
    helpers.assertEqual(roots[1].errand.h, true, "the order of the list stays")

    meta.errands[3].w = nil
    roots = Errands.Tree()
    helpers.assertEqual(roots[2].have, 1, "a shown errand before a hidden one")
    helpers.assertEqual(roots[1].have, 0, "the hidden errand still gets nothing")

    C_Item.GetItemCount = originalCount
    meta.errands = saved
end)

helpers.test("Background and border can be set for each small window", function()
    if not ns.db.errands.shown then
        ns.UI.Errands.ToggleShown()
    end
    local function windowOf(settings)
        for _, widget in ipairs(mock.frames) do
            local get = rawget(widget, "settings")
            if type(get) == "function" and get() == settings then
                return widget
            end
        end
    end
    local errands, target = windowOf(ns.db.errands), windowOf(ns.db.targetInfo)
    helpers.assertEqual(errands.__backdropColor[4], 0.94, "standard opacity")
    helpers.assertEqual(errands.__borderColor[4], 1, "border by default")

    local panel = mock.named.ForeverFieldbookWindowPanel
    panel:Show()
    local sliders = {}
    for _, child in ipairs(panel.__children) do
        if rawget(child, "onValueChanged") then
            sliders[#sliders + 1] = child
        end
    end
    helpers.assertEqual(#sliders, 2, "one slider per window")
    sliders[1]:SetValue(40)
    helpers.assertEqual(ns.db.errands.opacity, 40, "opacity is stored")
    helpers.assertEqual(errands.__backdropColor[4], 0.4, "the window follows")
    helpers.assertEqual(target.__backdropColor[4], 0.94, "the other window stays")

    local check = mock.FindCheckBoxByText(panel, "Rahmen anzeigen")
    helpers.assertTrue(check:GetChecked(), "the page shows the setting")
    check:SetChecked(false)
    check.__scripts.OnClick(check)
    helpers.assertFalse(ns.db.errands.border, "border is stored")
    helpers.assertEqual(errands.__borderColor[4], 0, "the border is gone")
    helpers.assertEqual(target.__borderColor[4], 1, "the other window keeps its border")

    ns.db.errands.opacity, ns.db.errands.border = 94, true
    ns.Widgets.ApplyWindowStyles()
    panel:Hide()
    ns.UI.Errands.ToggleShown()
end)

local function errandsWindow()
    return mock.Find(UIParent, function(widget)
        return rawget(widget, "foldKeys") ~= nil
    end)
end

local function shownErrandRow(key)
    for _, widget in ipairs(mock.frames) do
        local entry = rawget(widget, "entry")
        if entry and entry.key == key and widget:IsShown() then
            return widget
        end
    end
end

local function rightClick(row)
    row:GetScript("OnClick")(row, "RightButton")
    return mock.ContextMenu()
end

helpers.test("Errands can be grouped, hidden and filtered", function()
    local Errands = ns.Services.Errands
    -- Nothing in the bags, so every errand is still open.
    local originalCount = C_Item.GetItemCount
    C_Item.GetItemCount = function()
        return 0
    end
    ns.UI.Errands.Add(12345, 1)
    Errands.Add(888, 2)
    local window = errandsWindow()

    -- A new group is named in a prompt and takes the errand.
    rightClick(shownErrandRow("errand:888"))["In Gruppe verschieben>Neue Gruppe …"].run()
    mock.AnswerPrompt("  Rüstungsset  ")
    local groupID = Errands.Entries()[2].g
    helpers.assertEqual(Errands.Groups()[groupID], "Rüstungsset", "named, without the spaces")
    local key = "errand:group:" .. groupID
    helpers.assertEqual(shownErrandRow(key).entry.text, "Rüstungsset", "a row for the group")
    helpers.assertEqual(shownErrandRow(key).entry.value, "0/1", "none of its errands done")
    helpers.assertEqual(shownErrandRow(key .. ">888").entry.indent, 18, "the errand below its group")
    helpers.assertTrue(shownErrandRow(key).entry.card, "the group heads its tree")
    helpers.assertEqual(shownErrandRow(key).entry.bar, 0, "with a bar of its progress")

    -- The same item moved into the group adds up there.
    Errands.Add(888, 3)
    local menu = rightClick(shownErrandRow("errand:888"))
    helpers.assertTrue(menu["In Gruppe verschieben>Keine Gruppe"].selected, "in no group yet")
    menu["In Gruppe verschieben>Rüstungsset"].run()
    helpers.assertEqual(#Errands.Entries(), 2, "merged with the errand of the group")
    helpers.assertEqual(Errands.Entries()[2].n, 5, "amounts add up")

    rightClick(shownErrandRow(key))["Gruppe umbenennen …"].run()
    mock.AnswerPrompt("Set")
    helpers.assertEqual(shownErrandRow(key).entry.text, "Set", "renamed")
    mock.AnswerPrompt("")

    -- Hidden errands leave the window until the filter shows them.
    rightClick(shownErrandRow("errand:12345"))["Ausblenden"].run()
    helpers.assertTrue(Errands.Entries()[1].h, "hidden")
    helpers.assertEqual(shownErrandRow("errand:12345"), nil, "gone from the window")
    helpers.assertTrue(window.status:GetText():find("1 ausgeblendet", 1, true) ~= nil, "counted in the status")
    mock.MenuItem("Anzeigen", "hidden").setSelected("hidden")
    helpers.assertEqual(shownErrandRow("errand:12345"), nil, "not among the shown errands")
    local hiddenSection = shownErrandRow("section:hidden")
    helpers.assertEqual(hiddenSection.entry.text, "Ausgeblendet", "a section of the hidden errands")
    helpers.assertEqual(hiddenSection.entry.value, "1", "with their number")
    local row = shownErrandRow("hidden:12345")
    helpers.assertTrue(row ~= nil, "in that section")
    helpers.assertTrue(row.entry.dimmed, "grey while hidden")
    helpers.assertTrue(row.dimmedTexture:IsShown(), "on a grey background")
    helpers.assertEqual(select(1, row.text:GetTextColor()), ns.UI.Theme.colors.dimmed[1], "in grey letters")
    local below = 0
    for _, widget in ipairs(mock.frames) do
        local entry = rawget(widget, "entry")
        if entry and widget:IsShown() and entry.key and entry.key:find("^hidden:12345>") then
            below = below + 1
            helpers.assertTrue(entry.dimmed, "its reagents are grey as well")
        end
    end
    helpers.assertTrue(below > 0, "rows below the hidden errand")
    rightClick(row)["Anzeigen"].run()
    helpers.assertEqual(Errands.Entries()[1].h, nil, "shown again")

    -- Filters by origin and by how an errand is obtained.
    mock.MenuItem("Herkunft", "group").setSelected("group")
    helpers.assertFalse(ns.db.errands.filters.group, "the filter is saved")
    helpers.assertEqual(shownErrandRow(key), nil, "own groups are filtered out")
    mock.MenuItem("Beschaffung", "unknown").setSelected("unknown")
    mock.MenuItem("Beschaffung", "craft").setSelected("craft")
    helpers.assertEqual(shownErrandRow("errand:12345"), nil, "crafted errands are filtered out")
    helpers.assertEqual(window.list.emptyLabel:GetText(), "Der Filter blendet alle Besorgungen aus.")
    local reset
    window.filter.__menuGenerator(window.filter, {
        CreateTitle = function() end,
        CreateCheckbox = function() end,
        CreateDivider = function() end,
        CreateButton = function(_, text, callback)
            if text == "Filter zurücksetzen" then
                reset = callback
            end
        end,
    })
    reset()
    helpers.assertTrue(ns.db.errands.filters.group and ns.db.errands.filters.craft, "all filters show again")
    helpers.assertFalse(ns.db.errands.filters.hidden, "hidden errands stay out")
    helpers.assertTrue(shownErrandRow(key) ~= nil and shownErrandRow("errand:12345") ~= nil, "everything is back")

    -- A dissolved group leaves its errands; a removed one takes them along.
    rightClick(shownErrandRow(key))["Gruppe auflösen"].run()
    helpers.assertEqual(Errands.Entries()[2].g, nil, "the errand stays without a group")
    helpers.assertEqual(next(Errands.Groups()), nil, "the group is gone")
    rightClick(shownErrandRow("errand:888"))["In Gruppe verschieben>Neue Gruppe …"].run()
    mock.AnswerPrompt("Weg")
    ns.db.options.confirmErrandRemove = false
    rightClick(shownErrandRow("errand:group:" .. Errands.Entries()[2].g))["Entfernen"].run()
    ns.db.options.confirmErrandRemove = true
    helpers.assertEqual(#Errands.Entries(), 1, "removed with its errands")
    helpers.assertEqual(next(Errands.Groups()), nil, "and the group")

    Errands.Remove(Errands.Entries()[1])
    ns.UI.Errands.ToggleShown()
    C_Item.GetItemCount = originalCount
end)

helpers.test("Hidden errands show in a zone where they can be obtained", function()
    local Errands = ns.Services.Errands
    local Items, Bestiary = ns.Services.Items, ns.Services.Bestiary
    local originalCount, originalMap = C_Item.GetItemCount, C_Map.GetBestMapForUnit
    local originalVendors, originalFind = Items.Vendors, Bestiary.Find
    C_Item.GetItemCount = function()
        return 0
    end
    -- A merchant in Westfall sells the item; the player starts in Elwynn Forest.
    mock.mapNames[2] = "Westfall"
    Items.Vendors = function(itemID)
        return itemID == 888 and { { creatureID = 4711, price = 10 } } or originalVendors(itemID)
    end
    Bestiary.Find = function(creatureID)
        return creatureID == 4711 and { maps = { [2] = true } } or originalFind(creatureID)
    end

    ns.UI.Errands.Add(888, 1)
    Errands.SetHidden({ Errands.Entries()[1] }, true)
    ns.UI.Errands.Refresh()
    helpers.assertEqual(shownErrandRow("errand:888"), nil, "hidden in another zone")

    C_Map.GetBestMapForUnit = function()
        return 2
    end
    mock.Fire("ZONE_CHANGED_NEW_AREA")
    mock.RunTimers()
    local row = shownErrandRow("errand:888")
    helpers.assertTrue(row ~= nil, "shown where it is sold")
    helpers.assertTrue(row.entry.aside:find("Hier erhältlich", 1, true) == 1, "marked")
    helpers.assertFalse(row.entry.dimmed, "not greyed")
    helpers.assertFalse(row.dimmedTexture:IsShown(), "no grey background")
    helpers.assertTrue(errandsWindow().status:GetText():find("ausgeblendet", 1, true) == nil, "not counted as hidden")

    -- Also while the filter shows every hidden errand.
    ns.db.errands.filters.hidden = true
    ns.UI.Errands.Refresh()
    row = shownErrandRow("errand:888")
    helpers.assertTrue(row.entry.aside:find("Hier erhältlich", 1, true) == 1, "marked with the filter")
    helpers.assertFalse(row.entry.dimmed, "not greyed with the filter")
    C_Map.GetBestMapForUnit = originalMap
    ns.UI.Errands.Refresh()
    helpers.assertEqual(shownErrandRow("errand:888"), nil, "not among the shown ones in another zone")
    helpers.assertTrue(shownErrandRow("hidden:888").entry.dimmed, "but grey among the hidden ones")
    ns.db.errands.filters.hidden = false
    C_Map.GetBestMapForUnit = function()
        return 2
    end

    ns.db.options.errandsShowNearby = false
    ns.UI.Errands.Refresh()
    helpers.assertEqual(shownErrandRow("errand:888"), nil, "the option turns it off")
    ns.db.options.errandsShowNearby = true

    Errands.Remove(Errands.Entries()[1])
    ns.UI.Errands.ToggleShown()
    C_Item.GetItemCount, C_Map.GetBestMapForUnit = originalCount, originalMap
    Items.Vendors, Bestiary.Find = originalVendors, originalFind
    mock.mapNames[2] = nil
end)

helpers.test("A filter unfolds the quest under which errands come to show", function()
    -- Every quest shows here, also without anything to craft.
    ns.db.options.errandsAllQuests = true
    local meta = ns.characterDB.meta
    local originalCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(itemID)
        return itemID == 1179 and 1 or 0
    end
    meta.errands[1] = { q = 7025, i = 17197, n = 5 }
    meta.errands[2] = { q = 7025, i = 1179, n = 1 }
    meta.errands[3] = { q = 1578, t = "Kupferaxt", n = 6 }
    ns.db.errands.filters.done = false
    ns.db.errands.shown = true
    meta.errandsFolded["errand:quest:7025"] = true
    meta.errandsFolded["errand:quest:1578"] = true
    ns.UI.Errands.Refresh()

    local quest = shownErrandRow("errand:quest:7025")
    helpers.assertTrue(quest.entry.aside:find("1 eingeklappt", 1, true) ~= nil, "a folded quest counts its errands")
    helpers.assertEqual(shownErrandRow("errand:quest:7025>1179"), nil, "the done errand is filtered out")

    mock.MenuItem("Anzeigen", "done").setSelected("done")
    helpers.assertTrue(ns.db.errands.filters.done, "done errands show")
    helpers.assertTrue(shownErrandRow("errand:quest:7025>1179") ~= nil, "its quest unfolds")
    helpers.assertEqual(meta.errandsFolded["errand:quest:7025"], nil, "the quest stays unfolded")
    helpers.assertTrue(meta.errandsFolded["errand:quest:1578"], "other quests stay folded")
    helpers.assertTrue(
        shownErrandRow("errand:quest:1578").entry.aside:find("1 eingeklappt", 1, true) ~= nil,
        "the other quest still counts its errands"
    )

    -- A done errand shows with the done ones, also when it is hidden and hidden
    -- errands are filtered out; its amount stays green on the grey row.
    meta.errands[2].h = true
    ns.db.errands.filters.hidden = false
    ns.UI.Errands.Refresh()
    local done = shownErrandRow("hidden:quest:7025>1179")
    helpers.assertTrue(done ~= nil, "hidden but done, among the hidden ones")
    helpers.assertTrue(shownErrandRow("errand:quest:7025") ~= nil, "the quest heads its shown errands")
    local hiddenQuest = shownErrandRow("hidden:quest:7025")
    helpers.assertTrue(hiddenQuest ~= nil, "and its hidden ones in their section")
    helpers.assertTrue(rightClick(hiddenQuest)["Anzeigen"] ~= nil, "whose menu shows them again")
    helpers.assertTrue(done.entry.dimmed, "grey as a hidden errand")
    helpers.assertEqual(done.entry.valueColor, ns.UI.Theme.colors.positive, "the amount is green")
    helpers.assertEqual(select(2, done.value:GetTextColor()), ns.UI.Theme.colors.positive[2], "drawn green")
    ns.db.errands.filters.done = false
    ns.UI.Errands.Refresh()
    helpers.assertEqual(shownErrandRow("hidden:quest:7025>1179"), nil, "gone without the done filter")
    ns.db.errands.filters.done = true

    wipe(meta.errands)
    meta.errandsFolded["errand:quest:1578"] = nil
    ns.UI.Errands.ToggleShown()
    C_Item.GetItemCount = originalCount
    ns.db.options.errandsAllQuests = false
end)

helpers.test("Only quests with something to craft show unless the option asks for all", function()
    local meta = ns.characterDB.meta
    local recipes, known = ns.characterScope.recipes.recipes, meta.recipesKnown
    recipes[9100] = { n = "Zwischenstufe", p = "Kräuterkunde", o = 777, r = "888:3", s = 1 }
    known[9100] = true
    local originalCount = C_Item.GetItemCount
    C_Item.GetItemCount = function()
        return 0
    end
    meta.errands[1] = { q = 7025, i = 777, n = 2, r = 9100 }
    meta.errands[2] = { q = 7025, t = "Gekräftigter Balg", n = 4 }
    meta.errands[3] = { q = 1578, t = "Makelloser Pelz", n = 6 }
    ns.db.errands.shown = true
    ns.UI.Errands.Refresh()

    helpers.assertTrue(shownErrandRow("errand:quest:7025>777") ~= nil, "a quest with something to craft shows")
    helpers.assertTrue(shownErrandRow("errand:quest:7025>name:Gekräftigter Balg") ~= nil, "with all it needs")
    helpers.assertEqual(shownErrandRow("errand:quest:1578"), nil, "a quest with nothing to craft is left out")
    helpers.assertEqual(shownErrandRow("section:quests").entry.value, "1", "and not counted")
    helpers.assertTrue(errandsWindow().status:GetText():find("ausgeblendet", 1, true) == nil, "nor counted as hidden")

    ns.db.options.errandsAllQuests = true
    ns.DataChanged()
    helpers.assertTrue(shownErrandRow("errand:quest:1578") ~= nil, "the option shows every quest")
    ns.db.options.errandsAllQuests = false

    wipe(meta.errands)
    recipes[9100], known[9100] = nil, nil
    C_Item.GetItemCount = originalCount
    ns.UI.Errands.ToggleShown()
end)

helpers.test("Accepted quests add their errands and take them along when they end", function()
    -- Every quest shows here, also without anything to craft.
    ns.db.options.errandsAllQuests = true
    local Errands = ns.Services.Errands
    mock.questLog = {
        {
            questID = 9400,
            title = "Pulver",
            level = 10,
            objectives = { { text = "0/6 Sprengpulver", numRequired = 6, type = "item" } },
        },
    }
    mock.activeQuests[9400] = true

    mock.Fire("QUEST_ACCEPTED", 9400)
    mock.RunTimers()
    helpers.assertFalse(Errands.HasQuest(9400), "only with the option")
    ns.db.options.autoQuestErrands = true
    mock.Fire("QUEST_ACCEPTED", 9400)
    mock.RunTimers()
    helpers.assertTrue(Errands.HasQuest(9400), "added once its objectives are read")
    helpers.assertEqual(Errands.Entries()[1].t, "Sprengpulver", "what the quest needs")
    helpers.assertFalse(ns.db.errands.shown, "without opening the window")
    mock.Fire("QUEST_ACCEPTED", 9400)
    mock.RunTimers()
    helpers.assertEqual(#Errands.Entries(), 1, "not added twice")

    -- The quests can follow the tracking of the quest log.
    ns.UI.Errands.ToggleShown()
    helpers.assertTrue(shownErrandRow("errand:quest:9400") ~= nil, "the quest is shown")
    ns.db.options.errandsFollowTracker = true
    mock.Fire("QUEST_WATCH_LIST_CHANGED", 9400, false)
    helpers.assertEqual(shownErrandRow("errand:quest:9400"), nil, "hidden while not tracked")
    local window = errandsWindow()
    local function emptyText()
        return window.list.emptyLabel:GetText()
    end
    helpers.assertEqual(window.open:GetText(), "1 offen", "counted beside the title")
    helpers.assertTrue(emptyText():find("verfolgte Quests", 1, true) ~= nil, "says why")
    helpers.assertFalse(window.emptyButton:IsShown(), "no filter brings it back")
    mock.watchedQuests[9400] = 1
    mock.Fire("QUEST_WATCH_LIST_CHANGED", 9400, true)
    helpers.assertTrue(shownErrandRow("errand:quest:9400") ~= nil, "shown while tracked")
    helpers.assertFalse(window.emptyIcon:IsShown() or window.emptyButton:IsShown(), "no longer empty")

    -- An empty list offers what shows the errands again.
    ns.db.options.errandsAllQuests = false
    ns.UI.Errands.Refresh()
    helpers.assertTrue(emptyText():find("ohne Herstellung", 1, true) ~= nil, "a quest without crafting")
    window.emptyButton:GetScript("OnClick")(window.emptyButton)
    helpers.assertTrue(shownErrandRow("errand:quest:9400") ~= nil, "all quests are listed")
    ns.db.errands.filters.quest = false
    ns.UI.Errands.Refresh()
    helpers.assertTrue(emptyText():find("Filter", 1, true) ~= nil, "the filter hides it")
    window.emptyButton:GetScript("OnClick")(window.emptyButton)
    helpers.assertTrue(shownErrandRow("errand:quest:9400") ~= nil, "all filters are on")
    ns.db.errands.filters.hidden = false

    mock.Fire("QUEST_REMOVED", 9400, false)
    helpers.assertFalse(Errands.HasQuest(9400), "a quest turned in or abandoned takes its errands along")

    ns.UI.Errands.ToggleShown()
    ns.db.options.autoQuestErrands, ns.db.options.errandsFollowTracker = false, false
    mock.questLog, mock.activeQuests[9400], mock.watchedQuests[9400] = {}, nil, nil
    for _, scope in ipairs(ns.recordScopes) do
        scope.bundle.quests[9400] = nil
    end
    ns.DataChanged()
    ns.db.options.errandsAllQuests = false
end)

helpers.test("The errands window can hide or let clicks through in combat", function()
    ns.UI.Errands.ToggleShown()
    local window = errandsWindow()
    local panel = mock.named.ForeverFieldbookErrandPanel
    panel:Show()
    local hide = mock.FindCheckBoxByText(panel, "Im Kampf ausblenden")
    hide:SetChecked(true)
    hide.__scripts.OnClick(hide)
    helpers.assertTrue(ns.db.errands.hideInCombat, "stored with the window")

    mock.inCombat = true
    mock.Fire("PLAYER_REGEN_DISABLED")
    helpers.assertFalse(window:IsShown(), "hidden in combat")
    ns.UI.Errands.Refresh()
    helpers.assertFalse(window:IsShown(), "also after an update")
    mock.inCombat = false
    mock.Fire("PLAYER_REGEN_ENABLED")
    helpers.assertTrue(window:IsShown(), "back after combat")

    ns.db.errands.hideInCombat, ns.db.errands.clickThroughInCombat = false, true
    mock.inCombat = true
    mock.Fire("PLAYER_REGEN_DISABLED")
    helpers.assertTrue(window:IsShown(), "shown in combat")
    helpers.assertFalse(window:IsMouseEnabled(), "clicks go through the window")
    helpers.assertFalse(window.lock:IsMouseEnabled(), "and through its buttons")
    mock.inCombat = false
    mock.Fire("PLAYER_REGEN_ENABLED")
    helpers.assertTrue(window:IsMouseEnabled() and window.lock:IsMouseEnabled(), "clickable again")

    ns.db.errands.clickThroughInCombat = false
    panel:Hide()
    ns.UI.Errands.ToggleShown()
end)

helpers.test("The errands window minimizes to its title like the quest tracker", function()
    local Errands = ns.Services.Errands
    ns.UI.Errands.Add(12345, 1)
    local window = errandsWindow()
    helpers.assertTrue(shownErrandRow("errand:12345") ~= nil, "the list is shown")
    local _, statusAnchor = window.collapseAll:GetPoint(1)
    helpers.assertEqual(statusAnchor, window.status, "folding all sits in a row below the status")
    local height = window:GetHeight()

    window.minimize:GetScript("OnClick")(window.minimize)
    helpers.assertTrue(ns.db.errands.minimized, "stored with the window")
    helpers.assertEqual(window:GetHeight(), 32, "only the title is left")
    helpers.assertFalse(window.list.scroll:IsShown(), "the list hides")
    helpers.assertFalse(window.collapseAll:IsShown() or window.status:IsShown(), "and the rows above it")
    helpers.assertFalse(window.grip:IsShown() or window.lock:IsShown(), "no grip or lock meanwhile")
    helpers.assertEqual(window.minimize.tooltip, "Wiederherstellen", "the button restores it")
    ns.DataChanged()
    helpers.assertEqual(window:GetHeight(), 32, "stays minimized on updates")

    window.minimize:GetScript("OnClick")(window.minimize)
    helpers.assertFalse(ns.db.errands.minimized, "restored")
    helpers.assertEqual(window:GetHeight(), height, "with its height from before")
    helpers.assertTrue(window.list.scroll:IsShown() and window.grip:IsShown(), "and everything below the title")

    Errands.Remove(Errands.Entries()[1])
    ns.UI.Errands.ToggleShown()
end)

helpers.test("Tracked errands show in a small tracker instead of the list", function()
    local Errands = ns.Services.Errands
    ns.UI.Errands.Add(12345, 1)
    Errands.Add(888, 1)
    local window = errandsWindow()
    helpers.assertEqual(rightClick(shownErrandRow("errand:888"))["Verfolgen"] ~= nil, true, "the menu tracks")

    rightClick(shownErrandRow("errand:888"))["Verfolgen"].run()
    helpers.assertTrue(Errands.Entries()[2].w, "tracked")
    helpers.assertFalse(window:IsShown(), "the list gives way")
    helpers.assertTrue(shownErrandRow("tracked:888") ~= nil, "the tracker shows the tracked errand")
    helpers.assertEqual(shownErrandRow("tracked:12345"), nil, "and nothing else")
    local tracker = shownErrandRow("tracked:888"):GetParent()
    while not rawget(tracker, "showAll") do
        tracker = tracker:GetParent()
    end
    helpers.assertTrue(tracker:GetHeight() < window:GetHeight(), "smaller than the list")
    helpers.assertTrue(tracker:GetWidth() < window:GetWidth(), "and narrower")
    helpers.assertFalse(tracker.list.scroll.ScrollBar:IsShown(), "without a scroll bar")
    Errands.SetTracked({ Errands.Entries()[1] }, true)
    helpers.assertTrue(shownErrandRow("tracked:12345") ~= nil, "it grows to show every tracked errand")
    Errands.SetTracked({ Errands.Entries()[1] }, false)

    -- The plus shows the whole list, its minus the tracker again.
    tracker.showAll:GetScript("OnClick")(tracker.showAll)
    helpers.assertTrue(window:IsShown() and not tracker:IsShown(), "the whole list")
    helpers.assertTrue(shownErrandRow("errand:12345") ~= nil, "with every errand")
    helpers.assertEqual(window.minimize.tooltip, "Nur verfolgte Besorgungen zeigen", "the minus goes back")
    window.minimize:GetScript("OnClick")(window.minimize)
    helpers.assertFalse(ns.db.errands.minimized, "without minimizing")
    helpers.assertTrue(tracker:IsShown() and not window:IsShown(), "the tracker again")

    rightClick(shownErrandRow("tracked:888"))["Nicht mehr verfolgen"].run()
    helpers.assertEqual(Errands.Entries()[2].w, nil, "no longer tracked")
    helpers.assertTrue(window:IsShown() and not tracker:IsShown(), "the list is back")

    Errands.Remove(Errands.Entries()[2])
    Errands.Remove(Errands.Entries()[1])
    ns.UI.Errands.ToggleShown()
end)

helpers.test("Folded errands stay folded after a reload", function()
    local Errands = ns.Services.Errands
    local recipes, known = ns.characterScope.recipes.recipes, ns.characterDB.meta.recipesKnown
    recipes[9100] = { n = "Zwischenstufe", p = "Kräuterkunde", o = 777, r = "888:3", s = 1 }
    known[9100] = true
    local originalCount = C_Item.GetItemCount
    C_Item.GetItemCount = function()
        return 0
    end
    ns.UI.Errands.Add(777, 1)
    local row = shownErrandRow("errand:777")
    helpers.assertTrue(row.entry.foldKey ~= nil, "an item with reagents folds")
    row:GetScript("OnClick")(row, "LeftButton")
    helpers.assertTrue(ns.characterDB.meta.errandsFolded["errand:777"], "kept with the character")
    helpers.assertEqual(shownErrandRow("errand:777>888"), nil, "folded in")
    ns.DataChanged()
    helpers.assertEqual(shownErrandRow("errand:777>888"), nil, "still folded after a rebuild")

    Errands.Remove(Errands.Entries()[1])
    helpers.assertEqual(ns.characterDB.meta.errandsFolded["errand:777"], nil, "forgotten with the errand")

    recipes[9100], known[9100] = nil, nil
    C_Item.GetItemCount = originalCount
    ns.UI.Errands.ToggleShown()
end)

helpers.test("The errands window fits its height to the content", function()
    local Errands = ns.Services.Errands
    local errands = ns.db.errands
    errands.sized = false
    ns.UI.Errands.Add(888, 1)
    local window = errandsWindow()
    local one = window:GetHeight()
    Errands.Add(889, 1)
    helpers.assertEqual(window:GetHeight(), one + 26, "one row more, the window grows by it")
    Errands.Remove(Errands.Entries()[2])
    helpers.assertEqual(window:GetHeight(), one, "and shrinks again")

    -- A size of the user's own is the limit of the fitting.
    window.grip:GetScript("OnMouseDown")(window.grip)
    window:SetSize(330, one + 10)
    window.grip:GetScript("OnMouseUp")(window.grip)
    helpers.assertTrue(errands.sized, "the user chose a size")
    helpers.assertEqual(window:GetHeight(), one, "still fits the content within it")
    Errands.Add(889, 1)
    helpers.assertEqual(window:GetHeight(), one + 10, "grows no larger than the user's size")

    -- Without fitting, the user's size stays.
    errands.autoGrow = false
    Errands.Remove(Errands.Entries()[2])
    helpers.assertEqual(window:GetHeight(), one + 10, "keeps the user's size")
    errands.autoGrow = true

    ns.UI.Errands.ResetSize()
    helpers.assertFalse(errands.sized, "automatic again")
    helpers.assertEqual(window:GetHeight(), one, "fits the content")

    Errands.Remove(Errands.Entries()[1])
    ns.UI.Errands.ToggleShown()
end)

helpers.test("Errands of quests and your own ones have sections of their own", function()
    -- Every quest shows here, also without anything to craft.
    ns.db.options.errandsAllQuests = true
    local Errands = ns.Services.Errands
    ns.UI.Errands.Add(888, 1)
    helpers.assertEqual(shownErrandRow("section:quests"), nil, "no quest section without quests")
    local own = shownErrandRow("section:own")
    helpers.assertTrue(own.entry.header, "a section header for your own errands")
    helpers.assertEqual(own.entry.text, "Eigene Besorgungen")
    helpers.assertEqual(own.entry.value, "1", "with the number of its entries")

    ns.charDB.quests[9500] = { n = "Auftrag", turnins = 0, o = { { text = "Sprengpulver", count = 2, item = true } } }
    Errands.AddQuest(9500)
    local quests = shownErrandRow("section:quests")
    helpers.assertEqual(quests.entry.text, "Quests", "a section for the quests")
    helpers.assertTrue(shownErrandRow("errand:quest:9500") ~= nil, "the quest below it")

    -- A click folds a section, and it stays folded.
    own = shownErrandRow("section:own")
    own:GetScript("OnClick")(own, "LeftButton")
    helpers.assertTrue(ns.characterDB.meta.errandsFolded["section:own"], "kept with the character")
    helpers.assertEqual(shownErrandRow("errand:888"), nil, "its errands are folded in")
    helpers.assertTrue(shownErrandRow("errand:quest:9500") ~= nil, "the other section stays")
    helpers.assertTrue(shownErrandRow("section:own").entry.collapsed, "the header shows it")
    shownErrandRow("section:own"):GetScript("OnClick")(shownErrandRow("section:own"), "LeftButton")
    helpers.assertTrue(shownErrandRow("errand:888") ~= nil, "folded out again")

    Errands.RemoveQuest(9500)
    Errands.Remove(Errands.Entries()[1])
    ns.charDB.quests[9500] = nil
    ns.UI.Errands.ToggleShown()
    ns.db.options.errandsAllQuests = false
end)

helpers.test("Quests among the errands show their summary in the tooltip", function()
    -- Every quest shows here, also without anything to craft.
    ns.db.options.errandsAllQuests = true
    local Errands = ns.Services.Errands
    ns.charDB.quests[9600] = { n = "Pelze", turnins = 0, o = { { text = "Leopardenpelz", count = 6, item = true } } }
    mock.questLog = {
        {
            questID = 9600,
            title = "Pelze",
            summary = "Sammelt 6 makellose Leopardenpelze und bringt sie zur Amberstill-Ranch.",
            objectives = {
                { text = "2/6 Leopardenpelz", finished = false },
                { text = "Sprecht mit Rudra", finished = true },
            },
        },
    }
    ns.db.errands.shown = true
    Errands.AddQuest(9600)
    local row = shownErrandRow("errand:quest:9600")
    row:GetScript("OnEnter")(row)
    local lines = GameTooltip.lines
    helpers.assertEqual(lines[1], "Pelze", "the title of the quest")
    helpers.assertEqual(lines[2], mock.questLog[1].summary, "its summary below")
    helpers.assertEqual(lines[3], "- 2/6 Leopardenpelz", "its objectives with progress")
    helpers.assertEqual(lines[4], "- Sprecht mit Rudra", "also finished ones")

    mock.questLog = {}
    row:GetScript("OnEnter")(row)
    helpers.assertEqual(GameTooltip.lines[2], "Nicht in deinem Questlog.", "a quest no longer in the log says so")

    Errands.RemoveQuest(9600)
    ns.charDB.quests[9600] = nil
    ns.UI.Errands.ToggleShown()
    ns.db.options.errandsAllQuests = false
end)

helpers.test("An item named by a quest follows a recipe of that name", function()
    -- Every quest shows here, also without anything to craft.
    ns.db.options.errandsAllQuests = true
    local Errands = ns.Services.Errands
    local known = ns.characterDB.meta.recipesKnown
    local list = ns.characterDB.meta.errands
    list[#list + 1] = { q = 1578, t = "Kupferaxt", n = 6 }
    local function node()
        local roots = Errands.Tree()
        return roots[#roots].children[1]
    end
    helpers.assertEqual(node().name, "Kupferaxt", "never seen while nothing of that name is recorded")

    -- The recipe is recorded but not learned yet: learn it first.
    local axe = { n = "Kupferaxt", p = "Schmiedekunst", o = 2845, r = "2840:6" }
    for _, scope in ipairs(ns.recordScopes) do
        scope.recipes.recipes[2738] = axe
    end
    ns.DataChanged()
    helpers.assertTrue(node().learn, "a recipe of that name to learn")
    helpers.assertEqual(node().recipeID, 2738)

    -- Learned at the trainer: the axes are crafted.
    known[2738] = true
    ns.DataChanged()
    local crafted = node()
    helpers.assertEqual(crafted.itemID, 2845, "the item the recipe makes")
    helpers.assertEqual(crafted.need, 6, "as many as the quest asks")
    helpers.assertEqual(crafted.recipeID, 2738, "crafted by the learned recipe")

    Errands.RemoveQuest(1578)
    for _, scope in ipairs(ns.recordScopes) do
        scope.recipes.recipes[2738] = nil
    end
    known[2738] = nil
    ns.DataChanged()
    ns.db.options.errandsAllQuests = false
end)

helpers.test("Loot windows never start a run, a reset of the instance does", function()
    local Instances = ns.Services.Instances
    local clock = os.time()
    local realTime = _G.time
    _G.time = function()
        return clock
    end
    local function enter()
        mock.instanceType, mock.instanceName, mock.instanceID = "party", "Burg Schattenfang", 48
        mock.difficultyID, mock.difficultyName, mock.groupSize = 1, "Normal", 5
        mock.Fire("PLAYER_ENTERING_WORLD")
    end
    local function leave()
        mock.Fire("PLAYER_LEAVING_WORLD")
        mock.instanceType, mock.instanceName, mock.instanceID = "none", nil, nil
        mock.Fire("PLAYER_ENTERING_WORLD")
    end
    local function loot(guid)
        mock.SetLoot({ { money = true, sources = { guid, 1 } } })
        mock.Fire("LOOT_OPENED")
        mock.SetLoot({})
        mock.Fire("LOOT_CLOSED")
    end

    enter()
    local record = Instances.Get(48)
    -- Corpses of one visit can carry different zone ids in their GUIDs.
    loot("Creature-0-1-48-100-3866-0000000001")
    loot("Creature-0-1-48-200-3866-0000000002")
    loot("Creature-0-1-48-100-3866-0000000003")
    helpers.assertEqual(#record.runs, 1, "one run however the corpses differ")
    helpers.assertEqual(record.visits, 1)

    -- Zone changes inside and secret instance values never end the run.
    mock.instanceType = "none"
    mock.Fire("ZONE_CHANGED_NEW_AREA")
    mock.instanceType = "party"
    helpers.assertEqual(Instances.CurrentID(), 48, "a zone change inside")
    local originalSecret = _G.issecretvalue
    _G.issecretvalue = function(value)
        return value == "party"
    end
    mock.Fire("PLAYER_ENTERING_WORLD")
    _G.issecretvalue = originalSecret
    helpers.assertEqual(Instances.CurrentID(), 48, "a secret instance type")
    helpers.assertEqual(record.runs[1].finish, nil, "still in progress")

    -- The locks are asked for at most once a minute.
    local requests = 0
    local originalRequest = _G.RequestRaidInfo
    _G.RequestRaidInfo = function()
        requests = requests + 1
    end
    for _ = 1, 5 do
        Instances.RequestLocks()
    end
    clock = clock + 61
    Instances.RequestLocks()
    _G.RequestRaidInfo = originalRequest
    helpers.assertEqual(requests, 2, "requests to the server")

    -- Soon back in: the same run, unless the instance was reset meanwhile.
    leave()
    clock = clock + 60
    enter()
    helpers.assertEqual(#record.runs, 1, "the run goes on")
    leave()
    mock.Fire("CHAT_MSG_SYSTEM", "Burg Schattenfang wurde zurückgesetzt.")
    clock = clock + 60
    enter()
    helpers.assertEqual(#record.runs, 2, "a reset starts a new run")
    helpers.assertTrue(record.runs[1].finish ~= nil, "the earlier run ended")
    leave()

    -- Resetting from the portrait menu, also without the message.
    mock.hooks.ResetInstances()
    clock = clock + 60
    enter()
    helpers.assertEqual(#record.runs, 3, "the own reset starts a new run")
    leave()

    -- A failed reset keeps the run.
    mock.hooks.ResetInstances()
    mock.Fire(
        "CHAT_MSG_SYSTEM",
        "Burg Schattenfang kann nicht zurückgesetzt werden, da sich noch Spieler darin befinden."
    )
    clock = clock + 60
    enter()
    helpers.assertEqual(#record.runs, 3, "the run goes on after a failed reset")
    leave()

    _G.time = realTime
    for _, scope in ipairs(ns.recordScopes) do
        scope.bundle.instances[48] = nil
    end
    ns.characterDB.meta.instanceRun = nil
end)

helpers.test("Instances record runs, boss fights, deaths, loot and money", function()
    local Instances = ns.Services.Instances
    -- Later than the pause after the windows closed by earlier tests.
    local clock = os.time() + 60
    _G.time = function()
        return clock
    end
    local function enter(id)
        mock.instanceType, mock.instanceName, mock.instanceID = "party", "Todesminen", id
        mock.difficultyID, mock.difficultyName, mock.groupSize = 1, "Normal", 5
        mock.Fire("PLAYER_ENTERING_WORLD")
    end
    local function leave()
        mock.Fire("PLAYER_LEAVING_WORLD")
        mock.instanceType, mock.instanceName, mock.instanceID = "none", nil, nil
        mock.Fire("PLAYER_ENTERING_WORLD")
    end

    -- The loading screen begins at the entrance.
    mock.Fire("PLAYER_LEAVING_WORLD")
    enter(36)
    helpers.assertEqual(Instances.CurrentID(), 36, "run in progress")
    for _, scope in ipairs(ns.recordScopes) do
        local record = scope.bundle.instances[36]
        helpers.assertEqual(record.visits, 1, "both scopes")
        helpers.assertEqual(record.kind, "party")
        helpers.assertEqual(#record.runs, 1)
        helpers.assertEqual(record.runs[1].difficultyName, "Normal")
        helpers.assertTrue(record.spots ~= nil, "entrance")
    end

    -- A wipe, a death and a kill of the same boss.
    mock.Fire("ENCOUNTER_START", 1, "Edwin VanCleef", 1, 5)
    clock = clock + 30
    mock.Fire("ENCOUNTER_END", 1, "Edwin VanCleef", 1, 5, 0)
    mock.Fire("PLAYER_DEAD")
    mock.Fire("ENCOUNTER_START", 1, "Edwin VanCleef", 1, 5)
    clock = clock + 95
    mock.Fire("ENCOUNTER_END", 1, "Edwin VanCleef", 1, 5, 1, { { creatureID = 639, creatureName = "VanCleef" } })
    -- The boss's corpse: one item to take, one still rolled for.
    mock.SetLoot({
        {
            link = "|cff0070dd|Hitem:5191|h[Cruel Barb]|h|r",
            name = "Cruel Barb",
            quality = 3,
            sources = { "Creature-0-1-0-0-639-0000000639", 1 },
        },
        {
            link = "|cffa335ee|Hitem:5192|h[Thief's Blade]|h|r",
            name = "Thief's Blade",
            quality = 4,
            locked = true,
            sources = { "Creature-0-1-0-0-639-0000000639", 1 },
        },
        { money = true, sources = { "Creature-0-1-0-0-639-0000000639", 100 } },
    })
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})
    mock.money = mock.money + 250
    mock.Fire("PLAYER_MONEY")
    mock.Fire("LOOT_CLOSED")
    helpers.assertEqual(ns.Services.Items.Get(5191).f, 0, "taken items count once they arrive")
    helpers.assertEqual(ns.Services.Items.Get(5192).f, 0, "a rolled item only counts as seen")
    helpers.assertEqual(ns.Services.Bestiary.Get("mob", 639).loot, "5191:1,5192:1", "both dropped")

    -- The roll for another boss item is won without opening the corpse.
    mock.rolls[7] = "|cffa335ee|Hitem:5193|h[Smite's Mighty Hammer]|h|r"
    mock.Fire("START_LOOT_ROLL", 7, 60)
    mock.bags[0] = { { 5191, 1 }, { 5193, 1 } }
    mock.Fire("BAG_UPDATE_DELAYED")

    -- Trash loot later on, and a purchase that is no loot.
    clock = clock + 120
    mock.SetLoot({
        {
            link = "|cff1eff00|Hitem:5194|h[Miner's Cape]|h|r",
            name = "Miner's Cape",
            quality = 2,
            sources = { "Creature-0-1-0-0-1729-0000001729", 1 },
        },
    })
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})
    mock.Fire("LOOT_CLOSED")
    mock.bags[0][3] = 5194
    mock.Fire("BAG_UPDATE_DELAYED")
    mock.Fire("MERCHANT_SHOW")
    mock.bags[0][4] = { 159, 5 }
    mock.Fire("BAG_UPDATE_DELAYED")
    mock.Fire("MERCHANT_CLOSED")
    mock.Fire("BAG_UPDATE_DELAYED")
    clock = clock - 120

    local record = Instances.Get(36)
    local boss = record.bosses[1]
    helpers.assertEqual(boss.kills .. "/" .. boss.wipes, "1/1", "kill and wipe")
    helpers.assertEqual(boss.best, 95, "duration of the kill")
    helpers.assertTrue(boss.creatures[639], "boss creature")
    helpers.assertEqual(record.deaths, 1, "death")
    helpers.assertEqual(record.loot, "5191:1,5193:1,5194:1", "what arrived in the bags")
    helpers.assertEqual(boss.loot, "5191:1,5193:1", "taken from the corpse and won by a roll")
    helpers.assertEqual(boss.seen, "5191:1,5192:1,5193:1", "every item of the boss was seen")
    helpers.assertEqual(record.seen, "5191:1,5192:1,5193:1,5194:1", "seen in the instance, each once")
    helpers.assertEqual(ns.Services.Items.Get(5193).f, 1, "a won roll is a find")
    helpers.assertEqual(record.money, 250, "money")
    local run = record.runs[1]
    helpers.assertEqual(run.kills .. " " .. run.deaths .. " " .. run.money, "1 1 250", "run totals")

    -- Running back in after the wipe continues the run, later visits start a new one.
    clock = clock + 60
    leave()
    helpers.assertEqual(Instances.CurrentID(), nil, "left")
    helpers.assertEqual(run.finish, clock, "run ended")
    clock = clock + 120
    enter(36)
    helpers.assertEqual(#record.runs, 1, "same run after a short time")
    helpers.assertEqual(record.visits, 1)
    clock = clock + 40
    leave()
    helpers.assertEqual(record.time, 225, "time inside both times")
    clock = clock + Instances.REENTRY + 1
    mock.finderGroup = true
    mock.Fire("PLAYER_LEAVING_WORLD")
    enter(36)
    mock.finderGroup = false
    helpers.assertEqual(#record.runs, 2, "new run")
    helpers.assertEqual(record.visits, 2)
    helpers.assertEqual(record.runs[2].kills, 0, "fresh counters")

    -- A reload inside keeps the run.
    mock.Fire("PLAYER_LEAVING_WORLD")
    mock.Fire("PLAYER_ENTERING_WORLD")
    helpers.assertEqual(#record.runs, 2, "no run after a reload")
    helpers.assertEqual(Instances.CurrentID(), 36)
    leave()

    -- Loot outside of instances and battlegrounds is not recorded.
    mock.instanceType = "pvp"
    mock.Fire("ZONE_CHANGED_NEW_AREA")
    helpers.assertEqual(Instances.CurrentID(), nil, "battlegrounds are no instances")
    mock.instanceType = "none"
    Instances.AddLoot(5191, 1)
    helpers.assertEqual(record.loot, "5191:1,5193:1,5194:1", "loot outside does not count")

    -- Locks of the client are read when shown; clients without them have none.
    mock.locks =
        { { name = "Todesminen", reset = 3600, difficultyName = "Heroisch", bosses = 5, killed = 2, instanceID = 36 } }
    local locks = Instances.Locks(36)
    helpers.assertEqual(#locks, 1, "one lock")
    helpers.assertEqual(locks[1].killed .. "/" .. locks[1].bosses, "2/5")
    local count = _G.GetNumSavedInstances
    _G.GetNumSavedInstances = nil
    helpers.assertEqual(#Instances.Locks(36), 0, "no lock API")
    _G.GetNumSavedInstances = count

    -- The tab, the chronicle, the search and the notes know the instance.
    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.InstancesBrowser.Build(host)
    view:Reveal(36)
    helpers.assertTrue(selected("instance:36"), "instance selected")
    local bossRow = rowIn(view.detail.links, "boss:1")
    helpers.assertEqual(bossRow.moduleID, "bestiary", "boss opens the bestiary")
    helpers.assertEqual(bossRow.target, 639)
    helpers.assertTrue(rowIn(view.detail.links, "bossloot:1:5191") ~= nil, "loot under its boss")
    helpers.assertTrue(rowIn(view.detail.links, "loot:5194") ~= nil, "other loot")
    helpers.assertTrue(rowIn(view.detail.links, "loot:5191") == nil, "boss loot only once")
    local seenRow = rowIn(view.detail.links, "bossloot:1:seen:5192")
    helpers.assertTrue(seenRow ~= nil and seenRow.fadedIcon, "a rolled item that went to another is seen")
    helpers.assertEqual(seenRow.value, "nur gesehen")
    helpers.assertTrue(seenRow.color ~= nil and not seenRow.dimmed, "seen items keep their quality colour")
    helpers.assertTrue(rowIn(view.detail.links, "run:" .. record.runs[2].start) ~= nil, "run row")
    local lockShown = false
    for _, row in ipairs(view.detail.head.groups[3].rows) do
        lockShown = lockShown or (row.value:GetText() or ""):find("2/5 Bosse", 1, true) ~= nil
    end
    helpers.assertTrue(lockShown, "lock fact")
    view.search:SetText("cruel")
    view:Rebuild()
    helpers.assertEqual(#view.scroll.data, 2, "kind header and the instance found by its loot")
    view.search:SetText("")

    local page = ns.Modules.SearchPage.Build(host)
    page:SetQuery("vancleef")
    helpers.assertTrue(rowIn(page.results, "instance:36") ~= nil, "search by boss")

    local kinds = {}
    for _, event in ipairs(ns.Services.Chronicle.Collect()) do
        if event.target == 36 then
            kinds[#kinds + 1] = event.kind
        end
    end
    table.sort(kinds)
    helpers.assertEqual(table.concat(kinds, " "), "boss instance", "chronicle events")

    local link = ns.Services.Notes.LinkKey("instances", 36)
    helpers.assertEqual(ns.Widgets.LinkRows.ForLink(link).target, 36, "linked note")
    host:Hide()

    _G.time = os.time
    mock.locks = {}
    mock.bags[0] = nil
    mock.rolls = {}
    for _, scope in ipairs(ns.recordScopes) do
        wipe(scope.bundle.instances)
        scope.bestiary.mobs[639] = nil
    end
    ns.characterDB.meta.instanceRun = nil
    ns.DataChanged()
end)

helpers.test("Mobs never seen as a unit show no count of sightings", function()
    local Bestiary = ns.Services.Bestiary
    helpers.assertFalse(Bestiary.ShowsSightings({ sightings = 0, kills = 2 }, "mob"), "known from kills only")
    helpers.assertTrue(Bestiary.ShowsSightings({ sightings = 3 }, "mob"), "seen mob")
    helpers.assertTrue(Bestiary.ShowsSightings({ sightings = 0 }, "npc"), "npcs keep the count")

    ns.bestiaryDB.mobs[8960] = { kills = 2, sightings = 0, maps = {}, firstSeen = os.time() }
    local host = CreateFrame("Frame", nil, frame)
    local detail = ns.Modules.BestiaryDetail.Build(host)
    detail:SetEntry({ id = 8960, kind = "mob", kills = 2, sightings = 0, maps = {} })
    helpers.assertEqual(
        detail.head.groups[1].rows[detail.head.groups[1].count].label:GetText(),
        "Kills",
        "no sightings"
    )
    host:Hide()
    ns.bestiaryDB.mobs[8960] = nil
end)

helpers.test("The creature dying right after an encounter is its boss", function()
    local Instances = ns.Services.Instances
    mock.instanceType, mock.instanceName, mock.instanceID = "party", "Die Halle der Thanen", 3065
    mock.Fire("PLAYER_ENTERING_WORLD")
    ns.bestiaryDB.mobs[8971] = { name = "Magmatus", kills = 1, sightings = 0, maps = {} }
    -- The encounter has a name of its own and the boss dies a moment after its end.
    mock.Fire("ENCOUNTER_END", 10, "Infurnus", 1, 5, 1)
    mock.Fire("UNIT_DIED", "Player-1-00000001")
    mock.Fire("PARTY_KILL", "Player-1-00000001", "Creature-0-1-3065-1-8971-0000008971")
    mock.Fire("UNIT_DIED", "Creature-0-1-3065-1-8972-0000008972")

    local record = Instances.Get(3065)
    helpers.assertEqual(next(record.bosses[10].creatures), 8971, "the first creature that died")
    helpers.assertEqual(next(record.bosses[10].creatures, 8971), nil, "only that creature")
    helpers.assertEqual(Instances.BossTitle(record.bosses[10], 10), "Magmatus (Infurnus)")
    helpers.assertEqual(ns.bestiaryDB.mobs[8971].boss, "Infurnus", "the mob is marked as the boss")
    helpers.assertEqual(ns.Services.Bestiary.FindMob("Infurnus"), 8971, "found by the encounter's name")

    -- Bosses recorded before are learned from the kill times of the bestiary.
    for _, scope in ipairs(ns.recordScopes) do
        local boss = scope.bundle.instances[3065].bosses[10]
        boss.creatures = nil
        boss.lastKill = 1000
        scope.bestiary.mobs[8971] = { name = "Magmatus", kills = 1, lastKill = 1003, maps = {} }
        scope.bestiary.mobs[8972] = { name = "Lavawicht", kills = 1, lastKill = 1004, maps = {} }
        scope.bestiary.mobs[8973] = { name = "Felswicht", kills = 1, lastKill = 999, maps = {} }
    end
    mock.Fire("PLAYER_LOGIN")
    helpers.assertEqual(next(record.bosses[10].creatures), 8971, "the first kill after the boss's")

    mock.Fire("PLAYER_LEAVING_WORLD")
    mock.instanceType, mock.instanceName, mock.instanceID = "none", nil, nil
    mock.Fire("PLAYER_ENTERING_WORLD")
    for _, scope in ipairs(ns.recordScopes) do
        scope.bundle.instances[3065] = nil
        scope.bestiary.mobs[8971] = nil
        scope.bestiary.mobs[8972] = nil
        scope.bestiary.mobs[8973] = nil
    end
    ns.characterDB.meta.instanceRun = nil
    ns.DataChanged()
end)

helpers.test("Bosses without named creatures are found in the bestiary by name", function()
    local Instances = ns.Services.Instances
    mock.instanceType, mock.instanceName, mock.instanceID = "party", "Die Halle der Thanen", 3065
    mock.Fire("PLAYER_ENTERING_WORLD")
    ns.bestiaryDB.mobs[8970] = { name = "Faldrim Anvilmar", kills = 1, sightings = 0, maps = {} }
    -- Clients without the creatures of a fight only name the encounter.
    mock.Fire("ENCOUNTER_END", 9, "Faldrim Anvilmar", 1, 5, 1)

    local record = Instances.Get(3065)
    helpers.assertEqual(record.bosses[9].creatures, nil, "no creatures from the fight")
    helpers.assertEqual(Instances.BossCreature(record.bosses[9]), 8970, "the mob of that name")

    mock.SetLoot({
        {
            link = "|cff0070dd|Hitem:5200|h[Ambossklinge]|h|r",
            name = "Ambossklinge",
            quality = 3,
            locked = true,
            sources = { "Creature-0-1-3065-1-8970-0000008970", 1 },
        },
    })
    mock.Fire("LOOT_OPENED")
    mock.SetLoot({})
    mock.Fire("LOOT_CLOSED")
    helpers.assertEqual(record.bosses[9].seen, "5200:1", "the corpse's loot belongs to the boss")

    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.InstancesBrowser.Build(host)
    view:Reveal(3065)
    local bossRow = rowIn(view.detail.links, "boss:9")
    helpers.assertEqual(bossRow.moduleID, "bestiary", "the boss opens the bestiary")
    helpers.assertEqual(bossRow.target, 8970)
    host:Hide()

    mock.Fire("PLAYER_LEAVING_WORLD")
    mock.instanceType, mock.instanceName, mock.instanceID = "none", nil, nil
    mock.Fire("PLAYER_ENTERING_WORLD")
    for _, scope in ipairs(ns.recordScopes) do
        scope.bundle.instances[3065] = nil
        scope.bestiary.mobs[8970] = nil
    end
    ns.characterDB.meta.instanceRun = nil
    ns.DataChanged()
end)

helpers.test("Loot value follows the items the player takes", function()
    local Bestiary = ns.Services.Bestiary
    local Instances = ns.Services.Instances
    local clock = os.time() + 600
    local realTime = _G.time
    _G.time = function()
        return clock
    end
    mock.items[8711] = { name = "Wolfsfell", link = "|Hitem:8711|h[Wolfsfell]|h", quality = 1, sellPrice = 30 }
    mock.items[8713] = { name = "Minenhelm", link = "|Hitem:8713|h[Minenhelm]|h", quality = 2, sellPrice = 40 }
    local function loot(itemID, guid, locked)
        mock.SetLoot({
            {
                link = mock.items[itemID].link,
                name = mock.items[itemID].name,
                quality = 1,
                locked = locked,
                sources = { guid, 1 },
            },
        })
        mock.Fire("LOOT_OPENED")
        mock.SetLoot({})
        mock.Fire("LOOT_CLOSED")
        mock.RunTimers()
    end

    -- Outside: an item still rolled for is no find and adds no value.
    loot(8711, "Creature-0-1-0-0-8710-0000000001", true)
    helpers.assertEqual(Bestiary.Find(8710).lootValue, nil, "locked slot adds no value")
    helpers.assertEqual(ns.Services.Items.Get(8711).f, 0, "and no find")
    loot(8711, "Creature-0-1-0-0-8710-0000000002", false)
    helpers.assertEqual(Bestiary.Find(8710).lootValue, 30, "taken item adds its value")

    -- Inside: the value follows once the item reaches the bags.
    local bags = mock.bags[0]
    mock.bags[0] = {}
    mock.instanceType, mock.instanceName, mock.instanceID = "party", "Todesminen", 8714
    mock.difficultyID, mock.difficultyName, mock.groupSize = 1, "Normal", 5
    mock.Fire("PLAYER_ENTERING_WORLD")
    loot(8713, "Creature-0-1-0-0-8712-0000000001", false)
    helpers.assertEqual(Bestiary.Find(8712).lootValue, nil, "no value before it arrives")
    mock.bags[0] = { { 8713, 1 } }
    mock.Fire("BAG_UPDATE_DELAYED")
    mock.RunTimers()
    helpers.assertEqual(Bestiary.Find(8712).lootValue, 40, "value once it arrived")
    helpers.assertEqual(ns.Services.Items.Get(8713).f, 1, "and a find")

    mock.Fire("PLAYER_LEAVING_WORLD")
    mock.instanceType, mock.instanceName, mock.instanceID = "none", nil, nil
    mock.Fire("PLAYER_ENTERING_WORLD")
    mock.bags[0] = bags
    for _, scope in ipairs(ns.recordScopes) do
        scope.bundle.instances[8714] = nil
        scope.bestiary.mobs[8710], scope.bestiary.mobs[8712] = nil, nil
        scope.items.items[8711], scope.items.items[8713] = nil, nil
    end
    ns.characterDB.meta.instanceRun = nil
    _G.time = realTime
    ns.DataChanged()
end)

helpers.test("Group members met without recording count once it resumes", function()
    local Encounters = ns.Services.Encounters
    local erik = { guid = "Player-1-000000E1", name = "Erik", surname = "Grau", class = "ROGUE" }
    local function roster()
        mock.Fire("GROUP_ROSTER_UPDATE")
        mock.RunTimers()
    end

    ns.db.options.recording.encounters = false
    mock.hooks.AcceptGroup()
    mock.grouped = true
    mock.players.party1 = erik
    roster()
    helpers.assertEqual(Encounters.Get(erik.guid), nil, "not recorded")
    helpers.assertEqual(ns.characterDB.meta.group[erik.guid], nil, "and not marked as counted")

    ns.db.options.recording.encounters = true
    ns.DataChanged()
    mock.RunTimers()
    helpers.assertEqual(Encounters.Get(erik.guid).counts.group, 1, "counted once recording resumes")
    roster()
    helpers.assertEqual(Encounters.Get(erik.guid).counts.group, 1, "still once per group")

    mock.grouped = false
    mock.players.party1 = nil
    roster()
    for _, scope in ipairs(ns.recordScopes) do
        scope.bundle.encounters[erik.guid] = nil
    end
end)

helpers.test("Unlearned recipes stay recorded but are no longer learned", function()
    local known = ns.characterDB.meta.recipesKnown
    local tradeSkill = _G.C_TradeSkillUI
    local getInfo = tradeSkill.GetRecipeInfo
    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertEqual(known[9001], true, "learned")

    -- The profession window lists it as not learned any more.
    tradeSkill.GetRecipeInfo = function(recipeID)
        local info = getInfo(recipeID)
        info.learned = false
        return info
    end
    mock.Fire("TRADE_SKILL_SHOW")
    tradeSkill.GetRecipeInfo = getInfo
    helpers.assertEqual(known[9001], false, "unlearned")
    helpers.assertTrue(ns.recipesDB.recipes[9001] ~= nil, "still recorded")
    helpers.assertEqual(ns.Services.Crafting.KnownRecipeFor(12345), nil, "not crafted any more")

    -- A dropped profession unlearns its recipes; one only seen missing does not.
    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertEqual(known[9001], true, "learned again")
    local getProfessions, getProfessionInfo = _G.GetProfessions, _G.GetProfessionInfo
    _G.GetProfessionInfo = function(index)
        if index == 1 then
            return "Kräuterkunde", 136245, 1, 75, 1, 0, 182, 0
        end
        return getProfessionInfo(index)
    end
    mock.Fire("SKILL_LINES_CHANGED")
    _G.GetProfessions = function()
        return nil, nil, nil, nil, 5
    end
    mock.Fire("SKILL_LINES_CHANGED")
    helpers.assertEqual(known[9001], false, "profession dropped")
    mock.Fire("SKILL_LINES_CHANGED")
    _G.GetProfessions, _G.GetProfessionInfo = getProfessions, getProfessionInfo

    mock.Fire("TRADE_SKILL_SHOW")
    helpers.assertEqual(known[9001], true, "learned once the window lists it")
    ns.DataChanged()
end)

helpers.test("The lore tab shows stories, the register and their corrections", function()
    local Lore = ns.Services.Lore
    local mobs, quests, texts = ns.bestiaryDB.mobs, ns.charDB.quests, ns.sharedDB.questTexts
    mobs[9590] = { name = "Defias-Schleicher", maps = {} }
    mobs[9591] = { name = "Defias-Wegelagerer", maps = {} }
    local ids = {}
    local function quest(questID, text, giver)
        quests[questID] = { turnins = 0, n = "Kapitel " .. questID, s = questID, g = giver }
        texts[questID] = { d = text, r = "Gut gemacht.", l = "deDE", s = 1, t = 1 }
        ids[#ids + 1] = questID
    end
    quest(9501, "Die Defias bedrohen den Hof.", 9580)
    quest(9502, "Die Defias stehlen Vieh.", 9580)
    quest(9503, "Folgt den Defias in die Mine.", 9580)
    for questID = 9510, 9521 do
        quest(questID, "Sammelt Kräuter am Fluss.")
    end
    ns.DataChanged()

    local host = CreateFrame("Frame", nil, frame)
    local view = ns.Modules.LoreBrowser.Build(host)
    view:SetView("stories")
    helpers.assertTrue(rowIn(view.scroll, "t:defias") ~= nil, "the story is listed")
    view:Reveal("t:defias")
    local detail = view.detail
    helpers.assertTrue(detail.pages.frame:IsShown(), "chapters on parchment")
    helpers.assertEqual(detail.pages.pages[2].number:GetText(), "Kapitel 2 von 3")
    helpers.assertTrue(detail.pages.pages[1].text:GetText():find("Die Defias bedrohen den Hof.", 1, true) ~= nil)
    helpers.assertEqual(rowIn(detail.links, "quest:9502").value, "Kapitel 2")
    helpers.assertTrue(rowIn(detail.links, "term:defias") ~= nil, "participant")

    -- A right-click on a chapter takes it out of the story.
    local owner = CreateFrame("Frame", nil, host)
    rowIn(detail.links, "quest:9503").onRightClick(rowIn(detail.links, "quest:9503"), owner)
    mock.ContextMenu()["Aus dem Strang nehmen"].run()
    helpers.assertTrue(Lore.IsOut(9503), "taken out")
    view:Refresh()
    helpers.assertEqual(rowIn(detail.links, "quest:9503"), nil, "the detail follows")

    -- Renamed through the Correct menu.
    detail.correctButton.__scripts.OnClick(detail.correctButton)
    mock.ContextMenu()["Umbenennen …"].run()
    mock.AnswerPrompt("Die Bruderschaft")
    helpers.assertEqual(Lore.Story("t:defias").name, "Die Bruderschaft")

    -- The quest detail links its story and gives a quest taken out back.
    local questView = ns.Modules.QuestsBrowser.Build(CreateFrame("Frame", nil, frame))
    questView:Reveal(9501)
    helpers.assertTrue(rowIn(questView.detail.links, "story:t:defias") ~= nil, "story of the quest")
    questView:Reveal(9503)
    rowIn(questView.detail.links, "lore:out").onClick()
    helpers.assertTrue(not Lore.IsOut(9503), "bundled again")

    -- A quest in no story moves into one from its detail or from the quest list.
    questView:Reveal(9510)
    local loose = rowIn(questView.detail.links, "lore:none")
    helpers.assertEqual(loose.text, "In keinem Strang")
    loose.onRightClick(loose, owner)
    mock.ContextMenu()["In Strang verschieben>Die Bruderschaft"].run()
    helpers.assertEqual(Lore.StoryOf(9510).key, "t:defias", "moved from the quest detail")
    questView.scroll.onRightClick({ questID = 9511 }, owner)
    mock.ContextMenu()["In Strang verschieben>Die Bruderschaft"].run()
    helpers.assertEqual(Lore.StoryOf(9511).key, "t:defias", "moved from the quest list")

    -- The register opens a term with its quests.
    view:Reveal("term:defias")
    helpers.assertTrue(rowIn(view.scroll, "term:defias") ~= nil, "the register is shown")
    helpers.assertEqual(detail.head.groups[1].rows[1].value:GetText(), "Gruppe")
    helpers.assertTrue(rowIn(detail.links, "quest:9501") ~= nil, "a quest that names it")
    helpers.assertFalse(detail.pages.frame:IsShown(), "no parchment")

    Lore.ResetCorrections()
    for _, questID in ipairs(ids) do
        quests[questID], texts[questID] = nil, nil
    end
    mobs[9590], mobs[9591] = nil, nil
    ns.DataChanged()
end)
