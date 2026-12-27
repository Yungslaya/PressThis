-- Press This: how many enemies are in reach, and whether your target is elite.
local ADDON, Press = ...
local Safe = Press.Safe
local bool, plain = Safe.bool, Safe.plain

local Enemies = { plates = {}, count = 1, elite = false, hasTarget = false, sure = false, rangeKey = nil, src = "none" }
Press.Enemies = Enemies
local ELITE = { elite = true, rareelite = true, worldboss = true }

local function rangeSpell()
    local kit = Press.Registry.Kit()
    if not (kit and kit.rangeKeys) then return nil end
    for _, key in ipairs(kit.rangeKeys) do
        local id = Press.Spells.id[key]
        if id then return id end
    end
    return nil
end

Enemies.RangeSpell = rangeSpell

local function hostile(unit)
    if bool(UnitExists(unit)) ~= true then return bool(UnitExists(unit)) end
    local can, dead = bool(UnitCanAttack("player", unit)), bool(UnitIsDead(unit))
    if can == false or dead == true then return false end
    if can == nil or dead == nil then return nil end
    return true
end

function Enemies.Read()

    local exists = bool(UnitExists("target"))
    local h = hostile("target")

    Enemies.hasTarget = (h == true) or (h == nil and exists ~= false)

    Enemies.sure = (h == true)
    if not Enemies.hasTarget then Enemies.elite = false end

    local n, unknown = 0, 0
    local id = rangeSpell()
    for token in pairs(Enemies.plates) do
        local ok = hostile(token)
        if ok == true then
            local fighting = bool(UnitAffectingCombat(token))
            local reach = true
            if id and C_Spell and C_Spell.IsSpellInRange then reach = bool(C_Spell.IsSpellInRange(id, token)) end
            if fighting == true and reach == true then
                n = n + 1
            elseif fighting == nil or reach == nil then
                unknown = unknown + 1
            end
        elseif ok == nil then
            unknown = unknown + 1
        end
    end
    Enemies.src = (unknown > 0) and "plates, some hidden" or "plates"
    if n < 1 and Enemies.hasTarget then n = 1 end
    local old = Enemies.count
    Enemies.count = n
    if old ~= n then Press.Emit("PRESS_ENEMIES", n) end
end

local function readElite()
    local class = UnitClassification and plain(UnitClassification("target"))
    if type(class) == "string" then Enemies.elite = ELITE[class] or false end

    local kind = UnitCreatureType and plain(UnitCreatureType("target"))
    if type(kind) == "string" then Enemies.kind = kind end
end

Press.On("NAME_PLATE_UNIT_ADDED", function(_, token)
    token = plain(token)
    if token then Enemies.plates[token] = true end
end)
Press.On("NAME_PLATE_UNIT_REMOVED", function(_, token)
    token = plain(token)
    if token then Enemies.plates[token] = nil end
end)
Press.On("PLAYER_TARGET_CHANGED", function()
    Enemies.elite = false
    Enemies.kind = nil
    readElite()
end)

Press.On("PLAYER_REGEN_DISABLED", function()
    if Enemies.told or not Press.Spells.spec then return end
    local getter = (C_CVar and C_CVar.GetCVar) or GetCVar
    local v = getter and plain(getter("nameplateShowEnemies"))
    if v == "0" then
        Enemies.told = true
        Press.Print("Turn on enemy nameplates (V) so packs are counted.")
    end
end)

Press.OnStart(function()
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local list = plain(C_NamePlate.GetNamePlates())
        if type(list) == "table" then
            for i = 1, #list do
                local token = Safe.field(list[i], "namePlateUnitToken")
                if type(token) == "string" then Enemies.plates[token] = true end
            end
        end
    end
    readElite()
end)
