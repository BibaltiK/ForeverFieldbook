local _, ns = ...

-- Portraits of creatures. The client draws them by display id, which no API
-- names for a creature id. A model outside the screen loads the creature and
-- reports its display id. This takes a moment and works for one creature at a
-- time, so textures show a fallback icon until the portrait is known. Known
-- display ids are saved in ns.db.portraits, so later sessions load no models.
local Portraits = ns.UI.Portraits
local Compat = ns.Compat

local CHECK_INTERVAL = 0.1
local MAX_CHECKS = 15
-- Seconds until a creature that could not be loaded is tried again.
local RETRY_AFTER = 30
-- A portrait stays blank when its model was not loaded yet, so it is drawn
-- again after these delays.
local REPAINT_DELAYS = { 0.5, 1.5, 3 }
-- Loading a model stalls the client for a moment, so loading waits until a
-- scrolling list rests.
local LOAD_DELAY = 0.15
-- Drawing a portrait onto a texture takes about 30 ms, drawing it again onto the
-- same texture almost nothing. Hidden textures therefore keep their portrait,
-- and only the longest unused hidden ones are freed beyond this number, because
-- the client keeps a limited number of portraits.
local MAX_PAINTED = 100

local displays = {}
local failedAt = {}
local queue = {}
local queued = {}
local settled = {}
-- Creature id that a texture stands for and the display id drawn on it.
local wanted = {}
local painted = {}

local loader
local current
local previousDisplay = 0
local modelLoaded = false

local function savedDisplays()
    return ns.db and ns.db.portraits
end

local function knownDisplay(creatureID)
    local displayID = displays[creatureID]
    if not displayID then
        local saved = savedDisplays()
        displayID = saved and saved[creatureID]
        displays[creatureID] = displayID
    end

    return displayID
end

local function isWanted(creatureID)
    for _, wantedID in pairs(wanted) do
        if wantedID == creatureID then
            return true
        end
    end

    return false
end

local function displayOf(model)
    local displayID = model:GetDisplayInfo()
    if Compat.IsSecret(displayID) or type(displayID) ~= "number" then
        return 0
    end

    return displayID
end

-- Drawing a portrait renders the creature's model, which stalls the client for
-- a moment. Textures wait in `pending` and are drawn one per frame, and not
-- while a list scrolls, so opening or scrolling a list of creatures stays smooth.
local pending = {}
local drawing = false
local held = false
local drawStep

-- With the option "Timing", the time spent drawing is reported once all are drawn.
local drawnCount, drawnTime, slowestDraw = 0, 0, 0

local function draw(texture, displayID)
    local started = debugprofilestop()
    SetPortraitTextureFromCreatureDisplayID(texture, displayID)
    -- The portrait is a circle; this is the largest square inside it.
    texture:SetTexCoord(0.15, 0.85, 0.15, 0.85)
    local elapsed = debugprofilestop() - started
    drawnCount, drawnTime = drawnCount + 1, drawnTime + elapsed
    slowestDraw = math.max(slowestDraw, elapsed)
end

local function reportDrawing()
    if drawnCount > 0 then
        ns.Timing(("%d portraits: %.1f ms, slowest %.1f ms"):format(drawnCount, drawnTime, slowestDraw))
    end
    drawnCount, drawnTime, slowestDraw = 0, 0, 0
end

local function startDrawing()
    if not drawing and not held and next(pending) then
        drawing = true
        C_Timer.After(0, drawStep)
    end
end

drawStep = function()
    drawing = false
    if held then
        return
    end

    local texture, displayID = next(pending)
    if not texture then
        reportDrawing()
        return
    end

    pending[texture] = nil
    if painted[texture] == displayID then
        draw(texture, displayID)
    end
    if next(pending) then
        startDrawing()
    else
        reportDrawing()
    end
end

local function repaint(displayID)
    for texture, shownID in pairs(painted) do
        if shownID == displayID then
            pending[texture] = displayID
        end
    end
    startDrawing()
end

-- When each painted texture was last asked for, and how many there are.
local usedAt = {}
local uses = 0
local paintedCount = 0

local function forget(texture)
    if painted[texture] then
        paintedCount = paintedCount - 1
    end
    wanted[texture], painted[texture], pending[texture], usedAt[texture] = nil, nil, nil, nil
    texture:SetTexture(nil)
