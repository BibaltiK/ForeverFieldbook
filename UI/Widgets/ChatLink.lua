local _, ns = ...

local Compat = ns.Compat
local Widgets = ns.Widgets

local function linkOf(kind, id)
    if kind == "item" then
        local info = Compat.ItemInfo(id)
        return info and info.link
    elseif kind == "spell" then
        return Compat.SpellLink(id)
    end

    return Compat.QuestLink(id)
end

-- On a shift-click (the CHATLINK modifier), puts the link of the item, spell
-- or quest (`kind`) into the chat, as in the bags. Returns true when the click
-- was taken, so the caller skips its own action.
function Widgets.LinkToChat(kind, id)
    if not id or not IsModifiedClick("CHATLINK") then
        return false
    end

    local link = linkOf(kind, id)
    if link then
        Compat.InsertChatLink(link)
    else
        ns.Announce(ns.L["Chat link"], ns.L["Not loaded yet, click again."], ns.ChatColors.muted)
    end

    return true
end

-- The same for a list entry with an itemID, spellID or questID.
function Widgets.LinkEntryToChat(entry)
    if entry.itemID then
        return Widgets.LinkToChat("item", entry.itemID)
    elseif entry.spellID then
        return Widgets.LinkToChat("spell", entry.spellID)
    end

    return Widgets.LinkToChat("quest", entry.questID)
end
