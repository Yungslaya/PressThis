-- Press This: what you can type after /press.
local ADDON, Press = ...
local C = Press.commands

local Toggles = Press.Toggles
local changed = Press.Changed

C.toggle = function()
    Press.db.on = not Press.db.on
    Press.Print(Press.db.on and "On." or "Off.")
    changed()
end
C.on = function() Press.db.on = true; Press.Print("On."); changed() end
C.off = function() Press.db.on = false; Press.Print("Off."); changed() end

C.unlock = function()
    Press.Display.SetUnlocked(true)
    Press.Print("Unlocked. Drag the keys, then /press lock.")
end
C.lock = function()
    Press.Display.SetUnlocked(false)
    Press.Print("Locked.")
end
C.reset = function()
    Press.Display.Reset()
    Press.Print("Keys back to the start spots.")
end

local function pieceNumber(rest, field, lo, hi, word)
    local name, value = rest:match("^(%a+)%s+([%d%.]+)$")
    if not name then value = rest:match("^([%d%.]+)$") end
    value = tonumber(value)
    if name then
        name = name:lower()
        if not Press.Display.pieces[name] then
            Press.Print("Keys: now, next, extra, danger, kick.")
            return
        end
    end
    if not value or value < lo or value > hi then
        Press.Print(string.format("Use /press %s %s to %s (or: %s now %s).", word, tostring(lo), tostring(hi), word, (hi < 1.2) and "0.8" or "1.2"))
        return
    end
    Press.Display.Set(field, value, name)
    Press.Print(string.format("%s %s: %s.", name and (name:upper()) or "All", word, tostring(value)))
end
C.size = function(rest)
    pieceNumber(rest, "scale", 0.8, 2.0, "size")
end
C.scale = C.size
C.alpha = function(rest) pieceNumber(rest, "alpha", 0.3, 1, "alpha") end

C.next = function(rest)
    rest = rest:lower()
    if rest ~= "on" and rest ~= "off" then
        Press.Print("Use /press next on or off.")
        return
    end
    Press.db.next = (rest == "on")
    Press.Print("NEXT key: " .. rest .. ".")
    changed()
end

C.cds = function(rest)
    if not Toggles.Set("cds", rest:lower()) then
        Press.Print("Use /press cds auto, on or off. Now: " .. Toggles.Get("cds") .. ".")
        return
    end
    Press.Print(Toggles.Line("cds"))
end

C.aoe = function(rest)
    rest = rest:lower()
    if rest == "1" or rest == "one" then rest = "single" end
    if rest == "pack" then rest = "aoe" end
    if tonumber(rest) then
        if not Toggles.SetAoeAt(tonumber(rest)) then
            Press.Print(string.format("Use /press aoe %d to %d.", Toggles.AOE_MIN, Toggles.AOE_MAX))
            return
        end
        Press.Print("AoE at " .. Toggles.AoeAt() .. " enemies.")
        return
    end
    if not Toggles.Set("aoe", rest) then
        Press.Print(string.format("Use /press aoe auto, single or aoe (or a number: AoE at %d enemies). Now: %s.",
            Toggles.AoeAt(), Toggles.Get("aoe")))
        return
    end
    Press.Print(Toggles.Line("aoe"))
end

C.def = function(rest)
    if not Toggles.Set("def", rest:lower()) then
        Press.Print("Use /press def on or off. Now: " .. Toggles.Get("def") .. ".")
        return
    end
    Press.Print(Toggles.Line("def"))
end

C.buttons = function()
    Press.db.hud = not Press.db.hud
    Press.Print("Switch buttons: " .. (Press.db.hud and "shown." or "hidden."))
    changed()
end

C.options = function()
    Press.Window.Show(true)
    Press.Print("Settings are open.")
end
C.config = C.options

