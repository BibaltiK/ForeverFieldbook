local _, ns = ...

local Book = ns.UI.Book
local L = ns.L
local Theme = ns.UI.Theme
local Constants = ns.Constants

local frame
local content
local tabs
local status
local hosts = {}
local views = {}
local currentID
local backButton

-- When each tab was last left, for the number of new entries beside its name.
-- Tabs that were not opened yet count from the start of the session.
local sessionStart = time()
local lastOpened = {}

local MIN_WIDTH, MIN_HEIGHT = 980, 630
local MAX_HISTORY = 50

-- Opened entries to go back to, as { moduleID, target }.
local history = {}

local function markSeen()
    if currentID then
        -- Timestamps have whole seconds; what was shown must not count again.
        lastOpened[currentID] = time() + 1
    end
end

-- New entries per tab as { since, added }. Counting reads every record, and the
-- tabs ask on every change of tab, so counts are kept until the records change.
local newCounts = {}

local function countNew(moduleID)
    local since = lastOpened[moduleID] or sessionStart
    local cached = newCounts[moduleID]
    if cached and cached.since == since then
        return cached.added
    end

    local _, added = ns.Services.Overview.CountTab(moduleID, since)
    newCounts[moduleID] = { since = since, added = added }
    return added
end

ns.OnDataChanged(Book, function()
    wipe(newCounts)
end)

local function saveWindow()
    if not ns.db or not frame then
        return
    end

    local point, _, relativePoint, x, y = frame:GetPoint(1)
    local window = ns.db.window
    window.point = point
    window.relativePoint = relativePoint
    window.x = x
    window.y = y
    window.width = frame:GetWidth()
    window.height = frame:GetHeight()
end

local function buildFrame()
    if frame then
        return
    end

    frame = CreateFrame("Frame", "ForeverFieldbookFrame", UIParent, "PortraitFrameTemplate")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, 1400, 900)
    frame:SetPortraitToAsset(Constants.icons.portrait)
    frame:SetTitle(L["Forever Fieldbook"])
    ButtonFrameTemplate_HideButtonBar(frame)

    -- The rock of the template lets windows below shine through, such as the
    -- errands; a solid layer under it, where the template places the rock,
    -- keeps the book opaque.
    local backing = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    backing:SetPoint("TOPLEFT", 2, -21)
    backing:SetPoint("BOTTOMRIGHT", -2, 2)
    backing:SetColorTexture(0, 0, 0, 1)

    local window = (ns.db and ns.db.window) or {}
    frame:SetSize(math.max(MIN_WIDTH, window.width or 980), math.max(MIN_HEIGHT, window.height or 640))
    frame:SetPoint(window.point or "CENTER", UIParent, window.relativePoint or "CENTER", window.x or 0, window.y or 0)

    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        saveWindow()
    end)
    frame:SetScript("OnSizeChanged", function()
        if frame:IsShown() then
            ns.Debounce("book-size", 0.4, saveWindow)
        end
    end)

    frame:HookScript("OnHide", function()
        markSeen()
        -- Escape and the close button hide the window directly. Unsaved input
        -- is asked about afterwards; cancel shows the window again.
        local view = currentID and views[currentID]
        if view and view.ConfirmLeave then
            view:ConfirmLeave(nil, function()
                Book:Resume()
            end)
        end
    end)

    local header = Theme.CreateMutedText(frame, "")
    header:SetPoint("TOP", frame, "TOP", 0, -30)
    local function refreshHeader()
        local mode = ns.dataMode == "character" and L["Character mode"] or L["Account mode"]
        header:SetText(ns.version .. "  ·  " .. mode)
    end
    refreshHeader()
    ns.OnDataChanged(Book, refreshHeader)

    backButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    backButton:SetSize(90, 22)
    backButton:SetPoint("TOPRIGHT", -14, -28)
    backButton:SetText(L["Back"])
    backButton:SetScript("OnClick", function()
        Book:Back()
    end)

    tabs = ns.Widgets.CreateTabs(frame, ns.SortedModules(), function(moduleID)
        Book:Select(moduleID)
    end)
    tabs:SetPoint("TOPLEFT", 14, -58)
    tabs:SetPoint("BOTTOMLEFT", 14, 50)
    tabs:SetWidth(180)

    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", tabs, "TOPRIGHT", 12, 0)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 50)
    ns.UI.Help.Build(frame, content)

    status = ns.Toolbar.Build(frame)
    status:SetPoint("BOTTOMLEFT", 14, 14)
    status:SetPoint("BOTTOMRIGHT", -14, 14)
    status:SetHeight(24)

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function()
        frame:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        saveWindow()
    end)

    tinsert(UISpecialFrames, "ForeverFieldbookFrame")
