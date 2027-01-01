-- tests/test_rules_tab.lua — the Rules tab: the lines and their squares, a rule as a sentence, as text and as a pattern, what
-- is under More, saving and undoing, ready-made lists, the tester, and the export and import pages. Every line and name here
-- is made up.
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
        lists = opts.lists or { { id = "selling", words = { "wts", "selling" } }, { id = "summon", words = { "summon", "summom" } } },
        rules = opts.rules or { { id = "summons", name = "Summons", when = "{selling} / cheap + {summon} -lf", tags = { "ware" } },
                                { id = "gems", name = "Gems", when = "gem / gems", tags = { "gem" } } },
    }, {}, {}
    iNS.addon:OnInitialize()
    if opts.own then T.ownRule(iNS, opts.own) end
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

-- A row of the menu a button opens, by its value, and by those of the levels above it.
local function menuRow(iNS, button, ...)
    local rows
    local real = iNS.ContextMenu
    iNS.ContextMenu = function(_, got) rows = got end
    click(button)
    iNS.ContextMenu = real
    local row
    for _, value in ipairs({ ... }) do
        row = nil
        for _, each in ipairs(rows or {}) do if each.value == value then row = each end end
        rows = row and row.submenu
    end
    return row
end
-- What stands under More, or a press on it.
local function under(iNS, ...) return menuRow(iNS, editor(iNS).more, ...) end
local function more(iNS, ...)
    local row = under(iNS, ...)
    assertTrue(row ~= nil and not row.disabled, "under More: " .. tostring((select(select("#", ...), ...))))
    row.onClick(row.value, row)
end

-- The lines of the list as drawn.
local function drawnRows(iNS)
    local list = pane(iNS).list
    list.frame:__setGeom(230, 300)
    list:Resize()
    return list.rows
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
    assertEqual(p.title:GetText(), "Summons", "the first one is open")
    assertFalse(p.name:IsShown(), "its name is not a box")
    assertEqual(p.rows[1].caption:GetText() .. "; " .. p.rows[2].caption:GetText() .. "; " .. p.rows.none.caption:GetText(),
        "If it says any of; and any of; but not")
    assertEqual(words(p, 1) .. " | " .. words(p, 2) .. " | " .. words(p, "none"), "{selling}, cheap | {summon} | lf")
    -- clicked together
    addWord(p, 2, "sample port")
    click(p.rows[1].words.pool[2].close)
    addWord(p, "none", "guild, raid")
    more(iNS, "text")
    assertEqual(p.textArea.box:GetText(), '{selling} + {summon} / "sample port" -lf -guild -raid')
    -- and as text, which the builder shows at once
    typeIn(p.textArea.box, "wtb / buying + {summon}")
    more(iNS, "builder")
    assertEqual(words(p, 1) .. " | " .. words(p, 2) .. " | " .. words(p, "none"), "wtb, buying | {summon} | ")
    -- nothing of it is in use before it is saved
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf")
    click(p.save)
    assertEqual(cond(iNS, "summons"), "wtb / buying + {summon}")
    assertFalse(p.save:IsShown(), "nothing left to save")
end)

test("edit_side", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    click(p.side.buttons.want)
    assertTrue(tab.Current().dirty)
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf", "not before it is saved")
    -- the text says it, and can change it
    more(iNS, "text")
    assertFalse(p.side:IsShown())
    assertEqual(p.textArea.box:GetText(), "{selling} / cheap + {summon} -lf =wanted")
    typeIn(p.textArea.box, "cheap + {summon} =offer")
    -- a pattern keeps it beside it, and so do the words made from it again
    more(iNS, "regex")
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
    more(iNS, "text")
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
    more(iNS, "builder")
    assertEqual(p.err, nil)
    more(iNS, "text")
    assertEqual(p.textArea.box:GetText(), 'wtb "')
    click(p.undo)
    assertTrue(p.rows[1]:IsShown(), "a sentence again")
    more(iNS, "text")
    assertEqual(p.textArea.box:GetText(), "{selling} / cheap + {summon} -lf")
    -- the same for a pattern
    more(iNS, "regex")
    typeIn(p.regexArea.box, "summ(on")
    assertFalse(p.save:IsEnabled())
    assertEqual(iNS.Tester.Explain("wts summon", tab.Current().item).matches[1].rule.name, "Summons", "the last good one still works")
end)

test("edit: what was changed beside a pattern stays, and stays unsaved, when the words come back", function()
    -- red under: the draft going back to "not changed", with its new tag thrown away at the next change of the rules
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    more(iNS, "regex")
    iNS.Draft.FlipTag(tab.Current(), "junk")
    more(iNS, "builder")
    assertTrue(tab.Current().dirty, "a tag")
    assertTrue(p.save:IsShown())
    click(p.undo)
    more(iNS, "regex")
    click(p.side.buttons.want)
    more(iNS, "builder")
    assertTrue(tab.Current().dirty, "the side")
    assertEqual(tab.Current().item.cond.side, "want")
    click(p.undo)
    more(iNS, "regex")
    iNS.Draft.AddWord(tab.Current(), "none", "sample")
    more(iNS, "text")
    assertTrue(tab.Current().dirty, "a word to leave out")
    assertEqual(p.textArea.box:GetText(), "{selling} / cheap + {summon} -lf -sample")
    click(p.save)
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf -sample")
    more(iNS, "regex")
    iNS.Draft.FlipChannel(tab.Current(), "trade")
    more(iNS, "builder")
    assertTrue(tab.Current().dirty, "a channel")
    click(p.undo)
    more(iNS, "regex")
    typeIn(p.regexArea.box, "summ")
    more(iNS, "builder")
    assertFalse(tab.Current().dirty, "the pattern itself is dropped")
end)

test("edit_words_into_a_pattern", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    more(iNS, "regex")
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
    more(iNS, "builder")
    assertEqual(words(p, 1), "{selling}, cheap")
    assertFalse(tab.Current().dirty)
    more(iNS, "regex")
    typeIn(p.regexArea.box, "summ(on||om)")
    assertEqual(tab.Current().item.cond.regex, "summ(on|om)")
    click(p.save)
    assertEqual(iNS.Rules.Get("rules", "summons").cond.regex, "summ(on|om)")
    assertEqual(table.concat(iNS.Rules.Get("rules", "summons").cond.none, ","), "lf")
    -- after that there is none
    more(iNS, "builder")
    assertEqual(tab.Current().view, "regex")
    assertTrue(p.problem:GetText():find("cannot be turned back") ~= nil)
end)

