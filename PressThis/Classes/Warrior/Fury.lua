-- Press This: Fury, player against monsters (Icy Veins and Wowhead, December 2026).
-- Until you know Whirlwind you fight in Battle Stance with Rend and Overpower. After that: Berserker Stance.
local ADDON, Press = ...

local function zerk(s) return s.known.whirlwind end
local function strikesAway(s) return s.away("whirlwind", 1.5) and s.away("bloodthirst", 1.5) end
local function dying(s, pct) return not s.elite and s.targetBelow(pct) end
-- one rule for the stance and the button, so they never disagree
local function dodge(s)
    return s.stance == "battle" and s.lit("overpower") and s.rageAtLeast(5) and s.rageUnder(25) and not s.away("overpower", 1.5)
end
local function tanking(s) return s.stance == "defensive" and s.shieldOn() end

Press.RegisterSpec("WARRIOR", "fury", {
    name = "Fury",
    priority = 20,
    detect = function(k) return k.known.bloodthirst or k.known.death_wish or k.known.reckless_swings or false end,
    watch = { hp = { 50, 60 }, targetHp = { 20, 40 } },
    lists = {
        pull = Press.WarriorPull,
        main = {
            { "battle_shout",     when = function(s) return not s.combat and not s.up("battle_shout") end },
            { "intercept",        word = "INTERCEPT", quiet = true, when = function(s)
                return s.combat and s.outOfMelee() and s.inRange("intercept")
            end },
            { "berserker_stance", word = "STANCE", quiet = true, when = function(s)
                return s.combat and zerk(s) and s.stance ~= nil and s.stance ~= "berserker" and not tanking(s) and not dodge(s)
            end },
            { "battle_stance",    word = "STANCE", quiet = true, when = function(s)
                return s.combat and not zerk(s) and s.stance ~= nil and s.stance ~= "battle" and not tanking(s)
            end },
            { "death_wish" },
            { "whirlwind",        when = function(s) return not (s.combat and s.outOfMelee()) end },
            { "bloodthirst" },
            { "execute" },
            { "victory_rush" },
            { "overpower",        when = function(s) return not zerk(s) or dodge(s) end },
            { "rend",             when = function(s) return not zerk(s) and not s.debuffUp("rend") and not dying(s, 40) end },
            -- it costs a quarter of your health and gives rage: only worth it when you are short of rage
            { "reckless_swings",  when = function(s) return s.rageUnder(40) and s.hpAbove(60) end },
            { "berserker_rage",   when = function(s)
                return s.talent.improved_berserker_rage and s.rageUnder(30) and strikesAway(s)
            end },
            { "battle_shout",     when = function(s) return s.left("battle_shout") < 10 and strikesAway(s) end },
            { "demoralizing_shout", when = function(s)
                return (s.elite or s.aoe()) and strikesAway(s) and not s.outOfMelee()
                    and s.debuffLeft("demoralizing_shout") <= 5 and s.left("demo_shouted") <= 5
            end },
            { "sunder_armor",     when = function(s) 
                return not s.known.bloodthirst and s.elite and not s.outOfMelee() and s.stacks("sunder") < 5
            end },
            -- before Whirlwind there is no filler: Heroic Strike is the main button, not the side key
            { "heroic_strike",    swing = true, when = function(s)
                return not zerk(s) and not s.queued and not (s.known.cleave and s.aoe() and s.rageAtLeast(45))
            end },
        },
        extra = {
            { "bloodrage",     when = function(s) return s.combat and s.rageUnder(30) and s.hpAbove(50) end },
            { "cleave",        when = function(s) return s.aoe() and s.rageAtLeast(45) and not s.queued end },
            { "heroic_strike", when = function(s) return zerk(s) and not s.aoe() and s.rageAtLeast(65) and not s.queued end },
        },
        danger = {},
    },
})
