-- Press This: walks a list and returns the first button that fits.
local ADDON, Press = ...

local Picker = { whenErrors = {} }
Press.Picker = Picker

Picker.WORDS = {
    level = "wrong level", unknown = "not learned", toggle = "cooldowns off", stance = "wrong stance",
    proc = "not lit", cooldown = "on cooldown", rage = "not enough rage", when = "not needed now",
    unusable = "cannot be used now", busy = "already doing it",
    never = "you turned it off", elite = "elite only (your choice)", defensive = "defensives off",
}

local function fits(stances, stance)
    if not stances or stance == nil then return true end
    return stances[stance] == true
end

local function callWhen(line, s)
    local ok, result = pcall(line.when, s)
    if ok then return result and true or false end
    local id = tostring(line[1])
    if not Picker.whenErrors[id] then
        Picker.whenErrors[id] = tostring(result)
    end
    return false
end

function Picker.First(list, s, waitWindow, trace, softRage)
    if not list then return nil end
    local kit = Press.Registry.Kit()
    local abilities = kit.abilities
    waitWindow = waitWindow or 1.0
    local pick, pickWait, pickIndex, pickShort = nil, nil, nil, nil
    softRage = softRage and not trace
    local stop = false
    for i = 1, #list do
        local line = list[i]
        local key = line[1]
        local a = abilities[key]
        local use = s.use[key]
        local why, detail = nil, nil
        if (line.min and s.level < line.min) or (line.max and s.level > line.max) then
            why = "level"
        elseif not a or not s.known[key] then
            why = "unknown"
        elseif use == "never" then
            why = "never"
        elseif a.tag == "cooldown" and use == "elite" and not (s.elite or s.pvp) then
            why = "elite"
        elseif a.tag == "cooldown" and use ~= "always" and not s.toggle.cooldowns then
            why = "toggle"
        elseif a.tag == "defensive" and not s.toggle.defensives then
            why = "defensive"
        elseif not line.anyStance and not fits(a.stance, s.stance) then
            why = "stance"
        elseif a.proc and not s.lit(a.proc) then
            why = "proc"
        elseif a.needUsable and s.usable[key] ~= true then
            why = "unusable"
        else

            local wait = (s.cd[key] or 0) - s.now
            if wait < 0 then wait = 0 end
            local over = wait

            if a.gcd or a.autoRepeat then
                local gcd = s.gcdEnds - s.now
                if gcd < 0 then gcd = 0 end
                if gcd > wait then wait = gcd end
                over = wait - gcd
            end
            if over > waitWindow + 0.0001 then
                why, detail = "cooldown", wait
            elseif not softRage and not line.free and not s.canAfford(key, s.rps * wait) then
                why, detail = "rage", s.cost[key]
            elseif line.when and not callWhen(line, s) then
                why = "when"
            elseif a.autoRepeat and (s.queued == key or s.isQueued(key)) then

                why, stop = "busy", true
                if not trace then return pick, pickWait, pickIndex end
            else

                if s.channeling == key and s.channelEnds - s.now > wait then wait = s.channelEnds - s.now end
                if not pick and not stop then
                    pick, pickWait, pickIndex = key, wait, i
                    pickShort = softRage and not s.canAfford(key, s.rps * wait) or nil
                end
                if trace then trace[#trace + 1] = { key = key, verdict = (pickIndex == i) and "PICK" or "ok", detail = wait } end
                if not trace then return pick, pickWait, pickIndex, pickShort end
            end
        end
        if why and trace then trace[#trace + 1] = { key = key, verdict = "SKIP", why = why, detail = detail } end
    end
    return pick, pickWait, pickIndex, pickShort
end
