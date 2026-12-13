local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Books = ns.Services.Books
local BooksSpoken = ns.Services.BooksSpoken

local BooksDetail = {}
ns.Modules.BooksDetail = BooksDetail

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

function BooksDetail.Build(parent)
    local object = { page = 1 }

    local panel = Theme.CreatePanel(parent)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT")

    local title = Theme.CreateText(panel, "GameFontNormalLarge", "")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    title:SetJustifyH("LEFT")

    local status = Theme.CreateMutedText(panel, "")
    status:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    status:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")

    local zones = Theme.CreateMutedText(panel, "")
    zones:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
    zones:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    zones:SetJustifyH("LEFT")

    local firstButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    firstButton:SetSize(58, 22)
    firstButton:SetText(L["First"])

    local previousButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    previousButton:SetSize(58, 22)
    previousButton:SetText(L["Previous"])

    local nextButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    nextButton:SetSize(58, 22)
    nextButton:SetText(L["Next"])

    local lastButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    lastButton:SetSize(58, 22)
    lastButton:SetText(L["Last"])

    firstButton:SetPoint("TOPLEFT", zones, "BOTTOMLEFT", 0, -10)
    previousButton:SetPoint("LEFT", firstButton, "RIGHT", 4, 0)
    nextButton:SetPoint("LEFT", previousButton, "RIGHT", 4, 0)
    lastButton:SetPoint("LEFT", nextButton, "RIGHT", 4, 0)

    local pageLabel = Theme.CreateMutedText(panel, "")
    pageLabel:SetPoint("LEFT", lastButton, "RIGHT", 10, 0)

    local body = CreateFrame("ScrollFrame", nil, panel, "InputScrollFrameTemplate")
    body:SetPoint("TOPLEFT", firstButton, "BOTTOMLEFT", 0, -10)
    body:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 56)
    body.CharCount:Hide()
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
        firstButton:Hide()
        previousButton:Hide()
        nextButton:Hide()
        lastButton:Hide()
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
        title:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])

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
        firstButton:Show()
        previousButton:Show()
        nextButton:Show()
        lastButton:Show()
        firstButton:SetEnabled(object.page > 1)
        previousButton:SetEnabled(object.page > 1)
        nextButton:SetEnabled(object.page < count)
        lastButton:SetEnabled(object.page < count)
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

    firstButton:SetScript("OnClick", function()
        object.page = 1
        render()
    end)

    previousButton:SetScript("OnClick", function()
        changePage(-1)
    end)

    nextButton:SetScript("OnClick", function()
        changePage(1)
    end)

    lastButton:SetScript("OnClick", function()
        if object.entry then
            object.page = math.max(1, Books.PageCount(object.entry))
            render()
        end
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
