-- Press This: fighting another player. Shown while your target is an enemy player.
local ADDON, Press = ...

local REFRESH = 3
local SHIFT_HOLD = 1.5        -- a Druid just changed form: do not waste a Hamstring
local DUMP = 60               -- rage: Heroic Strike from here

local function fears(s) return s.foeIs("PRIEST", "WARLOCK", "WARRIOR") end

Press.RegisterPvp("WARRIOR", {
    watch = { hp = { 50, 60 } },

    shiftBreaks = { "hamstring" },

    -- a short tip when you target a new enemy player; a row needs the buttons it names
    tips = {
        WARRIOR = { { "DISARM", "disarm" }, { "HAMSTRING", "hamstring" } },
        ROGUE   = { { "REND + HAMSTRING", "rend", "hamstring" }, { "REND", "rend" } },
        DRUID   = { { "HAMSTRING + KICK HEALS", "hamstring", "pummel" }, { "HAMSTRING", "hamstring" } },
        PALADIN = { { "DISARM + KICK HEALS", "disarm", "pummel" }, { "HAMSTRING", "hamstring" } },
        PRIEST  = { { "SAVE BERSERKER RAGE", "berserker_rage" }, { "HAMSTRING", "hamstring" } },
        SHAMAN  = { { "KICK HEALS", "pummel" }, { "HAMSTRING", "hamstring" } },
        MAGE    = { { "HAMSTRING + KICK", "hamstring", "pummel" }, { "HAMSTRING", "hamstring" } },
        WARLOCK = { { "SAVE BERSERKER RAGE", "berserker_rage" }, { "HAMSTRING", "hamstring" } },
        HUNTER  = { { "STAY CLOSE" } },
    },
    lists = {
        pull = {
            { "charge",       anyStance = true, word = "CHARGE", when = function(s) return s.inRange("charge") end },
            { "battle_shout", when = function(s) return not s.up("battle_shout") end },
        },
        main = {
            { "intercept",     word = "INTERCEPT", quiet = true, when = function(s)
                return s.combat and s.outOfMelee() and s.inRange("intercept")
            end },
            { "hamstring",     word = "SLOW", when = function(s)
                if s.foe.pet or not s.inMelee() then return false end
                if s.foeIs("DRUID") and s.foeShifted(SHIFT_HOLD) then return false end
                return s.debuffLeft("hamstring") <= REFRESH
            end },
            { "death_wish",    when = function(s) return s.combat and s.inMelee() end },
            { "execute" },
            { "victory_rush",  when = function(s) return s.inMelee() end },
            { "overpower" },
            { "mortal_strike" },
            { "bloodthirst" },
            { "shield_slam" },
            { "revenge" },
            { "whirlwind",     when = function(s) return not s.outOfMelee() end },
            { "rend",          word = "BLEED", when = function(s)
                return s.foeIs("ROGUE", "DRUID") and s.inMelee() and not s.debuffUp("rend")
            end },
            { "demoralizing_shout", when = function(s)
                return s.combat and s.foeIs("ROGUE") and s.inRange("intimidating_shout")
                    and s.debuffLeft("demoralizing_shout") <= REFRESH and s.left("demo_shouted") <= REFRESH
            end },
            { "reckless_swings", when = function(s)
                return s.combat and s.inMelee() and s.rageUnder(40) and s.hpAbove(60)
            end },
            { "berserker_rage", when = function(s)
                return s.combat and s.inMelee() and not fears(s) and s.rageUnder(30)
            end },
            { "battle_shout",  when = function(s) return not s.up("battle_shout") end },
        },

        extra = {
            { "disarm",        side = true, word = "DISARM", when = function(s)
                return s.combat and s.foeIs("WARRIOR", "ROGUE", "PALADIN") and s.inMelee()
            end },
            { "sweeping_strikes", when = function(s)
                return s.combat and s.enemies >= 2 and s.inMelee() and not s.up("sweeping_strikes")
            end },
            { "piercing_howl", side = true, word = "SLOW", when = function(s)
                if not s.combat or not s.inRange("intimidating_shout") then return false end
                if s.up("howled") then return false end
                if s.enemies >= 2 then return true end
                return s.foeIs("ROGUE", "DRUID") and s.outOfMelee() and s.debuffLeft("hamstring") <= REFRESH
            end },
            { "bloodrage",     when = function(s) return s.combat and s.rageUnder(30) and s.hpAbove(50) end },
            { "heroic_strike", when = function(s) return s.rageAtLeast(DUMP) and not s.queued and not s.outOfMelee() end },
        },
    },
})
