-- tests/test_rules_tab.lua — the Rules tab: the list, the three views of a rule, saving and undoing, ready-made lists, a
-- message from the board in the tester, and the export and import pages. Every line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- An enabled addon that ships two tags, two lists and two rules, with the window open on the Rules tab. Its edit boxes hold
-- their text, which the kit's do not.
local function fresh(opts)
    opts = opts or {}
    local asked = {}
    local iNS, m = T.newAddon({ mock = function(mock)
        local create = mock.CreateFrame
        mock.CreateFrame = function(kind, ...)
            local f = create(kind, ...)
            if kind == "EditBox" then
                local held = ""
                rawset(f, "GetText", function() return held end)
                rawset(f, "SetText", function(self, text)
                    held = text
                    local fn = self:GetScript("OnTextChanged")
                    if fn then fn(self, false) end
                end)
            end
            return f
        end
        mock.StaticPopup_Show = function(which, text, _, data) asked[#asked + 1] = { which = which, text = text, data = data } end
    end })
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
                 { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "hide" } },
        lists = { { id = "selling", words = { "wts", "selling" } }, { id = "summon", words = { "summon", "summom" } } },
        rules = opts.rules or { { id = "summons", name = "Summons", when = "{selling} / cheap + {summon} -lf", tags = { "ware" } },
                                { id = "gems", name = "Gems", when = "gem / gems", tags = { "gem" } } },
    }, {}, {}
    iNS.addon:OnInitialize()
    iNS.db.profile.skin.pickerSeen = true
    iNS.addon:OnEnable()
    if not opts.closed then
        iNS.Window.Show()
        iNS.Tabs.Select("rules")
    end
    return iNS, m, asked
end

local function pane(iNS) return iNS.Window.Frame().panes.rules end
local function editor(iNS) return iNS.RulesTab.Page("edit") end

-- What the player does.
local function click(b)
    assertTrue(b:IsShown() and b:IsEnabled() ~= false, "a button that can be pressed")
    b:GetScript("OnClick")(b, "LeftButton")
end
local function typeIn(box, text)
    rawget(box, "SetText")(box, text)
    box:GetScript("OnTextChanged")(box, true)
end
local function addWord(p, row, word)
    local box = p.rows[row].words.add
    typeIn(box, word)
    box:GetScript("OnEnterPressed")(box)
end

local function cond(iNS, id) return iNS.RuleText.Format(iNS.Rules.Get("rules", id).cond) end

-- The words on show in a row.
local function words(p, row)
    local out, strip = {}, p.rows[row].words
    for i = 1, strip.shown do out[i] = strip.pool[i].text:GetText() end
    return table.concat(out, ", ")
end

local function listed(iNS)
    local out = {}
    for i, entry in ipairs(iNS.RulesTab.Items()) do out[i] = iNS.RulesTab.NameOf(entry.item) end
    return table.concat(out, ", ")
end

local function open(iNS, i) iNS.RulesTab.OpenEntry(iNS.RulesTab.Items()[i]) end

test("edit_builder_text_same_rule", function()
    local iNS = fresh()
    local p = editor(iNS)
    assertEqual(listed(iNS), "Summons, Gems")
    assertEqual(p.name:GetText(), "Summons", "the first one is open")
    assertEqual(words(p, 1) .. " | " .. words(p, 2) .. " | " .. words(p, "none"), "{selling}, cheap | {summon} | lf")
    -- clicked together
    addWord(p, 2, "sample port")
    click(p.rows[1].words.pool[2].close)
    addWord(p, "none", "guild, raid")
    click(p.views.buttons.text)
    assertEqual(p.textArea.box:GetText(), '{selling} + {summon} / "sample port" -lf -guild -raid')
    -- and as text, which the builder shows at once
    typeIn(p.textArea.box, "wtb / buying + {summon}")
    click(p.views.buttons.builder)
    assertEqual(words(p, 1) .. " | " .. words(p, 2) .. " | " .. words(p, "none"), "wtb, buying | {summon} | ")
    -- nothing of it is in use before it is saved
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf")
    click(p.save)
    assertEqual(cond(iNS, "summons"), "wtb / buying + {summon}")
    assertFalse(p.save:IsEnabled(), "nothing left to save")
end)

test("edit_side", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    click(p.side.buttons.want)
    assertTrue(tab.Current().dirty)
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf", "not before it is saved")
    -- the text says it, and can change it
    click(p.views.buttons.text)
    assertFalse(p.side:IsShown())
    assertEqual(p.textArea.box:GetText(), "{selling} / cheap + {summon} -lf =wanted")
    typeIn(p.textArea.box, "cheap + {summon} =offer")
    -- a pattern keeps it beside it, and so do the words made from it again
    click(p.views.buttons.regex)
    assertTrue(p.side:IsShown())
    typeIn(p.regexArea.box, "cheap.*summon")
    assertEqual(tab.Current().item.cond.side, "offer")
    click(p.side.buttons.want)
    click(p.side.buttons.either)
    assertEqual(tab.Current().item.cond.side, nil)
    click(p.side.buttons.offer)
    click(p.save)
    assertEqual(iNS.Rules.Get("rules", "summons").cond.side, "offer")
    assertEqual(iNS.Rules.Get("rules", "summons").cond.regex, "cheap.*summon")
end)

