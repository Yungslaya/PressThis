-- Press This: Protection, sword and shield (Icy Veins, Wowhead and Method, autumn 2026).
local ADDON, Press = ...

local SPEND, CLEAVE_AT = 50, 50     -- rage: Heroic Strike / Cleave from here
local FILLER = 40                   -- rage: Sunder Armor just for threat
local SUNDER_NORMAL = 2             -- stacks on a normal enemy; elites get all 5
local REFRESH = 5
local FRESH = 18                    -- Last Stand lasts 20 s: give it 2 s to lift your health

local function long(s) return s.elite or s.packOf(2) end
local function dying(s, pct) return not s.elite and s.targetBelow(pct) end
local function bare(s) return s.combat and not s.up("shield_wall") end

Press.RegisterSpec("WARRIOR", "protection", {
    name = "Protection",
    short = "Prot",
    priority = 10,
    detect = function(k)
        if k.known.shield_slam then return true end
        if k.known.bloodthirst or k.known.mortal_strike then return false end
        return k.known.last_stand or k.known.concussion_blow or false
    end,
    watch = { hp = { 35, 40, 50 }, targetHp = { 20, 30, 40 } },
    lists = {
        pull = Press.WarriorPull,
        main = {
            { "battle_shout",     when = function(s) return not s.combat and not s.up("battle_shout") end },
            { "defensive_stance", word = "STANCE", quiet = true, when = function(s)
                return s.combat and s.stance ~= nil and s.stance ~= "defensive"
            end },
            { "thunder_clap",     when = function(s) return s.packOf(2) and not s.outOfMelee() end },
            { "revenge" },
            { "bloodthirst" },
            { "shield_slam" },
            { "victory_rush" },
            { "demoralizing_shout", when = function(s)
                return long(s) and not s.outOfMelee() and not dying(s, 40)
                    and s.debuffLeft("demoralizing_shout") <= REFRESH and s.left("demo_shouted") <= REFRESH
            end },
            { "thunder_clap",     when = function(s) return s.elite and not s.outOfMelee() and s.debuffLeft("thunder_clap") <= 2 end },
            { "battle_shout",     when = function(s) return s.left("battle_shout") < 10 end },
            { "sunder_armor",     when = function(s)
                if dying(s, 30) then return false end
                if s.stacks("sunder") < (s.elite and 5 or SUNDER_NORMAL) then return true end
                return s.debuffUp("sunder") and s.debuffLeft("sunder") <= REFRESH
            end },
            { "rend",             when = function(s) return s.elite and not s.debuffUp("rend") end },
            { "sunder_armor",     when = function(s) return s.rageAtLeast(FILLER) and not dying(s, 30) end },
        },
        extra = {
            -- Shield Block with rage to spare, or to light Revenge when it is about to be ready
            { "shield_block",  when = function(s)
                if not s.combat or s.outOfMelee() then return false end
                return s.rageAtLeast(40) or (not s.lit("revenge") and not s.away("revenge", 1.5))
            end },
            { "bloodrage",     when = function(s) return s.combat and s.rageUnder(30) and s.hpAbove(50) end },
            { "cleave",        when = function(s) return s.packOf(2) and s.rageAtLeast(CLEAVE_AT) and not s.queued end },
            { "heroic_strike", when = function(s) return not s.packOf(2) and s.rageAtLeast(SPEND) and not s.queued end },
        },
        danger = {
            { "last_stand",  when = function(s) return bare(s) and not s.up("last_stand") and s.hpBelow(40) end },
            { "shield_wall", when = function(s) return bare(s) and s.hpBelow(35) and s.left("last_stand") < FRESH end },
        },
    },
})
