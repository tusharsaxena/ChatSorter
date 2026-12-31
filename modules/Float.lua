local addonName, NS = ...
-- modules/Float.lua — NS.Float, the three floating buttons that open the board: a ring, a ticker and a tag stack. This file is
-- what they share: the frame, where it stands, dragging and the lock, the clicks and the menu, the alert dots, when each is on
-- the screen, the colors and the picture. What each one shows is its own file's, which registers here.
-- docs/data-flow.md, "The floating buttons".
--
-- ONE BAR. Joined (Float.IsJoined), the ticker is a line that starts at the ring's middle, and only there while it has an ad. The
-- ring leads: its settings and its place hold for both, and the line's dragging and fading are handed to it.
--
-- NEVER PROTECTED. Each is this addon's own plain button on UIParent. It is shown, hidden and moved in combat too, and only
-- with the library's fader. Nothing moves by itself in combat: no animation.
--
-- NOTHING WHILE HIDDEN. One that is off or hidden is not drawn, and with none on the screen modules/Fresh.lua draws for the broker alone.
--
-- GEOMETRY (architecture-§5's named owner): `float.<which>.point` is written here alone, by a drag and by Reset position.
--
-- LOAD ORDER. After modules/Fresh.lua, core/PerfSetup.lua (NS.Perf) and core/ChatSorter.lua (its events and steps), at FILE SCOPE.
local Float = {}
NS.Float = Float

local L, Perf = NS.L, NS.Perf
local LAYERS = NS.Constants.LAYERS

Float.KEYS = { "ring", "ticker", "stack" }
Float.NAMES = { ring = L["Ring"], ticker = L["Ticker"], stack = L["Tag stack"] }

--- What each does when an ad comes in (`anim`), the first as it comes.
Float.ANIMS = { ring = { "wave", "pulse", "blink", "none" }, ticker = { "flash", "sweep", "blink", "none" }, stack = { "flash", "sweep", "blink", "none" } }

Float.QUIET_S = 30        -- with no ad for this long they fade
Float.QUIET = 0.4         -- to this much of their opacity
Float.PICTURE_PX = 64     -- the funnel's own pixels: drawn with more of the screen's it would blur

-- Where each one's top left corner first is, from a corner of the screen: over the chat window, the ring at the left.
local START = { ring = { "BOTTOMLEFT", 40, 330 }, ticker = { "BOTTOMLEFT", 104, 316 }, stack = { "BOTTOMLEFT", 40, 540 } }

local specs, frames = {}, {}
local combat = false      -- kept from the events: at PLAYER_REGEN_DISABLED the client's own answer is still no
local quiet = false
local lastSeq = 0         -- of modules/Fresh.lua, at the last draw
local stirred = 0         -- when an ad last came
local timer
local soon                -- the timer of a Sync that waits for the next frame

--- One of the three. `spec`: { build = fn(f), layout = fn(f, config) (its size, and what in it depends on a setting),
--- colors = fn(f), paint = fn(f, tag) (`tag` when an ad of it just came and it may move), click = fn(f),
--- animate = fn(f, tag) (play what the player picked, in the tag's color), placeDots = fn(f, shown) (`shown` is a list of dots, `size` on each), hover = fn(f, on), stop = fn() (it is hidden) }.
function Float.Register(key, spec) specs[key] = spec end

--- Its settings, `profile.float.<key>`.
function Float.Config(key) return NS.db.profile.float[key] end

--- Whether the ring and the ticker are one bar: the player's switch, and both of them on.
function Float.IsJoined()
    local c = NS.db.profile.float
    return c.join == true and c.ring.on == true and c.ticker.on == true
end

local function isLine(key) return key == "ticker" and Float.IsJoined() end

-- Whose settings and place hold for it.
local function leader(key) return isLine(key) and "ring" or key end

--- Its frame, or nil before it was first shown.
function Float.Frame(key) return frames[key] end

-- ---------------------------------------------------------------------------------------------
-- SIZES AND COLORS
-- ---------------------------------------------------------------------------------------------

--- `size` as whole pixels of the screen, no more than `most` of them, in the frame's own units. Also how many pixels.
function Float.Snap(frame, size, most)
    local px = NS.PixelSize(frame, 1)
    local n = math.max(1, math.floor(size / px + 0.5))
    if most and n > most then n = most end
    return n * px, n
end

local function linear(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
local function luminance(r, g, b) return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) end

--- How well one color stands out from another, from 1 to 21.
function Float.Contrast(r, g, b, r2, g2, b2)
    local one, two = luminance(r, g, b), luminance(r2, g2, b2)
    return (math.max(one, two) + 0.05) / (math.min(one, two) + 0.05)
end

-- A skin's color, or one of this addon's own tokens where there is no skin.
local function color(token, own)
    local r, g, b, a = NS.SkinColor(token)
    if r then return r, g, b, a end
    return NS.SkinColor(own)
end

--- What each of them stands on: the window's background, let nothing of the world through.
function Float.Ground()
    local r, g, b = color("win.bg", "cs.chipOn")
    return r, g, b
end

--- The window's border color, for the ring's track and every edge.
function Float.Edge() return color("win.border", "cs.dotText") end

function Float.Text()
    local r, g, b = color("text.body", "cs.dotText")
    return r, g, b
end

local ENOUGH = 3      -- the least contrast a picture needs

--- The picture's color: the skin's accent, or its text color where the accent is too close to the ground.
function Float.PictureColor()
    local r, g, b = color("text.accent", "cs.dotText")
    if Float.Contrast(r, g, b, Float.Ground()) >= ENOUGH then return r, g, b end
    return Float.Text()
end

--- The funnel on `parent`, white; SizePicture and Float.PictureColor do the rest.
function Float.MakePicture(parent)
    local picture = parent:CreateTexture(nil, "ARTWORK")
    picture:SetTexture(NS.Icon("gi:funnel") or NS.Constants.LOGO_ICON_PATH)
    return picture
end

--- Size the funnel in whole pixels, never more than it has.
function Float.SizePicture(frame, picture, size)
    local side, n = Float.Snap(frame, size, Float.PICTURE_PX)
    picture:SetSize(side, side)
    return side, n
end

--- A flat ground with an edge of one pixel, for the ticker, the stack and the list (modules/FreshList.lua).
function Float.MakePanel(f)
    f.ground = f:CreateTexture(nil, "BACKGROUND")
    f.ground:SetAllPoints(f)
    f.edges = NS.UI.MakeEdges(f, "BORDER")
end

function Float.PaintPanel(f)
    local r, g, b = Float.Ground()
    f.ground:SetColorTexture(r, g, b, 1)
    r, g, b = Float.Edge()
    for _, edge in ipairs(f.edges) do edge:SetColorTexture(r, g, b, 1) end
end

-- ---------------------------------------------------------------------------------------------
-- WHAT MOVES: a texture that lights up once, in a tag's color
-- ---------------------------------------------------------------------------------------------

local function fade(group, order, seconds)
    local a = group:CreateAnimation("Alpha")
    a:SetOrder(order)
    a:SetFromAlpha(0.6)
    a:SetToAlpha(0)
    a:SetDuration(seconds)
end

local function grow(group, order, seconds, x, y, toX, toY)
    local a = group:CreateAnimation("Scale")
    a:SetOrder(order)
    a:SetScaleFrom(x, y)
    a:SetScaleTo(toX, toY)
    a:SetDuration(seconds)
    return a
end

-- How each goes, on a texture that is unseen at rest. A pulse is the picture's own, which stays as it is.
local GOES = {
    flash = function(group) fade(group, 1, 0.9) end,
    blink = function(group) for i = 1, 3 do fade(group, i, 0.35) end end,
    wave = function(group)
        fade(group, 1, 0.9)
        grow(group, 1, 0.9, 1, 1, 1.5, 1.5)
    end,
    -- out of its left end, and gone when it is whole
    sweep = function(group)
        local a = group:CreateAnimation("Alpha")
        a:SetOrder(1)
        a:SetFromAlpha(0.6)
        a:SetToAlpha(0.6)
        a:SetDuration(0.4)
        grow(group, 1, 0.4, 0.01, 1, 1, 1):SetOrigin("LEFT", 0, 0)
        fade(group, 2, 0.5)
    end,
    pulse = function(group)
        grow(group, 1, 0.15, 1, 1, 1.35, 1.35)
        grow(group, 2, 0.35, 1.35, 1.35, 1, 1)
    end,
}

--- Play one of GOES on a texture, from its start, and stop what it still played. `tag`: whose color it takes, or nil for its own.
function Float.Play(texture, kind, tag)
    local plays = texture.plays or {}
    texture.plays = plays
    if texture.playing then texture.playing:Stop() end
    if not plays[kind] then
        plays[kind] = texture:CreateAnimationGroup()
        GOES[kind](plays[kind])
    end
    if tag then texture:SetVertexColor(NS.UI.TagColor(tag)) end
    texture.playing = plays[kind]
    plays[kind]:Play()
end

--- Play what the player just picked for one of them, in the first tag's color, so that they see it.
function Float.ShowAnimation(key)
    if Float.IsShown(key) and not combat then specs[key].animate(frames[key], NS.Rules.All("tags")[1] or {}) end
end

-- ---------------------------------------------------------------------------------------------
-- WHERE IT STANDS
-- ---------------------------------------------------------------------------------------------

-- `v` as a coordinate: a finite number that is not a secret, else nil.
local function coord(v)
    if NS.Compat.IsSecret(v) or type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

-- Saved as the top left corner's distance from the nearest corner of the screen, in UIParent's units, so that it stays put when
-- its size or the screen changes. A frame that grows up (`rise`, how high its head is) goes by its head, which stays put instead.
local function save(f)
    local scale = coord(f:GetScale()) or 1
    local left, top = coord(f:GetLeft()), coord(f:GetTop())
    if f.rise then
        local bottom = coord(f:GetBottom())
        top = bottom and bottom + f.rise
    end
    local width, height = coord(UIParent:GetWidth()), coord(UIParent:GetHeight())
    if not (left and top and width and height) then return end
    left, top = left * scale, top * scale
    local across, down = left > width / 2, top > height / 2
    Float.Config(f.key).point = { (down and "TOP" or "BOTTOM") .. (across and "RIGHT" or "LEFT"),
        across and left - width or left, down and top - height or top }
end

-- The joined line stands against the ring: its own file lays it there.
local function place(f)
    if isLine(f.key) then return end
    local at = Float.Config(f.key).point
    if type(at) ~= "table" or type(at[1]) ~= "string" then at = START[f.key] end
    local scale, px = coord(f:GetScale()) or 1, NS.PixelSize(f, 1)
    local function whole(v) return math.floor((tonumber(v) or 0) / scale / px + 0.5) * px end
    f:ClearAllPoints()
    f:SetPoint(f.rise and "BOTTOMLEFT" or "TOPLEFT", UIParent, at[1], whole(at[2]), whole(at[3]) - (f.rise or 0))
    for _, strip in pairs(f.strips) do strip:Place() end
end

-- With the line, which may have to change sides.
local function placeBar(f)
    place(f)
    if f.key ~= "ring" or not (Float.IsJoined() and Float.IsShown("ticker")) then return end
    specs.ticker.layout(frames.ticker, Float.Config("ticker"))
    Float.Paint()
end

--- How much of `width` the joined line gets from the ring's middle on, and whether it goes to the left. It goes to the side the
--- player picked, and to the other where the screen ends before it and there is more room there. It is never longer than its side
--- has room for.
function Float.Beside(width)
    local ring = frames.ring
    local left, screen = coord(ring:GetLeft()), coord(UIParent:GetWidth())
    local toLeft = NS.db.profile.float.side == "left"
    if not (left and screen and screen > 0) then return width, toLeft end
    local before = left + ring.side / 2
    local after = screen / (coord(ring:GetScale()) or 1) - before
    if toLeft then toLeft = width <= before or before >= after else toLeft = width > after and before > after end
    return math.min(width, toLeft and before or after), toLeft
end

--- Put one of them back where it first was, or all without a key.
function Float.ResetPosition(key)
    for _, each in ipairs(Float.KEYS) do
        if key == nil or key == each then
            Float.Config(each).point = nil
            if frames[each] then placeBar(frames[each]) end
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- CLICKS
-- ---------------------------------------------------------------------------------------------

--- Open the board, or close the window when it is on the screen. What was new is seen then.
function Float.ToggleBoard()
    if NS.Board.OnScreen() then
        NS.Window.Hide()
    else
        NS.Tabs.Open("board")
    end
end

-- The minimap button's own menu.
local function openMenu(f)
    local object = NS.Launcher:Object()
    if object then object.OnClick(f, "RightButton") else NS.OpenOptionsPanel() end
end

--- Turn one of them on or off, or over without `on`.
function Float.Switch(key, on)
    if on == nil then on = not Float.Config(key).on end
    NS.SetByPath("float." .. key .. ".on", on)
    NS.Helpers.RefreshScalars()
end

--- The menu with the three switches, at the pointer: the entry Floating buttons in the menu above.
function Float.OpenSwitches()
    local rows = { { title = true, label = L["Floating buttons"] } }
    for _, key in ipairs(Float.KEYS) do
        rows[#rows + 1] = { value = key, label = Float.NAMES[key], keepOpen = true,
            selected = function() return Float.Config(key).on end,
            onClick = function() Float.Switch(key) end }
    end
    if not NS.ContextMenu(UIParent, rows, { cursor = true }) then NS.OpenOptionsPanel() end
end

-- What the mouse opened: the ring's list and the ticker's ad.
local function closeHovers()
    NS.FreshList.Close()
    NS.AdCard.Close()
end

local function onClick(f, button)
    closeHovers()
    if button == "RightButton" then return openMenu(f) end
    specs[f.key].click(f)
end

-- ---------------------------------------------------------------------------------------------
-- THE FRAME
-- ---------------------------------------------------------------------------------------------

local function isLit(f) return f ~= nil and (f.hot or NS.FreshList.IsOpen(f)) end

local function applyOpacity(f)
    local c = Float.Config(leader(f.key))
    local alpha = c.opacity
    local lit = isLit(f)
    if f.key ~= "stack" and Float.IsJoined() then lit = isLit(frames.ring) or isLit(frames.ticker) end
    if quiet and c.fade and not lit and not NS.World.Demo() then alpha = alpha * Float.QUIET end
    if f.fader then f.fader:SetRestingAlpha(alpha) else f:SetAlpha(alpha) end
end

local function hover(f, on)
    f.hot = on
    Float.ApplyOpacity()
    if specs[f.key].hover then specs[f.key].hover(f, on) end
end

-- What says that the ads are made up (preview-mode): the library's strip on the frame's top edge, one for each kind.
local function buildStrips(f)
    f.strips = {}
    for kind, text in pairs({ test = L["TEST"], sim = L["SIM"] }) do
        f.strips[kind] = NS.Widgets.TestStrip(f, { kind = kind, text = text, owner = addonName, dock = "hud", target = f })
    end
end

local function showStrips(f)
    local demo = not isLine(f.key) and NS.World.Demo()      -- one for the bar, on the ring
    for kind, strip in pairs(f.strips) do strip:SetShown(kind == demo) end
end

-- A drag moves the frame that leads, whichever of the two was gripped.
local function grip(f)
    local moved = frames[leader(f.key)]
    if Float.Config(moved.key).lock then return end
    closeHovers()
    f.drags, moved.grip, moved.moving = moved, f, true
    moved:StartMoving()
end

local function drop(f)
    local moved = f.drags
    if not moved then return end
    f.drags, moved.grip, moved.moving = nil, nil, nil
    moved:StopMovingOrSizing()
    save(moved)
    placeBar(moved)
end

local function build(key)
    local f = CreateFrame("Button", nil, UIParent)
    f:Hide()
    f.key, f.dots = key, {}
    f:SetFrameStrata(LAYERS.STRATA.HUD)
    if key == "ring" then f:SetFrameLevel(f:GetFrameLevel() + LAYERS.LEVEL.RING) end      -- over the line that starts under it
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnClick", onClick)
    f:SetScript("OnDragStart", grip)
    f:SetScript("OnDragStop", drop)
    f:HookScript("OnEnter", function(self) hover(self, true) end)
    f:HookScript("OnLeave", function(self) hover(self, false) end)
    f:HookScript("OnHide", function(self)
        drop(self.grip or self)      -- the client tells of no drop on a hidden frame
        if self.hot then hover(self, false) end
    end)
    specs[key].build(f)
    buildStrips(f)
    f.fader = NS.Fader(f)
    NS.SkinPaint(f, specs[key].colors)
    frames[key] = f
    return f
end

-- ---------------------------------------------------------------------------------------------
-- WHEN IT SHOWS
-- ---------------------------------------------------------------------------------------------

--- Whether one of them is on the screen: what the player sees, so not while it fades out.
function Float.IsShown(key) return frames[key] ~= nil and NS.FadeShown(frames[key]) end

function Float.AnyShown()
    for _, key in ipairs(Float.KEYS) do if Float.IsShown(key) then return true end end
    return false
end

-- A demo shows it whatever it hides for, but not one that is off (preview-mode).
local function isWanted(key)
    local c = Float.Config(leader(key))
    if NS.IsStoodDown() or not c.on then return false end
    if NS.World.Demo() then return true end
    return not (c.hideCombat and combat) and not (c.hideInstance and NS.Compat.IsInInstance())
end

-- Whether the joined line is folded away: it has no ad to show, and the player does not hold it.
local function isFolded(key)
    return isLine(key) and not (frames.ticker and frames.ticker.drags) and not specs.ticker.hasAd()
end

-- ---------------------------------------------------------------------------------------------
-- DRAWING
-- ---------------------------------------------------------------------------------------------

-- A dot is a button of its own, so the client says the mouse left what it lies on. It has not.
local function makeDot(f, kind)
    local dot = NS.NotifyDots.Make(f, kind, f)
    dot:HookScript("OnEnter", function() hover(f, true) end)
    dot:HookScript("OnLeave", function() hover(f, false) end)
    return dot
end

local function alertsOf(f)
    local shown = {}
    for _, kind in ipairs(NS.Notify.KINDS) do
        local n = NS.db.profile.float.dots and not isLine(f.key) and NS.Notify.IsOn(kind) and NS.Notify.Count(kind) or 0
        local dot = f.dots[kind]
        if n > 0 then
            dot = dot or makeDot(f, kind)
            f.dots[kind], dot.kind = dot, kind
            dot.size = NS.NotifyDots.Fill(dot, kind, n)
            shown[#shown + 1] = dot
        elseif dot then
            dot:Hide()
        end
    end
    specs[f.key].placeDots(f, shown)
end

--- Draw the notifications' dots on those that can be seen, as the counts are now (modules/Notify.lua).
function Float.PaintAlerts()
    for _, key in ipairs(Float.KEYS) do if Float.IsShown(key) then alertsOf(frames[key]) end end
end

--- Give each its opacity, as it is quiet or lit now.
function Float.ApplyOpacity()
    for _, key in ipairs(Float.KEYS) do if Float.IsShown(key) then applyOpacity(frames[key]) end end
end

local function onQuiet()
    timer = nil
    if not Float.AnyShown() then return end
    local left = stirred + Float.QUIET_S - GetTime()
    if left > 0.1 then
        timer = NS.addon:ScheduleTimer(onQuiet, left)
    else
        quiet = true
        Float.ApplyOpacity()
    end
end

-- An ad came, or one of them came on the screen: none is faded for a while. One timer, however many ads come.
local function stir()
    stirred = GetTime()
    if not timer then timer = NS.addon:ScheduleTimer(onQuiet, Float.QUIET_S) end
    if not quiet then return end
    quiet = false
    Float.ApplyOpacity()
end

local function show(key)
    local f = frames[key] or build(key)
    local c = Float.Config(leader(key))
    f:SetScale(c.scale)
    specs[key].layout(f, Float.Config(key))
    if not f.moving then place(f) end       -- it is under the player's pointer
    showStrips(f)
    applyOpacity(f)
    specs[key].paint(f)
    if not Float.IsShown(key) then
        NS.FadeShow(f)
        if not isLine(key) then
            stir()
        elseif combat and f.fader then      -- the ring has stirred for both; in combat it does not fade in
            f.fader:Finish()
        end
    end
    alertsOf(f)
end

local function hide(key)
    if not Float.IsShown(key) then return end
    local f = frames[key]
    NS.FadeHide(f)
    -- the line goes at once from beside the ring: fading out it would still take a click
    if isLine(key) and Float.IsShown("ring") and f.fader then f.fader:Finish() end
    if specs[key].stop then specs[key].stop() end
end

local function showOrHide(key)
    if isWanted(key) and not isFolded(key) then show(key) else hide(key) end
end

--- Draw those that can be seen. `tag`: an ad of it just came.
function Float.Paint(tag)
    if not Float.AnyShown() then return end
    local t0 = Perf.on and debugprofilestop()
    if lastSeq ~= NS.Fresh.Seq() then
        lastSeq = NS.Fresh.Seq()
        stir()
    end
    if combat then tag = nil end
    if Float.IsJoined() and Float.IsShown("ring") and Float.IsShown("ticker") == isFolded("ticker") then showOrHide("ticker") end
    for _, key in ipairs(Float.KEYS) do if Float.IsShown(key) then specs[key].paint(frames[key], tag) end end
    if t0 then Perf.Note("floatDraw", debugprofilestop() - t0) end
end

-- With none on the screen their fading waits for nothing, and with no broker either the ads do not.
local function stop()
    if timer then NS.addon:CancelTimer(timer) end
    timer, quiet = nil, false
    if not NS.Fresh.IsWatched() then NS.Fresh.Stop() end
end

local function forgetSoon()
    if soon then NS.addon:CancelTimer(soon) end
    soon = nil
end

local function hideUnwanted()
    for _, key in ipairs(Float.KEYS) do if not isWanted(key) then hide(key) end end
end

--- Go by the settings and by where the player is: show, hide, size, place and draw each of them.
function Float.Sync()
    forgetSoon()
    NS.Fresh.Refresh()
    local line = frames.ticker
    if line and line.moving and isLine("ticker") then drop(line) end      -- joined in mid-drag: let go where it is, with its own place kept
    for _, key in ipairs(Float.KEYS) do showOrHide(key) end      -- the ring first, for the line to stand against
    NS.FreshList.Repaint()
    if not Float.AnyShown() then stop() end
end

-- ---------------------------------------------------------------------------------------------
-- WHEN
-- ---------------------------------------------------------------------------------------------

-- The same, in the frame after this one and once however often it is asked for. The login, a loading screen and the end of combat
-- are frames every addon works in, so nothing is built or drawn in them (performance-§13).
local function syncSoon()
    if not soon then soon = NS.addon:ScheduleTimer(Float.Sync, 0) end
end

-- What has to go goes at once, the rest a frame later.
NS.addon.OnFloatPlace = function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then combat = true
    elseif event == "PLAYER_REGEN_ENABLED" then combat = false end
    hideUnwanted()
    syncSoon()
end

for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
    "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    NS.FEATURE_EVENTS[#NS.FEATURE_EVENTS + 1] = { event, "OnFloatPlace" }
end

-- A skin switch paints the colors by itself; what goes by a tag or a count is drawn again.
if NS.Skin and NS.Skin.OnLooksChanged then
    NS.Skin.OnLooksChanged(function()
        Float.Paint()
        NS.FreshList.Repaint()
        NS.AdCard.Repaint()
        Float.PaintAlerts()
    end)
end

-- At the first login the skin picker starts test mode in the login's own frame, where a Sync waits already.
NS.World.AFTER_TURN[#NS.World.AFTER_TURN + 1] = function() if not soon then Float.Sync() end end

NS.STAND_UP[#NS.STAND_UP + 1] = function()
    combat = NS.Compat.InCombatLockdown()
    syncSoon()
end
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    forgetSoon()
    for _, key in ipairs(Float.KEYS) do hide(key) end
    stop()
end
