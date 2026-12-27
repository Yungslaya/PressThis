-- Press This: the keys on your screen. NOW, NEXT, the side key, DANGER and KICK.
local ADDON, Press = ...
local Safe, Look = Press.Safe, Press.Look

local Display = { pieces = {}, test = false, unlocked = false, switches = {} }
Press.Display = Display

local LAYOUT = {
    { name = "now",    size = 84, x = 0, y = -110, label = "NOW" },
    { name = "next",   size = 50, follow = "now", side = 1, label = "NEXT" },
    { name = "extra",  size = 58, follow = "now", side = -1, label = "SIDE KEY" },
    { name = "danger", size = 84, follow = "now", above = true, alarm = true, colour = Look.RED, label = "DANGER" },
    { name = "kick",   size = 66, follow = "now", corner = true, alarm = true, kick = true, colour = Look.ORANGE, label = "KICK" },
}
Display.LAYOUT = LAYOUT
Display.defs = {}
for _, def in ipairs(LAYOUT) do Display.defs[def.name] = def end

local RIM = 0.115               -- how far the key reaches past the icon, as a part of its size
local GAP = 12                  -- between two keys
local WORDS = 30                -- room under a key for its word
local OPENER_ALPHA = 0.65       -- before a fight
local PULSE = 0.9
local SOUND_GAP = 3
local SAMPLE_SPELL = 136197
local QUESTION = 134400
local TIMER_NOW = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate
local DIR_UP = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.ElapsedTime
local DIR_DOWN = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime

local function settings(name)
    local all = Press.db.pieces
    if type(all[name]) ~= "table" then all[name] = {} end
    return all[name]
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function scaleOf(name) return clamp(tonumber(settings(name).scale) or 1, 0.5, 3) end
local function half(def, scale) return (def.size / 2 + def.size * RIM) * scale end
local function under(def) return (Press.db.names or def.kick) and WORDS + 16 or WORDS end

-- Where a key sits, from the middle of the screen. Keys follow NOW until you drag them yourself.
local function spot(def)
    local cfg = settings(def.name)
    if tonumber(cfg.x) and tonumber(cfg.y) then return cfg.x, cfg.y end
    if not def.follow then return def.x, def.y end
    local lead = Display.defs[def.follow]
    local lx, ly = spot(lead)
    local ls, ms = scaleOf(lead.name), scaleOf(def.name)
    if def.side then return lx + def.side * (half(lead, ls) + GAP + half(def, ms)), ly end
    local up = ly + half(lead, ls) + under(def) * ms + half(def, ms) + 6
    if def.corner then
        local danger = Display.defs.danger
        local wide = math.max(half(lead, ls), half(danger, scaleOf("danger")))
        return lx + wide + GAP + half(def, ms), up
    end
    return lx, up
end

local function place(piece)
    local f, scale = piece.frame, scaleOf(piece.name)
    local x, y = spot(piece.def)
    f:SetScale(scale)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
end

-- ---------------------------------------------------------------- the small switches under NOW
local SWITCHES = { { name = "cds", label = "CD" }, { name = "aoe", label = "AoE" } }
local SWITCH_WORDS = { auto = "Auto", on = "On", off = "Off", single = "1", aoe = "Pack" }
local SWITCH_COLOURS = { on = Look.LIT, off = { 0.55, 0.16, 0.15 }, single = { 0.52, 0.40, 0.12 }, aoe = { 0.52, 0.40, 0.12 } }
local SWITCH_W, SWITCH_H = 82, 24

function Display.SwitchClick(name, mouse)
    if mouse == "RightButton" then Press.Window.Show(true) else Press.Toggles.Cycle(name) end
end