end

local function moduleView(module)
    local host = hosts[module.id]
    if not host then
        host = CreateFrame("Frame", nil, content)
        host:SetAllPoints(content)
        hosts[module.id] = host
    end

    local view = views[module.id]
    if not view then
        view = module.build(host, module) or {}
        views[module.id] = view
    end

    return host, view
end

function Book:IsOpen()
    return frame ~= nil and frame:IsShown()
end

-- Runs `proceed` once the open tab may be left for `moduleID`. A view with
-- unsaved input asks first and may keep the user where they are.
local function leaveFor(moduleID, proceed)
    local view = currentID and views[currentID]
    if moduleID == currentID or not (frame and frame:IsShown() and view and view.ConfirmLeave) then
        proceed()
        return
    end

    view:ConfirmLeave(proceed)
end

-- The record the open tab shows. Views keep it under the name of their keys.
local function currentSelection()
    local view = views[currentID]
    if not view then
        return nil
    end

    return view.selectedID or view.selectedKey or (view.list and view.list.selectedID)
end

local function remember(moduleID, target)
    local selection = currentSelection()
    if not currentID or (moduleID == currentID and (target == nil or target == selection)) then
        return
    end

    history[#history + 1] = { moduleID = currentID, target = selection }
    if #history > MAX_HISTORY then
        table.remove(history, 1)
    end
end

-- `newest` lists the latest entries first until the tab is opened normally;
-- false returns to the saved view and nil keeps the current one.
-- A view with `Opened` drops there what holds only until the tab is opened again.
-- With the option "Timing", opening a tab reports how long its parts took.
local function reportTiming(moduleID, started, built, refreshed)
    if not (ns.db and ns.db.options.timing) then
        return
    end

    local finished = debugprofilestop()
    ns.Timing(
        ("%s: %.1f ms (view %.1f, data %.1f, rest %.1f)"):format(
            moduleID,
            finished - started,
            built - started,
            refreshed - built,
            finished - refreshed
        )
    )
end

local function show(moduleID, target, newest)
    local started = debugprofilestop()
    local modules = ns.SortedModules()
    if #modules == 0 then
        return
    end

    local module = ns.moduleByID[moduleID] or ns.moduleByID[modules[1].id]
    if not module then
        return
    end

    currentID = module.id

    local host, view = moduleView(module)
    local built = debugprofilestop()
    for hostID, otherHost in pairs(hosts) do
        otherHost:SetShown(hostID == module.id)
    end

    host:Show()
    ns.UI.Help.Refresh(module.id)
    if tabs then
        tabs:SetActive(module.id)
        tabs:RefreshNew(countNew)
    end
    if newest ~= nil and view.ShowNewest then
        view:ShowNewest(newest)
    end
    if view.Opened then
        view:Opened()
    end
    if module.refresh then
        module.refresh(view)
    end
    local refreshed = debugprofilestop()
    if newest and view.scroll then
        view.scroll:ScrollToTop()
    end
    if target and view.Reveal then
        view:Reveal(target)
    end
    if status then
        status:Refresh(module.hideCounters)
    end
    if backButton then
        backButton:SetEnabled(#history > 0)
    end
    reportTiming(module.id, started, built, refreshed)
end

-- `target` is an optional record id the module's view reveals after opening.
-- Without one, `newest` lists the latest entries first.
local function selectNow(moduleID, target, newest)
    remember(moduleID, target)
    markSeen()
    if target == nil then
        newest = newest == true
    end
    show(moduleID, target, newest)

    local view = views[currentID]
    if view and view.Focus then
        view:Focus()
    end
end

-- Shows the window if it is closed, with a fresh history.
local function openFrame()
    if frame and frame:IsShown() then
        return
    end

    buildFrame()
    frame:Show()
    wipe(history)
end

-- Opens a tab and entry, also from outside the window, such as the errands.
function Book:Select(moduleID, target, newest)
    leaveFor(moduleID, function()
        openFrame()
        selectNow(moduleID, target, newest)
    end)
end

-- Opens a new note in the notes tab; it is stored only when it is saved.
-- `fields` may hold its title, link and place.
function Book:NewNote(fields)
    leaveFor("notes", function()
        openFrame()
        selectNow("notes")
        views.notes:NewNote(fields)
    end)
end

-- Returns to the tab and entry that were open before the last change.
function Book:Back()
    local previous = history[#history]
    if not previous then
        return
    end

    leaveFor(previous.moduleID, function()
        if history[#history] == previous then
            table.remove(history)
        end
        markSeen()
        show(previous.moduleID, previous.target)
    end)
end

function Book:Refresh()
    if not frame or not frame:IsShown() then
        return
    end

    local module = currentID and ns.moduleByID[currentID]
    local view = module and views[module.id]
    if module and view and module.refresh then
        module.refresh(view)
    end

    if status then
        status:Refresh(module and module.hideCounters)
    end
    tabs:RefreshNew(countNew)
end

function Book:Open(moduleID)
    moduleID = moduleID or "dashboard"
    leaveFor(moduleID, function()
        buildFrame()
        frame:Show()
        wipe(history)
        show(moduleID, nil, false)
    end)
end

-- Shows the book again as it was left.
function Book:Resume()
    if frame and not frame:IsShown() then
        frame:Show()
        self:Refresh()
    end
end

-- Unsaved input of the open tab is asked about when the window hides.
function Book:Close()
    if frame then
        frame:Hide()
    end
end

function Book:Toggle()
    if self:IsOpen() then
        self:Close()
    else
        self:Open()
    end
end

-- Records change often while fighting and looting; the open tab rebuilds once
-- they settle.
local DATA_REFRESH_DELAY = 1

ns.OnDataChanged(Book, function()
    if Book:IsOpen() then
        ns.Debounce("book-refresh", DATA_REFRESH_DELAY, function()
            Book:Refresh()
        end)
    end
end)

-- Commands that differ from the module id. The id itself keeps working.
local COMMAND_ALIASES = { items = "compendium", resources = "gathering", professions = "crafting" }

-- Writes a note at the player's position. Without a text a new note opens
-- in the editor and is stored only when it is saved.
local function quickNote(text)
    local Locations = ns.Services.Locations
    local spot = Locations.Here()
    if text == "" then
        Book:NewNote({ spot = spot and Locations.Encode(spot) })
        return
    end

    if not ns.Services.Notes.Create({ title = text, spot = spot and Locations.Encode(spot) }) then
        return
    end

    local zone = spot and ns.Compat.MapName(spot.mapID)
    ns.Announce(L["Note saved"], ns.Util.JoinParts(text, zone), ns.ChatColors.chronicle)
end

local function handleSlash(input)
    local text = ns.Util.Trim(input)
    local word, rest = text:match("^(%S*)%s*(.-)$")
    if (word or ""):lower() == "note" then
        quickNote(rest)
        return
    end

    local command = text:lower()
    command = COMMAND_ALIASES[command] or command
    if command == "" then
        Book:Toggle()
    elseif command == "settings" then
        if ns.UI.Options then
            ns.UI.Options:Open()
        end
    elseif command == "target" then
        ns.UI.TargetInfo.ToggleShown()
    elseif command == "errands" then
        ns.UI.Errands.ToggleShown()
    elseif command == "debug" then
        ns.ToggleDebug()
    elseif command == "timing" then
        ns.ToggleTiming()
    elseif command == "pause" then
        ns.SetRecordingPaused(not ns.db.options.recording.paused)
    elseif ns.moduleByID[command] then
        Book:Open(command)
    else
        print(
            L["Usage: /ff [dashboard|search|goals|notes|collection|bestiary|books|lore|items|quests|recipes|crafting|fishing|gathering|encounters|instances|chronicle|target|errands|pause|settings] or /ff note <text>"]
        )
    end
end

SLASH_FOREVERFIELDBOOK1 = "/ff"
SLASH_FOREVERFIELDBOOK2 = "/fieldbook"
SlashCmdList.FOREVERFIELDBOOK = handleSlash

-- Addon compartment callback referenced by the TOC metadata. This is the only
-- intentional global in the addon besides the SavedVariables.
function ForeverFieldbook_OnAddonCompartmentClick()
    Book:Toggle()
end
