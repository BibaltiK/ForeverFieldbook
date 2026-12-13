local _, ns = ...

local Widgets = ns.Widgets
local Theme = ns.UI.Theme

-- Debounced filter input with placeholder. Options: placeholder, scope, delay,
-- onChanged(text).
function Widgets.CreateSearchBox(parent, options)
    options = options or {}

    local search = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    search:SetHeight(26)
    search:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    search:SetBackdropColor(0, 0, 0, 0.35)
    search:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 0.9)

    local icon = search:CreateTexture(nil, "ARTWORK")
    icon:SetAtlas("common-search-magnifyingglass")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 7, 0)
    icon:SetDesaturated(true)
    icon:SetAlpha(0.6)

    local edit = CreateFrame("EditBox", nil, search)
    edit:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    edit:SetPoint("RIGHT", search, "RIGHT", -26, 0)
    edit:SetHeight(20)
    edit:SetAutoFocus(false)
    edit:SetFontObject("ChatFontNormal")
    edit:SetMaxLetters(120)
    edit:SetTextInsets(0, 0, 0, 0)
    search.edit = edit

    local placeholder = Theme.CreateMutedText(search, options.placeholder or ns.L["Search"])
    placeholder:SetPoint("LEFT", edit, "LEFT", 0, 0)
    placeholder:SetPoint("RIGHT", edit, "RIGHT", 0, 0)
    placeholder:SetJustifyH("LEFT")
    placeholder:SetWordWrap(false)
    search.placeholder = placeholder

    local clear = CreateFrame("Button", nil, search)
    clear:SetSize(20, 20)
    clear:SetPoint("RIGHT", -4, 0)
    clear:Hide()
    search.clear = clear

    local clearIcon = clear:CreateTexture(nil, "ARTWORK")
    clearIcon:SetAtlas("common-search-clearbutton")
    clearIcon:SetSize(10, 10)
    clearIcon:SetPoint("CENTER")
    clearIcon:SetAlpha(0.6)

    clear:SetScript("OnEnter", function(self)
        clearIcon:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L["Clear search"])
        GameTooltip:Show()
    end)
    clear:SetScript("OnLeave", function()
        clearIcon:SetAlpha(0.6)
        GameTooltip:Hide()
    end)
    clear:SetScript("OnClick", function()
        edit:SetText("")
        edit:ClearFocus()
        GameTooltip:Hide()
    end)

    local scope = options.scope or tostring(search)

    local function notify()
        local text = edit:GetText() or ""
        placeholder:SetShown(text == "")
        clear:SetShown(text ~= "")
        if options.onChanged then
            ns.Debounce("search:" .. scope, options.delay or 0.15, function()
                options.onChanged(text)
            end)
        end
    end

    edit:SetScript("OnTextChanged", notify)

    edit:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)

    edit:SetScript("OnEditFocusGained", function()
        search:SetBackdropBorderColor(Theme.colors.accent[1], Theme.colors.accent[2], Theme.colors.accent[3], 0.9)
    end)

    edit:SetScript("OnEditFocusLost", function()
        search:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 0.9)
    end)

    search:SetScript("OnMouseDown", function()
        edit:SetFocus()
    end)

    function search:GetText()
        return edit:GetText() or ""
    end

    function search:SetText(text)
        edit:SetText(text or "")
    end

    function search:Clear()
        edit:SetText("")
    end

    function search:Focus()
        edit:SetFocus()
    end

    return search
end
