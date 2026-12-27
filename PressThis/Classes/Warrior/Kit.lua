-- Press This: the Warrior's buttons.
local ADDON, Press = ...

local BATTLE_SHOUT = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 }
local REND = { 772, 6546, 6547, 6548, 11572, 11573, 11574 }
local SUNDER = { 7386, 7405, 8380, 11596, 11597 }
local THUNDER_CLAP = { 6343, 8198, 8204, 8205, 11580, 11581 }
local DEMO_SHOUT = { 1160, 6190, 11554, 11555, 11556 }
local HAMSTRING = { 1715, 7372, 7373 }
local ANY_ATTACK = { "battle", "berserker" }
local NOT_BERSERKER = { "battle", "defensive" }
local function set(list) local t = {} for _, v in ipairs(list) do t[v] = true end return t end

Press.RegisterKit("WARRIOR", {
    power = "RAGE",
    powerType = 1,
    group = true,
    gcd = 1.5,
    gcdSpell = 29515,

    stances = { [2457] = "battle", [71] = "defensive", [2458] = "berserker" },

    rangeKeys = { "rend", "sunder_armor", "heroic_strike", "bloodthirst" },

    rangeChecks = { "charge", "intercept", "intimidating_shout" },

    sample = { now = "bloodthirst", extra = "heroic_strike", danger = "last_stand", next = "whirlwind" },

    interrupts = { "pummel", "shield_bash" },

    breaks = { { "berserker_rage", word = "FEARED?" } },

    abilities = {

        bloodthirst     = { ids = { 23881, 23892, 23893, 23894 }, cost = 30, cd = 6, gcd = true },
        whirlwind       = { ids = { 1680 }, cost = 25, cd = 10, gcd = true, stance = "berserker",
                            cdTalent = { "improved_whirlwind", -1 } },
        execute         = { ids = { 5308, 20658, 20660, 20661, 20662 }, cost = 15, gcd = true,
                            stance = set(ANY_ATTACK), proc = "execute" },
        overpower       = { ids = { 7384, 7887, 11584, 11585 }, cost = 5, cd = 5, gcd = true,
                            stance = "battle", proc = "overpower" },
        victory_rush    = { ids = { 402927 }, cost = 0, gcd = true, proc = "victory" },
        battle_shout    = { ids = BATTLE_SHOUT, cost = 10, gcd = true, buff = { "battle_shout", 180 } },
        death_wish      = { ids = { 12328 }, cost = 10, cd = 180, gcd = true, tag = "cooldown",
                            buff = { "death_wish", 30 } },
        reckless_swings = { ids = { 1329555 }, cost = 0, cd = 15, gcd = true, buff = { "reckless_swings", 8 } },
        berserker_rage  = { ids = { 18499 }, cost = 0, cd = 30, gcd = true, stance = "berserker",
                            buff = { "berserker_rage", 10 } },
        sunder_armor    = { ids = SUNDER, cost = 15, gcd = true, debuff = { "sunder", 30, stacks = 5 } },
        rend            = { ids = REND, cost = 10, gcd = true, stance = set({ "battle", "defensive" }),
                            debuff = { "rend", 21 } },
        mortal_strike   = { ids = { 12294, 21551, 21552, 21553 }, cost = 30, cd = 6, gcd = true },

        slam            = { ids = { 1240193, 1464, 8820, 11604, 11605 }, cost = 15, cast = 1.5, cd = 15, gcd = true },
        spearing_strike = { ids = { 1310222 }, cost = 0, cd = 15, gain = 15, gcd = true, stance = "battle" },
        shield_slam     = { ids = { 23922, 23923, 23924, 23925 }, cost = 20, cd = 6, gcd = true },
        revenge         = { ids = { 6572, 6574, 7379, 11600, 11601, 25288 }, cost = 5, cd = 5, gcd = true,
                            stance = "defensive", proc = "revenge" },

        thunder_clap    = { ids = THUNDER_CLAP, cost = 20, cd = 6, gcd = true, stance = set(NOT_BERSERKER),
                            debuff = { "thunder_clap", 30, ranks = { 10, 14, 18, 22, 26, 30 } } },

        demoralizing_shout = { ids = DEMO_SHOUT, cost = 10, gcd = true, debuff = { "demoralizing_shout", 30 },
                            buff = { "demo_shouted", 30 } },
        concussion_blow = { ids = { 12809 }, cost = 15, cd = 45, gcd = true },

        disarm          = { ids = { 676 }, cost = 20, cd = 60, gcd = true, stance = "defensive" },
        hamstring       = { ids = HAMSTRING, cost = 10, gcd = true, stance = set(ANY_ATTACK),
                            debuff = { "hamstring", 15 } },

        piercing_howl   = { ids = { 12323 }, cost = 10, gcd = true, buff = { "howled", 6 } },
        intimidating_shout = { ids = { 5246 }, cost = 25, cd = 180, gcd = true },
        shield_wall     = { ids = { 871 }, cost = 0, cd = 900, gcd = true, stance = "defensive", tag = "defensive",
                            word = "LOW HP", buff = { "shield_wall", 12 } },

        heroic_strike   = { ids = { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 }, cost = 15,
                            gcd = false, nextSwing = true, word = "SPEND" },
        cleave          = { ids = { 845, 7369, 11608, 11609, 20569 }, cost = 20, gcd = false, nextSwing = true,
                            word = "SPEND" },
        bloodrage       = { ids = { 2687 }, cost = 0, cd = 60, gcd = false, gain = 10, word = "RAGE" },
        sweeping_strikes = { ids = { 12292 }, cost = 30, cd = 30, gcd = false, stance = "battle", tag = "cooldown",
                            word = "BURST", buff = { "sweeping_strikes", 20 } },
        shield_block    = { ids = { 2565 }, cost = 10, cd = 5, gcd = false, stance = "defensive", word = "BLOCK",
                            buff = { "shield_block", 5 } },
        last_stand      = { ids = { 12975 }, cost = 0, cd = 180, gcd = false, tag = "defensive", word = "LOW HP",
                            buff = { "last_stand", 20 } },

        pummel          = { ids = { 6552, 6554 }, cost = 10, cd = 10, gcd = false, stance = "berserker",
                            word = "KICK" },
        shield_bash     = { ids = { 72, 1671, 1672 }, cost = 10, cd = 12, gcd = false, stance = set(NOT_BERSERKER),
                            word = "KICK", needShield = true },

        charge          = { ids = { 100, 6178, 11578 }, cost = 0, cd = 15, gcd = false, stance = "battle",
                            anyList = true },
        intercept       = { ids = { 20252, 20616, 20617 }, cost = 10, cd = 30, gcd = false, stance = "berserker",
                            anyList = true },

        battle_stance    = { ids = { 2457 }, cd = 1, gcd = false, setsStance = "battle", anyList = true },
        defensive_stance = { ids = { 71 }, cd = 1, gcd = false, setsStance = "defensive", anyList = true },
        berserker_stance = { ids = { 2458 }, cd = 1, gcd = false, setsStance = "berserker", anyList = true },
    },

    auras = {
        battle_shout    = { ids = BATTLE_SHOUT, on = "player" },
        death_wish      = { ids = { 12328 }, on = "player" },
        berserker_rage  = { ids = { 18499 }, on = "player" },
        reckless_swings = { ids = { 1329555 }, on = "player" },
        sweeping_strikes = { ids = { 12292 }, on = "player" },
        shield_block    = { ids = { 2565 }, on = "player" },
        last_stand      = { ids = { 12976, 12975 }, on = "player" },
        shield_wall     = { ids = { 871 }, on = "player" },
        demo_shouted    = { ids = {}, on = "player" },
        howled          = { ids = {}, on = "player" },
        sunder          = { ids = SUNDER, on = "target" },
        rend            = { ids = REND, on = "target", mine = true },
        thunder_clap    = { ids = THUNDER_CLAP, on = "target" },
        demoralizing_shout = { ids = DEMO_SHOUT, on = "target" },
        hamstring       = { ids = HAMSTRING, on = "target", mine = true },
    },

    talents = {
        improved_whirlwind = 1310315,
        improved_berserker_rage = 20500,
        focused_rage = 29787,
    },

    procs = {
        overpower = { by = "dodge", window = 5, stance = "battle" },
        revenge   = { by = "usable", stance = "defensive" },
        victory   = { by = "usable", window = 20 },
        execute   = { by = "execute", pct = 20 },
    },
})
