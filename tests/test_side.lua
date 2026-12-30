-- tests/test_side.lua — modules/Side.lua: whether an ad offers something or wants it, and what the rows, the rules, import and
-- learning do with that. Every line and name here is made up.
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local function side(line, iNS)
    iNS = iNS or NS
    return iNS.Side.Of(iNS.Clean.Text(line)) or "none"
end

-- Each group of lines has the side it stands under.
local function sides(groups)
    for want, lines in pairs(groups) do
        for _, line in ipairs(lines) do assertEqual(side(line), want, line) end
    end
end

-- An addon of its own on what an earlier session saved.
local function fresh(saved, ship)
    local iNS, m = T.newAddon({ mock = function(mock) mock.GetServerTime = function() return 1000000 end end })
    if saved then _G.ChatSorterDB = saved end
    if ship then ship(iNS.SHIPPED) end
    iNS.addon:OnInitialize()
    return iNS, m
end

local function parse(s)
    local cond, err = NS.RuleText.Parse(s)
    assertTrue(cond ~= nil, s .. ": " .. tostring(err))
    return cond
end
local function errorOf(s)
    local cond, err = NS.RuleText.Parse(s)
    assertEqual(cond, nil, s)
    return err
end

-- The rules a line matches, by id.
local function match(iNS, line)
    local out = {}
    for i, hit in ipairs(iNS.Rules.Match(iNS.Clean.Text(line))) do out[i] = hit.rule.id end
    return table.concat(out, " ")
end

test("side_table: items and services", function()
    sides({
        offer = {
            "WTS Sample Blade 20g", "selling moongems, whisper Mocka", "[Sample Blade] for sale", "Tailor LFW, bags of every size",
            "Blacksmith looking for work, tips only", "WTSummon to Sampletown 2g", "want to sell 3 stacks of sample cloth",
        },
        want = {
            "WTB Large Sample Shard 6g each", "buying old books, any amount", "LF enchanter for Sample Fury, my mats",
            "looking for a blacksmith with sample plans", "LF mage for water", "lf portal to Sampletown", "LF Sample Orb",
            "want to buy sample ore", "LF 20 moongems", "lf 2 stacks of sample cloth", "LF 2h sample axe",
        },
    })
end)

test("side_table: groups", function()
    sides({
        offer = {
            "LFM Sample Deep, whisper Mocka", "LF1M sample crypt", "LF2M tank and dps", "lf3 for the sample crypt", "LF tank",
            "LF a healer for Sample Deep", "LFTank Sample Deep", "need a healer for the sample crypt", "need tank and dps then go",
            "LF 2 dps for a +10 key", "LF 3 more Sample Deep", "looking for more, Sample Deep", "LF Sample Deep healer", "LF 1dps",
            "need 1 more", "LF 10m sample raid tonight",
        },
        want = {
            "LFG Sample Deep", "Holy priest LFG sample crypt", "tank looking for a group", "healer lf group for the sample crypt",
            "dps looking for a sample group", "LF Sample Deep, healer here",
        },
    })
end)

test("side_table: guilds", function()
    sides({
        offer = {
            "<Sample Guild> is recruiting healers and raiders", "Mock Guild recruits friendly people", "<Sample Guild> LF raiders",
            "<Mock Guild> is looking for new members", "Sample Guild is looking for guild members", "looking for group members",
            "LF guild raiders, Sample Deep", "Sample Guild looking for a few more dps",
        },
        want = { "looking for a guild", "LF guild, 60 hunter", "mage looking for a friendly raiding guild" },
    })
end)

