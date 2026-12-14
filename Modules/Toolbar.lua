local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme

local Toolbar = {}
ns.Toolbar = Toolbar

-- Footer bar shared by all tabs: summary counters plus a shortcut to the
-- options panel.
function Toolbar.Build(parent)
    local bar = CreateFrame("Frame", nil, parent)

    bar.text = Theme.CreateMutedText(bar, "")
    bar.text:SetPoint("LEFT")
    bar.text:SetJustifyH("LEFT")

    bar.settings = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    bar.settings:SetSize(100, 20)
    bar.settings:SetPoint("RIGHT")
    bar.settings:SetText(L["Settings"])
    bar.settings:SetScript("OnClick", function()
        if ns.UI.Options then
            ns.UI.Options:Open()
        end
    end)

    function bar:SetText(text)
        self.text:SetText(text or "")
    end

    -- `hideCounters` is set for tabs that show the counters themselves.
    function bar:Refresh(hideCounters)
        if hideCounters then
            self:SetText("")
            return
        end

        local notes = ns.Services.Notes.Count()
        local documents = ns.Services.Books.Count()
        local mobs = ns.Services.Bestiary.Count("mob")
        local npcs = ns.Services.Bestiary.Count("npc")
        local items = ns.Services.Items.Count()
        local recipes = ns.Services.Recipes.Count()
        local quests = ns.Services.Quests.Count("done")
        local text = (L["%d notes"]):format(notes)
            .. "   "
            .. (L["%d documents"]):format(documents)
            .. "   "
            .. (L["%d mobs"]):format(mobs)
            .. "   "
            .. (L["%d NPCs"]):format(npcs)
            .. "   "
            .. (L["%d items"]):format(items)
            .. "   "
            .. (L["%d recipes"]):format(recipes)
            .. "   "
            .. (L["%d completed quests"]):format(quests)
        self:SetText(text)
    end

    return bar
end
