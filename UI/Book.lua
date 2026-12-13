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

    frame = CreateFrame("Frame", "ForeverFieldbookFrame", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(780, 480, 1400, 900)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(
        Theme.colors.background[1],
        Theme.colors.background[2],
        Theme.colors.background[3],
        Theme.colors.background[4]
    )
    frame:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 1)

    local window = (ns.db and ns.db.window) or {}
    frame:SetSize(window.width or 980, window.height or 640)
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

    local titleIcon = frame:CreateTexture(nil, "ARTWORK")
    titleIcon:SetTexture(Constants.icons.notes)
    titleIcon:SetSize(26, 26)
    titleIcon:SetPoint("TOPLEFT", 14, -12)

    local title = Theme.CreateText(frame, "GameFontNormalLarge", L["Forever Fieldbook"])
    title:SetPoint("LEFT", titleIcon, "RIGHT", 8, 0)

    local version = Theme.CreateMutedText(frame, ns.version)
    version:SetPoint("LEFT", title, "RIGHT", 8, 0)

    local mode = Theme.CreateMutedText(frame, "")
    mode:SetPoint("LEFT", version, "RIGHT", 8, 0)
    local function refreshMode()
        mode:SetText(ns.dataMode == "character" and L["Character mode"] or L["Account mode"])
    end
    refreshMode()
    ns.OnDataChanged(Book, refreshMode)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    tabs = ns.Widgets.CreateTabs(frame, ns.SortedModules(), function(moduleID)
        Book:Select(moduleID)
    end)
    tabs:SetPoint("TOPLEFT", 14, -58)
    tabs:SetPoint("BOTTOMLEFT", 14, 50)
    tabs:SetWidth(168)

    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", tabs, "TOPRIGHT", 12, 0)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 50)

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

local function flushCurrentView()
    local view = currentID and views[currentID]
    if view and view.Flush then
        view:Flush()
    end
end

function Book:Select(moduleID)
    local modules = ns.SortedModules()
    if #modules == 0 then
        return
    end

    local module = ns.moduleByID[moduleID] or ns.moduleByID[modules[1].id]
    if not module then
        return
    end

    if currentID and currentID ~= module.id then
        flushCurrentView()
    end

    currentID = module.id
    if ns.db then
        ns.db.lastTab = module.id
    end

    local host, view = moduleView(module)
    for hostID, otherHost in pairs(hosts) do
        otherHost:SetShown(hostID == module.id)
    end

    host:Show()
    if tabs then
        tabs:SetActive(module.id)
    end
    if module.refresh then
        module.refresh(view)
    end
    if status then
        status:Refresh()
    end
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
        status:Refresh()
    end
end

function Book:Open(moduleID)
    buildFrame()
    frame:Show()

    local fallback = (ns.db and ns.db.lastTab) or "notes"
    self:Select(moduleID or currentID or fallback)
end

function Book:Close()
    flushCurrentView()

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

ns.OnDataChanged(Book, function()
    if Book:IsOpen() then
        ns.Debounce("book-refresh", 0.2, function()
            Book:Refresh()
        end)
    end
end)

local function handleSlash(input)
    local command = ns.Util.Trim(input):lower()
    if command == "" then
        Book:Toggle()
    elseif command == "settings" then
        if ns.UI.Options then
            ns.UI.Options:Open()
        end
    elseif command == "debug" then
        ns.ToggleDebug()
    elseif ns.moduleByID[command] then
        Book:Open(command)
    else
        print(L["Usage: /ff [notes|collection|bestiary|books|compendium|settings]"])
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
