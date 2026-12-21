local _, ns = ...

-- A button that reads stories aloud with Spoken, for one id or a list of ids
-- of one kind. It shows only while Spoken can tell at least one of them, and
-- turns into Stop while one is speaking.
local Widgets = ns.Widgets
local SpokenStories = ns.Services.SpokenStories
local L = ns.L

-- Seconds between checks whether the story still speaks.
local POLL_INTERVAL = 1

function Widgets.CreateSpeakButton(parent, width)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 110, 22)
    button:Hide()

    local kind
    local ids = {}
    local elapsed = 0

    local function playing()
        for index = 1, #ids do
            if SpokenStories.IsPlaying(kind, ids[index]) then
                return true
            end
        end

        return false
    end

    function button:Sync()
        local any = false
        for index = 1, #ids do
            if SpokenStories.Can(kind, ids[index]) then
                any = true
                break
            end
        end

        self:SetShown(any)
        if any then
            self:SetText(playing() and L["Stop"] or L["Read aloud"])
        end
    end

    -- `storyIDs` is one id, a list of ids in their order, or nil.
    function button:SetStory(storyKind, storyIDs)
        kind = storyKind
        wipe(ids)
        if type(storyIDs) == "table" then
            for index = 1, #storyIDs do
                ids[index] = storyIDs[index]
            end
        elseif storyIDs then
            ids[1] = storyIDs
        end

        self:Sync()
    end

    button:SetScript("OnClick", function(self)
        if playing() then
            for index = 1, #ids do
                SpokenStories.Stop(kind, ids[index])
            end
        else
            SpokenStories.Play(kind, ids)
        end

        self:Sync()
    end)

    -- Spoken tells no addon when a story ends, so the label is checked now and then.
    button:SetScript("OnUpdate", function(self, delta)
        elapsed = elapsed + delta
        if elapsed < POLL_INTERVAL then
            return
        end

        elapsed = 0
        self:Sync()
    end)

    return button
end
