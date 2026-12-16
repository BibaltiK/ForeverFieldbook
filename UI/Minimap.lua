local _, ns = ...

local L = ns.L
local Constants = ns.Constants

local MinimapButton = {}
ns.UI.MinimapButton = MinimapButton

local RADIUS = 80
local DEFAULT_ANGLE = 220

local button

local function updatePosition()
    if not button or not ns.db then
        return
    end

    local angle = math.rad(ns.db.minimap.angle or DEFAULT_ANGLE)
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * RADIUS, math.sin(angle) * RADIUS)
end

local function updateFromCursor()
    local centerX, centerY = Minimap:GetCenter()
    if not centerX then
        return
    end

    local scale = Minimap:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    cursorX, cursorY = cursorX / scale, cursorY / scale

    local angle = math.deg(math.atan2(cursorY - centerY, cursorX - centerX))
    if angle < 0 then
        angle = angle + 360
    end

    ns.db.minimap.angle = angle
    updatePosition()
end

function MinimapButton:Build()
    if button then
        return button
    end

    button = CreateFrame("Button", "ForeverFieldbookMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    button.background = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    button.background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    button.background:SetSize(20, 20)
    button.background:SetPoint("CENTER")

    button.icon = button:CreateTexture(nil, "BACKGROUND")
    button.icon:SetTexture(Constants.icons.addon)
    button.icon:SetSize(20, 20)
    button.icon:SetPoint("CENTER")
    -- Crop the bronze edge; the minimap border frames the button instead.
    button.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)

    button.border = button:CreateTexture(nil, "OVERLAY")
    button.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button.border:SetSize(54, 54)
    button.border:SetPoint("TOPLEFT")

    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local highlight = button:GetHighlightTexture()
    if highlight then
        highlight:SetBlendMode("ADD")
        highlight:SetAlpha(0.6)
    end

    button:SetScript("OnDragStart", function()
        button:SetScript("OnUpdate", updateFromCursor)
    end)

    button:SetScript("OnDragStop", function()
        button:SetScript("OnUpdate", nil)
    end)

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            if ns.UI.Options then
                ns.UI.Options:Open()
            end
            return
        end

        ns.UI.Book:Toggle()
    end)

    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        GameTooltip:AddLine(L["Forever Fieldbook"], 1, 1, 1)
        GameTooltip:AddLine(L["Left-click to open."], 0.8, 0.8, 0.8)
        GameTooltip:AddLine(L["Right-click for settings."], 0.8, 0.8, 0.8)
        GameTooltip:AddLine(L["Drag to move."], 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)

    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    updatePosition()
    return button
end

function MinimapButton:Show()
    self:Build()
    button:Show()
end

function MinimapButton:Hide()
    if button then
        button:Hide()
    end
end

ns.On("PLAYER_LOGIN", MinimapButton, function()
    MinimapButton:Build()
end)