test("edit_bad_text_keeps_last_good", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    click(p.views.buttons.text)
    typeIn(p.textArea.box, "wtb / ")
    typeIn(p.textArea.box, 'wtb "')
    assertEqual(p.textArea.box:GetText(), 'wtb "', "what was typed stays as it is")
    assertTrue(p.problem:IsShown() and p.problem:GetText():find("quote") ~= nil, "it says what is wrong")
    assertFalse(p.save:IsEnabled(), "and is not saved")
    local before = iNS.RuleText.Format(tab.Current().item.cond)
    assertTrue(before == "wtb" or before == "{selling} / cheap + {summon} -lf", "the last condition that could be read")
    tab.Save()
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf")
    -- the builder shows the last good one, and the text is there again on the way back
    click(p.views.buttons.builder)
    assertEqual(p.err, nil)
    click(p.views.buttons.text)
    assertEqual(p.textArea.box:GetText(), 'wtb "')
    click(p.undo)
    assertEqual(p.textArea.box:GetText(), "{selling} / cheap + {summon} -lf")
    -- the same for a pattern
    click(p.views.buttons.regex)
    typeIn(p.regexArea.box, "summ(on")
    assertFalse(p.save:IsEnabled())
    assertEqual(iNS.Tester.Explain("wts summon", tab.Current().item).matches[1].rule.name, "Summons", "the last good one still works")
end)

test("edit_words_into_a_pattern", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    click(p.views.buttons.regex)
    -- the client doubles each bar in a box
    assertEqual(p.regexArea.box:GetText(), "(\\b(wts||selling||cheap)\\b.*\\b(summon||summom)\\b||\\b(summon||summom)\\b.*\\b(wts||selling||cheap)\\b)")
    assertEqual(words(p, "none"), "lf", "a pattern has no not, so the words to leave out stay beside it")
    local item = tab.Current().item
    local function hit(line) return #iNS.Tester.Explain(line, item).matches > 0 end
    assertTrue(hit("wts summon"))
    assertTrue(hit("summom here, cheap"), "in any order")
    assertFalse(hit("lf wts summon"))
    assertFalse(hit("wtsx summon"), "whole words")
    -- before it is saved the way back is open, and nothing has changed
    click(p.views.buttons.builder)
    assertEqual(words(p, 1), "{selling}, cheap")
    assertFalse(tab.Current().dirty)
    click(p.views.buttons.regex)
    typeIn(p.regexArea.box, "summ(on||om)")
    assertEqual(tab.Current().item.cond.regex, "summ(on|om)")
    click(p.save)
    assertEqual(iNS.Rules.Get("rules", "summons").cond.regex, "summ(on|om)")
    assertEqual(table.concat(iNS.Rules.Get("rules", "summons").cond.none, ","), "lf")
    -- after that there is none
    click(p.views.buttons.builder)
    assertEqual(tab.Current().view, "regex")
    assertTrue(p.problem:GetText():find("cannot be turned back") ~= nil)
end)

test("edit_when_words_make_no_pattern", function()
    local iNS = fresh()
    local function why(text)
        local out, err = iNS.Rules.ToRegex(iNS.RuleText.Parse(text))
        assertEqual(out, nil, text)
        return err
    end
    assertTrue(why("a + b + c + d"):find("4 rows") ~= nil)
    assertTrue(why("port / summon + {summon}"):find("summon is in two rows") ~= nil)
    -- two phrases that share a word at their ends are both found in "wts summon tanaris"
    assertTrue(why('"wts summon" + "summon tanaris"'):find("summon is in two rows") ~= nil)
    assertTrue(why('"b c d" / x + y + "a b c"'):find("b c is in two rows") ~= nil)
    assertTrue(iNS.Rules.ToRegex(iNS.RuleText.Parse('"wts summon" + "summons tanaris" + "a wt"')) ~= nil, "whole words only")
    assertTrue(why("-lf") ~= nil)
    assertTrue(why("{nolist}") ~= nil)
    local long = {}
    for i = 1, 40 do long[i] = "verylongsampleword" .. i end
    assertTrue(why(table.concat(long, " / ") .. " + b") ~= nil, "longer than a pattern may be")
    -- three rows in all six orders
    local three = iNS.Rules.Compile(iNS.Rules.ToRegex(iNS.RuleText.Parse("a + b + 1.5k")))
    for _, line in ipairs({ "a b 1.5k", "a 1.5k b", "b a 1.5k", "b 1.5k a", "1.5k a b", "1.5k b a" }) do
        assertTrue(iNS.Rules.Test(three, iNS.Clean.Text(line)) ~= nil, line)
    end
    assertEqual(iNS.Rules.Test(three, iNS.Clean.Text("a b 135k")), nil, "a dot is a dot")
end)

