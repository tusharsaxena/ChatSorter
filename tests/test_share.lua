-- tests/test_share.lua — modules/Share.lua: rules, tags and lists as one string and back. Every name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- An addon of its own with one shipped tag, two lists and two rules. `change` may ship something else.
local function fresh(change)
    local iNS = T.newAddon()
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = { { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
                 { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "hide" } },
        lists = { { id = "selling", words = { "wts", "selling" } }, { id = "summon", words = { "summon", "summom" } } },
        rules = { { id = "summons", name = "Summons", when = "{selling} + {summon}", tags = { "ware" } },
                  { id = "gems", name = "Gems", when = "gem / gems", tags = { "gem" } } },
    }, {}, {}
    if change then change(S) end
    iNS.addon:OnInitialize()
    return iNS
end

local function show(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. show(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

-- All that is the player's: what is saved, the chat settings with it.
local function state(iNS) return show(iNS.db.global.content) .. show(iNS.db.profile.tags) end

-- Changes of every kind.
local function change(iNS)
    local R = iNS.Rules
    local tag = R.Save("tags", { name = "Sample ports", color = "7fb2ff" })
    R.Save("lists", { id = "port", words = { "port", "portal" } })
    R.Save("rules", { name = "Sample ports", cond = iNS.RuleText.Parse('{selling} / "for sale" + {port} -lf'), tags = { tag }, channels = { "trade" } })
    R.Save("rules", { name = "Sample pattern", cond = { regex = "\\bport(s|al)\\b", none = { "lf" } }, tags = { tag, "ware" }, enabled = false })
    local item = R.Copy("rules", "summons")
    item.name = "Sample summons"
    R.Save("rules", item)
    item = R.Copy("lists", "summon")
    item.words = { "summon", "sumon" }
    R.Save("lists", item)
    R.Remove("rules", "gems")
    return tag
end

-- What a string would change, in words.
local function said(iNS, s, withChat)
    local data, err = iNS.Share.Read(s)
    assertTrue(data ~= nil, tostring(err))
    local out = {}
    for i, step in ipairs(iNS.Share.Plan(data, withChat).steps) do out[i] = iNS.Share.StepText(step) end
    return table.concat(out, "\n")
end

local function take(iNS, s, withChat) return iNS.Share.Apply(assert(iNS.Share.Read(s)), withChat) end

test("share_round_trip", function()
    local a = fresh()
    assertEqual(a.Share.Export(), nil, "nothing of the player's, nothing to give away")
    change(a)
    local s = a.Share.Export()
    assertTrue(s:find("^!ChatSorter:1!%x+![%w+/=]+$") ~= nil, "nothing in it that chat or a web page would change")
    local b = fresh()
    assertTrue(take(b, s) > 0)
    assertEqual(state(b), state(a))
    -- the same string again changes nothing: the player's own things are found by their names
    assertEqual(said(b, s), "")
    assertEqual(take(b, s), 0)
    assertEqual(state(b), state(a))
    -- line breaks from a web page or a mail do no harm
    assertEqual(said(b, "  " .. s:gsub("(" .. ("."):rep(40) .. ")", "%1\n ")), "")
end)

test("share_keeps_what_is_there", function()
    local a, b = fresh(), fresh()
    change(a)
    -- the other side has things of its own under the same ids, and another word in the same list
    local tag = b.Rules.Save("tags", { name = "Other", color = "ffffff" })
    b.Rules.Save("rules", { name = "Other rule", cond = b.RuleText.Parse("other"), tags = { tag } })
    b.Rules.Save("lists", { id = "summon", words = { "summon", "summom", "summons" } })
    take(b, a.Share.Export())
    assertEqual(b.Rules.Get("tags", tag).name, "Other")
    assertEqual(table.concat(b.Rules.Get("lists", "summon").words, " "), "summon summons sumon", "its words are put together")
    local names = {}
    for _, rule in ipairs(b.Rules.All("rules")) do names[#names + 1] = rule.name end
    assertEqual(table.concat(names, ", "), "Sample summons, Other rule, Sample ports, Sample pattern")
    local ports = b.Rules.All("rules")[3]
    assertEqual(b.Rules.Get("tags", ports.tags[1]).name, "Sample ports", "a rule finds its own tag, not the one with its id")
end)

test("share_two_of_one_name", function()
    local a, b = fresh(), fresh()
    for _, word in ipairs({ "one", "two" }) do
        a.Rules.Save("rules", { name = "Sample", cond = a.RuleText.Parse(word), tags = { "ware" } })
    end
    local s = a.Share.Export()
    take(b, s)
    assertEqual(state(b), state(a))
    assertEqual(said(b, s), "")
end)

-- red under: a draft with changes outliving the import that changes its rule, so that Save puts the old one back
test("share_drops_the_drafts_it_changes", function()
    local a, b = fresh(), fresh()
    a.Rules.Save("rules", { name = "Sample rule", cond = a.RuleText.Parse("stone"), tags = { "ware" } })
    local item = a.Rules.Copy("lists", "summon")
    item.words[#item.words + 1] = "sumon"
    a.Rules.Save("lists", item)
    local id = b.Rules.Save("rules", { name = "Sample rule", cond = b.RuleText.Parse("moss"), tags = { "ware" } })
    local D = b.Draft
    D.AddWord(D.Open("rules", id), 1, "fern")
    D.AddWord(D.Open("rules", "gems"), 1, "fern")
    D.AddWord(D.Open("lists", "summon"), 1, "fern")
    local new = D.New("rules", { name = "Sample rule" })
    -- it is said before, and only of those that are changed
    assertEqual(said(b, a.Share.Export()), "List summon: adds sumon (your unsaved changes to it are lost)\n"
        .. "Rule Sample rule: words (your unsaved changes to it are lost)")
    assertTrue(D.IsChanged("rules", id), "looking drops nothing")
    take(b, a.Share.Export())
    assertEqual(b.RuleText.Format(D.Open("rules", id).item.cond), "stone")
    assertFalse(D.IsChanged("rules", id))
    assertFalse(D.IsChanged("lists", "summon"))
    assertTrue(D.IsChanged("rules", "gems"), "the others stay")
    assertEqual(D.Get(new.key), new)
end)

-- red under: a shipped rule being found first by that name, so that each import makes one more
test("share_own_rule_named_like_a_shipped_one", function()
    local a, b = fresh(), fresh()
    a.Rules.Save("rules", { name = "Gems", cond = a.RuleText.Parse("sample"), tags = { "ware" } })
    local s = a.Share.Export()
    assertEqual(said(b, s), "New rule: Gems")
    take(b, s)
    assertEqual(#b.Rules.All("rules"), 3)
    assertEqual(said(b, s), "", "the one from the last time is found")
    -- the shipped one is left alone, also when the player's is changed
    local item = a.Rules.Copy("rules", a.Rules.All("rules")[3].id)
    item.cond = a.RuleText.Parse("mock")
    a.Rules.Save("rules", item)
    assertEqual(said(b, a.Share.Export()), "Rule Gems: words")
    take(b, a.Share.Export())
    assertEqual(#b.Rules.All("rules"), 3)
    assertEqual(b.RuleText.Format(b.Rules.Get("rules", "gems").cond), "gem / gems")
end)

test("share_only_what_was_changed", function()
    -- the string is from a version whose shipped rule had other words: only the player's own part is taken over
    local a = fresh(function(S) S.shared.rules[1].when = "summon" end)
    local item = a.Rules.Copy("rules", "summons")
    item.name = "Sample summons"
    a.Rules.Save("rules", item)
    local b = fresh()
    assertEqual(said(b, a.Share.Export()), "Rule Summons: name")
    take(b, a.Share.Export())
    assertEqual(b.RuleText.Format(b.Rules.Get("rules", "summons").cond), "{selling} + {summon}")
end)

test("share_shows_changes_first", function()
    local a, b = fresh(), fresh()
    change(a)
    local before = state(b)
    assertEqual(said(b, a.Share.Export()), table.concat({
        "New tag: Sample ports",
        "List summon: adds sumon; takes out summom",
        "New list: port",
        "Rule Summons: name",
        "New rule: Sample ports",
        "New rule: Sample pattern",
        "Removes the rule Gems",
    }, "\n"))
    assertEqual(state(b), before, "looking changes nothing")
end)

test("share_puts_back_what_was_removed", function()
    local a, b = fresh(), fresh()
    local item = a.Rules.Copy("rules", "gems")
    item.name = "Sample gems"
    a.Rules.Save("rules", item)
    b.Rules.Remove("rules", "gems")
    assertEqual(said(b, a.Share.Export()), "Puts back the rule Gems: name")
    take(b, a.Share.Export())
    assertEqual(b.Rules.Get("rules", "gems").name, "Sample gems")
    assertEqual(state(b), state(a))
end)

-- red under: a rule that rests because its tag was removed being given away as switched off and without a tag
test("share_rule_whose_tag_was_removed", function()
    local a, b = fresh(), fresh()
    local own = a.Rules.Save("tags", { name = "Sample tag" })
    local id = a.Rules.Save("rules", { name = "Sample rule", cond = a.RuleText.Parse("sample"), tags = { "gem" } })
    local two = a.Rules.Save("rules", { name = "Sample two", cond = a.RuleText.Parse("two"), tags = { "gem", own } })
    a.Rules.Save("rules", { name = "Sample off", cond = a.RuleText.Parse("off"), tags = { "gem" }, enabled = false })
    a.Rules.Remove("tags", "gem")
    a.Rules.Remove("tags", own)
    local s = a.Share.Export()
    take(b, s)
    assertEqual(said(b, s), "")
    assertEqual(said(a, s), "", "nor does it change anything where it came from")
    local rules = b.Rules.All("rules")
    assertEqual(tostring(rules[3].enabled) .. tostring(rules[3].held), "falsetrue", "it rests here too")
    -- and works again with its tag, on both sides
    for _, iNS in ipairs({ a, b }) do
        iNS.Rules.Reset("tags", "gem")
        local got = {}
        for i = 3, 5 do
            local rule = iNS.Rules.All("rules")[i]
            got[i - 2] = tostring(rule.enabled) .. " " .. table.concat(rule.tags, ",")
        end
        assertEqual(table.concat(got, "; "), "true gem; true gem; false gem")
    end
    -- a resting rule here takes over that it was switched off, and another tag
    b.Rules.Remove("tags", "gem")
    a.Rules.Save("rules", { id = id, name = "Sample rule", cond = a.RuleText.Parse("sample"), tags = { "gem" }, enabled = false })
    a.Rules.Save("rules", { id = two, name = "Sample two", cond = a.RuleText.Parse("two"), tags = { "ware" } })
    assertEqual(said(b, a.Share.Export()), "Puts back the tag Gem\nRule Sample rule: on or off\nRule Sample two: tags")
    take(b, a.Share.Export())
    assertEqual(tostring(b.Rules.All("rules")[3].enabled) .. " " .. b.Rules.All("rules")[4].tags[1], "false ware")
    assertEqual(#b.Rules.All("rules")[4].tags, 1)
end)

-- red under: a tag that comes back being taken for a new one, which has no name yet and another setting
test("share_chat_setting_of_a_tag_put_back", function()
    local function strings(chat)
        local a = fresh()
        a.Judge.SetTagChat("gem", chat)
        a.Rules.Save("rules", { name = "Sample rule", cond = a.RuleText.Parse("sample"), tags = { "gem" } })
        return a.Share.Export(true)
    end
    local function without()
        local b = fresh(function(S) S.shared.tags[2].chat = "block" end)
        b.Rules.Remove("tags", "gem")
        return b
    end
    local b = without()
    assertEqual(said(b, strings("once"), true),
        "Puts back the tag Gem\nNew rule: Sample rule\nIn chat, Gem: Show once instead of Block")
    take(b, strings("once"), true)
    assertEqual(b.Judge.TagChat("gem"), "once")
    -- "hide" is where a new tag starts, but not this one
    b = without()
    take(b, strings("hide"), true)
    assertEqual(b.Judge.TagChat("gem"), "hide")
    -- the receiver's own setting for it outlasts the removal, so that is what it is compared with
    b = fresh()
    b.Judge.SetTagChat("gem", "show")
    b.Rules.Remove("tags", "gem")
    assertEqual(said(b, strings("show"), true), "Puts back the tag Gem\nNew rule: Sample rule")
end)

-- red under: a rule that can be saved but makes the whole string unreadable
test("share_whatever_can_be_saved_can_be_read", function()
    local a, b = fresh(), fresh()
    local d = a.Draft.New("rules", { name = "Sample", tags = { "ware" } })
    assertTrue(a.Draft.ToRegex(d))
    assertTrue(a.Draft.Save(d) ~= nil, "a rule without a pattern yet")
    a.Rules.Save("rules", { name = "Sam\tple two", cond = { any = { { "one\ttwo" } } }, tags = { "ware" } })
    local long = ("x"):rep(500)
    assertTrue(a.Rules.Save("rules", { name = long, cond = { any = { { long } }, none = { long } }, tags = { "ware" } }) ~= nil)
    assertTrue(a.Rules.Save("lists", { id = "sample", words = { long } }) ~= nil)
    take(b, a.Share.Export())
    assertEqual(#b.Rules.All("rules"), 5)
    assertEqual(said(b, a.Share.Export()), "")
    -- what is longer cannot be saved, and it says why
    local longer, before = long .. "x", state(a)
    for why, item in pairs({
        name = { name = longer, cond = { any = {} }, tags = {} },
        word = { name = "Sample", cond = { any = { { "a" }, { longer } } }, tags = {} },
        none = { name = "Sample", cond = { regex = "a", none = { longer } }, tags = {} },
    }) do
        local id, err = a.Rules.Save("rules", item)
        assertEqual(id, nil, why)
        assertTrue(err:find("too long") ~= nil, why)
    end
    assertEqual(a.Rules.Save("tags", { name = longer }), nil)
    assertEqual(a.Rules.Save("lists", { id = longer, words = {} }), nil)
    assertEqual(a.Rules.Save("lists", { id = "other", words = { longer } }), nil)
    assertEqual(state(a), before)
end)

test("share_more_than_a_string_holds", function()
    local a = fresh()
    local words = {}
    for i = 1, 2001 do words[i] = "word" .. i end
    a.Rules.Save("lists", { id = "sample", words = words })
    local s, why = a.Share.Export()
    assertEqual(s, nil, "no string that could not be taken back")
    assertTrue(why:find("more") ~= nil)
    local none, nothing = fresh().Share.Export()
    assertTrue(none == nil and nothing == nil, "that is another matter")
end)

-- red under: every step being saved by itself, which builds what is in use once for each
test("share_is_taken_over_as_one_change", function()
    local a, b = fresh(), fresh()
    change(a)
    for i = 1, 20 do a.Rules.Save("tags", { name = "Mock " .. i }) end
    a.Rules.Remove("tags", "gem")
    local s, before, told = a.Share.Export(), b.Rules.Revision(), 0
    local send = b.bus.SendMessage
    b.bus.SendMessage = function(self, msg, ...)
        if msg == b.MSG.TAGS_CHANGED then told = told + 1 end
        return send(self, msg, ...)
    end
    take(b, s)
    b.bus.SendMessage = send
    assertEqual(b.Rules.Revision() - before, 1)
    assertEqual(told, 1)
    assertEqual(#b.Rules.All("tags"), #a.Rules.All("tags"))
    assertEqual(#b.Rules.All("rules"), #a.Rules.All("rules"))
    assertEqual(said(b, s), "")
end)

-- red under: steps that are saved as they come, so that an error, or the client stopping the script, leaves half of them
test("share_all_or_nothing", function()
    local a, b = fresh(), fresh()
    change(a)
    b.Rules.Remove("lists", "summon")
    local data, before = b.Share.Read(a.Share.Export()), state(b)
    local calls = 0
    local format = b.RuleText.Format
    -- the second rule that is written raises
    b.RuleText.Format = function(cond)
        calls = calls + 1
        if calls == 2 then error("sample") end
        return format(cond)
    end
    assertFalse(pcall(b.Share.Apply, data))
    b.RuleText.Format = format
    assertEqual(calls, 2)
    assertEqual(state(b), before)
    -- and nothing stands in the way of a second try
    b.Share.Apply(data)
    b.Rules.Save("lists", a.Rules.Copy("lists", "summon"))
    assertEqual(state(b), state(a))
end)

test("rules_together", function()
    local iNS = fresh()
    local R, first, second = iNS.Rules, nil, nil
    R.Save("tags", { name = "Mock", order = 7 })
    R.Remove("rules", "gems")
    R.Together(function(all)
        first, second = all.Save("tags", { name = "One" }), all.Save("tags", { name = "Two" })
        assertEqual(R.Get("tags", first), nil, "not before it is all there")
        assertEqual(select(2, all.Save("tags", { name = " " })), "Give it a name first.")
        assertEqual(select(2, all.Save("lists", { id = "!", words = {} })), "Give it a name first.")
        assertFalse(all.Remove("rules", "nothing"))
        assertTrue(all.Reset("rules", "gems"))
        assertFalse(all.Reset("rules", "gems"), "it is as shipped by then")
        assertTrue(all.Save("rules", { id = "gems", name = "Sample gems", cond = iNS.RuleText.Parse("gem"), tags = { first } }) ~= nil)
        assertTrue(all.Remove("tags", "ware"))
    end)
    assertEqual(R.Get("tags", first).order .. " " .. R.Get("tags", second).order, "8 9", "each after the last")
    assertEqual(R.Get("rules", "gems").name .. " " .. R.Get("rules", "gems").tags[1], "Sample gems " .. first)
    assertEqual(R.Get("tags", "ware"), nil)
    assertTrue(R.Save("tags", { name = "Three" }) ~= second)
    local at = R.Revision()
    R.Together(function() end)
    assertEqual(R.Revision(), at)
end)

local function saveMany(iNS, kind, n, make)
    iNS.Rules.Together(function(all) for i = 1, n do assert(all.Save(kind, make(i))) end end)
end

-- red under: limits that only count what is in a string, not what it costs
test("share_too_costly_for_one_string", function()
    local function refused(iNS, why)
        local s, err = iNS.Share.Export()
        assertEqual(s, nil, why)
        assertTrue(err:find("more rules, tags or words") ~= nil, why)
    end
    for why, pattern in pairs({ ["repeats"] = "a*", ["classes"] = "[a]", ["classes that need not be there"] = "[^a]?", ["groups"] = "(a)" }) do
        local a = fresh()
        saveMany(a, "rules", 200, function(i) return { name = "Sample " .. i, cond = { regex = pattern:rep(490 / #pattern) .. "bbb" }, tags = { "ware" } } end)
        refused(a, why)
    end
    local a = fresh()
    saveMany(a, "tags", 501, function(i) return { name = "Mock " .. i } end)
    refused(a, "tags")
    -- a long list that many rules name is as many words in each of them
    local words = {}
    for i = 1, 1900 do words[i] = "mock" .. i end
    local function rules(iNS)
        saveMany(iNS, "rules", 170, function(i) return { name = "Sample " .. i, cond = iNS.RuleText.Parse("{Mock} + sample" .. i), tags = { "ware" } } end)
    end
    a = fresh()
    a.Rules.Save("lists", { id = "mock", words = words })
    local s = assert(a.Share.Export())
    rules(a)
    refused(a, "a list")
    -- the same in two strings, the rules first
    local b = fresh()
    b.Rules.Save("lists", { id = "mock", words = { "mock" } })
    rules(b)
    local data, err = b.Share.Read(s)
    assertEqual(data, nil)
    assertTrue(err:find("more than Chat Sorter takes over at once") ~= nil)
    assertTrue(fresh().Share.Read(s) ~= nil, "where no rule names it that is no matter")
end)

test("share_price_needs_no_list", function()
    local a, b = fresh(), fresh()
    a.Rules.Save("rules", { name = "Sample", cond = a.RuleText.Parse("ore + {price}"), tags = { "ware" } })
    local s = a.Share.Export()
    assertEqual(said(b, s), "New rule: Sample")
    take(b, s)
    assertEqual(#b.Rules.Match(b.Clean.Text("ore 5g")) .. #b.Rules.Match(b.Clean.Text("ore")), "10")
end)

-- A string written by hand, as somebody could who does not have it checked by an export: the format is in docs/data-flow.md.
local function byHand(data)
    local out = {}
    local function write(v)
        if type(v) == "table" then
            out[#out + 1] = "{"
            for k, x in pairs(v) do write(k) write(x) end
            out[#out + 1] = "}"
        elseif type(v) == "string" then
            out[#out + 1] = "s" .. #v .. ":" .. v
        else
            out[#out + 1] = type(v) == "number" and "n" .. v .. ";" or v and "T" or "F"
        end
    end
    write(data)
    local text, a, b = table.concat(out), 1, 0
    for i = 1, #text do a = (a + text:byte(i)) % 65521 b = (b + a) % 65521 end
    local LETTERS, letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", {}
    for i = 1, #text, 3 do
        local x, y, z = text:byte(i, i + 2)
        local n = x * 65536 + (y or 0) * 256 + (z or 0)
        for k = 1, z and 4 or y and 3 or 2 do
            local v = math.floor(n / 64 ^ (4 - k)) % 64 + 1
            letters[#letters + 1] = LETTERS:sub(v, v)
        end
    end
    return ("!ChatSorter:1!%04x%04x!"):format(b, a) .. table.concat(letters)
end

local function many(n, make)
    local out = {}
    for i = 1, n do out[i] = make(i) end
    return out
end

-- `n` rules as a string has them, named after `who`, with these words to look for and to leave out.
local function rulesOf(who, n, any, none)
    return many(n, function(i) return { id = "p" .. i, name = who .. " " .. i, cond = { any = { { any } }, none = none }, tags = { "ware" } } end)
end

local function assertTooMuch(iNS, data, why)
    local read, err = iNS.Share.Read(byHand(data))
    assertEqual(read, nil, why)
    assertTrue(err:find("more than Chat Sorter takes over at once") ~= nil, why)
end

-- red under: a string with a list of that name, which stopped the shipped rules with a price of whoever took it over
test("share_a_list_called_price_is_left_out", function()
    local b = fresh(function(S) S.shared.rules[3] = { id = "sold", name = "Sold", when = '"for sale" + {price}', tags = { "ware" } } end)
    for _, name in ipairs({ "price", " PRICE" }) do
        local data = assert(b.Share.Read(byHand({ tags = {}, lists = { { id = name, words = { "coin" } }, { id = "mock " .. #name, words = { "moss" } } },
            rules = { { id = "p1", name = "Moss " .. #name, cond = { any = { { "moss" }, { "{price}" } } }, tags = { "ware" } } } })))
        local plan = b.Share.Plan(data)
        assertEqual(plan.price, true, "it is said")
        assertEqual(#plan.steps, 2, "and is no change")
        assertEqual(b.Share.Apply(data), 2, "the rest is taken")
    end
    assertEqual(b.Rules.Get("lists", "price"), nil)
    local function hits(line) return #b.Rules.Match(b.Clean.Text(line)) end
    assertEqual(hits("sample for sale 5g") .. hits("moss 5g") .. hits("moss coin"), "120")
    assertEqual(b.Share.Plan(assert(b.Share.Read(byHand({ tags = {}, lists = {}, rules = {} })))).price, nil)
    -- its words cost nothing, since no rule reads them
    local words = many(1900, function(i) return "mock" .. i end)
    assertTrue(fresh().Share.Read(byHand({ tags = {}, lists = { { id = "price", words = words } }, rules = rulesOf("Mock", 150, "{price}") })) ~= nil)
end)

-- red under: a list that counts as the words it is said to have without those put in, a phrase of 120 words that counts as one, and a
-- list that is removed here and comes back with what it had
test("share_counts_every_word_of_a_list", function()
    local two = fresh().Share.Read(byHand({ tags = {}, lists = { { id = "mock", words = { "a b", "c" } } }, rules = rulesOf("Mock", 2, "{mock}") }))
    assertEqual(#two.rules .. " " .. #two.lists[1].words, "2 2", "a string of the usual size is read")
    local words = many(1900, function(i) return "mock" .. i end)
    assertTooMuch(fresh(), { tags = {}, lists = { { id = "summon", shipped = true, words = { "x" }, add = words } }, rules = rulesOf("Mock", 150, "{summon}") }, "words put in")
    local phrases = many(200, function(i) return i .. (" a b"):rep(60) end)
    assertTooMuch(fresh(), { tags = {}, lists = { { id = "mock", words = phrases } }, rules = rulesOf("Mock", 50, "{mock}") }, "long phrases")
    assertTooMuch(fresh(), { tags = {}, lists = { { id = "mock", words = words } }, rules = rulesOf("Mock", 150, "a", { "{mock}" }) }, "words to leave out")
    local gone = fresh(function(S) S.shared.lists[1].words = words end)
    gone.Rules.Remove("lists", "selling")
    assertTooMuch(gone, { tags = {}, lists = { { id = "selling", shipped = true, words = { "x" }, add = { "y" } } }, rules = rulesOf("Mock", 150, "{selling}") }, "a removed list")
    assertTooMuch(gone, { tags = {}, lists = {}, rules = rulesOf("Mock", 150, "{selling}") }, "one that can be put back")
end)

-- red under: what is here counted by its lists alone, or not at all for a pattern
test("share_counts_what_is_here_already", function()
    local iNS, words = fresh(), many(1900, function(i) return "mock" .. i end)
    saveMany(iNS, "rules", 200, function(i) return { name = "Sample " .. i, cond = { regex = "sample" .. i, none = { "{mock}" } }, tags = { "ware" } } end)
    assertTooMuch(iNS, { tags = {}, rules = {}, lists = { { id = "mock", words = words } } }, "a pattern with words to leave out")
    -- one string after another, each of them within the limit
    local b, taken = fresh(), 0
    local function numbered(n) return byHand({ tags = {}, lists = {}, rules = rulesOf("Mock " .. n, 300, ("a b "):rep(120)) }) end
    for n = 1, 6 do
        local data = b.Share.Read(numbered(n))
        if not data then break end
        b.Share.Apply(data)
        taken = taken + 1
    end
    assertEqual(taken, 4)
    assertTrue(b.Share.Read(numbered(4)) ~= nil, "the last of them once more costs nothing more")
    -- a rule that only names another part of a shipped one leaves its words here
    local c = fresh(function(S)
        S.shared.rules = many(170, function(i) return { id = "s" .. i, name = "S" .. i, when = "{summon}", tags = { "ware" } } end)
    end)
    local parts = many(170, function(i) return { id = "s" .. i, shipped = true, name = "New " .. i, cond = { any = { { "a" } } }, tags = { "ware" }, set = { "name" } } end)
    assertTrue(c.Share.Read(byHand({ tags = {}, lists = {}, rules = parts })) ~= nil)
    assertTooMuch(c, { tags = {}, lists = { { id = "summon", shipped = true, words = {}, add = words } }, rules = parts }, "its words stay")
end)

test("share_a_great_many_rules", function()
    local a, b = fresh(), fresh()
    local words = {}
    for i = 1, 300 do words[i] = "mock" .. i end
    a.Rules.Save("lists", { id = "mock", words = words })
    saveMany(a, "tags", 100, function(i) return { name = "Mock " .. i } end)
    local pattern = a.Rules.ToRegex(a.RuleText.Parse("{selling} / cheap + {summon} / port")).regex
    saveMany(a, "rules", 1500, function(i)
        local cond = i % 5 == 0 and { regex = pattern .. i } or a.RuleText.Parse((i % 10 == 1 and "{mock}" or "{selling}") .. " / 5k + sample" .. i .. " -lf")
        return { name = "Sample " .. i, cond = cond, tags = { "p" .. i % 100 + 1 } }
    end)
    local s = assert(a.Share.Export())
    take(b, s)
    assertEqual(state(b), state(a))
    assertEqual(said(b, s), "", "and once more, over all of it")
    assertEqual(#b.Rules.Match(b.Clean.Text("selling sample7")), 1)
end)

test("share_leaves_out_rules_of_the_other_client", function()
    local a, b = fresh(), fresh(function(S) S.shared.rules[2] = nil end)
    local item = a.Rules.Copy("rules", "gems")
    item.name = "Sample gems"
    a.Rules.Save("rules", item)
    local plan = b.Share.Plan(b.Share.Read(a.Share.Export()))
    assertEqual(#plan.steps .. " " .. plan.others, "0 1")
end)

test("share_bad_string_changes_nothing", function()
    local a, b = fresh(), fresh()
    change(a)
    local s, before = a.Share.Export(true), state(b)
    local function refused(text, why)
        local data, err = b.Share.Read(text)
        assertEqual(data, nil, why)
        assertTrue(type(err) == "string" and err ~= "", why)
        assertEqual(state(b), before, why)
    end
    refused(nil, "nothing")
    refused("  ", "blanks")
    refused("hello", "no string of ours")
    refused(s:sub(1, -9), "the end is missing")
    refused(s:sub(1, 60) .. s:sub(65), "a part is missing")
    refused((s:gsub("^!ChatSorter:1!", "!ChatSorter:9!")), "a newer version")
    refused(s .. "|", "a sign that is none of ours")
    refused(("x"):rep(500000), "far too long")
end)

-- Strings that are whole and yet hold something that is not a rule, a tag or a list.
test("share_checks_everything", function()
    local a = fresh()
    a.Rules.Save("tags", { name = "Sample tag", color = "7fb2ff" })
    a.Rules.Save("rules", { name = "Sample rule", cond = a.RuleText.Parse("sample"), tags = { "ware" } })
    local function spoiled(kind, id, spoil)
        local real = a.Rules.All
        a.Rules.All = function(k)
            local out = {}
            for i, item in ipairs(real(k)) do
                out[i] = item
                if k == kind and item.id == id then
                    out[i] = setmetatable({}, { __index = item })
                    spoil(out[i])
                end
            end
            return out
        end
        local s = a.Share.Export()
        a.Rules.All = real
        return s
    end
    assertTrue(a.Share.Read(spoiled("tags", "p1", function() end)) ~= nil)
    for why, s in pairs({
        ["a color that is none"] = spoiled("tags", "p1", function(t) t.color = "|cff" end),
        ["a picture from elsewhere"] = spoiled("tags", "p1", function(t) t.icon = "C:\\sample" end),
        ["a name that is a number"] = spoiled("rules", "p2", function(r) r.name = 5 end),
        ["a pattern that cannot be read"] = spoiled("rules", "p2", function(r) r.cond = { regex = "(" } end),
        ["words that are none"] = spoiled("rules", "p2", function(r) r.cond = { any = { { "" } }, none = {} } end),
        ["no condition"] = spoiled("rules", "p2", function(r) r.cond = "sample" end),
    }) do
        assertEqual(a.Share.Read(s), nil, why)
    end
    -- the same thing twice, which no string of ours has
    local real = a.Rules.All
    a.Rules.All = function(kind)
        local out = {}
        for i, item in ipairs(real(kind)) do out[i] = item end
        if kind == "rules" then out[#out + 1] = out[#out] end
        return out
    end
    assertEqual(a.Share.Export(), nil)
    a.Rules.All = real
    assertTrue(a.Share.Export() ~= nil)
    -- a name can hold no code of the client's
    local data = a.Share.Read(spoiled("tags", "p1", function(t) t.name = "|Hsample|h" end))
    assertEqual(data.tags[1].name, " Hsample h")
end)

test("share_chat_settings_optional", function()
    local a, b = fresh(), fresh()
    local tag = change(a)
    a.Judge.SetTagChat("ware", "block")
    a.Judge.SetTagChat(tag, "once")
    assertEqual(a.Share.Read(a.Share.Export()).chat, nil, "left out unless asked for")
    local s = a.Share.Export(true)
    assertTrue(a.Share.Read(s).chat ~= nil)
    -- the one who takes it over decides once more
    assertFalse(said(b, s):find("In chat") ~= nil)
    take(b, s)
    assertEqual(b.Judge.TagChat("ware"), "hide")
    assertEqual(said(b, s, true), "In chat, Ware: Block instead of Hide\nIn chat, Sample ports: Show once instead of "
        .. b.Share.CHAT_NAMES[b.SHIPPED.newTag.chat])
    take(b, s, true)
    assertEqual(b.Judge.TagChat("ware") .. " " .. b.Judge.TagChat(b.Rules.All("rules")[2].tags[1]), "block once")
    -- together with the tag it is for
    local c = fresh()
    take(c, s, true)
    assertEqual(state(c), state(a))
    -- the settings alone are worth a string too
    local d = fresh()
    d.Judge.SetTagChat("ware", "show")
    assertEqual(said(fresh(), d.Share.Export(true), true), "In chat, Ware: Show instead of Hide")
end)

test("share: source and addons go out and come back", function()
    local function ship(S)
        S.shared.rules[3] = { id = "all", name = "All addons", source = "addon", tags = { "ware" } }
    end
    local a, b = fresh(ship), fresh(ship)
    a.Rules.Save("rules", { name = "Sample noise", source = "addon", addons = { "MockTalker", "MockOther" }, cond = a.RuleText.Parse("-ready"), tags = { "ware" } })
    local item = a.Rules.Copy("rules", "all")
    item.addons = { "MockThird" }
    a.Rules.Save("rules", item)
    item = a.Rules.Copy("rules", "gems")
    item.source = "addon"
    a.Rules.Save("rules", item)
    local s = a.Share.Export()
    assertTrue(s ~= nil)
    assertEqual(said(b, s), "Rule Gems: whose lines\nRule All addons: addons\nNew rule: Sample noise")
    take(b, s)
    assertEqual(state(b), state(a))
    assertEqual(said(b, s), "")
    -- and back to players
    item = a.Rules.Copy("rules", "all")
    item.source, item.cond = nil, a.RuleText.Parse("sample")
    a.Rules.Save("rules", item)
    take(b, a.Share.Export())
    assertEqual(state(b), state(a))
    assertEqual(b.Rules.Get("rules", "all").source, nil)
end)

test("share: a rule for addons and one for players may have the same name", function()
    -- red under: found by the name alone, so one was made into the other
    for _, source in ipairs({ "addon", "chat" }) do
        local a, b = fresh(), fresh()
        local function save(iNS, forAddons, words)
            return iNS.Rules.Save("rules", { name = "Sample stone", source = forAddons and "addon" or nil, addons = forAddons and { "MockTalker" } or nil,
                channels = not forAddons and { "trade" } or nil, cond = iNS.RuleText.Parse(words), tags = { "ware" } })
        end
        save(a, source == "addon", "stone")
        local mine = save(b, source ~= "addon", '"sample stone"')
        local before, s = show(b.Rules.Get("rules", mine)), a.Share.Export()
        assertEqual(said(b, s), "New rule: Sample stone")
        take(b, s)
        assertEqual(show(b.Rules.Get("rules", mine)), before)
        assertEqual(#b.Rules.All("rules"), 4)
        assertEqual(said(b, s), "", "the second time it finds its own")
    end
end)

test("share: a source or addons that are none are refused", function()
    local a = fresh()
    local id = a.Rules.Save("rules", { name = "Sample noise", source = "addon", addons = { "MockTalker" }, cond = a.RuleText.Parse(""), tags = { "ware" } })
    local function with(spoil)
        local real = a.Rules.All
        a.Rules.All = function(kind)
            local out = {}
            for i, item in ipairs(real(kind)) do
                out[i] = item
                if item.id == id then
                    out[i] = setmetatable({}, { __index = item })
                    spoil(out[i])
                end
            end
            return out
        end
        local s = a.Share.Export()
        a.Rules.All = real
        return a.Share.Read(s)
    end
    assertEqual(with(function() end).rules[1].addons[1], "MockTalker")
    for why, spoil in pairs({
        ["a source that is none"] = function(r) r.source = "whisper" end,
        ["a source that is a number"] = function(r) r.source = 1 end,
        ["an addon without a name"] = function(r) r.addons = { " " } end,
        ["an addon that is a number"] = function(r) r.addons = { 5 } end,
        ["addons that are no list"] = function(r) r.addons = "MockTalker" end,
        ["addons that are false"] = function(r) r.addons = false end,
    }) do
        assertEqual(with(spoil), nil, why)
    end
end)
