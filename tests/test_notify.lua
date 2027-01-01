-- tests/test_notify.lua — modules/Notify.lua and what shows it: the dots on the minimap button, the list and the toast.
-- Every line, name and addon here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local KINDS = { "warning", "wanted", "addon", "suggestion" }

-- An enabled addon in a client with chat windows, three tags and three rules. `w.say` says a line in trade, `w.print` has an
-- addon print one, and `w.at` is the time.
local function fresh(opts)
    opts = opts or {}
    local w = { at = 1000000, line = 0, combat = false, instance = false, sounds = 0, ids = {} }
    local iNS, m = T.newAddon({ mock = function(m)
        Chat.install(m)
        m.GetServerTime = function() return w.at end
        m.GetTime = function() return w.at end
        m.UnitGUID = function() return "Player-1-00000001" end
        m.InCombatLockdown = function() return w.combat end
        m.IsInInstance = function() return w.instance end
        m.SOUNDKIT = { TELL_MESSAGE = 3081 }
        m.PlaySound = function(id) w.sounds = w.sounds + 1 w.ids[#w.ids + 1] = id end
        m.ChatFrameUtil.SendTell = function(name) w.tell = name return true end
        -- the kit's frames neither tell of their hiding nor keep where they were put
        local create = m.CreateFrame
        m.CreateFrame = function(...)
            local f = create(...)
            local hide = f.Hide
            rawset(f, "Hide", function(self)
                local was, fn = self:IsShown(), self:GetScript("OnHide")
                hide(self)
                if was and fn then fn(self) end
                return self
            end)
            rawset(f, "SetPoint", function(self, ...) self.__at = { ... } end)
            return f
        end
        if opts.mock then opts.mock(m) end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
                 { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "hide" },
                 { id = "scam", name = "Scam", color = "ff0000", order = 3, chat = "block" },
                 { id = "addons", name = "Addons", color = "8899aa", order = 4, chat = "hide" } },
        lists = {},
        rules = { { id = "ware", name = "Ware rule", when = "sampleware", tags = { "ware" } },
                  { id = "gem", name = "Gem rule", when = "moongem", tags = { "gem" } },
                  { id = "scam", name = "Scam rule", when = "cheapgold", tags = { "scam" } },
                  { id = "printed", name = "Addon rule", source = "addon", tags = { "addons" } } },
    }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    if opts.before then opts.before(iNS) end
    iNS.addon:OnEnable()
    function w.say(text, sender, guid)
        w.line = w.line + 1
        m.__fire("CHAT_MSG_CHANNEL", text, (sender or "Mocka") .. "-Samplerealm", "", "2. Trade - Sampletown", "", "", 2, 2,
            "Trade - Sampletown", 0, w.line, guid or "Player-1-0000000A", 0, false)
    end
    function w.print(folder, text)
        m.__stack = "[Interface/AddOns/" .. folder .. "/core.lua]:4: in function <x>"
        m.DEFAULT_CHAT_FRAME:AddMessage(text)
    end
    function w.tick() m.__fireTimers() end
    return iNS, w, m
end

local function click(b, button)
    assertTrue(b:IsShown(), "it can be seen")
    assertTrue(b:IsEnabled() ~= false, "and takes a click")
    b:GetScript("OnClick")(b, button or "LeftButton")
end
local function counts(iNS)
    local out = {}
    for i, kind in ipairs(KINDS) do out[i] = iNS.Notify.Count(kind) end
    return table.concat(out, " ")
end
-- The dots on show with their numbers, from left to right in KINDS' order.
local function dots(iNS)
    local out = {}
    for _, kind in ipairs(KINDS) do
        local dot = iNS.NotifyDots.Dot(kind)
        if dot and dot:IsShown() then out[#out + 1] = kind .. "=" .. dot.text:GetText() end
    end
    return table.concat(out, " ")
end
-- The words of the lines the list shows, in order.
local function listed(iNS)
    local out = {}
    for _, line in ipairs(iNS.NotifyList.Lines()) do out[#out + 1] = line.text:GetText() end
    return table.concat(out, " | ")
end
local function lineWith(iNS, words)
    for _, line in ipairs(iNS.NotifyList.Lines()) do
        if line.text:GetText():find(words, 1, true) then return line end
    end
    error("no line with " .. words .. " in: " .. listed(iNS))
end
local function toast(iNS) return iNS.NotifyToast.instance:Stats() end

test("notify_counts_by_kind", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    assertEqual(counts(iNS), "0 0 0 0")
    w.say("sampleware 2g")
    w.say("other sampleware 3g", "Mockb")
    w.say("moongem 2g", "Mockc")           -- a tag without an alert
    w.say("good morning", "Mockd")
    w.print("MockTalker", "report ready")
    w.print("MockTalker", "report ready again")
    w.print("MockSpeaker", "hello")
    w.print("MockSpeaker", "could not load its data")
    w.tick()
    -- what looks like an error is a warning, and not counted under Addon messages as well
    assertEqual(counts(iNS), "1 2 3 0")
    assertEqual(iNS.Notify.Total(), 6)
    iNS.bus:SendMessage(iNS.MSG.RULE_STOPPED, "ware")
    assertEqual(counts(iNS), "2 2 3 0")
    -- the same trouble again is still one
    w.print("MockSpeaker", "could not load its data")
    iNS.bus:SendMessage(iNS.MSG.RULE_STOPPED, "ware")
    w.tick()
    assertEqual(counts(iNS), "2 2 3 0")
    assertEqual(#iNS.Notify.Entries("addon"), 2, "one line for each addon")
end)

test("notify: while hiding is off, an addon's error is a warning and its other lines are nothing", function()
    local iNS, w = fresh()
    iNS.Constants.HIDE_ADDON_LINES = false
    w.print("MockTalker", "report ready")
    w.print("MockTalker", "core.lua:12: attempt to index a nil value")
    w.tick()
    assertEqual(counts(iNS), "1 0 0 0", "nothing went out of chat")
end)

test("notify: what looks like an error", function()
    local iNS = fresh()
    for _, raw in ipairs({ "Error: no data", "|cffff0000Failed|r to load", "could not load its data", "couldn't open it",
        "MockTalker/core.lua:12: bad argument", "attempt to call a nil value", "3 errors found", "unable to read the file",
        "10 errors" }) do
        assertTrue(iNS.Notify.LooksLikeError(raw), raw)
    end
    for _, raw in ipairs({ "loaded, type /mock for help", "no errors found", "done, 0 errors", "finished without errors",
        "terrorfiend slain", "version 1.2: 12 new", "" }) do
        assertFalse(iNS.Notify.LooksLikeError(raw), raw)
    end
end)

test("notify: a rule can have an alert, on this profile, and a blocked ad alerts only through what blocks it", function()
    local iNS, w = fresh()
    assertFalse(iNS.Judge.RuleAlert("gem"))
    assertTrue(iNS.Judge.SetRuleAlert("gem", true))
    assertFalse(iNS.Judge.SetRuleAlert("nothing", true))
    w.say("moongem 2g")
    assertEqual(counts(iNS), "0 1 0 0")
    assertEqual(iNS.Notify.Entries("wanted")[1].rule, "gem")
    w.say("moongem cheapgold", "Mockb")
    assertEqual(counts(iNS), "0 1 0 0", "a gold seller does not get in by naming a gem")
    iNS.Judge.SetTagAlert("scam", true)
    w.say("more cheapgold", "Mockc")
    assertEqual(counts(iNS), "0 2 0 0", "asked for")
    iNS.Judge.SetRuleAlert("gem", false)
    assertEqual(next(iNS.db.profile.rules), nil, "nothing is left of it")
    -- a rule of the player's own that is removed takes its alert with it on every profile
    local id = iNS.Rules.Save("rules", { name = "Mine", when = nil, cond = { any = { { "sunpie" } } }, tags = { "gem" } })
    iNS.Judge.SetRuleAlert(id, true)
    iNS.Rules.Remove("rules", id)
    assertEqual(next(iNS.db.profile.rules), nil)
end)

test("notify: my own ads and muted players never alert", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g", "Me", "Player-1-00000001")
    iNS.Store.Mute("Mocka-Samplerealm")
    w.say("sampleware 2g")
    assertEqual(counts(iNS), "0 0 0 0")
end)

test("notify: a player who is muted is off the list", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.tick()
    assertEqual(dots(iNS), "wanted=1")
    iNS.Store.Mute("Mocka-Samplerealm")
    w.tick()
    assertEqual(dots(iNS), "")
    assertEqual(#iNS.Notify.Entries("wanted"), 0)
end)

test("notify_seen_clears_dot", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    iNS.Notify.Raise("addon", { key = "MockTalker", addon = "MockTalker", n = 3 })
    w.tick()
    assertEqual(dots(iNS), "wanted=1 addon=3")
    iNS.Notify.Seen("wanted")
    assertEqual(dots(iNS), "addon=3", "its own dot only")
    assertEqual(#iNS.Notify.Entries("wanted"), 1, "the line stays in the list")
    click(iNS.NotifyDots.Dot("addon"))
    assertEqual(dots(iNS), "", "the open list shows every kind")
    assertTrue(iNS.NotifyList.IsShown())
    -- one more of the same addon counts from new
    iNS.NotifyList.Hide()
    iNS.Notify.Raise("addon", { key = "MockTalker", addon = "MockTalker", n = 2 })
    w.tick()
    assertEqual(dots(iNS), "addon=2")
end)

test("notify_four_dots", function()
    local iNS, w = fresh()
    assertEqual(dots(iNS), "", "none while there is nothing")
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    iNS.Notify.Raise("wanted", { key = "a", text = "Sample" })
    iNS.Notify.Raise("addon", { key = "a", addon = "MockTalker", n = 7 })
    iNS.Notify.Raise("suggestion", { key = "a", text = "Sample" })
    assertEqual(dots(iNS), "", "nothing is drawn from inside the chat code")
    w.tick()
    assertEqual(dots(iNS), "warning=1 wanted=1 addon=7 suggestion=1")
    local button = iNS.NotifyDots.Button()
    local places = {}
    for _, kind in ipairs(KINDS) do
        local dot = iNS.NotifyDots.Dot(kind)
        assertEqual(dot:GetParent(), button)
        assertTrue(dot:GetFrameLevel() > button:GetFrameLevel(), "over the button")
        local at = dot.__at[4] .. "," .. dot.__at[5]
        assertFalse(places[at], "no two in one place")
        places[at] = true
    end
    -- the kind's color, which the player can change
    iNS.db.profile.notify.warningColor = { 1, 1, 1, 1 }
    iNS.Notify.Sync()
    local r, g, b = iNS.Notify.Color("warning")
    assertEqual(r + g + b, 3)
    iNS.Notify.Raise("addon", { key = "b", addon = "MockSpeaker", n = 200 })
    w.tick()
    assertEqual(iNS.NotifyDots.Dot("addon").text:GetText(), "99+", "a number that fits")
end)

test("notify_kind_off", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.tick()
    iNS.db.profile.notify.wanted = false
    iNS.Notify.Sync()
    assertEqual(dots(iNS), "", "what there was goes")
    w.say("other sampleware", "Mockb")
    assertFalse(iNS.Notify.Raise("wanted", { key = "a", text = "Sample" }))
    w.tick()
    assertEqual(counts(iNS), "0 0 0 0")
    assertEqual(toast(iNS).waiting, 0)
    assertTrue(iNS.Notify.Raise("warning", { key = "a", text = "Sample" }), "the others go on")
end)

test("notify: a kind switched off while something else is on is empty when the player's own is back", function()
    for _, how in ipairs({ "test", "sim", "off" }) do
        local iNS, w = fresh()
        iNS.Notify.Raise("addon", { key = "a", addon = "MockTalker", n = 7 })
        iNS.Notify.Raise("warning", { key = "b", text = "Sample" })
        w.tick()
        if how == "off" then iNS.SetByPath("enabled", false) else iNS.World.Enter(how) end
        iNS.SetByPath("notify.addon", false)
        if how == "off" then iNS.SetByPath("enabled", true) else iNS.World.Leave() end
        w.tick()
        assertEqual(counts(iNS), "1 0 0 0", how)
        assertEqual(dots(iNS), "warning=1", how)
    end
end)

test("notify_wanted_once_per_30_min", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    local function at(minutes)
        w.at = 1000000 + minutes * 60
        w.say("sampleware 2g")
        local n = iNS.Notify.Count("wanted")
        iNS.Notify.Seen("wanted")
        return n
    end
    assertEqual(at(0), 1)
    assertEqual(at(10), 0)
    assertEqual(at(29), 0)
    assertEqual(at(31), 1, "half an hour since it alerted, however often it was said")
    assertEqual(at(32), 0)
    w.say("moongem sampleware 9g", "Mockb")
    assertEqual(iNS.Notify.Count("wanted"), 1, "another player's ad is another row")
end)

test("notify_toast_waits_for_combat", function()
    local iNS, w, m = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    m.__fire("PLAYER_REGEN_DISABLED")      -- the client's own answer still says no at this event
    w.say("sampleware 2g")
    w.tick()
    assertFalse(toast(iNS).shown)
    assertEqual(toast(iNS).waiting, 1)
    assertEqual(dots(iNS), "wanted=1", "the dot does not wait")
    m.__fire("PLAYER_REGEN_ENABLED")
    assertTrue(toast(iNS).shown)
    iNS.NotifyToast.instance:Clear()
    -- the same in an instance
    w.instance = true
    m.__fire("PLAYER_ENTERING_WORLD")
    w.say("sampleware 9g", "Mockb")
    w.tick()
    assertFalse(toast(iNS).shown)
    m.__fire("PLAYER_REGEN_DISABLED")
    m.__fire("PLAYER_REGEN_ENABLED")
    assertFalse(toast(iNS).shown, "out of combat, and still in the instance")
    -- an ad that went away meanwhile has no toast
    w.say("sampleware 5g", "Mockc")
    w.tick()
    iNS.Store.Mute("Mockb-Samplerealm")
    w.instance = false
    m.__fire("PLAYER_ENTERING_WORLD")
    assertTrue(toast(iNS).shown)
    assertTrue(iNS.NotifyToast.instance:Frame().line:GetText():find("Mockc", 1, true) ~= nil)
    assertEqual(toast(iNS).waiting, 0)
end)

test("notify: the toast goes when its player is muted, and the next one comes", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.say("sampleware 9g", "Mockb")
    w.tick()
    local function line() return toast(iNS).shown and iNS.NotifyToast.instance:Frame().line:GetText() or "none" end
    assertTrue(line():find("^Mocka:") ~= nil, line())
    iNS.Store.Mute("Mockc-Samplerealm")
    assertTrue(line():find("^Mocka:") ~= nil, "someone else's mute leaves it")
    -- red under: a mute that is looked at only when a toast is drawn
    iNS.Store.Mute("Mocka-Samplerealm")
    assertTrue(line():find("^Mockb:") ~= nil, line())
    iNS.Store.Mute("Mockb-Samplerealm")
    assertEqual(line(), "none")
    -- an ad that is taken off the board goes too, since the buttons would do nothing. red under: only a mute that is looked at
    w.say("sampleware 5g", "Mockd")
    w.tick()
    assertTrue(line():find("^Mockd:") ~= nil, line())
    iNS.Store.Prune(iNS.Compat.ServerTime() + 30 * 86400)
    assertEqual(line(), "none")
    -- also one that makes room for a new ad on a full board
    w.say("sampleware 6g", "Mocke")
    w.tick()
    assertTrue(line():find("^Mocke:") ~= nil, line())
    iNS.Store.MAX_ROWS = 1
    iNS.Store.File({ kind = "chat", channel = "trade", sender = "Mockf-Samplerealm", raw = "gold ware" }, iNS.Clean.Text("gold ware"), { "ware" },
        iNS.Compat.ServerTime())
    assertEqual(line(), "none")
end)

test("notify: the toast's words, buttons and sound", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.tick()
    local f = iNS.NotifyToast.instance:Frame()
    assertEqual(f.title:GetText(), "Ware")
    assertTrue(f.line:GetText():find("^Mocka: sampleware 2g") ~= nil, f.line:GetText())
    assertEqual(w.sounds, 0, "off by default")
    click(f.whisper)
    assertEqual(w.tell, "Mocka-Samplerealm")
    assertFalse(toast(iNS).shown)
    iNS.db.profile.notify.sound = true
    w.say("sampleware 9g", "Mockb")
    w.tick()
    assertEqual(w.ids[1], 3081)
    assertEqual(w.sounds, 1)
    click(iNS.NotifyToast.instance:Frame().open)
    assertTrue(iNS.Window.IsShown())
    assertEqual(iNS.Store.Get(iNS.Board.Picked().row).sender, "Mockb-Samplerealm")
    -- a sound without a toast, and it waits for nobody: in combat there is none
    iNS.db.profile.notify.toast = false
    w.say("sampleware 5g", "Mockc")
    w.tick()
    assertFalse(toast(iNS).shown)
    assertEqual(w.sounds, 2)
    -- no toast for the other kinds
    iNS.db.profile.notify.toast = true
    iNS.Notify.Raise("suggestion", { key = "a", text = "Sample" })
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    w.tick()
    assertFalse(toast(iNS).shown)
    assertEqual(w.sounds, 2)
end)

test("notify_dots_follow_hidden_button", function()
    local iNS, w = fresh()
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    w.tick()
    local dot = iNS.NotifyDots.Dot("warning")
    -- a frame is on the screen with its parent only; the kit's IsVisible leaves the parent out
    local function visible() return dot:IsShown() and dot:GetParent() == iNS.NotifyDots.Button() and dot:GetParent():IsShown() end
    assertTrue(visible())
    iNS.SetByPath(iNS.Constants.MINIMAP_PATH, false)
    assertFalse(visible(), "gone with the button")
    iNS.NotifyList.Show()
    assertTrue(iNS.NotifyList.IsShown(), "the list opens without the button too")
    iNS.NotifyList.Hide()
    iNS.Notify.Raise("warning", { key = "b", text = "Sample" })
    w.tick()
    iNS.SetByPath(iNS.Constants.MINIMAP_PATH, true)
    assertTrue(visible())
end)

test("notify: the button itself is not touched", function()
    local iNS, w = fresh()
    local button = iNS.NotifyDots.Button()
    local before = {}
    for key, value in pairs(button) do before[key] = value end
    local scripts = {}
    for key, value in pairs(rawget(button, "__scripts") or {}) do scripts[key] = value end
    for _, kind in ipairs(KINDS) do iNS.Notify.Raise(kind, { key = "a", text = "Sample", n = 1 }) end
    w.tick()
    for key, value in pairs(button) do
        if key:sub(1, 2) ~= "__" then assertEqual(before[key], value, "a field was written: " .. key) end
    end
    for key, value in pairs(rawget(button, "__scripts") or {}) do assertEqual(scripts[key], value, key) end
end)

test("notify_menu_and_slash_open_list", function()
    local iNS, w, m = fresh()
    iNS.Slash:OnSlash("alerts")
    assertTrue(iNS.NotifyList.IsShown())
    assertTrue(iNS.NotifyList.Frame().empty:IsShown(), "it says that there is nothing")
    iNS.NotifyList.Hide()
    local found
    local root = {}
    local function row() return { SetEnabled = function() end } end
    function root.CreateTitle() return row() end
    function root.CreateCheckbox() return row() end
    function root.CreateButton(_, label, fn)
        if label == "Notifications" then found = fn end
        return row()
    end
    m.MenuUtil = { CreateContextMenu = function(owner, gen) gen(owner, root) end }
    iNS.Launcher:Object().OnClick(nil, "RightButton")
    found()
    assertTrue(iNS.NotifyList.IsShown())
    iNS.NotifyList.Hide()
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    w.tick()
    click(iNS.NotifyDots.Dot("warning"))
    assertTrue(iNS.NotifyList.IsShown(), "and so does a dot")
end)

test("notify: the list, group by group, and where its lines lead", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    for i = 1, 6 do w.say("sampleware " .. i .. "g", "Mock" .. string.char(96 + i)) end
    w.print("MockTalker", "report ready")
    w.print("MockSpeaker", "could not load its data")
    iNS.bus:SendMessage(iNS.MSG.RULE_STOPPED, "gem")
    w.tick()
    iNS.NotifyList.Show()
    local lines = iNS.NotifyList.Lines()
    assertTrue(lineWith(iNS, "Mockf: sampleware 6g") ~= nil, "the newest is there")
    assertFalse(listed(iNS):find("Mocka", 1, true) ~= nil, "the oldest has no room")
    click(lineWith(iNS, "2 more"))
    assertTrue(listed(iNS):find("Mocka", 1, true) ~= nil, "until it is asked for")
    assertTrue(#iNS.NotifyList.Lines() > #lines - 1)
    click(lineWith(iNS, "Mockb: sampleware 2g"))
    assertFalse(iNS.NotifyList.IsShown())
    assertTrue(iNS.Window.IsShown())
    assertEqual(iNS.Store.Get(iNS.Board.Picked().row).raw, "sampleware 2g")
    iNS.NotifyList.Show()
    click(lineWith(iNS, "MockSpeaker: could not load"))
    assertEqual(iNS.Store.Get(iNS.Board.Picked().row).addon, "MockSpeaker")
    iNS.NotifyList.Show()
    click(lineWith(iNS, "MockTalker"))
    assertEqual(#iNS.Board.Items(), 1, "this addon's lines")
    assertEqual(iNS.Board.Items()[1].addon, "MockTalker")
    iNS.NotifyList.Show()
    click(lineWith(iNS, "Gem rule"))
    assertEqual(iNS.Tabs.Active(), "rules")
    assertEqual(iNS.RulesTab.Current().item.id, "gem")
    iNS.NotifyList.Show()
    click(iNS.NotifyList.Frame().clear)
    assertEqual(#iNS.NotifyList.Lines(), 0)
    assertEqual(iNS.Notify.Total(), 0)
end)

test("notify: a line that said how many more there are takes a click again when it is an entry's", function()
    local iNS, w = fresh()
    for i = 1, 14 do iNS.Notify.Raise("warning", { key = "w" .. i, text = "Sample " .. i }) end
    w.tick()
    iNS.NotifyList.Show()
    click(lineWith(iNS, "10 more"))
    assertFalse(lineWith(iNS, "2 more"):IsEnabled(), "there is no more to show than that")
    -- the group shrinks while the list is open
    iNS.Notify.Clear()
    for i = 1, 13 do iNS.Notify.Raise("warning", { key = "w" .. i, text = "Sample " .. i }) end
    w.tick()
    assertEqual(#iNS.NotifyList.Lines(), 13)
    for _, line in ipairs(iNS.NotifyList.Lines()) do assertTrue(line:IsEnabled(), line.text:GetText()) end
    click(iNS.NotifyList.Lines()[13])
    assertFalse(iNS.NotifyList.IsShown())
end)

test("notify: a blocked ad and one under other filters are found from the list", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("scam", true)
    w.say("sample cheapgold")
    iNS.Window.Show()
    iNS.Board.SetSearch("something else")
    iNS.Tabs.Select("rules")
    iNS.NotifyList.Show()
    click(lineWith(iNS, "sample cheapgold"))
    assertEqual(iNS.Tabs.Active(), "board")
    assertEqual(#iNS.Board.Items(), 1)
    assertEqual(iNS.Board.Items()[1].id, iNS.Board.Picked().row)
end)

test("notify: the list goes at a press outside it, not at one on it", function()
    local iNS, w, m = fresh()
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    w.tick()
    iNS.NotifyList.Show()
    local f, over = iNS.NotifyList.Frame(), true
    rawset(f, "IsMouseOver", function() return over end)
    -- what comes in while it is open is on it, and leaves no dot
    iNS.Notify.Raise("warning", { key = "b", text = "Second" })
    w.tick()
    assertEqual(listed(iNS), "Second | Sample")
    assertEqual(dots(iNS), "")
    m.__fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assertTrue(iNS.NotifyList.IsShown(), "its own click has still to come")
    over = false
    m.__fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assertFalse(iNS.NotifyList.IsShown())
    for _, r in ipairs(m.__registrations()) do
        assertFalse(r.event == "GLOBAL_MOUSE_DOWN" and r.target == f, "nothing listens while it is closed")
    end
    local escapes = {}
    for _, name in ipairs(m.UISpecialFrames) do escapes[name] = true end
    assertTrue(escapes[iNS.NotifyList.NAME], "Escape closes it")
end)

test("notify: a new suggestion raises, any other change does not, and its line opens the page", function()
    local iNS, w = fresh()
    iNS.bus:SendMessage(iNS.MSG.SUGGESTIONS_CHANGED)
    w.tick()
    assertEqual(counts(iNS), "0 0 0 0")
    local open = { { id = 4, name = "Sunpie", cond = { any = { { "sunpie" } } }, newTag = "Sunpie", alsoCatches = 0, caught = 5, players = 3, examples = {} } }
    iNS.Learn.Suggestions = function() return open end
    iNS.bus:SendMessage(iNS.MSG.SUGGESTIONS_CHANGED, 4)
    w.tick()
    assertEqual(dots(iNS), "suggestion=1")
    assertEqual(w.sounds, 0)
    iNS.RulesTab.SetPage("suggest")        -- the page was open, and the list must not close it
    iNS.NotifyList.Show()
    click(lineWith(iNS, "Sunpie"))
    assertEqual(iNS.Tabs.Active(), "rules")
    assertTrue(iNS.RulesTab.Page("suggest").frame:IsShown())
    -- seen where it is, without the list
    iNS.Window.Hide()
    iNS.bus:SendMessage(iNS.MSG.SUGGESTIONS_CHANGED, 4)
    w.tick()
    assertEqual(counts(iNS), "0 0 0 1")
    iNS.RulesTab.OpenPage("suggest")
    assertEqual(counts(iNS), "0 0 0 0")
    -- answered: gone from the list
    open = {}
    iNS.bus:SendMessage(iNS.MSG.SUGGESTIONS_CHANGED)
    w.tick()
    assertEqual(#iNS.Notify.Entries("suggestion"), 0)
end)

test("notify: the broker shows the total, and its tooltip the kinds", function()
    local iNS, w, m = fresh()
    local object = iNS.Launcher:Object()
    assertEqual(object.text, nil)
    iNS.Notify.Raise("warning", { key = "a", text = "Sample" })
    iNS.Notify.Raise("addon", { key = "a", addon = "MockTalker", n = 7 })
    w.tick()
    assertEqual(object.text, "8")
    assertEqual(object.type, "launcher")
    local lines = {}
    local tt = m.CreateFrame("GameTooltip")
    rawset(tt, "AddLine", function(_, text) lines[#lines + 1] = text end)
    object.OnTooltipShow(tt)
    local all = table.concat(lines, "|")
    assertTrue(all:find("Warnings: 1|Addon messages: 7", 1, true) ~= nil, all)
    iNS.Notify.Clear()
    assertEqual(object.text, nil)
end)

test("notify: off, nothing is raised or shown, and on again what there was is back", function()
    local iNS, w, m = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.tick()
    iNS.NotifyList.Show()
    iNS.Notify.Raise("addon", { key = "a", addon = "MockTalker", n = 7 })
    iNS.SetByPath("enabled", false)
    assertFalse(iNS.NotifyList.IsShown())
    assertEqual(dots(iNS), "")
    assertFalse(toast(iNS).shown)
    assertEqual(iNS.Launcher:Object().text, nil)
    assertFalse(iNS.Notify.Raise("warning", { key = "a", text = "Sample" }))
    assertEqual(#m.__timers(), 0)
    iNS.SetByPath("enabled", true)
    w.tick()
    assertEqual(dots(iNS), "addon=7")
end)

test("notify: another profile has its own switches", function()
    local iNS, w = fresh()
    iNS.Notify.Raise("addon", { key = "a", addon = "MockTalker", n = 7 })
    w.tick()
    iNS.db:SetProfile("Second")
    iNS.HideSkinPicker()
    iNS.db.profile.notify.addon = false
    iNS.Notify.Sync()
    assertEqual(dots(iNS), "")
end)

test("notify: without the library nothing shows and nothing raises", function()
    local iNS = dofile("tests/degraded_env.lua")()
    iNS.addon:OnInitialize()
    iNS.addon:OnEnable()
    assertTrue(iNS.Notify.Raise("warning", { key = "a", text = "Sample" }))
    iNS.Notify.Sync()
    assertEqual(iNS.NotifyDots.Button(), nil)
    iNS.NotifyList.Show()
    assertTrue(iNS.NotifyList.IsShown())
    assertFalse(iNS.NotifyToast.instance:Show({}))
end)

test("notify: addon messages are seen on the board, as new ads are", function()
    local iNS, w = fresh()
    local function raise(key, n) iNS.Notify.Raise("addon", { key = key, addon = key, n = n }) w.tick() end
    iNS.Window.Hide()
    raise("MockTalker", 3)
    iNS.Notify.Raise("warning", { key = "x", text = "sample" })
    w.tick()
    assertEqual(dots(iNS), "warning=1 addon=3")
    iNS.Tabs.Open("board")
    assertEqual(dots(iNS), "warning=1", "a warning stays until its own list is opened")
    assertEqual(#iNS.Notify.Entries("addon"), 1, "its line stays in the list")
    -- one that is printed while the board is before the player
    w.print("MockTalker", "sample four")
    w.tick()
    assertEqual(iNS.Notify.Count("addon"), 0)
    assertEqual(iNS.Notify.Entries("addon")[1].n, 4, "and it is in the list")
    iNS.Window.Hide()
    w.print("MockTalker", "sample five")
    w.tick()
    assertEqual(iNS.Notify.Count("addon"), 1, "it counts again once the board is gone")
end)

test("notify: a board opened on one tag leaves the addon messages new, and listing them is seeing them", function()
    local iNS, w = fresh()
    iNS.Window.Hide()
    w.print("MockTalker", "sample one")
    w.print("MockSpeaker", "sample two")
    w.tick()
    assertEqual(iNS.Notify.Count("addon"), 2)
    iNS.Board.OpenTag("gem")
    assertEqual(iNS.Notify.Count("addon"), 2)
    iNS.Board.ShowAddon("MockTalker")
    assertEqual(iNS.Notify.Count("addon"), 1, "only the addon that is listed")
    iNS.Board.SetSearch("")
    assertEqual(iNS.Notify.Count("addon"), 0)
end)

test("notify: test mode's addon messages stay new with its board open", function()
    local iNS = fresh()
    iNS.ToggleTestMode()
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Notify.Count("addon"), 3)
    iNS.ToggleTestMode()
end)
