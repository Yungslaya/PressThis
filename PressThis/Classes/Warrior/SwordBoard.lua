-- Press This: a shield on and Defensive Stance, for a Warrior who is not Protection.
-- Alone or against a player you get defensive buttons, and SWAP BACK when it is safe again.
-- In a group you are the tank, so SWAP BACK stays away.
local ADDON, Press = ...

local STAND, WALL = 40, 35              -- your health in %: Last Stand, Shield Wall
local LOW = 50
local SAFE_PVE, SAFE_PVP = 70, 80       -- your health in %: safe enough to swap back
local CALM, HOLD = 3, 8                 -- seconds it must stay safe; shortest time with the shield on
local REFRESH = 5
local FRESH = 18                        -- Last Stand lasts 20 s: give it 2 s to lift your health
local SPARE = 30                        -- rage kept for Shield Block and Revenge
local DUMP_PVE, DUMP_PVP, CLEAVE_AT = 70, 60, 60

local function weapons(s)
    if s.foeIs("WARRIOR", "ROGUE", "HUNTER") or s.foeIs("PALADIN", "SHAMAN") then return true end
    local power = s.foe.power
    return s.foeIs("DRUID") and power and power ~= 0 or false
end

local function spare(s) return s.rageAtLeast(SPARE) or not s.rageKnown end

local function safe(s)
    if s.grouped and not s.pvp then return false end
    if Press.Spells.spec and Press.Spells.spec.key == "leveling" then return false end
    if s.up("shield_wall") or s.up("last_stand") then return false end
    if s.control > 0 then return false end
    if s.enemies >= 2 then return false end
    return s.hpAbove(s.pvp and SAFE_PVP or SAFE_PVE)
end
local function swap(s) return s.boardSafe == true end

local function arms(s)
    return (s.known.mortal_strike or (s.known.sweeping_strikes and not s.known.bloodthirst)) and true or false
end

local function mobbed(s) return s.enemies >= 2 end

local SWAP_BERSERKER = { "berserker_stance", word = "SWAP BACK", quiet = true,
                         when = function(s) return swap(s) and s.known.whirlwind and not arms(s) end }
local SWAP_BATTLE = { "battle_stance", word = "SWAP BACK", quiet = true, when = swap }

local DANGER = {
    { "last_stand",  when = function(s)
        return s.combat and s.hpBelow(STAND) and not s.up("last_stand") and not s.up("shield_wall")
    end },
    { "shield_wall", when = function(s)
        return s.combat and s.hpBelow(WALL) and s.left("last_stand") < FRESH and not s.up("shield_wall")
    end },
}

local PULL = {
    SWAP_BERSERKER,
    SWAP_BATTLE,
    { "battle_shout", when = function(s) return not s.up("battle_shout") end },
}

Press.RegisterBoard("WARRIOR", {
    stance = "defensive",
    skip = { protection = true },
    watch = { hp = { WALL, STAND, LOW, SAFE_PVE, SAFE_PVP } },
    safe = safe, calm = CALM, hold = HOLD,

    pve = {
        pull = PULL,
        main = {
            SWAP_BERSERKER,
            SWAP_BATTLE,
            { "battle_shout",       when = function(s) return not s.combat and not s.up("battle_shout") end },
            { "victory_rush" },
            { "thunder_clap",       when = function(s) return s.packOf(2) and not s.outOfMelee() end },
            { "revenge" },
            { "shield_slam" },
            { "demoralizing_shout", when = function(s)
                return s.combat and not s.outOfMelee() and spare(s)
                    and s.debuffLeft("demoralizing_shout") <= REFRESH and s.left("demo_shouted") <= REFRESH
            end },
            { "thunder_clap",       when = function(s)
                return s.combat and not s.outOfMelee() and spare(s) and s.debuffLeft("thunder_clap") <= 2
            end },
            { "bloodthirst" },
            { "mortal_strike" },
            { "sunder_armor",       when = function(s) return spare(s) and s.stacks("sunder") < 5 end },
            { "battle_shout",       when = function(s) return s.left("battle_shout") < 10 end },
        },
        extra = {
            { "shield_block",  when = function(s) return s.combat and not s.outOfMelee() end },
            { "bloodrage",     when = function(s) return s.combat and s.rageUnder(20) and s.hpAbove(LOW) end },
            { "cleave",        when = function(s) return s.packOf(2) and s.rageAtLeast(CLEAVE_AT) and not s.queued end },
            { "heroic_strike", when = function(s) return not s.packOf(2) and s.rageAtLeast(DUMP_PVE) and not s.queued end },
        },
        danger = DANGER,
    },

    pvp = {
        pull = PULL,
        main = {
            SWAP_BERSERKER,
            SWAP_BATTLE,
            { "intimidating_shout", word = "FEAR", when = function(s)
                return s.combat and s.hpBelow(LOW) and s.inRange("intimidating_shout")
            end },
            { "disarm",             word = "DISARM", when = function(s)
                return s.combat and s.foeIs("WARRIOR", "ROGUE", "PALADIN") and s.inMelee()
            end },
            { "concussion_blow",    word = "STUN", when = function(s) return s.combat and s.inMelee() end },
            { "revenge" },
            { "shield_slam" },
            { "victory_rush" },
            { "mortal_strike" },
            { "bloodthirst" },
            { "demoralizing_shout", when = function(s)
                return s.combat and (weapons(s) or mobbed(s)) and s.inRange("intimidating_shout") and spare(s)
                    and s.debuffLeft("demoralizing_shout") <= REFRESH and s.left("demo_shouted") <= REFRESH
            end },
            { "thunder_clap",       when = function(s)
                return s.combat and (weapons(s) or mobbed(s)) and s.inMelee() and spare(s)
                    and s.debuffLeft("thunder_clap") <= 2
            end },
            { "rend",               word = "BLEED", when = function(s)
                return s.foeIs("ROGUE", "DRUID") and s.inMelee() and not s.debuffUp("rend")
            end },
            { "battle_shout",       when = function(s) return not s.up("battle_shout") end },
        },

        extra = {
            { "shield_block",  when = function(s)
                return s.combat and not s.outOfMelee() and (weapons(s) or s.enemies >= 2)
            end },
            { "piercing_howl", side = true, word = "SLOW", when = function(s)
                return s.combat and (weapons(s) or mobbed(s)) and s.inRange("intimidating_shout") and not s.up("howled")
            end },
            { "bloodrage",     when = function(s) return s.combat and s.rageUnder(20) and s.hpAbove(LOW) end },
            { "heroic_strike", when = function(s) return s.rageAtLeast(DUMP_PVP) and not s.queued and not s.outOfMelee() end },
        },
        danger = DANGER,
    },
})
