-- tests/test_board.lua — the Board tab in both sizes: what is listed and in which order, what a change does to it,
-- and what a click on a row, a button or a link reaches. Every line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local NOW, MINUTE, HOUR = 1000000, 60, 3600

-- An enabled addon with four tags of its own, one of which blocks; the client calls a click reaches are written down
-- in `did`. file(sender, raw, seconds ago, more) puts a line on the board.
local function fresh(opts)
    opts = opts or {}
    local did, clock = {}, { at = NOW }
    local iNS, m = T.newAddon({ mock = function(mock)
        mock.GetServerTime = function() return clock.at end
        mock.ChatFrameUtil = mock.ChatFrameUtil or {}
        mock.ChatFrameUtil.SendTell = function(name) did[#did + 1] = "tell " .. name end
        mock.C_PartyInfo = { InviteUnit = function(name) did[#did + 1] = "invite " .. name end }
        mock.SetItemRef = function(link, text, button) did[#did + 1] = ("link %s %s %s"):format(link, text, button) end
        if opts.mock then opts.mock(mock, did) end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = {
            { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
            { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "hide" },
            { id = "spam", name = "Spam", color = "ff7a6b", order = 3, chat = "block" },
        }, lists = {}, rules = {},
    }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    if opts.before then opts.before(iNS) end
    iNS.addon:OnEnable()
    local function file(sender, raw, ago, more)
        local msg = { sender = sender, raw = raw, channel = "trade", kind = "chat" }
        for k, v in pairs(more or {}) do msg[k] = v end
        return iNS.Store.File(msg, iNS.Clean.Text(raw), msg.tags or { "ware" }, clock.at - (ago or 0))
    end
    return iNS, file, did, clock, m
end

-- Open the window with room for `n` rows in the list of the size it is in, and answer that size's view.
local function open(iNS, n)
    iNS.Window.Show()
    local view = iNS.Board.CurrentView()
    view.listHost:__setGeom(700, (n or 10) * view.list.pitch)
    view.list.frame:__setGeom(700, (n or 10) * view.list.pitch)
    view.list:Resize()
    return view
end

-- The board's items as their messages, joined.
local function shown(iNS)
    local out = {}
    for i, row in ipairs(iNS.Board.Items()) do out[i] = row.raw end
    return table.concat(out, "; ")
end

local function click(b, button) b:GetScript("OnClick")(b, button or "LeftButton") end

-- The labels of a menu's rows, joined, and the row with this label.
local function labels(rows)
    local out = {}
    for _, row in ipairs(rows) do if not row.divider then out[#out + 1] = row.label end end
    return table.concat(out, ", ")
end
local function pick(rows, label)
    for _, row in ipairs(rows) do if row.label == label then return row end end
    error("no menu row " .. label)
end

local LINK = "|cffa335ee|Hitem:1::::::::60|h[Sample Sword]|h|r"

test("board_tag_filter_any", function()
    local iNS, file = fresh()
    file("Mocka", "wts one", 30)
    file("Mockb", "wts two", 20, { tags = { "gem" } })
    file("Mockc", "wts three", 10, { tags = { "ware", "gem" } })
    local view = open(iNS)
    assertEqual(shown(iNS), "wts three; wts two; wts one")
    iNS.Board.ToggleTag("ware")
    assertEqual(shown(iNS), "wts three; wts one")
    -- red under: every tag asked for instead of any of them
    iNS.Board.ToggleTag("gem")
    assertEqual(shown(iNS), "wts three; wts two; wts one")
    iNS.Board.ToggleTag("ware")
    assertEqual(shown(iNS), "wts three; wts two")
    -- the counts beside the tags are of the whole board, whatever is picked
    local counts = iNS.Store.TagCounts()
    assertEqual(counts.ware .. " " .. counts.gem .. " " .. tostring(counts.spam), "2 2 nil")
    view.rail.frame:__setGeom(150, 200)
    view.rail:Resize()
    assertEqual(view.rail.rows[1].name:GetText() .. " " .. view.rail.rows[1].count:GetText(), "Ware 2")
    click(view.rail.rows[2])
    assertEqual(shown(iNS), "wts three; wts two; wts one", "a click on a tag's row takes it off")
end)

test("board_search", function()
    local iNS, file = fresh()
    file("Mocka", "wts summon", 30)
    file("Summoner", "wts gems", 20)
    file("Mockb", "wts herbs", 10, { channel = "general" })
    local view = open(iNS)
    -- the kit's edit box holds no text of its own
    local typed = ""
    rawset(view.search, "GetText", function() return typed end)
    rawset(view.search, "SetText", function(self, text)
        typed = text
        self:GetScript("OnTextChanged")(self, false)
    end)
    view.search:SetText("SUMMON")
    assertEqual(shown(iNS), "wts gems; wts summon", "the player's name and the words, in any case")
    view.search:SetText("nothing has this")
    assertEqual(shown(iNS), "")
    assertTrue(view.empty:IsShown(), "and the list says why it is empty")
    click(view.clear)
    assertEqual(shown(iNS), "wts herbs; wts gems; wts summon", "Clear takes every filter off")
    assertEqual(view.search:GetText(), "")
    iNS.Board.SetSince(15)
    assertEqual(shown(iNS), "wts herbs", "last seen")
    iNS.Board.SetSince(nil)
    iNS.Board.SetChannel("trade")
    assertEqual(shown(iNS), "wts gems; wts summon", "channel")
end)

test("board_sort", function()
    local iNS, file = fresh()
    file("Mockb", "wts beta 2g", 30, { tags = { "gem" } })
    file("Mocka", "wts gamma 1.5k", 20)
    file("Mocka", "wts gamma 1.5k", 5)
    file("Mockc", "wts alpha", 10)
    file("Mockd", "wts delta 1g", 40)
    local view = open(iNS)
    local function by(col)
        click(view.headers[col])
        return shown(iNS)
    end
    assertEqual(shown(iNS), "wts gamma 1.5k; wts alpha; wts beta 2g; wts delta 1g", "newest first")
    assertEqual(by("age"), "wts delta 1g; wts beta 2g; wts alpha; wts gamma 1.5k", "a second click turns it round")
    assertEqual(by("player"), "wts gamma 1.5k; wts beta 2g; wts alpha; wts delta 1g")
    assertEqual(by("message"), "wts alpha; wts beta 2g; wts delta 1g; wts gamma 1.5k")
    -- red under: prices put in order as text, where 1.5k comes before 2g; or no price first
    assertEqual(by("price"), "wts delta 1g; wts beta 2g; wts gamma 1.5k; wts alpha", "by what it costs, no price last")
    assertEqual(by("price"), "wts gamma 1.5k; wts beta 2g; wts delta 1g; wts alpha", "and last the other way too")
    assertEqual(by("count"), "wts gamma 1.5k; wts alpha; wts beta 2g; wts delta 1g", "most repeats first, then newest")
    assertEqual(by("tags"), "wts gamma 1.5k; wts alpha; wts delta 1g; wts beta 2g", "in the order of the tags")
end)

test("board_old_rows_dimmed", function()
    local iNS, file, _, clock = fresh()
    file("Mocka", "wts one", 10)
    file("Mockb", "wts two", HOUR + 1)
    local view = open(iNS)
    assertEqual(view.list.rows[1]:GetAlpha(), 1)
    assertTrue(view.list.rows[2]:GetAlpha() < 1, "not seen for an hour")
    assertEqual(view.list.rows[2].age:GetText(), "1h")
    clock.at = clock.at + HOUR
    file("Mockb", "wts two", 0)
    iNS.Board.Refresh()
    -- red under: a pooled row that keeps the last one's strength
    assertEqual(view.list.rows[1].player:GetText() .. " " .. view.list.rows[1]:GetAlpha(), "Mockb 1")
    assertTrue(view.list.rows[2]:GetAlpha() < 1)
end)

test("board_blocked_only_when_tag_selected", function()
    local iNS, file = fresh()
    file("Mocka", "wts one", 10)
    file("Mockb", "wts bad", 5, { tags = { "spam", "ware" } })
    open(iNS)
    assertEqual(shown(iNS), "wts one")
    iNS.Board.ToggleTag("ware")
    assertEqual(shown(iNS), "wts one", "another tag of it does not bring it out")
    iNS.Board.ToggleTag("spam")
    assertEqual(shown(iNS), "wts bad; wts one")
    local counts = iNS.Store.TagCounts()
    assertEqual(counts.ware .. " " .. counts.spam, "1 1", "it is counted only where a click would show it")
end)

test("board_sizes_keep_own_place", function()
    local iNS = fresh()
    iNS.Window.Show()
    local f, win, C = iNS.Window.Frame(), iNS.db.profile.window, iNS.Constants.WINDOW
    local w, h, point
    rawset(f, "SetSize", function(_, x, y) w, h = x, y end)
    rawset(f, "SetPoint", function(_, p, _, _, x, y) point = ("%s %s %s"):format(p, x, y) end)
    win.point, win.size = { "TOPLEFT", "TOPLEFT", 10, -10 }, { 1200, 700 }
    win.compact = { point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -20, 20 }, size = { 450, 640 } }
    local views = {}
    local function now() return ("%s %dx%d at %s"):format(iNS.Window.Layout(), w, h, point) end
    iNS.Window.ApplySettings()
    assertEqual(now(), "full 1200x700 at TOPLEFT 10 -10")
    views.full = iNS.Board.CurrentView()
    click(f.sizeButton)
    assertEqual(now(), "compact 450x640 at BOTTOMRIGHT -20 20")
    views.compact = iNS.Board.CurrentView()
    assertTrue(views.compact ~= views.full and views.compact.frame:IsShown() and not views.full.frame:IsShown(), "its own list")
    assertFalse(f.tabStrip:IsShown(), "and no tabs")
    -- a drag and a resize belong to the size they are made in
    rawset(f, "GetPoint", function() return "TOP", nil, "TOP", 5, -5 end)
    f.titleBar:GetScript("OnDragStop")(f.titleBar)
    assertEqual(win.compact.point[1] .. " " .. win.point[1], "TOP TOPLEFT")
    click(f.sizeButton)
    assertEqual(now(), "full 1200x700 at TOPLEFT 10 -10")
    assertTrue(f.tabStrip:IsShown() and views.full.frame:IsShown() and not views.compact.frame:IsShown())
    -- it opens again in the size it was closed in
    click(f.sizeButton)
    iNS.Window.Hide()
    iNS.Window.Show()
    assertEqual(iNS.Window.Layout(), "compact")
    iNS.Window.ResetPosition()
    assertEqual(tostring(win.point) .. " " .. tostring(win.compact.point), "nil nil", "Reset position is for both")
    win.size, win.compact = nil, nil
    iNS.Window.ApplySettings()
    assertEqual(w .. "x" .. h, C.COMPACT.WIDTH .. "x" .. C.COMPACT.HEIGHT)
end)

test("board_mouse_over_holds_list", function()
    local iNS, file, _, _, m = fresh()
    file("Mocka", "wts one", 30)
    file("Mockb", "wts two", 20)
    local view = open(iNS)
    local over = false
    rawset(view.listHost, "IsMouseOver", function() return over end)
    file("Mockc", "wts three", 10)
    assertEqual(shown(iNS), "wts two; wts one", "nothing is drawn from inside the call that brings a message")
    m.__fireTimers()
    assertEqual(shown(iNS), "wts three; wts two; wts one")
    over = true
    file("Mockd", "wts four", 5)
    file("Mocke", "wts five", 4)
    file("Mocka", "wts one", 3)
    m.__fireTimers()
    -- red under: a list put in order again under the pointer
    assertEqual(shown(iNS), "wts three; wts two; wts one", "the list stays as it is")
    assertTrue(view.newLine:IsShown())
    assertEqual(view.newLine.text:GetText(), "2 new")
    assertEqual(view.list.rows[3].count:GetText(), "2\195\151", "a row that is there still tells the truth")
    m.__fireTimers()
    assertEqual(view.newLine.text:GetText(), "2 new")
    over = false
    m.__fireTimers()
    assertEqual(shown(iNS), "wts one; wts five; wts four; wts three; wts two", "and moves when the mouse has left")
    assertFalse(view.newLine:IsShown())
    -- a click on the line does it at once, and what the player asks for never waits
    over = true
    file("Mockf", "wts six", 0)
    m.__fireTimers()
    click(view.newLine)
    assertEqual(#iNS.Board.Items(), 6)
    file("Mockg", "wts seven", 0)
    iNS.Board.SetSearch("seven")
    assertEqual(shown(iNS), "wts seven")
end)

test("board_addon_rows_no_whisper", function()
    local iNS, file, did = fresh()
    local row = file(nil, "sample addon says |cff00ff00hello|r", 5, { kind = "addon", addon = "MockTalker", channel = false })
    row.channels = {}
    local chat = file("Mocka-Samplerealm", "wts one", 30)
    local view = open(iNS)
    assertEqual(view.list.rows[1].player:GetText(), "MockTalker", "the addon's name stands where the player's would")
    click(view.list.rows[1])
    assertEqual(view.detail.name:GetText(), "MockTalker")
    for _, key in ipairs({ "whisper", "invite", "mute" }) do assertFalse(view.buttons[key]:IsShown(), key) end
    assertTrue(view.buttons.tags:IsShown())
    assertEqual(labels(iNS.Board.MenuRows(row)), "MockTalker, Change tags")
    click(view.list.rows[2])
    click(view.buttons.whisper)
    click(view.buttons.invite)
    assertEqual(table.concat(did, "; "), "tell Mocka-Samplerealm; invite Mocka-Samplerealm")
    assertEqual(labels(iNS.Board.MenuRows(chat)), "Mocka, Whisper, Invite, Test, Change tags, Mute")
end)

test("board_better_who_only_if_api", function()
    local iNS, file, _, _, m = fresh()
    local row = file("Mocka", "wts one", 5)
    local view = open(iNS)
    iNS.Board.Select(row.id)
    assertFalse(view.buttons.betterwho:IsShown(), "Better Who is not there")
    m.BetterWho = { API = {} }
    iNS.Board.Refresh()
    assertFalse(view.buttons.betterwho:IsShown(), "nor an old one without the call")
    local asked, answer = nil, true
    m.BetterWho.API.v1 = { OpenCard = function(name) asked = name return answer end }
    iNS.Board.Refresh()
    assertTrue(view.buttons.betterwho:IsShown())
    m.__resetPrinted()
    click(view.buttons.betterwho)
    assertEqual(asked .. " " .. #m.__printed(), "Mocka 0")
    answer = false
    pick(iNS.Board.MenuRows(row), "Better Who").onClick()
    assertEqual(#m.__printed(), 1, "it said no without a word, so we say it")
end)

test("board_change_tags_sticks_to_repeats", function()
    local iNS, file, _, _, m = fresh()
    local row = file("Mocka", "wts sample sword", 30)
    local view = open(iNS)
    iNS.Board.Select(row.id)
    local rows = iNS.Board.TagRows(row.id)
    assertEqual(labels(rows), "Ware, Gem, Spam")
    assertTrue(pick(rows, "Ware").selected() and not pick(rows, "Gem").selected())
    pick(rows, "Gem").onClick()
    pick(rows, "Ware").onClick()
    assertEqual(table.concat(row.tags, ","), "gem")
    m.__resetPrinted()
    pick(rows, "Gem").onClick()
    assertEqual(table.concat(row.tags, ",") .. " " .. #m.__printed(), "gem 1", "the last one stays, and it says so")
    file("Mocka", "wts sample sword", 5)
    assertEqual(table.concat(row.tags, ","), "gem", "a repeat keeps them")
    assertEqual(row.count, 2)
    assertEqual(view.detail.chips.shown[1].text:GetText(), "Gem")
    -- the tags of a row are the board's own: no rule was touched
    assertEqual(next(iNS.db.global.content.rules), nil)
end)

test("board: a link in the message shows its tooltip and does what it does in chat", function()
    local iNS, file, did, _, m = fresh()
    local row = file("Mocka", "wts " .. LINK .. " 2g", 5)
    local view = open(iNS)
    iNS.Board.Select(row.id)
    assertEqual(view.detail.message:GetText(), row.raw)
    local box, linked = view.detail.box, nil
    m.GameTooltip.SetHyperlink = function(_, link) linked = link end
    box:GetScript("OnHyperlinkEnter")(box, "item:1::::::::60", LINK)
    assertEqual(linked, "item:1::::::::60")
    box:GetScript("OnHyperlinkLeave")(box)
    linked = nil
    box:GetScript("OnHyperlinkEnter")(box, "player:Mocka", "[Mocka]")
    assertEqual(linked, nil, "a player's name has no tooltip")
    box:GetScript("OnHyperlinkClick")(box, "item:1::::::::60", LINK, "LeftButton")
    assertEqual(did[1], ("link item:1::::::::60 %s LeftButton"):format(LINK))
    -- the small window has no message pane, so there the rows themselves carry the links
    iNS.Window.SetLayout("compact")
    local small = open(iNS)
    small.list.rows[1]:GetScript("OnHyperlinkClick")(small.list.rows[1], "item:1::::::::60", LINK, "LeftButton")
    assertEqual(#did, 2)
end)

test("board: the small window has the search, the tags with their counts and two lines for each ad", function()
    local iNS, file = fresh({ before = function(iNS) iNS.db.profile.window.layout = "compact" end })
    file("Mocka", "wts one 2g", 5 * MINUTE)
    file("Mocka", "wts one 2g", 2 * MINUTE)
    file("Mockb", "wts two", MINUTE, { tags = { "gem" } })
    local view = open(iNS)
    local row = view.list.rows[2]
    assertEqual(table.concat({ row.player:GetText(), row.seen:GetText(), row.price:GetText(), row.message:GetText() }, "|"),
        "Mocka|2\195\151 \194\183 2m|2g|wts one 2g")
    assertEqual(#view.chips.shown, 2, "a tag no ad has is left out")
    assertEqual(view.chips.shown[1].text:GetText(), "Ware 1")
    click(view.chips.shown[2])
    assertEqual(shown(iNS), "wts two")
    assertEqual(view.search.hint ~= nil, true)
end)

test("board: a muted player's ads go, and a line says so", function()
    local iNS, file, _, _, m = fresh()
    local row = file("Mocka", "wts one", 5)
    file("Mockb", "wts two", 9)
    open(iNS)
    m.__resetPrinted()
    local rows = pick(iNS.Board.MenuRows(row), "Mute").submenu
    assertEqual(labels(rows), "For this session, Always")
    pick(rows, "For this session").onClick()
    assertEqual(shown(iNS), "wts two")
    assertEqual(#m.__printed(), 1)
    assertEqual(tostring(iNS.Store.Mutes()[1].session), "true")
end)

test("board: a closed or folded window draws nothing, and catches up when it opens", function()
    local iNS, file, _, _, m = fresh()
    file("Mocka", "wts one", 30)
    open(iNS)
    iNS.Window.Hide()
    m.__fireTimers()
    local before = #m.__timers()
    file("Mockb", "wts two", 20)
    assertEqual(#m.__timers(), before, "no timer for a window nobody looks at")
    iNS.Window.Show()
    assertEqual(shown(iNS), "wts two; wts one")
    iNS.Window.ToggleFold()
    m.__fireTimers()
    file("Mockc", "wts three", 10)
    m.__fireTimers()
    assertEqual(shown(iNS), "wts two; wts one", "folded to its title bar")
    iNS.Window.ToggleFold()
    assertEqual(shown(iNS), "wts three; wts two; wts one")
    -- the addon turned off and on again: the board goes on
    iNS.SetByPath("enabled", false)
    assertEqual(#m.__timers(), 0)
    iNS.SetByPath("enabled", true)
    iNS.Window.Show()
    file("Mockd", "wts four", 5)
    m.__fireTimers()
    assertEqual(#iNS.Board.Items(), 4)
end)

test("board: many messages in a moment are one draw, and scrolling makes nothing new", function()
    local iNS, file, _, _, m = fresh()
    for i = 1, 60 do file("Mock" .. i, ("wts sample%d %s"):format(i, LINK), i) end
    local view = open(iNS, 8)
    local before = #m.__timers()
    for i = 1, 30 do file("Mocknew" .. i, "wts other" .. i, 0) end
    assertTrue(#m.__timers() - before <= 1, "one timer for all of them")
    m.__fireTimers()
    assertEqual(#iNS.Board.Items(), 90)
    view.list:SetOffset(40)
    view.list:SetOffset(0)
    local built = view.list:Stats().built
    collectgarbage("collect")
    collectgarbage("stop")
    local kb = collectgarbage("count")
    for i = 1, 40 do view.list:SetOffset(i % 2 == 0 and 20 or 10) end
    local grown = (collectgarbage("count") - kb) * 1024 / (40 * 8)
    collectgarbage("restart")
    assertEqual(view.list:Stats().built, built, "no new row")
    -- red under: a string made for every bind. The mock's own point and color tables are what is left.
    T.assertTrue(grown < 3000, ("%d bytes a row"):format(grown))
end)

test("board: in a simulation nothing is sent and nobody is invited", function()
    local iNS, file, did, _, m = fresh()
    local row = file("Mocka", "wts one", 5)
    open(iNS)
    m.BetterWho = { API = { v1 = { OpenCard = function() did[#did + 1] = "card" return true end } } }
    iNS.Sim:Start({ scenario = "empty" })
    assertTrue(iNS.Sim:IsActive(), "precondition")
    local rows = iNS.Board.MenuRows(row)
    for _, label in ipairs({ "Whisper", "Invite", "Better Who" }) do pick(rows, label).onClick() end
    iNS.Sim:Stop()
    assertEqual(#did, 0)
end)
