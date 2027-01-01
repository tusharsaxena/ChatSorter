-- tests/test_board.lua — the Board tab: what is listed and in which order, what a change does to it,
-- and what a click on a row, a button or a link reaches. Every line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local NOW, HOUR = 1000000, 3600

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
        }, lists = { { id = "offers", words = { "wts" } }, { id = "wanted", words = { "wtb" } } }, rules = {},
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

-- Open the window with room for `n` rows in the list and for every tag at the left, and answer the board's view.
local function open(iNS, n)
    iNS.Window.Show()
    local view = iNS.Board.CurrentView()
    view.listHost:__setGeom(700, (n or 10) * view.list.pitch)
    view.list.frame:__setGeom(700, (n or 10) * view.list.pitch)
    view.list:Resize()
    view.rail.frame:__setGeom(150, 200)
    view.rail:Resize()
    return view
end

-- The board's items as their messages, joined.
local function shown(iNS)
    local out = {}
    for i, row in ipairs(iNS.Board.Items()) do out[i] = row.raw end
    return table.concat(out, "; ")
end

-- The rail's rows as "name count", joined, the picked one in brackets.
local function rail(view)
    local out = {}
    for i, row in ipairs(view.rail.rows) do
        if row:IsShown() then
            local text = row.name:GetText() .. " " .. row.count:GetText()
            out[#out + 1] = row.mark:IsShown() and "[" .. text .. "]" or text
        end
        if i > 5 then break end
    end
    return table.concat(out, ", ")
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

test("board_all_first_and_default", function()
    local iNS, file = fresh()
    file("Mocka", "wts one", 30)
    file("Mockb", "wts two", 20, { tags = { "gem" } })
    file("Mockc", "wts three", 10, { tags = { "ware", "gem" } })
    file("Mockd", "wts bad", 5, { tags = { "spam" } })
    local view = open(iNS)
    assertEqual(shown(iNS), "wts three; wts two; wts one")
    -- red under: All counting an ad once for each of its tags, or the blocked one with them
    assertEqual(rail(view), "[All 3], Unfiltered 0, Ware 2, Gem 2, Spam 1")
end)

test("board_one_tag_at_a_time", function()
    local iNS, file = fresh()
    file("Mocka", "wts one", 30)
    file("Mockb", "wts two", 20, { tags = { "gem" } })
    file("Mockc", "wts three", 10, { tags = { "ware", "gem" } })
    local view = open(iNS)
    local all, ware, gem = view.rail.rows[1], view.rail.rows[3], view.rail.rows[4]
    click(ware)
    assertEqual(shown(iNS), "wts three; wts one")
    -- red under: a second tag added to the first
    click(gem)
    assertEqual(shown(iNS), "wts three; wts two")
    assertEqual(rail(view), "All 3, Unfiltered 0, Ware 2, [Gem 2], Spam 0")
    click(gem)
    assertEqual(shown(iNS), "wts three; wts two", "the picked one again changes nothing")
    click(all)
    assertEqual(shown(iNS), "wts three; wts two; wts one")
    -- a tag that is removed while it is picked leaves All
    click(gem)
    iNS.Rules.Remove("tags", "gem")
    iNS.Board.Refresh()
    assertEqual(rail(view), "[All 2], Unfiltered 1, Ware 2, Spam 0", "and an ad that had no other is without one")
    assertEqual(#iNS.Board.Items(), 2)
end)

test("board: what no rule took is under Unfiltered, below All, and not in All", function()
    local iNS, file = fresh()
    file("Mocka", "wts one", 30)
    local talk = file("Mockb", "good morning everyone", 20, { tags = {} })
    local view = open(iNS)
    assertEqual(rail(view), "[All 1], Unfiltered 1, Ware 1, Gem 0, Spam 0")
    assertEqual(shown(iNS), "wts one")
    assertTrue(view.rail.rows[2].line:IsShown() and not view.rail.rows[1].line:IsShown() and not view.rail.rows[3].line:IsShown(),
        "a line between the two and the tags")
    click(view.rail.rows[2])
    assertEqual(shown(iNS), "good morning everyone")
    assertEqual(view.list.rows[1].tags.shown[1].text:GetText(), "Unfiltered")
    -- red under: a pick that is taken for a tag that was removed
    iNS.Board.Refresh()
    assertEqual(rail(view), "All 1, [Unfiltered 1], Ware 1, Gem 0, Spam 0")
    iNS.Board.SetSearch("evening")
    assertEqual(rail(view), "All 0, [Unfiltered 0], Ware 0, Gem 0, Spam 0", "and it follows the search")
    iNS.Board.ClearFilters()
    assertTrue(iNS.Board.Reveal(talk.id), "a row of it can be opened from elsewhere")
    assertEqual(iNS.Board.Picked().tag, iNS.Store.UNFILTERED)
end)

test("board: with only talk on it, All says that there are no ads yet", function()
    local iNS, file = fresh()
    file("Mockb", "good morning everyone", 20, { tags = {} })
    local view = open(iNS)
    assertTrue(view.empty:IsShown() and view.empty:GetText():find("^No ads yet") ~= nil, view.empty:GetText())
end)

test("board_side_filter_and_counts", function()
    local iNS, file = fresh()
    file("Mocka", "wts sword", 40)
    file("Mockb", "wtb sword", 30)
    file("Mockc", "wtb gem", 20, { tags = { "gem" } })
    file("Mockd", "a sword, whoever likes it", 10)
    file("Mocke", "wtb spam", 5, { tags = { "spam" } })
    local view = open(iNS)
    local function on()
        local out = {}
        for key, b in pairs(view.side.buttons) do if b.on then out[#out + 1] = key end end
        return table.concat(out, ",")
    end
    assertEqual(on(), "both")
    local sides = {}
    for i = 1, 4 do sides[i] = view.list.rows[i].side.chip.text:GetText() or "" end
    assertEqual(table.concat(sides, "|"), "|Wanted|Wanted|Offer", "an ad with no side says none")
    assertEqual(view.list.rows[1].side.chip:IsShown(), false, "and has no chip")
    -- red under: one side in the other's colors, or a chip wider than its column
    for i, want in pairs({ [2] = { "cs.want", "cs.wantBg" }, [4] = { "cs.offer", "cs.offerBg" } }) do
        local chip = view.list.rows[i].side.chip
        local color, ground
        rawset(chip.text, "SetTextColor", function(_, ...) color = table.concat({ ... }, " ") end)
        rawset(chip.ground, "SetColorTexture", function(_, ...) ground = table.concat({ ... }, " ") end)
        rawset(chip.text, "GetUnboundedStringWidth", function() return 30 end)
        local side, wide = i == 4 and "offer" or "want", nil
        rawset(chip, "SetWidth", function(_, width) wide = width end)
        view.list.rows[i].side:SetSide(nil)
        view.list.rows[i].side:SetSide(side)
        assertEqual(color, table.concat({ iNS.SkinColor(want[1]) }, " ", 1, 3))
        assertEqual(ground, table.concat({ iNS.SkinColor(want[2]) }, " ", 1, 3) .. " 1")
        assertTrue(wide > 30 and wide < 56, "as wide as its word")
        rawset(chip.text, "GetUnboundedStringWidth", function() return 200 end)
        view.list.rows[i].side:SetSide(nil)
        view.list.rows[i].side:SetSide(side)
        assertEqual(wide, 56, "and never over the message")
    end
    iNS.Board.Select(iNS.Store.Query({ search = "wts" })[1].id)
    assertEqual(view.detail.side.chip.text:GetText(), "Offer")
    assertEqual(view.detail.facts.side:GetText(), "", "the chip stands where the word was")
    iNS.Board.Select(iNS.Store.Query({ search = "whoever" })[1].id)
    assertEqual(view.detail.side.chip:IsShown(), false)
    assertEqual(view.detail.facts.side:GetText(), "not clear")
    click(view.side.buttons.want)
    assertEqual(on() .. ": " .. shown(iNS), "want: wtb gem; wtb sword")
    assertEqual(rail(view), "[All 2], Unfiltered 0, Ware 1, Gem 1, Spam 1")
    click(view.side.buttons.offer)
    assertEqual(on() .. ": " .. shown(iNS), "offer: wts sword")
    -- red under: a count of the whole board, which promises ads a click does not bring
    assertEqual(rail(view), "[All 1], Unfiltered 0, Ware 1, Gem 0, Spam 0")
    click(view.side.buttons.both)
    iNS.Board.SetSearch("sword")
    assertEqual(rail(view), "[All 3], Unfiltered 0, Ware 3, Gem 0, Spam 0", "and they follow the search")
    click(view.rail.rows[4])
    assertEqual(shown(iNS) .. rail(view), "All 3, Unfiltered 0, Ware 3, [Gem 0], Spam 0", "but not the tag that is picked")
    -- Clear takes the side off with the rest
    click(view.side.buttons.want)
    click(view.clear)
    assertEqual(on() .. " " .. rail(view), "both [All 4], Unfiltered 0, Ware 3, Gem 1, Spam 1")
end)

test("board: a tag's chip is never wider than its place", function()
    local iNS, file = fresh()
    file("Mocka", "wts sword", 40)
    local view = open(iNS)
    local strip = view.list.rows[1].tags
    local chip, wide, text = strip.shown[1], nil, nil
    rawset(chip, "SetWidth", function(_, w) wide = w end)
    rawset(chip, "GetWidth", function() return wide end)
    rawset(chip.text, "SetWidth", function(_, w) text = w end)
    rawset(chip.text, "GetUnboundedStringWidth", function() return 60 end)
    strip:SetTags({ "ware" }, 172)
    assertEqual(wide .. " " .. tostring(text), "72 0", "as wide as its name")
    rawset(chip.text, "GetUnboundedStringWidth", function() return 180 end)
    -- red under: the first tag shown whole however long its name is
    strip:SetTags({ "ware" }, 172)
    assertEqual(wide .. " " .. text, "172 160", "and the name ends in dots inside it")
end)

test("board_count_column_plain", function()
    local iNS, file = fresh()
    for i = 3, 1, -1 do file("Mocka", "wts one", i) end
    file("Mockb", "wts two", 10)
    local view = open(iNS)
    assertEqual(view.headers.count.text:GetText(), "#")
    assertEqual(view.list.rows[1].count:GetText() .. " " .. view.list.rows[2].count:GetText(), "3 1")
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
    file("Mocke", "wtb epsilon", 50)
    file("Mockf", "just zeta", 1)
    -- red under: an ad with no side first, or a comparison with nil
    assertEqual(by("side"), "wts gamma 1.5k; wts alpha; wts beta 2g; wts delta 1g; wtb epsilon; just zeta", "offers, wanted, neither")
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
    iNS.Board.SetTag("ware")
    assertEqual(shown(iNS), "wts one", "another tag of it does not bring it out")
    iNS.Board.SetTag("spam")
    assertEqual(shown(iNS), "wts bad")
    local counts = iNS.Store.TagCounts()
    assertEqual(counts.ware .. " " .. counts.spam, "1 1", "it is counted only where a click would show it")
end)

test("board_old_compact_setting", function()
    -- saved while the window had a second, small size
    local iNS = fresh({ before = function(iNS)
        local win = iNS.db.profile.window
        win.layout, win.point = "compact", { "TOPLEFT", "TOPLEFT", 10, -10 }
        win.compact = { point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -20, 20 }, size = { 450, 640 } }
    end })
    local view = open(iNS)
    local f, C = iNS.Window.Frame(), iNS.Constants.WINDOW
    local w, h, point
    rawset(f, "SetSize", function(_, x, y) w, h = x, y end)
    rawset(f, "SetPoint", function(_, p, _, _, x, y) point = ("%s %s %s"):format(p, x, y) end)
    iNS.Window.ApplySettings()
    -- red under: the small size or its place read once more
    assertEqual(("%dx%d at %s"):format(w, h, point), ("%dx%d at TOPLEFT 10 -10"):format(C.WIDTH, C.HEIGHT))
    assertTrue(f.tabStrip:IsShown() and view.rail.frame:IsShown() and view.detail:IsShown(), "the one window, with its tabs")
    assertEqual(iNS.FindSchemaRow("window.layout"), nil)
    assertEqual(iNS.Constants.WINDOW.COMPACT, nil)
    iNS.Tabs.Select("rules")
    assertTrue(iNS.Tabs.OnScreen("rules"))
end)

test("board: a narrow table gives up its tags, then the side, before the message", function()
    local iNS, file = fresh()
    file("Mocka", "wts one", 5)
    local view = open(iNS)
    local row = view.list.rows[1]
    local function cells(width)
        view.tableHost:GetScript("OnSizeChanged")(view.tableHost, width)
        return (row.tags:IsShown() and "tags " or "") .. (row.side:IsShown() and "side" or "")
    end
    assertEqual(cells(800), "tags side")
    assertEqual(cells(560), "side")
    assertEqual(cells(450), "", "the window at its least")
    assertEqual(cells(800), "tags side")
    assertTrue(view.headers.side:IsShown())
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
    assertEqual(view.list.rows[3].count:GetText(), "2", "a row that is there still tells the truth")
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
    assertTrue(view.buttons.tags:IsShown() and view.buttons.test:IsShown())
    assertEqual(labels(iNS.Board.MenuRows(row)), "MockTalker, Test, Make a rule, Change tags")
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
    local said = file(nil, "a sample line", 40, { kind = "addon", addon = "SampleAddon" })
    local view = open(iNS)
    iNS.Board.Select(row.id)
    local rows = iNS.Board.TagRows(row.id)
    assertEqual(labels(rows), "Ware, Gem, Spam, + New tag")
    assertTrue(pick(rows, "Ware").selected() and not pick(rows, "Gem").selected())
    pick(rows, "Gem").onClick()
    pick(rows, "Ware").onClick()
    assertEqual(table.concat(row.tags, ","), "gem")
    m.__resetPrinted()
    pick(iNS.Board.TagRows(said.id), "Ware").onClick()
    assertEqual(table.concat(said.tags, ",") .. " " .. #m.__printed(), "ware 1", "the last one of an addon's line stays, and it says so")
    -- a player's goes to Unfiltered, where it can have one again
    pick(rows, "Gem").onClick()
    assertEqual(#row.tags .. " " .. view.detail.chips.shown[1].text:GetText(), "0 Unfiltered")
    pick(rows, "Gem").onClick()
    file("Mocka", "wts sample sword", 5)
    assertEqual(table.concat(row.tags, ","), "gem", "a repeat keeps them")
    assertEqual(row.count, 2)
    assertEqual(view.detail.chips.shown[1].text:GetText(), "Gem")
    -- the tags of a row are the board's own: no rule was touched
    assertEqual(next(iNS.db.global.content.rules), nil)
end)

test("board: a new tag from Change tags is made and put on the row", function()
    local iNS, file, _, _, m = fresh()
    local row = file("Mocka", "wts sample sword", 30)
    local asked
    m.StaticPopup_Show = function(which, _, _, fn) asked = { which, fn } end
    pick(iNS.Board.TagRows(row.id), "+ New tag").onClick()
    assertEqual(asked[1], "CHATSORTER_NAME")
    asked[2]("Mock swords")
    local all = iNS.Rules.All("tags")
    assertEqual(all[#all].name, "Mock swords")
    assertEqual(table.concat(row.tags, ","), "ware," .. all[#all].id)
    asked[2]("mock swords")
    assertEqual(#iNS.Rules.All("tags") .. " " .. #row.tags, #all .. " 2", "the same name again changes nothing")
    -- the row may be gone by the time the tag has a name
    pick(iNS.Board.TagRows(9999), "+ New tag").onClick()
    asked[2]("Mock shields")
    assertEqual(iNS.Rules.All("tags")[#all + 1].name, "Mock shields")
end)

test("board: the message box is as high as its text from the first look on", function()
    local iNS, file = fresh()
    local row = file("Mocka", "wts sample " .. ("sword "):rep(30), 5)
    local view = open(iNS)
    local d, known, high = view.detail, false, 0
    rawset(d.message, "SetWidth", function() known = true end)
    -- as the client has it: one line while the width is not known, and the pane's height later than its text
    rawset(d.message, "GetStringHeight", function(self) return self.__wide and 84 or 12 end)
    rawset(d.message, "SetHeight", function(_, h) d.__text = h end)
    rawset(d.box, "SetHeight", function(_, h) high = h end)
    rawset(d, "GetHeight", function() return 0 end)
    assertFalse(known, "the width is set once, when it is built")
    d.message.__wide = d.message:GetWidth() > 0
    iNS.Board.Select(row.id)
    assertEqual(high, 84 + 16, "all of it while the pane's own height is not known")
    -- red under: a font that comes a frame late
    rawset(d.message, "GetStringHeight", function() return 98 end)
    local again = d.box:GetScript("OnUpdate")
    assertTrue(again ~= nil)
    again(d.box)
    assertEqual(high, 98 + 16)
    assertEqual(d.box:GetScript("OnUpdate"), nil, "once")
    rawset(d, "GetHeight", function() return 290 end)
    d:GetScript("OnSizeChanged")(d)
    assertEqual(high, 82, "no more than there is room for")
end)

test("board: a link in the message shows its tooltip and does what it does in chat", function()
    local iNS, file, did, _, m = fresh()
    local row = file("Mocka", "wts " .. LINK .. " 2g", 5)
    local view = open(iNS)
    iNS.Board.Select(row.id)
    assertEqual(view.detail.message:GetText(), row.raw)
    local box, linked = view.detail.box, nil
    m.GameTooltip.SetHyperlink = function(_, link) linked = link end
    local anchor
    m.GameTooltip.SetOwner = function(_, _, how) anchor = how end
    box:GetScript("OnHyperlinkEnter")(box, "item:1::::::::60", LINK)
    assertEqual(linked, "item:1::::::::60")
    assertEqual(anchor, "ANCHOR_NONE", "placed beside the box, not at the pointer")
    box:GetScript("OnHyperlinkLeave")(box)
    linked = nil
    box:GetScript("OnHyperlinkEnter")(box, "player:Mocka", "[Mocka]")
    assertEqual(linked, nil, "a player's name has no tooltip")
    box:GetScript("OnHyperlinkClick")(box, "item:1::::::::60", LINK, "LeftButton")
    assertEqual(did[1], ("link item:1::::::::60 %s LeftButton"):format(LINK))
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
    for _, key in ipairs(iNS.Float.KEYS) do iNS.SetByPath("float." .. key .. ".on", false) end      -- they have a timer of their own
    iNS.Broker.Object = function() end      -- and so does the broker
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

test("board: a player's name is in the color of their class, here, on the Muted tab, in a notification and in what is printed", function()
    local iNS, file, _, _, m = fresh({ mock = function(mock)
        mock.RAID_CLASS_COLORS = { MAGE = { r = 0, g = 0.5, b = 1 }, ROGUE = { r = 1, g = 1, b = 0 } }
        mock.GetPlayerInfoByGUID = function(guid) return "", guid == "Player-1-2" and "ROGUE" or nil end
    end })
    local colors = setmetatable({}, { __mode = "k" })
    local function watch(label) rawset(label, "SetTextColor", function(self, r, g, b) colors[self] = r .. " " .. g .. " " .. b end) end
    local view = open(iNS)
    local byName = {}
    file("Mocka-Samplerealm", "wts a", 0, { class = "MAGE" })
    file("Mockb-Samplerealm", "wts b", 1, { guid = "Player-1-2" })      -- filed before there were classes
    file("Mockc-Samplerealm", "wts c", 2)
    for _, row in ipairs(view.list.rows) do watch(row.player) end
    watch(view.detail.name)
    iNS.Board.Refresh()
    iNS.Board.Select(iNS.Board.Items()[1].id)
    iNS.Tabs.Paint()
    local function read()
        for _, row in ipairs(view.list.rows) do if row.ad then byName[row.player:GetText()] = colors[row.player] end end
    end
    read()
    assertEqual(byName.Mocka, "0 0.5 1")
    assertEqual(byName.Mockb, "1 1 0")
    assertEqual(byName.Mockc, nil, "none is known: the label keeps the skin's color")
    -- red under: the color of the name that was on the label before
    iNS.Board.SortBy("player")
    iNS.Board.SortBy("player")
    iNS.Tabs.Paint()
    read()
    local r, g, b = iNS.SkinColor("text.heading")
    for _, line in ipairs(view.list.rows) do
        if line.ad and line.ad.sender:find("Mockc") and colors[line.player] then assertEqual(colors[line.player], r .. " " .. g .. " " .. b) end
    end
    assertEqual(byName.Mocka .. "; " .. byName.Mockb, "0 0.5 1; 1 1 0")
    assertEqual(colors[view.detail.name], "0 0.5 1")
    -- a label by itself
    local label = iNS.UI.Label(view.detail, "heading")
    watch(label)
    iNS.UI.SetName(label, "Mocka", "MAGE")
    iNS.UI.SetName(label, "Mockc", nil)
    assertEqual(colors[label], r .. " " .. g .. " " .. b)
    local row
    for _, ad in ipairs(iNS.Board.Items()) do if ad.sender == "Mocka-Samplerealm" then row = ad end end
    assertEqual(iNS.Notify.Words({ row = row.id }), "|cff0080ffMocka|r: wts a")
    -- said again by a client that does not know: it keeps the class
    file("Mocka-Samplerealm", "wts a", 0)
    assertEqual(row.class, "MAGE")
    iNS.Store.Mute("Mocka-Samplerealm")
    assertEqual(iNS.Store.MutedClass("Mocka-Samplerealm"), "MAGE")
    -- a name that was typed gets its class when it is next heard
    iNS.Store.Mute("Mockd-Samplerealm")
    assertEqual(iNS.Store.MutedClass("Mockd-Samplerealm"), nil)
    iNS.Store.CountMuted("Mockd-Samplerealm", "ROGUE")
    assertEqual(iNS.Store.MutedClass("Mockd-Samplerealm"), "ROGUE")
    m.RAID_CLASS_COLORS = nil
    assertEqual(iNS.UI.NameWords("Mocka", "MAGE"), "Mocka")
end)
