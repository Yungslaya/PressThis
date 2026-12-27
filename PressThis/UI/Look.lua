-- Press This: the look. Keys from a keyboard: grey when they wait, lit when you press them.
local ADDON, Press = ...
local MEDIA = "Interface\\AddOns\\PressThis\\Media\\"
local Look = {}
Press.Look = Look

Look.GREEN = { 0.25, 1.00, 0.55 }       -- press it now
Look.RED = { 1.00, 0.22, 0.20 }         -- danger
Look.ORANGE = { 1.00, 0.58, 0.12 }      -- kick
Look.GREY = { 0.42, 0.45, 0.50 }        -- waiting
Look.WHITE = { 1, 1, 1 }
Look.SOFT = { 0.72, 0.76, 0.82 }        -- small words
Look.KEY = { 0.95, 0.96, 0.98 }         -- the key badge
Look.KEY_TEXT = { 0.06, 0.07, 0.09 }
Look.BODY = { 0.085, 0.095, 0.115 }     -- the window
Look.IDLE = { 0.25, 0.275, 0.32 }       -- a key that is not chosen
Look.LIT = { 0.10, 0.52, 0.29 }         -- a key that is chosen

-- ---------------------------------------------------------------- text
local BOLD, TEXT = MEDIA .. "Inter-SemiBold.ttf", MEDIA .. "Inter-Regular.ttf"
local GAME = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local function setFont(fs, text)
    local file = fs.bold and BOLD or TEXT
    if type(text) == "string" and text:find("[\227-\244]") then file = GAME end      -- letters our font does not have
    if fs:SetFont(file, fs.size, fs.flags) == false then fs:SetFont(GAME, fs.size, fs.flags) end
end

function Look.Text(parent, size, color, bold, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs.size, fs.bold, fs.flags = size, bold and true or false, flags or ""
    setFont(fs)
    color = color or Look.WHITE
    fs:SetTextColor(color[1], color[2], color[3], 1)
    if not flags then
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 0.8)
    end
    return fs
end

function Look.Size(fs, size)
    if fs.size == size then return end
    fs.size = size
    setFont(fs, fs.words)
end

-- Put words in a text. The font follows the letters.
function Look.Put(fs, words)
    words = words or ""
    if fs.words == words then return end
    fs.words = words
    setFont(fs, words)
    fs:SetText(words)
end

-- ---------------------------------------------------------------- shapes
-- One picture stretched to any size: the corners keep their shape.
local EDGE = 0.25
function Look.Nine(parent, file, corner, layer, sub)
    local nine = { parts = {} }
    local xs, ys = { 0, EDGE, 1 - EDGE, 1 }, { 0, EDGE, 1 - EDGE, 1 }
    for row = 1, 3 do
        for col = 1, 3 do
            local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
            t:SetTexture(MEDIA .. file .. ".tga")
            t:SetTexCoord(xs[col], xs[col + 1], ys[row], ys[row + 1])
            local left, right = (col == 1) and 0 or corner, (col == 3) and 0 or -corner
            local top, bottom = (row == 1) and 0 or -corner, (row == 3) and 0 or corner
            if col == 1 then
                t:SetPoint("LEFT", parent, "LEFT", 0, 0); t:SetWidth(corner)
            elseif col == 3 then
                t:SetPoint("RIGHT", parent, "RIGHT", 0, 0); t:SetWidth(corner)
            end
            if row == 1 then
                t:SetPoint("TOP" .. ((col == 1 and "LEFT") or (col == 3 and "RIGHT") or "LEFT"), parent,
                    "TOP" .. ((col == 1 and "LEFT") or (col == 3 and "RIGHT") or "LEFT"), (col == 2) and corner or 0, 0)
                if col == 2 then t:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -corner, 0) end
                t:SetHeight(corner)
            elseif row == 3 then
                t:SetPoint("BOTTOM" .. ((col == 3) and "RIGHT" or "LEFT"), parent,
                    "BOTTOM" .. ((col == 3) and "RIGHT" or "LEFT"), (col == 2) and corner or 0, 0)
                if col == 2 then t:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -corner, 0) end
                t:SetHeight(corner)
            else
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", parent, (col == 3) and "TOPRIGHT" or "TOPLEFT", (col == 3) and -corner or left, top)
                t:SetPoint("BOTTOMRIGHT", parent, (col == 1) and "BOTTOMLEFT" or "BOTTOMRIGHT", (col == 1) and corner or right, bottom)
            end
            nine.parts[#nine.parts + 1] = t
        end
    end
    function nine.color(c, alpha)
        for i = 1, 9 do nine.parts[i]:SetVertexColor(c[1], c[2], c[3], alpha or 1) end
    end
    function nine.shown(on)
        for i = 1, 9 do nine.parts[i]:SetShown(on) end
    end
    return nine
end

function Look.Picture(parent, file, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(MEDIA .. file .. ".tga")
    return t
end

-- ---------------------------------------------------------------- the key badge: a small white keycap with the key on it
function Look.Badge(parent, height)
    local b = CreateFrame("Frame", nil, parent)
    b.cap = Look.Nine(b, "cap", math.floor(height * 0.34), "ARTWORK", 3)
    b.cap.color(Look.KEY)
    b.text = Look.Text(b, math.floor(height * 0.62), Look.KEY_TEXT, true)
    b.text:SetShadowColor(0, 0, 0, 0)
    b.text:SetPoint("CENTER", b, "CENTER", 0, math.max(1, height * 0.05))
    b.height = height
    function b.put(words)
        words = words or ""
        if b.words ~= words then
            b.words = words
            Look.Put(b.text, words)
            local n = #words
            b:SetSize(math.floor(b.height * ((n <= 1 and 1) or (n == 2 and 1.32) or (n == 3 and 1.72) or (0.72 + 0.42 * n)) + 0.5), b.height)
        end
        b:SetShown(words ~= "")
    end
    b.put("")
    return b
end

-- ---------------------------------------------------------------- buttons
function Look.Paint(b, lit, color)
    b.lit = lit and true or false
    b.cap.color(lit and (color or Look.LIT) or Look.IDLE)
    local c = lit and Look.WHITE or Look.SOFT
    b.text:SetTextColor(c[1], c[2], c[3], 1)
end

function Look.Button(parent, w, h, words, size, onClick, name)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(w, h)
    b.cap = Look.Nine(b, "cap", math.min(12, math.floor(h * 0.34)), "BACKGROUND")
    b.text = Look.Text(b, size or 14, Look.WHITE, true)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 2)
    Look.Put(b.text, words)
    b:SetScript("OnEnter", function(self) self:SetAlpha(0.82) end)
    b:SetScript("OnLeave", function(self) self:SetAlpha(1) end)
    if onClick then b:SetScript("OnClick", function(_, mouse) onClick(mouse) end) end
    Look.Paint(b, false)
    return b
end