test("side: a class somebody looks for is wanted for a group when the ad names where it goes", function()
    local iNS = fresh(nil, function(S) S.shared.lists[#S.shared.lists + 1] = { id = "battleground", words = { "samplecrypt" } } end)
    if T.forever then
        sides({ offer = { "lf mage strat live", "LF moonkin, zg with the guild", "need a priest for brd" }, want = { "lf mage for a brd port" } })
        return
    end
    assertEqual(side("lf mage for the samplecrypt", iNS), "offer")
    assertEqual(side("LF warrior, samplecrypt", iNS), "offer")
    assertEqual(side("lf mage", iNS), "want", "for water, as far as the words tell")
    assertEqual(side("lf mage for a samplecrypt portal", iNS), "want", "a service comes first")
    assertEqual(side("need a mage for the samplecrypt", iNS), "offer")
    assertEqual(side("need a mage", iNS), "none")
end)

test("side: who asks who sells wants something, and an ad with no opening word goes by what else it says", function()
    sides({
        offer = {
            "anyone buying sample ore?", "is anybody here buying moongems", "Portals to every city, tips welcome", "Sample Blade, your mats",
            "Sampletown summon 5g, inv me", "Mock Guild recruiting: looking for quiet folk",
            "LF FC for the sample crypt", "healers needed, sample crypt",
        },
        want = {
            "anyone selling sample ore?", "who is selling moongems", "any selling moongem tonic?", "WTB sample ore, anyone selling?",
            "any portals to Sampletown?", "can someone open my box, will tip", "need a port to Sampletown", "need an enchanter",
        },
        none = { "Enchanting: Sample Agility", "will tip, tips welcome", "any day now" },
    })
end)

test("side_both_is_none", function()
    sides({ none = {
        -- both
        "anyone selling or buying lockboxes?", "WTS moongem WTB sungem", "WTB sample ore, also selling cloth", "LFG or LFM Sample Deep",
        "<Sample Guild> recruiting, or are you looking for a guild of your own",
        -- neither, though the words have to do with something
        "Portals to every city, 2g", "Mocka says hello", "need a drink", "I need 2 moongems", "looking around Sampletown", "wtt sample ore",
        "a tank and a healer walk into an inn", "", "...",
    } })
end)

test("side: the opening words are two lists the player can change", function()
    local iNS = fresh()
    assertEqual(side("trading in moongems", iNS), "none")
    for _, id in ipairs({ "offers", "wanted" }) do assertTrue(#iNS.Rules.Get("lists", id).words > 2, id) end
    local list = iNS.Rules.Copy("lists", "offers")
    list.words[#list.words + 1] = "trading in"
    assertTrue(iNS.Rules.Save("lists", list) ~= nil)
    assertEqual(side("trading in moongems", iNS), "offer", "from the next message on")
    assertEqual(side("WTB, trading in moongems", iNS), "none")
    -- without the lists what follows lf is still read
    iNS.Rules.Remove("lists", "offers")
    iNS.Rules.Remove("lists", "wanted")
    assertEqual(side("wts moongem", iNS), "none")
    assertEqual(side("lf enchanter", iNS), "want")
    iNS.Rules.Reset("lists", "offers")
    assertEqual(side("wts moongem", iNS), "offer")
end)

test("side: the row has it, and a repeat takes the newest one", function()
    local iNS = fresh()
    local function file(raw, more)
        local msg = { sender = "Mocka", raw = raw, channel = "trade", kind = "chat" }
        for k, v in pairs(more or {}) do msg[k] = v end
        return iNS.Store.File(msg, iNS.Clean.Text(raw), { "goods" }, 1000000)
    end
    local row = file("wts big moongem and small sungem")
    assertEqual(row.side, "offer")
    assertTrue(file("wtb big moongem and small sungem") == row, "the same row")
    assertEqual(row.side, "want")
    assertTrue(file("a big moongem and small sungem") == row)
    assertEqual(row.side, nil, "and none when the newest has none")
    assertEqual(file("MockAddon: selling 3 items", { kind = "addon", addon = "MockAddon" }).side, nil, "only a player's ad has one")
end)

test("side_old_row_loads", function()
    -- as saved before there were sides, under a tag that is no more
    local old = { id = 1, key = "mocka-kitrealm", sender = "Mocka", kind = "chat", raw = "wts moongem 2g", text = "wts moongem 2g",
                  price = "2g", tags = { "selling" }, count = 3, channels = { trade = true }, first = 999000, last = 999900 }
    local iNS = fresh()
    local realm = iNS.db.keys.factionrealm
    old.key = iNS.Store.File({ sender = "Mocka", raw = "x", kind = "chat" }, iNS.Clean.Text("x"), {}, 1).key
    iNS = fresh({ global = { schemaVersion = 1, content = { tags = { selling = { name = "Mine" } }, rules = { buying = { enabled = false } } } },
                  factionrealm = { [realm] = { rows = { old }, lastRow = 1 } } })
    iNS.db.profile.skin.pickerSeen = true
    iNS.addon:OnEnable()
    assertEqual(#iNS.Store.Query(), 1)
    assertEqual(iNS.Store.Get(1).side, nil)
    iNS.Window.Show()
    iNS.Board.Select(1)
    assertEqual(iNS.Rules.Get("tags", "selling"), nil, "a change to a tag that is no more brings nothing back")
    assertEqual(iNS.Rules.Get("rules", "buying"), nil)
    -- it gets its side, and the new tag, when it is said again
    local raw = "wts moongem 2g"
    local cleaned = iNS.Clean.Text(raw)
    local tags = {}
    for _, hit in ipairs(iNS.Rules.Match(cleaned)) do tags[#tags + 1] = hit.rule.tags[1] end
    local row = iNS.Store.File({ sender = "Mocka", raw = raw, channel = "trade", kind = "chat" }, cleaned, tags, 1000000)
    assertEqual(row.id, 1)
    assertEqual(row.count, 4)
    assertEqual(row.side, "offer")
    assertEqual(table.concat(row.tags, " "), "goods")
end)

test("side_rule_condition", function()
    local iNS = fresh(nil, function(S)
        S.shared, S.forever, S.retail = {
            tags = { { id = "gem", name = "Gem", order = 1 } },
            lists = { { id = "offers", words = { "wts" } }, { id = "wanted", words = { "wtb" } } },
            rules = {
                { id = "any", name = "Any", when = "moongem", tags = { "gem" } },
                { id = "out", name = "Out", when = "moongem =offer", tags = { "gem" } },
                { id = "in", name = "In", when = "moongem -big =wanted", tags = { "gem" } },
            },
        }, {}, {}
    end)
    assertEqual(match(iNS, "wts moongem"), "any out")
    assertEqual(match(iNS, "wtb moongem"), "any in")
    assertEqual(match(iNS, "wtb big moongem"), "any")
    assertEqual(match(iNS, "wts or wtb moongem"), "any", "no side is neither of the two")
    assertEqual(match(iNS, "moongem"), "any")
    -- beside a pattern too, which cannot say it itself
    local id = iNS.Rules.Save("rules", { name = "Mine", cond = { regex = "sun(gem|stone)", side = "want" }, tags = { "gem" } })
    assertEqual(match(iNS, "wtb sungem"), id)
    assertEqual(match(iNS, "wts sungem"), "")
    assertEqual(iNS.db.global.content.rules[id].cond.side, "want", "and it is saved")
    -- words made into a pattern keep it
    assertEqual(iNS.Rules.ToRegex(iNS.RuleText.Parse("moongem =offer")).side, "offer")
    -- a side alone is nothing to look for
    assertTrue(iNS.Rules.ProblemOf({ cond = { any = {}, none = {}, side = "want" }, tags = { "gem" } }) ~= nil)
    -- the tester says that the rule is about one side
    local lines = iNS.Tester.Lines(iNS.Tester.Explain("wts moongem"))
    assertTrue(lines[3].text:find("only offers", 1, true) ~= nil, lines[3].text)
    assertFalse(lines[2].text:find("only", 1, true) ~= nil, lines[2].text)
end)

test("side_text_round_trip", function()
    for _, s in ipairs({ "moongem =offer", "{selling} / cheap + {summon} -lf =wanted", '"=offer" / a=b -x' }) do
        assertEqual(NS.RuleText.Format(parse(s)), s)
    end
    assertEqual(parse("moongem =offer").side, "offer")
    assertEqual(parse("moongem =wanted").side, "want")
    assertEqual(parse("moongem").side, nil)
    assertEqual(parse('"=offer"').side, nil, "in quotes it is a word")
    -- wherever it stands and however it is written
    for _, s in ipairs({ "=Offer + a -b", "a = offer -b", "a + =OFFER -b", "a -b =offer" }) do
        assertEqual(NS.RuleText.Format(parse(s)), "a -b =offer", s)
    end
    assertEqual(errorOf("a =sold"), "The = at character 3 needs offer or wanted after it.")
    assertEqual(errorOf("épée ="), "The = at character 6 needs offer or wanted after it.")
    assertEqual(errorOf("a =offer =wanted"), "The = at character 10 is a second one. A rule asks for one side.")
    assertEqual(errorOf("a / =offer"), "The = at character 5 follows a /. What side it is goes at the end.")
    assertTrue(errorOf("a =offer b"):find("^Put / or %+") ~= nil)
    -- what is not a side is dropped, not saved
    assertEqual(NS.Rules.TidyCond({ any = { { "a" } }, side = "both" }).side, nil)
    assertEqual(NS.Rules.TidyCond({ regex = "a", side = "both" }).side, nil)
end)

test("side: export and import keep a rule's side", function()
    local a = fresh()
    a.Rules.Save("rules", { name = "Mine", cond = a.RuleText.Parse("moongem =wanted"), tags = { "goods" } })
    a.Rules.Save("rules", { name = "Pattern", cond = { regex = "sungem", side = "offer" }, tags = { "goods" } })
    local s = a.Share.Export()
    local b = fresh()
    assertTrue(b.Share.Apply(assert(b.Share.Read(s))) == 2)
    local rules = b.Rules.All("rules")
    assertEqual(rules[#rules - 1].cond.side, "want")
    assertEqual(rules[#rules].cond.side, "offer")
    assertEqual(b.Share.Apply(assert(b.Share.Read(s))), 0, "the same again is no change")
    -- red under: a side that is taken over unread
    a.db.global.content.rules.p1.cond.side = "both"
    a.Rules.Save("tags", { name = "Sample" })      -- so that what is saved is read again
    assertEqual(a.Share.Export(), nil, "nothing is given out that could not be read")
end)

test("side_old_string_imports", function()
    -- written by the version before sides: one own rule, "moongem", under a tag of the player's
    local old = "!ChatSorter:1!dd0b4f69!e3M1Omxpc3Rze31zNTpydWxlc3tuMTt7czQ6Y29uZHtzMzphbnl7bjE7e24xO3M3Om1vb25nZW19fXM0Om5vbmV7fX1zNzplbmFibGVkVHMyOmlkczI6cDJzNDpuYW1lczQ6TWluZXM3OnNoaXBwZWRGczQ6dGFnc3tuMTtzMjpwMX19fXM0OnRhZ3N7bjE7e3M1OmNvbG9yczY6YTliNGMyczI6aWRzMjpwMXM0Om5hbWVzMTA6U2FtcGxlIHRhZ3M1Om9yZGVybjE2MTtzNzpzaGlwcGVkRn19fQ=="
    local iNS = fresh()
    local data, err = iNS.Share.Read(old)
    assertTrue(data ~= nil, tostring(err))
    assertTrue(iNS.Share.Apply(data) > 0)
    local rules = iNS.Rules.All("rules")
    assertEqual(rules[#rules].name, "Mine")
    assertEqual(rules[#rules].cond.side, nil)
    assertEqual(match(iNS, "moongem"), rules[#rules].id, "either side, as before")
end)

test("goods_replaces_selling_and_buying", function()
    local R = NS.Rules
    for _, kind in ipairs({ "rules", "tags" }) do
        for _, id in ipairs({ "selling", "buying" }) do assertEqual(R.Get(kind, id), nil, kind .. " " .. id) end
        assertTrue(R.Get(kind, "goods") ~= nil, kind)
    end
    assertEqual(R.Get("tags", "goods").name, "Goods")
    for line, want in pairs({ ["wts moongem 2g"] = "offer", ["wtb moongem 2g"] = "want" }) do
        assertEqual(match(NS, line), "goods", line)
        assertEqual(side(line), want, line)
    end
    assertEqual(match(NS, "moongem for sale"), "goods_phrases")
    assertEqual(side("moongem for sale"), "offer")
end)

-- The tags a line gets, in the rules' order.
local function tagsOf(line)
    local out = {}
    for i, hit in ipairs(NS.Rules.Match(NS.Clean.Text(line))) do out[i] = hit.rule.tags[1] end
    return table.concat(out, " ")
end

test("side: the shipped rules file both sides of a kind under its tag", function()
    local pairs_ = T.forever and {
        summons = { "wts summon to Sampletown", "wtb summon to Sampletown" },
        portals = { "Portals to every city, wts", "LF portal to Sampletown" },
    } or { mythic = { "LF 2 dps for a +10 key", "tank LFG +10 key" } }
    pairs_.enchanting = { "Enchanter LFW", "LF enchanter, my mats" }
    pairs_.crafting = { "Tailor LFW", "LF tailor, my mats" }
    pairs_.recruiting = { "<Sample Guild> is recruiting raiders", "hunter looking for a guild" }
    for id, lines in pairs(pairs_) do
        for i, line in ipairs(lines) do
            assertTrue((" " .. tagsOf(line) .. " "):find(" " .. id .. " ", 1, true) ~= nil, id .. ": " .. line .. ": " .. tagsOf(line))
            assertEqual(side(line), i == 1 and "offer" or "want", line)
        end
    end
    -- a boost, for sale or wanted, and one that says neither
    for _, line in ipairs({ "wts boost, any level", "wtb boost, any level", "Boost runs 20g pst", "lf boost runs" }) do
        assertTrue(tagsOf(line):find("boosts", 1, true) ~= nil, line .. ": " .. tagsOf(line))
    end
    assertEqual(match(NS, "are boost runs worth it"), "")
end)
