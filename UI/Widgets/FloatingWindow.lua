local _, ns = ...

-- A small movable window on the screen, such as the abilities of the target or
-- the errands. It is dragged by itself or by any frame passed to
-- MakeDraggable, a right-click calls `onRightClick`, and the lock in its corner
-- stops it from being moved. MakeResizable adds the usual grip in the lower
-- right corner, which the lock hides as well. `settings()` returns the saved
-- table with relativePoint, x, y, locked, opacity (of the background, 0 to 100),
-- border, optionally hideInCombat and clickThroughInCombat, and for a resizable
-- window width, height and sized, which tells that the user chose the size; it is read on every use, because the database is
-- replaced by a reset. `refresh` redraws the window; it runs when the lock is
-- clicked and when combat starts or ends for a window hidden in combat.
local L = ns.L
local Theme = ns.UI.Theme
local Widgets = ns.Widgets

local LOCK_SIZE = 16
local GRIP_SIZE = 16
local HEADER_HEIGHT = 30
local HEADER_ICON_SIZE = 20
local LOCKED_TEXTURE = "Interface\\Buttons\\LockButton-Locked-Up"
local UNLOCKED_TEXTURE = "Interface\\Buttons\\LockButton-Unlocked-Up"
-- The two padlocks look much alike at this size: an open one is grey and faint.
local UNLOCKED_ALPHA = 0.45

-- Every floating window, so a change in the options reaches the open ones.
local windows = {}
-- Kept from the events, because InCombatLockdown is still false while
-- PLAYER_REGEN_DISABLED is handled.
local inCombat = false

local function hideTooltip()
    GameTooltip:Hide()
end

-- The background opacity and the border of the window from its settings.
local function applyStyle(window)
    local style = window.settings()
    local panel, border = Theme.colors.panel, Theme.colors.border
    window:SetBackdropColor(panel[1], panel[2], panel[3], style.opacity / 100)
    window:SetBackdropBorderColor(border[1], border[2], border[3], style.border and 1 or 0)
    Theme.SetPanelLight(window, style.opacity / 100, style.border == true)
end

-- Applies the style options to every floating window.
function Widgets.ApplyWindowStyles()
    for _, window in ipairs(windows) do
        applyStyle(window)
    end
end

