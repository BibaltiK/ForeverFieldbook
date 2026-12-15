local _, ns = ...

-- Shows found places as pins on the world map. The pins belong to one request
-- and disappear when the map closes. Notes with a place are shown on every map
-- they belong to, unless turned off in the options. The pins are plain frames
-- on the map canvas and leave Blizzard's data providers alone.
local MapPins = ns.UI.MapPins
local Locations = ns.Services.Locations
local Constants = ns.Constants
local L = ns.L

-- Added to the size from the options for the chosen place.
local HIGHLIGHT_GROWTH = 8
local HIGHLIGHT_COLOR = { 1.0, 0.82, 0.0 }
-- Above the pins of the client, which start at about 2000.
local PIN_LEVEL = 5000

local PREVIEW_LENGTH = 80

local pins = {}
local spots = {}
local noteSpots = {}
local noteIDs = {}
local highlighted
local hooked = false
local reopenBook = false

local function onEnter(pin)
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(pin.spot.label or L["Location"])
    if pin.spot.preview then
        GameTooltip:AddLine(pin.spot.preview, 0.9, 0.9, 0.9, true)
    end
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
    local texture = ns.UI.Theme.CreateCircle(pin, layer)
    texture:SetPoint("TOPLEFT", inset, -inset)
    texture:SetPoint("BOTTOMRIGHT", -inset, inset)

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

-- The first line of a note without colors and link brackets, shortened.
local function preview(body)
    local text = (body or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
    local line = ns.Util.Trim(text:match("^[^\n]*"))
    if #line > PREVIEW_LENGTH then
        line = line:sub(1, PREVIEW_LENGTH):gsub("[\192-\255][\128-\191]*$", "") .. "..."
    end

    return line ~= "" and line or nil
end

local function collectNotes(mapID)
    wipe(noteSpots)
    if not ns.db or not ns.db.options.showNotePins or not mapID then
        return
    end

    local Notes = ns.Services.Notes
    for _, noteID in ipairs(Notes.OnMap(mapID, noteIDs)) do
        local note = Notes.Get(noteID)
        local spot = Notes.Spot(note)
        local title = ns.Util.Trim(note.title)
        spot.label = title ~= "" and title or L["Untitled"]
        spot.preview = preview(note.body)
        spot.kind = "note"
        noteSpots[#noteSpots + 1] = spot
    end
end

local function showSpots(list, mapID, used)
    for index = 1, #list do
        if list[index].mapID == mapID then
            used = used + 1
            pins[used] = pins[used] or createPin()
            place(pins[used], list[index])
        end
    end

    return used
end

function refresh()
    local mapID = WorldMapFrame:GetMapID()
    collectNotes(mapID)
    local used = showSpots(noteSpots, mapID, 0)
    used = showSpots(spots, mapID, used)

    for index = used + 1, #pins do
        pins[index]:Hide()
    end
end

-- Applies a changed pin size or option to an open map.
function MapPins.Refresh()
    if hooked and WorldMapFrame:IsShown() then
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

-- Note pins need the hooks from the start. The map belongs to an addon of the
-- client that may load after this one.
ns.On("PLAYER_LOGIN", MapPins, function()
    if WorldMapFrame then
        hookMap()
    end
end)

ns.On("ADDON_LOADED", MapPins, function(_, name)
    if name == "Blizzard_WorldMap" and WorldMapFrame then
        hookMap()
    end
end)

ns.OnDataChanged(MapPins, function()
    ns.Debounce("map-pins", 0.2, MapPins.Refresh)
end)
