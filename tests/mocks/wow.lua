-- Minimal World of Warcraft API mock for headless smoke tests. It is not a
-- faithful client replacement: stateful widgets keep just enough data for the
-- addon's own logic to run, and every unimplemented method is recorded so the
-- suite can report API usage that still needs verification.
local mock = {
    frames = {},
    named = {},
    timers = {},
    unknownMethods = {},
    mapNames = {},
    -- { mapType, parentMapID } of a map, for tests that walk up to its continent.
    mapInfo = {},
    displayIDs = {},
    popups = {},
}

local Widget = {}

local function recordUnknown(name)
    mock.unknownMethods[name] = (mock.unknownMethods[name] or 0) + 1
end

Widget.__index = function(widget, key)
    local value = rawget(Widget, key)
    if value ~= nil then
        return value
    end

    recordUnknown(key)
    return function() end
end

local function newWidget(kind, name, parent, template)
    local widget = {
        __kind = kind,
        __name = name,
        __parent = parent,
        __template = template,
        __points = {},
        __scripts = {},
        __events = {},
        __shown = true,
        __width = 400,
        __height = 400,
        __text = "",
        __children = {},
        __level = 1,
        __verticalScroll = 0,
        __displayID = 0,
        __scrollChild = false,
    }

    setmetatable(widget, Widget)

    if parent and parent.__children then
        parent.__children[#parent.__children + 1] = widget
    end

    mock.frames[#mock.frames + 1] = widget
    if name then
        mock.named[name] = widget
    end

    if template == "UICheckButtonTemplate" then
        widget.Text = newWidget("FontString", nil, widget)
    elseif template == "InputScrollFrameTemplate" then
        widget.EditBox = newWidget("EditBox", nil, widget)
        widget.EditBox.Instructions = newWidget("FontString", nil, widget.EditBox)
        widget.CharCount = newWidget("FontString", nil, widget)
        widget.ScrollBar = newWidget("Slider", nil, widget)
        widget.ScrollBar.scrollStep = 10
    elseif template == "UIPanelScrollFrameTemplate" then
        widget.ScrollBar = newWidget("Slider", nil, widget)
    elseif template == "MinimalSliderWithSteppersTemplate" then
        function widget:Init(value)
            self.value = value
        end
        function widget:RegisterCallback(_, fn, owner)
            self.onValueChanged = function(value)
                fn(owner, value)
            end
        end
        function widget:SetValue(value)
            if value ~= self.value then
                self.value = value
                self.onValueChanged(value)
            end
        end
    end

    return widget
end

function Widget:CreateTexture()
    return newWidget("Texture", nil, self)
end

function Widget:CreateMaskTexture()
    return newWidget("MaskTexture", nil, self)
end

function Widget:AddMaskTexture(mask)
    self.mask = mask
end

function Widget:RemoveMaskTexture()
    self.mask = nil
end

function Widget:IsEnabled()
    return rawget(self, "__enabled") ~= false
end

function Widget:SetMotionScriptsWhileDisabled() end

function Widget:CreateFontString()
    return newWidget("FontString", nil, self)
end

function Widget:SetPoint(point, relativeTo, relativePoint, x, y)
    local entry
    if type(relativeTo) == "number" then
        entry = { point, nil, point, relativeTo, type(relativePoint) == "number" and relativePoint or 0 }
    elseif relativeTo == nil then
        entry = { point, nil, point, 0, 0 }
    else
        entry = { point, relativeTo, relativePoint or point, x or 0, y or 0 }
    end

    self.__points[#self.__points + 1] = entry
end

function Widget:GetPoint(index)
    local entry = self.__points[index or 1]
    if not entry then
        return nil
    end

    return entry[1], entry[2], entry[3], entry[4], entry[5]
end

function Widget:GetNumPoints()
    return #self.__points
end

function Widget:ClearAllPoints()
    wipe(self.__points)
end

function Widget:SetAllPoints(target)
    self.__allPoints = target or self.__parent
end

function Widget:SetSize(width, height)
    self.__width = width
    self.__height = height
end

function Widget:SetWidth(width)
    self.__width = width
end

function Widget:SetHeight(height)
    self.__height = height
end

function Widget:GetWidth()
    return self.__width
end

function Widget:GetHeight()
    return self.__height
end

function Widget:GetCenter()
    return self.__width / 2, self.__height / 2
end

function Widget:SetScale(scale)
    self.__scale = scale
end

function Widget:GetEffectiveScale()
    return 1
end

function Widget:GetSize()
    return self.__width, self.__height
end

function Widget:Show()
    local changed = not self.__shown
    self.__shown = true
    if changed and self.__scripts.OnShow then
        self.__scripts.OnShow(self)
    end
end

function Widget:Hide()
    local changed = self.__shown
    self.__shown = false
    if changed and self.__scripts.OnHide then
        self.__scripts.OnHide(self)
    end
end

function Widget:IsShown()
    return self.__shown
end

function Widget:IsVisible()
    return self.__shown
end

function Widget:SetShown(shown)
    if shown then
        self:Show()
    else
        self:Hide()
    end
end

function Widget:SetScript(name, fn)
    self.__scripts[name] = fn
end

function Widget:HookScript(name, fn)
    local previous = self.__scripts[name]
    if previous then
        self.__scripts[name] = function(...)
            previous(...)
            fn(...)
        end
    else
        self.__scripts[name] = fn
    end
end

function Widget:GetScript(name)
    return self.__scripts[name]
end

function Widget:RegisterEvent(event)
    self.__events[event] = true
end

function Widget:RegisterUnitEvent(event)
    self.__events[event] = true
end

function Widget:GetLeft()
    return 100
end

function Widget:GetTop()
    return 500
end

function Widget:UnregisterEvent(event)
    self.__events[event] = nil
end

function Widget:RegisterForDrag() end

function Widget:RegisterForClicks() end

function Widget:SetMovable() end

function Widget:SetResizable() end

function Widget:SetResizeBounds() end

function Widget:SetClampedToScreen() end

function Widget:SetToplevel() end

function Widget:SetFrameStrata(strata)
    self.__strata = strata
end

function Widget:SetFrameLevel(level)
    self.__level = level
end

function Widget:GetFrameLevel()
    return self.__level
end

function Widget:SetParent(parent)
    self.__parent = parent
    if parent and parent.__children then
        parent.__children[#parent.__children + 1] = self
    end
end

function Widget:GetParent()
    return self.__parent
end

function Widget:GetName()
    return self.__name
end

function Widget:StartMoving() end

function Widget:StartSizing() end

function Widget:StopMovingOrSizing() end

function Widget:SetBackdrop() end

function Widget:SetBackdropColor(r, g, b, a)
    self.__backdropColor = { r, g, b, a or 1 }
end

function Widget:SetBackdropBorderColor(r, g, b, a)
    self.__borderColor = { r, g, b, a or 1 }
end

-- Like the client, buttons and other controls take the mouse from the start.
local MOUSE_KINDS = { Button = true, CheckButton = true, EditBox = true, Slider = true, DropdownButton = true }
local REGION_KINDS = { Texture = true, FontString = true }

function Widget:EnableMouse(enabled)
    self.__mouse = enabled ~= false
end

function Widget:IsMouseEnabled()
    local mouse = rawget(self, "__mouse")
    if mouse == nil then
        return MOUSE_KINDS[self.__kind] == true
    end
    return mouse
end

function Widget:EnableMouseWheel(enabled)
    self.__wheel = enabled ~= false
end

function Widget:IsMouseWheelEnabled()
    return rawget(self, "__wheel") == true
end

function Widget:GetChildren()
    local frames = {}
    for _, child in ipairs(self.__children) do
        if not REGION_KINDS[child.__kind] then
            frames[#frames + 1] = child
        end
    end
    return unpack(frames)
end

function Widget:SetNormalTexture() end

function Widget:SetPushedTexture() end

function Widget:SetHighlightTexture(texture)
    self.__highlightTexture = texture
end

function Widget:GetHighlightTexture()
    if not self.__highlightTexture then
        return nil
    end

    if type(self.__highlightTexture) == "table" then
        return self.__highlightTexture
    end

    local texture = newWidget("Texture", nil, self)
    texture:SetTexture(self.__highlightTexture)
    self.__highlightTexture = texture
    return texture
end

function Widget:SetTexture(texture)
    self.__texture = texture
end

function Widget:GetTexture()
    return rawget(self, "__texture")
end

function Widget:SetAtlas(atlas)
    self.__atlas = atlas
end

function Widget:GetAtlas()
    return self.__atlas
end

function Widget:SetNormalAtlas(atlas)
    self.__normalAtlas = atlas
end

function Widget:SetPushedAtlas() end

function Widget:SetRotation(radians)
    self.__rotation = radians
end

function Widget:GetRotation()
    return self.__rotation or 0
end

function Widget:SetHighlightAtlas() end

function Widget:SetColorTexture() end

function Widget:SetGradient() end

function Widget:SetDrawLayer() end

function Widget:SetTexCoord(left, right, top, bottom)
    self.__texCoord = { left, right, top, bottom }
end

function Widget:SetDesaturated() end
function Widget:SetVertexColor() end

function Widget:SetAlpha() end

function Widget:SetBlendMode() end

function Widget:SetFontObject(fontObject)
    self.__fontObject = fontObject
end

function Widget:GetFontObject()
    return rawget(self, "__fontObject")
end

function Widget:SetAutoFocus() end

function Widget:SetMaxLetters() end

function Widget:SetTextInsets() end
function Widget:SetNumeric() end
function Widget:HighlightText() end

function Widget:SetJustifyH() end

function Widget:SetJustifyV() end
function Widget:SetHitRectInsets() end
function Widget:SetPortraitToAsset() end
function Widget:SetTitle() end
function Widget:SetupMenu(generator)
    self.__menuGenerator = generator
end

function Widget:GenerateMenu() end

function Widget:SetIsDefaultCallback(callback)
    self.__isDefault = callback
end

function Widget:SetDefaultCallback(callback)
    self.__resetFilters = callback
end

function Widget:ValidateResetState() end

function Widget:SetWordWrap() end

function Widget:SetTextColor(r, g, b, a)
    self.textColor = { r, g, b, a }
end

function Widget:GetTextColor()
    local color = self.textColor or { 1, 1, 1, 1 }
    return color[1], color[2], color[3], color[4] or 1
end

function Widget:SetShadowColor() end

function Widget:SetSpacing() end

function Widget:GetStringHeight()
    return 100
end

-- Six pixels per byte are enough to tell short texts from long ones.
function Widget:GetUnboundedStringWidth()
    return #self.__text * 6
end

function Widget:SetText(text)
    local previous = self.__text
    self.__text = text or ""

    if previous ~= self.__text and self.__scripts.OnTextChanged then
        self.__scripts.OnTextChanged(self)
    end
end

function Widget:GetText()
    return self.__text
end

-- Replaces the selection `__selection = { offset, length }` set by a test, or
-- appends without one.
function Widget:Insert(text)
    local current = self.__text or ""
    local selection = rawget(self, "__selection")
    if selection then
        self.__selection = nil
        self:SetText(current:sub(1, selection[1]) .. text .. current:sub(selection[1] + selection[2] + 1))
        return
    end

    self:SetText(current .. text)
end

function Widget:SetCursorPosition(position)
    self.__cursor = position
end

function Widget:SetChecked(checked)
    self.__checked = checked and true or false
end

function Widget:GetChecked()
    return self.__checked
end

function Widget:SetEnabled(enabled)
    self.__enabled = enabled and true or false
end

function Widget:SetFocus()
    self.__focused = true
end

function Widget:ClearFocus()
    self.__focused = false
end

function Widget:HasFocus()
    return self.__focused == true
end

function Widget:SetScrollChild(child)
    self.__scrollChild = child
end

function Widget:GetScrollChild()
    return self.__scrollChild
end

function Widget:GetVerticalScroll()
    return self.__verticalScroll or 0
end

function Widget:SetVerticalScroll(value)
    self.__verticalScroll = value
end

function Widget:GetVerticalScrollRange()
    local child = self.__scrollChild
    if not child then
        return 0
    end

    return math.max(0, child:GetHeight() - self:GetHeight())
end

function Widget:SetCamDistanceScale() end

function Widget:SetPortraitZoom() end

function Widget:SetCreature(creatureID)
    self.__creatureID = creatureID
    -- Like the client, unknown creatures leave the previous model in place.
    self.__displayID = mock.displayIDs[creatureID] or self.__displayID
end

function Widget:ClearModel() end

function Widget:GetDisplayInfo()
    return self.__displayID
end

function Widget:SetID(id)
    self.__id = id
end

function Widget:GetID()
    return self.__id
end

setmetatable(Widget, {
    __index = function(_, key)
        local value = rawget(Widget, key)
        if value ~= nil then
            return value
        end

        recordUnknown(key)
        return function() end
    end,
})

local function findByPredicate(widget, predicate)
    if predicate(widget) then
        return widget
    end

    for index = 1, #widget.__children do
        local found = findByPredicate(widget.__children[index], predicate)
        if found then
            return found
        end
    end

    return nil
end

function mock.Find(frame, predicate)
    return findByPredicate(frame, predicate)
end

function mock.FindButtonByText(frame, text)
    return findByPredicate(frame, function(widget)
        return widget.__kind == "Button" and widget:GetText() == text
    end)
end

function mock.FindCheckBoxByText(frame, text)
    return findByPredicate(frame, function(widget)
        return widget.__kind == "CheckButton" and widget.Text and widget.Text:GetText() == text
    end)
end

-- Runs the newest menu that has a section or submenu with this title and returns
-- its radio entry or check box for `data`, so tests can select menu items without opening the dropdown.
function mock.MenuItem(title, data)
    for index = #mock.frames, 1, -1 do
        local widget = mock.frames[index]
        local generator = rawget(widget, "__menuGenerator")
        if generator then
            local items = {}
            local function newMenu(section)
                local menu = {}
                function menu:SetScrollMode() end
                function menu:CreateDivider() end
                function menu:CreateTitle(text)
                    section = text
                end
                function menu:CreateButton(text)
                    return newMenu(text)
                end
                function menu:CreateRadio(text, isSelected, setSelected, id)
                    items[#items + 1] = {
                        section = section,
                        text = text,
                        isSelected = isSelected,
                        setSelected = setSelected,
                        data = id,
                    }
                end
                menu.CreateCheckbox = menu.CreateRadio
                return menu
            end

            generator(widget, newMenu())
            for itemIndex = 1, #items do
                if items[itemIndex].section == title and items[itemIndex].data == data then
                    return items[itemIndex], widget
                end
            end
        end
    end

    return nil
end

-- Runs the generator of the newest context menu and returns its entries by
-- path, such as "Move to group>New group...", each with `run()` and, for radio
-- entries, `selected`.
function mock.ContextMenu()
    local entries = {}
    local function newMenu(prefix)
        local description = {}
        function description:CreateTitle() end
        function description:CreateDivider() end
        function description:CreateButton(text, callback)
            local path = prefix .. text
            entries[path] = { run = callback }
            return newMenu(path .. ">")
        end
        function description:CreateRadio(text, isSelected, setSelected, data)
            entries[prefix .. text] = {
                selected = isSelected(data),
                run = function()
                    setSelected(data)
                end,
            }
        end
        return description
    end

    mock.contextMenu.generator(mock.contextMenu.owner, newMenu(""))
    return entries
end

-- Answers the newest text prompt with `text`.
function mock.AnswerPrompt(text)
    local popup = mock.popups[#mock.popups]
    popup.dialog.OnAccept({
        GetEditBox = function()
            return {
                GetText = function()
                    return text
                end,
            }
        end,
    })
end

function mock.FindRowByKey(frame, key)
    return findByPredicate(frame, function(widget)
        local entry = rawget(widget, "entry")
        return entry ~= nil and entry.key == key
    end)
end

function mock.Fire(event, ...)
    for index = 1, #mock.frames do
        local frame = mock.frames[index]
        if frame.__events[event] then
            local handler = frame.__scripts.OnEvent
            if handler then
                handler(frame, event, ...)
            end
        end
    end
end

function mock.RunTimers()
    local guard = 0
    while #mock.timers > 0 do
        guard = guard + 1
        if guard > 500 then
            error("timer storm in mock.RunTimers")
        end

        local fn = table.remove(mock.timers, 1)
        fn()
    end
end

-- Each slot: { link, name, quality, sources = { guid1, quantity1, ... } }.
function mock.SetLoot(slots)
    mock.lootSlots = slots
end

-- Opens the client's item text frame for a writing and fires the two events the
-- addon listens to. Tests can mark pages as unreadable through `skip`.
function mock.OpenBook(title, pages, creator)
    mock.itemText.open = true
    mock.itemText.title = title
    mock.itemText.pages = pages
    mock.itemText.page = 1
    mock.itemText.creator = creator
    mock.itemText.skip = {}
    mock.itemText.moves = 0

    mock.Fire("ITEM_TEXT_BEGIN")
    mock.Fire("ITEM_TEXT_READY")
end

function mock.CloseBook()
    mock.itemText.open = false
    mock.Fire("ITEM_TEXT_CLOSED")
end

function mock.AcceptPopup()
    local popup = mock.popups[#mock.popups]
    if not popup then
        return false
    end

    if popup.dialog.OnAccept then
        popup.dialog.OnAccept()
    end

    return true
end

-- Runs `fn` with the player name API of Retail, where UnitName returns the realm
-- and chat events always name it.
function mock.WithRetailNames(fn)
    local constants, ambiguate = _G.Constants, _G.Ambiguate
    _G.Constants = {}
    _G.Ambiguate = function(name)
        return (name:gsub("%-Heimat$", ""))
    end

    local ok, err = pcall(fn)
    _G.Constants, _G.Ambiguate = constants, ambiguate
    if not ok then
        error(err, 0)
    end
end

function mock.Install()
    _G.CreateFrame = function(kind, name, parent, template)
        local widget = newWidget(kind, name, parent, template)
        if template == "PortraitFrameTemplate" then
            widget.CloseButton = newWidget("Button", nil, widget, "UIPanelCloseButton")
        end
        return widget
    end

    local function newFont(height)
        return {
            height = height,
            CopyFontObject = function(self, source)
                self.height = source.height
            end,
            GetFontHeight = function(self)
                return self.height
            end,
            SetFontHeight = function(self, value)
                self.height = value
            end,
        }
    end
    _G.CreateFont = function()
        return newFont(0)
    end
    for name, height in pairs({
        GameFontNormal = 12,
        GameFontNormalSmall = 10,
        GameFontNormalMed1 = 13,
        GameFontNormalLarge = 16,
        GameFontNormalHuge = 20,
        GameFontHighlight = 12,
        GameFontHighlightSmall = 10,
        GameFontHighlightLarge = 16,
        GameFontDisableSmall = 10,
        GameFontBlackMedium = 14,
    }) do
        _G[name] = newFont(height)
    end

    _G.UIParent = newWidget("Frame", "UIParent")
    _G.Minimap = newWidget("Frame", "Minimap")
    _G.Minimap:SetSize(200, 200)
    _G.GetCursorPosition = function()
        return 100, 100
    end
    _G.UISpecialFrames = {}
    _G.ButtonFrameTemplate_HideButtonBar = function() end
    _G.tinsert = table.insert

    _G.date = os.date
    _G.time = os.time
    _G.GetTime = os.clock
    _G.debugprofilestop = function()
        return os.clock() * 1000
    end
    _G.GetLocale = function()
        return "deDE"
    end

    _G.C_Timer = {
        After = function(_, fn)
            mock.timers[#mock.timers + 1] = fn
        end,
    }

    -- EventRegistry calls a callback with its owner first, as CallbackRegistryMixin does.
    mock.eventCallbacks = {}
    _G.EventRegistry = {
        RegisterCallback = function(_, event, func, owner)
            mock.eventCallbacks[event] = mock.eventCallbacks[event] or {}
            mock.eventCallbacks[event][owner] = func
        end,
        UnregisterCallback = function(_, event, owner)
            if mock.eventCallbacks[event] then
                mock.eventCallbacks[event][owner] = nil
            end
        end,
        TriggerEvent = function(_, event, ...)
            for owner, func in pairs(mock.eventCallbacks[event] or {}) do
                func(owner, ...)
            end
        end,
    }

    -- Load-on-demand addons: `mock.addOnFiles[name]` runs when the addon loads.
    mock.addOnFiles = {}
    mock.loadedAddOns = {}
    _G.C_AddOns = {
        GetAddOnMetadata = function(_, field)
            return field == "Version" and "0.1.0" or nil
        end,
        IsAddOnLoaded = function(name)
            return mock.loadedAddOns[name] == true
        end,
        LoadAddOn = function(name)
            local file = mock.addOnFiles[name]
            if not file then
                return false, "MISSING"
            end
            mock.loadedAddOns[name] = true
            file()
            return true, nil
        end,
    }

    _G.C_Secrets = {
        ShouldUnitIdentityBeSecret = function()
            return false
        end,
        ShouldAurasBeSecret = function()
            return mock.inCombat == true
        end,
    }

    _G.issecretvalue = function()
        return false
    end

    mock.itemText = {
        open = false,
        title = "",
        creator = nil,
        page = 1,
        pages = {},
        skip = {},
        moves = 0,
    }
    _G.ItemTextGetItem = function()
        return mock.itemText.open and mock.itemText.title or nil
    end
    _G.ItemTextGetCreator = function()
        return mock.itemText.open and mock.itemText.creator or nil
    end
    _G.ItemTextGetPage = function()
        return mock.itemText.page
    end
    _G.ItemTextGetText = function()
        if not mock.itemText.open then
            return nil
        end

        local page = mock.itemText.page
        if mock.itemText.skip[page] then
            return nil
        end

        return mock.itemText.pages[page]
    end
    _G.ItemTextHasNextPage = function()
        return mock.itemText.open and mock.itemText.page < #mock.itemText.pages
    end
    _G.ItemTextNextPage = function()
        if mock.itemText.page < #mock.itemText.pages then
            mock.itemText.page = mock.itemText.page + 1
            mock.itemText.moves = (mock.itemText.moves or 0) + 1
            mock.Fire("ITEM_TEXT_READY")
        end
    end
    _G.ItemTextPrevPage = function()
        if mock.itemText.page > 1 then
            mock.itemText.page = mock.itemText.page - 1
            mock.itemText.moves = (mock.itemText.moves or 0) + 1
            mock.Fire("ITEM_TEXT_READY")
        end
    end
    _G.CloseItemText = function()
        mock.CloseBook()
    end

    mock.lootSlots = {}
    _G.GetNumLootItems = function()
        return #mock.lootSlots
    end
    _G.GetLootSlotLink = function(slot)
        local loot = mock.lootSlots[slot]
        return loot and loot.link or nil
    end
    _G.GetLootSlotType = function(slot)
        return mock.lootSlots[slot].money and 2 or 1
    end
    mock.money = 1000
    _G.GetMoney = function()
        return mock.money
    end
    _G.GetLootSlotInfo = function(slot)
        local loot = mock.lootSlots[slot]
        return "Interface\\Icons\\INV_Misc_QuestionMark",
            loot.name,
            1,
            nil,
            loot.quality,
            loot.locked or false,
            loot.isQuestItem or false,
            loot.questID,
            loot.isActive
    end
    _G.GetLootSourceInfo = function(slot)
        return unpack(mock.lootSlots[slot].sources)
    end

    _G.UnitCanAttack = function()
        return true
    end
    mock.creatureLevel = 12
    _G.UnitLevel = function()
        return mock.creatureLevel
    end
    _G.UnitClassification = function()
        return "elite"
    end

    _G.UnitCreatureType = function()
        return "Wildtier", 1
    end

    _G.UnitExists = function()
        return true
    end
    _G.UnitIsPlayer = function()
        return false
    end
    _G.UnitIsNPC = function()
        return true
    end
    _G.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
    -- Other players by unit token: { guid, name, surname, class, race, guild }.
    mock.players = {}
    _G.UnitName = function(unit)
        if unit == "player" then
            return "Anna", "Muster"
        end

        local player = mock.players[unit]
        if player then
            return player.name, player.surname
        end

        return "Waldwolf"
    end
    _G.UnitGUID = function(unit)
        if unit == "player" then
            return "Player-0-1-0-0-0000000001"
        end

        if mock.players[unit] then
            return mock.players[unit].guid
        end

        return "Creature-0-1-0-0-1234-0000000001"
    end

    -- 1 unknown, 2 male, 3 female; `sex` of mock.players, otherwise male.
    _G.UnitSex = function(unit)
        local player = mock.players[unit]
        return player and player.sex or 2
    end

    _G.UNKNOWNOBJECT = "Unbekannt"
    _G.LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Magier", PRIEST = "Priester" }
    _G.SetPortraitTexture = function() end
    _G.SetPortraitTextureFromCreatureDisplayID = function(texture, displayID)
        texture:SetTexture("portrait:" .. displayID)
    end
    _G.CreateColor = function(r, g, b, a)
        return { r = r, g = g, b = b, a = a }
    end
    _G.GetClassAtlas = function(className)
        return "classicon-" .. className
    end
    _G.C_ClassColor = {
        GetClassColor = function()
            return { r = 0.2, g = 0.4, b = 0.6 }
        end,
    }
    _G.UnitClass = function(unit)
        local class = mock.players[unit] and mock.players[unit].class
        return class and LOCALIZED_CLASS_NAMES_MALE[class], class
    end
    _G.UnitRace = function(unit)
        return mock.players[unit] and mock.players[unit].race
    end
    _G.GetGuildInfo = function(unit)
        return mock.players[unit] and mock.players[unit].guild
    end
    _G.GetPlayerInfoByGUID = function(guid)
        for _, player in pairs(mock.players) do
            if player.guid == guid then
                return LOCALIZED_CLASS_NAMES_MALE[player.class],
                    player.class,
                    player.race,
                    player.race,
                    2,
                    player.name,
                    ""
            end
        end
    end
    _G.UnitTokenFromGUID = function(guid)
        for unit, player in pairs(mock.players) do
            if player.guid == guid then
                return unit
            end
        end
    end
    mock.instanceType = "none"
    _G.IsInInstance = function()
        return mock.instanceType ~= "none", mock.instanceType
    end
    -- Dungeons set instanceID, difficulty and groupSize as well.
    _G.GetInstanceInfo = function()
        return mock.instanceName or "",
            mock.instanceType,
            mock.difficultyID or 0,
            mock.difficultyName or "",
            5,
            0,
            false,
            mock.instanceID,
            mock.groupSize or 0
    end
    -- Instance locks as { name, reset, difficultyName, bosses, killed, instanceID }.
    mock.locks = {}
    _G.GetNumSavedInstances = function()
        return #mock.locks
    end
    _G.GetSavedInstanceInfo = function(index)
        local lock = mock.locks[index]
        return lock.name,
            1,
            lock.reset,
            2,
            true,
            false,
            0,
            false,
            5,
            lock.difficultyName,
            lock.bosses,
            lock.killed,
            false,
            lock.instanceID
    end
    _G.RequestRaidInfo = function() end
    _G.INSTANCE_RESET_SUCCESS = "%s wurde zurückgesetzt."
    _G.INSTANCE_RESET_FAILED = "%s kann nicht zurückgesetzt werden, da sich noch Spieler darin befinden."
    _G.ResetInstances = function() end
    -- Item links of the open rolls by roll id.
    mock.rolls = {}
    _G.GetLootRollItemLink = function(rollID)
        return mock.rolls[rollID]
    end
    _G.IsPartyLFG = function()
        return mock.finderGroup == true
    end
    _G.IsInGroup = function()
        return mock.grouped == true
    end
    _G.IsInRaid = function()
        return false
    end
    _G.StartDuel = function() end
    _G.AcceptGroup = function() end
    _G.RespondToInviteConfirmation = function() end
    _G.C_PartyInfo = {
        InviteUnit = function() end,
        ConfirmInviteUnit = function() end,
        RequestInviteFromUnit = function() end,
    }
    mock.callStack = ""
    _G.debugstack = function()
        return mock.callStack
    end
    _G.MinimalSliderWithSteppersMixin = {
        Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 },
        Event = { OnValueChanged = "OnValueChanged" },
    }
    mock.spellNames = {}
    mock.spellTexts = {}
    mock.requestedSpells = {}
    mock.auras = {}
    mock.controlAuras = {}
    mock.controlSpells = {}
    mock.auraCasters = {}
    mock.meter = {}
    mock.meterSessions = {}
    _G.UnitAffectingCombat = function()
        return mock.inCombat == true
    end
    _G.C_UnitAuras = {
        GetUnitAuras = function(unit, filter)
            return mock.auras[unit .. ":" .. filter] or {}
        end,
        GetAuraCasterGUID = function(_, instanceID)
            return mock.auraCasters[instanceID]
        end,
        IsAuraFilteredOutByInstanceID = function(_, instanceID, filter)
            return not (filter == "HARMFUL|CROWD_CONTROL" and mock.controlAuras[instanceID])
        end,
    }
    mock.recap = {}
    _G.C_DeathRecap = {
        HasRecapEvents = function()
            return #mock.recap > 0
        end,
        GetRecapEvents = function()
            return mock.recap
        end,
    }
    _G.C_LossOfControl = {
        GetActiveLossOfControlData = function()
            return mock.lossOfControl
        end,
    }
    _G.C_DamageMeter = {
        GetAvailableCombatSessions = function()
            return mock.meterSessions
        end,
        -- The client hides sessions in combat and on restricted maps.
        GetCombatSessionFromID = function(_, meterType)
            return { combatSources = mock.meterHidden and "secret" or mock.meter[meterType] or {} }
        end,
        GetCombatSessionSourceFromID = function(_, meterType, guid, creatureID)
            for _, source in ipairs(mock.meter[meterType]) do
                if source.sourceGUID == guid and source.sourceCreatureID == creatureID then
                    return { combatSpells = source.spells }
                end
            end
        end,
    }
    _G.C_Spell = {
        GetSpellDescription = function(spellID)
            return mock.spellTexts[spellID] or ""
        end,
        IsSpellCrowdControl = function(spellID)
            return mock.controlSpells[spellID] == true
        end,
        GetSpellLink = function(spellID)
            return ("|cff71d5ff|Hspell:%d:0|h[Zauber %d]|h|r"):format(spellID, spellID)
        end,
        RequestLoadSpellData = function(spellID)
            mock.requestedSpells[spellID] = (mock.requestedSpells[spellID] or 0) + 1
        end,
        GetSpellInfo = function(spellID)
            return spellID ~= 999
                    and { name = mock.spellNames[spellID] or "Zauber " .. spellID, iconID = 135987, spellID = spellID }
                or nil
        end,
    }

    _G.C_CreatureInfo = {
        GetCreatureID = function(guid)
            return tonumber(guid:match("%-(%d+)%-%d+$"))
        end,
        GetCreatureTypeInfo = function(typeID)
            local name = ({ [1] = "Wildtier", [7] = "Humanoid", [11] = "Totem" })[typeID]
            return name and { id = typeID, name = name }
        end,
    }

    -- Maps have no art until a test adds { layer, tiles, overlays } to this table.
    mock.mapArt = {}
    _G.C_MapExplorationInfo = {
        GetExploredMapTextures = function(mapID)
            return mock.mapArt[mapID] and mock.mapArt[mapID].overlays
        end,
    }
    _G.C_Map = {
        GetMapArtLayers = function(mapID)
            return mock.mapArt[mapID] and { mock.mapArt[mapID].layer }
        end,
        GetMapArtLayerTextures = function(mapID)
            return mock.mapArt[mapID] and mock.mapArt[mapID].tiles
        end,
        GetBestMapForUnit = function()
            return 1
        end,
        GetMapInfo = function(mapID)
            local extra = mock.mapInfo[mapID]
            return {
                mapID = mapID,
                name = mock.mapNames[mapID] or "Elwynn Forest",
                mapType = extra and extra.mapType,
                parentMapID = extra and extra.parentMapID,
            }
        end,
        GetPlayerMapPosition = function()
            local position = mock.playerPosition
            return position
                    and {
                        GetXY = function()
                            return position[1], position[2]
                        end,
                    }
                or nil
        end,
        CanSetUserWaypointOnMap = function(mapID)
            return mapID ~= 99
        end,
        SetUserWaypoint = function(point)
            mock.waypoint = point
        end,
        OpenWorldMap = function(mapID)
            mock.worldMapID = mapID
            WorldMapFrame:Show()
            mock.hooks.OnMapChanged()
        end,
    }
    mock.playerPosition = { 0.451, 0.672 }
    _G.UiMapPoint = {
        CreateFromCoordinates = function(mapID, x, y)
            return { uiMapID = mapID, x = x, y = y }
        end,
    }
    _G.C_SuperTrack = {
        SetSuperTrackedUserWaypoint = function(tracked)
            mock.waypointTracked = tracked
        end,
    }
    _G.IsControlKeyDown = function()
        return mock.controlDown == true
    end
    _G.GetCurrentKeyBoardFocus = function()
        return mock.keyboardFocus
    end
    _G.IsModifiedClick = function(action)
        return action == "CHATLINK" and mock.shiftDown == true
    end
    _G.InCombatLockdown = function()
        return mock.inCombat == true
    end

    _G.WorldMapFrame = newWidget("Frame", "WorldMapFrame")
    local canvas = newWidget("Frame", nil, WorldMapFrame)
    canvas:SetSize(1000, 500)
    WorldMapFrame.GetCanvas = function()
        return canvas
    end
    WorldMapFrame.GetCanvasScale = function()
        return 0.5
    end
    WorldMapFrame.GetMapID = function()
        return mock.worldMapID
    end
    mock.mapCanvas = canvas
    WorldMapFrame:Hide()

    local items = {
        [12345] = { name = "Test Item", link = "|cff0070dd|Hitem:12345|h[Test Item]|h|r", quality = 3 },
        [777] = { name = "Test Toy", link = "|cff0070dd|Hitem:777|h[Test Toy]|h|r", quality = 3 },
    }
    mock.items = items

    _G.C_Item = {
        GetItemInfo = function(itemID)
            local item = items[itemID]
            if not item then
                return nil
            end

            return item.name,
                item.link,
                item.quality,
                1,
                1,
                "Misc",
                "Junk",
                1,
                "",
                "Interface\\Icons\\INV_Misc_QuestionMark",
                item.sellPrice or 0
        end,
        RequestLoadItemDataByID = function(itemID)
            mock.requestedItems = mock.requestedItems or {}
            mock.requestedItems[itemID] = true
        end,
        GetItemCount = function()
            return 2
        end,
        GetItemInfoInstant = function(itemID)
            if type(itemID) == "string" then
                itemID = tonumber(itemID:match("item:(%d+)"))
            end
            local profession = mock.recipeProfessions[itemID]
            local subClassName, subClassID = profession or "Junk", profession and 4 or 0
            return itemID, "Miscellaneous", subClassName, "", 5000 + itemID, mock.itemClasses[itemID] or 15, subClassID
        end,
    }

    -- Items the client has cached, by name, and item tooltips as lists of texts.
    mock.cachedItems = {}
    mock.itemTooltips = {}
    -- Like the client, unknown names give 0.
    _G.C_Item.GetItemIDForItemInfo = function(name)
        return mock.cachedItems[name] or 0
    end
    _G.C_TooltipInfo = {
        GetItemByID = function(itemID)
            local texts = mock.itemTooltips[itemID]
            if not texts then
                return nil
            end
            local lines = {}
            for index, text in ipairs(texts) do
                lines[index] = { type = 0, leftText = text }
            end
            return { lines = lines }
        end,
        GetUnit = function(unit)
            local texts = mock.unitTooltips[unit]
            if not texts then
                return nil
            end
            local lines = {}
            for index, text in ipairs(texts) do
                lines[index] = { type = index == 1 and 2 or 0, leftText = text }
            end
            return { lines = lines }
        end,
    }
    -- Unit tooltips as lists of texts, by unit token.
    mock.unitTooltips = {}
    -- Services of the open trainer: { name, type, recipe, result, skill }.
    mock.trainerServices = {}
    mock.tradeskillTrainer = false
    _G.IsTradeskillTrainer = function()
        return mock.tradeskillTrainer
    end
    _G.GetNumTrainerServices = function()
        return #mock.trainerServices
    end
    -- Retail order: name, type, texture, required level.
    _G.GetTrainerServiceInfo = function(index)
        local service = mock.trainerServices[index]
        return service.name, service.type, 136243, 1
    end
    _G.GetTrainerServiceItemLink = function(index)
        local result = mock.trainerServices[index].result
        return result and ("|cffffffff|Hitem:" .. result .. "::::::::|h[Result]|h|r") or nil
    end
    _G.GetTrainerServiceSkillLine = function(index)
        return mock.trainerServices[index].skill
    end
    _G.C_TooltipInfo.GetTrainerService = function(index)
        local recipe = mock.trainerServices[index].recipe
        return recipe and { type = 1, id = recipe, lines = {} } or nil
    end
    _G.LEVEL = "Stufe"
    _G.ITEM_SPELL_TRIGGER_ONUSE = "Benutzen:"
    _G.ITEM_SPELL_KNOWN = "Bereits bekannt"
    _G.ITEM_REQ_SKILL = "Benötigt %1$s"

    _G.C_Item.GetItemClassInfo = function()
        return "Verschiedenes"
    end

    local merchantStock = {
        [1] = { name = "Test Item", numAvailable = -1, price = 1250, itemID = 12345 },
        [2] = { name = "Test Toy", numAvailable = 3, price = 300, itemID = 777 },
    }

    mock.merchantStock = merchantStock
    mock.itemClasses = {}
    mock.recipeProfessions = {}
    _G.GetMerchantNumItems = function()
        return #merchantStock
    end
    _G.C_CurrencyInfo = {
        GetCoinTextureString = function(copper)
            return copper .. "c"
        end,
    }
    _G.C_MerchantFrame = {
        GetItemInfo = function(index)
            return merchantStock[index]
        end,
    }

    mock.canRepair = false
    _G.CanMerchantRepair = function()
        return mock.canRepair
    end
    mock.sounds = {}
    _G.SOUNDKIT = { RAID_WARNING = 8959 }
    _G.PlaySound = function(soundKitID)
        mock.sounds[#mock.sounds + 1] = soundKitID
    end
    mock.taxiNodes = {}
    _G.C_TaxiMap = {
        GetAllTaxiNodes = function()
            return mock.taxiNodes
        end,
    }
    mock.bindLocation = "Goldhain"
    _G.GetBindLocation = function()
        return mock.bindLocation
    end
    _G.ERR_NEWTAXIPATH = "Neue Flugroute entdeckt!"
    _G.ERR_ZONE_EXPLORED = "Entdeckt: %s"
    _G.ERR_ZONE_EXPLORED_XP = "%s entdeckt: %d Erfahrung erhalten."
    -- Links put into the chat; an open chat window takes them, else the chat opens with them.
    mock.chatLinks = {}
    mock.chatOpen = false
    _G.ChatEdit_InsertLink = function(text)
        if not mock.chatOpen then
            return false
        end

        mock.chatLinks[#mock.chatLinks + 1] = text
        return true
    end
    _G.ChatFrame_OpenChat = function(text)
        mock.chatOpen = true
        mock.chatLinks[#mock.chatLinks + 1] = text
    end
    _G.GetQuestLink = function(questID)
        return ("|cffffff00|Hquest:%d:1|h[Quest %d]|h|r"):format(questID, questID)
    end

    mock.isFishing = false
    _G.IsFishingLoot = function()
        return mock.isFishing
    end
    mock.subZone = ""
    _G.GetSubZoneText = function()
        return mock.subZone
    end
    -- Only herbalism, cooking and, when set, fishing are learned.
    _G.GetProfessions = function()
        return 1, nil, nil, mock.fishingSkill and 4 or nil, 5
    end
    _G.GetProfessionInfo = function(index)
        if index == 4 then
            return "Angeln", 136245, mock.fishingSkill, 150, 1, 0, 356, 5
        end
        return "Beruf " .. index, 136245, 1, 75, 1, 0, 180 + index, 0
    end

    -- Item ids by slot: bags and bank tabs by bag id, guild bank by tab.
    mock.bags = {}
    mock.guildBank = {}
    mock.equipment = {}
    _G.INVSLOT_FIRST_EQUIPPED = 1
    _G.GetInventoryItemID = function(_, slot)
        return mock.equipment[slot]
    end
    _G.C_Container = {
        ContainerIDToInventoryID = function(bagID)
            return 30 + bagID
        end,
        GetContainerNumSlots = function(bagID)
            return mock.bags[bagID] and 20 or 0
        end,
        GetContainerItemID = function(bagID, slot)
            local content = mock.bags[bagID][slot]
            return type(content) == "table" and content[1] or content
        end,
        -- Slots hold an item id, or { itemID, count, questID } for stacks and quest starters.
        GetContainerItemInfo = function(bagID, slot)
            local content = mock.bags[bagID] and mock.bags[bagID][slot]
            if type(content) == "table" then
                return { itemID = content[1], stackCount = content[2] or 1 }
            end
            return content and { itemID = content, stackCount = 1 } or nil
        end,
        GetContainerItemQuestInfo = function(bagID, slot)
            local content = mock.bags[bagID] and mock.bags[bagID][slot]
            local questID = type(content) == "table" and content[3] or nil
            return { isQuestItem = questID ~= nil, questID = questID, isActive = false }
        end,
        UseContainerItem = function() end,
    }
    _G.C_Bank = {
        FetchViewableBankTypes = function()
            return { 0, 2 }
        end,
        FetchPurchasedBankTabIDs = function(bankType)
            return bankType == 0 and { 6, 7 } or { 15 }
        end,
    }
    _G.GetCurrentGuildBankTab = function()
        return 1
    end
    _G.GetGuildBankItemLink = function(tab, slot)
        local itemID = mock.guildBank[tab] and mock.guildBank[tab][slot]
        return itemID and ("|cffffffff|Hitem:%d::::|h[Item]|h|r"):format(itemID)
    end

    _G.ATTACHMENTS_MAX_RECEIVE = 16
    mock.inbox = {}
    _G.GetInboxNumItems = function()
        return #mock.inbox
    end
    _G.GetInboxHeaderInfo = function(index)
        return nil, nil, "Auktionshaus", "Auktion gewonnen", 0, mock.inbox[index].cod or 0
    end
    _G.TakeInboxItem = function() end
    _G.AutoLootMailItem = function() end
    _G.GetInboxItem = function(index, attachment)
        local item = mock.inbox[index][attachment]
        if item then
            return item.name, item.id, 1, 1, 2, true, item.isCurrency == true
        end
    end

    _G.C_TradeSkillUI = {
        GetProfessionSkillLineID = function(profession)
            return ({ [4] = 181, [6] = 186, [10] = 356, [11] = 393 })[profession]
        end,
        GetProfessionInfoByRecipeID = function()
            return { professionName = "Kräuterkunde" }
        end,
        IsTradeSkillLinked = function()
            return mock.tradeSkillLinked == true
        end,
        IsTradeSkillGuild = function()
            return false
        end,
        GetAllRecipeIDs = function()
            return { 9001, 9002, 9003 }
        end,
        GetRecipeInfo = function(recipeID)
            local names = { [9001] = "Friedenstrank", [9002] = "Fundtrank", [9003] = "Fremdtrank" }
            return { name = names[recipeID], learned = recipeID == 9001 }
        end,
        GetRecipeSchematic = function()
            return {
                name = "Friedenstrank",
                outputItemID = 12345,
                quantityMin = 1,
                reagentSlotSchematics = {
                    { quantityRequired = 2, reagentType = 1, required = true, reagents = { { itemID = 777 } } },
                    { quantityRequired = 1, reagentType = 0, required = false, reagents = { { itemID = 888 } } },
                    { quantityRequired = 1, reagentType = 2, required = false, reagents = { { itemID = 889 } } },
                },
            }
        end,
    }

    mock.quest = { questID = 0, choices = {}, rewards = {} }
    _G.GetQuestID = function()
        return mock.quest.questID
    end
    _G.GetNumQuestChoices = function()
        return #mock.quest.choices
    end
    _G.GetNumQuestRewards = function()
        return #mock.quest.rewards
    end
    _G.GetNumQuestItems = function()
        return #(mock.quest.required or {})
    end
    mock.questLog = {}
    _G.GetQuestLogQuestText = function(logIndex)
        local quest = mock.questLog[logIndex]
        return quest and quest.description, quest and quest.summary
    end
    mock.watchedQuests = {}
    mock.activeQuests = {}
    mock.completedQuests = {}
    -- Account quests: completed for every character of the account.
    mock.accountQuests = {}
    _G.GetTitleText = function()
        return mock.quest.title or ""
    end
    -- Texts of the open quest window: description, objective, progress, reward.
    _G.GetQuestText = function()
        return mock.quest.text or ""
    end
    _G.GetObjectiveText = function()
        return mock.quest.objective or ""
    end
    _G.GetProgressText = function()
        return mock.quest.progress or ""
    end
    _G.GetRewardText = function()
        return mock.quest.reward or ""
    end
    -- Quest lines by quest id: { questLineID, questLineName, isCampaign }, and
    -- the quests of each line in order.
    mock.questLineInfo = {}
    mock.questLineQuests = {}
    _G.C_QuestLine = {
        GetQuestLineInfo = function(questID)
            return mock.questLineInfo[questID]
        end,
        GetQuestLineQuests = function(lineID)
            return mock.questLineQuests[lineID] or {}
        end,
    }
    -- Titles the client has loaded, and the quests asked for with RequestLoadQuestByID.
    mock.questTitles = {}
    mock.questRequests = {}
    _G.C_QuestLog = {
        IsOnQuest = function(questID)
            return mock.activeQuests[questID] == true
        end,
        IsQuestFlaggedCompleted = function(questID)
            return mock.completedQuests[questID] == true
        end,
        IsAccountQuest = function(questID)
            return mock.accountQuests[questID] == true
        end,
        GetTitleForQuestID = function(questID)
            return mock.questTitles[questID]
        end,
        RequestLoadQuestByID = function(questID)
            mock.questRequests[#mock.questRequests + 1] = questID
        end,
        GetAllCompletedQuestIDs = function()
            local list = {}
            for questID, done in pairs(mock.completedQuests) do
                if done then
                    list[#list + 1] = questID
                end
            end
            table.sort(list)
            return list
        end,
        GetNumQuestLogEntries = function()
            return #mock.questLog, #mock.questLog
        end,
        GetInfo = function(index)
            return mock.questLog[index]
        end,
        GetLogIndexForQuestID = function(questID)
            for index, quest in ipairs(mock.questLog) do
                if quest.questID == questID then
                    return index
                end
            end
        end,
        GetQuestWatchType = function(questID)
            return mock.watchedQuests[questID]
        end,
        GetQuestObjectives = function(questID)
            for _, quest in ipairs(mock.questLog) do
                if quest.questID == questID then
                    return quest.objectives
                end
            end
        end,
    }
    _G.GetQuestItemInfo = function(kind, index)
        local list = mock.quest[kind == "choice" and "choices" or kind == "required" and "required" or "rewards"]
        local item = list[index]
        if not item then
            return nil
        end

        return item.name, "Interface\\Icons\\INV_Misc_QuestionMark", item.count, item.quality, true, item.itemID
    end
    _G.GetQuestItemLink = function()
        return nil
    end
    _G.GetQuestReward = function() end
    mock.hooks = {}
    _G.hooksecurefunc = function(owner, name, fn)
        if type(owner) == "string" then
            owner, name, fn = _G, owner, name
        end
        mock.hooks[name] = fn
    end

    _G.GetMerchantItemID = function(index)
        return merchantStock[index] and merchantStock[index].itemID or nil
    end

    _G.C_MountJournal = {
        GetMountIDs = function()
            return { 1, 42 }
        end,
        GetMountInfoByID = function(mountID)
            if mountID == 1 then
                return "Test Mount",
                    9001,
                    "Interface\\Icons\\Ability_Mount_RidingHorse",
                    false,
                    true,
                    1,
                    false,
                    false,
                    nil,
                    false,
                    true,
                    1
            end

            return "Hidden Mount", 9002, nil, false, true, 1, false, false, nil, false, false, 42
        end,
    }

    _G.C_PetJournal = {
        GetNumPets = function()
            return 1, 1
        end,
        GetPetInfoByIndex = function()
            return 1, 55, true, nil, 25, false, false, "Test Pet", "Interface\\Icons\\INV_Misc_QuestionMark"
        end,
        GetPetInfoByPetID = function()
            return 55
        end,
    }

    _G.C_ToyBox = {
        GetToyInfo = function(itemID)
            return itemID, "Test Toy", "Interface\\Icons\\INV_Misc_QuestionMark", false, false, 3
        end,
    }

    _G.Enum = {
        BagIndex = { Keyring = -1, Backpack = 0, ReagentBag = 5 },
        Profession = { Herbalism = 4, Mining = 6, Fishing = 10, Skinning = 11 },
        LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 },
        ItemClass = { Recipe = 9, Questitem = 12 },
        ItemRecipeSubclass = { Book = 0, Blacksmithing = 4 },
        CraftingReagentType = { Modifying = 0, Basic = 1, Finishing = 2, Automatic = 3 },
        TooltipDataType = { Item = 0, Unit = 2, Object = 4 },
        TooltipDataLineType = { None = 0, Blank = 1, SellPrice = 11, Separator = 23 },
        DamageMeterType = { HealingDone = 2, DamageTaken = 7, EnemyDamageTaken = 10 },
        AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 },
        FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 },
        UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 },
    }

    mock.tooltipCallbacks = {}
    _G.TooltipDataProcessor = {
        -- Like the client, every registered post-call runs, in registration order.
        AddTooltipPostCall = function(tooltipType, fn)
            local previous = mock.tooltipCallbacks[tooltipType]
            mock.tooltipCallbacks[tooltipType] = previous
                    and function(...)
                        previous(...)
                        fn(...)
                    end
                or fn
        end,
    }

    _G.GameTooltip = {
        owner = nil,
        lines = {},
        hooks = {},
        HookScript = function(self, name, fn)
            local previous = self.hooks[name]
            self.hooks[name] = previous
                    and function(...)
                        previous(...)
                        fn(...)
                    end
                or fn
        end,
        IsForbidden = function()
            return false
        end,
        AddLine = function(self, text)
            self.lines[#self.lines + 1] = text
        end,
        SetOwner = function(self, owner)
            self.owner = owner
        end,
        Show = function(self)
            self.shown = true
        end,
        Hide = function(self)
            self.shown = false
        end,
        SetText = function(self, text)
            self.lines = { text }
        end,
        AddLine = function(self, text)
            self.lines[#self.lines + 1] = text
        end,
        SetItemByID = function(self, itemID)
            self.itemID = itemID
        end,
        SetSpellByID = function(self, spellID)
            self.spellID = spellID
        end,
        SetMountBySpellID = function(self, spellID)
            self.spellID = spellID
        end,
    }

    _G.StaticPopupDialogs = {}
    mock.contextMenu = nil
    _G.MenuUtil = {
        CreateContextMenu = function(owner, generator)
            mock.contextMenu = { owner = owner, generator = generator }
        end,
    }
    _G.SlashCmdList = {}
    _G.StaticPopup_Show = function(which, text)
        local dialog = StaticPopupDialogs[which]
        mock.popups[#mock.popups + 1] = { which = which, dialog = dialog, text = text }
    end

    local settings = {
        categories = {},
        opened = nil,
    }

    settings.RegisterCanvasLayoutCategory = function(frame, name)
        local category = {
            frame = frame,
            name = name,
            GetID = function()
                return 1
            end,
        }
        settings.categories[#settings.categories + 1] = category
        return category
    end

    settings.RegisterCanvasLayoutSubcategory = function(_, frame, name)
        return settings.RegisterCanvasLayoutCategory(frame, name)
    end

    settings.RegisterAddOnCategory = function(category)
        settings.registered = category
    end

    settings.OpenToCategory = function(categoryID)
        settings.opened = categoryID
        local category = settings.categories[1]
        if category and category.frame then
            category.frame:Show()
        end
    end

    _G.Settings = settings
    mock.Settings = settings

    -- Template script globals referenced by the addon's InputScrollFrame usage.
    _G.InputScrollFrame_OnTextChanged = function() end
    _G.InputScrollFrame_OnLoad = function() end

    return mock
end

return mock
