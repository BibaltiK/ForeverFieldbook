local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local function createDefaultRow(parent, rowHeight)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(rowHeight)

    row.selectedTexture = row:CreateTexture(nil, "BACKGROUND")
    row.selectedTexture:SetAllPoints()
    row.selectedTexture:SetColorTexture(1.0, 0.82, 0.22, 0.12)
    row.selectedTexture:Hide()

    -- Only rows that open another entry react to the mouse.
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.05)
    row.highlight:Hide()

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(rowHeight - 10, rowHeight - 10)
    row.icon:SetPoint("LEFT", 5, 0)
    row.icon:Hide()

    row.questMark = row:CreateTexture(nil, "OVERLAY")
    row.questMark:Hide()

    row.text = Theme.CreateText(row, "GameFontHighlight")
    row.text:SetPoint("LEFT", 6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    row.value = Theme.CreateMutedText(row, "")
    row.value:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.value:SetJustifyH("RIGHT")

    function row:SetEntry(entry)
        self.entry = entry
        self.text:SetText(entry.text or "")
        self.highlight:SetShown(entry.target ~= nil or entry.spot ~= nil)

        if entry.unknown then
            self.text:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])
        elseif entry.color then
            self.text:SetTextColor(entry.color[1], entry.color[2], entry.color[3])
        else
            self.text:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])
        end

        local indent = entry.indent or 0
        self.text:ClearAllPoints()
        if entry.icon then
            self.icon:SetTexture(entry.icon)
            self.icon:SetDesaturated(entry.unknown == true)
            self.icon:SetAlpha(entry.unknown and 0.5 or 1)
            self.icon:SetPoint("LEFT", 5 + indent, 0)
            self.icon:Show()
            self.text:SetPoint("LEFT", rowHeight + 2 + indent, 0)
        else
            self.icon:Hide()
            self.text:SetPoint("LEFT", 6 + indent, 0)
        end
        Widgets.SetQuestMark(self.questMark, self.icon, entry.icon and entry.questKind)
        -- The text ends where the value starts, whatever the length of the value.
        if entry.value then
            self.text:SetPoint("RIGHT", self.value, "LEFT", -8, 0)
        else
            self.text:SetPoint("RIGHT", self, "RIGHT", -8, 0)
        end

        self.value:SetText(entry.value or "")
        local valueColor = entry.valueColor or Theme.colors.muted
        self.value:SetTextColor(valueColor[1], valueColor[2], valueColor[3])
    end

    function row:SetSelected(selected)
        self.selectedTexture:SetShown(selected and true or false)
    end

    row:SetScript("OnEnter", function(self)
        local entry = self.entry
        if not entry or not (entry.itemID or entry.note) then
            return
        end

        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if entry.itemID then
            GameTooltip:SetItemByID(entry.itemID)
        else
            GameTooltip:SetText(entry.text)
        end
        if entry.questKind then
            local accent = Theme.colors.accent
            GameTooltip:AddLine(Widgets.QuestMarkLabel(entry.questKind), accent[1], accent[2], accent[3])
        end
        if entry.note then
            GameTooltip:AddLine(entry.note, entry.noteColor[1], entry.noteColor[2], entry.noteColor[3])
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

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
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            row:SetScript("OnClick", function(self, button)
                local entry = self.entry
                if not entry then
                    return
                end

                if button == "RightButton" then
                    -- Only places react to a right-click.
                    if entry.spot then
                        ns.Services.Locations.SetWaypoint(entry.spot, entry.spot.label)
                    end
                elseif list.onSelect then
                    list.onSelect(entry)
                end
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
        if self.groupToggle then
            self.groupToggle:Sync()
        end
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

-- List for detail views. Rows with `moduleID` and `target` open that record in
-- its tab; rows with a `spot` show it on the map; group headers collapse and call `onToggle` to rebuild the data. Lists
-- without groups omit `onToggle`.
function Widgets.CreateLinkList(parent, onToggle)
    local list = Widgets.CreateScrollList(parent, {
        rowHeight = ns.Constants.layout.rowHeight,
        onSelect = function(entry)
            if entry.header then
                Widgets.ToggleGroup(entry.groupKey)
                onToggle()
            elseif entry.spot then
                ns.UI.MapPins.Show(entry.spots, entry.spot)
            elseif entry.target then
                ns.UI.Book:Select(entry.moduleID, entry.target)
            end
        end,
    })

    if onToggle then
        local toggle = Widgets.CreateGroupToggle(list.scroll, list, onToggle)
        toggle:SetPoint("BOTTOMRIGHT", list.scroll, "TOPRIGHT", -8, 4)
    end

    return list
end
