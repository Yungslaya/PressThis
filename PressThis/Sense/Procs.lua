-- Press This: buttons that light up: Overpower, Revenge, Execute, Victory Rush.
local ADDON, Press = ...
local Safe = Press.Safe
local num, bool, plain, field = Safe.num, Safe.bool, Safe.plain, Safe.field

local Procs = { ends = {}, src = {}, opened = {}, glow = {}, raw = {}, execute = false, abilityOf = {}, procOf = {}, lastHit = 0,
    keysOf = {}, free = {}, freeAsk = {} }
Press.Procs = Procs
local PAIR = 0.4
local KEEP = 0.3
local SETTLE = 0.5

function Procs.Usable(key)
    local id = Press.Spells.id[key]
    if not (id and C_Spell and C_Spell.IsSpellUsable) then return nil, nil end
    local usable, short = C_Spell.IsSpellUsable(id)
    return bool(usable), bool(short)
end

local function glowing(name, def, key, now)
    local since = Procs.glow[name]
    if since and now - since >= (def.window or 20) then
        Procs.glow[name], since = nil, nil
    end
    local id = key and Press.Spells.id[key]
    local ask = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
    if id and ask and bool(ask(id)) == true then return true end
    local keys = ask and Procs.keysOf[name]
    if keys then
        for i = 1, #keys do
            local other = Press.Spells.id[keys[i]]
            if other and other ~= id and bool(ask(other)) == true then return true end
        end
    end
    return since ~= nil
end

local function firstKnown(name, fallback)
    local keys = Procs.keysOf[name]
    if keys then
        for i = 1, #keys do
            if Press.Spells.known[keys[i]] then return keys[i] end
        end
    end
    return fallback
end

local function instantNow(name, def, key, now)
    if Procs.freeAsk[name] ~= false then
        Procs.freeAsk[name] = false
        local kit = Press.Registry.Kit()
        local a, id = kit.abilities[key], Press.Spells.id[key]
        local zero = false
        if id and a and (a.cast or 0) > 0 and C_Spell and C_Spell.GetSpellInfo then
            zero = num(field(plain(C_Spell.GetSpellInfo(id)), "castTime")) == 0
        end
        if zero then
            Procs.free[name] = Procs.free[name] or now
        else
            Procs.free[name] = nil
        end
    end
    local since = Procs.free[name]
    if since and now - since >= (def.window or 20) then
        Procs.free[name], since = nil, nil
    end
    return since ~= nil
end

local function remember(name, usable, short, glow)
    local raw = Procs.raw[name]
    if not raw then
        raw = {}
        Procs.raw[name] = raw
    end
    raw.usable, raw.short, raw.glow = usable, short, glow
end

function Procs.Read(now, stance, targetBand)
    local kit = Press.Registry.Kit()
    if not kit then return end
    for name, def in pairs(kit.procs) do
        local key = firstKnown(name, Procs.abilityOf[name])
        local known = key and Press.Spells.known[key]
        local usable, short = nil, nil
        if known then usable, short = Procs.Usable(key) end
        local stanceOk = (not def.stance) or stance == nil or stance == def.stance
        local glow = known and glowing(name, def, key, now) or false
        remember(name, usable, short, glow)
        if def.by == "execute" then
            local on = false
            if targetBand.known and targetBand.hi <= def.pct then on = true end
            if usable == true or (usable == false and short == true) then on = true end
            if not Press.Enemies.hasTarget then on = false end
            Procs.execute = on
        elseif not known then
            Procs.ends[name] = 0
        elseif def.by == "dodge" then
            local ends = Procs.ends[name] or 0
            if stanceOk and usable == true then
                if ends < now + KEEP then ends = now + KEEP end
                Procs.src[name] = "usable"
            elseif stanceOk and stance ~= nil and usable == false and short ~= true and ends > now
                and now - (Procs.opened[name] or 0) > SETTLE then
                ends = 0
                Procs.glow[name] = nil
                Procs.src[name] = "game said no"
            end
            Procs.ends[name] = ends
        elseif def.by == "usable" then
            local ends = 0
            if usable == true or (usable == false and short == true) then
                ends = now + KEEP
                Procs.src[name] = "usable"
            elseif usable == false then

                if glow and now - (Procs.glow[name] or 0) <= SETTLE then
                    ends = now + KEEP
                    Procs.src[name] = "glow"
                else
                    Procs.glow[name] = nil
                    if Procs.src[name] ~= "used" then Procs.src[name] = "game said no" end
                end
            elseif glow then
                ends = now + KEEP
                Procs.src[name] = "glow"
            elseif Procs.src[name] ~= "used" then
                Procs.src[name] = "game will not say"
            end
            Procs.ends[name] = ends
        elseif def.by == "glow" then
            local free = def.instant and instantNow(name, def, key, now) or false
            Procs.ends[name] = (glow or free) and (now + KEEP) or 0
            Procs.src[name] = (glow and "glow") or (free and "cast time 0") or "no glow"
        end
    end
