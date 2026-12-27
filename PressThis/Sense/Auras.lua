-- Press This: buffs on you and your debuffs on enemies.
local ADDON, Press = ...
local Safe = Press.Safe
local num, bool, field, plain = Safe.num, Safe.bool, Safe.field, Safe.plain

local Auras = {
    buff = {},
    buffSrc = {},
    castAt = {},
    targets = {},
    checked = {},
    flock = {},
    plateKey = {},
    dirty = { player = true, target = true },
    last = nil,
}
Press.Auras = Auras
local TAKE_BACK = 0.4
local MISSED = { DODGE = true, PARRY = true, MISS = true, IMMUNE = true, RESIST = true, BLOCK = false }

function Auras.TargetKey()
    local guid = plain(UnitGUID("target"))
    if type(guid) == "string" then return guid end
    for token in pairs(Press.Enemies.plates) do
        if bool(UnitIsUnit("target", token)) == true then return token end
    end
    return "target"
end

local function otherEnemy(unit)
    if bool(UnitExists(unit)) ~= true or bool(UnitIsUnit(unit, "target")) ~= false then return nil end
    if bool(UnitCanAttack("player", unit)) ~= true or bool(UnitIsDead(unit)) ~= false then return nil end
    local plate
    for token in pairs(Press.Enemies.plates) do
        if bool(UnitIsUnit(unit, token)) == true then plate = token break end
    end
    local guid = plain(UnitGUID(unit))
    if type(guid) == "string" then return guid, plate end
    return plate, plate
end

function Auras.Aim(key)
    local e = Press.Keybinds and Press.Keybinds.Find(key)
    local body = e and e.macro and GetMacroBody and plain(GetMacroBody(e.macro))
    if type(body) == "string" then
        body = body:lower()
        if body:find("mod:shift,@focus", 1, true) and IsShiftKeyDown and bool(IsShiftKeyDown()) == true
            and bool(UnitExists("focus")) == true then
            local k, plate = otherEnemy("focus")
            if k then return k, plate, false end
        elseif body:find("@mouseover", 1, true) then
            local k, plate = otherEnemy("mouseover")
            if k then return k, plate, false end
        end
    end
    local tkey = Auras.TargetKey()
    for token in pairs(Press.Enemies.plates) do
        if bool(UnitIsUnit("target", token)) == true then return tkey, token, true end
    end
    return tkey, nil, true
end

Press.On("UNIT_SPELLCAST_START", function(_, unit, _, spellID)
    if plain(unit) ~= "player" then return end
    local id = Safe.num(spellID)
    local key = id and Press.Spells.keyOf[id]
    local a = key and Press.Registry.Kit().abilities[key]
    if not (a and a.debuff) then Auras.aimed = nil return end
    local tkey, plate, isTarget = Auras.Aim(key)
    Auras.aimed = { key = key, tkey = tkey, plate = plate, isTarget = isTarget }
end, "player")

local function entry(targetKey, auraKey, make)
    local t = Auras.targets[targetKey]
    if not t then
        if not make then return nil end
        t = {}
        Auras.targets[targetKey] = t
    end
    local e = t[auraKey]
    if not e and make then
        e = { expires = 0, stacks = 0 }
        t[auraKey] = e
    end
    return e
end

function Auras.DebuffLength(a, id)
    local learned = id and Press.db.learned.debuff[id]
    if learned then return learned end
    local d = a.debuff
    if d.ranks and id then
        for i = 1, #a.ids do
            if a.ids[i] == id then return d.ranks[i] or d[2] end
        end
    end
    return d[2]
end

