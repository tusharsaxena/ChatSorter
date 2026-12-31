local addonName, NS = ...
-- modules/FloatRing.lua — the floating ring (modules/Float.lua): the funnel on a round ground, and around it a ring in the colors
-- of the new ads' tags: up to sixteen a part for each ad, past that each tag's share (NS.Fresh.Shares). A number says how many are
-- new, the ring moves when one comes (Float.ANIMS), and while the mouse is on it the list of them is open (modules/FreshList.lua).
--
-- HOW THE RING IS DRAWN. The client draws no arc. media/ring/arc.tga is one sixteenth of the circle, white, at the top of a square
-- as large as the ring; sixteen of them are laid over each other, each turned to its place and tinted. tools/make_ring.py made it
-- and the track under it.
--
-- LOAD ORDER. After modules/Float.lua, at FILE SCOPE.
local Float, Fresh = NS.Float, NS.Fresh

local SIZE, PICTURE = 56, 26      -- the ring's and the funnel's, at 100%
local GROUND = 0.84               -- the round ground, as much of the ring's size; it ends under the track
local SINK = 0.04                 -- the funnel is heavy on top, so it sits this much of its size lower
local SPOT = 0.45                 -- how far from the middle the dots are, as much of the ring's size

local MEDIA = ("Interface\\AddOns\\%s\\media\\ring\\"):format(addonName)

-- Where a dot's center is, as a direction from the middle.
local AT = { wanted = { -0.71, 0.71 }, warning = { 0.71, 0.71 }, suggestion = { -1, -0.1 }, addon = { -0.71, -0.75 } }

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
    f.comet = layer(f, "arc.tga", "BORDER", 2)
    f.comet:SetBlendMode("ADD")      -- to be seen on a part in the same color
    f.picture = Float.MakePicture(f)
    f.number = NS.NotifyDots.MakeSpot(f)
    f.number:Hide()
end

local function layout(f)
    local side, n = Float.Snap(f, SIZE)
    f:SetSize(side, side)
    f.ground:SetSize(side * GROUND, side * GROUND)
    f.track:SetSize(side, side)
    NS.Motion.Round(f.waveRing, f, side)
    NS.Motion.Round(f.comet, f, side)
    for _, part in ipairs(f.parts) do part:SetSize(side, side) end
    local picture, m = Float.SizePicture(f, f.picture, PICTURE)
    -- one pixel less when only one of the two sizes is even, or the funnel would stand between two pixels
    local px = side / n
    if (n - m) % 2 == 1 then
        picture = picture - px
        f.picture:SetSize(picture, picture)
    end
    NS.Motion.Round(f.picture, f, picture, true, math.floor(picture * SINK / px + 0.5) * px)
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

-- What moves the funnel, which keeps its color; the others light up the rim.
local PICTURES = { pulse = true, bounce = true, shake = true, spin = true }

local function animate(f, tag)
    local c, Motion = Float.Config("ring"), NS.Motion
    Motion.Stop(f.waveRing)
    Motion.Stop(f.comet)
    Motion.Stop(f.picture)
    if c.anim == "none" then return end
    if PICTURES[c.anim] then return Motion.Play(f.picture, c) end
    Motion.Play(c.anim == "orbit" and f.comet or f.waveRing, c, tag)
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
    if tag then animate(f, tag) end
end

local function placeDots(f, shown)
    for _, dot in ipairs(shown) do
        local at = AT[dot.kind]
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", f, "CENTER", at[1] * SPOT * f.side, at[2] * SPOT * f.side)
    end
end

Float.Register("ring", {
    build = build, layout = layout, colors = colors, paint = paint, animate = animate, placeDots = placeDots,
    click = Float.ToggleBoard,
    -- Not beside the open notification list, which the mouse may cross the ring to get to.
    hover = function(f, on)
        local ads = Float.Config("ring").peek
        if not on then
            NS.FreshList.Leave(f)
        elseif ads > 0 and not NS.NotifyList.IsShown() then
            NS.FreshList.Enter(f, { tags = true, ads = ads, place = "under" })
        end
    end,
    stop = function() if NS.FreshList.IsOpen(Float.Frame("ring")) then NS.FreshList.Close() end end,
})
