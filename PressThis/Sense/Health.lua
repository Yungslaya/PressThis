-- Press This: your health and your target's health, as bands.
local ADDON, Press = ...
local Safe = Press.Safe
local num, bool = Safe.num, Safe.bool

local Health = {
    player = { lo = 0, hi = 100, known = false, src = "none" },
    target = { lo = 0, hi = 100, known = false, src = "none" },
}
Press.Health = Health

local function read(unit, name, out)
    if unit ~= "player" and bool(UnitExists(unit)) == false then
        out.lo, out.hi, out.known, out.src = 0, 100, false, "none"
        return
    end
    local hp, max = num(UnitHealth(unit)), num(UnitHealthMax(unit))
    if hp and max and max > 0 then
        local pct = hp / max * 100
        out.lo, out.hi, out.known, out.src = pct, pct, true, "plain"
        return
    end
    local lo, hi = Press.Hidden.Get(name)
    if lo then
        out.lo, out.hi, out.known, out.src = lo, hi, true, "band"
        return
    end
    out.lo, out.hi, out.known, out.src = 0, 100, false, "none"
end

local PLATES = 20
function Health.Plate(token, out)
    out.lo, out.hi, out.known = 0, 100, false
    if bool(UnitExists(token)) ~= true then return out end
    local hp, max = num(UnitHealth(token)), num(UnitHealthMax(token))
    if hp and max and max > 0 then
        out.lo, out.hi, out.known = hp / max * 100, hp / max * 100, true
        return out
    end
    local lo, hi = Press.Hidden.Get("np:" .. token)
    if lo then out.lo, out.hi, out.known = lo, hi, true end
    return out
end
local function watchPlates(edges)
    for i = 1, PLATES do
        local unit = "nameplate" .. i
        if edges then
            Press.Hidden.Watch("np:" .. unit, { kind = "health", unit = unit, edges = edges })
        else
            Press.Hidden.Drop("np:" .. unit)
        end
    end
end

function Health.Read()
    read("player", "hp", Health.player)
    read("target", "thp", Health.target)
end

local function edges(...)
    local seen, out = {}, {}
    for i = 1, select("#", ...) do
        local list = select(i, ...)
        if type(list) == "table" then
            for _, pct in ipairs(list) do
                if not seen[pct] then seen[pct] = true; out[#out + 1] = pct end
            end
        end
    end
    table.sort(out)
    return out
end

function Health.Watch()
    local kit = Press.Registry.Kit()
    local spec = Press.Spells.spec
    if not kit or not spec then
        Press.Hidden.Drop("hp"); Press.Hidden.Drop("thp")
        watchPlates(nil)
        return
    end
    local pvp = Press.Registry.Pvp()
    local board = Press.Board.Set()
    local mine = edges(spec.watch.hp, pvp and pvp.watch.hp, board and board.watch.hp)
    local execute = kit.procs.execute and { kit.procs.execute.pct } or nil
    local theirs = edges(spec.watch.targetHp, execute, pvp and pvp.watch.targetHp, board and board.watch.targetHp)
    if #mine > 0 then
        Press.Hidden.Watch("hp", { kind = "health", unit = "player", edges = mine })
    else
        Press.Hidden.Drop("hp")
    end
    if #theirs > 0 then
        Press.Hidden.Watch("thp", { kind = "health", unit = "target", edges = theirs })
    else
        Press.Hidden.Drop("thp")
    end

    watchPlates((#theirs > 0 and spec.plateWorth and Press.db.plates ~= false) and theirs or nil)
end

Press.On("PRESS_SPEC", function() Health.Watch() end)
