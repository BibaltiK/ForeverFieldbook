local _, ns = ...

local Theme = ns.UI.Theme

local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Warm wood and gold tones matching the Forever spellbook, professions and talent windows.
Theme.colors = {
    background = { 0.07, 0.055, 0.04, 0.96 },
    panel = { 0.11, 0.085, 0.06, 0.94 },
    border = { 0.42, 0.33, 0.19, 0.9 },
    accent = { 1.0, 0.82, 0.22 },
    text = { 0.95, 0.92, 0.84 },
    muted = { 0.66, 0.6, 0.5 },
    -- Text and background of rows that are hidden but shown on request.
    dimmed = { 0.55, 0.55, 0.55 },
    dimmedBackground = { 0.5, 0.5, 0.5, 0.12 },
    positive = { 0.45, 0.8, 0.4 },
}

local function applyColor(frame, color)
    frame:SetBackdropColor(color[1], color[2], color[3], color[4])
end

-- Fades from `color` with `alpha` at the left edge to nothing at the right one.
function Theme.FadeRight(texture, color, alpha)
    texture:SetColorTexture(1, 1, 1, 1)
    texture:SetGradient(
        "HORIZONTAL",
        CreateColor(color[1], color[2], color[3], alpha),
        CreateColor(color[1], color[2], color[3], 0)
    )
end

-- The light of a panel: brighter wood towards the top and a golden line below
-- the upper border that fades out to both sides.
local function addLight(panel)
    local accent = Theme.colors.accent
    local sheen = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
    sheen:SetPoint("TOPLEFT", 1, -1)
    sheen:SetPoint("BOTTOMRIGHT", -1, 1)
    sheen:SetColorTexture(1, 1, 1, 1)
    sheen:SetGradient("VERTICAL", CreateColor(1, 0.8, 0.55, 0), CreateColor(1, 0.8, 0.55, 0.07))
    panel.sheen = sheen

    local clear = CreateColor(accent[1], accent[2], accent[3], 0)
    local bright = CreateColor(accent[1], accent[2], accent[3], 0.4)
    panel.edgeLights = {}
    for index = 1, 2 do
        local light = panel:CreateTexture(nil, "BORDER", nil, 1)
        light:SetHeight(1)
        light:SetPoint(index == 1 and "TOPLEFT" or "TOPRIGHT", index == 1 and 1 or -1, -1)
        light:SetPoint(index == 1 and "TOPRIGHT" or "TOPLEFT", panel, "TOP", 0, -1)
        light:SetColorTexture(1, 1, 1, 1)
        light:SetGradient("HORIZONTAL", index == 1 and clear or bright, index == 1 and bright or clear)
        panel.edgeLights[index] = light
    end
end

-- A golden bar with a line below it behind the head of a panel. It reaches down
-- to `last`, the lowest part of the head, which starts `left` pixels from the
-- edge of the panel.
function Theme.AddTitleBar(panel, last, left)
    local border = Theme.colors.border
    local bar = panel:CreateTexture(nil, "BACKGROUND", nil, 2)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetPoint("BOTTOMLEFT", last, "BOTTOMLEFT", 1 - left, -6)
    Theme.FadeRight(bar, Theme.colors.accent, 0.12)

    local line = panel:CreateTexture(nil, "BORDER")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
    line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
    line:SetColorTexture(border[1], border[2], border[3], 0.5)
end

-- Fits the light to a panel whose background is see-through or has no border.
function Theme.SetPanelLight(panel, opacity, bordered)
    panel.sheen:SetAlpha(opacity)
    for index = 1, #panel.edgeLights do
        panel.edgeLights[index]:SetShown(bordered)
    end
end

-- `frameType` is "Frame" unless the panel itself is clicked.
function Theme.CreatePanel(parent, frameType)
    local panel = CreateFrame(frameType or "Frame", nil, parent, "BackdropTemplate")
    panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    applyColor(panel, Theme.colors.panel)
    panel:SetBackdropBorderColor(Theme.colors.border[1], Theme.colors.border[2], Theme.colors.border[3], 1)
    addLight(panel)

    return panel
end

-- Fonts whose size can be set in the options, by group and client font.
local fonts = {}
local fontListeners = {}

-- Points that the options add to the fonts of a group.
function Theme.FontOffset(group)
    return ns.db and ns.db.options.fontSizes[group] or 0
end

-- A copy of a client font that follows the size option of `group`.
function Theme.Font(group, baseName)
    fonts[group] = fonts[group] or {}
    local entry = fonts[group][baseName]
    if not entry then
        local object = CreateFont(("ForeverFieldbook_%s_%s"):format(group, baseName))
        object:CopyFontObject(_G[baseName])
        entry = { object = object, height = object:GetFontHeight() }
        object:SetFontHeight(entry.height + Theme.FontOffset(group))
        fonts[group][baseName] = entry
    end

    return entry.object
end

-- `fn` adapts a layout that depends on the size of its texts.
function Theme.OnFontsChanged(fn)
    fontListeners[#fontListeners + 1] = fn
end

-- Applies the stored sizes to all texts that exist already.
function Theme.ApplyFonts()
    for group, entries in pairs(fonts) do
        local offset = Theme.FontOffset(group)
        for _, entry in pairs(entries) do
            entry.object:SetFontHeight(entry.height + offset)
        end
    end
    for index = 1, #fontListeners do
        fontListeners[index]()
    end
end

-- With `group`, the size of the text follows the options.
function Theme.CreateText(parent, fontObject, text, group)
    fontObject = fontObject or "GameFontHighlight"
    local label = parent:CreateFontString(nil, "OVERLAY", fontObject)
    if group then
        label:SetFontObject(Theme.Font(group, fontObject))
    end
    if text then
        label:SetText(text)
    end
    label:SetTextColor(Theme.colors.text[1], Theme.colors.text[2], Theme.colors.text[3])

    return label
end

function Theme.CreateMutedText(parent, text, group)
    local label = Theme.CreateText(parent, "GameFontDisableSmall", text, group)
    label:SetTextColor(Theme.colors.muted[1], Theme.colors.muted[2], Theme.colors.muted[3])

    return label
end

-- A texture cut to a circle. The caller sets its size and position.
function Theme.CreateCircle(parent, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer, nil, sublevel)
    local mask = parent:CreateMaskTexture()
    mask:SetAllPoints(texture)
    mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    texture:AddMaskTexture(mask)

    return texture
end

function Theme.Colorize(label, r, g, b)
    label:SetTextColor(r, g, b)
end
