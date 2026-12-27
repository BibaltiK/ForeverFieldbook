local _, ns = ...

-- The options page "Data": export, import, reset and thinning out by data set.
local L = ns.L
local Theme = ns.UI.Theme
local Widgets = ns.Widgets
local Backup = ns.Services.Backup
local DataSets = ns.Services.DataSets

local DataOptions = ns.UI.DataOptions

local ROW_STEP = 30
local DEFAULT_DAYS = 90
local IMPORT_COLUMNS = 2

local REASONS = {
    format = "This is not a text exported by the Fieldbook.",
    unsupported = "This text is compressed in a way this game client cannot read.",
    damaged = "The text is incomplete or damaged.",
    version = "The text comes from a newer version of the Fieldbook.",
}

local panel
local rows = {}
local importDialog

local function refresh()
    if not panel then
        return
    end

    local mode = Backup.Mode()
    panel.account:SetChecked(mode ~= "character")
    panel.character:SetChecked(mode == "character")
    for _, row in ipairs(rows) do
        row.count:SetText(tostring(Backup.Count(row.set.id)))
    end
end

local function createButton(parent, width, text, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function confirmReset(set)
    Widgets.ConfirmChoice({
        text = L['Delete all entries of "%s"?']:format(L[set.title]),
        check = L["Also in the other mode"],
        onAccept = function(both)
            Backup.Reset(set.id, both)
            print(L["Data has been reset."])
            refresh()
        end,
    })
end

local function confirmPurge(set)
    Widgets.ConfirmChoice({
        text = L['Delete the entries of "%s" whose last activity lies more days back than:']:format(L[set.title]),
        days = DEFAULT_DAYS,
        check = L["Also in the other mode"],
        preview = function(days)
            if not days then
                return L["Enter a number of days."]
            end
            return L["%d entries of this mode will be deleted."]:format(Backup.Purge(set.id, days, false, true))
        end,
        onAccept = function(both, days)
            print(L["%d entries deleted."]:format(Backup.Purge(set.id, days, both)))
            refresh()
        end,
    })
end

local function exportSet(set)
    Widgets.ShowText(L["Export: %s"]:format(L[set.title]), Backup.Export({ set.id }))
end

local function buildImportDialog()
    local frame = Theme.CreatePanel(UIParent)
    frame:SetSize(480, 340)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()

    local title = Theme.CreateText(frame, "GameFontNormalLarge", L["Import"])
    title:SetPoint("TOPLEFT", 16, -14)

    frame.source = Theme.CreateMutedText(frame, "")
    frame.source:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

    frame.sets = {}
    for index, set in ipairs(DataSets.list) do
        local check = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        local column = (index - 1) % IMPORT_COLUMNS
        local line = math.floor((index - 1) / IMPORT_COLUMNS)
        check:SetPoint("TOPLEFT", 12 + column * 225, -60 - line * 26)
        check.Text:SetFontObject("GameFontHighlight")
        check.set = set
        frame.sets[index] = check
    end
    Theme.AddTitleBar(frame, frame.source, 16)

    local function chooseMode(mode)
        frame.mode = mode
        frame.merge:SetChecked(mode == "merge")
        frame.replace:SetChecked(mode == "replace")
    end

    frame.merge = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    frame.merge:SetPoint("BOTTOMLEFT", 12, 44)
    frame.merge.Text:SetFontObject("GameFontHighlight")
    frame.merge.Text:SetText(L["Merge"])
    frame.merge:SetScript("OnClick", function()
        chooseMode("merge")
    end)

    frame.replace = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    frame.replace:SetPoint("BOTTOMLEFT", 237, 44)
    frame.replace.Text:SetFontObject("GameFontHighlight")
    frame.replace.Text:SetText(L["Replace"])
    frame.replace:SetScript("OnClick", function()
        chooseMode("replace")
    end)

    local function run()
        local ids = {}
        for _, check in ipairs(frame.sets) do
            if check:IsShown() and check:GetChecked() then
                ids[#ids + 1] = check.set.id
            end
        end
        frame:Hide()
        print(L["%d entries imported."]:format(Backup.Import(frame.inspected, ids, frame.mode)))
        refresh()
    end

    local accept = createButton(frame, 120, L["Import"], function()
        if frame.mode == "replace" then
            Widgets.Confirm(L["Replace the chosen data with the imported data?"], run)
        else
            run()
        end
    end)
    accept:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -4, 14)

    local cancel = createButton(frame, 120, CANCEL, function()
        frame:Hide()
    end)
    cancel:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 4, 14)

    frame.chooseMode = chooseMode
    frame.accept = accept
    return frame
end

