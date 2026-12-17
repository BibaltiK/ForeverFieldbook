local _, ns = ...

-- Small buttons for detail views that add to the errands. The one for items
-- opens a field for the amount below it; Enter or "Add" puts it on the list. It
-- only shows for items that can be planned: crafted by the character, sold by a
-- recorded merchant, gathered or dropped by a creature. The one for quests adds
-- what the quest needs at once.
local L = ns.L
local Theme = ns.UI.Theme
local Widgets = ns.Widgets

local BUTTON_SIZE = 24
local CART_ICON = "Interface\\Icons\\INV_Misc_Bag_10"

-- One field for all buttons, because only one can be open at a time.
local popup

local function addFromPopup()
    local amount = math.max(1, tonumber(popup.amount:GetText()) or 1)
    ns.UI.Errands.Add(popup.itemID, amount, popup.recipeID)
    popup:Hide()
end

local function buildPopup()
    popup = Theme.CreatePanel(UIParent)
    popup:SetSize(210, 34)
    -- Above the Fieldbook window, which shares DIALOG and rises when clicked.
    popup:SetFrameStrata("FULLSCREEN_DIALOG")
    popup:SetToplevel(true)
    popup:EnableMouse(true)

    local label = Theme.CreateText(popup, "GameFontHighlightSmall", L["Amount:"], "details")
    label:SetPoint("LEFT", 10, 0)

    popup.amount = CreateFrame("EditBox", nil, popup, "InputBoxTemplate")
    popup.amount:SetSize(44, 20)
    popup.amount:SetPoint("LEFT", label, "RIGHT", 10, 0)
    popup.amount:SetAutoFocus(false)
    popup.amount:SetNumeric(true)
    popup.amount:SetMaxLetters(4)
    popup.amount:SetScript("OnEnterPressed", addFromPopup)
    popup.amount:SetScript("OnEscapePressed", function()
        popup:Hide()
    end)

    local add = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
    add:SetSize(80, 22)
    add:SetPoint("RIGHT", -6, 0)
    add:SetText(L["Add"])
    add:SetScript("OnClick", addFromPopup)
    popup.add = add
end

local function openPopup(button)
    if popup and popup:IsShown() and popup.owner == button then
        popup:Hide()
        return
    end

    if not popup then
        buildPopup()
    end

    popup.owner = button
    popup.itemID, popup.recipeID = button.itemID, button.recipeID
    popup:ClearAllPoints()
    popup:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -4)
    popup.amount:SetText("1")
    popup:Show()
    popup.amount:SetFocus()
    popup.amount:HighlightText()
end

local function showTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText(L["To the errands"])
    GameTooltip:AddLine(button.tooltip, 1, 1, 1, true)
    GameTooltip:Show()
end

local function hideTooltip()
    GameTooltip:Hide()
end

local function createButton(parent, tooltip, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button:SetNormalTexture(CART_ICON)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.tooltip = tooltip
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", hideTooltip)
    return button
end

-- The caller anchors the button. SetItem(itemID, recipeID) chooses the item;
-- without one, or for an item that cannot be planned, the button hides.
function Widgets.CreateErrandButton(parent)
    local button = createButton(parent, L["Plans the item with what it takes to craft or obtain it."], openPopup)
    -- The field belongs to the record that was shown when it opened.
    button:SetScript("OnHide", function(self)
        if popup and popup.owner == self then
            popup:Hide()
        end
    end)

    function button:SetItem(itemID, recipeID)
        self.itemID, self.recipeID = itemID, recipeID
        if popup and popup.owner == self then
            popup:Hide()
        end
        self:SetShown(itemID ~= nil and ns.Services.Errands.CanObtain(itemID))
    end

    button:SetItem(nil)
    return button
end

local function addQuest(button)
    ns.UI.Errands.AddQuest(button.questID)
end

-- SetQuest(questID) chooses the quest; the button hides while it needs nothing
-- the errands can hold.
function Widgets.CreateQuestErrandButton(parent)
    local button = createButton(
        parent,
        L["Adds the items the quest needs. An objective that names a recipe is crafted, or its recipe learned first."],
        addQuest
    )

    function button:SetQuest(questID)
        self.questID = questID
        self:SetShown(questID ~= nil and #ns.Services.Errands.QuestNeeds(questID) > 0)
    end

    button:SetQuest(nil)
    return button
end
