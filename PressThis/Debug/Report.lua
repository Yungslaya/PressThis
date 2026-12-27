-- Press This: what the addon sees and why it picked a button.
local ADDON, Press = ...

local Report = {}
Press.Report = Report

local function f1(v) return string.format("%.1f", v or 0) end
function Report.Why()
    local spec = Press.Spells.spec
    if not Press.db.on then return "Off. Type /press to turn it on." end
    if not (spec and spec.lists) then return tostring(Press.Spells.specWhy) .. "." end
    local now = GetTime()
    local s = Press.State.Build(now)
    local trace = {}
    local lists = Press.Loop.Lists(spec, s)
    local key, wait = Press.Picker.First(lists.main, s, 1.0, trace)
    local parts = { spec.name .. (lists.board and ", Sword and Board" or "") .. (lists.pvp and ", PvP." or ".") }
    if key then
        local when = (wait > 0) and (" in " .. f1(wait)) or " now"
        parts[#parts + 1] = "NOW: " .. Press.Spells.Name(key) .. when .. "."
    else
        parts[#parts + 1] = "NOW: nothing."
    end
    local shown = 0
    for i = 1, #trace do
        local row = trace[i]
        if row.verdict ~= "SKIP" then break end
        local quiet = lists.main[i] and lists.main[i].quiet and row.why == "when"
        if row.why ~= "unknown" and row.why ~= "level" and not quiet and shown < 3 then
            local text = Press.Spells.Name(row.key) .. ": " .. Press.Picker.WORDS[row.why]
            if row.why == "cooldown" then text = text .. " " .. f1(row.detail) end
            parts[#parts + 1] = text .. "."
            shown = shown + 1
        end
    end
    local extra = Press.Picker.First(lists.extra, s, 0)
    if extra then parts[#parts + 1] = "Extra: " .. Press.Spells.Name(extra) .. "." end
    local powerWord = (Press.Registry.Kit().power == "MANA") and "Mana" or "Rage"
    if s.rageKnown then
        parts[#parts + 1] = powerWord .. " " .. tostring(s.rage) .. "."
    else
        parts[#parts + 1] = powerWord .. " hidden."
    end
    if Press.Hidden.Status() ~= "ok" and s.combat then parts[#parts + 1] = "Limited." end
    return table.concat(parts, " ")
end


Press.commands.why = function() Press.Print(Report.Why()) end