-- Offers the sets of an inspected text and the choice between merge and replace.
local function openImportChoice(inspected)
    importDialog = importDialog or buildImportDialog()
    importDialog.inspected = inspected
    importDialog.source:SetText(
        L["Exported on %s with version %s."]:format(ns.Util.FormatTime(inspected.at), tostring(inspected.addon))
    )

    for _, check in ipairs(importDialog.sets) do
        local count = inspected.counts[check.set.id]
        check:SetShown(count ~= nil)
        check:SetEnabled(count ~= nil)
        if count then
            check.Text:SetText(("%s (%d)"):format(L[check.set.title], count))
            check:SetChecked(true)
        end
    end

    importDialog.chooseMode("merge")
    importDialog:Show()
    return importDialog
end

local function startImport()
    Widgets.AskText(L["Import"], L["Paste an exported text with Ctrl+V."], L["Check"], function(text)
        local inspected, reason = Backup.Inspect(text)
        if not inspected then
            return L[REASONS[reason] or REASONS.damaged]
        end
        openImportChoice(inspected)
    end)
end

local function addRow(set, y)
    local row = CreateFrame("Frame", nil, panel)
    row:SetPoint("TOPLEFT", 0, y)
    row:SetSize(640, ROW_STEP)
    row.set = set

    local title = Theme.CreateText(row, "GameFontHighlight", L[set.title])
    title:SetPoint("LEFT", 4, 0)
    title:SetWidth(150)
    title:SetJustifyH("LEFT")

    row.count = Theme.CreateMutedText(row, "")
    row.count:SetPoint("LEFT", title, "RIGHT", 4, 0)
    row.count:SetWidth(70)
    row.count:SetJustifyH("RIGHT")

    row.export = createButton(row, 100, L["Export"], function()
        exportSet(set)
    end)
    row.export:SetPoint("LEFT", row.count, "RIGHT", 16, 0)

    row.reset = createButton(row, 120, L["Reset"], function()
        confirmReset(set)
    end)
    row.reset:SetPoint("LEFT", row.export, "RIGHT", 6, 0)

    row.purge = createButton(row, 150, L["Delete older..."], function()
        confirmPurge(set)
    end)
    row.purge:SetPoint("LEFT", row.reset, "RIGHT", 6, 0)

    rows[#rows + 1] = row
end

-- A check button that chooses the mode whose data the page uses, placed right
-- of `anchor`. The two choices behave like radio buttons.
local function addModeChoice(mode, label, anchor)
    local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    check:SetPoint("LEFT", anchor, "RIGHT", 12, 0)
    check.Text:SetFontObject("GameFontHighlight")
    check.Text:SetText(label)
    check:SetScript("OnClick", function()
        Backup.SetMode(mode)
        refresh()
    end)
    return check
end

local function confirmResetAll()
    Widgets.ConfirmChoice({
        text = L["Delete the entries of every data set? Options and errands stay."],
        check = L["Also in the other mode"],
        onAccept = function(both)
            if Backup.ResetAll(both) then
                print(L["Data has been reset."])
                refresh()
            end
        end,
    })
end

function DataOptions.Build()
    panel = CreateFrame("Frame", "ForeverFieldbookDataPanel", UIParent)
    panel:SetSize(700, 560)
    panel:Hide()
    panel:SetScript("OnShow", refresh)

    local title = Theme.CreateText(panel, "GameFontNormalLarge", L["Data"])
    title:SetPoint("TOPLEFT", 0, 0)

    local modeLabel = Theme.CreateText(panel, "GameFontHighlight", L["Export, reset and delete the data of:"])
    modeLabel:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)

    panel.account = addModeChoice("account", L["Account mode"], modeLabel)
    panel.character = addModeChoice("character", L["Character mode"], panel.account.Text)

    local exportAll = createButton(panel, 180, L["Export all"], function()
        Widgets.ShowText(L["Export: %s"]:format(L["All data"]), Backup.ExportAll())
    end)
    exportAll:SetPoint("TOPLEFT", 0, -64)

    local import = createButton(panel, 180, L["Import..."], startImport)
    import:SetPoint("LEFT", exportAll, "RIGHT", 10, 0)

    local y = -100
    for _, set in ipairs(DataSets.list) do
        addRow(set, y)
        y = y - ROW_STEP
    end

    local resetAllButton = createButton(panel, 180, L["Reset all data"], confirmResetAll)
    resetAllButton:SetPoint("TOPLEFT", 0, y - 12)

    local hint = Theme.CreateMutedText(
        panel,
        L["The game cannot reach the clipboard or files. Exports are shown as text to copy with Ctrl+C; imports are pasted with Ctrl+V."]
    )
    hint:SetPoint("TOPLEFT", resetAllButton, "BOTTOMLEFT", 0, -14)
    hint:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    hint:SetJustifyH("LEFT")

    refresh()
    return panel
end