test("edit_new_rule", function()
    local iNS, _, asked = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    click(pane(iNS).new)
    assertEqual(listed(iNS), "Summons, Gems, New rule")
    addWord(p, 1, "sample")
    click(p.addRow)
    addWord(p, 2, "ware")
    click(p.save)
    assertTrue(p.problem:GetText():find("name") ~= nil, "it needs a name first")
    typeIn(p.name, "Sample |rule")
    tab.Do(function(d) iNS.Draft.FlipTag(d, "gem") iNS.Draft.FlipChannel(d, "trade") return true end)
    -- another one is looked at meanwhile: the changes stay
    open(iNS, 2)
    open(iNS, 3)
    assertEqual(p.where.text:GetText(), "Trade")
    click(p.save)
    local rule = iNS.Rules.All("rules")[3]
    assertEqual(rule.name .. " " .. iNS.RuleText.Format(rule.cond) .. " " .. rule.tags[1] .. " " .. rule.channels[1],
        "Sample  rule sample + ware gem trade")
    assertEqual(tab.Current().item.id, rule.id, "it stays open")
    -- one's own is asked about before it goes
    click(p.remove)
    assertTrue(iNS.Rules.Get("rules", rule.id) ~= nil)
    asked[1].data()
    assertEqual(iNS.Rules.Get("rules", rule.id), nil)
    assertEqual(listed(iNS), "Summons, Gems")
    -- a new one that is thrown away was never there
    click(pane(iNS).new)
    click(p.undo)
    assertEqual(listed(iNS), "Summons, Gems")
end)

test("edit_keeps_a_lost_tag", function()
    local iNS = fresh()
    iNS.Rules.Remove("tags", "ware")
    iNS.RulesTab.Repaint()
    local p = editor(iNS)
    addWord(p, 1, "sample")
    click(p.save)
    iNS.Rules.Reset("tags", "ware")
    assertEqual(table.concat(iNS.Rules.Get("rules", "summons").tags, ","), "ware")
end)

