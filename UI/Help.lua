local _, ns = ...

local L = ns.L
local Theme = ns.UI.Theme
local Help = ns.UI.Help

local PADDING = 12
local TOPIC_WIDTH = 210
local TOPIC_ROW_HEIGHT = 28
local HEADER_HEIGHT = 34
-- Room for the scroll bar, which the template places right of the scroll frame.
local SCROLLBAR_WIDTH = 24
local TEXT_INSET = 8
-- Space above a section, above an action or paragraph, and between an action
-- and its explanation; explanations are indented below their action.
local SECTION_GAP = 24
local ITEM_GAP = 12
local DESCRIPTION_GAP = 3
local DESCRIPTION_INDENT = 14
local DIVIDER_GAP = 5
local GROUP_GENERAL = "group:general"
local GROUP_TABS = "group:tabs"

local panel
local topicList
local textScroll
local textContent
local currentModuleID
local selectedID

-- Font strings and dividers of the shown topic, reused for every topic.
-- `parts` lists what the topic shows, from top to bottom.
local lines = {}
local lineCount = 0
local dividers = {}
local dividerCount = 0
local parts = {}

local topicByID = {}
local moduleTopics = {}
local collapsed = {}

local function topicTitle(topic)
    local module = topic.module and ns.moduleByID[topic.module]
    return L[module and module.title or topic.title]
end

local function topicIcon(topic)
    local module = topic.module and ns.moduleByID[topic.module]
    return module and module.icon or topic.icon
end

-- Topics of tabs that are not registered are left out.
local function indexTopics()
    for index, topic in ipairs(Help.topics) do
        local id = topic.id or topic.module
        if not topic.module or ns.moduleByID[topic.module] then
            topicByID[id] = index
            if topic.module then
                moduleTopics[topic.module] = id
            end
        end
    end
end

