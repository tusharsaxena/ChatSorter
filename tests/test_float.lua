-- tests/test_float.lua — the floating ring, ticker and tag stack: what counts as new (modules/Fresh.lua), when each is on the
-- screen, its clicks, place, size and colors (modules/Float.lua), and what each one shows. Every line and name is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local Chat = dofile("tests/chat_client.lua")

local TAGS = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
               { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "hide" },
               { id = "scam", name = "Scam", color = "ff0000", order = 3, chat = "block" },
               { id = "addons", name = "Addons", color = "8899aa", order = 4, chat = "hide" } }
local RULES = { { id = "ware", name = "Ware rule", when = "sampleware", tags = { "ware" } },
                { id = "gem", name = "Gem rule", when = "moongem", tags = { "gem" } },
                { id = "scam", name = "Scam rule", when = "cheapgold", tags = { "scam" } } }

-- An enabled addon with three rules, in a client whose clock is `w.at`, the frame after the login done unless `opts.login`. `w.say` says a line in
-- trade, `w.tick` lets every timer that waits run once, `w.waves` counts what was set moving. The ring and the ticker stand apart unless `opts.joined`.
local function fresh(opts)
    opts = opts or {}
    local w = { at = 1000000, line = 0, instance = false, waves = 0 }
    local iNS, m = T.newAddon({ mock = function(m)
        Chat.install(m)
        m.GetServerTime = function() return w.at end
        m.GetTime = function() return w.at end
        m.UnitGUID = function() return "Player-1-00000001" end
        m.InCombatLockdown = function() return w.combat == true end
        m.IsInInstance = function() return w.instance end
        local create = m.CreateFrame
        m.CreateFrame = function(...)
            local f = create(...)
            rawset(f, "SetPoint", function(self, ...) self.__at = { ... } end)
            rawset(f, "SetScale", function(self, s) self.__scale = s end)
            rawset(f, "GetScale", function(self) return self.__scale or 1 end)
            rawset(f, "SetSize", function(self, width, height) self.__high = height self.__wide = width end)
            return f
        end
        if opts.mock then opts.mock(m, w) end
    end })
    local play = iNS.Motion.Play
    iNS.Motion.Play = function(...)
        w.waves = w.waves + 1
        return play(...)
    end
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = { tags = TAGS, lists = {}, rules = RULES }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.db.global.welcomed = true
    if not opts.joined then iNS.db.profile.float.join = false end
    if opts.before then opts.before(iNS) end
    iNS.addon:OnEnable()
    if not opts.login then iNS.Float.Sync() end
    w.m = m
    function w.say(text, sender, guid)
        w.line = w.line + 1
        m.__fire("CHAT_MSG_CHANNEL", text, (sender or "Mocka") .. "-Samplerealm", "", "2. Trade - Sampletown", "", "", 2, 2,
            "Trade - Sampletown", 0, w.line, guid or "Player-1-0000000A", 0, false)
    end
    function w.tick() m.__fireTimers() end
    function w.fight(on)
        w.combat = on
        m.__fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    end
    return iNS, w, m
end

