-- Press This: an enemy near you starts a cast you can interrupt.
local ADDON, Press = ...
local Safe = Press.Safe
local bool, plain, isSecret = Safe.bool, Safe.plain, Safe.isSecret

local Kick = { casts = {}, pick = nil, log = {}, key = nil, needStance = false, keyWhy = "not started", serial = 0 }
Press.Kick = Kick
local EVERY = 0.1
local LOG = 8
local OFF_HAND = 17

local function shield()
    if not GetInventoryItemID then return nil end
    local id = GetInventoryItemID("player", OFF_HAND)
    if isSecret(id) then return nil end
    if not id then return false end
    local info = C_Item and C_Item.GetItemInfoInstant
    if not info then return nil end
    local where = plain((select(4, info(id))))
    if type(where) ~= "string" then return nil end
    return where == "INVTYPE_SHIELD"
end
Kick.Shield = shield

function Kick.Interrupt()
    local kit = Press.Registry.Kit()
    local list = kit and kit.interrupts
    if not list then return nil, false, "no interrupt for this class" end
    local stance = Press.Casts.Stance()
    local other, why
    for i = 1, #list do
        local key = list[i]
        local a = kit.abilities[key]
        if not Press.Spells.known[key] then
            why = why or (a.pet and "no pet with an interrupt is out" or "interrupt not learned")
        elseif a.needShield and shield() == false then
            why = "no shield on"
        elseif a.stance and stance and not a.stance[stance] then
            other = other or key
        else
            return key, false
        end
    end
    if other then return other, true end
    return nil, false, why or "interrupt not learned"
end

local function watched(unit)
    return unit == "target" or Press.Enemies.plates[unit] or false
end

local probe = { bar = nil, cast = nil, stage = 0, frames = 0, moved = false }
Kick.probe = probe
local function makeProbe()
    local bar = CreateFrame("StatusBar", nil, UIParent)
    bar:SetSize(40, 4)
    bar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    bar:SetAlpha(0)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetMinMaxValues(-1, 1)
    bar:SetValue(0)
    local pin = CreateFrame("Frame", nil, bar)
    local fill = bar:GetStatusBarTexture()
    pin:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    pin:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    pin:SetScript("OnSizeChanged", function() if probe.stage == 2 then probe.moved = true end end)
    probe.bar = bar
    bar:SetScript("OnUpdate", function()
        local c = probe.cast
        if not c or probe.stage == 0 then return end
        probe.frames = probe.frames + 1
        if probe.stage == 1 and probe.frames >= 2 then
            local ok, v = pcall(C_CurveUtil.EvaluateColorValueFromBoolean, c.notInt, 0, 1)
            if not ok or not pcall(bar.SetValue, bar, v) then probe.stage, probe.cast = 0, nil return end
            probe.stage, probe.frames, probe.moved = 2, 0, false
        elseif probe.stage == 2 and probe.frames >= 3 then
            c.sure = probe.moved
            probe.stage, probe.cast = 0, nil
            pcall(bar.SetValue, bar, 0)
        end
    end)
end
function Kick.Probe(c)
    if not (c and C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean) then return end
    if probe.cast == c then return end
    if not probe.bar then makeProbe() end
    probe.cast, probe.stage, probe.frames, probe.moved = c, 1, 0, false
    probe.bar:SetValue(0)
end

local function read(unit)
    if UnitCastingInfo then
        local name, _, tex, startMs, endMs, _, _, notInt = UnitCastingInfo(unit)
        if isSecret(name) or name ~= nil then return true, false, tex, notInt, startMs, endMs end
    end
    if UnitChannelInfo then
        local name, _, tex, startMs, endMs, _, notInt = UnitChannelInfo(unit)
        if isSecret(name) or name ~= nil then return true, true, tex, notInt, startMs, endMs end
    end
    return false
end

