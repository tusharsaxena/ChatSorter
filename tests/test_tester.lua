-- tests/test_tester.lua — what the tester says about a message (modules/Tester.lua) and how it is reached from the board.
-- Every line and name here is made up.
local T = _G.CS_TEST
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- An enabled addon that ships two tags, one list and these rules, { name, text, tag, more }; one with { regex = pattern } is the player's.
local function fresh(rules, filter)
    local iNS, m = T.newAddon()
    local S = iNS.SHIPPED
    S.shared, S.forever, S.retail = {
        tags = {
            { id = "ware", name = "Ware", color = "f0a940", order = 1, chat = "hide" },
            { id = "gem", name = "Gem", color = "5fd07a", order = 2, chat = "show" },
        },
        lists = { { id = "selling", words = { "wts", "selling" } }, { id = "summon", words = { "summon", "summom" } } },
        rules = {},
    }, {}, {}
    local own = {}
    for _, r in ipairs(rules or { { "Summons", "{selling} + {summon}", "ware" }, { "Gems", "gem / gems", "gem" } }) do
        local more, isText = r[4] or {}, type(r[2]) == "string"
        local to = isText and S.shared.rules or own
        to[#to + 1] = { id = r[1]:lower(), name = r[1], tags = { r[3] }, channels = more.channels, enabled = more.enabled,
            when = isText and r[2] or nil, cond = not isText and r[2] or nil }
    end
    if filter then S.shared.tags[3] = { id = "languages", name = "Other languages", color = "8fa3b8", order = 3, chat = "block" } end
    iNS.addon:OnInitialize()
    for _, rule in ipairs(own) do T.ownRule(iNS, rule) end
    iNS.db.profile.skin.pickerSeen = true
    iNS.addon:OnEnable()
    return iNS, m
end

-- The lines the tester writes, joined.
local function say(iNS, raw, rule)
    local out = {}
    for i, line in ipairs(iNS.Tester.Lines(iNS.Tester.Explain(raw, rule))) do out[i] = line.text end
    return table.concat(out, " | ")
end

test("tester_explains", function()
    local iNS = fresh()
    assertEqual(say(iNS, "WTS cheap SUMMOM to Sample"),
        "Chat hides it, and the board lists it. | Summons matches because of “wts” and “summom”")
    local found = iNS.Tester.Explain("wts summon and gems")
    assertEqual(table.concat(found.tags, " "), "ware gem", "the tags, in the board's order")
    assertEqual(found.show, "show", "and what chat does: the most visible setting wins")
    assertEqual(say(iNS, "hello there"), "No rule matches, so this message stays in chat.")
    assertEqual(say(iNS, " ... "), "Paste a message to see what the rules make of it.")
    -- nothing is filed by it
    assertEqual(iNS.Store.Count(), 0)
end)

test("tester_uses_the_edited_rule", function()
    local iNS = fresh()
    local rule = iNS.Rules.Copy("rules", "summons")
    rule.cond = iNS.RuleText.Parse("portal")
    assertEqual(say(iNS, "wts summon", rule), "No rule matches, so this message stays in chat.", "not as it is saved")
    assertEqual(say(iNS, "sample portal", rule), "Chat hides it, and the board lists it. | Summons matches because of “portal”")
    -- one that would do nothing says so, and gives no tag
    rule.enabled = false
    assertEqual(say(iNS, "sample portal", rule), "This message stays in chat. | Summons matches because of “portal” (the rule is off)")
    rule.enabled, rule.tags = true, {}
    assertEqual(say(iNS, "sample portal", rule), "This message stays in chat. | Summons matches because of “portal” (the rule has no tag)")
    -- a new rule has no name yet
    rule.id, rule.name, rule.tags = nil, "", { "ware" }
    assertEqual(say(iNS, "sample portal", rule), "Chat hides it, and the board lists it. | This rule matches because of “portal”")
end)

-- red under: the ids a draft names being counted, whether there is such a tag or not
test("tester_draft_whose_tag_was_removed", function()
    local iNS = fresh()
    local d = iNS.Draft.Open("rules", "gems")
    iNS.Draft.AddWord(d, 1, "sample")
    local function verdict() return (iNS.Tester.Verdict(iNS.Tester.Explain("sample gem", d.item), d.item)) end
    assertEqual(verdict(), "This rule catches it.")
    assertEqual(iNS.Draft.Problem(d), nil)
    iNS.Rules.Remove("tags", "gem")
    assertEqual(verdict(), "This rule would catch it, but it has no tag.")
    assertTrue(iNS.Draft.Problem(d):find("has no tag") ~= nil, "the editor says so before it is saved")
    -- one that is only made with the rule counts, and so does one of two that is left
    d.item.newTag = "Sample tag"
    assertEqual(verdict(), "This rule catches it.")
    d.item.newTag = nil
    iNS.Draft.FlipTag(d, "ware")
    assertEqual(verdict(), "This rule catches it.")
    assertEqual(iNS.Draft.Problem(d), nil)
end)

test("tester_says_where_a_rule_counts", function()
    local iNS = fresh({ { "Summons", "summon", "ware", { channels = { "trade", "#samplechannel" } } } })
    assertEqual(say(iNS, "summon"),
        "Chat hides it, and the board lists it. | Summons matches because of “summon” (only in Trade, samplechannel)")
end)