local function buildSwitches()
    local bar = CreateFrame("Frame", "PressThis_switches", UIParent)
    Display.bar = bar
    bar:SetSize(#SWITCHES * (SWITCH_W + 4) - 4, SWITCH_H)
    bar:SetFrameStrata("MEDIUM")
    for i, def in ipairs(SWITCHES) do
        local b = Look.Button(bar, SWITCH_W, SWITCH_H, def.label, 12, function(mouse) Display.SwitchClick(def.name, mouse) end,
            "PressThis_switch_" .. def.name)
        b:SetPoint("LEFT", bar, "LEFT", (i - 1) * (SWITCH_W + 4), 0)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.def = def
        Display.switches[def.name] = b
    end
    bar:Hide()
    local tag = Look.Button(UIParent, SWITCH_W, SWITCH_H, "PvP: On", 12, function() Press.Window.Show(true) end, "PressThis_pvpTag")
    Display.tag = tag
    tag:SetFrameStrata("MEDIUM")
    Look.Paint(tag, true, { 0.60, 0.14, 0.13 })
    tag:Hide()

    local tip = CreateFrame("Frame", "PressThis_tip", UIParent)
    Display.tip = tip
    tip:SetSize(300, 24)
    tip:SetFrameStrata("MEDIUM")
    tip.text = Look.Text(tip, 18, Look.WHITE, true, "OUTLINE")
    tip.text:SetPoint("CENTER", tip, "CENTER", 0, 0)
    tip:SetScript("OnUpdate", function(self) if not Press.Foe.Tip(GetTime()) then self:Hide() end end)
    tip:Hide()
end

local function placeSwitches()
    local bar, now = Display.bar, Display.pieces.now
    if not bar or not now then return end
    local drop = now.def.size * RIM + (Press.db.names and WORDS + 4 or WORDS)
    bar:SetScale(scaleOf("now"))
    bar:ClearAllPoints()
    bar:SetPoint("TOP", now.frame, "BOTTOM", 0, -drop)
    local tag, tip = Display.tag, Display.tip
    local hud = Press.db.hud ~= false
    tag:SetScale(bar:GetScale())
    tag:ClearAllPoints()
    tag:SetPoint("TOP", bar, hud and "BOTTOM" or "TOP", 0, hud and -3 or 0)
    tip:SetScale(bar:GetScale())
    tip:ClearAllPoints()
    tip:SetPoint("TOP", tag, "BOTTOM", 0, -4)
end

local function drawTip(r, now)
    local tip = Display.tip
    if not tip then return end
    local words = Press.db.on and r.active and r.pvp and not Display.samples and Press.Foe.Tip(now) or nil
    if words then Look.Put(tip.text, words) end
    tip:SetShown(words ~= nil)
end

local function updateSwitches(r)
    if not Display.bar then return end
    Display.tag:SetShown((Press.db.on and r.active and r.pvp) and true or false)
    if not (Press.db.on and Press.db.hud ~= false and r.active) then
        Display.bar:Hide()
        return
    end
    for name, b in pairs(Display.switches) do
        local value = Press.Toggles.Get(name)
        if b.value ~= value then
            b.value = value
            Look.Put(b.text, b.def.label .. ": " .. SWITCH_WORDS[value])
            Look.Paint(b, value ~= "auto", SWITCH_COLOURS[value])
        end
    end
    Display.bar:Show()
end

-- ---------------------------------------------------------------- one key
local function build(def)
    local piece = { name = def.name, def = def, key = nil, readyAt = 0 }
    local size, out = def.size, def.size * RIM
    local f = CreateFrame("Frame", "PressThis_" .. def.name, UIParent)
    piece.frame = f
    f:SetSize(size, size)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(false)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if Display.unlocked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if x and ux then
            local ratio = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local cfg = settings(def.name)
            cfg.x = math.floor(x * ratio - ux + 0.5)
            cfg.y = math.floor(y * ratio - uy + 0.5)
        end
        Display.Place()
    end)

    piece.glow = Look.Picture(f, "glow", "BACKGROUND", -3)
    piece.glow:SetPoint("CENTER", f, "CENTER", 0, 0)
    piece.glow:SetSize(size * 1.92, size * 1.92)
    piece.icon = f:CreateTexture(nil, "ARTWORK")
    piece.icon:SetAllPoints(f)
    piece.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    piece.sweep = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    piece.sweep:SetAllPoints(f)
    piece.sweep:SetDrawEdge(false)
    piece.sweep:SetHideCountdownNumbers(true)

    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints(f)
    top:SetFrameLevel(f:GetFrameLevel() + 5)
    piece.top = top
    piece.rim = Look.Picture(top, "rim", "ARTWORK", 0)
    piece.rim:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
    piece.rim:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
    piece.count = Look.Text(top, math.floor(size * 0.42), Look.WHITE, true, "THICKOUTLINE")
    piece.count:SetPoint("CENTER", top, "CENTER", 0, 0)
    piece.badge = Look.Badge(top, math.floor(math.max(20, size * 0.36)))
    piece.badge:SetPoint("CENTER", f, "BOTTOMRIGHT", -size * 0.06, size * 0.06)
    piece.badge:SetFrameLevel(top:GetFrameLevel() + 2)
    local colour = def.colour or Look.WHITE
    piece.word = Look.Text(top, (size >= 60) and 17 or 14, colour, true, "OUTLINE")
    piece.word:SetPoint("TOP", f, "BOTTOM", 0, -out - 5)
    if def.alarm then
        piece.sub = Look.Text(top, 14, Look.WHITE, true, "OUTLINE")
        piece.sub:SetPoint("TOP", piece.word, "BOTTOM", 0, -1)
    end
    if def.kick then
        -- their spell, in the top left corner, and their cast bar across the icon
        piece.spellEdge = top:CreateTexture(nil, "ARTWORK", nil, 1)
        piece.spellEdge:SetPoint("CENTER", f, "TOPLEFT", 4, -4)
        piece.spellEdge:SetSize(34, 34)
        piece.spellEdge:SetColorTexture(0, 0, 0, 1)
        piece.spell = top:CreateTexture(nil, "ARTWORK", nil, 2)
        piece.spell:SetPoint("CENTER", piece.spellEdge, "CENTER", 0, 0)
        piece.spell:SetSize(30, 30)
        piece.spell:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local bar = CreateFrame("StatusBar", nil, top)
        bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 2, 3)
        bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 3)
        bar:SetHeight(9)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetStatusBarColor(1, 0.75, 0.15, 1)
        bar:SetMinMaxValues(0, 1)
        bar.back = bar:CreateTexture(nil, "BACKGROUND")
        bar.back:SetAllPoints(bar)
        bar.back:SetColorTexture(0, 0, 0, 0.85)
        bar:Hide()
        piece.bar = bar
    end
    piece.label = Look.Text(top, 13, Look.WHITE, true, "OUTLINE")
    piece.label:SetPoint("BOTTOM", f, "TOP", 0, out + 3)
    Look.Put(piece.label, def.label)
    piece.label:Hide()

    f:SetScript("OnUpdate", function(_, elapsed)
        piece.tick = (piece.tick or 0) + elapsed
        if piece.tick < 0.05 then return end
        piece.tick = 0
        local now = GetTime()
        Display.Countdown(piece, now)
        if def.alarm then Display.Pulse(piece, now) end
        if piece.barFrom then Display.BarTick(piece, now) end
    end)
    f:Hide()
    Display.pieces[def.name] = piece
    place(piece)
