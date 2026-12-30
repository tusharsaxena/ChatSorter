local addonName, NS = ...
-- modules/Window.lua — NS.Window, the Chat Sorter window's shell and the one surface every opener
-- calls (the `show` / `hide` / `toggle` verbs, the launcher's Show window entry, test mode, the
-- simulator, the key binding, the Master controls), and the key binding's button and labels.
--
-- THE SHELL (standalone-windows). Title bar with the bare name (BRAND_SHORT), the title-bar marks
-- lock · size · minimize · settings · close (W.HeaderButtons), the test strip and the sim strip docked
-- under the title bar (preview-mode), a footer (W.Footer) with the resize grip in its corner
-- (Core.MakeResizable, hidden while locked), the fold to the title bar (W.Fold, with the mode
-- marker), the fade (W.Fader) and Escape (UISpecialFrames). `f.body` is the room between them, hung
-- from `f.top`, which follows the strips. What is in it is the tabs' (modules/Tabs.lua).
--
-- TWO SIZES (`window.layout`): "full" with every tab, and "compact" with the board alone, which fits beside the game.
-- The size mark switches; each keeps a place and a size of its own.
--
-- THE BINDING (Bindings.xml, in this addon's category; launcher-§6): Show window,
-- `CLICK ChatSorterToggleWindow:LeftButton`, one toggle per press, W.Toggle, the handler the
-- `toggle` verb and the launcher's Show window run. No default key. The button is plain (no secure
-- template), hidden, and named for good: the client stores the player's key against the name, so a
-- rename unbinds every player's key. A press while stood down refuses on the one refusal line.
--
-- GEOMETRY (architecture-§5's named owner): `window.point`, `window.size`, the same two in `window.compact`,
-- `window.layout` and `window.minimized` are written here alone, by a drag, a resize, the size mark and the minimize
-- mark. The Window page's Window size goes through W.SetLayout too; no control sets the others. The size
-- the window opens at is the stored one (else the default), never under the least one
-- (C.WINDOW's MIN_W and MIN_H for that layout), cut to the screen at the window's scale; a screen too small for the least
-- size wins, and lowers the resize grip's bounds with it (fitBounds). The cut is never stored, so a
-- larger screen gets the player's size back: a resize stores the axis it moved, never under the least,
-- and leaves the other as it was.
--
-- LOAD-BEARING: creates the binding button and publishes NS.BINDINGS at FILE SCOPE, read by
-- settings/General.lua's Keybindings tab at FILE SCOPE (the # Modules -> # Settings order).

NS.Window = NS.Window or {}
local W = NS.Window
local L, C = NS.L, NS.Constants
local WIN = C.WINDOW

W.FRAME_NAME = WIN.NAME

local frame   -- built on the first show

-- The title bar's height: the skin's `title.height` (standalone-windows, *Window chrome geometry*),
-- else the published 30 with no skin library.
local function titleHeight()
    return tonumber(NS.Skin.Token("title.height")) or 30
end

-- The profile's window table (drag-, resize- and fold-only state).
local function geometry()
    local p = NS.db and NS.db.profile
    if not p then return {} end
    p.window = p.window or {}
    return p.window
end

--- Which of its two sizes the window is in: "full" or "compact".
function W.Layout() return geometry().layout == "compact" and "compact" or "full" end

-- Where the layout in use keeps its place and size: the window table itself for the full one.
local function own()
    local g = geometry()
    if W.Layout() == "full" then return g end
    g.compact = g.compact or {}
    return g.compact
end

-- The layout's first and least size.
local function metrics() return W.Layout() == "full" and WIN.FULL or WIN.COMPACT end

local function isFolded() return geometry().minimized == true end

-- `v` as a screen coordinate: a finite number that is not a secret, else nil.
local function coord(v)
    if NS.Compat.IsSecret(v) then return nil end
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

-- Pin the window by its top-left where it already is, so a fold or an expand changes the height under
-- the title bar and never moves it. Writes nothing to the profile.
local function pinTopLeft(f)
    local l, t = coord(f:GetLeft()), coord(f:GetTop())
    if not (l and t) then return end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
end

local function savePoint()
    if frame._folded then
        local l, t = coord(frame:GetLeft()), coord(frame:GetTop())
        if l and t then
            own().point = { "TOPLEFT", "BOTTOMLEFT", l, t }
            return
        end
    end
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    if point then own().point = { point, relativePoint, x, y } end
end

local function applyPoint()
    local pt = own().point
    frame:ClearAllPoints()
    if type(pt) == "table" and type(pt[1]) == "string" then
        frame:SetPoint(pt[1], UIParent, pt[2] or pt[1], tonumber(pt[3]) or 0, tonumber(pt[4]) or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

-- `size` cut to `screen` (UIParent's size, one axis) at the window's `scale`. A screen that cannot be
-- read cuts nothing.
local function fit(size, screen, scale)
    screen = coord(screen)
    if not screen or screen <= 0 then return size end
    return math.min(size, math.floor(screen / scale))
end

-- The window's scale, a number over zero.
local function windowScale()
    local scale = tonumber(NS.GetSetting("scale")) or 1
    return scale > 0 and scale or 1
end

-- `w` by `h` raised to the least size, then cut to the screen, which wins over it.
local function fitScreen(w, h)
    local scale, m = windowScale(), metrics()
    return fit(math.max(m.MIN_W, w), UIParent:GetWidth(), scale),
        fit(math.max(m.MIN_H, h), UIParent:GetHeight(), scale)
end

-- The size to open at: the saved one (else the default), fitted.
local function openSize()
    local s, m = own().size, metrics()
    return fitScreen(type(s) == "table" and tonumber(s[1]) or m.WIDTH,
        type(s) == "table" and tonumber(s[2]) or m.HEIGHT)
end

-- The least size the grip may drag to: the window's own, or the screen's where that is smaller, or the
-- first pull on the grip would push the window past the screen. The greatest stays the library's.
local function fitBounds()
    if not frame.resizeGrip or type(frame.GetResizeBounds) ~= "function" then return end
    local _, _, maxW, maxH = frame:GetResizeBounds()
    local w, h = fitScreen(0, 0)
    frame:SetResizeBounds(w, h, math.max(w, coord(maxW) or w), math.max(h, coord(maxH) or h))
end

local function applySize()
    local w, h = openSize()
    frame:SetSize(w, h)
    frame._opened = { w, h }
    fitBounds()
end

-- The size of a new opening: the screen may have changed since the last one. A folded window takes the
-- width alone, since its height is the fold's.
local function sizeOpening()
    if not frame._folded then return applySize() end
    local w = openSize()
    frame:SetWidth(w)
    frame._opened[1] = w
    fitBounds()
end

-- Store the size a resize ended at. An axis still at the size it opened at was not moved: its stored
-- value (else the default) stands, so a cut to the screen is never kept. Neither axis is stored under the
-- least size, which a small screen can leave it at.
local function saveSize(w, h)
    local old, opened, m = own().size, frame._opened, metrics()
    local stock, least, now, out = { m.WIDTH, m.HEIGHT }, { m.MIN_W, m.MIN_H }, { w, h }, {}
    for i = 1, 2 do
        if math.abs(now[i] - opened[i]) < 1 then
            out[i] = type(old) == "table" and tonumber(old[i]) or stock[i]
        else
            opened[i] = math.floor(now[i] + 0.5)
            out[i] = opened[i]
        end
        out[i] = math.max(least[i], out[i])
    end
    own().size = out
end

--- The header's lock mark: the same seam `lock`, `unlock` and the launcher's Locked write.
local function toggleLock()
    NS.SetByPath("locked", not NS.GetSetting("locked"))
end

-- The size mark's words and face: what a click makes of the window.
local function sizeTip()
    return W.Layout() == "full" and L["Switch to the small window"] or L["Switch to the full window"]
end

local function paintSizeMark()
    local b, full = frame.sizeButton, W.Layout() == "full"
    if not b then return end
    local face = full and "fullscreen-exit" or "fullscreen-enter"
    if type(b.SetArt) == "function" then b:SetArt(face) elseif b.icon then b.icon:SetTexture(NS.Icon(face)) end
end

-- The title-bar marks (standalone-windows, *Title-bar controls*): lock · size · minimize · settings · close.
-- With no library, a plain close through the one wrapper and no other mark.
local function buildMarks(f, bar)
    local hb = NS.Widgets.HeaderButtons(bar, {
        owner = addonName, frame = f, point = "RIGHT", y = 0,
        makeClose = NS.MakeCloseButton, close = function() W.Hide() end,
        settingsTip = L["Open the settings panel"],
        extras = {
            { key = "lock", icon = "lock", glyph = "L", onClick = toggleLock,
              tip = L["Lock or unlock the window"] },
            { key = "size", icon = "fullscreen-exit", glyph = "<>", onClick = function() W.ToggleLayout() end },
        },
        minimize = { get = isFolded, onClick = function() W.ToggleFold() end },
    })
    if not hb then
        local close = NS.MakeCloseButton(bar, function() W.Hide() end)
        if close then close:SetPoint("RIGHT", bar, "RIGHT", -6, 0) end
        hb = { close = close, extras = {}, right = {}, order = { "close" } }
    end
    f.headerButtons, f.lockButton, f.closeButton, f.settingsButton = hb, hb.extras.lock, hb.close, hb.settings
    f.minimizeButton, f.sizeButton = hb.minimize, hb.extras.size
    if f.sizeButton then NS.Tip.Attach(f.sizeButton, sizeTip, "chrome") end
    local level = f:GetFrameLevel() + C.LAYERS.LEVEL.CHROME
    for _, e in ipairs(hb.right or {}) do e.frame:SetFrameLevel(level) end
end

-- ── the mode strips ─────────────────────────────────────────────────────────────────────────

-- The mode the addon is in: "sim" while a session runs, "test" in test mode, else nil.
local function mode()
    if NS.Sim and NS.Sim:IsActive() then return "sim" end
    if NS.IsTestMode() then return "test" end
    return nil
end

-- One mode strip (preview-mode, *Where the strip sits*): docked by the library directly under the
-- title bar, full width, born hidden; showStrips shows the mode's one. `tip` says what its right-click menu holds.
local function buildStrip(f, bar, kind, text, tip, placeTop)
    local strip = NS.Widgets.TestStrip(f, {
        kind = kind, text = text, owner = addonName, icon = NS.Icon("info"),
        onEnd = kind == "test" and function() NS.ToggleTestMode() end or nil,
        sim = kind == "sim" and NS.Sim or nil,
        dock = "title", titleBar = bar, window = f,
        onOffset = function(offset) placeTop(offset) end,
    })
    if strip then
        strip:SetFrameLevel(f:GetFrameLevel() + C.LAYERS.LEVEL.OVERLAY)
        NS.Tip.Attach(strip, tip, "chrome")
        strip:Hide()
    end
    return strip
end

-- The window's two mode strips under its title bar, and `f.top`, where its body starts: directly under
-- the title bar, or under a strip while one shows.
local function addStrips(f, bar)
    f.top = CreateFrame("Frame", nil, f)
    f.top:SetHeight(1)
    local function placeTop(offset)
        offset = offset or 0
        if f.topOffset == offset then return end
        f.topOffset = offset
        f.top:ClearAllPoints()
        f.top:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -offset)
        f.top:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -offset)
    end
    f.placeTop = placeTop
    placeTop(0)
    f.strip = buildStrip(f, bar, "test", L["Test mode: these ads are made up. What you change here is not kept."],
        L["Right-click to end test mode."], placeTop)
    f.simStrip = buildStrip(f, bar, "sim", L["Sim mode: a made-up chat with the rules as they ship. Nothing is saved."],
        L["Right-click to end the simulation, play its next step or start it over."], placeTop)
end

-- Show the strip of the mode the addon is in (one marker per mode on screen, preview-mode) and set the
-- body under it.
local function showStrips(f)
    local m, offset = mode(), 0
    if f.strip then f.strip:SetShown(m == "test") end
    if f.simStrip then f.simStrip:SetShown(m == "sim") end
    local strip = m == "test" and f.strip or m == "sim" and f.simStrip
    if strip then offset = strip:BodyOffset() end
    f.placeTop(offset)   -- a strip hidden with its window tells no offset
end

local function buildTitle(f)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    bar:SetHeight(titleHeight())
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    -- A locked window does not move (the `locked` setting, the lock mark, the `lock` verb).
    bar:SetScript("OnDragStart", function()
        if NS.GetSetting("locked") == true then return end
        f:StartMoving()
    end)
    bar:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        savePoint()
    end)
    f.titleBar = bar
    f.title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("CENTER", bar, "CENTER", 0, 0)
    f.title:SetText(C.BRAND_SHORT)
    NS.Skin.TitleBar(bar, { text = f.title })
    buildMarks(f, bar)
    addStrips(f, bar)
end

local function buildFooter(f)
    f.foot = NS.MakeFooter(f, { grip = true }) or NS.BareFooter(f)
end

-- The body: the room between the title bar (or a strip) and the footer, which the tabs fill.
local function buildBody(f)
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", f.top, "BOTTOMLEFT", WIN.INSET, 0)
    body:SetPoint("BOTTOMRIGHT", f.foot, "TOPRIGHT", -WIN.INSET, 0)
    f.body = body
    NS.Tabs.Build(f)
end

local function makeResizable(f)
    NS.MakeResizable(f, {
        minWidth = metrics().MIN_W, minHeight = metrics().MIN_H, owner = addonName,
        -- A locked window hides its grip and refuses a press (standalone-windows, *Locking*): the same
        -- `locked` setting the title-bar drag reads. applyLook syncs it on every lock route.
        isLocked = function() return NS.GetSetting("locked") == true end,
        gripParent = f.foot,
        -- The size and the anchor are saved once, on the grip's mouse-up (standalone-windows, *Resizing*).
        onResizeStop = function(w, h)
            if frame._folded then return end
            if type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
                saveSize(w, h)
            end
            savePoint()
            W.Render()
        end,
    })
    fitBounds()
    if f.resizeGrip then NS.Tip.Attach(f.resizeGrip, L["Drag to resize the window."], "chrome") end
end

local function opacity() return NS.GetSetting("alpha") or 1 end

-- The Master controls' look: the stored scale, opacity and lock (the lock mark's art and the grip
-- follow it). The opacity is the fader's resting alpha.
local function applyLook()
    frame:SetScale(NS.GetSetting("scale") or 1)
    if frame.fader then frame.fader:SetRestingAlpha(opacity()) else frame:SetAlpha(opacity()) end
    local locked = NS.GetSetting("locked") == true
    frame:SetMovable(not locked)
    local grip = frame.resizeGrip
    if grip and grip.Sync then grip:Sync() end
    local lock = frame.lockButton
    local face = locked and "lock" or "unlock"
    if lock and type(lock.SetArt) == "function" then
        lock:SetArt(face)
    elseif lock and lock.icon then
        lock.icon:SetTexture(NS.Icon(face))
    end
