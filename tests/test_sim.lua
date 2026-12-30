-- tests/test_sim.lua — the in-game simulator's host (preview-mode, *The in-game simulator*):
-- the Sim mode pair, the refusals and the sample people. What the scenarios do is tests/test_demo.lua's.
local T = _G.CS_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

test("sim: the instance is the library's, its verb /cs sim", function()
    assertTrue(type(NS.Sim) == "table" and type(NS.Sim.RunVerb) == "function", "NS.Sim is built")
    assertFalse(NS.Sim:IsActive(), "nothing runs at load")
end)

test("sim: Sim mode reads the panel and ToggleSim opens and closes it", function()
    assertFalse(NS.IsSimMode(), "off at load")
    NS.ToggleSim()
    assertTrue(NS.IsSimMode(), "the toggle opened the sim panel")
    NS.ToggleSim()
    assertFalse(NS.IsSimMode(), "a second toggle closed it")
end)

test("sim: each refusal answers its own line, and none answers nil", function()
    local H = NS.SimHost
    assertEqual(H.Refusal(), nil, "nothing refuses out of combat, solo and outside")
    NS.ToggleTestMode()
    assertTrue(tostring(H.Refusal()):find("test mode", 1, true) ~= nil, "test mode refuses")
    NS.ToggleTestMode()
    NS.Window.Hide()
    local realGroup = M.IsInGroup
    M.IsInGroup = function() return true end
    assertTrue(tostring(H.Refusal()):find("in a group", 1, true) ~= nil, "a group refuses")
    M.IsInGroup = realGroup
    local realInst = M.IsInInstance
    M.IsInInstance = function() return true, "party" end
    assertTrue(tostring(H.Refusal()):find("in an instance", 1, true) ~= nil, "an instance refuses")
    M.IsInInstance = realInst
end)

test("sim: the sample people are the library's, per client", function()
    local people = NS.SampleCharacters()
    assertTrue(#people >= 1, "the library hands sample characters")
    for _, p in ipairs(people) do
        local name = type(p) == "table" and (p.name or p[1]) or p
        assertTrue(tostring(name):find("^Sample") or tostring(name):find("^Mock"), "a made-up name: " .. tostring(name))
    end
    assertEqual(NS.SAMPLE_CLIENT, T.forever and "forever" or "retail")
end)

test("sim: the stand-down stops a session and closes the panel", function()
    NS.ToggleSim()
    NS.SimStandDown()
    assertFalse(NS.IsSimMode(), "the stand-down closed the panel")
end)

-- Run `fn` with a session of the empty scenario running; it is stopped and the panel closed after.
local function session(fn)
    NS.Window.Hide()
    local ok, err = pcall(function()
        assertTrue(NS.Sim:Start({ scenario = "empty" }), "started")
        fn()
    end)
    if NS.Sim:IsActive() then NS.Sim:Stop() end
    NS.Sim:HidePanel()
    NS.Window.Hide()
    if not ok then error(err, 0) end
end

test("sim: every listed scenario has a labeled timeline", function()
    local SC = NS.SimHost.SCENARIOS
    assertEqual(table.concat(SC.names, ","), "chat,empty")
    for _, name in ipairs(SC.names) do
        local steps = SC.defs[name].timeline(SC.defs[name], {})
        assertTrue(#steps >= 1, name .. " has a step")
        for _, s in ipairs(steps) do
            assertTrue(type(s.label) == "string" and s.label ~= "", name .. ": a labeled step")
            -- the Tags tab has a column Alert, and no bell anywhere
            assertFalse(table.concat(s.tip, " "):lower():find("%f[%a]bell%f[%A]") ~= nil, s.label)
        end
    end
end)

test("sim: a session shows the window under the sim strip, refuses test mode, and stores nothing", function()
    M.__resetSvWrites()
    session(function()
        NS.Sim:Step()
        assertTrue(NS.Window.IsShown(), "the window is up")
        assertTrue(NS.Window.Frame().simStrip:IsShown(), "under the sim strip")
        assertFalse(NS.Window.Frame().strip:IsShown(), "and not the test one")
        M.__resetPrinted()
        NS.ToggleTestMode()
        assertFalse(NS.IsTestMode(), "test mode stays off while a session runs")
        assertTrue(table.concat(M.__printed(), "\n"):find("while a simulation runs", 1, true) ~= nil)
    end)
    assertFalse(NS.Window.Frame().simStrip:IsShown(), "the strip goes with the session")
    assertEqual(#M.__svWrites(), 0)
end)

test("sim: combat ends a running session, and the window it opened goes with it", function()
    session(function()
        NS.addon:OnEnterCombat()
        assertFalse(NS.Sim:IsActive(), "stopped")
        assertFalse(NS.Window.IsShown(), "and the window it opened is down")
    end)
end)

test("sim: the seam wraps every member that is not a fact of the install", function()
    -- red under: a compat file loaded after core/SimSetup.lua, whose members escape the wrap
    assertEqual(table.concat(NS.SimSeam:Unwrapped(), ","), "")
end)
