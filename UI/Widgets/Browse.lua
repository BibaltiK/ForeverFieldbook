local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

local SUBMENU_HEIGHT = 400

local function addCheckboxes(submenu, section)
    submenu:SetScrollMode(SUBMENU_HEIGHT)
    submenu:CreateCheckbox(ns.L["All"], section.isEmpty, section.clear)

    for _, item in ipairs(section.items()) do
        submenu:CreateCheckbox(item.text, section.isSelected, section.toggle, item.id)
    end
end

-- The value a section of radio entries returns to: its `default`, otherwise
-- its first choice.
local function defaultOf(section)
    return section.default or section.items[1].id
end

local function isDefault(section)
    if section.multiple then
        return (section.isDefault or section.isEmpty)()
    end

    return section.isSort or section.getValue() == defaultOf(section)
end

-- The client's filter dropdown shows a reset button while a choice differs from
-- its default; the sort order is not reset. `dropdown:IsDefault()` and
-- `dropdown:Reset()` serve the reset button of the browse bar, and
-- `onResetState` learns whenever the client checks the state.
local function enableReset(dropdown, sections, onResetState)
    function dropdown:IsDefault()
        for index = 1, #sections do
            if not isDefault(sections[index]) then
                return false
            end
        end

        return true
    end

    function dropdown:Reset()
        for index = 1, #sections do
            local section = sections[index]
            if not isDefault(section) then
                if section.multiple then
                    (section.reset or section.clear)()
                else
                    section.setValue(defaultOf(section))
                end
            end
        end
    end

    dropdown:SetIsDefaultCallback(function()
        local result = dropdown:IsDefault()
        onResetState()
        return result
    end)
    dropdown:SetDefaultCallback(function()
        dropdown:Reset()
        dropdown:Sync()
    end)
end

-- The shown text of the entry `value` among `items` and their submenus.
local function labelIn(items, value)
    for index = 1, #items do
        local item = items[index]
        if item.items then
            local label = labelIn(item.items, value)
            if label then
                return label
            end
        elseif item.id == value then
            return item.short or ns.L[item.label]
        end
    end

    return nil
end

-- WoW-style dropdown built on the client's filter dropdown template. Each
-- section is a titled group of radio entries: { title, items = { {id, label} },
-- getValue(), setValue(id) }. An item with its own `items` instead of an `id`
-- opens a submenu of these radio entries. Sections with `multiple` come from Widgets.Facets and
-- open a submenu of check boxes. With `showValue`, the button shows the selected
-- label of the first section, or the `short` text of the item; otherwise it
-- shows `text`. Menus higher than `maxHeight` scroll. A section with `build`
-- fills its own submenu and gets a function that refreshes the dropdown.
function Widgets.CreateMenuDropdown(parent, options)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1FilterDropdownTemplate")
    local sections = options.sections

    local function labelOf(section)
        return labelIn(section.items, section.getValue()) or ns.L[section.items[1].label]
    end

    function dropdown:Sync()
        if options.showValue then
            self:SetText(labelOf(sections[1]))
        else
            self:SetText(options.text)
        end
        self:ValidateResetState()
    end

    local function addRadioItems(description, section, items)
        for itemIndex = 1, #items do
            local item = items[itemIndex]
            if item.items then
                local submenu = description:CreateButton(ns.L[item.label])
                submenu:SetScrollMode(SUBMENU_HEIGHT)
                addRadioItems(submenu, section, item.items)
            else
                description:CreateRadio(ns.L[item.label], function(id)
                    return section.getValue() == id
                end, function(id)
                    section.setValue(id)
                    dropdown:Sync()
                end, item.id)
            end
        end
    end

    local function addRadios(rootDescription, section)
        rootDescription:CreateTitle(section.title)
        addRadioItems(rootDescription, section, section.items)
    end

    dropdown:SetupMenu(function(_, rootDescription)
        if options.maxHeight then
            rootDescription:SetScrollMode(options.maxHeight)
        end
        for sectionIndex = 1, #sections do
            local section = sections[sectionIndex]
            if section.build then
                section.build(rootDescription:CreateButton(section.title), function()
                    dropdown:Sync()
                end)
            elseif section.multiple then
                addCheckboxes(rootDescription:CreateButton(section.title), section)
            else
                addRadios(rootDescription, section)
            end
        end
    end)

    dropdown:Sync()
    return dropdown
end

