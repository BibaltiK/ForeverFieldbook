local addonName, ns = ...

ns.name = addonName
ns.version = C_AddOns.GetAddOnMetadata(addonName, "Version") or "0.0.0"

-- Shared namespace. Files only communicate through these tables.
ns.modules = {}
ns.moduleByID = {}
-- Module-internal implementation tables (list/detail pairs etc.).
ns.Modules = {}

ns.Locales = {}
ns.LocalePatterns = {}
ns.L = {}
ns.Patterns = {}
ns.locale = "enUS"

ns.Util = {}
ns.Compat = {}
ns.Cache = {}
ns.Codec = {}
---@class ForeverFieldbookConstants
---@field qualityColors table<number, { r: number, g: number, b: number }>
---@field icons table<string, string>
---@field pins table<string, { color: number[], icon: string }>
---@field layout table<string, number>
---@field QualityColor fun(quality?: number): number, number, number

---@type ForeverFieldbookConstants
ns.Constants = {}
ns.Services = {
    Search = {},
    Notes = {},
    Collection = {},
    Bestiary = {},
    SpellEffects = {},
    Abilities = {},
    Books = {},
    BookOrigins = {},
    SpokenStories = {},
    BooksSpoken = {},
    BookMarks = {},
    Items = {},
    Locations = {},
    Fishing = {},
    Gathering = {},
    Encounters = {},
    Instances = {},
    Loot = {},
    LootCodec = {},
    Vendor = {},
    AuctionPrices = {},
    Mail = {},
    Inventory = {},
    QuestItems = {},
    Quests = {},
    QuestTexts = {},
    QuestTextFallback = {},
    QuestLines = {},
    StoryData = {},
    Lore = {},
    Recipes = {},
    Crafting = {},
    Errands = {},
    Overview = {},
    NpcServices = {},
    Chronicle = {},
    Goals = {},
    DataSets = {},
    Backup = {},
}
ns.UI = {
    Theme = {},
    Book = {},
    MapPins = {},
    Portraits = {},
    MapCrops = {},
    Help = {},
    Options = {},
    DataOptions = {},
    RecordingOptions = {},
    DebugOptions = {},
}
ns.Widgets = {}
ns.Toolbar = {}

-- `def.title` is the English key of the title. It is translated where it is shown,
-- because the language chosen in the options is known only after the files load.
function ns.RegisterModule(def)
    if type(def) ~= "table" or not def.id or ns.moduleByID[def.id] then
        return
    end

    def.order = def.order or 100
    ns.modules[#ns.modules + 1] = def
    ns.moduleByID[def.id] = def
end

function ns.SortedModules()
    local sorted = {}
    for index = 1, #ns.modules do
        sorted[index] = ns.modules[index]
    end

    table.sort(sorted, function(left, right)
        return left.order < right.order
    end)

    return sorted
end
