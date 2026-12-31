local _, NS = ...
-- modules/Motion.lua — NS.Motion, what a floating button does when an ad comes in: one texture of it lights up or moves, so many
-- times, so long and so strongly as the player set. modules/Float.lua says when; each button's own file says on which texture.
-- docs/data-flow.md, "The floating buttons".
--
-- ONE FRAME DRIVES IT, with a script only while something plays, so that nothing runs in between. What a play needs is taken from the
-- settings when it starts (anti-pattern #143). A texture that is not on the screen any more stops.
--
-- LOAD ORDER. After core/PerfSetup.lua (NS.Perf) and core/ChatSorter.lua (NS.STAND_DOWN), at FILE SCOPE; the buttons call it at CALL time.
local Motion = {}
NS.Motion = Motion

local Perf = NS.Perf
local sin, pi, min = math.sin, math.pi, math.min

local playing = {}      -- the textures that play now
local driver

-- ---------------------------------------------------------------------------------------------
-- WHERE A TEXTURE IS. A bar covers its host; a round one stands in the middle of it, `side` wide and `down` lower.
-- ---------------------------------------------------------------------------------------------

-- The part of the host from `left` to `right` and from `bottom` to `top`, each from 0 to 1.
local function cover(t, left, right, bottom, top)
    local host = t.host
    local width, height = host:GetWidth(), host:GetHeight()
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", width * left, height * bottom)
    t:SetPoint("TOPRIGHT", host, "TOPRIGHT", -width * (1 - right), -height * (1 - top))
end

local function stand(t, size, x, y)
    t:SetSize(t.side * size, t.side * size)
    t:ClearAllPoints()
    t:SetPoint("CENTER", t.host, "CENTER", x, y - t.down)
end

--- Make a texture over all of `host` ready, unseen until it plays.
function Motion.Bar(t, host)
    t.host = host
    t:SetAlpha(0)
    cover(t, 0, 1, 0, 1)
end

--- Put a round texture in the middle of `host`, or `down` under it. `seen`: it is there at rest too. Called again with each new size.
function Motion.Round(t, host, side, seen, down)
    t.host, t.side, t.seen, t.down = host, side, seen, down or 0
    if not t.motion or not t.motion.goes then
        t:SetAlpha(seen and 1 or 0)
        stand(t, 1, 0, 0)
    end
end

-- ---------------------------------------------------------------------------------------------
-- HOW EACH GOES: `p` from 0 to 1 through one play, `s` the strength from 0 to 1
-- ---------------------------------------------------------------------------------------------

-- Grown to `whole` by 45% of the play, and gone at its end.
local function growth(t, p, s)
    t:SetAlpha(p < 0.45 and s or s * (1 - p) / 0.55)
    return min(1, p / 0.45)
end

local function arch(p) return sin(pi * p) end      -- up and down again

local BAND = 0.2      -- how much of the bar the scan's light is

Motion.GOES = {
    -- any texture
    flash = function(t, p, s) t:SetAlpha(s * (1 - p)) end,
    glow = function(t, p, s) t:SetAlpha(s * arch(p)) end,
    blink = function(t, p, s) t:SetAlpha(s * (1 - p * 3 % 1)) end,
    -- a bar
    sweep = function(t, p, s) cover(t, 0, growth(t, p, s), 0, 1) end,
    back = function(t, p, s) cover(t, 1 - growth(t, p, s), 1, 0, 1) end,
    rise = function(t, p, s) cover(t, 0, 1, 0, growth(t, p, s)) end,
    spread = function(t, p, s)
        local half = growth(t, p, s) / 2
        cover(t, 0.5 - half, 0.5 + half, 0, 1)
    end,
    scan = function(t, p, s)
        t:SetAlpha(s)
        local right = p * (1 + BAND)
        cover(t, math.max(0, right - BAND), min(1, right), 0, 1)
    end,
    -- the ring's rim
    wave = function(t, p, s)
        t:SetAlpha(s * (1 - p))
        stand(t, 1 + 0.5 * p, 0, 0)
    end,
    gather = function(t, p, s)
        t:SetAlpha(s * arch(p))
        stand(t, 1.5 - 0.5 * p, 0, 0)
    end,
    orbit = function(t, p, s)
        t:SetAlpha(s * min(1, (1 - p) * 5))
        t:SetRotation(-2 * pi * p)
    end,
    -- the ring's picture, which goes further the stronger it is
    pulse = function(t, p, s) stand(t, 1 + 0.6 * s * arch(p), 0, 0) end,
    bounce = function(t, p, s) stand(t, 1, 0, 0.6 * s * t.side * math.abs(sin(2 * pi * p)) * (1 - p)) end,
    shake = function(t, p, s) stand(t, 1, 0.4 * s * t.side * sin(6 * pi * p) * (1 - p), 0) end,
    spin = function(t, p) t:SetRotation(-2 * pi * p * p * (3 - 2 * p)) end,
}

-- ---------------------------------------------------------------------------------------------
-- PLAYING
-- ---------------------------------------------------------------------------------------------

local function rest(t)
    t.motion.goes = nil
    t:SetRotation(0)
    t:SetAlpha(t.seen and 1 or 0)
    if t.side then stand(t, 1, 0, 0) else cover(t, 0, 1, 0, 1) end
end

--- What a texture plays, one of GOES by its name, or nil.
function Motion.Playing(t) return t.motion and t.motion.goes and t.motion.kind or nil end

--- Stop a texture's play, and all with none given. It is as it was before.
function Motion.Stop(t)
    for i = #playing, 1, -1 do
        if t == nil or playing[i] == t then rest(table.remove(playing, i)) end
    end
    if #playing == 0 and driver then driver:SetScript("OnUpdate", nil) end
end

-- One step of a play. Whether it goes on.
local function step(t, elapsed)
    local m = t.motion
    if not t:IsVisible() then return false end
    m.at = m.at + elapsed / m.time
    if m.at >= m.count then return false end
    m.goes(t, m.at % 1, m.strength)
    return true
end

--- One frame of all that plays.
function Motion.Tick(elapsed)
    local t0 = Perf.on and debugprofilestop()
    for i = #playing, 1, -1 do
        if not step(playing[i], elapsed) then rest(table.remove(playing, i)) end
    end
    if #playing == 0 and driver then driver:SetScript("OnUpdate", nil) end
    if t0 then Perf.Note("floatMotion", debugprofilestop() - t0) end
end

local function onUpdate(_, elapsed) Motion.Tick(elapsed) end

--- Play `config.anim` on a texture from its start: `animCount` times, `animTime` seconds each, as strong as `animStrength`.
--- `tag`: whose color it takes, or nil for its own.
function Motion.Play(t, config, tag)
    driver = driver or CreateFrame("Frame")
    Motion.Stop(t)
    local m = t.motion or {}
    t.motion = m
    m.kind, m.goes, m.at = config.anim, Motion.GOES[config.anim], 0
    m.time, m.count, m.strength = config.animTime, config.animCount, config.animStrength
    if tag then t:SetVertexColor(NS.UI.TagColor(tag)) end
    playing[#playing + 1] = t
    m.goes(t, 0, m.strength)
    driver:SetScript("OnUpdate", onUpdate)
end

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function() Motion.Stop() end
