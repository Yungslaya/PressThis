-- Press This: you lost control and a button gets you out.
local ADDON, Press = ...
local num = Press.Safe.num

local Control = { count = 0, known = false, key = nil, word = nil, why = "not asked yet" }
Press.Control = Control

function Control.Read()
    local L = C_LossOfControl
    local fn = L and L.GetActiveLossOfControlDataCount
    local n = nil
    if type(fn) == "function" then
        local ok, v = pcall(fn)
        if ok then n = num(v) end
    end
    Control.count, Control.known = n or 0, n ~= nil
    return Control.count, Control.known
end

function Control.Pick(s)
    Control.Read()
    Control.key, Control.word = nil, nil
    if Press.db.breakAlert == false then
        Control.why = "break alert is off"
        return nil
    end
    if not Control.known then
        Control.why = "the game will not say"
        return nil
    end
    if Control.count < 1 then
        Control.why = "you have control"
        return nil
    end
    local kit = Press.Registry.Kit()
    local list = kit and kit.breaks
    if not list then
        Control.why = "no button for this class"
        return nil
    end
    local key, _, index = Press.Picker.First(list, s, 0)
    if not key then
        Control.why = "no button ready"
        return nil
    end
    if Press.Procs.Usable(key) ~= true then
        Control.why = "the game does not say it can be pressed"
        return nil
    end
    Control.key, Control.word, Control.why = key, list[index].word or "BREAK", "shown"
    return Control.key, Control.word
end

function Control.Report()
    return string.format("control: %s effects on you  break alert=%s  shown=%s (%s)",
        Control.known and tostring(Control.count) or "?", (Press.db.breakAlert == false) and "off" or "on",
        tostring(Control.key or "-"), tostring(Control.why))
end

local function changed() Press.Emit("PRESS_CONTROL") end
Press.On("LOSS_OF_CONTROL_ADDED", changed)
Press.On("LOSS_OF_CONTROL_UPDATE", changed)
Press.On("PLAYER_CONTROL_LOST", changed)
Press.On("PLAYER_CONTROL_GAINED", changed)
