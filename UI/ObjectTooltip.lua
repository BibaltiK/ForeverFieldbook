local _, ns = ...

-- Remembers the name of the world object under the cursor. Gathered herbs and
-- ore carry no name in their loot, so the most recent hover names the source.
local Compat = ns.Compat
local Loot = ns.Services.Loot

local registered = false

local function objectName(data)
    local first = data and data.lines and data.lines[1]
    local name = first and first.leftText
    if name == nil or Compat.IsSecret(name) then
        return nil
    end

    return name
end

local function rememberObject(_, data)
    Loot.RememberObject(objectName(data))
end

local function register()
    if registered or not (TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object) then
        return
    end

    registered = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, rememberObject)
end

register()
ns.On("PLAYER_LOGIN", ns, register)