-- Turns the mouse and the wheel off for `frame` and the frames below it, and
-- keeps those that had them on, so they can be given back.
local function releaseMouse(frame, mouse, wheel)
    if frame:IsMouseEnabled() then
        mouse[#mouse + 1] = frame
        frame:EnableMouse(false)
    end
    if frame:IsMouseWheelEnabled() then
        wheel[#wheel + 1] = frame
        frame:EnableMouseWheel(false)
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        releaseMouse(child, mouse, wheel)
    end
end

-- In combat a window with clickThroughInCombat lets every click through to the
-- world behind it; afterwards its frames take the mouse again.
local function applyClickThrough(window)
    if inCombat and window.settings().clickThroughInCombat then
        releaseMouse(window, window.mouseOff, window.wheelOff)
        return
    end

    for _, frame in ipairs(window.mouseOff) do
        frame:EnableMouse(true)
    end
    for _, frame in ipairs(window.wheelOff) do
        frame:EnableMouseWheel(true)
    end
    wipe(window.mouseOff)
    wipe(window.wheelOff)
end

local function setCombat(active)
    inCombat = active
    for _, window in ipairs(windows) do
        if window.settings().hideInCombat then
            window.refresh()
        end
        applyClickThrough(window)
    end
end

function Widgets.CreateFloatingWindow(width, settings, onRightClick, refresh)
    local window = Theme.CreatePanel(UIParent)
    window:SetWidth(width)
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window.resizable = false
    window.grip = false
    -- The height of the window while it is minimized to its title, and the
    -- height its content asks for instead of the saved one.
    window.minimizedHeight = false
    window.contentHeight = false
    local moving = false

    -- Anchored at the top, so the window grows and shrinks downwards.
    function window:ApplyPosition()
        local position = settings()
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", UIParent, position.relativePoint, position.x, position.y)
        if self.resizable then
            self:SetSize(position.width, position.height)
        end
        local height = self.minimizedHeight or self.contentHeight
        if height then
            self:SetHeight(height)
        end
    end

    local function startMoving()
        if settings().locked then
            return
        end

        moving = true
        window:StartMoving()
    end

    -- Also runs when the window hides while it is moved.
    local function stopMoving()
        if not moving then
            return
        end

        moving = false
        window:StopMovingOrSizing()
        local position = settings()
        position.relativePoint, position.x, position.y = "BOTTOMLEFT", window:GetLeft(), window:GetTop()
        window:ApplyPosition()
    end

    local function mouseUp(_, button)
        if button == "RightButton" then
            onRightClick()
        end
    end

    -- The bar at the top with a round icon and a golden title, which is
    -- returned. The caller limits its width.
    function window:CreateHeader(icon, text)
        local accent, border = Theme.colors.accent, Theme.colors.border
        local bar = self:CreateTexture(nil, "BACKGROUND", nil, 2)
        bar:SetPoint("TOPLEFT", 1, -1)
        bar:SetPoint("TOPRIGHT", -1, -1)
        bar:SetHeight(HEADER_HEIGHT - 1)
        Theme.FadeRight(bar, accent, 0.14)
        self.headerLine = self:CreateTexture(nil, "ARTWORK")
        self.headerLine:SetHeight(1)
        self.headerLine:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
        self.headerLine:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
        self.headerLine:SetColorTexture(border[1], border[2], border[3], 0.5)

        local ring = Theme.CreateCircle(self, "ARTWORK", 1)
        ring:SetSize(HEADER_ICON_SIZE + 2, HEADER_ICON_SIZE + 2)
        ring:SetPoint("CENTER", self, "TOPLEFT", 20, -HEADER_HEIGHT / 2)
        ring:SetColorTexture(border[1], border[2], border[3], 1)
        self.headerIcon = Theme.CreateCircle(self, "ARTWORK", 2)
        self.headerIcon:SetSize(HEADER_ICON_SIZE, HEADER_ICON_SIZE)
        self.headerIcon:SetPoint("CENTER", ring, "CENTER", 0, 0)
        Widgets.SetEntryIcon(self.headerIcon, { icon = icon })

        local title = Theme.CreateText(self, "GameFontNormal", text, "details")
        title:SetPoint("LEFT", self, "TOPLEFT", 37, -HEADER_HEIGHT / 2)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetTextColor(accent[1], accent[2], accent[3])
        return title
    end

    -- Rows that cover most of the window would otherwise swallow the drag.
    function window:MakeDraggable(frame)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", startMoving)
        frame:SetScript("OnDragStop", stopMoving)
        frame:SetScript("OnMouseUp", mouseUp)
    end

    local lock = CreateFrame("Button", nil, window)
    lock:SetSize(LOCK_SIZE, LOCK_SIZE)
    lock:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    lock.icon = lock:CreateTexture(nil, "ARTWORK")
    lock.icon:SetAllPoints()

    -- A locked window keeps its size too: the grip hides and the lock takes
    -- its corner.
    local function updateLock()
        local locked = settings().locked
        lock.icon:SetTexture(locked and LOCKED_TEXTURE or UNLOCKED_TEXTURE)
        lock.icon:SetDesaturated(not locked)
        lock.icon:SetAlpha(locked and 1 or UNLOCKED_ALPHA)

        lock:ClearAllPoints()
        local grip = window.grip
        if grip then
            grip:SetShown(not locked and not window.minimizedHeight)
        end
        if grip and not locked then
            lock:SetPoint("RIGHT", grip, "LEFT", -2, 0)
        else
            lock:SetPoint("BOTTOMRIGHT", -6, 6)
        end
    end

    local function showLockTooltip()
        GameTooltip:SetOwner(lock, "ANCHOR_RIGHT")
        local resizable = window.resizable
        if settings().locked then
            GameTooltip:SetText(L["Unlock position"])
            GameTooltip:AddLine(
                resizable and L["Click to move and resize the window again."] or L["Click to move the window again."],
                1,
                1,
                1
            )
        else
            GameTooltip:SetText(L["Lock position"])
            GameTooltip:AddLine(
                resizable and L["Click so the window can no longer be moved or resized."]
                    or L["Click so the window can no longer be moved."],
                1,
                1,
                1
            )
        end
        GameTooltip:Show()
    end

    lock:SetScript("OnClick", function()
        local position = settings()
        position.locked = not position.locked
        stopMoving()
        updateLock()
        showLockTooltip()
        refresh()
    end)
    -- Fits the window to `height` for its content; nil gives it the saved
    -- height again.
    function window:SetContentHeight(height)
        if (height or false) == self.contentHeight then
            return
        end

        self.contentHeight = height or false
        self:ApplyPosition()
    end

    -- Shrinks the window to `height`, its title, like a minimized quest
    -- tracker; nil gives it back its size. The lock and the grip hide meanwhile.
    function window:SetMinimized(height)
        self.minimizedHeight = height or false
        lock:SetShown(not height)
        updateLock()
        self:ApplyPosition()
    end

    lock:SetScript("OnEnter", showLockTooltip)
    lock:SetScript("OnLeave", hideTooltip)
    window.lock = lock
    window.lockSize = LOCK_SIZE
    window.headerHeight = HEADER_HEIGHT
    updateLock()

    -- The size is kept in settings() and the lock moves left of the grip.
    function window:MakeResizable(minWidth, minHeight, maxWidth, maxHeight)
        self.resizable = true
        self:SetResizable(true)
        self:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)

        local grip = CreateFrame("Button", nil, self)
        grip:SetSize(GRIP_SIZE, GRIP_SIZE)
        grip:SetPoint("BOTTOMRIGHT", -2, 2)
        grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
        grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
        grip:SetScript("OnMouseDown", function()
            if not settings().locked then
                self:StartSizing("BOTTOMRIGHT")
            end
        end)
        -- A size of the user's own is kept as `sized`; the owner decides
        -- whether the content still changes the height within it.
        grip:SetScript("OnMouseUp", function()
            self:StopMovingOrSizing()
            local position = settings()
            position.width, position.height = self:GetWidth(), self:GetHeight()
            position.sized = true
            self.contentHeight = false
            self:ApplyPosition()
            refresh()
        end)
        self.grip = grip

        updateLock()
        self:ApplyPosition()
    end

    -- Whether the window stays hidden now because combat runs.
    function window:HiddenInCombat()
        return inCombat and settings().hideInCombat == true
    end

    -- For frames created while the window lets clicks through.
    function window:ApplyClickThrough()
        applyClickThrough(self)
    end

    window.settings = settings
    window.refresh = refresh
    window.mouseOff, window.wheelOff = {}, {}
    windows[#windows + 1] = window
    applyStyle(window)

    window:SetScript("OnHide", stopMoving)
    window:MakeDraggable(window)
    window:ApplyPosition()

    return window
end

local CombatState = {}

ns.On("PLAYER_LOGIN", CombatState, function()
    inCombat = UnitAffectingCombat("player") == true
end)
ns.On("PLAYER_REGEN_DISABLED", CombatState, function()
    setCombat(true)
end)
ns.On("PLAYER_REGEN_ENABLED", CombatState, function()
    setCombat(false)
end)
