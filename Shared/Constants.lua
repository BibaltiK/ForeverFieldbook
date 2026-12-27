local _, ns = ...

local Constants = ns.Constants

Constants.qualityColors = {
    [0] = { r = 0.62, g = 0.62, b = 0.62 },
    [1] = { r = 1.0, g = 1.0, b = 1.0 },
    [2] = { r = 0.12, g = 1.0, b = 0.0 },
    [3] = { r = 0.0, g = 0.44, b = 0.87 },
    [4] = { r = 0.64, g = 0.21, b = 0.93 },
    [5] = { r = 1.0, g = 0.5, b = 0.0 },
    [6] = { r = 0.9, g = 0.8, b = 0.5 },
    [7] = { r = 0.9, g = 0.8, b = 0.5 },
}

function Constants.QualityColor(quality)
    local color = Constants.qualityColors[quality or 1] or Constants.qualityColors[1]
    return color.r, color.g, color.b
end

Constants.icons = {
    addon = "Interface\\AddOns\\ForeverFieldbook\\Artwork\\Icon",
    portrait = "Interface\\AddOns\\ForeverFieldbook\\Artwork\\Portrait",
    dashboard = "Interface\\Icons\\INV_Misc_Map_01",
    notes = "Interface\\Icons\\INV_Misc_Book_09",
    collection = "Interface\\Icons\\Ability_Mount_RidingHorse",
    bestiary = "Interface\\Icons\\Ability_Hunter_BeastTaming",
    books = "Interface\\Icons\\INV_Misc_Book_11",
    document = "Interface\\Icons\\INV_Scroll_03",
    lore = "Interface\\Icons\\INV_Misc_Book_04",
    story = "Interface\\Icons\\INV_Scroll_05",
    group = "Interface\\Icons\\INV_Banner_02",
    item = "Interface\\Icons\\INV_Misc_Bag_08",
    recipe = "Interface\\Icons\\INV_Misc_Note_01",
    profession = "Interface\\Icons\\Trade_BlackSmithing",
    crafting = "Interface\\Icons\\Trade_Engineering",
    quest = "Interface\\Icons\\INV_Misc_Note_02",
    fishing = "Interface\\Icons\\Trade_Fishing",
    gathering = "Interface\\Icons\\Trade_Herbalism",
    encounter = "Interface\\Icons\\INV_Misc_GroupLooking",
    instance = "Interface\\Icons\\INV_Misc_Key_03",
    boss = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
    npc = "Interface\\Icons\\INV_Misc_Head_Human_01",
    vendor = "Interface\\Icons\\INV_Misc_Coin_01",
    location = "Interface\\Icons\\INV_Misc_Map_01",
    search = "Interface\\Icons\\INV_Misc_Spyglass_03",
    chronicle = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    service = "Interface\\Icons\\INV_Misc_Bag_10",
    death = "Interface\\Icons\\Ability_Rogue_FeignDeath",
    level = "Interface\\Icons\\Spell_Holy_SurgeOfLight",
    discovery = "Interface\\Icons\\INV_Misc_Spyglass_02",
    flight = "Interface\\Icons\\Ability_Hunter_Pet_Owl",
    hearthstone = "Interface\\Icons\\INV_Misc_Rune_01",
    goals = "Interface\\Icons\\Ability_Hunter_SniperShot",
    -- The marker of goals on rows and buttons.
    goalStar = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",
}

-- Colors of the recipe difficulty of the professions window, by
-- Enum.TradeskillRelativeDifficulty: optimal, medium, easy and trivial.
Constants.difficultyColors = {
    [0] = { 1.0, 0.5, 0.25 },
    [1] = { 1.0, 1.0, 0.0 },
    [2] = { 0.25, 0.75, 0.25 },
    [3] = { 0.5, 0.5, 0.5 },
}

-- Icon borders of creatures above the normal rarity.
Constants.rarityColors = {
    elite = { 1.0, 0.75, 0.2 },
    rare = { 0.65, 0.8, 0.95 },
    rareelite = { 0.65, 0.8, 0.95 },
    worldboss = { 0.95, 0.35, 0.25 },
}

-- Map pins by the kind of a spot: ring color and the icon for spots without an
-- item icon.
Constants.pins = {
    herbalism = { color = { 0.3, 0.85, 0.3 }, icon = Constants.icons.gathering },
    mining = { color = { 1.0, 0.55, 0.15 }, icon = "Interface\\Icons\\Trade_Mining" },
    skinning = { color = { 0.65, 0.42, 0.22 }, icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01" },
    fishing = { color = { 0.25, 0.6, 1.0 }, icon = Constants.icons.fishing },
    creature = { color = { 0.9, 0.25, 0.25 }, icon = Constants.icons.bestiary },
    quest = { color = { 0.95, 0.9, 0.5 }, icon = Constants.icons.quest },
    encounter = { color = { 0.7, 0.45, 1.0 }, icon = Constants.icons.encounter },
    item = { color = { 0.8, 0.8, 0.8 }, icon = Constants.icons.item },
    note = { color = { 1.0, 0.72, 0.3 }, icon = Constants.icons.notes },
    service = { color = { 0.35, 0.85, 0.8 }, icon = Constants.icons.npc },
    rare = { color = { 0.65, 0.8, 0.95 }, icon = Constants.icons.bestiary },
    instance = { color = { 0.85, 0.35, 0.95 }, icon = Constants.icons.instance },
}

-- Tint of the cards that stand for a record, by the tab that lists it.
Constants.kindColors = {
    bestiary = Constants.pins.creature.color,
    compendium = Constants.pins.item.color,
    quests = Constants.pins.quest.color,
    encounters = Constants.pins.encounter.color,
    instances = Constants.pins.instance.color,
    fishing = Constants.pins.fishing.color,
    gathering = Constants.pins.herbalism.color,
    notes = Constants.pins.note.color,
    recipes = { 1.0, 0.55, 0.15 },
    crafting = { 0.85, 0.66, 0.25 },
    books = { 0.25, 0.6, 1.0 },
    lore = { 0.5, 0.55, 0.95 },
    collection = { 0.75, 0.5, 0.85 },
    chronicle = { 0.85, 0.66, 0.25 },
}

-- Rows are cards; two pixels of their height are the gap to the next one.
Constants.layout = {
    rowHeight = 32,
    -- Two lines of text next to a large icon.
    browserRowHeight = 44,
    listWidth = 380,
}
