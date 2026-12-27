-- Press This: class data: one set of buttons per class, one set of lists per spec.
local ADDON, Press = ...
local Registry = { problems = {} }
Press.Registry = Registry
Press.kits = {}
Press.specs = {}
Press.specOrder = {}
Press.pvp = {}

local LISTS = { "main", "extra", "danger" }
local TAGS = { cooldown = true, defensive = true }

local function problem(text) Registry.problems[#Registry.problems + 1] = text end

function Press.RegisterKit(class, kit)
    if type(class) ~= "string" or type(kit) ~= "table" or type(kit.abilities) ~= "table" then
        problem("bad kit for " .. tostring(class))
        return
    end
    kit.class = class
    kit.gcd = kit.gcd or 1.5
    kit.procs = kit.procs or {}
    kit.auras = kit.auras or {}
    kit.talents = kit.talents or {}
    kit.stances = kit.stances or {}
    for key, a in pairs(kit.abilities) do
        a.key = key
        a.cost = a.cost or 0
        a.cd = a.cd or 0
        if type(a.ids) ~= "table" or #a.ids == 0 then problem(class .. ": " .. key .. " has no spell ids") end
        if a.tag and not TAGS[a.tag] then problem(class .. ": " .. key .. " has an unknown tag " .. tostring(a.tag)) end
        if a.proc and not kit.procs[a.proc] then problem(class .. ": " .. key .. " uses an unknown proc " .. tostring(a.proc)) end
        if type(a.stance) == "string" then a.stance = { [a.stance] = true } end
    end
    Press.kits[class] = kit
end

function Press.RegisterSpec(class, key, spec)
    if type(class) ~= "string" or type(key) ~= "string" or type(spec) ~= "table" then
        problem("bad spec " .. tostring(class) .. "/" .. tostring(key))
        return
    end
    spec.key = key
    spec.class = class
    spec.name = spec.name or key
    spec.priority = spec.priority or 50
    spec.watch = spec.watch or {}
    Press.specs[class] = Press.specs[class] or {}
    Press.specs[class][key] = spec
    local order = {}
    for _, s in pairs(Press.specs[class]) do order[#order + 1] = s end
    table.sort(order, function(a, b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        return a.key < b.key
    end)
    Press.specOrder[class] = order
end

function Press.RegisterPvp(class, set)
    if type(class) ~= "string" or type(set) ~= "table" or type(set.lists) ~= "table" then
        problem("bad PvP set for " .. tostring(class))
        return
    end
    set.class = class
    set.watch = set.watch or {}
    set.tips = set.tips or {}
    Press.pvp[class] = set
end

function Registry.Pvp() return Press.pvp[Press.class] end

local function checkList(out, kit, list, where, name)
    for i, line in ipairs(list) do
        local a = kit.abilities[line[1]]
        local at = where .. "/" .. name .. " line " .. i
        if not a then
            out[#out + 1] = at .. ": unknown button " .. tostring(line[1])
        elseif name == "extra" and a.gcd and not line.side then
            out[#out + 1] = at .. ": " .. line[1] .. " is on the global cooldown"
        elseif name == "main" and not a.gcd and not a.anyList and not line.swing then
            out[#out + 1] = at .. ": " .. line[1] .. " is off the global cooldown"
        end
        if line.when ~= nil and type(line.when) ~= "function" then
            out[#out + 1] = at .. ": when is not a function"
        end
    end
end

local function checkLists(out, kit, lists, where, needed)
    for _, name in ipairs(LISTS) do
        local list = lists[name]
        if type(list) == "table" then
            checkList(out, kit, list, where, name)
        elseif list ~= nil or needed[name] then
            out[#out + 1] = where .. ": no " .. name .. " list"
        end
    end

    if lists.totem ~= nil then
        if type(lists.totem) ~= "table" then
            out[#out + 1] = where .. ": totem is not a list"
        else
            checkList(out, kit, lists.totem, where, "totem")
        end
    end
    if lists.pull ~= nil then
        if type(lists.pull) ~= "table" then
            out[#out + 1] = where .. ": pull is not a list"
        else
            checkList(out, kit, lists.pull, where, "pull")
        end
    end
end
local SPEC_NEEDS = { main = true, extra = true, danger = true }
local PVP_NEEDS = { main = true }

function Registry.Check()
    local out = {}
    for i = 1, #Registry.problems do out[#out + 1] = Registry.problems[i] end
    for class, specs in pairs(Press.specs) do
        local kit = Press.kits[class]
        if not kit then
            out[#out + 1] = class .. ": specs but no kit"
        else
            for key, spec in pairs(specs) do
                if spec.lists then checkLists(out, kit, spec.lists, class .. "/" .. key, SPEC_NEEDS) end
            end
        end
    end
    for class, set in pairs(Press.pvp) do
        local kit = Press.kits[class]
        if not kit then
            out[#out + 1] = class .. ": a PvP set but no kit"
        else
            checkLists(out, kit, set.lists, class .. "/pvp", PVP_NEEDS)

            for foe, tip in pairs(set.tips) do
                for _, row in ipairs(type(tip) == "table" and tip or {}) do
                    if type(row) ~= "table" or type(row[1]) ~= "string" then
                        out[#out + 1] = class .. "/pvp: bad tip row for " .. tostring(foe)
                    else
                        for k = 2, #row do
                            if not kit.abilities[row[k]] then
                                out[#out + 1] = class .. "/pvp: tip for " .. tostring(foe) .. " names an unknown button " .. tostring(row[k])
                            end
                        end
                    end
                end
            end
        end
    end

    if Press.Board then
        local more = Press.Board.Check()
        for i = 1, #more do out[#out + 1] = more[i] end
    end
    for class, kit in pairs(Press.kits) do
        for _, row in ipairs(kit.breaks or {}) do
            if not kit.abilities[row[1]] then out[#out + 1] = class .. ": unknown break button " .. tostring(row[1]) end
        end
    end
    return out
end

function Registry.Kit() return Press.kits[Press.class] end

function Registry.Detect(known, talent, override)
    local order = Press.specOrder[Press.class]
    if not order then return nil, "No list for this class yet" end
    if override and override ~= "auto" then
        local spec = Press.specs[Press.class][override]
        if spec then
            if spec.lists then return spec, "picked by you" end
            return nil, "No list for " .. spec.name .. " yet"
        end
    end
    local probe = { known = known, talent = talent }
    for i = 1, #order do
        local spec = order[i]
        if spec.detect and spec.detect(probe) then
            if spec.lists then return spec, "auto" end
            return nil, "No list for " .. spec.name .. " yet"
        end
    end
    return nil, "No list for this spec yet"
end
