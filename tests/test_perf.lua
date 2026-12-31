-- tests/test_perf.lua — the perf harness is wired, and every declared bucket is reached by a real
-- bracket (performance).
local T = _G.CS_TEST
local NS = T.NS
local test, assertTrue, assertEqual = T.test, T.assertTrue, T.assertEqual

test("perf: the perf window's title is the short brand", function()
    -- red under: a perf window titled "Ka0s Chat Sorter"
    assertEqual(NS.Perf.title, "Chat Sorter")
end)

test("perf: no bucket is declared without a case that reaches it", function()
    -- red under: a bucket added to core/PerfSetup.lua with no case here that reaches it
    local f = assert(io.open("core/PerfSetup.lua", "rb"))
    local declared = {}
    for key in f:read("*a"):gmatch('{ key = "(%w+)" }') do declared[#declared + 1] = key end
    f:close()
    assertEqual(table.concat(declared, " "), "chatLine addonLine addonBatch learnStep boardDraw floatDraw floatMotion brokerDraw")
    f = assert(io.open("docs/module-map.md", "rb"))
    local row = f:read("*a"):match("\n| `core/PerfSetup.lua` |[^\n]*")
    f:close()
    for _, key in ipairs(declared) do assertTrue(row:find("`" .. key .. "`", 1, true) ~= nil, key .. " is not in docs/module-map.md") end
    assertTrue(#NS.Perf.OnCommand("") > 0, "/cs perf still answers with its steps")
end)

test("perf: chatLine is noted for each line while a capture is on, and never while it is off", function()
    -- red under: a listener with no bracket, or a bracket that notes with capture off
    local iNS, _, m = T.enableAddon()
    local seen = 0
    iNS.Perf.Note = function(key) if key == "chatLine" then seen = seen + 1 end end
    m.__fire("CHAT_MSG_SAY", "good morning", "Mocka")
    assertEqual(seen, 0)
    iNS.Perf.on = true
    m.__fire("CHAT_MSG_SAY", "good morning", "Mocka")
    iNS.Perf.on = false
    assertEqual(seen, 1)
end)

test("perf: addonLine and addonBatch are noted while a capture is on, and never while it is off", function()
    -- red under: a hook or a batch with no bracket, or one that notes with capture off
    local iNS, _, m = T.enableAddon{ mock = dofile("tests/chat_client.lua").install }
    m.__stack = "[Interface/AddOns/MockTalker/core.lua]:4: in function <x>"
    local seen = {}
    iNS.Perf.Note = function(key) if key:sub(1, 5) == "addon" then seen[#seen + 1] = key end end
    m.DEFAULT_CHAT_FRAME:AddMessage("sample line one")
    m.__fireTimers()
    assertEqual(#seen, 0)
    iNS.Perf.on = true
    m.DEFAULT_CHAT_FRAME:AddMessage("sample line two")
    m.__fireTimers()
    iNS.Perf.on = false
    assertEqual(table.concat(seen, " "), "addonLine addonBatch")
end)

test("perf: boardDraw is noted for each draw while a capture is on, and never while it is off", function()
    -- red under: a draw of the board with no bracket, or one that notes with capture off
    local iNS = T.enableAddon()
    local seen = 0
    iNS.Perf.Note = function(key) if key == "boardDraw" then seen = seen + 1 end end
    iNS.Window.Show()
    iNS.Board.Refresh()
    assertEqual(seen, 0)
    iNS.Perf.on = true
    iNS.Board.Refresh()
    iNS.Perf.on = false
    assertEqual(seen, 1)
end)

test("perf: learnStep is noted for each step while a capture is on, and never while it is off", function()
    -- red under: a search for suggestions with no bracket, or one that notes with capture off
    local iNS, _, m = T.enableAddon()
    local seen, tick = 0, nil
    iNS.Perf.Note = function(key) if key == "learnStep" then seen = seen + 1 end end
    for _, timer in ipairs(m.__timers) do if timer.delay == iNS.Learn.EVERY then tick = timer.fn end end
    local function frame()
        local due = {}
        for _, timer in ipairs(m.__timers) do if timer.delay == 0 then due[#due + 1] = timer end end
        for _, timer in ipairs(due) do timer.delay = nil timer.fn() end
    end
    tick()
    frame()
    assertEqual(seen, 0)
    m.__fire("CHAT_MSG_SAY", "good morning", "Mocka", "", "", "", "", 0, 0, "", 0, 5, "Player-1-0000000A")
    iNS.Perf.on = true
    tick()
    frame()      -- the search's first step
    iNS.Perf.on = false
    assertEqual(seen, 1)
end)

test("perf: every offline scenario is on the performance page, and every one there exists", function()
    -- red under: a row added to tests/perf.lua and not written down, or one renamed or removed and still described
    local function read(path)
        local f = assert(io.open(path, "rb"))
        local text = f:read("*a")
        f:close()
        return text
    end
    local source, page, scenarios = read("tests/perf.lua"), read("docs/performance.md"), {}
    for _, form in ipairs({ 'B:%w+%("([%w_]+)"', 'measure%("([%w_]+)"', 'judged%("([%w_]+)"', 'counted%("([%w_]+)"', '{ name = "([%w_]+)", iters' }) do
        for name in source:gmatch(form) do
            scenarios[name] = true
            assertTrue(page:find("`" .. name .. "`", 1, true) ~= nil, name .. " is not in docs/performance.md")
        end
    end
    for name in page:match("## Offline scenarios(.-)\n## "):gmatch("\n| `([%w_]+)`") do
        assertTrue(scenarios[name], name .. " is not in tests/perf.lua")
    end
end)

test("perf: the times a run is judged by are those on the performance page and in the register", function()
    -- red under: a row whose time is judged again, or a limit that is changed in one place only
    local function read(path)
        local f = assert(io.open(path, "rb"))
        local text = f:read("*a")
        f:close()
        return text
    end
    local source, page, judged = read("tests/perf.lua"), read("docs/performance.md"), 0
    local costs = page:match("### What one message costs(.-)\n### ")
    for name, limit in source:gmatch('judged%("([%w_]+)", %d+, ([%d.]+),') do
        judged = judged + 1
        assertEqual(costs:match("\n| `" .. name .. "` |[^|]*| ([%d.]+) |"), limit, name)
    end
    assertTrue(costs:find("\n| `learn_busy_longest` |[^|]*| none |") ~= nil, "learn_busy_longest is held to its counts")
    assertEqual(judged, 14)
    assertTrue(read("docs/ARCHITECTURE.md"):find("Fourteen rows of `tests/perf.lua`", 1, true) ~= nil, "the register has the number")
end)

test("perf: floatDraw is noted for a draw while a capture is on, and never while it is off", function()
    -- red under: a draw with no bracket, or a bracket that notes with capture off
    local iNS = T.enableAddon()
    local seen = 0
    iNS.Perf.Note = function(key) if key == "floatDraw" then seen = seen + 1 end end
    iNS.Float.Sync()      -- what the frame after the login does
    iNS.Float.Paint()
    assertEqual(seen, 0)
    iNS.Perf.on = true
    iNS.Float.Paint()
    iNS.Perf.on = false
    assertEqual(seen, 1)
end)

test("perf: brokerDraw is noted for each look at the title while a capture is on, and never while it is off", function()
    -- red under: a title with no bracket, or a bracket that notes with capture off
    local iNS = T.enableAddon({ mock = function(m)
        local at = 1000
        m.GetTime = function() at = at + 1 return at end
    end })
    local seen = 0
    iNS.Perf.Note = function(key) if key == "brokerDraw" then seen = seen + 1 end end
    iNS.Broker.Paint()
    assertEqual(seen, 0)
    iNS.Perf.on = true
    iNS.Broker.Paint()
    iNS.Perf.on = false
    assertEqual(seen, 1)
end)

test("perf: floatMotion is noted for each frame of an animation while a capture is on, and never while it is off", function()
    -- red under: a frame with no bracket, or a bracket that notes with capture off
    local iNS, _, m = T.enableAddon()
    local seen = 0
    iNS.Perf.Note = function(key) if key == "floatMotion" then seen = seen + 1 end end
    local host = m.CreateFrame("Frame")
    local t = host:CreateTexture()
    iNS.Motion.Bar(t, host)
    iNS.Motion.Play(t, { anim = "glow", animTime = 1, animCount = 1, animStrength = 1 })
    iNS.Motion.Tick(0.1)
    assertEqual(seen, 0)
    iNS.Perf.on = true
    iNS.Motion.Tick(0.1)
    iNS.Perf.on = false
    assertEqual(seen, 1)
end)
