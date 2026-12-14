local _, ns = ...

-- Pieces of the world map as icons of places. The map of a zone consists of
-- base tiles and of overlays that show its explored areas in color. An icon is
-- cut from a single tile, because a texture cannot span several files.
local MapCrops = ns.UI.MapCrops

-- Edge length of a piece in pixels of the map, which is about 1000 wide.
local CROP_SIZE = 80
local MIN_FILE_SIZE = 16

-- Layer, base tiles and overlays by map id; false for maps without art.
local maps = {}

local function mapArt(mapID)
    local art = maps[mapID]
    if art == nil then
        local layers = C_Map.GetMapArtLayers(mapID)
        local tiles = C_Map.GetMapArtLayerTextures(mapID, 1)
        art = layers
                and layers[1]
                and tiles
                and {
                    layer = layers[1],
                    tiles = tiles,
                    overlays = C_MapExplorationInfo.GetExploredMapTextures(mapID) or {},
                }
            or false
        maps[mapID] = art
    end

    return art
end

-- The overlay around a point. Overlays fade out at their edges, so the one
-- whose edges are farthest away is used.
local function findOverlay(overlays, x, y)
    local best
    local bestDistance = 0
    for index = 1, #overlays do
        local overlay = overlays[index]
        if not overlay.isShownByMouseOver then
            local left, top = x - overlay.offsetX, y - overlay.offsetY
            local distance = math.min(left, top, overlay.textureWidth - left, overlay.textureHeight - top)
            if distance > bestDistance then
                best, bestDistance = overlay, distance
            end
        end
    end

    return best
end

-- The index of the tile at `position` along one axis and the range to cut from
-- it. `fileSize` is nil when the file of the last tile is only as large as the
-- next power of two.
local function cutAxis(position, total, tileSize, fileSize)
    local index = ns.Util.Clamp(math.floor(position / tileSize), 0, math.ceil(total / tileSize) - 1)
    local used = math.min(tileSize, total - index * tileSize)
    if not fileSize then
        fileSize = used == tileSize and tileSize or MIN_FILE_SIZE
        while fileSize < used do
            fileSize = fileSize * 2
        end
    end

    local size = math.min(CROP_SIZE, used)
    local start = ns.Util.Clamp(position - index * tileSize - size / 2, 0, used - size)
    return index, start / fileSize, (start + size) / fileSize
end

-- Shows the surroundings of a { mapID, x, y } spot on `texture`. Returns false
-- and leaves the texture alone when the client has no map for it.
function MapCrops.Set(texture, spot)
    local art = mapArt(spot.mapID)
    if not art then
        return false
    end

    local layer = art.layer
    local x, y = spot.x / 1000 * layer.layerWidth, spot.y / 1000 * layer.layerHeight
    local files, width, height = art.tiles, layer.layerWidth, layer.layerHeight
    local fileWidth, fileHeight = layer.tileWidth, layer.tileHeight

    local overlay = findOverlay(art.overlays, x, y)
    if overlay then
        files, width, height = overlay.fileDataIDs, overlay.textureWidth, overlay.textureHeight
        x, y = x - overlay.offsetX, y - overlay.offsetY
        fileWidth, fileHeight = nil, nil
    end

    local column, left, right = cutAxis(x, width, layer.tileWidth, fileWidth)
    local row, top, bottom = cutAxis(y, height, layer.tileHeight, fileHeight)
    local file = files[row * math.ceil(width / layer.tileWidth) + column + 1]
    if not file then
        return false
    end

    texture:SetTexture(file, nil, nil, "TRILINEAR")
    texture:SetTexCoord(left, right, top, bottom)
    return true
end

-- Newly explored areas add overlays.
ns.On("MAP_EXPLORATION_UPDATED", MapCrops, function()
    wipe(maps)
end)
