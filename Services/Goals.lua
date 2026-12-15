local _, ns = ...

-- Records the player marked as goals: items to obtain, creatures to kill,
-- recipes to learn, quests to finish and places to return to. Goals are kept
-- in the active mode as "moduleID:target" -> { added, reached }, like the links
-- of notes. Their progress is derived from the other services and never stored;
-- only the moment a goal was first reached is kept, so it stays reached.
local Goals = ns.Services.Goals
local Bestiary = ns.Services.Bestiary
local Items = ns.Services.Items
local LootCodec = ns.Services.LootCodec
local Notes = ns.Services.Notes
local Quests = ns.Services.Quests
local Compat = ns.Compat
local Util = ns.Util

local EMPTY = {}

local function store()
    return ns.charDB and ns.charDB.goals
end

-- The tabs whose records can become goals. Places are bookmarks and are never reached.
Goals.MODULES = {
    bestiary = true,
    compendium = true,
    recipes = true,
    quests = true,
    fishing = true,
    gathering = true,
}

function Goals.Supports(moduleID)
    return Goals.MODULES[moduleID] == true
end

function Goals.Get(moduleID, target)
    local goals = store()
    return goals and target ~= nil and goals[Notes.LinkKey(moduleID, target)] or nil
end

function Goals.Has(moduleID, target)
    return Goals.Get(moduleID, target) ~= nil
end

-- Sets or removes the goal and returns whether the record is a goal now.
function Goals.Toggle(moduleID, target)
    local goals = store()
    if not goals or target == nil or not Goals.Supports(moduleID) then
        return false
    end

    local key = Notes.LinkKey(moduleID, target)
    local isGoal = goals[key] == nil
    goals[key] = isGoal and { added = time() } or nil
    ns.DataChanged()
    return isGoal
end

-- Removes every reached goal and returns how many.
function Goals.ClearReached()
    local goals = store()
    local removed = 0
    for key, goal in pairs(goals or EMPTY) do
        if goal.reached then
            goals[key] = nil
            removed = removed + 1
        end
    end

    if removed > 0 then
        ns.DataChanged()
    end

    return removed
end

local function creatureName(creatureID)
    local creature = Bestiary.Find(creatureID)
    return creature and creature.name or ns.L["Unknown creature #%d"]:format(creatureID)
end

-- The creature with the best recorded chance to drop the item, its chance in
-- percent and the number of drops behind it.
local function bestDrop(itemID)
    local bestID, bestChance, bestDrops
    for _, creatureID in ipairs(Items.Sources(itemID)) do
        local mob = Bestiary.Get("mob", creatureID)
        local kills = mob and mob.kills or 0
        if kills > 0 then
            local drops = LootCodec.Decode(mob.loot)[itemID] or 0
            local chance = drops / kills * 100
            if not bestChance or chance > bestChance then
                bestID, bestChance, bestDrops = creatureID, chance, drops
            end
        end
    end

    return bestID, bestChance, bestDrops
end

-- The first source of an item that is not a creature, as text.
local function otherSource(itemID)
    local L = ns.L
    local vendor = Items.Vendors(itemID)[1]
    if vendor then
        return L["Sold by %s"]:format(creatureName(vendor.creatureID))
    end

    local quest = Items.Quests(itemID)[1]
    if quest then
        return L["Quest reward: %s"]:format(Quests.Title(quest.questID))
    end

    local fishing = ns.Services.Fishing.PlacesFor(itemID)[1]
    local fishingPlace = fishing and ns.Services.Fishing.Get(fishing.key)
    if fishingPlace then
        return L["Caught at %s"]:format(ns.Services.Fishing.Title(fishingPlace))
    end

    local gathered = ns.Services.Gathering.PlacesFor(itemID)[1]
    local gatheringPlace = gathered and ns.Services.Gathering.Get(gathered.key)
    if gatheringPlace then
        return L["Gathered at %s"]:format(ns.Services.Gathering.Title(gatheringPlace))
    end

    return nil
end

-- Item goals that are not reached yet and that the creature has dropped.
local function missingDrops(creatureID)
    local missing = 0
    for key, goal in pairs(store() or EMPTY) do
        local moduleID, itemID = Notes.ParseLink(key)
        if moduleID == "compendium" and itemID and not goal.reached then
            for _, sourceID in ipairs(Items.Sources(itemID)) do
                if sourceID == creatureID then
                    missing = missing + 1
                    break
                end
            end
        end
    end

    return missing
end

-- Each kind returns whether the goal is reached now, a short value, its color
-- key and the lines of its progress.
local progressByModule = {}

function progressByModule.compendium(itemID)
    local L = ns.L
    local count = Compat.ItemCount(itemID)
    if count > 0 then
        return true, L["Obtained"], "positive", { L["Owned: %d"]:format(count) }
    end

    local creatureID, chance, drops = bestDrop(itemID)
    if creatureID then
        return false,
            ("%.1f%%"):format(chance),
            "accent",
            {
                L["Best chance: %s from %s"]:format(("%.1f%%"):format(chance), creatureName(creatureID)),
                L["%d drops recorded"]:format(drops),
            }
    end

    local source = otherSource(itemID)
    return false, L["Missing"], "muted", { source or L["No source recorded yet"] }