end

function Display.Pulse(piece, now)
    piece.glow:SetAlpha(0.65 + 0.35 * math.cos(now * 2 * math.pi / PULSE))
end

-- ---------------------------------------------------------------- sounds
local function play(force, setting, stamp, id)
    if not force then
        if Press.db[setting] == false then return false end
        local now = GetTime()
        if Display[stamp] and now - Display[stamp] < SOUND_GAP then return false end
        Display[stamp] = now
    end
    if not id or not PlaySound then return false end
    PlaySound(id, "Master")
    return true
end
function Display.DangerSound(force)
    local K = type(SOUNDKIT) == "table" and SOUNDKIT or {}
    return play(force, "dangerSound", "soundAt", K.RAID_WARNING or K.ALARM_CLOCK_WARNING_3)
end
function Display.KickSound(force)
    local K = type(SOUNDKIT) == "table" and SOUNDKIT or {}
    return play(force, "kickSound", "kickSoundAt", K.ALARM_CLOCK_WARNING_2 or K.ALARM_CLOCK_WARNING_3 or K.RAID_WARNING)
end
function Display.SetDangerSound(on)
    Press.db.dangerSound = on and true or false
    if on then Display.DangerSound(true) end
    Press.Changed()
end
function Display.SetKickSound(on)
    Press.db.kickSound = on and true or false
    if on then Display.KickSound(true) end
    Press.Changed()
