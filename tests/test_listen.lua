-- tests/test_listen.lua — modules/Listen.lua: from the client's chat events and filters to the judge, and back to
-- what chat shows. Every line, name and channel here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local ME = "Player-1-00000001"
local ADS = { trade = { 2, "Trade - Sampletown" }, services = { 42, "Trade (Services) - Sampletown" },
              general = { 1, "General - Sampletown" }, lfg = { 26, "LookingForGroup" } }

-- An enabled addon in a client that has chat windows and filters, with one rule for the word "sampleware". The chat it
-- answers says a line the way the client does: to whoever registered the event, and to every chat window's filter.
local function fresh(opts)
    opts = opts or {}
    local iNS, m
    local chat = { line = 100, at = 1000000, friends = {}, guild = {}, group = {}, errors = {} }
    iNS, m = T.newAddon({ mock = function(mock)
        Chat.install(mock)
        mock.GetServerTime = function() return chat.at end
        mock.UnitGUID = function() return ME end
        mock.C_FriendList = { IsFriend = function(guid) return chat.friends[guid] == true end }
        mock.C_BattleNet = { GetAccountInfoByGUID = function(guid)
            return chat.bnet and { isFriend = guid == chat.bnet } or nil
        end }
        mock.IsGuildMember = function(guid) return chat.guild[guid] == true end
        mock.IsGUIDInGroup = function(guid) return chat.group[guid] == true end
        mock.geterrorhandler = function() return function(err) chat.errors[#chat.errors + 1] = err end end
        if opts.mock then opts.mock(mock) end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "ware", name = "Ware", order = 1, chat = opts.chat or "hide" } }, lists = {},
        rules = { { id = "ware", name = "Ware", when = "sampleware", tags = { "ware" } } },
    }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    if opts.before then opts.before(iNS) end
    iNS.addon:OnEnable()

    -- What the client hands on with a line: text, sender, language, channel, target, flags, zone id, number, base
    -- name, language id, line id and guid.
    function chat.args(event, text, more)
        more = more or {}
        chat.line = chat.line + 1
        local place = ADS[more.on or "trade"] or { 0, more.on }
        if event ~= "CHAT_MSG_CHANNEL" then place = { 0, "" } end
        local number = more.number or 2
        return { text, more.sender or "Mocka", "", place[2] ~= "" and number .. ". " .. place[2] or "", "", "",
                 place[1], number, place[2], 0, more.line or chat.line, more.guid or "Player-1-0000000A", 0, false }
    end
    -- One line into so many chat windows; true for each window that shows it.
    function chat.deliver(event, args, windows)
        m.__fire(event, unpack(args, 1, 14))
        local shown = {}
        for i = 1, windows or 1 do
            local filter = m.__filters[event]
            shown[i] = not (filter and filter(m.DEFAULT_CHAT_FRAME, event, unpack(args, 1, 14)))
        end
        return unpack(shown)
    end
    function chat.say(text, more, windows)
        return chat.deliver("CHAT_MSG_CHANNEL", chat.args("CHAT_MSG_CHANNEL", text, more), windows)
    end
    return iNS, chat, m
end

