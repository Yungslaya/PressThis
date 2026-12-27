-- Press This: finds the key each button is on.
local ADDON, Press = ...
local Safe = Press.Safe
local num, plain = Safe.num, Safe.plain

local Keybinds = { stale = true, pages = {}, side = {}, offset = 0, stats = { slots = 0, macros = 0 } }
Press.Keybinds = Keybinds

local BARS = {
    { 61, "MULTIACTIONBAR1BUTTON" },
    { 49, "MULTIACTIONBAR2BUTTON" },
    { 25, "MULTIACTIONBAR3BUTTON" },
    { 37, "MULTIACTIONBAR4BUTTON" },
    { 145, "MULTIACTIONBAR5BUTTON" },
    { 157, "MULTIACTIONBAR6BUTTON" },
    { 169, "MULTIACTIONBAR7BUTTON" },
}
local STANCE_PAGES = 5

function Keybinds.Short(key)
    if type(key) ~= "string" or key == "" then return nil end
    local k = key:upper()
    k = k:gsub("SHIFT%-", "S"):gsub("CTRL%-", "C"):gsub("ALT%-", "A"):gsub("META%-", "M")
    k = k:gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD")
    k = k:gsub("BUTTON(%d+)", "M%1"):gsub("NUMPAD", "N")
    k = k:gsub("BACKSPACE", "Bs"):gsub("SPACE", "Sp"):gsub("ESCAPE", "Esc"):gsub("DELETE", "Del")
    k = k:gsub("INSERT", "Ins"):gsub("PAGEUP", "PU"):gsub("PAGEDOWN", "PD"):gsub("HOME", "Hm")
    if #k > 5 then k = k:sub(1, 5) end
    return k
end

local CASTS = { ["/cast"] = true, ["/use"] = true, ["/castsequence"] = true, ["/castrandom"] = true,
    ["/userandom"] = true, ["/spell"] = true, ["#showtooltip"] = true, ["#show"] = true }
function Keybinds.MacroSpells(body)
    local out = {}
    if type(body) ~= "string" then return out end
    for line in body:gmatch("[^\r\n]+") do
        local cmd, rest = line:match("^%s*([/#]%a+)%s+(.+)$")
        if cmd and CASTS[cmd:lower()] then
            for part in rest:gmatch("[^;]+") do
                part = part:gsub("%b[]", ""):gsub("reset=%S+", "")
                for name in part:gmatch("[^,]+") do
                    name = name:gsub("%(.-%)%s*$", ""):gsub("^[%s!]+", ""):gsub("%s+$", ""):lower()
                    if name ~= "" then out[#out + 1] = name end
                end
            end
        end
    end
    return out
end

local names = {}
local function readNames()
    for k in pairs(names) do names[k] = nil end
    local kit = Press.Registry.Kit()
    if not kit then return end
    for key in pairs(kit.abilities) do names[Press.Spells.Name(key):lower()] = key end
end

local function rank(e) return (e.short and 0 or 2) + (e.via == "macro text" and 1 or 0) end

local function note(found, key, slot, command, short, binding, via, macro)
    if not key then return end
    local old = found[key]
    local e = { slot = slot, command = command, short = short, binding = binding, via = via, macro = macro }
    if not old or rank(e) < rank(old) then found[key] = e end
end

local function read(found, slot, command)
    if not GetActionInfo then return end
    local kind, id, sub = GetActionInfo(slot)
    kind, id, sub = plain(kind), num(id), plain(sub)
    if kind ~= "spell" and kind ~= "macro" then return end
    local binding = GetBindingKey and plain(GetBindingKey(command))
    local short = Keybinds.Short(binding)
    Keybinds.stats.slots = Keybinds.stats.slots + 1
    if kind == "spell" then
        note(found, id and Press.Spells.keyOf[id], slot, command, short, binding, "spell")
        return
    end
    Keybinds.stats.macros = Keybinds.stats.macros + 1
    local name = GetActionText and plain(GetActionText(slot))
    if type(name) ~= "string" or name == "" then name = nil end

    local spell
    if sub == "spell" then
        spell = id
    elseif id and GetMacroSpell then
        spell = num(GetMacroSpell(id))
    end
    if not spell and name and GetMacroSpell then spell = num(GetMacroSpell(name)) end
    note(found, spell and Press.Spells.keyOf[spell], slot, command, short, binding, "macro", name)
    local body
    if GetMacroBody then
        if name then body = plain(GetMacroBody(name)) end
        if not body and id and sub ~= "spell" then body = plain(GetMacroBody(id)) end
    end
    local list = Keybinds.MacroSpells(body)
    for i = 1, #list do note(found, names[list[i]], slot, command, short, binding, "macro text", name) end
end

function Keybinds.Rebuild()
    Keybinds.stale, Keybinds.built = false, true
    Keybinds.stats.slots, Keybinds.stats.macros = 0, 0
    readNames()
    local pages, side = {}, {}

    local page = GetActionBarPage and num(GetActionBarPage()) or 1
    for offset = 0, STANCE_PAGES do
        local first = (offset > 0) and (72 + (offset - 1) * 12) or ((page - 1) * 12)
        local found = {}
        for n = 1, 12 do read(found, first + n, "ACTIONBUTTON" .. n) end
        pages[offset] = found
    end
    for _, bar in ipairs(BARS) do
        for n = 1, 12 do read(side, bar[1] + n - 1, bar[2] .. n) end
    end
    Keybinds.pages, Keybinds.side = pages, side
end

local function fresh()
    if Keybinds.stale and (not Keybinds.built or not (InCombatLockdown and InCombatLockdown())) then Keybinds.Rebuild() end
    local offset = GetBonusBarOffset and num(GetBonusBarOffset())
    if offset then Keybinds.offset = offset end
    return Keybinds.pages[Keybinds.offset] or Keybinds.pages[0] or {}
end

function Keybinds.Find(key)
    local main = fresh()[key]
    local side = Keybinds.side[key]
    if main and side then return (rank(side) < rank(main)) and side or main end
    return main or side
end

function Keybinds.For(key)
    local e = Keybinds.Find(key)
    return e and e.short or nil
end

function Keybinds.Explain(key)
    if not key then return "nothing shown" end
    local e = Keybinds.Find(key)
    local late = Keybinds.stale and " (bars changed in combat: read again after the fight)" or ""
    if e then
        local how = (e.via == "spell") and "spell on the bar" or (e.via .. (e.macro and (' "' .. e.macro .. '"') or ""))
        local where = "slot " .. tostring(e.slot) .. ", " .. e.command .. ", " .. how
        if e.short then return "key " .. e.short .. " (" .. where .. ")" .. late end
        return "no key: found (" .. where .. ") but that button has no key bound" .. late
    end
    for offset, found in pairs(Keybinds.pages) do
        if offset ~= Keybinds.offset and found[key] then
            return "no key: only on another stance bar (slot " .. tostring(found[key].slot) .. ")" .. late
        end
    end
    return string.format("no key: not on a bar that is read (%d buttons read, %d macros)%s",
        Keybinds.stats.slots, Keybinds.stats.macros, late)
end

local function stale() Keybinds.stale = true end
for _, event in ipairs({ "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED", "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS",
    "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_MACROS", "PLAYER_ENTERING_WORLD", "PRESS_SPELLS" }) do
    Press.On(event, stale)
end