end
function Display.SetKick(on)
    Press.db.kick = on and true or false
    Press.Changed()
end

-- ---------------------------------------------------------------- lit or waiting
Display.SOON = 1.6              -- the icon is in full colour this long before you can press it
function Display.Countdown(piece, now)
    local left = piece.readyAt - now
    local label = ""
    if piece.key and left > 0.05 and piece.name ~= "next" then
        label = (left < 3) and string.format("%.1f", left) or string.format("%d", left + 0.5)
    end
    local hold = piece.hold and piece.key and label == ""
    local stamp = hold and "hold" or label
    if stamp == piece.shownWait then return end
    piece.shownWait = stamp
    local ready = (label == "") and not hold and piece.name ~= "next"
    local bright = ready or piece.name == "next" or (piece.name == "now" and not hold and left <= Display.SOON)
    Look.Put(piece.count, label)
    piece.lit = ready
    local c = ready and (piece.def.colour or Look.GREEN) or Look.GREY
    piece.rim:SetVertexColor(c[1], c[2], c[3], 1)
    piece.glow:SetVertexColor(c[1], c[2], c[3], 1)
    piece.glow:SetShown(ready)
    piece.icon:SetDesaturated(not bright)
    if bright then piece.icon:SetVertexColor(1, 1, 1, 1) else piece.icon:SetVertexColor(0.55, 0.55, 0.55, 1) end
end

local function sweep(piece, key, ready)
    local cd = piece.sweep
    local id = key and not ready and piece.name ~= "next" and Press.Spells.id[key]
    if not id then cd:Clear() return end
    if C_Spell and C_Spell.GetSpellCooldownDuration and cd.SetCooldownFromDurationObject then
        local obj = C_Spell.GetSpellCooldownDuration(id)
        if Safe.isSecret(obj) or obj ~= nil then cd:SetCooldownFromDurationObject(obj) return end
    end
    local info = C_Spell and C_Spell.GetSpellCooldown and Safe.plain(C_Spell.GetSpellCooldown(id))
    local start, dur = Safe.num(Safe.field(info, "startTime")), Safe.num(Safe.field(info, "duration"))
    if start and dur and dur > 0 then cd:SetCooldown(start, dur) else cd:Clear() end
end

local READY_SLACK, STEADY = 0.25, 0.3       -- a lit key does not flicker for a blink
local NONE = {}
local OPTS = {}         -- one table, used again and again
-- word and sub: the text under the key. hold: only waiting for rage. sample: no sweep, always redrawn.
local function opts(word, sub, hold, force, sample)
    OPTS.word, OPTS.sub, OPTS.hold, OPTS.force, OPTS.noSweep = word, sub, hold, force or sample, sample
    return OPTS
end
local function show(piece, key, wait, now, fade, o)
    local f = piece.frame
    o = o or NONE
    if not key then
        if piece.key ~= nil or f:IsShown() then
            piece.key = nil
            f:Hide()
        end
        return
    end
    f:SetAlpha(clamp(tonumber(settings(piece.name).alpha) or 1, 0.2, 1) * fade)
    local ready = wait <= READY_SLACK and not o.hold
    local steady = false
    if piece.key == key and piece.ready == true and not ready and not o.hold then
        piece.flipAt = piece.flipAt or now
        if now - piece.flipAt < STEADY then ready, steady = true, true end
    else
        piece.flipAt = nil
    end
    if not steady then piece.hold = o.hold or nil end
    local changed = (piece.key ~= key) or (piece.ready ~= ready) or o.force
    piece.key, piece.ready = key, ready
    piece.readyAt = now + wait
    if changed then
        piece.icon:SetTexture(Press.Spells.Icon(key))
        piece.shownWait = nil
        sweep(piece, key, ready or o.noSweep)
    end
    piece.badge.put(Press.Keybinds.For(key) or "")
    if not steady then Look.Put(piece.word, o.word or "") end
    if piece.sub then Look.Put(piece.sub, o.sub or "") end
    Display.Countdown(piece, now)
    if not f:IsShown() then f:Show() end
end

local function hideAll()
    for name, piece in pairs(Display.pieces) do
        if name ~= "kick" then show(piece, nil) end
    end
end

