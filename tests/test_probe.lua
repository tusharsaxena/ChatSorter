-- tests/test_probe.lua — `/cs probe` and its steps (modules/Probe.lua): what is saved, that no message, sender
-- or secret gets in, and that a record survives being cut short.
local T = _G.CS_TEST
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue
local Chat = dofile("tests/chat_client.lua")

local function client(change)
    return function(m)
        Chat.install(m)
        m.__clock = 100
        m.GetTime = function() return m.__clock end
        m.date = function() return "2026-12-30 10:00:00" end
        m.GetChannelList = function() return 1, "General - Mockcity", false, 2, "Trade - Mockcity", false end
        m.GetChannelName = function(id) return id, "Shown " .. id, 0, false end
        m.EnumerateServerChannels = function() return "General", "Trade" end
        m.C_ChatInfo = { GetChannelInfoFromIdentifier = function(name)
            return { name = name, shortcut = name:match("^%w+"), localID = 1, zoneChannelID = 7, extra = {} }
        end }
        local addons = { "MockQuest", "MockChatSkin", "CombatStatus" }
        m.C_AddOns.GetNumAddOns = function() return #addons end
        m.C_AddOns.GetAddOnInfo = function(i) return addons[i] end
        m.C_AddOns.IsAddOnLoaded = function() return true end
        if change then change(m) end
    end
end

local function boot(change)
    local ns, m = T.enableAddon{ mock = client(change) }
    m.__resetPrinted()
    return ns, m, function(line) ns.Slash:OnSlash(line) end
end

local function said(m) return table.concat(m.__printed(), "\n") end
local function has(text, needle) return text:find(needle, 1, true) ~= nil end
local function assertSaid(m, needle) assertTrue(has(said(m), needle), "not said: " .. needle .. "\nin: " .. said(m)) end

-- Every key and value anywhere in a saved table.
local function walk(t, visit)
    for k, v in pairs(t) do
        visit(k)
        if type(v) == "table" and not T.isSecret(v) then walk(v, visit) else visit(v) end
    end
end

-- Run the test lines to the question, or `stages` of their stages. Answers what is in the window at each stage.
local function runStages(m, stages)
    for _ = 1, stages or 6 do m.__fireTimers() end
end

local function testLines(frame)
    local n = 0
    for _, line in ipairs(frame.store) do
        if type(line[1]) == "string" and has(line[1], ">>> test line") then n = n + 1 end
    end
    return n
end

-- ── step 1 ─────────────────────────────────────────────────────────────────────────────────────

