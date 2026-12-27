-- Press This: which buttons you know, what they cost, their cooldowns, and which spec fits.
local ADDON, Press = ...
local Safe = Press.Safe
local num, bool, field = Safe.num, Safe.bool, Safe.field

local Spells = {
    id = {},
    known = {},
    cost = {},
    costSrc = {},
    cd = {},
    cdSrc = {},
    cast = {},
    keyOf = {},
    talent = {},
    iconOf = {},
    spec = nil, specWhy = "not started",
}
Press.Spells = Spells

local function knows(id, pet)
    if pet then
        if IsSpellKnown then return bool(IsSpellKnown(id, true)) == true end
        return false
    end
    local fn = IsPlayerSpell or IsSpellKnown
    if not fn then return false end
    return bool(fn(id)) == true
end

local function gameCost(id, powerType)
    if not (C_Spell and C_Spell.GetSpellPowerCost) then return nil end
    local list = Safe.plain(C_Spell.GetSpellPowerCost(id))
    if type(list) ~= "table" then return nil end
    for i = 1, #list do
        local row = list[i]
        local kind = field(row, "type")
        if kind == powerType then return num(field(row, "cost")) end
    end
    return nil
end

local function gameCooldown(id)
    if not GetSpellBaseCooldown then return nil end
    local ms = num(GetSpellBaseCooldown(id))
    if ms and ms > 0 then return ms / 1000 end
    return nil
end

local function gameCast(id)
    if not (C_Spell and C_Spell.GetSpellInfo) then return nil end
    local ms = num(field(Safe.plain(C_Spell.GetSpellInfo(id)), "castTime"))
    if ms and ms >= 0 then return ms / 1000 end
    return nil
end

local function procButton(kit, key)
    for _, def in pairs(kit.procs) do
        if def.instant and def.keys then
            for i = 1, #def.keys do
                if def.keys[i] == key then return true end
            end
        end
    end
    return false
end

function Spells.Refresh()
    local kit = Press.Registry.Kit()
    if not kit then
        Spells.spec, Spells.specWhy = nil, "No list for this class yet"
        return
    end
    local learned = Press.db.learned.cd
    for key, a in pairs(kit.abilities) do
        local best, rank = nil, nil
        for i = #a.ids, 1, -1 do
            if knows(a.ids[i], a.pet) then best, rank = a.ids[i], i break end
        end
        Spells.id[key] = best
        Spells.known[key] = best and true or nil
        if best then

            local cast = gameCast(best)
            local procOn = cast == 0 and (a.cast or 0) > 0 and procButton(kit, key)
            if procOn then cast = nil end
            local cost = (not procOn) and gameCost(best, kit.powerType) or nil
            if cost then
                Spells.cost[key], Spells.costSrc[key] = cost, "game"
            elseif Spells.cost[key] == nil then

                Spells.cost[key], Spells.costSrc[key] = (a.costs and a.costs[rank]) or a.cost, "kit"
            end
            local cd, src = a.cd, "kit"
            local base = gameCooldown(best)

            if base and base > 0 then cd, src = base, "game" end
            if a.cdTalent and Spells.talent[a.cdTalent[1]] then cd = cd + a.cdTalent[2] end
            if learned[key] then cd, src = learned[key], "learned" end
            Spells.cd[key], Spells.cdSrc[key] = cd, src
            if cast then
                Spells.cast[key] = cast
            elseif Spells.cast[key] == nil then
                Spells.cast[key] = (a.casts and a.casts[rank]) or a.cast or 0
            end
        else
            Spells.cost[key], Spells.cd[key], Spells.cast[key] = nil, nil, nil
        end
    end

    if not (InCombatLockdown and InCombatLockdown()) then
        for key in pairs(Spells.known) do Spells.Icon(key) end
    end
end

function Spells.RefreshTalents()
    local kit = Press.Registry.Kit()
    if not kit then return end
    for key, id in pairs(kit.talents) do
        Spells.talent[key] = knows(id) or nil
    end
end

function Spells.PickSpec()
    local old = Spells.spec
    local spec, why = Press.Registry.Detect(Spells.known, Spells.talent, Press.Char().spec)
    Spells.spec, Spells.specWhy = spec, why
    if spec ~= old then Press.Emit("PRESS_SPEC", spec) end
end

function Spells.All()
    Spells.RefreshTalents()
    Spells.Refresh()
    Spells.PickSpec()
    Press.Emit("PRESS_SPELLS")
end

function Spells.LearnCooldown(key, seconds)
    if seconds < 2 then return end
    seconds = math.floor(seconds * 10 + 0.5) / 10
    if Spells.cd[key] == seconds then return end
    Press.db.learned.cd[key] = seconds
    Spells.cd[key], Spells.cdSrc[key] = seconds, "learned"
end

function Spells.Name(key)
    local id = Spells.id[key]
    local kit = Press.Registry.Kit()
    if not id and kit and kit.abilities[key] then id = kit.abilities[key].ids[1] end
    local name = id and C_Spell and C_Spell.GetSpellName and Safe.plain(C_Spell.GetSpellName(id))
    if type(name) == "string" then return name end
    return (key:gsub("_", " "))
end

function Spells.Icon(key)
    local id = Spells.id[key]
    local kit = Press.Registry.Kit()
    if not id and kit and kit.abilities[key] then id = kit.abilities[key].ids[1] end
    if id and C_Spell and C_Spell.GetSpellTexture then
        local tex = C_Spell.GetSpellTexture(id)
        if Safe.isSecret(tex) then

            return Spells.iconOf[id] or 134400
        end
        if tex then
            Spells.iconOf[id] = tex
            return tex
        end
    end
    return 134400
end

Press.OnStart(function()
    local kit = Press.Registry.Kit()
    if kit then
        for key, a in pairs(kit.abilities) do
            for i = 1, #a.ids do Spells.keyOf[a.ids[i]] = key end
        end
    end
    Spells.All()
end)
Press.On("SPELLS_CHANGED", function() if Press.ready then Spells.All() end end)
Press.On("ACTIVE_TALENT_GROUP_CHANGED", function() if Press.ready then Spells.All() end end)
Press.On("PLAYER_LEVEL_UP", function() if Press.ready then Spells.All() end end)
Press.On("PLAYER_REGEN_ENABLED", function() if Press.ready then Spells.Refresh() end end)

Press.On("UNIT_PET", function()
    if not Press.ready then return end
    Spells.Refresh()
    Press.Emit("PRESS_SPELLS")
end, "player")