Press.On("PRESS_CAST", function(_, key, now, id)
    local kit = Press.Registry.Kit()
    local a = kit.abilities[key]
    if type(a.clears) == "table" then
        for _, name in ipairs(a.clears) do
            if not (a.buff and a.buff[1] == name) then
                Auras.buff[name] = 0
                Auras.buffSrc[name] = "used"
            end
        end
    elseif a.clears then
        Auras.buff[a.clears] = 0
        Auras.buffSrc[a.clears] = "used"
    end
    if a.buff then
        local len = Press.db.learned.buff[a.buff[1]] or a.buff[2]
        Auras.buff[a.buff[1]] = now + len
        Auras.buffSrc[a.buff[1]] = "timer"
        Auras.castAt[a.buff[1]] = now
    end

    if a.flock then
        local list = Auras.flock[a.flock[1]]
        if not list then list = {} Auras.flock[a.flock[1]] = list end
        list[#list + 1] = now + a.flock[2]
        while #list > (a.flock[3] or 1) do table.remove(list, 1) end
    end
    local aimed = Auras.aimed
    Auras.aimed = nil
    if a.debuff then
        local tkey, plate, isTarget
        if aimed and aimed.key == key then
            tkey, plate, isTarget = aimed.tkey, aimed.plate, aimed.isTarget
        else
            tkey, plate, isTarget = Auras.Aim(key)
        end
        if isTarget and bool(UnitExists("target")) == false then return end

        if plate then Auras.plateKey[plate] = tkey end
        local e = entry(tkey, a.debuff[1], true)

        Auras.last = isTarget and { e = e, at = now, expires = e.expires, stacks = e.stacks, aura = a.debuff[1],
            tkey = tkey, id = id } or nil
        local stacks = (e.expires > now) and e.stacks or 0
        if a.debuff.stacks then
            stacks = stacks + 1
            if stacks > a.debuff.stacks then stacks = a.debuff.stacks end
        end
        e.expires, e.stacks = now + Auras.DebuffLength(a, id), stacks
    end
end)

local IMMUNE_FIGHT, IMMUNE_PLAYER = 3600, 12
Auras.keyNpc = {}

local function npcOf(guid)
    if type(guid) ~= "string" then return nil end
    local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(npc) end
    return nil
end
Auras.NpcOf = npcOf

local function immuneDb()
    if type(Press.db.immune) ~= "table" then Press.db.immune = {} end
    return Press.db.immune
end

function Auras.ImmuneKind(npc, auraKey)
    local list = npc and immuneDb()[npc]
    return type(list) == "table" and list[auraKey] == true
end

local function forgetImmune(npc, auraKey)
    local db = immuneDb()
    local list = npc and db[npc]
    if type(list) == "table" and list[auraKey] then
        list[auraKey] = nil
        if not next(list) then db[npc] = nil end
    end
end

Press.On("UNIT_COMBAT", function(_, unit, action)
    if plain(unit) ~= "target" then return end
    action = plain(action)
    local last = Auras.last
    if not last or not action or not MISSED[action] then return end
    local now = GetTime()
    if now - last.at <= TAKE_BACK then
        if action == "IMMUNE" and last.aura then
            local npc = Auras.keyNpc[last.tkey] or npcOf(plain(UnitGUID("target")))
            last.e.expires, last.e.stacks, last.e.immune = now + (npc and IMMUNE_FIGHT or IMMUNE_PLAYER), 0, true
            if npc and not Auras.ImmuneKind(npc, last.aura) then
                local db = immuneDb()
                db[npc] = db[npc] or {}
                db[npc][last.aura] = true
                local name = last.id and C_Spell and C_Spell.GetSpellName and plain(C_Spell.GetSpellName(last.id))
                Press.Print("Immune: " .. (type(name) == "string" and name or last.aura)
                    .. " is not asked for on this kind of enemy again. /press immune clear resets it.")
            end
        else
            last.e.expires, last.e.stacks = last.expires, last.stacks
        end
        Press.Emit("PRESS_AURA")
    end
    Auras.last = nil
end, "player", "target")

local function aurasHidden()
    if not (C_Secrets and C_Secrets.ShouldAurasBeSecret) then return false end
    local ok, v = pcall(C_Secrets.ShouldAurasBeSecret)
    return not ok or bool(v) ~= false
end
Auras.Hidden = aurasHidden

local function readPlayer(kit, now, inCombat)
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return end
    if aurasHidden() then return end
    for key, def in pairs(kit.auras) do
        if def.on == "player" then
            local found, hiddenAnswer = false, false
            for i = 1, #def.ids do
                local okD, data = pcall(C_UnitAuras.GetPlayerAuraBySpellID, def.ids[i])
                if not okD or Safe.isSecret(data) then
                    hiddenAnswer = true
                elseif type(data) == "table" then
                    local expires, dur = num(field(data, "expirationTime")), num(field(data, "duration"))
                    if expires then
                        found = true
                        Auras.buff[key] = (expires == 0) and (now + 3600) or expires
                        Auras.buffSrc[key] = "game"
                        if dur and dur > 0 then Press.db.learned.buff[key] = dur end
                    else
                        hiddenAnswer = true
                    end
                end
            end

            local fresh = now - (Auras.castAt[key] or -10) < 1
            if not found and not hiddenAnswer and (not inCombat or (def.drops and not fresh)) then
                Auras.buff[key] = 0
                Auras.buffSrc[key] = "game"
            end
        end
    end
end

local idToAura = nil
local function readTarget(kit, now, inCombat)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    if bool(UnitExists("target")) ~= true then return end
    if aurasHidden() then return end
    if not idToAura then
        idToAura = {}
        for key, def in pairs(kit.auras) do
            if def.on == "target" then for i = 1, #def.ids do idToAura[def.ids[i]] = key end end
        end
    end
    local tkey = Auras.TargetKey()
    local seen, clean = Auras.seen or {}, true
    Auras.seen = seen
    for k in pairs(seen) do seen[k] = nil end
    for i = 1, 40 do
        local okD, data = pcall(C_UnitAuras.GetAuraDataByIndex, "target", i, "HARMFUL")
        if not okD or Safe.isSecret(data) then clean = false break end
        if type(data) ~= "table" then break end
        local id = num(field(data, "spellId"))
        if not id then
            clean = false
        else
            local key = idToAura[id]
            if key then
                local def = kit.auras[key]
                local expires = num(field(data, "expirationTime"))
                local mine = bool(field(data, "isFromPlayerOrPlayerPet"))
                if not expires or (def.mine and mine == nil) then
                    clean = false
                elseif not def.mine or mine == true then
                    local e = entry(tkey, key, true)
                    e.expires = (expires == 0) and (now + 3600) or expires
                    e.stacks = num(field(data, "applications")) or e.stacks
                    local dur = num(field(data, "duration"))
                    if dur and dur > 0 then Press.db.learned.debuff[id] = dur end
                    seen[key] = true
                    forgetImmune(Auras.keyNpc[tkey], key)
                end
            end
        end
    end
    if clean then Auras.checked[tkey] = true end
    if clean and not inCombat then
        local t = Auras.targets[tkey]
        if t then
            for key, e in pairs(t) do if not seen[key] then e.expires, e.stacks = 0, 0 end end
        end
    end
end

function Auras.Restricted()
    if InCombatLockdown and InCombatLockdown() then return true end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        if bool(C_Secrets.ShouldAurasBeSecret()) ~= false then return true end
    end
    return false
end

function Auras.Read(now)
    local kit = Press.Registry.Kit()
    if not kit then return end
    local inCombat = Auras.Restricted()
    Auras.currentKey = Auras.TargetKey()
    local npc = npcOf(plain(UnitGUID("target")))
    if npc then Auras.keyNpc[Auras.currentKey] = npc end
    if Auras.dirty.player then
        Auras.dirty.player = false
        readPlayer(kit, now, inCombat)
    end
    if Auras.dirty.target then
        Auras.dirty.target = false
        readTarget(kit, now, inCombat)
    end
end

function Auras.Flock(name, now, margin)
    local list, n = Auras.flock[name], 0
    if not list then return 0 end
    for i = #list, 1, -1 do
        if list[i] <= now then table.remove(list, i)
        elseif list[i] > now + (margin or 0) then n = n + 1 end
    end
    return n
end

local UNSURE_ASK = 3
Auras.unsure = {}
function Auras.Known(auraKey)
    if not aurasHidden() then
        if next(Auras.unsure) then Auras.unsure = {} end
        return true
    end
    local tkey = Auras.currentKey or "target"
    local t = Auras.targets[tkey]
    if t and t[auraKey] then return true end
    if Auras.checked[tkey] == true then return true end
    local u = Auras.unsure[tkey]
    if not u then u = {} Auras.unsure[tkey] = u end
    if u[auraKey] == nil then u[auraKey] = false end
    return u[auraKey] == false or GetTime() - u[auraKey] < UNSURE_ASK
end

Press.On("PRESS_RESULT", function(_, r)
    local key = r and r.active and r.main and r.main[1] and r.main[1].key
    local kit = key and Press.Registry.Kit()
    local a = kit and kit.abilities[key]
    if not (a and a.debuff) then return end
    local u = Auras.unsure[Auras.currentKey or "target"]
    if u and u[a.debuff[1]] == false then u[a.debuff[1]] = GetTime() end
end)

function Auras.Debuff(auraKey, now)
    local key = Auras.currentKey or "target"
    local t = Auras.targets[key]
    local e = t and t[auraKey]
    if not e or e.expires <= now then
        if Auras.ImmuneKind(Auras.keyNpc[key], auraKey) then return now + IMMUNE_FIGHT, 0 end
        return 0, 0
    end
    return e.expires, e.stacks
end

function Auras.PlateLeft(token, auraKey, now)
    local key = Auras.plateKey[token]
    if not key then
        local guid = plain(UnitGUID(token))
        key = (type(guid) == "string") and guid or token
    end
    local t = Auras.targets[key]
    local e = t and t[auraKey]
    if not e or e.expires <= now then
        local npc = Auras.keyNpc[key] or npcOf(plain(UnitGUID(token)))
        if Auras.ImmuneKind(npc, auraKey) then return IMMUNE_FIGHT end
        return 0
    end
    return e.expires - now
end

function Auras.Drop(auraKey)
    local t = Auras.targets[Auras.TargetKey()]
    local e = t and t[auraKey]
    if not e or e.expires <= 0 then return end
    e.expires, e.stacks = 0, 0
    Press.Emit("PRESS_AURA")
end

local function sweep(now)
    for tkey, t in pairs(Auras.targets) do
        local alive = false
        for _, e in pairs(t) do if e.expires > now then alive = true end end
        if not alive then
            Auras.targets[tkey], Auras.checked[tkey], Auras.keyNpc[tkey], Auras.unsure[tkey] = nil, nil, nil, nil
        end
    end
    local cur = Auras.currentKey
    for _, tbl in ipairs({ Auras.checked, Auras.keyNpc, Auras.unsure }) do
        for tkey in pairs(tbl) do
            if tkey ~= cur and not Auras.targets[tkey] then tbl[tkey] = nil end
        end
    end
end

Press.On("UNIT_AURA", function(_, unit)
    unit = plain(unit)
    if unit == "player" or unit == "target" then
        Auras.dirty[unit] = true
        Press.Emit("PRESS_AURA")
    end
end, "player", "target")
Press.On("PLAYER_TARGET_CHANGED", function()

    Auras.targets.target, Auras.unsure.target, Auras.checked.target, Auras.keyNpc.target = nil, nil, nil, nil
    Auras.dirty.target = true
    Auras.last = nil
end)
Press.On("NAME_PLATE_UNIT_REMOVED", function(_, token)
    token = plain(token)
    if token then
        Auras.targets[token], Auras.plateKey[token] = nil, nil
        Auras.unsure[token], Auras.checked[token], Auras.keyNpc[token] = nil, nil, nil
    end
end)
Press.On("PLAYER_REGEN_ENABLED", function()
    Auras.dirty.player, Auras.dirty.target = true, true
    sweep(GetTime())
end)
Press.On("PLAYER_REGEN_DISABLED", function() Auras.dirty.player, Auras.dirty.target = true, true end)
Press.OnStart(function() Auras.dirty.player, Auras.dirty.target = true, true end)

Press.commands.immune = function(rest)
    if (rest or ""):lower():find("clear", 1, true) then
        Press.db.immune = {}
        Press.Print("Immune list cleared.")
        return
    end
    local n = 0
    for _ in pairs(immuneDb()) do n = n + 1 end
    Press.Print("Immune: " .. n .. " kind(s) of enemy remembered. /press immune clear forgets them.")
end
