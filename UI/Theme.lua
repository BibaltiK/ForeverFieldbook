local _, ns = ...

local Theme = ns.UI.Theme

-- Warm wood and gold tones matching the Forever spellbook, professions and talent windows.
Theme.colors = {
    background = { 0.07, 0.055, 0.04, 0.96 },
    panel = { 0.11, 0.085, 0.06, 0.94 },
    border = { 0.42, 0.33, 0.19, 0.9 },
    accent = { 1.0, 0.82, 0.22 },
    text = { 0.95, 0.92, 0.84 },
    muted = { 0.66, 0.6, 0.5 },
}

local function applyColor(frame, color)
    frame:SetBackdropColor(color[1], color[2], color[3], color[4])
end

function Theme.CreatePanel(parent)
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    applyColor(panel, Theme.colors.panel)
    panel:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 1)

    return panel
end

function Theme.CreateText(parent, fontObject, text)
    local label = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlight")
    if text then
        label:SetText(text)
    end
    label:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])

    return label
end

function Theme.CreateMutedText(parent, text)
    local label = Theme.CreateText(parent, "GameFontDisableSmall", text)
    label:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])

    return label
end

function Theme.Colorize(label, r, g, b)
    label:SetTextColor(r, g, b)
end
