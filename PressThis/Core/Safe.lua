-- Press This: reads the game's answers safely. A hidden answer is never compared or guessed.
local ADDON, Press = ...
local Safe = {}
Press.Safe = Safe

local issecret = issecretvalue

function Safe.isSecret(v)
    if issecret and issecret(v) then return true end
    return false
end

function Safe.plain(v)
    if issecret and issecret(v) then return nil end
    return v
end
local plain = Safe.plain

function Safe.num(v)
    if issecret and issecret(v) then return nil end
    if type(v) == "number" then return v end
    return nil
end

function Safe.bool(v)
    if issecret and issecret(v) then return nil end
    if v == nil then return nil end
    if v then return true end
    return false
end

function Safe.field(t, key)
    if issecret and issecret(t) then return nil end
    if type(t) ~= "table" then return nil end
    return plain(t[key])
end

local Hidden = { handles = {}, state = {}, pending = {}, refused = {} }
Press.Hidden = Hidden
local OWNER = "PressThis"

function Hidden.Lib()
    if Hidden.lib == nil then
        Hidden.lib = (LibStub and LibStub("LibHiddenValues-1.0", true)) or false
        if Hidden.lib and Hidden.lib.OnCapability then
            Hidden.lib:OnCapability(OWNER, function(kind, state)
                Hidden.state[kind] = state
                Press.Emit("PRESS_BAND", kind)
            end)
        end
    end
    return Hidden.lib or nil
end

local function sink() Press.Emit("PRESS_BAND") end

function Hidden.Watch(name, spec)
    local lib = Hidden.Lib()
    if not lib then return nil end
    if InCombatLockdown and InCombatLockdown() then
        Hidden.pending[name] = spec
        return nil
    end
    local old = Hidden.handles[name]
    if old then old:Release() end
    Hidden.handles[name] = nil
    Hidden.pending[name] = nil
    local h, code = lib:Watch(OWNER, spec, sink)
    Hidden.refused[name] = (not h) and tostring(code) or nil
    if h then
        Hidden.handles[name] = h
        if Hidden.paused then h:SetPaused(true) end
    end
    return h
end

function Hidden.Drop(name)
    local h = Hidden.handles[name]
    if h then h:Release() end
    Hidden.handles[name] = nil
    Hidden.pending[name] = nil
end

function Hidden.Get(name)
    local h = Hidden.handles[name]
    if not h then return nil end
    return h:Get()
end

function Hidden.SetPaused(on)
    on = on and true or false
    if Hidden.paused == on then return end
    Hidden.paused = on
    for _, h in pairs(Hidden.handles) do h:SetPaused(on) end
end

function Hidden.Detail()
    if not Hidden.Lib() then return "library missing" end
    local parts = {}
    for _, name in ipairs({ "rage", "hp", "thp" }) do
        local h = Hidden.handles[name]
        if h then
            local state, reason = h:State()
            parts[#parts + 1] = name .. " " .. tostring(state) .. (reason and ("/" .. tostring(reason)) or "")
        elseif Hidden.refused[name] then
            parts[#parts + 1] = name .. " refused/" .. Hidden.refused[name]
        elseif Hidden.pending[name] then
            parts[#parts + 1] = name .. " waiting for combat to end"
        end
    end
    return table.concat(parts, ", ")
end

function Hidden.Status()
    if not Hidden.Lib() then return "none" end
    local h = Hidden.handles.rage
    if not h then return "limited" end
    local state = h:State()
    if state == "live" or state == "paused" then return "ok" end
    return "limited"
end

Press.On("PLAYER_REGEN_ENABLED", function()
    for name, spec in pairs(Hidden.pending) do Hidden.Watch(name, spec) end
end)
Press.On("PLAYER_LOGOUT", function()
    local lib = Hidden.Lib()
    if lib and lib.ReleaseAll then lib:ReleaseAll(OWNER) end
    Hidden.handles = {}
end)