end

local function freeUnused()
    while paintedCount > MAX_PAINTED do
        local oldest, oldestUse
        for texture in pairs(painted) do
            if not texture:IsVisible() and (not oldestUse or usedAt[texture] < oldestUse) then
                oldest, oldestUse = texture, usedAt[texture]
            end
        end
        if not oldest then
            return
        end
        forget(oldest)
    end
end

local function paint(texture, displayID)
    if not painted[texture] then
        paintedCount = paintedCount + 1
    end
    painted[texture] = displayID
    pending[texture] = displayID
    uses = uses + 1
    usedAt[texture] = uses
    freeUnused()
    startDrawing()

    if not settled[displayID] then
        settled[displayID] = true
        for _, delay in ipairs(REPAINT_DELAYS) do
            C_Timer.After(delay, function()
                repaint(displayID)
            end)
        end
    end
end

local function resume()
    held = false
    startDrawing()
end

-- Called by lists while they scroll: portraits wait until the list rests.
function Portraits.Hold()
    held = true
    ns.Debounce("portraits-hold", LOAD_DELAY, resume)
end

local loadNext

local function finish(creatureID, displayID)
    current = nil
    queued[creatureID] = nil
    if displayID then
        displays[creatureID] = displayID
        local saved = savedDisplays()
        if saved then
            saved[creatureID] = displayID
        end
        for texture, wantedID in pairs(wanted) do
            if wantedID == creatureID then
                paint(texture, displayID)
            end
        end
    else
        failedAt[creatureID] = GetTime()
    end

    loadNext()
end

-- The model can keep reporting the creature before this one. A display id is
-- trusted when it changed or when the client reported a loaded model.
local function check(creatureID, checks)
    local displayID = displayOf(loader)
    if displayID > 0 and (modelLoaded or displayID ~= previousDisplay) then
        finish(creatureID, displayID)
    elseif checks >= MAX_CHECKS then
        finish(creatureID, nil)
    else
        C_Timer.After(CHECK_INTERVAL, function()
            check(creatureID, checks + 1)
        end)
    end
end

local function createLoader()
    local model = CreateFrame("PlayerModel", nil, UIParent)
    model:SetSize(64, 64)
    model:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -200, 200)
    model:SetScript("OnModelLoaded", function()
        modelLoaded = true
    end)

    return model
end

loadNext = function()
    if current then
        return
    end

    -- The latest request first, because it belongs to a row that is still shown.
    -- Rows that were scrolled away no longer want theirs.
    local creatureID = table.remove(queue)
    while creatureID and not isWanted(creatureID) do
        queued[creatureID] = nil
        creatureID = table.remove(queue)
    end
    if not creatureID then
        if loader then
            loader:Hide()
        end
        return
    end

    current = creatureID
    loader = loader or createLoader()
    loader:Show()
    loader:ClearModel()
    previousDisplay = displayOf(loader)
    modelLoaded = false
    loader:SetCreature(creatureID)
    C_Timer.After(0, function()
        check(creatureID, 1)
    end)
end

local function request(creatureID)
    local failed = failedAt[creatureID]
    if queued[creatureID] or (failed and GetTime() - failed < RETRY_AFTER) then
        return
    end

    queued[creatureID] = true
    queue[#queue + 1] = creatureID
    ns.Debounce("portraits", LOAD_DELAY, loadNext)
end

-- Shows the creature on `texture`, or `fallback` until its portrait is known.
function Portraits.Set(texture, creatureID, fallback)
    local displayID = knownDisplay(creatureID)
    if displayID and wanted[texture] == creatureID and painted[texture] == displayID then
        uses = uses + 1
        usedAt[texture] = uses
        return
    end

    wanted[texture] = creatureID
    -- The fallback shows until the portrait is drawn, so a reused row never
    -- shows the creature it showed before.
    texture:SetTexture(fallback)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if displayID then
        paint(texture, displayID)
        return
    end

    if painted[texture] then
        paintedCount = paintedCount - 1
    end
    painted[texture], pending[texture], usedAt[texture] = nil, nil, nil
    request(creatureID)
end

-- Frees the portrait of a texture that is hidden or shows something else.
function Portraits.Release(texture)
    if wanted[texture] then
        forget(texture)
    end
end
