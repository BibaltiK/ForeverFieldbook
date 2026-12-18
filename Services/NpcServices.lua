local _, ns = ...

-- Services that NPCs offer, such as flight masters, trainers or bankers. A
-- service is recorded when its window opens, together with the precise place of
-- the NPC. Records keep them in `services` as "flight,trainer,...", and the
-- subtitle of a trainer, such as "Hunter Trainer", in `trainer`.
local NpcServices = ns.Services.NpcServices
local Bestiary = ns.Services.Bestiary
local Compat = ns.Compat

NpcServices.order = { "flight", "innkeeper", "trainer", "bank", "repair", "stable", "auctioneer" }

local LABELS = {
    flight = "Flight master",
    innkeeper = "Innkeeper",
    trainer = "Trainer",
    bank = "Banker",
    repair = "Repairs",
    stable = "Stable master",
    auctioneer = "Auctioneer",
}

function NpcServices.Title(service)
    return ns.L[LABELS[service] or service]
end

function NpcServices.Has(entry, service)
    return entry.services ~= nil and ("," .. entry.services .. ","):find("," .. service .. ",", 1, true) ~= nil
end

-- The services of a record in the order of NpcServices.order.
function NpcServices.List(entry)
    local list = {}
    if not entry.services then
        return list
    end

    for _, service in ipairs(NpcServices.order) do
        if NpcServices.Has(entry, service) then
            list[#list + 1] = service
        end
    end

    return list
end

-- The titles of all services of a record, or nil when it has none. A trainer
-- is named by its subtitle once it is known.
function NpcServices.Text(entry)
    local list = NpcServices.List(entry)
    for index = 1, #list do
        local service = list[index]
        list[index] = service == "trainer" and entry.trainer or NpcServices.Title(service)
    end

    return #list > 0 and table.concat(list, ", ") or nil
end

local function add(entry, service)
    if NpcServices.Has(entry, service) then
        return false
    end

    entry.services = entry.services and (entry.services .. "," .. service) or service
    return true
end

function NpcServices.Record(service)
    local creatureID = Compat.InteractionCreatureID()
    if not creatureID or not ns.IsRecording("bestiary") then
        return
    end

    Bestiary.Record("npc")
    local subtitle = service == "trainer" and Compat.UnitSubtitle("npc") or nil
    for _, scope in ipairs(ns.recordScopes) do
        local entry = scope.bestiary.npcs[creatureID] or scope.bestiary.mobs[creatureID]
        if entry and subtitle then
            entry.trainer = subtitle
        end
        if entry and add(entry, service) and scope.character then
            local name = entry.name or ns.L["Unknown creature #%d"]:format(creatureID)
            ns.Announce(subtitle or NpcServices.Title(service), name, ns.ChatColors.merchant)
        end
    end

    ns.Services.Locations.MarkCreature(creatureID, true)
    ns.DataChanged()
end

local function recorder(service)
    return function()
        NpcServices.Record(service)
    end
end

ns.On("TAXIMAP_OPENED", NpcServices, recorder("flight"))
ns.On("CONFIRM_BINDER", NpcServices, recorder("innkeeper"))
ns.On("TRAINER_SHOW", NpcServices, recorder("trainer"))
ns.On("BANKFRAME_OPENED", NpcServices, recorder("bank"))
ns.On("PET_STABLE_SHOW", NpcServices, recorder("stable"))
ns.On("AUCTION_HOUSE_SHOW", NpcServices, recorder("auctioneer"))
ns.On("MERCHANT_SHOW", NpcServices, function()
    if Compat.Boolean(CanMerchantRepair()) then
        NpcServices.Record("repair")
    end
end)
