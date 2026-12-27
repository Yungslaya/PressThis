-- Press This: Warrior leveling, from level 1 until a talent shows which tree you play.
-- Battle Stance with Rend and Overpower (Icy Veins and Wowhead leveling guides, December 2026).
local ADDON, Press = ...

local function dying(s, pct) return not s.elite and s.targetBelow(pct) end
local function tanking(s) return s.stance == "defensive" and s.shieldOn() end
local SPEND, CLEAVE_AT = 40, 35      -- rage: Heroic Strike / Cleave on the side from here
-- Before Slam there is no filler: Heroic Strike is the main button then, not the side key.
local function early(s) return not s.known.slam end

-- Shared by every damage list.
Press.WarriorPull = {
    { "battle_shout", when = function(s) return not s.up("battle_shout") end },
    { "charge",       anyStance = true, word = "CHARGE", when = function(s) return s.inRange("charge") end },
    { "victory_rush", when = function(s) return s.inMelee() end },
    { "bloodrage",    word = "RAGE", when = function(s) return s.inMelee() and s.rageUnder(30) and s.hpAbove(50) end },
}

Press.RegisterSpec("WARRIOR", "leveling", {
    name = "Leveling",
    priority = 90,          -- only when no other list fits
    detect = function() return true end,
    watch = { hp = { 30, 50 }, targetHp = { 20, 40 } },
    lists = {
        pull = Press.WarriorPull,
        main = {
            { "battle_shout",    when = function(s) return not s.combat and not s.up("battle_shout") end },
            { "battle_stance",   word = "STANCE", quiet = true, when = function(s)
                return s.combat and s.stance ~= nil and s.stance ~= "battle" and not tanking(s)
            end },
            { "victory_rush" },
            { "overpower" },
            { "execute" },
            { "revenge" },
            { "rend",            when = function(s) return not s.debuffUp("rend") and not dying(s, 40) end },
            { "thunder_clap",    when = function(s) return s.packOf(2) and not s.outOfMelee() and s.debuffLeft("thunder_clap") <= 2 end },
            { "spearing_strike", when = function(s) return not s.rageAtLeast(81) end },
            { "slam",            when = function(s) return not s.moving() end },
            { "battle_shout",    when = function(s) return s.left("battle_shout") < 10 end },
            { "demoralizing_shout", when = function(s)
                return (s.elite or s.packOf(2)) and not s.outOfMelee() and not dying(s, 40)
                    and s.debuffLeft("demoralizing_shout") <= 5 and s.left("demo_shouted") <= 5
            end },
            { "sunder_armor",    when = function(s) return s.elite and s.stacks("sunder") < 5 end },
            { "heroic_strike",   swing = true, when = function(s) 
                return early(s) and not s.queued and not (s.known.cleave and s.packOf(2) and s.rageAtLeast(CLEAVE_AT))
            end },
        },
        extra = {
            { "bloodrage",       when = function(s) return s.combat and s.rageUnder(30) and s.hpAbove(50) end },
            { "cleave",          when = function(s) return s.packOf(2) and s.rageAtLeast(CLEAVE_AT) and not s.queued end },
            { "heroic_strike",   when = function(s)
                return not early(s) and (not s.packOf(2) or not s.known.cleave)
                    and s.rageAtLeast(SPEND) and not s.queued
            end },
        },
        danger = {},
    },
})