test("probe: step 1 saves the client, the chat addons, the channels and what exists, and says what is next", function()
    local ns, m, slash = boot()
    slash("probe")
    local r = ns.db.global.probe.main[1]
    assertEqual(#r.errors, 0, tostring(r.errors[1]))
    assertEqual(r.client, T.forever and "forever" or "retail")
    assertEqual(r.at, "2026-12-30 10:00:00")
    assertTrue(r.chatAddons.MockChatSkin ~= nil and r.chatAddons.CombatStatus ~= nil, "a chat addon is missing")
    assertEqual(r.chatAddons.MockQuest, nil)
    assertEqual(#r.channels, 2)
    assertEqual(r.channels[2].name, "Trade - Mockcity")
    assertEqual(r.channels[2].info.shortcut, "Trade")
    assertEqual(r.channels[2].shown[2], "Shown 2")
    assertEqual(r.serverChannels[1], "General")
    assertEqual(r.functions["ChatFrame:RemoveMessagesByPredicate"], "present")
    assertSaid(m, "/reload")
    assertTrue(has(m.__printed()[#m.__printed()], "type /cs probe lines"), "the last line says what to type next")
end)

test("probe_missing_api_is_absent: a client with none of it still saves a whole record", function()
    local ns, m, slash = boot(function(m)
        for _, name in ipairs({ "GetChannelList", "EnumerateServerChannels", "C_ChatInfo", "ChatFrameUtil",
                                "EnumerateFrames", "debugstack", "hooksecurefunc", "FCF_IsChatWindowIndexActive" }) do
            m[name] = nil
        end
        m.C_AddOns.GetNumAddOns = nil
        m.DEFAULT_CHAT_FRAME.RemoveMessagesByPredicate = false
    end)
    slash("probe")
    local r = ns.db.global.probe.main[1]
    assertEqual(#r.errors, 0, tostring(r.errors[1]))
    assertEqual(r.channels, "absent")
    assertEqual(r.serverChannels, "absent")
    assertEqual(r.functions["debugstack"], "absent")
    assertEqual(r.functions["ChatFrameUtil.AddMessageEventFilter"], "absent")
    assertEqual(r.functions["ChatFrame:RemoveMessagesByPredicate"], "absent")
    slash("probe lines")
    runStages(m)
    local l = ns.db.global.probe.lines[1]
    assertEqual(#l.errors, 0, tostring(l.errors[1]))
    assertEqual(l.removed, "absent")
    assertEqual(l.lines[1].stack, "not heard")
    assertEqual(l.state, "asked")
    slash("probe watch")
    m.__fireTimers()
    local w = ns.db.global.probe.watch[1]
    assertEqual(#w.errors, 0, tostring(w.errors[1]))
    assertEqual(w.filter, "absent")
    assertEqual(w.windowsHeard, 0)
    assertEqual(w.state, "finished")
end)

test("probe: a part that raises is saved as its error, and the rest still run", function()
    local ns, _, slash = boot(function(m)
        m.GetChannelList = function() error("planted") end
        m.EnumerateServerChannels = function() error("planted too") end
    end)
    slash("probe")
    local r = ns.db.global.probe.main[1]
    assertTrue(has(r.errors[1], "planted"), r.errors[1])
    assertTrue(has(r.serverChannels.error, "planted too"))
    assertTrue(r.functions ~= nil, "a later part did not run")
end)

test("probe_secret_never_stored: a secret becomes the word, wherever it sits", function()
    local ns, m, slash = boot(function(m)
        m.GetChannelList = function() return 1, T.secret("General - Mockcity"), false, 2, "Trade", false end
        m.GetChannelName = function() return T.secret(1), T.secret("Mock") end
        m.C_ChatInfo = { GetChannelInfoFromIdentifier = function() return { name = T.secret("Trade"), localID = 2 } end }
        m.DEFAULT_CHAT_FRAME.store = { { T.secret("SampleText") } }
    end)
    local restore = T.installSecretValue(m)
    local ok, err = pcall(function()
        slash("probe")
        slash("probe lines")
        runStages(m)
        slash("probe watch")
        m.DEFAULT_CHAT_FRAME:AddMessage(T.secret("SampleText"), 1, 1, 1, 1, 1, 1, T.secret("CHAT_MSG_SAY"))
        m.__stack = T.secret("AddOns/Mock/a.lua")
        m.DEFAULT_CHAT_FRAME:AddMessage("plain")
        m.__fireTimers()
    end)
    restore()
    assertTrue(ok, tostring(err))
    walk(ns.db.global.probe, function(v)
        assertTrue(not T.isSecret(v), "a secret was saved")
        assertTrue(type(v) ~= "function" and type(v) ~= "userdata", "something that cannot be saved")
    end)
    local g = ns.db.global.probe
    assertEqual(g.main[1].channels[1].name, "secret")
    assertEqual(g.main[1].channels[2].info.name, "secret")
    assertEqual(g.lines[1].counts["5 before the question"].game, 0, "a hidden line did not stop the rest")
    assertEqual(#g.lines[1].errors + #g.watch[1].errors, 0)
    assertEqual(g.watch[1].totals.hidden, 1)
end)

-- ── step 2 ─────────────────────────────────────────────────────────────────────────────────────

test("probe_lines_removed_newest_only: the five lines go, the older of two equal ones last, and nothing else", function()
    local ns, m, slash = boot()
    local main = m.DEFAULT_CHAT_FRAME
    main:AddMessage("SampleLine before")
    slash("probe lines")
    assertEqual(testLines(main), 3)
    m.__fireTimers()
    assertEqual(testLines(main), 4, "the line from a timer")
    main:AddMessage("SampleLine between")
    m.__fireTimers()
    assertEqual(testLines(main), 0, "the first four are gone")
    m.__fireTimers()
    assertEqual(testLines(main), 1, "the late line")
    runStages(m, 3)
    assertEqual(testLines(main), 0)
    local r = ns.db.global.probe.lines[1]
    assertEqual(#r.errors, 0, tostring(r.errors[1]))
    -- red under: a removal that takes the first match, not the newest
    assertEqual(r.ofTwoEqual, "older left")
    assertEqual(r.removed, 5)
    assertEqual(#r.lines, 5)
    for i, line in ipairs(r.lines) do
        assertEqual(line.addon, "ChatSorter", "line " .. i)
        assertEqual(line.stored, "as written", "line " .. i)
        assertTrue(has(line.stack, "Probe.lua"), "line " .. i .. " has no stack")
    end
    local kept = {}
    for _, line in ipairs(main.store) do if has(line[1], "SampleLine") then kept[#kept + 1] = line[1] end end
    assertEqual(table.concat(kept, ","), "SampleLine before,SampleLine between")
    assertSaid(m, "can you still see a numbered test line")
    assertSaid(m, "/reload")
end)

test("probe lines: lines another addon has put a time in front of are still found and taken out", function()
    local ns, m, slash = boot()
    local main = m.DEFAULT_CHAT_FRAME
    m.hooksecurefunc(main, "AddMessage", function(self)
        local last = self.store[#self.store]
        last[1] = "10:00 " .. last[1]
    end)
    slash("probe lines")
    runStages(m)
    local r = ns.db.global.probe.lines[1]
    assertEqual(r.lines[1].stored, "changed")
    assertEqual(r.lines[3].stored, "changed")
    assertEqual(r.ofTwoEqual, "older left")
    -- red under: a removal that asks for the text as it was written
    assertEqual(testLines(main), 0)
end)

test("probe lines: a copy in another addon's window is counted at each stage", function()
    local ns, m, slash = boot()
    m.hooksecurefunc(m.DEFAULT_CHAT_FRAME, "AddMessage", function(_, ...) m.__copy:AddMessage(...) end)
    slash("probe lines")
    runStages(m)
    local c = ns.db.global.probe.lines[1].counts
    assertEqual(c["1 written"].game, 4)
    assertEqual(c["1 written"].otherWindows, 4)
    assertEqual(c["2 taken out"].game, 0)
    assertEqual(c["2 taken out"].otherWindows, 4, "the copy still has them")
    assertEqual(c["6 after the question"].otherWindows, 5)
end)

test("probe seen: the answer lands on the newest run, before and after a reload", function()
    local ns, m, slash = boot()
    slash("probe seen yes")
    assertSaid(m, "no question to answer yet")
    slash("probe lines")
    slash("probe seen no")
    assertSaid(m, "Wait for the question")
    runStages(m, 5)
    slash("probe seen maybe")
    assertSaid(m, "Type /cs probe seen yes or /cs probe seen no")
    m.__resetPrinted()
    slash("probe seen NO")
    local r = ns.db.global.probe.lines[1]
    assertEqual(r.seen, "no")
    assertEqual(r.state, "finished")
    assertTrue(has(said(m), "/reload") and has(said(m), "type /cs probe watch"), said(m))
    slash("probe seen yes")
    assertEqual(r.seen, "yes", "a wrong answer can be put right")
    -- a reload between the question and the answer: only the store is left
    local saved = ns.db.global.probe
    saved.lines[1].state, saved.lines[1].seen = "asked", nil
    local ns2, _, slash2 = boot()
    ns2.db.global.probe = saved
    slash2("probe seen yes")
    assertEqual(saved.lines[1].seen, "yes")
end)

test("probe lines: a stage that raises is noted and the question still comes", function()
    local ns, m, slash = boot(function(m)
        m.DEFAULT_CHAT_FRAME.RemoveMessagesByPredicate = function() error("planted") end
    end)
    slash("probe lines")
    runStages(m)
    local r = ns.db.global.probe.lines[1]
    assertTrue(has(r.errors[1], "planted"), tostring(r.errors[1]))
    assertEqual(r.state, "asked")
end)

test("probe lines: the body of a macro is not kept in a stack", function()
    local ns, m, slash = boot()
    m.__stack = '[string "SampleSecretWords"]:1: in main chunk\n' .. Chat.STACK
    slash("probe lines")
    local stack = ns.db.global.probe.lines[1].lines[1].stack
    assertTrue(not has(stack, "SampleSecretWords"), stack)
    assertTrue(has(stack, "Probe.lua"), stack)
end)

-- ── step 3 ─────────────────────────────────────────────────────────────────────────────────────

local HANDLER = "[Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua]:696: in function <x>"

local function row(record, event, addon)
    for _, r in ipairs(record.rows) do if r.event == event and r.addon == addon then return r end end
end

test("probe_no_text_or_names: a watch keeps counts, never a text or a sender, and a whisper is only private", function()
    local ns, m, slash = boot()
    slash("probe watch")
    local main = m.DEFAULT_CHAT_FRAME
    m.__stack = HANDLER
    main:AddMessage("[Samplename] SampleWords", 1, 1, 1, 1, 1, 1, "CHAT_MSG_CHANNEL", { "SampleWords", "Samplename" })
    main:AddMessage("[Samplename] SampleWords", 1, 1, 1, 1, 1, 1, "CHAT_MSG_CHANNEL", { "SampleWords", "Samplename" })
    main:AddMessage("[Samplename] SampleWords", 1, 1, 1, 1, 1, 1, "CHAT_MSG_" .. "WHISPER", { "SampleWords" })
    main:AddMessage("SampleWords", 1, 1, 1, 1, 1, 1, "CHAT_MSG_" .. "BN_WHISPER")
    main:AddMessage("SampleWords", 1, 1, 1, 1, 1, 1, "SampleWords from another addon")
    -- red under: any word in capitals passing for an event's name
    main:AddMessage("SampleWords", 1, 1, 1, 1, 1, 1, "MOCKSENDER")
    main:AddMessage("SampleWords", 1, 1, 1, 1, 1, 1, "MOCKSENDER_CHAT_MSG_SAY")
    main:AddMessage("SampleWords has come online")
    m.__stack = "[Interface/AddOns/MockTalker/a.lua]:1: in function <x>"
    main:AddMessage("SampleWords")
    m.__stack = "[C]: ?"
    main:AddMessage("SampleWords")
    m._G.ChatFrame3:AddMessage("SampleWords", 1, 1, 1, 1, 1, 1, "CHAT_MSG_GUILD")
    m.__fireTimers()
    local r = ns.db.global.probe.watch[1]
    walk(ns.db.global.probe, function(v)
        assertTrue(not has(tostring(v), "Sample"), "kept: " .. tostring(v))
        assertTrue(not has(tostring(v), "WHISPER"), "kept: " .. tostring(v))
        assertTrue(not has(tostring(v), "MOCKSENDER"), "kept: " .. tostring(v))
    end)
    assertEqual(#r.errors, 0, tostring(r.errors[1]))
    assertEqual(row(r, "CHAT_MSG_CHANNEL", "none").lines, 2)
    assertEqual(row(r, "CHAT_MSG_CHANNEL", "none").handler, true)
    assertEqual(row(r, "private", "none").lines, 2)
    assertEqual(row(r, "other", "none").lines, 3)
    assertEqual(row(r, "none", "MockTalker").lines, 1)
    assertEqual(row(r, "CHAT_MSG_GUILD", "none").lines, 1, "a second window is heard too")
    assertEqual(r.totals.addons, row(r, "none", "MockTalker").lines + row(r, "none", "ChatSorter").lines)
    assertEqual(r.totals.unclear, 1)
end)

test("probe_watch_stops: ten minutes end it, and nothing is heard, filtered or registered after", function()
    local ns, m, slash = boot()
    local before = #m.__registrations()
    slash("probe watch")
    assertTrue(#m.__registrations() > before, "precondition: the blocked reports are heard")
    local armed = false     -- the listener has a timer of its own
    for _, timer in ipairs(m.__timers) do armed = armed or timer.delay == 600 end
    assertTrue(armed, "ten minutes")
    assertEqual(m.__filters.CHAT_MSG_CHANNEL(m.DEFAULT_CHAT_FRAME, "CHAT_MSG_CHANNEL", "x"), false)
    for event in pairs(m.__filters) do assertTrue(not has(event, "WHISPER") and not has(event, "BN_"), event) end
    m.__fire("ADDON_ACTION_BLOCKED", "ChatSorter", "MockAction()")
    m.__fire("ADDON_ACTION_FORBIDDEN", "MockTalker", "MockAction()")
    m.__clock = 340
    slash("probe watch")
    assertSaid(m, "About 6 minutes are left")
    assertEqual(#ns.db.global.probe.watch, 1, "a second watch does not start over the first")
    m.__fireTimers()
    local r = ns.db.global.probe.watch[1]
    assertEqual(r.state, "finished")
    assertEqual(r.filterCalls, 1)
    assertEqual(r.blocked.ours[1], "MockAction()")
    assertEqual(r.blocked.others, 1)
    assertSaid(m, "Type /reload now")
    assertEqual(next(m.__filters), nil, "a filter was left on")
    assertEqual(#m.__registrations(), before)
    local total, stacks = r.totals.lines, 0
    m.debugstack = function() stacks = stacks + 1 return "" end
    -- a chat event's line, which the addon's own hook passes over (modules/AddonLines.lua)
    m.DEFAULT_CHAT_FRAME:AddMessage("SampleLine", 1, 1, 1, 5, 6, 7, "CHAT_MSG_SAY")
    -- red under: a hook that goes on working once the watch is over
    assertEqual(stacks, 0)
    assertEqual(ns.Probe.WatchTotals(r).lines, total)
end)

test("probe watch: what is counted is in the store from the first line, so a reload keeps it", function()
    local ns, m, slash = boot()
    slash("probe watch")
    m.DEFAULT_CHAT_FRAME:AddMessage("x", 1, 1, 1, 1, 1, 1, "CHAT_MSG_SAY")
    local r = ns.db.global.probe.watch[1]
    assertEqual(r.state, "running")
    assertEqual(row(r, "CHAT_MSG_SAY", "ChatSorter").lines, 1)
end)

test("probe: turning the addon off ends every step, keeps the record and leaves nothing on", function()
    local ns, m, slash = boot()
    slash("probe lines")
    slash("probe watch")
    T.quietMoment(m)
    slash("disable")
    local g = ns.db.global.probe
    assertEqual(g.lines[1].state, "stopped")
    assertEqual(g.watch[1].state, "stopped")
    assertEqual(next(m.__filters), nil)
    assertEqual(#m.__registrations(), 0)
    assertEqual(#m.__timers(), 0)
    m.__resetPrinted()
    slash("probe")
    assertEqual(#m.__printed(), 1, "one refusal: " .. said(m))
    assertEqual(g.main, nil)
end)

-- ── the verb ───────────────────────────────────────────────────────────────────────────────────

test("probe: an unknown word answers the usage line, and only the newest five runs are kept", function()
    local ns, m, slash = boot()
    slash("probe nonsense")
    assertSaid(m, "Usage: /cs probe")
    assertEqual(ns.db.global.probe, nil)
    for i = 1, 7 do
        m.date = function() return "run " .. i end
        slash("probe")
    end
    assertEqual(#ns.db.global.probe.main, 5)
    assertEqual(ns.db.global.probe.main[5].at, "run 7")
end)

test("probe: without LibKa0s it still saves", function()
    local ns = dofile("tests/degraded_env.lua")()
    ns.addon:OnInitialize()
    ns.Probe.Verb("")
    assertEqual(ns.db.global.probe.main[1].state, "finished")
end)

test("probe: a profile reset leaves the records alone", function()
    local ns, _, slash = boot()
    slash("probe")
    ns.Helpers.RestoreAllDefaults()
    assertEqual(#ns.db.global.probe.main, 1)
end)
