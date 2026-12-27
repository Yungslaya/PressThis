-- Press This: everything the lists may ask about, as plain values.
local ADDON, Press = ...

local State = {}
Press.State = State

function State.New()
    local s = {
        now = 0, combat = false, level = 1,
        speed = 0,
        rage = 0, rageKnown = false, rps = 0, powerMax = 0,
        casting = false, castEnds = 0,
        channeling = false, channelEnds = 0,
        item = {},
        hp = { lo = 0, hi = 100, known = false },
        thp = { lo = 0, hi = 100, known = false },
        gcdEnds = 0, gcdLen = 1.5,
        cd = {}, buff = {}, debuff = {}, stack = {}, proc = {}, usable = {},
        stance = nil, queued = false,
        enemies = 1, elite = false, hasTarget = false,
        aoeMode = "auto", aoeAt = 2, pack = false,
        use = {},
        range = {}, melee = "?",
        swing = { mh = 0, oh = 0, mhSpeed = 0, ohSpeed = 0 },
        toggle = { cooldowns = false, defensives = true },
        pvp = false,
        foe = { class = false, power = false, pet = false, shiftAt = 0 },
        control = 0,
        petOut = "?",
        petDead = "?",
        petHp = false,
        imbue = "?",
        grouped = false,
        groupKnown = false,
        enemySure = false,
        formKnown = false,

        totem = { fire = "?", earth = "?", water = "?", air = "?" },
        totemEnds = { fire = 0, earth = 0, water = 0, air = 0 },
        totemAt = { fire = 0, earth = 0, water = 0, air = 0 },
        totemYards = { fire = false, earth = false, water = false, air = false },
        fightAt = 0,
        src = {},
        known = {}, cost = {}, cast = {}, talent = {}, setting = {},
    }

    function s.remains(t)
        local r = (t or 0) - s.now
        if r > 0 then return r end
        return 0
    end
    function s.cdLeft(key) return s.remains(s.cd[key]) end

    function s.away(key, seconds)
        if not s.known[key] then return true end
        return s.remains(s.cd[key]) > seconds
    end
    function s.up(key) return (s.buff[key] or 0) > s.now end
    function s.left(key) return s.remains(s.buff[key]) end

    function s.gone(key) return not s.up(key) and Press.Auras.buffSrc[key] ~= nil end
    function s.debuffUp(key) return (s.debuff[key] or 0) > s.now end

    function s.debuffMissing(key) return not s.debuffUp(key) and Press.Auras.Known(key) end
    function s.debuffLeft(key) return s.remains(s.debuff[key]) end

    function s.due(aura, key, left)
        return (left or s.debuffLeft(aura)) <= s.castTime(key) + s.remains(s.gcdEnds)
    end
    function s.stacks(key)
        if (s.debuff[key] or 0) > s.now then return s.stack[key] or 0 end
        return 0
    end

    function s.lit(name)
        local v = s.proc[name]
        if v == true then return true end
        if type(v) == "number" then return v > s.now end
        return false
    end

    function s.aoe() return s.pack end
    function s.packOf(n)
        if s.aoeMode == "single" then return n <= 1 end
        if s.aoeMode == "aoe" then return true end
        return s.enemies >= n
    end

    function s.rageAtLeast(n) return s.rageKnown and s.rage >= n end
    function s.rageUnder(n) return s.rageKnown and s.rage < n end

    function s.powerPctAtLeast(pct) return s.rageKnown and s.powerMax > 0 and s.rage >= s.powerMax * pct / 100 end
    function s.powerPctUnder(pct) return s.rageKnown and s.powerMax > 0 and s.rage < s.powerMax * pct / 100 end
    function s.powerPctAtMost(pct) return s.rageKnown and s.powerMax > 0 and s.rage <= s.powerMax * pct / 100 end

    function s.opt(key) return Press.Toggles.Option(key) end

    function s.castTime(key) return s.cast[key] or 0 end

    function s.moving() return s.speed > 0 end

    function s.itemsUnder(name, n)
        local have = s.item[name]
        return have ~= nil and have < n
    end

    function s.canAfford(key, extra)
        local cost = s.cost[key] or 0
        if cost <= 0 then return true end
        if s.rageKnown then return s.rage + (extra or 0) >= cost end
        return s.usable[key] ~= false
    end

    function s.inRange(key) return s.range[key] == true end

    function s.reach(key) return s.range[key] ~= false end

    function s.imbueMissing() return s.imbue == false end
    function s.inMelee() return s.melee == true end
    function s.outOfMelee() return s.melee == false end

    function s.hpBelow(pct) return s.hp.known and s.hp.hi <= pct end
    function s.hpAbove(pct) return s.hp.known and s.hp.lo >= pct end
    function s.targetBelow(pct) return s.thp.known and s.thp.hi <= pct end
    function s.targetAbove(pct) return s.thp.known and s.thp.lo >= pct end

    function s.totemUp(el)
        local key = s.totem[el]
        return key ~= nil and key ~= false and key ~= "?" and s.totemEnds[el] > s.now
    end
    function s.totemNone(el) return s.totem[el] == false end
    function s.totemIs(el, key) return s.totem[el] == key and s.totemEnds[el] > s.now end
    function s.totemLeft(el)
        if not s.totemUp(el) then return 0 end
        return s.remains(s.totemEnds[el])
    end

    function s.totemAge(el)
        if not s.totemUp(el) then return 9999 end
        return s.now - s.totemAt[el]
    end

    function s.totemSpotKnown(el) return s.totemUp(el) and s.totemYards[el] ~= false end
    function s.totemFar(el, yards)
        local d = s.totemYards[el]
        return s.totemUp(el) and d ~= false and d > yards
    end
    function s.totemNear(el, yards)
        local d = s.totemYards[el]
        return s.totemUp(el) and d ~= false and d <= yards
    end

    function s.totemsLeftBehind(yards, left)
        local worth = false
        for el, key in pairs(s.totem) do
            if s.totemUp(el) then
                local d = s.totemYards[el]
                if d == false or d <= yards then return false end
                if s.totemEnds[el] - s.now >= (left or 0) then worth = true end
            end
        end
        return worth
    end

    function s.fightAge()
        if not s.combat then return 0 end
        if s.fightAt <= 0 then return 9999 end
        return s.now - s.fightAt
    end

    function s.foeKind(a, b)
        local kind = Press.Enemies.kind
        return kind ~= nil and (kind == a or kind == b)
    end

    function s.petGone() return s.petOut == false end
    function s.petHere() return s.petOut == true end

    function s.isQueued(key) return Press.Casts.IsQueued(key) == true end
    function s.notQueued(key) return Press.Casts.IsQueued(key) == false end

    function s.flock(name, margin) return Press.Auras.Flock(name, s.now, margin) end

    function s.petBelow(pct) return s.petOut == true and s.petHp ~= false and s.petHp <= pct end
    function s.petAbove(pct) return s.petOut == true and s.petHp ~= false and s.petHp >= pct end
    function s.petIsDead() return s.petDead == true end

    function s.shieldOn() return Press.Kick.Shield() == true end
    function s.foeIs(a, b, c)
        local class = s.foe.class
        if not class then return false end
        return class == a or class == b or class == c
    end

    function s.foeShifted(seconds)
        local at = s.foe.shiftAt
        return at > 0 and s.now - at < seconds
    end
    return s
