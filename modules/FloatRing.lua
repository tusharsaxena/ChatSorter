local addonName, NS = ...
-- modules/FloatRing.lua — the floating ring (modules/Float.lua): the funnel on a round ground, and around it a ring in the colors
-- of the new ads' tags: up to sixteen a part for each ad, past that each tag's share (NS.Fresh.Shares). A number says how many are new, a wave goes out when one comes, and the latest
-- ads show under it while the mouse is on it.
--
-- HOW THE RING IS DRAWN. The client draws no arc. media/ring/arc.tga is one sixteenth of the circle, white, at the top of a square
-- as large as the ring; sixteen of them are laid over each other, each turned to its place and tinted. tools/make_ring.py made it
-- and the track under it.
--
-- LOAD ORDER. After modules/Float.lua, at FILE SCOPE.
local Float, Fresh = NS.Float, NS.Fresh
local L = NS.L

local SIZE, PICTURE = 56, 26      -- the ring's and the funnel's, at 100%
local GROUND = 0.84               -- the round ground, as much of the ring's size; it ends under the track
local SINK = 0.04                 -- the funnel is heavy on top, so it sits this much of its size lower
local SPOT = 0.45                 -- how far from the middle the dots are, as much of the ring's size
local WAVE_S, WAVE = 0.9, 1.5

local MEDIA = ("Interface\\AddOns\\%s\\media\\ring\\"):format(addonName)

-- Where a dot's center is, as a direction from the middle.
local AT = { wanted = { -0.71, 0.71 }, warning = { 0.71, 0.71 }, suggestion = { -1, -0.1 }, addon = { -0.71, -0.75 } }

-- ── the list under it ───────────────────────────────────────────────────────────────────────

local PEEK_W, PAD, LINE_H, SQUARE = 270, 8, 17, 8

local function peekLine(peek, i)
    local line = CreateFrame("Frame", nil, peek)
    line:SetHeight(LINE_H)
    line:SetPoint("TOPLEFT", peek, "TOPLEFT", PAD, -PAD - (i - 1) * LINE_H)
    line:SetPoint("TOPRIGHT", peek, "TOPRIGHT", -PAD, -PAD - (i - 1) * LINE_H)
    line.square = line:CreateTexture(nil, "ARTWORK")
    line.square:SetSize(SQUARE, SQUARE)
    line.square:SetPoint("LEFT", line, "LEFT", 0, 0)
    line.text = NS.UI.Label(line, "body")
    line.text:SetPoint("LEFT", line, "LEFT", SQUARE + 6, 0)
    line.text:SetPoint("RIGHT", line, "RIGHT", 0, 0)
    peek.lines[i] = line
    return line
end

local function buildPeek(f)
    local peek = CreateFrame("Frame", nil, f)
    peek:Hide()
    peek:SetFrameStrata(NS.Constants.LAYERS.STRATA.HUD_POPUP)
    peek:SetClampedToScreen(true)
    peek:SetWidth(PEEK_W)
    peek.lines = {}
    Float.MakePanel(peek)
    peek.hint = NS.UI.Label(peek, "muted")
    peek.hint:SetPoint("BOTTOMLEFT", peek, "BOTTOMLEFT", PAD, PAD)
    peek.hint:SetText(L["Click for the board, right-click for the menu."])
    NS.SkinPaint(peek, Float.PaintPanel)
    f.peek = peek
end

local function placePeek(f)
    local bottom = f:GetBottom()
    local low = not NS.Compat.IsSecret(bottom) and type(bottom) == "number" and bottom < f.peek:GetHeight() + 10
    f.peek:ClearAllPoints()
    if low then
        f.peek:SetPoint("BOTTOM", f, "TOP", 0, 6)
    else
        f.peek:SetPoint("TOP", f, "BOTTOM", 0, -6)
    end
end

