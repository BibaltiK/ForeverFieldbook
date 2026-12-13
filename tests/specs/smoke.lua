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

local function loadAddon()
    for index = 1, #files do
        helpers.loadFile(files[index], ns)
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

    helpers.assertTrue(ns.db ~= nil, "account database")
    helpers.assertTrue(ns.charDB ~= nil, "character database")
    helpers.assertTrue(ns.bestiaryDB ~= nil, "bestiary database")
    helpers.assertTrue(ns.itemsDB ~= nil, "items database")
    helpers.assertEqual(ns.db.version, 4)
    helpers.assertEqual(ns.charDB.nextNoteID, 1)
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
    helpers.assertEqual(ns.dataMode, "account", "new characters start in account mode")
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
        return entry ~= nil and entry.itemID == 12345
    end)
    helpers.assertTrue(lootRow ~= nil, "loot row")
    helpers.assertEqual(lootRow.entry.icon, 17345, "item icon")
    helpers.assertEqual(lootRow.entry.value, "100.0%", "drop chance")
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
    helpers.assertEqual(ns.Services.Vendor.FormatPrice(stock[1].price), "12S 50K", "formatted price")
    helpers.assertEqual(ns.Services.Vendor.FormatPrice(stock[2].price), "3S", "silver only")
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
    helpers.assertEqual(data[at["offer:3456"]].value, "12S 50K", "price column")
    helpers.assertTrue(at["offer:3456"] < at["group:itemsource:drop"], "drops follow the merchants")
    helpers.assertTrue(at["group:itemsource:drop"] < at["drop:8002"], "drops below their header")
    helpers.assertTrue(at["drop:8002"] < at["drop:8001"], "higher chance first")
    helpers.assertTrue(at["drop:8001"] < at["drop:8003"], "unknown chance last")
    helpers.assertEqual(data[at["drop:8002"]].value, "75.0%", "chance column")
    helpers.assertEqual(data[at["drop:8003"]].value, "?", "no kills, no chance")

    detail.sources.onSelect(data[at["group:itemsource:drop"]])
    helpers.assertEqual(positions()["drop:8002"], nil, "group collapses")
    detail.sources.onSelect(detail.sources.data[positions()["group:itemsource:drop"]])
    helpers.assertTrue(positions()["drop:8002"] ~= nil, "group opens again")

    mobs[8001], mobs[8002], mobs[8003] = nil, nil, nil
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

