-- Press This: the settings window.
local ADDON, Press = ...
local Toggles, Look = Press.Toggles, Press.Look

local Window = { controls = {}, rows = {}, keys = {}, pages = {}, tabs = {}, page = "start", offset = 0, busy = false }
Press.Window = Window
local W, H, PAD = 640, 590, 22
local PAGE_W = W - 2 * PAD
local ROWS, ROW_H = 8, 46
local LABEL_W = 170

local function label(parent, size, color, words, bold)
    local fs = Look.Text(parent, size, color, bold)
    fs:SetJustifyH("LEFT")
    Look.Put(fs, words)
    return fs
end

-- A row of keys, one of them lit.
local function choice(parent, options, w, h, size, get, set)
    local c = CreateFrame("Frame", nil, parent)
    c.buttons = {}
    c:SetSize(#options * (w + 4) - 4, h)
    for i, opt in ipairs(options) do
        local value = opt[1]
        local b = Look.Button(c, w, h, opt[2], size, function()
            set(value)
            Window.Refresh()
        end)
        b:SetPoint("LEFT", c, "LEFT", (i - 1) * (w + 4), 0)
        c.buttons[value] = b
    end
    function c.refresh()
        local now = c.value and c.value() or get()
        for value, b in pairs(c.buttons) do Look.Paint(b, value == now) end
    end
    return c
end

local function onOff(parent, get, set, yes, no)
    return choice(parent, { { true, yes or "On" }, { false, no or "Off" } }, 82, 32, 14, get, set)
end

-- A number with a minus key and a plus key.
local function stepper(parent, lo, hi, step, get, set, show)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(190, 32)
    local function add(d)
        local v = math.floor((get() + d) / step + 0.5) * step
        if v >= lo - step / 4 and v <= hi + step / 4 then set(v) end
        Window.Refresh()
    end
    s.less = Look.Button(s, 42, 32, "-", 20, function() add(-step) end)
    s.less:SetPoint("LEFT", s, "LEFT", 0, 0)
    s.more = Look.Button(s, 42, 32, "+", 20, function() add(step) end)
    s.more:SetPoint("LEFT", s, "LEFT", 148, 0)
    s.value = label(s, 16, Look.WHITE, "", true)
    s.value:SetPoint("CENTER", s, "LEFT", 95, 0)
    function s.refresh() Look.Put(s.value, show(get())) end
    return s
end

-- One line of a page: a name on the left, a control, small words under it.
local function row(page, y, name, control, hint)
    local head = label(page, 16, Look.WHITE, name, true)
    head:SetPoint("LEFT", page, "TOPLEFT", 0, y - 16)
    control:SetPoint("TOPLEFT", page, "TOPLEFT", LABEL_W, y)
    if hint then
        local note = label(page, 13, Look.SOFT, hint)
        note:SetPoint("LEFT", control, "RIGHT", 14, 0)
    end
end

local function saved(field, after)
    return function() return Press.db[field] ~= false end, function(v)
        Press.db[field] = v
        if after then after(v) end
        Press.Changed()
    end
end

-- ---------------------------------------------------------------- page: Start
local PARTS = {
    { "now", "NOW", Look.GREEN, "Green: press it. Grey with a number: wait." },
    { "next", "NEXT", Look.GREY, "What comes after it, if nothing changes." },
    { "extra", "SIDE KEY", Look.GREEN, "Press it together with NOW. Bloodrage, Heroic Strike." },
    { "danger", "DANGER", Look.RED, "You are low. Last Stand, Shield Wall, or shield up." },
    { "kick", "KICK", Look.ORANGE, "An enemy near you is casting. Stop it." },
}
local function buildStart(page)
    local head = label(page, 15, Look.SOFT, "The white key in the corner is the key on your own bars.")
    head:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -2)
    page.icons = {}
    for i, def in ipairs(PARTS) do
        local y = -50 - (i - 1) * 74
        local icon = page:CreateTexture(nil, "ARTWORK", nil, 0)
        icon:SetSize(46, 46)
        icon:SetPoint("LEFT", page, "TOPLEFT", 8, y - 12)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local rim = Look.Picture(page, "rim", "ARTWORK", 1)
        rim:SetPoint("CENTER", icon, "CENTER", 0, 0)
        rim:SetSize(57, 57)
        rim:SetVertexColor(def[3][1], def[3][2], def[3][3], 1)
        page.icons[def[1]] = icon
        local name = label(page, 19, def[1] == "next" and Look.SOFT or def[3], def[2], true)
        name:SetPoint("LEFT", page, "TOPLEFT", 82, y - 2)
        local words = label(page, 15, Look.WHITE, def[4])
        words:SetPoint("LEFT", page, "TOPLEFT", 82, y - 26)
    end
    Window.controls.test = Look.Button(page, 150, 36, "Show test keys", 14, function()
        Press.Display.SetTest(not Press.Display.test)
        Window.Refresh()
    end)
    Window.controls.test:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 6)
    page.list = label(page, 15, Look.WHITE, "")
    page.list:SetPoint("LEFT", Window.controls.test, "RIGHT", 16, 0)
