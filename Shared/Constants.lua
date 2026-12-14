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
    dashboard = "Interface\\Icons\\INV_Misc_Map_01",
    notes = "Interface\\Icons\\INV_Misc_Book_09",
    collection = "Interface\\Icons\\INV_Misc_Bag_10",
    bestiary = "Interface\\Icons\\Ability_Hunter_BeastTaming",
    books = "Interface\\Icons\\INV_Misc_Book_11",
    item = "Interface\\Icons\\INV_Misc_Bag_08",
    recipe = "Interface\\Icons\\INV_Misc_Note_01",
    quest = "Interface\\Icons\\INV_Misc_Note_02",
    fishing = "Interface\\Icons\\Trade_Fishing",
    location = "Interface\\Icons\\INV_Misc_Map_01",
    search = "Interface\\Icons\\INV_Misc_Spyglass_03",
}

Constants.layout = {
    rowHeight = 30,
    listWidth = 280,
}
