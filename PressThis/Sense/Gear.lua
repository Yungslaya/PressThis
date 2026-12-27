-- Press This: weapon and group checks.
local ADDON, Press = ...
local Safe = Press.Safe
local num, bool, isSecret = Safe.num, Safe.bool, Safe.isSecret

local Gear = {
    mh = nil,
    mhEnds = 0,
    src = "none",
    raw = "not asked",
    castAt = 0, dirty = true, reads = 0,
}
Press.Gear = Gear
local SETTLE = 0.5

function Gear.Read(now, inCombat)
    if inCombat and not Gear.dirty then return Gear.mh end
    Gear.dirty = false
    if not GetWeaponEnchantInfo then
        Gear.raw = "no such call"
        return Gear.mh
    end
    Gear.reads = Gear.reads + 1
    local ok, has, ms = pcall(GetWeaponEnchantInfo)
    if not ok or isSecret(has) then
        Gear.raw = ok and "hidden" or "error"

        if Gear.src == "timer" and Gear.mhEnds <= now then Gear.mh, Gear.src = nil, "none" end
        return Gear.mh
    end
    has = has and true or false
    Gear.raw = has and "plain yes" or "plain no"
    if not has and Gear.src == "timer" and now - Gear.castAt < SETTLE then return Gear.mh end
    ms = num(ms)
    Gear.mh, Gear.src = has, "game"
    Gear.mhEnds = (has and ms and ms > 0) and (now + ms / 1000) or 0
    return has
end

function Gear.Grouped()
    if not IsInGroup then return nil end
    return bool(IsInGroup())
end

function Gear.Report(now)
    local state = (Gear.mh == true and "yes") or (Gear.mh == false and "NO") or "not known"
    local left = ""
    if Gear.mh == true and Gear.mhEnds > now then left = string.format(", %d min left", math.floor((Gear.mhEnds - now) / 60)) end
    return string.format("weapon imbue: %s%s  from: %s  game said: %s", state, left, Gear.src, Gear.raw)
end

Press.OnStart(function()
    local kit = Press.Registry.Kit()
    if not (kit and kit.imbues) then return end

    Press.On("PRESS_CAST", function(_, key, now)
        local a = kit.abilities[key]
        if not (a and a.imbue) then return end
        Gear.mh, Gear.mhEnds, Gear.src, Gear.castAt = true, now + a.imbue, "timer", now
        Gear.dirty = true
    end)
    local function changed()
        Gear.dirty = true
        Press.Emit("PRESS_AURA")
    end
    Press.On("UNIT_INVENTORY_CHANGED", changed, "player")
    Press.On("PLAYER_EQUIPMENT_CHANGED", changed)
    Press.On("PLAYER_REGEN_DISABLED", function() Gear.dirty = true end)
    Press.On("PLAYER_REGEN_ENABLED", function() Gear.dirty = true end)
    Press.On("GROUP_ROSTER_UPDATE", function() Press.Emit("PRESS_AURA") end)
end)