end

local function refreshStart(page)
    local sample = Press.Registry.Kit().sample
    for name, icon in pairs(page.icons) do icon:SetTexture(Press.Spells.Icon(name == "kick" and "pummel" or sample[name])) end
    Look.Paint(Window.controls.test, Press.Display.test)
    local spec = Press.Spells.spec
    Look.Put(page.list, spec and ("Your list right now: " .. spec.name) or tostring(Press.Spells.specWhy))
end

-- ---------------------------------------------------------------- page: Fight
local function buildFight(page)
    local C = Window.controls
    local function switch(y, name, hint)
        local options = {}
        for i, value in ipairs(Toggles.ORDER[name]) do options[i] = { value, Toggles.WORDS[value] } end
        C[name] = choice(page, options, 82, 32, 14, function() return Toggles.Get(name) end, function(v) Toggles.Set(name, v) end)
        row(page, y, Toggles.NAMES[name], C[name], hint)
    end
    local options = { { "auto", "Auto" } }
    for _, spec in ipairs(Press.specOrder[Press.class]) do table.insert(options, 2, { spec.key, spec.short or spec.name }) end
    C.spec = choice(page, options, 82, 32, 13, function() return Press.Char().spec or "auto" end, function(v)
        Press.Char().spec = v
        Press.Spells.PickSpec()
        Press.Changed()
    end)
    row(page, 0, "List", C.spec)
    switch(-46, "cds", "Auto: elites and packs.")
    switch(-92, "aoe", "Auto: counts your enemies.")
    C.aoeAt = stepper(page, Toggles.AOE_MIN, Toggles.AOE_MAX, 1, Toggles.AoeAt, Toggles.SetAoeAt, function(v) return v .. " enemies" end)
    row(page, -138, "Pack from", C.aoeAt)
    switch(-184, "def", "Last Stand and Shield Wall.")
    switch(-230, "pvpMode", "Auto: when you target an enemy player.")
    C.pvpTip = onOff(page, saved("pvpTip"))
    row(page, -276, "Class tip", C.pvpTip, "What to do against that class.")
    C.board = onOff(page, saved("board"))
    row(page, -322, "Sword and board", C.board, "Shield and Defensive Stance: tank buttons.")
    C.breakAlert = onOff(page, saved("breakAlert"))
    row(page, -368, "Fear alert", C.breakAlert, "Berserker Rage when you are feared.")
    local keys = label(page, 13, Look.SOFT, "Keys for Cooldowns, AoE and Defensives: Esc, Options, Keybindings, AddOns.")
    keys:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 8)
end

