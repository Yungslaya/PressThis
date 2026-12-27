-- Press This: shield on and Defensive Stance: a damage Warrior gets defensive buttons.
local ADDON, Press = ...

local Board = {
    shield = nil,
    dirty = true,
    on = false,
    why = "not started",
    since = 0,
    unsafeAt = 0,
    swap = false,
}
Press.Board = Board
Press.board = {}

function Press.RegisterBoard(class, set)
    if type(class) ~= "string" or type(set) ~= "table" or type(set.pve) ~= "table" or type(set.pvp) ~= "table"
        or type(set.safe) ~= "function" or type(set.stance) ~= "string" then
        local problems = Press.Registry.problems
        problems[#problems + 1] = "bad Sword and Board set for " .. tostring(class)
        return
    end
    set.class = class
    set.watch = set.watch or {}
    set.skip = set.skip or {}
    set.calm = set.calm or 3
    set.hold = set.hold or 8
    Press.board[class] = set
end

function Board.Set() return Press.board[Press.class] end

function Board.Check()
    local out = {}
    for class, set in pairs(Press.board) do
        local kit = Press.kits[class]
        for _, flavor in ipairs({ "pve", "pvp" }) do
            local lists = set[flavor]
            for _, name in ipairs({ "pull", "main", "extra", "danger" }) do
                local list = lists[name]
                local where = class .. "/board " .. flavor .. "/" .. name
                if type(list) ~= "table" then
                    if list ~= nil or name == "main" then out[#out + 1] = where .. ": no list" end
                else
                    for i, line in ipairs(list) do
                        local a = kit and kit.abilities[line[1]]
                        if not a then
                            out[#out + 1] = where .. " line " .. i .. ": unknown button " .. tostring(line[1])
                        elseif name == "extra" and a.gcd and not line.side then
                            out[#out + 1] = where .. " line " .. i .. ": " .. line[1] .. " is on the global cooldown"
                        elseif name == "main" and not a.gcd and not a.anyList then
                            out[#out + 1] = where .. " line " .. i .. ": " .. line[1] .. " is off the global cooldown"
                        end
                        if line.when ~= nil and type(line.when) ~= "function" then
                            out[#out + 1] = where .. " line " .. i .. ": when is not a function"
                        end
                    end
                end
            end
        end
    end
    return out
end

function Board.Shield()
    local v = Press.Kick.Shield()
    if v ~= nil then
        Board.shield, Board.dirty = v, false
    elseif Board.dirty then
        Board.shield = nil
    end
    return Board.shield
end

local function off(s, why)
    Board.on, Board.why, Board.swap = false, why, false
    s.boardSafe = false
    return nil
end

function Board.Lists(spec, s)
    local set = Press.board[Press.class]
    if not set then return off(s, "no Sword and Board list for this class") end
    if Press.db.board == false then return off(s, "turned off") end
    if set.skip[spec.key] then return off(s, spec.name .. " keeps its own list") end
    if s.stance ~= set.stance then
        return off(s, (s.stance == nil) and "stance not known" or "not in the defensive stance")
    end
    local shield = Board.Shield()
    if shield ~= true then return off(s, (shield == false) and "no shield on" or "shield not known") end
    if not Board.on then Board.since = s.now end
    Board.on, Board.why = true, "shield on, defensive stance"

    local ok, safe = pcall(set.safe, s)
    safe = ok and safe == true and Press.db.boardSwap ~= false
    if not safe then Board.unsafeAt = s.now end
    local calmFrom = Board.unsafeAt
    if Board.since > calmFrom then calmFrom = Board.since end
    Board.swap = safe and (s.now - calmFrom >= set.calm) and (s.now - Board.since >= set.hold)
    s.boardSafe = Board.swap
    return s.pvp and set.pvp or set.pve
end

function Board.Report()
    local shield = (Board.shield == true and "yes") or (Board.shield == false and "no") or "not known"
    return string.format("sword and board: %s (%s)  shield=%s  swap back=%s", Board.on and "ON" or "off",
        tostring(Board.why), shield, Board.swap and "shown" or ((Press.db.boardSwap == false) and "turned off" or "no"))
end

local function onOrOff(word)
    if word == "on" then return true end
    if word == "off" then return false end
    return nil
end

local function slash(rest)
    local set = Board.Set()
    if not set then
        Press.Print("No sword and board list for this class.")
        return
    end
    local first, second = tostring(rest or ""):lower():match("^(%a*)%s*(%a*)$")
    if first == "swap" then
        local on = onOrOff(second)
        if on == nil then
            Press.Print("Use /press board swap on or off.")
            return
        end
        Press.db.boardSwap = on
        Press.Print("SWAP BACK: " .. (on and "on." or "off."))
        Press.Changed()
    elseif first == "on" or first == "off" then
        Press.db.board = (first == "on")
        Press.Print("Sword and board: " .. first .. ".")
        Press.Changed()
    elseif first == "" then
        Press.Print(string.format("Sword and board: %s. SWAP BACK: %s.", (Press.db.board == false) and "off" or "on",
            (Press.db.boardSwap == false) and "off" or "on"))
        Press.Print("Shield + Defensive Stance = defensive buttons." .. " SWAP BACK = back to your two weapons or your big one.")
    else
        Press.Print("Use /press board on, off, or board swap on, off.")
    end
end
Press.commands.board = slash
Press.commands.snb = slash

Press.OnStart(function()
    if not Board.Set() then return end
    local function changed()
        Board.dirty = true
        if Press.Loop then Press.Loop.MarkDirty() end
    end
    Press.On("PLAYER_EQUIPMENT_CHANGED", changed)
    Press.On("UNIT_INVENTORY_CHANGED", changed, "player")
end)