-- red under: \b on both sides of a number, which finds 5k in 1.5k
test("edit_numbers_into_a_pattern", function()
    local iNS = fresh()
    local function both(text, line)
        local asWords, c = iNS.RuleText.Parse(text), iNS.Clean.Text(line)
        local as = assert(iNS.Rules.ToRegex(asWords))
        local a, b = iNS.Rules.Test(iNS.Rules.Compile(asWords), c), iNS.Rules.Test(iNS.Rules.Compile(as), c)
        assertEqual(b ~= nil, a ~= nil, text .. " in " .. line)
        return b
    end
    assertEqual(both("5k", "wts 1.5k"), nil)
    assertEqual(both("5k", "wts 5k")[1], "5k", "the tester shows the word without its spaces")
    assertEqual(both("wts + 10", "wts 2.10"), nil)
    -- every rule of these finds the same in every line of these words, as words and as a pattern
    local said, found = { "5k", "1.5k", "10", "2.10", "wts" }, 0
    local rules = { "5k", "5k / 10", "wts + 10", "10 + 5k", "1.5k", '"wts 10" + 5k', '"10 5k" / 2.10 + wts', "wts + 5k + 10", "wts" }
    for i = 0, 5 ^ 3 - 1 do
        local line = said[i % 5 + 1] .. " " .. said[math.floor(i / 5) % 5 + 1] .. " " .. said[math.floor(i / 25) + 1]
        for _, text in ipairs(rules) do if both(text, line) then found = found + 1 end end
    end
    assertTrue(found > 100)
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
    more(iNS, "row")
    addWord(p, 2, "ware")
    click(p.save)
    assertTrue(p.problem:GetText():find("name") ~= nil, "it needs a name first")
    typeIn(p.name, "Sample |rule")
    tab.Do(function(d) iNS.Draft.FlipTag(d, "gem") iNS.Draft.FlipChannel(d, "trade") return true end)
    -- another one is looked at meanwhile: the changes stay
    open(iNS, 2)
    assertFalse(p.where:IsShown(), "a rule that looks everywhere does not say so")
    open(iNS, 3)
    assertEqual(p.where.text:GetText(), "Trade")
    click(p.save)
    local rule = iNS.Rules.All("rules")[3]
    assertEqual(rule.name .. " " .. iNS.RuleText.Format(rule.cond) .. " " .. rule.tags[1] .. " " .. rule.channels[1],
        "Sample  rule sample + ware gem trade")
    assertEqual(tab.Current().item.id, rule.id, "it stays open")
    -- one's own is asked about before it goes
    more(iNS, "remove")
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
    assertEqual(under(iNS, "reset"), nil, "it is as it came")
    addWord(p, 1, "sample")
    click(drawnRows(iNS)[1].square)
    assertEqual(iNS.Rules.Get("rules", "summons").enabled, false, "the switch works at once")
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf", "and saves nothing else")
    assertTrue(iNS.RulesTab.Current().dirty)
    click(p.save)
    more(iNS, "reset")
    asked[1].data()
    assertEqual(cond(iNS, "summons") .. " " .. tostring(iNS.Rules.Get("rules", "summons").enabled), "{selling} / cheap + {summon} -lf true")
    -- as it came it goes without a question, and can be put back: from its page, and later from under More
    more(iNS, "remove")
    assertEqual(#asked, 1)
    assertEqual(listed(iNS), "Gems")
    assertEqual(iNS.Rules.Get("rules", "summons"), nil)
    assertEqual(p.title:GetText(), "Summons")
    assertFalse(p.tester:IsShown())
    click(p.putBack)
    assertEqual(listed(iNS), "Summons, Gems")
    assertFalse(p.putBack:IsShown())
    assertEqual(under(iNS, "removed"), nil)
    more(iNS, "remove")
    open(iNS, 1)
    more(iNS, "removed", "summons")
    assertEqual(listed(iNS), "Summons, Gems")
    assertEqual(p.title:GetText(), "Summons")
end)

-- red under: a question that acts on whatever the tab shows when Yes is pressed. A list here has the id of the rule.
test("rules_question_keeps_what_it_was_asked_about", function()
    local iNS, _, asked = fresh({ rules = { { id = "summon", name = "Summons", when = "{selling} + {summon}", tags = { "ware" } },
                                            { id = "gems", name = "Gems", when = "gem", tags = { "gem" } } } })
    local p, tab = editor(iNS), iNS.RulesTab
    local function change(words_, row)
        addWord(p, row, words_)
        click(p.save)
    end
    change("sample", 1)
    more(iNS, "lists")
    open(iNS, 2)
    change("sample port", "list")
    local function theList() return table.concat((iNS.Rules.Get("lists", "summon") or { words = { "gone" } }).words, ",") end
    local list = theList()
    -- the reset
    click(pane(iNS).back)
    more(iNS, "reset")
    more(iNS, "lists")
    asked[1].data()
    assertEqual(theList(), list, "the list keeps the player's words")
    assertEqual(cond(iNS, "summon"), "{selling} + {summon}", "and the rule is as it came")
    assertEqual(tab.Kind() .. " " .. p.title:GetText(), "lists summon", "the player stays where they went")
    -- and Remove
    click(pane(iNS).back)
    change("sample", 1)
    more(iNS, "remove")
    more(iNS, "lists")
    asked[2].data()
    assertEqual(theList(), list)
    assertEqual(iNS.Rules.Get("rules", "summon"), nil)
    assertEqual(tab.Kind() .. " " .. p.title:GetText(), "lists summon")
    click(pane(iNS).back)
    assertTrue(p.putBack:IsShown(), "the rule's own page says that it was removed")
    -- a rule that was opened meanwhile stays open
    click(p.putBack)
    change("sample", 1)
    more(iNS, "remove")
    tab.OpenRule("gems")
    asked[3].data()
    assertEqual(p.title:GetText() .. ": " .. listed(iNS), "Gems: Gems")
end)

test("rules_a_word_that_was_not_added_stays_behind", function()
    local iNS = fresh()
    local p = editor(iNS)
    local box = p.rows[1].words.add
    typeIn(box, "cheap")
    open(iNS, 2)
    -- red under: one box for all rules that is never emptied
    assertEqual(box:GetText(), "", "it was for the other rule")
    typeIn(box, "sample")
    iNS.RulesTab.Repaint()
    assertEqual(box:GetText(), "sample", "it stays while its rule is open")
    click(pane(iNS).new)
    addWord(p, 1, "sample")
    iNS.RulesTab.Do(function(d) d.item.name = "Sample" iNS.Draft.FlipTag(d, "gem") return true end)
    typeIn(box, "more")
    click(p.save)
    assertEqual(iNS.RulesTab.Current().item.name .. ": " .. box:GetText(), "Sample: more", "and when its rule is saved for the first time")
end)

test("rules_try_leaves_the_page_of_a_removed_rule", function()
    local iNS = fresh()
    local p = editor(iNS)
    more(iNS, "remove")
    assertFalse(p.tester:IsShown())
    -- red under: a removed rule taken for one that is open, whose page has no tester
    iNS.RulesTab.TryMessage("a gem")
    assertTrue(p.tester:IsShown())
    assertEqual(p.title:GetText() .. ": " .. p.tester.answer:GetText(), "Gems: This rule catches it.")
    iNS.RulesTab.PutBack("summons")
    more(iNS, "remove")
    iNS.RulesTab.TryMessage("nothing any rule knows")
    assertEqual(p.title:GetText() .. ": " .. p.tester.answer:GetText(), "Gems: This rule does not catch it.", "without a match, the first there is")
    -- a rule that is open stays
    iNS.RulesTab.OpenRule("gems")
    iNS.Rules.Reset("rules", "summons")
    iNS.RulesTab.TryMessage("wts summon")
    assertEqual(p.title:GetText(), "Gems")
end)

test("rules_a_list_is_known_however_it_is_typed", function()
    local iNS = fresh()
    local p = editor(iNS)
    open(iNS, 2)
    addWord(p, 1, "{ Summon }")
    click(p.save)
    -- red under: names held together letter by letter
    assertEqual(under(iNS, "list", 1, "summon").selected(), true, "the tick")
    more(iNS, "list", 1, "summon")
    assertEqual(words(p, 1), "gem, gems", "a click takes it out")
    more(iNS, "lists")
    open(iNS, 2)
    assertEqual(p.hint:GetText(), "Used by: Summons, Gems")
end)

test("rules_price_stands_among_the_lists", function()
    local iNS, m, asked = fresh()
    local p = editor(iNS)
    open(iNS, 2)
    local row = under(iNS, "list", 1, "price")
    assertFalse(row.selected())
    row.onClick()
    assertTrue(row.selected())
    assertEqual(words(p, 1), "gem, gems, {price}")
    assertEqual(p.problem:IsShown(), false, "it is no list that is missing")
    local said
    local tip = m.LibStub("LibKa0s-Tooltip-1.0")
    local real = tip.ShowLines
    tip.ShowLines = function(_, _, lines) said = lines[1] end
    local chip = p.rows[1].words.pool[3]
    chip:GetScript("OnEnter")(chip)
    tip.ShowLines = real
    assertEqual(said, "Any price: 5g, 50 silver, 2.5k.")
    typeIn(p.tester.box, "sample 2g 50s")
    assertEqual(p.tester.answer:GetText(), "This rule catches it.")
    click(p.save)
    -- a list that an earlier build saved under that name takes nobody's place, says so, and can be removed
    iNS.db.global.content.lists.price = { own = true, words = { "coin" } }
    iNS.Rules.Save("lists", { id = "mock", words = { "mock" } })
    more(iNS, "lists")
    assertEqual(listed(iNS), "mock, price, selling, summon")
    open(iNS, 2)
    assertEqual(drawnRows(iNS)[2].state:GetText(), "check it")
    assertEqual(p.hint:GetText(), "No rule uses this list yet.")
    assertEqual(p.problem:GetText(), "{price} always means the price of a message, so no rule can use this list. Make a new one with another name and remove this one.")
    click(pane(iNS).back)
    open(iNS, 2)
    assertEqual(under(iNS, "list", 1, "price").tooltip, "Any price: 5g, 50 silver, 2.5k.")
    assertTrue(under(iNS, "list", 1, "price").selected())
    more(iNS, "lists")
    open(iNS, 2)
    more(iNS, "remove")
    asked[#asked].data()
    assertEqual(listed(iNS), "mock, selling, summon")
end)

test("rules_a_list_cannot_be_called_price", function()
    local iNS = fresh()
    local p = editor(iNS)
    more(iNS, "lists")
    click(pane(iNS).new)
    typeIn(p.name, "Price")
    local why = "{price} always means the price of a message, so a list cannot have this name. Give it another one."
    assertEqual(p.problem:GetText(), why, "while the name is typed")
    addWord(p, "list", "coin")
    click(p.save)
    assertEqual(p.problem:GetText(), why)
    assertEqual(iNS.Rules.Get("lists", "price"), nil)
    typeIn(p.name, "coins")
    assertFalse(p.problem:IsShown())
    click(p.save)
    assertEqual(table.concat(iNS.Rules.Get("lists", "coins").words, ","), "coin")
end)

test("rules_import_says_what_it_leaves_out", function()
    local iNS, m = fresh()
    local a = T.newAddon()
    a.addon:OnInitialize()
    a.db.global.content.lists.price = { own = true, words = { "coin" } }
    a.Rules.Save("rules", { name = "Sample rule", cond = a.RuleText.Parse("sample + {price}"), tags = { "goods" } })
    local s = a.Share.Export()
    more(iNS, "import")
    local p = iNS.RulesTab.Page("import")
    typeIn(p.area.box, s)
    m.__fireTimers()
    local without = "The list price is left out: {price} always means any price."
    assertEqual(p.head:GetText(), "This will change: " .. without)
    click(p.take)
    typeIn(p.area.box, s)
    m.__fireTimers()
    assertEqual(p.head:GetText(), "You have the rest of this already. " .. without)
    assertFalse(p.take:IsEnabled())
end)

test("rules_a_list_for_the_beginning_says_so", function()
    local iNS = fresh({ lists = { { id = "opens", first = true, words = { "want to buy" } }, { id = "selling", words = { "wts" } } } })
    local p = editor(iNS)
    more(iNS, "lists")
    assertEqual(p.opens:IsShown() and p.opens:GetText(), "These count only at the beginning of a message.")
    open(iNS, 2)
    assertFalse(p.opens:IsShown())
end)

test("rules_throw_away_says_what_it_does", function()
    local iNS, m = fresh()
    local p = editor(iNS)
    local said
    local tip = m.LibStub("LibKa0s-Tooltip-1.0")
    local real = tip.ShowLines
    tip.ShowLines = function(_, _, lines) said = lines[1] end
    addWord(p, 1, "sample")
    p.undo:GetScript("OnEnter")(p.undo)
    local undo = said
    click(pane(iNS).new)
    p.undo:GetScript("OnEnter")(p.undo)
    tip.ShowLines = real
    assertEqual(undo, "Back to how it was last saved.")
    -- red under: the tooltip of Undo on a rule that never was saved
    assertEqual(p.undo.text:GetText() .. ": " .. tostring(said), "Throw away: It was never saved, so it is gone then.")
end)

test("rules_words_are_measured_again_after_a_change_of_looks", function()
    local iNS, m = fresh()
    local chip = editor(iNS).rows[1].words.pool[2]
    local measured, wide, font = 0, nil, 40
    rawset(chip.text, "GetUnboundedStringWidth", function() measured = measured + 1 return font end)
    rawset(chip, "SetWidth", function(_, w) wide = w end)
    iNS.RulesTab.Repaint()
    assertEqual(measured, 0, "the same word in the same looks is not")
    m.LibStub("LibKa0s-Skin-1.0"):__NotifyLooks("ChatSorter")
    -- red under: a width that only a new word changes
    assertEqual(measured, 1)
    local before = wide
    font = 70
    m.LibStub("LibKa0s-Skin-1.0"):__NotifyLooks("ChatSorter")
    assertEqual(wide - before, 30)
end)

test("edit_word_lists", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    assertFalse(pane(iNS).back:IsShown())
    more(iNS, "lists")
    assertFalse(p.tester:IsShown(), "a list is no rule to try a message on")
    assertEqual(listed(iNS), "selling, summon")
    assertEqual(words(p, "list"), "wts, selling")
    assertEqual(p.hint:GetText(), "Used by: Summons")
    assertEqual(under(iNS, "text"), nil)
    assertFalse(p.name:IsShown(), "a list goes by its name, so that stays")
    assertFalse(drawnRows(iNS)[1].square:IsShown(), "and has no switch")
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
    more(iNS, "remove")
    click(pane(iNS).back)
    assertEqual(listed(iNS), "Summons, Gems")
    assertTrue(drawnRows(iNS)[1].square:IsShown())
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
    iNS.Window.Show()
    local raw = "WTS |cffa335ee|Hitem:1::::::::60|h[Sample Gem]|h|r"
    local msg = { sender = "Mocka", raw = raw, channel = "trade", kind = "chat" }
    local row = iNS.Store.File(msg, iNS.Clean.Text(raw), { "gem" }, iNS.Compat.ServerTime())
    local test_
    for _, r in ipairs(iNS.Board.MenuRows(row)) do if r.value == "test" then test_ = r end end
    test_.onClick()
    assertEqual(iNS.Tabs.Active(), "rules")
    local p = editor(iNS)
    assertEqual(p.tester.box:GetText(), raw, "the message as it was, its links whole")
    assertEqual(p.title:GetText(), "Gems", "with the rule that matches it")
    assertEqual(p.tester.answer:GetText(), "This rule catches it.")
    assertEqual(p.tester.lines[1]:GetText(), "Chat hides it, and the board lists it.")
    assertEqual(p.tester.lines[2]:GetText(), "Gems matches because of “gem”")
end)

-- ── rules for what other addons print ───────────────────────────────────────────────────────

local ADDON_RULES = {
    { id = "summons", name = "Summons", when = "{selling} / cheap + {summon} -lf =offer", tags = { "ware" }, channels = { "trade" } },
    { id = "all", name = "All lines", source = "addon", tags = { "gem" } },
    { id = "reports", name = "Reports", when = "damage / dps -error", source = "addon", addons = { "MockTalker", "MockGone" }, tags = { "ware" } },
}

local function captions(p)
    local out = {}
    for _, fs in ipairs({ p.lookLabel, p.fromLabel, p.areaLabel, p.sideLabel, p.whereLabel }) do
        if fs:IsShown() then out[#out + 1] = fs:GetText() end
    end
    for _, row in ipairs({ 1, 2, "none" }) do
        local r = p.rows[row]
        if r and r:IsShown() then out[#out + 1] = r.caption:GetText() end
    end
    return table.concat(out, "; ")
end

-- The addons on show in the sentence, and what the button after them says.
local function from(p)
    local out = {}
    for i = 1, p.from.shown do out[i] = p.from.pool[i].text:GetText() end
    out[#out + 1] = "[" .. p.from.add.text:GetText() .. "]"
    return table.concat(out, ", ")
end

-- A line an addon printed, on the board.
local function printed(iNS, addon, raw)
    return iNS.Store.File({ kind = "addon", addon = addon, raw = raw }, iNS.Clean.Text(raw), { "gem" }, iNS.Compat.ServerTime())
end

local function boardRow(iNS, row, value)
    for _, r in ipairs(iNS.Board.MenuRows(row)) do if r.value == value then return r end end
end

test("rules tab: look at says whose lines, and changes the sentence", function()
    local iNS = fresh({ rules = ADDON_RULES })
    local p = editor(iNS)
    assertEqual(captions(p), "Look at; and it is; but only in; If it says any of; and any of; but not")
    assertTrue(p.look.buttons.players.on and not p.look.buttons.addon.on)
    assertFalse(p.from:IsShown())
    open(iNS, 2)
    assertEqual(captions(p), "Look at; from; and says any of; but not")
    assertTrue(p.look.buttons.addon.on and not p.look.buttons.players.on)
    assertEqual(from(p), "[Any addon]")
    assertEqual(p.rows[1].words.add.hint:GetText(), "Any words", "without a word it takes every line")
    assertEqual(p.tester.box.hint:GetText(), "Paste a line to try this rule")
    assertFalse(p.problem:IsShown(), "which is no fault")
    addWord(p, 1, "sample")
    assertEqual(p.rows[1].words.add.hint:GetText(), "+ word")
    open(iNS, 3)
    assertEqual(from(p), "MockTalker, MockGone, [+ addon]")
    -- channels and alerts are for what players say
    assertEqual(under(iNS, "where"), nil)
    assertEqual(under(iNS, "alert"), nil)
    assertTrue(under(iNS, "list", 1) ~= nil and under(iNS, "list", 1).label:find("and says any of", 1, true) ~= nil)
    -- a new rule is for players to begin with
    click(pane(iNS).new)
    assertTrue(p.look.buttons.players.on)
    assertEqual(p.tester.box.hint:GetText(), "Paste a message to try this rule")
end)

test("rules tab: changed to addons the side and channels go, and undo brings them back", function()
    local iNS = fresh({ rules = ADDON_RULES })
    iNS.Rules.Save("lists", { id = "offers", words = { "wts" } })      -- what tells the side
    local p, tab = editor(iNS), iNS.RulesTab
    click(p.look.buttons.players)
    assertFalse(p.save:IsShown(), "it was so already")
    click(p.look.buttons.addon)
    assertEqual(captions(p), "Look at; from; and says any of; and any of; but not")
    local item = tab.Current().item
    assertEqual(item.cond.side, nil)
    assertEqual(item.channels, nil)
    assertEqual(#iNS.Rules.Match(iNS.Clean.Text("wts summon"), "trade"), 1, "nothing before it is saved")
    click(p.undo)
    assertEqual(p.where.text:GetText(), "Trade")
    assertTrue(p.side.buttons.offer.on and p.look.buttons.players.on)
    -- a press on the wrong button is taken back by the other
    click(p.look.buttons.addon)
    menuRow(iNS, p.from.add, "any").onClick()
    iNS.Draft.FlipAddon(tab.Current(), "MockTalker")
    click(p.look.buttons.players)
    assertEqual(tab.Current().item.cond.side .. " " .. tab.Current().item.channels[1] .. " " .. tostring(tab.Current().item.addons), "offer trade nil")
    click(p.look.buttons.addon)
    assertEqual(from(p), "MockTalker, [+ addon]")
    click(p.save)
    local rule = iNS.Rules.Get("rules", "summons")
    assertEqual(rule.source .. " " .. rule.addons[1] .. " " .. tostring(rule.channels) .. " " .. tostring(rule.cond.side), "addon MockTalker nil nil")
    assertEqual(#iNS.Rules.Match(iNS.Clean.Text("wts summon"), "trade"), 0)
    assertEqual(#iNS.Rules.MatchAddon(iNS.Clean.Text("wts summon"), "MockTalker"), 2)
end)

test("rules tab: addons are picked, taken off, and one not installed stays", function()
    local iNS, m = fresh({ rules = ADDON_RULES })
    local loaded = { "ChatSorter", "mockTools", "MockTalker", "MockOff" }
    m.C_AddOns.GetNumAddOns = function() return #loaded end
    m.C_AddOns.GetAddOnInfo = function(i) return loaded[i] end
    m.C_AddOns.IsAddOnLoaded = function(i) return loaded[i] ~= "MockOff" end
    printed(iNS, "MockPrinter", "a sample")
    open(iNS, 3)
    local p, tab = editor(iNS), iNS.RulesTab
    local function names()
        local rows, real = nil, iNS.ContextMenu
        iNS.ContextMenu = function(_, got) rows = got end
        click(p.from.add)
        iNS.ContextMenu = real
        local out = {}
        for i, row in ipairs(rows) do out[i] = row.label .. (row.selected and row.selected() and "*" or "") end
        return table.concat(out, ", "), rows
    end
    assertEqual((names()), "Any addon, MockGone*, MockPrinter, MockTalker*, mockTools", "loaded, on the board or picked, and not this one")
    menuRow(iNS, p.from.add, "mockTools").onClick()
    assertEqual(from(p), "MockTalker, MockGone, mockTools, [+ addon]")
    click(p.from.pool[1].close)
    assertEqual(from(p), "MockGone, mockTools, [+ addon]")
    click(p.save)
    assertEqual(table.concat(iNS.Rules.Get("rules", "reports").addons, " "), "MockGone mockTools")
    menuRow(iNS, p.from.add, "any").onClick()
    assertEqual(from(p), "[Any addon]")
    assertEqual(tab.Current().item.addons, nil)
    click(p.undo)
    click(p.from.pool[2].close)
    click(p.from.pool[1].close)
    assertEqual(from(p), "[Any addon]", "the last one taken out means any")
    -- a menu does not scroll, so many are in menus of their own
    for i = 1, 45 do loaded[i] = ("Mock%02d"):format(i) end
    local said, rows = names()
    assertEqual(said, "Any addon*, Mock01 to Mock20, Mock21 to Mock40, Mock41 to MockPrinter")
    assertEqual(#rows[2].submenu .. " " .. #rows[4].submenu, "20 6")
end)

test("rules tab: the mark in the list gives way to a state", function()
    local iNS = fresh({ rules = { ADDON_RULES[1], ADDON_RULES[2] },
        own = { id = "slow", name = "Slow", cond = { regex = "(a+)+b" }, source = "addon", tags = { "ware" } } })
    local rows, p = drawnRows(iNS), editor(iNS)
    assertEqual(rows[1].state:GetText() .. "|" .. rows[2].state:GetText() .. "|" .. rows[3].state:GetText(), "|addons|addons")
    assertEqual(rows[2].stateColor, "muted")
    open(iNS, 2)
    addWord(p, 1, "sample")
    assertEqual(rows[2].state:GetText(), "not saved")
    click(p.undo)
    assertEqual(rows[2].state:GetText(), "addons")
    for _ = 1, iNS.Rules.MAX_STOPS do iNS.Rules.MatchAddon(iNS.Clean.Text(("a"):rep(60) .. " b")) end
    iNS.RulesTab.Repaint()
    assertEqual(rows[3].state:GetText(), "stopped")
    iNS.Rules.Remove("tags", "gem")
    iNS.RulesTab.Repaint()
    assertEqual(rows[2].state:GetText(), "check it")
end)

test("rules tab: changed to players without words it says why it cannot be saved", function()
    local iNS = fresh({ rules = ADDON_RULES })
    local p = editor(iNS)
    open(iNS, 2)
    click(p.look.buttons.players)
    assertTrue(p.problem:GetText():find("no words to look for", 1, true) ~= nil)
    assertEqual(p.rows[1].words.add.hint:GetText(), "+ word")
    click(p.save)
    assertTrue(p.problem:GetText():find("needs a word to look for", 1, true) ~= nil)
    assertEqual(iNS.Rules.Get("rules", "all").source, "addon", "it is not saved")
    assertTrue(p.save:IsShown())
    addWord(p, 1, "sample")
    click(p.save)
    assertEqual(iNS.Rules.Get("rules", "all").source, nil)
    assertEqual(#iNS.Rules.Match(iNS.Clean.Text("a sample")), 1)
end)

test("rules tab: the tester answers for an addon's line", function()
    local iNS = fresh({ rules = ADDON_RULES, closed = true })
    iNS.Rules.Save("lists", { id = "offers", words = { "wts" } })
    local row = printed(iNS, "MockGone", "MockGone: 12 dps")
    iNS.Window.Show()
    iNS.Tabs.Select("rules")
    local p, t = editor(iNS), editor(iNS).tester
    -- Test on the board: a rule for players has nothing to say about it, so the first that matches opens
    boardRow(iNS, row, "test").onClick()
    assertEqual(p.title:GetText(), "All lines")
    assertEqual(t.answer:GetText(), "This rule catches it.")
    assertEqual(t.lines[2]:GetText(), "All lines matches every line")
    assertEqual(t.lines[3]:GetText(), "Reports matches because of “dps” (only from MockTalker, MockGone)")
    -- it is tried as what the addon that printed it says, though the rule names another first
    iNS.AddonLines.SetChat("MockGone", "show")
    open(iNS, 3)
    assertEqual(t.answer:GetText(), "This rule catches it, but only from MockTalker, MockGone.")
    assertEqual(t.lines[1]:GetText(), "Chat shows it, and the board lists it.")
    -- a pasted one as the first it names
    typeIn(t.box, "9 dps")
    assertEqual(t.lines[1]:GetText(), "Chat hides it, and the board lists it.")
    assertEqual(t.answer:GetText(), "This rule catches it, but only from MockTalker, MockGone.")
    typeIn(t.box, "wts summon")
    assertEqual(t.answer:GetText(), "This rule does not catch it.")
    assertEqual(t.lines[2]:GetText(), "All lines matches every line", "and no player's rule is asked")
    -- what is open stays open when it looks at that addon, and not when it does not
    boardRow(iNS, row, "test").onClick()
    assertEqual(p.title:GetText(), "Reports")
    boardRow(iNS, printed(iNS, "MockOther", "12 dps"), "test").onClick()
    assertEqual(p.title:GetText(), "All lines")
    iNS.RulesTab.TryMessage("wts summon")
    assertEqual(p.title:GetText(), "Summons", "a player's message with an addon's rule open")
    assertEqual(t.answer:GetText(), "This rule catches it, but only in Trade.")
end)

test("rules tab: text that cannot be read outlasts a change of whose lines, in another view as well", function()
    local iNS = fresh({ rules = ADDON_RULES })
    local d = iNS.Draft.Open("rules", iNS.Rules.All("rules")[1].id)
    iNS.Draft.SetView(d, "text")
    iNS.Draft.Type(d, "foo / bar +")
    assertTrue(d.err ~= nil)
    iNS.Draft.SetView(d, "builder")
    iNS.Draft.SetSource(d, "addon")
    iNS.Draft.SetView(d, "text")
    assertEqual(d.text, "foo / bar +")
end)

test("rules tab: an addon's line is never answered from the players' rules", function()
    -- red under: the rules asked by whose lines the open draft looks at
    local iNS = fresh({ rules = ADDON_RULES, closed = true })
    iNS.Rules.Save("rules", { name = "Samples", cond = iNS.RuleText.Parse("sample"), tags = { "ware" } })
    local row = printed(iNS, "MockOther", "a sample line")
    iNS.Window.Show()
    iNS.Tabs.Select("rules")
    local p, t = editor(iNS), editor(iNS).tester
    -- the one rule that has the line is open for players and not saved: the saved one still counts
    open(iNS, 2)
    click(p.look.buttons.players)
    open(iNS, 4)
    boardRow(iNS, row, "test").onClick()
    assertEqual(p.title:GetText(), "Samples")
    assertEqual(t.answer:GetText(), "This rule looks at what players say, and an addon printed this line.")
    assertEqual(t.lines[1]:GetText(), "Chat hides it, and the board lists it.")
    assertEqual(t.lines[2]:GetText(), "All lines matches every line")
    assertFalse(t.lines[3]:IsShown() and t.lines[3]:GetText() ~= "")
    -- also with that draft itself open
    open(iNS, 2)
    assertEqual(t.lines[2]:GetText(), "All lines matches every line")
    click(p.undo)
    -- with no rule left that looks at the addon
    iNS.Rules.Remove("rules", "all")
    iNS.RulesTab.OpenRule("p1")
    boardRow(iNS, row, "test").onClick()
    assertEqual(p.title:GetText(), "Samples")
    assertEqual(t.lines[1]:GetText(), "No rule matches, so this message stays in chat.")
    -- what is typed is a player's again
    typeIn(t.box, "a sample")
    assertEqual(t.answer:GetText(), "This rule catches it.")
end)

test("board: make a rule from an addon's line", function()
    local iNS = fresh({ rules = ADDON_RULES, closed = true })
    local raw = "|cff00ff00MockTalker|r: top damage 1.2k by Mocka"
    local row = printed(iNS, "MockTalker", raw)
    iNS.Window.Show()
    boardRow(iNS, row, "rule").onClick()
    local p, tab = editor(iNS), iNS.RulesTab
    assertEqual(iNS.Tabs.Active(), "rules")
    assertEqual(from(p) .. " " .. words(p, 1), "MockTalker, [+ addon] top damage")
    assertEqual(p.name.value, "Top damage")
    assertEqual(p.tester.answer:GetText(), "This rule would catch it, but it has no tag.")
    assertEqual(p.caught:GetText(), "This message is already caught by: All lines, Reports.")
    assertEqual(#iNS.Rules.All("rules"), 3, "nothing is saved")
    -- the same line once more brings it back; the same words of another addon's are another
    local key = tab.Current().key
    open(iNS, 1)
    boardRow(iNS, row, "rule").onClick()
    assertEqual(tab.Current().key, key)
    boardRow(iNS, printed(iNS, "MockOther", raw), "rule").onClick()
    assertTrue(tab.Current().key ~= key)
    assertEqual(from(p), "MockOther, [+ addon]")
    -- for players the line says nothing about who else catches it
    click(p.look.buttons.players)
    assertFalse(p.caught:IsShown())
    -- with nothing in it but the addon's name it is a rule for all it prints
    boardRow(iNS, printed(iNS, "MockTalker", "MockTalker!"), "rule").onClick()
    assertEqual(p.name.value .. " " .. from(p) .. " " .. p.rows[1].words.add.hint:GetText(), "MockTalker MockTalker, [+ addon] Any words")
    menuRow(iNS, p.tagButton, "gem").onClick()
    click(p.save)
    assertEqual(#iNS.Rules.MatchAddon(iNS.Clean.Text("anything"), "MockTalker"), 2)
    -- a player's row has no such entry
    local msg = { sender = "Mocka", raw = "wts one", channel = "trade", kind = "chat" }
    assertEqual(boardRow(iNS, iNS.Store.File(msg, iNS.Clean.Text("wts one"), { "gem" }, iNS.Compat.ServerTime()), "rule"), nil)
end)

test("rules tab: text and regex for an addon rule", function()
    local iNS = fresh({ rules = ADDON_RULES })
    local p, tab = editor(iNS), iNS.RulesTab
    open(iNS, 3)
    more(iNS, "text")
    assertEqual(captions(p), "Look at; from; and says")
    assertEqual(p.textArea.box:GetText(), "damage / dps -error")
    typeIn(p.textArea.box, "damage =offer")
    assertTrue(p.problem:GetText():find("neither an offer", 1, true) ~= nil, "it has no side")
    assertFalse(p.save:IsEnabled())
    -- for players the same text can be read
    click(p.look.buttons.players)
    assertEqual(p.textArea.box:GetText(), "damage =offer")
    assertEqual(tab.Current().item.cond.side, "offer")
    click(p.look.buttons.addon)
    assertEqual(p.textArea.box:GetText(), "damage")
    typeIn(p.textArea.box, "")
    assertFalse(p.problem:IsShown(), "no words is every line")
    typeIn(p.textArea.box, "damage -error")
    more(iNS, "regex")
    assertEqual(captions(p), "Look at; from; and matches; but not")
    assertEqual(p.regexArea.box:GetText(), "\\bdamage\\b")
    -- an addon changed beside a pattern stays when the words come back
    click(p.save)
    open(iNS, 2)
    addWord(p, 1, "ready")
    click(p.save)
    more(iNS, "regex")
    iNS.Draft.FlipAddon(tab.Current(), "MockTalker")
    more(iNS, "builder")
    assertTrue(tab.Current().dirty)
    assertEqual(from(p), "MockTalker, [+ addon]")
    click(p.save)
    assertEqual(#iNS.Rules.MatchAddon(iNS.Clean.Text("some damage"), "MockTalker") .. " " .. #iNS.Rules.MatchAddon(iNS.Clean.Text("ready"), "MockOther"), "1 0")
end)

test("rules_tab_says_a_rule_was_stopped", function()
    local iNS, m = fresh({ rules = {}, own = { id = "slow", name = "Slow", cond = { regex = "(a+)+b" }, tags = { "ware" } } })
    local list = pane(iNS).list
    assertEqual(drawnRows(iNS)[1].state:GetText(), "")
    local line = iNS.Clean.Text(("a"):rep(60) .. " b")
    for _ = 1, iNS.Rules.MAX_STOPS do iNS.Rules.Match(line) end
    assertEqual(list.rows[1].state:GetText(), "", "not while a message is being judged")
    m.__fireTimers()
    assertEqual(list.rows[1].state:GetText(), "stopped")
    assertTrue(editor(iNS).problem:GetText():find("too slow") ~= nil)
    assertEqual(iNS.Window.Frame().foot.left:GetText(), "1 rule, 0 on \194\183 1 stopped for being too slow")
end)

test("rules_tab_shares", function()
    local iNS, m = fresh()
    local tab = iNS.RulesTab
    more(iNS, "export")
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
    more(other, "import")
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
    -- unsaved changes to a rule that would be changed: the page says so while there is still a way back
    local rule = other.Rules.All("rules")[3]
    other.Draft.AddWord(other.Draft.Open("rules", rule.id), 1, "mock")
    typeIn(p.area.box, s)
    mock.__fireTimers()
    assertEqual(p.head:GetText(), "You have all of this already.", "nothing is changed, so nothing is lost")
    other.Rules.Save("rules", { id = rule.id, name = rule.name, cond = other.RuleText.Parse("other"), tags = { "ware" } })
    other.RulesTab.Repaint()
    assertEqual(p.head:GetText(), "This will change: You have unsaved changes to 1 of these, and they are lost.")
    typeIn(p.area.box, "nonsense")
    mock.__fireTimers()
    assertTrue(p.head:GetText():find("no Chat Sorter string") ~= nil)
    assertFalse(p.take:IsEnabled())
    m.__fireTimers()
    click(p.back)
    assertTrue(editor(other).frame:IsShown())
end)

test("rules_line_square_switches", function()
    local iNS = fresh()
    local p = editor(iNS)
    local rows = drawnRows(iNS)
    assertEqual(rows[2].name:GetText() .. "|" .. rows[2].state:GetText(), "Gems|", "a name and nothing else")
    assertTrue(rows[2].square.fill:IsShown(), "on: a square in its tag's color")
    assertEqual(iNS.Window.Frame().foot.left:GetText(), "2 rules, 2 on")
    assertEqual(iNS.Window.Frame().foot.right:GetText(), "Click a square to switch a rule on or off")
    click(rows[2].square)
    assertEqual(iNS.Rules.Get("rules", "gems").enabled, false, "at once")
    assertFalse(rows[2].square.fill:IsShown(), "off: an empty one")
    assertTrue(rows[2].square.edges[1]:IsShown())
    assertEqual(rows[2].state:GetText(), "", "which is all that says so")
    assertEqual(p.title:GetText(), "Summons", "what is open stays open")
    assertEqual(iNS.Window.Frame().foot.left:GetText(), "2 rules, 1 on")
    assertEqual(#iNS.Rules.Match(iNS.Clean.Text("a gem")), 0)
    click(rows[2].square)
    assertEqual(iNS.Rules.Get("rules", "gems").enabled, true)
    assertEqual(#iNS.Rules.Match(iNS.Clean.Text("a gem")), 1)
    -- one with changes that are not saved: the switch alone counts
    addWord(p, 1, "sample")
    click(rows[1].square)
    assertEqual(cond(iNS, "summons"), "{selling} / cheap + {summon} -lf")
    assertEqual(rows[1].state:GetText(), "not saved")
    -- one that is off because its tag was removed cannot be switched on: it opens and says why
    iNS.Rules.Remove("tags", "gem")
    iNS.RulesTab.Repaint()
    click(rows[2].square)
    assertEqual(p.title:GetText(), "Gems")
    assertTrue(p.problem:GetText():find("Give it another tag first", 1, true) ~= nil)
    -- a press on the line itself opens the rule and switches nothing
    rows[1]:GetScript("OnClick")(rows[1], "LeftButton")
    assertEqual(p.title:GetText(), "Summons")
    assertEqual(iNS.Rules.Get("rules", "summons").enabled, false)
end)

-- red under: the square drawn and pressed by the draft, which still names the removed tag
test("rules_square_of_a_draft_whose_tag_was_removed", function()
    local iNS = fresh()
    local R, p, rows = iNS.Rules, editor(iNS), drawnRows(iNS)
    local function isOn() return rows[1].square.fill:IsShown() end
    addWord(p, 1, "sample")
    R.Remove("tags", "ware")
    iNS.RulesTab.Repaint()
    assertEqual(rows[1].state:GetText(), "not saved")
    assertFalse(isOn(), "off, as the saved rule is")
    for _ = 1, 2 do
        rows[2]:GetScript("OnClick")(rows[2], "LeftButton")
        click(rows[1].square)
        assertFalse(isOn())
        assertEqual(p.title:GetText(), "Summons", "it opens")
        assertTrue(p.problem:GetText():find("Give it another tag first", 1, true) ~= nil, "and says why")
        assertTrue(R.Get("rules", "summons").held, "the saved rule still waits for its tag")
    end
    -- with another tag picked it is on again, and its square works
    iNS.RulesTab.Do(function(d) iNS.Draft.FlipTag(d, "gem") return true end)
    assertTrue(isOn())
    click(rows[1].square)
    assertFalse(isOn())
    click(rows[1].square)
    assertTrue(isOn())
    iNS.RulesTab.Save()
    assertTrue(isOn())
    assertEqual(#R.Match(iNS.Clean.Text("wts summon")), 1)
end)

test("rules_square_of_a_draft_whose_tag_came_back", function()
    local iNS = fresh()
    local R, rows = iNS.Rules, drawnRows(iNS)
    R.Remove("tags", "ware")
    iNS.RulesTab.Repaint()
    addWord(editor(iNS), 1, "sample")
    R.Reset("tags", "ware")
    iNS.RulesTab.Repaint()
    assertTrue(rows[1].square.fill:IsShown(), "on, as the saved rule is")
    click(rows[1].square)
    assertEqual(R.Get("rules", "summons").enabled, false, "one press switches it off")
    click(rows[1].square)
    assertEqual(R.Get("rules", "summons").enabled, true)
    -- a rule that was off before its only tag was removed cannot be switched on either
    click(rows[2].square)
    R.Remove("tags", "gem")
    iNS.RulesTab.Repaint()
    click(rows[2].square)
    assertFalse(rows[2].square.fill:IsShown())
    assertTrue(editor(iNS).problem:GetText():find("Give it another tag first", 1, true) ~= nil)
end)

-- Every function of the page as it was before the owner's second round, by name.
test("rules_more_reaches_everything", function()
    local iNS, _, asked = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    local reach = {
        ["edit as text"] = function()
            more(iNS, "text")
            assertTrue(p.textArea:IsShown() and p.hint:IsShown())
            more(iNS, "builder")
        end,
        ["edit as regex"] = function()
            more(iNS, "regex")
            assertTrue(p.regexArea:IsShown())
            more(iNS, "builder")
        end,
        ["add a row"] = function()
            assertFalse(p.rows[3] ~= nil and p.rows[3]:IsShown())
            more(iNS, "row")
            assertTrue(p.rows[3]:IsShown())
        end,
        ["take a row out"] = function()
            more(iNS, "row")
            local n = iNS.Draft.Rows(tab.Current())
            click(p.rows[n].drop)
            assertEqual(iNS.Draft.Rows(tab.Current()), n - 1)
        end,
        ["use a word list"] = function()
            local tick = under(iNS, "list", "none", "selling")
            assertFalse(tick.selected())
            tick.onClick()
            assertTrue(tick.selected() and tick.keepOpen)
            assertEqual(words(p, "none"), "lf, {selling}")
            tick.onClick()
            assertEqual(words(p, "none"), "lf")
            assertTrue(under(iNS, "list", 1, "selling").selected(), "in the first row it is there already")
        end,
        ["only in some channels"] = function()
            more(iNS, "where", "trade")
            assertEqual(p.where.text:GetText(), "Trade")
            assertTrue(menuRow(iNS, p.where, "trade").selected(), "the sentence has the same menu")
            more(iNS, "where", "all")
            assertFalse(p.where:IsShown())
        end,
        ["alert me"] = function()
            assertFalse(under(iNS, "alert").selected())
            more(iNS, "alert")
            assertTrue(iNS.Judge.RuleAlert("summons") and under(iNS, "alert").selected())
        end,
        ["rename"] = function()
            more(iNS, "rename")
            assertTrue(p.name:IsShown())
            typeIn(p.name, "Sample name")
            click(p.save)
            assertEqual(iNS.Rules.Get("rules", "summons").name .. p.title:GetText(), "Sample nameSample name")
            assertFalse(p.name:IsShown())
        end,
        ["reset"] = function()
            tab.Do(function(d) d.item.name = "Another" iNS.Draft.Touch(d) return true end)
            click(p.save)
            more(iNS, "reset")
            asked[#asked].data()
            assertEqual(iNS.Rules.Get("rules", "summons").name, "Summons")
        end,
        ["remove and put back"] = function()
            tab.Undo()
            if iNS.Rules.Get("rules", "summons").changed then iNS.Rules.Reset("rules", "summons") tab.Repaint() end
            more(iNS, "remove")
            more(iNS, "removed", "summons")
            assertTrue(iNS.Rules.Get("rules", "summons") ~= nil)
        end,
        ["word lists"] = function()
            more(iNS, "lists")
            assertEqual(tab.Kind(), "lists")
            assertTrue(under(iNS, "import") ~= nil and under(iNS, "remove") ~= nil)
            click(pane(iNS).back)
        end,
        ["pages"] = function()
            for _, name in ipairs({ "suggest", "import", "export" }) do
                more(iNS, name)
                assertTrue(tab.Page(name).frame:IsShown(), name)
                tab.SetPage("edit")
            end
        end,
        ["tags"] = function()
            menuRow(iNS, p.tagButton, "gem").onClick()
            assertEqual(#p.tags.shown, 2)
            click(p.tags.shown[2])
            assertEqual(#p.tags.shown, 1)
        end,
        ["switch"] = function() click(drawnRows(iNS)[1].square) click(drawnRows(iNS)[1].square) end,
    }
    for name, fn in pairs(reach) do
        local ok, err = pcall(fn)
        assertTrue(ok, name .. ": " .. tostring(err))
    end
    -- the refusals: a rule without a tag, words that make no pattern, a new rule's alert
    click(pane(iNS).new)
    assertEqual(p.tagButton.text:GetText(), "Pick a tag")
    assertTrue(p.problem:GetText():find("no tag", 1, true) ~= nil)
    assertTrue(under(iNS, "alert").disabled)
    assertEqual(under(iNS, "rename"), nil, "a new one has the box already")
    typeIn(p.name, "Sample")
    more(iNS, "text")
    typeIn(p.textArea.box, "a + b + c + d")
    more(iNS, "regex")
    assertTrue(p.problem:GetText():find("4 rows", 1, true) ~= nil)
    assertEqual(tab.Current().view, "text")
    assertEqual(under(iNS, "remove"), nil, "there is nothing saved to remove")
    click(p.undo)
end)

test("rules_save_only_when_changed", function()
    local iNS = fresh()
    local p = editor(iNS)
    local function shown() return p.save:IsShown() or p.undo:IsShown() end
    assertFalse(shown())
    more(iNS, "text")
    more(iNS, "builder")
    more(iNS, "row")
    click(p.rows[3].drop)
    more(iNS, "alert")
    assertFalse(shown(), "looking at it another way, and what works at once, is no change")
    click(p.side.buttons.either)
    assertFalse(shown(), "nor is what was so already")
    click(p.side.buttons.offer)
    assertTrue(p.save:IsShown() and p.undo:IsShown())
    click(p.undo)
    assertFalse(shown())
    addWord(p, 1, "sample")
    open(iNS, 2)
    assertFalse(shown(), "the other rule has none")
    open(iNS, 1)
    click(p.save)
    assertFalse(shown())
    click(pane(iNS).new)
    assertEqual(p.undo.text:GetText(), "Throw away")
end)

test("rules_try_answers_for_this_rule", function()
    local iNS = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    local t = p.tester
    local function answer(line)
        typeIn(t.box, line)
        return t.answer:GetText()
    end
    assertEqual(t.answer:GetText(), "")
    assertFalse(t.all:IsShown())
    assertEqual(answer("wts summon"), "This rule catches it.")
    assertEqual(t.lines[1]:GetText(), "", "no more than that")
    assertEqual(answer("a gem"), "This rule does not catch it.", "though another one does")
    click(t.all)
    assertEqual(t.lines[2]:GetText(), "Gems matches because of “gem”")
    click(t.all)
    assertEqual(t.lines[2]:GetText(), "")
    -- as it stands, not as it is saved
    addWord(p, 1, "gem")
    addWord(p, 2, "gem")
    assertEqual(t.answer:GetText(), "This rule catches it.")
    tab.Do(function(d) iNS.Draft.FlipChannel(d, "trade") return true end)
    assertEqual(t.answer:GetText(), "This rule catches it, but only in Trade.")
    tab.Do(function(d) iNS.Draft.FlipTag(d, "ware") return true end)
    assertEqual(t.answer:GetText(), "This rule would catch it, but it has no tag.")
    click(drawnRows(iNS)[1].square)
    assertEqual(t.answer:GetText(), "This rule would catch it, but it is off.")
end)

test("rules_try_a_slow_pattern", function()
    local iNS = fresh({ rules = {}, own = { id = "slow", name = "Slow", cond = { regex = "(a+)+b" }, tags = { "ware" } } })
    local t = editor(iNS).tester
    typeIn(t.box, ("a"):rep(60) .. " b")
    assertEqual(t.answer:GetText(), "Its pattern took too long on this message, so it counts as no match.")
    for _ = 1, iNS.Rules.MAX_STOPS do iNS.Rules.Match(iNS.Clean.Text(("a"):rep(60) .. " b")) end
    typeIn(t.box, "aab")
    assertEqual(t.answer:GetText(), "This rule would catch it, but it was stopped for being too slow.")
end)

test("rules_sentence_takes_the_height_it_needs", function()
    local iNS = fresh()
    local p = editor(iNS)
    local tall
    rawset(p.frame, "GetHeight", function() return 360 end)
    rawset(p.scroll, "SetHeight", function(_, h) tall = h end)
    iNS.RulesTab.Repaint()
    assertEqual(tall, p.need, "a short one is not stretched")
    local many = {}
    for i = 1, 400 do many[i] = "sampleword" .. i end
    addWord(p, 1, table.concat(many, ","))
    local long = tall
    assertTrue(p.need > long, "a long one scrolls")
    assertTrue(long + p.tryH < 360, "over the tester")
    typeIn(p.tester.box, "wts summon")
    click(p.tester.all)
    assertTrue(tall < long, "which can take more room")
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

-- ── a new tag from the menu ─────────────────────────────────────────────────────────────────

-- What the client shows for a question with a line of text, `typed` in it.
local function dialogWith(typed)
    local dialog = { Hide = function(self) self.hidden = true end }
    dialog.box = { GetText = function() return typed end, GetParent = function() return dialog end }
    dialog.GetEditBox = function(self) return self.box end
    return dialog
end

test("rules: a new tag from the rule's menu is made at once and ticked", function()
    local iNS, m, asked = fresh()
    local p, tab = editor(iNS), iNS.RulesTab
    local n = #iNS.Rules.All("tags")
    menuRow(iNS, p.tagButton, "newtag").onClick()
    assertEqual(asked[#asked].which, "CHATSORTER_NAME")
    local popup, fn = m.StaticPopupDialogs.CHATSORTER_NAME, asked[#asked].data
    assertTrue(popup.OnAccept(dialogWith("  "), fn), "without a name the question stays open")
    assertEqual(#iNS.Rules.All("tags"), n)
    assertFalse(popup.OnAccept(dialogWith("  Mock|goods "), fn) == true)
    local all = iNS.Rules.All("tags")
    assertEqual(#all .. " " .. all[#all].name, n + 1 .. " Mock goods")
    assertTrue(iNS.Draft.HasTag(tab.Current(), all[#all].id))
    assertTrue(tab.Current().dirty, "the rule itself waits for Save")
    -- a name there is already ticks that tag, and leaves one that is ticked
    menuRow(iNS, p.tagButton, "newtag").onClick()
    local dialog = dialogWith("gem")
    popup.EditBoxOnEnterPressed(dialog.box, asked[#asked].data)
    assertTrue(dialog.hidden, "Enter does the same and closes it")
    menuRow(iNS, p.tagButton, "newtag").onClick()
    popup.OnAccept(dialogWith("GEM"), asked[#asked].data)
    assertEqual(#iNS.Rules.All("tags"), n + 1)
    assertTrue(iNS.Draft.HasTag(tab.Current(), "gem"))
end)

test("rules: a tag named after another rule was opened is made and given to neither", function()
    local iNS, _, asked = fresh()
    local tab = iNS.RulesTab
    menuRow(iNS, editor(iNS).tagButton, "newtag").onClick()
    tab.New()
    asked[#asked].data("Mock goods")
    local all = iNS.Rules.All("tags")
    assertEqual(all[#all].name, "Mock goods")
    assertFalse(iNS.Draft.HasTag(tab.Current(), all[#all].id))
end)