end

function progressByModule.bestiary(creatureID, goal)
    local L = ns.L
    local creature = Bestiary.Find(creatureID)
    if not creature then
        return false, L["Missing"], "muted", { L["Not recorded yet"] }
    end

    local lines = {}
    local missing = missingDrops(creatureID)
    if missing > 0 then
        lines[#lines + 1] = L["%d |4drop:drops; missing"]:format(missing)
    end
    if creature.lastSeen then
        lines[#lines + 1] = L["Seen %s"]:format(Util.FormatRecentTime(creature.lastSeen))
    end
    if creature.lastKill then
        lines[#lines + 1] = L["Last kill: %s"]:format(Util.FormatRecentTime(creature.lastKill))
    end

    if creature.lastKill and creature.lastKill >= (goal.added or 0) and missing == 0 then
        return true, L["Killed"], "positive", lines
    end
    if missing > 0 then
        return false, L["%d |4drop:drops; missing"]:format(missing), "accent", lines
    end

    -- Rare creatures come back after about the time between their sightings.
    local gap = Bestiary.IsRare(creature) and creature.lastSeen and Bestiary.SightingGap(creature)
    if gap then
        local wait = creature.lastSeen + gap - time()
        lines[#lines + 1] = L["Seen about every %s"]:format(Util.FormatDuration(gap))
        if wait > 0 then
            return false, L["in %s"]:format(Util.FormatDuration(wait)), "muted", lines
        end
        return false, L["Due now"], "accent", lines
    end

    return false, L["Not killed"], "muted", lines
end

function progressByModule.recipes(recipeID)
    local L = ns.L
    local known = ns.characterDB and ns.characterDB.meta.recipesKnown[recipeID]
    if known then
        return true, L["Learned"], "positive", {}
    end

    return false, L["Not learned"], "muted", {}
end

function progressByModule.quests(questID)
    local L = ns.L
    local status = Quests.Status(questID)
    if status == "done" then
        return true, L["Completed"], "positive", {}
    end

    return false, status == "active" and L["Active"] or L["Not accepted"], "accent", {}
end

local function placeProgress(place)
    local L = ns.L
    if not place then
        return false, L["Missing"], "muted", {}
    end

    local lines = { Compat.MapName(place.mapID) }
    if place.lastSeen then
        lines[#lines + 1] = L["Last visit: %s"]:format(Util.FormatRecentTime(place.lastSeen))
    end

    return false, L["Bookmark"], "muted", lines
end

function progressByModule.fishing(placeKey)
    return placeProgress(ns.Services.Fishing.Get(placeKey))
end

function progressByModule.gathering(placeKey)
    return placeProgress(ns.Services.Gathering.Get(placeKey))
end

-- Notes the moment a goal is first reached. Returns true when it was just reached.
local function markReached(goal, done)
    if done and not goal.reached then
        goal.reached = time()
        return true
    end

    return false
end

-- Every goal as { key, moduleID, target, goal, reached, value, color, lines },
-- open goals first and the newest first within both.
function Goals.List()
    local list = {}
    for key, goal in pairs(store() or EMPTY) do
        local moduleID, target = Notes.ParseLink(key)
        local progress = target and progressByModule[moduleID]
        if progress then
            local done, value, color, lines = progress(target, goal)
            list[#list + 1] = {
                key = key,
                moduleID = moduleID,
                target = target,
                goal = goal,
                -- The check below announces and stores it a moment later.
                reached = goal.reached ~= nil or done,
                value = value,
                color = color,
                lines = lines,
            }
        end
    end

    table.sort(list, function(left, right)
        if left.reached ~= right.reached then
            return not left.reached
        end
        local leftAt = left.goal.reached or left.goal.added or 0
        local rightAt = right.goal.reached or right.goal.added or 0
        if leftAt ~= rightAt then
            return leftAt > rightAt
        end

        return left.key < right.key
    end)

    return list
end

-- Number of open and of reached goals.
function Goals.Counts()
    local open, reached = 0, 0
    for _, goal in pairs(store() or EMPTY) do
        if goal.reached then
            reached = reached + 1
        else
            open = open + 1
        end
    end

    return open, reached
end

-- Announces goals that were reached since the last check.
local function check()
    local L = ns.L
    local reachedAny = false
    for key, goal in pairs(store() or EMPTY) do
        local moduleID, target = Notes.ParseLink(key)
        local progress = not goal.reached and target and progressByModule[moduleID]
        if progress and markReached(goal, (progress(target, goal))) then
            reachedAny = true
            local row = ns.Widgets.LinkRows.ForLink(key)
            ns.Announce(L["Goal reached"], row and row.text or key, ns.ChatColors.goal)
        end
    end

    if reachedAny then
        ns.DataChanged()
    end
end

local function scheduleCheck()
    if next(store() or EMPTY) then
        ns.Debounce("goals-check", 1, check)
    end
end

ns.OnDataChanged(Goals, scheduleCheck)
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN", "NEW_RECIPE_LEARNED" }) do
    ns.On(event, Goals, scheduleCheck)
end
