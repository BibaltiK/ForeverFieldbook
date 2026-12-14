local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Books = ns.Services.Books
local BooksSpoken = ns.Services.BooksSpoken

local BooksDetail = {}
ns.Modules.BooksDetail = BooksDetail

local PAGER_ARROW_SIZE = 32

local function zoneNames(entry)
    if not entry or not entry.maps then
        return {}
    end

    local names = {}
    for mapID in pairs(entry.maps) do
        local name = ns.Compat.MapName(mapID)
        if name then
            names[#names + 1] = name
        end
    end

    table.sort(names)
    return names
end

-- A spellbook-style page arrow: the client's own page turn textures.
local function createPageArrow(panel, direction)
    local arrow = CreateFrame("Button", nil, panel)
    arrow:SetSize(PAGER_ARROW_SIZE, PAGER_ARROW_SIZE)
    arrow:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. direction .. "Page-Up")
    arrow:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. direction .. "Page-Down")
    arrow:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    return arrow
end

function BooksDetail.Build(parent)
    local object = { page = 1 }

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local title = Theme.CreateText(panel, "GameFontNormalLarge", "", "details")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    title:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "", "details")
    status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")

    local zones = Theme.CreateMutedText(panel, "", "details")
    zones:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
    zones:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    zones:SetJustifyH("LEFT")

    local body = CreateFrame("ScrollFrame", nil, panel, "InputScrollFrameTemplate")
    body:SetPoint("TOPLEFT", zones, "BOTTOMLEFT", 0, -10)
    body:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 56)
    body.CharCount:Hide()
    body.EditBox:SetFontObject(Theme.Font("texts", "GameFontHighlightSmall"))
    body.EditBox:SetMaxLetters(0)
    body.EditBox:SetEnabled(false)
    body.EditBox:SetAutoFocus(false)
    body.EditBox.Instructions:SetText("")
    body.EditBox.Instructions:Hide()

    local function resizeBody()
        local width = math.max(1, body:GetWidth() - 18)
        body.EditBox:SetWidth(width)
        body.EditBox.Instructions:SetWidth(width)
    end

    body:SetScript("OnSizeChanged", resizeBody)
    resizeBody()

    local previousButton = createPageArrow(panel, "Prev")
    previousButton:SetPoint("BOTTOM", panel, "BOTTOM", -110, 14)

    local nextButton = createPageArrow(panel, "Next")
    nextButton:SetPoint("BOTTOM", panel, "BOTTOM", 110, 14)

    local pageLabel = Theme.CreateMutedText(panel, "", "details")
    pageLabel:SetPoint("BOTTOM", panel, "BOTTOM", 0, 22)

    local forgetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    forgetButton:SetSize(120, 22)
    forgetButton:SetPoint("BOTTOMLEFT", 16, 16)
    forgetButton:SetText(L["Forget"])

    local readButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    readButton:SetSize(130, 22)
    readButton:SetPoint("BOTTOMRIGHT", -16, 16)
    readButton:SetText(L["Read aloud"])
    readButton:Hide()

    local function showEmpty()
        object.key = nil
        object.entry = nil
        object.page = 1

        title:SetText(L["No selection"])
        title:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        zones:SetText("")
        pageLabel:SetText("")
        body.EditBox:SetText("")

        body:Hide()
        previousButton:Hide()
        nextButton:Hide()
        forgetButton:Hide()
        readButton:Hide()
    end

    local function render()
        local entry = object.entry
        if not entry then
            showEmpty()
            return
        end

        title:SetText(Books.Title(entry))
        title:SetTextColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3])

        local count = math.max(1, Books.PageCount(entry))
        object.page = ns.Util.Clamp(object.page or 1, 1, count)

        local statusLines = {
            (L["Pages: %d"]):format(count),
            (L["Read %d times"]):format(entry.reads or 0),
        }
        if entry.lastRead then
            statusLines[#statusLines + 1] = (L["Last read: %s"]):format(ns.Util.FormatTime(entry.lastRead))
        end
        if entry.partial then
            statusLines[#statusLines + 1] = L["Partially recorded"]
        end
        status:SetText(table.concat(statusLines, "   "))

        local names = zoneNames(entry)
        if #names > 0 then
            zones:SetText((L["Zones: %d"]):format(#names) .. ": " .. table.concat(names, ", "))
        else
            zones:SetText("")
        end

        local text = Books.PageText(entry, object.page)
        if text == "" then
            text = L["Page not recorded."]
        end
        body.EditBox:SetText(text)
        body:SetVerticalScroll(0)

        pageLabel:SetText((L["Page %d of %d"]):format(object.page, count))

        body:Show()
        previousButton:Show()
        nextButton:Show()
        previousButton:SetEnabled(object.page > 1)
        nextButton:SetEnabled(object.page < count)
        previousButton:SetAlpha(object.page > 1 and 1 or 0.35)
        nextButton:SetAlpha(object.page < count and 1 or 0.35)
        forgetButton:Show()

        local available = BooksSpoken.Available(entry, object.page)
        readButton:SetShown(available == true)
        if available then
            if BooksSpoken.IsReading(entry, object.key) then
                readButton:SetText(L["Stop"])
            else
                readButton:SetText(L["Read aloud"])
            end
        end
    end

    function object:SetEntry(key, entry)
        if self.key == key then
            self.entry = entry
            if entry then
                render()
            else
                showEmpty()
            end
            return
        end

        self.key = key
        self.entry = entry
        self.page = 1
        if entry then
            render()
        else
            showEmpty()
        end
    end

    function object:Refresh()
        if self.key and not Books.Get(self.key) then
            self:SetEntry(nil, nil)
            return
        end

        if self.entry then
            render()
        else
            showEmpty()
        end
    end

    local function changePage(delta)
        if not object.entry then
            return
        end

        local count = math.max(1, Books.PageCount(object.entry))
        object.page = ns.Util.Clamp(object.page + delta, 1, count)
        render()
    end

    previousButton:SetScript("OnClick", function()
        changePage(-1)
    end)

    nextButton:SetScript("OnClick", function()
        changePage(1)
    end)

    forgetButton:SetScript("OnClick", function()
        local entry = object.entry
        local key = object.key
        if not entry or not key then
            return
        end

        ns.Widgets.Confirm((L['Forget "%s"?']):format(Books.Title(entry)), function()
            BooksSpoken.Stop(entry)
            Books.Forget(key)
            object:SetEntry(nil, nil)
        end)
    end)

    readButton:SetScript("OnClick", function()
        local entry = object.entry
        if not entry then
            return
        end

        if BooksSpoken.IsReading(entry, object.key) then
            BooksSpoken.Stop(entry)
        else
            BooksSpoken.Read(entry, object.page, object.key)
        end

        render()
    end)

    object.panel = panel
    object.body = body
    showEmpty()

    return object
end
