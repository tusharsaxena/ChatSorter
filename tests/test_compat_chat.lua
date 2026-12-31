-- tests/test_compat_chat.lua — core/CompatChat.lua's chat half: reading and taking out a window's lines,
-- which windows are heard, whose line it is, the channels and the filters.
local T = _G.CS_TEST
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue
local Chat = dofile("tests/chat_client.lua")

local function boot(change)
    return T.enableAddon{ mock = function(m)
        Chat.install(m)
        if change then change(m) end
    end }
end

local function texts(frame)
    local out = {}
    for i, line in ipairs(frame.store) do out[i] = T.isSecret(line[1]) and "?" or line[1] .. (line[2] or "") end
    return table.concat(out, ",")
end

test("compat chat: only the newest line with a text goes, a hidden one is never touched, in one pass", function()
    local ns, m = boot()
    local restore = T.installSecretValue(m)
    local f = Chat.window(m, "Mock")
    f.store = { { "a", 1 }, { "b", 1 }, { T.secret("a"), 1 }, { "a", 2 }, { "a", 3 }, { "c", 1 } }
    -- red under: a predicate that takes the first match, or every match
    local removed = ns.Compat.RemoveNewestLines(f, { a = 2, c = 1, absent = 1 })
    restore()
    assertEqual(removed, 3)
    assertEqual(texts(f), "a1,b1,?")
    assertEqual(f.passes, 1)
end)

test("compat chat: a window that cannot remove lines answers nil", function()
    local ns, m = boot()
    local f = Chat.window(m, "Mock")
    f.RemoveMessagesByPredicate = false
    assertEqual(ns.Compat.RemoveNewestLines(f, { a = 1 }), nil)
end)

