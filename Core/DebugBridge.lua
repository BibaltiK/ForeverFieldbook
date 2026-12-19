local _, ns = ...

-- Hands the namespace to the optional debug addon ForeverFieldbookDebug. No new globals:
-- EventRegistry (Blizzard CallbackRegistry) exists in both clients (verified in forever FrameXML).
ns.On("PLAYER_LOGIN", ns, function()
    if EventRegistry and C_AddOns.IsAddOnLoaded("ForeverFieldbookDebug") then
        EventRegistry:TriggerEvent("ForeverFieldbook.DebugAttach", ns)
    end
end)
