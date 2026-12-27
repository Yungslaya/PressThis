-- Press This: Arms, player against monsters (Icy Veins and Wowhead, December 2026).
local ADDON, Press = ...

local SPEND, CLEAVE_AT = 60, 45     -- rage: Heroic Strike / Cleave from here
local REFRESH = 5
local SHIELD_UP = 35                -- your health in %

local function low(s) return s.hpBelow(SHIELD_UP) end
-- Alone only: in a group the tank and the healer do this. No shield in your bags: nothing to put on.
local function shieldUp(s)
    return s.combat and Press.db.board ~= false and not s.grouped and low(s) and Press.Bags.Shield() == true
end
local function long(s) return s.elite or s.packOf(2) end
local function dying(s, pct) return not s.elite and s.targetBelow(pct) end
local function tanking(s) return s.stance == "defensive" and s.shieldOn() end

Press.RegisterSpec("WARRIOR", "arms", {
    name = "Arms",
    priority = 15,
    detect = function(k)
        if k.known.bloodthirst or k.known.shield_slam then return false end
        return k.known.mortal_strike or k.known.sweeping_strikes or false
    end,
    watch = { hp = { SHIELD_UP, 50, 60 }, targetHp = { 20, 40 } },
    lists = {
        pull = Press.WarriorPull,
        main = {
            { "battle_shout",    when = function(s) return not s.combat and not s.up("battle_shout") end },
            { "battle_stance",   word = "STANCE", quiet = true, when = function(s)
                return s.combat and s.stance ~= nil and s.stance ~= "battle" and not tanking(s) and not shieldUp(s)
            end },
            { "victory_rush" },
            { "rend",            when = function(s) return not s.debuffUp("rend") and not dying(s, 40) end },
            { "spearing_strike", when = function(s) return not s.rageAtLeast(81) end },
            { "overpower" },
            { "mortal_strike" },
            { "execute",         when = function(s) return s.elite or s.rageAtLeast(30) end },
            { "slam",            when = function(s) return not s.moving() end },
            { "reckless_swings", when = function(s) return s.rageUnder(40) and s.hpAbove(60) end },
            { "demoralizing_shout", when = function(s)
                return long(s) and not s.outOfMelee() and not dying(s, 40)
                    and s.debuffLeft("demoralizing_shout") <= REFRESH and s.left("demo_shouted") <= REFRESH
            end },
            { "thunder_clap",    when = function(s) return s.packOf(3) and not s.outOfMelee() and s.debuffLeft("thunder_clap") <= 2 end },
            { "battle_shout",    when = function(s) return s.left("battle_shout") < 10 end },
            { "sunder_armor",    when = function(s) return s.elite and s.stacks("sunder") < 5 end },
        },
        extra = {
            { "bloodrage",        when = function(s) return s.combat and s.rageUnder(30) and s.hpAbove(50) end },
            { "sweeping_strikes", when = function(s) return s.combat and s.packOf(2) and not s.up("sweeping_strikes") end },
            { "cleave",           when = function(s) return s.packOf(2) and s.rageAtLeast(CLEAVE_AT) and not s.queued end },
            { "heroic_strike",    when = function(s) return not s.packOf(2) and s.rageAtLeast(SPEND) and not s.queued end },
        },
        danger = {
            { "defensive_stance", word = "SHIELD UP", when = function(s)
                return s.stance ~= nil and (s.stance ~= "defensive" or Press.Kick.Shield() == false) and shieldUp(s)
            end },
        },
    },
})