-- ---------------------------------------------------------------- page: Buttons
local function scrollBy(delta)
    local max = math.max(0, #Window.keys - ROWS)
    local to = math.min(max, math.max(0, Window.offset + delta))
    if to ~= Window.offset then
        Window.offset = to
        Window.Refresh()
    end
end
Window.ScrollBy = scrollBy

local function buildButtons(page)
    page.hint = label(page, 14, Look.SOFT, "Never: do not show it.  Always: even with Cooldowns off.  Elite: only on elites.")
    page.hint:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -2)
    local options = {}
    for n, value in ipairs(Toggles.USES) do options[n] = { value, Toggles.USE_WORDS[value] } end
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, page)
        r:SetSize(PAGE_W - 50, ROW_H - 4)
        r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -28 - (i - 1) * ROW_H)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(34, 34)
        r.icon:SetPoint("LEFT", r, "LEFT", 4, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.rim = Look.Picture(r, "rim", "ARTWORK", 1)
        r.rim:SetPoint("CENTER", r.icon, "CENTER", 0, 0)
        r.rim:SetSize(42, 42)
        r.rim:SetVertexColor(Look.GREY[1], Look.GREY[2], Look.GREY[3], 1)
        r.name = label(r, 16, Look.WHITE, "", true)
        r.name:SetPoint("LEFT", r, "LEFT", 54, 8)
        r.name:SetWidth(200)
        r.name:SetWordWrap(false)
        r.tag = label(r, 12, Look.SOFT, "")
        r.tag:SetPoint("LEFT", r, "LEFT", 54, -10)
        r.use = choice(r, options, 66, 30, 13, function() return r.key and Toggles.Use(r.key) or "auto" end,
            function(value) if r.key then Toggles.SetUse(r.key, value) end end)
        r.use:SetPoint("RIGHT", r, "RIGHT", 0, 0)
        Window.rows[i] = r
    end
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel", function(_, delta) scrollBy((delta > 0) and -1 or 1) end)
    for _, def in ipairs({ { "up", "TOPRIGHT", -30, -ROWS + 1 }, { "down", "BOTTOMRIGHT", 52, ROWS - 1 } }) do
        local b = Look.Button(page, 38, 60, "", 14, function() scrollBy(def[4]) end)
        b:SetPoint(def[2], page, def[2], 0, def[3])
        b.arrow = Look.Picture(b, def[1], "ARTWORK")
        b.arrow:SetSize(26, 26)
        b.arrow:SetPoint("CENTER", b, "CENTER", 0, 2)
        page[def[1]] = b
    end
    page.count = label(page, 14, Look.SOFT, "")
    page.count:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 8)
end

