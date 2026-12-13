local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local function createDefaultRow(parent, rowHeight)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(rowHeight)

    row.selectedTexture = row:CreateTexture(nil, "BACKGROUND")
    row.selectedTexture:SetAllPoints()
    row.selectedTexture:SetColorTexture(0.86, 0.73, 0.42, 0.12)
    row.selectedTexture:Hide()

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(rowHeight - 10, rowHeight - 10)
    row.icon:SetPoint("LEFT", 5, 0)
    row.icon:Hide()

    row.text = Theme.CreateText(row, "GameFontHighlight")
    row.text:SetPoint("LEFT", 6, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -96, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    row.value = Theme.CreateMutedText(row, "")
    row.value:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.value:SetJustifyH("RIGHT")

    function row:SetEntry(entry)
        self.entry = entry
        self.text:SetText(entry.text or "")

        if entry.color then
            self.text:SetTextColor(entry.color[1], entry.color[2], entry.color[3])
        else
            self.text:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        end

        self.text:ClearAllPoints()
        if entry.icon then
            self.icon:SetTexture(entry.icon)
            self.icon:Show()
            self.text:SetPoint("LEFT", rowHeight + 2, 0)
        else
            self.icon:Hide()
            self.text:SetPoint("LEFT", 6, 0)
        end
        -- Rows without a value (headers, plain entries) use the full width.
        self.text:SetPoint("RIGHT", self, "RIGHT", entry.value and -96 or -8, 0)

        self.value:SetText(entry.value or "")
    end

    function row:SetSelected(selected)
        self.selectedTexture:SetShown(selected and true or false)
    end

    return row
end

Widgets.CreateListRow = createDefaultRow

function Widgets.CreateScrollList(parent, options)
    local rowHeight = options.rowHeight or 30
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local list = {
        scroll = scroll,
        content = content,
        rowHeight = rowHeight,
        data = {},
        slots = {},
        selectedKey = nil,
        onSelect = options.onSelect,
        factory = options.factory or createDefaultRow,
    }

    list.emptyLabel = Theme.CreateMutedText(content, "")
    list.emptyLabel:SetPoint("TOPLEFT", 8, -8)

    local updateRows

    local function ensureSlots()
        local needed = math.ceil(scroll:GetHeight() / rowHeight) + 2
        while #list.slots < needed do
            local row = list.factory(content, rowHeight)
            row:SetHeight(rowHeight)
            row:Hide()
            row:SetScript("OnClick", function(self)
                if self.entry and list.onSelect then
                    list.onSelect(self.entry)
                end
            end)
            row:SetScript("OnEnter", function(self)
                if self.entry and self.entry.itemID then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetItemByID(self.entry.itemID)
                    GameTooltip:Show()
                end
            end)
            row:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            list.slots[#list.slots + 1] = row
        end
    end

    updateRows = function()
        ensureSlots()

        local offset = scroll:GetVerticalScroll()
        local firstIndex = math.floor(offset / rowHeight)
        local dataCount = #list.data

        for slotIndex = 1, #list.slots do
            local row = list.slots[slotIndex]
            local dataIndex = firstIndex + slotIndex
            local entry = list.data[dataIndex]

            if entry then
                local y = -(dataIndex - 1) * rowHeight
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
                row:SetEntry(entry)
                row:SetSelected(list.selectedKey ~= nil and entry.key == list.selectedKey)
                row:Show()
            else
                row:Hide()
            end
        end

        list.emptyLabel:SetShown(dataCount == 0)
    end

    local function resizeContent()
        content:SetSize(math.max(1, scroll:GetWidth() - 20), math.max(1, #list.data * rowHeight))
        updateRows()
    end

    scroll:SetScript("OnSizeChanged", resizeContent)
    scroll:EnableMouseWheel(true)
    -- The template owns OnVerticalScroll/OnMouseWheel (scrollbar sync and wheel
    -- handling), so only observe the scroll position instead of replacing it.
    scroll:HookScript("OnVerticalScroll", updateRows)

    function list:SetData(data)
        self.data = data
        resizeContent()
    end

    function list:SetSelected(key)
        self.selectedKey = key
        updateRows()
    end

    function list:GetSelected()
        return self.selectedKey
    end

    function list:SetEmptyText(text)
        self.emptyLabel:SetText(text or "")
    end

    function list:Refresh()
        resizeContent()
    end

    function list:ScrollToTop()
        self.scroll:SetVerticalScroll(0)
        updateRows()
    end

    return list
end