local function paintPeek(f)
    local rows = Fresh.Latest(Float.Config("ring").peek)
    for i, row in ipairs(rows) do
        local line = f.peek.lines[i] or peekLine(f.peek, i)
        local name, text = Fresh.Words(row)
        line.square:SetColorTexture(NS.UI.TagColor(Fresh.TagOf(row) or row))
        line.text:SetText(name .. ": " .. text)
        line:Show()
    end
    for i = #rows + 1, #f.peek.lines do f.peek.lines[i]:Hide() end
    f.peek:SetHeight(2 * PAD + (#rows + 1) * LINE_H)
    NS.UI.SizeEdges(f.peek.edges, f.peek)
    placePeek(f)
end

-- ── the ring ────────────────────────────────────────────────────────────────────────────────

local function layer(f, name, level, sub)
    local t = f:CreateTexture(nil, level, nil, sub)
    if name then t:SetTexture(MEDIA .. name) end
    t:SetPoint("CENTER", f, "CENTER", 0, 0)
    return t
end

local function build(f)
    f.ground = layer(f, nil, "BACKGROUND", 0)
    f.ground:SetTexture(NS.NotifyDots.ROUND)
    f.track = layer(f, "track.tga", "BACKGROUND", 1)
    f.parts = {}
    for i = 1, Fresh.PARTS do
        local part = layer(f, "arc.tga", "BORDER", 0)
        part:SetRotation(-(i - 0.5) * 2 * math.pi / Fresh.PARTS)      -- the client turns the other way round
        part:Hide()
        f.parts[i] = part
    end
    f.waveRing = layer(f, "track.tga", "BORDER", 1)
    Float.MakeWave(f.waveRing, WAVE_S, WAVE)
    f.picture = Float.MakePicture(f)
    f.number = NS.NotifyDots.MakeSpot(f)
    f.number:Hide()
    buildPeek(f)
end

local function layout(f)
    local side, n = Float.Snap(f, SIZE)
    f:SetSize(side, side)
    f.ground:SetSize(side * GROUND, side * GROUND)
    f.track:SetSize(side, side)
    f.waveRing:SetSize(side, side)
    for _, part in ipairs(f.parts) do part:SetSize(side, side) end
    local picture, m = Float.SizePicture(f, f.picture, PICTURE)
    -- one pixel less when only one of the two sizes is even, or the funnel would stand between two pixels
    local px = side / n
    if (n - m) % 2 == 1 then
        picture = picture - px
        f.picture:SetSize(picture, picture)
    end
    f.picture:ClearAllPoints()
    f.picture:SetPoint("CENTER", f, "CENTER", 0, -math.floor(picture * SINK / px + 0.5) * px)
    f.number:ClearAllPoints()
    f.number:SetPoint("CENTER", f, "CENTER", 0.71 * SPOT * side, -0.71 * SPOT * side)
    f.side = side
end

local function colors(f)
    f.ground:SetVertexColor(Float.Ground())
    f.track:SetVertexColor(Float.Edge())
    f.picture:SetVertexColor(Float.PictureColor())
    f.number.rim:SetVertexColor(Float.PictureColor())
    f.number.disc:SetVertexColor(Float.Ground())
    f.number.text:SetTextColor(Float.Text())
end

local function paint(f, tag)
    local c = Float.Config("ring")
    local shares = Fresh.Shares()
    for i, part in ipairs(f.parts) do
        local of = shares[i]
        part:SetShown(of ~= nil)
        if of then part:SetVertexColor(NS.UI.TagColor(of)) end
    end
    local n = Fresh.Count()
    f.number:SetShown(c.number and n > 0)
    if n > 0 then NS.NotifyDots.SetNumber(f.number, n) end
    if tag and c.wave then Float.Wave(f.waveRing, tag) end
    if f.peek:IsShown() then paintPeek(f) end
end

local function placeDots(f, shown)
    for _, dot in ipairs(shown) do
        local at = AT[dot.kind]
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", f, "CENTER", at[1] * SPOT * f.side, at[2] * SPOT * f.side)
    end
end

Float.Register("ring", {
    build = build, layout = layout, colors = colors, paint = paint, placeDots = placeDots,
    click = Float.ToggleBoard,
    hover = function(f, on)
        if on then paintPeek(f) end
        f.peek:SetShown(on)
    end,
})
