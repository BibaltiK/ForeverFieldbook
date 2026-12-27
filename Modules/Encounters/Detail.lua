local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Encounters = ns.Services.Encounters
local Locations = ns.Services.Locations
local LootCodec = ns.Services.LootCodec
local LinkRows = ns.Widgets.LinkRows

local EncountersDetail = {}
ns.Modules.EncountersDetail = EncountersDetail

-- Cast spells, most frequent first, and the total number of casts.
local function spellRows(text)
    local rows = {}
    local total = 0
    for spellID, count in pairs(LootCodec.Decode(text)) do
        local row = LinkRows.Spell(spellID, tostring(count))
        row.count = count
        rows[#rows + 1] = row
        total = total + count
    end

    table.sort(rows, function(left, right)
        if left.count ~= right.count then
            return left.count > right.count
        elseif left.text ~= right.text then
            return left.text < right.text
        end

        return left.key < right.key
    end)

    return rows, total
end

local function countText(entry, kindID)
    local counts = entry.counts
    if kindID == "whisper" then
        return (L["%d received, %d sent"]):format(counts.whisperIn or 0, counts.whisperOut or 0)
    elseif kindID == "buff" then
        return (L["%d given, %d received"]):format(counts.buffOut or 0, counts.buffIn or 0)
    end

    return tostring(Encounters.Count(entry, kindID))
end

local function playerFacts(entry)
    local facts = {}
    local function add(label, value)
        if value then
            facts[#facts + 1] = { label, value }
        end
    end

    add(L["Class"], Encounters.ClassName(entry))
    add(L["Race"], entry.race)
    add(L["Level"], entry.level and tostring(entry.level))
    add(L["Guild"], entry.guild)

    return facts
end

local function countFacts(entry)
    local facts = {}
    for _, kind in ipairs(Encounters.kinds) do
        if Encounters.Count(entry, kind.id) > 0 then
            facts[#facts + 1] = { L[kind.label], countText(entry, kind.id) }
        end
    end

    return facts
end

local function historyFacts(entry)
    local last = ("%s (%s)"):format(ns.Util.FormatRecentTime(entry.lastSeen), Encounters.LastKind(entry))
    return {
        { L["First encounter"], ns.Util.FormatRecentTime(entry.firstSeen) },
        { L["Last encounter"], last },
    }
end

function EncountersDetail.Build(parent)
    local object = {}

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local head = ns.Widgets.CreateDetailHead(panel, { L["Player"], L["Encounters"], L["History"] })

    local links = ns.Widgets.CreateLinkList(panel, function()
        object:SetPlayer(object.guid)
    end)
    links.scroll:SetPoint("TOPLEFT", head.frame, "BOTTOMLEFT", 0, -ns.Widgets.HEAD_LIST_SPACE)
    links.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 46)

    local forget = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    forget:SetSize(100, 22)
    forget:SetPoint("BOTTOMLEFT", 16, 16)
    forget:SetText(L["Forget"])
    forget:SetScript("OnClick", function()
        local guid = object.guid
        local entry = guid and Encounters.Get(guid)
        if entry then
            ns.Widgets.Confirm((L["Forget encounters with %s?"]):format(entry.name), function()
                Encounters.Forget(guid)
            end)
        end
    end)

    local buttons = ns.Widgets.CreateRecordButtons(panel, "encounters")

    function object:SetPlayer(guid)
        local entry = guid and Encounters.Get(guid)
        local changed = self.guid ~= guid
        self.guid = entry and guid or nil
        forget:SetShown(entry ~= nil)
        if not entry then
            head:Clear()
            links:SetData({})
            links.scroll:Hide()
            buttons:SetRecord(nil)
            return
        end

        local color = Encounters.ClassColor(entry) or Theme.colors.text
        head:SetRecord(entry.name, color, playerFacts(entry), countFacts(entry), historyFacts(entry))

        local spots = {}
        Locations.Append(spots, entry, entry.name, "encounter")
        buttons:SetRecord(guid, entry.name, spots)

        local groups = {}
        LinkRows.AddGroup(groups, "buffsOut", L["Buffs given: %d"], spellRows(entry.buffsOut))
        LinkRows.AddGroup(groups, "buffsIn", L["Buffs received: %d"], spellRows(entry.buffsIn))
        LinkRows.AddGroup(groups, "locations", L["Locations: %d"], LinkRows.Locations(spots))
        LinkRows.AddGroup(groups, "notes", L["Notes: %d"], LinkRows.Notes("encounters", guid))

        local data = {}
        ns.Widgets.AppendGroups(data, groups, "encounterdetail:")
        links.scroll:SetShown(#data > 0)
        links:SetData(data)
        if changed then
            links:ScrollToTop()
        end
    end

    object.panel = panel
    object.head = head
    object.links = links
    object.buttons = buttons
    object.forget = forget
    object:SetPlayer(nil)

    return object
end
