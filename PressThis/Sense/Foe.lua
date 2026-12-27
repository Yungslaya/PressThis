-- Press This: is your target an enemy player, and which class.
local ADDON, Press = ...
local Safe = Press.Safe
local bool, plain, num = Safe.bool, Safe.plain, Safe.num

local Foe = { enemy = false, pvp = false, pet = false, class = nil, power = nil, shiftAt = 0,
    player = nil, attack = nil, run = nil, fresh = true, tip = nil, tipUntil = 0 }
Press.Foe = Foe
local TIP_SECONDS = 4
local SHIFTERS = { DRUID = true }

local function first(ok, a) if ok then return a end return nil end
local function second(ok, _, b) if ok then return b end return nil end

local function forget()
    Foe.player, Foe.attack, Foe.run, Foe.class, Foe.power = nil, nil, nil, nil, nil
    Foe.enemy, Foe.pet, Foe.shiftAt = false, false, 0
end

local function tipFor(class)
    if Press.db.pvpTip == false or not class then return nil end
    local set = Press.Registry.Pvp()
    local text = set and set.tips[class]
    if type(text) == "table" then
        local known = Press.Spells.known
        local rows = text
        text = nil
        for i = 1, #rows do
            local row = rows[i]
            local fits = type(row) == "table"
            for k = 2, fits and #row or 0 do
                if not known[row[k]] then fits = false break end
            end
            if fits then text = row[1] break end
        end
    end
    if type(text) == "string" and text ~= "" then return text end
    return nil
end

local function shifted(now)
    Foe.shiftAt = now
    local set = Press.Registry.Pvp()
    if not (set and set.shiftBreaks and SHIFTERS[Foe.class]) then return end
    for i = 1, #set.shiftBreaks do Press.Auras.Drop(set.shiftBreaks[i]) end
end

function Foe.Read(now)
    local fresh = Foe.fresh
    Foe.fresh = false
    if fresh then forget() end
    local was = Foe.pvp
    if bool(first(pcall(UnitExists, "target"))) == false then
        forget()
        Foe.pvp, Foe.tip = false, nil
        return
    end
    local player = bool(first(pcall(UnitIsPlayer, "target")))
    if player ~= nil then Foe.player = player end
    local attack = bool(first(pcall(UnitCanAttack, "player", "target")))
    if attack ~= nil then Foe.attack = attack end
    local run = bool(first(pcall(UnitPlayerControlled, "target")))
    if run ~= nil then Foe.run = run end
    local class = plain(second(pcall(UnitClass, "target")))
    if type(class) == "string" then Foe.class = class end
    local power = num(first(pcall(UnitPowerType, "target")))
    if power then
        local old = Foe.power
        Foe.power = power
        if old and old ~= power then shifted(now) end
    end
    Foe.enemy = (Foe.player == true and Foe.attack == true)
    Foe.pet = (Foe.player == false and Foe.run == true)
    Foe.pvp = Foe.enemy and Press.db.pvpMode ~= "off"
    if not Foe.pvp then
        Foe.tip = nil
    elseif fresh or not was then

        Foe.tip = tipFor(Foe.class)
        Foe.tipUntil = now + TIP_SECONDS
    end
end

function Foe.Tip(now)
    if Foe.pvp and Foe.tip and now < Foe.tipUntil then return Foe.tip end
    return nil
end

function Foe.Report(now)
    if not Foe.enemy then
        return string.format("pvp: off (%s; setting %s)", Foe.pet and "target is a pet" or "target is not an enemy player",
            tostring(Press.db.pvpMode or "auto"))
    end
    local shift = (Foe.shiftAt > 0) and string.format("%.1fs ago", now - Foe.shiftAt) or "no"
    return string.format("pvp: %s  class=%s  power kind=%s  changed form: %s  tip=%s", Foe.pvp and "ON" or "off (your setting)",
        tostring(Foe.class or "?"), tostring(Foe.power or "?"), shift, tostring(Foe.Tip(now) or "-"))
end

Press.On("PLAYER_TARGET_CHANGED", function() Foe.fresh = true end)
