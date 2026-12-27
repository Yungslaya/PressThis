-- Press This: the switches you set, and one place to change them.
local ADDON, Press = ...

local Toggles = {}
Press.Toggles = Toggles

Toggles.ORDER = {
    cds = { "auto", "on", "off" },
    aoe = { "auto", "single", "aoe" },
    def = { "on", "off" },
    pvpMode = { "auto", "off" },
}
Toggles.NAMES = { cds = "Cooldowns", aoe = "AoE", def = "Defensives", pvpMode = "PvP mode" }
Toggles.WORDS = { auto = "Auto", on = "On", off = "Off", single = "Single", aoe = "AoE" }
Toggles.USES = { "auto", "never", "always", "elite" }
Toggles.USE_WORDS = { auto = "Auto", never = "Never", always = "Always", elite = "Elite" }
Toggles.AOE_MIN, Toggles.AOE_MAX = 2, 8

local EMPTY = {}

function Press.Changed()
    Press.Emit("PRESS_SETTINGS")
    if Press.Loop then Press.Loop.Evaluate(GetTime()) end
end

function Toggles.Get(name)
    local db = Press.db
    if name == "def" then return (db.def == false) and "off" or "on" end
    local v, order = db[name], Toggles.ORDER[name]
    for i = 1, #order do
        if order[i] == v then return v end
    end
    return order[1]
end

function Toggles.Set(name, value)
    local order = Toggles.ORDER[name]
    if not order then return false end
    local ok = false
    for i = 1, #order do
        if order[i] == value then ok = true end
    end
    if not ok then return false end
    if name == "def" then Press.db.def = (value == "on") else Press.db[name] = value end
    Press.Changed()
    return true
end

function Toggles.Cycle(name)
    local order = Toggles.ORDER[name]
    local now = Toggles.Get(name)
    local at = 1
    for i = 1, #order do
        if order[i] == now then at = i end
    end
    local value = order[at % #order + 1]
    Toggles.Set(name, value)
    return value
end

function Toggles.Line(name)
    return Toggles.NAMES[name] .. ": " .. Toggles.WORDS[Toggles.Get(name)] .. "."
end

function Toggles.AoeAt()
    local n = tonumber(Press.db.aoeAt) or 2
    if n < Toggles.AOE_MIN then return Toggles.AOE_MIN end
    if n > Toggles.AOE_MAX then return Toggles.AOE_MAX end
    return math.floor(n)
end

function Toggles.SetAoeAt(n)
    n = tonumber(n)
    if not n or n ~= math.floor(n) or n < Toggles.AOE_MIN or n > Toggles.AOE_MAX then return false end
    Press.db.aoeAt = n
    Press.Changed()
    return true
end

local function specId()
    local spec = Press.Spells and Press.Spells.spec
    if not spec then return nil end
    return tostring(spec.class) .. "/" .. tostring(spec.key)
end

function Toggles.UseTable()
    local id = specId()
    local all = Press.db.use
    return (id and type(all) == "table" and all[id]) or EMPTY
end

function Toggles.Use(key)
    return Toggles.UseTable()[key] or "auto"
end

function Toggles.Choices(key)
    local kit = Press.Registry.Kit()
    local a = kit and kit.abilities[key]
    if a and a.tag == "cooldown" then return Toggles.USES end
    return Toggles.USES, 2
end

function Toggles.SetUse(key, value)
    local id = specId()
    local kit = Press.Registry.Kit()
    local a = kit and kit.abilities[key]
    if not id or not a then return false end
    local list, count = Toggles.Choices(key)
    local ok = false
    for i = 1, count or #list do
        if list[i] == value then ok = true end
    end
    if not ok then return false end
    if type(Press.db.use) ~= "table" then Press.db.use = {} end
    local t = Press.db.use[id]
    if not t then
        t = {}
        Press.db.use[id] = t
    end
    t[key] = (value ~= "auto") and value or nil
    Press.Changed()
    return true
end

function Toggles.Abilities()
    local out, seen = {}, {}
    local spec = Press.Spells and Press.Spells.spec
    local kit = Press.Registry.Kit()
    if not (spec and spec.lists and kit) then return out end
    local pvp = Press.Registry.Pvp()
    local board = Press.Board.Set()
    if board and board.skip[spec.key] then board = nil end
    for _, lists in ipairs({ spec.lists, pvp and pvp.lists or false, board and board.pve or false, board and board.pvp or false }) do
        for _, name in ipairs({ "pull", "main", "extra", "danger", "totem" }) do
            local list = lists and lists[name]
            if type(list) == "table" then
                for i = 1, #list do
                    local key = list[i][1]
                    if kit.abilities[key] and not seen[key] then
                        seen[key] = true
                        out[#out + 1] = key
                    end
                end
            end
        end
    end
    return out
end

function Toggles.OptionDef(key)
    local kit = Press.Registry.Kit()
    for _, def in ipairs(kit and kit.options or EMPTY) do
        if def.key == key then return def end
    end
    return nil
end

function Toggles.Option(key)
    local def = Toggles.OptionDef(key)
    if not def then return nil end
    local v = Press.db.settings[key]
    if def.min then
        v = tonumber(v)
        if not v or v < def.min or v > def.max then return def.default end
        return v
    end
    if type(v) ~= "boolean" then return def.default end
    return v
end

function Toggles.SetOption(key, value)
    local def = Toggles.OptionDef(key)
    if not def then return false end
    if def.min then
        value = tonumber(value)
        if not value or value ~= math.floor(value) or value < def.min or value > def.max then return false end
    elseif type(value) ~= "boolean" then
        return false
    end
    Press.db.settings[key] = value
    Press.Changed()
    return true
end

local function byKey(name)
    Toggles.Cycle(name)
    Press.Print(Toggles.Line(name))
end
PressThis_CycleCooldowns = function() byKey("cds") end
PressThis_CycleAoe = function() byKey("aoe") end
PressThis_CycleDefensives = function() byKey("def") end
BINDING_NAME_PRESSTHIS_CDS = "Press This: cooldowns on/off"
BINDING_NAME_PRESSTHIS_AOE = "Press This: AoE mode"
BINDING_NAME_PRESSTHIS_DEF = "Press This: defensives"