end

local function open(name, now, src)
    local kit = Press.Registry.Kit()
    local def = kit and kit.procs[name]
    if not def then return end
    Procs.ends[name] = now + (def.window or 5)
    Procs.opened[name] = now
    Procs.src[name] = src
    Press.Emit("PRESS_PROC", name)
end

Press.On("PRESS_SWING", function(_, now) Procs.lastHit = now end)
Press.On("PRESS_CAST", function(_, key, now)
    local kit = Press.Registry.Kit()
    local a = kit.abilities[key]
    if a.gcd or a.nextSwing then Procs.lastHit = now end
    local name = Procs.procOf[key]
    if name and kit.procs[name].by ~= "execute" then
        Procs.ends[name] = 0
        Procs.glow[name] = nil
        Procs.free[name] = nil
        Procs.freeAsk[name] = true
        Procs.src[name] = "used"
    end
end)

local function askAgain()
    for name in pairs(Procs.freeAsk) do Procs.freeAsk[name] = true end
end
Press.On("UNIT_AURA", function(_, unit) if plain(unit) == "player" then askAgain() end end, "player", "target")
Press.On("PLAYER_REGEN_DISABLED", askAgain)
Press.On("PLAYER_REGEN_ENABLED", askAgain)

Press.On("UNIT_COMBAT", function(_, unit, action)
    if plain(unit) ~= "target" or plain(action) ~= "DODGE" then return end
    local now = GetTime()
    if now - Procs.lastHit > PAIR then return end
    local kit = Press.Registry.Kit()
    if not kit then return end
    for name, def in pairs(kit.procs) do
        if def.by == "dodge" and Procs.abilityOf[name] and Press.Spells.known[Procs.abilityOf[name]] then
            open(name, now, "dodge")
        end
    end
end, "player", "target")

local function glow(_, spellID, on)
    local id = num(spellID)
    local key = id and Press.Spells.keyOf[id]
    local kit = Press.Registry.Kit()
    local name = key and kit and Procs.procOf[key]
    if not name or kit.procs[name].by == "execute" then return end
    if on then
        Procs.glow[name] = GetTime()
        open(name, GetTime(), "glow")
    else
        Procs.glow[name] = nil
        Procs.ends[name] = 0
        Procs.src[name] = "glow went off"
        Press.Emit("PRESS_PROC", name)
    end
end
Press.On("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", function(e, id) glow(e, id, true) end)
Press.On("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", function(e, id) glow(e, id, false) end)

Press.On("PLAYER_TARGET_CHANGED", function()
    local kit = Press.Registry.Kit()
    if not kit then return end
    for name, def in pairs(kit.procs) do
        if def.by == "dodge" then
            Procs.ends[name] = 0
            Procs.glow[name] = nil
        end
    end
end)

Press.OnStart(function()
    local kit = Press.Registry.Kit()
    if not kit then return end
    for key, a in pairs(kit.abilities) do
        if a.proc then Procs.abilityOf[a.proc], Procs.procOf[key] = key, a.proc end
    end
    for name, def in pairs(kit.procs) do
        if def.key and kit.abilities[def.key] then Procs.abilityOf[name], Procs.procOf[def.key] = def.key, name end
        if def.keys then
            local list = {}
            for i = 1, #def.keys do
                local key = def.keys[i]
                if kit.abilities[key] then
                    list[#list + 1] = key
                    Procs.procOf[key] = name
                    Procs.abilityOf[name] = Procs.abilityOf[name] or key
                end
            end
            Procs.keysOf[name] = list
        end
        if def.instant then Procs.freeAsk[name] = true end
        Procs.ends[name] = 0
    end
end)
