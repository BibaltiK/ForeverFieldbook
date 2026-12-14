local _, ns = ...

-- Portraits of creatures. The client draws them by display id, which no API
-- names for a creature id. A model outside the screen loads the creature and
-- reports its display id. This takes a moment and works for one creature at a
-- time, so textures show a fallback icon until the portrait is known.
local Portraits = ns.UI.Portraits
local Compat = ns.Compat

local CHECK_INTERVAL = 0.1
local MAX_CHECKS = 15
-- Seconds until a creature that could not be loaded is tried again.
local RETRY_AFTER = 30
-- A portrait stays blank when its model was not loaded yet, so it is drawn
-- again after these delays.
local REPAINT_DELAYS = { 0.5, 1.5, 3 }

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

local function displayOf(model)
    local displayID = model:GetDisplayInfo()
    if Compat.IsSecret(displayID) or type(displayID) ~= "number" then
        return 0
    end

    return displayID
end

local function repaint(displayID)
    for texture, shownID in pairs(painted) do
        if shownID == displayID then
            SetPortraitTextureFromCreatureDisplayID(texture, displayID)
        end
    end
end

local function paint(texture, displayID)
    painted[texture] = displayID
    SetPortraitTextureFromCreatureDisplayID(texture, displayID)
    -- The portrait is a circle; this is the largest square inside it.
    texture:SetTexCoord(0.15, 0.85, 0.15, 0.85)

    if not settled[displayID] then
        settled[displayID] = true
        for _, delay in ipairs(REPAINT_DELAYS) do
            C_Timer.After(delay, function()
                repaint(displayID)
            end)
        end
    end
end

local loadNext

local function finish(creatureID, displayID)
    current = nil
    queued[creatureID] = nil
    if displayID then
        displays[creatureID] = displayID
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
    local creatureID = table.remove(queue)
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
    loadNext()
end

-- Shows the creature on `texture`, or `fallback` until its portrait is known.
function Portraits.Set(texture, creatureID, fallback)
    local displayID = displays[creatureID]
    if displayID and wanted[texture] == creatureID and painted[texture] == displayID then
        return
    end

    wanted[texture] = creatureID
    if displayID then
        paint(texture, displayID)
        return
    end

    painted[texture] = nil
    texture:SetTexture(fallback)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    request(creatureID)
end

-- Frees the portrait of a texture that is hidden or shows something else.
function Portraits.Release(texture)
    if wanted[texture] then
        wanted[texture] = nil
        painted[texture] = nil
        texture:SetTexture(nil)
    end
end
