local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

-- Friz Quadrata without a shadow, easier to read than the font of the book window.
local FONT = "GameFontBlackMedium"
local PADDING = 22
local SCROLL_BAR_WIDTH = 22
local PAGE_GAP = 40
-- Share of the font height that is left free between two lines.
local LINE_SPACING = 0.35

-- Dark ink on parchment, lighter at the top like the client's own pages.
local PAPER_TOP = { 0.7, 0.6, 0.43 }
local PAPER_BOTTOM = { 0.6, 0.5, 0.35 }
local INK = { 0.1, 0.08, 0.05 }
local FADED_INK = { 0.28, 0.19, 0.1 }

local function createPage(parent)
    local text = Theme.CreateText(parent, FONT, "", "texts")
    text:SetTextColor(INK[1], INK[2], INK[3])
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")

    local number = Theme.CreateText(parent, "GameFontNormalSmall", "", "texts")
    number:SetTextColor(FADED_INK[1], FADED_INK[2], FADED_INK[3])
    number:SetShadowColor(0, 0, 0, 0)

    local lines = {}
    for index = 1, 2 do
        local line = parent:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(FADED_INK[1], FADED_INK[2], FADED_INK[3], 0.45)
        line:SetHeight(1)
        lines[index] = line
    end
    lines[1]:SetPoint("RIGHT", number, "LEFT", -10, 0)
    lines[2]:SetPoint("LEFT", number, "RIGHT", 10, 0)

    return { text = text, number = number, lines = lines, top = 0 }
end

-- A sheet of parchment that shows all pages of a writing below each other, with
-- the page number between them. The caller anchors `frame`.
function Widgets.CreatePageView(parent)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    frame:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 1)

    local paper = frame:CreateTexture(nil, "BACKGROUND")
    paper:SetPoint("TOPLEFT", 1, -1)
    paper:SetPoint("BOTTOMRIGHT", -1, 1)
    paper:SetColorTexture(1, 1, 1, 1)
    paper:SetGradient(
        "VERTICAL",
        CreateColor(PAPER_BOTTOM[1], PAPER_BOTTOM[2], PAPER_BOTTOM[3], 1),
        CreateColor(PAPER_TOP[1], PAPER_TOP[2], PAPER_TOP[3], 1)
    )

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -(SCROLL_BAR_WIDTH + 4), 1)
    -- Read by the template: no bar while everything fits.
    scroll.scrollBarHideable = true
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local view = { frame = frame, scroll = scroll, pages = {}, count = 0 }

    local function layout()
        local width = math.max(1, scroll:GetWidth())
        local textWidth = math.max(1, width - 2 * PADDING)
        local spacing = LINE_SPACING * Theme.Font("texts", FONT):GetFontHeight()
        local y = PADDING
        for index = 1, view.count do
            local page = view.pages[index]
            if index > 1 then
                page.number:ClearAllPoints()
                page.number:SetPoint("CENTER", content, "TOPLEFT", width / 2, -(y + PAGE_GAP / 2))
                for _, line in ipairs(page.lines) do
                    line:SetWidth(textWidth / 4)
                end
                y = y + PAGE_GAP
            end

            page.top = y
            page.text:ClearAllPoints()
            page.text:SetPoint("TOPLEFT", PADDING, -y)
            page.text:SetWidth(textWidth)
            page.text:SetSpacing(spacing)
            y = y + page.text:GetStringHeight()
        end
        content:SetSize(width, y + PADDING)
    end
    scroll:SetScript("OnSizeChanged", layout)
    Theme.OnFontsChanged(layout)

    -- `texts` is the list of page texts in reading order. `numberFormat` labels
    -- the gaps between them, "Page %d of %d" unless given.
    function view:SetPages(texts, numberFormat)
        numberFormat = numberFormat or ns.L["Page %d of %d"]
        -- Showing a text can resize the scroll frame and run layout() at once, so
        -- the count grows only after every page it covers exists.
        for index = 1, math.max(#texts, #self.pages) do
            local page = self.pages[index] or createPage(content)
            self.pages[index] = page

            local shown = index <= #texts
            page.text:SetText(texts[index] or "")
            page.text:SetShown(shown)
            page.number:SetText(numberFormat:format(index, #texts))
            page.number:SetShown(shown and index > 1)
            for _, line in ipairs(page.lines) do
                line:SetShown(shown and index > 1)
            end
        end
        self.count = #texts
        layout()
    end

    function view:ScrollToTop()
        scroll:SetVerticalScroll(0)
    end

    -- The page at the upper edge of the view.
    function view:CurrentPage()
        local top = scroll:GetVerticalScroll() + PAGE_GAP
        for index = self.count, 2, -1 do
            if self.pages[index].top <= top then
                return index
            end
        end

        return 1
    end

    return view
end
