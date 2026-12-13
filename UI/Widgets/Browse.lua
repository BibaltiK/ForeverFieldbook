local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

-- WoW-style dropdown built on the client's filter dropdown template. Each
-- section is a titled group of radio entries: { title, items = { {id, label} },
-- getValue(), setValue(id) }. With `showValue`, the button shows the selected
-- label of the first section; otherwise it shows `text`.
function Widgets.CreateMenuDropdown(parent, options)
    local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1FilterDropdownTemplate")
    local sections = options.sections

    local function labelOf(section)
        local value = section.getValue()
        for index = 1, #section.items do
            local item = section.items[index]
            if item.id == value then
                return ns.L[item.label]
            end
        end

        return ns.L[section.items[1].label]
    end

    function dropdown:Sync()
        if options.showValue then
            self:SetText(labelOf(sections[1]))
        else
            self:SetText(options.text)
        end
    end

    dropdown:SetupMenu(function(_, rootDescription)
        for sectionIndex = 1, #sections do
            local section = sections[sectionIndex]
            rootDescription:CreateTitle(section.title)

            for itemIndex = 1, #section.items do
                local item = section.items[itemIndex]
                rootDescription:CreateRadio(ns.L[item.label], function(id)
                    return section.getValue() == id
                end, function(id)
                    section.setValue(id)
                    dropdown:Sync()
                end, item.id)
            end
        end
    end)

    dropdown:Sync()
    return dropdown
end

-- Search box with a filter dropdown and a grouping dropdown underneath, the
-- layout of the client's list windows. Returns a frame whose `search`, `filter`
-- and `group` fields are the controls; anchor the list below the frame.
function Widgets.CreateBrowseBar(parent, options)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(58)

    local search = Widgets.CreateSearchBox(bar, {
        placeholder = options.placeholder,
        scope = options.scope,
        onChanged = options.onChanged,
    })
    search:SetPoint("TOPLEFT", 0, 0)
    search:SetPoint("TOPRIGHT", 0, 0)

    bar.search = search

    if options.filterSections then
        bar.filter = Widgets.CreateMenuDropdown(bar, {
            text = ns.L["Filter"],
            sections = options.filterSections,
        })
        bar.filter:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
        bar.filter:SetPoint("RIGHT", bar, "CENTER", -4, 0)
    end

    if options.groupSections then
        bar.group = Widgets.CreateMenuDropdown(bar, {
            showValue = true,
            sections = options.groupSections,
        })
        bar.group:SetPoint("TOPRIGHT", search, "BOTTOMRIGHT", 0, -8)
        bar.group:SetPoint("LEFT", bar, "CENTER", 4, 0)
    end

    function bar:Sync()
        if self.filter then
            self.filter:Sync()
        end
        if self.group then
            self.group:Sync()
        end
    end

    return bar
end

-- Appends a collapsible header per group followed by its rows. `groups` is a
-- list of { key, title, rows }. Collapsed state lives in ns.db.collapsed.
function Widgets.AppendGroups(data, groups, prefix)
    for index = 1, #groups do
        local group = groups[index]
        local groupKey = prefix .. group.key
        local collapsed = ns.db ~= nil and ns.db.collapsed[groupKey] == true

        data[#data + 1] = {
            key = "group:" .. groupKey,
            header = true,
            groupKey = groupKey,
            text = group.title,
            color = { Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3] },
            value = collapsed and "+" or "-",
        }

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