local function onlyRow(iNS)
    local rows = iNS.Store.Query()
    assertEqual(#rows, 1, "one row on the board")
    return rows[1]
end

local function registered(m)
    local out = {}
    for _, r in ipairs(m.__registrations()) do
        if type(r.event) == "string" and r.event:find("^CHAT_MSG") then out[#out + 1] = r.event end
    end
    table.sort(out)
    return table.concat(out, " ")
end
local function filtered(m)
    local out = {}
    for event in pairs(m.__filters) do out[#out + 1] = event end
    table.sort(out)
    return table.concat(out, " ")
end

test("listen_one_line_many_frames", function()
    local iNS, chat = fresh()
    local a, b, c = chat.say("sampleware for you", nil, 3)
    assertTrue(not a and not b and not c, "hidden in all three windows")
    assertEqual(onlyRow(iNS).count, 1, "and counted once")
    assertEqual(chat.say("good morning everyone"), true, "talk stays")
    assertEqual(#iNS.Store.Query(), 1, "and is not filed")
end)

test("listen_channel_only_in_second_window", function()
    local iNS, chat, m = fresh()
    -- the client asks the filter for the window that shows the channel, and the main one does not
    local later = m.FCF_OpenNewWindow()
    for i, frame in ipairs({ m._G.ChatFrame3, later }) do
        local args = chat.args("CHAT_MSG_CHANNEL", "sampleware for you", { on = "general" })
        m.__fire("CHAT_MSG_CHANNEL", unpack(args, 1, 14))
        assertEqual(m.__filters.CHAT_MSG_CHANNEL(frame, "CHAT_MSG_CHANNEL", unpack(args, 1, 14)), true, "hidden there")
        assertEqual(onlyRow(iNS).count, i, "and filed once")
        args = chat.args("CHAT_MSG_CHANNEL", "good morning everyone", { on = "general" })
        assertTrue(not m.__filters.CHAT_MSG_CHANNEL(frame, "CHAT_MSG_CHANNEL", unpack(args, 1, 14)), "talk stays")
    end
end)

test("listen_no_frame_still_filed", function()
    local iNS, chat = fresh()
    chat.say("sampleware for you", nil, 0)
    assertEqual(onlyRow(iNS).count, 1)
end)

test("listen: a line only a chat window hears of, with no event before it, is judged too", function()
    local iNS, chat, m = fresh()
    local args = chat.args("CHAT_MSG_CHANNEL", "sampleware for you")
    assertEqual(m.__filters.CHAT_MSG_CHANNEL(m.DEFAULT_CHAT_FRAME, "CHAT_MSG_CHANNEL", unpack(args, 1, 14)), true)
    m.__fire("CHAT_MSG_CHANNEL", unpack(args, 1, 14))
    assertEqual(onlyRow(iNS).count, 1)
end)

test("listen: a line the client gives no id is counted once for each time it is said", function()
    local iNS, chat, m = fresh()
    local a, b = chat.say("sampleware for you", { line = 0 }, 2)
    assertTrue(not a and not b, "hidden in both windows")
    assertEqual(onlyRow(iNS).count, 1)
    m.__now = m.__now + 5
    chat.say("sampleware for you", { line = 0 }, 2)
    assertEqual(onlyRow(iNS).count, 2)
end)

test("listen_hidden_value_untouched", function()
    local iNS, chat = fresh({ mock = function(mock) mock.issecretvalue = T.isSecret end })
    -- each field in turn: whoever compares, joins or indexes one raises, and the error would be on the list
    for i = 1, 14 do
        local args = chat.args("CHAT_MSG_CHANNEL", "sampleware for you")
        args[i] = T.secret(args[i])
        assertEqual(chat.deliver("CHAT_MSG_CHANNEL", args), true, "argument " .. i .. " hidden: the line is shown")
    end
    assertEqual(#iNS.Store.Query(), 0, "nothing filed")
    assertEqual(#chat.errors, 0, tostring(chat.errors[1]))
end)

test("listen_no_whisper_events", function()
    local iNS, _, m = fresh({ before = function(iNS)
        for key in pairs(iNS.db.profile.watch) do iNS.db.profile.watch[key] = true end
        iNS.db.profile.watch.whisper, iNS.db.profile.watch.bnet = true, true
    end })
    for _, list in ipairs({ registered(m), filtered(m) }) do
        assertTrue(list:find("CHAT_MSG_SYSTEM", 1, true) ~= nil, "precondition: everything is on")
        assertFalse(list:find("WHISPER", 1, true) ~= nil or list:find("_BN_", 1, true) ~= nil, list)
    end
    assertTrue(iNS.Listen ~= nil)
    -- and no file of the addon registers one: only the probe names a whisper, to call it private
    for _, path in ipairs(T.loadedAddonFiles) do
        local f = assert(io.open(path, "rb"))
        local src = f:read("*a")
        f:close()
        assertFalse(src:find('["\']CHAT_MSG_WHISPER') ~= nil or src:find('["\']CHAT_MSG_BN_') ~= nil, path)
    end
end)

test("listen_custom_channel_by_name", function()
    local iNS, chat = fresh()
    assertEqual(chat.say("sampleware for you", { on = "Samplechannel", number = 5 }), false)
    assertEqual(chat.say("sampleware for you", { on = "SampleChannel", number = 7 }), false)
    local row = onlyRow(iNS)
    assertEqual(row.count, 2)
    assertEqual(next(row.channels), "#samplechannel")
    assertEqual(next(row.channels, "#samplechannel"), nil, "one channel, whatever its number")
    -- one of them can be off while the others are on, and the other way round
    iNS.db.profile.watch["#samplechannel"] = false
    assertEqual(chat.say("sampleware for you", { on = "Samplechannel" }), true)
    assertEqual(chat.say("sampleware for you", { on = "Mockchannel" }), false)
    iNS.db.profile.watch.custom, iNS.db.profile.watch["#samplechannel"] = false, true
    assertEqual(chat.say("sampleware for you", { on = "Samplechannel" }), false)
    assertEqual(chat.say("sampleware for you", { on = "Mockchannel" }), true)
end)

test("listen: the game's own channels go by their id, else by their English name; others are left alone", function()
    local iNS, chat, m = fresh()
    for key in pairs(ADS) do chat.say("sampleware for you", { on = key }) end
    local row = onlyRow(iNS)
    for key in pairs(ADS) do assertEqual(row.channels[key], true, key) end
    local function zone(id, name)
        local args = chat.args("CHAT_MSG_CHANNEL", "sampleware for " .. name)
        args[4], args[7], args[9] = "3. " .. name, id, name
        local shown = chat.deliver("CHAT_MSG_CHANNEL", args)
        return shown
    end
    assertEqual(zone(2, "Muster - Musterstadt"), false, "a translated name")
    assertEqual(zone(990, "LookingForGroup"), false, "an id nobody knows, with a known name")
    assertEqual(zone(22, "LocalDefense - Sampletown"), true, "a channel that is not on the list")
    -- a numbered copy goes by the switch of its channel, whether or not the client gives it an id
    iNS.db.profile.watch.custom = false
    assertEqual(zone(0, "LookingForGroup 6"), false, "a copy without an id")
    assertEqual(zone(991, "LookingForGroup 7"), false, "a copy with one")
    iNS.db.profile.watch.custom, iNS.db.profile.watch.lfg = true, false
    assertEqual(zone(0, "LookingForGroup 8"), true, "and its channel's switch turns it off")
    assertEqual(#chat.errors, 0)
    assertTrue(m ~= nil)
end)

test("listen_defaults_match_D5", function()
    local iNS, _, m = fresh()
    assertEqual(registered(m), "CHAT_MSG_CHANNEL CHAT_MSG_SAY CHAT_MSG_YELL")
    assertEqual(filtered(m), registered(m), "filters and events are the same set")
    local on, off = {}, {}
    for key, watched in pairs(iNS.defaults.profile.watch) do table.insert(watched and on or off, key) end
    table.sort(on) table.sort(off)
    assertEqual(table.concat(on, " "), "custom general lfg say services trade yell")
    assertEqual(table.concat(off, " "), "guild party raid system")
end)

test("listen: switching a kind of chat on or off registers or drops it", function()
    local iNS, chat, m = fresh()
    local watch = iNS.db.profile.watch
    assertEqual(chat.deliver("CHAT_MSG_GUILD", chat.args("CHAT_MSG_GUILD", "sampleware for you")), true)
    assertEqual(#iNS.Store.Query(), 0, "guild is off, so it is not read")
    watch.guild, watch.party, watch.raid, watch.system, watch.say = true, true, true, true, false
    iNS.Listen.Sync()
    assertEqual(registered(m), "CHAT_MSG_CHANNEL CHAT_MSG_GUILD CHAT_MSG_PARTY CHAT_MSG_PARTY_LEADER CHAT_MSG_RAID "
        .. "CHAT_MSG_RAID_LEADER CHAT_MSG_RAID_WARNING CHAT_MSG_SYSTEM CHAT_MSG_YELL")
    assertEqual(filtered(m), registered(m))
    for _, event in ipairs({ "CHAT_MSG_GUILD", "CHAT_MSG_PARTY", "CHAT_MSG_RAID_LEADER" }) do
        assertEqual(chat.deliver(event, chat.args(event, "sampleware for you")), true, event .. ": filed, never hidden")
    end
    assertEqual(onlyRow(iNS).count, 3)
    assertEqual(chat.deliver("CHAT_MSG_SYSTEM", chat.args("CHAT_MSG_SYSTEM", "a sampleware notice", { sender = "", guid = "" })),
        false, "a system line has no sender to protect")
    for _, key in ipairs({ "trade", "services", "lfg", "general", "custom" }) do watch[key] = false end
    iNS.Listen.Sync()
    assertFalse(registered(m):find("CHANNEL", 1, true) ~= nil, "no channel is on, so none is read")
end)

test("listen: another profile's choice of chat takes hold at once", function()
    local iNS, _, m = fresh()
    iNS.db.profile.watch.guild = true
    iNS.db:ResetProfile()
    assertFalse(registered(m):find("GUILD", 1, true) ~= nil)
    iNS.db.profile.watch.yell = false
    iNS.Listen.Sync()
    assertFalse(registered(m):find("YELL", 1, true) ~= nil)
    iNS.db:ResetProfile()
    assertTrue(registered(m):find("YELL", 1, true) ~= nil, "the reset profile watches yells again")
end)

test("listen: yourself, friends, guild and group are filed and never hidden", function()
    local iNS, chat = fresh()
    local function shown(guid, sender) return chat.say("sampleware for you", { guid = guid, sender = sender }) end
    chat.friends["Player-1-0000000B"], chat.guild["Player-1-0000000C"], chat.group["Player-1-0000000D"] = true, true, true
    chat.bnet = "Player-1-0000000E"
    assertEqual(shown(ME, "Mockme"), true, "yourself")
    assertEqual(shown("Player-1-0000000B", "Mockb"), true, "a friend")
    assertEqual(shown("Player-1-0000000C", "Mockc"), true, "a guild member")
    assertEqual(shown("Player-1-0000000D", "Mockd"), true, "someone in the group")
    assertEqual(shown("Player-1-0000000E", "Mocke"), true, "a Battle.net friend")
    assertEqual(shown("Player-1-0000000F", "Mockf"), false, "a stranger")
    assertEqual(shown("", "Mockg"), true, "someone the client does not identify, who might be a friend")
    assertEqual(#iNS.Store.Query(), 7, "all of them filed")
end)

test("listen: an answer hidden from addons counts as a friend's", function()
    local iNS, chat = fresh({ mock = function(mock)
        mock.issecretvalue = T.isSecret
        mock.IsGUIDInGroup = function() return T.secret(false) end
    end })
    assertEqual(chat.say("sampleware for you"), true)
    assertEqual(#iNS.Store.Query(), 1)
end)

test("listen_disabled_removes_filter", function()
    local iNS, chat, m = fresh()
    local filter = m.__filters.CHAT_MSG_CHANNEL
    iNS.SetByPath("enabled", false)
    assertEqual(filtered(m), "")
    assertEqual(registered(m), "")
    assertEqual(#m.__timers(), 0)
    -- a filter or a handler that is still called answers at once
    local args = chat.args("CHAT_MSG_CHANNEL", "sampleware for you")
    assertFalse(filter(m.DEFAULT_CHAT_FRAME, "CHAT_MSG_CHANNEL", unpack(args, 1, 14)) == true)
    iNS.Listen.Sync()
    assertEqual(filtered(m), "", "a changed setting does not bring it back while the addon is off")
    assertEqual(#iNS.Store.Query(), 0)
    iNS.SetByPath("enabled", true)
    assertEqual(filtered(m), "CHAT_MSG_CHANNEL CHAT_MSG_SAY CHAT_MSG_YELL")
    assertEqual(chat.say("sampleware for you"), false)
end)

test("listen: an addon that starts out disabled reads nothing", function()
    local _, _, m = fresh({ before = function(iNS) iNS.db.profile.enabled = false end })
    assertEqual(filtered(m) .. registered(m), "")
end)

test("listen_pause_files_but_shows", function()
    local iNS, chat = fresh({ chat = "once" })
    iNS.Listen.SetPaused(true)
    assertEqual(iNS.Listen.IsPaused(), true)
    assertEqual(chat.say("sampleware for you"), true)
    assertEqual(chat.say("sampleware for you"), true, "a repeat, which show once would hide")
    assertEqual(onlyRow(iNS).count, 2, "filed all the same")
    iNS.Listen.SetPaused(false)
    assertEqual(chat.say("sampleware for you"), false, "hidden again")
end)

test("listen: what chat showed during a pause counts as shown", function()
    local iNS, chat = fresh()
    iNS.Listen.SetPaused(true)
    assertEqual(chat.say("sampleware for you", nil, 1), true)
    assertEqual(onlyRow(iNS).shown, true)
    iNS.Listen.SetPaused(false)
    iNS.Judge.SetTagChat("ware", "once")
    assertEqual(chat.say("sampleware for you"), false, "show once has already shown it")
end)

test("listen: a mute holds during a pause", function()
    local iNS, chat = fresh()
    iNS.Store.Mute("Mocka")
    iNS.Listen.SetPaused(true)
    assertEqual(chat.say("good morning everyone"), false)
    assertEqual(iNS.Store.Mutes()[1].stopped, 1)
end)

test("listen_error_shows_message", function()
    local iNS, chat, m = fresh()
    local real = iNS.Clean.Text
    iNS.Clean.Text = function() error("planted") end
    local a, b = chat.say("sampleware for you", nil, 2)
    assertTrue(a and b, "shown in both windows")
    assertEqual(#chat.errors, 1, "the player's error display hears of it once")
    assertTrue(tostring(chat.errors[1]):find("planted", 1, true) ~= nil)
    chat.say("sampleware again")
    assertEqual(#chat.errors, 1, "and not again for every line")
    iNS.Clean.Text = real
    assertEqual(chat.say("sampleware for you"), false, "the next line is judged as before")
    assertEqual(iNS.Listen.Status().errors, 2)
    -- an error after the line was filed, too: it is shown and counted once
    local realShown = iNS.Store.SetShown
    iNS.Store.SetShown = function() error("planted later") end
    local c, d = chat.say("sampleware for you", { sender = "Mockb" }, 2)
    iNS.Store.SetShown = realShown
    assertTrue(c and d, "shown in both windows")
    assertEqual(iNS.Store.Query({ search = "mockb" })[1].count, 1)
    assertTrue(m ~= nil)
end)

test("listen: old rows go at a quiet moment after the login and on a slow timer, and never in combat", function()
    local matched = 0
    local iNS, chat, m = fresh({ before = function(iNS)
        local c = iNS.Clean.Text("sampleware for you")
        iNS.Store.File({ channel = "trade", sender = "Mocka", raw = "sampleware for you", kind = "chat" }, c, { "ware" }, 1)
        local real = iNS.Rules.Match
        iNS.Rules.Match = function(...) matched = matched + 1 return real(...) end
    end })
    assertEqual(matched, 0, "nothing slow in the frame of the login")
    iNS.db.sv.factionrealm["Horde - Elsewhere"] = { rows = { [1] = { id = 1, last = 1 }, [2] = { id = 2, last = chat.at } } }
    T.quietMoment(m)
    assertEqual(#iNS.Store.Query(), 0, "a row from long ago is gone")
    local there = iNS.db.sv.factionrealm["Horde - Elsewhere"].rows
    assertTrue(there[1] == nil and there[2] ~= nil, "on another realm's board as well")
    assertEqual(matched, 1, "and the rules' index is built")
    chat.say("sampleware for you")
    chat.at = chat.at + iNS.db.global.keep + 1
    local run
    for _, timer in ipairs(m.__timers) do
        if timer.delay == iNS.Listen.PRUNE_EVERY then run = timer.fn end
    end
    assertTrue(run ~= nil, "the timer is armed")
    m.InCombatLockdown = function() return true end
    run()
    assertEqual(#iNS.Store.Query(), 1, "not in a fight")
    m.InCombatLockdown = function() return false end
    run()
    assertEqual(#iNS.Store.Query(), 0, "and takes out what is too old")
end)

test("listen: what waits for a quiet moment is done though the addon was off when it came", function()
    -- red under: a job that is spent while the addon is off
    local iNS, chat, m = fresh()
    iNS.SetByPath("enabled", false)
    T.quietMoment(m)
    iNS.db.sv.factionrealm["Horde - Elsewhere"] = { rows = { [1] = { id = 1, last = chat.at - 30 * 86400 } } }
    iNS.SetByPath("enabled", true)
    local due = {}      -- first, since one may start another
    for _, timer in ipairs(m.__timers) do if timer.delay == iNS.Listen.WARM_LATEST then due[#due + 1] = timer.fn end end
    for _, fn in ipairs(due) do fn() end
    assertEqual(next(iNS.db.sv.factionrealm["Horde - Elsewhere"].rows), nil)
end)

test("listen: a client without chat filters is still read, and the report says nothing can be hidden", function()
    local iNS, chat = fresh({ mock = function(mock)
        mock.ChatFrameUtil.AddMessageEventFilter, mock.ChatFrameUtil.RemoveMessageEventFilter = nil, nil
    end })
    assertEqual(chat.say("sampleware for you"), true)
    assertEqual(#iNS.Store.Query(), 1)
    assertEqual(iNS.Listen.Status().filters, false)
end)

test("listen: a message no rule matches makes little garbage", function()
    local iNS, chat, m = fresh()
    local args = chat.args("CHAT_MSG_CHANNEL", "good morning everyone", { on = "Samplechannel" })
    local filter = m.__filters.CHAT_MSG_CHANNEL
    local function run(n)
        for _ = 1, n do
            args[11] = args[11] + 1
            filter(m.DEFAULT_CHAT_FRAME, "CHAT_MSG_CHANNEL", args[1], args[2], args[3], args[4], args[5], args[6],
                args[7], args[8], args[9], args[10], args[11], args[12], args[13], args[14])
        end
    end
    local function grown(fn)
        fn(1000)
        collectgarbage("collect") collectgarbage("stop")
        local before = collectgarbage("count")
        fn(1000)
        local kb = collectgarbage("count") - before
        collectgarbage("restart")
        return kb
    end
    -- beside the cleaning's own strings, what it takes to find the row it repeats
    local cleaned = iNS.Clean.Text("")
    local own = grown(run) - grown(function(n) for _ = 1, n do iNS.Clean.Text(args[1], cleaned) end end)
    assertTrue(own < 150, ("%.1f KB for 1000 lines"):format(own))
end)