-- ---------------------------------------------------------------- KICK
function Display.BarTick(piece, now)
    local v = piece.barDown and (piece.barTo - now) or (now - piece.barFrom)
    piece.bar:SetValue(clamp(v, 0, piece.barTo - piece.barFrom))
end

local function castBar(piece, c)
    local bar = piece.bar
    piece.barFrom, piece.barTo, piece.barDown = nil, nil, c.channel
    local ask = (c.channel and UnitChannelDuration) or (not c.channel and UnitCastingDuration) or nil
    local dur = ask and ask(c.unit)
    if (Safe.isSecret(dur) or dur ~= nil) and bar.SetTimerDuration then
        if pcall(bar.SetTimerDuration, bar, dur, TIMER_NOW, c.channel and DIR_DOWN or DIR_UP) then
            bar:Show()
            return
        end
    end
    local from, to = Safe.num(c.startMs), Safe.num(c.endMs)
    if from and to and to > from then
        piece.barFrom, piece.barTo = from / 1000, to / 1000
        bar:SetMinMaxValues(0, piece.barTo - piece.barFrom)
        Display.BarTick(piece, GetTime())
        bar:Show()
        return
    end
    bar:Hide()
end

local function mouseover(key)
    local e = Press.Keybinds.Find(key)
    if not (e and e.macro and GetMacroBody) then return false end
    local body = Safe.plain(GetMacroBody(e.macro))
    return type(body) == "string" and body:lower():find("mouseover", 1, true) ~= nil
end

local function drawKick(now)
    local piece = Display.pieces.kick
    if not piece then return end
    Display.kickUp = false
    local Kick = Press.Kick
    local c, key = Kick.pick, Kick.key
    if c and key and Press.db.on and Press.db.kick ~= false then
        local fresh = (piece.castId ~= c.id)
        if fresh then piece.other = (c.unit ~= "target") and (mouseover(key) and "MOUSEOVER" or "OTHER ENEMY") or nil end
        local hint = piece.other
        if Kick.needStance then hint = hint and (hint .. ", STANCE") or "STANCE" end
        local at = Press.Cooldowns.Read(key, now, Press.Registry.Kit().gcd)
        show(piece, key, (at > now) and (at - now) or 0, now, 1,
            opts((c.style == "ask") and "KICK?" or "KICK", hint, nil, fresh))
        if fresh then
            piece.castId = c.id
            if Safe.isSecret(c.tex) or c.tex ~= nil then
                if not pcall(piece.spell.SetTexture, piece.spell, c.tex) then piece.spell:SetTexture(QUESTION) end
            else
                piece.spell:SetTexture(QUESTION)
            end
        end
        local ends = Safe.plain(c.endMs)            -- hit while casting: it takes longer
        if fresh or piece.castEnds ~= ends then castBar(piece, c) end
        piece.castEnds = ends
        piece.style = c.style
        if c.style == "curve" and fresh then Press.Kick.Probe(c) end
        if c.style == "curve" then
            -- "can it be interrupted" is hidden: the game fades the key itself
            local a = clamp(tonumber(settings("kick").alpha) or 1, 0.2, 1)
            local ok, v = pcall(C_CurveUtil.EvaluateColorValueFromBoolean, c.notInt, 0, a)
            if not (ok and pcall(piece.frame.SetAlpha, piece.frame, v)) then
                piece.frame:SetAlpha(a)
                Look.Put(piece.word, "KICK?")
                piece.style = "ask"
            end
        end
        Display.kickUp = true
        if (c.style == "plain" or c.sure == true) and at <= now + 0.05 and Display.kickSoundCast ~= c.id then
            Display.kickSoundCast = c.id
            Display.KickSound()
        end
        return
    end
    piece.castId, piece.style, piece.barFrom = nil, nil, nil
    local kit = Press.Registry.Kit()
    local sample = Display.samples and Press.db.on and Press.db.kick ~= false and (Kick.Interrupt() or kit.interrupts[1]) or nil
    if not sample then
        show(piece, nil)
        return
    end
    show(piece, sample, 0, now, 1, opts("KICK", nil, nil, nil, true))
    piece.spell:SetTexture(SAMPLE_SPELL)
    piece.bar:SetMinMaxValues(0, 1)
    piece.bar:SetValue(0.6)
    piece.bar:Show()