local function note(c, show, why, now)
    local log = Kick.log
    log[#log + 1] = { at = now, unit = c.unit, show = show, why = why }
    while #log > LOG do table.remove(log, 1) end
end

local function drop(unit)
    Kick.casts[unit] = nil
end

local function track(unit, now, fresh)
    local casting, channel, tex, notInt, startMs, endMs = read(unit)
    if not casting then
        drop(unit)
        return nil
    end
    local c = Kick.casts[unit]
    if not c or fresh or c.channel ~= channel then
        Kick.serial = Kick.serial + 1
        c = { unit = unit, id = Kick.serial, since = now, told = nil, why = nil }
        Kick.casts[unit] = c
    end
    c.channel, c.tex, c.notInt, c.startMs, c.endMs = channel, tex, notInt, startMs, endMs
    return c
end

local function kickable(c)
    if c.told ~= nil then return c.told end
    if isSecret(c.notInt) then return "hidden" end
    if c.notInt then return false end
    return true
end

local function curve()
    return (C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean) and true or false
end

local function near(unit)
    local ask = C_Spell and C_Spell.IsSpellInRange
    if not ask then return nil end
    local kit = Press.Registry.Kit()
    local a = Kick.key and kit and kit.abilities[Kick.key]
    local id = a and not a.pet and Press.Spells.id[Kick.key]
    local r
    if id then r = bool(ask(id, unit)) end
    if r == nil then
        local other = Press.Enemies.RangeSpell()
        if other then r = bool(ask(other, unit)) end
    end
    return r
end

local function verdict(c)
    local unit = c.unit
    local mine = (unit == "target")
    if not Press.db.on then return false, "off" end
    if Press.db.kick == false then return false, "kick alert is off" end
    if not Kick.key then return false, Kick.keyWhy end
    if bool(UnitAffectingCombat("player")) ~= true then return false, "you are not in a fight" end
    if bool(UnitExists(unit)) == false then return false, "gone" end
    local can, dead = bool(UnitCanAttack("player", unit)), bool(UnitIsDead(unit))
    if can == false then return false, "not an enemy" end
    if dead == true then return false, "dead" end
    if can == nil and not mine then return false, "enemy or not: the game will not say" end
    local fighting = bool(UnitAffectingCombat(unit))
    if fighting == false then return false, "it is not in a fight" end
    if fighting == nil and not mine then return false, "in a fight or not: the game will not say" end
    local reach = near(unit)
    if reach == false then return false, "too far away" end
    if reach == nil and not mine then return false, "in reach or not: the game will not say" end
    local k = kickable(c)
    if k == false then return false, "cannot be interrupted" end
    if k == "hidden" then
        if curve() then return true, "hidden if it can be interrupted: the game fades the icon itself", "curve" end
        return true, "hidden if it can be interrupted: shown with a ?", "ask"
    end
    return true, "can be interrupted", "plain"
end

local function rank(c)
    return ((c.style == "plain") and 0 or 4) + ((c.unit == "target") and 0 or 2)
end

function Kick.Evaluate(now)
    now = now or GetTime()
    Kick.key, Kick.needStance, Kick.keyWhy = Kick.Interrupt()
    local best
    for unit in pairs(Kick.casts) do
        local c = track(unit, now)
        if c then
            local show, why, style = verdict(c)
            if c.why ~= why then
                c.why = why
                if why ~= "not an enemy" then note(c, show, why, now) end
            end
            c.show, c.style = show, style
            if show then
                if not best or rank(c) < rank(best) or (rank(c) == rank(best) and c.since < best.since) then best = c end
            end
        end
    end
    Kick.pick = best
    Press.Emit("PRESS_KICK", best)
    return best
end

local frame = CreateFrame("Frame")
Kick.frame = frame
local START = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true }
local TOLD = { UNIT_SPELLCAST_INTERRUPTIBLE = true, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = false }
for _, event in ipairs({
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_UPDATE",
}) do
    pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event, unit)
    if not Press.ready then return end
    unit = plain(unit)
    if type(unit) ~= "string" or not watched(unit) then return end
    local now = GetTime()

    local c = track(unit, now, START[event])
    if c and TOLD[event] ~= nil then c.told = TOLD[event] end
    Kick.Evaluate(now)
end)

frame:SetScript("OnUpdate", function(_, elapsed)
    if not Press.ready then return end
    if not Kick.pick and next(Kick.casts) == nil then return end
    Kick.tick = (Kick.tick or 0) + elapsed
    if Kick.tick < EVERY then return end
    Kick.tick = 0
    Kick.Evaluate(GetTime())
end)

local function look(unit)
    if not Press.ready then return end
    local now = GetTime()
    drop(unit)
    track(unit, now)
    Kick.Evaluate(now)
end

Press.On("PLAYER_TARGET_CHANGED", function() look("target") end)
Press.On("NAME_PLATE_UNIT_ADDED", function(_, token)
    token = plain(token)
    if type(token) == "string" then look(token) end
end)
Press.On("NAME_PLATE_UNIT_REMOVED", function(_, token)
    token = plain(token)
    if type(token) ~= "string" or not Press.ready then return end
    drop(token)
    Kick.Evaluate(GetTime())
end)
local function again() if Press.ready then Kick.Evaluate(GetTime()) end end
Press.On("PLAYER_REGEN_DISABLED", again)
Press.On("PLAYER_REGEN_ENABLED", again)
Press.On("PRESS_SETTINGS", again)
Press.On("PRESS_SPELLS", again)
Press.On("PRESS_READY", function()
    look("target")
end)

function Kick.Report(now)
    now = now or GetTime()
    local out = {}
    local key = Kick.Interrupt()
    if key then
        local left = Press.Cooldowns.Read(key, now, (Press.Registry.Kit() or {}).gcd or 1.5) - now
        out[#out + 1] = string.format("kick: %s  %s%s  alert=%s sound=%s", key,
            (left > 0) and string.format("on cooldown %.1f", left) or "ready",
            Kick.needStance and "  (other stance)" or "", (Press.db.kick == false) and "off" or "on",
            (Press.db.kickSound == false) and "off" or "on")
    else
        out[#out + 1] = "kick: no button (" .. tostring(select(3, Kick.Interrupt())) .. ")"
    end
    local c = Kick.pick
    out[#out + 1] = "kick shown: " .. (c and (c.unit .. " (" .. tostring(c.why) .. ")") or "-")
    local casting = {}
    for unit, cast in pairs(Kick.casts) do
        casting[#casting + 1] = string.format("%s %s: %s", unit, cast.show and "SHOWN" or "not shown", tostring(cast.why))
    end
    table.sort(casting)
    out[#out + 1] = "casting now: " .. ((#casting > 0) and table.concat(casting, "; ") or "-")
    for i = #Kick.log, 1, -1 do
        local row = Kick.log[i]
        out[#out + 1] = string.format("  %.1fs ago  %s  %s: %s", now - row.at, row.unit, row.show and "SHOWN" or "not shown", row.why)
    end
    return out
end