-- A pattern that needs far more steps than it gets on this line.
local SLOW, LONG = "(a+)+b", ("a"):rep(60) .. " b"

test("tester_says_when_a_pattern_took_too_long", function()
    local iNS = fresh({ { "Slow", { regex = SLOW }, "ware" } })
    local line = "This pattern took too long on this message and was stopped, so it counts as no match."
    for _ = 1, iNS.Rules.MAX_STOPS + 2 do
        assertEqual(say(iNS, LONG, iNS.Rules.Copy("rules", "slow")), "No rule matches, so this message stays in chat. | " .. line)
    end
    assertFalse(iNS.Rules.IsStopped("slow"), "trying a message counts against no rule")
    assertEqual(say(iNS, LONG),
        "No rule matches, so this message stays in chat. | A pattern was too slow for this message, so a rule may be missing here.")
    assertEqual(say(iNS, "nothing here"), "No rule matches, so this message stays in chat.")
    assertTrue(iNS.Rules.Problem("slow") == nil)
end)

test("tester: it says when the filter catches a message", function()
    local RUSSIAN = "продам ткань дешево"
    assertEqual(fresh().Tester.Explain(RUSSIAN).script, nil, "without the tag it is off")
    local iNS = fresh(nil, true)
    local found = iNS.Tester.Explain(RUSSIAN)
    assertEqual(found.script, "cyrillic")
    assertEqual(found.show, "block")
    assertEqual(table.concat(found.tags, " "), "languages")
    assertEqual(#found.matches, 0)
    assertEqual(say(iNS, RUSSIAN),
        "Chat hides it. The board lists it only under a tag that blocks. | The language filter catches it: enough of its letters are Cyrillic.")
    -- with a rule as well
    found = iNS.Tester.Explain("gem " .. RUSSIAN)
    assertEqual(table.concat(found.tags, " "), "gem languages")
    assertEqual(found.show, "block")
    assertTrue(say(iNS, "gem " .. RUSSIAN):find("Gems matches because of", 1, true) ~= nil)
    assertEqual(table.concat(iNS.Tester.CaughtBy("gem " .. RUSSIAN, "trade"), ", "), "Gems, the language filter")
    -- a script that is off catches nothing
    iNS.SetByPath("languages.cyrillic", false)
    assertEqual(iNS.Tester.Explain(RUSSIAN).script, nil)
    assertEqual(say(iNS, RUSSIAN), "No rule matches, so this message stays in chat.")
end)

-- An addon rule with this text, as it is being edited.
local function addonRule(iNS, text, addons, more)
    local rule = { name = "Mock", enabled = true, source = "addon", addons = addons, cond = iNS.RuleText.Parse(text), tags = { "ware" } }
    for k, v in pairs(more or {}) do rule[k] = v end
    return rule
end

test("tester: an addon rule is tried with the addon rules, as the first addon it names", function()
    local iNS = fresh(nil, true)
    iNS.Rules.Save("rules", { name = "Gem reports", source = "addon", addons = { "MockTalker" }, cond = iNS.RuleText.Parse("gems"), tags = { "gem" } })
    iNS.Rules.Save("rules", { name = "Others", source = "addon", addons = { "MockOther" }, cond = iNS.RuleText.Parse(""), tags = { "gem" } })
    local rule = addonRule(iNS, "ready", { "MockTalker", "MockThird" })
    assertEqual(say(iNS, "gems ready", rule), "Chat shows it, and the board lists it. | Mock matches because of “ready” (only from MockTalker, MockThird)"
        .. " | Gem reports matches because of “gems” (only from MockTalker)")
    assertEqual(iNS.Tester.Verdict(iNS.Tester.Explain("gems ready", rule), rule), "This rule catches it, but only from MockTalker, MockThird.")
    -- for any addon the rules for some count too, as a rule's channels do for players
    rule = addonRule(iNS, "")
    assertEqual(say(iNS, "sample", rule), "Chat shows it, and the board lists it. | Mock matches every line | Others matches every line (only from MockOther)")
    assertEqual(iNS.Tester.Verdict(iNS.Tester.Explain("sample", rule), rule), "This rule catches it.")
    -- the language filter does not look at these lines, and a player's rule is not asked about them
    assertEqual(iNS.Tester.Explain("продам ткань дешево", rule).script, nil)
    assertEqual(#iNS.Tester.Explain("wts summon and gems").matches, 2)
end)

test("tester: an addon set to show counts as one more tag set to show", function()
    local iNS = fresh()
    iNS.AddonLines.SetChat("MockTalker", "show")
    assertEqual(iNS.Tester.Explain("ready", addonRule(iNS, "ready", { "MockTalker" })).show, "show")
    assertEqual(iNS.Tester.Explain("ready", addonRule(iNS, "ready", { "MockOther" })).show, "hide")
    assertEqual(iNS.Tester.Explain("ready", addonRule(iNS, "ready", { "MockTalker" }, { tags = {}, newTag = "Sample" })).show, "show")
    assertEqual(iNS.Tester.Explain("ready", addonRule(iNS, "ready", nil, { tags = {}, newTag = "Sample" })).show, "hide")
    iNS.Judge.SetTagChat("ware", "block")
    assertEqual(iNS.Tester.Explain("ready", addonRule(iNS, "ready", { "MockTalker" })).show, "block")
    assertEqual(iNS.Tester.Explain("nothing", addonRule(iNS, "ready", { "MockTalker" })).show, nil)
end)
