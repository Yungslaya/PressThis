-- Press This: what to press now, and what comes after it.
local ADDON, Press = ...

local Forecast = {}
Press.Forecast = Forecast
local LOOK = 15.0           -- seconds to look ahead when nothing is ready
local KEEP = 25             -- rage you may lose when you change stance: count on this much at most
local INCOME = 10           -- rage expected from your weapon swings before the next press

function Forecast.Run(list, s, out)
    for i = 1, #out do out[i].key = nil end
    local key, wait, index = Press.Picker.First(list, s, 1.0)
    local short
    if not key then
        local w = 1.5
        while not key and w <= LOOK + 0.001 do
            key, wait, index = Press.Picker.First(list, s, w)
            w = w + 0.5
        end
        if not key and s.rageKnown then
            key, wait, index, short = Press.Picker.First(list, s, LOOK, nil, true)
        end
    end
    local row = out[1]
    row.key, row.wait, row.index, row.short = key, wait or 0, index, short or nil
    row.at = s.now + (wait or 0)
    return key and 1 or 0
end

-- The state just after `key` is pressed. Only what we know for sure changes, plus a little rage.
local later
function Forecast.After(s, key, wait)
    later = later or Press.State.New()
    local n = Press.State.Clone(s, later)
    local kit = Press.Registry.Kit()
    local a = kit.abilities[key]
    local at = s.now + (wait or 0)
    local cast = s.castTime(key)
    n.now = at + (a.gcd and math.max(kit.gcd, cast) or 0.1)
    n.gcdEnds, n.casting, n.castEnds = n.now, false, 0
    if s.rageKnown then
        local rage = s.rage - (s.cost[key] or 0) + (a.gain or 0)
        if s.queued and s.queued ~= key then rage = rage - (s.cost[s.queued] or 0) end      -- the swing on its way
        if key == "execute" then rage = 0 end
        if a.setsStance then rage = math.min(rage, KEEP) end
        if a.gcd and s.combat and s.melee == true then rage = rage + INCOME end
        n.rage = math.max(0, math.min(rage, s.powerMax > 0 and s.powerMax or 100))
    end
    if (Press.Spells.cd[key] or 0) > 0 then n.cd[key] = at + Press.Spells.cd[key] end
    if a.nextSwing then n.queued = key end
    if a.buff then n.buff[a.buff[1]] = at + a.buff[2] end
    if a.debuff then
        local name = a.debuff[1]
        local up = (s.debuff[name] or 0) > at
        n.debuff[name] = at + Press.Auras.DebuffLength(a, Press.Spells.id[key])
        n.stack[name] = math.min((up and s.stack[name] or 0) + 1, a.debuff.stacks or 1)
    end
    if a.proc and a.proc ~= "execute" then n.proc[a.proc] = 0 end
    if a.setsStance then n.stance = a.setsStance end
    if key == "charge" or key == "intercept" then
        n.combat, n.melee = true, true
        n.range.charge, n.range.intercept = false, false
        if key == "charge" then n.stance = "battle" end
    end
    return n
end

-- The NEXT key. Nothing is shown when we would only be guessing (rage not known, or still waiting for rage).
function Forecast.Next(lists, s, out, pull)
    local row, first = out[2], out[1]
    row.key, row.index = nil, nil
    if Press.db.next == false or not first.key or first.short or not s.rageKnown then return end
    local n = Forecast.After(s, first.key, first.wait)
    local key, wait, index
    local list = lists.main
    if pull and not n.combat then
        list = lists.pull
        key, wait, index = Press.Picker.First(list, n, 0)
    end
    if not key then
        list = lists.main
        local w = 0.5
        while not key and w <= 3.5 do
            key, wait, index = Press.Picker.First(list, n, w)
            w = w + 1.0
        end
    end
    row.key, row.wait, row.index = key, wait or 0, index
    row.word = key and list[index].word or nil
end
