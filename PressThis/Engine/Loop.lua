-- Press This: decides when to work out the buttons again.
local ADDON, Press = ...

local Loop = {
    dirty = true, since = 0, evals = 0, lastMs = 0, avgMs = 0,
    result = {
        active = false,
        show = false,
        opener = false,
        pull = false,
        why = "not started",
        main = { { key = nil, wait = 0 }, { key = nil, wait = 0 } },
        extra = { key = nil },
        danger = { key = nil },
        brk = { key = nil, word = nil },
        pvp = false,
        state = nil, spec = nil,
    },
}
Press.Loop = Loop
local COMBAT_EVERY, IDLE_EVERY = 0.10, 0.5

local ACTIVE = {}
function Loop.Lists(spec, s)
    local own = spec.lists
    local set = s.pvp and Press.Registry.Pvp() or nil
    local theirs = set and set.lists
    ACTIVE.pvp = theirs and true or false
    ACTIVE.pull = theirs and theirs.pull or own.pull
    ACTIVE.main = theirs and theirs.main or own.main
    ACTIVE.extra = theirs and theirs.extra or own.extra
    ACTIVE.danger = theirs and theirs.danger or own.danger

    local board = Press.Board.Lists(spec, s)
    ACTIVE.board = board and true or false
    if board then
        ACTIVE.pull, ACTIVE.main = board.pull or ACTIVE.pull, board.main
        ACTIVE.extra, ACTIVE.danger = board.extra or ACTIVE.extra, board.danger or ACTIVE.danger
    end
    return ACTIVE
end

function Loop.Evaluate(now)
    local r = Loop.result
    local spec = Press.Spells.spec
    Loop.dirty, Loop.since = false, 0
    if not (Press.ready and Press.db.on and spec and spec.lists) then
        r.active, r.show, r.spec = false, false, nil
        r.why = (not Press.db.on) and "Off" or Press.Spells.specWhy
        r.main[1].key, r.extra.key, r.danger.key, r.brk.key, r.pvp = nil, nil, nil, nil, false
        r.main[2].key = nil
        Press.Emit("PRESS_RESULT", r)
        return r
    end
    local t0 = debugprofilestop and debugprofilestop() or 0
    local s = Press.State.Build(now)
    local lists = Loop.Lists(spec, s)
    r.pvp = lists.pvp
    r.board = lists.board
    Press.Forecast.Run(lists.main, s, r.main)
    local first = r.main[1]
    local line = first.key and lists.main[first.index]
    first.word = line and line.word or nil

    r.pull = false
    if lists.pull and not s.combat and s.hasTarget then
        local key, wait, index = Press.Picker.First(lists.pull, s, 0)
        if key then
            first.key, first.wait, first.index, first.at = key, wait or 0, index, s.now + (wait or 0)
            first.word, first.short = lists.pull[index].word, nil
            r.pull = true
        end
    end
    Press.Forecast.Next(lists, s, r.main, r.pull)
    r.extra.key, r.extra.wait, r.extra.index = Press.Picker.First(lists.extra, s, 0)
    r.extra.word = r.extra.key and lists.extra[r.extra.index].word or nil
    r.danger.key, r.danger.wait, r.danger.index = Press.Picker.First(lists.danger, s, 0)

    local line = r.danger.key and r.danger.index and lists.danger and lists.danger[r.danger.index]
    r.danger.word = line and line.word or nil
    r.brk.key, r.brk.word = Press.Control.Pick(s)

    r.active, r.spec, r.state, r.why = true, spec, s, nil
    r.show = s.combat or s.hasTarget

    r.opener = not s.combat and not r.pull
    if debugprofilestop then
        Loop.lastMs = debugprofilestop() - t0
        Loop.avgMs = Loop.avgMs + (Loop.lastMs - Loop.avgMs) * 0.05
    end
    Loop.evals = Loop.evals + 1
    Press.Emit("PRESS_RESULT", r)
    return r
end

function Loop.MarkDirty() Loop.dirty = true end

local frame = CreateFrame("Frame")
Loop.frame = frame
frame:SetScript("OnUpdate", function(_, elapsed)
    if not Press.ready then return end
    Loop.since = Loop.since + elapsed
    local r = Loop.result
    local every = nil
    if r.active then
        if r.state and r.state.combat then every = COMBAT_EVERY
        elseif r.show then every = IDLE_EVERY end
    end
    if Loop.dirty or (every and Loop.since >= every) then
        Loop.Evaluate(GetTime())
    end
end)

for _, event in ipairs({
    "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "CURRENT_SPELL_CAST_CHANGED", "UPDATE_SHAPESHIFT_FORM", "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED",
    "PRESS_CAST", "PRESS_BAND", "PRESS_PROC", "PRESS_SWING", "PRESS_ENEMIES", "PRESS_AURA", "PRESS_SPEC", "PRESS_SPELLS",
    "PRESS_READY", "PRESS_SETTINGS", "PRESS_CASTING", "PRESS_CONTROL", "GROUP_ROSTER_UPDATE",
}) do
    Press.On(event, Loop.MarkDirty)
end
Press.On("UNIT_SPELLCAST_START", Loop.MarkDirty, "player")
Press.On("UNIT_SPELLCAST_FAILED", Loop.MarkDirty, "player")
Press.On("UNIT_POWER_UPDATE", Loop.MarkDirty, "player")
Press.On("UNIT_HEALTH", Loop.MarkDirty, "player", "target")

Press.On("UNIT_FACTION", Loop.MarkDirty, "player", "target")
Press.On("UNIT_DISPLAYPOWER", Loop.MarkDirty, "target")

local function pause()
    Press.Hidden.SetPaused(not (Press.db.on and Press.Spells.spec ~= nil))
end
Press.On("PRESS_SPEC", pause)
Press.On("PRESS_SETTINGS", pause)
Press.On("PRESS_READY", pause)
