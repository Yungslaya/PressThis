-- Press This: start-up, saved settings, the event hub and the slash command.
local ADDON, Press = ...
PressThis = Press

Press.name = ADDON or "PressThis"
Press.version = "1.0.0"
Press.ready = false
Press.class = nil
Press.commands = {}
BINDING_HEADER_PRESSTHIS = "Press This"

local DEFAULTS = {
    on = true,
    locked = true,
    next = true,                -- the small NEXT key
    cds = "auto",
    aoe = "auto",
    aoeAt = 2,
    def = true,
    use = {},
    hud = true,
    window = {},
    names = false,
    dangerSound = true,
    kick = true,
    kickSound = true,
    pieces = {},
    chars = {},
    settings = {},
    learned = { cd = {}, buff = {}, debuff = {} },
    immune = {},
    pvpMode = "auto",
    pvpTip = true,
    breakAlert = true,
}

local function fill(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            fill(dst[k], v)
        elseif type(dst[k]) ~= type(v) then
            dst[k] = v
        end
    end
end

Press.db = {}
fill(Press.db, DEFAULTS)

function Press.Print(text)
    local line = "|cff40ff8cPress This|r: " .. tostring(text)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(line)
    else
        print(line)
    end
end

-- The hub: one frame for every game event. Names that start with PRESS_ are our own.
local hub = CreateFrame("Frame")
local handlers = {}
Press.hub = hub

function Press.On(event, fn, ...)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        if event:sub(1, 6) ~= "PRESS_" then
            if select("#", ...) > 0 and hub.RegisterUnitEvent then
                pcall(hub.RegisterUnitEvent, hub, event, ...)
            else
                pcall(hub.RegisterEvent, hub, event)
            end
        end
    end
    list[#list + 1] = fn
end

function Press.Emit(event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do list[i](event, ...) end
end

hub:SetScript("OnEvent", function(_, event, ...) Press.Emit(event, ...) end)

local starters = {}
function Press.OnStart(fn) starters[#starters + 1] = fn end

function Press.Char()
    local name = UnitName and UnitName("player") or "?"
    local realm = GetRealmName and GetRealmName() or ""
    local key = tostring(name) .. "-" .. tostring(realm or "")
    local chars = Press.db.chars
    if type(chars[key]) ~= "table" then chars[key] = { spec = "auto" } end
    return chars[key]
end

Press.On("ADDON_LOADED", function(_, name)
    if name ~= Press.name then return end
    if type(PressThisDB) ~= "table" then PressThisDB = {} end
    fill(PressThisDB, DEFAULTS)
    Press.db = PressThisDB
end)

-- A class without buttons here: nothing is built and nothing runs.
function Press.HasClass() return Press.kits[Press.class] ~= nil end

Press.On("PLAYER_LOGIN", function()
    local _, class = UnitClass("player")
    Press.class = class
    if not Press.HasClass() then return end
    for i = 1, #starters do starters[i]() end
    Press.ready = true
    if not Press.db.on then
        Press.Print("Off. Type /press on to show it.")
    elseif not Press.db.met then
        Press.db.met = true
        Press.Print("Ready. Target an enemy to see your next button. Type /press for settings.")
    end
    Press.Emit("PRESS_READY")
end)

function Press.Slash(msg)
    if not Press.ready then
        Press.Print("Press This works on Warriors.")
        return
    end
    msg = tostring(msg or "")
    local word, rest = msg:match("^%s*(%S+)%s*(.-)%s*$")
    if not word then
        Press.Window.Show(not Press.Window.IsShown())
        return
    end
    local fn = Press.commands[word:lower()]
    if fn then
        fn(rest or "")
    else
        Press.Print("Unknown: " .. word .. ". Type /press help")
    end
end

function PressThis_OnCompartment() Press.Slash("") end

SLASH_PRESSTHIS1 = "/pressthis"
SLASH_PRESSTHIS2 = "/press"
SlashCmdList.PRESSTHIS = function(msg) Press.Slash(msg) end
