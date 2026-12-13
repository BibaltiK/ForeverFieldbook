local _, ns = ...

-- Shows found places as pins on the world map. The pins belong to one request
-- and disappear when the map closes. They are plain frames on the map canvas
-- and leave Blizzard's data providers alone.
local MapPins = ns.UI.MapPins
local Locations = ns.Services.Locations
local L = ns.L

local PIN_SIZE = 18
local HIGHLIGHT_SIZE = 26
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

local function onClick(pin)
    Locations.SetWaypoint(pin.spot, pin.spot.label)
end

local function createPin()
    local pin = CreateFrame("Button", nil, WorldMapFrame:GetCanvas())
    pin:SetFrameLevel(PIN_LEVEL)

    local texture = pin:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints()
    texture:SetAtlas("Waypoint-MapPin-Untracked")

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
    local size = spot == highlighted and HIGHLIGHT_SIZE or PIN_SIZE

    pin.spot = spot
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

local function refresh()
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
