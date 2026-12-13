local _, ns = ...

local Widgets = ns.Widgets

local DIALOG = "FOREVER_FIELDBOOK_CONFIRM"
local pendingCallback = nil

-- One shared popup whose callback is replaced per request. Keeps the addon from
-- registering a growing number of StaticPopupDialogs.
StaticPopupDialogs[DIALOG] = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnAccept = function()
        local callback = pendingCallback
        pendingCallback = nil
        if callback then
            callback()
        end
    end,
    OnCancel = function()
        pendingCallback = nil
    end,
}

function Widgets.Confirm(text, onAccept)
    pendingCallback = onAccept
    StaticPopup_Show(DIALOG, text)
end