test("compat chat: open windows only; not the combat log, a closed window or a whisper's", function()
    local ns, m = boot()
    local names = {}
    for i, f in ipairs(ns.Compat.OpenChatFrames()) do names[i] = f:GetName() end
    -- red under: a loop over every ChatFrame there is
    assertEqual(table.concat(names, ","), "ChatFrame1,ChatFrame3")
    m.FCF_IsChatWindowIndexActive = nil
    assertEqual(#ns.Compat.OpenChatFrames(), 3, "without the question, all but the log and the whispers")
end)

test("compat chat: the owner is the first addon that is not Blizzard's and not a library", function()
    local ns = boot()
    local function owner(...) return ns.Compat.StackOwner(table.concat({ ... }, "\n")) end
    local addon, handler = owner(
        "[Interface/AddOns/Blizzard_PrintHandler/Blizzard_PrintHandler.lua]:77: in function <x>",
        "[C]: in function `print'",
        "[Interface/AddOns/MockHost/libs/LibKa0s/Core.lua]:12: in function `Print'",
        "[Interface/AddOns/LibMock-1.0/LibMock-1.0.lua]:9: in function <x>",
        "[Interface\\AddOns\\MockTalker\\core.lua]:4: in function `Say'",
        "[Interface/AddOns/MockCaller/main.lua]:8: in function <x>")
    assertEqual(addon, "MockTalker")
    assertEqual(handler, false)
    -- the older shape, cut short at the front
    assertEqual((owner('[string "@Interface/AddOns/MockOld/a.lua"]:1: in main chunk')), "MockOld")
    assertEqual((owner("...rface/AddOns/MockCut/a.lua:1: in function <x>")), "MockCut")
    assertEqual((owner("[C]: ?", "[Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua]:105: x")), nil)
end)

test("compat chat: a stack through the game's chat handler says so, whoever else is on it", function()
    local ns = boot()
    local addon, handler = ns.Compat.StackOwner(
        "[Interface/AddOns/MockSkin/chat.lua]:4: in function `AddMessage'\n"
        .. "[Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua]:696: in function <x>")
    assertEqual(addon, "MockSkin")
    assertEqual(handler, true)
    assertEqual(select(2, ns.Compat.StackOwner("...in function `MessageEventHandler'")), true)
end)

test("compat chat: an addon that only passes a line on is not its owner", function()
    local ns = boot()
    local relay = "[Interface/AddOns/MockSkin/chat.lua]:4: in function `AddMessage'"
    local addon, _, relayed = ns.Compat.StackOwner(relay .. "\n[Interface/AddOns/MockTalker/core.lua]:4: in function <x>")
    assertEqual(addon, "MockTalker")
    assertEqual(relayed, false)
    -- red under: a line of the game's own code blamed on the addon that changed the window
    addon, _, relayed = ns.Compat.StackOwner(relay .. "\n[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:852: x")
    assertEqual(addon, "MockSkin")
    assertEqual(relayed, true)
end)

test("compat chat: a line with a chat event never goes, and one that got a time in front does", function()
    local ns, m = boot()
    local f = Chat.window(m, "Mock")
    local function chatLine(text) return { text, 1, 1, 1, 5, nil, nil, "CHAT_MSG_SAY" } end
    f.store = { { "12:05 a", 1 }, { "|cff888888[12:06:07 PM]|r a", 2 }, { "Mocka: a", 3 }, chatLine("a"), chatLine("12:07 a"),
                { "12:05 Mocka: a", 5 }, { "12:07 |cff00ff00b|r", 6 } }
    assertEqual(ns.Compat.RemoveNewestLines(f, { a = 1, ["|cff00ff00b|r"] = 1 }), 2)
    assertEqual(texts(f), "12:05 a1,Mocka: a3,a1,12:07 a1,12:05 Mocka: a5")
end)

test("compat chat: a typed command is announced, talk is not, and a hidden text raises nothing", function()
    local ns, m = boot()
    local restore = T.installSecretValue(m)
    local heard, owner = 0, {}
    assertTrue(ns.Compat.OnTypedCommand(owner, function() heard = heard + 1 end))
    local function send(text) m.EventRegistry:TriggerEvent("ChatFrame.OnEditBoxPreSendText", { GetText = function() return text end }) end
    send("good morning")
    send(T.secret(""))
    assertEqual(heard, 0)
    send("")
    assertEqual(heard, 1)
    ns.Compat.OnTypedCommand(owner, nil)
    send("")
    restore()
    assertEqual(heard, 1)
    m.EventRegistry = nil
    assertEqual(ns.Compat.OnTypedCommand(owner, function() end), false)
end)

test("compat chat: no stack, or a secret one, has no owner and raises nothing", function()
    local ns, m = boot()
    local restore = T.installSecretValue(m)
    local a, b = ns.Compat.StackOwner(T.secret("AddOns/Mock/a.lua"))
    restore()
    assertEqual(a, nil)
    assertEqual(b, false)
    assertEqual(ns.Compat.StackOwner(nil), nil)
end)

test("compat chat: a hook costs nothing while it is not armed, and hands on the event", function()
    local ns, m = boot()
    local on, heard, stacks = false, {}, 0
    m.debugstack = function() stacks = stacks + 1 return "s" end
    local f = Chat.window(m, "Mock")
    assertTrue(ns.Compat.HookChatLines(f, function() return on end, function(_, text, event, stack)
        heard[#heard + 1] = ("%s/%s/%s"):format(text, tostring(event), stack)
    end))
    f:AddMessage("one")
    -- red under: a stack read before the armed question
    assertEqual(stacks, 0)
    on = true
    f:AddMessage("two", 1, 1, 1, 5, 6, 7, "CHAT_MSG_SAY", {})
    f:AddMessage("three")
    assertEqual(table.concat(heard, ","), "two/CHAT_MSG_SAY/s,three/nil/s")
    m.hooksecurefunc = nil
    assertEqual(ns.Compat.HookChatLines(f, nil, nil), false)
end)

test("compat chat: a window that opens is told, by its docking, and a client without it says so", function()
    local ns, m = boot()
    local told = 0
    assertTrue(ns.Compat.OnChatWindowOpened(function() told = told + 1 end))
    local frame, i = m.FCF_OpenNewWindow()
    assertEqual(told, 1)
    assertEqual(m._G["ChatFrame" .. i], frame, "the client's own answer is untouched")
    m.FCF_DockFrame = nil
    assertEqual(ns.Compat.OnChatWindowOpened(function() end), false)
    m.FCF_DockFrame, m.hooksecurefunc = function() end, nil
    assertEqual(ns.Compat.OnChatWindowOpened(function() end), false)
end)

test("compat chat: another addon's message window is found, the game's are not, a forbidden frame is passed over", function()
    local ns, m = boot(function(m)
        local bad = m.__stubFrame()
        bad.IsForbidden = function() return true end
        table.insert(m.__frames, 1, bad)
        table.insert(m.__frames, 2, setmetatable({}, { __index = function() error("forbidden") end }))
    end)
    local found = ns.Compat.OtherMessageFrames()
    local hit
    for _, f in ipairs(found) do
        hit = hit or f == m.__copy
        assertTrue(f ~= m.DEFAULT_CHAT_FRAME and f ~= m.__frames[1])
    end
    assertTrue(hit, "the copy was not found")
end)

test("compat chat: the channels with the client's record of each, and no question about a hidden name", function()
    local asked = {}
    local ns, m = boot(function(m)
        m.GetChannelList = function() return 1, "General - Mockcity", false, 2, T.secret("x"), false end
        m.C_ChatInfo = { GetChannelInfoFromIdentifier = function(name)
            asked[#asked + 1] = name
            return { name = name, shortcut = "General" }
        end }
    end)
    local restore = T.installSecretValue(m)
    local list = ns.Compat.JoinedChannels()
    restore()
    assertEqual(#list, 2)
    assertEqual(list[1].info.shortcut, "General")
    assertEqual(list[2].info, nil)
    assertEqual(#asked, 1)
    m.GetChannelList = nil
    assertEqual(ns.Compat.JoinedChannels(), nil)
end)

test("compat chat: the filter calls answer whether the client has them", function()
    local ns, m = boot()
    local fn = function() end
    assertEqual(ns.Compat.AddChatFilter("CHAT_MSG_SAY", fn), true)
    assertEqual(m.__filters.CHAT_MSG_SAY, fn)
    assertEqual(ns.Compat.RemoveChatFilter("CHAT_MSG_SAY", fn), true)
    assertEqual(m.__filters.CHAT_MSG_SAY, nil)
    m.ChatFrameUtil = nil
    assertEqual(ns.Compat.AddChatFilter("CHAT_MSG_SAY", fn), false)
    assertEqual(ns.Compat.RemoveChatFilter("CHAT_MSG_SAY", fn), false)
end)

test("compat chat: a whisper, an invite and a player's card need a name and the client's call, and say no otherwise", function()
    local did = {}
    local ns, m = boot(function(m)
        m.C_PartyInfo = { InviteUnit = function(name) did[#did + 1] = "invite " .. name end }
    end)
    m.ChatFrameUtil.SendTell = function(name) did[#did + 1] = "tell " .. name end
    m.BetterWho = { API = { v1 = { OpenCard = function() error("sample failure") end } } }
    local C = ns.Compat
    assertEqual(C.SendTell("Mocka"), true)
    assertEqual(C.InviteByName("Mocka"), true)
    assertEqual(C.HasPlayerCard(), true)
    assertEqual(C.OpenPlayerCard("Mocka"), false, "an error over there is a no")
    local restore = T.installSecretValue(m)
    for _, name in ipairs({ T.secret("Mocka"), "" }) do
        assertEqual(C.SendTell(name), false)
        assertEqual(C.InviteByName(name), false)
        assertEqual(C.OpenPlayerCard(name), false)
    end
    restore()
    m.ChatFrameUtil, m.C_PartyInfo, m.BetterWho = nil, nil, nil
    assertEqual(C.SendTell("Mocka"), false)
    assertEqual(C.InviteByName("Mocka"), false)
    assertEqual(C.HasPlayerCard(), false)
    assertEqual(table.concat(did, "; "), "tell Mocka; invite Mocka")
end)

test("compat chat: icon signs become pictures through the client, and group signs stay as typed", function()
    local ns, m = boot()
    local noIcons, noGroups
    m.C_ChatInfo = { ReplaceIconAndGroupExpressions = function(text, a, b)
        noIcons, noGroups = a, b
        return (text:gsub("{star}", "*"))
    end }
    assertEqual(ns.Compat.ChatIcons("{star} wts"), "* wts")
    assertEqual(tostring(noIcons) .. " " .. tostring(noGroups), "false true")
    m.C_ChatInfo = nil
    assertEqual(ns.Compat.ChatIcons("{star} wts"), "{star} wts")
end)

test("compat_class_of: the class of a guid, nil for one the client does not know, hides or refuses", function()
    local iNS, m = T.newAddon()
    local answer
    m.GetPlayerInfoByGUID = function(guid)
        if guid == "bad" then error("no guid") end
        return "Magier", answer
    end
    m.RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.5, b = 0.75 } }
    m.issecretvalue = T.isSecret
    local Compat = iNS.Compat
    assertEqual(Compat.ClassOf("Player-1-1"), nil)
    answer = "MAGE"
    assertEqual(Compat.ClassOf("Player-1-1"), "MAGE")
    -- red under: a client call that raises taking the line with it
    assertEqual(Compat.ClassOf("bad"), nil)
    assertEqual(Compat.ClassOf(nil), nil)
    assertEqual(Compat.ClassOf(T.secret("Player-1-1")), nil)
    answer = T.secret("MAGE")
    assertEqual(Compat.ClassOf("Player-1-1"), nil)
    local r, g, b = Compat.ClassColor("MAGE")
    assertEqual(r .. " " .. g .. " " .. b, "0.25 0.5 0.75")
    assertEqual(Compat.ClassColor("SAMPLE"), nil)
    assertEqual(Compat.ClassColor(nil), nil)
end)
