-- tests/test_rules.lua — modules/RuleText.lua (a rule as text and back) and modules/Rules.lua (the shipped rules
-- with the player's changes, and what a message matches). Every line and name here is made up.
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- A table as one string with its keys in order, so two of them can be compared.
local function show(v)
    if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. show(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function parse(s)
    local cond, err = NS.RuleText.Parse(s)
    assertTrue(cond ~= nil, ("%q: %s"):format(s, tostring(err)))
    return cond
end

-- An addon of its own, started on `content` as saved by an earlier session. `ship` may change what this version
-- ships before anything is read.
local function fresh(content, ship)
    local iNS = T.newAddon()
    if content then _G.ChatSorterDB = { global = { schemaVersion = 1, content = content } } end
    if ship then ship(iNS.SHIPPED) end
    iNS.addon:OnInitialize()
    return iNS
end

-- One with nothing but these: tags by id, lists by id, rules as { id, text } or, for one of the player's, { id, regex = pattern }.
local function only(lists, rules)
    local iNS = fresh(nil, function(S)
        S.shared, S.forever, S.retail = { tags = { { id = "sample", name = "Sample", order = 1 } }, lists = {}, rules = {} }, {}, {}
        for id, words in pairs(lists) do S.shared.lists[#S.shared.lists + 1] = { id = id, words = words } end
        for _, r in ipairs(rules) do
            if r[2] then S.shared.rules[#S.shared.rules + 1] = { id = r[1], name = r[1], when = r[2], tags = { "sample" }, channels = r.channels } end
        end
    end)
    for _, r in ipairs(rules) do
        if r.regex then T.ownRule(iNS, { id = r[1], name = r[1], cond = { regex = r.regex }, tags = { "sample" }, channels = r.channels }) end
    end
    return iNS
end

-- What a line matches, as "rule: why, why; rule: why".
local function match(iNS, line, channel)
    local out = {}
    for i, hit in ipairs(iNS.Rules.Match(iNS.Clean.Text(line), channel)) do
        out[i] = hit.rule.id .. ": " .. table.concat(hit.why, ", ")
    end
    return table.concat(out, "; ")
end

local function shippedItem(set, kind, id)
    for _, item in ipairs(set[kind]) do
        if item.id == id then return item end
    end
end

-- ---------------------------------------------------------------------------------------------
-- The text form
-- ---------------------------------------------------------------------------------------------

test("text_reads", function()
    for _, r in ipairs({
        { "{selling} / cheap + {summon} -lf", { any = { { "{selling}", "cheap" }, { "{summon}" } }, none = { "lf" } } },
        { '  "for sale"/wts+{ summon }  -"dire maul" -{buying}  ',
            { any = { { "for sale", "wts" }, { "{summon}" } }, none = { "dire maul", "{buying}" } } },
        -- a - inside a word is part of it; between words it leaves the next one out
        { "lf-tank - port", { any = { { "lf-tank" } }, none = { "port" } } },
        -- words to leave out may stand anywhere, and "+ -lf" says the same as "-lf"
        { "-a + b -c + d + -e", { any = { { "b" }, { "d" } }, none = { "a", "c", "e" } } },
        { "-lf", { any = {}, none = { "lf" } } },
        { "", { any = {}, none = {} } },
        { "продам / épée", { any = { { "продам", "épée" } }, none = {} } },
        { '"say ""hi"" now"', { any = { { 'say "hi" now' } }, none = {} } },
    }) do assertEqual(show(NS.RuleText.Parse(r[1])), show(r[2]), r[1]) end
end)

test("text_round_trip", function()
    -- text to condition to text: the tidy form stays as it is
    for _, s in ipairs({ "{selling} / cheap + {summon} -lf", '"dire maul" / "a/b" -"-x" -{buying}', "-lf", "", "{my list} + 1.5k" }) do
        assertEqual(NS.RuleText.Format(parse(s)), s)
    end
    -- condition to text to condition, for every pair of terms the builder could hold
    -- red under: a term written bare that reads back as a sign, a list or two words
    local terms = { "wts", "for sale", "{selling}", "-x", "a-b", "m+", "a/b", 'say "hi"', '"', "{", "a}b", "{a{b}", " lead", "épée", "100%", "+", "-" }
    for _, a in ipairs(terms) do
        for _, b in ipairs(terms) do
            local cond = { any = { { a, b }, { b } }, none = { a, b } }
            assertEqual(show(parse(NS.RuleText.Format(cond))), show(cond), a .. " and " .. b)
        end
    end
    -- the builder's empty rows go; a regex has no text form
    assertEqual(NS.RuleText.Format({ any = { {}, { "", "a" }, { " " } }, none = { "" } }), "a")
    assertEqual(NS.RuleText.Format({ regex = "a" }), nil)
end)

test("text_errors_explained", function()
    for _, r in ipairs({
        { "wts summon", "Put / or + in front of summon at character 5." },
        { "-lf summon", "in front of summon at character 5." },
        { "wts +", "The + at the end has no word after it." },
        { "wts /", "The / at the end has no word after it." },
        { "+ wts", "The + at character 1 has no word in front of it." },
        { "/ wts", "The / at character 1 has no word in front of it." },
        { "wts + / port", "The / at character 7 has no word in front of it." },
        { "wts + + port", "The + at character 7 has no word in front of it." },
        { "a -b / c", "The / at character 6 follows a word to leave out." },
        { "a / -b", "The - at character 5 follows a /." },
        { "a -", "The - at character 3 has no word after it." },
        { "a - + b", "The - at character 3 has no word after it." },
        { '"dire maul', "The quote at character 1 is never closed." },
        { 'a / ""', "The quotes at character 5 hold nothing." },
        { "{selling", "The { at character 1 is never closed." },
        { "{sel{ling}", "The { at character 1 is never closed." },
        { "a + { }", "The { } at character 5 name no list." },
        { "selling}", "The } at character 8 closes nothing." },
        { "}", "The } at character 1 closes nothing." },
        -- a letter outside ASCII is one character, not two
        { "épée +/", "The / at character 7 has" },
    }) do
        local cond, err = NS.RuleText.Parse(r[1])
        assertEqual(cond, nil, r[1])
        assertTrue(err:find(r[2], 1, true) ~= nil, ("%q answered: %s"):format(r[1], err))
    end
end)

-- ---------------------------------------------------------------------------------------------
-- Matching
-- ---------------------------------------------------------------------------------------------

test("rules_any_and_none", function()
    local iNS = only({}, {
        { "summons", 'wts / cheap + summon -lf -"not now"' },
        { "maul", '"dire maul" / dm + buffs' },
        { "trade", "gem", channels = { "trade" } },
    })
    for _, r in ipairs({
        { "WTS SUMMON Tanaris 2g", "summons: wts, summon" },
        { "summon, cheap!", "summons: cheap, summon" },
        { "summon tanaris", "" },
        { "wts summon lf mage", "" },
        { "wts summon, not now", "" },
        { "wts summon now, not later", "summons: wts, summon" },
        -- whole words only
        { "wts summoner", "" },
        -- a phrase is its words in order, next to each other and whole
        { "Dire Maul buffs", "maul: dire maul, buffs" },
        { "maul dire buffs", "" },
        { "dire big maul buffs", "" },
        { "dire mauling buffs", "" },
        { "xdire maul dire maul buffs", "maul: dire maul, buffs" },
        -- all matching rules answer, in the order of the rules and not of the words
        { "gem dm buffs wts summon", "summons: wts, summon; maul: dm, buffs; trade: gem" },
    }) do assertEqual(match(iNS, r[1]), r[2], r[1]) end
    -- a rule may be for some channels only; without a channel to go by, as in the tester, it counts
    assertEqual(match(iNS, "gem", "trade"), "trade: gem")
    assertEqual(match(iNS, "gem", "general"), "")
    assertEqual(match(iNS, "gem"), "trade: gem")
end)

test("rules_regex", function()
    local iNS = only({}, { { "port", regex = "\\b(wts|selling)\\b.*\\bport(al)?s?\\b" }, { "nothing", regex = "x*" },
        { "maybe", regex = "\\by?" }, { "broken", regex = "(a" } })
    assertEqual(match(iNS, "WTS some PORTALS now"), "port: wts some portals")
    -- red under: a pattern that can take nothing matching every message
    assertEqual(match(iNS, "sample words"), "")
    assertTrue(iNS.Rules.Problem("nothing"):find("match every message", 1, true) ~= nil)
    assertTrue(iNS.Rules.Problem("broken"):find("never closed", 1, true) ~= nil)
    assertEqual(iNS.Rules.Problem("port"), nil)
end)

test("rules_lists_expand", function()
    local iNS = only({ selling = { "WTS", "for sale" }, summon = { "summon", "summom" }, empty = {} }, {
        { "summons", "{selling} + {Summon} -{empty}" },
        { "missing", "{nowhere} / gem" },
        { "gone", "{nowhere} + gem" },
    })
    assertEqual(match(iNS, "WTS SUMMOM"), "summons: wts, summom")
    assertEqual(match(iNS, "summon for sale"), "summons: for sale, summon")
    -- a list that is not there finds nothing, and the rest of its rule still works
    assertEqual(match(iNS, "gem"), "missing: gem")
    assertTrue(iNS.Rules.Problem("missing"):find("nowhere", 1, true) ~= nil)
    -- a changed list reaches the rules that use it
    local list = iNS.Rules.Copy("lists", "summon")
    list.words[#list.words + 1] = "Port Me"
    assertEqual(iNS.Rules.Save("lists", list), "summon")
    assertEqual(match(iNS, "wts port me"), "summons: wts, port me")
    -- and a player's own list is known by its name
    assertEqual(iNS.Rules.Save("lists", { id = "Nowhere", words = { "herb" } }), "nowhere")
    assertEqual(match(iNS, "herb gem"), "missing: herb; gone: herb, gem")
end)

test("rules_price_is_a_term", function()
    local iNS = only({}, { { "a", "gem + {price}" }, { "b", "{ Price }" }, { "c", "gem -{price}" }, { "d", "{price} / cheap + ore" } })
    for line, want in pairs({ ["gem 5g"] = "a: gem, 5g; b: 5g", ["gem"] = "c: gem", ["cheap ore"] = "d: cheap, ore", ["ore 50 silver, wts"] = "b: 50s; d: 50s, ore",
        ["wtb gem 2g 50s"] = "a: gem, 2g50s; b: 2g50s", ["price of a gem"] = "c: gem", ["gem 3.5k rio"] = "c: gem" }) do
        assertEqual(match(iNS, line), want, line)
    end
    for _, id in ipairs({ "a", "b", "c", "d" }) do assertEqual(iNS.Rules.Problem(id), nil, id) end
    assertEqual(iNS.RuleText.Format(parse("gem + {price} -{ price }")), "gem + {price} -{price}")
    -- red under: a rule that asks for nothing but a price tried on every message
    local tried, real = 0, iNS.Rules.Test
    iNS.Rules.Test = function(...)
        tried = tried + 1
        return real(...)
    end
    assertEqual(match(iNS, "sample words of no rule"), "")
    assertEqual(tried, 0)
    assertEqual(match(iNS, "sample words 5g"), "b: 5g")
    assertEqual(tried, 1, "the one that asks for ore as well is found by its ore")
    iNS.Rules.Test = real
end)

-- red under: a list of that name counting in place of the price, which stopped every shipped rule that asks for one
test("rules_price_is_no_name_for_a_list", function()
    local iNS = only({}, { { "a", "gem + {price}" } })
    local why = "{price} always means the price of a message, so a list cannot have this name. Give it another one."
    for _, name in ipairs({ "price", "Price", "  PRICE ", "{ price }" }) do
        local id, err = iNS.Rules.Save("lists", { id = name, words = { "coin" } })
        assertEqual(id, nil, name)
        assertEqual(err, why, name)
    end
    iNS.Rules.Together(function(all) assertEqual(all.Save("lists", { id = "Price", words = { "coin" } }), nil) end)
    assertEqual(#iNS.Rules.All("lists"), 0)
    assertEqual(iNS.Rules.Save("lists", { id = "prices", words = { "coin" } }), "prices", "another name")
    -- one that an earlier build saved changes nothing, cannot be changed, and can be removed
    iNS.db.global.content.lists.price = { own = true, words = { "coin" } }
    iNS.Rules.Save("rules", { name = "Mine", cond = parse("{Price} -coin"), tags = { "sample" } })
    assertEqual(match(iNS, "gem coin"), "")
    assertEqual(match(iNS, "gem 5g"), "a: gem, 5g; p1: 5g")
    assertEqual(iNS.Rules.Problem("a"), nil)
    assertEqual(iNS.Rules.HasWord("price", "coin"), false)
    local list = iNS.Rules.Copy("lists", "price")
    list.words[2] = "money"
    local id, err = iNS.Rules.Save("lists", list)
    assertEqual(id, nil)
    assertTrue(err:find("remove this one", 1, true) ~= nil, "it has no box for another name")
    assertEqual(iNS.Rules.Remove("lists", "price"), true)
    assertEqual(iNS.Rules.Get("lists", "price"), nil)
    assertEqual(match(iNS, "gem 5g"), "a: gem, 5g; p1: 5g")
end)

test("rules_price_in_a_pattern", function()
    local iNS = only({}, {})
    -- it can stand beside a pattern, as a word to leave out
    local out = assert(iNS.Rules.ToRegex(parse("gem / ore -{price}")))
    local works = iNS.Rules.Compile(out)
    assertTrue(iNS.Rules.Test(works, iNS.Clean.Text("a gem")) ~= nil)
    assertEqual(iNS.Rules.Test(works, iNS.Clean.Text("a gem 5g")), nil)
    -- red under: a price dropped without a word, so that the pattern finds every gem
    local none, why = iNS.Rules.ToRegex(parse("gem + {price}"))
    assertEqual(none, nil)
    assertEqual(why, "A pattern has no way to say {price}, so this rule stays one of words.")
end)

test("rules_list_for_the_beginning", function()
    local iNS = fresh(nil, function(S)
        S.shared, S.forever, S.retail = { tags = { { id = "sample", name = "Sample", order = 1 } },
            lists = { { id = "opens", first = true, words = { "want to buy", "wanted" } } },
            rules = { { id = "a", name = "a", when = "{opens} / cheap", tags = { "sample" } } } }, {}, {}
    end)
    for line, want in pairs({ ["want to buy gems"] = "a: want to buy", ["Want to buy!"] = "a: want to buy", ["I want to buy gems"] = "", ["want to buyers"] = "",
        ["wanted: gems"] = "a: wanted", ["gems wanted"] = "", ["they want to buy, wanted, cheap"] = "a: cheap" }) do
        assertEqual(match(iNS, line), want, line)
    end
    -- it stays that kind of list when the player changes its words
    local list = iNS.Rules.Copy("lists", "opens")
    list.words[#list.words + 1] = "need"
    iNS.Rules.Save("lists", list)
    assertEqual(match(iNS, "need gems") .. match(iNS, "I need gems"), "a: need")
    assertEqual(iNS.Rules.ToRegex(parse("{opens}")), nil, "a pattern would have to name it first in every order")
end)

test("rules_empty_never_matches", function()
    local iNS = only({ empty = {} }, {
        { "blank", "" }, { "none", "-lf" }, { "marks", '"!!!"' }, { "list", "{empty}" }, { "half", 'gem + "***"' },
    })
    for _, line in ipairs({ "sample words", "lf", "gem", "", "!!!" }) do assertEqual(match(iNS, line), "", line) end
    for _, id in ipairs({ "blank", "none", "marks", "list", "half" }) do
        assertTrue(iNS.Rules.Problem(id) ~= nil, id .. " says why it matches nothing")
    end
    -- the builder's empty second row asks for nothing
    local id = iNS.Rules.Save("rules", { name = "Mine", cond = { any = { { "gem" }, {} }, none = {} }, tags = { "sample" } })
    assertEqual(match(iNS, "gem"), id .. ": gem")
    assertEqual(iNS.Rules.Problem(id), nil)
end)

test("rules_index_skips", function()
    local rules = {}
    for i = 1, 50 do rules[i] = { "rule" .. i, "{selling} + word" .. i } end
    local iNS = only({ selling = { "wts", "selling" } }, rules)
    local tried, real = 0, iNS.Rules.Test
    iNS.Rules.Test = function(...)
        tried = tried + 1
        return real(...)
    end
    -- red under: every rule tried on every message
    assertEqual(match(iNS, "sample words of no rule"), "")
    assertEqual(tried, 0)
    -- red under: an index on the word all fifty share
    assertEqual(match(iNS, "wts something else"), "")
    assertEqual(tried, 0)
    assertEqual(match(iNS, "wts word7 word7"), "rule7: wts, word7")
    assertEqual(tried, 1)
end)

test("rules_no_match_no_garbage", function()
    local iNS = only({ selling = { "wts" } }, { { "a", '{selling} + summon / "dire maul"' }, { "b", regex = "wts.*portal" }, { "c", "{price} + gem" } })
    local c = iNS.Clean.Text("wts dire things and a summit in the sample city 5g")
    iNS.Rules.Match(c)
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    for _ = 1, 500 do iNS.Rules.Match(c, "trade") end
    local grown = collectgarbage("count") - before
    collectgarbage("restart")
    assertTrue(grown < 1, ("500 messages left %.1f KB behind"):format(grown))
end)

test("rules_step_limit_switches_off_after_three", function()
    local iNS = only({}, { { "slow", regex = "(a+)+b" }, { "fine", "gem" } })
    local told = {}
    iNS.NewBusTarget():RegisterMessage(iNS.MSG.RULE_STOPPED, function(_, id) told[#told + 1] = id end)
    local bad = ("a"):rep(40) .. " gem b"      -- without the b the pattern is not tried
    -- trying it in the editor does not count
    for _ = 1, 5 do
        local _, why = iNS.Rules.Test(iNS.Rules.Compile({ regex = "(a+)+b" }), iNS.Clean.Text(bad))
        assertEqual(why, "steps")
    end
    for i = 1, 3 do
        assertEqual(iNS.Rules.IsStopped("slow"), false, "before message " .. i)
        assertEqual(match(iNS, bad), "fine: gem")
    end
    assertEqual(iNS.Rules.IsStopped("slow"), true)
    assertEqual(match(iNS, "aab"), "", "a stopped rule is not tried")
    assertEqual(table.concat(told, ","), "slow")
    assertTrue(iNS.Rules.Problem("slow"):find("too slow", 1, true) ~= nil)
    -- still off after another rule changes, and nothing of it is saved
    iNS.Rules.Save("rules", { name = "Other", cond = parse("herb"), tags = { "sample" } })
    assertEqual(match(iNS, "aab"), "")
    assertEqual(iNS.Rules.Get("rules", "slow").enabled, true)
    -- a better pattern starts afresh
    local rule = iNS.Rules.Copy("rules", "slow")
    rule.cond = { regex = "a+b" }
    iNS.Rules.Save("rules", rule)
    assertEqual(iNS.Rules.IsStopped("slow"), false)
    assertEqual(match(iNS, "aab"), "slow: aab")
end)

test("rules_regex_skips", function()
    local iNS = only({}, { { "a", regex = "(wts|selling).*sample1" }, { "b", regex = "(wts|selling).*sample2" } })
    match(iNS, "")      -- compiled, which looks for an empty match
    local tried, real = 0, iNS.Regex.Find
    iNS.Regex.Find = function(...)
        tried = tried + 1
        return real(...)
    end
    -- red under: every pattern run on every message
    assertEqual(match(iNS, "sample words of no rule"), "")
    assertEqual(match(iNS, "wts something else"), "")
    assertEqual(tried, 0)
    assertEqual(match(iNS, "wts sample2"), "b: wts sample2")
    assertEqual(tried, 1)
end)

test("rules_regex_steps_per_message", function()
    -- forty patterns, each well under its own limit, that all go through the whole line
    local rules = {}
    for i = 1, 40 do rules[i] = { "rule" .. i, regex = "\\bwts\\b.*\\d+x{" .. i .. "}" } end
    rules[41] = { "word", "gem" }
    local iNS = only({}, rules)
    local spent, real = 0, iNS.Regex.Find
    iNS.Regex.Find = function(...)
        local first, last, why = real(...)
        spent = spent + iNS.Regex.Spent()
        return first, last, why
    end
    local line = "wts gem " .. ("12 and 34 "):rep(24) .. "x"
    -- red under: a message that costs as much as there are patterns
    for _ = 1, 5 do
        spent = 0
        assertEqual(match(iNS, line), "word: gem", "the other rules are not touched")
        assertTrue(spent > 0 and spent <= iNS.Rules.PATTERN_STEPS + 300, spent .. " steps")
    end
    assertEqual(iNS.Rules.Crowded(), 5)
    -- it is no rule's own fault, so none is switched off, and the next message starts afresh
    for i = 1, 40 do assertEqual(iNS.Rules.IsStopped("rule" .. i), false) end
    assertEqual(match(iNS, "wts 5xxx"), "rule1: wts 5x; rule2: wts 5xx; rule3: wts 5xxx")
    assertEqual(iNS.Rules.Crowded(), 5)
end)

-- ---------------------------------------------------------------------------------------------
-- Shipped content and the player's changes
-- ---------------------------------------------------------------------------------------------

test("rules_edit_survives_shipped_update", function()
    local iNS = fresh()
    local R = iNS.Rules
    local rule = R.Copy("rules", "crafting")
    rule.name = "My ads"
    R.Save("rules", rule)
    rule = R.Copy("rules", "recruiting")
    rule.cond = parse("gem")
    R.Save("rules", rule)
    rule = R.Copy("rules", "boosts")
    rule.enabled = false
    R.Save("rules", rule)
    local list = R.Copy("lists", "selling")
    list.words = { "wts", "gem for you" }           -- one put in, the others taken out
    R.Save("lists", list)
    local mine = R.Save("rules", { name = "Mine", cond = parse("herb"), tags = { "junk" } })
    assertTrue(R.Remove("rules", "junk"))
    -- only what differs is saved
    local saved = iNS.db.global.content
    assertEqual(show(saved.rules.crafting), show({ name = "My ads" }))
    assertEqual(show(saved.rules.boosts), show({ enabled = false }))
    assertEqual(show(saved.lists.selling.add), show({ "gem for you" }))

    -- the next version ships better rules and words
    iNS = fresh(saved, function(S)
        for _, id in ipairs({ "crafting", "recruiting", "boosts", "junk" }) do
            shippedItem(S.shared, "rules", id).when = "better"
        end
        local words = shippedItem(S.shared, "lists", "selling").words
        words[#words + 1] = "newword"
    end)
    R = iNS.Rules
    local function text(id) return iNS.RuleText.Format(R.Get("rules", id).cond) end
    assertEqual(R.Get("rules", "crafting").name, "My ads")
    assertEqual(text("crafting"), "better")
    assertEqual(text("recruiting"), "gem")
    assertEqual(text("boosts"), "better")
    assertEqual(R.Get("rules", "boosts").enabled, false)
    assertEqual(R.Get("rules", "junk"), nil)
    assertEqual(R.Get("rules", mine).name, "Mine")
    assertEqual(table.concat(R.Get("lists", "selling").words, ","), "wts,newword,gem for you")
end)

test("rules_reset_to_default", function()
    local iNS = fresh()
    local R, saved = iNS.Rules, iNS.db.global.content
    local before = show(R.All("rules")) .. show(R.All("tags")) .. show(R.All("lists"))
    for _, kind in ipairs({ "rules", "tags" }) do
        local item = R.Copy(kind, "goods")
        item.name = "Changed"
        R.Save(kind, item)
        assertEqual(R.Get(kind, "goods").changed, true)
    end
    R.Save("lists", { id = "selling", words = {} })
    R.Remove("rules", "junk")
    R.Remove("tags", "junk")
    assertEqual(R.Removed("rules")[1].id, "junk")
    for _, kind in ipairs({ "rules", "tags", "lists" }) do
        assertTrue(R.Reset(kind, kind == "lists" and "selling" or "goods"), kind)
        if kind ~= "lists" then assertTrue(R.Reset(kind, "junk"), kind) end
        assertEqual(show(saved[kind]), "{}", kind)
    end
    assertEqual(show(R.All("rules")) .. show(R.All("tags")) .. show(R.All("lists")), before)
    -- saving something back to what is shipped is no difference either
    local rule = R.Copy("rules", "goods")
    rule.enabled = false
    R.Save("rules", rule)
    rule.enabled = true
    R.Save("rules", rule)
    assertEqual(show(saved.rules), "{}")
    -- the player's own rule has no default to go back to
    local mine = R.Save("rules", { name = "Mine", cond = parse("herb"), tags = { "junk" } })
    assertEqual(R.Reset("rules", mine), false)
    assertTrue(R.Remove("rules", mine))
    assertEqual(R.Get("rules", mine), nil)
    -- and a number is never used twice
    assertTrue(R.Save("rules", { name = "Next", cond = parse("herb"), tags = { "junk" } }) ~= mine)
end)

test("rules_save_refuses", function()
    local R = fresh().Rules
    for _, r in ipairs({ { "rules", { name = " ", tags = {} } }, { "tags", {} }, { "lists", { id = "{!}", words = {} } },
        { "rules", { id = "nosuch", name = "Sample" } } }) do
        local id, err = R.Save(r[1], r[2])
        assertEqual(id, nil)
        assertTrue(type(err) == "string" and err ~= "")
    end
end)

test("rules_keep_nothing_they_are_handed", function()
    -- red under: a saved rule that shares a table with the editor, so an edit that is given up still counts
    local iNS = fresh()
    local rule = { name = "Mine", cond = parse("herb"), tags = { "junk" }, channels = { "trade" } }
    local id = iNS.Rules.Save("rules", rule)
    rule.cond.any[1][1], rule.tags[1], rule.channels[1] = "gem", "goods", "general"
    local copy = iNS.Rules.Copy("rules", id)
    copy.cond.any[1][1] = "gem"
    local kept = iNS.Rules.Get("rules", id)
    assertEqual(show({ kept.cond.any, kept.tags, kept.channels }), show({ { { "herb" } }, { "junk" }, { "trade" } }))
end)

test("rules_removed_tag_leaves_its_rules", function()
    local iNS = fresh()
    local R = iNS.Rules
    local own = R.Save("tags", { name = "Gems", color = "ffffff" })
    assertEqual(R.Get("tags", own).chat, "hide")
    assertTrue(R.Get("tags", own).order > R.Get("tags", "addons").order, "a new tag comes last")
    local id = R.Save("rules", { name = "Mine", cond = parse("herb"), tags = { own, "junk" } })
    R.Remove("tags", own)
    assertEqual(show(R.Get("rules", id).tags), show({ "junk" }))
    assertEqual(match(iNS, "herb"), id .. ": herb")
    R.Remove("tags", "junk")
    -- a rule with no tag left finds nothing and says so
    assertEqual(match(iNS, "herb"), "")
    assertTrue(R.Problem(id) ~= nil)
    R.Reset("tags", "junk")
    assertEqual(match(iNS, "herb"), id .. ": herb")
end)

test("rules_saved_without_a_tag_get_it_back", function()
    -- red under: a save while a tag is gone that saves the shorter list of tags
    local iNS = fresh()
    local R, saved = iNS.Rules, iNS.db.global.content
    local own = R.Save("rules", { name = "Mine", cond = parse("herb"), tags = { "junk", "goods" } })
    R.Remove("tags", "junk")
    for _, id in ipairs({ "junk", own }) do
        local rule = R.Copy("rules", id)
        rule.name = "Renamed"
        R.Save("rules", rule)
    end
    assertEqual(show(saved.rules.junk), show({ name = "Renamed" }), "the tags still follow the shipped rule")
    -- an editor opened while the tag was gone and saved when it is back
    local late = R.Copy("rules", own)
    R.Reset("tags", "junk")
    assertEqual(show(R.Get("rules", "junk").tags), show({ "junk" }))
    assertEqual(R.Problem("junk"), nil)
    R.Save("rules", late)
    local tags = R.Copy("rules", own).tags
    table.sort(tags)
    assertEqual(show(tags), show({ "goods", "junk" }))
    -- other tags chosen meanwhile stand beside it, and a tag the player takes off stays off
    R.Remove("tags", "junk")
    local rule = R.Copy("rules", own)
    rule.tags = { "boosts" }
    R.Save("rules", rule)
    R.Reset("tags", "junk")
    rule = R.Copy("rules", own)
    table.sort(rule.tags)
    assertEqual(show(rule.tags), show({ "boosts", "junk" }))
    rule.tags = { "boosts" }
    R.Save("rules", rule)
    assertEqual(show(R.Get("rules", own).tags), show({ "boosts" }))
end)

test("rules_not_in_the_profile", function()
    local iNS = fresh()
    local id = iNS.Rules.Save("rules", { name = "Mine", cond = parse("herb"), tags = { "junk" } })
    iNS.db:ResetProfile()
    assertEqual(iNS.Rules.Get("rules", id).name, "Mine")
end)

test("rules_client_content", function()
    local R = NS.Rules
    local want = {
        shared = { "Goods", "Crafting", "Enchanting", "Groups", "Recruiting", "Boosts", "Junk", "Other languages", "Addons", "Addon errors", "Addon startup" },
        forever = { "Summons", "Portals", "Food & water", "Lockboxes" },
        retail = { "Mythic+", "Raids & delves", "Crafting orders" },
    }
    local mine, other = want.retail, want.forever
    if T.forever then mine, other = other, mine end
    local starts = { Groups = "once", ["Mythic+"] = "once", ["Raids & delves"] = "once", Junk = "block", ["Other languages"] = "block",
        ["Addon errors"] = "show" }
    local byName, order = {}, 0
    for _, tag in ipairs(R.All("tags")) do
        byName[tag.name] = tag
        assertTrue(tag.color:match("^%x%x%x%x%x%x$") and tag.icon ~= nil, tag.name .. " has a color and an icon")
        assertTrue(tag.order > order, tag.name .. " has a place of its own")
        assertEqual(tag.chat, starts[tag.name] or "hide", tag.name)
        order = tag.order
    end
    assertEqual(#R.All("tags"), #want.shared + #mine)
    for _, name in ipairs(want.shared) do assertTrue(byName[name] ~= nil, name) end
    for _, name in ipairs(mine) do assertTrue(byName[name] ~= nil, name) end
    for _, name in ipairs(other) do assertEqual(byName[name], nil, name) end
    assertEqual(R.Get("lists", "summon") ~= nil, T.forever)
end)

test("rules_shipped_rules_work", function()
    -- every shipped rule can match here, and every tag has one but the language filter's, which the addon gives by itself
    local R = NS.Rules
    local used = {}
    for _, rule in ipairs(R.All("rules")) do
        assertEqual(R.Problem(rule.id), nil, rule.id)
        assertTrue(rule.enabled and rule.shipped, rule.id)
        for _, id in ipairs(rule.tags) do used[id] = true end
    end
    for _, tag in ipairs(R.All("tags")) do assertEqual(used[tag.id] == true, tag.id ~= "languages", tag.name) end
    for _, id in ipairs({ "selling", "buying", "offers", "wanted", "dungeon", "class", "profession", "city" }) do
        assertTrue(#R.Get("lists", id).words > 0, "{" .. id .. "}")
    end
end)

test("rules_shipped_ids_and_tags", function()
    -- red under: an id used twice, or a rule for a tag its client does not have (dropped without a word)
    for _, key in ipairs({ "forever", "retail" }) do
        local tags = {}
        for _, kind in ipairs({ "tags", "lists", "rules" }) do
            local seen = {}
            for _, set in ipairs({ NS.SHIPPED.shared, NS.SHIPPED[key] }) do
                for _, item in ipairs(set[kind]) do
                    assertTrue(not seen[item.id], key .. ": " .. kind .. " " .. item.id .. " twice")
                    assertTrue(not item.id:find("^p%d"), item.id .. " looks like a player's")
                    seen[item.id] = true
                    if kind == "tags" then tags[item.id] = true end
                    for _, tag in ipairs(item.tags or {}) do assertTrue(tags[tag], key .. ": " .. item.id .. " " .. tag) end
                end
            end
        end
    end
end)

-- ── rules for what other addons print ───────────────────────────────────────────────────────

-- One with rules for both sides: { id, text, addon rule or not, more }.
local function both(rules)
    local own = {}      -- those with a pattern: no shipped rule is one
    local iNS, m = fresh(nil, function(S)
        S.shared, S.forever, S.retail = { tags = { { id = "sample", name = "Sample", order = 1 } }, lists = {}, rules = {} }, {}, {}
        for _, r in ipairs(rules) do
            local more = r[4] or {}
            local to = more.regex and own or S.shared.rules
            to[#to + 1] = { id = r[1], name = r[1], when = r[2], cond = more.regex and { regex = more.regex } or nil, tags = { "sample" },
                source = r[3] and "addon" or nil, addons = more.addons, channels = more.channels }
        end
    end)
    for _, rule in ipairs(own) do T.ownRule(iNS, rule) end
    return iNS, m
end

-- What an addon's line matches, by the rules' ids.
local function matchAddon(iNS, line, addon)
    local out = {}
    for i, hit in ipairs(iNS.Rules.MatchAddon(iNS.Clean.Text(line), addon)) do out[i] = hit.rule.id end
    return table.concat(out, " ")
end

test("rules: an addon rule is not asked about players, nor a player rule about addons", function()
    local iNS = both({ { "said", "ready" }, { "printed", "ready", true }, { "all", nil, true },
        { "said_pattern", nil, false, { regex = "ready" } }, { "printed_pattern", nil, true, { regex = "read[a-z]" } } })
    assertEqual(match(iNS, "sample ready"), "said: ready; said_pattern: ready")
    assertEqual(matchAddon(iNS, "sample ready", "MockTalker"), "printed all printed_pattern")
    assertEqual(match(iNS, "nothing here"), "")
    -- nothing matches: the same empty table as for a player's message
    iNS.Rules.Remove("rules", "all")
    assertTrue(iNS.Rules.MatchAddon(iNS.Clean.Text("nothing"), "MockTalker") == iNS.Rules.Match(iNS.Clean.Text("nothing")))
end)

test("rules: without words it takes every line, from the addons it names or from all", function()
    local iNS = both({ { "all", nil, true }, { "two", nil, true, { addons = { "MockTalker", "MockOther" } } },
        { "but", "-ready", true }, { "worded", '"done ready" / alarm', true, { addons = { "MockTalker" } } }, { "nobody", nil } })
    assertEqual(matchAddon(iNS, "sample ready", "MockTalker"), "all two")
    assertEqual(matchAddon(iNS, "sample", "MockOther"), "all two but")
    assertEqual(matchAddon(iNS, "all done ready", "MockTalker"), "all two worded")
    assertEqual(matchAddon(iNS, "all done ready", "MockThird"), "all")
    assertEqual(matchAddon(iNS, "-----", "MockThird"), "all but", "a line without a word is a line")
    assertEqual(matchAddon(iNS, "an alarm", nil), "all two but worded", "with no addon to go by, as in the tester")
    assertEqual(#iNS.Rules.MatchAddon(iNS.Clean.Text("sample"), "MockThird")[1].why, 0)
    -- one for players still needs words
    local R = iNS.Rules
    assertEqual(R.Problem("all"), nil)
    assertEqual(R.Problem("nobody"), "This rule has no words to look for, so it matches nothing.")
    assertEqual(match(iNS, "sample"), "")
end)

test("rules: a phrase that an addon rule leaves out stands within one part of the line", function()
    local iNS = both({ { "printed", 'sample -"no crate" -"1.5 k" -alarm', true }, { "pattern", nil, true, { regex = "sample" } }, { "said", 'sample -"no crate"' } })
    local item = iNS.Rules.Copy("rules", "pattern")
    item.cond.none = { "no crate" }
    iNS.Rules.Save("rules", item)
    for line, want in pairs({
        ["sample: no crate"] = "", ["sample, No  |cffff0000Crate|r."] = "", ["sample no-crate"] = "",
        ["sample: no, crate 3"] = "printed pattern", ["sample no. Crate"] = "printed pattern", ["sample [no] crate"] = "printed pattern",
        ["sample no - crate"] = "printed pattern", ["sample no, crate, no crate"] = "",
        ["sample 1.5 k"] = "pattern", ["sample 1, alarm"] = "pattern",
    }) do assertEqual(matchAddon(iNS, line, "MockTalker"), want, line) end
    -- for players punctuation says nothing, as before
    assertEqual(match(iNS, "sample: no, crate 3"), "")
end)

test("rules: a phrase with punctuation of its own is left out of an addon rule as it was typed", function()
    for phrase, lines in pairs({
        ["MockTalker: sample loaded"] = { ["MockTalker: sample loaded"] = false, ["|cff00ff00MockTalker|r: Sample loaded."] = false, ["MockTalker: sample"] = true },
        ["[MockTalker] sample"] = { ["[MockTalker] sample loaded"] = false, ["MockOther: sample"] = true },
        ["v2.1, sample"] = { ["MockTalker v2.1, sample"] = false, ["v2, 1 sample"] = true },
        ["sample - ready"] = { ["sample - ready"] = false, ["sample not ready"] = true },
        -- one without any goes on to need one part of the line
        ["no sample"] = { ["no sample"] = false, ["errors: no, sample 3"] = true },
    }) do
        local iNS = both({ { "printed", "sample", true } })
        local item = iNS.Rules.Copy("rules", "printed")
        item.cond.none = { phrase }
        iNS.Rules.Save("rules", item)
        for line, matches in pairs(lines) do
            assertEqual(matchAddon(iNS, line, "MockTalker"), matches and "printed" or "", phrase .. " in " .. line)
        end
    end
end)

test("rules: an addon rule keeps its addons, and neither a side nor channels", function()
    local iNS = both({ { "said", "sample =offer", false, { channels = { "trade" } } }, { "printed", nil, true, { addons = { "MockTalker" } } } })
    local R = iNS.Rules
    local id = R.Save("rules", { name = "Mock", source = "addon", addons = { "MockTalker", "MockTalker", " ", "MockOther" }, channels = { "trade" },
        cond = iNS.RuleText.Parse("sample =offer"), tags = { "sample" } })
    assertEqual(show(R.Get("rules", id).addons), '{1="MockTalker",2="MockOther"}')
    assertEqual(R.Get("rules", id).source, "addon")
    assertEqual(R.Get("rules", id).channels, nil)
    assertEqual(R.Get("rules", id).cond.side, nil)
    assertEqual(matchAddon(iNS, "wts sample", "MockOther"), id)
    -- one for players names no addon, and a source that is none is one for players
    id = R.Save("rules", { name = "Mock two", source = "other", addons = { "MockTalker" }, cond = iNS.RuleText.Parse("sample"), tags = { "sample" } })
    assertEqual(tostring(R.Get("rules", id).source) .. tostring(R.Get("rules", id).addons), "nilnil")
    -- a shipped one changed from one side to the other and put back
    local item = R.Copy("rules", "said")
    item.source = "addon"
    R.Save("rules", item)
    assertEqual(show(iNS.db.global.content.rules.said), '{channels=false,cond={any={1={1="sample"}},none={}},source="addon"}')
    assertEqual(matchAddon(iNS, "sample", "MockThird"), "said")
    assertEqual(match(iNS, "wts sample", "trade"), id .. ": sample")
    item = R.Copy("rules", "printed")
    item.source, item.cond = nil, iNS.RuleText.Parse("crate")
    R.Save("rules", item)
    assertEqual(match(iNS, "a crate"), "printed: crate")
    for _, back in ipairs({ "said", "printed" }) do assertTrue(R.Reset("rules", back)) end
    assertEqual(show(R.Get("rules", "printed").addons), '{1="MockTalker"}')
    assertEqual(matchAddon(iNS, "a crate", "MockTalker"), "printed")
    -- the order of the addons is no change, and a name may not be too long
    item = R.Copy("rules", "printed")
    R.Save("rules", item)
    assertEqual(iNS.db.global.content.rules.printed == nil or next(iNS.db.global.content.rules.printed) == nil, true)
    item.addons = { ("x"):rep(R.MAX_TEXT + 1) }
    assertEqual((R.Save("rules", item)), nil)
end)

test("rules: a line an addon printed is taken apart once, however many phrases are left out", function()
    -- red under: every phrase of every rule that takes the line apart anew, so that an import within its limit stops the game
    local iNS = both({ { "one", 'ready -"no go" -"no stop" -"go: on"', true }, { "two", 'ready -"no go" -"no stop"', true }, { "three", 'ready -"go on"', true } })
    local lines = { iNS.Clean.Text("sample ready: no. go"), iNS.Clean.Text("sample ready: no. stop, no go"), iNS.Clean.Text("sample ready. go: on") }
    iNS.Rules.MatchAddon(iNS.Clean.Text("nothing"), "MockTalker")      -- the index
    local asked, real = 0, iNS.Clean.Text
    iNS.Clean.Text = function(...)
        asked = asked + 1
        return real(...)
    end
    local function said(c)
        local out = {}
        for i, hit in ipairs(iNS.Rules.MatchAddon(c, "MockTalker")) do out[i] = hit.rule.id end
        return table.concat(out, " ")
    end
    assertEqual(said(lines[1]), "one two three")
    assertEqual(asked, 3, "its three parts")
    assertEqual(said(lines[2]), "three")
    assertEqual(asked, 7, "and the four of the next")
    assertEqual(said(lines[3]), "two three", "a phrase with a colon goes over parts")
    -- the index is built anew after any change
    asked = 0
    iNS.Rules.Save("tags", { name = "Mock tag" })
    said(lines[3])
    assertTrue(asked <= 6, "the words are not taken apart again: " .. asked)
end)

test("rules: a pattern that is too slow for addon lines is switched off as well", function()
    local iNS = both({ { "slow", nil, true, { regex = "(a+)+b" } } })
    local line = iNS.Clean.Text(("a"):rep(60) .. " b")
    for _ = 1, iNS.Rules.MAX_STOPS do iNS.Rules.MatchAddon(line, "MockTalker", true) end
    assertTrue(not iNS.Rules.IsStopped("slow"))
    for _ = 1, iNS.Rules.MAX_STOPS do assertEqual(select(2, iNS.Rules.MatchAddon(line, "MockTalker")), true) end
    assertTrue(iNS.Rules.IsStopped("slow"))
end)