test("edit_shipped_rule_and_back", function()
    local iNS, _, asked = fresh()
    local p = editor(iNS)
    assertFalse(p.reset:IsShown(), "it is as it came")
    addWord(p, 1, "sample")
    click(p.on)
    assertEqual(iNS.Rules.Get("rules", "summons").enabled, false, "the switch works at once")
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf", "and saves nothing else")
    assertTrue(iNS.RulesTab.Current().dirty)
    click(p.save)
    click(p.reset)
    asked[1].data()
    assertEqual(cond(iNS, "summons") .. " " .. tostring(iNS.Rules.Get("rules", "summons").enabled), "{selling} / cheap + {summon} -lf true")
    -- as it came it goes without a question, to the end of the list, and can be put back
    click(p.remove)
    assertEqual(#asked, 1)
    assertEqual(listed(iNS), "Gems, Summons")
    assertEqual(iNS.Rules.Get("rules", "summons"), nil)
    click(p.reset)
    assertEqual(listed(iNS), "Summons, Gems")
end)

test("edit_word_lists", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    click(pane(iNS).kinds.buttons.lists)
    assertEqual(listed(iNS), "selling, summon")
    assertEqual(words(p, "list"), "wts, selling")
    assertEqual(p.hint:GetText(), "Used by: Summons")
    assertFalse(p.views:IsShown())
    assertFalse(p.name:IsShown(), "a list goes by its name, so that stays")
    addWord(p, "list", "s>")
    addWord(p, "list", "vending")
    click(p.save)
    assertEqual(#iNS.Rules.Match(iNS.Clean.Text("vending summon")), 1)
    click(pane(iNS).new)
    typeIn(p.name, "Summon")
    addWord(p, "list", "sample")
    click(p.save)
    assertTrue(p.problem:GetText():find("already") ~= nil, "it would have written over the other")
    typeIn(p.name, "Sample")
    click(p.save)
    assertEqual(tab.Current().item.id, "sample")
end)

test("edit_suggestion_is_saved_by_its_owner", function()
    local iNS = fresh({ closed = true })
    local got
    iNS.RulesTab.EditNew("rules", { name = "Suggested", cond = iNS.RuleText.Parse("sample"), tags = { "ware" } }, function(item)
        got = item
        return iNS.Rules.Save("rules", item)
    end)
    local p = editor(iNS)
    assertEqual(iNS.Tabs.Active(), "rules")
    assertEqual(p.name:GetText() .. " " .. words(p, 1), "Suggested sample")
    click(p.save)
    assertEqual(got.name, "Suggested")
    assertEqual(#iNS.Rules.All("rules"), 3)
end)

test("tester_from_board_row", function()
    local iNS = fresh({ closed = true })
    iNS.Window.SetLayout("compact")
    iNS.Window.Show()
    local raw = "WTS |cffa335ee|Hitem:1::::::::60|h[Sample Gem]|h|r"
    local msg = { sender = "Mocka", raw = raw, channel = "trade", kind = "chat" }
    local row = iNS.Store.File(msg, iNS.Clean.Text(raw), { "gem" }, iNS.Compat.ServerTime())
    local test_
    for _, r in ipairs(iNS.Board.MenuRows(row)) do if r.value == "test" then test_ = r end end
    test_.onClick()
    assertEqual(iNS.Window.Layout() .. " " .. iNS.Tabs.Active(), "full rules")
    local p = editor(iNS)
    assertEqual(p.tester.box:GetText(), raw, "the message as it was, its links whole")
    assertEqual(p.name:GetText(), "Gems", "with the rule that matches it")
    assertEqual(p.tester.lines[1]:GetText(), "Chat hides it, and the board lists it.")
    assertEqual(p.tester.lines[2]:GetText(), "Gems matches because of “gem”")
    -- an addon's line has its tag from no rule
    for _, r in ipairs(iNS.Board.MenuRows({ id = 5, addon = "Sample", sender = "Sample", count = 1, raw = "x", text = "x", tags = {}, last = 0 })) do
        assertTrue(r.value ~= "test")
    end
end)

test("rules_tab_says_a_rule_was_stopped", function()
    local iNS, m = fresh({ rules = { { id = "slow", name = "Slow", regex = "(a+)+b", tags = { "ware" } } } })
    local list = pane(iNS).list
    list.frame:__setGeom(230, 300)
    list:Resize()
    assertEqual(list.rows[1].state:GetText(), "")
    local line = iNS.Clean.Text(("a"):rep(60) .. " b")
    for _ = 1, iNS.Rules.MAX_STOPS do iNS.Rules.Match(line) end
    assertEqual(list.rows[1].state:GetText(), "", "not while a message is being judged")
    m.__fireTimers()
    assertEqual(list.rows[1].state:GetText(), "stopped")
    assertTrue(editor(iNS).problem:GetText():find("too slow") ~= nil)
    assertTrue(iNS.Window.Frame().foot ~= nil)
end)

test("rules_tab_shares", function()
    local iNS, m = fresh()
    local tab = iNS.RulesTab
    click(pane(iNS).export)
    assertFalse(tab.Page("export").area:IsShown(), "nothing to give away yet")
    iNS.Rules.Save("rules", { name = "Sample rule", cond = iNS.RuleText.Parse("sample"), tags = { "ware" } })
    tab.Repaint()
    local s = tab.Page("export").area.box:GetText()
    assertTrue(s:find("^!ChatSorter:1!") ~= nil)
    -- more than a string can hold: it says so in the string's place
    local many = {}
    for i = 1, 2001 do many[i] = "word" .. i end
    iNS.Rules.Save("lists", { id = "sample", words = many })
    tab.Repaint()
    assertFalse(tab.Page("export").area:IsShown())
    assertTrue(tab.Page("export").none:GetText():find("more rules") ~= nil)

    local other, mock = fresh()
    click(pane(other).import)
    local p = other.RulesTab.Page("import")
    assertFalse(p.take:IsEnabled())
    typeIn(p.area.box, s)
    mock.__fireTimers()
    assertEqual(#other.Rules.All("rules"), 2, "nothing is changed yet")
    p.list.frame:__setGeom(400, 200)
    p.list:Resize()
    assertEqual(p.list.rows[1].text:GetText(), "New rule: Sample rule")
    click(p.take)
    assertEqual(other.Rules.All("rules")[3].name, "Sample rule")
    typeIn(p.area.box, "nonsense")
    mock.__fireTimers()
    assertTrue(p.head:GetText():find("no Chat Sorter string") ~= nil)
    assertFalse(p.take:IsEnabled())
    m.__fireTimers()
end)

test("rules_tab_without_the_library", function()
    local ns = dofile("tests/degraded_env.lua")()
    ns.addon:OnInitialize()
    ns.addon:OnEnable()
    ns.Window.Show()
    ns.Tabs.Select("rules")
    ns.RulesTab.New()
    ns.RulesTab.SetPage("export")
    ns.RulesTab.SetPage("import")
    ns.RulesTab.SetKind("lists")
    assertTrue(ns.RulesTab.Page("edit") ~= nil, "it opens, without its list")
end)
