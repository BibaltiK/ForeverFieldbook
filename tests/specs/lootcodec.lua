local helpers = ...

local ns = helpers.newNamespace()
helpers.loadFile("Services/LootCodec.lua", ns)

local Codec = ns.Services.LootCodec

local function countKeys(tbl)
    local count = 0
    for _ in pairs(tbl) do
        count = count + 1
    end

    return count
end

helpers.test("Encode sorts item ids and Decode restores them", function()
    local text = Codec.Encode({ [30] = 2, [5] = 1 })
    helpers.assertEqual(text, "5:1,30:2")

    local loot = Codec.Decode(text)
    helpers.assertEqual(loot[30], 2)
    helpers.assertEqual(loot[5], 1)
end)

helpers.test("Add accumulates counts per item", function()
    local text = Codec.Add(nil, 7, 2)
    text = Codec.Add(text, 7, 3)
    text = Codec.Add(text, 9, 1)

    helpers.assertEqual(text, "7:5,9:1")
end)

helpers.test("Decode skips malformed pairs", function()
    local loot = Codec.Decode("12:3,garbage,x:y,4:")
    helpers.assertEqual(countKeys(loot), 1)
    helpers.assertEqual(loot[12], 3)
end)

helpers.test("Empty or missing loot decodes to an empty table", function()
    helpers.assertEqual(countKeys(Codec.Decode(nil)), 0)
    helpers.assertEqual(Codec.Encode({}), "")
end)