-- Rows of the overview carry their record id as `target`.
local function dashboardRows(moduleID)
    local header = mock.Find(frame, function(widget)
        return rawget(widget, "dashboardModule") == moduleID
    end)
    local rows = {}
    for _, child in ipairs(header:GetParent().__children) do
        if rawget(child, "entry") and child:IsShown() then
            rows[#rows + 1] = child
        end
    end
    return rows, header
end

helpers.test("The Fieldbook always opens on the overview with newest and most frequent entries", function()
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

    local creatures = dashboardRows("bestiary")
    helpers.assertEqual(#creatures, 8, "three newest and five most seen creatures")
    helpers.assertEqual(creatures[1].entry.target, 7007, "newest creature")
    helpers.assertEqual(creatures[4].entry.target, 7007, "most seen creature")
    helpers.assertEqual(creatures[8].entry.value, "103", "fifth most seen creature")

    local items = dashboardRows("compendium")
    helpers.assertEqual(#items, 8, "three newest and five most found items")
    helpers.assertEqual(items[1].entry.target, 8001, "newest item")
    helpers.assertEqual(items[4].entry.target, 8007, "most found item")

    helpers.assertEqual(#dashboardRows("collection"), 3, "mount, pet and tracked item")
    helpers.assertEqual(dashboardRows("recipes")[1].entry.target, 9001, "newest recipe")
    helpers.assertTrue(#dashboardRows("notes") >= 1, "newest note")
end)

helpers.test("Overview rows reveal their entry in the matching tab", function()
    local function click(moduleID, target)
        ns.UI.Book:Select("dashboard")
        for _, row in ipairs(dashboardRows(moduleID)) do
            if row.entry.target == target then
                row.__scripts.OnClick(row)
                return
            end
        end
        error("no overview row for " .. tostring(target))
    end

    local function selected(key)
        local row = mock.FindRowByKey(frame, key)
        return row ~= nil and row.selectedTexture:IsShown()
    end

    click("bestiary", 7007)
    helpers.assertTrue(selected("npc:7007"), "npc selected")
    helpers.assertEqual(ns.db.filters.bestiary, "npc", "kind follows the creature")
    click("compendium", 8007)
    helpers.assertTrue(selected("item:8007"), "item selected")
    click("recipes", 9001)
    helpers.assertTrue(selected("recipe:9001"), "recipe selected")

    local noteRow = dashboardRows("notes")[1]
    noteRow.__scripts.OnClick(noteRow)
    helpers.assertTrue(selected("note:" .. noteRow.entry.target), "note selected")

    -- A filter that hides the entry is cleared.
    ns.UI.Book:Select("collection")
    mock.MenuItem(ns.L["Type"], "tracked").setSelected("tracked")
    click("collection", "mount:1")
    helpers.assertTrue(selected("mount:1"), "mount selected")
    helpers.assertEqual(ns.db.filters.collection, "all", "hiding filter cleared")

    local _, header = dashboardRows("books")
    header.__scripts.OnClick(header)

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

    local function selected(key)
        -- Other tabs may use the same key, so look for the selected row itself.
        return mock.Find(frame, function(widget)
            local entry = rawget(widget, "entry")
            return entry ~= nil and entry.key == key and widget.selectedTexture:IsShown()
        end) ~= nil
    end

    local compendium = ns.Modules.CompendiumDetail.Build(frame)
    compendium:SetEntry({ id = 12345, name = "Test Item" })
    click(compendium.sources, "drop:8001")
    helpers.assertTrue(selected("mob:8001"), "drop opens the creature")

    local bestiary = ns.Modules.BestiaryDetail.Build(frame)
    bestiary:SetEntry({ kind = "mob", id = 8001, kills = 2, loot = mobs[8001].loot })
    click(bestiary.lootList, "loot:12345")
    helpers.assertTrue(selected("item:12345"), "loot opens the item")
    helpers.assertEqual(click(bestiary.lootList, "loot:99999").target, nil, "unrecorded item is no link")

    local recipes = ns.Modules.RecipesDetail.Build(frame)
    recipes:SetEntry({ id = 9001, name = "Friedenstrank", outputID = 12345, reagents = "777:2" })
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

helpers.test("Options panel registers with Settings and toggles options", function()
    ns.UI.Options:Open()
    helpers.assertEqual(mock.Settings.opened, 1)
    helpers.assertTrue(mock.named.ForeverFieldbookOptionsPanel:IsShown())

    local showIDs = mock.FindCheckBoxByText(mock.named.ForeverFieldbookOptionsPanel, "IDs anzeigen")
    helpers.assertTrue(showIDs ~= nil, "show IDs checkbox")

    showIDs:SetChecked(true)
    showIDs.__scripts.OnClick(showIDs)
    helpers.assertEqual(ns.db.options.showIDs, true)
end)

helpers.test("Bestiary reset keeps the account data intact", function()
    local resetButton = mock.FindButtonByText(mock.named.ForeverFieldbookOptionsPanel, "Bestiarium zurücksetzen")
    helpers.assertTrue(resetButton ~= nil, "bestiary reset button")
    resetButton.__scripts.OnClick(resetButton)
    helpers.assertTrue(mock.AcceptPopup(), "bestiary reset confirmation")
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Bestiary.Count("mob"), 0)
    helpers.assertEqual(ns.Services.Bestiary.Count("npc"), 0)
    helpers.assertTrue(ns.Services.Notes.Create({ title = "bleibt" }) ~= nil)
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

    local body
    for index = 1, #mock.frames do
        local widget = mock.frames[index]
        if rawget(widget, "__template") == "InputScrollFrameTemplate" then
            body = widget
        end
    end
    helpers.assertTrue(body ~= nil, "page body")
    helpers.assertEqual(body.EditBox:GetText(), "Seite eins", "first page shown")
end)

helpers.test("Full reset clears notes, tracked items and options", function()
    local resetButton = mock.FindButtonByText(mock.named.ForeverFieldbookOptionsPanel, "Alle Daten zurücksetzen")
    helpers.assertTrue(resetButton ~= nil, "full reset button")
    resetButton.__scripts.OnClick(resetButton)
    helpers.assertTrue(mock.AcceptPopup(), "full reset confirmation")
    mock.RunTimers()

    helpers.assertEqual(ns.Services.Notes.Count(), 0)
    helpers.assertEqual(ns.Services.Bestiary.Count("mob"), 0)
    helpers.assertEqual(ns.Services.Books.Count(), 0)
    helpers.assertEqual(ns.Services.Items.Count(), 0)
    helpers.assertEqual(ns.Services.Collection.IsTracked(12345), false)
    helpers.assertEqual(ns.db.options.showIDs, false)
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
    helpers.assertEqual(ns.Compat.MapName(1), nil, "secret map name")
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