end

-- ── the fold (standalone-windows, *The minimize mark*) ──────────────────────────────────────

local FOLD_BODY = { "strip", "simStrip", "body", "foot" }

-- The fold's `body`: one object whose SetShown hides the shown parts and shows them again.
local function foldBody(f)
    local hid
    return { SetShown = function(_, on)
        if on then
            for _, part in ipairs(hid or {}) do part:Show() end
            hid = nil
            return
        end
        hid = hid or {}
        for _, key in ipairs(FOLD_BODY) do
            local part = f[key]
            if type(part) == "table" and part:IsShown() then
                hid[#hid + 1] = part
                part:Hide()
            end
        end
    end }
end

local function onFold(f, down)
    local was = f._folded == true
    f._folded = down
    local mark = f.minimizeButton
    if was ~= down and mark and type(mark.SetMinimized) == "function" then mark:SetMinimized(down) end
    if not down and was then W.Render() end
end

local function buildFold(f)
    local Wd = NS.Widgets
    if type(Wd.Fold) ~= "function" then return end
    f.fold = Wd.Fold(f, {
        host = f, header = titleHeight() + 2, body = foldBody(f), grip = f.resizeGrip,
        get = function() return isFolded() end,
        set = function(_, down) geometry().minimized = down end,
        onFold = onFold,
        -- The folded title bar keeps the mode's word (preview-mode, *A minimized window keeps a marker*).
        marker = {
            mode  = function() return mode() end,
            word  = function(m) return m == "sim" and L["Sim mode"] or L["Test mode"] end,
            strips = { f.strip, f.simStrip }, owner = addonName, parent = f.titleBar,
        },
    })
end

local function layFold()
    if not frame.fold then return end
    if isFolded() then
        pinTopLeft(frame)
        frame.fold:Apply()
        return
    end
    frame.fold:Apply()
    applySize()
end

local function build()
    local f = CreateFrame("Frame", WIN.NAME, UIParent, "BackdropTemplate")
    f:SetFrameStrata(C.LAYERS.STRATA.WINDOW_PERSISTENT)
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    frame = f
    applySize()
    applyPoint()
    buildTitle(f)
    buildFooter(f)
    buildBody(f)
    makeResizable(f)
    NS.ApplySkin(f)
    NS.Skin.Shell(f, { noTopBar = true })
    NS.Skin.Header(f, { bars = { f.titleBar } })
    if type(UISpecialFrames) == "table" then tinsert(UISpecialFrames, WIN.NAME) end
    f:SetScript("OnHide", function()
        NS.CloseMenu()
        if not f:IsShown() then NS.Debug("UI", "window closed") end   -- hidden with the whole interface it is still open
    end)
    f.fader = NS.Fader(f, opacity)
    applyLook()
    paintSizeMark()
    buildFold(f)
    layFold()
    return f
end

-- ── painting ────────────────────────────────────────────────────────────────────────────────

--- Show the strip of the mode the addon is in on an open window, and the folded title bar's word.
function W.RefreshStrips()
    if not frame then return end
    if not frame._folded then showStrips(frame) end
    if frame.fold then frame.fold:RefreshMarker() end
end

--- One repaint of an open window: its strips and the tab that is open. A no-op while it is closed.
function W.Render()
    W.RefreshStrips()
    if W.IsShown() and not frame._folded then NS.Tabs.Paint() end
end

-- ── opening and closing ─────────────────────────────────────────────────────────────────────

--- The window frame, or nil before the first show (the suites and the skin-switch test read it).
function W.Frame() return frame end

--- Whether the window is on screen: the LOGICAL state, false from the start of a fade-out.
--- @return boolean
function W.IsShown() return frame ~= nil and NS.FadeShown(frame) end

--- Show the window. Refused while stood down, through the one refusal helper.
--- @return boolean
function W.Show()
    local refusal = NS.StoodDownRefusal()
    if refusal then NS.Print(refusal) return false end
    if W.IsShown() then return true end
    if frame then sizeOpening() end
    local f = frame or build()
    NS.FadeShow(f)
    if NS.State.debug then NS.Debug("UI", "window shown (folded=%s)", W.IsFolded()) end
    W.Render()
    return true
end

function W.Hide()
    if not frame then return end
    NS.FadeHide(frame)
end

--- The `toggle` verb, the launcher's Show window entry (toggleWindow) and the Show window binding.
--- @return boolean shown
function W.Toggle()
    local refusal = NS.StoodDownRefusal()
    if refusal then NS.Print(refusal) return false end
    if W.IsShown() then
        W.Hide()
        return false
    end
    return W.Show()
end

--- Re-apply the stored scale, opacity, lock, size and position, and repaint an open window.
function W.ApplySettings()
    if frame then
        applySize()
        applyPoint()
        applyLook()
        paintSizeMark()
        layFold()
    end
    W.Render()
end

--- Put the window in its other size, "full" or "compact", at that one's own place. A folded window stays folded.
function W.SetLayout(layout)
    if layout == W.Layout() or (layout ~= "full" and layout ~= "compact") then return end
    NS.CloseMenu()
    geometry().layout = layout
    NS.Debug("UI", "window size %s", layout)
    W.ApplySettings()
    NS.Helpers.RefreshScalars()      -- the Window page shows it too
end

--- The size mark's click.
function W.ToggleLayout() W.SetLayout(W.Layout() == "full" and "compact" or "full") end

--- The minimize mark's click: fold the window to its title bar, or expand it.
--- @return boolean
function W.ToggleFold()
    if not (frame and frame.fold) then return false end
    pinTopLeft(frame)
    return frame.fold:Toggle()
end

--- Whether the window is folded to its title bar now.
function W.IsFolded() return frame ~= nil and frame._folded == true end

--- Master controls' Reset position: the window back to the screen's center, in both sizes (how large they are is kept).
function W.ResetPosition()
    local g = geometry()
    g.point = nil
    if g.compact then g.compact.point = nil end
    if frame then
        applySize()
        applyPoint()
        layFold()
    end
end

--- The stand-down: the window comes down with the addon (slash-commands-§7).
function W.StandDown() W.Hide() end

-- A skin switch repaints an open window.
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(function() W.Render() end) end

-- Test mode moved: the strips follow. On the window's own bus target (architecture-§4); the bus
-- record takes it down with the addon and replays it on the stand-up (core/Bus.lua).
W.__ev = NS.NewBusTarget()
if W.__ev then W.__ev:RegisterMessage(NS.MSG.TEST_MODE_CHANGED, function() W.Render() end) end

-- Other ads, rules and tags are on (core/World.lua).
NS.World.AFTER_TURN[#NS.World.AFTER_TURN + 1] = function() W.Render() end

-- ---------------------------------------------------------------------------------------------
-- The key binding (see the header), filed under its permanent name.
-- ---------------------------------------------------------------------------------------------
W.TOGGLE_BUTTON = "ChatSorterToggleWindow"
do
    local button = CreateFrame("Button", W.TOGGLE_BUTTON, UIParent)
    button:RegisterForClicks("AnyDown")
    button:SetScript("OnClick", function() W.Toggle() end)
    button:Hide()
    W.__toggleButton = button   -- the suites drive it by reference
    BINDING_HEADER_CHATSORTER = C.BRAND
    local command = ("CLICK %s:LeftButton"):format(W.TOGGLE_BUTTON)
    _G["BINDING_NAME_" .. command] = L["Toggle Chat Sorter window"]   -- luacheck: ignore 122 (the client reads it by this built name)
    NS.BINDINGS = { { command = command, tooltip = L["Shows or hides the Chat Sorter window."] } }
end
