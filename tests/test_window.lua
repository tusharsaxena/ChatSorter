-- tests/test_window.lua — the Chat Sorter window: chrome, lock, position, test mode and its strip.
local T = _G.CS_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local function fresh()
    if NS.IsTestMode() then NS.ToggleTestMode() end
    NS.Window.Hide()
end

test("window: Show builds a toplevel, clamped window in the layers table's strata, Escape-closable", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    assertTrue(NS.Window.IsShown(), "shown")
    assertEqual(f:GetFrameStrata(), "MEDIUM")
    local found = false
    for _, name in ipairs(M.UISpecialFrames) do if name == NS.Window.FRAME_NAME then found = true end end
    assertTrue(found, "registered in UISpecialFrames")
    NS.Window.Hide()
    assertFalse(NS.Window.IsShown(), "hidden")
end)

test("window: the layers table has the standard's keys, each with its one strata (frame-layering-§1)", function()
    -- red under: a table keyed WINDOW = MEDIUM: WINDOW is the published key of a window opened on demand over others
    local got = {}
    for key, strata in pairs(NS.Constants.LAYERS.STRATA) do got[#got + 1] = key .. "=" .. strata end
    table.sort(got)
    assertEqual(table.concat(got, " "), "HUD=MEDIUM HUD_POPUP=HIGH POPUP=FULLSCREEN_DIALOG WINDOW_PERSISTENT=MEDIUM")
end)

test("window: every strata and level is read from the layers table (frame-layering-§5)", function()
    -- red under: a typed strata, or a level raised by a bare number
    local bad = {}
    for _, path in ipairs(T.loadedAddonFiles) do
        local f, n = assert(io.open(path, "rb")), 0
        for line in f:lines() do
            n = n + 1
            local typed = line:find('SetFrameStrata%(%s*"') or line:find("SetFrameLevel%(%s*%d")
                or line:find("GetFrameLevel%(%)%s*[%+%-]%s*%d")
            if typed then bad[#bad + 1] = path .. ":" .. n end
        end
        f:close()
    end
    assertEqual(table.concat(bad, ", "), "")
end)

test("window: the title-bar marks are lock, minimize, settings, close, left to right (standalone-windows)", function()
    fresh()
    NS.Window.Show()
    local hb = NS.Window.Frame().headerButtons
    assertEqual(table.concat(hb.order, ","), "lock,minimize,settings,close")
    NS.Window.Hide()
end)

test("window: the lock mark writes `locked` through the seam, and the lock holds the drag", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    local realMovable, movable = f.SetMovable, nil
    f.SetMovable = function(_, on) movable = on end
    local lock = f.headerButtons.extras.lock
    lock:GetScript("OnClick")(lock, "LeftButton")
    local locked, heldMovable = NS.GetSetting("locked"), movable
    lock:GetScript("OnClick")(lock, "LeftButton")
    f.SetMovable = realMovable
    NS.Window.Hide()
    assertTrue(locked == true, "the mark locked the window")
    assertFalse(heldMovable, "a locked window is not movable")
    assertTrue(NS.GetSetting("locked") == false, "a second click unlocks")
    assertTrue(movable, "unlocked, it moves")
end)

-- RV124A-IS (LibKa0s v1.124.0, WidgetsHeader minor 3): the lock mark's face is swapped through the
-- mark's own SetArt, never by a write into its texture.
test("window: the lock mark shows the padlock of the lock's state, through the mark's SetArt", function()
    fresh()
    NS.SetByPath("locked", false)
    NS.Window.Show()
    local lock = NS.Window.Frame().headerButtons.extras.lock
    assertEqual(lock.icon:GetTexture(), NS.Icon("unlock"), "unlocked: the open padlock")
    -- red under: the face written into the mark's texture (its GetArt still the built "lock")
    assertEqual(lock:GetArt(), "unlock", "the mark knows its face")
    NS.SetByPath("locked", true)
    assertEqual(lock.icon:GetTexture(), NS.Icon("lock"), "locked: the closed padlock")
    assertEqual(lock:GetArt(), "lock")
    NS.SetByPath("locked", false)
    NS.Window.Hide()
end)

test("window: a title-bar drag's end stores the drop point, and Reset position clears it", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    local realGetPoint = f.GetPoint
    f.GetPoint = function() return "TOPLEFT", M.UIParent, "TOPLEFT", 40, -50 end
    f.titleBar:GetScript("OnDragStop")(f.titleBar)
    f.GetPoint = realGetPoint
    local p = NS.db.profile.window.point
    NS.Window.ResetPosition()
    NS.Window.Hide()
    assertEqual(p and p[1], "TOPLEFT")
    assertEqual(p and p[3], 40)
    assertEqual(NS.db.profile.window.point, nil, "Reset position puts the window back at the center")
end)

test("window: hidden in the middle of a drag or a resize, it lets go and keeps its place", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    local bar, grip = f.titleBar, f.resizeGrip
    local real = { StopMovingOrSizing = f.StopMovingOrSizing, GetPoint = f.GetPoint }
    local stops = 0
    f.StopMovingOrSizing = function() stops = stops + 1 end
    f.GetPoint = function() return "TOPLEFT", M.UIParent, "TOPLEFT", 40, -50 end
    local hidden = f:GetScript("OnHide")
    hidden(f)
    local idle = stops
    bar:GetScript("OnDragStart")(bar)
    hidden(f)
    local dragged, p = stops, NS.db.profile.window.point
    hidden(f)
    local after = stops
    if grip then
        grip:GetScript("OnMouseDown")(grip, "LeftButton")
        hidden(f)
    end
    for k, v in pairs(real) do f[k] = v end
    NS.Window.ResetPosition()
    NS.Window.Hide()
    assertEqual(idle, 0, "nothing was being moved")
    -- red under: a hide that leaves the move going
    assertEqual(dragged, 1)
    assertEqual(p and p[1] .. " " .. p[3], "TOPLEFT 40")
    assertEqual(after, 1, "once")
    assertTrue(grip ~= nil and stops == 2, "the resize too")
end)

test("window: a locked window does not start a drag", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    local realStart, started = f.StartMoving, 0
    f.StartMoving = function() started = started + 1 end
    NS.SetByPath("locked", true)
    f.titleBar:GetScript("OnDragStart")(f.titleBar)
    NS.SetByPath("locked", false)
    f.titleBar:GetScript("OnDragStart")(f.titleBar)
    f.StartMoving = realStart
    NS.Window.Hide()
    assertEqual(started, 1, "only the unlocked drag moved the window")
end)

test("window: test mode opens the window with the strip, and off takes both down", function()
    -- red under: a Refresh that never shows the strip, or a ToggleTestMode that leaves the window up
    fresh()
    NS.ToggleTestMode()
    local f = NS.Window.Frame()
    assertTrue(NS.Window.IsShown(), "test mode showed the window")
    assertTrue(f.strip ~= nil and f.strip:IsShown(), "the test strip shows under the title bar")
    NS.ToggleTestMode()
    assertFalse(NS.Window.IsShown(), "test mode took down the window it opened")
    assertFalse(f.strip:IsShown(), "the strip hides with test mode")
end)

test("window: combat ends test mode (preview-mode)", function()
    fresh()
    NS.ToggleTestMode()
    NS.addon:OnEnterCombat()
    assertFalse(NS.IsTestMode(), "combat ended test mode")
    assertFalse(NS.Window.IsShown(), "and took down the window it opened")
end)

test("window: test mode refuses to start in combat", function()
    fresh()
    local real = M.InCombatLockdown
    M.InCombatLockdown = function() return true end
    M.__resetPrinted()
    NS.ToggleTestMode()
    M.InCombatLockdown = real
    assertFalse(NS.IsTestMode(), "test mode started in combat")
    assertTrue(table.concat(M.__printed(), "\n"):find("cannot start in combat", 1, true) ~= nil, "the refusal line")
end)

test("window: Master scale and opacity reach the window", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    local realScale, scale = f.SetScale, nil
    f.SetScale = function(_, v) scale = v end
    NS.SetByPath("scale", 1.25)
    NS.SetByPath("alpha", 0.5)
    local alpha = f:GetAlpha()
    f.SetScale = realScale
    NS.SetByPath("scale", 1)
    NS.SetByPath("alpha", 1)
    NS.Window.Hide()
    assertEqual(scale, 1.25)
    assertEqual(alpha, 0.5)
end)

test("window: the sim strip docks under the title bar while a simulation is active, and hides after", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    assertTrue(f.simStrip ~= nil, "the sim strip is built with the window")
    assertFalse(f.simStrip:IsShown(), "no simulation: the sim strip is hidden")
    NS.Window.Hide()
end)

test("window: the fold collapses the body and a second toggle restores it", function()
    fresh()
    NS.Window.Show()
    assertFalse(NS.Window.IsFolded(), "opens unfolded")
    NS.Window.ToggleFold()
    assertTrue(NS.Window.IsFolded(), "folded")
    NS.Window.ToggleFold()
    assertFalse(NS.Window.IsFolded(), "unfolded")
    NS.Window.Hide()
end)

test("window: the fold pins through NS.Compat.IsSecret, so a coordinate it rejects is never set", function()
    fresh()
    NS.Window.Show()
    local f = NS.Window.Frame()
    local realLeft, realTop, realSet, realSecret = f.GetLeft, f.GetTop, f.SetPoint, NS.Compat.IsSecret
    local pinned = false
    f.GetLeft = function() return 100 end
    f.GetTop = function() return 200 end
    f.SetPoint = function(self, p, rel, rp, x, y, ...)
        if x == 100 and y == 200 then pinned = true end
        if realSet then return realSet(self, p, rel, rp, x, y, ...) end
    end
    NS.Compat.IsSecret = function() return true end
    NS.Window.ToggleFold()
    -- red under: a raw issecretvalue read, which calls 100 and 200 plain and re-pins the window there
    assertFalse(pinned, "a coordinate NS.Compat.IsSecret rejects is never set")
    NS.Compat.IsSecret = realSecret
    NS.Window.ToggleFold()
    assertTrue(pinned, "a plain coordinate pins the window by its top-left")
    f.GetLeft, f.GetTop, f.SetPoint = realLeft, realTop, realSet
    NS.Window.Hide()
end)

test("window: it opens at 1160 x 600, cut to the screen at the window's scale, and the cut is never stored", function()
    fresh()
    local ui, scale = M.UIParent, NS.GetSetting("scale")
    local realW, realH, realSize = rawget(ui, "GetWidth"), rawget(ui, "GetHeight"), NS.db.profile.window.size
    NS.Window.Show()
    NS.Window.Hide()
    local f = NS.Window.Frame()
    local realSet, w, h = rawget(f, "SetSize"), nil, nil
    rawset(f, "SetSize", function(_, x, y) w, h = x, y end)
    local function openOn(sw, sh, s, size)
        ui.GetWidth, ui.GetHeight = function() return sw end, function() return sh end
        NS.db.profile.scale, NS.db.profile.window.size = s, size
        NS.Window.Show()
        NS.Window.Hide()
        return w .. "x" .. h
    end
    local got = {
        openOn(1920, 1080, 1), openOn(900, 500, 1), openOn(1920, 1080, 2), openOn(0, 0, 1),
        openOn(1100, 600, 1, { 1500, 900 }), openOn(1920, 1080, 1, { 1500, 900 }), openOn(1920, 1080, 1, { 700, 400 }),
        openOn(1920, 1080, 1, { 700, 900 }), openOn(1920, 1080, 1, { 1500, 900 }),
    }
    local stored = NS.db.profile.window.size
    rawset(f, "SetSize", realSet)
    rawset(ui, "GetWidth", realW)
    rawset(ui, "GetHeight", realH)
    NS.db.profile.scale, NS.db.profile.window.size = scale, realSize
    assertEqual(table.concat(got, " "), "1160x600 900x500 960x540 1160x600 1100x600 1500x900"
        .. " 900x460 900x900 1500x900", "a stored size under the least opens at the least, a larger one is kept")
    assertEqual(stored[1], 1500, "the player's own size stands in the profile")
end)

-- Run `fn(f, size)` on a fake `w` x `h` screen, the window built and shut, its stored size `stored`;
-- size() answers the size last set, "WxH". Everything is put back after.
local function onScreen(w, h, stored, fn)
    fresh()
    local scr = dofile("tests/_kit/mock_screen.lua")(M, { width = w, height = h })
    local win = NS.db.profile.window
    local realSize, realPoint = win.size, win.point
    win.size = stored
    NS.Window.Show()
    NS.Window.Hide()
    local f = NS.Window.Frame()
    local got = {}
    rawset(f, "SetSize", function(_, x, y) got.w, got.h = x, y end)
    rawset(f, "SetWidth", function(_, x) got.w = x end)
    rawset(f, "SetHeight", function(_, y) got.h = y end)
    rawset(f, "GetWidth", function() return got.w end)
    rawset(f, "GetHeight", function() return got.h end)
    local ok, err = pcall(fn, f, function() return ("%sx%s"):format(tostring(got.w), tostring(got.h)) end, scr, got)
    NS.Window.Hide()
    for _, k in ipairs({ "SetSize", "SetWidth", "SetHeight", "GetWidth", "GetHeight", "SetPoint" }) do rawset(f, k, nil) end
    win.size, win.point = realSize, realPoint
    scr.restore()
    if not ok then error(err, 0) end
end

-- A pull on the grip that ends at `w` x `h` (nil: that axis not moved); answers the stored size.
local function resize(f, got, w, h)
    f.resizeGrip:__fire("OnMouseDown", "LeftButton")
    got.w, got.h = w or got.w, h or got.h
    f.resizeGrip:__fire("OnMouseUp", "LeftButton")
    return table.concat(NS.db.profile.window.size, "x")
end

test("window: a resize keeps the larger stored size of the axis it did not move", function()
    onScreen(1400, 800, { 1500, 900 }, function(f, size, _, got)
        NS.Window.Show()
        assertEqual(size(), "1400x800", "cut to the screen")
        -- red under: both axes stored from the frame
        assertEqual(resize(f, got, nil, 700), "1500x700", "only the height moved")
        assertEqual(resize(f, got, 1250, nil), "1250x700", "then the width")
        assertEqual(resize(f, got, 1400, nil), "1400x700", "back out to the edge of the screen: the player's own size now")
        NS.db.profile.window.size = nil
        NS.Window.Hide()
        NS.Window.Show()
        assertEqual(resize(f, got, 1300, nil), "1300x600", "with nothing stored, the untouched axis keeps the default")
    end)
end)

test("window: it never gets smaller than 900 x 460, and a smaller screen lowers the grip's bounds, never the stored size", function()
    local function least(f)
        local w, h = f:GetResizeBounds()
        return w .. "x" .. h
    end
    onScreen(1920, 1080, { 700, 400 }, function(f, _, _, got)
        NS.Window.Show()
        -- red under: a grip that keeps the library's own bounds
        assertEqual(least(f), "900x460")
        assertEqual(resize(f, got, 1300, nil), "1300x460", "a height under the least is stored at the least")
    end)
    onScreen(700, 400, nil, function(f, size, _, got)
        NS.Window.Show()
        assertEqual(size(), "700x400", "the screen wins")
        -- red under: bounds past the screen, which the first pull on the grip would snap the window to
        assertEqual(least(f), "700x400")
        assertEqual(resize(f, got, 690, 390), "900x460", "what is stored is for a screen with room")
        NS.db.profile.scale = 0.5
        NS.Window.Hide()
        NS.Window.Show()
        local half = least(f)
        NS.db.profile.scale = 1
        assertEqual(half, "900x460", "room at half the scale")
    end)
end)

test("window: Reset position and a profile reset open at the new default size", function()
    onScreen(1920, 1080, nil, function(_, size)
        NS.Window.Show()
        NS.Window.ResetPosition()
        assertEqual(size(), "1160x600")
        NS.db.profile.window.size = { 1500, 900 }
        NS.Window.ResetPosition()
        assertEqual(size(), "1500x900", "Reset position keeps the player's size")
        NS.db.profile.window.size = nil   -- what a profile reset leaves
        NS.Window.ApplySettings()
        assertEqual(size(), "1160x600")
    end)
end)
