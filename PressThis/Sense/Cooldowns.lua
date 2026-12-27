-- Press This: when each button is ready again.
local ADDON, Press = ...
local Safe = Press.Safe
local num, bool, field, plain = Safe.num, Safe.bool, Safe.field, Safe.plain

local Cooldowns = { readyAt = {}, src = {}, busySince = {}, groups = {} }
Press.Cooldowns = Cooldowns
local EXTRA = 0.3
local LONG = 2.0

Press.On("PRESS_CAST", function(_, key, now)
    local cd = Press.Spells.cd[key]
    if cd and cd > 0 then
        Cooldowns.readyAt[key] = now + cd
        Cooldowns.src[key] = "timer"
        Cooldowns.busySince[key] = nil
    end
    local kit = Press.Registry.Kit()
    local a = kit and kit.abilities[key]
    local group = a and a.cdGroup and Cooldowns.groups[a.cdGroup]
    if group and cd and cd > 0 then
        for i = 1, #group do
            local other = group[i]
            if other ~= key and Press.Spells.known[other] then
                Cooldowns.readyAt[other] = now + cd
                Cooldowns.src[other] = "timer"
                Cooldowns.busySince[other] = nil
            end
        end
    end
end)

Press.OnStart(function()
    local kit = Press.Registry.Kit()
    if not kit then return end
    for key, a in pairs(kit.abilities) do
        if a.cdGroup then
            local group = Cooldowns.groups[a.cdGroup] or {}
            Cooldowns.groups[a.cdGroup] = group
            group[#group + 1] = key
        end
    end
end)

function Cooldowns.Read(key, now, gcdLen)
    local id = Press.Spells.id[key]
    if not id then return 0 end
    local at = Cooldowns.readyAt[key] or 0
    local info = C_Spell and C_Spell.GetSpellCooldown and plain(C_Spell.GetSpellCooldown(id))
    local start, dur = num(field(info, "startTime")), num(field(info, "duration"))
    if start and dur then
        if dur > gcdLen + 0.05 then
            at = start + dur
            Cooldowns.src[key] = "game"
            Press.Spells.LearnCooldown(key, dur)
        else
            at = 0
            Cooldowns.src[key] = "game"
        end
    else
        local active, onGcd = bool(field(info, "isActive")), bool(field(info, "isOnGCD"))
        if active == false or (active == true and onGcd == true and at <= now) then
            at = 0
            Cooldowns.src[key] = "flag ready"
            Cooldowns.busySince[key] = nil
        elseif active == true and onGcd ~= true then
            if at <= now then

                local since = Cooldowns.busySince[key] or now
                Cooldowns.busySince[key] = since
                at = now + ((now - since > 1.0) and LONG or EXTRA)
            end
            Cooldowns.src[key] = "flag busy"
        else
            Cooldowns.src[key] = "timer"
        end
    end
    if at <= now then at = 0 end
    Cooldowns.readyAt[key] = at
    return at
end