local function set(iNS, path, value) assertEqual(iNS.SetByPath("float." .. path, value), true, path) end
local function onShow(iNS)
    local out = {}
    for _, key in ipairs(iNS.Float.KEYS) do if iNS.Float.IsShown(key) then out[#out + 1] = key end end
    return table.concat(out, " ")
end
local function click(f, button) f:GetScript("OnClick")(f, button or "LeftButton") end
local function counts(iNS, order)
    local out = {}
    for i, e in ipairs(iNS.Fresh.Tags(order)) do out[i] = e.tag.id .. "=" .. e.n end
    return iNS.Fresh.Count() .. ": " .. table.concat(out, " ")
end
local function stackLines(iNS)
    local out = {}
    for _, line in ipairs(iNS.Float.Frame("stack").lines) do
        if line:IsShown() then out[#out + 1] = line.name:GetText() .. "=" .. line.count:GetText() end
    end
    return table.concat(out, " ")
end
local function shares(iNS)
    local out, at = {}, {}
    for _, tag in ipairs(iNS.Fresh.Shares()) do
        if not at[tag.id] then
            out[#out + 1] = { id = tag.id, n = 0 }
            at[tag.id] = #out
        end
        -- red under: a tag's parts in two places
        assertEqual(at[tag.id], #out, "side by side: " .. tag.id)
        out[#out].n = out[#out].n + 1
    end
    for i, e in ipairs(out) do out[i] = e.id .. "=" .. e.n end
    return table.concat(out, " ")
end
local function sayMany(w, word, n)
    for i = 1, n do w.say(word .. " " .. ("q"):rep(i), "Mock" .. word .. i) end
end
local function parts(iNS)
    local n = 0
    for _, part in ipairs(iNS.Float.Frame("ring").parts) do if part:IsShown() then n = n + 1 end end
    return n
end

-- ── which of them, and when ─────────────────────────────────────────────────────────────────

test("float: the ring and the ticker are on as it comes, and each goes by its own switch", function()
    local iNS = fresh()
    assertEqual(onShow(iNS), "ring ticker")
    set(iNS, "stack.on", true)
    set(iNS, "ring.on", false)
    assertEqual(onShow(iNS), "ticker stack")
    for _, key in ipairs({ "ticker", "stack" }) do set(iNS, key .. ".on", false) end
    assertEqual(onShow(iNS), "")
end)

test("float: nothing is built or drawn in the frame of the login, of a loading screen or of the end of combat", function()
    local iNS, w, m = fresh({ login = true, before = function(iNS) iNS.db.profile.float.stack.on = true end })
    -- red under: a sync in the login's own frame, where every addon works (performance-§13)
    for _, key in ipairs(iNS.Float.KEYS) do assertEqual(iNS.Float.Frame(key), nil, key) end
    w.tick()
    assertEqual(onShow(iNS), "ring ticker stack")
    set(iNS, "ring.hideCombat", true)
    w.fight(true)
    assertEqual(onShow(iNS), "ticker stack", "what goes goes at once")
    w.tick()
    local drawn, places = 0, 0
    local query = iNS.Fresh.Refresh
    iNS.Fresh.Refresh = function(...) drawn = drawn + 1 return query(...) end
    rawset(iNS.Float.Frame("ticker"), "SetPoint", function() places = places + 1 end)
    w.fight(false)
    m.__fire("PLAYER_ENTERING_WORLD")
    m.__fire("ZONE_CHANGED_NEW_AREA")
    m.__fire("UI_SCALE_CHANGED")
    assertEqual(drawn, 0, "nothing in the frame of the events")
    assertEqual(places, 0)
    w.tick()
    -- red under: a timer for each event
    assertEqual(drawn, 1, "once for all of them")
    assertEqual(places, 1)
    assertEqual(onShow(iNS), "ring ticker stack")
end)

test("float: the first login's skin picker, which shows made-up ads, does not build them in that frame either", function()
    local iNS, w = fresh({ login = true, before = function(iNS) iNS.db.profile.skin.pickerSeen = false end })
    assertTrue(iNS.IsTestMode())
    -- red under: the turn of a demo that draws while the login's own sync waits
    assertEqual(iNS.Float.Frame("ring"), nil)
    w.tick()
    assertEqual(onShow(iNS), "ring ticker")
    assertTrue(iNS.Float.Frame("ring").strips.test:IsShown())
end)

test("float: turned off before the next frame, nothing waits and nothing comes", function()
    local iNS, w, m = fresh({ login = true })
    iNS.SetByPath("enabled", false)
    assertEqual(#m.__timers(), 0)
    w.tick()
    assertEqual(iNS.Float.Frame("ring"), nil)
    -- red under: a mark of a waiting sync that the stand-down leaves, so that none is ever asked for again
    iNS.SetByPath("enabled", true)
    w.tick()
    assertEqual(onShow(iNS), "ring ticker")
end)

test("float: hidden in an instance and, when asked, in combat, and shown there otherwise", function()
    local iNS, w, m = fresh()
    set(iNS, "ring.hideCombat", true)
    set(iNS, "ticker.hideInstance", false)
    w.fight(true)
    -- red under: the client's own answer, which is still no at PLAYER_REGEN_DISABLED
    assertEqual(onShow(iNS), "ticker")
    w.fight(false)
    w.tick()
    assertEqual(onShow(iNS), "ring ticker")
    w.instance = true
    m.__fire("PLAYER_ENTERING_WORLD")
    assertEqual(onShow(iNS), "ticker")
    w.instance = false
    m.__fire("ZONE_CHANGED_NEW_AREA")
    w.tick()
    assertEqual(onShow(iNS), "ring ticker")
end)

test("float: none is protected, and none is made from a template that is", function()
    local iNS, _, m = fresh({ mock = function(m)
        local create = m.CreateFrame
        m.CreateFrame = function(kind, name, parent, template, ...)
            assertFalse(tostring(template):find("Secure", 1, true) ~= nil, tostring(template))
            return create(kind, name, parent, template, ...)
        end
    end, before = function(iNS) iNS.db.profile.float.stack.on = true end })
    assertTrue(m.UIParent ~= nil)
    for _, key in ipairs(iNS.Float.KEYS) do
        -- red under: one that hangs on a protected frame, which would make it one too
        assertTrue(iNS.Float.Frame(key):GetParent() == m.UIParent, key)
        assertEqual(iNS.Float.Frame(key):GetFrameStrata(), "MEDIUM", key)
    end
end)

-- The broker is one more that shows what is new (tests/test_broker.lua), so two cases of the floating buttons alone go without it.
local function noBroker(m) m.__libs["LibDataBroker-1.1"] = nil end

test("float: off, and with the addon off, nothing is on the screen and nothing waits", function()
    local iNS, w, m = fresh({ mock = noBroker, before = function(iNS) iNS.db.profile.float.stack.on = true iNS.db.profile.float.ticker.hold = 5 end })
    w.say("sampleware 2g")
    w.tick()
    w.say("other sampleware 3g", "Mockb")
    assertTrue(#m.__timers() > 0)
    iNS.SetByPath("enabled", false)
    assertEqual(onShow(iNS), "")
    for _, key in ipairs(iNS.Float.KEYS) do assertFalse(iNS.Float.Frame(key):IsShown(), key) end
    assertEqual(#m.__timers(), 0)
    iNS.SetByPath("enabled", true)
    w.tick()
    assertEqual(onShow(iNS), "ring ticker stack")
    -- each switched off by itself, with the addon on
    w.say("third sampleware 4g", "Mockc")
    local mine = {}
    local cancel = iNS.addon.CancelTimer
    iNS.addon.CancelTimer = function(self, t) mine[#mine + 1] = t return cancel(self, t) end
    for _, key in ipairs(iNS.Float.KEYS) do set(iNS, key .. ".on", false) end
    -- red under: a timer of the model, of the fading or of the ticker that is left to run out
    assertEqual(#mine, 3, "their timers are canceled")
    local before = #m.__timers()
    w.say("fourth sampleware 5g", "Mockd")
    assertEqual(#m.__timers(), before, "and an ad starts none")
end)

-- ── what is new ─────────────────────────────────────────────────────────────────────────────

test("float: each new ad counts once, under each of its tags, and what is no ad does not", function()
    local iNS, w, m = fresh()
    w.say("sampleware 2g")
    w.say("sampleware 2g")                       -- the same ad again
    w.say("other sampleware and a moongem", "Mockb")
    w.say("cheapgold now", "Mockc")              -- blocked
    w.say("good morning", "Mockd")
    m.__stack = "[Interface/AddOns/MockTalker/core.lua]:4: in function <x>"
    m.DEFAULT_CHAT_FRAME:AddMessage("report ready")
    w.tick()
    assertEqual(counts(iNS), "2: ware=2 gem=1")
    assertEqual(#iNS.Fresh.Shares(), 2)
    -- red under: the player's own ads counting as news
    iNS.Store.File({ kind = "chat", channel = "trade", sender = iNS.db.keys.char, raw = "my sampleware" },
        iNS.Clean.Text("my sampleware"), { "ware" }, w.at)
    assertEqual(iNS.Fresh.Count(), 2)
end)

test("float: a muted player's ads, a tag that is taken off and a tag that does not count go out of it", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("sampleware and moongem", "Mockc")
    assertEqual(counts(iNS), "3: ware=2 gem=2")
    iNS.Store.Mute("Mocka-Samplerealm")
    w.tick()
    assertEqual(counts(iNS), "2: ware=1 gem=2")
    iNS.Store.SetTags(3, { "gem" })
    w.tick()
    assertEqual(counts(iNS), "2: gem=2")
    iNS.PageRows.SetTagCounts("gem", false)
    assertEqual(counts(iNS), "0: ")
    assertEqual(#iNS.Fresh.Latest(5), 0)
    w.say("another moongem", "Mockd")
    assertEqual(iNS.Fresh.Count(), 0)
    iNS.PageRows.SetTagCounts("gem", true)
    w.say("one more moongem", "Mocke")
    assertEqual(iNS.Fresh.Count(), 1)
end)

test("float: what is new is seen once the board opens, by any way, and not with another tab", function()
    local iNS, w = fresh()
    local ways = {
        function() iNS.Tabs.Open("board") end,
        function() iNS.Tabs.Select("tags") iNS.Window.Show() assertEqual(iNS.Fresh.Count(), 1, "the Tags tab is not the board") iNS.Tabs.Select("board") end,
        function() iNS.Window.Show() end,
        function() click(iNS.Float.Frame("ring")) end,
        function() iNS.Slash:OnSlash("toggle") end,
    }
    for i, open in ipairs(ways) do
        w.say("sampleware number " .. i .. " of its own " .. ("x"):rep(i * 7), "Mock" .. i)
        assertEqual(iNS.Fresh.Count(), 1, "way " .. i)
        open()
        assertEqual(iNS.Fresh.Count(), 0, "way " .. i)
        w.say("sampleware while open " .. ("y"):rep(i * 7), "Mockz" .. i)
        assertEqual(iNS.Fresh.Count(), 0, "seen as it comes, way " .. i)
        iNS.Window.Hide()
    end
end)

test("float: a burst is one draw, and with none of them on the screen there is none", function()
    local iNS, w, m = fresh({ mock = noBroker })
    w.tick()
    local draws, paint = 0, iNS.Float.Paint
    iNS.Float.Paint = function(...) draws = draws + 1 return paint(...) end
    local before = #m.__timers()
    for i = 1, 40 do w.say("sampleware " .. ("z"):rep(i), "Mock" .. i) end
    assertEqual(draws, 0)
    assertEqual(#m.__timers(), before + 1, "one timer for all of it")
    w.tick()
    assertEqual(draws, 1)
    for _, key in ipairs({ "ring", "ticker" }) do set(iNS, key .. ".hideInstance", true) end
    w.instance = true
    m.__fire("PLAYER_ENTERING_WORLD")
    before = #m.__timers()
    draws = 0
    w.say("sampleware one more", "Mockz")
    assertEqual(#m.__timers(), before, "and no timer")
    w.tick()
    assertEqual(draws, 0)
    assertEqual(iNS.Fresh.Count(), 41, "still counted")
end)

-- A long ad, so that a word more or less leaves it the same ad.
local LONG = "sampleware from the old workshop, every size and color, polished by hand, ask me for the price of a pair"

test("float: an ad that is said again and is blocked now goes out of all three", function()
    local iNS, w = fresh({ before = function(iNS) iNS.db.profile.float.stack.on = true end })
    w.say(LONG)
    w.tick()
    assertEqual(counts(iNS), "1: ware=1")
    w.say(LONG .. " cheapgold")
    assertEqual(iNS.Store.Count(), 1, "the same row")
    -- red under: a list on the ring that is opened before the next draw
    assertEqual(#iNS.Fresh.Latest(5), 0, "at once")
    w.tick()
    assertEqual(counts(iNS), "0: ")
    assertTrue(iNS.Float.Frame("ticker").rest:IsShown())
    assertEqual(stackLines(iNS), "")
    assertEqual(parts(iNS), 0)
end)

test("float: an ad that is said again with other tags counts under those", function()
    local iNS, w = fresh()
    w.say(LONG)
    assertEqual(counts(iNS), "1: ware=1")
    w.say(LONG .. " moongem")
    assertEqual(iNS.Store.Count(), 1, "the same row")
    assertEqual(counts(iNS), "1: ware=1 gem=1")
end)

test("float: a tag's new chat setting, color or name is on all three soon after", function()
    local iNS, w = fresh({ before = function(iNS) iNS.db.profile.float.stack.on = true end })
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    local function change(field, value)
        local tag = iNS.Rules.Copy("tags", "ware")
        tag[field] = value
        iNS.Rules.Save("tags", tag)
        w.tick()
    end
    iNS.Judge.SetTagChat("gem", "block")
    w.tick()
    assertEqual(counts(iNS), "1: ware=1")
    assertEqual(iNS.Float.Frame("ticker").text:GetText(), "sampleware 2g")
    assertEqual(parts(iNS), 1)
    change("name", "Wares")
    assertEqual(stackLines(iNS), "Wares=1")
    change("color", "0000ff")
    local r, g, b = iNS.Float.Frame("ring").parts[1]:GetVertexColor()
    local tr, tg, tb = iNS.UI.TagColor(iNS.Rules.Get("tags", "ware"))
    assertEqual(("%.2f %.2f %.2f"):format(r, g, b), ("%.2f %.2f %.2f"):format(tr, tg, tb))
    iNS.Rules.Remove("tags", "ware")
    w.tick()
    assertEqual(counts(iNS), "0: ")
    assertEqual(parts(iNS), 0)
end)

test("float: what the player picks on the open board is seen, and no more than that", function()
    local iNS, w = fresh({ before = function(iNS) iNS.db.profile.float.stack.on = true end })
    local function openWare()
        iNS.Window.Hide()
        w.tick()
        iNS.Board.OpenTag("ware")
    end
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("another moongem here", "Mockc")
    openWare()
    assertEqual(counts(iNS), "2: gem=2")
    iNS.Board.SetSearch("another")
    assertEqual(counts(iNS), "2: gem=2", "none of them is listed")
    iNS.Board.SetTag("gem")
    assertEqual(counts(iNS), "1: gem=1", "the search leaves one")
    assertEqual(stackLines(iNS), "Gem=1", "drawn at once")
    iNS.Board.ClearFilters()
    assertEqual(counts(iNS), "0: ")
    -- red under: a pick on a closed window counting as a look
    openWare()
    iNS.Window.Hide()
    w.say("moongem for today", "Mockd")
    iNS.Board.SetTag(nil)
    assertEqual(counts(iNS), "1: gem=1")
end)

test("float: another profile's tags that count and chat settings hold for what is there already", function()
    local iNS, w = fresh()
    iNS.MaybeShowSkinPicker = function() end      -- a new profile's, which would turn test mode on
    iNS.PageRows.SetTagCounts("gem", false)
    iNS.db:SetProfile("Sample")
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(counts(iNS), "2: ware=1 gem=1")
    iNS.db:SetProfile("Default")
    assertEqual(counts(iNS), "1: ware=1")
    assertEqual(#iNS.Fresh.Latest(5), 1)
    assertEqual(iNS.Float.Frame("ticker").text:GetText(), "sampleware 2g")
end)

-- ── the ring ────────────────────────────────────────────────────────────────────────────────

test("float: the ring has a part for each new ad up to sixteen, a tag's side by side, and a number", function()
    local iNS, w = fresh()
    local ring = iNS.Float.Frame("ring")
    assertEqual(parts(iNS), 0)
    assertFalse(ring.number:IsShown())
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("other sampleware 3g", "Mockc")
    w.tick()
    assertEqual(parts(iNS), 3)
    local names = {}
    for i, tag in ipairs(iNS.Fresh.Shares()) do names[i] = tag.id end
    assertEqual(table.concat(names, " "), "ware ware gem")
    assertEqual(ring.number.text:GetText(), "3")
    for i = 1, 120 do w.say("sampleware " .. ("q"):rep(i), "Mock" .. i) end
    w.tick()
    assertEqual(parts(iNS), 16)
    assertEqual(ring.number.text:GetText(), "99+")
    set(iNS, "ring.number", false)
    assertFalse(ring.number:IsShown())
end)

test("float: the rim is what is new", function()
    for _, n in ipairs({ 0, 1, 16, 17 }) do
        local iNS, w = fresh()
        sayMany(w, "sampleware", n)
        if n > 0 then w.say("sampleware q", "Mocksampleware1") end      -- said again
        w.tick()
        assertEqual(iNS.Fresh.Count(), n, n .. " ads")
        assertEqual(parts(iNS), math.min(n, 16), n .. " ads")
    end
    -- an ad with two tags is one part, under the first of them that counts
    local iNS, w = fresh()
    w.say("sampleware and a moongem")
    w.say("a moongem", "Mockb")
    assertEqual(shares(iNS), "ware=1 gem=1")
    iNS.PageRows.SetTagCounts("ware", false)
    assertEqual(shares(iNS), "gem=2")
end)

test("float: past sixteen each tag has its share and at least one", function()
    local iNS, w = fresh()
    sayMany(w, "sampleware", 24)
    sayMany(w, "moongem", 8)
    -- red under: the parts going to the latest sixteen, eight of each
    assertEqual(shares(iNS), "ware=12 gem=4")
    sayMany(w, "sampleware later", 8)
    assertEqual(shares(iNS), "ware=13 gem=3", "12.8 and 3.2")

    iNS, w = fresh()
    sayMany(w, "sampleware", 100)
    w.say("a moongem", "Mockb")
    assertEqual(shares(iNS), "ware=15 gem=1", "one in a hundred still has a part")
end)

test("float: with more tags than parts the busiest have them", function()
    local function name(i) return "Mock " .. ("abcdefghijklmnopqr"):sub(i, i) end
    local function word(i) return "thing" .. ("abcdefghijklmnopqr"):sub(i, i) end
    -- `n` tags, the first two with one new ad and the others with three
    local function with(n)
        local iNS, w = fresh()
        for i = 1, n do
            local id = iNS.Rules.Save("tags", { name = name(i), color = "5fd07a", order = 10 + i, chat = "hide" })
            iNS.Rules.Save("rules", { name = name(i), cond = { any = { { word(i) } } }, tags = { id } })
        end
        for i = 1, n do sayMany(w, word(i), i <= 2 and 1 or 3) end
        assertEqual(iNS.Fresh.Count(), 3 * n - 4)
        local out = {}
        for i, tag in ipairs(iNS.Fresh.Shares()) do out[i] = tag.name end
        return table.concat(out, " ")
    end
    local function each(from, to)
        local out = {}
        for i = from, to do out[#out + 1] = name(i) end
        return table.concat(out, " ")
    end
    assertEqual(with(16), each(1, 16))
    -- red under: a part for a small tag that leaves a busy one without
    assertEqual(with(18), each(3, 18))
end)

test("float: the rim is empty once the board was open, and the ticker keeps the ad", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(parts(iNS), 2)
    iNS.Board.OpenTag("gem")
    assertEqual(shares(iNS), "ware=1", "one tag seen")
    assertEqual(parts(iNS), 1)
    iNS.Window.Hide()
    iNS.Tabs.Open("board")
    assertEqual(parts(iNS), 0)
    assertEqual(iNS.Float.Frame("ticker").text:GetText(), "a moongem")
    iNS.Window.Hide()
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(parts(iNS), 0, "said again is not new")
    w.say("other sampleware 3g", "Mockc")
    w.tick()
    assertEqual(shares(iNS), "ware=1")
    assertEqual(parts(iNS), 1)
end)

test("float: a wave goes out for a new ad, not for one said again, not in combat, not when switched off", function()
    local iNS, w = fresh()
    set(iNS, "ticker.on", false)
    w.say("sampleware 2g")
    w.tick()
    assertEqual(w.waves, 1)
    w.say("sampleware 2g")
    w.tick()
    assertEqual(w.waves, 1)
    w.fight(true)
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(w.waves, 1, "no movement in combat")
    w.fight(false)
    set(iNS, "ring.anim", "none")
    w.say("other sampleware 3g", "Mockc")
    w.tick()
    assertEqual(w.waves, 1)
end)

test("float: each plays what is picked for it, also once when it is picked, and nothing in combat", function()
    local iNS, w = fresh()
    set(iNS, "stack.on", true)
    w.say("sampleware 2g")
    w.tick()
    local tex = { ring = iNS.Float.Frame("ring").waveRing, ticker = iNS.Float.Frame("ticker").flash, stack = iNS.Float.Frame("stack").lines[1].flash }
    for key, kinds in pairs(iNS.Float.ANIMS) do
        for i = #kinds, 1, -1 do
            local kind, before = kinds[i], w.waves
            set(iNS, key .. ".anim", kind)
            assertEqual(w.waves - before, kind == "none" and 0 or 1, key .. " " .. kind)
            local on, ring = tex[key], iNS.Float.Frame("ring")
            if kind == "orbit" then on = ring.comet elseif ("pulse bounce shake spin"):find(kind, 1, true) then on = ring.picture end
            if kind ~= "none" then assertEqual(iNS.Motion.Playing(on), kind, key) end
            -- red under: the one before it playing on beside it
            if on ~= tex[key] then assertEqual(iNS.Motion.Playing(tex[key]), nil, key .. " " .. kind) end
        end
    end
    local before = w.waves
    w.say("other sampleware", "Mockb")
    w.tick()
    assertEqual(w.waves - before, 3, "one of each")
    set(iNS, "ring.animCount", 10)
    assertEqual(iNS.Motion.Playing(tex.ring), "wave", "a change of how it plays is played too")
    w.fight(true)
    -- red under: what plays many times going on into the fight
    assertEqual(iNS.Motion.Playing(tex.ring), nil)
    set(iNS, "ring.anim", "blink")
    assertEqual(w.waves - before, 4)
end)

test("float: an animation takes the time, the times and the strength that are set, and leaves its texture as it was", function()
    local iNS, w = fresh()
    local Motion, ring = iNS.Motion, iNS.Float.Frame("ring")
    local flash, picture = iNS.Float.Frame("ticker").flash, ring.picture
    local function alpha() return math.floor(flash:GetAlpha() * 100 + 0.5) end
    for name, value in pairs({ animTime = 2, animCount = 3, animStrength = 1 }) do set(iNS, "ticker." .. name, value) end
    w.say("sampleware 2g")
    w.tick()
    assertEqual(alpha(), 100)
    Motion.Tick(1)
    assertEqual(alpha(), 50)
    Motion.Tick(1.5)
    assertEqual(alpha(), 75, "the second time")
    Motion.Tick(3.4)
    assertEqual(Motion.Playing(flash), "flash")
    Motion.Tick(0.2)
    assertEqual(Motion.Playing(flash), nil)
    assertEqual(alpha(), 0)
    -- each of them, at every step of the way
    for key, kinds in pairs(iNS.Float.ANIMS) do
        for _, kind in ipairs(kinds) do
            if key ~= "stack" and kind ~= "none" then
                set(iNS, key .. ".anim", kind)
                for _ = 1, 20 do
                    Motion.Tick(0.05)
                    for _, t in ipairs({ flash, picture, ring.waveRing, ring.comet }) do
                        assertTrue(t:GetAlpha() >= 0 and t:GetAlpha() <= 1, kind .. " " .. t:GetAlpha())
                    end
                end
                Motion.Tick(60)
                assertEqual(picture:GetAlpha() .. " " .. ring.waveRing:GetAlpha() .. " " .. ring.comet:GetAlpha() .. " " .. flash:GetAlpha(), "1 0 0 0", kind)
            end
        end
    end
    assertEqual(#picture.__points .. " " .. picture.__points[1][4] .. " " .. picture.__points[1][5], "1 0 " .. -picture.down)
    assertEqual(picture:GetRotation(), 0)
    -- hidden while it plays, it stops
    set(iNS, "ticker.anim", "scan")
    rawset(flash, "IsVisible", function() return false end)
    Motion.Tick(0.01)
    assertEqual(Motion.Playing(flash), nil)
end)

test("float: a message the client hides is never read, and breaks nothing", function()
    local iNS, w, m = fresh({ mock = function(m) m.issecretvalue = T.isSecret end })
    w.say(T.secret("sampleware"), "Mocka")
    w.tick()
    assertEqual(iNS.Fresh.Count(), 0)
    local name, text = iNS.Fresh.Words({ raw = T.secret("x"), sender = "Mocka", count = 1, tags = {} })
    assertEqual(name .. text, "")
    assertEqual(#m.__printed(), 0)
end)

-- ── the ticker ──────────────────────────────────────────────────────────────────────────────

test("float: the ticker shows the latest ad, for as long as is set, and never a whisper", function()
    local iNS, w, m = fresh()
    local ticker = iNS.Float.Frame("ticker")
    assertTrue(ticker.rest:IsShown())
    w.say("|cffff0000sampleware|r 2g")
    w.tick()
    assertEqual(ticker.name:GetText() .. "/" .. ticker.text:GetText(), "Mocka/sampleware 2g")
    assertFalse(ticker.rest:IsShown())
    assertEqual(ticker.count:GetText(), "1 new")
    m.__fire("CHAT_MSG_WHISPER", "sampleware for you", "Mockw-Samplerealm", "", "", "", "", 0, 0, "", 0, 900, "Player-1-0000000C", 0, false)
    w.tick()
    assertEqual(ticker.text:GetText(), "sampleware 2g")
    set(iNS, "ticker.name", false)
    assertEqual(ticker.name:GetText(), "")
    w.at = w.at + 600
    iNS.Float.Paint()
    assertTrue(ticker.text:IsShown(), "until the next one, as it comes")
    set(iNS, "ticker.hold", 3)
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(ticker.text:GetText(), "a moongem")
    assertTrue(ticker.text:IsShown())
    w.at = w.at + 4
    w.tick()
    assertFalse(ticker.text:IsShown())
    assertTrue(ticker.rest:IsShown())
end)

test("float: a click on the ticker opens the board on that ad, and closes the board when it is open", function()
    local iNS, w = fresh()
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    local ticker = iNS.Float.Frame("ticker")
    click(ticker)
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().row, 2)
    assertEqual(iNS.Fresh.Count(), 0)
    click(ticker)
    assertFalse(iNS.Window.IsShown())
end)

test("float: alone, a long name gives way to the ad down to 50", function()
    local iNS, w = fresh()
    w.say("sampleware 2g", "Mocklongname")
    w.tick()
    local ticker = iNS.Float.Frame("ticker")
    local name, text = 0, 0
    rawset(ticker.name, "GetUnboundedStringWidth", function() return name end)
    rawset(ticker.text, "GetUnboundedStringWidth", function() return text end)
    rawset(ticker.name, "SetWidth", function(self, width) self.__wide = width end)
    local function wide(n, t)
        name, text = n, t
        iNS.Float.Paint()
        return ticker.name.__wide
    end
    assertEqual(wide(120, 60), 90, "both fit")
    -- 300 wide, less the funnel, the square, the name of 90 and the count: 147 for the ad
    assertEqual(wide(120, 146), 90)
    assertEqual(wide(120, 166), 70, "as much as the ad needs")
    assertEqual(wide(120, 400), 50, "and no more than that")
    assertEqual(wide(30, 400), 31, "a short name is never cut")
    -- red under: a dot that comes later taking its room from the ad alone
    assertEqual(wide(120, 146), 90)
    iNS.Notify.Raise("wanted", { key = "sample", text = "Sample" })
    iNS.Float.PaintAlerts()
    assertEqual(ticker.name.__wide, 74, "a dot of 14 and its gap")
end)

-- A place for a frame, in its own units, on a screen of `width` by `height`.
local function putAt(m, f, left, top, width, height)
    rawset(m.UIParent, "GetWidth", function() return width end)
    rawset(m.UIParent, "GetHeight", function() return height end)
    rawset(f, "GetLeft", function() return left end)
    rawset(f, "GetTop", function() return top end)
end

-- ── the bar: the ring and the ticker joined ─────────────────────────────────────────────────

local function joined(opts)
    opts = opts or {}
    opts.joined = true
    local iNS, w, m = fresh(opts)
    w.say("sampleware 2g")
    w.tick()
    return iNS, w, m, iNS.Float.Frame("ring"), iNS.Float.Frame("ticker")
end
local function has(f, name) return f[name]:IsShown() == true end

test("float: joined there is one funnel, one number and one place", function()
    local iNS, w, _, ring, line = joined()
    assertTrue(iNS.Float.IsJoined(), "as it comes")
    assertEqual(onShow(iNS), "ring ticker")
    assertEqual(ring.number.text:GetText(), "1")
    assertFalse(has(line, "picture") or has(line, "count") or has(line, "square"), "the ring has them")
    -- from the ring's middle to 64 and the ticker's width from its left edge, in the middle of its height
    assertEqual(line.__wide .. " " .. line.__high, "336 42")
    assertTrue(line.__at[2] == ring)
    assertEqual(line.__at[1] .. " " .. line.__at[3] .. " " .. line.__at[4] .. " " .. line.__at[5], "TOPLEFT TOPLEFT 28 -7")
    assertEqual(line.room, 296)
    -- red under: a line over the half of the ring it starts at
    assertTrue(ring:GetFrameLevel() > line:GetFrameLevel())
    set(iNS, "ticker.width", 500)
    assertEqual(line.__wide, 536)
    iNS.Judge.SetTagAlert("ware", true)
    w.say("other sampleware 3g", "Mockb")
    w.tick()
    assertTrue(ring.dots.wanted:IsShown())
    assertEqual(line.dots.wanted, nil, "the dots are the ring's")
    iNS.ToggleTestMode()
    assertTrue(ring.strips.test:IsShown())
    assertFalse(line.strips.test:IsShown(), "one strip for the bar")
end)

test("float: joined the ad has the first line, the name and tag the second", function()
    local iNS, _, _, _, line = joined()
    assertEqual(line.text:GetText(), "sampleware 2g")
    assertEqual(line.name:GetText() .. line.mid:GetText() .. line.tag:GetText(), "Mocka \194\183 Ware")
    local r, g, b = line.tag:GetTextColor()
    local tr, tg, tb = iNS.UI.TagColor(iNS.Rules.Get("tags", "ware"))
    assertEqual(("%.2f %.2f %.2f"):format(r, g, b), ("%.2f %.2f %.2f"):format(tr, tg, tb))
    for _, part in ipairs({ "text", "name", "mid", "tag" }) do assertTrue(has(line, part), part) end
    set(iNS, "ticker.name", false)
    assertFalse(has(line, "name") or has(line, "mid"))
    assertTrue(has(line, "tag"))
    set(iNS, "join", false)
    assertFalse(has(line, "tag"))
    assertTrue(has(line, "text") and has(line, "picture") and has(line, "count") and has(line, "square"))
    assertEqual(line.__high, 28)
end)

test("float: with no ad, or past the hold time, only the ring is there", function()
    local iNS, w = fresh({ joined = true })
    assertEqual(onShow(iNS), "ring")
    set(iNS, "ticker.hold", 3)
    w.say("sampleware 2g")
    w.tick()
    assertEqual(onShow(iNS), "ring ticker")
    local line = iNS.Float.Frame("ticker")
    w.at = w.at + 4
    -- red under: a line that fades out and takes a click meant for the game meanwhile
    local W = w.m.LibStub("LibKa0s-Widgets-1.0")
    W.FadeMode("live")
    w.tick()
    local onScreen = line:IsShown()
    W.FadeMode(nil)
    assertFalse(onScreen, "gone at once")
    assertEqual(onShow(iNS), "ring")
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(onShow(iNS), "ring ticker")
    assertEqual(line.text:GetText(), "a moongem")
    -- an ad that does not count any more
    iNS.Judge.SetTagChat("gem", "block")
    iNS.Judge.SetTagChat("ware", "block")
    w.tick()
    assertEqual(onShow(iNS), "ring")
end)

test("float: off and on again, the first ad brings the line out", function()
    local iNS, w = joined()
    set(iNS, "ticker.hold", 3)
    w.at = w.at + 4
    w.tick()
    assertEqual(onShow(iNS), "ring")
    for _, on in ipairs({ false, true }) do
        for _, key in ipairs({ "ring", "ticker" }) do set(iNS, key .. ".on", on) end
    end
    w.at = w.at + 60
    w.say("a moongem", "Mockb")
    w.tick()
    -- red under: numbers that start over, so that this ad has the last one's and is taken for over
    assertEqual(onShow(iNS), "ring ticker")
end)

test("float: test mode's ad stays on the line past the hold time", function()
    local at = 1000000
    local iNS, m = T.enableAddon({ mock = function(m)
        Chat.install(m)
        m.GetTime = function() return at end
    end })
    set(iNS, "ticker.hold", 3)
    iNS.ToggleTestMode()
    assertEqual(onShow(iNS), "ring ticker")
    at = at + 4
    m.__fireTimers()
    iNS.Float.Paint()
    -- red under: half a bar for the rest of test mode, with nothing to see or place beside the ring
    assertEqual(onShow(iNS), "ring ticker")
    iNS.ToggleTestMode()
    assertEqual(onShow(iNS), "ring")
end)

test("float: joined the ring's settings hold, and apart the ticker's own return, place included", function()
    local iNS, w, m, ring, line = joined({ before = function(iNS)
        local c = iNS.db.profile.float
        c.ring.scale, c.ring.opacity, c.ring.hideInstance = 1.2, 0.5, false
        c.ticker.scale, c.ticker.opacity, c.ticker.hideCombat, c.ticker.point = 0.8, 0.9, true, { "TOPLEFT", 50, -60 }
    end })
    assertEqual(line.__scale, 1.2)
    assertEqual(line.fader:RestingAlpha(), 0.5)
    w.fight(true)
    w.tick()
    assertEqual(onShow(iNS), "ring ticker", "the ticker would hide in combat")
    w.fight(false)
    w.tick()
    w.instance = true
    m.__fire("PLAYER_ENTERING_WORLD")
    w.tick()
    assertEqual(onShow(iNS), "ring ticker", "and in an instance")
    w.instance = false
    m.__fire("PLAYER_ENTERING_WORLD")
    w.tick()
    set(iNS, "ring.hideCombat", true)
    w.fight(true)
    w.tick()
    assertEqual(onShow(iNS), "", "the ring hides, and the line with it")
    w.fight(false)
    w.tick()
    assertEqual(onShow(iNS), "ring ticker")
    set(iNS, "join", false)
    assertEqual(line.__scale, 0.8)
    assertEqual(line.fader:RestingAlpha(), 0.9)
    assertEqual(line.__at[1] .. " " .. line.__at[3] .. " " .. line.__at[4], "TOPLEFT TOPLEFT 63")
    assertTrue(line.__at[2] == m.UIParent)
    w.fight(true)
    w.tick()
    assertFalse(iNS.Float.IsShown("ticker"))
    w.fight(false)
    w.tick()
    set(iNS, "join", true)
    assertTrue(line.__at[2] == ring)
    -- red under: a reset that takes the line off the ring
    iNS.Float.ResetPosition("ticker")
    assertTrue(line.__at[2] == ring)
end)

test("float: with one of them off the other stands alone", function()
    local iNS, _, m, _, line = joined()
    set(iNS, "ring.on", false)
    assertFalse(iNS.Float.IsJoined())
    assertEqual(onShow(iNS), "ticker")
    assertTrue(line.__at[2] == m.UIParent)
    assertTrue(has(line, "picture") and has(line, "count"))
    set(iNS, "ring.on", true)
    assertEqual(onShow(iNS), "ring ticker")
    assertTrue(iNS.Float.IsJoined())
    set(iNS, "ticker.on", false)
    assertEqual(onShow(iNS), "ring")
    assertFalse(iNS.Float.IsJoined())
end)

test("float: at the right edge the line grows to the left", function()
    local iNS, w, m, ring, line = joined()
    local function lies() return line.__at[1] .. " " .. line.__at[3] .. " " .. line.__wide end
    putAt(m, ring, 1264, 500, 1600, 1000)      -- 308 from its middle to the edge, 336 needed
    iNS.Float.Sync()
    assertEqual(lies(), "TOPRIGHT TOPLEFT 336")
    assertEqual(line.__at[4], 28, "still from the ring's middle")
    assertEqual(line.left, 6, "the words end where the ring begins")
    putAt(m, ring, 1236, 500, 1600, 1000)
    iNS.Float.Sync()
    assertEqual(lies(), "TOPLEFT TOPLEFT 336")
    assertEqual(line.left, 34)
    -- red under: the ring's own units taken for the screen's
    putAt(m, ring, 700, 500, 1600, 1000)
    set(iNS, "ring.scale", 1.6)
    assertEqual(lies(), "TOPRIGHT TOPLEFT 336")
    set(iNS, "ring.scale", 1)
    assertEqual(lies(), "TOPLEFT TOPLEFT 336")
    -- a smaller screen, told by the client
    putAt(m, ring, 700, 500, 1000, 700)
    m.__fire("DISPLAY_SIZE_CHANGED")
    w.tick()
    assertEqual(lies(), "TOPRIGHT TOPLEFT 336")
    -- room on neither side for all of it: the side with more, and no more than that
    putAt(m, ring, 300, 500, 500, 500)
    m.__fire("UI_SCALE_CHANGED")
    w.tick()
    assertEqual(lies(), "TOPRIGHT TOPLEFT 328")
    m.issecretvalue = T.isSecret
    putAt(m, ring, T.secret(5), 500, 1600, 1000)
    iNS.Float.Sync()
    assertEqual(lies(), "TOPLEFT TOPLEFT 336")
end)

test("float: the line goes to the side that is picked, and to the other where there is no room", function()
    local iNS, _, m, ring, line = joined()
    local function lies() return line.__at[1] .. " " .. line.__at[3] .. " " .. line.__wide end
    putAt(m, ring, 800, 500, 1600, 1000)
    assertEqual(iNS.db.profile.float.side, "right")
    set(iNS, "side", "left")
    assertEqual(lies(), "TOPRIGHT TOPLEFT 336")
    putAt(m, ring, 100, 500, 1600, 1000)
    iNS.Float.Sync()
    assertEqual(lies(), "TOPLEFT TOPLEFT 336")
    set(iNS, "side", "right")
    assertEqual(lies(), "TOPLEFT TOPLEFT 336")
end)

test("float: the stack grows up from its head, which stays where it is", function()
    local iNS, w, m = fresh({ before = function(iNS) iNS.db.profile.float.stack.on = true end })
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.tick()
    local stack = iNS.Float.Frame("stack")
    local first = stack.lines[1]
    assertEqual(stack.__at[1] .. " " .. stack.__at[5], "TOPLEFT 540")
    assertEqual(first.__at[1] .. " " .. first.__at[5], "TOPRIGHT -26")
    set(iNS, "stack.grow", "up")
    -- red under: the frame held by its top, whose head goes down as tags come
    assertEqual(stack.__at[1] .. " " .. stack.__at[5], "BOTTOMLEFT 514")
    assertEqual(first.__at[1] .. " " .. first.__at[5], "BOTTOMRIGHT 26")
    -- a drag keeps the head's place, not the frame's top
    putAt(m, stack, 100, 700, 1600, 1000)
    rawset(stack, "GetBottom", function() return 600 end)
    stack:GetScript("OnDragStart")(stack)
    stack:GetScript("OnDragStop")(stack)
    assertEqual(table.concat(iNS.db.profile.float.stack.point, " "), "TOPLEFT 100 -374")
    assertEqual(stack.__at[1] .. " " .. stack.__at[5], "BOTTOMLEFT -400")
    set(iNS, "stack.grow", "down")
    assertEqual(stack.__at[1] .. " " .. stack.__at[5], "TOPLEFT -374")
end)

test("float: the ticker's ad opens beside it, whole, and goes with the mouse, a click and a drag", function()
    local iNS, w = fresh()
    local ticker = iNS.Float.Frame("ticker")
    local function enter() ticker:GetScript("OnEnter")(ticker) end
    enter()
    local card = iNS.AdCard.Frame()
    assertTrue(card:IsShown())
    assertEqual(card.name:GetText(), "Waiting for ads")
    assertFalse(card.message:IsShown())
    -- it follows the ticker while it is open
    w.say("|cffff0000sampleware|r with a moongem " .. ("x "):rep(60), "Mocklongname")
    w.tick()
    assertEqual(card.name:GetText(), "Mocklongname")
    assertEqual(card.message:GetText(), "sampleware with a moongem " .. ("x "):rep(59) .. "x")
    assertEqual(card.age:GetText(), "now")
    local chips = {}
    for i, chip in ipairs(card.chips.shown) do chips[i] = chip.text:GetText() end
    assertEqual(table.concat(chips, " "), "Ware Gem")
    assertTrue(card.rule:IsShown())
    assertEqual(card.hint:GetText(), "Click for the board, right-click for the menu.")
    ticker:GetScript("OnLeave")(ticker)
    assertFalse(card:IsShown())
    enter()
    click(ticker)
    assertFalse(card:IsShown())
    enter()
    ticker:GetScript("OnDragStart")(ticker)
    assertFalse(card:IsShown())
    ticker:GetScript("OnDragStop")(ticker)
    enter()
    iNS.SetByPath("enabled", false)
    assertFalse(card:IsShown())
end)

test("float: drag, right click and fade work on the line", function()
    local iNS, w, m, ring, line = joined()
    local moved = 0
    rawset(ring, "StartMoving", function() moved = moved + 1 end)
    rawset(line, "StartMoving", function() error("the line moves by itself") end)
    putAt(m, ring, 1500, 900, 1600, 1000)
    set(iNS, "ring.lock", true)
    line:GetScript("OnDragStart")(line)
    assertEqual(moved, 0)
    set(iNS, "ring.lock", false)
    set(iNS, "ticker.lock", true)
    line:GetScript("OnDragStart")(line)
    assertEqual(moved, 1, "the ticker's own lock does not hold")
    line:GetScript("OnDragStop")(line)
    assertEqual(table.concat(iNS.db.profile.float.ring.point, " "), "TOPRIGHT -100 -100")
    assertEqual(iNS.db.profile.float.ticker.point, nil)
    assertEqual(line.__at[1], "TOPRIGHT", "it changes sides where it is dropped")
    -- held by the player it does not fold away, and does once it is dropped
    set(iNS, "ticker.hold", 3)
    line:GetScript("OnDragStart")(line)
    w.at = w.at + 4
    iNS.Float.Paint()
    assertEqual(onShow(iNS), "ring ticker")
    line:GetScript("OnDragStop")(line)
    assertEqual(onShow(iNS), "ring")
    set(iNS, "ticker.hold", 0)
    iNS.Float.Paint()
    -- red under: a bar that goes while the line is held, and is stuck to the pointer when it is back
    line:GetScript("OnDragStart")(line)
    set(iNS, "ring.on", false)
    ring:GetScript("OnHide")(ring)
    assertEqual(ring.moving, nil)
    assertEqual(line.drags, nil)
    set(iNS, "ring.on", true)

    local owner
    iNS.Launcher.Object = function() return { OnClick = function(f, button) owner = f assertEqual(button, "RightButton") end } end
    click(line, "RightButton")
    assertTrue(owner == line)

    w.at = w.at + 31
    w.tick()
    local function alphas() return ring.fader:RestingAlpha() .. " " .. line.fader:RestingAlpha() end
    assertEqual(alphas(), "0.4 0.4")
    line:GetScript("OnEnter")(line)
    assertEqual(alphas(), "1 1", "the mouse on one of the two lights both")
    assertFalse(iNS.FreshList.IsOpen(ring), "the list is the ring's")
    line:GetScript("OnLeave")(line)
    assertEqual(alphas(), "0.4 0.4")
    ring:GetScript("OnEnter")(ring)
    assertEqual(alphas(), "1 1")
end)

test("float: joined while the ticker is dragged, it is let go where it is", function()
    for _, ad in ipairs({ true, false }) do
        local iNS, w, m = fresh({ before = function(iNS) iNS.db.profile.float.ticker.point = { "TOPLEFT", 50, -60 } end })
        if ad then w.say("sampleware 2g") end
        w.tick()
        local line, stopped = iNS.Float.Frame("ticker"), 0
        rawset(line, "StopMovingOrSizing", function() stopped = stopped + 1 end)
        putAt(m, line, 700, 800, 1600, 1000)
        line:GetScript("OnDragStart")(line)
        set(iNS, "join", true)
        assertEqual(stopped, 1)
        assertEqual(line.moving, nil)
        assertEqual(onShow(iNS), ad and "ring ticker" or "ring")
        -- red under: the place beside the ring saved as the ticker's own
        putAt(m, line, 68, 323, 1600, 1000)
        line:GetScript("OnDragStop")(line)
        assertEqual(table.concat(iNS.db.profile.float.ticker.point, " "), "TOPLEFT 700 -200")
    end
end)

test("float: a click on the line opens its ad", function()
    local iNS, w, _, ring, line = joined()
    w.say("a moongem", "Mockb")
    w.tick()
    click(line)
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().row, 2)
    iNS.Board.Reveal(1)
    -- red under: a click on it closing the board, which is the ring's
    click(line)
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().row, 2)
    click(ring)
    assertFalse(iNS.Window.IsShown())
end)

test("float: joined in combat nothing moves by itself", function()
    local iNS, w = fresh({ joined = true })
    local W = w.m.LibStub("LibKa0s-Widgets-1.0")
    w.fight(true)
    w.tick()
    W.FadeMode("live")
    w.say("sampleware 2g")
    w.tick()
    local line = iNS.Float.Frame("ticker")
    local shown, fading = line:IsShown(), line.fader:IsFading()
    W.FadeMode(nil)
    assertTrue(shown)
    assertEqual(fading, nil, "it is there at once")
    assertEqual(w.waves, 0)
    w.fight(false)
    w.tick()
    w.say("a moongem", "Mockb")
    w.tick()
    assertEqual(w.waves, 2, "the ring's and the line's")
end)

-- ── the tag stack ───────────────────────────────────────────────────────────────────────────

test("float: the stack lists the tags with something new, in the order that is set, as many as are set", function()
    local iNS, w = fresh({ before = function(iNS) iNS.db.profile.float.stack.on = true end })
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("another moongem here", "Mockc")
    w.say("other sampleware 3g", "Mockd")
    w.say("third moongem of the day", "Mocke")
    w.say("last sampleware of all of them", "Mockf")
    w.say("a fourth moongem for the count", "Mockg")
    w.say("sampleware for the last time today", "Mockh")
    w.say("fifth moongem and that was it", "Mocki")
    w.say("sampleware is the newest one", "Mockj")
    w.say("moongem before", "Mockk")
    w.say("sampleware after it", "Mockl")
    w.tick()
    assertEqual(stackLines(iNS), "Ware=6 Gem=6", "the same number: the tags' own order")
    w.say("moongem one more", "Mockm")
    w.tick()
    assertEqual(stackLines(iNS), "Gem=7 Ware=6")
    w.say("cheerful sampleware", "Mockn")
    set(iNS, "stack.order", "newest")
    assertEqual(stackLines(iNS), "Ware=7 Gem=7")
    set(iNS, "stack.order", "tags")
    assertEqual(stackLines(iNS), "Ware=7 Gem=7")
    assertEqual(iNS.Float.Frame("stack").head:GetText(), "14 new")
end)

test("float: a click on a tag opens the board on it, and only its ads are seen; on the head, all of them", function()
    local iNS, w = fresh({ before = function(iNS) iNS.db.profile.float.stack.on = true end })
    w.say("sampleware 2g")
    w.say("a moongem", "Mockb")
    w.say("another moongem here", "Mockc")
    w.tick()
    local stack = iNS.Float.Frame("stack")
    -- red under: the stack fading while the mouse is on a line of it
    stack.lines[1]:GetScript("OnEnter")(stack.lines[1])
    assertTrue(stack.hot)
    stack.lines[1]:GetScript("OnLeave")(stack.lines[1])
    assertFalse(stack.hot)
    click(stack.lines[1])
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Board.Picked().tag, "gem")
    -- red under: the opening of the window clearing the count of every tag
    assertEqual(counts(iNS), "1: ware=1")
    assertEqual(stackLines(iNS), "Ware=1")
    iNS.Window.Hide()
    click(stack)
    assertEqual(iNS.Fresh.Count(), 0)
    assertEqual(stackLines(iNS), "")
end)

-- ── the alert dots ──────────────────────────────────────────────────────────────────────────

test("float: the alert dots are the notifications', and open the list", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.tick()
    local dot = iNS.Float.Frame("ring").dots.wanted
    assertEqual(dot.text:GetText(), "1")
    assertTrue(iNS.Float.Frame("ticker").dots.wanted:IsShown())
    assertEqual(iNS.Notify.Count("wanted"), 1, "one store")
    set(iNS, "dots", false)
    assertFalse(dot:IsShown())
    set(iNS, "dots", true)
    assertTrue(dot:IsShown())
    click(dot)
    assertTrue(iNS.NotifyList.IsShown())
    assertFalse(dot:IsShown(), "seen")
    iNS.NotifyList.Hide()
    iNS.Notify.Raise("wanted", { key = "sample", text = "Sample" })
    w.tick()
    assertTrue(dot:IsShown())
    iNS.SetByPath("notify.wanted", false)
    assertFalse(dot:IsShown(), "a kind that is off has none")
end)

test("float: a click on an alert dot leaves the notification list open alone", function()
    local iNS, w = fresh()
    iNS.Judge.SetTagAlert("ware", true)
    w.say("sampleware 2g")
    w.tick()
    local ring = iNS.Float.Frame("ring")
    local dot = ring.dots.wanted
    dot:GetScript("OnEnter")(dot)
    assertTrue(iNS.FreshList.IsOpen(ring))
    click(dot)
    -- red under: two lists over each other beside the ring
    assertFalse(iNS.FreshList.IsOpen(ring))
    assertTrue(iNS.NotifyList.IsShown())
    -- the mouse crosses the ring on its way to it
    ring:GetScript("OnEnter")(ring)
    assertFalse(iNS.FreshList.IsOpen(ring))
    iNS.NotifyList.Hide()
    ring:GetScript("OnEnter")(ring)
    assertTrue(iNS.FreshList.IsOpen(ring))
end)

-- ── clicks, dragging, the place ─────────────────────────────────────────────────────────────

test("float: a right click opens the minimap button's menu, from which each can be turned off", function()
    local iNS, _, m = fresh()
    local labels, floating = {}, nil
    m.MenuUtil = { CreateContextMenu = function(owner, generate)
        labels.owner = owner
        local root = {}
        for _, kind in ipairs({ "CreateTitle", "CreateCheckbox", "CreateButton" }) do
            root[kind] = function(_, label, a)
                labels[#labels + 1] = label
                if label == iNS.L["Floating buttons"] then floating = a end
                return { SetEnabled = function() end }
            end
        end
        generate(owner, root)
    end }
    local ring = iNS.Float.Frame("ring")
    click(ring, "RightButton")
    local text = table.concat(labels, "|")
    assertEqual(labels.owner, ring)
    for _, label in ipairs({ "Enabled", "Show window", "Notifications", "Floating buttons" }) do
        assertTrue(text:find(label, 1, true) ~= nil, label .. " in " .. text)
    end
    local rows
    iNS.ContextMenu = function(_, r) rows = r return true end
    floating()
    assertEqual(rows[2].label, "Ring")
    assertTrue(rows[2].selected())
    rows[2].onClick()
    assertFalse(iNS.Float.IsShown("ring"))
    assertFalse(rows[2].selected())
end)

test("float: a drag is saved for the profile, from the nearest corner, and a locked one does not move", function()
    local iNS, _, m = fresh()
    local ring = iNS.Float.Frame("ring")
    local moved = 0
    rawset(ring, "StartMoving", function() moved = moved + 1 end)
    putAt(m, ring, 1500, 900, 1600, 1000)
    local function drag() ring:GetScript("OnDragStart")(ring) ring:GetScript("OnDragStop")(ring) end
    set(iNS, "ring.lock", true)
    drag()
    assertEqual(moved, 0)
    assertEqual(iNS.db.profile.float.ring.point, nil)
    set(iNS, "ring.lock", false)
    drag()
    assertEqual(moved, 1)
    -- red under: a redraw that puts it back in its place under the pointer, or a drag that never ends when it is hidden
    ring:GetScript("OnDragStart")(ring)
    ring.__at = nil
    iNS.Float.Sync()
    assertEqual(ring.__at, nil, "a redraw leaves it to the pointer")
    ring:GetScript("OnHide")(ring)
    assertEqual(ring.moving, nil, "hidden, it is let go")
    moved = 1
    assertEqual(table.concat(iNS.db.profile.float.ring.point, " "), "TOPRIGHT -100 -100")
    assertEqual(ring.__at[1] .. " " .. ring.__at[3] .. " " .. ring.__at[4] .. " " .. ring.__at[5], "TOPLEFT TOPRIGHT -100 -100")
    -- twice as large, the corner stays where it is
    set(iNS, "ring.scale", 1.6)
    assertEqual(ring.__at[4], math.floor(-100 / 1.6 + 0.5))
    -- red under: a place that is written from a value the client hides, or from none
    putAt(m, ring, T.secret(5), 900, 1600, 1000)
    m.issecretvalue = T.isSecret
    drag()
    assertEqual(table.concat(iNS.db.profile.float.ring.point, " "), "TOPRIGHT -100 -100")
    iNS.Slash:OnSlash("float reset")
    assertEqual(iNS.db.profile.float.ring.point, nil)
    assertEqual(ring.__at[3], "BOTTOMLEFT")
end)

test("float: they stay on the screen, and another profile has its own", function()
    local clamped = {}
    local iNS = fresh({ mock = function(m)
        local create = m.CreateFrame
        m.CreateFrame = function(...)
            local f = create(...)
            rawset(f, "SetClampedToScreen", function(self, on) clamped[self] = on end)
            return f
        end
    end })
    for _, key in ipairs({ "ring", "ticker" }) do assertTrue(clamped[iNS.Float.Frame(key)], key) end
    iNS.db.profile.float.ring.point = { "TOPRIGHT", -50, -60 }
    iNS.db:SetProfile("Sample")
    assertEqual(iNS.db.profile.float.ring.point, nil)
    assertEqual(iNS.Float.Frame("ring").__at[3], "BOTTOMLEFT", "the new profile's place at once")
end)

test("float: quiet for a while they fade, and an ad or the mouse brings them back", function()
    local iNS, w = fresh()
    local alpha = {}
    for _, key in ipairs({ "ring", "ticker" }) do
        iNS.Float.Frame(key).fader = { SetRestingAlpha = function(_, a) alpha[key] = a end }
    end
    set(iNS, "ring.opacity", 0.5)
    set(iNS, "ticker.fade", false)
    assertEqual(alpha.ring, 0.5)
    w.at = w.at + 31
    w.tick()
    assertEqual(alpha.ring, 0.5 * iNS.Float.QUIET)
    assertEqual(alpha.ticker, 1)
    local ring = iNS.Float.Frame("ring")
    ring:GetScript("OnEnter")(ring)
    assertEqual(alpha.ring, 0.5)
    ring:GetScript("OnLeave")(ring)
    w.tick()      -- its list, which keeps it lit, goes a moment later
    assertEqual(alpha.ring, 0.5 * iNS.Float.QUIET)
    w.say("sampleware 2g")
    w.tick()
    assertEqual(alpha.ring, 0.5)
end)

-- ── the picture and the skins ───────────────────────────────────────────────────────────────

test("float: the funnel is the library's, in whole pixels and never more than it has", function()
    local iNS, _, m = fresh({ before = function(iNS) iNS.db.profile.float.stack.on = true end })
    local px = 0.7
    iNS.PixelSize = function(_, n) return n * px end
    for _, scale in ipairs({ 0.6, 0.85, 1, 1.3, 1.6 }) do
        for _, one in ipairs({ 1, 0.7, 0.533, 0.3 }) do
            px = one / scale
            for _, key in ipairs(iNS.Float.KEYS) do
                set(iNS, key .. ".scale", scale)
                iNS.Float.Sync()
                local f = iNS.Float.Frame(key)
                local pixels = f.picture:GetWidth() / px
                local where = ("%s at %s, %s of a pixel"):format(key, scale, one)
                assertTrue(math.abs(pixels - math.floor(pixels + 0.5)) < 1e-6, where .. ": " .. pixels)
                assertTrue(pixels <= 64 + 1e-6, where .. ": " .. pixels)
            end
            local ring = iNS.Float.Frame("ring")
            local apart = (ring.side - ring.picture:GetWidth()) / px
            assertTrue(math.abs(apart / 2 - math.floor(apart / 2 + 0.5)) < 1e-6, "the funnel stands on whole pixels: " .. apart)
        end
    end
    px = 1
    for _, key in ipairs(iNS.Float.KEYS) do set(iNS, key .. ".scale", 1) end
    assertEqual(iNS.Float.Frame("ring").side, 56)
    assertEqual(iNS.Float.Frame("ring").picture:GetWidth(), 26)
    assertEqual(iNS.Float.Frame("ticker").picture:GetWidth(), 18)
    assertEqual(iNS.Float.Frame("ticker").__high, 28)
    assertEqual(iNS.Float.Frame("stack").picture:GetWidth(), 18)
    assertTrue(tostring(iNS.Float.Frame("ring").picture:GetTexture()):find("game-icons\\funnel", 1, true) ~= nil)
    assertTrue(m ~= nil)
end)

test("float: in every skin the funnel stands out from its ground, and follows a change of skin at once", function()
    local iNS, _, m = fresh()
    local Skin = m.LibStub("LibKa0s-Skin-1.0")
    local ring = iNS.Float.Frame("ring")
    local seen, n = {}, 0
    for _, def in ipairs(Skin:Skins()) do
        iNS.WriteSkinChoice("ka0s", def.key)
        local r, g, b = iNS.Float.PictureColor()
        local br, bg, bb = iNS.Float.Ground()
        assertTrue(iNS.Float.Contrast(r, g, b, br, bg, bb) >= 3, def.key .. ": " .. iNS.Float.Contrast(r, g, b, br, bg, bb))
        local tr, tg, tb = iNS.Float.Text()
        assertTrue(iNS.Float.Contrast(tr, tg, tb, br, bg, bb) >= 3, def.key .. ": its text")
        -- red under: a color that is set when the frame is made and not again
        local pr, pg, pb = ring.picture:GetVertexColor()
        assertEqual(("%.3f %.3f %.3f"):format(pr, pg, pb), ("%.3f %.3f %.3f"):format(r, g, b), def.key)
        local gr, gg, gb = ring.ground:GetVertexColor()
        assertEqual(("%.3f %.3f %.3f"):format(gr, gg, gb), ("%.3f %.3f %.3f"):format(br, bg, bb), def.key)
        seen[("%.2f %.2f %.2f"):format(r, g, b)] = true
    end
    for _ in pairs(seen) do n = n + 1 end
    assertTrue(n > 3, "the skins' own accents: " .. n)
end)

test("float: an accent too close to the ground gives way to the text color", function()
    local iNS = fresh()
    local real = iNS.SkinColor
    iNS.SkinColor = function(name)
        if name == "text.accent" then return 0.1, 0.1, 0.12 end
        if name == "win.bg" then return 0.05, 0.05, 0.05 end
        if name == "text.body" then return 0.9, 0.9, 0.8 end
        return real(name)
    end
    assertEqual((iNS.Float.PictureColor()), 0.9)
    assertEqual(iNS.Float.Contrast(1, 1, 1, 0, 0, 0), 21)
end)

-- ── test mode ───────────────────────────────────────────────────────────────────────────────

test("float: test mode fills them with made-up ads that count as new, says so, and leaves no trace", function()
    local iNS, w, m = T.enableAddon({ mock = Chat.install })
    assertTrue(w ~= nil)
    iNS.db.profile.float.stack.on, iNS.db.profile.float.join = true, false
    iNS.Float.Sync()
    iNS.ToggleTestMode()
    assertTrue(iNS.Window.IsShown())
    assertTrue(iNS.Fresh.Count() > 5, "opening the window by itself is not having seen them")
    assertEqual(parts(iNS), 16)
    assertTrue(#iNS.Fresh.Tags("busy") > 3)
    for _, key in ipairs(iNS.Float.KEYS) do
        local strips = iNS.Float.Frame(key).strips
        assertTrue(strips.test:IsShown(), key)
        assertFalse(strips.sim:IsShown(), key)
    end
    local first = iNS.Fresh.Latest(1)[1]
    for _, row in ipairs(iNS.Fresh.Latest(16)) do assertTrue(row.last <= first.last, "the newest is the ticker's") end
    iNS.ToggleTestMode()
    assertEqual(iNS.Fresh.Count(), 0)
    assertEqual(parts(iNS), 0)
    assertFalse(iNS.Float.Frame("ring").strips.test:IsShown())
    assertTrue(m ~= nil)
end)

test("float: a demo shows them in an instance too, but not one that is off", function()
    local iNS, w, m = fresh()
    set(iNS, "ticker.on", false)
    w.instance = true
    m.__fire("PLAYER_ENTERING_WORLD")
    w.tick()
    assertEqual(onShow(iNS), "")
    w.tick()
    iNS.ToggleTestMode()
    assertEqual(onShow(iNS), "ring")
    iNS.ToggleTestMode()
    assertEqual(onShow(iNS), "")
end)

test("float: a real ad during test mode counts on the player's own board, and moves nothing", function()
    local iNS, w = fresh()
    iNS.ToggleTestMode()
    iNS.Window.Hide()
    w.tick()
    local waves, count = w.waves, iNS.Fresh.Count()
    w.say("sampleware 2g")
    w.tick()
    assertEqual(w.waves, waves)
    assertEqual(iNS.Fresh.Count(), count)
    iNS.ToggleTestMode()
    assertEqual(iNS.Fresh.Count(), 1)
    -- red under: the demo's board, open, taken for the player's own
    iNS.ToggleTestMode()
    iNS.Window.Show()
    w.say("sampleware and more, 9g", "Mockb")
    iNS.Window.Hide()
    iNS.ToggleTestMode()
    assertEqual(iNS.Fresh.Count(), 2)
    -- red under: a count that stays while the player looks at the ad: the window was open before and after the demo
    iNS.Window.Show()
    iNS.ToggleTestMode()
    w.say("sampleware once more, all of it 7g", "Mockc")
    iNS.ToggleTestMode()
    assertTrue(iNS.Board.OnScreen())
    assertEqual(iNS.Fresh.Count(), 0)
end)

-- ── the command ─────────────────────────────────────────────────────────────────────────────

test("float: /cs float turns one on or off, and says how they are", function()
    local iNS, _, m = fresh()
    iNS.Slash:OnSlash("float stack")
    assertEqual(onShow(iNS), "ring ticker stack")
    iNS.Slash:OnSlash("float ring")
    assertEqual(onShow(iNS), "ticker stack")
    -- red under: only the first word read, so that "off" turns one on
    iNS.Slash:OnSlash("float ring off")
    iNS.Slash:OnSlash("float stack on")
    assertEqual(onShow(iNS), "ticker stack", "already so")
    iNS.Slash:OnSlash("float Ring ON")
    iNS.Slash:OnSlash("float stack off")
    assertEqual(onShow(iNS), "ring ticker")
    iNS.Slash:OnSlash("float ring off")
    iNS.Slash:OnSlash("float stack on")
    m.__resetPrinted()
    iNS.Slash:OnSlash("float")
    local said = table.concat(m.__printed(), "\n")
    assertTrue(said:find("Ring: off, Ticker: on, Tag stack: on", 1, true) ~= nil, said)
end)

test("float: a real ad that is blocked now, said during test mode, is gone from the player's own count after it", function()
    local iNS, w = fresh()
    w.say(LONG)
    w.tick()
    iNS.ToggleTestMode()
    iNS.Window.Hide()
    w.say(LONG .. " cheapgold")
    w.tick()
    iNS.Fresh.Count()      -- red under: a mark that the demo's own recount takes away
    iNS.ToggleTestMode()
    assertEqual(counts(iNS), "0: ")
end)
