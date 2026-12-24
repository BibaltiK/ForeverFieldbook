local _, ns = ...

local Compat = ns.Compat

local shouldUnitIdentityBeSecret = C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret
-- Only WoW Forever has surnames and this constant; Retail has realm names instead.
local surnameConstants = _G.Constants and _G.Constants.CharacterNameSeparatorConsts
local NAME_SEPARATOR = surnameConstants and surnameConstants.CHARACTERNAME_SURNAME_SEPARATOR or "-"

function Compat.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

-- Reads a possibly secret boolean without testing a secret value as a
-- condition. Returns nil when the value is nil or secret.
function Compat.Boolean(value)
    if value == nil or Compat.IsSecret(value) then
        return nil
    end

    if value then
        return true
    end

    return false
end

function Compat.ItemInfo(itemID)
    if not itemID then
        return nil
    end

    local name, link, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
    if name == nil then
        C_Item.RequestLoadItemDataByID(itemID)
        return nil
    end

    if Compat.IsSecret(name) or Compat.IsSecret(link) then
        return nil
    end

    return { id = itemID, name = name, link = link, quality = quality, icon = icon }
end

-- The id of an item named so, or nil unless the client has the item cached; the
-- client answers 0 for names it does not know.
function Compat.ItemIDByName(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end

    local itemID = C_Item.GetItemIDForItemInfo(name)
    if itemID == nil or Compat.IsSecret(itemID) or itemID <= 0 then
        return nil
    end

    return itemID
end

-- Line types of an item tooltip that carry no text of the item.
local SKIPPED_TOOLTIP_LINES = {
    [Enum.TooltipDataLineType.Blank] = true,
    [Enum.TooltipDataLineType.SellPrice] = true,
    [Enum.TooltipDataLineType.Separator] = true,
}

-- The left texts of the item's tooltip in order, or nil while the client has
-- none for it.
function Compat.ItemTooltipTexts(itemID)
    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(itemID)
    if type(data) ~= "table" or type(data.lines) ~= "table" then
        return nil
    end

    local texts = {}
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if not SKIPPED_TOOLTIP_LINES[line.type] and type(text) == "string" and not Compat.IsSecret(text) then
            texts[#texts + 1] = text
        end
    end

    return texts
end

-- Whether the tooltip data carries the hint that its item can be read. Clients
-- word it as ITEM_READABLE ("<Right Click to Read>") or ITEM_CAN_BE_READ; a
-- client may lack either string.
function Compat.TooltipMarksReadable(data)
    local lines = data and data.lines
    if type(lines) ~= "table" then
        return false
    end

    local readable, canBeRead = _G.ITEM_READABLE, _G.ITEM_CAN_BE_READ
    for index = 2, #lines do
        local text = lines[index].leftText
        if type(text) == "string" and not Compat.IsSecret(text) and (text == readable or text == canBeRead) then
            return true
        end
    end

    return false
end

-- Item tooltips show in red what keeps the player from using the item, such
-- as the class, the armor or weapon type or the level (RED_FONT_COLOR).
local function isRedLine(color)
    local red = type(color) == "table" and color.r
    if type(red) ~= "number" or Compat.IsSecret(red) then
        return false
    end

    return red > 0.99 and color.g < 0.2 and color.b < 0.2
end

-- Whether the player cannot use the item, or nil while the client has not
-- loaded it or offers no tooltip data.
function Compat.ItemUnusable(itemID)
    if not Compat.ItemInfo(itemID) then
        return nil
    end

    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(itemID)
    local lines = type(data) == "table" and data.lines
    if type(lines) ~= "table" then
        return nil
    end

    -- The first line is the name in the colour of its quality.
    for index = 2, #lines do
        local line = lines[index]
        if isRedLine(line.leftColor) or isRedLine(line.rightColor) then
            return true
        end
    end

    return false
end

-- The price a merchant pays for the item in copper, or nil while it is not loaded.
function Compat.SellPrice(itemID)
    local price = select(11, C_Item.GetItemInfo(itemID))
    if price == nil or Compat.IsSecret(price) then
        return nil
    end

    return price
end

-- Icon, class and subclass of items never change, and lists ask for them per
-- row, so they are read once per session.
local itemIcons, itemClasses, recipeProfessions = {}, {}, {}
-- Recipe books teach no recipe of a profession. Clients without the enum use the
-- same subclass id.
local BOOK_SUBCLASS = Enum.ItemRecipeSubclass and Enum.ItemRecipeSubclass.Book or 0

-- The subclass name of a recipe item is the name of its profession, e.g.
-- "Schmiedekunst", or false when it names none.
local function recipeProfession(subClassName, subClassID)
    if Compat.IsSecret(subClassID) or Compat.IsSecret(subClassName) or subClassID == BOOK_SUBCLASS then
        return false
    end
    if type(subClassName) ~= "string" or subClassName == "" then
        return false
    end

    return subClassName
end

local function readInstant(itemID)
    local _, _, subClassName, _, icon, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
    if icon ~= nil and not Compat.IsSecret(icon) then
        itemIcons[itemID] = icon
    end
    if classID ~= nil and not Compat.IsSecret(classID) then
        itemClasses[itemID] = classID
        if classID == Enum.ItemClass.Recipe then
            recipeProfessions[itemID] = recipeProfession(subClassName, subClassID)
        end
    end
end

-- Reads the icon without a server query, so it is available for uncached items.
function Compat.ItemIcon(itemID)
    if not itemID then
        return nil
    end
    if itemIcons[itemID] == nil then
        readInstant(itemID)
    end

    return itemIcons[itemID]
end

-- The item class id (Enum.ItemClass) without a server query.
function Compat.ItemClass(itemID)
    if not itemID then
        return nil
    end
    if itemClasses[itemID] == nil then
        readInstant(itemID)
    end

    return itemClasses[itemID]
end

-- The profession a recipe item belongs to, by the client's localized name, or
-- nil for books and other items.
function Compat.RecipeProfession(itemID)
    if Compat.ItemClass(itemID) ~= Enum.ItemClass.Recipe then
        return nil
    end

    return recipeProfessions[itemID] or nil
end

function Compat.ItemCount(itemID)
    if not itemID then
        return 0
    end

    local count = C_Item.GetItemCount(itemID, true)
    if count == nil or Compat.IsSecret(count) then
        return 0
    end

    return count
end

-- Returns nil for secret unit identities instead of leaking unreadable values.
---@return string? guid
---@return string? name
function Compat.UnitIdentity(unit)
    if not unit then
        return nil
    end

    local exists = Compat.Boolean(UnitExists(unit))
    if not exists then
        return nil
    end

    if shouldUnitIdentityBeSecret and shouldUnitIdentityBeSecret(unit) then
        return nil
    end

    local name = UnitName(unit)
    local guid = UnitGUID(unit)
    if Compat.IsSecret(name) or Compat.IsSecret(guid) then
        return nil
    end

    if not name or not guid then
        return nil
    end

    return guid, name
end

-- The creature behind an interaction window such as a merchant, trainer or
-- flight master, or nil for objects and players.
function Compat.InteractionCreatureID()
    local guid = Compat.UnitIdentity("npc")
    if not guid or not guid:find("^Creature%-") then
        return nil
    end

    return Compat.CreatureIDFromGUID(guid)
end

-- The subtitle under the name of a creature, such as "Hunter Trainer", or nil
-- when it has none. Without a subtitle the second tooltip line holds the level.
function Compat.UnitSubtitle(unit)
    local data = C_TooltipInfo and C_TooltipInfo.GetUnit(unit)
    local line = type(data) == "table" and type(data.lines) == "table" and data.lines[2]
    local text = type(line) == "table" and line.leftText
    if type(text) ~= "string" or Compat.IsSecret(text) or text == "" or text:find(LEVEL, 1, true) then
        return nil
    end

    return text
end

local TRAINER_SERVICE_TYPES = { available = true, unavailable = true, used = true, header = true }

-- The kind of a trainer service: "available", "unavailable", "used" (already
-- learned) or "header". Retail returns it second, Classic-style clients third
-- after a subtext.
function Compat.TrainerServiceType(index)
    local _, second, third = GetTrainerServiceInfo(index)
    if TRAINER_SERVICE_TYPES[second] then
        return second
    end
    if TRAINER_SERVICE_TYPES[third] then
        return third
    end

    return nil
end

-- The recipe a trainer service teaches, by the spell its tooltip shows, and the
-- item it creates, or nil when the tooltip names no spell.
function Compat.TrainerServiceRecipe(index)
    local data = C_TooltipInfo and C_TooltipInfo.GetTrainerService and C_TooltipInfo.GetTrainerService(index)
    local recipeID = type(data) == "table" and data.id or nil
    if Compat.IsSecret(recipeID) or type(recipeID) ~= "number" or recipeID <= 0 then
        return nil
    end

    local link = GetTrainerServiceItemLink(index)
    local resultID = type(link) == "string" and not Compat.IsSecret(link) and C_Item.GetItemInfoInstant(link) or nil
    return recipeID, resultID
end

-- The profession a trainer service belongs to, e.g. "Alchemy", or nil.
function Compat.TrainerServiceProfession(index)
    local name = GetTrainerServiceSkillLine(index)
    if type(name) ~= "string" or Compat.IsSecret(name) or name == "" then
        return nil
    end

    return name
end

-- Returns nil for secret and empty values.
local function readable(value)
    if value == nil or Compat.IsSecret(value) or value == "" then
        return nil
    end

    return value
end

-- The functions of the open quest window that give its texts: "d" the
-- description and "o" the objective of an offered quest, "p" the text of the
-- progress window and "r" that of the reward window.
local QUEST_WINDOW_TEXTS = {
    d = "GetQuestText",
    o = "GetObjectiveText",
    p = "GetProgressText",
    r = "GetRewardText",
}

-- A text of the open quest window, or nil when the window shows none.
function Compat.QuestWindowText(part)
    local read = _G[QUEST_WINDOW_TEXTS[part]]
    if type(read) ~= "function" then
        return nil
    end

    return readable(read())
end

-- The description and objective of the quest at `logIndex` of the quest log.
function Compat.QuestLogTexts(logIndex)
    if type(GetQuestLogQuestText) ~= "function" then
        return nil
    end

    local description, objective = GetQuestLogQuestText(logIndex)
    return readable(description), readable(objective)
end

---@return QuestLineInfo?
local function questLineInfo(questID, mapID)
    local ok, info = pcall(C_QuestLine.GetQuestLineInfo, questID, mapID)
    if ok and type(info) == "table" then
        return info
    end

    return nil
end

-- The quest line of `questID`: its id, name and whether it is a campaign, or
-- nil where the client knows none. Some clients only answer for the map the
-- line's quest giver stands on, so the current map is asked second.
function Compat.QuestLine(questID)
    if not (C_QuestLine and C_QuestLine.GetQuestLineInfo) then
        return nil
    end

    local info = questLineInfo(questID)
    if not info then
        local mapID = Compat.CurrentMapID()
        info = mapID and questLineInfo(questID, mapID)
    end
    if not info then
        return nil
    end

    local lineID = info.questLineID
    if type(lineID) ~= "number" or Compat.IsSecret(lineID) or lineID == 0 then
        return nil
    end

    return lineID, readable(info.questLineName), Compat.Boolean(info.isCampaign) or nil
end

-- The quests of a quest line in their order, or nil.
function Compat.QuestLineQuests(lineID)
    local api = C_QuestLine
    if not (api and api.GetQuestLineQuests) then
        return nil
    end

    local ok, questIDs = pcall(api.GetQuestLineQuests, lineID)
    if not (ok and type(questIDs) == "table") then
        return nil
    end

    local out = {}
    for _, questID in ipairs(questIDs) do
        if type(questID) == "number" and not Compat.IsSecret(questID) then
            out[#out + 1] = questID
        end
    end

    return #out > 0 and out or nil
end

-- Whether a quest is an account quest (Retail's warband quests): it counts as
-- completed for every character of the account, so it says nothing about one.
function Compat.IsAccountQuest(questID)
    if not (C_QuestLog and C_QuestLog.IsAccountQuest) then
        return false
    end

    return Compat.Boolean(C_QuestLog.IsAccountQuest(questID)) == true
end

-- Ids of every quest the character completed, as a list, without account quests.
function Compat.CompletedQuestIDs()
    if not (C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs) then
        return {}
    end

    local out = {}
    for _, questID in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do
        if not Compat.IsAccountQuest(questID) then
            out[#out + 1] = questID
        end
    end
    return out
end

-- The title of any quest, or nil until the client has loaded it. `request`
-- asks the server for it; QUEST_DATA_LOAD_RESULT tells when it arrived.
function Compat.QuestTitle(questID, request)
    local title = C_QuestLog.GetTitleForQuestID and readable(C_QuestLog.GetTitleForQuestID(questID))
    if not title and request and C_QuestLog.RequestLoadQuestByID then
        C_QuestLog.RequestLoadQuestByID(questID)
    end

    return title
end

-- The second value of UnitName is the surname on WoW Forever. On Retail it is the
-- realm, which is missing for players of the own realm.
function Compat.PlayerFullName(unit)
    local name, suffix = UnitName(unit or "player")
    name, suffix = readable(name), readable(suffix)
    if not name or not suffix then
        return name
    end

    return name .. NAME_SEPARATOR .. suffix
end

local function isOtherPlayer(guid)
    return guid:find("^Player%-") ~= nil and guid ~= UnitGUID("player")
end

function Compat.GuildName(unit)
    return readable((GetGuildInfo(unit)))
end

-- Describes another player by unit, or returns nil for creatures, the player's
-- own character and unreadable or not yet loaded identities.
function Compat.PlayerUnit(unit)
    local guid, firstName = Compat.UnitIdentity(unit)
    if not guid or not isOtherPlayer(guid) or firstName == UNKNOWNOBJECT then
        return nil
    end

    local _, class = UnitClass(unit)
    return {
        guid = guid,
        name = Compat.PlayerFullName(unit),
        fromUnit = true,
        class = readable(class),
        race = readable((UnitRace(unit))),
        level = Compat.UnitLevel(unit),
        guild = Compat.GuildName(unit),
    }
end

-- Describes another player who may be out of sight. `name` comes from the event
-- that named the GUID and is used because the client may not know the player.
function Compat.PlayerByGUID(guid, name)
    if type(guid) ~= "string" or Compat.IsSecret(guid) or not isOtherPlayer(guid) then
        return nil
    end

    local _, class, race, _, _, firstName = GetPlayerInfoByGUID(guid)
    name = readable(name) or readable(firstName)
    if not name then
        return nil
    end

    -- Retail chat events also name the own realm, which units leave out.
    if not surnameConstants then
        name = Ambiguate(name, "none")
    end

    return { guid = guid, name = name, class = readable(class), race = readable(race) }
end

-- Opens Blizzard's player menu (whisper, invite, add friend, ignore, ...) at the
-- cursor, as for a player name in chat.
function Compat.OpenPlayerMenu(name, guid)
    if FriendsFrame_ShowDropdown then
        FriendsFrame_ShowDropdown(name, true, nil, nil, nil, nil, nil, nil, nil, nil, guid)
    elseif UnitPopup_OpenMenu then
        UnitPopup_OpenMenu("FRIEND", { name = name, chatTarget = name, connected = true, guid = guid })
    end
end

-- Returns the unit token of a visible unit, or nil.
function Compat.UnitToken(guid)
    return readable(UnitTokenFromGUID(guid))
end

-- The auras a UNIT_AURA event reports as new, or nil for full updates (such as
-- a target change) and unreadable payloads.
function Compat.AddedAuras(updateInfo)
    if updateInfo == nil or Compat.IsSecret(updateInfo) then
        return nil
    end

    if Compat.Boolean(updateInfo.isFullUpdate) ~= false then
        return nil
    end

    return readable(updateInfo.addedAuras)
end

-- Returns spell id, duration and source unit of a readable helpful aura. The
-- source unit is nil when the caster has no unit token, such as a passing player.
function Compat.HelpfulAura(aura)
    if Compat.IsSecret(aura) or Compat.Boolean(aura.isHelpful) ~= true then
        return nil
    end

    local spellID, duration = readable(aura.spellId), readable(aura.duration)
    if not spellID or not duration then
        return nil
    end

    return spellID, duration, readable(aura.sourceUnit)
end

-- False while the client hides auras, which is mainly during combat.
local function aurasReadable()
    return not C_Secrets.ShouldAurasBeSecret()
end

local EMPTY = {}

-- All auras of a unit that match the filter, or an empty list while hidden.
function Compat.UnitAuras(unit, filter)
    if not aurasReadable() or not Compat.Boolean(UnitExists(unit)) then
        return EMPTY
    end

    return readable(C_UnitAuras.GetUnitAuras(unit, filter)) or EMPTY
end

-- Returns spell id, whether the aura is harmful, and its dispel name.
---@return number? spellID
---@return boolean? isHarmful
---@return string? dispelName
function Compat.AuraSpell(aura)
    if Compat.IsSecret(aura) then
        return nil
    end

    local spellID, harmful = readable(aura.spellId), Compat.Boolean(aura.isHarmful)
    if not spellID or harmful == nil then
        return nil
    end

    return spellID, harmful, readable(aura.dispelName)
end

local CROWD_CONTROL_FILTER = "HARMFUL|CROWD_CONTROL"

-- True for a debuff with a crowd control effect, false for other auras, nil when
-- the client hides the instance id. Works while the spell id is secret.
function Compat.IsCrowdControlAura(unit, aura)
    local instanceID = not Compat.IsSecret(aura) and readable(aura.auraInstanceID)
    if not instanceID then
        return nil
    end

    local filtered = Compat.Boolean(C_UnitAuras.IsAuraFilteredOutByInstanceID(unit, instanceID, CROWD_CONTROL_FILTER))
    if filtered == nil then
        return nil
    end

    return not filtered
end

-- The GUID of the unit that cast an aura. It is known even when the caster died.
function Compat.AuraCaster(unit, aura)
    local source = readable(aura.sourceUnit)
    local guid = source and Compat.UnitIdentity(source)
    if guid then
        return guid
    end

    local instanceID = readable(aura.auraInstanceID)
    if not instanceID or not aurasReadable() then
        return nil
    end

    return readable(C_UnitAuras.GetAuraCasterGUID(unit, instanceID))
end

function Compat.InCombat(unit)
    return Compat.Boolean(UnitAffectingCombat(unit)) == true
end

-- True if an entry of the list, or the field `key` of one (or its `subkey`), is
-- secret. The meter hides these values during combat and on restricted maps.
local function anySecret(list, key, subkey)
    for index = 1, #list do
        local entry = list[index]
        if Compat.IsSecret(entry) then
            return true
        end
        local value = entry[key]
        if subkey and value ~= nil and not Compat.IsSecret(value) then
            value = value[subkey]
        end
        if Compat.IsSecret(value) then
            return true
        end
    end

    return false
end

-- The ids of the damage meter sessions the client still keeps.
function Compat.MeterSessions()
    local ids = {}
    for _, session in ipairs(readable(C_DamageMeter.GetAvailableCombatSessions()) or EMPTY) do
        local sessionID = not Compat.IsSecret(session) and readable(session.sessionID)
        if sessionID then
            ids[#ids + 1] = sessionID
        end
    end

    return ids
end

-- The units of a damage meter session, or nil while the client hides them.
-- `meterType` is a key of Enum.DamageMeterType.
function Compat.MeterSources(sessionID, meterType)
    local session = readable(C_DamageMeter.GetCombatSessionFromID(sessionID, Enum.DamageMeterType[meterType]))
    local sources = session and readable(session.combatSources)
    if not sources or anySecret(sources, "name") then
        return nil
    end

    return sources
end

-- Returns creature id and name of a unit from MeterSources.
function Compat.MeterCreature(source)
    return readable(source.sourceCreatureID), readable(source.name)
end

-- The spells a unit from MeterSources used or, for damage taken, was hit by; nil
-- while the client hides them.
function Compat.MeterSpells(sessionID, meterType, source)
    local guid, creatureID = readable(source.sourceGUID), readable(source.sourceCreatureID)
    if not guid and not creatureID then
        return EMPTY
    end

    local details = readable(
        C_DamageMeter.GetCombatSessionSourceFromID(sessionID, Enum.DamageMeterType[meterType], guid, creatureID)
    )
    local spells = details and readable(details.combatSpells)
    if not spells or anySecret(spells, "spellID") or anySecret(spells, "combatSpellDetails", "unitName") then
        return nil
    end

    return spells
end

-- Returns the spell id and, if the other side is a creature, its name.
function Compat.MeterSpell(spell)
    local unit = readable(spell.combatSpellDetails)
    local isCreature = unit and Compat.Boolean(unit.isMob) == true
    return readable(spell.spellID), isCreature and readable(unit.unitName) or nil
end

-- Returns the name of an encounter and its bosses as { creatureID, name } pairs.
-- `unitStatus` is the last value of ENCOUNTER_END; clients without it give no
-- bosses.
function Compat.EncounterBosses(encounterName, unitStatus)
    local bosses = {}
    for _, status in ipairs(readable(unitStatus) or EMPTY) do
        local creatureID = not Compat.IsSecret(status) and readable(status.creatureID)
        if creatureID then
            bosses[#bosses + 1] = { creatureID = creatureID, name = readable(status.creatureName) }
        end
    end

    return readable(encounterName), bosses
end

-- Returns spell id, type and the data of a loss of control of the player. The
-- client documents them as always secret outside of PvP spectating, so this is
-- nil almost every time.
function Compat.LossOfControl(index)
    local data = readable(C_LossOfControl.GetActiveLossOfControlData(index))
    local spellID = data and readable(data.spellID)
    if not data or not spellID then
        return nil
    end

    return spellID, readable(data.locType), data
end

-- The last damage events before the player died.
function Compat.DeathRecapEvents()
    if Compat.Boolean(C_DeathRecap.HasRecapEvents()) ~= true then
        return EMPTY
    end

    return readable(C_DeathRecap.GetRecapEvents()) or EMPTY
end

-- Returns spell id and the GUID of the attacker, or nil for melee hits, falls
-- and the like.
function Compat.DeathRecapSpell(recapEvent)
    if Compat.IsSecret(recapEvent) then
        return nil
    end

    local spellID, attacker = readable(recapEvent.spellId), readable(recapEvent.sourceGUID)
    if not spellID or not attacker then
        return nil
    end

    return spellID, attacker
end

-- The creature that hit the player most often before the last death, or nil.
function Compat.DeathRecapKiller()
    local hits, best, bestHits = {}, nil, 0
    for _, recapEvent in ipairs(Compat.DeathRecapEvents()) do
        local _, attacker = Compat.DeathRecapSpell(recapEvent)
        local creatureID = attacker and attacker:find("^Creature%-") and Compat.CreatureIDFromGUID(attacker)
        if creatureID then
            hits[creatureID] = (hits[creatureID] or 0) + 1
            if hits[creatureID] > bestHits then
                best, bestHits = creatureID, hits[creatureID]
            end
        end
    end

    return best
end

-- Battlegrounds and arenas, where groups consist of strangers.
function Compat.InPvPInstance()
    local _, instanceType = IsInInstance()
    return instanceType == "pvp" or instanceType == "arena"
end

---@return string? name
---@return number? icon
function Compat.SpellInfo(spellID)
    local info = C_Spell.GetSpellInfo(spellID)
    if not info or Compat.IsSecret(info) then
        return nil
    end

    return readable(info.name), readable(info.iconID)
end

-- Whether the client counts the spell as crowd control, such as a stun or fear.
function Compat.IsSpellCrowdControl(spellID)
    return Compat.Boolean(C_Spell.IsSpellCrowdControl(spellID)) == true
end

-- Returns nil while the text is not loaded and for spells without a text.
function Compat.SpellDescription(spellID)
    return readable(C_Spell.GetSpellDescription(spellID))
end

-- SPELL_DATA_LOAD_RESULT follows once the text is loaded.
function Compat.RequestSpell(spellID)
    C_Spell.RequestLoadSpellData(spellID)
end

-- Returns nil for unknown (skull, level -1) or unreadable levels.
function Compat.UnitLevel(unit)
    local level = UnitLevel(unit)
    if level == nil or Compat.IsSecret(level) or type(level) ~= "number" or level <= 0 then
        return nil
    end

    return level
end

-- Whether the unit is female, which picks the female form of a creature name in
-- some client languages. UnitSex returns 1 (unknown), 2 (male) or 3 (female);
-- nil when it is secret or unknown.
function Compat.UnitIsFemale(unit)
    local sex = readable(UnitSex(unit))
    if type(sex) ~= "number" or sex == 1 then
        return nil
    end

    return sex == 3
end

-- Classification names the rarity: normal, elite, rare, rareelite, worldboss, ...
function Compat.UnitClassification(unit)
    local classification = UnitClassification(unit)
    if classification == nil or Compat.IsSecret(classification) or type(classification) ~= "string" then
        return nil
    end

    return classification
end

-- Returns the id of the creature type, which is the same in every client language.
function Compat.UnitCreatureType(unit)
    local _, typeID = UnitCreatureType(unit)
    return readable(typeID)
end

-- Type names do not change; the bestiary asks for them per row.
local creatureTypeNames = {}

function Compat.CreatureTypeName(typeID)
    if typeID == nil then
        return nil
    end

    local name = creatureTypeNames[typeID]
    if name == nil then
        local info = C_CreatureInfo.GetCreatureTypeInfo(typeID)
        -- Unknown types are remembered as false.
        name = info and readable(info.name) or false
        creatureTypeNames[typeID] = name
    end

    return name or nil
end

-- Hostile creatures can be attacked; friendly NPCs and vendors cannot.
function Compat.IsAttackable(unit)
    return Compat.Boolean(UnitCanAttack("player", unit)) == true
end

-- Returns itemID, name, quality and the quest flags (isQuestItem, questID,
-- isActive) of a loot slot, or nil for coins and currency.
function Compat.LootSlotItem(slot)
    local link = GetLootSlotLink(slot)
    if link == nil or Compat.IsSecret(link) then
        return nil
    end

    local itemID = ns.Util.ParseItemID(link)
    if not itemID then
        return nil
    end

    local _, name, _, _, quality, locked, isQuestItem, questID, isActive = GetLootSlotInfo(slot)
    if Compat.IsSecret(name) then
        name = nil
    end
    if Compat.IsSecret(quality) then
        quality = nil
    end

    if Compat.IsSecret(questID) then
        questID = nil
    end

    return itemID,
        name,
        quality,
        Compat.Boolean(isQuestItem),
        questID,
        Compat.Boolean(isActive),
        Compat.Boolean(locked) == true
end

function Compat.IsMoneySlot(slot)
    return GetLootSlotType(slot) == Enum.LootSlotType.Money
end

-- The player's money in copper, or nil while it is not readable.
function Compat.PlayerMoney()
    local money = GetMoney()
    if Compat.IsSecret(money) then
        return nil
    end

    return money
end

-- True while the open loot window holds a catch from fishing.
function Compat.IsFishingLoot()
    return Compat.Boolean(IsFishingLoot()) == true
end

-- Name of the subzone, or an empty string where the client has none.
function Compat.SubZone()
    local name = GetSubZoneText()
    if Compat.IsSecret(name) or type(name) ~= "string" then
        return ""
    end

    return name
end

local function findSkill(wantedLine, ...)
    for index = 1, select("#", ...) do
        local profession = select(index, ...)
        if profession then
            local _, _, skill, maximum, _, _, skillLine, modifier = GetProfessionInfo(profession)
            if not Compat.IsSecret(skillLine) and skillLine == wantedLine then
                if Compat.IsSecret(skill) or Compat.IsSecret(maximum) or Compat.IsSecret(modifier) then
                    return nil
                end

                return skill, maximum, modifier or 0
            end
        end
    end

    return nil
end

-- Returns skill, maximum and bonus of an Enum.Profession, or nil when it is not
-- learned. The order of GetProfessions differs between clients and unknown
-- professions are nil, so the profession is found by its skill line.
function Compat.ProfessionSkill(profession)
    return findSkill(C_TradeSkillUI.GetProfessionSkillLineID(profession), GetProfessions())
end

local function addProfessions(out, ...)
    for index = 1, select("#", ...) do
        local profession = select(index, ...)
        if profession then
            local name, icon, skill, maximum = GetProfessionInfo(profession)
            if readable(name) and not Compat.IsSecret(skill) and not Compat.IsSecret(maximum) then
                out[#out + 1] = { name = name, icon = icon, skill = skill, max = maximum }
            end
        end
    end

    return out
end

-- The learned professions as { name, icon, skill, max }, in the order of the
-- spellbook. Unreadable professions are left out.
function Compat.Professions()
    return addProfessions({}, GetProfessions())
end

local function addProfessionNames(out, ...)
    for index = 1, select("#", ...) do
        local profession = select(index, ...)
        if profession then
            local name = readable((GetProfessionInfo(profession)))
            if not name then
                return nil
            end
            out[name] = true
        end
    end

    return out
end

-- The names of the learned professions as a set, or nil while one of them is
-- not readable, so an unreadable name is never taken for a dropped profession.
function Compat.ProfessionNames()
    return addProfessionNames({}, GetProfessions())
end

-- One spell per gathering profession. All ranks share its name.
local GATHERING_SPELLS = { herbalism = 2366, mining = 2575, skinning = 8613 }

-- Returns "herbalism", "mining" or "skinning" for a gathering spell, otherwise
-- nil. Names are compared, so every rank is found in every client language.
function Compat.GatheringKind(spellID)
    local name = Compat.SpellInfo(spellID)
    if not name then
        return nil
    end

    for kind, gatheringSpellID in pairs(GATHERING_SPELLS) do
        if Compat.SpellInfo(gatheringSpellID) == name then
            return kind
        end
    end

    return nil
end

-- Flat list of guid, quantity pairs for a loot slot.
function Compat.LootSources(slot)
    return { GetLootSourceInfo(slot) }
end

function Compat.CreatureIDFromGUID(guid)
    if not guid or Compat.IsSecret(guid) then
        return nil
    end

    local creatureID = C_CreatureInfo.GetCreatureID(guid)
    if creatureID == nil or Compat.IsSecret(creatureID) then
        return nil
    end

    return creatureID
end

function Compat.CurrentMapID()
    local mapID = C_Map.GetBestMapForUnit("player")
    if mapID == nil or Compat.IsSecret(mapID) then
        return nil
    end

    return mapID
end

-- Returns the map id and the player's position on it from 0 to 1, or nil.
function Compat.PlayerPosition()
    local mapID = Compat.CurrentMapID()
    local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if not position then
        return nil
    end

    local x, y = position:GetXY()
    if not x or not y or Compat.IsSecret(x) or Compat.IsSecret(y) then
        return nil
    end

    return mapID, x, y
end

-- Map names do not change during a session; lists ask for them per record.
local mapNames = {}

function Compat.MapName(mapID)
    if not mapID then
        return nil
    end

    local cached = mapNames[mapID]
    if cached then
        return cached
    end

    local info = C_Map.GetMapInfo(mapID)
    if not info then
        return nil
    end

    local name = info.name
    if name == nil or Compat.IsSecret(name) then
        return nil
    end

    mapNames[mapID] = name
    return name
end

-- The continent a map lies on, found by walking up its parent maps. Maps
-- outside any continent map to false in the cache and return nil.
local continents = {}

function Compat.ContinentOf(mapID)
    if not mapID then
        return nil
    end

    local cached = continents[mapID]
    if cached ~= nil then
        return cached or nil
    end

    local continentType = Enum.UIMapType.Continent
    local found = false
    local current = mapID
    -- A depth limit guards against a parent chain that loops.
    for _ = 1, 10 do
        local info = current and C_Map.GetMapInfo(current)
        if not info then
            break
        end
        if info.mapType == continentType then
            found = current
            break
        end
        current = info.parentMapID
    end

    continents[mapID] = found
    return found or nil
end

-- The name of the flight point the open flight map belongs to.
function Compat.CurrentTaxiNode()
    local mapID = Compat.CurrentMapID()
    if not mapID or not C_TaxiMap or not C_TaxiMap.GetAllTaxiNodes then
        return nil
    end

    for _, node in ipairs(C_TaxiMap.GetAllTaxiNodes(mapID) or {}) do
        if node.state == Enum.FlightPathState.Current then
            return readable(node.name)
        end
    end

    return nil
end

function Compat.BindLocation()
    return readable(GetBindLocation())
end

-- Links that are shift-clicked into a chat window. Retail inserts them with
-- ChatFrameUtil.InsertLink and keeps ChatEdit_InsertLink only as a deprecated
-- wrapper around it, so only one of them is hooked.
function Compat.HookInsertLink(callback)
    local function relay(text)
        if type(text) == "string" and not Compat.IsSecret(text) then
            callback(text)
        end
    end

    if ChatFrameUtil and ChatFrameUtil.InsertLink then
        hooksecurefunc(ChatFrameUtil, "InsertLink", relay)
    elseif ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", relay)
    end
end

-- Puts a link into the chat window being written in, as shift-clicking an item
-- in the bags does, and opens the chat input when none is. A text with the
-- focus, such as a note, takes the link through the hooks of InsertLink and
-- keeps the focus.
function Compat.InsertChatLink(link)
    local insert = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
    if insert and insert(link) or GetCurrentKeyBoardFocus() then
        return
    end

    local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    if open then
        open(link)
    end
end

-- The chat link of a spell, or nil while the client has not loaded it; the
-- load is requested then.
function Compat.SpellLink(spellID)
    local link = readable(C_Spell.GetSpellLink(spellID))
    if not link then
        C_Spell.RequestLoadSpellData(spellID)
    end

    return link
end

-- The chat link of a quest, or nil while the client has not loaded it; the
-- load is requested then where the client can.
function Compat.QuestLink(questID)
    local link = readable(GetQuestLink(questID))
    if not link and C_QuestLog.RequestLoadQuestByID then
        C_QuestLog.RequestLoadQuestByID(questID)
    end

    return link
end

-- Items the player uses from the bags, as callback(bagID, slot). Retail bag
-- buttons call C_Container.UseContainerItem; older clients the global one.
function Compat.HookItemUse(callback)
    if C_Container and C_Container.UseContainerItem then
        hooksecurefunc(C_Container, "UseContainerItem", callback)
    elseif UseContainerItem then
        hooksecurefunc("UseContainerItem", callback)
    end
end

-- The quest an item in the bags starts, or nil.
function Compat.ContainerItemQuest(bagID, slot)
    local info = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bagID, slot)
    if not info or Compat.IsSecret(info) then
        return nil
    end

    local questID = info.questID
    if questID == nil or Compat.IsSecret(questID) or questID == 0 then
        return nil
    end

    return questID
end

-- Adds the item counts of all bags to `out` as out[itemID] = count.
function Compat.BagCounts(out)
    for bagID = Enum.BagIndex.Backpack, Enum.BagIndex.ReagentBag do
        for slot = 1, C_Container.GetContainerNumSlots(bagID) do
            local info = C_Container.GetContainerItemInfo(bagID, slot)
            local itemID = info and info.itemID
            local count = info and info.stackCount
            if itemID and count and not Compat.IsSecret(itemID) and not Compat.IsSecret(count) then
                out[itemID] = (out[itemID] or 0) + count
            end
        end
    end

    return out
end

-- Adds the worn items and bags to `out` as out[itemID] = count, so equipping
-- an item from the bags changes no count.
function Compat.EquippedCounts(out)
    for slot = INVSLOT_FIRST_EQUIPPED, C_Container.ContainerIDToInventoryID(Enum.BagIndex.ReagentBag) do
        local itemID = GetInventoryItemID("player", slot)
        if itemID and not Compat.IsSecret(itemID) then
            out[itemID] = (out[itemID] or 0) + 1
        end
    end

    return out
end

-- The item id of a roll of the group loot, or nil.
function Compat.RollItem(rollID)
    local link = GetLootRollItemLink(rollID)
    if link == nil or Compat.IsSecret(link) then
        return nil
    end

    return ns.Util.ParseItemID(link)
end

-- Name of the dungeon, raid or other instance the player is in, or nil outside.
function Compat.InstanceName()
    local name, instanceType = GetInstanceInfo()
    if instanceType == nil or Compat.IsSecret(instanceType) or instanceType == "none" then
        return nil
    end

    return readable(name)
end

-- Instance types of dungeons, raids and scenarios; battlegrounds and arenas are not recorded.
local RECORDED_INSTANCES = { party = true, raid = true, scenario = true }

-- The dungeon, raid or scenario the player is in as { id, name, kind,
-- difficultyID, difficultyName, groupSize }, or nil anywhere else. Returns nil
-- and true while the client keeps the type or id secret, so that is not
-- mistaken for leaving.
function Compat.CurrentInstance()
    local name, instanceType, difficultyID, difficultyName, _, _, _, instanceID, groupSize = GetInstanceInfo()
    if Compat.IsSecret(instanceType) or Compat.IsSecret(instanceID) then
        return nil, true
    end

    instanceType, instanceID = readable(instanceType), readable(instanceID)
    if not instanceType or not RECORDED_INSTANCES[instanceType] or not instanceID then
        return nil
    end

    return {
        id = instanceID,
        name = readable(name),
        kind = instanceType,
        difficultyID = readable(difficultyID),
        difficultyName = readable(difficultyName),
        groupSize = readable(groupSize),
    }
end

-- Returns the id and name of a boss fight from ENCOUNTER_START or ENCOUNTER_END,
-- and whether it was won; `success` is 1 for a kill.
function Compat.Encounter(encounterID, encounterName, success)
    return readable(encounterID), readable(encounterName), readable(success) == 1
end

-- The instance locks of the character as { id, name, resetAt, difficultyName,
-- extended, bosses, killed }. Clients without instance locks have none.
function Compat.SavedInstances()
    local locks = {}
    if not GetNumSavedInstances or not GetSavedInstanceInfo then
        return locks
    end

    local now = time()
    for index = 1, readable(GetNumSavedInstances()) or 0 do
        local name, _, reset, _, locked, extended, _, _, _, difficultyName, bosses, killed, _, instanceID =
            GetSavedInstanceInfo(index)
        if Compat.Boolean(locked) and readable(instanceID) and readable(reset) then
            locks[#locks + 1] = {
                id = instanceID,
                name = readable(name),
                resetAt = now + reset,
                difficultyName = readable(difficultyName),
                extended = Compat.Boolean(extended) == true,
                bosses = readable(bosses),
                killed = readable(killed),
            }
        end
    end

    return locks
end

-- Calls `callback` whenever the player resets the instances, such as from the
-- menu of the own portrait.
function Compat.OnInstancesReset(callback)
    if ResetInstances then
        hooksecurefunc("ResetInstances", callback)
    end
end

-- True in a group of the dungeon finder, which teleports into the instance.
function Compat.InFinderGroup()
    return IsPartyLFG ~= nil and Compat.Boolean(IsPartyLFG()) == true
end

-- Asks the server for the instance locks; UPDATE_INSTANCE_INFO follows.
function Compat.RequestInstanceLocks()
    if RequestRaidInfo then
        RequestRaidInfo()
    end
end

function Compat.PetSpeciesID(petGUID)
    if petGUID == nil or Compat.IsSecret(petGUID) then
        return nil
    end

    local speciesID = C_PetJournal.GetPetInfoByPetID(petGUID)
    if speciesID == nil or Compat.IsSecret(speciesID) then
        return nil
    end

    return speciesID
end

function Compat.ToyInfo(itemID)
    if not itemID or not C_ToyBox or not C_ToyBox.GetToyInfo then
        return nil
    end

    local _, name, icon, isFavorite = C_ToyBox.GetToyInfo(itemID)
    if name == nil or Compat.IsSecret(name) then
        return nil
    end

    return { name = name, icon = icon, isFavorite = isFavorite }
end

-- Export strings start with this prefix, followed by the method and a colon.
-- "Z" is deflated, "B" only Base64. Both carry text of ns.Codec.Serialize.
local PACK_PREFIX = "FFB1:"

-- Packs text for copying. Compresses where the client offers C_EncodingUtil.
function Compat.Pack(text)
    local util = C_EncodingUtil
    if util and util.CompressString and util.EncodeBase64 then
        local compressed = util.CompressString(text)
        local encoded = compressed and util.EncodeBase64(compressed)
        if encoded then
            return PACK_PREFIX .. "Z:" .. encoded
        end
    end

    return PACK_PREFIX .. "B:" .. ns.Codec.EncodeBase64(text)
end

-- The text of a packed string, or nil and "format", "unsupported" or "damaged".
-- Line breaks and spaces from copying are ignored.
function Compat.Unpack(packed)
    if type(packed) ~= "string" then
        return nil, "format"
    end

    packed = packed:gsub("%s+", "")
    local method, body = packed:match("^FFB1:(%a):(.+)$")
    if not method then
        return nil, "format"
    end

    if method == "B" then
        local text = ns.Codec.DecodeBase64(body)
        if not text then
            return nil, "damaged"
        end
        return text
    end

    local util = C_EncodingUtil
    if method ~= "Z" or not (util and util.DecompressString and util.DecodeBase64) then
        return nil, "unsupported"
    end

    local compressed = util.DecodeBase64(body)
    local text = compressed and util.DecompressString(compressed)
    if not text then
        return nil, "damaged"
    end

    return text
end
