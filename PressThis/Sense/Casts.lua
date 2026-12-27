-- Press This: what you just pressed, your stance and the global cooldown.
local ADDON, Press = ...
local Safe = Press.Safe
local num, bool, field, plain = Safe.num, Safe.bool, Safe.field, Safe.plain

local Casts = { last = {}, lastKey = nil, lastAt = 0, gcdEnds = 0, gcdSrc = "none", stanceCast = nil, stanceSrc = "none",
    casting = nil, castEnds = 0, channel = nil, channelEnds = 0 }
Press.Casts = Casts
local LOST = 2.0

local function endTime(ask, guess, now)
    if ask then
        local _, _, _, _, endMs = ask("player")
        endMs = num(endMs)
        if endMs and endMs > 0 then return endMs / 1000 end
    end
    return now + guess
end

local function keyFor(unit, spellID)
    if plain(unit) ~= "player" then return nil end
    local id = num(spellID)
    return id and Press.Spells.keyOf[id] or nil
end

Press.On("UNIT_SPELLCAST_START", function(_, unit, _, spellID)
    local key = keyFor(unit, spellID)
    if not key then return end
    local kit = Press.Registry.Kit()
    local a = kit.abilities[key]
    local now = GetTime()
    Casts.casting = key
    Casts.castEnds = endTime(UnitCastingInfo, Press.Spells.cast[key] or a.cast or 2.5, now)
    if a.gcd then Casts.gcdEnds = now + kit.gcd end
    Press.Emit("PRESS_CASTING", key)
end, "player")

Press.On("UNIT_SPELLCAST_DELAYED", function(_, unit)
    if plain(unit) ~= "player" or not Casts.casting then return end
    local now = GetTime()
    local left = Casts.castEnds - now
    if left < 0 then left = 0 end
    Casts.castEnds = endTime(UnitCastingInfo, left + 0.5, now)
    Press.Emit("PRESS_CASTING", Casts.casting)
end, "player")
local function castOver(_, unit)
    if plain(unit) ~= "player" or not Casts.casting then return end
    Casts.casting, Casts.castEnds = nil, 0
    Press.Emit("PRESS_CASTING")
end
Press.On("UNIT_SPELLCAST_STOP", castOver, "player")
Press.On("UNIT_SPELLCAST_INTERRUPTED", castOver, "player")

local function channelStart(_, unit, _, spellID)
    local key = keyFor(unit, spellID)
    if not key then return end
    local a = Press.Registry.Kit().abilities[key]
    Casts.channel = key
    Casts.channelEnds = endTime(UnitChannelInfo, a.channel or 5, GetTime())
    Press.Emit("PRESS_CASTING", key)
end
Press.On("UNIT_SPELLCAST_CHANNEL_START", channelStart, "player")
Press.On("UNIT_SPELLCAST_CHANNEL_UPDATE", function(e, unit, guid, spellID)
    if Casts.channel then channelStart(e, unit, guid, spellID) end
end, "player")
Press.On("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit)
    if plain(unit) ~= "player" or not Casts.channel then return end
    Casts.channel, Casts.channelEnds = nil, 0
    Press.Emit("PRESS_CASTING")
end, "player")

function Casts.Casting(now)
    local key = Casts.casting
    if not key then return nil, 0 end
    if Casts.castEnds > now then return key, Casts.castEnds end
    if now - Casts.castEnds > LOST then
        Casts.casting, Casts.castEnds = nil, 0
        return nil, 0
    end
    return key, now + 0.1
end

function Casts.Channel(now)
    local key = Casts.channel
    if not key then return nil, 0 end
    if Casts.channelEnds <= now then
        Casts.channel, Casts.channelEnds = nil, 0
        return nil, 0
    end
    return key, Casts.channelEnds
end

Press.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if plain(unit) ~= "player" then return end
    local id = num(spellID)
    local key = id and Press.Spells.keyOf[id]
    if not key then return end
    local kit = Press.Registry.Kit()
    local a = kit.abilities[key]
    local now = GetTime()
    Casts.last[key], Casts.lastKey, Casts.lastAt = now, key, now

    if Casts.casting == key then
        Casts.casting, Casts.castEnds = nil, 0
    elseif a.gcd then
        Casts.gcdEnds = now + kit.gcd
    end
    if a.setsStance then Casts.stanceCast = a.setsStance end
    Press.Emit("PRESS_CAST", key, now, id)
end, "player")

function Casts.IsQueued(key)
    local kit = Press.Registry.Kit()
    local a = kit and kit.abilities[key]
    local id = a and Press.Spells.id[key]
    if not (id and C_Spell and C_Spell.IsCurrentSpell) then return false end
    local cur = bool(C_Spell.IsCurrentSpell(id))
    if cur == true then return true end
    local rep = nil
    if a.autoRepeat and C_Spell.IsAutoRepeatSpell then
        rep = bool(C_Spell.IsAutoRepeatSpell(id))
        if rep == true then return true end
    end
    if cur == nil or (a.autoRepeat and C_Spell.IsAutoRepeatSpell and rep == nil) then return nil end
    return false
end

function Casts.Gcd(now)
    local kit = Press.Registry.Kit()
    local info = kit and C_Spell and C_Spell.GetSpellCooldown and plain(C_Spell.GetSpellCooldown(kit.gcdSpell))
    local start, dur = num(field(info, "startTime")), num(field(info, "duration"))
    if start and dur then
        Casts.gcdEnds = (dur > 0) and (start + dur) or 0
        Casts.gcdSrc = "game"
    else
        local active = bool(field(info, "isActive"))
        if active == false then
            Casts.gcdEnds, Casts.gcdSrc = 0, "flag ready"
        elseif active == true and Casts.gcdEnds <= now then
            Casts.gcdEnds, Casts.gcdSrc = now + 0.1, "flag busy"
        else
            Casts.gcdSrc = "timer"
        end
    end
    if Casts.gcdEnds <= now then Casts.gcdEnds = 0 end
    return Casts.gcdEnds
end

function Casts.Queued()
    local kit = Press.Registry.Kit()
    if not (kit and C_Spell and C_Spell.IsCurrentSpell) then return false end
    for key, a in pairs(kit.abilities) do
        if a.nextSwing or a.autoRepeat then
            local id = Press.Spells.id[key]
            if id and bool(C_Spell.IsCurrentSpell(id)) == true then return key end
            if id and a.autoRepeat and C_Spell.IsAutoRepeatSpell and bool(C_Spell.IsAutoRepeatSpell(id)) == true then
                return key
            end
        end
    end
    return false
end

function Casts.Stance()
    local kit = Press.Registry.Kit()
    if not kit then return nil end
    if GetNumShapeshiftForms and GetShapeshiftFormInfo then

        local n = num(GetNumShapeshiftForms())
        local sawAll = n ~= nil and (n > 0 or kit.forms == true)
        n = n or 0
        for i = 1, n do
            local _, active, _, spellID = GetShapeshiftFormInfo(i)
            active, spellID = bool(active), num(spellID)
            if active == nil or not spellID then sawAll = false end
            if active == true and spellID and kit.stances[spellID] then
                Casts.stanceCast, Casts.stanceSrc = kit.stances[spellID], "game"
                return Casts.stanceCast
            end
        end
        if sawAll then
            Casts.stanceCast, Casts.stanceSrc = nil, "game"
            return nil
        end
    end
    Casts.stanceSrc = Casts.stanceCast and "last cast" or "none"
    return Casts.stanceCast
end