C.spec = function(rest)
    rest = rest:lower()

    local pick = (rest == "auto") and "auto" or nil
    local names = {}
    for key in pairs(Press.specs[Press.class] or {}) do
        names[#names + 1] = key
        if #rest >= 3 and key:sub(1, #rest) == rest then pick = key end
    end
    table.sort(names)
    names[#names + 1] = "auto"
    if not pick then
        Press.Print("Use /press spec " .. table.concat(names, ", ") .. ".")
        return
    end
    Press.Char().spec = pick
    Press.Spells.PickSpec()
    local spec = Press.Spells.spec
    Press.Print(spec and ("List: " .. spec.name .. ".") or (tostring(Press.Spells.specWhy) .. "."))
    changed()
end

C.names = function()
    Press.db.names = not Press.db.names
    Press.Print("Spell name: " .. (Press.db.names and "on." or "off."))
    changed()
end

C.sound = function(rest)
    rest = rest:lower()
    local on
    if rest == "on" then on = true
    elseif rest == "off" then on = false
    elseif rest == "" then on = (Press.db.dangerSound == false)
    else
        Press.Print("Use /press sound on or off.")
        return
    end
    Press.Display.SetDangerSound(on)
    Press.Print("Danger sound: " .. (on and "on." or "off."))
end

C.kick = function(rest)
    rest = rest:lower()
    local sound, word = rest:match("^(sound)%s*(%a*)$")
    if not sound then word = rest end
    local now = sound and (Press.db.kickSound ~= false) or (not sound and Press.db.kick ~= false)
    local on
    if word == "on" then on = true
    elseif word == "off" then on = false
    elseif word == "" then on = not now
    else
        Press.Print("Use /press kick on or off (kick sound on or off for its sound).")
        return
    end
    if sound then
        Press.Display.SetKickSound(on)
        Press.Print("Kick sound: " .. (on and "on." or "off."))
    else
        Press.Display.SetKick(on)
        Press.Print("Kick alert: " .. (on and "on." or "off."))
    end
end

local function onOrOff(word, now)
    if word == "on" then return true end
    if word == "off" then return false end
    if word == "" then return not now end
    return nil
end

C.pvp = function(rest)
    local first, second = rest:lower():match("^(%a+)%s*(%a*)$")
    if first == "tip" then
        local on = onOrOff(second, Press.db.pvpTip ~= false)
        if on == nil then
            Press.Print("Use /press pvp tip on or off.")
            return
        end
        Press.db.pvpTip = on
        Press.Print("Class tip: " .. (on and "on." or "off."))
        changed()
        return
    end
    if first == "on" then first = "auto" end
    if not Toggles.Set("pvpMode", first or "") then
        Press.Print("Use /press pvp auto or off. Now: " .. Toggles.Get("pvpMode") .. ".")
        return
    end
    Press.Print(Toggles.Line("pvpMode"))
end

C["break"] = function(rest)
    local on = onOrOff(rest:lower(), Press.db.breakAlert ~= false)
    if on == nil then
        Press.Print("Use /press break on or off.")
        return
    end
    Press.db.breakAlert = on
    Press.Print("Break alert: " .. (on and "on." or "off."))
    changed()
end

C.test = function()
    Press.Display.SetTest(not Press.Display.test)
    Press.Print(Press.Display.test and "Test keys on. /press test again to hide." or "Test keys off.")
end

Press.HELP = {
    "/press - the settings window",
    "/press on, off - show or hide everything",
    "/press why - why this button",
    "/press unlock, lock, reset - move the keys",
    "/press size 0.8-2 - bigger or smaller (one key: size danger 1.2)",
    "/press alpha 0.3-1 - how solid the keys are",
    "/press next on, off - the small NEXT key",
    "/press cds auto, on, off - big cooldowns",
    "/press aoe auto, single, aoe - one enemy or a pack (aoe 3: from 3 enemies)",
    "/press def on, off - Last Stand and Shield Wall",
    "/press spec leveling, fury, arms, protection, auto - which list",
    "/press pvp auto, off - buttons against enemy players (pvp tip on, off)",
    "/press board on, off - shield and Defensive Stance: defensive buttons (board swap on, off)",
    "/press kick on, off - KICK when an enemy casts (kick sound on, off)",
    "/press break on, off - Berserker Rage when you are feared",
    "/press sound on, off - danger sound",
    "/press names, buttons - spell names, the switches under NOW",
    "/press immune clear - forget which enemies cannot bleed",
    "/press test - sample keys",
}
C.help = function()
    for i = 1, #Press.HELP do Press.Print(Press.HELP[i]) end
end
