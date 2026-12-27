-- Press This: your weapon swings.
local ADDON, Press = ...
local Safe = Press.Safe
local num = Safe.num

local Swing = { mh = 0, oh = 0, mhSpeed = nil, ohSpeed = nil, seen = false }
Press.Swing = Swing

function Swing.ReadSpeed()
    if not UnitAttackSpeed then return end
    local mh, oh = UnitAttackSpeed("player")
    mh, oh = num(mh), num(oh)
    if mh and mh > 0 then Swing.mhSpeed = mh end
    if oh and oh > 0 then Swing.ohSpeed = oh end
end

Press.On("PLAYER_SWING", function(_, length, hand)
    hand = num(hand)
    local types = Enum and (Enum.PlayerSwingType or Enum.SwingType)
    local main = types and types.MainHand or 0
    local off = types and types.OffHand or 1
    local now = GetTime()
    Swing.ReadSpeed()
    length = num(length)
    if length and length <= 0 then length = nil end
    if hand == nil or hand == main then
        Swing.mh = now + (length or Swing.mhSpeed or 0)
    elseif hand == off then
        Swing.oh = now + (length or Swing.ohSpeed or 0)
    else
        return
    end
    Swing.seen = true
    Press.Emit("PRESS_SWING", now, hand)
end)

Press.On("UNIT_ATTACK_SPEED", function() Swing.ReadSpeed() end, "player")
Press.On("PLAYER_EQUIPMENT_CHANGED", function() Swing.ReadSpeed() end)
Press.On("PLAYER_REGEN_ENABLED", function() Swing.ReadSpeed() end)
Press.OnStart(function() Swing.ReadSpeed() end)
