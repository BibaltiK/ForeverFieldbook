local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Books = ns.Services.Books
local BooksSpoken = ns.Services.BooksSpoken
local BookMarks = ns.Services.BookMarks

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

local function historyFacts(entry)
    local facts = {}
    if entry.firstRead or entry.firstReadBy then
        facts[#facts + 1] = { L["First read"], ns.Widgets.RecordText(entry.firstRead, entry.firstReadBy) }
    end
    if entry.lastRead then
        facts[#facts + 1] = { L["Last read"], ns.Widgets.RecordText(entry.lastRead, entry.lastReadBy) }
    end

    return facts
end

local function pageTexts(entry)
    local texts = {}
    for page = 1, math.max(1, Books.PageCount(entry)) do
        local text = Books.PageText(entry, page)
        texts[page] = text ~= "" and BookMarks.Decorate(entry, page, text) or L["Page not recorded."]
    end

    return texts
end

-- The first page from `page` on that can be read aloud, or else the first of all.
local function readablePage(entry, page)
    for index = page, Books.PageCount(entry) do
        if BooksSpoken.Available(entry, index) then
            return index
        end
    end

    return page > 1 and readablePage(entry, 1) or nil
end

function BooksDetail.Build(parent)
    local object = {}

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

    local history = ns.Widgets.CreateFactList(panel, 100)
    history.frame:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -8)
    history.frame:SetPoint("RIGHT", panel, "RIGHT", -16, 0)

    local zones = Theme.CreateMutedText(panel, "", "details")
    zones:SetPoint("TOPLEFT", history.frame, "BOTTOMLEFT", 0, -6)
    zones:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    zones:SetJustifyH("LEFT")

    local pages = ns.Widgets.CreatePageView(panel)
    pages.frame:SetPoint("TOPLEFT", zones, "BOTTOMLEFT", 0, -10)
    pages.frame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 48)

    local forgetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    forgetButton:SetSize(120, 22)
    forgetButton:SetPoint("BOTTOMLEFT", 16, 16)
    forgetButton:SetText(L["Forget"])

    local copyButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    copyButton:SetSize(150, 22)
    copyButton:SetPoint("LEFT", forgetButton, "RIGHT", 8, 0)
    copyButton:SetText(L["Copy and mark"])

    local readButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    readButton:SetSize(130, 22)
    readButton:SetPoint("BOTTOMRIGHT", -16, 16)
    readButton:SetText(L["Read aloud"])
    readButton:Hide()

    local function showEmpty()
        object.key = nil
        object.entry = nil

        title:SetText(L["No selection"])
        title:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        status:SetText("")
        history:SetFacts({})
        zones:SetText("")
        pages:SetPages({})
        pages.frame:Hide()
        forgetButton:Hide()
        copyButton:Hide()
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

        local statusLines = {
            (L["Pages: %d"]):format(math.max(1, Books.PageCount(entry))),
            (L["Read %d times"]):format(entry.reads or 0),
        }
        if entry.partial then
            statusLines[#statusLines + 1] = L["Partially recorded"]
        end
        local marks = BookMarks.Count(entry)
        if marks > 0 then
            statusLines[#statusLines + 1] = (L["Marked passages: %d"]):format(marks)
        end
        status:SetText(table.concat(statusLines, "   "))
        history:SetFacts(historyFacts(entry))

        local names = zoneNames(entry)
        if #names > 0 then
            zones:SetText((L["Zones: %d"]):format(#names) .. ": " .. table.concat(names, ", "))
        else
            zones:SetText("")
        end

        pages:SetPages(pageTexts(entry))
        pages.frame:Show()
        forgetButton:Show()
        copyButton:Show()

        local available = readablePage(entry, 1) ~= nil
        readButton:SetShown(available)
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
        if entry then
            render()
            pages:ScrollToTop()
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

    forgetButton:SetScript("OnClick", function()
        local entry = object.entry
        local key = object.key
        if not entry or not key then
            return
        end

        ns.Widgets.Confirm((L['Forget "%s"?']):format(Books.Title(entry)), function()
            BooksSpoken.Stop(entry)
            ns.Modules.BooksTextWindow.Close(key)
            Books.Forget(key)
            object:SetEntry(nil, nil)
        end)
    end)

    copyButton:SetScript("OnClick", function()
        if object.entry then
            ns.Modules.BooksTextWindow.Open(object.key, object.entry, render)
        end
    end)

    readButton:SetScript("OnClick", function()
        local entry = object.entry
        if not entry then
            return
        end

        if BooksSpoken.IsReading(entry, object.key) then
            BooksSpoken.Stop(entry)
        else
            BooksSpoken.Read(entry, readablePage(entry, pages:CurrentPage()), object.key)
        end

        render()
    end)

    object.panel = panel
    object.pages = pages
    object.history = history
    showEmpty()

    return object
end