local TAGS = { cooldown = "big cooldown", defensive = "defensive" }
local function refreshButtons(page)
    local kit = Press.Registry.Kit()
    -- the ones you know first
    local known, rest = {}, {}
    for _, key in ipairs(Toggles.Abilities()) do
        local to = Press.Spells.known[key] and known or rest
        to[#to + 1] = key
    end
    for i = 1, #rest do known[#known + 1] = rest[i] end
    Window.keys = known
    Window.offset = math.min(Window.offset, math.max(0, #known - ROWS))
    for i = 1, ROWS do
        local r = Window.rows[i]
        local key = known[Window.offset + i]
        r.key = key
        r:SetShown(key ~= nil)
        if key then
            local a = kit.abilities[key]
            local learned = Press.Spells.known[key]
            r.icon:SetTexture(Press.Spells.Icon(key))
            r.icon:SetDesaturated(not learned)
            Look.Put(r.name, Press.Spells.Name(key))
            r.name:SetPoint("LEFT", r, "LEFT", 54, (a.tag or not learned) and 8 or 0)
            Look.Put(r.tag, not learned and "not learned yet" or TAGS[a.tag] or "")
            r.use.buttons.always:SetShown(a.tag == "cooldown")
            r.use.buttons.elite:SetShown(a.tag == "cooldown")
            r.use.refresh()
        end
    end
    local more = #known > ROWS
    page.up:SetShown(more)
    page.down:SetShown(more)
    Look.Put(page.count, string.format("%d to %d of %d", math.min(#known, Window.offset + 1), math.min(#known, Window.offset + ROWS), #known))
end

-- ---------------------------------------------------------------- page: Look
local function pieceValue(field)
    local now = Press.db.pieces.now
    return math.floor((tonumber(type(now) == "table" and now[field]) or 1) * 10 + 0.5) / 10
end
local function buildLook(page)
    local C, D = Window.controls, Press.Display
    C.on = onOff(page, saved("on"))
    row(page, 0, "Show Press This", C.on)
    C.next = onOff(page, saved("next"))
    row(page, -44, "NEXT key", C.next)
    C.names = onOff(page, function() return Press.db.names and true or false end, function(v)
        Press.db.names = v
        Press.Changed()
    end)
    row(page, -88, "Spell names", C.names, "Under the NOW key.")
    C.hud = onOff(page, saved("hud"))
    row(page, -132, "Switches", C.hud, "CD and AoE under the NOW key.")
    C.sound = onOff(page, function() return Press.db.dangerSound ~= false end, D.SetDangerSound)
    row(page, -176, "Danger sound", C.sound)
    C.kick = onOff(page, function() return Press.db.kick ~= false end, D.SetKick)
    row(page, -220, "KICK key", C.kick)
    C.kickSound = onOff(page, function() return Press.db.kickSound ~= false end, D.SetKickSound)
    row(page, -264, "Kick sound", C.kickSound)
    C.lock = choice(page, { { false, "Locked" }, { true, "Move" } }, 82, 32, 14, function() return D.unlocked end, D.SetUnlocked)
    row(page, -308, "Move the keys", C.lock)
    C.reset = Look.Button(page, 82, 32, "Reset", 14, function()
        D.Reset()
        Window.Refresh()
    end)
    C.reset:SetPoint("LEFT", C.lock, "RIGHT", 14, 0)
    C.scale = stepper(page, 0.8, 2.0, 0.1, function() return pieceValue("scale") end, function(v) D.Set("scale", v) end,
        function(v) return string.format("%d%%", v * 100 + 0.5) end)
    row(page, -352, "Size", C.scale)
    C.alpha = stepper(page, 0.3, 1.0, 0.1, function() return pieceValue("alpha") end, function(v) D.Set("alpha", v) end,
        function(v) return string.format("%d%%", v * 100 + 0.5) end)
    row(page, -396, "Solid", C.alpha, "100% = not see-through.")
end

-- ---------------------------------------------------------------- the window
local PAGES = {
    { "start", "Start", buildStart, refreshStart }, { "fight", "Fight", buildFight },
    { "buttons", "Buttons", buildButtons, refreshButtons }, { "look", "Look", buildLook },
}

local function build()
    if type(Press.db.window) ~= "table" then Press.db.window = {} end
    local c = Press.db.window
    local f = CreateFrame("Frame", "PressThisWindow", UIParent)
    Window.frame = f
    f:SetSize(W, H)
    f:SetPoint(c.point or "CENTER", UIParent, c.relPoint or "CENTER", c.x or 0, c.y or 40)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        c.point, c.relPoint, c.x, c.y = point, relPoint, x, y
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "PressThisWindow") end
    Look.Nine(f, "panel", 16, "BACKGROUND", -6).color(Look.BODY, 1)
    f.title = label(f, 26, Look.WHITE, "Press", true)
    f.title:SetPoint("LEFT", f, "TOPLEFT", PAD, -36)
    f.title2 = label(f, 26, Look.GREEN, "This", true)
    f.title2:SetPoint("LEFT", f.title, "RIGHT", 7, 0)
    f.close = Look.Button(f, 38, 36, "", 14, function() Window.Show(false) end)
    f.close:SetPoint("RIGHT", f, "TOPRIGHT", -PAD + 6, -36)
    f.close.x = Look.Picture(f.close, "x", "ARTWORK")
    f.close.x:SetSize(24, 24)
    f.close.x:SetPoint("CENTER", f.close, "CENTER", 0, 2)
    for i, def in ipairs(PAGES) do
        local name = def[1]
        local tab = Look.Button(f, 92, 36, def[2], 15, function() Window.SetPage(name) end)
        tab:SetPoint("LEFT", f, "TOPLEFT", 176 + (i - 1) * 98, -36)
        Window.tabs[name] = tab
        local page = CreateFrame("Frame", nil, f)
        page:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -84)
        page:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 14)
        Window.pages[name] = page
        def[3](page)
    end
    f:Hide()
end

local function refreshAll()
    for _, def in ipairs(PAGES) do
        local name = def[1]
        local page = Window.pages[name]
        page:SetShown(name == Window.page)
        Look.Paint(Window.tabs[name], name == Window.page)
        if def[4] then def[4](page) end
    end
    for _, control in pairs(Window.controls) do
        if control.refresh then control.refresh() end
    end
end
function Window.Refresh()
    local f = Window.frame
    if not f or not f:IsShown() or Window.busy then return end
    Window.busy = true
    local ok, why = pcall(refreshAll)
    Window.busy = false
    if not ok then error(why, 0) end
end

function Window.SetPage(name)
    if not Window.pages[name] then return end
    Window.page = name
    Window.Refresh()
end

function Window.Show(on)
    if on and not Window.frame then build() end
    if not Window.frame then return end
    Window.frame:SetShown(on and true or false)
    if on then Window.Refresh() end
end

function Window.IsShown() return (Window.frame and Window.frame:IsShown()) and true or false end

Press.On("PRESS_SETTINGS", Window.Refresh)
Press.On("PRESS_SPEC", function()
    Window.offset = 0
    Window.Refresh()
end)
Press.On("PRESS_SPELLS", Window.Refresh)
