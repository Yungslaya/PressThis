-- Press This: your rage.
local ADDON, Press = ...
local Safe = Press.Safe
local num = Safe.num

local Power = { rage = 0, known = false, src = "none", lo = 0, hi = 0, age = 0, powerType = 1, max = 0,
    holdCost = 0, holdUntil = 0, holdLo = nil }
Press.Power = Power
local HOLD = 0.25

function Power.Read(now)

    local max = UnitPowerMax and num(UnitPowerMax("player", Power.powerType))
    if max and max > 0 then Power.max = max end
    local v = num(UnitPower("player", Power.powerType))
    if v then
        Power.rage, Power.known, Power.src = v, true, "plain"
        Power.lo, Power.hi, Power.age = v, v, 0
        Power.holdUntil = 0
        return
    end
    local lo, hi, t = Press.Hidden.Get("rage")
    if lo then
        local rage = lo
        if Power.holdUntil > now and Power.holdLo == lo then
            rage = lo - Power.holdCost
            if rage < 0 then rage = 0 end
        else
            Power.holdUntil = 0
        end
        Power.rage, Power.known, Power.src = rage, true, "band"
        Power.lo, Power.hi, Power.age = lo, hi, now - (t or now)
        return
    end
    Power.known, Power.src, Power.rage = false, "none", 0
    Power.holdUntil = 0
end

Press.OnStart(function()
    local kit = Press.Registry.Kit()
    if not kit then return end
    Power.powerType = kit.powerType or 1
    Press.Hidden.Watch("rage", { kind = "power", unit = "player", power = Power.powerType, step = 1, points = {} })
end)

Press.On("PRESS_CAST", function(_, key, now)
    if Power.src ~= "band" then return end
    local cost = Press.Spells.cost[key] or 0
    local kit = Press.Registry.Kit()
    local a = kit and kit.abilities[key]
    if a and a.gain then cost = cost - a.gain end
    if cost == 0 then return end
    if Power.holdUntil > now and Power.holdLo == Power.lo then
        Power.holdCost = Power.holdCost + cost
    else
        Power.holdCost = cost
    end
    Power.holdUntil, Power.holdLo = now + HOLD, Power.lo
end)
