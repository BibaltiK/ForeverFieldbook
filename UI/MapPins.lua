local _, ns = ...

-- Shows found places as pins on the world map. The pins belong to one request
-- and disappear when the map closes. They are plain frames on the map canvas
-- and leave Blizzard's data providers alone.
local MapPins = ns.UI.MapPins
local Locations = ns.Services.Locations
local Constants = ns.Constants
local L = ns.L

-- Added to the size from the options for the chosen place.
local HIGHLIGHT_GROWTH = 8
local HIGHLIGHT_COLOR = { 1.0, 0.82, 0.0 }
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- Above the pins of the client, which start at about 2000.
local PIN_LEVEL = 5000

local pins = {}
local spots = {}
local highlighted
local hooked = false
local reopenBook = false

local function onEnter(pin)
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(pin.spot.label or L["Location"])
    GameTooltip:AddLine(Locations.Format(pin.spot), 1, 1, 1)
    GameTooltip:AddLine(L["Click: set waypoint"], 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local refresh

local function onClick(pin)
    highlighted = pin.spot
    refresh()
    Locations.SetWaypoint(pin.spot, pin.spot.label)
end

-- A round texture that leaves `inset` pixels free at the edge of the pin.
local function createCircle(pin, layer, inset)
    local texture = pin:CreateTexture(nil, layer)
    texture:SetPoint("TOPLEFT", inset, -inset)
    texture:SetPoint("BOTTOMRIGHT", -inset, inset)

    local mask = pin:CreateMaskTexture()
    mask:SetAllPoints(texture)
    mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    texture:AddMaskTexture(mask)

    return texture
end

local function createPin()
    local pin = CreateFrame("Button", nil, WorldMapFrame:GetCanvas())

    -- A dark edge keeps the ring visible on bright maps.
    createCircle(pin, "BACKGROUND", 0):SetColorTexture(0, 0, 0, 0.8)
    pin.ring = createCircle(pin, "BORDER", 1)
    pin.icon = createCircle(pin, "ARTWORK", 3)
    -- Cuts off the square frame of the item icons.
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    pin:SetScript("OnEnter", onEnter)
    pin:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    pin:SetScript("OnClick", onClick)

    return pin
end

-- The canvas is zoomed, so pins are scaled back to keep their size on screen.
local function place(pin, spot)
    local canvas = WorldMapFrame:GetCanvas()
    local scale = 1 / WorldMapFrame:GetCanvasScale()
    local isHighlighted = spot == highlighted
    local size = ns.db.options.pinSize + (isHighlighted and HIGHLIGHT_GROWTH or 0)
    local style = Constants.pins[spot.kind] or Constants.pins.item
    local color = isHighlighted and HIGHLIGHT_COLOR or style.color

    pin.spot = spot
    pin.ring:SetColorTexture(color[1], color[2], color[3])
    pin.icon:SetTexture(spot.icon or style.icon)
    pin:SetFrameLevel(isHighlighted and PIN_LEVEL + 1 or PIN_LEVEL)
    pin:SetSize(size, size)
    pin:SetScale(scale)
    pin:ClearAllPoints()
    pin:SetPoint(
        "CENTER",
        canvas,
        "TOPLEFT",
        canvas:GetWidth() * spot.x / 1000 / scale,
        -canvas:GetHeight() * spot.y / 1000 / scale
    )
    pin:Show()
end

function refresh()
    local used = 0
    local mapID = WorldMapFrame:GetMapID()
    for index = 1, #spots do
        if spots[index].mapID == mapID then
            used = used + 1
            pins[used] = pins[used] or createPin()
            place(pins[used], spots[index])
        end
    end

    for index = used + 1, #pins do
        pins[index]:Hide()
    end
end

-- Applies a changed pin size to an open map.
function MapPins.Refresh()
    if hooked then
        refresh()
    end
end

-- The book lies above the map, so it steps aside until the map closes.
local function hideBook()
    if ns.UI.Book:IsOpen() then
        reopenBook = true
        ns.UI.Book:Close()
    end
end

local function hookMap()
    if hooked then
        return
    end

    hooked = true
    hooksecurefunc(WorldMapFrame, "OnMapChanged", refresh)
    hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", refresh)
    WorldMapFrame:HookScript("OnShow", function()
        if #spots > 0 then
            hideBook()
        end
    end)
    WorldMapFrame:HookScript("OnHide", function()
        wipe(spots)
        refresh()
        if reopenBook then
            reopenBook = false
            ns.UI.Book:Resume()
        end
    end)
end

-- Without a chosen spot the player's own map is preferred, then the first one.
local function mapToOpen(list)
    local here = ns.Compat.CurrentMapID()
    for index = 1, #list do
        if list[index].mapID == here then
            return here
        end
    end

    return list[1].mapID
end

-- `list` holds { mapID, x, y, label }; `chosen` is the entry to highlight.
function MapPins.Show(list, chosen)
    if #list == 0 then
        return
    end

    if InCombatLockdown() or not WorldMapFrame then
        ns.Announce(L["Map"], L["The map cannot be opened during combat."], ns.ChatColors.muted)
        return
    end

    wipe(spots)
    for index = 1, #list do
        spots[index] = list[index]
    end
    highlighted = chosen

    hookMap()
    C_Map.OpenWorldMap(chosen and chosen.mapID or mapToOpen(list))

    -- An open map only changes its zone, or nothing when it already shows it.
    if WorldMapFrame:IsShown() then
        refresh()
        hideBook()
    end
end
