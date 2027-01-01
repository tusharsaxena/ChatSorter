-- tests/test_suggest.lua — modules/Suggest.lua: the suggestions in the Rules tab, their four answers and the never list. Every line and name
-- here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local GEMS = { "wts moongem 2g", "wtb moongem pst", "wts moongem stack 5g", "wts moongem cheap", "wtb moongem now" }
local PIES = { "wts sunpie 2g", "wtb sunpie pst", "wts sunpie stack 5g", "wts sunpie cheap", "wtb sunpie now", "lf sunpie" }

-- An enabled addon with two tags and one rule, and the window open on the Rules tab. `hear` has each text said once, by one
-- player after another, and runs a whole search.
local function fresh(opts)
    opts = opts or {}
    local w = { at = 1000000 }
    local iNS, m = T.newAddon({ mock = function(mock)
        mock.GetServerTime = function() return w.at end
        local create = mock.CreateFrame
        mock.CreateFrame = function(kind, ...)
            local f = create(kind, ...)
            if kind == "EditBox" then
                local held = ""
                rawset(f, "GetText", function() return held end)
                rawset(f, "SetText", function(_, text) held = text end)
            end
            return f
        end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        newTag = S.newTag,
        tags = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" } },
        lists = { { id = "selling", words = { "wts", "selling" } }, { id = "offers", words = { "wts" } }, { id = "wanted", words = { "wtb" } } },
        rules = { { id = "ware", name = "Ware", when = opts.rule or "sampleware", tags = { "ware" } } },
    }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.addon:OnEnable()
    function w.hear(texts, people)
        for i, raw in ipairs(texts) do
            w.at = w.at + 1
            local who = "Mock" .. string.char(96 + (i - 1) % (people or #texts) + 1)
            iNS.Learn.See({ kind = "chat", channel = "trade", sender = who .. "-Samplerealm", guid = "Player-1-" .. who, raw = raw }, iNS.Clean.Text(raw))
        end
        for _ = 1, 100000 do if iNS.Learn.Step(1000) then return end end
        error("the search never ends")
    end
    if opts.heard then w.hear(opts.heard) end
    if not opts.closed then
        iNS.Window.Show()
        iNS.Tabs.Select("rules")
    end
    return iNS, w, m
end

local function entry(iNS) return iNS.Window.Frame().panes.rules.suggest end
local function click(b)
    assertTrue(b:IsShown() and b:IsEnabled() ~= false, "a button that can be pressed")
    b:GetScript("OnClick")(b, "LeftButton")
end
local function page(iNS)
    if not (iNS.RulesTab.Page("suggest") and iNS.RulesTab.Page("suggest").frame:IsShown()) then iNS.RulesTab.SetPage("suggest") end
    return iNS.RulesTab.Page("suggest")
end
local function shown(p)
    local out = {}
    for _, card in ipairs(p.cards) do if card:IsShown() then out[#out + 1] = card.name:GetText() end end
    return table.concat(out, ", ")
end
local function ruleNames(iNS)
    local out = {}
    for i, rule in ipairs(iNS.Rules.All("rules")) do out[i] = rule.name end
    return table.concat(out, ", ")
end
local function tagNames(iNS)
    local out = {}
    for i, tag in ipairs(iNS.Rules.All("tags")) do out[i] = tag.name end
    return table.concat(out, ", ")
end

test("rules_suggestion_line_only_when_any", function()
    local iNS, w, m = fresh()
    local line = entry(iNS)
    assertFalse(line:IsShown(), "no line while there are none")
    w.hear(GEMS)
    assertFalse(line:IsShown(), "not from inside the search")
    m.__fireTimers()
    assertTrue(line:IsShown(), "but shortly after")
    assertEqual(line.text:GetText(), "1 suggestion to look at")
    assertTrue(line.look.primary, "a filled button, in a color of its own")
    assertEqual(line.look.tokens.bg, "sem.good")
    -- it would push the list down under the mouse
    local host = iNS.Window.Frame().panes.rules.host
    iNS.Learn.Dismiss(iNS.Learn.Suggestions()[1].id, true)
    local over = true
    rawset(host, "IsMouseOver", function() return over end)
    m.__fireTimers()
    assertTrue(line:IsShown(), "it waits while the mouse is on the rules")
    over = false
    m.__fireTimers()
    assertFalse(line:IsShown())
    w.hear(GEMS)
    w.hear(PIES)
    iNS.Learn.Allow(iNS.Learn.Never()[1].id)
    w.hear({ "wts moongem" })
    m.__fireTimers()
    assertEqual(line.text:GetText(), "2 suggestions to look at")
    iNS.RulesTab.SetKind("lists")
    assertFalse(line:IsShown(), "it is about rules")
    -- its page without any, opened from under More: there while that is open
    for _, s in ipairs(iNS.Learn.Suggestions()) do iNS.Learn.Dismiss(s.id, true) end
    iNS.RulesTab.OpenPage("suggest")
    assertTrue(line:IsShown())
    assertEqual(line.text:GetText(), "Suggestions")
    click(line)
    assertFalse(line:IsShown())
end)

test("suggest_card", function()
    local iNS, w = fresh({ heard = GEMS })
    local p = page(iNS)
    local card = p.cards[1]
    assertEqual(shown(p), "Moongem")
    assertEqual(card.count:GetText(), "5 messages from 5 players")
    assertEqual(card.boxes[1].text:GetText(), "moongem")
    assertEqual(card.tag.shown[1].text:GetText(), "Moongem (new tag)")
    assertEqual(card.lines[1]:GetText(), "\226\128\156wtb moongem now\226\128\157", "the newest first")
    assertFalse(card.warning:IsShown())
    local left, right = iNS.Window.Frame().foot.left:GetText(), iNS.Window.Frame().foot.right:GetText()
    assertTrue(left:find("^Learning from: ") ~= nil and left:find("Trade", 1, true) ~= nil, left)
    assertEqual(right, "Learning: on")
    -- one that is about a side says so between its words and the tag
    assertFalse(card.side:IsShown())
    w.hear({ "wts mooncake", "wts mooncake 2g", "wts mooncake pst", "wts mooncake now", "wts mooncake stack" })
    iNS.RulesTab.Repaint()
    for _, other in ipairs(p.cards) do
        if other:IsShown() and other.name:GetText() == "Mooncake" then card = other end
    end
    assertEqual(card.boxes[1].text:GetText(), "mooncake")
    assertTrue(card.side:IsShown())
    assertEqual(card.side:GetText(), "only offers")
    -- once more on the button, and the rule is back
    click(entry(iNS))
    assertFalse(p.frame:IsShown())
    assertTrue(iNS.RulesTab.Page("edit").frame:IsShown())
end)

test("suggest_add_rule", function()
    local iNS = fresh({ heard = GEMS })
    local p = page(iNS)
    click(p.cards[1].add)
    assertEqual(ruleNames(iNS), "Ware, Moongem")
    assertEqual(tagNames(iNS), "Ware, Moongem")
    assertEqual(shown(p), "")
    assertEqual(entry(iNS).text:GetText(), "Suggestions")
    assertTrue(p.words:GetText():find("Moongem is one of your rules now", 1, true) ~= nil, "it says what was done")
    assertEqual(iNS.Store.Count(), 5, "the messages held are on the board")
end)

test("suggest_edit_first_not_saved", function()
    local iNS = fresh({ heard = GEMS })
    local tab = iNS.RulesTab
    local p = page(iNS)
    click(p.cards[1].edit)
    local editor = tab.Page("edit")
    assertTrue(editor.frame:IsShown() and not p.frame:IsShown(), "the rule is open")
    assertEqual(editor.name.value, "Moongem")
    assertEqual(editor.tags.shown[1].text:GetText(), "Moongem (new tag)")
    assertFalse(editor.problem:IsShown(), "a tag that is still to be made is a tag")
    assertEqual(iNS.Tester.Explain("wts moongem", tab.Current().item).show, "hide")
    -- nothing of it is saved
    assertEqual(ruleNames(iNS) .. " | " .. tagNames(iNS), "Ware | Ware")
    assertEqual(#iNS.Rules.Match(iNS.Clean.Text("wts moongem")), 0)
    assertEqual(#iNS.Learn.Suggestions(), 1, "and the suggestion is still there")
    iNS.Draft.AddWord(tab.Current(), 1, "sample stone")
    assertEqual(#iNS.Learn.Suggestions()[1].cond.any[1], 1, "the edits are the draft's")
    -- the same draft again, and no second rule beside it
    click(entry(iNS))
    assertEqual(p.cards[1].edit.text:GetText(), "Go on editing")
    assertFalse(p.cards[1].add:IsEnabled())
    click(p.cards[1].edit)
    assertEqual(#iNS.Draft.News("rules"), 1)
    -- a rule without a name is refused, and leaves no tag behind
    tab.Current().item.name = " "
    click(editor.save)
    assertTrue(editor.problem:GetText():find("name") ~= nil)
    assertEqual(ruleNames(iNS) .. " | " .. tagNames(iNS), "Ware | Ware")
    tab.Current().item.name = "Gems"
    click(editor.save)
    assertEqual(ruleNames(iNS) .. " | " .. tagNames(iNS), "Ware, Gems | Ware, Moongem")
    local rule = iNS.Rules.All("rules")[2]
    assertEqual(iNS.RuleText.Format(rule.cond), 'moongem / "sample stone"')
    assertEqual(iNS.Rules.Get("tags", rule.tags[1]).name, "Moongem")
    assertEqual(#iNS.Learn.Suggestions(), 0)
end)

test("suggest_edit_first_without_the_new_tag", function()
    local iNS = fresh({ heard = GEMS })
    local tab = iNS.RulesTab
    click(page(iNS).cards[1].edit)
    local d, editor = tab.Current(), tab.Page("edit")
    click(editor.tags.shown[1])
    assertEqual(d.item.newTag, nil)
    assertTrue(editor.problem:GetText():find("no tag") ~= nil)
    iNS.Draft.FlipTag(d, iNS.Draft.NEW_TAG)
    assertEqual(d.item.newTag, "Moongem", "the menu can put it back")
    iNS.Draft.FlipTag(d, iNS.Draft.NEW_TAG)
    iNS.Draft.FlipTag(d, "ware")
    tab.Save()
    assertEqual(tagNames(iNS), "Ware")
    assertEqual(iNS.Rules.All("rules")[2].tags[1], "ware")
end)

test("suggest_edit_first_outlives_the_suggestion", function()
    local iNS = fresh({ heard = GEMS })
    click(page(iNS).cards[1].edit)
    iNS.Learn.Clear()
    iNS.RulesTab.Save()
    assertEqual(ruleNames(iNS) .. " | " .. tagNames(iNS), "Ware, Moongem | Ware, Moongem", "what was edited is not lost")
end)

test("suggest_never_list_undo", function()
    local iNS, w = fresh({ heard = GEMS })
    local p = page(iNS)
    click(p.cards[1].never)
    assertEqual(shown(p), "")
    assertEqual(#iNS.Learn.Never(), 1)
    w.hear(GEMS)
    assertEqual(#iNS.Learn.Suggestions(), 0, "it stays away")
    click(p.views.buttons.never)
    assertFalse(p.scroll:IsShown())
    p.list.frame:__setGeom(600, 300)
    p.list:Resize()
    local row = p.list.rows[1]
    assertEqual(row.name:GetText() .. ": " .. row.words:GetText(), "Moongem: moongem")
    click(row.allow)
    assertEqual(#iNS.Learn.Never(), 0)
    assertTrue(p.none:IsShown())
    w.hear({ "wts moongem" })
    click(p.views.buttons.open)
    assertEqual(shown(p), "Moongem", "it is suggested again")
end)

test("suggest_not_now", function()
    local iNS = fresh({ heard = GEMS })
    local p = page(iNS)
    click(p.cards[1].later)
    assertEqual(shown(p) .. #iNS.Learn.Never() .. iNS.Learn.Status().later, "01")
end)

test("suggest_empty_state", function()
    local iNS = fresh()
    local p = page(iNS)
    assertTrue(p.none:IsShown())
    assertEqual(p.none:GetText(), "Nothing to suggest right now. New ones appear here as chat goes by.")
    iNS.Learn.SetOn(false)
    iNS.RulesTab.Repaint()
    assertEqual(p.none:GetText(), "Learning is switched off, so nothing is suggested.")
    assertEqual(iNS.Window.Frame().foot.right:GetText(), "Learning: off")
    click(p.views.buttons.never)
    assertTrue(p.none:GetText():find("^Nothing here") ~= nil)
end)

test("suggest_warns_ordinary_chat", function()
    local iNS, _, m = fresh({ closed = true })
    iNS.Learn.Suggestions = function()
        return { { id = "s1", name = "Sample", cond = { any = { { "sample" }, { "mock one", "mock two" } }, none = {} }, tag = "ware", caught = 9, players = 4,
            alsoCatches = 3, examples = { "a sample" } } }
    end
    iNS.Window.Show()
    iNS.Tabs.Select("rules")
    local card = page(iNS).cards[1]
    assertEqual(card.warning:GetText(), "Would also catch 3 ordinary messages. Edit it first.")
    assertTrue(card.warning:IsShown())
    assertEqual(card.boxes[2].text:GetText(), "mock one / mock two")
    assertEqual(card.tag.shown[1].text:GetText(), "Ware")
    m.__fireTimers()
end)

test("suggest_holds_still_under_the_mouse", function()
    local iNS, w, m = fresh({ heard = GEMS })
    local p = page(iNS)
    local over = true
    rawset(p.scroll, "IsMouseOver", function() return over end)
    w.hear(PIES)
    m.__fireTimers()
    assertEqual(shown(p), "Moongem", "no card moves away under the mouse")
    assertEqual(entry(iNS).text:GetText(), "2 suggestions to look at", "but the number says there is more")
    over = false
    m.__fireTimers()
    assertEqual(shown(p), "Sunpie, Moongem", "the strongest first")
end)

test("suggest_draws_nothing_while_closed", function()
    local iNS, w, m = fresh({ heard = GEMS })
    local p, draws = page(iNS), 0
    iNS.Window.Hide()
    local real = iNS.RulesTab.PAGES.suggest.paint
    iNS.RulesTab.PAGES.suggest.paint = function(...) draws = draws + 1 return real(...) end
    w.hear(PIES)
    m.__fireTimers()
    assertEqual(draws, 0)
    iNS.Window.Show()
    assertTrue(draws > 0)
    assertEqual(shown(p), "Sunpie, Moongem")
end)

test("suggest_without_the_library", function()
    local ns = dofile("tests/degraded_env.lua")()
    ns.addon:OnInitialize()
    ns.addon:OnEnable()
    ns.Window.Show()
    ns.Tabs.Select("rules")
    ns.RulesTab.SetPage("suggest")
    ns.Suggest.SetView("never")
    assertTrue(ns.RulesTab.Page("suggest").none:IsShown(), "it opens and says why there is no list")
end)
