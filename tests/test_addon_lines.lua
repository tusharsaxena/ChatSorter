-- tests/test_addon_lines.lua — modules/AddonLines.lua: what other addons print, from the hook on the chat windows to the
-- board and out of chat. Every addon, line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local BLIZZARD = "[Interface/AddOns/Blizzard_ChatFrameBase/"
local HANDLER = BLIZZARD .. "Mainline/ChatFrameOverrides.lua]:416: in function <x>"

local function from(folder) return "[Interface/AddOns/" .. folder .. "/core.lua]:4: in function <x>" end

-- An enabled addon in a client with chat windows, as it ships, or with hiding switched off (`opts.off`).
local function fresh(opts)
    opts = opts or {}
    local ns, _, m = T.enableAddon{ mock = function(m)
        Chat.install(m)
        m.__clock, m.__errors = 100, {}
        m.GetTime = function() return m.__clock end
        m.GetServerTime = function() return 1000000 + m.__clock end
        m.geterrorhandler = function() return function(err) m.__errors[#m.__errors + 1] = err end end
        if opts.mock then opts.mock(m) end
    end }
    if opts.off then ns.Constants.HIDE_ADDON_LINES = false end
    local main = m.DEFAULT_CHAT_FRAME
    local h = { main = main, second = m._G.ChatFrame3 }
    function h.say(folder, text, frame)
        m.__stack = folder:find("[", 1, true) and folder or from(folder);
        (frame or main):AddMessage(text)
    end
    -- the player sends off a slash command; it has run by then
    function h.command() m.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxPreSendText", { GetText = function() return "" end }) end
    function h.frame() m.__fireTimers() end
    function h.texts(frame)
        local out = {}
        for i, line in ipairs((frame or main).store) do out[i] = T.isSecret(line[1]) and "?" or line[1] end
        return table.concat(out, ",")
    end
    function h.rows()
        local out = {}
        for i, row in ipairs(ns.Store.Query()) do out[i] = row.addon .. ":" .. row.raw .. "x" .. row.count end
        table.sort(out)
        return table.concat(out, ",")
    end
    return ns, h, m
end

test("addons_hidden_as_shipped", function()
    assertEqual(T.NS.Constants.HIDE_ADDON_LINES, true)
    local ns, h, m = fresh()
    h.say("MockTalker", "sample report ready")
    h.say("MockTalker", "sample two", h.second)
    h.say("[C]: ?", "a line of the game's own")
    h.frame()
    m.__fireTimers()
    assertEqual(h.texts() .. "/" .. h.texts(h.second), "a line of the game's own/")
    assertEqual(h.rows(), "MockTalker:sample report readyx1,MockTalker:sample twox1")
    assertFalse(ns.Store.Query()[1].shown, "and the row knows chat has not shown it")
    assertEqual(ns.Notify.Count("addon"), 2, "the blue dot has something to count")
    assertEqual(ns.AddonLines.Status().taken, 2)
end)

test("addons: with hiding switched off a line is traced and filed, and stays in chat", function()
    local ns, h = fresh({ off = true })
    h.say("MockTalker", "sample report ready")
    h.frame()
    assertEqual(h.texts(), "sample report ready")
    assertEqual(h.main.passes, nil, "the window was not touched")
    assertEqual(h.rows(), "MockTalker:sample report readyx1")
    local row = ns.Store.Query()[1]
    assertEqual(row.kind, "addon")
    assertEqual(table.concat(row.tags, " "), "addons")
    assertEqual(row.shown, true, "and the row knows chat has shown it")
end)

test("addons: the line goes on the next frame, never inside the hook", function()
    local _, h, m = fresh()
    h.say("MockTalker", "sample report ready")
    assertEqual(h.texts(), "sample report ready", "nothing is touched inside the hook")
    h.frame()
    assertEqual(h.texts(), "")
    assertEqual(h.rows(), "MockTalker:sample report readyx1")
    assertEqual(#m.__errors, 0, tostring(m.__errors[1]))
end)

test("addons_player_lines_never_claimed", function()
    for _, off in ipairs({ false, true }) do
        local _, h, m = fresh({ off = off })
        m.__stack = from("MockSkin")
        local asked = 0
        m.debugstack = function() asked = asked + 1 return m.__stack end
        h.main:AddMessage("hello there", 1, 1, 1, 5, 6, 7, "CHAT_MSG_WHISPER", {})
        h.main:AddMessage("hello there", 1, 1, 1, 5, 6, 7)
        assertEqual(asked, 0, "a line with a chat event or a history id is passed over at once")
        -- written again by another addon without either, as a saved conversation is
        h.main:AddMessage("|Hplayer:Mocka:5:WHISPER|h[Mocka]|h whispers: hello there")
        h.main:AddMessage("|HBNplayer:Mockb:1|h[Mockb]|h whispers: hello there")
        h.main:AddMessage("|Hchannel:PARTY|h[Party]|h Mocka: hello there")
        assertEqual(asked, 3)
        h.frame()
        assertEqual(#h.main.store, 5, "all stay")
        assertEqual(h.rows(), "", "and none is filed")
    end
end)

test("addons_game_handler_on_stack_kept", function()
    local _, h = fresh()
    h.say(from("MockSkin") .. "\n" .. HANDLER, "a system line")
    h.say(BLIZZARD .. "Shared/ChatFrameUtil.lua]:105: in function <x>", "a line of the game's own")
    -- an addon that put its own function in the window's place, with nobody else behind it
    h.say("[Interface/AddOns/MockSkin/chat.lua]:4: in function `AddMessage'\n" .. BLIZZARD .. "Shared/SlashCommands.lua]:852: x", "chat log on")
    h.say("[C]: ?", "nobody's line")
    h.frame()
    assertEqual(#h.main.store, 4)
    assertEqual(h.rows(), "")
end)

test("addons_blames_first_addon_folder", function()
    local _, h = fresh()
    h.say("[C]: in function `print'\n" .. from("MockTalker") .. "\n" .. from("MockCaller"), "sample one")
    h.say("[Interface/AddOns/MockSkin/chat.lua]:4: in function `AddMessage'\n" .. from("MockTalker"), "sample two")
    h.frame()
    assertEqual(h.rows(), "MockTalker:sample onex1,MockTalker:sample twox1")
end)

test("addons_skips_shared_libraries", function()
    local _, h = fresh()
    h.say("[Interface/AddOns/Ace3/AceConsole-3.0/AceConsole-3.0.lua]:9: x\n[Interface/AddOns/MockHost/Libs/AceTimer-3.0/a.lua]:9: x\n"
        .. from("MockTalker"), "sample one")
    -- a library running from this addon's own folder says nothing about who called it
    h.say("[Interface/AddOns/ChatSorter/libs/LibKa0s/Core.lua]:12: x\n" .. from("MockOther"), "sample two")
    h.frame()
    assertEqual(h.rows(), "MockOther:sample twox1,MockTalker:sample onex1")
end)

test("addons_command_reply_kept_two_seconds", function()
    local _, h, m = fresh()
    h.say("MockTalker", "sample reply")     -- printed while the command runs, before the client announces it
    h.command()
    h.frame()
    m.__clock = 101.9
    h.say("MockOther", "sample late reply")
    h.frame()
    m.__clock = 102.1
    h.say("MockTalker", "sample chatter")
    h.frame()
    assertEqual(h.texts(), "sample reply,sample late reply")
    assertEqual(h.rows(), "MockTalker:sample chatterx1", "what was asked for is not filed either")
end)

test("addons: a macro's slash command counts as one", function()
    local _, h = fresh()
    h.say(from("MockTalker") .. "\n" .. BLIZZARD .. "Shared/ChatFrameEditBox.lua]:271: in function `ParseText'", "sample reply")
    h.frame()
    assertEqual(h.texts(), "sample reply")
end)

test("addons_own_lines_kept", function()
    local ns, h = fresh()
    h.say("ChatSorter", "a line of ours")
    h.frame()
    assertEqual(h.texts(), "a line of ours")
    assertEqual(ns.Store.Count(), 0)
end)

test("addons_newest_identical_only", function()
    local _, h = fresh()
    h.say("[C]: ?", "sample line")
    h.say("[C]: ?", "between")
    h.say("MockTalker", "sample line")
    h.say("[C]: ?", "after")
    h.frame()
    assertEqual(h.texts(), "sample line,between,after", "the older, equal line is still there, in its place")
end)

test("addons_secret_kept", function()
    local ns, h, m = fresh({ mock = function(m) m.issecretvalue = T.isSecret end })
    h.say("MockTalker", T.secret("sample line"))
    m.__stack = from("MockTalker")
    h.main:AddMessage("sample line", 1, 1, 1, 5, nil, nil, T.secret("CHAT_MSG_SAY"))
    h.main:AddMessage("sample line", 1, 1, 1, 5, T.secret(1))
    m.__stack = T.secret(from("MockTalker"))
    h.main:AddMessage("sample line")
    m.__stack = from("MockTalker")
    h.main:AddMessage("sample line")       -- and one that may go, with all of those beside it
    h.frame()
    assertEqual(h.texts(), "?,sample line,sample line,sample line")
    assertEqual(ns.Store.Query()[1].count, 1)
    assertEqual(#m.__errors, 0, tostring(m.__errors[1]))
end)

test("addons_burst_one_pass", function()
    local ns, h, m = fresh()
    local told = {}
    local ear = ns.NewBusTarget()
    ear:RegisterMessage(ns.MSG.ADDON_LINES, function(_, batch) told[#told + 1] = batch end)
    h.say("[C]: ?", "stays")
    for i = 1, 100 do h.say("MockTalker", ("sample%d loaded%d ready%d"):format(i, i, i)) end
    local timers = #m.__timers()
    h.frame()
    assertEqual(h.texts(), "stays")
    assertEqual(h.main.passes, 1, "one pass over the window")
    assertEqual(#told, 1, "one message")
    assertEqual(told[1].taken, 100)
    assertEqual(#told[1].rows, 100)
    assertTrue(timers > 0)
end)

test("addons: a burst that takes too long is filed over several frames and still goes in one pass", function()
    local ns, h, m = fresh()
    local ms = 0
    m.debugprofilestop = function() ms = ms + 0.5 return ms end
    for i = 1, 40 do h.say("MockTalker", ("sample%d loaded%d ready%d"):format(i, i, i)) end
    h.frame()
    assertEqual(#h.main.store, 40, "not done yet")
    assertTrue(ns.Store.Count() > 0 and ns.Store.Count() < 40, "some of it filed: " .. ns.Store.Count())
    h.say("MockTalker", "one more meanwhile")
    for _ = 1, 20 do h.frame() end
    assertEqual(h.texts(), "")
    assertEqual(h.main.passes, 2, "one for the burst and one for what came later")
    assertEqual(ns.Store.Count(), 41)
end)

test("addons: of a burst longer than an addon's room on the board, what has no row any more stays in chat", function()
    -- red under: every line of the burst taken out, though the first rows are gone when it is filed
    local ns, h = fresh()
    local told
    ns.NewBusTarget():RegisterMessage(ns.MSG.ADDON_LINES, function(_, what) told = what end)
    ns.Store.MAX_ADDON_ROWS = 5
    for i = 1, 8 do h.say("MockTalker", "sample" .. i) end
    h.say("MockTalker", "sample2")          -- said again: this one has a row
    h.say("MockOther", "sample other")
    for _ = 1, 5 do h.frame() end
    assertEqual(h.texts(), "sample1,sample2,sample3,sample4")
    assertEqual(h.rows(), "MockOther:sample otherx1,MockTalker:sample2x1,MockTalker:sample5x1,MockTalker:sample6x1,MockTalker:sample7x1,MockTalker:sample8x1")
    assertEqual(told.taken, 6)
    assertEqual(#told.rows, 6, "nobody is told of a row that is gone")
    assertEqual(ns.AddonLines.Status().taken, 6)
end)

test("addons: past the most that may wait, a line stays in chat and is counted", function()
    local ns, h = fresh()
    ns.AddonLines.MAX_WAITING = 2
    for i = 1, 3 do h.say("MockTalker", "sample" .. i) end
    h.frame()
    assertEqual(h.texts(), "sample3")
    assertEqual(ns.AddonLines.Status().dropped, 1)
end)

test("addons_per_addon_show", function()
    local ns, h = fresh()
    assertTrue(ns.AddonLines.SetChat("MockTalker", "show"))
    h.say("MockTalker", "sample one")
    h.say("MockOther", "sample two")
    h.frame()
    assertEqual(h.texts(), "sample one")
    assertEqual(h.rows(), "MockOther:sample twox1,MockTalker:sample onex1", "both are filed")
    local list = ns.AddonLines.List()
    assertEqual(#list, 2)
    assertEqual(list[1].name .. list[1].chat .. list[1].rows, "MockOtherhide1")
    assertEqual(list[2].name .. list[2].chat .. list[2].rows, "MockTalkershow1")
    assertTrue(ns.AddonLines.SetChat("MockTalker", "hide"))
    assertEqual(next(ns.db.profile.addons), nil, "the start is not saved")
    assertFalse(ns.AddonLines.SetChat("MockTalker", "block"))
end)

test("addons: the Addons tag's own setting counts too, and without the tag nothing is filed", function()
    local ns, h = fresh()
    ns.Judge.SetTagChat("addons", "show")
    h.say("MockTalker", "sample one")
    h.frame()
    assertEqual(h.texts(), "sample one")
    ns.Judge.SetTagChat("addons", "once")
    h.say("MockTalker", "sample two")
    h.frame()
    h.say("MockTalker", "sample two")
    h.frame()
    assertEqual(h.texts(), "sample one,sample two", "shown the first time only")
    -- without the tag its rule is off, and the line is left alone
    ns.Rules.Remove("tags", "addons")
    h.say("MockTalker", "sample three")
    h.frame()
    assertEqual(h.texts(), "sample one,sample two,sample three")
    assertEqual(ns.Store.Count(), 2)
end)

test("addons: a pause shows the lines and still files them", function()
    local ns, h = fresh()
    ns.Listen.SetPaused(true)
    h.say("MockTalker", "sample one")
    h.frame()
    assertEqual(h.texts(), "sample one")
    assertEqual(ns.Store.Count(), 1)
end)

test("addons: a line printed into two windows goes from both and counts once; one printed twice counts twice", function()
    local ns, h = fresh()
    h.say("MockTalker", "sample one")
    h.say("MockTalker", "sample one", h.second)
    h.frame()
    assertEqual(h.texts() .. h.texts(h.second), "")
    assertEqual(ns.Store.Query()[1].count, 1)
    h.say("MockTalker", "sample one")
    h.say("MockTalker", "sample one")
    h.frame()
    assertEqual(ns.Store.Query()[1].count, 3)
    assertEqual(h.texts(), "")
end)

test("addons: a line another addon stamped before or after our hook is found as it is stored", function()
    local _, h, m = fresh()
    h.say("MockTalker", "|cff00ff00Mock|r: sample one")
    h.main.store[1][1] = "[12:05] " .. h.main.store[1][1]          -- after: it rewrote the stored line
    h.frame()
    assertEqual(h.texts(), "")
    -- before: a function in the window's place, under our hook
    local _, h2, m2 = fresh({ mock = function(m2)
        local f = m2.DEFAULT_CHAT_FRAME
        local add = f.AddMessage
        f.AddMessage = function(self, text, ...)
            if text:find("swallow", 1, true) then return end
            return add(self, text:find("reword", 1, true) and "something else" or "12:05 " .. text, ...)
        end
    end })
    h2.say("MockTalker", "sample two")
    h2.frame()
    assertEqual(h2.texts(), "")
    -- a line that never reached the window, or cannot be told there, takes no other line with it
    h2.say("[C]: ?", "a line of the game's own")
    h2.say("MockTalker", "swallow this")
    h2.say("MockTalker", "reword this")
    h2.frame()
    assertEqual(h2.texts(), "12:05 a line of the game's own,something else")
    assertTrue(m ~= nil and m2 ~= nil)
end)

test("addons: a closed window or a whisper's is never hooked, nor heard once it becomes one", function()
    local ns, h, m = fresh()
    assertEqual(ns.AddonLines.Status().windows, 2)
    for _, name in ipairs({ "ChatFrame2", "ChatFrame4", "ChatFrame5" }) do
        h.say("MockTalker", "sample line", m._G[name])
    end
    h.second.isTemporary = true
    h.say("MockSkin", "an old whisper", h.second)
    h.frame()
    assertEqual(ns.Store.Count(), 0)
    assertEqual(h.texts(h.second), "an old whisper")
end)

test("addons_window_opened_later", function()
    local ns, h, m = fresh()
    local later = m.FCF_OpenNewWindow("Sample")
    assertEqual(later:GetName(), "ChatFrame4")
    assertEqual(ns.AddonLines.Status().windows, 3)
    h.say("MockTalker", "sample one", later)            -- in the same frame it was opened in
    later:AddMessage("hello there", 1, 1, 1, 5, 6, 7, "CHAT_MSG_SAY", {})
    h.frame()
    assertEqual(h.texts(later), "hello there", "cleaned, and a player's line is left alone")
    assertEqual(h.rows(), "MockTalker:sample onex1")
    -- a conversation popped out of a window is a window too, and is not heard
    local whispers = m.FCF_OpenTemporaryWindow("WHISPER", "Mocka", h.main)
    h.say("MockSkin", "an old whisper", whispers)
    h.frame()
    assertEqual(h.texts(whispers), "an old whisper")
    assertEqual(ns.AddonLines.Status().windows, 3)
    assertEqual(ns.Store.Count(), 1)
end)

test("addons: a window the client brings back from its own settings is heard as well", function()
    for _, event in ipairs({ "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS" }) do
        local ns, h, m = fresh()
        m.__open[4] = true                              -- one that is not docked: only the event tells
        m.__fire(event)
        h.say("MockTalker", "sample one", m._G.ChatFrame4)
        h.frame()
        assertEqual(h.texts(m._G.ChatFrame4), "", event)
        assertEqual(ns.AddonLines.Status().windows, 3)
    end
end)

test("addons_window_reopened_hooked_once", function()
    local ns, h, m = fresh()
    local asked = 0
    m.debugstack = function() asked = asked + 1 return m.__stack end
    m.FCF_Close(h.second)
    h.say("MockTalker", "sample zero", h.second)
    h.frame()
    assertEqual(ns.Store.Count(), 0, "a closed window is not heard")
    assertEqual(m.FCF_OpenNewWindow(), h.second)
    m.__fire("UPDATE_CHAT_WINDOWS")
    asked = 0
    h.say("MockTalker", "sample one", h.second)
    h.frame()
    assertEqual(asked, 1, "one hook on it")
    assertEqual(h.texts(h.second), "")
    assertEqual(h.rows(), "MockTalker:sample onex1")
    assertEqual(ns.AddonLines.Status().windows, 2)
end)

test("addons: a window opened while the addon is off is hooked when it is on again", function()
    local ns, h, m = fresh()
    ns.SetByPath("enabled", false)
    local later = m.FCF_OpenNewWindow()
    m.__fire("UPDATE_CHAT_WINDOWS")
    assertEqual(ns.AddonLines.Status().windows, 2)
    ns.SetByPath("enabled", true)
    assertEqual(ns.AddonLines.Status().windows, 3)
    local asked = 0
    m.debugstack = function() asked = asked + 1 return m.__stack end
    m.FCF_Close(later)
    m.FCF_OpenNewWindow()
    h.say("MockTalker", "sample one", later)
    h.frame()
    assertEqual(asked, 1, "and the client's opening is still followed once")
    assertEqual(h.texts(later), "")
end)

test("addons: lines that differ in one word or number each have a row, so nothing leaves chat unread", function()
    -- red under: merging what shares most of its words, as a player's ad does, which kept the last of them only
    local ns, h = fresh()
    for _, who in ipairs({ "Mocka", "Mockb", "Mockc", "Mockb" }) do h.say("MockTalker", who .. " is missing flask, food and rune buff") end
    h.say("MockTalker", "|cff00ff00Mocka|r is missing flask, food and rune buff")
    h.frame()
    assertEqual(h.texts(), "")
    assertEqual(h.rows(), "MockTalker:Mocka is missing flask, food and rune buffx1,MockTalker:Mockb is missing flask, food and rune buffx2,"
        .. "MockTalker:Mockc is missing flask, food and rune buffx1,MockTalker:|cff00ff00Mocka|r is missing flask, food and rune buffx1")
    assertEqual(ns.Store.Count(), 4)
end)

test("addons: a line too long to be filed whole stays in chat, and is filed cut short, never inside a link, a letter or a color", function()
    local ns, h = fresh()
    local long = ("x"):rep(290) .. " |cffa335ee|Hitem:1:2:3|h[Sample Sword of the Mock]|h|r and more"
    h.say("MockTalker", long)
    h.say("MockOther", ("\208\191"):rep(400))
    h.say("MockThird", ("y"):rep(295) .. "|cff00ff00green|r")
    h.say("MockFourth", " \n ")
    h.frame()
    -- red under: a line taken out of chat whose end is on no board
    assertEqual(#h.main.store, 4, "all of it is still in chat")
    assertEqual(h.main.store[1][1], long)
    local raws = {}
    for _, row in ipairs(ns.Store.Query()) do
        raws[row.addon] = row.raw
        assertEqual(row.shown, true, "and the row knows")
    end
    assertEqual(raws.MockTalker, ("x"):rep(290) .. " ...|r")
    assertEqual(raws.MockOther, ("\208\191"):rep(149) .. "...|r")
    assertEqual(raws.MockThird, ("y"):rep(295) .. "...|r")
    h.say("MockFifth", ("z"):rep(ns.AddonLines.MAX_TEXT))
    h.frame()
    assertEqual(#h.main.store, 4, "one that just fits goes")
end)

test("addons: an error leaves the line in chat and is reported once", function()
    local ns, h, m = fresh()
    T.quietMoment(m)      -- done, or it would hit the planted error too
    local real = ns.Clean.Text
    ns.Clean.Text = function() error("planted") end
    h.say("MockTalker", "sample one")
    h.say("MockTalker", "sample two")
    h.frame()
    ns.Clean.Text = real
    assertEqual(h.texts(), "sample one,sample two")
    assertEqual(#m.__errors, 1)
    assertEqual(ns.AddonLines.Status().errors, 2)
    h.say("MockTalker", "sample three")
    h.frame()
    assertEqual(h.texts(), "sample one,sample two", "the next line is handled as before")
end)

test("addons: while the addon is off a line costs one question, and what waited stays", function()
    local ns, h, m = fresh()
    h.say("MockTalker", "sample one")
    ns.SetByPath("enabled", false)
    local asked = 0
    m.debugstack = function() asked = asked + 1 return m.__stack end
    h.say("MockTalker", "sample two")
    h.command()
    h.frame()
    assertEqual(asked, 0)
    assertEqual(h.texts(), "sample one,sample two")
    ns.SetByPath("enabled", true)
    h.say("MockTalker", "sample three")
    h.frame()
    assertEqual(asked, 1, "hooked once, not again")
    assertEqual(h.texts(), "sample one,sample two")
    assertEqual(ns.Store.Count(), 1)
end)

test("addons: a client that lacks the calls is left alone", function()
    local ns, _, m = fresh({ mock = function(m) m.hooksecurefunc, m.EventRegistry = nil, nil end })
    local s = ns.AddonLines.Status()
    assertEqual(s.windows, 0)
    assertEqual(s.commands, false)
    ns.SetByPath("enabled", false)
    assertEqual(#m.__errors, 0)
end)

test("addons: looking for errors is part of a frame's time as well", function()
    local ms = 0
    local ns, h = fresh({ mock = function(m) m.debugprofilestop = function() return ms end end })
    local looks, most = 0, 0
    local look = ns.Notify.LooksLikeError
    ns.Notify.LooksLikeError = function(raw)
        looks, ms = looks + 1, ms + ns.AddonLines.STEP_MS
        return look(raw)
    end
    for i = 1, 3 do h.say("Mock" .. string.char(64 + i), i == 2 and "could not load" or "report ready") end
    for _ = 1, 4 do
        looks = 0
        h.frame()
        most = math.max(most, looks)
    end
    assertEqual(most, 1, "one line used up the frame, so the others waited")
    assertEqual(ns.Notify.Count("warning"), 1)
    assertEqual(ns.Notify.Count("addon"), 2)
end)

test("addons: a row looks like an error when what it shows does", function()
    local ns, h = fresh()
    h.say("MockTalker", "sample scan of all the items done: 3 errors")
    h.say("MockTalker", "sample scan of all the items done: 0 errors")
    h.frame()
    assertEqual(ns.Store.Count(), 2)
    assertEqual(ns.Notify.Count("warning"), 1, "the one without errors is none")
    h.say("MockTalker", "sample scan of all the items done: 4 errors")
    h.frame()
    assertEqual(ns.Notify.Count("warning"), 2)
end)

test("judge: an answer to a command is asked of no rule", function()
    local ns, h, m = fresh()
    local asked, real = 0, ns.Rules.MatchAddon
    ns.Rules.MatchAddon = function(...) asked = asked + 1 return real(...) end
    h.command()
    h.say("MockTalker", "sample answer")
    h.frame()
    assertEqual(asked, 0)
    assertEqual(h.texts(), "sample answer")
    assertEqual(ns.Store.Count(), 0)
    m.__clock = m.__clock + ns.AddonLines.REPLY + 1
    h.say("MockTalker", "sample chatter")
    h.frame()
    assertEqual(asked, 1)
    assertEqual(h.texts(), "sample answer")
end)

test("addons: an error stays in chat, is filed and still warns", function()
    local ns, h = fresh()
    h.say("MockTalker", "could not read the samples")
    h.say("MockTalker", "samples loaded")
    h.frame()
    assertEqual(h.texts(), "could not read the samples")
    assertEqual(ns.Notify.Count("warning"), 1)
    assertEqual(ns.Notify.Count("addon"), 1)
    assertEqual(#ns.Store.Query({ tag = "addon_errors" }) .. " " .. #ns.Store.Query({ tag = "addon_startup" }) .. " " .. #ns.Store.Query({ tag = "addons" }), "1 1 2")
end)

test("addons: a rule that blocks takes a line out although its addon is set to show, and one that finds nothing files nothing", function()
    local ns, h, m = fresh()
    ns.AddonLines.SetChat("MockTalker", "show")
    local tag = ns.Rules.Save("tags", { name = "Sample noise" })
    ns.Judge.SetTagChat(tag, "block")
    ns.Rules.Save("rules", { name = "Sample noise", source = "addon", addons = { "MockTalker" }, cond = ns.RuleText.Parse("noise"), tags = { tag } })
    for _, word in ipairs({ "noise", "report" }) do
        for _, folder in ipairs({ "MockTalker", "MockOther" }) do h.say(folder, "sample " .. word .. " of " .. folder) end
    end
    h.frame()
    assertEqual(h.texts(), "sample report of MockTalker")
    -- what the blue dot is about can be found on the board, whichever tag blocks it
    ns.Board.ShowAddon("MockTalker")
    assertEqual(ns.Board.Items()[1].raw, "sample report of MockTalker", "the newest line is under All")
    m.__clock = m.__clock + 1
    h.say("MockTalker", "sample noise of MockTalker")
    h.frame()
    ns.Board.ShowAddon("MockTalker")
    assertEqual(ns.Board.Items()[1].raw, "sample noise of MockTalker")
    ns.Board.ShowAddon("MockOther")
    assertEqual(#ns.Board.Items(), 2)
    ns.Rules.Remove("rules", "addon_all")
    local n = ns.Store.Count()
    h.say("MockOther", "sample two")
    h.frame()
    assertEqual(h.texts(), "sample report of MockTalker,sample two")
    assertEqual(ns.Store.Count(), n)
end)

test("addons: a thousand lines at once stay within a step's time a frame", function()
    local ms = 0
    local ns, h = fresh({ mock = function(m) m.debugprofilestop = function() return ms end end })
    local asked, real = 0, ns.Rules.MatchAddon
    ns.Rules.MatchAddon = function(...)
        asked, ms = asked + 1, ms + 0.5
        return real(...)
    end
    for i = 1, 1000 do h.say("MockTalker", ("sample%d ready%d"):format(i, i)) end
    local frames, most = 0, 0
    while ns.AddonLines.Status().filed < 1000 and frames < 1000 do
        local before = asked
        h.frame()
        frames, most = frames + 1, math.max(most, asked - before)
    end
    assertEqual(asked, 1000)
    assertEqual(most, ns.AddonLines.STEP_MS / 0.5, "as many lines as fit into a step, and no more")
    assertEqual(frames, 1000 / most)
    assertEqual(h.main.passes, 1)
    assertEqual(#h.main.store, 1000 - ns.Store.MAX_ADDON_ROWS, "what is not on the board any more stays in chat")
end)

-- ── before the login ────────────────────────────────────────────────────────────────────────

-- A client where MockEarly and Mock_Broker are loaded before this addon and have said so, as chat is when this addon loads.
-- `login` is the login; until then nothing may be filed.
local function early(opts)
    local lines = opts.lines or {}
    local ns, _, m = T.newAddon{ mock = function(m)
        Chat.install(m)
        m.__clock = 100
        m.GetTime = function() return m.__clock end
        local loaded = { "MockEarly", "Mock_Broker", "ChatSorter", "MockOff" }
        local titles = { MockEarly = "|cff00ff00Mock Early|r", Mock_Broker = "Mock: Broker", ChatSorter = "Ka0s Chat Sorter" }
        m.C_AddOns.GetNumAddOns = function() return #loaded end
        m.C_AddOns.GetAddOnInfo = function(i) return loaded[i] end
        m.C_AddOns.IsAddOnLoaded = function(i) return loaded[i] ~= "MockOff" end
        local meta = m.C_AddOns.GetAddOnMetadata
        m.C_AddOns.GetAddOnMetadata = function(folder, field)
            if field == "Title" and titles[folder] then return titles[folder] end
            return meta and meta(folder, field)
        end
        for _, line in ipairs(lines) do m.DEFAULT_CHAT_FRAME:AddMessage(unpack(line, 1, 10)) end
    end }
    if opts.before then opts.before(ns, m) end
    ns.addon:OnInitialize()
    local h = { main = m.DEFAULT_CHAT_FRAME }
    function h.say(folder, text) m.__stack = from(folder) h.main:AddMessage(text) end
    function h.login()
        ns.db.profile.skin.pickerSeen, ns.db.global.welcomed = true, true
        ns.addon:OnEnable()
        m.__fireTimers()
    end
    function h.texts()
        local out = {}
        for i, line in ipairs(h.main.store) do out[i] = line[1] end
        return table.concat(out, ",")
    end
    function h.rows()
        local out = {}
        for i, row in ipairs(ns.Store.Query()) do out[i] = row.addon .. ":" .. row.raw end
        table.sort(out)
        return table.concat(out, ",")
    end
    return ns, h, m
end

test("addons: a line between this addon's load and the login is filed at the login, and goes", function()
    local ns, h, m = early({})
    h.say("MockLater", "Loaded. Sample opens settings.")
    m.__fireTimers()
    assertEqual(ns.Store.Count(), 0, "nothing is filed before the login")
    h.login()
    assertEqual(h.texts(), "")
    assertEqual(h.rows(), "MockLater:Loaded. Sample opens settings.")
    assertEqual(table.concat(ns.Store.Query()[1].tags, " "), "addons addon_startup")
end)

test("addons: what chat held before this addon loaded goes when it begins with a loaded addon's name", function()
    local _, h = early({ lines = {
        { "|cff66ccffMock Early|r v1.2 loaded. Type /mock for options." },
        { "|cff20b0ffMock_Broker|r: |cff00ff00AddOn loaded...|r" },
        { "[22:14:41] |cff20b0ffMock_Broker|r: stamped" },
        { "10:14 PM Mock Early: stamped too" },
        { "10:14 Mock Early: and so" },
    } })
    h.login()
    assertEqual(h.texts(), "")
    assertEqual(h.rows(), "MockEarly:10:14 Mock Early: and so,MockEarly:10:14 PM Mock Early: stamped too,MockEarly:|cff66ccffMock Early|r v1.2 loaded. Type /mock for options.,"
        .. "Mock_Broker:[22:14:41] |cff20b0ffMock_Broker|r: stamped,Mock_Broker:|cff20b0ffMock_Broker|r: |cff00ff00AddOn loaded...|r")
end)

test("addons: what chat held before stays when it is chat, the game's, or nobody's by name", function()
    local lines = {
        { "Remember to act responsibly." },
        { "Mock Earlybird says hello" },
        { "MockOff loaded." },
        { "Ka0s Chat Sorter: hello" },
        { "Mock Early: |Hplayer:Sampleton|h[Sampleton]|h says hi" },
        { "Mock Early in chat", 1, 1, 1, nil, nil, nil, "CHAT_MSG_SAY" },
        { "Mock Early with an id", 1, 1, 1, nil, 7 },
        { "the Mock Early addon" },
    }
    local ns, h = early({ lines = lines })
    local was = h.texts()
    h.login()
    assertEqual(h.texts(), was)
    assertEqual(ns.Store.Count(), 0)
end)

test("addons: nothing is heard early while the addon is disabled", function()
    local _, h = early({ lines = { { "Mock Early loaded." } }, before = function(ns)
        local get = ns.GetSetting
        ns.GetSetting = function(path) if path == "enabled" then return false end return get(path) end
    end })
    h.say("MockLater", "sample two")
    h.login()
    assertEqual(h.texts(), "Mock Early loaded.,sample two")
end)
