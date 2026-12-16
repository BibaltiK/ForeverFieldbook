local _, ns = ...

-- Marks writings that are already in the library on the tooltip of a book, a
-- page or a readable item. Both are matched by the name in the first line, as
-- the tooltip carries nothing else that identifies the text.
local L = ns.L
local Compat = ns.Compat
local Books = ns.Services.Books

local INDENT = "    "
local HEADING_COLOR = { 0.31, 0.64, 1 }
local COMPLETE_COLOR = { 0.25, 1, 0.25 }
local PARTIAL_COLOR = { 1, 0.82, 0 }

local registered = false
local linesAdded = false

local function tooltipName(data)
    local first = data and data.lines and data.lines[1]
    local name = first and first.leftText
    if type(name) ~= "string" or Compat.IsSecret(name) then
        return nil
    end

    return name
end

local function addLibraryLine(tooltip, data)
    if linesAdded or tooltip ~= GameTooltip or tooltip:IsForbidden() then
        return
    end

    if not ns.db or not ns.db.options.showKillTooltip then
        return
    end

    local status = Books.TitleStatus(tooltipName(data))
    if not status then
        return
    end

    tooltip:AddLine(L["Fieldbook"], HEADING_COLOR[1], HEADING_COLOR[2], HEADING_COLOR[3])
    if status == "complete" then
        tooltip:AddLine(INDENT .. L["In your library"], COMPLETE_COLOR[1], COMPLETE_COLOR[2], COMPLETE_COLOR[3])
    else
        tooltip:AddLine(INDENT .. L["Read, partially recorded"], PARTIAL_COLOR[1], PARTIAL_COLOR[2], PARTIAL_COLOR[3])
    end

    linesAdded = true
end

local function register()
    if registered or not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then
        return
    end

    registered = true
    local types = Enum.TooltipDataType
    if types.Object then
        TooltipDataProcessor.AddTooltipPostCall(types.Object, addLibraryLine)
    end
    if types.Item then
        TooltipDataProcessor.AddTooltipPostCall(types.Item, addLibraryLine)
    end
    GameTooltip:HookScript("OnTooltipCleared", function()
        linesAdded = false
    end)
end

register()
ns.On("PLAYER_LOGIN", ns, register)