-- Search box with a filter dropdown and a grouping dropdown underneath, the
-- layout of the client's list windows. Returns a frame whose `search`, `filter`
-- and `group` fields are the controls. The filters of `facets` follow the
-- `filterSections` in the same menu. A button beside the dropdowns resets filters
-- and grouping at once. Anchor the list below the frame.
function Widgets.CreateBrowseBar(parent, options)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(58)

    local reset = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    reset:SetSize(24, 22)
    local resetIcon = reset:CreateTexture(nil, "ARTWORK")
    resetIcon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    resetIcon:SetSize(14, 14)
    resetIcon:SetPoint("CENTER")
    bar.reset = reset

    local function updateReset()
        local changed = (bar.filter ~= nil and not bar.filter:IsDefault())
            or (bar.group ~= nil and not bar.group:IsDefault())
        reset:SetEnabled(changed)
        resetIcon:SetDesaturated(not changed)
    end

    local search = Widgets.CreateSearchBox(bar, {
        placeholder = options.placeholder,
        scope = options.scope,
        onChanged = options.onChanged,
    })
    search:SetPoint("TOPLEFT", 0, 0)
    search:SetPoint("TOPRIGHT", 0, 0)

    bar.search = search

    if options.filterSections then
        local sections = {}
        for _, section in ipairs(options.filterSections) do
            sections[#sections + 1] = section
        end
        for _, section in ipairs(options.facets and options.facets.sections or {}) do
            sections[#sections + 1] = section
        end
        bar.filter = Widgets.CreateMenuDropdown(bar, {
            text = ns.L["Filter"],
            sections = sections,
        })
        enableReset(bar.filter, sections, updateReset)
        bar.filter:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
        bar.filter:SetPoint("RIGHT", bar, "CENTER", -18, 0)
    end

    if options.groupSections then
        bar.group = Widgets.CreateMenuDropdown(bar, {
            showValue = true,
            sections = options.groupSections,
        })
        enableReset(bar.group, options.groupSections, updateReset)
        -- Leaves room for the button that collapses or expands all groups.
        bar.group:SetPoint("TOPRIGHT", search, "BOTTOMRIGHT", -28, -8)
        bar.group:SetPoint("LEFT", bar, "CENTER", 18, 0)
    end

    reset:SetPoint("TOP", search, "BOTTOM", 0, -8)
    reset:SetShown(bar.filter ~= nil or bar.group ~= nil)
    bar:SetScript("OnShow", updateReset)
    reset:SetScript("OnClick", function()
        GameTooltip:Hide()
        if bar.filter then
            bar.filter:Reset()
        end
        if bar.group then
            bar.group:Reset()
        end
        bar:Sync()
    end)
    reset:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L["Reset filters and grouping"])
        GameTooltip:AddLine(ns.L["The sort order stays."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    reset:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Adds the button that collapses or expands every group of the list.
    function bar:AttachList(list)
        self.groupToggle = Widgets.CreateGroupToggle(self, list, options.onChanged)
        self.groupToggle:SetPoint("TOPRIGHT", search, "BOTTOMRIGHT", 0, -8)
    end

    -- The text of an empty list, which names the filters that hide its entries.
    function bar:EmptyText()
        local zone = options.facets and options.facets:FollowedZone()
        if zone then
            return ns.L["No entries in %s. Choose All in the zone filter to see every zone."]:format(zone)
        end
        if self.filter and not self.filter:IsDefault() then
            return ns.L["No entries for these filters. The reset button shows everything again."]
        end
        return ns.L["No entries"]
    end

    function bar:Sync()
        if self.filter then
            self.filter:Sync()
        end
        if self.group then
            self.group:Sync()
        end
        updateReset()
    end

    return bar
end

-- Appends a collapsible header per group followed by its rows. `groups` is a
-- list of { key, title, rows }; nested groups also set `indent`.
-- Collapsed state lives in ns.db.collapsed. `data.groupKeys` collects the keys
-- of all groups, including nested ones below a collapsed header. With
-- `showCount` the headers show the number of rows, or `count` where a group's
-- rows hold nested groups; titles that already name a count leave it out. A
-- group with `open` shows its rows even while folded, as a search does.
function Widgets.AppendGroups(data, groups, prefix, showCount)
    local groupKeys = data.groupKeys or {}
    data.groupKeys = groupKeys

    for index = 1, #groups do
        local group = groups[index]
        local groupKey = prefix .. group.key
        local collapsed = not group.open and ns.db ~= nil and ns.db.collapsed[groupKey] == true

        data[#data + 1] = {
            key = "group:" .. groupKey,
            header = true,
            groupKey = groupKey,
            text = group.title,
            indent = group.indent,
            color = { Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3] },
            collapsed = collapsed,
            value = showCount and tostring(group.count or #group.rows) or nil,
        }

        groupKeys[#groupKeys + 1] = groupKey
        local nestedKeys = group.rows.groupKeys
        if nestedKeys then
            for keyIndex = 1, #nestedKeys do
                groupKeys[#groupKeys + 1] = nestedKeys[keyIndex]
            end
        end

        if not collapsed then
            for rowIndex = 1, #group.rows do
                data[#data + 1] = group.rows[rowIndex]
            end
        end
    end
end

-- Flips the collapsed state of a header. Returns true when the group is now open.
function Widgets.ToggleGroup(groupKey)
    if not ns.db then
        return false
    end

    local collapsed = not ns.db.collapsed[groupKey]
    ns.db.collapsed[groupKey] = collapsed or nil
    return not collapsed
end

local function hasOpenGroup(data)
    for index = 1, #data do
        if data[index].header and not data[index].collapsed then
            return true
        end
    end

    return false
end

-- Button that collapses all groups of a list, or expands them when no visible
-- group is open. `onToggle` rebuilds the list. The caller anchors the button.
function Widgets.CreateGroupToggle(parent, list, onToggle)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(24, 22)

    function button:Sync()
        local groupKeys = list.data.groupKeys
        self.collapses = hasOpenGroup(list.data)
        self:SetText(self.collapses and "-" or "+")
        self:SetEnabled(groupKeys ~= nil and #groupKeys > 0)
    end

    button:SetScript("OnClick", function(self)
        local groupKeys = list.data.groupKeys
        if not ns.db or not groupKeys then
            return
        end

        local collapsed = self.collapses and true or nil
        for index = 1, #groupKeys do
            ns.db.collapsed[groupKeys[index]] = collapsed
        end

        GameTooltip:Hide()
        onToggle()
        list:ScrollToTop()
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.collapses and ns.L["Collapse all groups"] or ns.L["Expand all groups"])
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    list.groupToggle = button
    button:Sync()
    return button
end