end

local S0 = State.New()
State.current = S0

local function cooldownsOn(db, elite, enemies)
    if db.cds == "on" then return true end
    if db.cds == "off" then return false end
    return elite or enemies >= 2
end

function State.Build(now)
    local s = S0
    local kit = Press.Registry.Kit()
    local Spells, Power, Health, Casts = Press.Spells, Press.Power, Press.Health, Press.Casts
    local Enemies, Auras, Procs, Swing = Press.Enemies, Press.Auras, Press.Procs, Press.Swing
    local src = s.src

    s.now = now
    s.combat = (InCombatLockdown and InCombatLockdown()) and true or false
    s.level = Press.Safe.num(UnitLevel("player")) or s.level
    s.known, s.cost, s.talent, s.setting = Spells.known, Spells.cost, Spells.talent, Press.db.settings
    s.cast = Spells.cast
    s.gcdLen = kit.gcd

    Power.Read(now)
    s.rage, s.rageKnown, s.rps = Power.rage, Power.known, 0
    s.powerMax = Power.max
    src.rage = Power.src

    Health.Read()
    local hp, thp = Health.player, Health.target
    s.hp.lo, s.hp.hi, s.hp.known = hp.lo, hp.hi, hp.known
    s.thp.lo, s.thp.hi, s.thp.known = thp.lo, thp.hi, thp.known
    src.hp, src.thp = hp.src, thp.src

    s.gcdEnds = Casts.Gcd(now)
    src.gcd = Casts.gcdSrc
    s.queued = Casts.Queued()

    local casting, castEnds = Casts.Casting(now)
    s.casting, s.castEnds = casting or false, castEnds
    if castEnds > s.gcdEnds then
        s.gcdEnds = castEnds
        src.gcd = "cast"
    end
    local channel, channelEnds = Casts.Channel(now)
    s.channeling, s.channelEnds = channel or false, channelEnds
    s.stance = Casts.Stance()
    src.stance = Casts.stanceSrc
    s.formKnown = Casts.stanceSrc == "game"

    Enemies.Read()
    s.enemies, s.elite, s.hasTarget = Enemies.count, Enemies.elite, Enemies.hasTarget
    s.enemySure = Enemies.sure
    src.enemies = Enemies.src

    local Foe = Press.Foe
    Foe.Read(now)
    s.pvp = Foe.pvp
    s.foe.class, s.foe.power, s.foe.pet, s.foe.shiftAt = Foe.class or false, Foe.power or false, Foe.pet, Foe.shiftAt
    s.control = Press.Control.Read()

    local ask = C_Spell and C_Spell.IsSpellInRange
    local meleeId = Enemies.RangeSpell()
    s.melee = "?"
    if s.hasTarget and ask and meleeId then
        local v = Press.Safe.bool(ask(meleeId, "target"))
        if v ~= nil then s.melee = v end
    end
    if kit.rangeChecks then
        for i = 1, #kit.rangeChecks do
            local key = kit.rangeChecks[i]
            local id = Spells.id[key]
            local v = nil
            if id and s.hasTarget and ask then v = Press.Safe.bool(ask(id, "target")) end
            if not id then
                s.range[key] = nil
            elseif v == nil then
                s.range[key] = "?"
            else
                s.range[key] = v
            end
        end
    end

    Auras.Read(now)
    for key, def in pairs(kit.auras) do
        if def.on == "player" then
            local ends = Auras.buff[key] or 0
            s.buff[key] = (ends > now) and ends or 0
        else
            s.debuff[key], s.stack[key] = Auras.Debuff(key, now)
        end
    end

    if casting then
        local a = kit.abilities[casting]
        if a and a.buff then
            local ends = castEnds + (Press.db.learned.buff[a.buff[1]] or a.buff[2])
            if ends > (s.buff[a.buff[1]] or 0) then s.buff[a.buff[1]] = ends end
        end
        if a and a.debuff and s.hasTarget then
            local ends = castEnds + Auras.DebuffLength(a, Spells.id[casting])
            if ends > (s.debuff[a.debuff[1]] or 0) then s.debuff[a.debuff[1]] = ends end
        end
    end

    if kit.items then
        local count = (C_Item and C_Item.GetItemCount) or GetItemCount
        for name, id in pairs(kit.items) do
            s.item[name] = count and Press.Safe.num(count(id)) or nil
        end
    end

    if kit.pet then
        local out = UnitExists and Press.Safe.bool(UnitExists("pet"))
        if out == nil then s.petOut = "?" else s.petOut = out end
        s.petDead, s.petHp = "?", false
        if out == true then
            local dead = UnitIsDead and Press.Safe.bool(UnitIsDead("pet"))
            if dead ~= nil then s.petDead = dead end
            local hp, max = Press.Safe.num(UnitHealth("pet")), Press.Safe.num(UnitHealthMax("pet"))
            if hp and max and max > 0 then s.petHp = hp / max * 100 end
        elseif out == false then
            s.petDead = false
        end
    end

    if kit.imbues then
        local has = Press.Gear.Read(now, s.combat)
        if has == nil then s.imbue = "?" else s.imbue = has end
        s.grouped = Press.Gear.Grouped() == true
    end

    if kit.group then
        local grouped = Press.Gear.Grouped()
        s.grouped, s.groupKnown = grouped == true, grouped ~= nil
        s.fightAt = State.fightAt
    end

    if kit.totems then
        local Totems = Press.Totems
        Totems.Read(now, s.combat)
        local els = Totems.ELEMENTS
        for i = 1, 4 do
            local el = els[i]
            s.totem[el], s.totemEnds[el], s.totemAt[el], s.totemYards[el] = Totems.State(el)
        end
        s.fightAt = Totems.fightAt
    end

    Procs.Read(now, s.stance, thp)
    for name, def in pairs(kit.procs) do
        if def.by == "execute" then
            s.proc[name] = Procs.execute
        else
            local ends = Procs.ends[name] or 0
            s.proc[name] = (ends > now) and ends or 0
        end
    end

    for key, a in pairs(kit.abilities) do
        if Spells.known[key] then

            s.cd[key] = (not a.setsStance) and Press.Cooldowns.Read(key, now, kit.gcd) or 0
            if a.needUsable or (not s.rageKnown and a.cost > 0) then
                s.usable[key] = Procs.Usable(key)
            else
                s.usable[key] = nil
            end
        else
            s.cd[key], s.usable[key] = 0, nil
        end
    end

    s.speed = (GetUnitSpeed and Press.Safe.num((GetUnitSpeed("player")))) or 0
    s.swing.mh, s.swing.oh = Swing.mh, Swing.oh
    s.swing.mhSpeed, s.swing.ohSpeed = Swing.mhSpeed or 0, Swing.ohSpeed or 0

    s.toggle.cooldowns = cooldownsOn(Press.db, s.elite or s.pvp, s.enemies)
    s.toggle.defensives = Press.db.def ~= false
    local Toggles = Press.Toggles
    s.aoeMode, s.aoeAt = Toggles.Get("aoe"), Toggles.AoeAt()
    s.pack = (s.aoeMode == "aoe") or (s.aoeMode == "auto" and s.enemies >= s.aoeAt)
    s.use = Toggles.UseTable()
    return s
end

State.fightAt = 0
Press.On("PLAYER_REGEN_DISABLED", function() State.fightAt = GetTime() end)
Press.On("PLAYER_REGEN_ENABLED", function() State.fightAt = 0 end)

function State.Clone(src, dst)
    for k, v in pairs(src) do
        local t = type(v)
        if t == "table" and (k == "known" or k == "cost" or k == "cast" or k == "talent" or k == "setting" or k == "use") then
            dst[k] = v
        elseif t == "table" then
            local d = dst[k]
            for kk in pairs(d) do if v[kk] == nil then d[kk] = nil end end
            for kk, vv in pairs(v) do d[kk] = vv end
        elseif t ~= "function" then
            dst[k] = v
        end
    end
    return dst
end
