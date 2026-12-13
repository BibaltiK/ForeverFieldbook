local _, ns = ...

local Theme = ns.UI.Theme

Theme.colors = {
    background = { 0.04, 0.04, 0.05, 0.96 },
    panel = { 0.08, 0.08, 0.1, 0.92 },
    border = { 0.32, 0.29, 0.22, 0.85 },
    accent = { 0.86, 0.73, 0.42 },
    text = { 0.92, 0.9, 0.85 },
    muted = { 0.58, 0.56, 0.53 },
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
