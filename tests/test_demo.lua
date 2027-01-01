-- tests/test_demo.lua — test mode and the simulator show made-up ads of their own (core/World.lua, modules/Demo.lua,
-- modules/SimScenario.lua): nothing done there is saved, real chat goes on beside it, and nobody made up is acted on.
-- Every line, name and addon here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

-- An enabled addon with the shipped rules, in a client that has chat windows. `w.say` says a line in trade and answers
-- whether chat shows it; `w.did` is what the client and Better Who were asked to do.
local function fresh(opts)
    opts = opts or {}
    local w = { at = 1000000, line = 5000, did = {}, sounds = 0 }
    local iNS, m = T.newAddon({ mock = function(m)
        Chat.install(m)
        m.GetServerTime = function() return w.at end
        m.GetTime = function() return w.at end
        m.UnitGUID = function() return "Player-1-00000001" end
        m.SOUNDKIT = { TELL_MESSAGE = 3081 }
        m.PlaySound = function() w.sounds = w.sounds + 1 end
        local function note(what) return function(name) w.did[#w.did + 1] = what .. " " .. name return true end end
        m.ChatFrameUtil.SendTell = note("whisper")
        m.C_PartyInfo = { InviteUnit = note("invite") }
        m.BetterWho = { API = { v1 = { OpenCard = note("card") } } }
        m.StaticPopup_Hide = function(name) w.closed = name end
        if opts.mock then opts.mock(m) end
    end })
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.db.global.welcomed = true
    iNS.addon:OnEnable()
    function w.say(text, sender)
        w.line = w.line + 1
        local args = { text, (sender or "Mocka") .. "-Samplerealm", "", "2. Trade - Sampletown", "", "", 2, 2, "Trade - Sampletown", 0,
                       w.line, "Player-1-0000000A", 0, false }
        m.__fire("CHAT_MSG_CHANNEL", unpack(args, 1, 14))
        return not m.__filters.CHAT_MSG_CHANNEL(m.DEFAULT_CHAT_FRAME, "CHAT_MSG_CHANNEL", unpack(args, 1, 14))
    end
    function w.tick() m.__fireTimers() end
    return iNS, w, m
end

-- Everything there is in a table, in one text that is the same for the same content.
local function dump(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. dump(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end
local function saved(iNS)
    return dump({ iNS.db.global, iNS.db.factionrealm, iNS.db.profile })
end

local function lines(iNS, filter)
    local out = {}
    for _, row in ipairs(iNS.Store.Query(filter)) do out[#out + 1] = row.raw end
    return table.concat(out, "; ")
end
local function printed(m) return table.concat(m.__printed(), "\n") end
local function has(text, part) return text:find(part, 1, true) ~= nil end
local function rowWith(iNS, tag)
    return iNS.Store.Query({ tag = tag })[1]
end

-- Everything a player can change from the window, all at once.
local function changeAll(iNS)
    local Store, Rules, Judge, Learn = iNS.Store, iNS.Rules, iNS.Judge, iNS.Learn
    local row = rowWith(iNS, "goods")
    iNS.Board.Mute(row)
    iNS.Board.Mute(rowWith(iNS, "crafting"), true)
    Store.SetTags(rowWith(iNS, "enchanting").id, { "crafting" })
    assertTrue(Judge.SetTagChat("goods", "block"))
    assertTrue(Judge.SetTagAlert("goods", true))
    assertTrue(Judge.SetRuleAlert("goods", true))
    assertTrue(Rules.Save("tags", { name = "Sample tag" }) ~= nil)
    assertTrue(Rules.Save("rules", { name = "Sample rule", tags = { "goods" }, cond = iNS.RuleText.Parse("sampleword") }) ~= nil)
    assertTrue(Rules.Remove("tags", "junk"))
    assertTrue(Rules.Move("crafting", 1))
    assertTrue(iNS.AddonLines.SetChat("SampleAddon", "show"))
    for i, s in ipairs(Learn.Suggestions()) do
        if i == 1 then assertTrue(Learn.Accept(s.id) ~= nil) else assertTrue(Learn.Dismiss(s.id, true)) end
    end
    iNS.MutedTab.Mute("Mocktyped")
    Store.Prune(iNS.Compat.ServerTime() + 30 * 86400)
end

test("demo: test_mode_never_saved: what is changed in test mode is gone with it, and the player's own board is back", function()
    local iNS, w = fresh()
    w.say("wts sampleware 5g", "Mockreal")
    iNS.Judge.SetTagChat("crafting", "show")
    iNS.Store.Mute("Mockmuted")
    w.tick()
    local before, rules = saved(iNS), iNS.Rules.Revision()
    iNS.ToggleTestMode()
    assertTrue(iNS.Store.Count() >= 12, "a board full of made-up ads")
    assertFalse(has(lines(iNS), "sampleware"), "and none of the player's own")
    assertEqual(iNS.Judge.TagChat("crafting"), "show", "the player's own tags and settings are the start")
    assertTrue(#iNS.Learn.Suggestions() >= 1, "with a suggestion")
    assertEqual(saved(iNS), before, "nothing was saved by turning it on")
    changeAll(iNS)
    w.tick()
    assertEqual(saved(iNS), before, "nor by anything done in it")
    iNS.ToggleTestMode()
    w.tick()
    assertEqual(saved(iNS), before, "nor by turning it off")
    assertEqual(lines(iNS), "wts sampleware 5g")
    assertEqual(iNS.Judge.TagChat("goods"), "hide")
    assertTrue(iNS.Rules.Get("tags", "junk") ~= nil, "the tag removed in test mode is there")
    assertEqual(#iNS.Store.Mutes(), 1)
    assertEqual(iNS.Notify.Total(), 0, "and nothing of it is left in the notifications")
    assertFalse(iNS.Rules.Revision() == rules + 1, "what was kept by the number of a change is read again")
    -- a second time starts afresh
    iNS.ToggleTestMode()
    assertTrue(iNS.Rules.Get("tags", "junk") ~= nil)
    assertEqual(#iNS.Learn.Suggestions(), 1)
    iNS.ToggleTestMode()
end)

test("demo: combat, the stand-down and Reset all settings end it the same way", function()
    for i, stop in ipairs({
        function(iNS) iNS.addon:OnEnterCombat() end,
        function(iNS) iNS.SetByPath("enabled", false) iNS.SetByPath("enabled", true) end,
        function(iNS)
            iNS.Helpers.RestoreAllDefaults()
            iNS.HideSkinPicker()      -- it is asked for again, over a preview of its own
        end,
    }) do
        local iNS, w = fresh()
        w.say("wts sampleware 5g")
        iNS.ToggleTestMode()
        changeAll(iNS)
        stop(iNS)
        assertFalse(iNS.IsTestMode(), "way " .. i)
        assertEqual(lines(iNS), "wts sampleware 5g")
        assertEqual(#iNS.Store.Mutes(), 0)
        assertEqual(dump(iNS.db.profile.tags), "{}")
    end
end)

test("demo: real chat goes on during test mode: hidden, filed and learned from for real, and not on the made-up board", function()
    local iNS, w = fresh()
    iNS.ToggleTestMode()
    local rows = iNS.Store.Count()
    iNS.Judge.SetTagChat("goods", "show")
    assertFalse(w.say("wts sampleware 5g"), "hidden by the player's own setting, not by the one changed in test mode")
    assertTrue(w.say("anyone seen the sample fish"), "no ad")
    assertEqual(iNS.Store.Count(), rows)
    assertFalse(has(lines(iNS), "sampleware"))
    local n = 0
    for _ in pairs(iNS.db.factionrealm.rows) do n = n + 1 end
    assertEqual(n, 2, "the real ones are saved")
    iNS.ToggleTestMode()
    assertEqual(lines(iNS), "wts sampleware 5g")
    assertEqual(iNS.Learn.Status().held, 1)
end)

test("demo: what another addon prints during test mode is filed for real too", function()
    local iNS, w, m = fresh()
    iNS.ToggleTestMode()
    m.__stack = "[Interface/AddOns/MockAddon/core.lua]:4: in function <x>"
    m.DEFAULT_CHAT_FRAME:AddMessage("MockAddon: a sample line")
    w.tick()
    assertFalse(has(lines(iNS), "MockAddon"))
    iNS.ToggleTestMode()
    assertTrue(has(lines(iNS), "MockAddon: a sample line"))
end)

test("demo: an unsaved rule and the search stay the player's, and those of test mode go with it", function()
    local iNS, _, m = fresh()
    iNS.Tabs.Open("rules")
    iNS.RulesTab.New({ name = "Mine" })
    iNS.Tabs.Select("board")
    iNS.Board.SetSearch("moss")
    iNS.ToggleTestMode()
    assertEqual(#iNS.Draft.News("rules"), 0)
    assertEqual(iNS.Board.Picked().search, "")
    assertTrue(#iNS.Board.Items() >= 10, "the board is drawn with the made-up ads")
    iNS.RulesTab.New({ name = "Not mine" })
    iNS.Board.SetSearch("cloth")
    m.__fireTimers()
    iNS.ToggleTestMode()
    assertEqual(#iNS.Draft.News("rules"), 1)
    assertEqual(iNS.Draft.News("rules")[1].item.name, "Mine")
    assertEqual(iNS.Board.Picked().search, "moss")
end)

test("demo: a question that is still open when test mode ends is taken back", function()
    local iNS, w = fresh()
    iNS.ToggleTestMode()
    iNS.ToggleTestMode()
    assertEqual(w.closed, "CHATSORTER_ASK")
end)

test("demo: learning switched off in test mode is switched off for real, as every setting is", function()
    local iNS, w = fresh()
    w.say("anyone seen the sample fish")
    iNS.ToggleTestMode()
    iNS.SetByPath("global.learn.on", false)
    assertEqual(#iNS.Learn.Suggestions(), 1, "the made-up one stays")
    iNS.ToggleTestMode()
    assertEqual(iNS.db.global.learn.on, false)
    assertEqual(iNS.Learn.Status().held, 0, "what was gathered is gone")
end)

test("demo: nobody made up is whispered, invited or looked up, and one line says so", function()
    local iNS, w, m = fresh()
    iNS.ToggleTestMode()
    local row = rowWith(iNS, "goods")
    for _, name in ipairs({ "Whisper", "Invite", "OpenCard" }) do
        m.__resetPrinted()
        iNS.Board[name](row)
        assertEqual(#m.__printed(), 1, name)
        assertTrue(has(printed(m), "made up"), printed(m))
    end
    assertEqual(#w.did, 0)
    iNS.ToggleTestMode()
    w.say("wts sampleware 5g")
    iNS.Board.Whisper(rowWith(iNS, "goods"))
    assertEqual(#w.did, 1, "a real one still is")
end)

test("demo: a toast of test mode says so, and a real one that comes during it does not", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("goods", true)
    iNS.ToggleTestMode()
    w.tick()
    local f = iNS.NotifyToast.instance:Frame()
    assertTrue(f and f:IsShown(), "a made-up wanted ad shows a toast")
    assertTrue(has(f.title:GetText(), "TEST"), f.title:GetText())
    iNS.NotifyToast.instance:Dismiss()
    w.say("wtb sampleware", "Mockreal")
    w.tick()
    assertTrue(has(f.line:GetText(), "wtb sampleware"), f.line:GetText())
    assertFalse(has(f.title:GetText(), "TEST"), f.title:GetText())
    -- its buttons mean the real ad
    f.whisper:GetScript("OnClick")(f.whisper)
    assertEqual(w.did[1], "whisper Mockreal-Samplerealm")
end)

test("demo: a toast of test mode does not outlive it", function()
    local iNS, w = fresh()
    iNS.ToggleTestMode()
    w.tick()
    assertTrue(iNS.NotifyToast.instance:Stats().shown)
    iNS.ToggleTestMode()
    assertFalse(iNS.NotifyToast.instance:Stats().shown)
end)

test("demo: /cs mute in test mode says that it does not last", function()
    local iNS, _, m = fresh()
    iNS.ToggleTestMode()
    m.__resetPrinted()
    iNS.Slash:OnSlash("mute Mocktyped")
    assertTrue(has(printed(m), "test mode"), printed(m))
    iNS.ToggleTestMode()
    assertEqual(#iNS.Store.Mutes(), 0)
end)

test("demo: the diagnostics report is about the player's own board", function()
    local iNS, w = fresh()
    w.say("wts sampleware 5g")
    iNS.ToggleTestMode()
    local out = {}
    for i, line in ipairs(iNS.DebugLog:BuildDiagnostics().lines) do out[i] = type(line) == "table" and dump(line) or line end
    local report = table.concat(out, "\n")
    assertTrue(has(report, "board: rows=1 "), report)
end)

test("demo: test mode shows every kind of row there is", function()
    local iNS, w = fresh()
    iNS.ToggleTestMode()
    local seen, now = {}, w.at
    for _, row in ipairs(iNS.Store.Query()) do
        seen.price = seen.price or row.price
        seen.often = seen.often or row.count > 1
        seen.old = seen.old or now - row.last > iNS.Board.OLD_S
        seen.addon = seen.addon or row.addon
        seen.link = seen.link or row.raw:find("|Hitem:2589:", 1, true)
        seen.sign = seen.sign or row.raw:find("{star}", 1, true)
        seen.long = seen.long or #row.raw > 150
        seen.two = seen.two or #row.tags > 1
        for key in pairs(row.channels) do seen.custom = seen.custom or key:sub(1, 1) == "#" end
    end
    for _, what in ipairs({ "price", "often", "old", "addon", "link", "sign", "long", "two", "custom" }) do
        assertTrue(seen[what], "a row with: " .. what)
    end
    assertTrue(#iNS.Store.Query({ tag = "junk" }) >= 1, "something blocked")
    assertEqual(#iNS.Store.Mutes(), 2, "somebody muted for good, and somebody for the session")
    for _, tag in ipairs(iNS.Rules.All("tags")) do assertTrue(rowWith(iNS, tag.id) ~= nil, "an ad for the tag " .. tag.id) end
    for _, kind in ipairs(iNS.Notify.KINDS) do assertTrue(iNS.Notify.Count(kind) >= 1, "a notification: " .. kind) end
end)

test("demo: test mode shows what the Rules tab can say", function()
    local iNS, w, m = fresh()
    iNS.Tabs.Open("rules")
    iNS.RulesTab.SetMessage("the player's own")
    w.tick()
    iNS.ToggleTestMode()
    iNS.Tabs.Select("rules")
    local pane = iNS.Window.Frame().panes.rules
    pane.list.frame:__setGeom(230, 1500)
    pane.list:Resize()
    local off, unsaved = 0, 0
    for _, row in ipairs(pane.list.rows) do
        if row.entry and row:IsShown() then
            if not row.square.fill:IsShown() then off = off + 1 end
            if row.state:GetText() == "not saved" then unsaved = unsaved + 1 end
        end
    end
    assertEqual(off .. " off, " .. unsaved .. " not saved", "1 off, 1 not saved")
    assertEqual(pane.suggest.text:GetText(), "1 suggestion to look at")
    local p = iNS.RulesTab.Page("edit")
    assertEqual(p.title:GetText(), iNS.Rules.Get("rules", "goods").name)
    assertEqual(p.tester.answer:GetText(), "This rule catches it.")
    m.__fireTimers()
    iNS.ToggleTestMode()
    assertEqual(iNS.RulesTab.Message(), "the player's own")
    for _, rule in ipairs(iNS.Rules.All("rules")) do assertTrue(rule.enabled and rule.shipped, rule.name) end
    assertFalse(iNS.Draft.IsChanged("rules", "enchanting"))
end)

test("demo: test mode shows offers, wanted ads and some with neither", function()
    local iNS = fresh()
    iNS.ToggleTestMode()
    local n = { offer = 0, want = 0, none = 0 }
    for _, row in ipairs(iNS.Store.Query()) do
        local side = row.side or "none"
        if not row.addon then n[side] = n[side] + 1 end
    end
    for side, count in pairs(n) do assertTrue(count >= 2, side .. ": " .. count) end
    -- and on the board: All, a tag for each side, and a blocked ad that All leaves out
    local all = iNS.Board.Counts().all
    iNS.Board.SetSide("offer")
    local offers = iNS.Board.Counts()
    assertTrue(offers.tags.goods >= 1 and offers.all < all)
    iNS.Board.SetSide("want")
    assertTrue(iNS.Board.Counts().tags.goods >= 1 and iNS.Board.Counts().all + offers.all < all)
    iNS.Board.SetSide(nil)
    iNS.Board.SetTag("junk")
    assertEqual(#iNS.Board.Items() .. " " .. iNS.Board.Counts().all, "1 " .. all)
end)

test("demo: the made-up ads have the tags the shipped rules give them, so Test on the board agrees", function()
    local iNS = fresh()
    iNS.ToggleTestMode()
    local n = 0
    for _, row in ipairs(iNS.Store.Query({ tag = "junk" })) do assertEqual(row.tags[1], "junk") end
    for _, row in ipairs(iNS.Store.Query()) do
        n = n + 1
        -- an addon's line is asked of the addon rules, for which a rule for them stands here
        local forAddons = row.addon and { name = "Sample", source = "addon", addons = { row.addon }, cond = { any = { { "nothing" } }, none = {} }, tags = {} } or nil
        assertEqual(table.concat(row.tags, ","), table.concat(iNS.Tester.Explain(row.raw, forAddons).tags, ","), row.raw)
    end
    assertTrue(n >= 10)
end)

test("demo: the people are the library's, and without it nobody has a name", function()
    local iNS = fresh()
    iNS.ToggleTestMode()
    for _, row in ipairs(iNS.Store.Query()) do
        assertTrue(row.addon ~= nil or row.sender:find("^Sample") ~= nil or row.sender:find("^Mock") ~= nil, tostring(row.sender))
    end
    -- red under: a made-up player's name written in a shipped file (preview-mode, Sample characters)
    for _, path in ipairs(T.loadedAddonFiles) do
        local f = assert(io.open(path, "rb"))
        local src = f:read("*a"):gsub("%-%-[^\n]*", "")
        f:close()
        for name in src:gmatch("[\"'](%u%l+)[\"'%-]") do
            assertFalse(name:find("^Sample%l") or name:find("^Mock%l"), path .. " names " .. name)
        end
        assertFalse(has(src, "Samplerealm") or has(src, "Mockrealm"), path)
    end
    local bare = fresh({ mock = function(m)
        local stub = m.LibStub
        m.LibStub = setmetatable({}, { __index = stub, __call = function(_, name, silent)
            if name == "LibKa0s-Sim-1.0" then return nil end
            return stub(name, silent)
        end })
    end })
    bare.ToggleTestMode()
    assertTrue(bare.Store.Count() >= 10, "the ads are there")
    for _, row in ipairs(bare.Store.Query()) do assertEqual(row.sender, nil) end
    bare.ToggleTestMode()
end)

test("demo: the tab that was open is back, and a tag's name that is half typed stays in its own world", function()
    local iNS, _, m = fresh()
    local picked
    m.ColorPickerFrame = { SetupColorPickerAndShow = function(_, info) picked = info end, GetColorRGB = function() return 0, 0, 0 end }
    iNS.Tabs.Open("tags")
    iNS.TagsTab.Open("goods")
    local edit = iNS.Window.Frame().panes.tags.edit
    local W = m.LibStub("LibKa0s-Widgets-1.0")
    local held = "Goods"                      -- the kit's edit box holds no text
    rawset(edit.name, "GetText", function() return held end)
    rawset(edit.name, "SetText", function(_, text) held = text end)
    local function typeIn(text)
        edit.name:SetText(text)
        edit.name:GetScript("OnTextChanged")(edit.name, true)
    end
    typeIn("Mine")                            -- and not saved yet
    iNS.ToggleTestMode()
    assertEqual(iNS.Tabs.Active(), "board")
    assertEqual(iNS.db.global.content.tags.goods, nil, "nobody saved it")
    iNS.Tabs.Select("tags")
    iNS.TagsTab.Open("goods")
    -- red under: an unsaved name kept by the tag's id alone
    assertEqual(edit.name:GetText(), "Goods")
    edit.color:GetScript("OnClick")(edit.color)
    typeIn("Not mine")
    iNS.ToggleTestMode()
    assertEqual(iNS.Tabs.Active(), "tags")
    assertEqual(iNS.TagsTab.OpenId(), "goods")
    assertEqual(edit.name:GetText() .. " " .. W.SaveBoxState(edit.name), "Mine unsaved")
    edit.name:GetScript("OnEnterPressed")(edit.name)
    picked.swatchFunc()      -- the picker is still open
    m.__fireTimers()
    assertEqual(dump(iNS.db.global.content.tags.goods), "{name=Mine}")
end)

test("demo: an error in the player's own world comes through, and the demo is on again after it", function()
    local iNS = fresh()
    iNS.ToggleTestMode()
    local n = iNS.Store.Count()
    local ok, err = pcall(iNS.World.Live, function() error("sample error", 0) end)
    assertFalse(ok)
    assertEqual(err, "sample error")
    assertEqual(iNS.Store.Count(), n)
    assertEqual(iNS.World.Kind(), "test")
    assertEqual(iNS.World.Live(function() return iNS.Store.Count() end), 0)
end)

-- ── the simulator ───────────────────────────────────────────────────────────────────────────

local function start(iNS)
    assertTrue(iNS.Sim:Start({ scenario = "chat" }), "started")
    local steps = {}
    for _, step in ipairs(iNS.Sim:Steps()) do steps[step.op] = step end
    return steps
end
-- Play every step up to and including `op`.
local function playTo(iNS, op)
    repeat
        local step = iNS.Sim:Step()
        assertTrue(step ~= nil, "a step before " .. op)
    until step.op == op
end

test("demo: sim_uses_real_path: made-up lines go through the listener, the rules and the board", function()
    local iNS, w = fresh()
    iNS.db.profile.watch.trade, iNS.db.profile.paused = false, true      -- the story does not hang on the player's settings
    iNS.Listen.Sync()
    local judged, heard = iNS.Judge.Message, 0
    iNS.Judge.Message = function(msg) heard = heard + 1 return judged(msg) end
    local steps = start(iNS)
    playTo(iNS, "ads")
    assertEqual(heard, 6, "each of three lines came by the event and by the filter")
    assertEqual(#iNS.Store.Query(), 3)
    assertEqual(steps.ads.detail, "3 said, 3 hidden from chat")
    assertEqual(rowWith(iNS, "crafting").side, "offer")
    assertEqual(iNS.Store.Query({ search = "copper" })[1].side, "want")
    iNS.Board.Refresh()
    assertEqual(iNS.Board.Counts().all, 3)
    iNS.Board.SetSide("want")
    assertEqual(#iNS.Board.Items(), 1, "one of the three is wanted")
    iNS.Board.SetSide(nil)
    playTo(iNS, "again")
    assertEqual(#iNS.Store.Query(), 3, "a repeat is no new row")
    playTo(iNS, "group")
    assertEqual(steps.group.detail, "2 said, 1 hidden from chat", "a group is shown once")
    playTo(iNS, "friend")
    assertEqual(steps.friend.detail, "1 said, 0 hidden from chat")
    local rows = #iNS.Store.Query()
    playTo(iNS, "junk")
    assertEqual(steps.junk.detail, "1 said, 1 hidden from chat")
    assertEqual(#iNS.Store.Query(), rows, "what is blocked is not listed")
    assertEqual(#iNS.Store.Query({ tag = "junk" }), 1)
    playTo(iNS, "wanted")
    assertEqual(iNS.Notify.Count("wanted"), 1)
    w.tick()
    local f = iNS.NotifyToast.instance:Frame()
    assertTrue(has(f.title:GetText(), "SIM"), f.title:GetText())
    playTo(iNS, "addon")
    assertEqual(iNS.Notify.Count("warning"), 1)
    assertEqual(iNS.Notify.Entries("addon")[1].n, 1, "the other one was taken out of chat")
    assertEqual(iNS.Notify.Count("addon"), 0, "and seen, with the board open")
    playTo(iNS, "mute")
    assertEqual(#iNS.Store.Mutes(), 1)
    assertEqual(iNS.Store.Mutes()[1].stopped, 1)
    iNS.Judge.Message = judged
    iNS.Sim:Stop()
end)

test("demo: the simulator produces a suggestion, from messages no rule matches", function()
    local iNS = fresh()
    iNS.db.global.learn.on = false
    local steps = start(iNS)
    playTo(iNS, "unknown")
    assertEqual(steps.unknown.detail:match(", (%d) hidden"), "0", "chat keeps what no rule matches")
    assertEqual(#iNS.Learn.Suggestions(), 0)
    playTo(iNS, "suggest")
    assertEqual(#iNS.Learn.Suggestions(), 1)
    assertEqual(iNS.Learn.Suggestions()[1].alsoCatches, 0)
    assertEqual(iNS.RuleText.Format(iNS.Learn.Suggestions()[1].cond), "moonmoss =wanted", "all of them want it")
    assertEqual(iNS.RuleText.Format(iNS.Demo.SUGGESTED), "moonmoss =wanted", "as test mode shows it")
    assertTrue(has(steps.suggest.detail, iNS.Learn.Suggestions()[1].name), steps.suggest.detail)
    assertTrue(iNS.Learn.Accept(iNS.Learn.Suggestions()[1].id) ~= nil, "and it can be taken")
    iNS.Sim:Stop()
    assertEqual(#iNS.Learn.Suggestions(), 0)
end)

test("demo: sim_leaves_no_rows: however it ends, everything is as it was", function()
    for name, stop in pairs({
        stop = function(iNS) iNS.Sim:Stop() end,
        combat = function(iNS) iNS.addon:OnEnterCombat() end,
        off = function(iNS) iNS.SetByPath("enabled", false) iNS.SetByPath("enabled", true) end,
    }) do
        local iNS, w = fresh()
        w.say("wts sampleware 5g", "Mockreal")
        w.say("anyone seen the sample fish", "Mockfish")
        iNS.Judge.SetTagChat("goods", "show")
        iNS.Window.Show()
        w.tick()
        local before = saved(iNS)
        start(iNS)
        for _ = 1, #iNS.Sim:Steps() do iNS.Sim:Step() w.tick() end
        changeAll(iNS)
        assertEqual(saved(iNS), before, name .. ": nothing is saved while it runs")
        stop(iNS)
        assertFalse(iNS.Sim:IsActive())
        w.tick()
        assertEqual(saved(iNS), before, name .. ": nor when it ends")
        assertEqual(lines(iNS), "wts sampleware 5g", name)
        assertEqual(#iNS.Store.Mutes(), 0, name)
        assertEqual(iNS.Notify.Total(), 0, name)
        assertEqual(iNS.Learn.Status().held, 1, name)
        assertEqual(#w.did, 0, name)
    end
end)

test("demo: a real friend's or stranger's line during the simulation is judged as ever", function()
    local iNS, w = fresh()
    start(iNS)
    assertFalse(w.say("wts sampleware 5g"))
    assertFalse(has(lines(iNS), "sampleware"))
    iNS.Sim:Stop()
    assertEqual(lines(iNS), "wts sampleware 5g")
end)

test("demo: the simulator can be started again, and test mode after it", function()
    local iNS = fresh()
    start(iNS)
    playTo(iNS, "suggest")
    iNS.Sim:Restart()
    assertEqual(iNS.Store.Count(), 0, "from an empty board")
    playTo(iNS, "ads")
    iNS.Sim:Stop()
    iNS.ToggleTestMode()
    assertTrue(iNS.IsTestMode())
    iNS.ToggleTestMode()
    assertEqual(iNS.Store.Count(), 0)
end)

test("demo: test mode has an ad in another script, which the filter catches", function()
    local iNS = fresh()
    iNS.SetByPath("languages.chinese", false)
    iNS.ToggleTestMode()
    assertEqual(iNS.World.Db().profile.languages.chinese, false, "with the player's own settings")
    local rows = iNS.Store.Query({ tag = iNS.Judge.LANGUAGE_TAG })
    assertEqual(#rows, 1)
    assertEqual(rows[1].script, "cyrillic")
    assertEqual(iNS.Tester.Explain(rows[1].raw).script, "cyrillic")
    assertEqual(iNS.Store.ScriptCounts().cyrillic, 1)
    iNS.ToggleTestMode()
    assertEqual(iNS.Store.Count(), 0)
end)