local function appendGroup(data, key, title, tabs)
    data[#data + 1] = { key = key, header = true, collapsed = collapsed[key], text = title }
    if collapsed[key] then
        return
    end

    for _, topic in ipairs(Help.topics) do
        local id = topic.id or topic.module
        if topicByID[id] and (topic.module ~= nil) == tabs then
            data[#data + 1] = { key = id, text = topicTitle(topic), icon = topicIcon(topic) }
        end
    end
end

local function refreshTopics()
    local data = {}
    appendGroup(data, GROUP_GENERAL, L["General"], false)
    appendGroup(data, GROUP_TABS, L["The tabs"], true)
    topicList:SetData(data)
    topicList:SetSelected(selectedID)
end

local function place(region, gap, indent)
    region.gap = gap
    region.indent = indent or 0
    parts[#parts + 1] = region
    region:Show()
    return region
end

-- Shows the next line of the topic. `gap` is the space above it.
local function addLine(fontObject, text, color, gap, indent)
    lineCount = lineCount + 1
    local line = lines[lineCount]
    if not line then
        line = Theme.CreateText(textContent, "GameFontHighlight", "", "details")
        line:SetJustifyH("LEFT")
        line:SetJustifyV("TOP")
        line:SetWordWrap(true)
        lines[lineCount] = line
    end

    line:SetFontObject(Theme.Font("details", fontObject))
    line:SetTextColor(color[1], color[2], color[3])
    line:SetText(text)
    return place(line, gap, indent)
end

-- A thin line below a heading.
local function addDivider()
    dividerCount = dividerCount + 1
    local divider = dividers[dividerCount]
    if not divider then
        local border = Theme.colors.border
        divider = textContent:CreateTexture(nil, "ARTWORK")
        divider:SetHeight(1)
        divider:SetColorTexture(border[1], border[2], border[3], 0.8)
        dividers[dividerCount] = divider
    end

    return place(divider, DIVIDER_GAP)
end

-- Places the parts below each other at the width of the text area.
local function layout()
    local width = math.max(1, textScroll:GetWidth() - TEXT_INSET)
    textContent:SetWidth(width)

    local height = 0
    for index = 1, #parts do
        local region = parts[index]
        local top = height + region.gap
        region:ClearAllPoints()
        region:SetWidth(width - region.indent)
        region:SetPoint("TOPLEFT", textContent, "TOPLEFT", region.indent, -top)
        local regionHeight = region.GetStringHeight and region:GetStringHeight() or region:GetHeight()
        height = top + regionHeight
    end

    textContent:SetHeight(math.max(1, height))
end

local function hideUnused(pool, used)
    for index = used + 1, #pool do
        pool[index]:Hide()
    end
end

local function render()
    local topic = Help.topics[topicByID[selectedID]]
    if not topic then
        return
    end

    wipe(parts)
    lineCount = 0
    dividerCount = 0
    local accent = Theme.colors.accent
    local text = Theme.colors.text
    local muted = Theme.colors.muted

    addLine("GameFontNormalHuge", topicTitle(topic), accent, 0)
    addDivider()

    for sectionIndex, section in ipairs(topic.sections) do
        if section.title then
            addLine("GameFontNormalLarge", L[section.title], accent, sectionIndex == 1 and ITEM_GAP or SECTION_GAP)
            addDivider()
        end

        for _, part in ipairs(section) do
            if type(part) == "table" then
                addLine("GameFontNormal", L[part[1]], accent, ITEM_GAP)
                addLine("GameFontHighlight", L[part[2]], text, DESCRIPTION_GAP, DESCRIPTION_INDENT)
            else
                addLine("GameFontHighlight", L[part], muted, ITEM_GAP)
            end
        end
    end

    hideUnused(lines, lineCount)
    hideUnused(dividers, dividerCount)
    layout()
    textScroll:SetVerticalScroll(0)
end

local function selectTopic(id)
    if not topicByID[id] then
        return
    end

    selectedID = id
    topicList:SetSelected(id)
    render()
end

local function onTopicClicked(entry)
    if entry.header then
        collapsed[entry.key] = not collapsed[entry.key] or nil
        refreshTopics()
        return
    end

    selectTopic(entry.key)
end

-- Shows the topic of the open tab, or the window topic for tabs without one.
local function showCurrentTopic()
    selectTopic(moduleTopics[currentModuleID] or Help.topics[1].id)
end

function Help.Refresh(moduleID)
    currentModuleID = moduleID
    if panel and panel:IsShown() then
        showCurrentTopic()
    end
end

function Help.Toggle()
    if panel:IsShown() then
        panel:Hide()
        return
    end

    panel:Show()
    refreshTopics()
    showCurrentTopic()
end

local function buildPanel(frame, area)
    panel = Theme.CreatePanel(frame)
    -- Opaque, so the tab below does not show through the help.
    local background = Theme.colors.panel
    panel:SetBackdropColor(background[1], background[2], background[3], 1)
    panel:SetPoint("TOPLEFT", area, "TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT")
    panel:SetFrameLevel(frame:GetFrameLevel() + 40)
    panel:EnableMouse(true)
    panel:Hide()

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Help"])
    title:SetPoint("TOPLEFT", PADDING, -PADDING)

    local close = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    close:SetSize(110, 22)
    close:SetPoint("TOPRIGHT", -PADDING, -8)
    close:SetText(L["Close"])
    close:SetScript("OnClick", function()
        panel:Hide()
    end)
    Theme.AddTitleBar(panel, title, PADDING)

    topicList = ns.Widgets.CreateScrollList(panel, {
        rowHeight = TOPIC_ROW_HEIGHT,
        selectable = true,
        onSelect = onTopicClicked,
    })
    topicList.scroll:SetPoint("TOPLEFT", PADDING, -HEADER_HEIGHT - 4)
    topicList.scroll:SetPoint("BOTTOMLEFT", PADDING, PADDING)
    topicList.scroll:SetWidth(TOPIC_WIDTH)

    textScroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    textScroll:SetPoint("TOPLEFT", topicList.scroll, "TOPRIGHT", PADDING + 8, 0)
    textScroll:SetPoint("BOTTOMRIGHT", -PADDING - SCROLLBAR_WIDTH + 4, PADDING)
    textContent = CreateFrame("Frame", nil, textScroll)
    textContent:SetSize(1, 1)
    textScroll:SetScrollChild(textContent)
    textScroll:SetScript("OnSizeChanged", layout)
    Theme.OnFontsChanged(function()
        if panel:IsShown() then
            render()
        end
    end)

    frame:HookScript("OnHide", function()
        panel:Hide()
    end)
end

-- The ? button sits in the title bar, left of the close button.
local function buildButton(frame)
    local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetSize(22, 20)
    local closeButton = frame.CloseButton
    if closeButton then
        button:SetPoint("RIGHT", closeButton, "LEFT", -2, 0)
        button:SetFrameLevel(closeButton:GetFrameLevel())
    else
        button:SetPoint("TOPRIGHT", -28, -2)
    end
    button:SetText("?")
    button:SetScript("OnClick", Help.Toggle)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["Help"])
        GameTooltip:AddLine(L["Explains every part of the Fieldbook, starting with the open tab."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- `area` is the part of the window the help covers while it is open.
function Help.Build(frame, area)
    indexTopics()
    buildPanel(frame, area)
    buildButton(frame)
end
