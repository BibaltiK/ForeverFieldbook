local _, ns = ...

local Compat = ns.Compat

local shouldUnitIdentityBeSecret = C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret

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

-- The price a merchant pays for the item in copper, or nil while it is not loaded.
function Compat.SellPrice(itemID)
    local price = select(11, C_Item.GetItemInfo(itemID))
    if price == nil or Compat.IsSecret(price) then
        return nil
    end

    return price
end

-- Reads the icon without a server query, so it is available for uncached items.
function Compat.ItemIcon(itemID)
    if not itemID then
        return nil
    end

    local _, _, _, _, icon = C_Item.GetItemInfoInstant(itemID)
    if icon == nil or Compat.IsSecret(icon) then
        return nil
    end

    return icon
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

-- WoW Forever characters have a first name and a surname. UnitName returns the
-- surname as its second value there.
function Compat.PlayerFullName()
    local name, surname = UnitName("player")
    if Compat.IsSecret(name) or type(name) ~= "string" then
        return nil
    end

    if Compat.IsSecret(surname) or type(surname) ~= "string" or surname == "" then
        return name
    end

    return name .. _G.Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR .. surname
end

-- Returns nil for unknown (skull, level -1) or unreadable levels.
function Compat.UnitLevel(unit)
    local level = UnitLevel(unit)
    if level == nil or Compat.IsSecret(level) or type(level) ~= "number" or level <= 0 then
        return nil
    end

    return level
end

-- Classification names the rarity: normal, elite, rare, rareelite, worldboss, ...
function Compat.UnitClassification(unit)
    local classification = UnitClassification(unit)
    if classification == nil or Compat.IsSecret(classification) or type(classification) ~= "string" then
        return nil
    end

    return classification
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

    local _, name, _, _, quality, _, isQuestItem, questID, isActive = GetLootSlotInfo(slot)
    if Compat.IsSecret(name) then
        name = nil
    end
    if Compat.IsSecret(quality) then
        quality = nil
    end

    if Compat.IsSecret(questID) then
        questID = nil
    end

    return itemID, name, quality, Compat.Boolean(isQuestItem), questID, Compat.Boolean(isActive)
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

local function findFishingSkill(...)
    local fishingLine = C_TradeSkillUI.GetProfessionSkillLineID(Enum.Profession.Fishing)
    for index = 1, select("#", ...) do
        local profession = select(index, ...)
        if profession then
            local _, _, skill, maximum, _, _, skillLine, modifier = GetProfessionInfo(profession)
            if not Compat.IsSecret(skillLine) and skillLine == fishingLine then
                if Compat.IsSecret(skill) or Compat.IsSecret(maximum) or Compat.IsSecret(modifier) then
                    return nil
                end

                return skill, maximum, modifier or 0
            end
        end
    end

    return nil
end

-- Returns skill, maximum and bonus of the player's fishing, or nil when it is
-- not learned. The order of GetProfessions differs between clients and unknown
-- professions are nil, so fishing is found by its skill line.
function Compat.FishingSkill()
    return findFishingSkill(GetProfessions())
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

function Compat.MapName(mapID)
    if not mapID then
        return nil
    end

    local info = C_Map.GetMapInfo(mapID)
    if not info then
        return nil
    end

    local name = info.name
    if name == nil or Compat.IsSecret(name) then
        return nil
    end

    return name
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
