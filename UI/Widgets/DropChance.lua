local _, ns = ...

local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.UI.Theme

-- How far a drop chance can be trusted depends on the number of drops, not of
-- kills: with 95% confidence the real chance lies within about 50% of the shown
-- one from 15 drops on, and within about 25% from 60 drops on.
local RELIABILITY = {
    { drops = 60, color = { 0.35, 0.85, 0.35 }, label = "Reliable drop chance" },
    { drops = 15, color = { 1.0, 0.82, 0.22 }, label = "Rough drop chance" },
    { drops = 0, color = { 0.95, 0.42, 0.32 }, label = "Uncertain drop chance, too few drops" },
}

local function reliabilityOf(drops)
    for index = 1, #RELIABILITY do
        if drops >= RELIABILITY[index].drops then
            return RELIABILITY[index]
        end
    end

    return RELIABILITY[#RELIABILITY]
end

-- Fills the value column, its bar and the tooltip note of a list row. Returns the chance
-- in percent, or nil without recorded kills. Quest items often drop only while
-- their quest is active, so their chance is never shown as reliable.
-- `sampleFormat` replaces the text for chances that do not come from kills.
function Widgets.SetDropChance(row, drops, kills, isQuestItem, sampleFormat)
    if kills <= 0 then
        row.value = "?"
        row.note = L["Drop chance unknown, no kills recorded"]
        row.noteColor = Theme.colors.muted
        return nil
    end

    local chance = drops / kills * 100
    local sample = (sampleFormat or L["%d drops from %d kills"]):format(drops, kills)
    row.value = ("%.1f%%"):format(chance)
    row.bar = chance / 100
    if isQuestItem then
        row.note = sample .. "\n" .. L["Often drops only while its quest is active"]
        row.noteColor = Theme.colors.muted
        return chance
    end

    local reliability = reliabilityOf(drops)
    row.valueColor = reliability.color
    row.note = sample .. "\n" .. L[reliability.label]
    row.noteColor = reliability.color
    return chance
end