end

-- ---------------------------------------------------------------- drawing a result
local SAMPLES = { "now", "next", "extra", "danger" }
local function showSamples(now)
    local kit = Press.Registry.Kit()
    local sample = kit.sample
    for _, name in ipairs(SAMPLES) do
        local key = sample[name]
        local a = kit.abilities[key]
        local word = (name == "extra" or name == "danger") and a.word or nil
        if name == "next" and Press.db.next == false then key = nil end
        show(Display.pieces[name], key, 0, now, 1, opts(word, nil, nil, nil, true))
    end
end

local function updateMain(r, now)
    updateSwitches(r)
    local P = Display.pieces
    for _, piece in pairs(P) do piece.label:SetShown(Display.unlocked) end
    local wasUp = Display.dangerUp
    Display.dangerUp, Display.samples = false, false
    if not Press.db.on then hideAll() return end
    local live = r.active and r.show
    if (Display.test or Display.unlocked) and not (live and r.state.combat) then
        Display.samples = true
        showSamples(now)
        return
    end
    if not live then hideAll() return end
    local fade = r.opener and OPENER_ALPHA or 1
    local names, abilities = Press.db.names, Press.Registry.Kit().abilities
    local main, coming = r.main[1], r.main[2]
    local word = main.key and (main.word or (names and Press.Spells.Name(main.key))) or nil
    if main.short then word = "WAIT FOR RAGE" end
    show(P.now, main.key, main.wait or 0, now, fade, opts(word, nil, main.short))
    show(P.next, coming.key, 0, now, fade * 0.9, NONE)
    local extra = r.extra.key
    show(P.extra, extra, 0, now, fade, opts(extra and (r.extra.word or abilities[extra].word) or nil))

    local key, wait = r.danger.key, r.danger.wait or 0
    local alarm = key and (r.danger.word or abilities[key].word) or "DANGER"
    if r.brk.key then key, alarm, wait = r.brk.key, r.brk.word, 0 end        -- feared: that comes first
    show(P.danger, key, wait, now, 1, opts(alarm, key and names and Press.Spells.Name(key) or nil))
    if key then
        Display.dangerUp = key
        if wasUp ~= key then Display.DangerSound() end
    end
end

function Display.Update(r)
    if not Display.pieces.now then return end
    local now = GetTime()
    r = r or Press.Loop.result
    updateMain(r, now)
    drawTip(r, now)
    drawKick(now)
end

function Display.Drawn(name)
    local piece = Display.pieces[name]
    if name == "kick" then return (piece and Display.kickUp and piece.key) or nil end
    if piece and piece.key and piece.frame:IsShown() and not Display.samples then return piece.key end
    return nil
end

function Display.Place()
    for _, def in ipairs(LAYOUT) do
        if Display.pieces[def.name] then place(Display.pieces[def.name]) end
    end
    placeSwitches()
end

function Display.SetUnlocked(on)
    Display.unlocked = on and true or false
    for _, piece in pairs(Display.pieces) do piece.frame:EnableMouse(Display.unlocked) end
    Display.Update()
end

function Display.SetTest(on)
    Display.test = on and true or false
    Display.Update()
end

function Display.Set(field, value, name)
    for _, def in ipairs(LAYOUT) do
        if not name or name == def.name then settings(def.name)[field] = value end
    end
    Display.Place()
    Display.Update()
end

function Display.Reset()
    for _, def in ipairs(LAYOUT) do Press.db.pieces[def.name] = {} end
    Display.Place()
    Display.Update()
end

Press.OnStart(function()
    for _, def in ipairs(LAYOUT) do build(def) end
    buildSwitches()
    Display.Place()
end)
Press.On("PRESS_RESULT", function(_, r) Display.Update(r) end)
Press.On("SPELL_UPDATE_COOLDOWN", function()
    for _, name in ipairs({ "now", "danger", "kick" }) do
        local piece = Display.pieces[name]
        if piece and piece.key and not piece.ready then sweep(piece, piece.key, false) end
    end
end)
Press.On("PRESS_KICK", function() if Display.pieces.kick then drawKick(GetTime()) end end)
Press.On("PRESS_SETTINGS", function() Display.Place() end)
